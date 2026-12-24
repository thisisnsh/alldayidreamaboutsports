// The app's own screens, drawn in HTML: the alert under the notch, a pinned
// score, the menu, the iPhone's list and the Lock Screen. They follow Look.swift
// and the views in app/, so when the app changes, change them here.
//
// The build uses this for every page and hero.js uses it in the browser, so it
// touches neither files nor the page.
//
// Every team, player and score is made up. Never put a real team in here.

/* ── made-up teams ─────────────────────────────────────────────────────── */
// Name, color, outline, what's drawn on it, and its ground if not the color.
const SHAPE = {
  shield: "M50 4C64 12 78 15 91 15C93 52 82 82 50 97C18 82 7 52 9 15C22 15 36 12 50 4Z",
  round: "M50 3A47 47 0 1 1 49.9 3Z",
  hex: "M50 3L91 26V74L50 97L9 74V26Z",
};
const star = (x, y, r, n = 5, k = .42) => "M" + Array.from({ length: n * 2 }, (_, i) => { const a = Math.PI * (i / n - .5), q = i % 2 ? r * k : r; return `${(x + q * Math.cos(a)).toFixed(1)} ${(y + q * Math.sin(a)).toFixed(1)}`; }).join("L") + "Z";
const p = (d, f, more = "") => `<path d="${d}" fill="${f}" ${more}/>`;
export const TEAMS = {
  RED: ["Redhaven", "#d8232f", "shield", (c) => p("M0 0H26V100H0ZM42 0H58V100H42ZM74 0H100V100H74Z", c) + p("M0 34H100V66H0Z", "#fff") + p(star(50, 51, 17), "#141722"), "#fff"],
  BLU: ["Blueport", "#1f5fd6", "round", () => p("M0 56Q12 46 25 56T50 56T75 56T100 56V100H0Z", "#fff") + p("M0 72Q12 62 25 72T50 72T75 72T100 72V100H0Z", "#0c2f7d") + p("M46 16H54V46H46ZM36 24H64V31H36Z", "#fff")],
  OAK: ["Oakmere", "#1d8a4e", "shield", () => p("M45 52H55V82H45Z", "#f5e3b0") + `<g fill="#f5e3b0"><circle cx="50" cy="32" r="15"/><circle cx="34" cy="46" r="13"/><circle cx="66" cy="46" r="13"/></g>`],
  SUN: ["Sunfield", "#f29a0c", "round", () => p(star(50, 50, 36, 12, .66), "#fff3cf") + `<circle cx="50" cy="50" r="17" fill="#c23a1c"/>`],
  FOX: ["Foxmoor", "#ee6320", "hex", () => p("M24 26L42 40H58L76 26L78 54L50 82L22 54Z", "#fff") + p("M22 54L42 40H58L78 54L60 58L50 82L40 58Z", "#2a1711") + p("M44 74H56L50 82Z", "#fff")],
  STO: ["Stormvale", "#6240dc", "shield", () => p("M58 14L28 55H47L41 86L73 43H53Z", "#ffd84a")],
  KES: ["Kestrel Bay", "#0c97a6", "hex", () => p("M18 36L50 54L82 36V50L50 68L18 50Z", "#fff") + p("M26 62L50 76L74 62V72L50 86L26 72Z", "#063f4b") + `<circle cx="50" cy="30" r="8" fill="#fff"/>`],
  FRO: ["Frostholm", "#3c9fe6", "shield", () => p(star(50, 47, 32, 6, .34), "#fff") + `<circle cx="50" cy="47" r="7" fill="#0f4d85"/>`],
  EMB: ["Emberfall", "#a81730", "round", () => p("M52 12C58 32 78 40 74 62C72 78 60 86 50 86C38 86 26 78 26 62C26 50 34 46 36 34C44 38 44 46 46 50C54 40 54 26 52 12Z", "#ffb23e") + p("M50 56C56 64 62 66 60 74C58 82 42 82 40 74C39 67 47 65 50 56Z", "#a81730")],
};
/** A made-up team's badge as a file, see src/art.11ty.js. */
export const crest = (code) => {
  const [, color, shape, draw, ground] = TEAMS[code], d = SHAPE[shape];
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="100" height="100"><clipPath id="c"><path d="${d}"/></clipPath><g clip-path="url(#c)"><rect width="100" height="100" fill="${ground || color}"/>${draw(color)}</g><path d="${d}" fill="none" stroke="${ground ? color : "#fff"}" stroke-width="5" stroke-linejoin="round"/></svg>`;
};
const PEOPLE = { VAL: "R. Vale", STN: "M. Stone", COL: "D. Cole", ASH: "T. Ash" };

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

