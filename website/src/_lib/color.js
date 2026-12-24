// The two colors a team's pitch is painted in. Every color is "#rrggbb".
const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
const hex = (c) => "#" + c.map((x) => Math.round(Math.min(255, Math.max(0, x))).toString(16).padStart(2, "0")).join("");
const mix = (a, b, share) => { const x = rgb(a), y = rgb(b); return hex(x.map((v, i) => v + (y[i] - v) * share)); };

const SLATE = ["#5a6478", "#23283a"];

/** The two colors of a team: chosen by hand, else read from the badge, else slate. */
export function teamColors(team, tints) {
  if (team.colors) return team.colors;
  const tint = tints?.[team.slug];
  return tint ? [tint, mix(tint, "#0a0f1e", 0.55)] : SLATE;
}
