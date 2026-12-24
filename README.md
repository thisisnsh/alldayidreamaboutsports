<div align="center">

<img src="website/src/assets/app-icon.png" width="112" alt="All Day I Dream About Sports app icon">

# All Day I Dream About Sports

**Live scores from 13 sports that drop right below your MacBook notch.**

A free menu bar app for people who are supposed to be working while their team plays. Goals, wickets, touchdowns, sets and results slide in under the notch, a capsule keeps the score in a corner, and you never open a browser tab.

[![GPL-3.0 License](https://img.shields.io/badge/License-GPL--3.0-blue.svg)](LICENSE)
[![macOS](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)](https://alldayidreamaboutsports.com)
[![Mac App Store](https://img.shields.io/badge/Mac_App_Store-Download-0D96F6?logo=appstore&logoColor=white)](https://apps.apple.com/app/all-day-i-dream-about-sports/id6818873010)
![Windows Planned](https://img.shields.io/badge/Windows-Planned-0078D6?logo=windows&logoColor=white)

[![Website](https://img.shields.io/badge/Website-alldayidreamaboutsports.com-blue)](https://alldayidreamaboutsports.com)
[![Demo Video](https://img.shields.io/badge/▶_Watch-the_demo-red?logo=youtube)](https://youtu.be/B75DYFddkV0)

<img src="website/media/all-sports-promo.gif" width="720" alt="All Day I Dream About Sports on a MacBook: a goal alert dropping below the notch, a live score capsule pinned to the top-right corner, and a goal celebration on screen." style="border-radius: 16px;">

</div>

<br>

## 📖 About

All Day I Dream About Sports follows 13 sports from your menu bar:

| | | |
|---|---|---|
| ⚽ Football | 🏏 Cricket | 🎾 Tennis |
| 🏀 Basketball | 🏈 American football | ⚾ Baseball |
| 🏒 Ice hockey | 🏉 Rugby union and league | 🏉 Australian football |
| 🏁 Formula 1 | 🥊 MMA | ⛳ Golf |

Follow teams in the team sports, players and tournaments in tennis, and the whole event in Formula 1, MMA and golf. When something happens in one of their matches, it appears under the notch for a moment and then gets out of the way. There is no window to keep open, no Dock icon and no account.

**Made for:**
- 💻 Watching the match out of the corner of your eye during work
- 📺 Following a game you can't stream
- 🗓️ Midweek matches that start in the middle of your afternoon
- 🌍 Teams in another time zone

<br>

## 📥 Download

<div align="center">

### 💻 On your Mac

*Free on the Mac App Store for macOS 14 and later.*

[![Download on the Mac App Store](https://img.shields.io/badge/Download_on_the-Mac_App_Store-000000?style=for-the-badge&logo=apple&logoColor=white)](https://apps.apple.com/app/all-day-i-dream-about-sports/id6818873010)

**More at [alldayidreamaboutsports.com](https://alldayidreamaboutsports.com)**

</div>

<br>

## ✨ Why this app?

- **Free.** No subscription, no trial, no paid tier and no ads.
- **No account.** There is nothing to sign up for. Your teams and settings stay on your Mac.
- **Stays out of your way.** Alerts never take focus, and the score capsule sits in a corner you choose.
- **Open source.** Licensed under GPL-3.0, with the code right here.

<br>

## ⚡ Features

### 🔔 Every moment, dropped under the notch

Every sport has its own moments: goals, cards and VAR decisions in football, wickets and hundreds in cricket, touchdowns in American football, sets and tiebreaks in tennis, a new leader in a Grand Prix, and the final result everywhere. They slide in below the notch as they happen.

### 🎚️ Pick how much you hear

Choose **Big moments**, **Key moments** or **Everything**, or open **Customize events**, pick a sport and switch each event type on or off yourself.

### 📌 A live score you can pin

Pin a match you follow and its score floats in the top-right corner. Drag it anywhere and it snaps to the nearest corner; pin several and they stack without overlapping. Click a capsule to see what has happened so far, or the leaderboard of a race (click again to shrink it), right-click to unpin, and choose small, medium or large.

### 🎉 Celebrations

When your team scores or wins, its team's crest and confetti burst from the bottom corners of the screen and sweep in toward the middle. Switching **Confetti** on in Settings plays a sample burst.

### 🏟️ Just what you follow

The menu shows what's on today for the teams, players and events you follow, and nothing else. The arrows next to **Today** step back to yesterday's results and ahead to tomorrow.

### ⏱️ Honest about time

Each match shows its own clock: 90+3′, Q4 1:52, Set 3, Lap 47, Stumps. If scores stop arriving, the app says updates are delayed instead of showing an old score as current.

### 🖥️ Fits into your Mac

Pick which screen the alerts appear on. The app follows light and dark mode, can open at login and lives only in the menu bar.

<br>

## 🚀 How to use it

1. Open the app. A short onboarding window walks you through it once
2. Click the icon in the menu bar and pick a sport, then follow teams, players or events
3. Open Settings to choose your alerts, your screen and your capsule size
4. Go back to work. When a match starts, the alerts come to you
5. On a live match in the menu, choose **Pin to screen** to keep its score in the corner

<br>

## ⚙️ How it works

```
 score files ───▶ Cloudflare R2 ──▶ CDN edge ◀──── menu bar and iPhone apps
                                       ▲
                                       └────────── push service ──▶ APNs ──▶ locked iPhones
```

- **Everything is a small cached file.** [Cloudflare R2][r2] holds one catalog of sports, leagues and teams, one file per sport per day, and one file per sport for what is on right now. Every device reads the same copies through the [CDN][cdn].
- **Reads cost the same at any scale.** Cloudflare's [tiered caching][tiered] absorbs the rush when every copy expires at once, so the edge answers and R2 barely sees it. An unchanged file comes back as an empty 304.
- **One format for every sport.** A match has sides, a clock and a list of moments, each with an id that never changes. The app has no sport built in: the catalog says which moments a sport has, so a new sport needs no app update.
- **The app does the rest locally.** It polls only the sports you follow, and only quickly while one of your matches is on. A moment it hasn't seen becomes an alert. What you follow never leaves your Mac.
- **The App Store handles updates.** There is no remote config. To stop the app in an emergency, cut CDN access, as the [emergency-stop runbook](infra/README.md#emergency-stop-runbook) describes.

The file formats are described in [`app/README.md`](app/README.md#score-files). A fork has to publish its own files.

**Built with** [SwiftUI][swiftui] · [TypeScript][ts] on [GCP Cloud Run][run] · [Cloudflare R2][r2] + [CDN][cdn] · [Eleventy][11ty] on [GitHub Pages][pages] · [GitHub Actions][actions]

<br>

## 👨‍💻 Building from source

| Component | Description | Documentation |
|-----------|-------------|---------------|
| **App** | Native SwiftUI menu bar app for macOS 14+, generated with XcodeGen | [`app/README.md`](app/README.md) |
| **Backend** | Push alerts for iPhone and iPad, and the 1.x score publisher, in TypeScript | [`backend/README.md`](backend/README.md) |
| **Infra** | One-time GCP and R2 setup scripts, plus the emergency-stop runbook | [`infra/README.md`](infra/README.md) |
| **Website** | Eleventy landing page and privacy policy | [`website/README.md`](website/README.md) |
| **Tester** | Staging-only tooling for the 1.x files: fake publisher and load test | [`tester/README.md`](tester/README.md) |
| **CI** | Backend, app, security and website workflows | [`.github/workflows/README.md`](.github/workflows/README.md) |

**Quick start**

- App: `brew install xcodegen && cd app && xcodegen && open AllDayIDreamAboutSports.xcodeproj`
- Backend: `cd backend && npm install && npm test && npm run dev`
- Website: `cd website && npm install && npm run serve`

The unsigned Debug build needs no private Firebase config. A fork needs its own cloud projects, score source, signing identity and bundle ID. See [CONTRIBUTING.md](CONTRIBUTING.md) for the full check list.

<br>

## 🚫 Contributions

**This project does not accept contributions.** Pull requests are read and considered, then closed without being merged. The app ships through the Mac App Store, and keeping every line under one copyright holder is what keeps that compatible with the GPL.

If a pull request has a fix or feature worth having, [@thisisnsh](https://github.com/thisisnsh) will make the change themselves, using the pull request as a reference.

You are free to fork the code under the terms of the [license](#-license). Bug reports and ideas are welcome as issues:

- [Report a bug or request a feature](https://github.com/thisisnsh/alldayidreamaboutsports/issues/new)
- Look through [open issues](https://github.com/thisisnsh/alldayidreamaboutsports/issues) first. A 👍 on one that already exists counts too.
- Report security problems privately, as described in [SECURITY.md](SECURITY.md).

<br>

## 📜 License

The original source code and bundled app icons are licensed under **[GPL-3.0-only](LICENSE)**. You may use, study, change and share them, but any copy or modified version you distribute must also be released under the GPL-3.0, with its source code. See [third-party notices](THIRD_PARTY_NOTICES.md) for what the license covers.

Not affiliated with any league, federation, team or player. Names, crests and marks belong to their owners.

<br>

## 💬 Support & contact

- Email: [hello@thisisnsh.com](mailto:hello@thisisnsh.com)
- Issues: [GitHub Issues](https://github.com/thisisnsh/alldayidreamaboutsports/issues)
- [Privacy Policy](https://alldayidreamaboutsports.com/privacy)

[11ty]: https://www.11ty.dev
[pages]: https://pages.github.com
[swiftui]: https://developer.apple.com/xcode/swiftui/
[ts]: https://www.typescriptlang.org
[run]: https://cloud.google.com/run
[r2]: https://developers.cloudflare.com/r2/
[cdn]: https://developers.cloudflare.com/cache/
[tiered]: https://developers.cloudflare.com/cache/how-to/tiered-cache/
[actions]: https://github.com/features/actions


### iPhone/iPad background delivery

The mobile target adds an optional, isolated [CDN-to-APNs service](backend/PUSH.md).
It reads the same cached files as the apps. See its README for GitHub Secrets,
deployment and native setup.
