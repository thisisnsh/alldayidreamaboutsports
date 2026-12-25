// Site-wide constants: anything that appears in more than one template.
export default {
  name: "All Day I Dream About Sports",
  shortName: "Sports Alerts",
  url: "https://alldayidreamaboutsports.com",
  email: "hello@thisisnsh.com",
  repoUrl: "https://github.com/thisisnsh/alldayidreamaboutsports",
  issuesUrl: "https://github.com/thisisnsh/alldayidreamaboutsports/issues",
  downloadUrl: "https://apps.apple.com/app/all-day-i-dream-about-sports/id6818873010",
  requires: "macOS 14 or later, iOS 17 or later, iPadOS 17 or later",
  free: "Free for Mac and iPhone. No account.",
  year: 2026,
  // Made by scripts/build-share.mjs. Raise the number when the picture changes.
  shareImage: "/assets/og-image.jpg?v=3",

  // Links in the footer, by slug.
  footerTeams: [
    "arsenal", "liverpool", "barcelona", "real-madrid", "los-angeles-lakers", "golden-state-warriors",
    "kansas-city-chiefs", "dallas-cowboys", "new-york-yankees", "toronto-maple-leafs", "india-cricket", "mumbai-indians",
  ],
  // The start of the list on the home page: every league, one or two each.
  homeTeams: [
    "arsenal", "los-angeles-lakers", "india-cricket", "dallas-cowboys", "real-madrid", "new-york-yankees", "toronto-maple-leafs", "chennai-super-kings",
    "bayern-munchen", "boston-celtics", "australia-cricket", "kansas-city-chiefs", "paris-saint-germain", "chicago-cubs", "brazil", "vegas-golden-knights",
    "inter", "golden-state-warriors", "liverpool", "england",
  ],
  // Football has too many teams for its sport page, so it shows these.
  footballTeams: [
    "arsenal", "liverpool", "manchester-city", "manchester-united", "chelsea", "tottenham",
    "real-madrid", "barcelona", "atletico-madrid", "bayern-munchen", "borussia-dortmund", "inter",
    "ac-milan", "juventus", "napoli", "paris-saint-germain", "brazil", "argentina", "france", "england", "germany", "usa",
  ],
};
