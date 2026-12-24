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
 * The club, nation and league pages (leagues.json, teams.json, the *Extras
 * files and src/assets/crests/) are written by hand.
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
  competitions: sport.leagues.map((league) => ({ name: league.name, count: league.teams.length })),
  followable: new Set(sport.leagues.flatMap((league) => league.teams.map((team) => team.id))).size,
  alerts: sport.events.map((event) => event.label),
}));

writeFileSync(join(ROOT, "src", "_data", "sports.json"), JSON.stringify(sports, null, 2) + "\n");
console.log(`${sports.length} sports, ${sports.reduce((n, s) => n + s.followable, 0)} teams, players and events`);
