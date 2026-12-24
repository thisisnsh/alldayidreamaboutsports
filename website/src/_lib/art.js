// Every picture on the site, drawn flat: one ground, a few shapes from the
// sport's own field, its ball, and the ball's path behind it. No shading.
//
// A scene is written for any width and height, so the wide, square and band
// versions are composed rather than cropped. Pass `colors` to draw a team's.

const INK = "#0b1020", WHITE = "#ffffff";

const hex = (c) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16));
/** `t` of the way from one color to another. */
export const mix = (a, b, t) => {
  const x = hex(a), y = hex(b);
  return "#" + x.map((v, i) => Math.round(v + (y[i] - v) * t).toString(16).padStart(2, "0")).join("");
};
const light = (c) => {
  const [r, g, b] = hex(c).map((v) => ((v /= 255) <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};
/** Black or white, whichever reads better on a color. */
export const inkOn = (c) => ((light(c) + 0.05) / 0.053 > 1.05 / (light(c) + 0.05) ? INK : WHITE);

// ground, second ground, lines, two accents.
export const PALETTE = {
  football: ["#1fa35b", "#1a9450", "#ffffff", "#ffd23f", "#0f7a40"],
  cricket: ["#ffc94d", "#ffbb2b", "#ffffff", "#2b8c5a", "#f6e6c4"],
  tennis: ["#2f66e8", "#2457d3", "#ffffff", "#ff8f6b", "#173fa8"],
  basketball: ["#6b3fe0", "#5c31cf", "#ffb08a", "#ff7a3d", "#4520a8"],
  "american-football": ["#12684a", "#0f5c41", "#ffffff", "#ffb930", "#0a4632"],
  racing: ["#ef3b3a", "#de2b2c", "#ffffff", "#ffd23f", "#0b1020"],
  baseball: ["#ff9c66", "#ff8c50", "#ffffff", "#2f9e6e", "#d9622f"],
  hockey: ["#d5edfb", "#c3e3f7", "#ffffff", "#ef3e4a", "#2b6be4"],
  "rugby-union": ["#0f9488", "#0c857a", "#ffffff", "#ffc94d", "#086459"],
  golf: ["#a9dd6c", "#97d158", "#ffffff", "#ff5a4f", "#4cae5b"],
  mma: ["#20222e", "#2a2d3c", "#ffffff", "#ff4d4d", "#ffc531"],
  "rugby-league": ["#ff6f91", "#fb5a80", "#ffffff", "#7b1e4b", "#ffd166"],
  "australian-football": ["#ffd23f", "#ffc61a", "#ffffff", "#1e4fd0", "#ff8a3d"],
};

const teamPalette = ([first, second_]) => {
  // A white shirt makes no picture, so those teams play on their other color.
  const [a, b] = light(first) > 0.8 && light(second_) < 0.7 ? [second_, first] : [first, second_];
  const line = inkOn(a), near = Math.abs(light(a) - light(b)) < 0.06;
  const second = near ? mix(b, line, 0.35) : b;
  return [a, mix(a, line, 0.08), mix(a, line, 0.88), second, mix(a, light(a) > 0.4 ? INK : light(a) < 0.03 ? WHITE : INK, 0.24)];
};

const f = (n) => +n.toFixed(1);
const circle = (x, y, r, fill, more = "") => `<circle cx="${f(x)}" cy="${f(y)}" r="${f(r)}" fill="${fill}" ${more}/>`;
const ring = (x, y, r, color, w, more = "") => `<circle cx="${f(x)}" cy="${f(y)}" r="${f(r)}" fill="none" stroke="${color}" stroke-width="${f(w)}" ${more}/>`;
const rect = (x, y, w, h, fill, r = 0, more = "") => `<rect x="${f(x)}" y="${f(y)}" width="${f(w)}" height="${f(h)}" rx="${f(r)}" fill="${fill}" ${more}/>`;
const line = (x1, y1, x2, y2, color, w, more = "") => `<path d="M${f(x1)} ${f(y1)}L${f(x2)} ${f(y2)}" stroke="${color}" stroke-width="${f(w)}" stroke-linecap="round" fill="none" ${more}/>`;
const poly = (x, y, r, n, turn = -90) => Array.from({ length: n }, (_, i) => {
  const a = ((turn + (360 / n) * i) * Math.PI) / 180;
  return `${f(x + r * Math.cos(a))},${f(y + r * Math.sin(a))}`;
}).join(" ");
const at = (x, y, turn, inner, scale = 1) => `<g transform="translate(${f(x)} ${f(y)})${turn ? ` rotate(${turn})` : ""}${scale !== 1 ? ` scale(${+scale.toFixed(4)})` : ""}">${inner}</g>`;

/* ── balls: radius 100, middle at 0,0 ──────────────────────────────────── */
// Several pictures can share a page, so each call brings a prefix for its ids.
let prefix = "c", clips = 0;
const clipped = (shape, inner) => {
  const id = `${prefix}${clips++}`;
  return `<clipPath id="${id}">${shape}</clipPath><g clip-path="url(#${id})">${inner}</g>`;
};
const LENS = '<path d="M-150 0C-104 -66 -48 -84 0 -84S104 -66 150 0C104 66 48 84 0 84S-104 66 -150 0Z"/>';
const EGG = '<ellipse rx="136" ry="88"/>';

const BALLS = {
  football: () => clipped('<circle r="100"/>', `${circle(0, 0, 100, WHITE)}<g fill="${INK}" stroke="${INK}" stroke-linejoin="round"><polygon points="${poly(0, 0, 33, 5)}" stroke-width="6"/>${[0, 1, 2, 3, 4].map((i) => {
    const a = ((-90 + 72 * i) * Math.PI) / 180;
    return `<path d="M${f(33 * Math.cos(a))} ${f(33 * Math.sin(a))}L${f(70 * Math.cos(a))} ${f(70 * Math.sin(a))}" stroke-width="8"/><polygon points="${poly(98 * Math.cos(a), 98 * Math.sin(a), 31, 5, 90 + 72 * i)}" stroke-width="6"/>`;
  }).join("")}</g>`),
  basketball: () => clipped('<circle r="100"/>', `${circle(0, 0, 100, "#ff8534")}<g fill="none" stroke="${INK}" stroke-width="9"><path d="M-100 0H100M0 -100V100"/><circle cx="-128" r="86"/><circle cx="128" r="86"/></g>`),
  tennis: () => clipped('<circle r="100"/>', `${circle(0, 0, 100, "#d9f23d")}<g fill="none" stroke="${WHITE}" stroke-width="13"><circle cx="-112" cy="-30" r="86"/><circle cx="112" cy="30" r="86"/></g>`),
  cricket: () => clipped('<circle r="100"/>', `${circle(0, 0, 100, "#d62f37")}<g fill="none" stroke="${WHITE}"><path d="M-15 -100V100M15 -100V100" stroke-width="7"/><path d="M-32 -100V100M32 -100V100" stroke-width="13" stroke-dasharray="8 11"/></g>`),
  baseball: () => clipped('<circle r="100"/>', `${circle(0, 0, 100, WHITE)}<g fill="none" stroke="#e23a3a"><circle cx="-122" r="82" stroke-width="7"/><circle cx="122" r="82" stroke-width="7"/><circle cx="-122" r="82" stroke-width="26" stroke-dasharray="6 14"/><circle cx="122" r="82" stroke-width="26" stroke-dasharray="6 14"/></g>`),
  golf: () => clipped('<circle r="100"/>', `${circle(0, 0, 100, WHITE)}<g fill="#dbe2ee">${[-3, -2, -1, 0, 1, 2, 3].flatMap((r) => [-3, -2, -1, 0, 1, 2, 3].map((c) => `<circle cx="${c * 30 + (r % 2 ? 15 : 0)}" cy="${r * 26}" r="8.5"/>`)).join("")}</g>`),
  hockey: () => `${circle(0, 0, 100, WHITE)}${circle(0, 0, 91, INK)}${ring(0, 0, 64, "#4a5478", 9)}`,
  racing: () => `${circle(0, 0, 100, INK)}${ring(0, 0, 80, "#ffd23f", 11)}${circle(0, 0, 54, "#d5dbe8")}${[0, 72, 144, 216, 288].map((a) => `<rect x="-8" y="-50" width="16" height="38" rx="8" fill="${INK}" transform="rotate(${a})"/>`).join("")}${circle(0, 0, 13, INK)}`,
  "american-football": () => clipped(LENS, `<rect x="-150" y="-90" width="300" height="180" fill="#a9552c"/><path d="M-92 -90V90M92 -90V90" stroke="${WHITE}" stroke-width="17"/><path d="M-44 0H44M-30 -16V16M-10 -16V16M10 -16V16M30 -16V16" stroke="${WHITE}" stroke-width="9" stroke-linecap="round"/>`),
  "rugby-union": () => clipped(EGG, `<rect x="-140" y="-90" width="280" height="180" fill="#fff5dc"/><path d="M-88 -90V90M88 -90V90" stroke="#1f5fd6" stroke-width="26"/><path d="M-140 0H140" stroke="${INK}" stroke-width="7"/>`),
  "rugby-league": () => clipped(EGG, `<rect x="-140" y="-90" width="280" height="180" fill="${WHITE}"/><path d="M-78 -90L-30 0L-78 90M78 -90L30 0L78 90" fill="none" stroke="#16a071" stroke-width="30"/><path d="M-140 0H-46M46 0H140" stroke="${INK}" stroke-width="7"/>`),
  "australian-football": () => clipped(EGG, `<rect x="-140" y="-90" width="280" height="180" fill="#e0312f"/><path d="M-140 0H140" stroke="${INK}" stroke-width="7"/><path d="M-36 -14V14M-12 -14V14M12 -14V14M36 -14V14" stroke="${WHITE}" stroke-width="9" stroke-linecap="round"/>`),
  mma: () => `<polygon points="${poly(0, 0, 104, 8, 22.5)}" fill="#ff4d4d"/><polygon points="${poly(0, 0, 74, 8, 22.5)}" fill="${WHITE}"/><polygon points="${poly(0, 0, 44, 8, 22.5)}" fill="${INK}"/>`,
};
const OVAL = ["american-football", "rugby-union", "rugby-league", "australian-football"];

/** A sport's small sign: its ball on its own ground, in the logo's shape. */
export const sign = (sport, key = `i-${sport}-`) => {
  prefix = key; clips = 0;
  const wide = OVAL.includes(sport);
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="44" height="44" aria-hidden="true"><rect width="100" height="100" rx="28" fill="${PALETTE[sport][0]}"/>${at(50, 50, wide ? -28 : 14, BALLS[sport](), wide ? 0.29 : 0.34)}</svg>`;
};

const COLOR = { cricket: "#d62f37", basketball: "#ff8534", "american-football": "#a9552c", "australian-football": "#e0312f", tennis: "#d9f23d" };
const apart = (a, b) => Math.hypot(...hex(a).map((v, i) => v - hex(b)[i]));
let ground;

/** The ball on its ground, outlined where the two are close in color.
    `data-at` tells hero.js where it is, to move it. */
const place = (sport, x, y, r, turn) => {
  const shape = sport === "american-football" ? LENS : OVAL.includes(sport) ? EGG : '<circle r="100"/>';
  const edge = apart(COLOR[sport] || WHITE, ground) < 130 ? shape.replace("/>", ` fill="none" stroke="${WHITE}" stroke-width="14" stroke-linejoin="round"/>`) : "";
  return `<g class="ball" data-at="${f(x)},${f(y)},${f(r)},${turn}">${at(x, y, turn, edge + BALLS[sport](), r / 100)}</g>`;
};

/* ── scenes ────────────────────────────────────────────────────────────── */
const SCENES = {
  football(W, H, m, [g, g2, l, a, b]) {
    const n = Math.round(W / (m * 0.24)), s = W / n, w = m * 0.014, cx = W * 0.4;
    return Array.from({ length: n }, (_, i) => (i % 2 ? rect(i * s, 0, s, H, g2) : "")).join("")
      + `<g class="lines">${line(cx, -20, cx, H + 20, l, w)}${ring(cx, H / 2, m * 0.36, l, w)}</g>${circle(cx, H / 2, w * 1.6, l)}`
      + circle(W, H, m * 0.42, a)
      + place("football", W * 0.68, H * 0.44, m * 0.25, -14);
  },
  cricket(W, H, m, [g, g2, l, a, b]) {
    const w = m * 0.016, px = W * 0.3;
    return circle(W * 0.1, H * 1.02, m * 0.78, g2) + rect(0, H * 0.78, W, H * 0.3, a)
      + `<g class="lines">${[-1, 0, 1].map((i) => rect(px + i * m * 0.115 - m * 0.028, H * 0.24, m * 0.056, H * 0.62, b === g ? l : b, m * 0.028)).join("")}${rect(px - m * 0.15, H * 0.2, m * 0.14, m * 0.034, l, m * 0.017)}${rect(px + m * 0.01, H * 0.2, m * 0.14, m * 0.034, l, m * 0.017)}</g>`
      + line(W * 0.08, H * 0.88, W * 0.56, H * 0.88, l, w)
      + place("cricket", W * 0.67, H * 0.42, m * 0.23, 28);
  },
  tennis(W, H, m, [g, g2, l, a, b]) {
    const w = m * 0.018;
    return `<g transform="rotate(-14 ${f(W / 2)} ${f(H / 2)})">${rect(-W * 0.2, H * 0.6, W * 1.5, H * 0.9, g2)}<g class="lines">${line(-W * 0.2, H * 0.6, W * 1.3, H * 0.6, l, w)}${line(W * 0.36, H * 0.6, W * 0.36, H * 1.7, l, w)}${line(W * 0.86, -H * 0.6, W * 0.86, H * 1.7, l, w)}</g></g>`
      + circle(0, 0, m * 0.44, a)
      + place("tennis", W * 0.62, H * 0.38, m * 0.23, 24);
  },
  basketball(W, H, m, [g, g2, l, a, b]) {
    const w = m * 0.018, x = W * 0.2;
    return [0.95, 0.72, 0.49].map((r, i) => circle(x, H, m * r, [b, g2, a][i])).join("")
      + `<g class="lines">${ring(x, H, m * 0.83, l, w)}${line(W * 0.8, -20, W * 0.8, H + 20, l, w)}${ring(W * 0.8, H * 0.5, m * 0.3, l, w)}</g>`
      + place("basketball", W * 0.62, H * 0.4, m * 0.26, -18);
  },
  "american-football"(W, H, m, [g, g2, l, a, b]) {
    const w = m * 0.014, gap = m * 0.3, out = [];
    for (let i = -2, x = -gap; x < W + H * 0.4; i++, x += gap) {
      if (i % 2) out.push(`<path d="M${f(x)} ${H}L${f(x + H * 0.3)} 0H${f(x + H * 0.3 + gap)}L${f(x + gap)} ${H}Z" fill="${g2}"/>`);
      out.push(line(x, H + 10, x + H * 0.3, -10, l, w));
      for (const y of [0.36, 0.64]) for (const k of [1, 2, 3]) out.push(line(x + H * 0.3 * (1 - y) + (gap / 4) * k - 6, H * y + 14, x + H * 0.3 * (1 - y) + (gap / 4) * k + 3, H * y - 14, l, w * 0.7));
    }
    return `<g class="lines">${out.join("")}</g>` + circle(W * 0.06, 0, m * 0.4, a)
      + place("american-football", W * 0.6, H * 0.46, m * 0.24, -24);
  },
  racing(W, H, m, [g, g2, l, a, b]) {
    const road = `M${f(-W * 0.05)} ${f(H * 0.9)}C${f(W * 0.3)} ${f(H * 0.95)} ${f(W * 0.24)} ${f(H * 0.2)} ${f(W * 0.5)} ${f(H * 0.22)}S${f(W * 0.62)} ${f(H * 0.86)} ${f(W * 0.82)} ${f(H * 0.8)}S${f(W * 0.92)} ${f(H * 0.1)} ${f(W * 1.06)} ${f(H * 0.06)}`;
    const dark = b === g ? INK : light(g) < 0.05 ? mix(g, WHITE, 0.28) : INK, q = m * 0.07;
    const flag = Array.from({ length: 24 }, (_, i) => ((i + Math.floor(i / 6)) % 2 ? "" : rect((i % 6) * q, Math.floor(i / 6) * q, q, q, dark))).join("");
    return circle(W * 0.86, H * 1.0, m * 0.5, a) + rect(0, 0, q * 6, q * 4, l) + flag
      + `<path d="${road}" fill="none" stroke="${l}" stroke-width="${f(m * 0.3)}"/><path d="${road}" fill="none" stroke="${a}" stroke-width="${f(m * 0.3)}" stroke-dasharray="${f(m * 0.07)} ${f(m * 0.07)}"/><path d="${road}" fill="none" stroke="${dark}" stroke-width="${f(m * 0.24)}"/><path class="dash" d="${road}" fill="none" stroke="${l}" stroke-width="${f(m * 0.014)}" stroke-dasharray="${f(m * 0.08)} ${f(m * 0.06)}" stroke-linecap="round"/>`
      + place("racing", W * 0.62, H * 0.46, m * 0.24, 20);
  },
  baseball(W, H, m, [g, g2, l, a, b]) {
    const x = W * 0.3, y = H * 0.56, s = m * 0.52, w = m * 0.016, base = (bx, by) => `<rect x="${f(bx - m * 0.04)}" y="${f(by - m * 0.04)}" width="${f(m * 0.08)}" height="${f(m * 0.08)}" rx="${f(m * 0.01)}" fill="${l}" transform="rotate(45 ${f(bx)} ${f(by)})"/>`;
    return circle(x, y + s, m * 1.42, a) + circle(x, y + s * 0.9, m * 0.98, g2)
      + `<polygon points="${poly(x, y, s * 0.78, 4)}" fill="${a}"/>${circle(x, y, m * 0.09, g2)}`
      + `<g class="lines">${line(x, y + s * 0.95, x + W, y + s * 0.95 - W, l, w)}${line(x, y + s * 0.95, x - W, y + s * 0.95 - W, l, w)}</g>`
      + base(x, y - s * 0.86) + base(x + s * 0.86, y) + base(x - s * 0.86, y)
      + place("baseball", W * 0.69, H * 0.4, m * 0.24, -20);
  },
  hockey(W, H, m, [g, g2, l, a, b]) {
    const w = m * 0.05, face = (x, y) => ring(x, y, m * 0.24, a, m * 0.016) + circle(x, y, m * 0.03, a);
    return rect(W * 0.72, 0, W * 0.28, H, g2) + `<g class="lines">${rect(W * 0.14, 0, w, H, b)}${rect(W * 0.72, 0, w, H, b)}${rect(W * 0.43 - w / 2, 0, w, H, a)}</g>`
      + ring(W * 0.43, H / 2, m * 0.3, b, m * 0.016) + face(W * 0.9, H * 0.2) + face(W * 0.02, H * 0.84)
      + place("hockey", W * 0.62, H * 0.6, m * 0.2, 0);
  },
  "rugby-union"(W, H, m, [g, g2, l, a, b]) {
    const w = m * 0.036, x = W * 0.3;
    return circle(W * 0.3, H * 0.52, m * 0.44, a) + `<path d="M0 ${f(H * 0.8)}Q${f(W * 0.4)} ${f(H * 0.66)} ${W} ${f(H * 0.84)}V${H}H0Z" fill="${b}"/>`
      + `<g class="lines">${line(x - m * 0.19, H * 0.07, x - m * 0.19, H * 0.83, l, w)}${line(x + m * 0.19, H * 0.07, x + m * 0.19, H * 0.83, l, w)}${line(x - m * 0.19, H * 0.5, x + m * 0.19, H * 0.5, l, w)}</g>`
      + place("rugby-union", W * 0.67, H * 0.36, m * 0.24, -32);
  },
  golf(W, H, m, [g, g2, l, a, b]) {
    const x = W * 0.32, y = H * 0.62;
    return `<path d="M0 ${f(H * 0.5)}C${f(W * 0.2)} ${f(H * 0.3)} ${f(W * 0.4)} ${f(H * 0.42)} ${f(W * 0.6)} ${f(H * 0.56)}S${f(W * 0.9)} ${f(H * 0.76)} ${W} ${f(H * 0.6)}V${H}H0Z" fill="${b}"/>`
      + `<ellipse cx="${f(x)}" cy="${f(y + m * 0.1)}" rx="${f(m * 0.52)}" ry="${f(m * 0.2)}" fill="${g2}"/><ellipse cx="${f(W * 0.86)}" cy="${f(H * 0.92)}" rx="${f(m * 0.42)}" ry="${f(m * 0.14)}" fill="#fbe7b5"/>`
      + `<ellipse cx="${f(x)}" cy="${f(y + m * 0.1)}" rx="${f(m * 0.045)}" ry="${f(m * 0.018)}" fill="${INK}"/><g class="lines">${line(x, y + m * 0.1, x, H * 0.12, l, m * 0.018)}<path d="M${f(x)} ${f(H * 0.12)}L${f(x + m * 0.27)} ${f(H * 0.12 + m * 0.09)}L${f(x)} ${f(H * 0.12 + m * 0.18)}Z" fill="${a}" stroke="${a}" stroke-width="${f(m * 0.012)}" stroke-linejoin="round"/></g>`
      + place("golf", W * 0.68, H * 0.38, m * 0.21, 0);
  },
  mma(W, H, m, [g, g2, l, a, b]) {
    const oct = (x, y, r, fill) => `<polygon points="${poly(x, y, r, 8, 22.5)}" fill="${fill}"/>`, x = W * 0.64, y = H * 0.5;
    return oct(W * 0.12, H * 0.14, m * 0.62, g2) + oct(W * 0.12, H * 0.14, m * 0.36, b)
      + `<g class="rings" data-at="${f(x)},${f(y)},${f(m * 0.3)},0">${[[0.86, a], [0.72, g], [0.6, l], [0.48, g], [0.37, b], [0.25, a], [0.13, g]].map(([r, c], i) => `<g class="ring">${oct(x, y, m * r * 0.66, c)}</g>`).join("")}</g>`;
  },
  "rugby-league"(W, H, m, [g, g2, l, a, b]) {
    const x = W * 0.36, v = (y, w, c) => `<path d="M${f(x - W)} ${f(y - W * 0.62)}L${f(x)} ${f(y)}L${f(x + W)} ${f(y - W * 0.62)}" fill="none" stroke="${c}" stroke-width="${f(w)}" stroke-linejoin="miter"/>`;
    return `<g class="lines">${v(H * 0.36, m * 0.17, g2)}${v(H * 0.62, m * 0.17, a)}${v(H * 0.88, m * 0.17, b)}${v(H * 1.14, m * 0.17, a)}</g>`
      + place("rugby-league", W * 0.64, H * 0.4, m * 0.24, 22);
  },
  "australian-football"(W, H, m, [g, g2, l, a, b]) {
    const w = m * 0.034, x = W * 0.3, d = m * 0.17;
    return `<ellipse cx="${f(x)}" cy="${f(H * 1.02)}" rx="${f(m * 1.2)}" ry="${f(m * 0.62)}" fill="${b}"/><ellipse cx="${f(x)}" cy="${f(H * 1.06)}" rx="${f(m * 0.92)}" ry="${f(m * 0.44)}" fill="${a}"/>`
      + `<g class="lines">${[[-1.5, 0.34], [-0.5, 0.07], [0.5, 0.07], [1.5, 0.34]].map(([k, top]) => line(x + k * d, H * top, x + k * d, H * 0.84, l, w)).join("")}</g>`
      + place("australian-football", W * 0.67, H * 0.42, m * 0.24, -40);
  },
};

/** A sport's picture as an SVG. */
export function scene(sport, { w = 1600, h = 800, colors, title, key = "s" } = {}) {
  prefix = key; clips = 0;
  const palette = colors ? teamPalette(colors) : PALETTE[sport];
  ground = palette[0];
  return `<svg class="scene" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" width="${w}" height="${h}" preserveAspectRatio="xMidYMid slice" ${title ? `role="img" aria-label="${title}"` : 'aria-hidden="true"'}><rect width="${w}" height="${h}" fill="${palette[0]}"/>${SCENES[sport](w, h, Math.min(w, h), palette)}</svg>`;
}

/* ── the logo ──────────────────────────────────────────────────────────── */
// Four balls on a rounded square, in the curl of a shell: each one smaller and
// tucked against the one before it. Tiny sizes drop the seams.
const SHELL = [["basketball", 61.5, 61.5, 30.5, 16, "#ff8534"], ["football", 31.5, 64, 23.5, -8, WHITE], ["tennis", 29.5, 34.5, 18.5, 30, "#d9f23d"], ["cricket", 53.5, 24, 14, 24, "#d62f37"]];
export function mark({ ground = "#1f62e0", size = 100, radius = 23, simple = false, gap = simple ? 4 : 2.6 } = {}) {
  prefix = "m"; clips = 0;
  const balls = SHELL.map(([sport, x, y, r, turn, color]) => circle(x, y, r + gap, ground) + (simple ? circle(x, y, r + 1, color) + (sport === "football" ? `<polygon points="${poly(x, y, 11, 5)}" fill="${INK}"/>` : "") : at(x, y, turn, BALLS[sport](), r / 100))).join("");
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="${size}" height="${size}"><rect width="100" height="100" rx="${radius}" fill="${ground}"/>${balls}</svg>`;
}
