// How each sport shows up on the site: its address, its name, the word painted on
// its ground, and the color of type set on top of its picture.
const DARK = "#0a0a0a", WHITE = "#ffffff";
const s = (slug, title, word, ink) => ({ slug, title, word, ink });

export default {
  football: s("football", "Football", "Goal", WHITE),
  cricket: s("cricket", "Cricket", "Wicket", DARK),
  tennis: s("tennis", "Tennis", "Set won", DARK),
  basketball: s("basketball", "Basketball", "Overtime", DARK),
  "american-football": s("american-football", "American football", "Touchdown", WHITE),
  racing: s("formula-1", "Formula 1", "New leader", WHITE),
  baseball: s("baseball", "Baseball", "Home run", WHITE),
  hockey: s("ice-hockey", "Ice hockey", "Shootout", DARK),
  "rugby-union": s("rugby-union", "Rugby union", "Try", WHITE),
  golf: s("golf", "Golf", "Winner", DARK),
  mma: s("mma", "MMA", "Result", DARK),
  "rugby-league": s("rugby-league", "Rugby league", "Red card", WHITE),
  "australian-football": s("aussie-rules", "Aussie rules", "First bounce", DARK),
};
