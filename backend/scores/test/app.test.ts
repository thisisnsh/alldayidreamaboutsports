import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, test } from "node:test";
import { bucketFromEnv, folderPut, signedPut, type Item } from "../src/app/bucket.ts";
import { Catalog, playerCode, readEntries } from "../src/app/catalog.ts";
import { toAppMatch, type AppMatch } from "../src/app/convert.ts";
import { DetailReader, readBatters, readPlays, type Details } from "../src/app/details.ts";
import { innings, seconds } from "../src/app/facts.ts";
import { parseDetails, parseMinute, varDetail } from "../src/app/football-details.ts";
import { leagueId, teamId, tournamentId } from "../src/app/ids.ts";
import { LEAGUES } from "../src/app/leagues.ts";
import { Logos } from "../src/app/logos.ts";
import { MomentLog } from "../src/app/moments.ts";
import { AppPublisher } from "../src/app/publisher.ts";
import { SPORTS } from "../src/app/sports.ts";
import { sourceDay } from "../src/day.ts";
import { FEEDS } from "../src/feeds.ts";
import { normalize } from "../src/normalize.ts";
import { Store } from "../src/store.ts";
import type { Match } from "../src/types.ts";

const fixture = (name: string) => JSON.parse(readFileSync(new URL(`./fixtures/${name}.json`, import.meta.url), "utf8"));
const feed = (key: string) => FEEDS.find((f) => f.key === key)!;
const everyone = { has: () => true };
const dir = await mkdtemp(join(tmpdir(), "scores-app-"));
after(() => rm(dir, { recursive: true }));

/** A bare match to play forward by hand. */
function game(sport: string, feedKey: string, scores: Array<string | null>, over: Partial<Match> = {}): Match {
  return {
    id: `${sport}:77`, sport, feed: feedKey, league: { id: "46", name: "League" }, tournament: null, event: "", stage: null,
    startsAt: "2026-12-26T12:00:00.000Z", timeConfirmed: true, status: "live", statusText: "", sourceStatus: null, clock: null, period: 1, venue: null, method: null, events: [],
    competitors: scores.map((score, i) => ({
      id: String(i + 1), name: ["Home Town", "Away City"][i] ?? `Player ${i}`, shortName: ["Home", "Away"][i] ?? `P${i}`, abbreviation: ["HOM", "AWY"][i] ?? null, logo: null, members: [],
      homeAway: i ? "away" : "home", score, periods: [], shootoutScore: null, winner: null, position: null,
    })),
    ...over,
  };
}

/** Feeds a match through step by step, the way live scores arrive. */
function follow(start: number) {
  const log = new MomentLog(null);
  return (match: Match, atSeconds: number, details: Details | null = null): AppMatch =>
    toAppMatch(match, { catalog: everyone, log, details: () => details, logo: () => null, now: start + atSeconds * 1000 })!;
}
const T = Date.parse("2026-12-26T12:00:00Z");
const goal = (side: 1 | 2, minute: string, player: string | null = "Saka") => ({ type: "goal" as const, minute, competitorId: String(side), player, shootout: false });
const lines = (m: AppMatch) => m.moments.map((x) => [x.id, x.struck ? "struck" : x.seenAt ? "new" : "old"].join(" "));

test("ids: blocks never collide, and bad ids are refused", () => {
  const all = LEAGUES.map((l) => leagueId(l.sport, l.feed, l.id));
  assert.equal(new Set(all).size, all.length);
  assert.notEqual(teamId("basketball", "basketball-nba", "1"), teamId("american-football", "american-football-nfl", "1"));
  assert.ok(tournamentId("tennis", "tennis", "154") < Number.MAX_SAFE_INTEGER);
  assert.throws(() => teamId("tennis", "tennis", "12-34"));
  assert.throws(() => teamId("chess", "chess", "1"));
});

