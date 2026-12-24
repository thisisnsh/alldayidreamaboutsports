import { shiftDay } from "../day.ts";
import { log } from "../log.ts";
import type { Task } from "../collector.ts";
import type { Store } from "../store.ts";
import type { Feed, Match } from "../types.ts";
import type { Put } from "./bucket.ts";
import type { Catalog } from "./catalog.ts";
import { toAppMatch, type AppMatch } from "./convert.ts";
import { DetailReader } from "./details.ts";
import type { Logos } from "./logos.ts";
import type { MomentLog } from "./moments.ts";
import { SPORTS, sportById } from "./sports.ts";

const MINUTE = 60_000;
/** How early a match joins the live file, and how long it stays after. */
const SOON_MS = 10 * MINUTE;
const AFTER_MS = 3 * 60 * MINUTE;
/** Smallest gap between two writes of the same file: the storage bill counts writes. */
const LIVE_GAP_MS = 8_000;
const DAY_GAP_MS = 5 * MINUTE;
const CATALOG_GAP_MS = 10 * MINUTE;
/** The app calls live scores delayed after 3 minutes without a sign of life. */
const REPEAT_MS = 60_000;
/** A league that cannot be read should not hold back the rest for ever. */
const CATALOG_PATIENCE_MS = 30 * MINUTE;

interface File { sent: string; sentAt: number }
interface Wanted { key: string; content: unknown; gap: number; cache: string; repeat: boolean }

/** Turns the scores into the app's files and sends each one when it changes. */
export class AppPublisher {
  private readonly store: Store;
  private readonly feeds: Feed[];
  private readonly catalog: Catalog;
  private readonly moments: MomentLog;
  private readonly logos: Logos;
  private readonly put: Put;
  private readonly fresh: (feedKey: string) => boolean;
  private readonly details = new DetailReader();
  private readonly files = new Map<string, File>();
  private readonly startedAt: number;
  private lastOk = 0;
  private failures = 0;
  private busy = false;
  private timer: NodeJS.Timeout | null = null;

  constructor(options: { store: Store; feeds: Feed[]; catalog: Catalog; moments: MomentLog; logos: Logos; put: Put; fresh: (feedKey: string) => boolean; now?: number }) {
    this.store = options.store; this.feeds = options.feeds; this.catalog = options.catalog; this.moments = options.moments;
    this.logos = options.logos; this.put = options.put; this.fresh = options.fresh;
    this.startedAt = options.now ?? Date.now();
  }

  start(): void {
    this.timer ??= setInterval(() => { void this.tick(); void this.logos.tick(); }, 1500);
  }

  stop(): void {
    if (this.timer) clearInterval(this.timer);
    this.timer = null;
    this.moments.save(Date.now(), true);
  }

  private followed(match: Match): boolean { return this.held.has(match.id); }
  private held = new Set<string>();

  tasks(now = Date.now()): Task[] {
    return [...this.catalog.tasks(now), ...this.details.tasks(this.store.current().filter((m) => this.followed(m)), now)];
  }

  /** Every match someone could be following, by sport. Sports whose scores are out of date are left out. */
  private build(now: number): Map<string, AppMatch[]> {
    const current = this.store.current();
    this.catalog.learn(current, now);
    const bySport = new Map<string, AppMatch[]>();
    const held = new Set<string>();
    for (const sport of SPORTS) {
      const feeds = this.feeds.filter((f) => f.sport === sport.id);
      if (!feeds.length) continue;
      const matches = current.filter((m) => m.sport === sport.id);
      const busy = new Set(matches.filter((m) => m.status !== "finished").map((m) => m.feed));
      // One quiet league that cannot be reached must not hold up the others.
      const stale = feeds.filter((f) => !this.fresh(f.key));
      if (stale.length === feeds.length || stale.some((f) => busy.has(f.key))) {
        for (const m of matches) if (this.held.has(m.id)) held.add(m.id);
        continue;
      }
      const list: AppMatch[] = [];
      for (const match of matches) {
        try {
          const app = toAppMatch(match, { catalog: this.catalog, log: this.moments, details: (m) => this.details.get(m), logo: this.logos.url, now });
          if (app) { list.push(app); held.add(match.id); }
        } catch (error) {
          log.warn("match_skipped", { match: match.id, error: error instanceof Error ? error.message : String(error) });
        }
      }
      list.sort((a, b) => a.startsAt.localeCompare(b.startsAt) || a.id - b.id);
      bySport.set(sport.id, list);
    }
    this.held = held;
    this.moments.save(now);
    return bySport;
  }

