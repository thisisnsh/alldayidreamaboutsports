import { mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";

/** Something that has happened, as worked out from the match right now. */
export interface Fact {
  /** The same thing must get the same key every time: "goal:0:2" is the home side's second goal. */
  key: string;
  type: string;
  title: string;
  detail?: string | null;
  /** Index into the match's sides. */
  side?: number | null;
  /** When in the match: "67′", "Q3 4:12". */
  at?: string | null;
  /** The match score just after. */
  score?: string | null;
  /** Position in the match. Left out, it goes after everything known so far. */
  order?: number;
  /** That side's score just after. If the side ever has less than this, it was taken back. */
  sideScore?: number;
  /** Read from the slower per-match details. */
  fromDetails?: boolean;
  /** Record it, but never alert: something else already says it. */
  quiet?: boolean;
}

/** What the app receives. */
export interface Moment {
  id: string;
  type: string;
  title: string;
  detail: string | null;
  side: number | null;
  at: string | null;
  score: string | null;
  /** Seconds since 1970 when first noticed; 0 if it had already happened when we first looked. */
  seenAt: number;
  struck?: true;
}

interface Kept extends Moment { order: number; sideScore?: number }
/** Things a sport's rules need to remember between looks. */
export type Memo = Record<string, string | number>;
interface Entry { moments: Kept[]; seen: number; joinedLate: boolean; hadDetails: boolean; endedAt: number | null; memo: Memo; low: Record<string, number> }

/** Not looked at for this long: whatever turned up meanwhile is old news. */
const GAP_MS = 5 * 60_000;
/** The source's score can dip for one reply. Only a lasting drop takes a goal back. */
const DROP_MS = 15_000;
const FORGET_MS = 6 * 86_400_000;
const SAVE_MS = 10_000;
const END = 1e12;

export interface Look {
  id: string;
  started: boolean;
  finished: boolean;
  /** The numeric score of each side, where the sport has one. */
  scores: Array<number | null>;
  /** The per-match details have been read. */
  hasDetails: boolean;
  /** What to call a score taken back, e.g. "Goal disallowed". Null if the sport never does. */
  undone: string | null;
}

/** Remembers every moment of every match, so each one is announced once and only once. */
export class MomentLog {
  private readonly path: string | null;
  private readonly entries = new Map<string, Entry>();
  private dirty = false;
  private savedAt = 0;

  constructor(path: string | null) {
    this.path = path;
    if (!path) return;
    try {
      for (const [id, entry] of Object.entries(JSON.parse(readFileSync(path, "utf8")) as Record<string, Entry>)) this.entries.set(id, entry);
    } catch { /* first run */ }
  }

  memo(id: string): Memo { return this.entries.get(id)?.memo ?? {}; }
  endedAt(id: string): number | null { return this.entries.get(id)?.endedAt ?? null; }

  /** `facts` gets the match's own memory to read and change, and whether we have just missed some of it. */
  record(look: Look, facts: (memo: Memo, catchingUp: boolean) => Fact[], now = Date.now()): Moment[] {
    let entry = this.entries.get(look.id);
    const isNew = !entry;
    if (!entry) {
      entry = { moments: [], seen: now, joinedLate: look.started, hadDetails: false, endedAt: null, memo: {}, low: {} };
      this.entries.set(look.id, entry);
      this.dirty = true;
    }
    const catchingUp = (isNew && look.started) || now - entry.seen > GAP_MS;
    entry.seen = now;
    if (look.finished && entry.endedAt === null) { entry.endedAt = isNew ? 0 : now; this.dirty = true; }
    if (!look.finished && entry.endedAt !== null) { entry.endedAt = null; this.dirty = true; }

    const memoBefore = JSON.stringify(entry.memo);
    const wanted = facts(entry.memo, catchingUp);
    if (JSON.stringify(entry.memo) !== memoBefore) this.dirty = true;

    const present = new Set<Kept>();
    for (const fact of wanted) {
      const old = this.latest(entry, fact.key);
      if (old && !old.struck) { this.refresh(old, fact); present.add(old); continue; }
      const known = catchingUp || fact.quiet || (fact.fromDetails && entry.joinedLate && !entry.hadDetails);
      const kept: Kept = {
        id: old ? this.nextId(entry, fact.key) : fact.key,
        type: fact.type, title: fact.title, detail: fact.detail ?? null, side: fact.side ?? null, at: fact.at ?? null, score: fact.score ?? null,
        seenAt: known ? 0 : Math.floor(now / 1000),
        order: fact.order ?? this.lastOrder(entry),
        ...(fact.sideScore === undefined ? {} : { sideScore: fact.sideScore }),
      };
      entry.moments.push(kept);
      present.add(kept);
      this.dirty = true;
    }
    if (look.hasDetails && !entry.hadDetails) { entry.hadDetails = true; this.dirty = true; }
    this.takeBack(entry, look, present, catchingUp, now);
    entry.moments.sort((a, b) => a.order - b.order);
    return entry.moments.map(({ order: _o, sideScore: _s, ...moment }) => moment);
  }

  private latest(entry: Entry, key: string): Kept | undefined {
    return entry.moments.findLast((m) => m.id === key || m.id.startsWith(`${key}#`));
  }

  private nextId(entry: Entry, key: string): string {
    return `${key}#${entry.moments.filter((m) => m.id === key || m.id.startsWith(`${key}#`)).length + 1}`;
  }

  private lastOrder(entry: Entry): number {
    return Math.max(0, ...entry.moments.filter((m) => m.order < END).map((m) => m.order)) + 1e-6;
  }

  /** A scorer's name often arrives a little after the goal. Nothing known is replaced by a blank. */
  private refresh(kept: Kept, fact: Fact): void {
    const next = {
      type: fact.type, title: fact.title, detail: fact.detail ?? kept.detail, side: fact.side ?? kept.side,
      at: fact.at ?? kept.at, score: fact.score ?? kept.score, order: fact.order ?? kept.order,
    };
    for (const key of Object.keys(next) as Array<keyof typeof next>) {
      if (kept[key] !== next[key]) { Object.assign(kept, { [key]: next[key] }); this.dirty = true; }
    }
    if (fact.sideScore !== undefined) kept.sideScore = fact.sideScore;
  }

  private takeBack(entry: Entry, look: Look, present: Set<Kept>, catchingUp: boolean, now: number): void {
    for (const kept of [...entry.moments]) {
      const side = kept.side === null ? null : look.scores[kept.side];
      const gone = !kept.struck && kept.sideScore !== undefined && !present.has(kept) && side !== null && side !== undefined && side < kept.sideScore;
      if (!gone) { delete entry.low[kept.id]; continue; }
      const since = (entry.low[kept.id] ??= now);
      if (now - since < DROP_MS && !catchingUp) continue;
      delete entry.low[kept.id];
      kept.struck = true;
      this.dirty = true;
      if (look.undone) entry.moments.push({
        id: `undone:${kept.id}`, type: "undone", title: look.undone, detail: kept.detail, side: kept.side, at: kept.at,
        score: look.scores.every((s) => s !== null) ? look.scores.join("–") : null,
        // A goal nobody was told about needs no correction.
        seenAt: kept.seenAt === 0 || catchingUp ? 0 : Math.floor(now / 1000), order: kept.order + 1e-7,
      });
    }
  }

  save(now = Date.now(), force = false): void {
    if (!this.path || !this.dirty || (!force && now - this.savedAt < SAVE_MS)) return;
    for (const [id, entry] of this.entries) if (now - entry.seen > FORGET_MS) this.entries.delete(id);
    mkdirSync(dirname(this.path), { recursive: true });
    writeFileSync(`${this.path}.tmp`, JSON.stringify(Object.fromEntries(this.entries)));
    renameSync(`${this.path}.tmp`, this.path);
    this.dirty = false;
    this.savedAt = now;
  }
}

export { END };
