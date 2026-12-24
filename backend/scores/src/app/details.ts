import { API, API_2 } from "../address.ts";
import type { Task } from "../collector.ts";
import type { Match } from "../types.ts";
import { parseDetails, type Details as FootballDetails } from "./football-details.ts";

type Raw = any;

/** One scoring play, for the sports whose scoreboard gives only the total. */
export interface Play { side: 0 | 1; type: string; title: string; text: string | null; scores: [number, number]; period: number; clock: string | null }
export interface Batter { innings: number; team: string; name: string; runs: number; out: boolean }
export interface Details { football?: FootballDetails; plays?: Play[]; batters?: Batter[]; /** Batters newly out in the last read. */ justOut?: string[] }

const SITE = `${API}/site/v2/sports`;
const PATHS: Record<string, string> = {
  football: "soccer/all", "american-football-nfl": "football/nfl", "american-football-ncaa": "football/college-football",
  "american-football-ufl": "football/ufl", "hockey-nhl": "hockey/nhl", "baseball-mlb": "baseball/mlb",
};
/** Substitutions and VAR are only worth a request per match in the biggest competitions. */
const FOOTBALL_LEAGUES = new Set(["700", "740", "730", "720", "710", "775", "776", "606", "781", "780", "2395", "770"]);
const FOOTBALL_LIMIT = 20;
/** The details can trail the scoreboard. Ask again this many times, then make do. */
const MAX_TRIES = 5;

const inPlay = (m: Match) => m.status === "live" || m.status === "break" || m.status === "suspended";

export function readPlays(body: Raw, match: Match): Play[] {
  const football = match.sport === "american-football";
  const list: Raw[] = football ? body?.scoringPlays : body?.plays?.filter((p: Raw) => p?.scoringPlay === true);
  if (!body?.header) throw new Error("Match details have no header");
  const plays: Play[] = [];
  let before: [number, number] = [0, 0];
  for (const raw of Array.isArray(list) ? list : []) {
    const side = match.competitors.findIndex((c) => c.id === String(raw?.team?.id));
    const scores: [number, number] = match.competitors[0]?.homeAway === "home" ? [raw.homeScore, raw.awayScore] : [raw.awayScore, raw.homeScore];
    if ((side !== 0 && side !== 1) || !scores.every(Number.isFinite)) continue;
    // A shootout attempt or a repeated row that adds nothing.
    if (scores[0] + scores[1] <= before[0] + before[1]) continue;
    // A pick-six is listed under the team that threw it; the score says who gained.
    const scorer = scores[0] > before[0] === scores[1] > before[1] ? side : scores[0] > before[0] ? 0 : 1;
    before = scores;
    const kind = String((football ? raw.type?.text : raw.alternativeType?.text ?? raw.type?.text) ?? "");
    plays.push({
      side: scorer, scores, period: Number(raw.period?.number) || 1, clock: raw.clock?.displayValue ?? null,
      ...(match.sport === "hockey" ? { type: "goal", title: "Goal", text: raw.participants?.find((p: Raw) => p?.type === "scorer")?.athlete?.displayName ?? null }
        : match.sport === "baseball"
          ? { type: /home run/i.test(kind) || /homered|grand slam/i.test(raw.text ?? "") ? "homerun" : "run", title: "", text: String(raw.text ?? "").split(/\.\s/)[0]!.replace(/\.$/, "") || null }
          : { ...footballKind(kind, String(raw.text ?? "")), text: String(raw.text ?? "").replace(/\s*\([^)]*(kick|run|pass|conversion|failed|blocked|no good)[^)]*\)\s*$/i, "") || null }),
    });
    const last = plays.at(-1)!;
    if (match.sport === "baseball") last.title = last.type === "homerun" ? "Home run" : "Run scored";
  }
  return plays;
}

function footballKind(kind: string, text: string): { type: string; title: string } {
  if (/field goal/i.test(kind)) return { type: "fieldgoal", title: "Field goal" };
  if (/safety/i.test(kind)) return { type: "safety", title: "Safety" };
  if (/touchdown|return|fumble|intercept/i.test(kind) || /\byd\b/i.test(text)) return { type: "touchdown", title: "Touchdown" };
  return { type: "touchdown", title: "Score" };
}

