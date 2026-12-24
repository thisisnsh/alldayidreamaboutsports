import { log } from "./log.ts";

/**
 * Checks in with an outside monitor so that silence
 * raises the alarm: a crash, a power cut or lost internet cannot report itself.
 * Trouble the collector can see is sent to `{url}/fail` once it has lasted two
 * checks, so a one-minute blip does not page anyone. No score data is sent.
 */
export class Heartbeat {
  private readonly url: string;
  private readonly healthy: () => boolean;
  private readonly fetchImpl: typeof fetch;
  private bad = 0;

  constructor(url: string, healthy: () => boolean, fetchImpl: typeof fetch = fetch) {
    if (!/^https?:$/.test(new URL(url).protocol)) throw new Error("HEARTBEAT_URL must be http(s)");
    this.url = url.replace(/\/+$/, "");
    this.healthy = healthy;
    this.fetchImpl = fetchImpl;
  }

  async beat(): Promise<void> {
    this.bad = this.healthy() ? 0 : this.bad + 1;
    if (this.bad === 1) return;
    try {
      const response = await this.fetchImpl(this.bad ? `${this.url}/fail` : this.url, { signal: AbortSignal.timeout(10_000) });
      await response.body?.cancel();
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
    } catch (error) {
      // The URL is a secret, so it is never logged.
      log.warn("heartbeat_failed", { error: error instanceof Error ? error.message : "unknown" });
    }
  }
}
