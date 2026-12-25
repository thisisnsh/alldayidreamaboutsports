// The teams that play in the picture on the home page, for hero.js: /sides.js
import { allGames } from "./_lib/sides.js";
export default class {
  data() { return { permalink: "/sides.js", eleventyExcludeFromCollections: true }; }
  render() { return `export default ${JSON.stringify(allGames())};\n`; }
}
