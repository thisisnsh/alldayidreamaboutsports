import assert from "node:assert/strict";
import { test } from "node:test";
import { isDay, shiftDay, sourceDay } from "../src/day.ts";
import { FEEDS, selectFeeds } from "../src/feeds.ts";
import { cooldownDelay, failureDelay, nextDelay } from "../src/schedule.ts";
import type { Match, Status } from "../src/types.ts";

const football = FEEDS[0]!;
const now = Date.parse("2026-12-19T15:00:00Z");
const today = "2026-12-19";
const minute = 60_000;
const match = (status: Status, startsAt = "2026-12-19T14:00:00.000Z", timeConfirmed = true) =>
  ({ id: "football:1", status, startsAt, timeConfirmed }) as Match;

test("polls fast only while something is in play", () => {
  assert.equal(nextDelay(football, today, [match("finished"), match("live")], now), 10_000);
  assert.equal(nextDelay(football, today, [match("break")], now), 20_000);
  assert.equal(nextDelay(football, today, [match("finished")], now), 30 * minute);
  assert.equal(nextDelay(football, today, [], now), 30 * minute);
});

test("wakes just before the next start, and keeps watching a late one", () => {
  assert.equal(nextDelay(football, today, [match("scheduled", "2026-12-19T15:10:00.000Z")], now), 8 * minute);
  assert.equal(nextDelay(football, today, [match("scheduled", "2026-12-19T15:01:00.000Z")], now), 20_000);
  assert.equal(nextDelay(football, today, [match("scheduled", "2026-12-19T14:30:00.000Z")], now), 20_000);
  assert.equal(nextDelay(football, today, [match("scheduled", "2026-12-19T09:00:00.000Z")], now), 30 * minute);
  assert.equal(nextDelay(football, today, [match("scheduled", "2026-12-19T15:01:00.000Z", false)], now), 30 * minute);
});

test("yesterday's file follows its own late match, but not a multi-day event", () => {
  const night = Date.parse("2026-12-20T06:00:00Z");
  assert.equal(nextDelay(football, today, [match("live", "2026-12-20T03:30:00.000Z")], night), 10_000);
  assert.equal(nextDelay(football, today, [match("live", "2026-12-17T10:00:00.000Z")], night), 360 * minute);
  assert.equal(nextDelay(football, "2026-12-21", [], night), 180 * minute);
});

test("backoff is bounded and honours Retry-After", () => {
  assert.equal(failureDelay(1, false), 10_000);
  assert.equal(failureDelay(50, true), minute);
  assert.equal(failureDelay(50, false), 10 * minute);
  assert.equal(cooldownDelay(1, null), minute);
  assert.equal(cooldownDelay(50, null), 30 * minute);
  assert.equal(cooldownDelay(1, 45 * minute), 45 * minute);
});

test("days follow US Eastern, as the source does", () => {
  assert.equal(sourceDay("2026-12-23T00:00:00Z"), "2026-12-22");
  assert.equal(shiftDay("2026-12-31", 1), "2027-01-01");
  assert.equal(isDay("2026-02-30"), false);
  assert.equal(isDay("../../etc"), false);
});

test("feeds have unique keys and can be filtered", () => {
  assert.equal(new Set(FEEDS.map((f) => f.key)).size, FEEDS.length);
  assert.ok(selectFeeds("basketball").length > 1);
  assert.equal(selectFeeds("basketball-nba").length, 1);
  assert.equal(selectFeeds("all").length, FEEDS.length);
  const defaults = selectFeeds(undefined);
  assert.ok(new Set(defaults.map((f) => f.sport)).size >= 10);
  for (const sport of ["football", "cricket", "tennis", "basketball"]) assert.ok(defaults.some((f) => f.sport === sport));
  assert.throws(() => selectFeeds("quidditch"), /quidditch/);
});
