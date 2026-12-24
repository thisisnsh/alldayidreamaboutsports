# Website

[alldayidreamaboutsports.com](https://alldayidreamaboutsports.com), built with
[Eleventy](https://www.11ty.dev) and deployed to GitHub Pages by
[`website-deploy.yml`](../.github/workflows/website-deploy.yml) on every push to
`main` that touches `website/`.

```bash
npm install
npm run build     # writes _site/
npm run serve     # local dev server
npm run verify    # checks the built site
npm run data      # sports list, from the app's bundled catalog
npm run badges    # team colors, from the badge images
npm run share     # the picture for shared links, from the app's screens (needs a Mac and Chrome)
```

The build is offline: everything it needs is committed.

## Pages

| Page | Made from |
| --- | --- |
| `/sports/<sport>/` | `sports.json` (generated), `look.js` (address, name), `sportPages.js` (words) |
| `/<league>/` | `leagues.json`, `leagueExtras.json` (words), `leagueFacts.js` (season, format) |
| `/teams/<team>/` | `teams.json`, `teamExtras.json` (words), `teamFacts.js` (since, home, big match), `tints.json` (generated) |
| `/blog/<post>/` | a Markdown file in `src/blog/`, and `rivals.js` when it compares us with another app |
| `/questions/` | `faq.js` |

All data files are in `src/_data/`. The sitemap follows from the pages.

## Texts that differ from page to page

Every sport, league and team page says what the app does. `src/_lib/features.js`
has several versions of each feature, and the page's address picks which ones it
gets, so neighbouring pages don't repeat each other and a page never changes
between builds. `faq.js` picks a team's questions the same way. To add a version,
add a line to a list. That moves some pages to other versions, which is fine.

## Pictures

There are no photographs and no screenshots. Both kinds of picture are drawn by code.

**The app.** `src/_lib/app.js` draws the app's screens in HTML: the alert under the
notch, a pinned score, the Mac's menu, the iPhone's list and the Lock Screen. It
follows `Look.swift` and the views in `app/`, so when the app's design changes,
change it there too.

- It has one moment for each sport, with a score before and after it. Every team,
  player and score is made up. Never use real ones.
- A team's page puts "Your team" in the match, in that team's colors. League and
  sport pages pick two made-up teams by their address.
- `src/hero.js` plays the moments on the home page, with the same file.
- The windows behind the scores have no words in them.

**The sports.** `src/_lib/art.js` draws a flat scene for each sport, and each
sport's small sign. No shading, no 3D. `src/art.11ty.js` writes them to
`/assets/art/`. On a sport's page the ball goes after the cursor (`src/ball.js`).

A new sport needs a moment in `app.js`, and a palette, a ball and a scene in `art.js`.

### Adding a team

1. Add it to `teams.json`, with two `colors` and a `city`.
2. Add a `blurb` to `teamExtras.json`: a sentence or two that is true of this
   team and no other. Don't add a page you can't write that for.
3. Add a line to `teamFacts.js`. Leave out what you aren't sure of.
4. Add its badge to `src/assets/crests/`, then run `npm run badges`. A team without
   one has `"crest": null` and gets its sport's sign.

Ids and badge files are named after the page (`arsenal`, `league-nba`), never after
a number from somewhere else.

### Adding a league

Add it to `leagues.json`, its words to `leagueExtras.json` and four lines to
`leagueFacts.js`. The home page shows the first 14 in the file.

- `roster` lists the teams on the league's page. A team with a page of its own has
  its `slug` there. Without a roster, the page lists the teams from `teams.json`.
- `catalog` is the league's name in the app when the page has a better known one.
- `events: true` is for a tour or a racing series, which has no teams to pick.
- `faq` in `leagueExtras.json` is the last question on the page.

### Adding a post

Copy one in `src/blog/`. It needs `heading`, `title`, `description`, `blurb`,
`art` (a sport's id) and `next` (three other posts). `faqItems` adds short answers
at the end. `date` defaults to the one in `blog.11tydata.js`, so set your own.

To compare us with another app, add what its own page says to `rivals.js`, name it
as `rival` in the post and give a one-line `verdict`. Say where the other app is
better, and leave out what its page doesn't state.

## Rules

- The site looks like the app: its page colors in light and dark, black or white
  buttons, orange only for something live. Light or dark follows the visitor's setting.
- Color comes from the teams. The soft glow of two colors goes behind the top of the
  home, league and team pages and inside the pictures of the app, never on buttons or text.
- Capsules and large round corners. No boxes around text.
- Badges are 40px at most, because the images are 96 to 128px wide. Show them as a
  row: badge, name, and one line under it. Never on a tile. Dark ones get a thin light
  edge on the dark page.
- Type is SN Pro (`src/assets/sn-pro.woff2`, Open Font License), normal width.
- Anything that moves can be paused, and doesn't move for people who ask for less motion.
- No made-up results between real teams. Examples use Reds and Blues.
- No start times. They go out of date. The app has them.
- No em dashes, no third-party scripts, no fonts from somebody else's server.

`npm run verify` also checks titles, descriptions, canonical addresses,
structured data, links, images, the page count and the sitemap. All download
links go to the App Store (`site.downloadUrl`). `/privacy.html`,
`/comingsoon/` and `/sports/formula-1/` are redirects for old links.
