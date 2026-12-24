import { mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";

const MINUTE = 60_000;
const HOUR = 60 * MINUTE;

export interface SavedState {
  cooldownUntil: number;
  strikes: number;
  /** Requests per minute-since-epoch, for the last hour. */
  minutes: Record<string, number>;
  jobs: Record<string, { nextAt: number; lastSuccess: number }>;
}

/** Requests sent in the last hour, against a fixed limit. */
export class Budget {
  readonly limit: number;
  private readonly minutes = new Map<number, number>();

  constructor(limit: number, saved: Record<string, number> = {}) {
    this.limit = limit;
    for (const [minute, count] of Object.entries(saved)) {
      if (Number.isFinite(Number(minute)) && Number.isFinite(count)) this.minutes.set(Number(minute), count);
    }
  }

  used(now: number): number {
    let total = 0;
    for (const [minute, count] of this.minutes) {
      if (minute * MINUTE <= now - HOUR) this.minutes.delete(minute);
      else total += count;
    }
    return total;
  }

  spend(now: number): void {
    const minute = Math.floor(now / MINUTE);
    this.minutes.set(minute, (this.minutes.get(minute) ?? 0) + 1);
  }

  /** Slow live polling down as the limit nears, so it is not simply hit. */
  stretch(now: number): number {
    const share = this.used(now) / this.limit;
    return share >= 0.9 ? 4 : share >= 0.75 ? 2 : 1;
  }

  save(): Record<string, number> { return Object.fromEntries(this.minutes); }
}

export function loadState(path: string): SavedState | null {
  try {
    const state = JSON.parse(readFileSync(path, "utf8")) as SavedState;
    return Number.isFinite(state.cooldownUntil) && Number.isFinite(state.strikes) && state.jobs && state.minutes ? state : null;
  } catch { return null; }
}

/** Synchronous on purpose: it must be on disk before the request it records is sent. */
export function saveState(path: string, state: SavedState): void {
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(`${path}.tmp`, JSON.stringify(state));
  renameSync(`${path}.tmp`, path);
}
