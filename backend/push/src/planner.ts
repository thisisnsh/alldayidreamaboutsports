import { randomUUID } from "node:crypto";
import {
  contentState, hash, isTerminal, scoreNote, scoreText, summary, wants,
  type Change, type Delivery, type Installation, type Match, type MatchRecord, type Moment,
} from "./model.js";

/** A moment noticed longer ago than this is history. The apps use the same limit. */
const MAX_NEWS_AGE_S = 5 * 60;
/** More than this at once is a correction or a glitch, not a match. */
const MAX_NEWS = 10;
const MAX_KNOWN = 1000;

/** Compare a match with what was known about it. null = nothing usable. */
export function observe(previous: MatchRecord | undefined, raw: Match, scoresAt: number, now: number): { record: MatchRecord; change: Change } | null {
  const { moments, ...match } = raw;
  if (previous) {
    // Edges of the CDN can briefly hold an older file than the last one read.
    if (now <= previous.observedAt || scoresAt < previous.scoresAt) return null;
    const before = previous.snapshot.status;
    if (before === "finished" && match.status !== "finished") return null;
    if ((before === "live" || before === "break") && match.status === "scheduled") return null;
  }
  // Every moment has an id that never changes, so whatever isn't known yet is
  // news. The first look at a match only takes note.
  const known = new Set(previous?.known);
  const news: Moment[] = previous
    ? moments.filter(m => !known.has(m.id) && !m.struck && m.seenAt >= now / 1000 - MAX_NEWS_AGE_S).slice(-MAX_NEWS) : [];
  for (const moment of moments) known.add(moment.id);

  const old = previous?.snapshot;
  // A new score or phase matters now. Clock-only changes are coalesced to a minute.
  const urgent = !!old && (scoreText(old) !== scoreText(match) || old.status !== match.status);
  const heartbeat = !previous || now - previous.heartbeatAt >= 60_000;
  const revision = (previous?.revision ?? 0) + 1;
  return {
    record: { snapshot: match, known: [...known].slice(-MAX_KNOWN), scoresAt, observedAt: now,
      heartbeatAt: urgent || heartbeat ? now : previous!.heartbeatAt, revision },
    change: { match, news, urgent, heartbeat, scoresAt, at: now, previousAt: previous?.observedAt ?? null, revision },
  };
}

/** Whether a read is worth telling anyone about. */
export function matters(change: Change, old: MatchRecord | undefined): boolean {
  return change.urgent || change.heartbeat || change.news.length > 0
    || old?.snapshot.statusText !== change.match.statusText || (!!old && scoreNote(old.snapshot) !== scoreNote(change.match));
}

export function deliveries(change: Change, subscribers: Installation[]): Delivery[] {
  const { match, at: now, urgent } = change;
  const out: Delivery[] = [];
  const seconds = Math.floor(now / 1000);
  for (const sub of subscribers) {
    if (sub.expiresAt <= now) continue;
    for (const activity of sub.activities.filter(a => a.matchId === match.id)) {
      // New subscriptions receive a current snapshot even if the match hasn't changed.
      if (!urgent && !change.heartbeat && sub.updatedAt <= (change.previousAt ?? 0)) continue;
      if (match.status === "scheduled") continue;
      const terminal = isTerminal(match);
      const key = hash(`liveactivity:${activity.token}`);
      out.push({
        id: key, version: randomUUID(), installationId: sub.id, token: activity.token,
        kind: "liveactivity", matchId: match.id, priority: urgent || terminal ? 10 : 5,
        collapseId: key, expiresAt: now + (terminal ? 3_600_000 : 120_000), nextAttempt: now, attempts: 0,
        payload: { aps: {
          timestamp: seconds, event: terminal ? "end" : "update",
          "content-state": contentState(match, change.scoresAt),
          ...(terminal ? { "dismissal-date": seconds + 3600 } : { "stale-date": seconds + 120 }),
        } },
      });
    }
    if (!sub.alertsEnabled || !sub.deviceToken) continue;
    // Never send events that predate the device's subscription.
    if (change.previousAt !== null && (sub.alertsSince ?? sub.updatedAt) > change.previousAt) continue;
    for (const moment of change.news.filter(m => wants(sub, match, m.type))) {
      const key = hash(`alert:${sub.id}:${match.id}:${moment.id}`);
      const side = moment.side === null ? undefined : match.sides[moment.side];
      const body = [moment.at, moment.detail].filter(Boolean).join(" · ");
      out.push({
        id: key, version: randomUUID(), installationId: sub.id, token: sub.deviceToken,
        kind: "alert", matchId: match.id, priority: 10, collapseId: key,
        expiresAt: now + 120_000, nextAttempt: now, attempts: 0,
        payload: { aps: {
          alert: { title: [moment.title, side?.name].filter(Boolean).join(" · "), subtitle: summary(match, moment),
            ...(body ? { body: body.slice(0, 300) } : {}) },
          sound: "default", "thread-id": `match-${match.id}`,
          // Sports alerts use normal interruption level; no claim to critical privileges.
          "interruption-level": "active",
        }, matchId: match.id, momentId: moment.id, eventType: `${match.sport}.${moment.type}` },
      });
    }
  }
  return out;
}
