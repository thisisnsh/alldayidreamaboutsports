import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { CatalogService } from "../src/catalog.js";
import { validateEnvironment } from "../src/env.js";
import { FeedProvider } from "../src/providers/feed.js";

const now = Date.parse("2026-12-26T15:00:00Z");
const team = (id: number) => ({
  id, name: `Team ${id}`, goals: 1, yellowCards: 0, redCards: 0,
  yellowCardEvents: [], redCardEvents: [], goalEvents: [{ player: "P", minute: 90, extra: 2 }], subs: [],
});
const match = (fixtureId: number, leagueId: number, kickoffISO: string) => ({
  fixtureId, leagueId, season: 2026, kickoffISO, secondHalfStartISO: null, status: "LIVE", rawStatus: "2H",
  minute: 90, extra: 2, period: "SECOND", running: true, home: team(33), away: team(34), varEvents: [],
});
const feed = (over: object = {}) => ({
  version: 1, generatedAt: "2026-12-26T14:59:30.000Z", from: "2026-12-25", to: "2026-12-27",
  leagues: [{ id: 39, name: "Premier League", logo: "l.png", type: "League", country: "England", season: 2026, scheduled: true, ended: false }],
  teams: [{ id: 33, code: "MUN", name: "Manchester United", country: "England", logo: "t.png", leagueId: 39 }],
  matches: [match(1, 39, "2026-12-26T13:00:00.000Z"), match(2, 140, "2026-12-26T13:00:00.000Z"), match(3, 39, "2026-12-27T13:00:00.000Z")],
  ...over,
});
function provider(body: unknown, clock = () => now) {
  const send = vi.fn(async () => ({ Body: { transformToString: async () => JSON.stringify(body) } }));
  return { source: new FeedProvider({ send } as never, "feed", clock), send };
}

describe("FeedProvider", () => {
  it("filters by league, season and UTC day", async () => {
    const { source } = provider(feed());
    const ids = async (...args: [number, number, string, string]) => (await source.fixturesForRange(...args)).map((m) => m.fixtureId);
    expect(await ids(39, 2026, "2026-12-25", "2026-12-27")).toEqual([1, 3]);
    expect(await ids(39, 2026, "2026-12-26", "2026-12-26")).toEqual([1]);
    expect(await ids(39, 2025, "2026-12-25", "2026-12-27")).toEqual([]);
    expect((await source.fixturesByIds([2, 3])).map((m) => m.fixtureId)).toEqual([2, 3]);
  });

  it("reads once per poll, then again on the next", async () => {
    let clock = now;
    const { source, send } = provider(feed(), () => clock);
    await Promise.all([39, 140, 135].map((id) => source.fixturesForRange(id, 2026, "2026-12-25", "2026-12-27")));
    await source.fixturesByIds([1]);
    expect(send).toHaveBeenCalledTimes(1);
    clock += 5_000;
    await source.fixturesByIds([1]);
    expect(send).toHaveBeenCalledTimes(2);
  });

  it("fails instead of publishing gaps when stale, short of days, or malformed", async () => {
    const range = [39, 2026, "2026-12-25", "2026-12-27"] as const;
    await expect(provider(feed({ generatedAt: "2026-12-26T14:50:00.000Z" })).source.fixturesForRange(...range)).rejects.toThrow(/stale/);
    await expect(provider(feed({ to: "2026-12-26" })).source.fixturesForRange(...range)).rejects.toThrow(/covers/);
    await expect(provider(feed({ version: 2 })).source.fixturesForRange(...range)).rejects.toThrow(/invalid at version/);
    await expect(provider(feed({ matches: [{ ...match(1, 39, "2026-12-26T13:00:00.000Z"), minute: -1 }] })).source.fixturesForRange(...range)).rejects.toThrow(/invalid/);
  });

  it("does not reuse a failed read", async () => {
    const send = vi.fn().mockRejectedValueOnce(new Error("down"))
      .mockResolvedValue({ Body: { transformToString: async () => JSON.stringify(feed()) } });
    const source = new FeedProvider({ send } as never, "feed", () => now);
    await expect(source.fixturesByIds([1])).rejects.toThrow("down");
    await expect(source.fixturesByIds([1])).resolves.toHaveLength(1);
  });

  it("serves the catalog", async () => {
    const { source } = provider(feed());
    expect(await source.leagueInfo(39)).toMatchObject({ season: 2026, scheduled: true });
    expect(await source.teamsForLeague(39)).toHaveLength(1);
    await expect(new CatalogService(source, {} as never).build()).rejects.toThrow(/no league 140/);
  });
});

describe("score source settings", () => {
  beforeEach(() => {
    for (const [key, value] of Object.entries({
      GCP_PROJECT_ID: "p", SERVICE_URL: "https://s.example", SCORES_DOMAIN: "https://c.example",
      R2_ENDPOINT: "https://r2.example", R2_ACCESS_KEY_ID: "a", R2_SECRET_ACCESS_KEY: "b",
      R2_BUCKET_SCORES: "scores", R2_BUCKET_FEED: "feed", SCORE_SOURCE: "", API_FOOTBALL_KEY: "",
    })) vi.stubEnv(key, value);
  });
  afterEach(() => { vi.unstubAllEnvs(); });

  it("needs only what the chosen source uses", () => {
    expect(validateEnvironment).not.toThrow();
    vi.stubEnv("SCORE_SOURCE", "api-football");
    expect(validateEnvironment).toThrow(/API_FOOTBALL_KEY/);
    vi.stubEnv("SCORE_SOURCE", "other");
    expect(validateEnvironment).toThrow(/SCORE_SOURCE/);
  });

  it("refuses to use the public scores bucket as the feed", () => {
    vi.stubEnv("R2_BUCKET_FEED", "scores");
    expect(validateEnvironment).toThrow(/must not be the scores bucket/);
    vi.stubEnv("R2_BUCKET_FEED", "");
    expect(validateEnvironment).toThrow(/R2_BUCKET_FEED/);
  });
});
