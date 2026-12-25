// Computed data runs once against a proxy, before the lists are real lists, so
// everything here has to survive missing values.
import leagueExtras from "../_data/leagueExtras.json" with { type: "json" };
import leagueAbout from "../_data/leagueAbout.json" with { type: "json" };
import look from "../_data/look.js";
import faq from "../_data/faq.js";
import { leagueName, theLeague, appTitle } from "../_lib/names.js";
import { featuresFor, TALK } from "../_lib/features.js";

const plain = (title = "") => title.replace(/^[A-Z](?=[a-z])/, (c) => (/^(American|Aussie)/.test(title) ? c : c.toLowerCase()));
const name = (l) => (l.id === "ipl" ? "IPL" : l.name);

export default {
  eleventyComputed: {
    extras: (data) => leagueExtras[String(data.league?.id)] || {},
    story: (data) => leagueAbout[String(data.league?.id)] || {},
    short: (data) => name(data.league || {}),
    talk: (data) => TALK[data.league?.sport] || {},
    features: (data) => {
      const l = data.league || {};
      return featuresFor(`/${l.slug}/`, l.sport, { the: l.teamCount > 60 ? (l.type === "Cup" ? "your nation" : "your team") : theLeague(String(l.name)), name: leagueName(String(l.name)), sport: plain(look[l.sport]?.title) });
    },
    title: (data) => appTitle(name(data.league || {})),
    pageName: (data) => `${name(data.league || {})} live scores`,
    description: (data) => {
      const l = data.league || {};
      const text = leagueExtras[String(l.id)]?.heroSub || "";
      const all = `${name(l)} live scores. ${text}`, first = `${name(l)} live scores. ${text.split(/(?<=\.) /)[0]}`;
      return all.length <= 135 ? `${all} Free, with no account.` : all.length <= 160 ? all : first.length <= 135 ? `${first} Free, with no account.` : first;
    },
    crumbs: (data) => {
      const l = data.league || {}, s = look[l.sport] || {};
      return [
        { name: "Home", url: "/" },
        { name: s.title, url: `/sports/${s.slug}/` },
        { name: name(l), url: `/${l.slug}/` },
      ];
    },
    faqItems: (data) => (look[data.league?.sport] ? faq.forLeague(data.league, leagueAbout[data.league?.id]) : []),
  },
};
