import type { Competitor, Match } from "../types.ts";
import { leagueName, playerCode, type Catalog } from "./catalog.ts";
import type { Details } from "./details.ts";
import { facts, inPlay, lapOrRound, periodName, regulation } from "./facts.ts";
import { leagueId, matchId, teamId, tournamentId } from "./ids.ts";
import type { Moment, MomentLog } from "./moments.ts";
import { sportById } from "./sports.ts";

export interface AppSide {
  name: string;
  /** Three or four letters for tight spaces. */
  short: string;
  logo: string | null;
  score: string | null;
  /** Overs, set scores, penalties: whatever explains the score. */
  detail: string | null;
  won: boolean;
  position: number | null;
  /** What people can follow that puts them on this side. */
  follow: number[];
}

export interface AppMatch {
  id: number;
  sport: string;
  leagueId: number;
  league: string;
  /** The event, where the sides alone do not say it: a Grand Prix, a fight card. */
  title: string | null;
  stage: string | null;
  startsAt: string;
  timeConfirmed: boolean;
  status: "scheduled" | "live" | "break" | "finished" | "off";
  /** "67′", "Q3 4:12", "HT", "Stumps". Null before the start: the app shows local time. */
  statusText: string | null;
  /** A sentence on how it stands, where the score needs one. */
  note: string | null;
  layout: "versus" | "field";
  sides: AppSide[];
  /** Followable, but not on either side: a whole competition. */
  follow: number[];
  /** The same, but only worth telling about the result. */
  followLight: number[];
  moments: Moment[];
}

/** Rows of a leaderboard the app shows. */
const FIELD_ROWS = 10;

function statusText(match: Match): string | null {
  const said = `${match.sourceStatus ?? ""} ${match.statusText}`.toLowerCase();
  if (match.status === "scheduled") return null;
  if (match.status === "abandoned" && said.includes("no result")) return "No result";
  if (match.status === "suspended" && said.includes("delay")) return "Delayed";
  if (["postponed", "cancelled", "abandoned", "suspended"].includes(match.status)) return match.status[0]!.toUpperCase() + match.status.slice(1);
  const period = match.period ?? 1, done = match.status === "finished", pause = match.status === "break";
  switch (match.sport) {
    case "football":
      if (done) return period >= 5 ? "Pens" : period >= 3 ? "AET" : "FT";
      if (period >= 5) return "Pens";
      if (pause) return period >= 2 ? "Break" : "HT";
      return match.clock?.replaceAll("'", "").trim() ? `${match.clock.replaceAll("'", "").trim()}′` : "Live";
    case "rugby-union": case "rugby-league":
      if (done) return "FT";
      if (pause) return "HT";
      return /^\d/.test(match.clock ?? "") ? `${match.clock!.replaceAll("'", "").split(":")[0]}′` : "Live";
    case "cricket":
      if (done) return "Result";
      if (!pause) return "Live";
      return /innings/.test(said) ? "Innings break" : (/stumps|lunch|tea|dinner|drinks|rain/.exec(said)?.[0] ?? "break").replace(/^./, (c) => c.toUpperCase());
    case "tennis":
      return done ? /retired|walkover/i.exec(match.statusText)?.[0] ?? "Final" : `Set ${Math.max(1, ...match.competitors.map((c) => c.periods.length))}`;
    case "baseball":
      // "Top 3rd", "Mid 5th" are already short.
      return done ? (period > 9 ? `Final/${period}` : "Final") : match.statusText.slice(0, 16);
    case "racing": return done ? "Final" : /race|sprint|^sr/i.test(match.stage ?? "") ? lapOrRound(match) ?? "Live" : "Live";
    case "golf": return done ? "Final" : pause ? `Round ${period} done` : lapOrRound(match) ?? "Live";
    case "mma": return done ? "Final" : `Round ${period}`;
  }
  const normal = regulation(match);
  if (done) return match.sport === "hockey" && /so/i.test(match.statusText) ? "Final/SO" : period > normal ? `Final/${periodName(match, period)}` : "Final";
  if (match.sport === "hockey" && period === normal + 2 && /so|shootout/i.test(match.statusText)) return "Shootout";
  if (pause) return normal % 2 === 0 && period === normal / 2 ? "HT" : `End ${periodName(match, period)}`;
  return [periodName(match, period), match.clock].filter(Boolean).join(" ");
}

