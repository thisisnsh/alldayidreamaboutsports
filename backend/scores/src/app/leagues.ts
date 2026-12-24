import { IMAGES } from "../address.ts";

/** A group in the app's picker, and where its teams come from. */
export interface League {
  key: string;
  sport: string;
  /** Which team numbering it uses: see ids.ts. */
  feed: string;
  /** The source's league number, or a made-up one for groups the source does not have. */
  id: string;
  name: string;
  country: string | null;
  logo: string | null;
  from:
    | { kind: "teams"; paths: string[] }
    /** Entries under a standings tree, for a league whose team list includes lower divisions. */
    | { kind: "standings"; path: string }
    | { kind: "rankings"; path: string }
    | { kind: "fixed"; teams: Array<[id: string, name: string, code: string]>; logo?: (id: string) => string }
    /** Collected from the matches themselves, by the league's name. */
    | { kind: "seen"; pattern: RegExp }
    /** The league itself is what people follow. */
    | { kind: "self"; code: string }
    /** Tournaments seen lately, plus the ones always worth offering. */
    | { kind: "tournaments"; always: Array<[id: string, name: string]> };
}

const LEAGUE_LOGOS = `${IMAGES}/i/teamlogos/leagues/500`;
const SOCCER_LOGO = (n: number) => `${IMAGES}/i/leaguelogos/soccer/500/${n}.png`;

const football = (slug: string, id: string, name: string, country: string, logo: number | null = null): League =>
  ({ key: `football/${slug}`, sport: "football", feed: "football", id, name, country, logo: logo ? SOCCER_LOGO(logo) : null, from: { kind: "teams", paths: [`soccer/${slug}`] } });
const rugby = (path: string, id: string, name: string, country: string): League =>
  ({ key: `rugby/${path}`, sport: "rugby-union", feed: "rugby-union", id, name, country, logo: null, from: { kind: "teams", paths: [`rugby/${path}`] } });
const single = (sport: string, feed: string, path: string, id: string, name: string, country: string, logo: string | null): League =>
  ({ key: path, sport, feed, id, name, country, logo: logo ? `${LEAGUE_LOGOS}/${logo}.png` : null, from: { kind: "teams", paths: [path] } });
const self = (sport: string, feed: string, id: string, name: string, code: string, logo: string | null): League =>
  ({ key: `${sport}/${id}`, sport, feed, id, name, country: null, logo, from: { kind: "self", code } });
const seen = (id: string, name: string, country: string, pattern: RegExp): League =>
  ({ key: `cricket/${id}`, sport: "cricket", feed: "cricket", id, name, country, logo: `${IMAGES}/i/leaguelogos/cricket/500/${id}.png`, from: { kind: "seen", pattern } });

const cricketLogo = (id: string) => `${IMAGES}/i/teamlogos/cricket/500/${id}.png`;