  private endedAt(match: AppMatch): number {
    // Unknown when it had already ended by the time we looked; its start is the best there is.
    return this.moments.endedAt(this.sourceId(match)) || Date.parse(match.startsAt);
  }
  private sourceId(match: AppMatch): string { return `${match.sport}:${match.id % 1_000_000_000}`; }

  private wanted(now: number): Wanted[] {
    const list: Wanted[] = [];
    const today = new Date(now).toISOString().slice(0, 10);
    for (const [sport, matches] of this.build(now)) {
      const live = matches.filter((m) => {
        const start = Date.parse(m.startsAt);
        if (m.status === "live" || m.status === "break") return true;
        if (m.status === "scheduled") return m.timeConfirmed && start - now < SOON_MS && now - start < AFTER_MS;
        return m.status === "finished" ? now - this.endedAt(m) < AFTER_MS : Math.abs(now - start) < AFTER_MS;
      });
      const active = live.some((m) => m.status !== "finished" && m.status !== "off");
      list.push({ key: `v2/live/${sport}.json`, content: { version: 2, matches: live }, gap: LIVE_GAP_MS, cache: "public, max-age=5, stale-while-revalidate=10", repeat: active });
      // Two ahead: an evening game in America tomorrow is the day after that in UTC.
      for (const by of [0, 1, 2, -1]) {
        const day = shiftDay(today, by);
        const matchesThatDay = matches.filter((m) => {
          const first = m.startsAt.slice(0, 10);
          if (first === day) return true;
          if (!sportById.get(sport)!.multiDay || first > day || day > today) return false;
          if (m.status === "live" || m.status === "break") return true;
          return m.status === "finished" && new Date(this.endedAt(m)).toISOString().slice(0, 10) >= day;
        });
        list.push({ key: `v2/days/${day}/${sport}.json`, content: { version: 2, matches: matchesThatDay }, gap: DAY_GAP_MS, cache: "public, max-age=120", repeat: false });
      }
    }
    const missing = this.catalog.missing();
    if (!missing.length || now - this.startedAt > CATALOG_PATIENCE_MS) {
      list.unshift({ key: "v2/catalog.json", content: this.catalog.build(this.logos.url), gap: CATALOG_GAP_MS, cache: "public, max-age=600", repeat: false });
    }
    return list;
  }

  async tick(now = Date.now()): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    try {
      const wanted = this.wanted(now);
      const keys = new Set(wanted.map((w) => w.key));
      for (const key of this.files.keys()) if (key.startsWith("v2/days/") && !keys.has(key) && key.slice(8, 18) < shiftDay(new Date(now).toISOString().slice(0, 10), -1)) this.files.delete(key);
      const due = wanted.map((w) => ({ ...w, text: JSON.stringify(w.content), file: this.files.get(w.key) })).filter(({ text, file, gap, repeat }) =>
        !file || (text !== file.sent && now - file.sentAt >= gap) || (repeat && now - file.sentAt >= REPEAT_MS));
      const results = await Promise.allSettled(due.map(async ({ key, content, text, cache }) => {
        await this.put({ key, type: "application/json", cache, body: JSON.stringify({ ...(content as object), updatedAt: Math.floor(now / 1000) }) });
        this.files.set(key, { sent: text, sentAt: now });
      }));
      const failed = results.find((r) => r.status === "rejected");
      if (failed) throw failed.reason;
      if (this.failures) log.info("publish_recovered", { after: this.failures });
      this.failures = 0;
      this.lastOk = now;
    } catch (error) {
      // Log the first and then about one a minute.
      if (this.failures++ % 40 === 0) log.warn("publish_failed", { failures: this.failures, error: error instanceof Error ? error.message : String(error) });
    } finally { this.busy = false; }
  }

  health(now = Date.now()) {
    const missingLeagues = this.catalog.missing();
    return {
      ok: now - Math.max(this.lastOk, this.startedAt) < 3 * MINUTE && (!missingLeagues.length || now - this.startedAt < 2 * CATALOG_PATIENCE_MS),
      lastPublished: this.lastOk ? new Date(this.lastOk).toISOString() : null, failures: this.failures,
      matches: this.held.size, missingLeagues, logosWaiting: this.logos.waiting,
    };
  }
}
