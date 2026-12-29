# Apple apps

SwiftUI menu bar app for macOS 14+, plus an iPhone/iPad app for iOS/iPadOS 17+.
Team `983LBM5U6B`, app bundle id `com.thisisnsh.alldaysports` (shared across platforms).
The Xcode project is generated — edit `project.yml` and rerun `xcodegen`, rather
than editing the ignored `.xcodeproj`.

## iPhone and iPad

Select **AllDayIDreamAboutSportsMobile** in Xcode and an iPhone or iPad destination.
The mobile app embeds **ScoreLiveActivity**, a WidgetKit extension with Lock Screen
and Dynamic Island presentations. After a three-step welcome the app is four tabs
(Matches, Stats, Teams, Settings). Their lists are in `iOS/Views`, separate from the Mac's, so
one can change without the other. What opens on top of them, a match, a team or a league,
is the same on both and lives in `Sources/Views` (`*PageView.swift`). The iPad
content column is centered and bounded to 680 points.

A Live Activity can't download images, so the app copies the two badges into the app
group `group.com.thisisnsh.alldaysports` for the extension to read. Both targets need
that group in their provisioning profiles; without it the score shows without badges.

Every build reads the real scores. Release uses the same `GoogleService-Info-Production.plist`
as the Mac app, for analytics and crash reports only, and doesn't build without it.

```sh
xcodegen
xcodebuild -scheme AllDayIDreamAboutSportsMobile -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build
```

### Alerts while open, and while closed

