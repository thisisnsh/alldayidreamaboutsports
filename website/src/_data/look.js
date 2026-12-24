// How each sport shows up on the site: its address, its name, and one moment of
// it for the pictures of the app. Reds and Blues are made up.
//   alert   what drops from the notch: the moment, then the line under it
//   pin     a pinned score: left, middle, right, clock
const s = (slug, title, alert, pin) => ({ slug, title, alert, pin });

export default {
  football: s("football", "Football", ["Goal", "Reds 2 – 1 Blues"], ["Reds", "2 – 1", "Blues", "67′"]),
  cricket: s("cricket", "Cricket", ["Wicket", "Reds 184/6 after 17.2 overs"], ["Reds", "184/6", "Blues", "17.2 ov"]),
  tennis: s("tennis", "Tennis", ["Set won", "Reds 6–4, 3–2 Blues"], ["Reds", "6–4 3–2", "Blues", "Set 2"]),
  basketball: s("basketball", "Basketball", ["Close finish", "Reds 98 – 96 Blues"], ["Reds", "98 – 96", "Blues", "Q4 1:52"]),
  "american-football": s("american-football", "American football", ["Touchdown", "Reds 21 – 17 Blues"], ["Reds", "21 – 17", "Blues", "Q3 8:20"]),
  racing: s("formula-1", "Formula 1", ["New leader", "Reds, lap 31 of 57"], ["1 Reds", "+1.4", "2 Blues", "Lap 31"]),
  baseball: s("baseball", "Baseball", ["Home run", "Reds 5 – 3 Blues"], ["Reds", "5 – 3", "Blues", "7th"]),
  hockey: s("ice-hockey", "Ice hockey", ["Goal", "Reds 3 – 2 Blues"], ["Reds", "3 – 2", "Blues", "3rd 4:10"]),
  "rugby-union": s("rugby-union", "Rugby union", ["Try", "Reds 19 – 14 Blues"], ["Reds", "19 – 14", "Blues", "61′"]),
  golf: s("golf", "Golf", ["End of round", "Reds lead on −9"], ["1 Reds", "−9", "2 Blues", "R3"]),
  mma: s("mma", "MMA", ["Fight result", "Reds win in round 2"], ["Reds", "v", "Blues", "R2"]),
  "rugby-league": s("rugby-league", "Rugby league", ["Try", "Reds 16 – 12 Blues"], ["Reds", "16 – 12", "Blues", "54′"]),
  "australian-football": s("aussie-rules", "Aussie rules", ["Half-time", "Reds 45 – 41 Blues"], ["Reds", "45 – 41", "Blues", "HT"]),
};
