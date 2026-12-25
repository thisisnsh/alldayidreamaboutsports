#!/usr/bin/env node
/**
 * Makes the badge images and their colors.
 *
 *   npm run badges                 # colors only, from the images already here
 *   npm run badges -- <folder>     # also adds missing images
 *
 * <folder> holds a copy of the app's published files: v2/catalog.json and
 * logos/. A team in teams.json, or a league in leagues.json, that has no image
 * yet is looked up there by sport, league and name.
 *
 * Writes src/assets/crests/*.webp and src/_data/tints.json, both committed.
 * Needs cwebp and dwebp (brew install webp). The site build itself does not.
 */
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const SRC = join(dirname(fileURLToPath(import.meta.url)), "..", "src");
const read = (path) => JSON.parse(readFileSync(path, "utf8"));
const teams = read(join(SRC, "_data", "teams.json"));
const leagues = read(join(SRC, "_data", "leagues.json"));
const folder = process.argv[2];
// Names that the site spells better than the app's list does.
const ALIAS = { "Bodø/Glimt": "Bodo/Glimt" };

/* ── missing images ───────────────────────────────────────────────────── */
if (folder) {
  const catalog = read(join(folder, "v2", "catalog.json"));
  const find = (sport, league) => catalog.sports.find((s) => s.id === sport)?.leagues.find((l) => l.name === league);
  // A league's page can have a better known name than its list in the app.
  const listOf = (league) => find(league.sport, league.catalog || league.name);
  const logoOf = (list, name) => list?.teams.find((t) => t.name.toLowerCase() === name.toLowerCase() || t.name === ALIAS[name])?.logo;
  const add = (crest, logo, name) => {
    const out = crest && join(SRC, crest);
    if (!out || existsSync(out)) return;
    const file = logo && join(folder, "logos", logo.split("/").pop());
    if (!file || !existsSync(file)) return console.warn(`no badge for ${name}`);
    execFileSync("cwebp", ["-quiet", "-q", "86", "-alpha_q", "90", file, "-o", out]);
  };
  for (const team of teams) {
    const league = leagues.find((l) => l.id === team.leagueId);
    add(team.crest, logoOf(league ? listOf(league) : find("cricket", "International"), team.name), team.name);
  }
  for (const league of leagues) {
    const source = listOf(league);
    if (league.crest) add(league.crest, source?.logo, league.name);
    for (const team of league.roster || []) add(team.crest, logoOf(source, team.name), team.name);
  }
}

/* ── colors: the same rule as app/Sources/Services/BadgeTint.swift ────── */
const SIDE = 24;

function hsv(r, g, b) {
  const high = Math.max(r, g, b), spread = high - Math.min(r, g, b);
  if (!high || !spread) return [0, 0, high];
  const sixth = high === r ? (g - b) / spread : high === g ? 2 + (b - r) / spread : 4 + (r - g) / spread;
  return [(sixth * 60 + 360) % 360, spread / high, high];
}

function tint(file) {
  const pam = execFileSync("dwebp", ["-quiet", "-scale", SIDE, SIDE, "-pam", file, "-o", "-"]);
  const px = pam.subarray(pam.indexOf("ENDHDR\n") + 7);
  const bins = Array.from({ length: 12 }, () => [0, 0, 0, 0]);
  let opaque = 0;
  for (let i = 0; i < px.length; i += 4) {
    if (px[i + 3] <= 128) continue;
    opaque++;
    const [r, g, b] = [px[i] / 255, px[i + 1] / 255, px[i + 2] / 255];
    const [hue, saturation, value] = hsv(r, g, b);
    if (saturation <= 0.25 || value <= 0.18) continue;
    // Gold is trim on most badges, so it only wins where there is little else.
    const weight = saturation * value * (hue >= 15 && hue <= 65 ? 0.2 : 1);
    const bin = bins[Math.floor((hue + 15) / 30) % 12];
    bin[0] += weight; bin[1] += r * weight; bin[2] += g * weight; bin[3] += b * weight;
  }
  const best = bins.reduce((a, b) => (b[0] > a[0] ? b : a));
  if (!opaque || best[0] / opaque <= 0.04) return null;
  const rgb = best.slice(1).map((x) => x / best[0]);
  // Navy and maroon vanish on a dark page: bring them up without changing hue.
  const high = Math.max(...rgb), scale = high < 0.7 ? 0.7 / high : 1;
  return "#" + rgb.map((x) => Math.round(x * scale * 255).toString(16).padStart(2, "0")).join("");
}

const tints = {};
for (const { slug, crest } of teams) {
  const file = crest && join(SRC, crest);
  if (!file) tints[slug] = null;
  else if (existsSync(file)) tints[slug] = tint(file);
}
// Teams that are only in a league's list still play in the pictures of the app.
for (const { slug, crest } of leagues.flatMap((l) => l.roster || [])) {
  if (!slug && crest && existsSync(join(SRC, crest))) tints[crest.split("/").pop().replace(".webp", "")] = tint(join(SRC, crest));
}
writeFileSync(join(SRC, "_data", "tints.json"), JSON.stringify(tints, null, 2) + "\n");
const plain = Object.values(tints).filter((x) => !x).length;
console.log(`${Object.keys(tints).length} badges, ${plain} without a color of their own`);
