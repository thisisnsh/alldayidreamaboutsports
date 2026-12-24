import { sourceDay } from "./day.ts";
import type { Competitor, Feed, Match, MatchEvent, Status } from "./types.ts";

// The source is undocumented JSON, so it is read defensively as untyped data
// and leaves this file as a typed Match or not at all.
type Raw = any;

/** Golf fields run past 150 players; keep the leaderboard's top. */
const MAX_FIELD = 60;

export function mapStatus(type: Raw): Status {
  const text = `${type?.name ?? ""} ${type?.description ?? ""}`.toLowerCase().replaceAll("_", " ");
  if (/postponed/.test(text)) return "postponed";
  if (/cancell?ed/.test(text)) return "cancelled";
  if (/abandoned|no result/.test(text)) return "abandoned";
  if (type?.state === "post") return "finished";
  if (type?.state === "pre") return "scheduled";
  if (type?.state !== "in") throw new Error(`Unknown state ${JSON.stringify(type?.state)}`);
  if (/suspended|delay/.test(text)) return "suspended";
  if (/half ?time|end (of )?period|end of|intermission|break|stumps|lunch|\btea\b|drinks|play complete/.test(text)) return "break";
  return "live";
}

const text = (value: Raw): string | null =>
  value === undefined || value === null || value === "" ? null : String(value);

function periodText(line: Raw): string {
  const value = text(line?.displayValue) ?? text(line?.value) ?? "";
  return line?.tiebreak != null ? `${value}(${line.tiebreak})` : value;
}

function mapCompetitor(raw: Raw, sport: string, status: Status): Competitor {
  const who = raw.team ?? raw.athlete ?? raw.roster ?? raw;
  const name = text(who.displayName) ?? text(who.fullName) ?? text(who.name);
  if (raw.id == null || !name) throw new Error("Competitor without id or name");
  const started = !["scheduled", "postponed", "cancelled"].includes(status);
  const lines: Raw[] = started && Array.isArray(raw.linescores) ? raw.linescores : [];
  // Tennis has no score field: the score is sets won.
  const score = sport === "tennis"
    ? String(lines.filter((l) => l?.winner === true).length)
    : text(raw.score);
  const isField = sport === "golf" || sport === "racing";
  return {
    id: String(raw.id),
    name,
    shortName: text(who.shortDisplayName) ?? text(who.shortName) ?? name,
    abbreviation: text(who.abbreviation),
    logo: text(who.logo) ?? text(who.logos?.[0]?.href) ?? text(who.flag?.href) ?? text(who.athletes?.[0]?.flag?.href),
    members: sport === "tennis" && String(raw.id).includes("-") ? String(raw.id).split("-") : [],
    homeAway: raw.homeAway === "home" || raw.homeAway === "away" ? raw.homeAway : null,
    score: started ? score : null,
    periods: lines.map(periodText),
    shootoutScore: started && Number.isFinite(raw.shootoutScore) ? raw.shootoutScore : null,
    winner: status === "finished" && typeof raw.winner === "boolean" ? raw.winner : null,
    position: isField && started && Number.isFinite(raw.order) ? raw.order : null,
  };
}

const RUGBY_EVENTS: Record<string, MatchEvent["type"]> = {
  try: "try", "penalty try": "try", "field goal": "drop_goal", conversion: "conversion", "penalty goal": "penalty_goal",
  "drop goal": "drop_goal", "yellow card": "yellow", "red card": "red",
};

function mapEvent(raw: Raw, sport: string): MatchEvent | null {
  const isRugby = sport === "rugby-union" || sport === "rugby-league";
  if (sport !== "football" && !isRugby) return null;
  const type = isRugby
    ? RUGBY_EVENTS[String(raw.type?.text ?? "").toLowerCase()]
    : raw.scoringPlay
    ? raw.ownGoal ? "own_goal" : raw.penaltyKick ? "penalty" : "goal"
    : raw.redCard ? "red" : raw.yellowCard ? "yellow" : null;
  if (!type || raw.team?.id == null) return null;
  return {
    type,
    minute: text(raw.clock?.displayValue) ?? "",
    competitorId: String(raw.team.id),
    player: text(raw.athletesInvolved?.[0]?.displayName),
    shootout: raw.shootout === true,
  };
}

interface Context { league: Match["league"]; tournament: Match["tournament"]; event: string; stage: string | null }

/** "Unofficial Winner Kotko" → "KO/TKO". */
function method(details: Raw): string | null {
  const said = (Array.isArray(details) ? details : []).map((d: Raw) => /^Unofficial Winner (.+)$/i.exec(d?.type?.text ?? "")?.[1]).find(Boolean);
  return said ? said.replace(/^kotko$/i, "KO/TKO") : null;
}