/* ── one moment for each sport: the score before it and after ──────────── */
// `log` rows: time, team, what, who, score. The last one is what just happened.
const MOMENTS = {
  football: { name: "Football", s: ["RED", "BLU"], was: "1 – 1", now: "2 – 1", clock: "67′", log: [["12′", "RED", "Goal", "J. Moss", "1–0"], ["48′", "BLU", "Goal", "L. Brandt", "1–1"], ["67′", "RED", "Goal", "J. Moss", "2–1"]] },
  cricket: { name: "Cricket", s: ["OAK", "SUN"], was: "212 – 184/5", now: "212 – 184/6", clock: "Live", note: "{1} need 29 from 16 balls", log: [["", "SUN", "Fifty", "T. Hale 50", "151/4"], ["", "SUN", "Wicket", "P. Rowe", "169/5"], ["", "SUN", "Wicket", "T. Hale", "184/6"]] },
  tennis: { name: "Tennis", s: ["VAL", "STN"], was: "1 – 1", now: "2 – 1", clock: "Set 4", note: "6 4 7 · 4 6 6", log: [["", "VAL", "Set 1", "6–4", ""], ["", "STN", "Set 2", "6–4", ""], ["", "VAL", "Set 3", "7–6", ""]] },
  basketball: { name: "Basketball", s: ["STO", "FOX"], was: "96 – 96", now: "98 – 96", clock: "Q4 1:52", log: [["", null, "Half-time", "", "51–54"], ["", null, "End of Q3", "", "77–75"], ["", null, "Close finish", "1:52 left", "98–96"]] },
  "american-football": { name: "American football", s: ["EMB", "KES"], was: "14 – 17", now: "21 – 17", clock: "Q3 8:20", log: [["", "KES", "Field goal", "41 yd", "14–17"], ["", "EMB", "Touchdown", "R. Pike 12 yd", "21–17"]] },
  racing: { name: "Formula 1", field: "Bay Grand Prix", clock: "Lap 31", was: [["A. Lund"], ["C. Okoro"], ["J. Ferro"]], now: [["C. Okoro"], ["A. Lund"], ["J. Ferro"]], log: [["", null, "New leader", "C. Okoro", ""]] },
  baseball: { name: "Baseball", s: ["FRO", "RED"], was: "3 – 3", now: "5 – 3", clock: "7th", log: [["", "RED", "Home run", "M. Diaz", "2–3"], ["", "FRO", "Home run", "K. Wynn", "5–3"]] },
  hockey: { name: "Ice hockey", s: ["KES", "FRO"], was: "2 – 2", now: "3 – 2", clock: "P3 4:10", log: [["", "FRO", "Goal", "E. Lind", "2–2"], ["", "KES", "Goal", "N. Berg", "3–2"]] },
  "rugby-union": { name: "Rugby union", s: ["OAK", "STO"], was: "14 – 14", now: "19 – 14", clock: "61′", log: [["44′", "STO", "Try", "I. Tane", "14–14"], ["61′", "OAK", "Try", "W. Reid", "19–14"]] },
  golf: { name: "Golf", field: "Lakeside Open", clock: "Round 4", was: [["S. Marsh", "−13"], ["B. Holm", "−12"], ["G. Teo", "−10"]], now: [["B. Holm", "−14"], ["S. Marsh", "−13"], ["G. Teo", "−10"]], log: [["", null, "New leader", "B. Holm", ""]] },
  mma: { name: "MMA", s: ["COL", "ASH"], was: "vs", now: "W – L", clock: "Final", done: true, wasClock: "Round 2", log: [["", "COL", "Fight result", "D. Cole", ""]] },
  "rugby-league": { name: "Rugby league", s: ["SUN", "EMB"], was: "12 – 12", now: "16 – 12", clock: "54′", log: [["39′", "EMB", "Try", "S. Kaio", "12–12"], ["54′", "SUN", "Try", "B. Nash", "16–12"]] },
  "australian-football": { name: "Aussie rules", s: ["FOX", "BLU"], was: "39 – 41", now: "45 – 41", clock: "HT", log: [["", null, "Half-time", "", "45–41"]] },
};
export const SPORTS = Object.keys(MOMENTS);

