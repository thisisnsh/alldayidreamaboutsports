import look from "../_data/look.js";
import pages from "../_data/sportPages.js";
import sportAbout from "../_data/sportAbout.json" with { type: "json" };
import { appTitle } from "../_lib/names.js";
import { featuresFor } from "../_lib/features.js";

const SHORT = {
  football: "goals, cards, VAR calls and results from 43 leagues and 215 countries, women's teams included",
  cricket: "wickets, hundreds and results from international cricket, the IPL, the Ranji Trophy and county cricket",
  tennis: "sets, tiebreaks and results for 300 players and all four Grand Slams",
  basketball: "close finishes, overtime and final scores from the NBA, WNBA, NBL and college",
  "american-football": "touchdowns, field goals and final scores from the NFL, college football and the UFL",
  racing: "race starts, new leaders and results from Formula 1, NASCAR and IndyCar",
  baseball: "home runs, runs and final scores from all 30 MLB teams and college baseball",
  hockey: "goals, overtime and final scores from all 32 NHL teams and the PWHL",
  "rugby-union": "tries, cards and full-time from Test rugby, the Premiership, Top 14 and URC",
  golf: "leaders, rounds and winners from the PGA Tour, DP World Tour, LPGA and LIV Golf",
  mma: "fight starts and results from every UFC and PFL card",
  "rugby-league": "tries, cards and full-time from the NRL and State of Origin",
  "australian-football": "quarters, close matches and final scores from every AFL club",
};
const of = (data) => ({ s: look[data.sport?.id] || {}, p: pages[data.sport?.id] || {} });

export default {
  eleventyComputed: {
    s: (data) => of(data).s,
    p: (data) => of(data).p,
    story: (data) => sportAbout[data.sport?.id] || {},
    plain: (data) => { const t = String(of(data).s.title); return /^(MMA|American|Aussie)/.test(t) ? t : t.toLowerCase(); },
    title: (data) => appTitle(String(of(data).s.title)),
    pageName: (data) => `${of(data).s.title} live scores`,
    description: (data) => `${of(data).s.title} live scores and alerts on your Mac and iPhone: ${SHORT[data.sport?.id]}. Free.`,
    features: (data) => {
      const { s } = of(data), name = /^(MMA|American|Aussie)/.test(s.title) ? s.title : String(s.title).toLowerCase();
      return featuresFor(`/sports/${s.slug}/`, data.sport?.id, { name, sport: name });
    },
    crumbs: (data) => [
      { name: "Home", url: "/" },
      { name: "Sports", url: "/sports/" },
      { name: of(data).s.title, url: `/sports/${of(data).s.slug}/` },
    ],
    faqItems: (data) => [...(sportAbout[data.sport?.id]?.faq || []), ...(of(data).p.faq || [])].map(([q, a]) => ({ q, a })),
  },
};
