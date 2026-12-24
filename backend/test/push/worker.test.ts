import { describe, expect, it, vi } from "vitest";
import { Worker } from "../../src/push/worker.js";
import type { Store } from "../../src/push/store.js";
import type { CDN, LiveFile } from "../../src/push/cdn.js";
import type { Config } from "../../src/push/config.js";
import type { Delivery } from "../../src/push/model.js";
import type { Sender } from "../../src/push/apns.js";
import { match } from "./fixtures.js";

function setup() {
  const store = {
    lease: vi.fn(async () => "lease"), release: vi.fn(async () => {}),
    fanoutPage: vi.fn(async () => false), pending: vi.fn(async () => [] as Delivery[]),
    stillSubscribed: vi.fn(async () => true), complete: vi.fn(async () => {}),
    removeToken: vi.fn(async () => {}), retry: vi.fn(async () => {}), observe: vi.fn(async () => {}),
    hasSubscribers: vi.fn(async (_: { id: number }) => true), hasWork: vi.fn(async () => false),
  };
  const sender = { send: vi.fn<Sender["send"]>(async () => ({ status: 200 })) };
  const cdn = { sports: vi.fn(async () => ["football", "golf"]), live: vi.fn(async (_: string): Promise<LiveFile | null> => null) };
  const tasks = { queuePath: () => "queue", createTask: vi.fn(async (_: any) => {}) };
  const config = { DRY_RUN: "false", POLL_SECONDS: 30, SERVICE_URL: "https://service.example" } as Config;
  const worker = new Worker(config, cdn as unknown as CDN, store as unknown as Store, sender, tasks as any);
  const delivery: Delivery = { id: "id", version: "v1", installationId: "installation", token: "a".repeat(64), kind: "alert", matchId: 1,
    payload: {}, priority: 10, collapseId: "id", expiresAt: Date.now() + 120_000, nextAttempt: 0, attempts: 0 };
  return { store, sender, worker, delivery, cdn, tasks };
}
describe("durable delivery processing", () => {
  it("never replays stale queued polling tasks", async () => {
    const { store, worker } = setup();
    expect(await worker.tick([], [], Date.now() - 70_000)).toEqual({ skipped: "old-task" });
    expect(store.lease).not.toHaveBeenCalled();
  });
  it("does not run overlapping poll loops", async () => {
    const { store, worker } = setup(); store.lease.mockResolvedValueOnce(null as unknown as string);
    expect(await worker.tick([], [], Date.now())).toEqual({ skipped: "overlap" });
  });
  it("acknowledges only successful deliveries", async () => {
    const { store, worker, sender, delivery } = setup(); store.pending.mockResolvedValueOnce([delivery]);
    expect(await worker.tick([], [], Date.now())).toEqual({ sent: 1, dryRun: false });
    expect(sender.send).toHaveBeenCalledWith(delivery);
    expect(store.complete).toHaveBeenCalledWith(delivery, "done");
    expect(store.release).toHaveBeenCalledWith("lease");
  });
  it("retains transient APNs failures for later retries", async () => {
    const { store, worker, sender, delivery } = setup(); store.pending.mockResolvedValueOnce([delivery]);
    sender.send.mockResolvedValueOnce({ status: 503, retryAfter: 30 });
    await worker.tick([], [], Date.now());
    expect(store.retry).toHaveBeenCalledWith(delivery, 30);
    expect(store.complete).not.toHaveBeenCalled();
  });
  it("removes only the invalid token and retires its pending delivery", async () => {
    const { store, worker, sender, delivery } = setup(); store.pending.mockResolvedValueOnce([delivery]);
    sender.send.mockResolvedValueOnce({ status: 410, reason: "Unregistered" });
    await worker.tick([], [], Date.now());
    expect(store.removeToken).toHaveBeenCalledWith(delivery);
    expect(store.complete).toHaveBeenCalledWith(delivery, "done", "invalid-token");
  });
  it("discards expired and unsubscribed notifications without contacting Apple", async () => {
    const { store, worker, sender, delivery } = setup();
    store.pending.mockResolvedValueOnce([{ ...delivery, expiresAt: 1 }, delivery]);
    store.stillSubscribed.mockResolvedValueOnce(false);
    await worker.tick([], [], Date.now());
    expect(sender.send).not.toHaveBeenCalled();
    expect(store.complete).toHaveBeenCalledTimes(2);
  });
  it("releases the lease on persistence failure so work can resume", async () => {
    const { store, worker } = setup(); store.pending.mockRejectedValueOnce(new Error("database unavailable"));
    await expect(worker.tick([], [], Date.now())).rejects.toThrow("database unavailable");
    expect(store.release).toHaveBeenCalledWith("lease");
  });
});

describe("polling", () => {
  const nowSeconds = () => Math.floor(Date.now() / 1000);
  const body = (tasks: { createTask: { mock: { calls: any[][] } } }) =>
    JSON.parse(Buffer.from(tasks.createTask.mock.calls[0]![0].task.httpRequest.body, "base64").toString());

  it("polls only sports and matches someone follows, and asks about each match rarely", async () => {
    const { worker, cdn, store, tasks } = setup();
    cdn.live.mockImplementation(async sport => ({ updatedAt: nowSeconds(), matches: sport === "football" ? [match({ id: 1 }), match({ id: 2 })] : [match({ id: 3, sport: "golf" })] }));
    store.hasSubscribers.mockImplementation(async m => m.id === 2);
    expect(await worker.dispatch()).toEqual({ enqueued: 2, matches: 1 });
    expect(body(tasks)).toMatchObject({ sports: ["football"], ids: [2] });
    await worker.dispatch();
    expect(store.hasSubscribers).toHaveBeenCalledTimes(3);
  });
  it("always checks again once a match has ended", async () => {
    const { worker, cdn, store } = setup();
    cdn.live.mockImplementation(async sport => ({ updatedAt: nowSeconds(), matches: sport === "football" ? [match({ status: "finished" })] : [] }));
    await worker.dispatch(); await worker.dispatch();
    expect(store.hasSubscribers).toHaveBeenCalledTimes(2);
  });
  it("keeps going when one sport can't be read", async () => {
    const { worker, cdn, tasks } = setup();
    cdn.live.mockImplementation(async sport => { if (sport === "golf") throw new Error("down"); return { updatedAt: nowSeconds(), matches: [match()] }; });
    await worker.dispatch();
    expect(body(tasks).ids).toEqual([123]);
  });
  it("observes only what it was asked to, from files that are still current", async () => {
    const { worker, cdn, store } = setup();
    cdn.live.mockResolvedValueOnce({ updatedAt: nowSeconds(), matches: [match({ id: 1 }), match({ id: 2 })] });
    await worker.tick(["football"], [2], Date.now());
    expect(store.observe).toHaveBeenCalledTimes(1);
    expect((store.observe.mock.calls[0] as unknown[])[0]).toMatchObject({ id: 2 });
    cdn.live.mockResolvedValueOnce({ updatedAt: nowSeconds() - 600, matches: [match({ id: 2 })] });
    await worker.tick(["football"], [2], Date.now());
    expect(store.observe).toHaveBeenCalledTimes(1);
  });
});
