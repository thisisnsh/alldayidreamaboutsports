import assert from "node:assert/strict";
import { mkdtemp, mkdir, readFile, readdir, rm } from "node:fs/promises";
import type { AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, test } from "node:test";
import { sourceDay } from "../src/day.ts";
import { FEEDS } from "../src/feeds.ts";
import { Heartbeat } from "../src/heartbeat.ts";
import { Collector } from "../src/collector.ts";
import { createApi } from "../src/server.ts";
import { fetchFeed, Throttled } from "../src/source.ts";
import { Budget } from "../src/state.ts";
import { Store } from "../src/store.ts";
import type { Match, Status } from "../src/types.ts";

const nba = FEEDS.find((f) => f.key === "basketball-nba")!;
const dir = await mkdtemp(join(tmpdir(), "scores-"));
after(() => rm(dir, { recursive: true }));

const match = (id: string, status: Status, score = "1"): Match => ({
  id: `basketball:${id}`, sport: "basketball", feed: "basketball-nba", league: { id: "46", name: "NBA" }, tournament: null, event: "A at B", stage: null,
  startsAt: "2026-12-22T20:00:00.000Z", timeConfirmed: true, status, statusText: status, sourceStatus: null, clock: null, period: 1, venue: null, method: null,
  competitors: [{ id: "1", name: "Boston Celtics", shortName: "Celtics", abbreviation: "BOS", logo: null, homeAway: "home", members: [], score, periods: [], shootoutScore: null, winner: null, position: null }],
  events: [],
});

test("store: writes the day file, and a restart can read it back", async () => {
  const path = join(dir, "a");
  await new Store(path).put(nba, "2026-12-22", [match("1", "finished", "99")]);
  const file = JSON.parse(await readFile(join(path, "2026-12-22", "basketball-nba.json"), "utf8"));
  assert.equal(file.matches[0].competitors[0].score, "99");
  assert.equal((await new Store(path).day("2026-12-22")).length, 1);
  await assert.rejects(new Store(path).day("../a"));
});

test("store: a live match that vanishes is held briefly, then dropped", async () => {
  const store = new Store(join(dir, "b"));
  await store.put(nba, "2026-12-22", [match("1", "live"), match("2", "scheduled")], 0);
  assert.deepEqual((await store.put(nba, "2026-12-22", [], 60_000)).map((m) => m.id), ["basketball:1"]);
  assert.deepEqual(await store.put(nba, "2026-12-22", [], 6 * 60_000), []);
});

test("store: eviction removes only old day folders", async () => {
  const path = join(dir, "c");
  for (const name of ["2026-01-01", "2026-12-20", "notes"]) await mkdir(join(path, name), { recursive: true });
  await new Store(path).evict([], "2026-12-01");
  assert.deepEqual((await readdir(path)).sort(), ["2026-12-20", "notes"]);
});

test("source: 429 and 403 are throttling, 500 is not", async () => {
  const reply = (status: number, headers = {}) => (async () => new Response("", { status, headers })) as typeof fetch;
  await assert.rejects(fetchFeed(nba, "2026-12-22", reply(429, { "retry-after": "120" })),
    (e) => e instanceof Throttled && e.retryAfterMs === 120_000);
  await assert.rejects(fetchFeed(nba, "2026-12-22", reply(403)), Throttled);
  await assert.rejects(fetchFeed(nba, "2026-12-22", reply(500)), (e) => !(e instanceof Throttled));
});

const until = async (check: () => boolean) => {
  for (let i = 0; i < 200 && !check(); i++) await new Promise((r) => setTimeout(r, 10));
  assert.ok(check(), "timed out");
};

test("collector: one throttled reply stops every feed and shows in health", async () => {
  let calls = 0;
  const fetchImpl = (async () => { calls++; return new Response("", { status: 429 }); }) as typeof fetch;
  const collector = new Collector(FEEDS, new Store(join(dir, "d")), { fetchImpl, concurrency: 1, gapMs: 0 });
  collector.start();
  await until(() => collector.health().throttledUntil !== null);
  await new Promise((r) => setTimeout(r, 200));
  collector.stop();
  assert.equal(calls, 1);
  assert.equal(collector.health().ok, false);
});

test("collector: an error page keeps the scores already held", async () => {
  const store = new Store(join(dir, "e"));
  const today = sourceDay(Date.now());
  await store.put(nba, today, [match("1", "live")]);
  const fetchImpl = (async () => new Response("<html>", { status: 200 })) as typeof fetch;
  const collector = new Collector([nba], store, { fetchImpl, gapMs: 0 });
  collector.start();
  await until(() => collector.loaded());
  collector.stop();
  assert.equal(store.get(today, nba.key).length, 1);
  assert.equal(collector.health().failing.length, 3);
});

