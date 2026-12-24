import { createServer, type Server } from "node:http";
import { isDay, sourceDay } from "./day.ts";
import { log } from "./log.ts";
import type { Store } from "./store.ts";
import type { Feed, Match } from "./types.ts";

function filter(matches: Match[], query: URLSearchParams): Match[] {
  const lower = (key: string) => query.get(key)?.trim().toLowerCase() || null;
  const sport = lower("sport"), league = lower("league"), team = lower("team"), status = lower("status");
  return matches.filter((m) =>
    (!sport || m.sport === sport)
    && (!status || m.status === status)
    && (!league || m.league.id === league || m.league.name.toLowerCase().includes(league))
    && (!team || m.competitors.some((c) =>
      c.id === team || c.name.toLowerCase().includes(team) || c.abbreviation?.toLowerCase() === team)));
}

/** Read-only JSON over HTTP. */
export function createApi(store: Store, health: () => { ok: boolean }, feeds: Feed[]): Server {
  const route = async (url: URL): Promise<[number, unknown]> => {
    const path = url.pathname.replace(/\/+$/, "") || "/";
    if (path === "/health") {
      const status = health();
      return [status.ok ? 200 : 503, status];
    }
    if (path === "/feeds") return [200, feeds.map(({ key, sport, name, liveSeconds }) => ({ key, sport, name, liveSeconds }))];
    if (path === "/live") return [200, { matches: filter(store.live(), url.searchParams) }];
    if (path === "/matches") {
      const date = url.searchParams.get("date") ?? sourceDay(Date.now());
      if (!isDay(date)) return [400, { error: "date must be YYYY-MM-DD" }];
      return [200, { date, matches: filter(await store.day(date), url.searchParams) }];
    }
    if (path.startsWith("/matches/")) {
      const id = decodeURIComponent(path.slice("/matches/".length));
      const match = store.current().find((m) => m.id === id);
      return match ? [200, match] : [404, { error: "not found" }];
    }
    return [404, { error: "not found", routes: ["/health", "/feeds", "/live", "/matches", "/matches/{id}"] }];
  };

  return createServer((request, response) => {
    const send = (code: number, body: unknown) => {
      response.writeHead(code, { "content-type": "application/json; charset=utf-8", "cache-control": "no-store" });
      response.end(JSON.stringify(body));
    };
    if (request.method !== "GET") return send(405, { error: "GET only" });
    let url: URL;
    try {
      url = new URL(request.url ?? "/", "http://localhost");
      decodeURIComponent(url.pathname);
    } catch { return send(400, { error: "bad url" }); }
    route(url).then(([code, body]) => send(code, body), (error) => {
      log.warn("request_failed", { path: url.pathname, error: String(error) });
      send(500, { error: "internal error" });
    });
  });
}
