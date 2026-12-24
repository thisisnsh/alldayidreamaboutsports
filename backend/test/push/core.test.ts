import { describe, expect, it, vi } from "vitest";
import { CDN } from "../../src/push/cdn.js";
import { classify } from "../../src/push/apns.js";
import { contentState, registrationSchema, scoreNote, scoreText, summary, topicsFor, topicsForMatch } from "../../src/push/model.js";
import type { Installation, Match, MatchRecord } from "../../src/push/model.js";
import { deliveries, matters, observe } from "../../src/push/planner.js";
import { goal, match, moment, now, record, seconds, subscriber } from "./fixtures.js";

function plan(previous: MatchRecord | undefined, next: Match, subs: Installation[] = [subscriber()], at = now) {
  const result = observe(previous, next, Math.floor(at / 1000), at);
  return result && { ...result, sent: matters(result.change, previous) ? deliveries(result.change, subs) : [] };
}
const alerts = (previous: MatchRecord | undefined, next: Match, subs?: Installation[]) =>
  plan(previous, next, subs)!.sent.filter(d => d.kind === "alert");

describe("delivery policy", () => {
  it("takes note of what already happened without announcing it", () => {
    const result = plan(undefined, goal())!;
    expect(result.sent.map(d => [d.kind, d.priority])).toEqual([["liveactivity", 5]]);
    expect(result.record.known).toEqual(["goal:1"]);
  });
  it("sends a full score and a separate goal alert at high priority", () => {
    const { sent } = plan(record(), goal())!;
    expect(sent.map(d => [d.kind, d.priority])).toEqual([["liveactivity", 10], ["alert", 10]]);
    expect(sent[0]!.payload).toMatchObject({ aps: { event: "update", "content-state": { score: "1 – 0", clock: "70′" } } });
    expect(sent[1]!.payload).toMatchObject({ eventType: "football.goal", matchId: 123, momentId: "goal:1",
      aps: { alert: { title: "Goal · Home Town", subtitle: "HOM 1 – 0 AWY", body: "70′ · Scorer" } } });
    expect(sent[0]!.collapseId).not.toBe(sent[1]!.collapseId);
  });
  it("tells each moment once, even if it drops out of the file and comes back", () => {
    const first = plan(record(), goal())!;
    const gone = plan(first.record, match(), [subscriber()], now + 5000)!;
    expect(plan(gone.record, goal(), [subscriber()], now + 10_000)!.sent.some(d => d.kind === "alert")).toBe(false);
  });
  it("does not send every clock tick; sends a low priority freshness heartbeat", () => {
    const next = match({ statusText: "71′" });
    expect(plan(record(), next)!.sent).toEqual([]);
    expect(plan(record(match(), { heartbeatAt: now - 60_000 }), next)!.sent.map(d => d.priority)).toEqual([5]);
    expect(matters(observe(record(), match(), seconds, now)!.change, record())).toBe(false);
  });
  it("leaves out old and withdrawn moments", () => {
    expect(alerts(record(), match({ moments: [moment({ seenAt: seconds - 301 })] }))).toEqual([]);
    expect(alerts(record(), match({ moments: [moment({ seenAt: 0 })] }))).toEqual([]);
    expect(alerts(record(), match({ moments: [moment({ struck: true })] }))).toEqual([]);
    expect(alerts(record(), match({ moments: Array.from({ length: 50 }, (_, i) => moment({ id: `g${i}` })) }))).toHaveLength(10);
  });
  it("announces a goal, then that it was taken back", () => {
    const first = plan(record(), goal())!;
    const undone = match({ moments: [moment({ struck: true }), moment({ id: "undone:1", type: "undone", title: "Goal disallowed", detail: null })] });
    const second = plan(first.record, undone, [subscriber()], now + 5000)!.sent.filter(d => d.kind === "alert");
    expect(second.map(d => d.payload.eventType)).toEqual(["football.undone"]);
  });
  it("ends finished activities and preserves the final score", () => {
    const m = goal(); m.status = "finished"; m.statusText = "FT";
    expect(plan(record(), m)!.sent[0]!.payload).toMatchObject({ aps: { event: "end", "dismissal-date": seconds + 3600,
      "content-state": { finished: true, clock: "FT", score: "1 – 0" } } });
  });
  it("respects disabled alerts, event preferences, expiry and what's followed", () => {
    for (const sub of [{ alertsEnabled: false }, { eventTypes: [] }, { eventTypes: ["hockey.goal"] }, { teamIds: [99] }, { expiresAt: now - 1 }]) {
      expect(alerts(record(), goal(), [subscriber(sub)])).toEqual([]);
    }
  });
  it("sends everything to a competition's followers, or only results where that's the deal", () => {
    const ended = [moment(), moment({ id: "end", type: "end", title: "Full-time", side: null })];
    const follower = subscriber({ teamIds: [900] });
    expect(alerts(record(), match({ follow: [900], moments: ended }), [follower])).toHaveLength(2);
    expect(alerts(record(), match({ followLight: [900], moments: ended }), [follower]).map(d => d.payload.eventType)).toEqual(["football.end"]);
  });
  it("doesn't alert a new subscriber about a previous event", () => {
    expect(alerts(record(), goal(), [subscriber({ updatedAt: now })])).toEqual([]);
  });
  it("refuses steps backwards: status, observation time, and an older file", () => {
    expect(plan(record(), match({ status: "scheduled" }))).toBeNull();
    expect(plan(record(match({ status: "finished" })), match())).toBeNull();
    expect(plan(record(), match(), [], now - 6000)).toBeNull();
    expect(observe(record(), match(), seconds - 6, now)).toBeNull();
  });
  it("uses Swift's reference-date encoding in content state and Unix time in APNs metadata", () => {
    expect(contentState(match(), seconds).updatedAt + 978307200).toBe(seconds);
    expect((plan(undefined, match())!.sent[0]!.payload.aps as Record<string, unknown>).timestamp).toBe(seconds);
  });
});

