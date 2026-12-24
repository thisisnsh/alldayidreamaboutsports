import { sourceDay } from "./day.ts";
import type { Feed, Match } from "./types.ts";

const SECOND = 1000;
const MINUTE = 60 * SECOND;
/** Start watching closely this long before a scheduled start. */
const LEAD = 2 * MINUTE;
/** Keep expecting a late start for this long. */
const LATE = 3 * 60 * MINUTE;

/**
 * Milliseconds until a feed's day is worth fetching again. Fast only while
 * something is in play, so cost follows live matches rather than the clock.
 */
export function nextDelay(feed: Feed, date: string, matches: Match[], now: number): number {
  const isToday = date === sourceDay(now);
  // A multi-day Test or golf event appears under several days. Only today's
  // copy, or the day it started, needs to be polled quickly.
  const relevant = matches.filter((m) => isToday || sourceDay(m.startsAt) === date);

  if (relevant.some((m) => m.status === "live")) return feed.liveSeconds * SECOND;
  if (relevant.some((m) => m.status === "break")) return Math.max(feed.liveSeconds, 20) * SECOND;
  if (relevant.some((m) => m.status === "suspended")) return MINUTE;

  // Tomorrow's fixtures and yesterday's results hardly move.
  const today = sourceDay(now);
  const settled = date < today && relevant.every((m) => m.status !== "scheduled");
  let delay = isToday ? 30 * MINUTE : settled ? 6 * 60 * MINUTE : 3 * 60 * MINUTE;
  for (const match of relevant) {
    if (match.status !== "scheduled" || !match.timeConfirmed) continue;
    const untilStart = Date.parse(match.startsAt) - now;
    if (untilStart < -LATE) continue;
    delay = Math.min(delay, untilStart <= LEAD ? Math.max(feed.liveSeconds, 20) * SECOND : untilStart - LEAD);
  }
  return Math.max(delay, 5 * SECOND);
}

/** After a failure: 10s, 20s, 40s... capped at 1 min if something is live, else 10. */
export function failureDelay(failures: number, hasLive: boolean): number {
  return Math.min(10 * SECOND * 2 ** Math.min(failures - 1, 10), hasLive ? MINUTE : 10 * MINUTE);
}

/** After a 429/403 everything stops: 1 min, 2, 4... capped at 30, or longer if told so. */
export function cooldownDelay(strikes: number, retryAfterMs: number | null): number {
  return Math.max(Math.min(MINUTE * 2 ** Math.min(strikes - 1, 10), 30 * MINUTE), retryAfterMs ?? 0);
}
