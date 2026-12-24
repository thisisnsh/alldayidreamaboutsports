import type { Feed } from "./types.ts";

const MAX_BYTES = 32 * 1024 * 1024;
const TIMEOUT_MS = 15_000;

/** The source asked us to slow down (429) or refused (403). */
export class Throttled extends Error {
  retryAfterMs: number | null;
  constructor(status: number, retryAfterMs: number | null) {
    super(`HTTP ${status}`);
    this.retryAfterMs = retryAfterMs;
  }
}

export function feedUrl(feed: Feed, date: string): string {
  const url = new URL(feed.url);
  url.searchParams.set("dates", date.replaceAll("-", ""));
  return url.href;
}

function retryAfter(value: string | null, now = Date.now()): number | null {
  if (!value) return null;
  const seconds = Number(value);
  if (Number.isFinite(seconds)) return Math.max(0, seconds * 1000);
  const at = Date.parse(value);
  return Number.isFinite(at) ? Math.max(0, at - now) : null;
}

export const fetchFeed = (feed: Feed, date: string, fetchImpl: typeof fetch = fetch): Promise<unknown> =>
  fetchJson(feedUrl(feed, date), fetchImpl);

export async function fetchJson(url: string, fetchImpl: typeof fetch = fetch): Promise<unknown> {
  const response = await fetchImpl(url, {
    headers: { accept: "application/json", "user-agent": "sports-scores/0.1" },
    redirect: "error",
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
  if (!response.ok) {
    await response.body?.cancel();
    if (response.status === 429 || response.status === 403) {
      throw new Throttled(response.status, retryAfter(response.headers.get("retry-after")));
    }
    throw new Error(`HTTP ${response.status}`);
  }
  const chunks: Uint8Array[] = [];
  let size = 0;
  for await (const chunk of response.body ?? []) {
    size += chunk.byteLength;
    if (size > MAX_BYTES) throw new Error("Response too large");
    chunks.push(chunk);
  }
  return JSON.parse(Buffer.concat(chunks).toString("utf8"));
}