test("sports: everything the rules can produce is declared", () => {
  for (const sport of SPORTS) {
    assert.equal(new Set(sport.events.map((e) => e.type)).size, sport.events.length, sport.id);
    assert.ok(sport.events.some((e) => e.type === "end" && e.level === 1), sport.id);
  }
  assert.deepEqual(new Set(LEAGUES.map((l) => l.sport)), new Set(SPORTS.map((s) => s.id)));
});

test("football: a goal is announced once, gains its scorer, and can be taken back", () => {
  const see = follow(T);
  const at = (scores: string[], events: Match["events"], clock: string) => game("football", "football", scores, { events, clock });
  assert.deepEqual(lines(see({ ...at(["0", "0"], [], ""), status: "scheduled" }, -60)), []);
  assert.deepEqual(lines(see(at(["0", "0"], [], "1'"), 10)), ["start new"]);
  // The score is ahead of the scorer: wait, then say it anyway.
  assert.deepEqual(lines(see(at(["1", "0"], [], "9'"), 20)), ["start new"]);
  const unnamed = see(at(["1", "0"], [], "10'"), 50);
  assert.deepEqual(lines(unnamed), ["start new", "goal:0:1 new"]);
  assert.equal(unnamed.moments[1]!.detail, null);
  const named = see(at(["1", "0"], [goal(1, "9'")], "10'"), 60);
  assert.equal(named.moments[1]!.seenAt, unnamed.moments[1]!.seenAt);
  assert.deepEqual([named.moments[1]!.detail, named.moments[1]!.at, named.moments[1]!.score], ["Saka", "9′", "1–0"]);
  // One bad reply is not a VAR decision.
  assert.deepEqual(lines(see(at(["0", "0"], [], "11'"), 70)), ["start new", "goal:0:1 new"]);
  assert.deepEqual(lines(see(at(["1", "0"], [goal(1, "9'")], "11'"), 80)), ["start new", "goal:0:1 new"]);
  see(at(["0", "0"], [], "12'"), 90);
  const taken = see(at(["0", "0"], [], "12'"), 110);
  assert.deepEqual(lines(taken), ["start new", "goal:0:1 struck", "undone:goal:0:1 new"]);
  assert.equal(taken.moments[2]!.title, "Goal disallowed");
  // The next goal is a new one, not the old one back.
  assert.deepEqual(lines(see(at(["1", "0"], [goal(1, "20'", "Rice")], "20'"), 600 - 1)).at(-1), "goal:0:1#2 old");
});

test("football: joining late, or after a long gap, announces nothing that was missed", () => {
  const see = follow(T);
  const late = game("football", "football", ["2", "1"], { events: [goal(1, "5'")], clock: "60'", period: 2 });
  see(late, 0);
  assert.ok(see(late, 60).moments.every((m) => m.seenAt === 0));
  const next = see({ ...late, events: [goal(1, "5'"), goal(1, "61'")], competitors: late.competitors.map((c, i) => ({ ...c, score: i ? "1" : "3" })) }, 90);
  assert.equal(next.moments.filter((m) => m.seenAt > 0).length, 0, "a second listed goal may be one of the two we missed");
  const four = see({ ...late, events: [goal(1, "5'"), goal(1, "61'")], competitors: late.competitors.map((c, i) => ({ ...c, score: i ? "1" : "3" })) }, 120);
  assert.equal(four.moments.filter((m) => m.seenAt > 0).length, 1, "but the score going up is news");
  const gap = see({ ...late, status: "finished", events: [goal(1, "5'"), goal(1, "61'")] }, 1200);
  assert.equal(gap.moments.find((m) => m.type === "end")!.seenAt, 0);
});

