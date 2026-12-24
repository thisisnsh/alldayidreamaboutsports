/**
 * The source numbers teams per league, so NBA team 1 and NFL team 1 both
 * exist. The app needs one number per team across everything, so each separate
 * numbering gets a block. These are saved on people's devices as what they
 * follow: never renumber one.
 */
const BLOCKS: Record<string, number> = {
  football: 1, cricket: 2, tennis: 3,
  "basketball-nba": 4, "basketball-wnba": 5, "basketball-fiba": 6, "basketball-ncaam": 7, "basketball-ncaaw": 8, "basketball-nbl": 9,
  "american-football-nfl": 10, "american-football-ncaa": 11, "american-football-ufl": 12,
  baseball: 13, hockey: 14, "rugby-union": 15, "rugby-league": 16, "australian-football": 17,
  racing: 18, mma: 19, golf: 20, lacrosse: 21,
};
const SIZE = 1_000_000_000;
const LEAGUES = 500 * SIZE;
const TOURNAMENTS = 600 * SIZE;

function make(base: number, sport: string, feed: string, sourceId: string): number {
  const block = BLOCKS[feed] ?? BLOCKS[sport];
  const id = Number(sourceId);
  if (!block || !Number.isInteger(id) || id <= 0 || id >= SIZE) throw new Error(`No app id for ${feed} ${sourceId}`);
  return base + block * SIZE + id;
}

export const teamId = (sport: string, feed: string, id: string): number => make(0, sport, feed, id);
/** Matches are a separate list from teams, so they can share the numbers. */
export const matchId = teamId;
export const leagueId = (sport: string, feed: string, id: string): number => make(LEAGUES, sport, feed, id);
export const tournamentId = (sport: string, feed: string, id: string): number => make(TOURNAMENTS, sport, feed, id);
