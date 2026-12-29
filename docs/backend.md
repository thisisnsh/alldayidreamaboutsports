# The backend

The apps and the website are in this repository. The backend that produces the
score files is private. This page describes what it does, what the apps expect
from it, and what a fork has to bring.

```
 data API ──▶ Cloudflare R2 ──▶ Cloudflare CDN ◀──── Mac, iPhone and iPad apps
   │  └──▶ Apple ──▶ iPhones, also when the app is closed      │
   └─── data store: who wants alerts ◀─────────── pass service (Worker)
```

| Part | What it does | Runs on |
|---|---|---|
| Data API | Turns live scores from 13 sports into one format, uploads a file when something in it changes, and sends alerts to iPhones | our own server |
| Score files | One catalog, one file per sport per day, one file per sport for what is on now, one file per table, team and match page, and the badges | Cloudflare R2 and CDN |
| Data store | Remembers which iPhones and iPads want alerts, and for what | Cloudflare D1, with a copy on our server |
| Pass service | Gives copies of the app from the App Store or TestFlight a short-lived pass for the score files, and takes alert registrations from iPhones | Cloudflare Workers |

## Score files

Everything the app knows comes from plain JSON files. Their layout is described in
[`app/README.md`](../app/README.md#score-files), and the Swift models in
`app/Sources/Models/` are the reference for every field.

- **Small and cached.** The live file is cached for 5 seconds, a day for 2
  minutes, a match page for a minute, and tables, teams and the catalog for 5 to 10
  minutes. Everyone reads the same copy from the nearest Cloudflare location, so storage
  is hardly touched however many people watch.
  [Tiered caching](https://developers.cloudflare.com/cache/how-to/tiered-cache/)
  absorbs the rush when every copy expires at once.
- **Nothing is personal.** Following a team asks for its sport, never for the team. A
  table, team or match page is only read when someone opens something that shows it:
  Stats reads the tables of the leagues they follow, and the calendar the seasons of their
  teams. Nothing says who did.
- **Old scores say so.** While something is on, its file is refreshed at least once
  a minute. After three minutes without one, the app says updates are delayed.
- **Fields are only added.** The App Store cannot force an update, so a breaking
  change gets a new path, such as `v3/`.

## What protects the files

- The bucket has no public address of its own. The CDN domain is the only way in.
- A firewall rule lets through plain GET and HEAD requests for the exact file names
  the app uses, and nothing else: no query strings, no other paths, no headers that
  would split the cache. Everything else is refused before it reaches storage.
- A rate limit covers requests that miss the cache.
- The only key that can write is limited to this one bucket.

## The pass

The score files are meant for this app, and serving them is not free. So the app
shows where it came from:

1. It sends Apple's signed proof of download
   ([`AppTransaction`](https://developer.apple.com/documentation/storekit/apptransaction))
   and Apple's device verification id to the pass service.
2. The service checks Apple's signature, the app, the store and the device, and
   answers with a random pass that works for two days. It stores neither.
3. The app sends the pass with each score request and gets a new one every day.

Scores never wait for this. The code is in `app/Sources/Models/ScorePass.swift` and
`app/Sources/Services/ScorePasses.swift`.

**A copy you build yourself has no such proof**, so it gets no pass and may be
refused the live scores. The scripted demo works in every build. Please do not point
a fork, a script or a website at our score files.

## Alerts on locked iPhones and iPads

While the app is open it finds news in the files itself. For a phone that is locked or
doing something else, the data API sends alerts and Live Activity updates through
Apple as soon as it notices something new.

1. The app registers with the pass service, showing its pass: Apple's token for the
   phone, the ids of what is followed, the alert choices and the pinned matches. It
   goes under a random secret made on the phone, of which only a hash is stored.
2. The data API picks up new registrations from the data store every few seconds.
3. Each new moment goes to the phones that asked for it. A pinned score is updated when
   the score or phase changes, and once a minute.

A registration is deleted when alerts and pins are turned off, or after 30 days without
hearing from the phone. Someone who never turns either on is never registered.

**Only copies from TestFlight or the App Store can register**, because only they get a
pass. A build run from Xcode still alerts while it is open. A fork needs its own
service: `app/iOS/Services/PushRegistration.swift` shows the request, sent to
`v1/alerts` at the address in `APP_PASS_BASE_URL`.

## Stopping everything

The app has no remote switches. In an emergency we stop the data API, and the
app says updates are delayed, or block the score domain in the firewall, which also
stops cached copies.

## Running a fork

The code is [GPL-3.0-only](../LICENSE); the score files are not part of it. A fork
needs:

1. its own source of scores, and the right to use it
2. any HTTPS host serving the files above: set `APP_SCORES_BASE_URL` in
   `app/project.yml`, and `APP_PASS_BASE_URL` to an empty value
3. its own signing identity, bundle id and, if wanted, Firebase projects
