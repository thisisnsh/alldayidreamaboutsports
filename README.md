<div align="center">

<img src="website/src/assets/app-icon.png" width="112" alt="All Day I Dream About Sports app icon">

# All Day I Dream About Sports

**Live scores that come to you, on your Mac and iPhone.**

[![Website](https://img.shields.io/badge/Website-alldayidreamaboutsports.com-blue)](https://alldayidreamaboutsports.com)
[![App Store](https://img.shields.io/badge/App_Store-Download-0D96F6?logo=appstore&logoColor=white)](https://apps.apple.com/app/all-day-i-dream-about-sports/id6818873010)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)](app/README.md)
[![iOS 17+](https://img.shields.io/badge/iOS-17%2B-000000?logo=apple&logoColor=white)](app/README.md)
[![GPL-3.0 License](https://img.shields.io/badge/License-GPL--3.0-blue.svg)](LICENSE)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/app-dark.png">
  <img src="docs/images/app-light.png" width="900" alt="A Mac with a goal alert just below the notch and two pinned scores in the corner, next to the iPhone app's list of today's matches. The teams are made up.">
</picture>

</div>

## The idea

Most scores apps want you to open them. This one is for people who are doing something
else while their team plays. You follow what you care about and get on with your day.
When something happens in one of those matches, you see it for a few seconds, and then
it's gone.

It covers team sports, tennis, motorsport, golf and fights in one list. You can follow a
team, a tennis player, a league or a whole event. It's free, with no ads and no account.

## Main features

| | On a Mac | On an iPhone or iPad |
|---|---|---|
| **Alerts** | Drop from the notch, or from below the menu bar on a Mac without one. They never take focus | Notifications, also when the app is closed |
| **Pinned scores** | Float in any corner of the screen. Click one to see what has happened so far | Stay on the Lock Screen and in the Dynamic Island |
| **Today's matches** | One click away in the menu bar | The first tab of the app |

- **You choose what you hear about.** Every event alerts you to begin with. Turn off the
  ones you don't want, sport by sport, or all alerts with one switch.
- **Yesterday, today and tomorrow.** One list, with live matches first and a timeline for
  each match.
- **Celebrations.** On a Mac, a followed team's badge and confetti fill the screen when it
  scores or wins.
- **Honest about time.** If scores stop arriving, the app says they're delayed. It never
  shows an old score as the current one.
- **The match sets the colors.** From macOS 26 and iOS 26, screens can take the colors of
  the two teams playing. Light and dark mode work everywhere.

## How it works

```
   score service ──▶ Cloudflare R2 ──▶ CDN edge ◀──── menu bar and iPhone apps
         │
         └──▶ Apple ──▶ iPhones, also when the app is closed
```

- **Everything is a small cached file.** [Cloudflare R2][r2] holds one catalog of sports, leagues and teams, one file per sport per day, and one file per sport for what is on right now. Every device reads the same copies through the [CDN][cdn].
- **Reads cost the same at any scale.** Cloudflare's [tiered caching][tiered] absorbs the rush when every copy expires at once, so the edge answers and R2 barely sees it. An unchanged file comes back as an empty 304.
- **One format for every sport.** A match has sides, a clock and a list of moments, each with an id that never changes. The app has no sport built in: the catalog says which moments a sport has, so a new sport needs no app update.
- **The app does the rest locally.** It polls only the sports you follow, and only quickly while one of your matches is on. A moment it hasn't seen becomes an alert. On a Mac, what you follow never leaves the device. On an iPhone, turning on alerts sends our server the ids of what you follow, and no name.
- **Locked iPhones get a push.** The score service sends alerts and pinned scores through Apple the moment it notices something new, as [the backend guide](docs/backend.md#alerts-on-locked-iphones-and-ipads) describes.
- **The App Store handles updates.** There is no remote config. To stop the app in an emergency, cut CDN access, as [the backend guide](docs/backend.md#stopping-everything) describes.

The backend runs from a private repository. [docs/backend.md](docs/backend.md) explains how it works, how the score files are protected and what a fork needs. The file formats are in [`app/README.md`](app/README.md#score-files).

**Built with** [SwiftUI][swiftui] · [TypeScript][ts] on Node and [Cloudflare Workers][run] · [Cloudflare R2][r2] + [CDN][cdn] · [Eleventy][11ty] on [GitHub Pages][pages] · [GitHub Actions][actions]

## Where things are

| Component | Description | Documentation |
|-----------|-------------|---------------|
| **`app/Sources`** | What both apps share, in SwiftUI: models, score polling, alerts, the look. Start with `Models/Match.swift` and `Services/LiveStore.swift` | [`app/README.md`](app/README.md) |
| **`app/Mac`** | The menu bar app: the notch, pinned scores, the menu | [`app/README.md`](app/README.md#mac-build--run) |
| **`app/iOS`**, **`app/LiveActivity`** | The iPhone and iPad app, and its Lock Screen and Dynamic Island scores | [`app/README.md`](app/README.md#iphone-and-ipad) |
| **Backend** | How scores get to the app, what protects them, and push alerts. The code is private | [`docs/backend.md`](docs/backend.md) |
| **`website`** | The Eleventy site. It draws the app's screens in code, including the picture above | [`website/README.md`](website/README.md) |
| **CI** | App, security and website workflows | [`.github/workflows/README.md`](.github/workflows/README.md) |

**Quick start.** With nothing you follow playing, tap the version at the bottom of Settings five times for a scripted demo.

- App: `brew install xcodegen && cd app && xcodegen && open AllDayIDreamAboutSports.xcodeproj`
- Website: `cd website && npm install && npm run serve`

The unsigned Debug build needs no private Firebase config. A fork needs its own cloud projects, score source, signing identity and bundle ID. See [CONTRIBUTING.md](CONTRIBUTING.md) for the full check list.

## Contributions

**This project does not accept contributions.** Pull requests are read and considered, then closed without being merged. The app ships through the Mac App Store, and keeping every line under one copyright holder is what keeps that compatible with the GPL.

If a pull request has a fix or feature worth having, [@thisisnsh](https://github.com/thisisnsh) will make the change themselves, using the pull request as a reference.

You are free to fork the code under the terms of the [license](#license). Bug reports and ideas are welcome as issues:

- [Report a bug or request a feature](https://github.com/thisisnsh/alldayidreamaboutsports/issues/new)
- Look through [open issues](https://github.com/thisisnsh/alldayidreamaboutsports/issues) first. A 👍 on one that already exists counts too.
- Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## License

The original source code and bundled app icons are licensed under **[GPL-3.0-only](LICENSE)**. You may use, study, change and share them, but any copy or modified version you distribute must also be released under the GPL-3.0, with its source code. See [third-party notices](THIRD_PARTY_NOTICES.md) for what the license covers.

Not affiliated with any league, federation, team or player. Names, crests and marks belong to their owners.

## Support and contact

- Email: [hello@thisisnsh.com](mailto:hello@thisisnsh.com)
- Issues: [GitHub Issues](https://github.com/thisisnsh/alldayidreamaboutsports/issues)
- [Privacy Policy](https://alldayidreamaboutsports.com/privacy)

[11ty]: https://www.11ty.dev
[pages]: https://pages.github.com
[swiftui]: https://developer.apple.com/xcode/swiftui/
[ts]: https://www.typescriptlang.org
[run]: https://developers.cloudflare.com/workers/
[r2]: https://developers.cloudflare.com/r2/
[cdn]: https://developers.cloudflare.com/cache/
[tiered]: https://developers.cloudflare.com/cache/how-to/tiered-cache/
[actions]: https://github.com/features/actions
