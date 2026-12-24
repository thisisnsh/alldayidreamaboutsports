import { createHash } from "node:crypto";
import { mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { IMAGES } from "../address.ts";
import { log } from "../log.ts";
import type { Put } from "./bucket.ts";

const GAP_MS = 500;
const RETRY_MS = 6 * 60 * 60_000;
const MAX_BYTES = 200_000;
const PNG = Buffer.from([0x89, 0x50, 0x4e, 0x47]);

/**
 * Copies team logos to our own address, a little at a time. Until a logo is
 * copied the app is told there is none, never where the original is.
 */
export class Logos {
  private readonly path: string | null;
  private readonly base: string;
  private readonly put: Put;
  private readonly fetchImpl: typeof fetch;
  private readonly done = new Set<string>();
  private readonly retryAt = new Map<string, number>();
  private readonly queue = new Map<string, string>();
  private busy = false;
  private lastAt = 0;

  constructor(path: string | null, base: string, put: Put, fetchImpl: typeof fetch = fetch) {
    this.path = path;
    this.base = base.replace(/\/$/, "");
    this.put = put;
    this.fetchImpl = fetchImpl;
    if (path) try { for (const id of JSON.parse(readFileSync(path, "utf8")) as string[]) this.done.add(id); } catch { /* first run */ }
  }

  /** Our address for a logo, or null (and queued) if it is not copied yet. */
  url = (source: string | null): string | null => {
    if (!source) return null;
    let parsed: URL;
    try { parsed = new URL(source); } catch { return null; }
    if (parsed.origin !== IMAGES) return null;
    // The same picture under its combined-image and scoreboard addresses.
    const image = (parsed.pathname === "/combiner/i" ? parsed.searchParams.get("img") ?? "" : parsed.pathname).replace("/scoreboard/", "/");
    if (!/^\/i\/[\w/.-]+\.png$/i.test(image)) return null;
    const id = createHash("sha256").update(image).digest("hex").slice(0, 16);
    if (this.done.has(id)) return `${this.base}/logos/${id}.png`;
    this.queue.set(id, image);
    return null;
  };

  get waiting(): number { return this.queue.size; }

  async tick(now = Date.now()): Promise<void> {
    if (this.busy || now - this.lastAt < GAP_MS) return;
    const next = [...this.queue].find(([id]) => (this.retryAt.get(id) ?? 0) <= now);
    if (!next) return;
    const [id, image] = next;
    this.busy = true;
    this.lastAt = now;
    try {
      const response = await this.fetchImpl(`${IMAGES}/combiner/i?img=${image}&h=128&w=128`, { signal: AbortSignal.timeout(15_000), redirect: "error" });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      const bytes = new Uint8Array(await response.arrayBuffer());
      if (bytes.length > MAX_BYTES || !PNG.equals(bytes.subarray(0, 4))) throw new Error("not a small PNG");
      await this.put({ key: `logos/${id}.png`, body: bytes, type: "image/png", cache: "public, max-age=2592000" });
      this.queue.delete(id);
      this.done.add(id);
      this.save();
    } catch (error) {
      this.retryAt.set(id, now + RETRY_MS);
      log.info("logo_skipped", { image, error: error instanceof Error ? error.message : String(error) });
    } finally { this.busy = false; }
  }

  private save(): void {
    if (!this.path) return;
    mkdirSync(dirname(this.path), { recursive: true });
    writeFileSync(`${this.path}.tmp`, JSON.stringify([...this.done]));
    renameSync(`${this.path}.tmp`, this.path);
  }
}