/** The app's own blue, for a match where nobody has a badge. */
const PLAIN = ["#2e6bff", "#7a5cff"];

/** One sport's match. `home` puts another team in the first team's place, and
    `away` in the second's: a code from TEAMS, or a team as {code, name, colors}. */
export const matchOf = (sport, { home, away } = {}) => {
  const m = MOMENTS[sport];
  if (!m.s) return { ...m, sport, sides: null, log: m.log.map((r) => [...r]) };
  const sides = m.s.map((code, i) => {
    const as = (i ? away : home) || code;
    return typeof as === "object" ? { ...as, color: as.colors[0] } : { code: as, name: TEAMS[as]?.[0] || PEOPLE[as], color: TEAMS[as]?.[1] };
  });
  return { ...m, sport, sides, note: m.note?.replace("{1}", sides[1].name), log: m.log.map(([at, who, ...rest]) => [at, who && sides[m.s.indexOf(who)], ...rest]) };
};
/** The two colors a match brings. */
export const colorsOf = (m) => [0, 1].map((i) => m.sides?.[i].color || PLAIN[i]);
export const paint = ([a, b]) => `--a:${a};--b:${b}`;

/* ── pieces ────────────────────────────────────────────────────────────── */
const badge = (side) => {
  if (side.colors) return `<svg class="bdg" viewBox="0 0 100 100" aria-hidden="true"><path d="${SHAPE.shield}" fill="${side.colors[0]}" stroke="#fff" stroke-width="5" stroke-linejoin="round"/>${p(star(50, 48, 27), side.colors[1])}</svg>`;
  if (side.color) return `<img class="bdg" src="/assets/teams/${side.code.toLowerCase()}.svg" alt="" width="100" height="100" decoding="sync" />`;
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
    ? `<div class="sb${v.length > 7 ? " long" : v.length > 5 ? " mid" : ""}"><div>${badge(m.sides[0])}${m.sides[0].name}</div>${num(v, o.fresh)}<div>${badge(m.sides[1])}${m.sides[1].name}</div></div>${m.note ? `<div class="note">${m.note}</div>` : ""}`
    : `<div class="lh">${m.field}</div><div class="lb">${v.map(([who, score = ""], i) => `<div><span>${i + 1}</span>${who}<em>${score}</em></div>`).join("")}</div>`;
  return `<div class="lc"><div class="lt">${clockOf(m, o)}<span class="dim">${ICON[m.sport]}${m.name}${CHEV.up}</span></div>${middle}${log.length ? logRows(m, log, o.fresh) : ""}<div class="acts"><span>${o.pin || "Pin to Lock Screen"}</span>${o.pin ? "" : "<span>Details</span>"}</div></div>`;
};
/** A match on one line: live, or later when it has a time. */
const line = (m, time) => (m.sides
  ? `<div class="rw">${badge(m.sides[0])}<span>${m.sides[0].code}</span>${num(time ? "vs" : m.now)}<span>${m.sides[1].code}</span>${badge(m.sides[1])}${time ? `<span class="clk dim">${time}</span>${CHEV.right}` : clk(m.clock) + CHEV.down}</div>`
  : `<div class="rw"><span>${m.field}</span>${num(`1 ${m.now[0][0]}`)}${clk(m.clock)}</div>`);