test("football: a real match with substitutions and VAR", () => {
  const data = fixture("football-details");
  const match = normalize(feed("football"), data.scoreboard, "2026-12-20").matches[0]!;
  const app = follow(T)(match, 0, { football: parseDetails(data.details, match) });
  assert.deepEqual([app.status, app.statusText, app.league], ["finished", "FT", "Premier League"]);
  const goals = app.moments.filter((m) => m.type === "goal");
  assert.equal(goals.length, Number(app.sides[0]!.score) + Number(app.sides[1]!.score));
  assert.equal(goals.at(-1)!.score, `${app.sides[0]!.score}–${app.sides[1]!.score}`);
  assert.ok(app.moments.some((m) => m.type === "sub" && m.detail === "Jack Grealish on, Tyler Dibling off"));
  assert.deepEqual([app.moments[0]!.id, app.moments.at(-1)!.id], ["start", "end"]);
  assert.deepEqual(parseMinute("90'+7'"), { minute: 90, extra: 7 });
  assert.equal(varDetail("VAR Decision: No Penalty Manchester City."), "Penalty cancelled");
  assert.equal(varDetail("VAR Decision: No Goal Freiburg 1-1 Stuttgart."), null);
});

test("football: extra time and penalties", () => {
  const kick = { type: "penalty" as const, minute: "120'", competitorId: "2", player: "Eze", shootout: true };
  const match = game("football", "football", ["1", "1"], { status: "finished", period: 5, events: [goal(1, "5'"), goal(2, "90'+3'"), kick] });
  match.competitors[0]!.shootoutScore = 3; match.competitors[1]!.shootoutScore = 4; match.competitors[1]!.winner = true;
  const app = follow(T)(match, 0);
  assert.deepEqual(app.moments.map((m) => m.type), ["start", "goal", "half", "goal", "overtime", "shootout", "kick", "end"]);
  assert.deepEqual([app.statusText, app.sides[0]!.detail, app.sides[1]!.won, app.moments.at(-1)!.detail], ["Pens", "3 pens", true, "Away win 3–4 on penalties"]);
});

test("american football, hockey and baseball: real scoring plays", () => {
  const details = fixture("details");
  const read = (key: string, sport: string) => {
    const teams = details[key].header.competitions[0].competitors.toSorted((a: any) => (a.homeAway === "home" ? -1 : 1));
    const match = game(sport, sport, teams.map((t: any) => t.score));
    match.competitors.forEach((c, i) => { c.id = teams[i].id; });
    return readPlays(details[key], match);
  };
  const nfl = read("nfl", "american-football");
  assert.deepEqual(nfl.map((p) => p.type), Array(5).fill("touchdown"));
  assert.deepEqual([nfl[0]!.text, nfl[0]!.scores], ["Jordan Love 12 Yd Rush", [7, 0]]);
  assert.deepEqual(read("nhl", "hockey").map((p) => p.text), ["Pius Suter", "Jake Guentzel"]);
  const mlb = read("mlb", "baseball");
  assert.deepEqual([mlb.length, mlb.filter((p) => p.type === "homerun").length, mlb.at(-1)!.scores], [7, 1, [2, 7]]);
});

test("american football: a touchdown whose details never come is still announced", () => {
  const see = follow(T);
  const at = (scores: string[], clock = "9:00") => game("american-football", "american-football-nfl", scores, { clock });
  see({ ...at(["0", "0"]), status: "scheduled" }, -30);
  see(at(["0", "0"]), 0);
  assert.equal(see(at(["6", "0"]), 10).moments.length, 1);
  const guessed = see(at(["6", "0"]), 40).moments.at(-1)!;
  assert.deepEqual([guessed.id, guessed.title], ["play:0:1", "Touchdown"]);
  const plays = [{ side: 0 as const, type: "touchdown", title: "Touchdown", text: "Love 12 Yd Rush", scores: [7, 0] as [number, number], period: 1, clock: "9:10" }];
  const named = see(at(["7", "0"]), 60, { plays }).moments;
  assert.equal(named.length, 2);
  assert.deepEqual([named[1]!.detail, named[1]!.seenAt], ["Love 12 Yd Rush", guessed.seenAt]);
});

