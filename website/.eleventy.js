import { teamColors, glow, apart } from "./src/_lib/color.js";
import { theLeague } from "./src/_lib/names.js";
import { scene, sign, inkOn } from "./src/_lib/art.js";
import * as app from "./src/_lib/app.js";
import { hash } from "./src/_lib/features.js";
import tints from "./src/_data/tints.json" with { type: "json" };

// 11ty config. Input is src/, output is _site/ — the same shape cuecard.dev
// uses, so the two sites stay easy to keep in step.
export default function (eleventyConfig) {
  // Static files that ship as-is. CNAME and .nojekyll are load-bearing:
  // without CNAME the custom domain drops, without .nojekyll Pages runs
  // Jekyll over the output and eats anything starting with an underscore.
  eleventyConfig.addPassthroughCopy({ "src/assets": "assets" });
  eleventyConfig.addPassthroughCopy("src/style.css");
  eleventyConfig.addPassthroughCopy("src/script.js");
  eleventyConfig.addPassthroughCopy("src/hero.js");
  eleventyConfig.addPassthroughCopy("src/ball.js");
  eleventyConfig.addPassthroughCopy({ "src/_lib/app.js": "app.js" });
  eleventyConfig.addPassthroughCopy("src/robots.txt");
  eleventyConfig.addPassthroughCopy("src/site.webmanifest");
  // Copied verbatim, never rendered: it is the noindex stub that redirects the
  // old /privacy.html URL to /privacy/, and must stay crawlable.
  eleventyConfig.addPassthroughCopy("src/privacy.html");
  eleventyConfig.ignores.add("src/privacy.html");
  // Same for the retired pre-launch page: old /comingsoon/ links now bounce
  // straight to the App Store listing.
  eleventyConfig.addPassthroughCopy("src/comingsoon/index.html");
  eleventyConfig.ignores.add("src/comingsoon/index.html");
  // Formula 1 moved when NASCAR and IndyCar joined its sport.
  eleventyConfig.addPassthroughCopy({ "src/sports/formula-1.html": "sports/formula-1/index.html" });
  eleventyConfig.ignores.add("src/sports/formula-1.html");
  eleventyConfig.addPassthroughCopy("src/*.png");
  eleventyConfig.addPassthroughCopy("src/*.ico");
  eleventyConfig.addPassthroughCopy({ "src/CNAME": "CNAME" });
  eleventyConfig.addPassthroughCopy({ "src/.nojekyll": ".nojekyll" });

  // Slug for a name that may carry accents or punctuation.
  eleventyConfig.addFilter("slugify", (s) =>
    String(s)
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .toLowerCase()
      .replace(/&/g, " and ")
      .replace(/[^a-z0-9]+/g, "-")
      .replace(/^-+|-+$/g, "")
  );

  // JSON-LD is emitted from data, so it has to be escaped for a <script> block.
  eleventyConfig.addFilter("jsonld", (obj) =>
    JSON.stringify(obj, null, 2).replace(/</g, "\\u003c")
  );

  eleventyConfig.addFilter("pad", (n) => String(n).padStart(2, "0"));

  eleventyConfig.addFilter("take", (arr, n) => (arr || []).slice(0, n));

  // Rotate a list by an offset, so "more clubs from this league" blocks on
  // sibling pages point at different siblings instead of all at the first six.
  eleventyConfig.addFilter("rotate", (arr, n) => {
    const a = arr || [];
    if (!a.length) return a;
    const k = ((n % a.length) + a.length) % a.length;
    return a.slice(k).concat(a.slice(0, k));
  });

  // Every sport spread through the list instead of league after league. Always
  // the same order, so a build changes nothing by itself.
  eleventyConfig.addFilter("mixed", (arr) => {
    const groups = new Map();
    for (const x of arr) groups.set(x.leagueId ?? x.leagueName, [...(groups.get(x.leagueId ?? x.leagueName) || []), x]);
    return [...groups.values()].flatMap((g) => g.map((x, i) => [(i + 0.5) / g.length + (x.slug.length % 7) / 1000, x])).sort((a, b) => a[0] - b[0]).map((p) => p[1]);
  });

  eleventyConfig.addFilter("reject", (arr, key, value) =>
    (arr || []).filter((x) => x[key] !== value)
  );

  eleventyConfig.addFilter("where", (arr, key, value) =>
    (arr || []).filter((x) => x[key] === value)
  );

  eleventyConfig.addFilter("find", (arr, key, value) =>
    (arr || []).find((x) => x[key] === value)
  );

  // Teams with a page whose league shows its whole list on its own page.
  eleventyConfig.addFilter("fromRosters", (teams, leagues, sport) =>
    teams.filter((t) => t.sport === sport && leagues.find((l) => l.id === t.leagueId)?.roster));

  // Other leagues for a league's page: the same sport first, starting after this
  // one, so the links form a chain.
  eleventyConfig.addFilter("near", (leagues, league, n) => {
    const at = leagues.findIndex((l) => l.id === league.id), rest = leagues.slice(at + 1).concat(leagues.slice(0, Math.max(at, 0)));
    return [...rest.filter((l) => l.sport === league.sport), ...rest.filter((l) => l.sport !== league.sport)].slice(0, n);
  });

  // Pull specific records out of a list, in the order the ids were given.
  eleventyConfig.addFilter("pickIds", (arr, ids) => {
    const byId = new Map((arr || []).map((x) => [x.id, x]));
    return (ids || []).map((id) => byId.get(id)).filter(Boolean);
  });

  eleventyConfig.addFilter("pickSlugs", (arr, slugs) => {
    const bySlug = new Map((arr || []).map((x) => [x.slug || x.fileSlug, x]));
    return (slugs || []).map((slug) => bySlug.get(slug)).filter(Boolean);
  });

  // Everything not named, so a new post is listed without touching the page.
  eleventyConfig.addFilter("besides", (arr, slugs) => (arr || []).filter((x) => !slugs.includes(x.fileSlug)));

  // A table wider than a phone scrolls by itself, not the page.
  eleventyConfig.amendLibrary("md", (md) => {
    md.renderer.rules.table_open = (tokens, at) => {
      let cols = 0;
      for (let i = at; tokens[i].type !== "thead_close"; i++) if (tokens[i].type === "th_open") cols++;
      return cols > 3 ? '<div class="scroll" tabindex="0" role="region" aria-label="Table"><table>' : '<div><table>';
    };
    md.renderer.rules.table_close = () => "</table></div>";
  });

  eleventyConfig.addFilter("teamColors", (team) => teamColors(team, tints));
  // The flat pictures, drawn into the page when they take a team's colors. The
  // plain ones are files, see src/art.11ty.js.
  eleventyConfig.addFilter("scene", (sport, options) => scene(sport, options));
  eleventyConfig.addFilter("sign", (sport, key) => sign(sport, key));
  // The app's screens. `match` is a sport's match for one page: a team's page puts
  // "your team" in it, in the team's colors, and other pages pick two made-up
  // teams by their address, so neighbours look different.
  eleventyConfig.addFilter("match", (sport, page, colors) => {
    const codes = Object.keys(app.TEAMS), from = hash(page) % codes.length, turned = codes.map((_, i) => codes[(from + i) % codes.length]);
    const far = (color) => turned.find((c) => apart(app.TEAMS[c][1], color) > 170);
    if (!app.matchOf(sport).sides?.[0].color) return app.matchOf(sport);
    if (!colors) return app.matchOf(sport, { home: turned[0], away: far(app.TEAMS[turned[0]][1]) });
    const [ground, mark] = apart(colors[0], "#ffffff") < 60 ? [colors[1], colors[0]] : colors;
    const you = { code: "YOU", name: "Your team", colors: [ground, apart(ground, mark) < 120 ? (inkOn(ground) === "#ffffff" ? "#ffffff" : "#0b1020") : mark] };
    const m = app.matchOf(sport, { home: you, away: far(glow([ground, ground])[0]) });
    m.sides[0].color = glow([ground, ground])[0];
    return m;
  });
  // A tour or a series has its own name on the picture of its page.
  eleventyConfig.addFilter("called", (m, league) => !league.events ? m : { ...m, name: league.name, field: league.id === "nascar" ? "Bay 400" : m.field });
  eleventyConfig.addFilter("ownMatch", (sport) => app.matchOf(sport));
  eleventyConfig.addFilter("matchPaint", (m) => app.paint(app.colorsOf(m)));
  eleventyConfig.addFilter("glowPaint", (colors) => app.paint(glow(colors)));
  for (const screen of ["mac", "phone", "menu", "lock"]) eleventyConfig.addFilter(`${screen}Screen`, app[screen]);

  eleventyConfig.addFilter("theLeague", theLeague);

  // Alerts of one sport, split into the app's three steps.
  eleventyConfig.addFilter("atLevel", (sport, level) => sport.alerts.filter((_, i) => sport.levels[i] === level));

  // Two names in the catalog only make sense next to their sport.
  eleventyConfig.addFilter("competition", (name) =>
    ({ International: "Internationals, men", "Women's international": "Internationals, women", "College (men)": "College, men", "College (women)": "College, women", Tournaments: "Grand Slam tournaments" })[name] || name);

  eleventyConfig.addFilter("longDate", (d) =>
    new Date(d).toLocaleDateString("en-GB", { day: "numeric", month: "long", year: "numeric", timeZone: "UTC" }));
  eleventyConfig.addFilter("isoDate", (d) => new Date(d).toISOString().slice(0, 10));

  return {
    dir: {
      input: "src",
      output: "_site",
      includes: "_includes",
      data: "_data",
    },
    markdownTemplateEngine: "njk",
    htmlTemplateEngine: "njk",
    templateFormats: ["njk", "html", "md", "11ty.js"],
  };
}
