// The FAQ bank, plus the builders that assemble a scoped set for a league or
// a team page. There is no /faq/ page - the home page carries the full bank
// and every other page carries the questions that fit it, so each one earns
// its own FAQPage block instead of pointing at a shared one.
import site from "./site.js";

/** The full bank, in the order the home page renders it. */
const home = [
  {
    q: "How do I get match alerts on my Mac?",
    a: "Download All Day I Dream About Sports from the Mac App Store and pick what you follow. The free macOS app drops alerts right below your MacBook notch - goals, wickets, touchdowns, sets, results - and pins a score capsule to any corner of your screen.",
  },
  {
    q: "Is All Day I Dream About Sports free?",
    a: "Yes - the app is free on the Mac App Store for macOS 14 and later, with no subscription, trial or paid tier. A Windows version is also planned.",
  },
  {
    q: "Is the app available on iPhone and iPad?",
    a: "iPhone and iPad support is coming soon. The app is currently available for Mac on the Mac App Store.",
  },
  {
    q: "Which sports, leagues and teams can I follow?",
    a: "Thirteen sports: football, cricket, tennis, basketball, American football, baseball, ice hockey, rugby union, rugby league, Australian football, Formula 1, MMA and golf. In football that is more than twenty leagues plus national teams, and a club's cup and European matches are included. The sports page lists every competition.",
  },
  {
    q: "What kinds of notifications does it show?",
    a: "Each sport has its own: goals, cards and VAR decisions in football, wickets and hundreds in cricket, touchdowns in the NFL, sets and tiebreaks in tennis, a new leader in Formula 1. Choose big moments, key moments or everything, then switch any single one on or off.",
  },
  {
    q: "Will match notifications interrupt my work?",
    a: "No. Alerts slide in below the notch and get out of the way - pick a short, medium or long alert time - and the floating score capsule sits in whichever corner you drag it to. It is built to keep you in flow while you follow the match.",
  },
  {
    q: "Can I pin more than one match to my screen?",
    a: "Yes. Pin several capsules at once, drag each to any corner and they snap into place without overlapping. Click a capsule for what has happened so far, and set them to small, medium or large.",
  },
  {
    q: "What happens when my team scores?",
    a: "The alert drops down, and your team's crest and confetti burst from the bottom corners of the screen, gone within seconds. It happens for wins too. Confetti has its own switch - flipping it on plays a sample burst - and a short, medium or long confetti time.",
  },
  {
    q: "Does it work across multiple monitors?",
    a: "Yes - choose which screen the alerts and capsules appear on. The app also follows your system, light or dark theme instantly, opens at login, and never appears in the Dock.",
  },
  {
    q: "How quickly do scores and alerts arrive?",
    a: "Usually within a minute or so of the moment itself, depending on the sport and the competition. If updates stop, the app says they are delayed instead of showing an old score as current.",
  },
  {
    q: "Does it track me or need an account?",
    a: "No account and no sign-in. The teams you follow and your app settings stay on your Mac and are never stored on our side. We do count anonymous usage - screens opened, buttons used, settings toggled - plus crash reports, tied only to a random app-instance id, never to you. See the privacy policy for the full details.",
  },
  {
    q: "How do I keep the app up to date?",
    a: "The Mac App Store installs updates automatically. Direct downloads and the old Sparkle update feed have been retired.",
  },
  {
    q: "Is it affiliated with FIFA?",
    a: "No. It is not affiliated with FIFA or any league, club or brand. Team and player names, crests and logos are used only to identify the matches you choose to follow.",
  },
];

/**
 * League page FAQ - seven questions, every one naming the league, so no two
 * league pages carry the same FAQPage block.
 */
function forLeague(league) {
  const L = league.name;
  const isCup = league.type === "Cup";
  const covers = isCup
    ? `Yes - every match, extra time and penalty shootouts included. Between tournaments the same national teams are covered in their qualifiers, friendlies and continental cups.`
    : `Yes - every ${L} fixture in the season. Follow the clubs you care about and the menu shows their ${L} matches.`;

  return [
    {
      q: `How do I follow the ${L} for free on my Mac?`,
      a: `Download All Day I Dream About Sports from the Mac App Store, free on ${site.requires}, then follow a ${L} team or the whole competition.`,
    },
    {
      q: `Can I get ${L} goal alerts without keeping a browser tab open?`,
      a: `Yes - that is the point of it. ${L} alerts drop below your MacBook notch and slide away again, and a floating capsule keeps the running score in a corner. No tab, no phone, no refreshing.`,
    },
    {
      q: `Does it cover every ${L} match?`,
      a: covers,
    },
    {
      q: `How fast are the ${L} match alerts?`,
      a: `Usually within a minute or so of the moment itself, so a short delay is normal. If updates stop, the app says they are delayed instead of showing an old score as current.`,
    },
    {
      q: `Which ${L} ${isCup ? "nations" : "clubs"} can I follow?`,
      a: `Every team covered by the app has its own page on this site. Choose the teams you care about or follow the whole ${L}.`,
    },
    {
      q: `Do I need an account to follow the ${L}?`,
      a: `No. There is no account or sign-in - just open the app and pick your ${L} teams. Your picks and settings stay on your Mac.`,
    },
    {
      q: `Is this app affiliated with the ${L}?`,
      a: `No. It is not affiliated with the ${L}, FIFA, or any club or brand. ${L} club names and crests are used only to identify the matches you choose to follow.`,
    },
  ];
}

/**
 * Team page FAQ - five questions, all naming the club, so 144 pages do not
 * share a single FAQ block between them.
 */
function forTeam(team, league) {
  const T = team.displayName;
  const L = league.name;
  const national = team.national;

  return [
    {
      q: `How do I follow ${T} on my Mac?`,
      a: national
        ? `Download All Day I Dream About Sports from the Mac App Store. Then follow ${T} under Football, National teams, for goal, card and result alerts below your MacBook notch.`
        : `Download All Day I Dream About Sports from the Mac App Store, then follow ${T} in the team picker for goal, card and VAR alerts below your MacBook notch, plus a pinned score capsule.`,
    },
    {
      q: `Can I follow ${T} for free?`,
      a: `Yes - the app is free on ${site.requires}. No account, no ${T} subscription and no paid tier.`,
    },
    {
      q: `Will I get an alert when ${T} score?`,
      a: `Yes. A short delay is normal. The goal alert drops under the notch, the capsule score updates, and if you want it, confetti with your team's crest bursts from the screen corners.`,
    },
    {
      q: `Can I follow ${T} and other teams at the same time?`,
      a: `Yes. Follow ${T} alongside teams from any of the other competitions in the app, and pin several matches at the same time.`,
    },
    {
      q: national
        ? `Does it cover ${T} between tournaments?`
        : `Does it cover every ${T} match in the ${L}?`,
      a: national
        ? `Yes. Qualifiers, friendlies and continental tournaments are covered as well as the World Cup, so following ${T} is worth it all year round.`
        : `Yes - every ${T} fixture in the ${L} season, plus their cup and European matches, with a timeline of goals, cards and substitutions on each one.`,
    },
  ];
}

export default { home, forLeague, forTeam };