const pinned = (m, o = {}) => {
  const v = scoreOf(m, o), log = soFar(m, o), label = (s) => `<span>${o.open ? s.name : s.code}</span>`;
  const head = m.sides ? badge(m.sides[0]) + label(m.sides[0]) + num(v, o.fresh) + label(m.sides[1]) + badge(m.sides[1])
    : `${ICON[m.sport].replace("<svg", '<svg class="bdg"')}<span>${m.field}</span>${num(`1 ${v[0][0]}`, o.fresh)}`;
  return `<div class="cap${o.open ? " open" : ""}"><div class="hd">${head}${clockOf(m, o)}${o.open ? CHEV.up : CHEV.down}</div>${o.open ? `<div class="under">${m.name}</div>${log.length ? logRows(m, log, o.fresh) : ""}` : ""}</div>`;
};
// Other matches to fill a list with: never the same sport, never a person.
const others = (sport) => {
  const ids = SPORTS.filter((x) => x !== sport && MOMENTS[x].s?.every((c) => TEAMS[c])), from = SPORTS.indexOf(sport);
  return (i) => matchOf(ids[(from + i) % ids.length]);
};

/* ── what changes while a picture plays ────────────────────────────────── */
/** Inside the alert under the notch. */
export const dropHtml = (m) => {
  const [at, who, what, name] = m.log.at(-1);
  return `<div>${ICON[m.sport]}<span>${at ? `${at} ` : ""}${what}</span>${name ? `<b>${name}</b>` : ""}${who?.color ? badge(who) : ""}</div><div class="sub">${m.sides ? `${m.sides[0].code} ${m.now} ${m.sides[1].code}` : `${m.field}, ${m.clock.toLowerCase()}`}</div>`;
};
/** The color of whoever the alert is about. */
export const dropColor = (m) => m.log.at(-1)[1]?.color || colorsOf(m)[0];
/** The pinned scores: this match opened up, and another one. */
export const pinsHtml = (m, o = {}) => pinned(m, { ...o, open: true }) + pinned(others(m.sport)(2));
/** The iPhone's list, under the day picker. */
export const listHtml = (m, o = {}) => {
  const other = others(m.sport);
  return `${card(m, o)}<div class="rows">${line(other(0))}${line(other(1))}</div><div class="sh">Later</div><div class="rows">${line(other(3), "19:45")}${line(other(4), "21:00")}</div>`;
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
  const other = others(m.sport);
  return `<div class="ui near" role="img" aria-label="The app's list of today's matches, open under the Mac's menu bar.">${bar(true)}${WINDOWS}<div class="pop"><div class="ph">${DAYS}${GEAR}</div>${card(m, { rows: 2, pin: "Pin to screen" })}<div class="rows">${line(other(0))}${line(other(1))}${line(matchOf("racing"))}</div><div class="sh">Later</div><div class="rows">${line(other(3), "19:45")}</div></div></div>`;
};
/** A pinned score on the Lock Screen. */
export const lock = (m) => `<div class="lockbox"><div class="shell i" role="img" aria-label="An iPhone's Lock Screen with a pinned score: ${say(m)}."><div class="ui lock">${status}<div class="day">Saturday, March 14<b>9:41</b></div><div class="act"><div class="lt"><span class="dim">${ICON[m.sport]}${m.name}</span>${clk(m.clock, m.done)}</div>${m.sides
  ? `<div class="li${m.now.length > 7 ? " long" : ""}"><div>${badge(m.sides[0])}<span>${m.now.length > 7 ? m.sides[0].code : m.sides[0].name}</span></div>${num(m.now)}<div><span>${m.now.length > 7 ? m.sides[1].code : m.sides[1].name}</span>${badge(m.sides[1])}</div></div>`
  : `<div class="li one"><span>${m.field}</span>${num(`1 ${m.now[0][0]}`)}</div>`}</div></div></div></div>`;
