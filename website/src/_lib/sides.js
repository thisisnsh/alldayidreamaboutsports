// Who plays whom in the pictures of the app: real teams with their badges and
// colors, always from the page's own sport. Only the scores are made up, see app.js.
import { readFileSync } from "node:fs";
import { teamColors, glow, known } from "./color.js";
import { hash } from "./features.js";
import { matchFor, isField, SPORTS } from "./app.js";

const read = (name) => JSON.parse(readFileSync(new URL(`../_data/${name}.json`, import.meta.url), "utf8"));
const teams = read("teams"), leagues = read("leagues"), tints = read("tints");

const plain = (name) => name.replace(/ (Women|Under-19s)$/, "");
const team = (t) => ({ code: t.code || t.name.slice(0, 3).toUpperCase(), name: plain(t.shortName || t.displayName), crest: t.crest, color: glow(teamColors(t, tints))[0] });
// A league's list has only names and badges, so the letters come from the name.
const listed = (t) => {
  if (t.slug) return team(teams.find((x) => x.slug === t.slug));
  const name = plain(t.name), words = name.replace(/[^\p{L}\d ]/gu, "").split(" ").filter((w) => !/^(FC|SC|CD|de|the)$/i.test(w));
  return { code: (words.length > 2 ? words.slice(0, 3).map((w) => w[0]).join("") : words[0].slice(0, 3)).toUpperCase(), name, crest: t.crest, color: known(t.name) || tints[t.crest?.split("/").pop().replace(".webp", "")] || undefined };
};
const inLeague = (id) => {
  const league = leagues.find((l) => l.id === id), list = league.roster?.map(listed) || teams.filter((t) => t.leagueId === id).map(team);
  const drawn = list.filter((t) => t.crest);
  return drawn.length >= 4 ? drawn : list;
};
const bySlug = (slugs) => slugs.map((s) => team(teams.find((t) => t.slug === s)));

const CLUBS = ["arsenal", "liverpool", "manchester-city", "manchester-united", "chelsea", "tottenham", "real-madrid", "barcelona", "atletico-madrid", "bayern-munchen", "borussia-dortmund", "inter", "ac-milan", "juventus", "napoli", "paris-saint-germain"];
const WOMEN = /^(United States|USA|Spain|England|Germany|France|Sweden|Japan|Brazil|Canada|Netherlands|Australia|Italy|Norway|Denmark)$/;
const nations = () => teams.filter((t) => t.leagueId === "world-cup").map(team);
const cricketNations = () => teams.filter((t) => t.sport === "cricket" && t.national).map(team);
/** The best known teams of a sport. */
const IN_SPORT = {
  football: () => bySlug(CLUBS), cricket: cricketNations, basketball: () => inLeague("nba"), "american-football": () => inLeague("nfl"), baseball: () => inLeague("mlb"),
  hockey: () => inLeague("nhl"), "rugby-union": () => inLeague("npc-rugby"), "rugby-league": () => inLeague("nrl"), "australian-football": () => inLeague("afl"),
};
const poolOf = (id) => (id === "international-football" ? nations() : id === "womens-international-football" ? inLeague(id).filter((t) => WOMEN.test(t.name)) : inLeague(id));
const STYLE = {
  "ranji-trophy": { long: true }, "county-cricket": { long: true }, "sheffield-shield": { long: true }, "a-team-cricket": { long: true },
  wnba: { small: true }, "womens-college-basketball": { small: true },
};

/** The same numbers for the same page on every build. */
export const seeded = (text) => { let s = hash(text); return () => { s = (s + 0x6d2b79f5) | 0; let t = Math.imul(s ^ (s >>> 15), 1 | s); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; };
const some = (list, seed, n) => { const rand = seeded(seed); return list.map((x) => [rand(), x]).sort((a, b) => a[0] - b[0]).slice(0, n).map((x) => x[1]); };

// What a page needs to make its match, small enough to go in the page: the build
// makes one, and shuffle.js another on every visit.
export const teamGame = (t) => {
  const own = team(t), all = t.national ? (t.leagueId === "womens-international-football" ? poolOf(t.leagueId) : t.sport === "cricket" ? cricketNations() : nations()) : poolOf(t.leagueId);
  return { sport: t.sport, home: own, pool: some(all.filter((x) => x.name !== own.name), t.slug, 14), ...STYLE[t.leagueId] };
};
export const leagueGame = (l) => (isField(l.sport) ? { sport: l.sport, series: l.id } : { sport: l.sport, pool: some(poolOf(l.id), l.slug, 16), ...STYLE[l.id] });
export const sportGame = (sport) => ({ sport, ...(IN_SPORT[sport] ? { pool: some(IN_SPORT[sport](), sport, 16) } : {}) });
export const playGame = ({ sport, ...game }, seed) => matchFor(sport, { ...game, rand: seeded(seed) });
export const allGames = () => Object.fromEntries(SPORTS.map((s) => [s, sportGame(s)]));
