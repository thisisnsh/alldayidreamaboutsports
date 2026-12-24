import { readFileSync } from "node:fs";
import { mkdir, readFile, readdir, rename, rm, writeFile } from "node:fs/promises";
import { join } from "node:path";
import { isDay } from "./day.ts";
import type { Feed, Match } from "./types.ts";

/** How long a live match missing from a response is kept before it is believed. */
const VANISH_GRACE_MS = 5 * 60_000;

interface Entry { matches: Match[]; fetchedAt: number; json: string; seen: Map<string, number> }
export interface DayFile { feed: string; date: string; updatedAt: string; matches: Match[] }

const inPlay = (m: Match) => m.status === "live" || m.status === "break" || m.status === "suspended";

/**
 * The latest matches in memory, mirrored to `data/{date}/{feed}.json`. One file
 * is exactly one feed's day, so a write never has to merge with older content.
 */
export class Store {
  private readonly dir: string;
  private readonly days = new Map<string, Map<string, Entry>>();

  constructor(dir: string) { this.dir = dir; }

  get(date: string, feedKey: string): Match[] {
    return this.days.get(date)?.get(feedKey)?.matches ?? [];
  }

  /** Load a day saved by an earlier run. False if there is none to load. */
  restore(feed: Feed, date: string): boolean {
    try {
      const file = JSON.parse(readFileSync(join(this.dir, date, `${feed.key}.json`), "utf8")) as DayFile;
      const at = Date.parse(file.updatedAt);
      if (!Array.isArray(file.matches) || !Number.isFinite(at)) return false;
      if (!this.days.has(date)) this.days.set(date, new Map());
      this.days.get(date)!.set(feed.key, {
        matches: file.matches, fetchedAt: at, json: JSON.stringify(file.matches),
        seen: new Map(file.matches.map((m) => [m.id, at])),
      });
      return true;
    } catch { return false; }
  }

  /** Returns the matches kept, which may include live ones the response dropped. */
  async put(feed: Feed, date: string, incoming: Match[], now = Date.now()): Promise<Match[]> {
    const previous = this.days.get(date)?.get(feed.key);
    const ids = new Set(incoming.map((m) => m.id));
    const seen = new Map(incoming.map((m) => [m.id, now]));
    const matches = [...incoming];
    for (const old of previous?.matches ?? []) {
      const last = previous!.seen.get(old.id) ?? 0;
      if (ids.has(old.id) || !inPlay(old) || now - last > VANISH_GRACE_MS) continue;
      matches.push(old);
      seen.set(old.id, last);
    }
    matches.sort((a, b) => a.startsAt.localeCompare(b.startsAt) || a.id.localeCompare(b.id));
    const json = JSON.stringify(matches);
    // Publish to disk before memory, so a failed write is retried next fetch.
    if (json !== previous?.json) await this.write(feed.key, date, matches, now);
    if (!this.days.has(date)) this.days.set(date, new Map());
    this.days.get(date)!.set(feed.key, { matches, fetchedAt: now, json, seen });
    return matches;
  }

  private async write(feedKey: string, date: string, matches: Match[], now: number): Promise<void> {
    const dir = join(this.dir, date);
    await mkdir(dir, { recursive: true });
    const path = join(dir, `${feedKey}.json`);
    const file: DayFile = { feed: feedKey, date, updatedAt: new Date(now).toISOString(), matches };
    await writeFile(`${path}.tmp`, JSON.stringify(file));
    await rename(`${path}.tmp`, path);
  }

  /** Memory first; older days come from disk. */
  async day(date: string): Promise<Match[]> {
    if (!isDay(date)) throw new Error("Bad date");
    const byId = new Map<string, Match>();
    const loaded = this.days.get(date);
    let files: string[] = [];
    try { files = (await readdir(join(this.dir, date))).filter((f) => f.endsWith(".json")); } catch { /* nothing saved */ }
    for (const file of files) {
      if (loaded?.has(file.slice(0, -5))) continue;
      const saved = JSON.parse(await readFile(join(this.dir, date, file), "utf8")) as DayFile;
      for (const match of saved.matches) byId.set(match.id, match);
    }
    for (const entry of loaded?.values() ?? []) for (const match of entry.matches) byId.set(match.id, match);
    return [...byId.values()].sort((a, b) => a.startsAt.localeCompare(b.startsAt) || a.id.localeCompare(b.id));
  }

  /** Newest copy of each match held in memory. */
  current(): Match[] {
    const newest = new Map<string, { match: Match; at: number }>();
    for (const day of this.days.values()) for (const entry of day.values()) for (const match of entry.matches) {
      const at = entry.seen.get(match.id) ?? entry.fetchedAt;
      if (at >= (newest.get(match.id)?.at ?? 0)) newest.set(match.id, { match, at });
    }
    return [...newest.values()].map((n) => n.match);
  }

  live(): Match[] { return this.current().filter(inPlay); }

  /** Drop memory outside the window and files older than the retention limit. */
  async evict(keep: string[], oldest: string): Promise<void> {
    for (const date of this.days.keys()) if (!keep.includes(date)) this.days.delete(date);
    let dirs: string[] = [];
    try { dirs = await readdir(this.dir); } catch { return; }
    for (const dir of dirs) if (isDay(dir) && dir < oldest) await rm(join(this.dir, dir), { recursive: true });
  }
}
