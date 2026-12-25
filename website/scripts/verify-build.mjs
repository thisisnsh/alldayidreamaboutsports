#!/usr/bin/env node
/**
 * Checks SEO metadata, crawlability and content over the built _site/.
 * Runs in CI, so it must not touch the network.
 *
 *   node scripts/verify-build.mjs
 */
import { readFileSync, existsSync, readdirSync, statSync } from "node:fs";
import { join, dirname, relative } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const SITE = join(ROOT, "_site");
const ORIGIN = "https://alldayidreamaboutsports.com";
const DATA = join(ROOT, "src", "_data");
const EM_DASH = String.fromCodePoint(0x2014);

const fail = [];
const check = (ok, msg) => { if (!ok) fail.push(msg); };
// Nunjucks escapes attributes; JSON-LD contains the original text.
const decodeHtml = (value) => value?.replace(/&(?:amp|lt|gt|quot|apos|#39|#x27);/g,
  (entity) => ({ "&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": '"', "&apos;": "'", "&#39;": "'", "&#x27;": "'" })[entity]);

function walk(dir, out = []) {
  for (const name of readdirSync(dir)) {
    const p = join(dir, name);
    if (statSync(p).isDirectory()) walk(p, out);
    else out.push(p);
  }
  return out;
}

if (!existsSync(SITE)) {
  console.error("_site/ does not exist - run `npx @11ty/eleventy` first.");
  process.exit(1);
}

const files = walk(SITE);
const htmlFiles = files.filter((f) => f.endsWith(".html"));

/* ── catalog and authored content ─────────────────────────────────────── */
const leagues = JSON.parse(readFileSync(join(DATA, "leagues.json"), "utf8"));
const teams = JSON.parse(readFileSync(join(DATA, "teams.json"), "utf8"));
const extras = JSON.parse(readFileSync(join(DATA, "teamExtras.json"), "utf8"));
// Ids are names from the page address, never numbers from somewhere else.
for (const { id, slug, crest } of [...teams, ...leagues]) check(typeof id === "string" && !/\/(league-)?\d+\.webp$/.test(crest || ""), `${slug}: has a number for an id or badge`);
const leagueIds = new Set(leagues.map((league) => league.id));
const teamById = new Map(teams.map((team) => [team.id, team]));
const slugs = new Set();
const blurbs = new Set();
const tints = JSON.parse(readFileSync(join(DATA, "tints.json"), "utf8"));
const sports = JSON.parse(readFileSync(join(DATA, "sports.json"), "utf8"));
const posts = readdirSync(join(ROOT, "src", "blog")).filter((f) => f.endsWith(".md"));
const { default: look } = await import("../src/_data/look.js");
const { default: sportPages } = await import("../src/_data/sportPages.js");
const [teamAbout, teamPeople, leagueAbout, sportAbout] = ["teamAbout", "teamPeople", "leagueAbout", "sportAbout"].map((f) => JSON.parse(readFileSync(join(DATA, `${f}.json`), "utf8")));
const told = (what, x) => {
  check(x?.about?.length > 1 && x.about.join(" ").length > 400, `${what}: no About, see the *About.json files`);
  check(x?.faq?.length >= 4, `${what}: too few questions of its own`);
  check(!!x?.wiki, `${what}: no article for its facts`);
};
const { default: leagueFacts } = await import("../src/_data/leagueFacts.js");
const { default: rivals } = await import("../src/_data/rivals.js");

check(teamById.size === teams.length, "duplicate team id in teams.json");
for (const team of teams) {
  check(!slugs.has(team.slug), `duplicate team slug: ${team.slug}`);
  slugs.add(team.slug);
  check(leagueIds.has(team.leagueId) || (team.sport === "cricket" && team.national), `${team.displayName}: unknown league ${team.leagueId}`);
  check(team.crest === null || existsSync(join(ROOT, "src", team.crest)), `${team.slug}: no badge at ${team.crest}`);
  check(team.slug in tints, `${team.slug}: no color, run npm run badges`);
  check(!!team.colors || team.sport === "football", `${team.slug}: missing its two colors`);

  told(team.slug, teamAbout[team.slug]);
  const people = teamPeople.teams[team.slug], squad = Object.values(people?.players || {}).flat().map((p) => p[1]);
  check(!!people, `${team.slug}: missing from teamPeople.json`);
  check(people?.events?.length > 3, `${team.slug}: too few events in teamPeople.json`);
  for (const name of people?.stars || []) check(squad.includes(name), `${team.slug}: ${name} is a star but not in the squad`);
  const authored = extras[String(team.id)], first = teamAbout[team.slug]?.about?.[0];
  check(!blurbs.has(first), `${team.slug}: same About as another team`);
  blurbs.add(first);
  const relatedIds = new Set();
  for (const id of authored?.related || []) {
    const related = teamById.get(id);
    check(id !== team.id, `${team.displayName}: related list includes itself`);
    check(!relatedIds.has(id), `${team.displayName}: duplicate related team ${id}`);
    relatedIds.add(id);
    check(!!related, `${team.displayName}: unknown related team ${id}`);
    check(
      !related || related.leagueId === team.leagueId,
      `${team.displayName}: related team ${related?.displayName || id} is in another competition`
    );
  }
}
for (const id of Object.keys(extras)) {
  check(teamById.has(id) || teamById.has(Number(id)), `teamExtras has orphan record ${id}`);
}

for (const { id, alerts, levels } of sports) {
  told(id, sportAbout[id]);
  check(!!look[id], `${id}: missing from look.js`);
  check(!!sportPages[id], `${id}: missing from sportPages.js`);
  check(alerts.length === levels?.length, `${id}: alerts and levels differ, run npm run data`);
  check(sportPages[id]?.scoring?.length > 0, `${id}: sportPages.js doesn't say how it is scored`);
  for (const art of ["wide", "square"]) {
    check(existsSync(join(SITE, "assets", "art", `${art}-${id}.svg`)), `${id}: missing its ${art} picture, see src/art.11ty.js`);
  }
  for (const post of sportPages[id]?.posts || []) check(posts.includes(`${post}.md`), `${id}: unknown post ${post}`);
}

for (const { id, slug, roster } of leagues) {
  told(slug, leagueAbout[id]);
  check(leagueFacts[id]?.length === 4, `${slug}: missing from leagueFacts.js`);
  for (const t of roster || []) {
    check(!t.crest || existsSync(join(ROOT, "src", t.crest)), `${slug}: no badge for ${t.name}`);
    check(!t.slug || slugs.has(t.slug), `${slug}: ${t.name} links to a page that does not exist`);
  }
}
for (const post of posts) {
  const [, rival] = readFileSync(join(ROOT, "src", "blog", post), "utf8").match(/^rival: "?([\w-]+)/m) || [];
  check(!rival || !!rivals[rival], `${post}: ${rival} is missing from rivals.js`);
}

/* ── the page count ───────────────────────────────────────────────────── */
// Home, four lists (sports, leagues, teams, blog), questions, support, privacy
// and 404, then one page per sport, league, team and post, plus the
// redirect stubs for old addresses (STUBS), which are copied rather than rendered.
const APP_STORE = "https://apps.apple.com/app/all-day-i-dream-about-sports/id6818873010";
const STUBS = ["/privacy.html", "/comingsoon/", "/sports/formula-1/"];
const isStub = (file) => STUBS.includes(("/" + relative(SITE, file)).replace(/index\.html$/, ""));
const EXPECTED_PAGES = 9 + sports.length + leagues.length + teams.length + posts.length;
const stub = htmlFiles.filter(isStub).length;
check(
  htmlFiles.length - stub === EXPECTED_PAGES,
  `expected ${EXPECTED_PAGES} rendered pages, found ${htmlFiles.length - stub}`
);

/* ── the files Pages cannot do without ────────────────────────────────── */
for (const f of ["CNAME", ".nojekyll", "robots.txt", "sitemap.xml", "style.css", "script.js", "hero.js", "ball.js", "app.js", "sides.js", "shuffle.js", "feed.xml", "favicon.ico", "assets/app-icon.png", "privacy.html"]) {
  check(existsSync(join(SITE, f)), `missing ${f} in _site/`);
}

check(stub === STUBS.length, "missing a redirect stub");
check(readFileSync(join(SITE, "comingsoon", "index.html"), "utf8").includes(`url=${APP_STORE}`),
  "/comingsoon/ must redirect to the App Store");
for (const file of files.filter((f) => /\.(html|js|css)$/.test(f))) {
  const source = readFileSync(file, "utf8");
  check(!/download(?:-staging)?\.alldayidreamaboutsports\.com/.test(source),
    `${relative(SITE, file)}: references a retired download hostname`);
  check(!/bgvideo|videobg|video-loading/.test(source),
    `${relative(SITE, file)}: still contains the retired background video`);
}

/* ── every sitemap <loc> is a page that actually built ────────────────── */
const sitemap = readFileSync(join(SITE, "sitemap.xml"), "utf8");
const locs = [...sitemap.matchAll(/<loc>([^<]+)<\/loc>/g)].map((m) => m[1]);
check(new Set(locs).size === locs.length, "sitemap contains duplicate URLs");
const built = new Set(
  htmlFiles.map((f) => {
    const rel = "/" + relative(SITE, f).split("/").join("/");
    return rel.endsWith("/index.html") ? rel.slice(0, -"index.html".length) : rel;
  })
);
for (const loc of locs) {
  check(loc.startsWith(`${ORIGIN}/`), `sitemap lists a noncanonical origin: ${loc}`);
  const path = loc.replace(ORIGIN, "");
  check(built.has(path), `sitemap lists ${loc} but ${path} did not build`);
}

/* ── per-page assertions ──────────────────────────────────────────────── */
const titles = new Map();
const descs = new Map();
const internalLinks = new Map(); // href → the pages that link to it
const noindex = new Set();
const fragments = new Map(htmlFiles.map((file) => {
  const rel = "/" + relative(SITE, file);
  const url = rel.endsWith("/index.html") ? rel.slice(0, -"index.html".length) : rel;
  const html = readFileSync(file, "utf8");
  const ids = [...html.matchAll(/\bid="([^"]+)"/g)].map((m) => m[1]);
  check(new Set(ids).size === ids.length, `${url}: duplicate element ids`);
  return [url, new Set(ids)];
}));

for (const file of htmlFiles) {
  const rel = "/" + relative(SITE, file);
  const html = readFileSync(file, "utf8");
  if (isStub(file)) continue;

  const url = rel.endsWith("/index.html") ? rel.slice(0, -"index.html".length) : rel;
  const isNoindex = /<meta name="robots" content="noindex/.test(html);
  if (isNoindex) noindex.add(url);

  check(!html.includes(EM_DASH), `${url}: contains an em dash`);
  check(!/\b(?:undefined|NaN|\[object Object\])\b/.test(html.replace(/<script[\s\S]*?<\/script>/g, "")), `${url}: prints a missing value`);
  check(!/youtube|fonts\.googleapis/i.test(html), `${url}: loads or links the retired video or web fonts`);
  for (const match of html.matchAll(/<a\b[^>]*href="([^"]+)"[^>]*>(?:(?!<\/a>)[\s\S])*?(?:Download|App Store)[^<]*<\/a>/g)) {
    check(match[1] === APP_STORE, `${url}: download button does not point to the App Store`);
  }
  check(!/coming to the (?:mac )?app store|launching on|comingsoon/i.test(html), `${url}: still announces a pending launch`);

  const h1 = html.match(/<h1[\s>]/g) || [];
  check(h1.length === 1, `${url}: expected exactly one <h1>, found ${h1.length}`);

  const title = (html.match(/<title>([\s\S]*?)<\/title>/) || [])[1];
  check(!!title, `${url}: no <title>`);
  if (title && !isNoindex) {
    if (titles.has(title)) fail.push(`duplicate <title> on ${url} and ${titles.get(title)}: ${title}`);
    else titles.set(title, url);
  }

  const desc = (html.match(/<meta name="description" content="([\s\S]*?)" \/>/) || [])[1];
  check(!!desc, `${url}: no meta description`);
  if (desc && !isNoindex) {
    if (descs.has(desc)) fail.push(`duplicate meta description on ${url} and ${descs.get(desc)}`);
    else descs.set(desc, url);
  }

  check(
    html.includes(`<link rel="canonical" href="${ORIGIN}${url}" />`),
    `${url}: canonical is missing or points elsewhere`
  );
  check(html.includes(`<meta property="og:url" content="${ORIGIN}${url}" />`),
    `${url}: social URL differs from canonical`);

  // Every JSON-LD block on the page has to parse.
  const schemaBlocks = [...html.matchAll(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/g)];
  check(schemaBlocks.length > 0, `${url}: missing structured data`);
  for (const m of schemaBlocks) {
    try {
      const graph = JSON.parse(m[1])["@graph"];
      check(Array.isArray(graph) && graph.length >= 5, `${url}: @graph looks short`);
      const webpage = graph.find((node) => node["@id"] === `${ORIGIN}${url}#webpage`);
      check(webpage?.url === `${ORIGIN}${url}`, `${url}: schema page URL differs from canonical`);
      check(webpage?.description === decodeHtml(desc), `${url}: schema description differs from meta description`);
      const post = graph.find((node) => node["@type"] === "BlogPosting");
      check(!!post === /^\/blog\/./.test(url), `${url}: only posts are BlogPostings`);
      const directory = graph.find((node) => node["@type"] === "ItemList");
      if (url === "/teams/" || url === "/leagues/") {
        const expected = url === "/teams/" ? teams : leagues;
        check(webpage?.["@type"] === "CollectionPage", `${url}: directory must be a CollectionPage`);
        check(webpage?.mainEntity?.["@id"] === directory?.["@id"], `${url}: page must reference its directory`);
        check(directory?.numberOfItems === expected.length, `${url}: wrong directory size`);
        check(directory?.itemListElement?.length === expected.length, `${url}: incomplete directory schema`);
        for (const [i, entry] of (directory?.itemListElement || []).entries()) {
          const record = expected[i];
          const path = url === "/teams/" ? `/teams/${record?.slug}/` : `/${record?.slug}/`;
          check(entry.position === i + 1, `${url}: invalid directory position`);
          check(entry.url === `${ORIGIN}${path}`, `${url}: wrong directory entry URL`);
          check(entry.name === (record?.displayName || record?.name), `${url}: wrong directory entry name`);
          check(html.includes(`href="${path}"`), `${url}: directory schema entry has no visible link`);
        }
      }
    } catch (e) {
      fail.push(`${url}: JSON-LD does not parse - ${e.message}`);
    }
  }

  // No third-party JavaScript anywhere on the site.
  for (const m of html.matchAll(/<script[^>]+src="(https?:)?\/\/([^"]+)"/g)) {
    fail.push(`${url}: third-party script from ${m[2]}`);
  }

  for (const m of html.matchAll(/href="(\/[^"#?]*)/g)) {
    const href = m[1];
    if (!internalLinks.has(href)) internalLinks.set(href, new Set());
    internalLinks.get(href).add(url);
  }

  for (const m of html.matchAll(/href="((?:\/[^"#?]*)?)#([^"]+)"/g)) {
    const target = m[1] || url;
    check(fragments.get(target)?.has(m[2]), `${url}: broken section link ${m[1]}#${m[2]}`);
  }
  for (const m of html.matchAll(/(?:<img\b[^>]*src="|srcset="|url\()(\/[^")]+)/g)) {
    check(existsSync(join(SITE, m[1])), `${url}: missing image ${m[1]}`);
  }
}

/* ── sitemap exactly covers the indexable pages ───────────────────────── */
const sitemapUrls = new Set(locs);
for (const url of built) {
  const indexable = !noindex.has(url) && !STUBS.includes(url);
  check(sitemapUrls.has(`${ORIGIN}${url}`) === indexable,
    indexable ? `indexable page missing from sitemap: ${url}` : `noindex page included in sitemap: ${url}`);
}

/* ── internal links all resolve ───────────────────────────────────────── */
const assets = new Set(files.map((f) => "/" + relative(SITE, f)));
for (const [href, from] of internalLinks) {
  const ok = built.has(href) || assets.has(href) || assets.has(href.replace(/\/$/, "/index.html"));
  check(ok, `dead internal link ${href} (from ${[...from][0]})`);
}

/* ── no orphans: every indexable page is linked from somewhere else ───── */
for (const url of built) {
  if (url === "/" || noindex.has(url) || STUBS.includes(url)) continue;
  const linkers = internalLinks.get(url);
  const external = linkers && [...linkers].some((from) => from !== url);
  check(external, `orphan: nothing links to ${url}`);
}

/* ── report ──────────────────────────────────────────────────────────── */
if (fail.length) {
  console.error(`\n${fail.length} problem(s):\n`);
  for (const f of fail.slice(0, 40)) console.error("  ✗ " + f);
  if (fail.length > 40) console.error(`  … and ${fail.length - 40} more`);
  process.exit(1);
}
console.log(
  `✓ ${htmlFiles.length - stub} pages, ${locs.length} sitemap urls, ` +
    `${titles.size} unique titles, ${descs.size} unique descriptions, ` +
    `${internalLinks.size} internal link targets - all resolve, no orphans.`
);
