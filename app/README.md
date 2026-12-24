# Apple apps

SwiftUI menu bar app for macOS 14+, plus an iPhone/iPad app for iOS/iPadOS 17+.
Team `983LBM5U6B`, app bundle id `com.thisisnsh.alldaysports` (shared across platforms).
The Xcode project is generated — edit `project.yml` and rerun `xcodegen`, rather
than editing the ignored `.xcodeproj`.

## iPhone and iPad

Select **AllDayIDreamAboutSportsMobile** in Xcode and an iPhone or iPad destination.
The mobile app embeds **ScoreLiveActivity**, a WidgetKit extension with Lock Screen
and Dynamic Island presentations. After a three-step welcome the app is three tabs
(Matches, Teams, Settings), and each match has its own screen. These screens are in
`iOS/Views`, separate from the Mac's, so one can change without the other. The iPad
content column is centered and bounded to 680 points.

A Live Activity can't download images, so the app copies the two badges into the app
group `group.com.thisisnsh.alldaysports` for the extension to read. Both targets need
that group in their provisioning profiles; without it the score shows without badges.

Debug plays the scripted demo. Staging and Release use the existing
scores CDN configurations. Mobile builds select optional `GoogleService-Info-iOS-Staging.plist` /
`GoogleService-Info-iOS-Production.plist` files. Background delivery requires the
matching mobile Firebase/App Check configuration; no Mac configuration is copied automatically.

```sh
xcodegen
xcodebuild -scheme AllDayIDreamAboutSportsMobile -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build
```

### Foreground polling and background push