export function readBatters(body: Raw): Batter[] {
  if (!body?.header) throw new Error("Match details have no header");
  return (Array.isArray(body.matchcards) ? body.matchcards : [])
    .filter((card: Raw) => String(card?.typeID) === "11")
    .flatMap((card: Raw) => (card.playerDetails ?? []).map((p: Raw): Batter => ({
      innings: Number(card.inningsNumber) || 1, team: String(card.teamName ?? ""), name: String(p.playerName ?? "").replace(/^([A-Z]{1,4}) (?=[A-Z])/, ""),
      runs: Number(p.runs) || 0, out: !/^(not out|batting|retired|)$/i.test(String(p.dismissal ?? "").trim()),
    }))).filter((b: Batter) => b.name);
}

interface Held { details: Details | null; for: string; tries: number; at: number }

/** Decides which matches are worth a request of their own, and when. */
export class DetailReader {
  private readonly held = new Map<string, Held>();

  get(match: Match): Details | null { return this.held.get(match.id)?.details ?? null; }

  /** What the match looked like when details were last wanted: a change means ask again now. */
  private signature(match: Match): string | null {
    const live = inPlay(match), recent = match.status === "finished";
    if (!live && !recent) return null;
    switch (match.sport) {
      case "football": return FOOTBALL_LEAGUES.has(match.league.id) ? recent ? "end" : "live" : null;
      case "american-football": case "hockey": case "baseball":
        return PATHS[match.feed] && match.competitors.some((c) => Number(c.score) > 0) ? match.competitors.map((c) => c.score).join("-") : null;
      case "cricket": return match.competitors.some((c) => c.score) ? recent ? "end" : (match.competitors.map((c) => c.score?.replace(/\(.*\)/, "").match(/[^&]*$/)?.[0].match(/\/(\d+)/)?.[1] ?? "")).join("-") : null;
      default: return null;
    }
  }

  tasks(matches: Match[], now = Date.now()): Task[] {
    const ids = new Set(matches.map((m) => m.id));
    for (const id of this.held.keys()) if (!ids.has(id)) this.held.delete(id);
    let football = 0;
    return matches.flatMap((match): Task[] => {
      const signature = this.signature(match);
      if (signature === null) return [];
      const repeats = inPlay(match) && (match.sport === "football" || match.sport === "cricket");
      const held = this.held.get(match.id);
      if (held?.for === signature && !repeats && held.tries >= MAX_TRIES) return [];
      if (held?.for === signature && !repeats && held.details && held.tries === 0) return [];
      if (match.sport === "football" && ++football > FOOTBALL_LIMIT) return [];
      const [, id] = match.id.split(":");
      return [{
        key: `details/${match.id}/${signature}`,
        url: match.sport === "cricket"
          ? `${API_2}/site/v2/sports/cricket/${match.league.id}/summary?event=${id}`
          : `${SITE}/${PATHS[match.feed]}/summary?event=${id}`,
        seconds: repeats ? (match.sport === "cricket" ? 120 : 90) : 15,
        handle: (body) => {
          const before = this.held.get(match.id);
          const details = this.read(body, match, before?.details ?? null);
          const complete = !details.plays || match.competitors.every((c, i) => (details.plays!.at(-1)?.scores[i] ?? 0) >= Number(c.score ?? 0));
          this.held.set(match.id, { details, for: signature, tries: complete ? 0 : (before?.for === signature ? before.tries : 0) + 1, at: now });
        },
        failed: () => {
          const before = this.held.get(match.id);
          this.held.set(match.id, { details: before?.details ?? null, for: signature, tries: (before?.for === signature ? before.tries : 0) + 1, at: now });
        },
      }];
    });
  }

  private read(body: unknown, match: Match, before: Details | null): Details {
    if (match.sport === "football") return { football: parseDetails(body, match) };
    if (match.sport !== "cricket") return { plays: readPlays(body, match) };
    const batters = readBatters(body);
    const key = (b: Batter) => `${b.innings}/${b.name}`;
    const known = new Set(before?.batters?.filter((b) => b.out).map(key));
    const fresh = before?.batters ? batters.filter((b) => b.out && !known.has(key(b))) : [];
    return { batters, justOut: fresh.length ? fresh.map((b) => `${b.name} ${b.runs}`) : before?.justOut ?? [] };
  }
}