test("basketball: quarters, half-time, a close finish and overtime", () => {
  const see = follow(T);
  const at = (scores: string[], over: Partial<Match>) => {
    const match = game("basketball", "basketball-nba", scores, over);
    match.competitors.forEach((c) => { c.periods = ["25", "25", "25", "25"].slice(0, over.period!); });
    return match;
  };
  see({ ...at(["0", "0"], { period: 1 }), status: "scheduled" }, -10);
  assert.equal(see(at(["50", "50"], { period: 2, status: "break" }), 0).moments.at(-1)!.title, "Half-time");
  assert.equal(see(at(["90", "70"], { period: 4, clock: "4:00" }), 10).moments.some((m) => m.type === "clutch"), false);
  const close = see(at(["90", "87"], { period: 4, clock: "3:12" }), 20);
  assert.deepEqual([close.moments.at(-1)!.type, close.statusText], ["clutch", "Q4 3:12"]);
  const extra = see(at(["100", "100"], { period: 5, clock: "5:00" }), 30);
  assert.deepEqual([extra.moments.at(-1)!.title, extra.statusText], ["Overtime", "OT 5:00"]);
  assert.equal(seconds("42.1"), 42);
});

test("cricket: wickets, innings, milestones and stumps", () => {
  const see = follow(T);
  const at = (a: string, b: string, over: Partial<Match> = {}) => game("cricket", "cricket", [a, b], { statusText: "India chose to bat", ...over });
  const bat = (name: string, runs: number, out: boolean) => ({ innings: 1, team: "Home", name, runs, out });
  see({ ...at("", ""), status: "scheduled" }, -10);
  assert.deepEqual(lines(see(at("40/0 (6 ov)", ""), 0, { batters: [bat("Gill", 30, false)], justOut: [] })), ["start new"]);
  const out = see(at("52/1 (8 ov)", ""), 30, { batters: [bat("Gill", 33, true), bat("Kohli", 5, false)], justOut: ["Gill 33"] }).moments.at(-1)!;
  assert.deepEqual([out.type, out.detail, out.score, out.side], ["wicket", "Gill 33", "52/1", 0]);
  const hundred = see(at("210/1 (30 ov)", ""), 60, { batters: [bat("Kohli", 101, false)] }).moments;
  assert.deepEqual(hundred.filter((m) => m.seenAt).slice(-1).map((m) => [m.type, m.detail]), [["hundred", "Kohli 101"]]);
  const chase = see(at("260/7", "10/0 (2/50 ov, target 261)", { period: 2 }), 90).moments.at(-1)!;
  assert.deepEqual([chase.type, chase.detail, chase.score], ["innings", "Away need 261", "260/7"]);
  const stumps = see(at("260/7", "80/2 (20 ov)", { status: "break", sourceStatus: "Stumps", statusText: "Day 1: Stumps" }), 120);
  assert.equal(stumps.statusText, "Stumps");
  assert.ok(stumps.moments.some((m) => m.title === "Stumps"));
  assert.deepEqual(innings("250 & 126/7d (40.1 ov, target 200)"), [{ runs: 250, wickets: 10, allOut: true, declared: false }, { runs: 126, wickets: 7, allOut: false, declared: true }]);
  assert.ok(readBatters(fixture("details").cricket).some((b) => b.name === "Marsh" && b.runs === 44 && b.out));
});

