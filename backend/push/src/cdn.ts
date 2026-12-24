import { z } from "zod";
import { matchSchema, type Match } from "./model.js";

export interface LiveFile { updatedAt: number; matches: Match[] }
const MAX_BYTES = 8_000_000;
const sportId = z.string().regex(/^[a-z0-9-]{1,40}$/);

/** CDN-only reads. No R2 SDK, bucket credentials, redirects, or cache busting. */
export class CDN {
  private catalog?: { at: number; sports: string[] };
  constructor(private origin: string, private fetcher: typeof fetch = fetch) {}

  private async json(path: string): Promise<unknown | null> {
    const response = await this.fetcher(`${this.origin}/${path}`, {
      redirect: "error", signal: AbortSignal.timeout(8000),
    });
    if (response.status === 404) { await response.body?.cancel(); return null; }
    if (!response.ok) { await response.body?.cancel(); throw new Error(`CDN HTTP ${response.status}`); }
    if (Number(response.headers.get("content-length")) > MAX_BYTES) {
      await response.body?.cancel(); throw new Error("CDN payload too large");
    }
    if (!response.body) throw new Error("Empty CDN response");
    const reader = response.body.getReader(); const chunks: Uint8Array[] = []; let size = 0;
    try {
      while (true) {
        const { value, done } = await reader.read(); if (done) break;
        size += value.length; if (size > MAX_BYTES) throw new Error("CDN payload too large");
        chunks.push(value);
      }
      return JSON.parse(Buffer.concat(chunks).toString("utf8"));
    } finally { await reader.cancel().catch(() => undefined); reader.releaseLock(); }
  }

  /** Every sport there is. Read once an hour; a failed read keeps the last list. */
  async sports(now: number): Promise<string[]> {
    if (this.catalog && now - this.catalog.at < 3_600_000) return this.catalog.sports;
    try {
      const raw = z.object({ version: z.literal(2), sports: z.array(z.object({ id: sportId })).min(1).max(50) }).parse(await this.json("v2/catalog.json"));
      this.catalog = { at: now, sports: raw.sports.map(s => s.id) };
    } catch (error) { if (!this.catalog) throw error; }
    return this.catalog!.sports;
  }

  /** What's on in one sport, about to start, or just over. null = no such file. */
  async live(sport: string): Promise<LiveFile | null> {
    const raw = await this.json(`v2/live/${sportId.parse(sport)}.json`);
    if (raw == null) return null;
    const file = z.object({ version: z.literal(2), updatedAt: z.number().int().positive(), matches: z.array(z.unknown()).max(2000) }).parse(raw);
    // One match that makes no sense must not silence the rest.
    const matches = file.matches.flatMap(row => { const m = matchSchema.safeParse(row); return m.success && m.data.sport === sport ? [m.data] : []; });
    return { updatedAt: file.updatedAt, matches };
  }
}
