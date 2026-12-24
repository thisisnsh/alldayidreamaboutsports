import { mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { API } from "../address.ts";
import { shiftDay, sourceDay } from "../day.ts";
import { FEEDS } from "../feeds.ts";
import { normalize } from "../normalize.ts";
import type { Task } from "../collector.ts";
import { feedUrl } from "../source.ts";
import type { Match } from "../types.ts";
import { leagueId, teamId, tournamentId } from "./ids.ts";
import { LEAGUES, type League } from "./leagues.ts";
import { SPORTS, type Sport } from "./sports.ts";

type Raw = any;
const SITE = `${API}/site/v2/sports`;
const STANDINGS = `${API}/v2/sports`;
const DAY = 86_400_000;
/** Squads of leagues change a few times a year. */
const REFRESH_MS = 7 * DAY;
const RETRY_MS = 60 * 60_000;
/** A team or tournament not seen for this long has left the competition. */
const FORGET_MS = 400 * DAY;
const TOURNAMENT_FORGET_MS = 21 * DAY;

/** Cricket has no team lists, so its leagues are read out of the past year's matches, a day in every four. */
const LOOK_BACK_KEY = "cricket/look-back";
const LOOK_BACK_EVERY_MS = 60 * DAY;
const LOOK_BACK_DAYS = Array.from({ length: 90 }, (_, i) => 2 + i * 4);

/** One thing a person can follow. `logo` is the source's address until published. */
export interface Entry { id: number; name: string; code: string | null; logo: string | null }
interface Kept extends Entry { seenAt?: number }
interface SavedLeague { fetchedAt: number; teams: Kept[] }

export interface CatalogFile {
  version: 2;
  sports: Array<Sport & { leagues: Array<{ id: number; name: string; country: string | null; logo: string | null; teams: Entry[] }> }>;
}

function toEntry(league: League, raw: Raw): Entry | null {
  const name = raw?.displayName ?? raw?.name;
  if (raw?.id == null || !name || raw.isActive === false) return null;
  const logo = raw.logo ?? raw.logos?.[0]?.href ?? raw.flag?.href ?? raw.flag ?? null;
  return { id: teamId(league.sport, league.feed, String(raw.id)), name: String(name).trim(), code: raw.abbreviation ? String(raw.abbreviation) : null, logo: typeof logo === "string" ? logo : null };
}

/** "Carlos Alcaraz" → "ALC". Players have no code of their own. */
export function playerCode(name: string): string {
  return (name.trim().split(/\s+/).at(-1) ?? name).normalize("NFD").replace(/[^A-Za-z]/g, "").slice(0, 3).toUpperCase();
}

export function readEntries(league: League, body: Raw): Entry[] {
  let raws: Raw[];
  if (league.from.kind === "rankings") {
    raws = (body?.rankings?.[0]?.ranks ?? []).map((r: Raw) => ({ ...r.athlete, abbreviation: playerCode(String(r.athlete?.displayName ?? "")) }));
  } else if (league.from.kind === "standings") {
    const walk = (node: Raw): Raw[] => [...(node?.standings?.entries ?? []).map((e: Raw) => e.team), ...(node?.children ?? []).flatMap(walk)];
    raws = walk(body);
  } else {
    raws = (body?.sports?.[0]?.leagues?.[0]?.teams ?? []).map((t: Raw) => t.team);
  }
  const entries = raws.map((r) => toEntry(league, r)).filter((e): e is Entry => e !== null);
  // An empty list is a changed format or an off day, never a league with no teams.
  if (entries.length < 2) throw new Error(`${league.key}: only ${entries.length} teams`);
  return entries;
}

/** Every sport, league and team the app can offer, kept on disk and refreshed weekly. */
export class Catalog {
  private readonly path: string;
  private readonly saved: Record<string, SavedLeague> = {};
  private readonly retryAt = new Map<string, number>();
  private readonly partial = new Map<string, Map<string, Entry[]>>();
  private known = new Set<number>();
  private changed = false;
  private lookBack: string[] | null = null;

  constructor(path: string) {
    this.path = path;
    try { Object.assign(this.saved, JSON.parse(readFileSync(path, "utf8"))); } catch { /* first run */ }
    this.index();
  }

  private index(): void {
    this.known = new Set(LEAGUES.flatMap((l) => this.entries(l).map((e) => e.id)));
  }

  private save(): void {
    mkdirSync(dirname(this.path), { recursive: true });
    writeFileSync(`${this.path}.tmp`, JSON.stringify(this.saved));
    renameSync(`${this.path}.tmp`, this.path);
  }

  /** Can this team, player or competition be followed? */
  has(id: number): boolean { return this.known.has(id); }

  tasks(now = Date.now()): Task[] {
    return [...this.lookBackTask(now), ...this.listTasks(now)];
  }

  /** One day at a time, so it never competes with live scores. */
  private lookBackTask(now: number): Task[] {
    if (now - (this.saved[LOOK_BACK_KEY]?.fetchedAt ?? 0) < LOOK_BACK_EVERY_MS) return [];
    const feed = FEEDS.find((f) => f.key === "cricket")!;
    this.lookBack ??= LOOK_BACK_DAYS.map((by) => shiftDay(sourceDay(now), -by));
    const date = this.lookBack[0]!;
    const next = () => {
      this.lookBack!.shift();
      if (this.lookBack!.length) return;
      this.lookBack = null;
      this.saved[LOOK_BACK_KEY] = { fetchedAt: Date.now(), teams: [] };
      this.save();
    };
    return [{
      key: `look-back/${date}`, url: feedUrl(feed, date), seconds: 3600,
      handle: (body) => { this.learn(normalize(feed, body, date).matches); next(); },
      // Some past days are simply not available. The neighbouring ones name the same teams.
      failed: next,
    }];
  }

  private listTasks(now: number): Task[] {
    return LEAGUES.flatMap((league) => {
      const from = league.from;
      if (from.kind !== "teams" && from.kind !== "standings" && from.kind !== "rankings") return [];
      if (now - (this.saved[league.key]?.fetchedAt ?? 0) < REFRESH_MS || now < (this.retryAt.get(league.key) ?? 0)) return [];
      const paths = from.kind === "teams" ? from.paths : [from.path];
      const done = this.partial.get(league.key);
      return paths.filter((p) => !done?.has(p)).map((path): Task => ({
        key: `teams/${path}`,
        url: from.kind === "standings" ? `${STANDINGS}/${path}` : from.kind === "rankings" ? `${SITE}/${path}/rankings` : `${SITE}/${path}/teams?limit=1000`,
        seconds: 3600,
        handle: (body) => {
          const parts = this.partial.get(league.key) ?? new Map<string, Entry[]>();
          parts.set(path, readEntries(league, body));
          this.partial.set(league.key, parts);
          if (parts.size < paths.length) return;
          const unique = new Map([...parts.values()].flat().map((e) => [e.id, e]));
          this.saved[league.key] = { fetchedAt: Date.now(), teams: [...unique.values()] };
          this.partial.delete(league.key);
          this.index();
          this.save();
        },
        failed: () => { this.retryAt.set(league.key, Date.now() + RETRY_MS); },
      }));
    });
  }

  /** Pick up teams and tournaments that only show up in the matches. */
  learn(matches: Match[], now = Date.now()): void {
    for (const league of LEAGUES) {
      const from = league.from;
      if (from.kind === "seen") {
        for (const match of matches) {
          if (match.sport !== league.sport || !from.pattern.test(match.league.name) || /under|\ba team\b/i.test(match.league.name)) continue;
          for (const c of match.competitors) {
            if (!Number(c.id) || /^(tbc|tba)$/i.test(c.name)) continue;
            this.keep(league, { id: teamId(match.sport, match.feed, c.id), name: c.name, code: c.abbreviation, logo: c.logo }, now);
          }
        }
      } else if (from.kind === "tournaments") {
        for (const match of matches) if (match.sport === league.sport && match.tournament) {
          this.keep(league, { id: tournamentId(match.sport, match.feed, match.tournament.id), name: match.tournament.name, code: null, logo: null }, now);
        }
      }
    }
    if (!this.changed) return;
    this.changed = false;
    this.index();
    this.save();
  }

  private keep(league: League, entry: Entry, now: number): void {
    const saved = (this.saved[league.key] ??= { fetchedAt: now, teams: [] });
    const old = saved.teams.find((t) => t.id === entry.id);
    // Once a day is enough to know it is still around.
    if (old && old.name === entry.name && now - (old.seenAt ?? 0) < DAY) return;
    if (old) Object.assign(old, entry, { seenAt: now });
    else saved.teams.push({ ...entry, seenAt: now });
    this.changed = true;
  }

  private entries(league: League): Entry[] {
    const from = league.from;
    const strip = ({ id, name, code, logo }: Kept): Entry => ({ id, name, code, logo });
    const saved = (forget: number) => (this.saved[league.key]?.teams ?? []).filter((t) => Date.now() - (t.seenAt ?? Date.now()) < forget).map(strip);
    switch (from.kind) {
      case "fixed": return from.teams.map(([id, name, code]) => ({ id: teamId(league.sport, league.feed, id), name, code, logo: from.logo?.(id) ?? null }));
      case "self": return [{ id: leagueId(league.sport, league.feed, league.id), name: league.name, code: from.code, logo: league.logo }];
      case "tournaments": {
        const always = from.always.map(([id, name]): Entry => ({ id: tournamentId(league.sport, league.feed, id), name, code: null, logo: null }));
        return [...always, ...saved(TOURNAMENT_FORGET_MS).filter((t) => !always.some((a) => a.id === t.id))];
      }
      case "seen": return saved(FORGET_MS);
      default: return saved(Infinity);
    }
  }

  /** Leagues whose team list has never been read. The app gets no catalogue until it is complete. */
  missing(): string[] {
    return LEAGUES.filter((l) => ["teams", "standings", "rankings"].includes(l.from.kind) && !this.saved[l.key]).map((l) => l.key);
  }

  build(logo: (url: string | null) => string | null): CatalogFile {
    return {
      version: 2,
      sports: SPORTS.map((sport) => ({
        ...sport,
        leagues: LEAGUES.filter((l) => l.sport === sport.id).map((l) => ({
          id: leagueId(l.sport, l.feed, l.id), name: l.name, country: l.country, logo: logo(l.logo),
          teams: this.entries(l).map((t) => ({ ...t, logo: logo(t.logo) })),
        })).filter((l) => l.teams.length > 0),
      })),
    };
  }
}

/** The app's own wording for a league it lists, else the source's. */
export function leagueName(match: Match): string {
  const listed = LEAGUES.find((l) => l.sport === match.sport && l.id === match.league.id && l.name !== "National teams");
  return listed?.name ?? match.league.name;
}
