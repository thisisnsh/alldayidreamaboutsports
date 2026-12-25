// The app's own screens, drawn in HTML: the alert under the notch, a pinned
// score, the menu, the iPhone's list and the Lock Screen. They follow Look.swift
// and the views in app/, so when the app changes, change them here.
//
// The build uses this for every page. hero.js and shuffle.js use it in the
// browser, so it touches neither files nor the page.
//
// The teams are real and come from outside (_lib/sides.js). The scores are not:
// they are thrown here with `rand`, so that they look the way that sport's scores
// look. No player is named next to a team, because nothing of this happened.

/* ── icons ─────────────────────────────────────────────────────────────── */
const ic = (d, more = "") => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${d}${more}</svg>`;
const O = '<circle cx="12" cy="12" r="9.2"/>', EGG = '<ellipse cx="12" cy="12" rx="10.4" ry="6.6" transform="rotate(-35 12 12)"/>';
const ICON = {
  football: ic(O + '<path d="M12 8.2l3.6 2.6-1.4 4.3H9.8L8.4 10.8z" fill="currentColor"/><path d="M12 8.2V3M15.6 10.8l5-1.6M14.2 15.1l3 4M9.8 15.1l-3 4M8.4 10.8l-5-1.6"/>'),
  cricket: ic('<path d="M7 8v13M12 8v13M17 8v13M6 4.5h5M13 4.5h5"/>'),
  tennis: ic(O + '<path d="M5.5 5.5c4 3.5 4 9.5 0 13M18.5 5.5c-4 3.5-4 9.5 0 13"/>'),
  basketball: ic(O + '<path d="M12 3v18M3 12h18M5.6 5.6c4 3.6 4 9.2 0 12.8M18.4 5.6c-4 3.6-4 9.2 0 12.8"/>'),
  "american-football": ic(EGG + '<path d="M9 14.5l6-5M10.3 11.3l1.8 2.2M12.3 9.7l1.8 2.2"/>'),
  racing: ic('<path d="M5 21V4h14v10H5M12 4v10M5 9h14"/><path d="M5 4h7v5H5zM12 9h7v5h-7z" fill="currentColor"/>'),
  golf: ic('<path d="M9 21V3l9 4.5L9 12M5 21h9"/>'),
  hockey: ic('<ellipse cx="12" cy="8.5" rx="9" ry="4"/><path d="M3 8.5v6c0 2.2 4 4 9 4s9-1.8 9-4v-6"/>'),
  mma: ic('<path d="M8.3 3h7.4L21 8.3v7.4L15.7 21H8.3L3 15.7V8.3z"/><path d="M12 8v8M8.5 12h7"/>'),
  rugby: ic(EGG + '<path d="M6.5 16l11-8"/>'),
};
ICON.baseball = ICON.tennis;
ICON["rugby-union"] = ICON["rugby-league"] = ICON["australian-football"] = ICON.rugby;
const CHEV = { up: ic('<path d="M4 16l8-8 8 8" stroke-width="3.6"/>').replace("<svg", '<svg class="chev"'), down: ic('<path d="M4 8l8 8 8-8" stroke-width="3.6"/>').replace("<svg", '<svg class="chev"'), right: ic('<path d="M8 4l8 8-8 8" stroke-width="3.6"/>').replace("<svg", '<svg class="chev"') };

const GEAR = ic('<circle cx="12" cy="12" r="3.2"/><path d="M12 2.8v3M12 18.2v3M2.8 12h3M18.2 12h3M5.5 5.5l2.1 2.1M16.4 16.4l2.1 2.1M18.5 5.5l-2.1 2.1M7.6 16.4l-2.1 2.1"/>');
const STAR = ic('<path d="M12 3l2.7 5.9 6.3.7-4.7 4.3 1.3 6.3L12 17l-5.6 3.2 1.3-6.3L3 9.6l6.3-.7z"/>');
const WIFI = ic('<path d="M2.5 9.5a14 14 0 0 1 19 0M6 13.5a9 9 0 0 1 12 0M9.5 17.3a4 4 0 0 1 5 0"/>');
const BATTERY = '<svg viewBox="0 0 26 14" aria-hidden="true"><rect x="1" y="1.5" width="21" height="11" rx="3.5" fill="none" stroke="currentColor" stroke-width="1.2" opacity=".5"/><rect x="2.8" y="3.3" width="17.4" height="7.4" rx="2" fill="currentColor"/><path d="M23.7 5v4" stroke="currentColor" stroke-width="1.6" opacity=".5"/></svg>';

/* ── scores that could be real ─────────────────────────────────────────── */
// Each sport throws one moment: the score before it and after it, and how the
// match got there. The last thing that happened is good for side 0, because
// that is the team the page is about. `log` rows: time, side, what, detail, score.
const int = (rand, a, b) => a + Math.floor(rand() * (b - a + 1));
const one = (rand, list) => list[int(rand, 0, list.length - 1)];
const shuffled = (rand, list) => { const a = [...list]; for (let i = a.length - 1; i > 0; i--) { const j = int(rand, 0, i); [a[i], a[j]] = [a[j], a[i]]; } return a; };
const rising = (rand, n, from, to) => { const all = new Set(); while (all.size < n) all.add(int(rand, from, to)); return [...all].sort((x, y) => x - y); };
const clock = (rand, from, to) => `${int(rand, from, to)}:${String(int(rand, 0, 59)).padStart(2, "0")}`;
/** Plays events in order, each [side, what, points, detail, time], and keeps the score. */
const play = (events) => {
  const s = [0, 0], log = [];
  let was = "0 – 0";
  for (const [side, what, points, detail = "", at = ""] of events) { was = s.join(" – "); s[side] += points; log.push([at, side, what, detail, s.join("–")]); }
  return { was, now: s.join(" – "), log: log.slice(-3) };
};
/** Who scored when: `ours` and `theirs` times, and ours last. */
const order = (rand, ours, theirs) => [...shuffled(rand, [...Array(ours - 1).fill(0), ...Array(theirs).fill(1)]), 0];
const goals = (rand, from, to, timed) => {
  const who = order(rand, ...one(rand, [[1, 0], [2, 1], [2, 1], [2, 0], [1, 1], [3, 1], [2, 2], [3, 2]])), at = rising(rand, who.length, from, to);
  return { ...play(who.map((side, i) => [side, "Goal", 1, "", timed ? `${at[i]}′` : ""])), last: at.at(-1) };
};
const points = (rand, kinds, n, timed) => {
  const who = order(rand, one(rand, [2, 3]), one(rand, n)), at = rising(rand, who.length, 6, 74);
  const r = play(who.map((side, i) => { const [what, value, detail] = i === who.length - 1 ? kinds[0] : one(rand, kinds); return [side, what, value, detail?.(rand), timed ? `${at[i]}′` : ""]; }));
  return { ...r, last: at.at(-1) };
};
const quarters = (rand, low, high, n) => {
  const s = [0, 0], out = [];
  for (let i = 0; i < n; i++) { s[0] += int(rand, low, high); s[1] += int(rand, low, high); out.push([...s]); }
  return out;
};
const nth = (n) => `${n}${{ 1: "st", 2: "nd", 3: "rd" }[n] || "th"}`;

const SCORES = {
  football: (rand) => { const { last, ...g } = goals(rand, 9, 86, true); return { ...g, clock: `${last}′` }; },
  hockey: (rand) => { const { last, ...g } = goals(rand, 1, 60); return { ...g, clock: `P3 ${clock(rand, 2, 14)}` }; },
  cricket: (rand, { long } = {}) => {
    if (long) {
      const total = int(rand, 268, 431), down = int(rand, 4, 8), runs = Math.round(total * (.3 + down * .06) + int(rand, 0, 18));
      return { clock: `Day ${int(rand, 2, 3)}`, was: `${total} – ${runs}/${down - 1}`, now: `${total} – ${runs}/${down}`, note: `{1} trail by ${total - runs}`,
        log: [["", 0, "Hundred", "", `${int(rand, 190, 250)}/4`], ["", 1, "Fifty", "", `${runs - int(rand, 31, 58)}/${down - 2}`], ["", 1, "Wicket", "", `${runs}/${down}`]] };
    }
    const total = int(rand, 151, 214), balls = int(rand, 13, 32), need = Math.round(balls * (1.35 + rand() * .55)), runs = total + 1 - need, down = int(rand, 4, 7);
    const rest = `need ${need} from ${balls} balls`, early = `${runs - int(rand, 34, 52)}/${down - 2}`, late = `${runs - int(rand, 9, 24)}/${down - 1}`;
    // Bowling, a wicket falls. Batting, somebody gets to fifty.
    return rand() < .5
      ? { clock: "Live", was: `${total} – ${runs}/${down - 1}`, now: `${total} – ${runs}/${down}`, note: `{1} ${rest}`, log: [["", 1, "Fifty", "", early], ["", 1, "Wicket", "", late], ["", 1, "Wicket", "", `${runs}/${down}`]] }
      : { clock: "Live", was: `${runs - 4}/${down - 1} – ${total}`, now: `${runs}/${down - 1} – ${total}`, note: `{0} ${rest}`, log: [["", 1, "End of innings", "", `${total}`], ["", 0, "Wicket", "", early], ["", 0, "Fifty", "", `${runs}/${down - 1}`]] };
  },
  basketball: (rand, { small } = {}) => {
    const q = quarters(rand, small ? 15 : 23, small ? 23 : 32, 3), theirs = Math.max(...q[2]) + int(rand, small ? 9 : 14, small ? 17 : 24), lead = int(rand, 1, 4), at = clock(rand, 0, 2);
    return { clock: `Q4 ${at}`, was: `${theirs + lead - 3} – ${theirs}`, now: `${theirs + lead} – ${theirs}`,
      log: [["", null, "Half-time", "", q[1].join("–")], ["", null, "End of Q3", "", q[2].join("–")], ["", null, "Close finish", `${at} left`, `${theirs + lead}–${theirs}`]] };
  },
  "american-football": (rand) => { const { last, ...g } = points(rand, [["Touchdown", 7, (r) => `${int(r, 1, 38)} yd`], ["Field goal", 3, (r) => `${int(r, 24, 53)} yd`], ["Touchdown", 7, (r) => `${int(r, 1, 38)} yd`]], [2, 3]); return { ...g, clock: `Q${int(rand, 3, 4)} ${clock(rand, 1, 13)}` }; },
  baseball: (rand) => {
    const who = order(rand, 2, one(rand, [1, 2])), r = play(who.map((side, i) => (i === who.length - 1 || rand() < .4 ? [side, "Home run", int(rand, 1, 3)] : [side, "Runs scored", int(rand, 1, 2)])));
    return { ...r, clock: nth(int(rand, 5, 9)) };
  },
  "rugby-union": (rand) => { const { last, ...g } = points(rand, [["Try", 7], ["Penalty", 3], ["Try", 5]], [2, 3], true); return { ...g, clock: `${last}′` }; },
  "rugby-league": (rand) => { const { last, ...g } = points(rand, [["Try", 6], ["Try", 4], ["Penalty", 2]], [2, 3], true); return { ...g, clock: `${last}′` }; },
  "australian-football": (rand) => {
    const q = quarters(rand, 17, 31, 3), end = q[2];
    if (end[0] <= end[1]) end[0] = end[1] + int(rand, 2, 11);
    return { clock: "Q4", wasClock: "Q3", was: `${end[0] - 6} – ${end[1]}`, now: end.join(" – "), log: [["", null, "End of Q1", "", q[0].join("–")], ["", null, "Half-time", "", q[1].join("–")], ["", null, "End of Q3", "", end.join("–")]] };
  },
  tennis: (rand, { best = 3 } = {}) => {
    const won = one(rand, best === 5 ? [[0, 1, 0], [1, 0], [1, 0, 0], [0, 1, 1, 0]] : [[0], [1, 0]]), s = [0, 0];
    const sets = won.map((w) => { const g = one(rand, [[6, 3], [6, 4], [7, 5], [7, 6], [6, 4], [6, 2]]); return w ? [g[1], g[0]] : g; });
    const log = won.map((w, i) => { s[w]++; return ["", w, `Set ${i + 1}`, [...sets[i]].sort((a, b) => b - a).join("–"), ""]; });
    return { clock: `Set ${won.length + 1}`, wasClock: `Set ${won.length}`, was: `${s[0] - 1} – ${s[1]}`, now: s.join(" – "), log: log.slice(-3), note: [0, 1].map((i) => sets.map((x) => x[i]).join(" ")).join(" · ") };
  },
  mma: (rand) => { const r = int(rand, 1, 3); return { clock: `Round ${r + 1}`, wasClock: `Round ${r}`, was: "vs", now: "vs", log: [["", null, "End of round", `Round ${r}`, ""]] }; },
};
const NAMES = { football: "Football", cricket: "Cricket", tennis: "Tennis", basketball: "Basketball", "american-football": "American football", racing: "Motorsport", baseball: "Baseball", hockey: "Ice hockey", "rugby-union": "Rugby union", golf: "Golf", mma: "MMA", "rugby-league": "Rugby league", "australian-football": "Aussie rules" };
export const SPORTS = Object.keys(NAMES);

/* ── sports without teams ──────────────────────────────────────────────── */
// People you follow, or a field with somebody in front. Nobody here has won or
// lost anything: a match is still on, and a race has laps to go.
const PAIRS = {
  tennis: [
    { best: 5, who: ["Alcaraz", "Sinner", "Djokovic", "Zverev", "Fritz", "Medvedev", "Shelton", "Musetti"] },
    { best: 3, who: ["Sabalenka", "Swiatek", "Gauff", "Rybakina", "Pegula", "Keys", "Anisimova", "Andreeva"] },
  ],
  mma: [["Volkanovski", "Lopes"], ["Pereira", "Ankalaev"], ["Strickland", "Du Plessis"], ["Shevchenko", "Grasso"], ["Gaethje", "Holloway"], ["Makhachev", "Della Maddalena"]].map((who) => ({ who })),
};
const FIELDS = {
  "formula-1": { name: "Formula 1", field: ["Monaco Grand Prix", "British Grand Prix", "Italian Grand Prix", "Japanese Grand Prix"], who: ["Verstappen", "Norris", "Leclerc", "Hamilton", "Russell", "Piastri", "Antonelli", "Sainz"] },
  nascar: { name: "NASCAR", field: ["Daytona 500", "Coca-Cola 600", "Southern 500"], who: ["Larson", "Hamlin", "Byron", "Bell", "Elliott", "Blaney", "Logano"] },
  indycar: { name: "IndyCar", field: ["Indianapolis 500", "Long Beach", "Mid-Ohio"], who: ["Palou", "O'Ward", "Dixon", "Kirkwood", "Newgarden", "McLaughlin"] },
  "pga-tour": { name: "Golf", field: ["The Masters", "US Open", "The Open"], who: ["Scheffler", "McIlroy", "Schauffele", "Fleetwood", "Morikawa", "Åberg", "Matsuyama"] },
  lpga: { name: "LPGA Tour", field: ["Evian Championship", "US Women's Open", "Chevron Championship"], who: ["Korda", "Thitikul", "Ko", "Lee", "Hull", "Henderson"] },
  "liv-golf": { name: "LIV Golf", field: ["LIV Golf Adelaide", "LIV Golf Singapore"], who: ["Rahm", "Niemann", "Hatton", "Gooch"] },
};
const SERIES = { racing: ["formula-1", "nascar", "indycar"], golf: ["pga-tour", "lpga", "liv-golf"] };
/** A sport that has a field instead of two sides. */
export const isField = (sport) => sport in SERIES;

const field = (sport, id, rand) => {
  const f = FIELDS[id], [a, b, c] = shuffled(rand, f.who), base = { sport, name: f.name, field: one(rand, f.field), sides: null };
  if (sport === "racing") return { ...base, clock: `Lap ${int(rand, 24, 58)}`, was: [[b], [a], [c]], now: [[a], [b], [c]], log: [["", null, "New leader", a, ""]] };
  const under = int(rand, 9, 16), at = (n) => `−${n}`;
  return { ...base, clock: "Round 4", was: [[b, at(under)], [a, at(under - 1)], [c, at(under - 3)]], now: [[a, at(under + 1)], [b, at(under)], [c, at(under - 3)]], log: [["", null, "New leader", a, ""]] };
};

/** One match. Two sides are {code, name, crest, color}, people only have a name. */
const make = (sport, sides, rand, options) => {
  const m = SCORES[sport](rand, options);
  return { ...m, sport, name: options?.name || NAMES[sport], sides, note: m.note?.replace(/\{(\d)\}/, (_, i) => short(sides[i])), log: m.log.map(([at, who, ...rest]) => [at, who === null ? null : sides[who], ...rest]) };
};
const person = (name) => ({ code: name.replace(/[^A-Za-z]/g, "").slice(0, 3).toUpperCase(), name, person: true });
const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
const apart = (a, b) => (a.color && b.color ? Math.hypot(...rgb(a.color).map((v, i) => v - rgb(b.color)[i])) : 999);

/** A sport's match for one page, and four more for the lists around it (`more`).
    `home` is the team the page is about and always on the left. `pool` is who it
    can meet, `series` one tour or racing series, `rand` gives numbers from 0 to 1. */
export const matchFor = (sport, { home, pool = [], series, rand = Math.random, ...options } = {}) => {
  if (isField(sport)) {
    const ids = [...(series ? [series] : []), ...shuffled(rand, SERIES[sport]).filter((id) => id !== series)];
    const [m, ...rest] = ids.map((id) => field(sport, id, rand));
    return { ...m, more: rest };
  }
  if (PAIRS[sport]) {
    const all = shuffled(rand, PAIRS[sport]).flatMap(({ who, best }) => { const p = shuffled(rand, who); return Array.from({ length: p.length >> 1 }, (_, i) => make(sport, [person(p[i * 2]), person(p[i * 2 + 1])], rand, { best })); });
    return { ...all[0], more: all.slice(1, 5) };
  }
  const rest = shuffled(rand, pool.filter((t) => t.name !== home?.name)), left = home || rest.shift();
  // Two reds next to each other look like one team, so prefer another color.
  const at = Math.max(0, rest.findIndex((t) => apart(left, t) > 130)), [right] = rest.splice(at, 1);
  const more = [];
  while (rest.length > 1 && more.length < 4) more.push(make(sport, rest.splice(0, 2), rand, options));
  return { ...make(sport, [left, right], rand, options), more };
};

/** The app's own blue, for a match where nobody has a badge. */
const PLAIN = ["#2e6bff", "#7a5cff"];

/** The same match with other sports around it, as in the app of somebody who
    follows several. `make` gives a sport's match. */
export const amongOthers = (m, make, rand = Math.random) => ({ ...m, more: shuffled(rand, SPORTS.filter((s) => s !== m.sport && !isField(s) && !PAIRS[s])).slice(0, 4).map(make) });
/** The two colors a match brings. */
export const colorsOf = (m) => [0, 1].map((i) => m.sides?.[i].color || PLAIN[i]);
export const paint = ([a, b]) => `--a:${a};--b:${b}`;

/* ── pieces ────────────────────────────────────────────────────────────── */
const SHIELD = "M50 4C64 12 78 15 91 15C93 52 82 82 50 97C18 82 7 52 9 15C22 15 36 12 50 4Z";
/** A name that fits next to a score, or the three letters. */
const short = (side) => (side.name.length > 13 ? side.code : side.name);
const badge = (side) => {
  if (side.crest) return `<img class="bdg" src="${side.crest}" alt="" width="96" height="96" decoding="async" />`;
  if (!side.person) return `<svg class="bdg" viewBox="0 0 100 100" aria-hidden="true"><path d="${SHIELD}" fill="${side.color || PLAIN[0]}" stroke="#fff" stroke-width="5" stroke-linejoin="round"/></svg>`;
  return '<svg class="bdg" viewBox="0 0 100 100" aria-hidden="true"><g fill="currentColor"><circle cx="50" cy="50" r="47" opacity=".16"/><g opacity=".7"><circle cx="50" cy="39" r="17"/><path d="M19 80C24 62 37 60 50 60S76 62 81 80A44 44 0 0 1 19 80Z"/></g></g></svg>';
};
const clk = (text, done) => `<span class="clk">${done ? `<span class="dim">${text}</span>` : `<i></i>${text}`}</span>`;
const clockOf = (m, o) => clk((o.before && m.wasClock) || m.clock, m.done && !o.before);
const num = (value, fresh) => `<span class="num">${fresh ? `<span class="tick">${value}</span>` : value}</span>`;
const logRows = (m, rows, fresh) => `<div class="log">${rows.map(([at, who, what, name, score], i) => `<div${fresh && i === rows.length - 1 ? ' class="new"' : ""}>${at ? `<span class="t">${at}</span>` : ""}${who ? badge(who) : ""}${ICON[m.sport]}<b>${what}</b><span class="dim">${name}</span><span class="n">${score}</span></div>`).join("")}</div>`;
const soFar = (m, o) => (o.before ? m.log.slice(0, -1) : m.log);
const scoreOf = (m, o) => (o.before ? m.was : m.now);

/** The opened-up match. `rows` of its story, and what the button says. */
const card = (m, o = {}) => {
  const v = scoreOf(m, o), log = soFar(m, o).slice(-(o.rows || 1));
  const middle = m.sides
    ? `<div class="sb${v.length > 7 ? " long" : v.length > 5 ? " mid" : ""}"><div>${badge(m.sides[0])}${short(m.sides[0])}</div>${num(v, o.fresh)}<div>${badge(m.sides[1])}${short(m.sides[1])}</div></div>${m.note ? `<div class="note">${m.note}</div>` : ""}`
    : `<div class="lh">${m.field}</div><div class="lb">${v.map(([who, score = ""], i) => `<div><span>${i + 1}</span>${who}<em>${score}</em></div>`).join("")}</div>`;
  return `<div class="lc"><div class="lt">${clockOf(m, o)}<span class="dim">${ICON[m.sport]}${m.name}${CHEV.up}</span></div>${middle}${log.length ? logRows(m, log, o.fresh) : ""}<div class="acts"><span>${o.pin || "Pin to Lock Screen"}</span>${o.pin ? "" : "<span>Details</span>"}</div></div>`;
};
/** A match on one line: live, or later when it has a time. */
const line = (m, time) => (m.sides
  ? `<div class="rw">${badge(m.sides[0])}<span>${m.sides[0].code}</span>${num(time ? "vs" : m.now)}<span>${m.sides[1].code}</span>${badge(m.sides[1])}${time ? `<span class="clk dim">${time}</span>${CHEV.right}` : clk(m.clock) + CHEV.down}</div>`
  : `<div class="rw"><span>${m.field}</span>${num(`1 ${m.now[0][0]}`)}${clk(m.clock)}</div>`);
const rows = (...list) => (list.some(Boolean) ? `<div class="rows">${list.filter(Boolean).join("")}</div>` : "");
const pinned = (m, o = {}) => {
  const v = scoreOf(m, o), log = soFar(m, o), label = (s) => `<span>${o.open ? short(s) : s.code}</span>`;
  const head = m.sides ? badge(m.sides[0]) + label(m.sides[0]) + num(v, o.fresh) + label(m.sides[1]) + badge(m.sides[1])
    : `${ICON[m.sport].replace("<svg", '<svg class="bdg"')}<span>${m.field}</span>${num(`1 ${v[0][0]}`, o.fresh)}`;
  return `<div class="cap${o.open ? " open" : ""}"><div class="hd">${head}${clockOf(m, o)}${o.open ? CHEV.up : CHEV.down}</div>${o.open ? `<div class="under">${m.name}</div>${log.length ? logRows(m, log, o.fresh) : ""}` : ""}</div>`;
};
/* ── what changes while a picture plays ────────────────────────────────── */
/** Inside the alert under the notch. */
export const dropHtml = (m) => {
  const [at, who, what, name] = m.log.at(-1);
  return `<div>${ICON[m.sport]}<span>${at ? `${at} ` : ""}${what}</span>${name ? `<b>${name}</b>` : ""}${who && !who.person ? badge(who) : ""}</div><div class="sub">${m.sides ? `${m.sides[0].code} ${m.now} ${m.sides[1].code}` : `${m.field}, ${m.clock.toLowerCase()}`}</div>`;
};
/** The color of whoever the alert is about. */
export const dropColor = (m) => m.log.at(-1)[1]?.color || colorsOf(m)[0];
/** The pinned scores: this match opened up, and another one. */
export const pinsHtml = (m, o = {}) => pinned(m, { ...o, open: true }) + (m.more[0] ? pinned(m.more[0]) : "");
/** The iPhone's list, under the day picker. */
export const listHtml = (m, o = {}) => {
  const [a, b, c, d] = m.more;
  return `${card(m, o)}${rows(a && line(a), b && line(b))}${c ? `<div class="sh">Later</div>${rows(line(c, "19:45"), d && line(d, "21:00"))}` : ""}`;
};

/* ── whole screens ─────────────────────────────────────────────────────── */
const DAYS = '<div class="seg"><span>Yesterday</span><span class="on">Today</span><span>Tomorrow</span></div>';
const bar = (open) => `<div class="bar"><b>Notes</b><span class="menu">File</span><span class="menu">Edit</span><span class="menu">View</span><span class="sp"></span><span class="${open ? "on" : "off"}">${ICON.football}</span>${WIFI}<span>9:41</span></div>`;
// Somebody's work: a calendar with a note in front of it. No words, so that
// nobody reads them instead of the score.
const WINDOWS = `<div class="win cal"><div class="grid">${[[2, 3], [1, 2, 5, 2], [4, 3], [1, 3, 6, 1], [3, 2]].map((day) => `<div>${day.map((x, i) => (i % 2 ? "" : `<i style="grid-row:${x} / span ${day[i + 1]}"></i>`)).join("")}</div>`).join("")}</div></div><div class="win doc-win"><div class="lines">${[46, 0, 96, 88, 62, 0, 92, 97, 78, 34].map((w) => `<i${w ? ` style="width:${w}%"` : ""}></i>`).join("")}</div></div>`;
const status = `<div class="isl"></div><div class="stat"><span>9:41</span>${BATTERY}</div>`;
const say = (m) => (m.sides ? `${m.sides[0].name} ${m.now} ${m.sides[1].name}` : `${m.field}, ${m.now[0][0]} leads`);

/** A Mac at work: an alert under the notch, two pinned scores in the corner. */
export const mac = (m) => `<div class="shell m" role="img" aria-label="A Mac. An alert has dropped from the notch: ${m.log.at(-1)[2]}, ${say(m)}. Two pinned scores sit in the corner."><div class="ui">${bar()}<div class="notch"></div>${WINDOWS}<div class="drop" style="--t:${dropColor(m)}">${dropHtml(m)}</div><div class="pins">${pinsHtml(m)}</div></div></div>`;
/** The iPhone app, open on today's matches. */
export const phone = (m) => `<div class="shell i" role="img" aria-label="The iPhone app with today's matches: ${say(m)}, and four more."><div class="ui">${status}<div class="scr"><div class="big">Matches</div>${DAYS}<div class="list">${listHtml(m)}</div></div><div class="tabs"><span class="on">${ICON.football}Matches</span><span>${STAR}Teams</span><span>${GEAR}Settings</span></div></div></div>`;
/** The Mac's menu, close up. */
export const menu = (m) => {
  const [a, b, c, d] = m.more;
  return `<div class="ui near" role="img" aria-label="The app's list of today's matches, open under the Mac's menu bar.">${bar(true)}${WINDOWS}<div class="pop"><div class="ph">${DAYS}${GEAR}</div>${card(m, { rows: 2, pin: "Pin to screen" })}${rows(a && line(a), b && line(b), c && line(c))}${d ? `<div class="sh">Later</div>${rows(line(d, "19:45"))}` : ""}</div></div>`;
};
/** A pinned score on the Lock Screen. */
export const lock = (m) => `<div class="lockbox"><div class="shell i" role="img" aria-label="An iPhone's Lock Screen with a pinned score: ${say(m)}."><div class="ui lock">${status}<div class="day">Saturday, March 14<b>9:41</b></div><div class="act"><div class="lt"><span class="dim">${ICON[m.sport]}${m.name}</span>${clk(m.clock, m.done)}</div>${m.sides
  ? `<div class="li${m.now.length > 7 ? " long" : ""}"><div>${badge(m.sides[0])}<span>${m.now.length > 7 ? m.sides[0].code : short(m.sides[0])}</span></div>${num(m.now)}<div><span>${m.now.length > 7 ? m.sides[1].code : short(m.sides[1])}</span>${badge(m.sides[1])}</div></div>`
  : `<div class="li one"><span>${m.field}</span>${num(`1 ${m.now[0][0]}`)}</div>`}</div></div></div></div>`;
