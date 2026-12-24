// The written part of each sport's page. What the app covers and which alerts a
// sport has come from sports.json; everything here is for people to read.
export default {
  football: {
    lead: "Goals, cards, VAR calls and results from 23 leagues and 156 national teams. Most of the world calls it football. If you call it soccer, this is the page you want.",
    heading: "Ninety minutes, and most of it isn't goals",
    body: [
      "A match has two or three goals in it on average. The rest is waiting, and you can do that at your desk. The app tells you when one goes in, and it tells you again if VAR takes it away.",
      "Clubs are followed everywhere they play. If you follow Arsenal, you get their league matches, cup ties and European nights without adding anything.",
    ],
    faq: [
      ["Does it cover the Champions League?", "Yes, through the clubs. Follow a club and its European and cup matches come with it."],
      ["Will I hear about goals that are ruled out?", "Yes. A disallowed goal gets its own alert, and the score goes back to what it was."],
      ["Can I get goals only?", "Yes. Choose Big moments, then switch off anything else you don't want."],
    ],
    posts: ["match-clock-explained", "sports-scores-on-mac", "score-on-iphone-lock-screen"],
  },
  cricket: {
    lead: "Wickets, hundreds and results from 21 men's and 9 women's national sides, the IPL and ten more leagues. You hear about the wicket without sitting through the overs around it.",
    heading: "A Test lasts five days. Your working week does too.",
    body: [
      "A Test match can run to 450 overs, with perhaps thirty wickets in them. The app tells you about the wickets, the hundreds and the end of each innings, and leaves the rest alone.",
      "When play stops for the day, the score says Stumps and stays where it is until morning. In the short formats the overs sit next to the score, so you can tell a quick 184/6 from a slow one.",
    ],
    faq: [
      ["Is there ball-by-ball commentary?", "No. You get wickets, fifties, hundreds, the end of each innings and the result. For every delivery you'll want a full scorecard app next to it."],
      ["Can I follow the IPL and my country?", "Yes. Follow as many teams as you like, in cricket and in the other twelve sports, and they all show up in one list."],
      ["What happens when it rains?", "Delays have their own alert, and so does the restart of a match that was put off."],
    ],
    posts: ["follow-a-test-match-at-work", "match-clock-explained", "score-on-iphone-lock-screen"],
  },
  tennis: {
    lead: "Follow any of the top 150 men and top 150 women, or a whole Grand Slam. You'll hear when they walk on, when they win a set and how it ended.",
    heading: "Nobody knows when a tennis match will start",
    body: [
      "Fourth match on Court 7 could mean two in the afternoon or eight at night. It depends on three other matches finishing first. You could keep checking, or you could be told when your player's match begins.",
      "After that it's one alert for each set and one for the result. A tiebreak gets one as well, since that is usually when it's worth looking up.",
    ],
    faq: [
      ["Can I follow one player?", "Yes. Search for the name and follow them, and you'll get their matches at every tournament the app covers."],
      ["Can I follow Wimbledon instead?", "Yes. The Australian Open, Roland Garros, Wimbledon and the US Open can each be followed as a whole."],
      ["Do I get an alert for every game or point?", "No. Sets, tiebreaks and the result. A pinned score shows you the games in between."],
    ],
    posts: ["score-on-iphone-lock-screen", "match-clock-explained", "sports-scores-on-iphone"],
  },
  basketball: {
    lead: "The NBA, the WNBA, 365 men's college teams and 16 national sides. Tip-off, a close finish, overtime and the final score.",
    heading: "The last two minutes are the ones you want",
    body: [
      "A basketball game has around a hundred scoring plays, so the app doesn't send you one for each. It waits. If the game is close near the end, it tells you while there's still time to turn it on.",
      "If it goes to overtime you'll hear that too, and then the final score.",
    ],
    faq: [
      ["What counts as a close finish?", "A game that is still within reach in the last minutes. A twenty-point lead won't set it off."],
      ["Is college basketball in the app?", "Yes, 365 men's teams. Search for the school and follow it."],
      ["Does it show player stats?", "No. It's about the score and the clock."],
    ],
    posts: ["match-clock-explained", "sports-scores-on-iphone", "sports-scores-on-mac"],
  },
  "american-football": {
    lead: "Touchdowns, field goals and final scores from all 32 NFL teams and 138 college teams.",
    heading: "Three hours of football, eleven minutes of play",
    body: [
      "The ball is only in motion for a small part of an NFL broadcast. The app gives you the part that changes the score: touchdowns, field goals, safeties, and any score the officials take back.",
      "On a Sunday with seven games at once, pin the ones that matter to you. They stack in a corner of your screen without covering each other.",
    ],
    faq: [
      ["Is college football in the app?", "Yes, 138 teams, next to all 32 in the NFL."],
      ["Do I hear about the extra point?", "No. You hear about the touchdown, and the score you see next includes whatever came after it."],
      ["Does it cover the playoffs and the Super Bowl?", "Yes. Follow a team or the whole NFL and the postseason comes with it."],
    ],
    posts: ["match-clock-explained", "sports-scores-on-mac", "sports-scores-on-iphone"],
  },
  racing: {
    lead: "The start, a new leader and the result of every Grand Prix weekend. Qualifying is included, and practice if you want it.",
    heading: "Two hours on Sunday, and it matters who's in front",
    body: [
      "You follow the race weekend as a whole. The app tells you when qualifying and the race start, when somebody new takes the lead, and who won.",
      "Pin the race and click it to see the order. The lap count sits next to it, so you know whether there's time to find a television.",
    ],
    faq: [
      ["Can I follow one driver?", "No. You follow Formula 1, and the full order is one click away from a pinned race."],
      ["Does it include sprint weekends?", "Yes. They show up as part of the race weekend."],
      ["Can I avoid spoilers?", "Yes. If you're going to watch the race later, unfollow Formula 1 until you have. Following it again takes a second."],
    ],
    posts: ["match-clock-explained", "score-on-iphone-lock-screen", "sports-scores-on-mac"],
  },
  baseball: {
    lead: "Home runs, runs and final scores from all 30 Major League teams, from the first pitch to extra innings.",
    heading: "A sport made for keeping half an eye on",
    body: [
      "Baseball was background company long before there were phones. A pinned score does the job the kitchen radio used to do: it's there when you look, and quiet when you don't.",
      "Home runs and runs are Big moments. Extra innings get an alert as well, because that's often when people come back to a game they gave up on.",
    ],
    faq: [
      ["Will I get an alert for every run?", "Yes, if you leave Runs scored on. Switch it off and you'll still get home runs and the final score."],
      ["Does it cover the postseason?", "Yes. Follow a team or the whole league and the World Series comes with it."],
      ["Are other leagues included?", "Not yet. Baseball in the app is Major League Baseball."],
    ],
    posts: ["sports-scores-on-mac", "match-clock-explained", "score-on-iphone-lock-screen"],
  },
  hockey: {
    lead: "Goals, overtime, shootouts and final scores from all 32 NHL teams.",
    heading: "Fast enough that checking doesn't work",
    body: [
      "Look at a hockey score at the wrong moment and you can miss two goals before you look again. So the app does the looking. Each goal drops in as it happens, with the score and the time.",
      "If a goal is reviewed and taken off the board, you'll hear that too, and the score goes back.",
    ],
    faq: [
      ["Do I hear about the shootout?", "Yes. Overtime and shootouts have their own alert, then you get the final score."],
      ["Can I follow the whole NHL?", "Yes, or just your team. With the whole league on you may prefer final scores only."],
      ["Are other leagues included?", "Not yet. Ice hockey in the app is the NHL."],
    ],
    posts: ["match-clock-explained", "sports-scores-on-iphone", "score-on-iphone-lock-screen"],
  },
  "rugby-union": {
    lead: "Tries, red cards and full-time from 20 national teams, the Premiership, the Top 14, the URC and Super Rugby Pacific.",
    heading: "Five points now, and maybe two more in a minute",
    body: [
      "A try is a Big moment. The conversion that follows is there if you want it, along with penalties, drop goals and cards. Most people start with tries and full-time and add from there.",
      "Test rugby moves around the world. A match in Auckland is breakfast time in Europe, so an alert is often better than an alarm clock.",
    ],
    faq: [
      ["Does it cover the Six Nations?", "Yes, through the teams. Follow Ireland, France or any of the others and you get all their matches."],
      ["What about the Rugby World Cup?", "National teams are in the app, so their World Cup matches are too. The next one is in Australia in October 2027."],
      ["Is rugby league the same thing here?", "No. League has its own page and its own alerts."],
    ],
    posts: ["match-clock-explained", "score-on-iphone-lock-screen", "sports-scores-on-iphone"],
  },
  golf: {
    lead: "The PGA Tour and the DP World Tour. You'll hear when a tournament starts, how each round ended and who won.",
    heading: "Four days, and one afternoon that decides it",
    body: [
      "Golf is on for about forty hours a week and most of it happens while you're at work. The app gives you the end of each round and the winner. A change of leader is there too, if you want to feel the last nine holes.",
      "Pin the tournament and click it for the leaderboard.",
    ],
    faq: [
      ["Can I follow one golfer?", "No. You follow the tour, and the leaderboard is one click away."],
      ["Are the majors included?", "The majors that count for the PGA Tour or the DP World Tour come with the tour."],
      ["Will it send me every change at the top?", "Only if you choose Everything. Otherwise you get the rounds and the winner."],
    ],
    posts: ["score-on-iphone-lock-screen", "sports-scores-on-iphone", "match-clock-explained"],
  },
  mma: {
    lead: "UFC and PFL cards, fight by fight. You'll hear when a fight starts and how it ended.",
    heading: "The main event starts when it starts",
    body: [
      "A fight card can run for six hours, and the fight you care about begins whenever the ones before it are over. Nobody can tell you the time in advance. The app tells you when it begins.",
      "You follow the whole card. The end of each round is there if you want it, and the result always is.",
    ],
    faq: [
      ["Can I follow one fighter?", "No. You follow the UFC or the PFL, and each fight on the card gets its own alert."],
      ["Does it say how a fight was won?", "You get the winner and the round, with the method when it's known."],
      ["Is boxing included?", "Not yet."],
    ],
    posts: ["match-clock-explained", "sports-scores-on-mac", "score-on-iphone-lock-screen"],
  },
  "rugby-league": {
    lead: "Tries, red cards and full-time from the 17 NRL clubs, plus New South Wales and Queensland for State of Origin.",
    heading: "Eighty minutes and hardly a pause",
    body: [
      "League moves quickly and scores often, so tries are the alert to start with. Conversions, penalties and drop goals are there when you want every point.",
      "Most NRL matches are played in the Australian evening. If you live anywhere else, that's breakfast, or bedtime, or the middle of a meeting.",
    ],
    faq: [
      ["Is State of Origin in the app?", "Yes. Follow New South Wales or Queensland."],
      ["Is the Super League included?", "Not yet. Rugby league in the app is the NRL and State of Origin."],
      ["Does golden point have an alert?", "Yes. Extra time is one of the Key moments."],
    ],
    posts: ["match-clock-explained", "sports-scores-on-mac", "score-on-iphone-lock-screen"],
  },
  "australian-football": {
    lead: "Every AFL match from the first bounce, with half-time, extra time and the final score.",
    heading: "Fifty scoring shots, and you don't need them all",
    body: [
      "Goals and behinds come so often that an alert for each would never stop. You get the start, half-time and the result, with the end of every quarter if you choose Everything.",
      "To follow a tight one, pin it. The score moves by itself in a corner of your screen or on your Lock Screen.",
    ],
    faq: [
      ["Do I get an alert for every goal?", "No. There are too many for that to be useful. Pin the match to watch the score move."],
      ["Does it cover finals and the Grand Final?", "Yes. Follow your club or the whole AFL."],
      ["Is the AFLW included?", "Not yet."],
    ],
    posts: ["match-clock-explained", "score-on-iphone-lock-screen", "sports-scores-on-iphone"],
  },
};
