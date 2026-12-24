import { join, resolve } from "node:path";
import { selectFeeds } from "./feeds.ts";
import { bucketFromEnv, bucketPut, folderPut } from "./app/bucket.ts";
import { Catalog } from "./app/catalog.ts";
import { Logos } from "./app/logos.ts";
import { MomentLog } from "./app/moments.ts";
import { AppPublisher } from "./app/publisher.ts";
import { Heartbeat } from "./heartbeat.ts";
import { log } from "./log.ts";
import { Collector } from "./collector.ts";
import { createApi } from "./server.ts";
import { Store } from "./store.ts";

const port = Number(process.env.PORT ?? 8787);
const host = process.env.HOST ?? "127.0.0.1";
const dataDir = resolve(process.env.DATA_DIR ?? "data");
const retentionDays = Number(process.env.RETENTION_DAYS ?? 30);
if (!Number.isInteger(retentionDays) || retentionDays < 2) throw new Error("RETENTION_DAYS must be a whole number, 2 or more");

const maxPerHour = Number(process.env.MAX_REQUESTS_PER_HOUR ?? 2000);
if (!Number.isInteger(maxPerHour) || maxPerHour < 1) throw new Error("MAX_REQUESTS_PER_HOUR must be a whole number, 1 or more");

const feeds = selectFeeds(process.env.FEEDS);
const store = new Store(dataDir);
const bucket = bucketFromEnv(process.env);
// PUBLISH_DIR writes the app's files to a folder instead, to look at them.
const put = bucket ? bucketPut(bucket) : process.env.PUBLISH_DIR ? folderPut(resolve(process.env.PUBLISH_DIR)) : null;
const publisher: AppPublisher | null = put ? new AppPublisher({
  store, feeds, put,
  catalog: new Catalog(join(dataDir, "catalog.json")),
  moments: new MomentLog(join(dataDir, "moments.json")),
  logos: new Logos(join(dataDir, "logos.json"), process.env.SCORES_URL ?? "https://scores.alldayidreamaboutsports.com", put),
  fresh: (feedKey) => collector.fresh(feedKey),
}) : null;
const collector = new Collector(feeds, store, {
  retentionDays, maxPerHour, statePath: join(dataDir, "state.json"),
  // Team lists and scorers cost extra requests, so they are only read when the app gets them.
  ...(publisher ? { tasks: () => publisher.tasks() } : {}),
});

function health() {
  const base = collector.health();
  if (!publisher) return base;
  const app = publisher.health();
  return { ...base, ok: base.ok && app.ok, app };
}
const server = createApi(store, health, feeds);
const heartbeat = process.env.HEARTBEAT_URL ? new Heartbeat(process.env.HEARTBEAT_URL, () => health().ok) : null;

server.listen(port, host, () => {
  log.info("started", { url: `http://${host}:${port}`, dataDir, feeds: feeds.length });
  collector.start();
  publisher?.start();
});

const summary = setInterval(() => {
  const { ok, live, requestsLastHour, failing } = health();
  log.info("summary", { ok, live, requestsLastHour, failing: failing.length });
}, 10 * 60_000);

// Every 5 minutes, and once soon after starting so a new setup can be confirmed.
const beats = heartbeat ? [setInterval(() => void heartbeat.beat(), 5 * 60_000), setTimeout(() => void heartbeat.beat(), 60_000)] : [];

for (const signal of ["SIGINT", "SIGTERM"] as const) {
  process.on(signal, () => {
    clearInterval(summary);
    beats.forEach(clearInterval);
    collector.stop();
    publisher?.stop();
    server.close(() => process.exit(0));
    server.closeAllConnections();
  });
}
