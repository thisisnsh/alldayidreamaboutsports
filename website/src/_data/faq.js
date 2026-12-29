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
    q("Can I choose which alerts I get?", "Yes. They are all on to begin with, and each has its own switch in every sport, so you can have every wicket and no yellow cards. One more switch turns off all of them."),
    q("What is the best sports app for live scores?", "The one that fits how you follow sport. For the deepest statistics in one sport, get an app made for it, such as FotMob for football or Cricbuzz for cricket. To follow several sports and be told what happens, on a Mac as well as an iPhone, get ours."),
    q("Which sports app has no ads?", "Ours has none, and no betting either. Most free scores apps carry ads and charge to remove them."),
    q("Can I watch matches in it?", "No. It has live scores and alerts, not video."),
    q("Can I see yesterday's results?", "Yes. They're in the list, under today's and tomorrow's matches. In most big leagues the calendar goes back two weeks, and a team's own page has its results from the whole season."),
    q("How far ahead can I see fixtures?", "30 days. The calendar shows how many matches you have on each day, and a tap opens that day. A team's own page has the rest of its season. Cricket, tennis, rugby, motorsport, MMA and golf show up a day or two before."),
    q("Does it have league tables and line-ups?", "Yes. The Stats tab shows where your teams stand in most leagues, with the top scorers in football. Open a match for its stats, and in the big football leagues for the line-ups."),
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
    q("Do alerts work when the app is closed?", "Yes, once you turn them on. To send them, our server gets the IDs of what you follow and your alert choices. It doesn't get your name, because the app never asks for it."),
    q("How do I get score notifications without opening an app?", "Follow a team and switch match alerts on. They reach you with the app closed and the phone locked."),
    q("Does it work on iPad?", "Yes, on iPadOS 17 or later."),
  ] },
  { title: "Sports", id: "sports", items: [
    q("Is football here the same as soccer?", "Yes. We say football for soccer and American football for the NFL."),
    q("Can I follow one player?", "In tennis, yes: the top 150 men and the top 150 women. In other sports you follow the team."),
    q("Can I follow one Formula 1 or NASCAR driver?", "No. You follow the race weekend, and hear about the start, a new leader and the result."),
    q("Can I follow a whole league?", "Yes. Follow the league itself and you'll hear about every match in it. That can be a lot of alerts, so you may want to switch off all but the final scores."),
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
  football: { game: "match", every: "every substitution", no: "Yes, unless you switch that one off. Every kind of alert has its own switch, so you can keep goals and full-time and nothing in between." },
  cricket: { game: "match", every: "every ball", no: "No. You'll hear about wickets, fifties, hundreds, the end of each innings and the result." },
  basketball: { game: "game", every: "every basket", no: "No. You'll hear when a game starts, the score after each quarter, when it's close near the end, if it goes to overtime and how it finished." },
  "american-football": { game: "game", every: "every play", no: "No. You'll hear about touchdowns, field goals, safeties and the final score." },
  baseball: { game: "game", every: "every pitch", no: "No. You'll hear about home runs, runs and the final score." },
  hockey: { game: "game", every: "every shot", no: "No. You'll hear about goals, the end of each period, overtime and the final score." },
  "rugby-union": { game: "match", every: "every penalty", no: "You'll hear about the ones that score, unless you switch that alert off. Tries and full-time have switches of their own." },
  "rugby-league": { game: "match", every: "every tackle", no: "No. You'll hear about tries, penalties, conversions, cards and full-time, and you can switch off any of them." },
  "australian-football": { game: "match", every: "every goal", no: "No. There are around fifty scoring shots in a match. You'll hear the score after each quarter, and you can pin the match to watch it move." },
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
    q(`What is the best app for ${name} ${racing ? "results" : "scores"}?`, `For every number there is, use the official one. To be told when it starts, who's in front and who won, on a Mac as well as an iPhone, try ours. It's free, and it has ${l} next to plenty of other sports.`),
    q(`How do I follow ${l} on my Mac?`, `Download the app from the App Store, search for ${name} and follow it. When there's ${racing ? "a race" : "a tournament"} on, it's in the menu bar, and alerts drop in as things happen.`),
    q(`Can I follow one ${racing ? "driver" : "golfer"}?`, `No. You follow ${l} as a whole. The ${racing ? "order" : "leaderboard"} is one click away from a pinned ${racing ? "race" : "tournament"}.`),
    q(...leagueExtras[league.id].faq),
  ];
};

