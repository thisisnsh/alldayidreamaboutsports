// Questions and answers. The questions page has them all; the home, league and
// team pages carry the ones that belong to them. Sport pages have their own in
// sportPages.js.
import { leagueName, theLeague } from "../_lib/names.js";
import { hash, TALK } from "../_lib/features.js";
import leagueFacts from "./leagueFacts.js";
import leagueExtras from "./leagueExtras.json" with { type: "json" };

const q = (q, a) => ({ q, a });

const groups = [
  { title: "The app", id: "app", items: [
    q("What is All Day I Dream About Sports?", "A free scores app for Mac and iPhone. You pick the teams, players and events you follow, in whichever sports you like, and it tells you when something happens in one of their matches."),
    q("Is it free?", "Yes. It's free and open source, with no account and no sign-up."),
    q("Which sports and leagues does it cover?", "Football, cricket, tennis, basketball, American football, baseball, ice hockey, rugby union, rugby league, Aussie rules, motorsport, MMA and golf. That includes the Premier League, NBA, NFL, MLB, NHL and IPL."),
    q("How quickly do alerts arrive?", "Usually within a minute or so, depending on the sport. If updates stop, the app tells you they're delayed instead of showing an old score as the current one."),
    q("Can I choose which alerts I get?", "Yes. Pick Big moments, Key moments or Everything, for all sports at once or one at a time. You can also switch single alerts on and off, so you can have every wicket and no yellow cards."),
    q("What is the best sports app for live scores?", "The one that fits how you follow sport. For statistics in one sport, get an app made for it, such as FotMob for football or Cricbuzz for cricket. To follow several sports and be told what happens, on a Mac as well as an iPhone, get ours."),
    q("Which sports app has no ads?", "Ours has none, and no betting either. Most free scores apps carry ads and charge to remove them."),
    q("Can I watch matches in it?", "No. It has live scores and alerts, not video."),
    q("Can I see yesterday's results?", "Yes. The list has yesterday, today and tomorrow."),
  ] },
  { title: "On a Mac", id: "mac", items: [
    q("What is the best way to see live sports scores on a Mac?", "A menu bar app. It shows today's matches in one click and tells you when something happens, which a browser tab can't do. Ours is free and has all the big sports. We've also compared the others."),
    q("Do I need a MacBook with a notch?", "No. On any other Mac, alerts drop from just below the menu bar."),
    q("Which Macs does it run on?", "Any Mac with macOS 14 or later."),
    q("Will it interrupt me?", "An alert shows for a few seconds and never takes over the keyboard. You choose how long it stays and which screen it uses."),
    q("Can I pin more than one score?", "Yes. Drag each one to a corner and they stack without covering each other. Click a pinned score to see what has happened so far."),
  ] },
  { title: "On an iPhone", id: "iphone", items: [
    q("Can I keep a live score on my Lock Screen?", "Yes. Once a match has started, pin it. The score stays on your Lock Screen while the match is on."),
    q("Does it use the Dynamic Island?", "Yes, on iPhones that have one. A pinned score sits there while you use other apps."),
    q("Do alerts work when the app is closed?", "Yes, once you turn them on. To send them, our push service gets the IDs of what you follow and your alert choices. It doesn't get your name, because the app never asks for it."),
    q("How do I get score notifications without opening an app?", "Follow a team and switch match alerts on. They reach you with the app closed and the phone locked."),
    q("Does it work on iPad?", "Yes, on iPadOS 17 or later."),
  ] },
  { title: "Sports", id: "sports", items: [
    q("Is football here the same as soccer?", "Yes. We say football for soccer and American football for the NFL."),
    q("Can I follow one player?", "In tennis, yes: the top 150 men and the top 150 women. In other sports you follow the team."),
    q("Can I follow one Formula 1 or NASCAR driver?", "No. You follow the race weekend, and hear about the start, a new leader and the result."),
    q("Can I follow a whole league?", "Yes. Follow the league itself and you'll hear about every match in it. Most people then turn the alerts down to final scores."),
  ] },
  { title: "Privacy", id: "privacy", items: [
    q("What do you know about me?", "No name, no email and no account. We count which screens and buttons get used, and we receive crash reports, both under a random ID."),
    q("Is the code public?", "Yes. The app is open source under the GPL-3.0 licence, so anyone can read what it does."),
  ] },
];

const all = groups.flatMap((g) => g.items);
const pick = (...starts) => starts.map((s) => all.find((x) => x.q.startsWith(s)));
const home = pick("What is the best sports app", "Is it free", "Which sports and", "Do I need a MacBook", "How quickly", "Which sports app has no ads");

