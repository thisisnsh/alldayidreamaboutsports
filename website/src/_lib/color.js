// The two colors a team's pitch is painted in. Every color is "#rrggbb".
const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
const hex = (c) => "#" + c.map((x) => Math.round(Math.min(255, Math.max(0, x))).toString(16).padStart(2, "0")).join("");
const mix = (a, b, share) => { const x = rgb(a), y = rgb(b); return hex(x.map((v, i) => v + (y[i] - v) * share)); };

const SLATE = ["#5a6478", "#23283a"];

/** India plays in orange in every sport, as in the app (BadgeTint.swift): the
    national side and its women's, A and youth teams, not Indiana. */
const ORANGE = "#ff8a1f";
export const known = (name) => (/^India( (Women|Men|A|Under-\d+s?|U-?\d+s?))*$/.test(name || "") ? ORANGE : null);

/** The two colors of a team: chosen by hand, else read from the badge, else slate. */
export function teamColors(team, tints) {
  const own = known(team.name);
  if (own) return [own, own];
  if (team.colors) return team.colors;
  const tint = tints?.[team.slug];
  return tint ? [tint, mix(tint, "#0a0f1e", 0.55)] : SLATE;
}

const spread = (c) => { const v = rgb(c), top = Math.max(...v); return top ? (top - Math.min(...v)) / top : 0; };
/** As the app does it (BadgeTint.swift): navy and maroon vanish on a dark page,
    so bring them up without changing their hue. */
const lift = (c) => { const v = rgb(c), top = Math.max(...v); return top && top < 179 ? hex(v.map((x) => (x * 179) / top)) : c; };
/** The two colors that glow behind a team's page. White, black and grey don't
    glow, so the other color takes their side. */
export function glow([a, b]) {
  const bright = [a, b].filter((c) => spread(c) > 0.25).map(lift);
  return bright.length ? [bright[0], bright.at(-1)] : [lift(SLATE[0]), lift(SLATE[0])];
}
/** How far apart two colors are, 0 to 441. */
export const apart = (a, b) => Math.hypot(...rgb(a).map((v, i) => v - rgb(b)[i]));