test("tennis: sets, a tiebreak, and followers of a pair or a tournament", () => {
  const see = follow(T);
  const at = (a: string[], b: string[], scores: string[], over: Partial<Match> = {}) => {
    const match = game("tennis", "tennis", scores, { tournament: { id: "154", name: "Australian Open" }, stage: "Men's Singles · Final", ...over });
    match.competitors[0]!.periods = a; match.competitors[1]!.periods = b;
    return match;
  };
  see({ ...at([], [], ["0", "0"]), status: "scheduled" }, -10);
  assert.equal(see(at(["6"], ["6"], ["0", "0"]), 0).moments.at(-1)!.type, "tiebreak");
  const set = see(at(["7(7)", "1"], ["6(3)", "0"], ["1", "0"]), 10);
  assert.deepEqual([set.moments.at(-1)!.title, set.moments.at(-1)!.detail, set.statusText, set.league], ["Set 1", "7–6", "Set 2", "Australian Open"]);
  const last = at(["7(7)", "6"], ["6(3)", "2"], ["2", "0"], { status: "finished", statusText: "Final" });
  last.competitors[0]!.winner = true;
  const end = see(last, 20).moments;
  assert.equal(end.find((m) => m.id === "set:2")!.seenAt, 0, "the result already says it");
  assert.equal(end.at(-1)!.detail, "Home wins · 7–6 6–2");
  assert.deepEqual(set.followLight, [tournamentId("tennis", "tennis", "154")]);
  const pair = at([], [], ["0", "0"], { stage: "Men's Doubles · Final" });
  pair.competitors[0]!.id = "11-22"; pair.competitors[0]!.members = ["11", "22"];
  const doubles = follow(T)(pair, 0);
  assert.deepEqual([doubles.sides[0]!.follow, doubles.followLight], [[teamId("tennis", "tennis", "11"), teamId("tennis", "tennis", "22")], []]);
});

test("rugby league: a real match, with running scores that add up", () => {
  const match = normalize(feed("rugby-league-nrl"), fixture("nrl"), "2026-10-04").matches[0]!;
  const app = follow(T)(match, 0);
  assert.equal(app.moments.filter((m) => m.type === "try").length, 6);
  assert.equal(app.moments.findLast((m) => m.score && m.type !== "end")!.score, "19–18");
});

test("racing and golf: a new leader has to last, and the result names the podium", () => {
  const see = follow(T);
  const at = (order: number[], over: Partial<Match> = {}) => {
    const match = game("racing", "racing-f1", [null, null, null], { event: "Monaco Grand Prix", stage: "Race", period: 5, ...over });
    match.competitors.forEach((c, i) => { c.position = order[i]!; });
    return match;
  };
  see({ ...at([1, 2, 3]), status: "scheduled" }, -10);
  see(at([1, 2, 3]), 0);
  see(at([2, 1, 3]), 10);
  assert.equal(see(at([1, 2, 3]), 40).moments.length, 1, "a pit stop");
  see(at([2, 1, 3]), 50);
  assert.equal(see(at([2, 1, 3], { period: 9 }), 120).moments.at(-1)!.detail, "Away City");
  const end = see(at([2, 1, 3], { status: "finished" }), 130);
  assert.deepEqual([end.moments.at(-1)!.title, end.moments.at(-1)!.detail, end.layout, end.title], ["Race result", "1 Away · 2 Home · 3 P2", "field", "Monaco Grand Prix"]);
  assert.equal(end.sides.find((s) => s.won)!.name, "Away");
});

test("mma: rounds, and how the fight was won", () => {
  const see = follow(T);
  see(game("mma", "mma", [null, null], { status: "scheduled", event: "UFC 335" }), -10);
  assert.equal(see(game("mma", "mma", [null, null], { period: 2 }), 0).moments.at(-1)!.title, "End of round 1");
  const over = game("mma", "mma", [null, null], { status: "finished", period: 2, method: "KO/TKO" });
  over.competitors[1]!.winner = true; over.competitors[0]!.winner = false;
  const app = see(over, 10);
  assert.deepEqual([app.moments.at(-1)!.detail, app.sides.map((s) => s.score), app.note], ["Away wins · KO/TKO · Round 2", ["L", "W"], "KO/TKO · Round 2"]);
});