The mobile app polls the CDN exactly like the Mac app while it is active. The separate
[mobile push service](../docs/backend.md#alerts-on-locked-iphones-and-ipads) polls the CDN independently and can send APNs
updates directly to pinned Live Activities and normal match notifications while
the device is locked. 

Background delivery requires the mobile push endpoint, Firebase App Check setup,
Apple provisioning and service credentials. Until they
are configured, contributor builds retain foreground polling and Settings shows
background updates as “Not available”. Debug/demo builds never register fake matches remotely.

The mobile target contains App Attest and push entitlements, frequent Live Activity
support, device/activity token rotation, and subscription sync. Settings expose the
connection status and per-event notification choices. Local polling supplies alerts
while active; foreground remote alerts are suppressed to avoid duplicate banners.
“Keep screen awake” remains optional. Scores remain stale-labeled if neither polling
nor push confirms them. APNs cannot guarantee delivery timing or every alert.

Signing keys are never included in the app or repository. Background subscriptions
contain only the delivery tokens, pinned match IDs, and (when alerts are enabled)
the IDs of what's followed and event preferences, under a random installation credential.

## Mac build & run

```sh
brew install xcodegen
xcodegen                                   # → AllDayIDreamAboutSports.xcodeproj
open AllDayIDreamAboutSports.xcodeproj     # or:
xcodebuild -scheme AllDayIDreamAboutSports -configuration Debug build
```

## Testing — three build configurations

The build configuration picks where matches come from:

| | `Debug` | `Staging` | `Release` |
|---|---|---|---|
| Scores | scripted demo | real | real |
| Firebase project | none | `dreamaboutsports-staging` | `dreamaboutsports-prod` |
| Firebase config | none | `GoogleService-Info-Staging.plist` | `GoogleService-Info-Production.plist` |
| Score files | catalog only | all | all |
| Intended use | normal Xcode development | end-to-end testing | shipped app |

**Day-to-day dev loop:**

1. Build & run **Debug** from Xcode (⌘R). You're already following one side in
   each of the demo's 17 matches, across all 13 sports: eight are live, one
   starts during the show, and there are results and later matches on
   yesterday's, today's and tomorrow's pages. The script plays once at launch
   (~4 min), so alerts and celebrations all appear hands-free.
2. **The whole show is in `Sources/Dev/DemoScript.swift`**: what's followed, the
   matches, and the beats that change them. `DemoEngine.swift` plays it. Edit,
   ⌘R, observe. `scripts/test-security.sh` checks the script against the catalog.
3. Settings shows a small 🧪 pill so you always know you're in a dev session,
   and a Demo card (Restart / Play / Stop) for the timeline. The
   simulated events run through the real AlertRouter/Overlay pipeline, exactly
   as a state change polled from the scores CDN would; `Settings → Celebration
   → Preview animation` fires one on demand.

**Demo data in any build (App Review):** tap the **Settings** title five
times (within 3s of each other) and any build — Staging and Release included —
swaps real scores for the same demo, starting now, and jumps back to the
matches. On iPhone and iPad it's **Settings → Demo → Show demo matches**, and the
demo pauses while the app isn't in front. Five more taps replay it; Settings → Demo → Exit demo (or quitting)
returns to real scores and your own teams. Nothing the demo touches is
saved, the live poll loop is paused while it runs, and demo celebrations don't
count toward the rating prompt. `demo_activated` / `demo_exited` show up in
Analytics. Mac App Review notes for each submission:

> Live scores only appear while the user's teams are playing. To see the app
> with live matches at any time: click the ball icon in the menu bar → gear (Settings) →
> click the "Settings" title five times. The app loads made-up matches from
> all 13 sports (finished, live and upcoming; alerts and celebrations start
> within seconds). Settings → Demo → Exit demo returns to real data.

And for iPhone and iPad:

> Live scores only appear while the user's teams are playing. To see the app
> with live matches at any time: finish the welcome screens (follow any team) →
> Settings tab → Demo → Show demo matches. The app loads made-up matches from
> all 13 sports, already following a team in each, with goals and results over
> about four minutes. Open a live match and tap "Pin to Lock Screen" to see the
> Live Activity. Settings → Back to real scores ends the demo.

**Why Debug needs no backend** (each network path, and what disables it):

| Path | In Debug |
|---|---|
| Match files (`LiveStore`) | never started — `DemoEngine` applies the scripted ones |
| Crashlytics / Analytics | `GoogleService-Info.plist` absent → Firebase never configured |

A Debug session reads the public `v2/catalog.json` and the badges in it, so the
picker is real. Nothing else reaches the network.

## Real-service configuration

Each environment needs its Firebase config: Firebase console → Apple app
`com.thisisnsh.alldaysports` → download `GoogleService-Info.plist`, and save it
as `Resources/GoogleService-Info-Staging.plist` or
`Resources/GoogleService-Info-Production.plist`.
The plists are gitignored, so each must exist locally before building.
Regenerate and build the environment you want:

```sh
xcodegen
xcodebuild -scheme AllDayIDreamAboutSports -configuration Staging build
xcodebuild -scheme AllDayIDreamAboutSports -configuration Release build
```

The build phase copies only the selected environment's Firebase plist into the
app bundle as `GoogleService-Info.plist`; a Release build does not contain or
use staging Firebase configuration. Both source plists are gitignored.

## Staging diagnostics

The app writes structured `debug`, `info`, and `error` entries through Apple's
unified logging system. In Console.app, select the Mac and filter for subsystem
`com.thisisnsh.alldaysports`, or stream them in Terminal:

```sh
log stream --level debug --predicate 'subsystem == "com.thisisnsh.alldaysports"'
```

Crashlytics collects crashes and non-fatal errors in both Staging and Release
(never Debug); errors go up scrubbed to a coarse label. Every analytics event
is also a Crashlytics breadcrumb, and Staging additionally sends every log line
as one. Analytics is Firebase `FirebaseAnalyticsCore` — no ad ID, no automatic
screen views, no ad personalization signals — so App Store Connect's privacy
labels are just usage + diagnostics data, not linked to identity and not used
for tracking. Crashlytics is not a live arbitrary-log viewer; use Console.app or
`log stream` for the complete live stream.

## Mac App Store

The app is sandboxed (`App.entitlements`: app sandbox + outgoing network + the
Firebase keychain group) and Xcode signs it automatically — Apple Development
when you run it, Apple Distribution when you archive it for upload. There is no
in-app updater and no forced update: the App Store installs updates. Launch at login starts OFF (guideline 2.4.5 bars
adding a login item without consent); users switch it on in Settings.
`ITSAppUsesNonExemptEncryption = NO` skips the export-compliance question on
every upload.

### One-time setup

1. developer.apple.com → Identifiers → **+** → App IDs → App, bundle id
   `com.thisisnsh.alldaysports` (explicit), capability **Keychain Sharing**. No Push
   Notifications — the app polls.
2. Firebase console, in **both** `dreamaboutsports-staging` and
   `dreamaboutsports-prod`: Add app → Apple, bundle id `com.thisisnsh.alldaysports`.
   Download each `GoogleService-Info.plist` over
   `Resources/GoogleService-Info-Staging.plist` /
   `Resources/GoogleService-Info-Production.plist`.
3. App Store Connect → Apps → **+** → New macOS App with bundle id
   `com.thisisnsh.alldaysports`. Fill in the listing, the privacy labels (Analytics +
   Crashlytics: usage and diagnostics data, not linked to identity).

### Build, test, release

1. `xcodegen && open AllDayIDreamAboutSports.xcodeproj`
2. Test: ⌘R runs **Debug** (the scripted demo). Edit Scheme → Run → Build
   Configuration → **Staging** or **Release** to test the sandboxed app against
   real services (live scores, celebrations, overlays).
3. Bump `MARKETING_VERSION` (user-facing version) and `CURRENT_PROJECT_VERSION`
   (must increase on every upload) in `project.yml`, then rerun `xcodegen`.
4. **Product → Archive** (archives the Release config), then in Organizer
   **Distribute App → App Store Connect → Upload**.
5. In App Store Connect, attach the build to the version and submit for review.

Older builds can't be forced to update, so keep the CDN JSON contract
backward-compatible (additive fields; breaking changes under a new path).

## Source map

| Dir | What |
|---|---|
| `Sources/` | shared by both apps; a change here affects both |
| `Sources/Models/` | the catalog, matches, which moments are news, settings |
| `Sources/Services/` | local prefs, scores CDN, live polling, alert routing, badges and their colors |
| `Sources/Look.swift` | plain or glass, the glass colors, and the card and backdrop surfaces |
| `Sources/Views/` | the pieces both apps draw with: scoreboard, clock, timeline, team picker |
| `Sources/Dev/` | the scripted demo |
| `Mac/` | Mac only: entry point, status item, popover pages and the first-run window |
| `Mac/Overlay/` | the notch island, alert pills, confetti and pinned capsules |
| `iOS/` | iPhone and iPad only: tabs, screens, notifications, push and pinned scores |
| `LiveActivity/` | the Lock Screen and Dynamic Island score |

Key invariants:
- Glass needs macOS 26 or iOS 26. Older systems never see the setting and get
  the plain black or white look.
- Team colors come from the badge, on the device; the catalog has none.
- `ScoreActivityAttributes.ContentState` is also what the push service sends,
  so it can't change on its own.
- Overlay panels use `sharingType = .readOnly`, so they show up in screen
  sharing and recordings, and never take focus (`nonactivatingPanel`).
- Two overlay queues feed displayed sets: big moments are selected first, then
  remaining slots fill from the rest. The visible stack is chronological within
  the selected set, oldest at top and newest at bottom. A ✕ under the stack ends
  the set early. Confetti starts only when its own alert reaches the set.
- No remote config: overlay timing is a constant, polling intervals come from
  the catalog, and there is no limit on what can be followed. The emergency stop
  is server-side ([docs/backend.md](../docs/backend.md#stopping-everything)).
- The app has no sport built in. Names, icons, colors, event types and their
  alert levels all come from the catalog.
- An alert is a moment whose id hasn't been seen before, in a match that has
  been read at least once, no more than five minutes old. Nothing is inferred
  from score changes.
- Only matches with something followed in them are published to the views.

## Score files

Everything the app knows comes from `ScoresBaseURL`:

| File | What | Read |
|---|---|---|
| `v2/catalog.json` | sports, their event types, leagues and teams | every 6 h |
| `v2/days/{UTC date}/{sport}.json` | every match that day | every 15 min |
| `v2/live/{sport}.json` | matches on now, about to start, or just over | every `poll` seconds while one you follow is on |
| `logos/{id}.png` | badges, linked from the files above | once |

`Sources/Models/Catalog.swift` and `Match.swift` are the reference for the
fields. Every followable thing (team, player, competition) has one id, unique
across sports. `follow` on a match or one of its sides lists the ids that bring
it up; `followLight` lists the ones that only want its result. A moment's `id`
never changes, `seenAt` says when it was noticed (0 = before anyone was
looking), and `struck` marks one that was taken back.

Every score request also carries a pass that shows the app came from the App Store
or TestFlight (`Sources/Services/ScorePasses.swift`, address in `PassBaseURL`). It is
fetched in the background and scores never wait for it. A build run from Xcode has
none. [docs/backend.md](../docs/backend.md#the-pass) explains why.

`Resources/SeedCatalog.json` is a copy of the catalog for the first launch
without a connection. Refresh it before a release:

```sh
curl -fsS https://scores.alldayidreamaboutsports.com/v2/catalog.json -o Resources/SeedCatalog.json
bash scripts/test-security.sh && (cd ../website && npm run data)
```

## Reproducible contributor checks

`xcodegen` restores the tracked `Package.resolved` into the generated project.
Firebase is pinned to the reviewed version. To update dependencies, change the
pin in `project.yml`, resolve deliberately, copy the new generated lockfile to
`app/Package.resolved`, and review both changes together.

```sh
bash scripts/test-notch-motion.sh
bash scripts/test-security.sh
xcodegen
xcodebuild -scheme AllDayIDreamAboutSports -configuration Debug \
  -onlyUsePackageVersionsFromResolvedFile -disableAutomaticPackageResolution \
  CODE_SIGNING_ALLOWED=NO build
```

The security checks cover malformed files and alert bursts as well as remote
URL/size limits. Every string and list in a file has a maximum length; a match that makes no
sense is left out and the rest of the file still counts. More than ten new
moments in one match at once is treated as a correction: only the last ten alert.

For signed forks, replace `DEVELOPMENT_TEAM`, `PRODUCT_BUNDLE_IDENTIFIER`, and
the keychain access group in `App.entitlements` with your own values. Real-service
builds also need your own Firebase plists and score files. Debug makes up its
matches but reads the public production catalog and badges; offline it uses the
catalog bundled in `Resources/SeedCatalog.json`.
