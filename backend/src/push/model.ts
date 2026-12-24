import { createHash } from "node:crypto";
import { z } from "zod";

const id = z.number().int().positive().max(Number.MAX_SAFE_INTEGER);
const text = (max: number) => z.string().max(max);
const optional = (max: number) => text(max).nullish().transform(value => value || null);
const follow = z.array(id).max(64).default([]);

const momentSchema = z.object({
  id: z.string().min(1).max(160), type: text(40), title: text(120), detail: optional(1000),
  side: z.number().int().min(0).max(63).nullish().transform(v => v ?? null), at: optional(40), score: optional(80),
  seenAt: z.number().int().min(0), struck: z.boolean().default(false),
});
/** One match as published in `v2/live/{sport}.json`, the same file the apps read. */
export const matchSchema = z.object({
  id, sport: z.string().regex(/^[a-z0-9-]{1,40}$/), league: text(160), title: optional(240), stage: optional(240),
  status: z.enum(["scheduled", "live", "break", "finished", "off"]), statusText: optional(80), note: optional(1000),
  layout: z.enum(["versus", "field"]),
  sides: z.array(z.object({
    name: text(160), short: text(40), score: optional(80), detail: optional(200),
    position: z.number().int().nullish().transform(v => v ?? null), follow,
  })).min(1).max(64),
  follow, followLight: follow,
  moments: z.array(momentSchema).max(2000).default([]),
}).refine(m => m.layout === "field" || m.sides.length === 2);
export type Match = z.infer<typeof matchSchema>;
export type Moment = z.infer<typeof momentSchema>;
/** What's kept and passed around between reads: how it stands, not its history. */
export type Snapshot = Omit<Match, "moments">;

const token = z.string().regex(/^[a-f0-9]{32,512}$/).refine(s => s.length % 2 === 0);
export const registrationSchema = z.object({
  deviceToken: token.nullable(),
  /** Teams, players and competitions. */
  teamIds: z.array(id).max(1000),
  /** "football.goal". Which exist is up to the catalog, not this service. */
  eventTypes: z.array(z.string().regex(/^[a-z0-9-]{1,40}\.[a-z0-9-]{1,40}$/)).max(500),
  alertsEnabled: z.boolean(),
  activities: z.array(z.object({
    id: z.string().min(1).max(128), matchId: id, token,
  }).strict()).max(8),
}).strict();
export type Registration = z.infer<typeof registrationSchema>;
export interface Installation extends Registration {
  id: string; topics: string[]; updatedAt: number; alertsSince?: number; expiresAt: number;
}
export interface MatchRecord {
  snapshot: Snapshot;
  /** Ids of every moment already dealt with. */
  known: string[];
  /** When the file these scores came from was written (Unix seconds). */
  scoresAt: number;
  observedAt: number; heartbeatAt: number; revision: number;
}
/** What one read of a match brought, for fanning out to subscribers. */
export interface Change {
  match: Snapshot; news: Moment[]; urgent: boolean; heartbeat: boolean;
  scoresAt: number; at: number; previousAt: number | null; revision: number;
}
export interface Delivery {
  id: string; version: string; installationId: string; token: string;
  kind: "alert" | "liveactivity"; matchId: number;
  payload: Record<string, unknown>; priority: 5 | 10; collapseId: string;
  expiresAt: number; nextAttempt: number; attempts: number;
}
export const hash = (value: string) => createHash("sha256").update(value).digest("hex");
export const isTerminal = (m: Snapshot) => m.status === "finished" || m.status === "off";

// MARK: Wording. The same as the app's own (`app/Sources/Models/Match.swift`).

const clip = (value: string, max: number) => [...value].length > max ? `${[...value].slice(0, max - 1).join("").trimEnd()}…` : value;
/** "2 – 1", or the leader of a race. */
export function scoreText(m: Snapshot): string {
  if (m.layout === "field") {
    const leader = m.sides.find(s => s.position === 1) ?? m.sides[0]!;
    return m.status === "scheduled" ? "" : [leader.short, leader.score].filter(Boolean).join(" ");
  }
  const [a, b] = [m.sides[0]!.score, m.sides[1]!.score];
  return a && b ? `${a} – ${b}` : a ? `${a} v` : b ? `v ${b}` : "vs";
}
/** One line that explains the score where it needs it: overs, sets, the top three. */
export function scoreNote(m: Snapshot): string | null {
  if (m.note) return m.note;
  if (m.layout === "field") {
    return m.status === "scheduled" ? null : m.sides.slice(0, 3).map((s, i) => `${s.position ?? i + 1} ${s.short}`).join("  ");
  }
  return m.sides.filter(s => s.detail).map(s => `${s.short} ${s.detail}`).join(" · ") || null;
}
/** The match a moment belongs to, with the moment's own score when it has one. */
export function summary(m: Snapshot, moment: Moment): string {
  if (m.layout === "field") return [m.title ?? m.league, m.stage].filter(Boolean).join(" · ");
  const [a, b] = [m.sides[0]!, m.sides[1]!];
  if (moment.type === "start") return `${a.short} vs ${b.short}`;
  if (moment.score?.includes("–")) return `${a.short} ${moment.score.replaceAll("–", " – ")} ${b.short}`;
  const plain = (score: string) => /^\d+$/.test(score);
  if (a.score && b.score && !(plain(a.score) && plain(b.score))) return `${a.short} ${a.score} · ${b.short} ${b.score}`;
  return `${a.short} ${scoreText(m)} ${b.short}`;
}
/** Must decode as `ScoreActivityAttributes.ContentState` in the app. */
export function contentState(m: Snapshot, scoresAt: number) {
  const note = scoreNote(m);
  return {
    score: scoreText(m), clock: m.statusText ?? "Live", ...(note ? { note: clip(note, 120) } : {}),
    // Swift JSONDecoder's default Date representation is seconds since 2001, not Unix.
    updatedAt: scoresAt - 978307200,
    finished: isTerminal(m),
  };
}

// MARK: Who wants to know

export function topicsFor(r: Registration): string[] {
  return [...new Set([
    ...(r.alertsEnabled && r.deviceToken ? r.teamIds.map(id => `team:${id}`) : []),
    ...r.activities.map(a => `match:${a.matchId}`),
  ])];
}
/** Firestore takes at most 30 values in one query. */
export function topicsForMatch(m: Snapshot): string[] {
  const ids = [...m.sides.flatMap(s => s.follow), ...m.follow, ...m.followLight];
  return [`match:${m.id}`, ...new Set(ids.map(id => `team:${id}`))].slice(0, 30);
}
/** Following a side or the competition brings everything; some competitions only bring results. */
export function wants(r: Registration, m: Snapshot, type: string): boolean {
  if (!r.eventTypes.includes(`${m.sport}.${type}`)) return false;
  const followed = new Set(r.teamIds);
  if ([...m.sides.flatMap(s => s.follow), ...m.follow].some(id => followed.has(id))) return true;
  return type === "end" && m.followLight.some(id => followed.has(id));
}
