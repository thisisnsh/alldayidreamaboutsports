import { shiftDay, sourceDay } from "./day.ts";
import { log } from "./log.ts";
import { normalize } from "./normalize.ts";
import { cooldownDelay, failureDelay, nextDelay } from "./schedule.ts";
import { feedUrl, fetchJson, Throttled } from "./source.ts";
import { Budget, loadState, saveState, type SavedState } from "./state.ts";
import type { Store } from "./store.ts";
import type { Feed } from "./types.ts";

/** A request beyond the feeds themselves, wanted only for as long as it is listed. */
export interface Task {
  key: string; url: string; seconds: number;
  handle: (body: unknown) => void;
  failed: () => void;
}

interface Job {
  key: string; url: string; date: string | null; feed: Feed | null; task: Task | null;
  nextAt: number; running: boolean;
  failures: number; lastSuccess: number | null; lastError: string | null;
}

/** While a request is out, assume the next is this far off, in case we crash first. */
const LEASE_MS = 60_000;
/** Longest wait a saved state may impose on a feed, or on everything. */
const MAX_SAVED_WAIT_MS = 6 * 60 * 60_000;
const MAX_SAVED_COOLDOWN_MS = 24 * 60 * 60_000;

export interface CollectorOptions {
  concurrency?: number;
  /** Minimum gap between two request starts, across all feeds. */
  gapMs?: number;
  retentionDays?: number;
  maxPerHour?: number;
  /** Where to remember schedule, throttling and request count across restarts. */
  statePath?: string;
  /** Extra requests wanted right now; asked again after every feed update. */
  tasks?: () => Task[];
  fetchImpl?: typeof fetch;
}

export class Collector {
  private readonly feeds: Feed[];
  private readonly store: Store;
  private readonly concurrency: number;
  private readonly gapMs: number;
  private readonly retentionDays: number;
  private readonly fetchImpl: typeof fetch;
  private readonly statePath: string | null;
  private readonly tasks: () => Task[];
  private readonly budget: Budget;
  private saved: SavedState | null;
  private budgetWarned = false;
  private readonly jobs = new Map<string, Job>();
  private timer: NodeJS.Timeout | null = null;
  private today = "";
  private active = 0;
  private lastStart = 0;
  private cooldownUntil = 0;
  private strikes = 0;
  private requests = 0;

  constructor(feeds: Feed[], store: Store, options: CollectorOptions = {}) {
    this.feeds = feeds;
    this.store = store;
    this.concurrency = options.concurrency ?? 4;
    this.gapMs = options.gapMs ?? 500;
    this.retentionDays = options.retentionDays ?? 30;
    this.fetchImpl = options.fetchImpl ?? fetch;
    this.statePath = options.statePath ?? null;
    this.tasks = options.tasks ?? (() => []);
    this.saved = this.statePath ? loadState(this.statePath) : null;
    this.budget = new Budget(options.maxPerHour ?? 2000, this.saved?.minutes);
    if (this.saved) {
      this.cooldownUntil = Math.min(this.saved.cooldownUntil, Date.now() + MAX_SAVED_COOLDOWN_MS);
      this.strikes = this.saved.strikes;
    }
  }

  start(): void {
    this.timer ??= setInterval(() => this.tick(), 50);
    this.tick();
  }

  stop(): void {
    if (this.timer) clearInterval(this.timer);
    this.timer = null;
  }

  tick(now = Date.now()): void {
    this.rollDay(now);
    // After being throttled, test the water with one request at a time.
    const concurrency = this.strikes > 0 ? 1 : this.concurrency;
    if (now < this.cooldownUntil || this.active >= concurrency || now - this.lastStart < this.gapMs) return;
    if (this.budget.used(now) >= this.budget.limit) {
      if (!this.budgetWarned) log.warn("hourly_limit_reached", { limit: this.budget.limit });
      this.budgetWarned = true;
      return;
    }
    this.budgetWarned = false;
    let due: Job | null = null;
    for (const job of this.jobs.values()) {
      if (!job.running && job.nextAt <= now && (!due || job.nextAt < due.nextAt)) due = job;
    }
    if (!due) return;
    this.lastStart = now;
    due.nextAt = now + LEASE_MS;
    this.budget.spend(now);
    this.save();
    void this.run(due);
  }

  /** Today first, then yesterday (late finishes) and tomorrow, as far as each feed reaches. */
  private rollDay(now: number): void {
    const today = sourceDay(now);
    if (today === this.today) return;
    this.today = today;
    const reach = Math.max(1, ...this.feeds.map((f) => f.reach ?? 1));
    const offsets = [0, ...Array.from({ length: reach }, (_, i) => [-(i + 1), i + 1]).flat()];
    const dates = offsets.map((by) => shiftDay(today, by));
    const wanted = new Set<string>();
    for (const [order, date] of dates.entries()) for (const feed of this.feeds) {
      if (Math.abs(offsets[order]!) > (feed.reach ?? 1)) continue;
      const key = `${feed.key}/${date}`;
      wanted.add(key);
      const existing = this.jobs.get(key);
      if (existing) {
        // Tomorrow has just become today: refresh it now, not in hours.
        if (date === today) existing.nextAt = Math.min(existing.nextAt, now);
        continue;
      }
      const before = this.saved?.jobs[key];
      const known = before && Number.isFinite(before.nextAt) && this.store.restore(feed, date) ? before : null;
      this.jobs.set(key, {
        key, url: feedUrl(feed, date), feed, date, task: null, running: false, failures: 0, lastError: null,
        // `order` only sorts the first pass, so today loads first.
        nextAt: known ? Math.min(known.nextAt, now + MAX_SAVED_WAIT_MS) : now - 10 + order,
        lastSuccess: known?.lastSuccess ?? null,
      });
    }
    this.saved = null;
    for (const [key, job] of this.jobs) if (job.feed && !wanted.has(key)) this.jobs.delete(key);
    this.syncTasks(now);
    this.store.evict(dates, shiftDay(today, -this.retentionDays))
      .catch((error) => log.warn("evict_failed", { error: String(error) }));
  }