export const LEAGUES: League[] = [
  football("eng.1", "700", "Premier League", "England", 23),
  football("esp.1", "740", "La Liga", "Spain", 15),
  football("ita.1", "730", "Serie A", "Italy", 12),
  football("ger.1", "720", "Bundesliga", "Germany", 10),
  football("fra.1", "710", "Ligue 1", "France", 9),
  { key: "football/nations", sport: "football", feed: "football", id: "606", name: "National teams", country: "World", logo: SOCCER_LOGO(4),
    from: { kind: "teams", paths: ["soccer/fifa.world", "soccer/uefa.nations", "soccer/conmebol.america", "soccer/caf.nations", "soccer/afc.asian.cup", "soccer/concacaf.nations.league"] } },
  football("eng.2", "3914", "Championship", "England", 24),
  football("por.1", "715", "Primeira Liga", "Portugal", 14),
  football("ned.1", "725", "Eredivisie", "Netherlands", 11),
  football("bel.1", "3901", "Belgian Pro League", "Belgium"),
  football("tur.1", "3946", "Süper Lig", "Türkiye", 18),
  football("sco.1", "735", "Scottish Premiership", "Scotland", 45),
  football("usa.1", "770", "MLS", "United States", 19),
  football("mex.1", "760", "Liga MX", "Mexico", 22),
  football("bra.1", "630", "Brasileirão", "Brazil", 85),
  football("arg.1", "745", "Liga Profesional", "Argentina", 1),
  football("ksa.1", "21231", "Saudi Pro League", "Saudi Arabia"),
  football("ind.1", "8316", "Indian Super League", "India"),
  football("jpn.1", "750", "J1 League", "Japan"),
  football("aus.1", "3906", "A-League Men", "Australia"),
  football("gre.1", "3955", "Super League Greece", "Greece"),
  football("den.1", "3913", "Danish Superliga", "Denmark"),
  football("eng.w.1", "8097", "Women's Super League", "England"),
  football("usa.nwsl", "8301", "NWSL", "United States"),

  { key: "cricket/men", sport: "cricket", feed: "cricket", id: "1", name: "International", country: "World", logo: null, from: { kind: "fixed", logo: cricketLogo, teams: [
    ["6", "India", "IND"], ["2", "Australia", "AUS"], ["1", "England", "ENG"], ["7", "Pakistan", "PAK"], ["3", "South Africa", "SA"], ["5", "New Zealand", "NZ"],
    ["8", "Sri Lanka", "SL"], ["4", "West Indies", "WI"], ["25", "Bangladesh", "BAN"], ["40", "Afghanistan", "AFG"], ["29", "Ireland", "IRE"], ["9", "Zimbabwe", "ZIM"],
    ["30", "Scotland", "SCO"], ["15", "Netherlands", "NED"], ["11", "United States", "USA"], ["33", "Nepal", "NEP"], ["28", "Namibia", "NAM"],
    ["27", "United Arab Emirates", "UAE"], ["37", "Oman", "OMA"], ["17", "Canada", "CAN"], ["31", "Italy", "ITA"],
  ] } },
  { key: "cricket/women", sport: "cricket", feed: "cricket", id: "2", name: "Women's international", country: "World", logo: null, from: { kind: "fixed", logo: cricketLogo, teams: [
    ["1812", "India Women", "IND-W"], ["238", "Australia Women", "AUS-W"], ["975", "England Women", "ENG-W"], ["3328", "South Africa Women", "SA-W"],
    ["2563", "New Zealand Women", "NZ-W"], ["3816", "West Indies Women", "WI-W"], ["2971", "Pakistan Women", "PAK-W"], ["3621", "Sri Lanka Women", "SL-W"],
    ["299037", "Bangladesh Women", "BAN-W"],
  ] } },
  { key: "cricket/8048", sport: "cricket", feed: "cricket", id: "8048", name: "Indian Premier League", country: "India", logo: `${IMAGES}/i/leaguelogos/cricket/500/8048.png`,
    from: { kind: "fixed", logo: cricketLogo, teams: [
      ["335974", "Chennai Super Kings", "CSK"], ["335978", "Mumbai Indians", "MI"], ["335970", "Royal Challengers Bengaluru", "RCB"], ["335971", "Kolkata Knight Riders", "KKR"],
      ["628333", "Sunrisers Hyderabad", "SRH"], ["335975", "Delhi Capitals", "DC"], ["335977", "Rajasthan Royals", "RR"], ["335973", "Punjab Kings", "PBKS"],
      ["1298769", "Gujarat Titans", "GT"], ["1298768", "Lucknow Super Giants", "LSG"],
    ] } },
  seen("8044", "Big Bash League", "Australia", /^Big Bash League/i),
  seen("20921", "International League T20", "United Arab Emirates", /^International League T20/i),
  seen("8679", "Pakistan Super League", "Pakistan", /^Pakistan Super League/i),
  seen("3", "SA20", "South Africa", /^SA20/i),
  seen("4", "Women's Premier League", "India", /^Women's Premier League/i),
  seen("5", "Caribbean Premier League", "West Indies", /^Caribbean Premier League/i),
  seen("21266", "Major League Cricket", "United States", /^Major League Cricket/i),
  seen("19601", "The Hundred", "England", /^The Hundred/i),
  seen("6", "Bangladesh Premier League", "Bangladesh", /^Bangladesh Premier League/i),
  seen("19943", "Lanka Premier League", "Sri Lanka", /^Lanka Premier League/i),

  { key: "tennis/tournaments", sport: "tennis", feed: "tennis", id: "1", name: "Tournaments", country: null, logo: null,
    from: { kind: "tournaments", always: [["154", "Australian Open"], ["172", "Roland Garros"], ["188", "Wimbledon"], ["189", "US Open"]] } },
  { key: "tennis/atp", sport: "tennis", feed: "tennis", id: "851", name: "Men's top 150", country: null, logo: null, from: { kind: "rankings", path: "tennis/atp" } },
  { key: "tennis/wta", sport: "tennis", feed: "tennis", id: "900", name: "Women's top 150", country: null, logo: null, from: { kind: "rankings", path: "tennis/wta" } },

  single("basketball", "basketball-nba", "basketball/nba", "46", "NBA", "United States", "nba"),
  single("basketball", "basketball-wnba", "basketball/wnba", "59", "WNBA", "United States", "wnba"),
  single("basketball", "basketball-fiba", "basketball/fiba", "53", "National teams", "World", null),
  single("basketball", "basketball-ncaam", "basketball/mens-college-basketball", "41", "College (men)", "United States", null),

  single("american-football", "american-football-nfl", "football/nfl", "28", "NFL", "United States", "nfl"),
  { key: "football/college-football", sport: "american-football", feed: "american-football-ncaa", id: "23", name: "College football", country: "United States", logo: null,
    from: { kind: "standings", path: "football/college-football/standings?group=80" } },
  single("baseball", "baseball-mlb", "baseball/mlb", "10", "MLB", "United States", "mlb"),
  single("hockey", "hockey-nhl", "hockey/nhl", "90", "NHL", "North America", "nhl"),

  { key: "rugby/nations", sport: "rugby-union", feed: "rugby-union", id: "8337", name: "National teams", country: "World", logo: null,
    from: { kind: "teams", paths: ["rugby/164205", "rugby/180659", "rugby/244293"] } },
  rugby("267979", "8007", "Premiership", "England"),
  rugby("270559", "8330", "Top 14", "France"),
  rugby("270557", "8331", "United Rugby Championship", "Europe and South Africa"),
  rugby("242041", "8326", "Super Rugby Pacific", "Australia and New Zealand"),
  single("rugby-league", "rugby-league-nrl", "rugby-league/3", "8370", "NRL", "Australia", null),
  single("australian-football", "australian-football-afl", "australian-football/afl", "35", "AFL", "Australia", null),

  self("racing", "racing-f1", "2030", "Formula 1", "F1", `${LEAGUE_LOGOS}/f1.png`),
  self("mma", "mma", "3321", "UFC", "UFC", `${LEAGUE_LOGOS}/ufc.png`),
  self("mma", "mma", "3359", "PFL", "PFL", null),
  self("golf", "golf-pga", "1106", "PGA Tour", "PGA", `${LEAGUE_LOGOS}/pgatour.png`),
  self("golf", "golf-dpworld", "7002", "DP World Tour", "DPWT", null),
];