const forLeague = (league, story = {}) => [...(story.faq || []).map(([x, y]) => q(x, y)), ...aboutApp(league)];
const aboutApp = (league) => {
  if (league.events) return forSeries(league);
  const w = WORDS[league.sport], facts = Object.fromEntries(leagueFacts[league.id]);
  const teams = league.type === "Cup" ? "nations" : league.sport === "football" || league.id === "major-league-rugby" || league.sport.includes("league") || league.sport.startsWith("aus") ? "clubs" : "teams";
  const name = leagueName(league.name);
  return [
    q(`What is the best app for ${name} scores?`, `It depends on what you want from it. For every last statistic, choose an app made for one sport. To be told what happened and get back to what you were doing, on a Mac as well as an iPhone, try ours. It's free, and it has ${the(league)} next to plenty of other sports.`),
    q(`How do I get live ${name} scores on my Mac?`, `Download the app from the App Store and follow ${league.teamCount > 60 ? "your team" : `${the(league)} or one of its ${teams}`}. On the day, ${league.teamCount > 60 ? "their" : "its"} ${w.game === "game" ? "games" : "matches"} are in the menu bar, and alerts drop in as things happen.`),
    q(`Can I follow all of ${the(league)}?`, league.teamCount > 60 ? `Not in one go. With ${league.teamCount} ${teams} it would never stop, so you pick the ones you care about.` : `Yes. Follow ${the(league)} itself to hear about every ${w.game}, or pick ${teams} one by one to keep it quieter.`),
    LEAGUE[league.id] || (leagueExtras[league.id]?.faq && q(...leagueExtras[league.id].faq)) || q(`Do cup and European matches count?`, `Yes. When you follow a ${name} club you get their other competitions too.`),
  ];
};

const and = (list) => (list.length < 2 ? list.join("") : `${list.slice(0, -1).join(", ")} and ${list.at(-1)}`);
const COACH = /^(head coach|coach|manager)$/i;

// First what people ask about every team, with this one's name in it. Then its own
// questions from teamAbout.json. Answers about people come out of teamPeople.json
// and nowhere else, so the weekly update corrects them on every page at once.
// Sports whose teams have their season in the app. The rest show up a day or two before.
const SEASONS = new Set(["football", "basketball", "american-football", "baseball", "hockey", "australian-football"]);

const forTeam = (team, name, the, story = {}, people = {}) => {
  const w = WORDS[team.sport], games = w.game === "game" ? "games" : "matches", talk = TALK[team.sport], nation = team.national;
  const own = the.endsWith("s") ? `${the}'` : `${the}'s`;
  const ask = [
    q(`When do ${the} play next?`, `${SEASONS.has(team.sport) ? `Follow ${the} and the app's calendar has their ${games} for the next 30 days. You also hear when one starts.` : `If it's today or tomorrow, the ${w.game} is in the app's list. Follow ${the} and you don't have to check: you hear when it starts.`}`),
    q(`Did ${the} win?`, `Yesterday's result is in the app next to today's ${games}. When you follow ${the}, the final score also comes to you as soon as it's over.`),
    q(`How do I get ${name} score notifications?`, `Download All Day I Dream About Sports from the App Store, search for ${team.displayName} and tap follow. You get ${talk.moments} on your Mac and iPhone, with the app closed too.`),
  ];
  const extra = [
    q(`Can I see the ${name} score on my iPhone Lock Screen?`, `Yes. When ${the} are playing, pin the ${w.game}. The score stays on the Lock Screen, and in the Dynamic Island if your iPhone has one.`),
    q(`How do I follow ${the} on a Mac while I work?`, `Follow them in the app. Alerts drop in at the top of the screen for a few seconds, and you can pin the score to a corner for the ${games} that matter.`),
    q(`Will I get an alert for ${w.every} in ${name} ${games}?`, w.no),
    q(`Can I watch ${name} ${games} in the app?`, `No, it has live scores and alerts, not video. It's for the ${games} you can't watch.`),
  ];
  const who = [], coach = people.staff?.find(([r]) => COACH.test(r)), captain = people.staff?.find(([r]) => /captain/i.test(r)), count = Object.values(people.players || {}).flat().length;
  if (people.stars?.length > 3 && count) who.push(q(nation ? `Who is in the ${name} squad?` : `Who plays for ${the}?`, `The best known names in the ${nation ? "latest " : ""}squad are ${and(people.stars.slice(0, 5))}. All ${count} players are listed higher up on this page.`));
  if (coach) who.push(q(`Who ${/manager/i.test(coach[0]) ? "manages" : "coaches"} ${the}?`, `${coach[1]} is the ${coach[0].toLowerCase()}.${captain ? ` The ${captain[0].toLowerCase()} is ${captain[1]}.` : ""}`));
  if (people.owner && !nation) who.push(q(`Who owns ${the}?`, `${people.owner.replace(/^./, (c) => c.toUpperCase()).replace(/\.$/, "")}.`));
  return [...(story.faq || []).map(([x, y]) => q(x, y)), ...who, ...ask, ...some(extra, name, 1)].filter((x, i, all) => all.findIndex((o) => o.q.toLowerCase() === x.q.toLowerCase()) === i);
};

export default { groups, home, forLeague, forTeam };