While it's on screen the app polls the CDN like the Mac app and posts its own
notifications. When it isn't, our server sends them through Apple, and updates pinned
scores directly. [The backend guide](../docs/backend.md#alerts-on-locked-iphones-and-ipads)
explains how. A push that arrives while the app is open is not shown, so nothing
alerts twice.

`iOS/Services/PushRegistration.swift` tells the server what this phone wants: shortly
after a change, when the app goes to the background, and once an hour while it's open.
It needs a pass, which Apple's proof of download pays for, so:

- **To try alerts with the app closed, install from TestFlight.** A build run from
  Xcode can't register, and only alerts while it's open.
- The demo never registers its made-up matches.

Turning alerts off and removing every pin deletes the registration. No signing key is
in the app or this repository. Apple doesn't promise when, or that, a push arrives; a
pinned score nobody has confirmed for two minutes is marked as old.

## Mac build & run

```sh
brew install xcodegen
xcodegen                                   # → AllDayIDreamAboutSports.xcodeproj
open AllDayIDreamAboutSports.xcodeproj     # or:
xcodebuild -scheme AllDayIDreamAboutSports -configuration Debug build
```

## Testing

There is one setup: every build reads the real scores and starts with whatever
you follow. Xcode's two configurations differ only in what they're for:

| | `Debug` | `Release` |
|---|---|---|
| Intended use | Settings → Testing, and runs that shouldn't be counted | ⌘R from Xcode, and the App Store |
| Scores | real | real |
| Firebase | none, so your own use isn't counted | `dreamaboutsports-prod` |
| Settings → Testing | yes | no |

**The demo** is made-up matches in all 13 sports, for when nothing real is on:
eight are live, one starts during the show, and there are results and later
matches on yesterday's, today's and tomorrow's pages. It lasts about four
minutes. No build starts it by itself.

The whole show is in `Sources/Dev/DemoScript.swift`: what's followed, the
matches, and the beats that change them. `DemoEngine.swift` plays it through the
real AlertRouter/Overlay pipeline, exactly as a change read from the scores CDN
would. `scripts/test-security.sh` checks the script against the catalog.

**Starting it, in any build, on any device:** tap the **version** at the bottom of
Settings five times (within 3s of each other). The app doesn't mention this
anywhere; only App Review is told. It swaps real scores for the demo and jumps
to the matches. Five more taps replay it. While it's on, Settings has a Demo
group at the top: Start again, and Back to real scores. Quitting ends it too.
Nothing the demo touches is saved, live polling is paused while it runs, and its
celebrations don't count toward the rating prompt. On iPhone and iPad it pauses
while the app isn't in front. `demo_activated` / `demo_exited` show up in
Analytics. Mac App Review notes for each submission:

> Live scores only appear while the user's teams are playing. To see the app
> with live matches at any time: click the ball icon in the menu bar → gear (Settings) →
> scroll to the bottom and click the version number five times. The app loads made-up matches from
> all 13 sports (finished, live and upcoming; alerts and celebrations start
> within seconds). Settings → Back to real scores returns to real data.

And for iPhone and iPad:

> Live scores only appear while the user's teams are playing. To see the app
> with live matches at any time: finish the welcome screens (follow any team) →
> Settings tab → scroll to the bottom and tap the version number five times. The app loads made-up matches from
> all 13 sports, already following a team in each, with goals and results over
> about four minutes. Open a live match and tap "Pin to Lock Screen" to see the
> Live Activity. Settings → Back to real scores ends the demo.

## Real-service configuration

Release needs the Firebase config: Firebase console → Apple app
`com.thisisnsh.alldaysports` → download `GoogleService-Info.plist`, and save it
as `Resources/GoogleService-Info-Production.plist`. It is gitignored, so it must
exist locally before building.

```sh
xcodegen
xcodebuild -scheme AllDayIDreamAboutSports -configuration Release build
```

The build phase copies it into the app bundle as `GoogleService-Info.plist`.

## Diagnostics

The app writes structured `debug`, `info`, and `error` entries through Apple's
unified logging system. In Console.app, select the Mac and filter for subsystem
`com.thisisnsh.alldaysports`, or stream them in Terminal:

```sh
log stream --level debug --predicate 'subsystem == "com.thisisnsh.alldaysports"'
```

Crashlytics is not a live log viewer; use Console.app or `log stream` for that.

## Analytics and crash reports

Both apps, Release only, through Firebase. The events are all in
[`Analytics.swift`](Sources/Services/Analytics.swift), and `app_platform` (`mac`, `iphone`,
`ipad`) tells the apps apart. Each event answers a question:

| Question | Events |
|---|---|
| Do people finish the welcome? | `screen_view` of `onboarding_*`, `onboarding_completed` |
| What do they follow? | `team_follow`, `team_unfollow` (sport and league), `league_follow_all`, properties `followed_teams`, `followed_sports` |
| What do they look at? | `screen_view`, `day_viewed` (day), `match_opened` (sport, and whether it was live) |
| Do alerts work, and do people want them? | `alert_permission_allowed`, `alert_permission_denied`, `alerts_registered`, `event_shown`, `event_dropped`, `alert_opened` (from a push, the open app or a pinned score) |
| Do they pin scores? | `capsule_pinned`, `capsule_unpinned` |
| Which settings matter? | `setting_*_changed`, properties `pref_*` |
| Is something broken? | `poll_failed`, `snapshot_rejected`, and Crashlytics |

**What must never go in:** which team, player or match, a name, a push token, a pass, free
text, or an error's own description. Follows are reported by league and counts as ranges,
because a list of teams describes one person. There is no user id, no ad id, no vendor id
and no ad network registration. Firebase does give each install a random id, which it
needs to count people; it's reset by reinstalling and says nothing about who they are.

A crash report has the stack, the device model and the last few events. Errors that don't
crash are sent as Apple's error name and number. Archiving uploads the symbols that make
reports readable.

To watch events from a Release build without counting them, launch it with
`-FIRAnalyticsDebugEnabled` and open DebugView in the Firebase console.

`Sources/PrivacyInfo.xcprivacy` tells Apple the same. The privacy labels in App Store Connect
have to match it: **Product Interaction**, **Crash Data** and **Other Diagnostic Data** for
analytics; **Device ID** (the push token) and **Other Data** (what's followed, for alerts on
iPhone) for app functionality. None is linked to identity or used for tracking.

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
   `com.thisisnsh.alldaysports` (explicit), capabilities **Keychain Sharing** and, for
   the iPhone app, **Push Notifications** and **App Groups**. The Mac app polls and
   uses neither of the last two.
2. Firebase console, in `dreamaboutsports-prod`: Add app → Apple, bundle id
   `com.thisisnsh.alldaysports`. Download its `GoogleService-Info.plist` over
   `Resources/GoogleService-Info-Production.plist`.
3. App Store Connect → Apps → **+** → New macOS App with bundle id
   `com.thisisnsh.alldaysports`. Fill in the listing and the
   [privacy labels](#analytics-and-crash-reports).

### Build, test, release

1. `xcodegen && open AllDayIDreamAboutSports.xcodeproj`
2. Test: ⌘R runs **Release** on the real scores, which is exactly what ships, so
   your own use is counted in Analytics. For **Debug**, use Edit Scheme → Run →
   Build Configuration; `xcodegen` sets it back to Release.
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
| `Sources/Look.swift` | the app's colors, team colors, and the card and backdrop surfaces |
| `Sources/Views/` | the pieces both apps draw with: scoreboard, clock, timeline, team picker |
| `Sources/Dev/` | the scripted demo |
| `Mac/` | Mac only: entry point, status item, popover pages and the first-run window |
| `Mac/Overlay/` | the notch island, alert pills, confetti and pinned capsules |
| `iOS/` | iPhone and iPad only: tabs, screens, notifications, alert registration and pinned scores |
| `LiveActivity/` | the Lock Screen and Dynamic Island score |

Key invariants:
- There is one look: glass, with team colors on match cards and pins. The only
  choice is light, dark or the system's. Notch alerts never take team colors.
- Glass needs macOS 26 or iOS 26. Older systems get the same colors, solid.
- Mac and iPhone Settings have the same groups in the same order. The iPhone's
  has less, never something else.
- Team colors come from the badge, on the device; the catalog has none. One
  color a team, on the match's card and never the page behind it. If both teams
  are a similar color, one uses its badge's second. India's national sides are
  always orange (`BadgeTint.known`).
- `ScoreActivityAttributes.ContentState` is also what our server sends,
  so it can't change on its own.
- Overlay panels use `sharingType = .readOnly`, so they show up in screen
  sharing and recordings, and never take focus (`nonactivatingPanel`).
- Two overlay queues feed displayed sets: scores and results are selected first, then
  remaining slots fill from the rest. The visible stack is chronological within
  the selected set, oldest at top and newest at bottom. A ✕ under the stack ends
  the set early. Confetti starts only when its own alert reaches the set.
- No remote config: overlay timing is a constant, polling intervals come from
  the catalog, and there is no limit on what can be followed. The emergency stop
  is server-side ([docs/backend.md](../docs/backend.md#stopping-everything)).
- The app has no sport built in. Names, icons, colors and event types all come
  from the catalog.
- Every event type alerts until it's switched off, in that sport only, and only
  what's off is saved (`alertChoices`). "Match alerts" is one switch over all of
  them. Neither changes what a match lists: that's every event the catalog marks
  `history`.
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
| `v2/tables/{id}.json` | a competition's table or ranking, and top scorers | every 5 min while it or Stats is open |
| `v2/teams/{id}.json` | a team's season, squad and injuries | every 10 min while it's open, every 30 for the followed teams while the calendar is open |
| `v2/matches/{id}.json` | a match's line-ups, stats, form and past meetings | every minute while it's open and on, otherwise every 5 |
| `logos/{id}.png` | badges, linked from the files above | once |

`Sources/Models/Catalog.swift`, `Match.swift` and `Pages.swift` are the reference
for the fields. Every followable thing (team, player, competition) has one id, unique
across sports. `follow` on a match or one of its sides lists the ids that bring
it up; `followLight` lists the ones that only want its result. A moment's `id`
never changes, `seenAt` says when it was noticed (0 = before anyone was
looking), and `struck` marks one that was taken back.

A cricket match can also carry `cricket` (`Sources/Models/Cricket.swift`): the
scorecard of each innings, who is in the middle, and the latest overs ball by ball.
Wickets still alert, but the overs and the scorecard show them in the app. Many
small leagues have no balls, only the scorecard.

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
builds also need your own Firebase plists and score files. Until the catalog has
been read once, the app uses the one bundled in `Resources/SeedCatalog.json`.
