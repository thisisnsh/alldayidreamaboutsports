import { matchSchema, type Installation, type Match, type MatchRecord, type Moment } from "../../src/push/model.js";

export const now = 1_800_000_000_000;
export const seconds = now / 1000;

export function match(change: Record<string, unknown> = {}): Match {
  const side = (id: number, name: string, short: string) => ({ name, short, logo: null, score: "0", detail: null, won: false, position: null, follow: [id] });
  return matchSchema.parse({
    id: 123, sport: "football", leagueId: 39, league: "Premier League", title: null, stage: null, startsAt: "2027-01-15T07:00:00.000Z",
    timeConfirmed: true, status: "live", statusText: "70′", note: null, layout: "versus",
    sides: [side(1, "Home Town", "HOM"), side(2, "Away City", "AWY")], follow: [], followLight: [], moments: [], ...change,
  });
}
export function moment(change: Partial<Moment> = {}): Moment {
  return { id: "goal:1", type: "goal", title: "Goal", detail: "Scorer", side: 0, at: "70′", score: "1–0", seenAt: seconds, struck: false, ...change };
}
export function goal(): Match {
  const m = match({ moments: [moment()] });
  m.sides[0]!.score = "1";
  return m;
}
export function record(m = match(), change: Partial<MatchRecord> = {}): MatchRecord {
  const { moments, ...snapshot } = m;
  return { snapshot, known: moments.map(x => x.id), scoresAt: seconds - 5, observedAt: now - 5000, heartbeatAt: now - 5000, revision: 1, ...change };
}
export function subscriber(change: Partial<Installation> = {}): Installation {
  return { id: "installation", deviceToken: "a".repeat(64), teamIds: [1], eventTypes: ["football.goal", "football.undone", "football.end"],
    alertsEnabled: true, activities: [{ id: "activity", matchId: 123, token: "b".repeat(64) }], topics: ["team:1", "match:123"],
    updatedAt: now - 60_000, expiresAt: now + 86_400_000, ...change };
}