  private syncTasks(now: number): void {
    const tasks = new Map(this.tasks().map((t) => [t.key, t]));
    for (const [key, job] of this.jobs) if (job.task && !tasks.has(key)) this.jobs.delete(key);
    for (const [key, task] of tasks) {
      const existing = this.jobs.get(key);
      if (existing) existing.task = task;
      else this.jobs.set(key, {
        key, url: task.url, feed: null, date: null, task, running: false,
        nextAt: now, failures: 0, lastSuccess: null, lastError: null,
      });
    }
  }

  private save(): void {
    if (!this.statePath) return;
    const jobs: SavedState["jobs"] = {};
    for (const [key, job] of this.jobs) if (job.feed && job.lastSuccess !== null) jobs[key] = { nextAt: job.nextAt, lastSuccess: job.lastSuccess };
    try {
      saveState(this.statePath, { cooldownUntil: this.cooldownUntil, strikes: this.strikes, minutes: this.budget.save(), jobs });
    } catch (error) { log.warn("state_save_failed", { error: String(error) }); }
  }

  private async run(job: Job): Promise<void> {
    const { key, feed, date, task } = job;
    job.running = true;
    this.active++;
    this.requests++;
    try {
      const body = await fetchJson(job.url, this.fetchImpl);
      let delay: number;
      if (feed && date) {
        const { matches, skipped } = normalize(feed, body, date);
        if (skipped.length) log.warn("rows_skipped", { job: key, count: skipped.length, example: skipped[0] });
        const kept = await this.store.put(feed, date, matches);
        delay = nextDelay(feed, date, kept, Date.now());
      } else {
        task!.handle(body);
        delay = task!.seconds * 1000;
      }
      if (job.failures) log.info("recovered", { job: key, after: job.failures });
      job.failures = 0;
      job.lastError = null;
      job.lastSuccess = Date.now();
      // A reply already on its way when we were throttled proves nothing.
      if (Date.now() >= this.cooldownUntil) this.strikes = 0;
      job.nextAt = Date.now() + delay * this.budget.stretch(Date.now());
    } catch (error) {
      job.failures++;
      job.lastError = error instanceof Error ? error.message : String(error);
      task?.failed();
      const hasLive = task !== null || this.store.get(date!, feed!.key).some((m) => m.status === "live" || m.status === "break");
      job.nextAt = Date.now() + failureDelay(job.failures, hasLive);
      if (error instanceof Throttled && Date.now() >= this.cooldownUntil) {
        const wait = cooldownDelay(++this.strikes, error.retryAfterMs);
        this.cooldownUntil = Date.now() + wait;
        log.warn("source_throttled", { job: key, error: job.lastError, waitSeconds: Math.round(wait / 1000) });
      } else {
        log.warn("fetch_failed", { job: key, failures: job.failures, error: job.lastError });
      }
    } finally {
      job.running = false;
      this.active--;
      this.syncTasks(Date.now());
      this.save();
    }
  }

  loaded(): boolean {
    const feeds = [...this.jobs.values()].filter((j) => j.feed);
    return feeds.length > 0 && feeds.every((j) => j.lastSuccess !== null || j.failures > 0);
  }

  /** Every day of this feed has been read, and today's is not failing or late. */
  fresh(feedKey: string, now = Date.now()): boolean {
    const jobs = [...this.jobs.values()].filter((j) => j.feed?.key === feedKey);
    const today = jobs.find((j) => j.date === this.today);
    return jobs.every((j) => j.lastSuccess !== null)
      && today !== undefined && today.failures === 0 && (today.running || now - today.nextAt < 60_000);
  }

  health(now = Date.now()) {
    const jobs = [...this.jobs.values()];
    const failing = jobs.filter((j) => j.failures >= 3 || (j.lastSuccess === null && j.failures > 0));
    // Overdue catches a stuck loop, which no failure counter would.
    const overdue = jobs.filter((j) => now - j.nextAt > 2 * 60_000);
    const coolingDown = now < this.cooldownUntil;
    const lastHour = this.budget.used(now);
    // Somewhere in the world there is always football. None across three days
    // means the source has gone quiet, even though every reply looked valid.
    const football = jobs.filter((j) => j.feed?.key === "football");
    const suspicious = football.length > 0 && football.every((j) => j.lastSuccess !== null && this.store.get(j.date!, "football").length === 0);
    return {
      ok: this.loaded() && failing.length === 0 && overdue.length === 0 && !coolingDown && !suspicious && lastHour < this.budget.limit,
      today: this.today,
      feeds: this.feeds.length,
      live: this.store.live().length,
      requests: this.requests,
      requestsLastHour: lastHour,
      hourlyLimit: this.budget.limit,
      noFootballAnywhere: suspicious,
      throttledUntil: coolingDown ? new Date(this.cooldownUntil).toISOString() : null,
      failing: failing.map((j) => ({ job: j.key, failures: j.failures, error: j.lastError })),
      overdue: overdue.map((j) => j.key),
    };
  }
}