function side(match: Match, c: Competitor, field: boolean, known: (id: number) => boolean): AppSide {
  let score = c.score, detail: string | null = null;
  if (match.sport === "cricket" && score) {
    const found = /^(.*?)\s*\((.*)\)\s*$/.exec(score);
    if (found) { score = found[1]!; detail = found[2]!; }
  } else if (match.sport === "tennis") detail = c.periods.join("  ") || null;
  else if (match.sport === "football" && c.shootoutScore !== null) detail = `${c.shootoutScore} pens`;
  else if (match.sport === "mma") score = match.status === "finished" && c.winner !== null ? (c.winner ? "W" : match.competitors.some((x) => x.winner) ? "L" : "D") : null;
  const ids = field ? [] : (c.members.length ? c.members : [c.id]).flatMap((id) => {
    try { return [teamId(match.sport, match.feed, id)]; } catch { return []; }
  });
  const person = field || match.sport === "tennis" || match.sport === "mma";
  return {
    name: c.shortName, short: person && !c.members.length ? playerCode(c.name) : c.members.length ? c.name.split("/").map(playerCode).join("/") : c.abbreviation ?? playerCode(c.shortName),
    logo: c.logo, score: score || null, detail, won: c.winner === true || (field && match.status === "finished" && c.position === 1),
    position: c.position, follow: ids.filter(known),
  };
}

const RACING_STAGES: Record<string, string> = { FP1: "Practice 1", FP2: "Practice 2", FP3: "Practice 3", Qual: "Qualifying", SQ: "Sprint qualifying", SS: "Sprint qualifying", SR: "Sprint" };

function stage(match: Match, league: string): string | null {
  let text = match.stage;
  if (match.sport === "racing") return text ? RACING_STAGES[text] ?? text : null;
  if (!text) return null;
  // "2026-27 CAF Confederation Cup - Group C" repeats the league.
  text = text.split(" · ").map((part) => part.replace(/^\d{4}(-\d{2,4})?\s+/, "").replace(new RegExp(`^${league.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}\\s*[-,–]?\\s*`, "i"), "").trim()).filter(Boolean).join(" · ");
  return text || null;
}

export interface Context { catalog: Pick<Catalog, "has">; log: MomentLog; details: (match: Match) => Details | null; logo: (url: string | null) => string | null; now: number }

/** Null when nobody could be following it. */
export function toAppMatch(match: Match, context: Context): AppMatch | null {
  const sport = sportById.get(match.sport);
  if (!sport || match.competitors.length < 2) return null;
  const field = match.sport === "racing" || match.sport === "golf";
  const known = (id: number) => context.catalog.has(id);
  const attempt = (make: () => number) => { try { const id = make(); return known(id) ? [id] : []; } catch { return []; } };
  const sides = match.competitors.slice(0, field ? FIELD_ROWS : 2).map((c) => side(match, c, field, known));
  const follow = attempt(() => leagueId(match.sport, match.feed, match.league.id));
  // Opening rounds alone are dozens of matches a day, so only the main singles draw counts.
  const mainDraw = match.tournament !== null && /singles/i.test(match.stage ?? "") && !/qualif/i.test(match.stage ?? "");
  const followLight = mainDraw ? attempt(() => tournamentId(match.sport, match.feed, match.tournament!.id)) : [];
  if (!follow.length && !followLight.length && sides.every((s) => !s.follow.length)) return null;
  for (const s of sides) s.logo = context.logo(s.logo);

  const details = context.details(match);
  const league = match.tournament?.name || leagueName(match);
  const moments = context.log.record({
    id: match.id, started: inPlay(match) || match.status === "finished", finished: match.status === "finished",
    scores: match.competitors.slice(0, 2).map((c) => (!field && c.score !== null && /^\d+$/.test(c.score) ? Number(c.score) : null)),
    hasDetails: details !== null,
    undone: sport.events.find((e) => e.type === "undone")?.label ?? null,
  }, (memo, catchingUp) => facts(match, details, memo, context.now, catchingUp), context.now);

  const status = match.status === "suspended" ? "break" : match.status === "postponed" || match.status === "cancelled" || match.status === "abandoned" ? "off" : match.status;
  return {
    id: matchId(match.sport, match.feed, match.id.split(":")[1]!),
    sport: match.sport, leagueId: leagueId(match.sport, match.feed, match.league.id), league,
    title: field || match.sport === "mma" ? match.event || null : null,
    stage: stage(match, league),
    startsAt: match.startsAt, timeConfirmed: match.timeConfirmed, status, statusText: statusText(match),
    note: match.sport === "cricket" && status !== "scheduled" ? match.statusText
      : match.sport === "mma" && status === "finished" ? [match.method, match.period ? `Round ${match.period}` : null].filter(Boolean).join(" · ") || null : null,
    layout: field ? "field" : "versus", sides, follow, followLight, moments,
  };
}
