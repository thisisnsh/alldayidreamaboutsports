// Writes the plain pictures as files: /assets/art/<shape>-<sport>.svg, and the
// badges of the made-up teams: /assets/teams/<code>.svg
import look from "./_data/look.js";
import { scene, mark } from "./_lib/art.js";
import { TEAMS, crest } from "./_lib/app.js";

const SHAPES = { wide: [1600, 800], square: [900, 900] };
const files = Object.keys(look).flatMap((sport) => Object.entries(SHAPES).map(([shape, [w, h]]) => ({ name: `art/${shape}-${sport}`, svg: scene(sport, { w, h }) })));
files.push({ name: "logo", svg: mark() }, ...Object.keys(TEAMS).map((code) => ({ name: `teams/${code.toLowerCase()}`, svg: crest(code) })));

export default class {
  data() {
    return { pagination: { data: "files", size: 1, alias: "file" }, files, permalink: ({ file }) => `/assets/${file.name}.svg`, eleventyExcludeFromCollections: true };
  }
  render({ file }) { return file.svg; }
}