// What one match is called, and what following it sounds like.
const WORDS = {
  football: { game: "match", every: "every substitution", no: "Only if you choose Everything. Big moments sends you goals and full-time, and nothing in between." },
  cricket: { game: "match", every: "every ball", no: "No. You'll hear about wickets, fifties, hundreds, the end of each innings and the result." },
  basketball: { game: "game", every: "every basket", no: "No. You'll hear when a game starts, when it's close near the end, if it goes to overtime and how it finished." },
  "american-football": { game: "game", every: "every play", no: "No. You'll hear about touchdowns, field goals, safeties and the final score." },
  baseball: { game: "game", every: "every pitch", no: "No. You'll hear about home runs, runs and the final score." },
  hockey: { game: "game", every: "every shot", no: "No. You'll hear about goals, overtime and the final score." },
  "rugby-union": { game: "match", every: "every penalty", no: "Only if you choose Everything. Tries and full-time come first." },
  "rugby-league": { game: "match", every: "every tackle", no: "No. You'll hear about tries and full-time, with cards and conversions if you want them." },
  "australian-football": { game: "match", every: "every goal", no: "No. There are around fifty scoring shots in a match. Pin it to watch the score move." },
};

const LEAGUE = {
  nba: q("What about the WNBA and college basketball?", "Both are in the app, the women's college teams included, along with 16 national teams."),
  nfl: q("Is college football in the app too?", "Yes, 138 teams. So is the UFL, in spring."),
  mlb: q("Does it cover the World Series?", "Yes. The postseason comes with every team you follow."),
  nhl: q("Does it cover the Stanley Cup playoffs?", "Yes. The playoffs come with every team you follow, overtime included."),
  ipl: q("Is the Women's Premier League in the app?", "Yes, along with the Ranji Trophy, more than a dozen other cricket leagues and 30 national sides."),
  wnba: q("Does it cover the WNBA playoffs?", "Yes. The playoffs come with every team you follow."),
  nrl: q("Does it cover the Grand Final?", "Yes. The finals come with every club you follow."),
  afl: q("Does it cover the Grand Final?", "Yes. The finals come with every club you follow."),
  "world-cup": q("Does it cover qualifiers and friendlies?", "Yes. Follow a nation and you get its qualifiers, friendlies and continental tournaments as well."),
};
const the = (league) => theLeague(league.name);

// `count` of a list, picked and ordered by the page's own name.
const some = (list, seed, count) => list.map((x, i) => [hash(`${seed}?${i}`), x]).sort((a, b) => a[0] - b[0]).slice(0, count).map((x) => x[1]);

const lower = (s) => s.replace(/^(A|More|About|Around|All|Late|The|Every|Ovals|Usually) /, (x) => x.toLowerCase());

// A tour or a racing series: there are no teams to pick, you follow all of it.
const forSeries = (league) => {
  const facts = Object.fromEntries(leagueFacts[league.id]), name = leagueName(league.name), racing = league.sport === "racing", l = the(league);
  return [
    q(`What is the best app for ${name} ${racing ? "results" : "scores"}?`, `For every number there is, use the official one. To be told when it starts, who's in front and who won, on a Mac as well as an iPhone, try ours. It's free, and it has ${l} next to 12 other sports.`),
    q(`How do I follow ${l} on my Mac?`, `Download the app from the App Store, search for ${name} and follow it. When there's ${racing ? "a race" : "a tournament"} on, it's in the menu bar, and alerts drop in as things happen.`),
    q(`Can I follow one ${racing ? "driver" : "golfer"}?`, `No. You follow ${l} as a whole. The ${racing ? "order" : "leaderboard"} is one click away from a pinned ${racing ? "race" : "tournament"}.`),
    q(`When does the ${name} season run?`, `${facts.Season}. It's ${lower(facts.Format)}.`),
    q(...leagueExtras[league.id].faq),
  ];
};