test("postponed is news only if we saw the match planned", () => {
  const off = game("hockey", "hockey-nhl", [null, null], { status: "postponed" });
  assert.equal(follow(T)(off, 0).status, "off");
  const see = follow(T);
  see({ ...off, status: "scheduled" }, 0);
  assert.ok(see(off, 60).moments[0]!.seenAt > 0);
});

test("a match nobody can follow is not published", () => {
  const context = { catalog: { has: () => false }, log: new MomentLog(null), details: () => null, logo: () => null, now: T };
  assert.equal(toAppMatch(game("football", "football", ["0", "0"]), context), null);
});

test("moments survive a restart", () => {
  const path = join(dir, "moments.json");
  const look = { id: "x", started: false, finished: false, scores: [], hasDetails: false, undone: null };
  const first = new MomentLog(path);
  first.record(look, () => [], T);
  const seen = first.record({ ...look, started: true }, () => [{ key: "start", type: "start", title: "Start" }], T + 1000);
  first.save(T, true);
  assert.deepEqual(new MomentLog(path).record({ ...look, started: true }, () => [{ key: "start", type: "start", title: "Start" }], T + 5000), seen);
});

test("details: asked for when the score changes, and not again once they add up", () => {
  const reader = new DetailReader();
  const match = game("hockey", "hockey-nhl", ["0", "0"]);
  match.competitors[0]!.id = "20"; match.competitors[1]!.id = "19";
  assert.equal(reader.tasks([match]).length, 0);
  match.competitors[1]!.score = "1";
  const [task] = reader.tasks([match]);
  task!.failed();
  assert.equal(reader.tasks([match]).length, 1);
  const nhl = structuredClone(fixture("details").nhl);
  match.competitors.forEach((c, i) => { c.id = nhl.header.competitions[0].competitors.find((x: any) => x.homeAway === (i ? "away" : "home")).id; });
  reader.tasks([match])[0]!.handle(nhl);
  assert.equal(reader.tasks([match]).length, 0);
  match.competitors[1]!.score = "9";
  for (let i = 0; i < 5; i++) reader.tasks([match])[0]!.failed();
  assert.equal(reader.tasks([match]).length, 0, "gives up");
  assert.equal(reader.get(match)!.plays!.length, 2, "and keeps what it had");
});

test("catalog: reads team lists, remembers them, and learns teams from matches", () => {
  const path = join(dir, "catalog.json");
  const catalog = new Catalog(path);
  assert.ok(catalog.missing().length > 20);
  const nba = LEAGUES.find((l) => l.name === "NBA")!;
  const body = { sports: [{ leagues: [{ teams: [1, 2].map((id) => ({ team: { id: String(id), displayName: `Team ${id}`, abbreviation: `T${id}`, logos: [{ href: "https://images.example.com/i/teamlogos/nba/500/x.png" }] } })) }] }] };
  assert.throws(() => readEntries(nba, { sports: [] }));
  catalog.tasks().find((t) => t.key === "teams/basketball/nba")!.handle(body);
  assert.ok(catalog.has(teamId("basketball", "basketball-nba", "1")));
  assert.ok(!catalog.tasks().some((t) => t.key === "teams/basketball/nba"));
  const bbl = game("cricket", "cricket", ["", ""], { league: { id: "8044", name: "Big Bash League" } });
  catalog.learn([bbl]);
  const again = new Catalog(path);
  assert.ok(again.has(teamId("cricket", "cricket", "2")));
  assert.ok(!again.missing().includes("basketball/nba"));
  const built = again.build(() => null);
  assert.equal(JSON.stringify(built).includes("images.example.com"), false);
  assert.ok(built.sports.find((s) => s.id === "racing")!.leagues[0]!.teams.length === 1);
  assert.equal(playerCode("Félix Auger-Aliassime"), "AUG");
});

