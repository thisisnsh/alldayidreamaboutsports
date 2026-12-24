// Everything computed for a team page. What makes each page its own is the
// written record in teamExtras.json and the neighbours.
//
// Computed data runs once against a proxy, before the lists are real lists, so
// everything here has to survive missing values.
import teamExtras from "../_data/teamExtras.json" with { type: "json" };
import tints from "../_data/tints.json" with { type: "json" };
import look from "../_data/look.js";
import faq from "../_data/faq.js";
import { theLeague } from "../_lib/names.js";
import teamFacts from "../_data/teamFacts.js";
import { featuresFor } from "../_lib/features.js";
import { teamColors } from "../_lib/color.js";

const list = (v) => (Array.isArray(v) ? v : []);
const US = ["nba", "nfl", "mlb", "nhl"];
const team = (data) => data.team || {};
const cricketNation = (t) => t.sport === "cricket" && t.national;
/** "Los Angeles Lakers", "India cricket": unique across the whole site. */
const full = (t) => t.fullName || (cricketNation(t) ? `${t.displayName} cricket` : String(t.displayName));
/** "Lakers", "Arsenal". */
const short = (t) => t.shortName || String(t.displayName);
/** "the Lakers", "Arsenal". */
const the = (t) => (US.includes(t.leagueId) || /^(Super Kings|Knight Riders|Sunrisers|Royals|Titans|Sixers|Scorchers|Strikers)$/.test(short(t)) || t.slug === "west-indies-cricket" ? `the ${short(t)}` : short(t));

/** Leagues whose clubs play in Europe's cups. */
const EUROPE = ["England", "Spain", "Italy", "Germany", "France", "Austria", "Norway", "Sweden"];
const women = (t) => / Women$/.test(t.name);

const HEAR = {
  football: "Goals, cards, VAR calls and full-time",
  cricket: "Wickets, hundreds and results",
  basketball: "Tip-off, a close finish, overtime and the final score",
  "american-football": "Touchdowns, field goals and the final score",
  baseball: "Home runs, runs and the final score",
  hockey: "Goals, overtime and the final score",
};

export default {
  eleventyComputed: {
    extras: (data) => teamExtras[String(team(data).id)] || {},
    names: (data) => ({ full: full(team(data)), short: short(team(data)), the: the(team(data)) }),
    league: (data) => list(data.leagues).find((l) => l.id === team(data).leagueId),
    colors: (data) => teamColors(team(data), tints),
    facts: (data) => teamFacts[team(data).slug] || [],
    features: (data) => {
      const t = team(data), title = String(look[t.sport]?.title);
      return featuresFor(`/teams/${t.slug}/`, t.sport, { the: the(t), name: short(t), sport: title.startsWith("Am") ? title : title.toLowerCase() });
    },

    title: (data) => `${full(team(data))} Live Scores on Mac and iPhone`,
    pageName: (data) => `${full(team(data))} live scores`,
    description: (data) => {
      const t = team(data);
      const where = cricketNation(t) ? "Tests, ODIs and T20s" : t.national ? "qualifiers, friendlies and tournaments" : theLeague(t.leagueName);
      return `${full(t)} live scores and alerts for ${where}, on your Mac and iPhone. ${HEAR[t.sport]}. Free, with no account.`;
    },
    lead: (data) => {
      const t = team(data);
      const tail = t.national && t.sport === "football" ? "in qualifiers, friendlies and tournaments, " : cricketNation(t) ? "in Tests, one-dayers and T20s, " : "";
      return `${HEAR[t.sport]}${tail ? ` ${tail}` : ", "}on the screen you're already looking at.`;
    },
    about: (data) => {
      const t = team(data), nick = teamExtras[String(t.id)]?.nickname;
      return nick ? `${t.displayName}, ${nick}` : `About ${the(t)}`;
    },
    second: (data) => {
      const t = team(data), context = teamExtras[String(t.id)]?.leagueContext;
      if (t.sport !== "football") return "";
      return t.national
        ? t.leagueId !== "world-cup" ? `Follow ${t.displayName}${context ? `, ${context},` : ""} and you'll hear about their qualifiers, friendlies and tournaments, on the way to the next World Cup and long after it.`
        : `${t.displayName}${context ? `, ${context},` : ""} played at the 2026 World Cup. Follow them and you'll hear about their qualifiers, friendlies and continental tournaments too, not only the next World Cup.`
        : `${t.displayName}${context ? `, ${context},` : ""} play in ${theLeague(t.leagueName)}. Follow them and their cup and ${EUROPE.includes(t.country) ? "European" : "continental"} matches come along.`;
    },
    // Teams from the same place, in any sport.
    neighbours: (data) => {
      const t = team(data);
      return t.metro ? list(data.teams).filter((x) => x.metro === t.metro && x.slug !== t.slug) : [];
    },
    // The rest of the competition, starting after this team, so the links form
    // a chain instead of all pointing at the first few.
    siblings: (data) => {
      const t = team(data);
      const chosen = (teamExtras[String(t.id)]?.related || []).map((id) => list(data.teams).find((x) => x.id === id)).filter(Boolean);
      const same = list(data.teams).filter((x) => x.leagueName === t.leagueName);
      const at = same.findIndex((x) => x.slug === t.slug);
      const rest = same.slice(at + 1).concat(same.slice(0, Math.max(at, 0)));
      // A league with only a page or two borrows from the others in its sport.
      const every = list(data.teams), here = every.findIndex((x) => x.slug === t.slug);
      const others = rest.length >= 4 ? [] : every.slice(here + 1).concat(every.slice(0, Math.max(here, 0))).filter((x) => x.sport === t.sport && !!x.national === !!t.national);
      return [...new Set([...chosen, ...rest, ...others.filter((x) => women(x) === women(t)), ...others])].slice(0, 8);
    },
    more: (data) => {
      const t = team(data), count = list(data.teams).filter((x) => x.leagueName === t.leagueName).length;
      if (t.national) return t.sport === "cricket" ? "More cricket nations" : "More nations";
      return count > 4 ? `More from ${theLeague(t.leagueName)}` : t.sport === "football" ? "More clubs" : "More teams";
    },
    crumbs: (data) => {
      const t = team(data), s = look[t.sport] || {};
      return [
        { name: "Home", url: "/" },
        { name: s.title, url: `/sports/${s.slug}/` },
        ...(t.leagueSlug ? [{ name: t.leagueId === "ipl" ? "IPL" : t.leagueName, url: `/${t.leagueSlug}/` }] : []),
        { name: t.displayName, url: `/teams/${t.slug}/` },
      ];
    },
    faqItems: (data) => (look[team(data).sport] ? faq.forTeam(team(data), cricketNation(team(data)) ? full(team(data)) : short(team(data)), the(team(data)), teamFacts[team(data).slug]) : []),
  },
};
