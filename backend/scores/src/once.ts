// Fetch every feed for one day and print what came back: `npm run once -- 2026-12-19`.
// The quickest way to see whether the source still has the expected format.
import { isDay, sourceDay } from "./day.ts";
import { selectFeeds } from "./feeds.ts";
import { normalize } from "./normalize.ts";
import { fetchFeed } from "./source.ts";

const date = process.argv[2] ?? sourceDay(Date.now());
if (!isDay(date)) throw new Error("Usage: npm run once -- YYYY-MM-DD");

const queue = selectFeeds(process.env.FEEDS);
let failed = 0;
async function worker() {
  for (let feed = queue.shift(); feed; feed = queue.shift()) {
    try {
      const { matches, skipped } = normalize(feed, await fetchFeed(feed, date), date);
      const statuses = Object.entries(Object.groupBy(matches, (m) => m.status)).map(([s, list]) => `${s} ${list!.length}`).join(", ");
      const sample = matches.find((m) => m.status === "live") ?? matches.find((m) => m.status === "finished") ?? matches[0];
      console.log(`ok    ${feed.key.padEnd(24)} ${String(matches.length).padStart(4)}  ${statuses}${skipped.length ? `  SKIPPED ${skipped.length}: ${skipped[0]}` : ""}`);
      if (sample) {
        console.log(`        ${sample.league.name} | ${sample.stage ?? sample.event} | ${sample.competitors.slice(0, 2).map((c) => `${c.shortName} ${c.score ?? "-"} [${c.periods.join(" ")}]`).join(" v ")} | ${sample.statusText}`);
      }
    } catch (error) {
      failed++;
      console.log(`FAIL  ${feed.key.padEnd(24)} ${error}`);
    }
  }
}
await Promise.all(Array.from({ length: 4 }, worker));
process.exitCode = failed ? 1 : 0;
