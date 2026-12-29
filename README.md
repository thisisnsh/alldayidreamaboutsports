<div align="center">

<picture>
<source media="(prefers-color-scheme: dark)" srcset="docs/images/app-dark.webp">
<img src="docs/images/app-light.webp" width="100%" alt="A Mac with a goal alert just below the notch and two pinned scores in the corner, next to the iPhone app's list of today's matches. The scores are examples.">
</picture>

# All Day I Dream About Sports

**Live sports scores on your Mac and iPhone.**

Follow your teams and get on with your day. When something happens in one of their matches, you see it for a few seconds. Then it's gone.

Free · Open source · No account · No ads

[Download on the App Store](https://apps.apple.com/app/all-day-i-dream-about-sports/id6818873010) · [Website](https://alldayidreamaboutsports.com) · [Questions](https://alldayidreamaboutsports.com/questions/) · [Report a bug](https://github.com/thisisnsh/alldayidreamaboutsports/issues/new)

macOS 14, iOS 17 and iPadOS 17 or later

</div>

## The app does the watching

Most scores apps want you to open them. This one is for people who are doing something else while their team plays. You don't check a score. It comes to you, says what happened, and leaves.

<p align="center">
<picture>
<source media="(prefers-color-scheme: dark)" srcset="docs/images/menu-dark.webp">
<img src="docs/images/menu-light.webp" width="62%" alt="The app's list of today's matches, open under the Mac's menu bar, with a live ice hockey game on top.">
</picture>
<picture>
<source media="(prefers-color-scheme: dark)" srcset="docs/images/lock-dark.webp">
<img src="docs/images/lock-light.webp" width="36%" alt="An iPhone's Lock Screen with a pinned basketball score.">
</picture>
</p>

| | On a Mac | On an iPhone or iPad |
| --- | --- | --- |
| **Alerts** | Drop from the notch, or from just below the menu bar on a Mac without one. Your cursor never moves | Notifications, also when the app is closed |
| **Pinned scores** | Float in any corner of the screen, above your windows | Stay on the Lock Screen and in the Dynamic Island |
| **Today's matches** | One click away in the menu bar | The first tab of the app |

- **Yesterday, today and tomorrow.** One list for everything you follow, with live matches first. The calendar has the last two weeks and the next 30 days, with how many matches are on each.
- **Stats.** Where your teams stand, and who scores for them.
- **See how it happened.** Every match has a timeline, so joining late is fine.
- **Celebrations.** On a Mac, your team's badge and confetti fill the screen when it scores or wins.
- **It tells you when it's behind.** If updates stop, the app says they're delayed. An old score is never shown as the current one.

## What you can follow

More than 3,200 teams, players and events. Mix them as you like: a club, a country, a tennis player, a whole league or a race weekend.

| Sport | Some of what's in it |
| --- | --- |
| **Football** | Premier League, La Liga, Serie A, Bundesliga, Ligue 1, national teams and dozens more leagues |
| **Cricket** | Internationals, IPL, Big Bash, Pakistan Super League, SA20, Women's Premier League |
| **Basketball** | NBA, WNBA, NBL, college, national teams |
| **American football** | NFL, college, UFL |
| **Baseball** | MLB, college |
| **Ice hockey** | NHL, PWHL |
| **Tennis** | The top 150 men and the top 150 women, and tournaments |
| **Rugby union** | National teams, Premiership, Top 14, United Rugby Championship, Super Rugby Pacific |
| **Rugby league** | NRL |
| **Aussie rules** | AFL |
| **Motorsport** | Formula 1, NASCAR, IndyCar |
| **MMA** | UFC, PFL |
| **Golf** | PGA Tour, DP World Tour, LIV Golf, LPGA Tour |

Look for yours among the [teams](https://alldayidreamaboutsports.com/teams/) and [leagues](https://alldayidreamaboutsports.com/leagues/) on the website, or search in the app.

## How it works

```mermaid
flowchart LR
  api["Data API<br>on our server"] --> files[("Score files<br>Cloudflare R2")] --> cdn["Cloudflare CDN"] --> apps["Mac, iPhone<br>and iPad"]
  store[("Data store<br>who wants alerts")] --> api
  api --> apple["Apple push"] --> closed["iPhone and iPad,<br>app closed"]
```

1. **The data API brings every sport into one format.** A match has sides, a clock and a list of moments, whether it's a Test match or a title fight. The app has no sport built in, so a new one needs no app update.
2. **It writes small files, not answers.** There is one file for the catalog, one per sport per day, and one per sport for what's on right now. They sit on Cloudflare's CDN, and everyone reads the same copies, so a busy Saturday costs about as much as a quiet Tuesday.
3. **The app reads only the sports you follow.** While one of your matches is on, it looks as often as every 10 seconds. The rest of the time it hardly looks at all.
4. **Your device finds the news.** Every moment has an id that never changes. One the app hasn't seen before becomes an alert.
5. **A closed iPhone app gets a push.** If you turn on alerts or pin a score on an iPhone or iPad, our data store keeps Apple's address for that device and the ids of what you follow, without a name. The server then sends news through Apple as soon as it notices it.

On a Mac, the teams you follow never leave the device. Both apps send anonymous usage and crash data, never which team, player or match. The [privacy policy](https://alldayidreamaboutsports.com/privacy/) has the details.

The server's code is private. [The backend guide](docs/backend.md) explains what it does, how the score files are protected and what a fork needs.

**Built with** [SwiftUI](https://developer.apple.com/xcode/swiftui/), [TypeScript](https://www.typescriptlang.org), [Cloudflare](https://developers.cloudflare.com) R2, CDN and Workers, and [Eleventy](https://www.11ty.dev) for the website.

## Contributing

Bug reports and ideas are welcome as [issues](https://github.com/thisisnsh/alldayidreamaboutsports/issues). Code contributions aren't accepted, because the app ships through the App Store and that only fits the GPL while all of the code has one copyright holder.

You're free to fork it. [CONTRIBUTING.md](CONTRIBUTING.md) says how to build and check it, and the [app](app/README.md) and [website](website/README.md) have guides of their own.

## License

[GNU General Public License v3.0 only](LICENSE). If you distribute a copy or a changed version, it has to come with its source code under the same license. [Third-party notices](THIRD_PARTY_NOTICES.md) say what the license covers.

Not affiliated with any league, federation, team or player. Names, crests and marks belong to their owners. The scores in the pictures are examples.

## Support

Email [hello@thisisnsh.com](mailto:hello@thisisnsh.com), or look through the [support page](https://alldayidreamaboutsports.com/support/). Please report security problems privately, as [SECURITY.md](SECURITY.md) describes.
