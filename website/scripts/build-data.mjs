#!/usr/bin/env node
/**
 * Generates src/_data/sports.json (every sport the app covers, its
 * competitions and what it can alert on) from the catalog bundled with the
 * app, so the site never claims more than the app has.
 *
 * Run it after updating app/Resources/SeedCatalog.json and commit the output:
 *
 *   npm run data
 *
 * The league and team records (leagues.json, teams.json and the *Extras files)
 * are written by hand. Badges and colors come from build-badges.mjs.
 */
import { readFileSync, writeFileSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const catalog = JSON.parse(readFileSync(join(ROOT, "..", "app", "Resources", "SeedCatalog.json"), "utf8"));

const sports = catalog.sports.map((sport) => ({
  id: sport.id,
  name: sport.name,
  // "events": the whole competition is the thing you follow.
  follow: sport.follow,
  competitions: sport.leagues.map((league) => ({ name: league.name, count: new Set(league.teams.map((team) => team.name)).size })),
  followable: new Set(sport.leagues.flatMap((league) => league.teams.map((team) => team.id))).size,
  alerts: sport.events.map((event) => event.label),
  // 1 = Big moments, 2 = Key moments, 3 = Everything.
  levels: sport.events.map((event) => event.level),
}));

writeFileSync(join(ROOT, "src", "_data", "sports.json"), JSON.stringify(sports, null, 2) + "\n");
console.log(`${sports.length} sports, ${sports.reduce((n, s) => n + s.followable, 0)} teams, players and events`);
