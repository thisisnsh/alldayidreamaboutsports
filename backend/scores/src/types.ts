export type Status =
  | "scheduled" | "live" | "break" | "finished"
  | "postponed" | "cancelled" | "abandoned" | "suspended";

export interface Competitor {
  id: string;
  name: string;
  shortName: string;
  abbreviation: string | null;
  logo: string | null;
  homeAway: "home" | "away" | null;
  /** The players in a tennis doubles pair; otherwise empty. */
  members: string[];
  /** Text, because cricket is "126/7 (18.4/20 ov)" and golf is "-14". Null before the start. */
  score: string | null;
  /** Quarters, innings, sets or rounds, in order. */
  periods: string[];
  shootoutScore: number | null;
  /** Null until the match is finished. */
  winner: boolean | null;
  /** Finishing/leaderboard position for golf and racing. */
  position: number | null;
}

export interface MatchEvent {
  type: "goal" | "penalty" | "own_goal" | "yellow" | "red" | "try" | "conversion" | "penalty_goal" | "drop_goal";
  minute: string;
  /** The side credited: for an own goal, the side that benefits. */
  competitorId: string;
  player: string | null;
  shootout: boolean;
}

export interface Match {
  /** "{sport}:{source id}", stable across fetches. */
  id: string;
  sport: string;
  /** The feed's key: the source numbers teams separately in each. */
  feed: string;
  league: { id: string; name: string };
  /** Tennis only: many tournaments share one tour. */
  tournament: { id: string; name: string } | null;
  /** Tournament, race weekend, fight card or fixture title. */
  event: string;
  /** Round, session, weight class, match number. */
  stage: string | null;
  startsAt: string;
  /** False when the source has only a date, not a real start time. */
  timeConfirmed: boolean;
  status: Status;
  statusText: string;
  /** The source's own status name, e.g. "STATUS_HALFTIME", or for cricket "Stumps". */
  sourceStatus: string | null;
  clock: string | null;
  period: number | null;
  venue: string | null;
  /** How a fight was won, e.g. "KO/TKO". */
  method: string | null;
  competitors: Competitor[];
  /** Football: goals and cards. Rugby: tries, kicks and cards. Others: empty. */
  events: MatchEvent[];
}

export interface Feed {
  /** Also the data file name. */
  key: string;
  sport: string;
  name: string;
  url: string;
  shape: "scoreboard" | "header";
  /** Seconds between fetches while something is in play. */
  liveSeconds: number;
  /** The source returns a whole tournament/weekend whatever the date; keep only that day's part. */
  filterDay?: boolean;
  /** Off unless named in FEEDS: smaller followings, so not worth the requests by default. */
  extra?: boolean;
  /** Days either side of today to keep; 1 unless set. */
  reach?: number;
}
