import { GetObjectCommand, S3Client } from "@aws-sdk/client-s3";
import { z } from "zod";
import { env } from "../env.js";
import { log } from "../log.js";
import { matchSchema } from "../scoreValidation.js";
import type { MatchState } from "../types.js";
import type { CatalogTeam, LeagueInfo, ScoreProvider } from "./types.js";

const FEED_KEY = "football.json";
const MAX_BYTES = 8 * 1024 * 1024;
/** One poll makes several provider calls; they share a single read. */
const REUSE_MS = 2_000;
/** The feed is rewritten at least every minute, so older than this is an outage. */
const STALE_MS = 3 * 60_000;

const day = z.string().regex(/^\d{4}-\d{2}-\d{2}$/);
const text = z.string().min(1).max(256);
const id = z.number().int().positive();
const feedSchema = z.object({
  version: z.literal(1),
  generatedAt: z.string().datetime({ offset: true }),
  from: day,
  to: day,
  leagues: z.array(z.object({
    id, name: text, logo: text, type: text, country: text.nullable(),
    season: z.number().int().nullable(), scheduled: z.boolean(), ended: z.boolean(),
  })).max(64),
  teams: z.array(z.object({
    id, code: z.string().max(16).nullable(), name: text, country: text.nullable(), logo: text, leagueId: id,
  })).max(2048),
  matches: z.array(matchSchema).max(2048),
});

interface Feed {
  generatedAt: string; from: string; to: string;
  leagues: LeagueInfo[]; teams: CatalogTeam[]; matches: MatchState[];
}

/**
 * Reads scores from one JSON object in a private bucket, already in this
 * backend's own match format. A stale or incomplete feed throws, which leaves
 * the last published files alone instead of overwriting them with gaps.
 */
export class FeedProvider implements ScoreProvider {
  private cached: { at: number; feed: Promise<Feed> } | null = null;
  private readonly bucket: string;
  private readonly client: Pick<S3Client, "send">;
  private readonly now: () => number;

  constructor(client?: Pick<S3Client, "send">, bucket?: string, now: () => number = Date.now) {
    this.bucket = bucket ?? env.feedBucket;
    this.client = client ?? new S3Client({
      region: "auto",
      endpoint: env.r2.endpoint,
      credentials: { accessKeyId: env.r2.accessKeyId, secretAccessKey: env.r2.secretAccessKey },
    });
    this.now = now;
  }

  private read(): Promise<Feed> {
    const now = this.now();
    if (this.cached && now - this.cached.at < REUSE_MS) return this.cached.feed;
    const feed = this.load();
    this.cached = { at: now, feed };
    // A failed read must not be reused by the next poll.
    feed.catch(() => { if (this.cached?.feed === feed) this.cached = null; });
    return feed;
  }

  private async load(): Promise<Feed> {
    try {
      const response = await this.client.send(new GetObjectCommand({ Bucket: this.bucket, Key: FEED_KEY }));
      if ((response.ContentLength ?? 0) > MAX_BYTES) throw new Error("Score feed exceeds byte limit");
      const parsed = feedSchema.safeParse(JSON.parse(await response.Body!.transformToString()));
      if (!parsed.success) throw new Error(`Score feed is invalid at ${parsed.error.issues[0]?.path.join(".")}`);
      const ageMs = this.now() - Date.parse(parsed.data.generatedAt);
      if (ageMs > STALE_MS) throw new Error(`Score feed is stale by ${Math.round(ageMs / 1000)}s`);
      return parsed.data as unknown as Feed;
    } catch (error) {
      log.error("score_feed_failed", error);
      throw error;
    }
  }

  async fixturesForRange(leagueId: number, season: number, fromISO: string, toISO: string): Promise<MatchState[]> {
    const feed = await this.read();
    if (fromISO < feed.from || toISO > feed.to) {
      throw new Error(`Score feed covers ${feed.from} to ${feed.to}, not ${fromISO} to ${toISO}`);
    }
    return feed.matches.filter((m) => {
      const date = new Date(m.kickoffISO).toISOString().slice(0, 10);
      return m.leagueId === leagueId && m.season === season && date >= fromISO && date <= toISO;
    });
  }

  async fixturesByIds(ids: number[]): Promise<MatchState[]> {
    if (ids.length === 0) return [];
    const wanted = new Set(ids);
    return (await this.read()).matches.filter((m) => wanted.has(m.fixtureId));
  }

  async leagueInfo(leagueId: number): Promise<LeagueInfo> {
    const league = (await this.read()).leagues.find((l) => l.id === leagueId);
    if (!league) throw new Error(`Score feed has no league ${leagueId}`);
    return league;
  }

  async teamsForLeague(leagueId: number): Promise<CatalogTeam[]> {
    return (await this.read()).teams.filter((t) => t.leagueId === leagueId);
  }
}
