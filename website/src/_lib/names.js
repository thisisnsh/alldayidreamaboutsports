/** "the NBA", "the IPL", but "La Liga": leagues with an article of their own take no other. */
export const leagueName = (name) => (name === "Indian Premier League" ? "IPL" : name);
export const theLeague = (name) => (/^(La Liga|Serie A|Ligue 1|MLB)$/.test(name) ? name : `the ${leagueName(name)}`);
