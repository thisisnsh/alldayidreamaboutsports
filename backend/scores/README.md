# Score collector

Collects scores for football, cricket, tennis, basketball, American football,
hockey, baseball, rugby, Australian football, MMA, Formula 1 and golf, turns them
into one format and publishes the files the apps read. Runs on a Mac mini with
Node 24 and no runtime dependencies.

```
score source ──▶ collector ──▶ data/{date}/{feed}.json
                      ├──▶ http://localhost:8787
                      └──▶ R2 scores bucket ──▶ CDN ──▶ the apps
```

## Run it

```sh
npm install          # only for type checking; running needs no packages
npm start            # http://127.0.0.1:8787
npm run once         # fetch everything for today and print a summary
npm run once -- 2026-12-19
npm test && npm run typecheck
```

Copy `.env.example` to `.env` and fill it in first: it says where scores are read
from. The tests need no settings.

### On the Mac mini

```sh
brew install node
cd backend/scores && ./scripts/install.sh
```

That is all: it starts collecting straight away, starts again at login, restarts
after a crash and keeps the Mac awake. It needs a logged-in user, so turn on
automatic login if the mini should recover from a power cut by itself. Run
`install.sh` again after moving the folder, upgrading Node or changing a
setting. `./scripts/uninstall.sh` removes it.

Settings go in `.env` (copy `.env.example`). It is never committed.

| Setting | Default | |
|---|---|---|
| `SOURCE_*` | required | Where scores are read from |
| `PORT` | `8787` | |
| `HOST` | `127.0.0.1` | `0.0.0.0` exposes it to your network; there is no login |
| `FEEDS` | 13 sports | Feed keys or sports: `football,cricket,basketball-nba`, or `all` |
| `HEARTBEAT_URL` | none | See [Alerts](#alerts) |
| `SCORES_*` | none | See [Sending scores to the app](#sending-scores-to-the-app) |
| `PUBLISH_DIR` | none | Write the app's files to a folder instead of the bucket |
| `MAX_REQUESTS_PER_HOUR` | `2000` | Polling slows from 75% of this and stops at it |
| `DATA_DIR` | `data` | |
| `RETENTION_DAYS` | `30` | Older day folders are deleted |

### Alerts

A machine that is off cannot say so, so the alarm is silence. With `HEARTBEAT_URL`
set, the installed collector checks in with an outside monitor every 5 minutes;
give the check a 5 minute period and 10 minutes of grace. You are told when:

- check-ins stop: crash, power cut, no internet
- `/health` stays bad for 5 to 10 minutes: blocked, format changed, hourly limit
  reached, or no football anywhere for three days

Only the check-in is sent, no scores. `npm start` never checks in, so running it
on a laptop cannot hide an outage.

## Default feeds

Football, cricket, tennis, basketball (NBA, WNBA, FIBA, NCAA men), American
football (NFL, college), baseball, ice hockey, rugby union, rugby league,
Australian football, Formula 1, MMA and golf (PGA, DP World). `FEEDS=all` adds
NCAA women, NBL, UFL, NASCAR, IndyCar, LPGA, LIV and lacrosse.

## Sending scores to the app

With the four `SCORES_*` settings in `.env`, everything the app needs is uploaded
to its public bucket. There is no server in between.

| File | What it is | Written |
|---|---|---|
| `v2/catalog.json` | Sports, their alert types, leagues, teams | When it changes |
| `v2/days/{UTC date}/{sport}.json` | Yesterday, today and the next two days | On change, at most every 5 minutes |
| `v2/live/{sport}.json` | On now, starting within 10 minutes, or over in the last 3 hours | On change, and every minute while something is on |
| `logos/{hash}.png` | Logos, copied to our own address | Once each; the first run takes about 40 minutes |

A match is published if someone could be following it: a team or player in the
catalogue, or its whole competition. Each carries its **moments**: goals, wickets,
sets and so on, in order, each with an id that never changes. The app alerts on
ids it has not seen, so the rules for what counts as news live here, in
[`src/app/facts.ts`](src/app/facts.ts), and are remembered in `data/moments.json`.

- **Add a league or change its name:** [`src/app/leagues.ts`](src/app/leagues.ts).
- **Add or reword an alert type:** [`src/app/sports.ts`](src/app/sports.ts).
- **Never change a number in** [`src/app/ids.ts`](src/app/ids.ts): people's
  followed teams are saved under them.

Promoted teams and new seasons need nothing: team lists are read again weekly.
Cricket has none, so its leagues are filled in from the past year's matches.

While a sport's scores are not known to be current it is not uploaded, and after
3 minutes the app says scores are delayed. Scorers for American football, hockey
and baseball take one extra request per score; football subs and VAR one every 90
seconds in the biggest leagues; cricket batters one every 2 minutes.

## API

| Route | |
|---|---|
| `GET /live` | Everything in play |
| `GET /matches?date=2026-12-23` | One day; defaults to today |
| `GET /matches/{id}` | One match, e.g. `/matches/football:401878739` |
| `GET /feeds` | What is being collected |
| `GET /health` | `200` when all is well, `503` with the failing feeds |

`/live` and `/matches` take `sport`, `league`, `team` and `status`:
`/matches?sport=football&team=arsenal`. Football, cricket and rugby cover many
competitions in one feed, so narrow them with `league`.

Dates are **US Eastern days**, because that is how the source files matches: a
00:00 UTC tip-off is under the day before. `startsAt` is always UTC.

`score` is text, since cricket is `126/7 (18.4/20 ov)` and golf is `-14`. For
tennis it is sets won, with the games in `periods`. The full format is in
[`src/types.ts`](src/types.ts).

## How it behaves

- Yesterday, today and tomorrow are tracked for each feed. A feed is fetched
  every 10 to 120 seconds while something is in play, just before the next start,
  and otherwise every 30 minutes to 6 hours.
- A 429 or 403 pauses **all** requests, for as long as the source asks or 1 to 30
  minutes. It never works around a refusal.
- The schedule, request count and any pause survive a restart (`data/state.json`),
  so a crash loop does not fetch everything again.
- A failed or unreadable response never replaces scores already held. A live
  match missing from a response is kept for 5 minutes.
- If the format changes, the feed fails loudly in `/health` instead of reporting
  an empty day.

## Limits

- One source. If it changes or stops, scores stop, and `/health` says so.
- Events in the local API are football goals and cards, and rugby tries, kicks and
  cards. The rest are only in the app's files. No assists.
- Not available there: EuroLeague, boxing, handball, volleyball leagues,
  badminton, table tennis.
- IDs in the local API are the source's own. The app's files use ours.

To collect another competition, add a line to [`src/feeds.ts`](src/feeds.ts) and check it with
`FEEDS=your-key npm run once`.