test("logos: copied once, and never named by their original address", async () => {
  const sent: Item[] = [];
  const png = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 1]);
  let asked = "";
  const logos = new Logos(join(dir, "logos.json"), "https://scores.example/", async (item) => { sent.push(item); }, (async (url: string) => { asked = url; return new Response(png); }) as unknown as typeof fetch);
  const source = "https://images.example.com/i/teamlogos/nba/500/scoreboard/gs.png";
  assert.equal(logos.url(source), null);
  assert.equal(logos.url("https://evil.example/i/x.png"), null);
  await logos.tick();
  assert.match(asked, /img=\/i\/teamlogos\/nba\/500\/gs\.png/);
  assert.match(logos.url(source)!, /^https:\/\/scores\.example\/logos\/[0-9a-f]{16}\.png$/);
  assert.equal(logos.url(source), logos.url("https://images.example.com/combiner/i?img=/i/teamlogos/nba/500/gs.png"));
  assert.deepEqual([sent.length, sent[0]!.type, logos.waiting], [1, "image/png", 0]);
});

test("publisher: writes on change, repeats while live, and goes quiet when scores are old", async () => {
  const now = Date.now();
  const store = new Store(join(dir, "store"));
  const nba = feed("basketball-nba");
  const live = game("basketball", "basketball-nba", ["10", "8"], { startsAt: new Date(now - 600_000).toISOString(), clock: "5:00" });
  await store.put(nba, sourceDay(now), [live]);
  const catalog = new Catalog(null as unknown as string);
  Object.assign(catalog, { save: () => {}, has: () => true });
  let fresh = true, broken = false;
  const sent: string[] = [];
  const publisher = new AppPublisher({ store, feeds: [nba], catalog, moments: new MomentLog(null), logos: new Logos(null, "https://x.example", async () => {}), fresh: () => fresh, now,
    put: async (item) => { if (broken) throw new Error("HTTP 500"); sent.push(item.key); } });
  await publisher.tick(now);
  const day = new Date(live.startsAt).toISOString().slice(0, 10);
  assert.ok(sent.includes("v2/live/basketball.json") && sent.includes(`v2/days/${day}/basketball.json`));
  assert.ok(!sent.includes("v2/catalog.json"), "not until every league is read");
  sent.length = 0;
  await publisher.tick(now + 20_000);
  assert.deepEqual(sent, []);
  live.competitors[0]!.score = "12";
  await store.put(nba, sourceDay(now), [structuredClone(live)]);
  await publisher.tick(now + 22_000);
  assert.deepEqual(sent, ["v2/live/basketball.json"], "the day file can wait");
  await publisher.tick(now + 83_000);
  assert.equal(sent.length, 2, "a sign of life");
  fresh = false;
  await publisher.tick(now + 200_000);
  assert.equal(sent.length, 2);
  fresh = true; broken = true;
  await publisher.tick(now + 260_000);
  assert.equal(publisher.health(now + 260_000).failures, 1);
  assert.equal(publisher.health(now + 600_000).ok, false);
});

test("bucket: signed upload with its cache time, and settings that are all there or not at all", async () => {
  const target = { endpoint: "https://acct.r2.example", bucket: "scores", accessKeyId: "id", secretAccessKey: "secret" };
  const { url, headers } = signedPut(target, { key: "v2/live/football.json", body: "{}", type: "application/json", cache: "public, max-age=5" }, new Date("2026-12-23T12:00:00Z"));
  assert.equal(url, "https://acct.r2.example/scores/v2/live/football.json");
  assert.match(headers.authorization!, /SignedHeaders=cache-control;content-type;host;x-amz-content-sha256;x-amz-date, Signature=[0-9a-f]{64}$/);
  assert.equal(bucketFromEnv({}), null);
  assert.throws(() => bucketFromEnv({ SCORES_BUCKET: "x" }), /Missing/);
  await folderPut(join(dir, "out"))({ key: "v2/a.json", body: "{}", type: "application/json", cache: "" });
  assert.equal(await readFile(join(dir, "out/v2/a.json"), "utf8"), "{}");
});