function mapMatch(feed: Feed, raw: Raw, statusRaw: Raw, context: Context): Match {
  const at = Date.parse(raw.date ?? raw.startDate);
  if (raw.id == null || !Number.isFinite(at)) throw new Error("Match without id or date");
  const status = mapStatus(statusRaw?.type);
  const inPlay = status === "live" || status === "break" || status === "suspended";
  const competitors: Raw[] = Array.isArray(raw.competitors) ? raw.competitors : [];
  const isField = feed.sport === "golf" || feed.sport === "racing";
  const ordered = isField
    ? [...competitors].sort((a, b) => (a.order ?? 1e9) - (b.order ?? 1e9)).slice(0, MAX_FIELD)
    : [...competitors].sort((a, b) => Number(b.homeAway === "home") - Number(a.homeAway === "home"));
  return {
    id: `${feed.sport}:${raw.id}`,
    sport: feed.sport,
    feed: feed.key,
    league: context.league,
    tournament: context.tournament,
    event: context.event,
    stage: context.stage,
    startsAt: new Date(at).toISOString(),
    timeConfirmed: raw.timeValid !== false,
    status,
    statusText: text(statusRaw?.longSummary) ?? text(statusRaw?.type?.shortDetail) ?? text(statusRaw?.type?.description) ?? status,
    sourceStatus: text(statusRaw?.type?.name) ?? text(statusRaw?.type?.description),
    clock: inPlay && feed.shape === "scoreboard" ? text(statusRaw?.displayClock) : null,
    period: status !== "scheduled" && Number.isFinite(statusRaw?.period) ? statusRaw.period : null,
    venue: text(raw.venue?.fullName) ?? text(raw.location),
    method: feed.sport === "mma" ? method(raw.details) : null,
    competitors: ordered.map((c) => mapCompetitor(c, feed.sport, status)),
    events: (Array.isArray(raw.details) ? raw.details : []).map((e: Raw) => mapEvent(e, feed.sport)).filter((e: MatchEvent | null) => e !== null),
  };
}

/** Football's one combined feed names the league on each match, not at the top. */
function scoreboardLeague(feed: Feed, body: Raw, event: Raw, competition: Raw): Context["league"] {
  const id = /~l:(\d+)/.exec(String(event.uid ?? ""))?.[1];
  const named = (Array.isArray(body.leagues) ? body.leagues : []).find((l: Raw) => l?.name && (!id || String(l.id) === id));
  const note = feed.sport === "football" ? text(competition.altGameNote)?.split(",")[0]?.trim() : null;
  // Rugby's combined feed has only a slug: "202526-gallagher-premiership".
  const slug = feed.key === "rugby-union" ? text(event.season?.slug)?.replace(/^[\d-]+/, "") : null;
  const fromSlug = slug ? slug.split("-").map((w) => w.charAt(0).toUpperCase() + w.slice(1)).join(" ") : null;
  return { id: id ?? feed.key, name: note ?? text(named?.name) ?? fromSlug ?? feed.name };
}

function* scoreboardMatches(feed: Feed, body: Raw): Generator<() => Match> {
  for (const event of body.events) {
    const groups: Raw[] = event.groupings
      ? event.groupings.flatMap((g: Raw) => (g.competitions ?? []).map((c: Raw) => ({ c, group: g.grouping?.displayName })))
      : (event.competitions ?? []).map((c: Raw) => ({ c, group: null }));
    for (const { c, group } of groups) {
      yield () => {
        const note = feed.sport === "football" ? text(c.altGameNote)?.split(",").slice(1).join(",").trim() : null;
        const stage = [group, c.round?.displayName ?? (feed.sport === "mma" || feed.sport === "racing" ? c.type?.abbreviation : null), note]
          .filter(Boolean).join(" · ");
        return mapMatch(feed, c, c.status ?? event.status, {
          league: scoreboardLeague(feed, body, event, c),
          tournament: feed.sport === "tennis" ? { id: String(event.id).split("-")[0]!, name: text(event.name) ?? "" } : null,
          event: text(event.name) ?? "",
          stage: stage || null,
        });
      };
    }
  }
}

function* headerMatches(feed: Feed, body: Raw): Generator<() => Match> {
  for (const sport of body.sports) {
    for (const league of sport.leagues ?? []) {
      for (const event of league.events ?? []) {
        yield () => mapMatch(feed, event, event.fullStatus, {
          league: { id: String(league.id), name: text(league.name) ?? feed.name },
          tournament: null,
          event: text(event.name) ?? "",
          stage: text(event.title),
        });
      }
    }
  }
}

/**
 * One response to matches. A single malformed row is skipped and reported, but
 * a body without its list, or one where most rows fail, throws: that is a
 * format change, and must not be mistaken for "no matches today".
 */
export function normalize(feed: Feed, body: Raw, date: string): { matches: Match[]; skipped: string[] } {
  const list = feed.shape === "header" ? body?.sports : body?.events;
  if (!Array.isArray(list)) throw new Error(`${feed.key}: response has no ${feed.shape === "header" ? "sports" : "events"} list`);
  const matches = new Map<string, Match>();
  const skipped: string[] = [];
  for (const build of feed.shape === "header" ? headerMatches(feed, body) : scoreboardMatches(feed, body)) {
    try {
      const match = build();
      if (feed.filterDay && sourceDay(match.startsAt) !== date) continue;
      matches.set(match.id, match);
    } catch (error) {
      skipped.push(error instanceof Error ? error.message : String(error));
    }
  }
  if (skipped.length > matches.size) throw new Error(`${feed.key}: ${skipped.length} rows unreadable, e.g. ${skipped[0]}`);
  return { matches: [...matches.values()], skipped };
}