describe("wording", () => {
  const sides = (a: Record<string, unknown>, b: Record<string, unknown>) =>
    match().sides.map((s, i) => ({ ...s, ...(i ? b : a) }));
  it("reads right for sports that don't count in single numbers", () => {
    const cricket = match({ sport: "cricket", sides: sides({ score: "287" }, { score: "246/5", detail: "43.0/50 ov" }) });
    expect(scoreText(cricket)).toBe("287 – 246/5");
    expect(scoreNote(cricket)).toBe("AWY 43.0/50 ov");
    expect(summary(cricket, moment({ type: "wicket", score: "246/5" }))).toBe("HOM 287 · AWY 246/5");
    expect(scoreText(match({ sides: sides({ score: "20/1" }, { score: null }) }))).toBe("20/1 v");
    expect(scoreNote(match({ note: "India need 42 runs" }))).toBe("India need 42 runs");
  });
  it("shows a race by its leaders", () => {
    const race = match({ sport: "racing", layout: "field", title: "British Grand Prix", stage: "Race", follow: [900],
      sides: ["VER", "NOR", "LEC", "PIA"].map((short, i) => ({ name: short, short, score: null, position: i + 1, follow: [] })) });
    expect(scoreText(race)).toBe("VER");
    expect(scoreNote(race)).toBe("1 VER  2 NOR  3 LEC");
    expect(summary(race, moment())).toBe("British Grand Prix · Race");
    expect(topicsForMatch(race)).toEqual(["match:123", "team:900"]);
  });
});

describe("input and network boundaries", () => {
  const origin = "https://scores.alldayidreamaboutsports.com";
  const cdnWith = (respond: () => Response) => { const fetcher = vi.fn(async () => respond()); return { fetcher, cdn: new CDN(origin, fetcher as typeof fetch) }; };
  const file = (matches: unknown[]) => new Response(JSON.stringify({ version: 2, updatedAt: seconds, matches }));

  it("requires correct tokens, event names and sizes", () => {
    const { id, topics, updatedAt, expiresAt, ...registration } = subscriber();
    expect(registrationSchema.safeParse(registration).success).toBe(true);
    expect(registrationSchema.safeParse({ ...registration, deviceToken: "bad" }).success).toBe(false);
    expect(registrationSchema.safeParse({ ...registration, eventTypes: ["GOAL"] }).success).toBe(false);
    expect(registrationSchema.safeParse({ ...registration, teamIds: Array.from({ length: 1001 }, (_, i) => i + 1) }).success).toBe(false);
    expect(topicsFor({ ...registration, alertsEnabled: false })).toEqual(["match:123"]);
  });
  it("never asks the database about more topics than one query takes", () => {
    expect(topicsForMatch(match({ follow: Array.from({ length: 60 }, (_, i) => i + 1) }))).toHaveLength(30);
  });
  it("reads one file per sport without cache busting, and leaves out what makes no sense", async () => {
    const { cdn, fetcher } = cdnWith(() => file([match(), { ...match(), id: -1 }, { ...match(), id: 5, sport: "golf" }]));
    expect((await cdn.live("football"))!.matches.map(m => m.id)).toEqual([123]);
    expect(fetcher.mock.calls[0]).toMatchObject([`${origin}/v2/live/football.json`, { redirect: "error" }]);
    await expect(cdn.live("../secrets")).rejects.toThrow();
  });
  it("keeps the last list of sports when the catalog can't be read", async () => {
    let up = true;
    const { cdn, fetcher } = cdnWith(() => up ? new Response(JSON.stringify({ version: 2, sports: [{ id: "football" }, { id: "golf" }] })) : new Response(null, { status: 503 }));
    expect(await cdn.sports(now)).toEqual(["football", "golf"]);
    expect(await cdn.sports(now + 1000)).toHaveLength(2);
    expect(fetcher).toHaveBeenCalledTimes(1);
    up = false;
    expect(await cdn.sports(now + 3_600_001)).toHaveLength(2);
  });
  it("bounds chunked CDN bodies", async () => {
    await expect(cdnWith(() => new Response("x".repeat(8_000_001))).cdn.live("football")).rejects.toThrow("too large");
  });
  it("treats a missing file as missing, not as no matches", async () => {
    expect(await cdnWith(() => new Response(null, { status: 404 })).cdn.live("football")).toBeNull();
  });
  it.each([
    [200, undefined, "ok"], [410, "Unregistered", "invalid-token"], [400, "BadDeviceToken", "invalid-token"],
    [429, undefined, "retry"], [500, undefined, "retry"], [0, undefined, "retry"],
    [403, "ExpiredProviderToken", "retry"], [403, "InvalidProviderToken", "permanent"], [413, undefined, "permanent"],
  ])("classifies APNs %s/%s", (status, reason, expected) => { expect(classify({ status, reason })).toBe(expected); });
});
