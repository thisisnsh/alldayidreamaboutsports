// Questions and answers. The questions page has them all; the home, league and
// team pages carry the ones that belong to them. Sport pages have their own in
// sportPages.js.
import { leagueName, theLeague } from "../_lib/names.js";

const q = (q, a) => ({ q, a });

const groups = [
  { title: "The app", id: "app", items: [
    q("What is All Day I Dream About Sports?", "A free scores app for Mac and iPhone. You pick the teams, players and events you follow in 13 sports, and it tells you when something happens in one of their matches."),
    q("Is it free?", "Yes. It's free and open source, with no account and no sign-up."),
    q("Which sports and leagues does it cover?", "Football, cricket, tennis, basketball, American football, baseball, ice hockey, rugby union, rugby league, Aussie rules, Formula 1, MMA and golf. That includes the Premier League, NBA, NFL, MLB, NHL and IPL."),
    q("How quickly do alerts arrive?", "Usually within a minute or so, depending on the sport. If updates stop, the app tells you they're delayed instead of showing an old score as the current one."),
    q("Can I choose which alerts I get?", "Yes. Pick Big moments, Key moments or Everything, for all sports at once or one at a time. You can also switch single alerts on and off, so you can have every wicket and no yellow cards."),
    q("Can I watch matches in it?", "No. It has live scores and alerts, not video."),
    q("Can I see yesterday's results?", "Yes. The list has yesterday, today and tomorrow."),
  ] },
  { title: "On a Mac", id: "mac", items: [
    q("What is the best way to see live sports scores on a Mac?", "For one match, a browser tab is enough. To be told when something happens, use a menu bar app like this one. Our guide compares the main ones, including those we don't make."),
    q("Do I need a MacBook with a notch?", "No. On any other Mac, alerts drop from just below the menu bar."),
    q("Which Macs does it run on?", "Any Mac with macOS 14 or later."),
    q("Will it interrupt me?", "An alert shows for a few seconds and never takes over the keyboard. You choose how long it stays and which screen it uses."),
    q("Can I pin more than one score?", "Yes. Drag each one to a corner and they stack without covering each other. Click a pinned score to see what has happened so far."),
  ] },
  { title: "On an iPhone", id: "iphone", items: [
    q("Can I keep a live score on my Lock Screen?", "Yes. Once a match has started, pin it. The score stays on your Lock Screen while the match is on."),
    q("Does it use the Dynamic Island?", "Yes, on iPhones that have one. A pinned score sits there while you use other apps."),
    q("Do alerts work when the app is closed?", "Yes, once you turn them on. To send them, our push service gets the IDs of what you follow and your alert choices. It doesn't get your name, because the app never asks for it."),
    q("Does it work on iPad?", "Yes, on iPadOS 17 or later."),
  ] },
  { title: "Sports", id: "sports", items: [
    q("Is football here the same as soccer?", "Yes. We say football for soccer and American football for the NFL."),
    q("Can I follow one player?", "In tennis, yes: the top 150 men and the top 150 women. In other sports you follow the team."),
    q("Can I follow one Formula 1 driver?", "No. You follow the race weekend, and hear about the start, a new leader and the result."),
    q("Can I follow a whole league?", "Yes. Follow the league itself and you'll hear about every match in it. Most people then turn the alerts down to final scores."),
  ] },
  { title: "Privacy", id: "privacy", items: [
    q("What do you know about me?", "No name, no email and no account. We count which screens and buttons get used, and we receive crash reports, both under a random ID."),
    q("Is the code public?", "Yes. The app is open source under the GPL-3.0 licence, so anyone can read what it does."),
  ] },
];

const all = groups.flatMap((g) => g.items);
const pick = (...starts) => starts.map((s) => all.find((x) => x.q.startsWith(s)));
const home = pick("Is it free", "Which sports", "Do I need a MacBook", "How quickly");

// What one match is called, and what following it sounds like.
const WORDS = {
  football: { game: "match", every: "every substitution", no: "Only if you choose Everything. Big moments sends you goals and full-time, and nothing in between." },
  cricket: { game: "match", every: "every ball", no: "No. You'll hear about wickets, fifties, hundreds, the end of each innings and the result." },
  basketball: { game: "game", every: "every basket", no: "No. You'll hear when a game starts, when it's close near the end, if it goes to overtime and how it finished." },
  "american-football": { game: "game", every: "every play", no: "No. You'll hear about touchdowns, field goals, safeties and the final score." },
  baseball: { game: "game", every: "every pitch", no: "No. You'll hear about home runs, runs and the final score." },
  hockey: { game: "game", every: "every shot", no: "No. You'll hear about goals, overtime and the final score." },
  "rugby-league": { game: "match", every: "every tackle", no: "No. You'll hear about tries and full-time, with cards and conversions if you want them." },
  "australian-football": { game: "match", every: "every goal", no: "No. There are around fifty scoring shots in a match. Pin it to watch the score move." },
};

const LEAGUE = {
  nba: q("What about the WNBA and college basketball?", "Both are in the app, along with 16 national teams."),
  nfl: q("Is college football in the app too?", "Yes, 138 teams."),
  mlb: q("Does it cover the World Series?", "Yes. The postseason comes with every team you follow."),
  nhl: q("Does it cover the Stanley Cup playoffs?", "Yes. The playoffs come with every team you follow, overtime included."),
  ipl: q("Is the Women's Premier League in the app?", "Yes, along with nine more cricket leagues and 30 national sides."),
  wnba: q("Does it cover the WNBA playoffs?", "Yes. The playoffs come with every team you follow."),
  nrl: q("Does it cover the Grand Final?", "Yes. The finals come with every club you follow."),
  afl: q("Does it cover the Grand Final?", "Yes. The finals come with every club you follow."),
  1: q("Does it cover qualifiers and friendlies?", "Yes. Follow a nation and you get its qualifiers, friendlies and continental tournaments as well."),
};
const the = (league) => theLeague(league.name);

const forLeague = (league) => {
  const w = WORDS[league.sport];
  const teams = league.id === 1 ? "nations" : league.sport === "football" || league.sport.includes("league") || league.sport.startsWith("aus") ? "clubs" : "teams";
  const name = leagueName(league.name);
  return [
    q(`How do I get live ${name} scores on my Mac?`, `Download the app from the App Store and follow ${the(league)} or one of its ${teams}. On the day, its ${w.game === "game" ? "games" : "matches"} are in the menu bar, and alerts drop in as things happen.`),
    q(`Can I follow all of ${the(league)}?`, `Yes. Follow ${the(league)} itself to hear about every ${w.game}, or pick ${teams} one by one to keep it quieter.`),
    LEAGUE[league.id] || q(`Do cup and European matches count?`, `Yes. When you follow a ${name} club you get their other competitions too.`),
  ];
};

const forTeam = (team, name, the) => {
  const w = WORDS[team.sport];
  return [
    q(`How do I get live ${name} scores on my Mac?`, `Download All Day I Dream About Sports from the App Store, search for ${team.displayName} and follow. Every ${w.game} is then one click away in the menu bar on the day.`),
    q(`Can I keep the ${name} score on my iPhone Lock Screen?`, `Yes. When ${the} are playing, pin the ${w.game}. The score stays on your Lock Screen, and in the Dynamic Island if your iPhone has one.`),
    q(`Will I get an alert for ${w.every}?`, w.no),
  ];
};

export default { groups, home, forLeague, forTeam };