const forLeague = (league) => {
  if (league.events) return forSeries(league);
  const w = WORDS[league.sport], facts = Object.fromEntries(leagueFacts[league.id]);
  const teams = league.type === "Cup" ? "nations" : league.sport === "football" || league.id === "major-league-rugby" || league.sport.includes("league") || league.sport.startsWith("aus") ? "clubs" : "teams";
  const name = leagueName(league.name);
  return [
    q(`What is the best app for ${name} scores?`, `It depends on what you want from it. For statistics and line-ups, choose an app made for one sport. To be told what happened and get back to what you were doing, on a Mac as well as an iPhone, try ours. It's free, and it has ${the(league)} next to 12 other sports.`),
    q(`How do I get live ${name} scores on my Mac?`, `Download the app from the App Store and follow ${league.teamCount > 60 ? "your team" : `${the(league)} or one of its ${teams}`}. On the day, ${league.teamCount > 60 ? "their" : "its"} ${w.game === "game" ? "games" : "matches"} are in the menu bar, and alerts drop in as things happen.`),
    q(`Can I follow all of ${the(league)}?`, league.teamCount > 60 ? `Not in one go. With ${league.teamCount} ${teams} it would never stop, so you pick the ones you care about.` : `Yes. Follow ${the(league)} itself to hear about every ${w.game}, or pick ${teams} one by one to keep it quieter.`),
    league.id === "world-cup" ? q("When is the next World Cup?", "In 2030, in Spain, Portugal and Morocco, with three opening matches in South America. Until then your nation still plays qualifiers, friendlies and its own continent's tournament.")
      : facts.Season.startsWith("All year") ? q(`When are ${name} matches played?`, `${facts.Season}.`)
      : q(`When does the ${name} season run?`, `${facts.Season}. It's ${lower(facts.Format)}.`),
    LEAGUE[league.id] || (leagueExtras[league.id]?.faq && q(...leagueExtras[league.id].faq)) || q(`Do cup and European matches count?`, `Yes. When you follow a ${name} club you get their other competitions too.`),
  ];
};

const forTeam = (team, name, the, facts = []) => {
  const w = WORDS[team.sport], games = w.game === "game" ? "games" : "matches", talk = TALK[team.sport];
  const own = the.endsWith("s") ? `${the}'` : `${the}'s`;
  const get = Object.fromEntries(facts), low = (s) => s.replace(/^The /, "the ").replace(/^The$/, "the");
  const about = [];
  if (get.Home) about.push(q(`Where do ${the} play?`, `At ${low(get.Home)}. Wherever the ${w.game} is, the score reaches you the same way.`));
  if (get["Big match"] && !/^Every/.test(get["Big match"])) about.push(q(`Who are ${own} biggest rivals?`, `${get["Big match"]}. Pin a ${w.game} like that and the score stays in sight from start to finish.`));
  if (get["First World Cup"]) about.push(q(`When did ${the} first play at a World Cup?`, `In ${get["First World Cup"]}. Between World Cups they also play in ${low(get["Also plays in"].replace(/^T/, "t"))}, and those matches are in the app too.`));
  if (get["First Test"]) about.push(q(`When did ${the} play their first Test?`, `In ${get["First Test"]}. The app follows their Tests, one-day internationals and T20s.`));
  const mac = [
    q(`How do I get live ${name} scores on my Mac?`, `Download All Day I Dream About Sports from the App Store, search for ${team.displayName} and follow. Every ${w.game} is then one click away in the menu bar on the day.`),
    q(`What is a good app for ${name} scores?`, `If you want to know what happened without opening anything, this one. It's free on Mac and iPhone, and it sends you ${talk.moments}. If you want statistics and line-ups, pair it with an app made for that.`),
    q(`Can I see the ${name} score without opening an app?`, `Yes. On a Mac it drops in at the top of the screen, and on an iPhone it can stay on the Lock Screen while the ${w.game} is on.`),
  ];
  const rest = [
    q(`Can I keep the ${name} score on my iPhone Lock Screen?`, `Yes. When ${the} are playing, pin the ${w.game}. The score stays on your Lock Screen, and in the Dynamic Island if your iPhone has one.`),
    q(`Will I get an alert for ${w.every}?`, w.no),
    q(`I'm watching ${the} later. How do I avoid the score?`, `Unfollow them until you've watched, and don't open the list. Follow them again afterwards. It takes a second each way.`),
    q(`Can I follow ${the} and other teams?`, `Yes, as many as you like, from any sport in the app. Each sport can be as loud or as quiet as you want.`),
    q(`Where do I find yesterday's ${name} result?`, `In the app's list, which has yesterday's, today's and tomorrow's ${games} for everything you follow.`),
    q(`Is it free to follow ${the}?`, `Yes. The app is free on Mac and iPhone, there's no account to make, and you can follow as many teams as you like.`),
  ];
  return [...some(mac, name, 1), ...some(rest, name, 3), ...some(about, name, 1)];
};

export default { groups, home, forLeague, forTeam };
