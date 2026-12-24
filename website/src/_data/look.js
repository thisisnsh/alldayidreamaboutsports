// How each sport shows up on the site: its address and its name. The match in
// its pictures is in _lib/app.js.
const s = (slug, title) => ({ slug, title });

export default {
  football: s("football", "Football"),
  cricket: s("cricket", "Cricket"),
  tennis: s("tennis", "Tennis"),
  basketball: s("basketball", "Basketball"),
  "american-football": s("american-football", "American football"),
  racing: s("motorsport", "Motorsport"),
  baseball: s("baseball", "Baseball"),
  hockey: s("ice-hockey", "Ice hockey"),
  "rugby-union": s("rugby-union", "Rugby union"),
  golf: s("golf", "Golf"),
  mma: s("mma", "MMA"),
  "rugby-league": s("rugby-league", "Rugby league"),
  "australian-football": s("aussie-rules", "Aussie rules"),
};
