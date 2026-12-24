// Stretches a name across a picture, the way a club paints its name on the grass.
// The type has a width axis, so a short name gets wide letters and a long one
// narrow letters. widths.json is how wide each capital is at five settings.
import widths from "./widths.json" with { type: "json" };

const STEPS = Object.keys(widths).map(Number).sort((a, b) => a - b);
const TRACK = 0.02, CAPS = 0.7;
const plain = (s) => String(s).normalize("NFD").replace(/[\u0300-\u036f]/g, "").toUpperCase();
const measure = (text, step) => [...text].reduce((sum, c) => sum + (widths[step][c] ?? widths[step].O) + TRACK, 0);

/** Size (in hundredths of the picture's width) and stretch that make `text` fill `across` by `tall`. */
function set(text, across, tall) {
  const most = tall / CAPS, want = across / most;
  let stretch = STEPS.at(-1);
  for (let i = 0; i < STEPS.length; i++) {
    const w = measure(text, STEPS[i]);
    if (w < want) continue;
    if (i === 0) { stretch = STEPS[0]; break; }
    const before = measure(text, STEPS[i - 1]);
    stretch = STEPS[i - 1] + ((want - before) / (w - before)) * (STEPS[i] - STEPS[i - 1]);
    break;
  }
  const wide = stretch === STEPS[0] ? measure(text, STEPS[0]) : want;
  return { size: +Math.min(most, across / wide).toFixed(2), stretch: Math.round(stretch) };
}

/** Lines of `name`, each with a setting for wide screens and one for phones. */
export function fit(name) {
  const words = plain(name).split(" ");
  let lines = [words.join(" ")];
  if (lines[0].length > 9 && words.length > 1) {
    // Break where the two halves come out closest in length.
    let best = 1;
    const off = (i) => Math.abs(words.slice(0, i).join(" ").length - words.slice(i).join(" ").length);
    for (let i = 2; i < words.length; i++) if (off(i) < off(best)) best = i;
    lines = [words.slice(0, best).join(" "), words.slice(best).join(" ")];
  }
  const n = lines.length;
  return lines.map((text) => {
    const wide = set(text, 91, (n > 1 ? 28 : 23) / n), phone = set(text, 90, (n > 1 ? 46 : 30) / n);
    return { text, style: `--w:${wide.size};--ws:${wide.stretch}%;--p:${phone.size};--ps:${phone.stretch}%` };
  });
}
