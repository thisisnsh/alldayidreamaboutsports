import { API, API_2 } from "./address.ts";
import type { Feed } from "./types.ts";

const SITE = `${API}/site/v2/sports`;
const HEADER = `${API_2}/v2/scoreboard/header?region=us&lang=en`;

function scoreboard(
  key: string, sport: string, name: string, path: string,
  options: { query?: string; liveSeconds?: number; filterDay?: boolean; extra?: boolean; reach?: number } = {},
): Feed {
  return {
    key, sport, name, shape: "scoreboard",
    url: `${SITE}/${path}/scoreboard?${options.query ?? "limit=500"}`,
    liveSeconds: options.liveSeconds ?? 10,
    filterDay: options.filterDay ?? false,
    extra: options.extra ?? false,
    reach: options.reach ?? 1,
  };
}

/** Every feed the collector can read. Adding a league is one line here. */
export const FEEDS: Feed[] = [
  // One request covers every football competition the source has. Two days each
  // way, because the app's UTC days straddle five US Eastern ones. The same goes
  // for anything played far from America.
  scoreboard("football", "football", "Football", "soccer/all", { query: "limit=1000", reach: 2 }),

  { key: "cricket", sport: "cricket", name: "Cricket", shape: "header", url: `${HEADER}&sport=cricket`, liveSeconds: 15 },

  scoreboard("tennis", "tennis", "Tennis", "tennis/all", { liveSeconds: 20, filterDay: true, reach: 2 }),

  scoreboard("basketball-nba", "basketball", "NBA", "basketball/nba", { liveSeconds: 15 }),
  scoreboard("basketball-wnba", "basketball", "WNBA", "basketball/wnba", { liveSeconds: 20 }),
  scoreboard("basketball-fiba", "basketball", "FIBA", "basketball/fiba", { liveSeconds: 20 }),
  scoreboard("basketball-ncaam", "basketball", "NCAA Men", "basketball/mens-college-basketball", { query: "groups=50&limit=500", liveSeconds: 30 }),
  scoreboard("basketball-ncaaw", "basketball", "NCAA Women", "basketball/womens-college-basketball", { query: "groups=50&limit=500", liveSeconds: 30, extra: true }),
  scoreboard("basketball-nbl", "basketball", "NBL Australia", "basketball/nbl", { liveSeconds: 30, extra: true }),

  scoreboard("american-football-nfl", "american-football", "NFL", "football/nfl", { liveSeconds: 15 }),
  scoreboard("american-football-ncaa", "american-football", "College Football", "football/college-football", { query: "groups=80&limit=500", liveSeconds: 30 }),
  scoreboard("american-football-ufl", "american-football", "UFL", "football/ufl", { liveSeconds: 30, extra: true }),

  scoreboard("baseball-mlb", "baseball", "MLB", "baseball/mlb", { liveSeconds: 15 }),
  scoreboard("hockey-nhl", "hockey", "NHL", "hockey/nhl", { liveSeconds: 15 }),

  scoreboard("rugby-union", "rugby-union", "Rugby Union", "rugby/all", { liveSeconds: 20, reach: 2 }),
  scoreboard("rugby-league-nrl", "rugby-league", "NRL", "rugby-league/3", { liveSeconds: 20, reach: 2 }),
  scoreboard("australian-football-afl", "australian-football", "AFL", "australian-football/afl", { liveSeconds: 20, reach: 2 }),

  scoreboard("racing-f1", "racing", "Formula 1", "racing/f1", { liveSeconds: 20, filterDay: true, reach: 2 }),
  scoreboard("racing-nascar", "racing", "NASCAR Cup", "racing/nascar-premier", { liveSeconds: 30, filterDay: true, extra: true }),
  scoreboard("racing-indycar", "racing", "IndyCar", "racing/irl", { liveSeconds: 30, filterDay: true, extra: true }),

  scoreboard("mma", "mma", "MMA", "mma/all", { liveSeconds: 30, reach: 2 }),

  scoreboard("golf-pga", "golf", "PGA Tour", "golf/pga", { liveSeconds: 120 }),
  scoreboard("golf-dpworld", "golf", "DP World Tour", "golf/eur", { liveSeconds: 120 }),
  scoreboard("golf-lpga", "golf", "LPGA", "golf/lpga", { liveSeconds: 120, extra: true }),
  scoreboard("golf-liv", "golf", "LIV Golf", "golf/liv", { liveSeconds: 120, extra: true }),

  scoreboard("lacrosse-nll", "lacrosse", "NLL", "lacrosse/nll", { liveSeconds: 30, extra: true }),
];

/**
 * Nothing means the default feeds, `all` means every one, and
 * `football,basketball-nba` picks by sport or by feed key.
 */
export function selectFeeds(filter: string | undefined, feeds = FEEDS): Feed[] {
  const wanted = (filter ?? "").split(",").map((s) => s.trim()).filter(Boolean);
  if (!wanted.length) return feeds.filter((f) => !f.extra);
  if (wanted.includes("all")) return feeds;
  const unknown = wanted.filter((w) => !feeds.some((f) => f.key === w || f.sport === w));
  if (unknown.length) throw new Error(`Unknown feed or sport: ${unknown.join(", ")}`);
  return feeds.filter((f) => wanted.includes(f.key) || wanted.includes(f.sport));
}