const empty = () => (async () => new Response('{"events":[]}')) as typeof fetch;

test("restart: a crash loop does not fetch again, and a pause is remembered", async () => {
  const path = join(dir, "g"), statePath = join(path, "state.json");
  const run = async (fetchImpl: typeof fetch, done: (s: Collector) => boolean) => {
    let calls = 0;
    const counted = ((...args: Parameters<typeof fetch>) => { calls++; return fetchImpl(...args); }) as typeof fetch;
    const collector = new Collector([nba], new Store(path), { fetchImpl: counted, statePath, gapMs: 0 });
    collector.start();
    await until(() => done(collector));
    await new Promise((r) => setTimeout(r, 150));
    collector.stop();
    return { calls, health: collector.health() };
  };
  assert.equal((await run(empty(), (s) => s.loaded())).calls, 3);
  const again = await run(empty(), (s) => s.loaded());
  assert.equal(again.calls, 0);
  assert.equal(again.health.ok, true);
  assert.equal(again.health.requestsLastHour, 3);

  await rm(join(path, sourceDay(Date.now())), { recursive: true });
  const refused = (async () => new Response("", { status: 403, headers: { "retry-after": "600" } })) as typeof fetch;
  assert.equal((await run(refused, (s) => s.health().throttledUntil !== null)).calls, 1);
  const paused = await run(empty(), (s) => s.health().throttledUntil !== null);
  assert.equal(paused.calls, 0);
});

test("hourly limit: nothing is sent past it, and health says so", async () => {
  let calls = 0;
  const fetchImpl = (async () => { calls++; return new Response('{"events":[]}'); }) as typeof fetch;
  const collector = new Collector(FEEDS, new Store(join(dir, "h")), { fetchImpl, gapMs: 0, maxPerHour: 5 });
  collector.start();
  await until(() => calls === 5);
  await new Promise((r) => setTimeout(r, 200));
  collector.stop();
  assert.equal(calls, 5);
  assert.equal(collector.health().ok, false);
});

test("heartbeat: pings when healthy, waits out a blip, then reports failure", async () => {
  const sent: string[] = [];
  let ok = true;
  const fetchImpl = (async (url: string) => { sent.push(url); return new Response("OK"); }) as unknown as typeof fetch;
  const heartbeat = new Heartbeat("https://example.test/abc/", () => ok, fetchImpl);
  await heartbeat.beat();
  ok = false;
  await heartbeat.beat();
  assert.deepEqual(sent, ["https://example.test/abc"]);
  await heartbeat.beat();
  ok = true;
  await heartbeat.beat();
  assert.deepEqual(sent.slice(1), ["https://example.test/abc/fail", "https://example.test/abc"]);
  assert.throws(() => new Heartbeat("file:///x", () => true));
});

test("health: valid replies with no football at all are suspicious", async () => {
  const collector = new Collector([FEEDS[0]!], new Store(join(dir, "i")), { fetchImpl: empty(), gapMs: 0 });
  collector.start();
  await until(() => collector.loaded());
  collector.stop();
  assert.equal(collector.health().noFootballAnywhere, true);
  assert.equal(collector.health().ok, false);
});

test("budget: old requests expire, and polling slows near the limit", () => {
  const budget = new Budget(100);
  for (let i = 0; i < 76; i++) budget.spend(0);
  assert.equal(budget.stretch(1000), 2);
  for (let i = 0; i < 15; i++) budget.spend(1000);
  assert.equal(budget.stretch(2000), 4);
  assert.equal(new Budget(100, budget.save()).used(2000), 91);
  assert.equal(budget.used(61 * 60_000), 0);
});

test("api: filters, single match, health and bad input", async () => {
  const store = new Store(join(dir, "f"));
  await store.put(nba, "2026-12-22", [match("1", "live"), match("2", "finished")]);
  const server = createApi(store, () => new Collector([nba], store).health(), [nba]);
  await new Promise<void>((r) => server.listen(0, "127.0.0.1", r));
  const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  const get = async (path: string) => { const r = await fetch(base + path); return [r.status, await r.json() as any] as const; };
  try {
    assert.equal((await get("/live"))[1].matches.length, 1);
    assert.equal((await get("/matches?date=2026-12-22&team=celtics"))[1].matches.length, 2);
    assert.equal((await get("/matches?date=2026-12-22&team=lakers"))[1].matches.length, 0);
    assert.equal((await get("/matches/basketball%3A1"))[1].id, "basketball:1");
    assert.equal((await get("/matches/nope"))[0], 404);
    assert.equal((await get("/matches?date=../x"))[0], 400);
    assert.equal((await get("/matches/%ZZ"))[0], 400);
    assert.equal((await get("/health"))[0], 503);
  } finally { server.close(); server.closeAllConnections(); }
});
