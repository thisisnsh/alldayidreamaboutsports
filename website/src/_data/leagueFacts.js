// How each league works, in the four lines people look up.
const l = (since, season, format, won) => [["Since", since], ["Season", season], ["Format", format], ["How it's decided", won]];
export default {
  "premier-league": l("1992, on top of a league that began in 1888", "August to May", "20 clubs, 38 matches each", "Most points. The bottom three go down."),
  "la-liga": l("1929", "August to May", "20 clubs, 38 matches each", "Most points, then the results between the two clubs that are level."),
  "serie-a": l("1929, in its present form", "August to May", "20 clubs, 38 matches each", "Most points. A tie for the title goes to a play-off."),
  "bundesliga": l("1963", "August to May", "18 clubs, 34 matches each", "Most points. The bottom two go down, and the club above them plays for its place."),
  "ligue-1": l("1932", "August to May", "18 clubs, 34 matches each", "Most points. The bottom two go down, and the club above them plays for its place."),
  "world-cup": l("1930, in Uruguay", "Every four years. The next is in 2030", "48 nations, 104 matches", "Twelve groups of four, then knockouts to the final."),
  nba: l("1946", "October to June", "30 teams, 82 games each", "Playoffs, each round the best of seven games."),
  nfl: l("1920", "September to February", "32 teams, 17 games each", "One-game playoffs, ending in the Super Bowl."),
  mlb: l("1876, when the National League began", "Late March to early November", "30 teams, 162 games each", "Playoffs, ending in the World Series."),
  nhl: l("1917", "October to June", "32 teams, 84 games each", "Playoffs, each round the best of seven games, for the Stanley Cup."),
  ipl: l("2008", "March to May", "10 teams, 14 league matches each", "The top four play off for a final."),
  wnba: l("1997", "May to October", "15 teams, 44 games each", "Playoffs, ending in the WNBA Finals."),
  nrl: l("1998, on top of a league that began in 1908", "March to October", "17 clubs, 24 matches each", "Finals, ending in the Grand Final in Sydney."),
  afl: l("1897, as the Victorian Football League", "March to September", "18 clubs, 23 matches each", "Finals, ending in the Grand Final at the MCG."),
};
