// The other apps, as their own pages described them on 24 December 2026. Each
// has a post in src/blog/ that shows these rows next to ours. When a page is
// silent about a row, leave the row out: it prints "Not stated". Check the page
// again before changing a line, and move the date in layouts/post.njk with it.
const rows = ["Price", "Ads", "Sports", "Live score on the Lock Screen", "On a Mac", "Account", "Needs"];

const app = (name, url, price, ads, sports, lock, mac, account, needs) => ({
  name, url, Price: price, Ads: ads, Sports: sports, "Live score on the Lock Screen": lock, "On a Mac": mac, Account: account, Needs: needs,
});
const store = (path) => `https://apps.apple.com/us/app/${path}`;

export default {
  rows,
  ours: app("All Day I Dream About Sports", "", "Free, open source", "None", "Football, cricket, tennis, both rugbys and more", "Yes, and in the Dynamic Island", "Its own app: alerts from the notch, scores pinned in a corner", "None", "iOS 17 or macOS 14"),
  "apple-sports": app("Apple Sports", store("apple-sports/id6446788829"), "Free", "", "US leagues, football, tennis, golf, F1, NASCAR and UFC", "Yes", "No app. Its iPhone widgets can be shown on a Mac", "", "iOS 18"),
  fotmob: app("FotMob", store("fotmob-soccer-live-scores/id488575683"), "Free, or $15.99 a year", "Yes. $2.99 removes them", "Football, more than 400 competitions", "Yes", "The iPad app, on Apple silicon", "", "iOS 17.6"),
  sofascore: app("Sofascore", store("sofascore-live-sports-scores/id1176147574"), "Free, or from $6 a month", "Yes. You can pay to remove them", "More than 25", "Yes, and in the Dynamic Island", "", "", "iOS 18"),
  flashscore: app("Flashscore", store("flashscore-live-scores-news/id766443283"), "Free", "Yes. $29.99 a year without banners", "More than 30, in 6,000 competitions", "", "The iPad app, on Apple silicon", "", "iOS 18"),
  thescore: app("theScore", store("thescore-sports-news-scores/id285692706"), "Free", "Yes", "US leagues, Premier League, tennis, MMA and F1", "For some leagues", "", "", "iOS 17"),
  espn: app("ESPN", store("espn-live-sports-scores/id317469184"), "Free. Streaming costs extra", "Yes", "US leagues, football and more", "For football and some US leagues", "", "", "iOS 18"),
  cricbuzz: app("Cricbuzz", store("cricbuzz-live-cricket-scores/id360466413"), "Free, or a subscription", "Yes", "Cricket", "", "The iPad app, on Apple silicon", "", "iOS 17"),
  "365scores": app("365Scores", store("365scores-live-sports-scores/id571801488"), "Free, or from $2.99", "Yes", "9, in more than 2,000 competitions", "Yes", "The iPad app, on Apple silicon", "", "iOS 16.4"),
  scoresmac: app("ScoresMac", "https://scoresmac.com/", "Free. The notch is in Pro, $9.99 once", "None", "21, with cricket, UFC and motorsport", "", "Its own menu bar app", "None", "macOS 13"),
  menuscores: app("MenuScores", "https://github.com/daniyalmaster693/MenuScores", "Free, open source", "", "13, in more than 60 leagues. Cricket is planned", "", "Its own menu bar app, with the notch", "", "macOS 13"),
};
