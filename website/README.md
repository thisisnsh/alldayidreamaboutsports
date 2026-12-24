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
npm run icons     # favicons and the share picture, from the logo (needs a Mac and Chrome)
```

The build is offline: everything it needs is committed.

## Pages

| Page | Made from |
| --- | --- |
| `/sports/<sport>/` | `sports.json` (generated), `look.js` (address, name, an example alert), `sportPages.js` (words) |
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

There are no photographs. `src/_lib/art.js` draws everything as flat SVG: a scene
for each sport, each sport's small sign, and the logo. Scenes are composed for the
width and height they're asked for, and can take a team's two colors.

- `src/art.11ty.js` writes the plain ones to `/assets/art/`.
- Team and league pages draw theirs into the page, in their own colors.
- `src/hero.js` plays them on the home page.

No shading, no shadows, no 3D. A new sport needs a palette, a ball and a scene.

### Adding a team

1. Add it to `teams.json`, with two `colors` and a `city`.
2. Add a `blurb` to `teamExtras.json`: a sentence or two that is true of this
   team and no other. Don't add a page you can't write that for.
3. Add a line to `teamFacts.js`. Leave out what you aren't sure of.
4. Add its badge to `src/assets/crests/`, then run `npm run badges`.

Ids and badge files are named after the page (`arsenal`, `league-nba`), never after
a number from somewhere else.

### Adding a post

Copy one in `src/blog/`. It needs `heading`, `title`, `description`, `blurb`,
`art` (a sport's id) and `next` (three other posts). `faqItems` adds short answers
at the end. `date` defaults to the one in `blog.11tydata.js`, so set your own.

To compare us with another app, add what its own page says to `rivals.js`, name it
as `rival` in the post and give a one-line `verdict`. Say where the other app is
better, and leave out what its page doesn't state.

## Rules

- Capsules and large round corners, like the app. No boxes around text, no gradients.
- Badges are 40px at most, because the images are 96 to 128px wide. Show them as a
  row: badge, name, and one line under it. Never on a tile. They sit on white,
  which is why there is no dark mode.
- Type is SN Pro (`src/assets/sn-pro.woff2`, Open Font License), normal width.
- Pictures on the home page are named after the sport.
- Anything that moves can be paused, and doesn't move for people who ask for less motion.
- No made-up results between real teams. Examples use Reds and Blues.
- No start times. They go out of date. The app has them.
- No em dashes, no third-party scripts, no fonts from somebody else's server.

`npm run verify` also checks titles, descriptions, canonical addresses,
structured data, links, images, the page count and the sitemap. All download
links go to the App Store (`site.downloadUrl`). `/privacy.html` and
`/comingsoon/` are redirects for old links.
