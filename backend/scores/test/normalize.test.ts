import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { FEEDS } from "../src/feeds.ts";
import { mapStatus, normalize } from "../src/normalize.ts";

const feed = (key: string) => FEEDS.find((f) => f.key === key)!;
const fixture = (name: string) => JSON.parse(readFileSync(new URL(`./fixtures/${name}.json`, import.meta.url), "utf8"));

test("football: goals add up to the score, own goals credit the side that benefits", () => {
  const { matches, skipped } = normalize(feed("football"), fixture("football"), "2026-12-19");
  assert.equal(skipped.length, 0);
  assert.equal(matches.length, 3);
  assert.ok(matches.some((m) => m.events.some((e) => e.type === "own_goal")));
  for (const match of matches.filter((m) => m.status === "finished")) {
    assert.notEqual(match.league.name, "Football");
    assert.equal(match.competitors[0]!.homeAway, "home");
    for (const side of match.competitors) {
      const goals = match.events.filter((e) => !e.shootout && ["goal", "penalty", "own_goal"].includes(e.type) && e.competitorId === side.id);
      assert.equal(goals.length, Number(side.score), `${match.event}: ${side.name}`);
    }
  }
});

test("football: a shootout keeps the drawn score and the shootout score apart", () => {
  const { matches } = normalize(feed("football"), fixture("football"), "2026-12-19");
  const match = matches.find((m) => m.competitors.some((c) => c.shootoutScore !== null))!;
  assert.equal(match.competitors.filter((c) => c.winner).length, 1);
});

test("football: a cancelled match has no score", () => {
  const { matches } = normalize(feed("football"), fixture("football"), "2026-12-19");
  const match = matches.find((m) => m.status === "cancelled")!;
  assert.deepEqual(match.competitors.map((c) => c.score), [null, null]);
});

test("basketball: score, quarters and winner", () => {
  const { matches: [match] } = normalize(feed("basketball-nba"), fixture("nba"), "2026-12-22");
  assert.equal(match!.status, "finished");
  assert.deepEqual(match!.competitors.map((c) => [c.abbreviation, c.score, c.winner]), [["WSH", "109", true], ["TOR", "102", false]]);
  assert.equal(match!.competitors[0]!.periods.length, 4);
  assert.equal(match!.competitors[0]!.periods.reduce((sum, p) => sum + Number(p), 0), 109);
});

test("a live game has a clock, a period and no winner yet", () => {
  const { matches: [match] } = normalize(feed("american-football-ncaa"), fixture("american-football-live"), "2026-12-23");
  assert.equal(match!.status, "live");
  assert.equal(match!.clock, "0:52");
  assert.equal(match!.period, 1);
  assert.deepEqual(match!.competitors.map((c) => c.winner), [null, null]);
});

test("tennis: the score is sets won, tiebreaks are kept, other days are dropped", () => {
  const { matches } = normalize(feed("tennis"), fixture("tennis"), "2026-07-05");
  assert.equal(matches.length, 1);
  const djokovic = matches[0]!.competitors.find((c) => c.name === "Novak Djokovic")!;
  assert.equal(djokovic.score, "3");
  assert.deepEqual(djokovic.periods, ["7(8)", "6", "3", "6"]);
  assert.equal(matches[0]!.event, "Wimbledon");
});

test("cricket: wickets, overs and the result text survive", () => {
  const { matches } = normalize(feed("cricket"), fixture("cricket"), "2026-12-22");
  const match = matches.find((m) => m.id === "cricket:1567472")!;
  assert.deepEqual(match.competitors.map((c) => c.score), ["126/7 (18.4/20 ov, target 123)", "122/9"]);
  assert.equal(match.statusText, "Thailand won by 3 wickets (with 8 balls remaining)");
  assert.equal(match.clock, null);
});

test("golf: leaderboard order and round scores", () => {
  const { matches: [match] } = normalize(feed("golf-pga"), fixture("golf"), "2026-12-12");
  assert.deepEqual(match!.competitors.map((c) => c.position), [1, 2, 3]);
  assert.equal(match!.competitors[0]!.score, "-14");
  assert.equal(match!.competitors[0]!.periods.length, 4);
});

test("statuses", () => {
  const cases: Array<[string, string, string]> = [
    ["STATUS_SCHEDULED", "pre", "scheduled"], ["STATUS_IN_PROGRESS", "in", "live"], ["STATUS_FIRST_HALF", "in", "live"],
    ["STATUS_HALFTIME", "in", "break"], ["STATUS_END_PERIOD", "in", "break"], ["STATUS_RAIN_DELAY", "in", "suspended"],
    ["STATUS_FULL_TIME", "post", "finished"], ["STATUS_FINAL_PEN", "post", "finished"], ["STATUS_POSTPONED", "post", "postponed"],
    ["STATUS_CANCELED", "post", "cancelled"], ["STATUS_ABANDONED", "post", "abandoned"],
  ];
  for (const [name, state, expected] of cases) assert.equal(mapStatus({ name, state }), expected, name);
  assert.equal(mapStatus({ description: "Stumps", state: "in" }), "break");
  assert.throws(() => mapStatus({ state: "new" }));
});

test("a changed format throws instead of looking like an empty day", () => {
  assert.throws(() => normalize(feed("football"), { code: 200 }, "2026-12-19"), /no events list/);
  assert.throws(() => normalize(feed("cricket"), { events: [] }, "2026-12-19"), /no sports list/);
  const broken = fixture("nba");
  delete broken.events[0].competitions[0].status.type.state;
  assert.throws(() => normalize(feed("basketball-nba"), broken, "2026-12-22"), /unreadable/);
  assert.deepEqual(normalize(feed("basketball-nba"), { events: [] }, "2026-12-22").matches, []);
});

test("rugby events are tries and kicks, not goals", () => {
  const detail = (text: string) => ({ type: { text }, scoringPlay: true, clock: { displayValue: "10'" }, team: { id: "1" } });
  const body = { events: [{ uid: "s:300~l:8007~e:1", name: "A vs B", season: { slug: "gallagher-premiership" }, competitions: [{
    id: "1", date: "2026-12-20T15:00Z", status: { period: 2, type: { name: "STATUS_FINAL", state: "post" } },
    competitors: [{ id: "1", homeAway: "home", score: "7", team: { displayName: "A" } }, { id: "2", homeAway: "away", score: "0", team: { displayName: "B" } }],
    details: [detail("try"), detail("conversion"), detail("player substituted")],
  }] }] };
  assert.deepEqual(normalize(feed("rugby-union"), body, "2026-12-20").matches[0]!.events.map((e) => e.type), ["try", "conversion"]);
});
