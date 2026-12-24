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
npm run art       # the pictures and the logo (needs a Mac and Chrome)
```

The build is offline: everything it needs is committed.

## Pages

| Page | Made from |
| --- | --- |
| `/sports/<sport>/` | `sports.json` (generated), `look.js` (address and painted word), `sportPages.js` (words) |
| `/<league>/` | `leagues.json`, `leagueExtras.json` |
| `/teams/<team>/` | `teams.json`, `teamExtras.json`, `tints.json` (generated) |
| `/blog/<post>/` | a Markdown file in `src/blog/` |
| `/questions/` | `faq.js` |

All data files are in `src/_data/`. The sitemap follows from the pages.

## Pictures

There are no photographs. `src/field.js` is one fragment shader that draws all
thirteen playing surfaces, the ball on each, and the logo. The top of the home
page runs it live (`src/hero.js`); everything else uses stills made from it by
`scripts/art/`:

| File | What it is |
| --- | --- |
| `wide-`, `square-` | the ground with its word painted on it, for wide screens and phones |
| `tall-`, `band-` | the strips on the home page, for wide screens and phones |
| `field-`, `ball-` | the empty ground, and its ball cut out, for team and league pages |
| `brand-` | the end of every page |

A team page tints `field-` with the team's two colors in CSS and paints the name
across it. `src/_lib/fit.js` works out the size and width of the letters.

### Adding a team

1. Add it to `teams.json`, with two `colors` and a `city`.
2. Add a `blurb` to `teamExtras.json`: a sentence or two that is true of this
   team and no other. Don't add a page you can't write that for.
3. Add its badge to `src/assets/crests/`, then run `npm run badges`.

### Adding a post

Copy one in `src/blog/`. It needs `heading`, `title`, `description`, `blurb`,
`art` (a picture from `src/assets/art/`, without the ending) and `next` (three
other posts). `sport` is optional. `date` defaults to the one in `blog.11tydata.js`,
so set your own.

## Rules

- Pictures go edge to edge. No cards, no gradients, no boxes around things.
- Badges sit straight on white, never on a tile. That's why there is no dark mode.
- Type is Anybody (`src/assets/anybody.woff2`, Open Font License) for headings
  and the system font for reading.
- Anything that moves stops for people who ask for less motion.
- No made-up results between real teams. Examples use Reds and Blues.
- No start times. They go out of date. The app has them.
- No em dashes, no third-party scripts, no fonts from somebody else's server.

`npm run verify` also checks titles, descriptions, canonical addresses,
structured data, links, images, the page count and the sitemap. All download
links go to the App Store (`site.downloadUrl`). `/privacy.html` and
`/comingsoon/` are redirects for old links.
