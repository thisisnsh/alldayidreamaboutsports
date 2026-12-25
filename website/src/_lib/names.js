/** "the NBA", "the IPL", but "La Liga": leagues with an article of their own take no other. */
export const leagueName = (name) => (name === "Indian Premier League" ? "IPL" : name);
export const theLeague = (name) => (/^(La Liga|LaLiga 2|Serie [AB]|Ligue [12]|League One|MLB|Eliteserien|Allsvenskan|LigaPro|Liga F|Categoría Primera A|Première Ligue|NASCAR|IndyCar|LIV Golf|Formula 1|County Cricket|A Team Cricket|Under-19 Cricket|College Baseball|Major League Rugby|Women's College Basketball|(Women's )?International Football)$/.test(name) ? name : `the ${leagueName(name)}`);
/** What a page is called in search results: the longest that is shown in full. */
export const appTitle = (name) => ["Live Score App for Mac and iPhone", "Score App for Mac and iPhone", "Scores on Mac and iPhone"].map((x) => `${name} ${x}`).find((x) => x.length <= 60) || `${name} Scores`;
