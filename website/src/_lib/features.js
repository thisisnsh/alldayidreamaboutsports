// What the app does, told a little differently on every page.
//
// Each feature has several versions. A page's address picks which version it
// gets and which features go in its list, so two neighbouring pages rarely read
// alike, and a page reads the same on every build.
//
// In the texts: {the} is who the page is about, as something you can follow
// ("Arsenal", "the Lakers", "the Premier League", "your team"). {name} goes in
// front of a noun ("Arsenal", "Lakers", "Premier League", "football"). {game}
// and {games} are what the sport calls them. {moment} is one of its alerts, and
// {moments} two or three.

const FEATURES = {
  mac: [
    ["It drops from the notch", "{Moment} slides out from under the notch, stays for a few seconds and goes back up. Your cursor never moves."],
    ["You're told, then left alone", "When there's {moment}, the score drops in at the top of your Mac's screen. A few seconds later it's gone and you're still in the same window."],
    ["No tab to keep open", "Follow {the} and the Mac does the watching. News of {moment} arrives at the top of the screen, whatever app you're in."],
    ["At the top of the screen, not in the way", "Alerts hang from the notch for a moment. On a Mac without one, they drop from just below the menu bar."],
    ["Work in one window, sport above it", "You see {moment} the way you'd see somebody wave from across the room: quickly, and only when there's a reason."],
    ["Looks after itself", "You don't check a {name} score. It comes to you, says what happened, and leaves. You choose how long it stays and on which screen."],
  ],
  phone: [
    ["On your Lock Screen", "Pin a {name} {game} once it's live and the score stays on your Lock Screen, changing by itself."],
    ["A score you can glance at", "Put your iPhone on the desk with the {game} pinned. The score and the clock are on the Lock Screen, so you never have to unlock it."],
    ["In the Dynamic Island", "Pin the {game} and its score sits in the Dynamic Island while you read, reply or play something else. It's on the Lock Screen too."],
    ["For when you're away from the desk", "The iPhone app sends the same alerts, even when it's closed. Pin a {game} and the score waits on your Lock Screen."],
    ["It works while the phone is locked", "Alerts for {the} arrive with the app closed. A pinned {game} keeps its score on the Lock Screen until it's over."],
  ],
  pin: [
    ["Pin a score to your screen", "Keep one {name} {game} in a corner of your Mac's screen. Drag it to another corner if it's in the way."],
    ["A small scoreboard in the corner", "Pinned {games} float above your windows with the score and the clock. Have several and they stack neatly."],
    ["For the ones that matter", "Some {games} deserve more than alerts. Pin those, and the score stays in sight while you work."],
    ["Watch two at once", "Pin more than one {game} and they line up in a corner, one under the other. Unpin them when they stop being interesting."],
    ["Click it for the story", "A pinned score opens to show what has happened so far, so joining late isn't a problem."],
  ],
  levels: [
    ["Three volumes", "Big moments, Key moments or Everything. Start with the first, and turn it up for the {games} that count."],
    ["You decide how much", "Choose Big moments for {moments}. Key moments adds a little more, and Everything is what it says."],
    ["As quiet as you like", "Set how much you hear, for all sports at once or for one at a time. You might want everything here and only results elsewhere."],
    ["Turn the volume down", "If {moments} are all you want, choose Big moments. The rest is there when you ask for it."],
    ["Loud for one, quiet for the rest", "Each sport has its own level, so following {the} closely doesn't mean hearing everything about everybody."],
  ],
  switches: [
    ["Every alert has a switch", "Don't care about one kind of alert? Switch it off and keep the others."],
    ["Pick them one by one", "Under the three levels is a list of every alert there is. Turn single ones on or off until it suits you."],
    ["Only what you asked for", "You can have {moment} and not the interval, or the final score and nothing else."],
    ["Fine-tune it once", "Spend a minute in Settings choosing which alerts you want, and you won't have to think about it again."],
  ],
  list: [
    ["Yesterday, today and tomorrow", "One list has the {games} you follow for all three days, so you can see what you missed and what's coming."],
    ["One list for the day", "Open the app and today's {games} are there, live ones first. Yesterday's results and tomorrow's {games} are one tap away."],
    ["What's on, at a glance", "Click the menu bar on a Mac, or open the app on your phone, and there are today's {games} for everything you follow."],
    ["Missed it? It's still there", "Yesterday's results stay in the list, next to today's {games} and tomorrow's."],
  ],
  story: [
    ["See how it happened", "Open a {game} for a timeline of what has gone on, from the start to the latest {word}."],
    ["Catch up in ten seconds", "Every {game} has a short history: what happened, when, and what the score was after it."],
    ["Joining late is fine", "The timeline shows every big moment so far, so you know why the score is what it is."],
    ["The score, and the reason for it", "Tap a {name} {game} to read back through it in order."],
  ],
  mix: [
    ["Not only {sport}", "The app has plenty of other sports. Follow {the}, then add a tennis player, a cricket team and a race weekend to the same list."],
    ["All your teams in one place", "Most people follow more than one thing. Put {the} next to the rest of them, whatever the sport."],
    ["Room for the others too", "More than 3,200 teams, players and events are in the app, and following one more takes a second."],
    ["One app for the whole week", "{Sport} today, something else tomorrow. It's the same list and the same alerts for every sport you follow."],
  ],
  free: [
    ["Free, with nothing to sign up for", "Download it, pick {the} and you're done. There's no account to make and no email to give."],
    ["Free and open source", "It costs nothing, and anyone can read the code to see what it does."],
    ["Set up in about a minute", "Search for {the}, tap follow, choose how much you want to hear. That's all of it. No account."],
    ["No sign-up, no ads", "The app doesn't know your name, because it never asks. It's free on Mac and iPhone."],
  ],
  honest: [
    ["It tells you when it's behind", "Scores are usually no more than a minute or so old. If updates stop, the app says they're delayed."],
    ["A score you can trust", "If the updates stop coming, you'll see that they're delayed. An old score is never shown as the current one."],
    ["When a score is taken back", "If a decision changes, the score goes back to what it was, so you aren't left celebrating the wrong thing."],
  ],
  screens: [
    ["Two screens? Pick one", "Choose which screen alerts use, so they land on your laptop and not on the one you're presenting from."],
    ["Mac, iPhone and iPad", "It's the same idea on all three: follow {the}, and hear about it when something happens."],
    ["At your desk and away from it", "Get the Mac app for the working day and the iPhone app for the rest of it. Both are free."],
  ],
};

const HEADINGS = [
  "On your Mac and on your iPhone", "How the app keeps you posted", "What the app does",
  "What you get when you follow {the}", "Following {the} with the app", "{name} scores without looking for them",
];

export const hash = (text) => { let h = 2166136261; for (const c of text) h = Math.imul(h ^ c.charCodeAt(0), 16777619); h ^= h >>> 15; h = Math.imul(h, 2246822507); return (h ^ (h >>> 13)) >>> 0; };
export const pick = (list, seed) => list[hash(seed) % list.length];
const upper = (s) => s.charAt(0).toUpperCase() + s.slice(1);

// What a sport calls its matches and its moments.
export const TALK = {
  football: { game: "match", moment: "a goal", moments: "goals and full-time", word: "goal" },
  cricket: { game: "match", moment: "a wicket", moments: "wickets, hundreds and results", word: "wicket" },
  tennis: { game: "match", moment: "a set won", moments: "sets and results", word: "set", you: "your player" },
  basketball: { game: "game", moment: "a close finish", moments: "final scores", word: "quarter" },
  "american-football": { game: "game", moment: "a touchdown", moments: "touchdowns, field goals and final scores", word: "score" },
  racing: { game: "race", moment: "a new leader", moments: "results", word: "change at the front", you: "your series" },
  baseball: { game: "game", moment: "a home run", moments: "home runs, runs and final scores", word: "run" },
  hockey: { game: "game", moment: "a goal", moments: "goals and final scores", word: "goal" },
  "rugby-union": { game: "match", moment: "a try", moments: "tries and full-time", word: "try" },
  golf: { game: "tournament", moment: "a winner", moments: "winners", word: "round", you: "the tour" },
  mma: { game: "fight", moment: "a result", moments: "results", word: "round", you: "the UFC" },
  "rugby-league": { game: "match", moment: "a try", moments: "tries and full-time", word: "try" },
  "australian-football": { game: "match", moment: "a final score", moments: "final scores", word: "quarter" },
};

/** The two pictures' captions and `count` more features for one page. */
export function featuresFor(page, sport, who = {}, count = 6) {
  const talk = TALK[sport] || { game: "match", moment: "a big moment", moments: "the big moments", word: "moment", you: "your teams" };
  const words = {
    ...talk, games: talk.game === "match" ? "matches" : `${talk.game}s`,
    the: who.the || talk.you || "your team", name: who.name || "", sport: who.sport || "one sport",
  };
  words.Moment = upper(words.moment); words.Sport = upper(words.sport);
  const say = (key) => {
    const [title, text] = pick(FEATURES[key], `${page}:${key}`).map((t) => t.replace(/\{(\w+)\}/g, (_, k) => words[k]).replace(/ {2,}/g, " ").replace(/\ba (?=[AEIO]|(?:ice|NBA|NFL|NHL|MLB|MMA|NRL|RCB|Udinese|Uzbek|18))/g, "an ").replace(/^[a-z]/, upper));
    return { key, title, text };
  };
  const rest = Object.keys(FEATURES).filter((k) => k !== "mac" && k !== "phone");
  const order = rest.map((k) => [hash(`${page}/${k}`), k]).sort((a, b) => a[0] - b[0]).map((x) => x[1]);
  // The two that people ask about most are on every page.
  const must = ["pin", "levels"], more = order.filter((k) => !must.includes(k)).slice(0, count - 2);
  const list = order.filter((k) => must.includes(k) || more.includes(k));
  const heading = pick(who.the ? HEADINGS : HEADINGS.slice(0, 3), `${page}#`).replace(/\{(\w+)\}/g, (_, k) => words[k]);
  return { heading: upper(heading), mac: say("mac"), phone: say("phone"), list: list.map(say) };
}
