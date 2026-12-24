/**
 * What the app is told about each sport: its name, icon, and every kind of
 * moment it can alert on. The app has none of this built in, so a new sport or
 * event type is a change here only.
 */
export interface EventType {
  type: string;
  label: string;
  /** An SF Symbol name. */
  icon: string;
  color: "primary" | "green" | "red" | "yellow" | "purple" | "orange" | "blue";
  /** 1: the big moments. 2: key moments. 3: everything else. Drives the app's alert presets. */
  level: 1 | 2 | 3;
  /** Confetti when it goes a followed side's way. */
  celebrate: boolean;
  /** Listed in a match's history, not only alerted. */
  history: boolean;
}

export interface Sport {
  id: string;
  name: string;
  icon: string;
  /** What people pick: "teams", "players" or "events". Wording only. */
  follow: "teams" | "players" | "events";
  /** Seconds between the app's reads while something is on. */
  poll: number;
  /** Matches can run over several days. */
  multiDay: boolean;
  events: EventType[];
}

type Extra = { celebrate?: true; history?: false };
const event = (type: string, label: string, icon: string, color: EventType["color"], level: EventType["level"], extra: Extra = {}): EventType =>
  ({ type, label, icon, color, level, celebrate: extra.celebrate ?? false, history: extra.history ?? true });

const start = (label: string) => event("start", label, "play.circle.fill", "green", 2, { history: false });
const end = (label: string, celebrate = true) => event("end", label, "flag.fill", "green", 1, { ...(celebrate ? { celebrate: true as const } : {}), history: false });
const half = event("half", "Half-time", "pause.circle.fill", "primary", 2);
const period = (label: string) => event("period", label, "timer", "primary", 3);
const overtime = (label = "Overtime") => event("overtime", label, "clock.fill", "orange", 2);
const clutch = event("clutch", "Close finish", "flame.fill", "orange", 2, { history: false });
const update = event("update", "Delays and postponements", "exclamationmark.triangle.fill", "yellow", 2);
const undone = (label: string) => event("undone", label, "xmark.circle.fill", "red", 1, { history: false });
const yellow = event("yellow", "Yellow card", "rectangle.portrait.fill", "yellow", 3);
const red = event("red", "Red card", "rectangle.portrait.fill", "red", 2);
const goal = { celebrate: true } as const;

const rugby = (icon: string): EventType[] => [
  start("Kick-off"), event("try", "Try", icon, "primary", 1, goal), event("kick", "Penalty and drop goals", "target", "primary", 2),
  event("conversion", "Conversion", "checkmark.circle.fill", "primary", 3), yellow, red, half, overtime("Extra time"), end("Full-time"), update,
];

export const SPORTS: Sport[] = [
  { id: "football", name: "Football", icon: "soccerball", follow: "teams", poll: 10, multiDay: false, events: [
    start("Kick-off"), event("goal", "Goal", "soccerball", "primary", 1, goal), undone("Goal disallowed"),
    event("var", "VAR decisions", "video.fill", "primary", 2), yellow, red,
    event("sub", "Substitution", "arrow.left.arrow.right", "primary", 3),
    event("half", "Half-time", "pause.circle.fill", "primary", 2, { history: false }),
    event("overtime", "Extra time", "clock.fill", "orange", 2, { history: false }),
    event("shootout", "Penalty shootout", "target", "purple", 2, { history: false }),
    event("kick", "Shootout penalties", "target", "primary", 2),
    // The goals already celebrated; the win would only repeat them.
    end("Full-time", false), update,
  ] },
  { id: "cricket", name: "Cricket", icon: "cricket.ball.fill", follow: "teams", poll: 10, multiDay: true, events: [
    start("Match starts"), event("wicket", "Wicket", "cricket.ball.fill", "red", 1), event("innings", "End of innings", "arrow.up.arrow.down", "primary", 2),
    event("fifty", "Fifty", "star.fill", "yellow", 2), event("hundred", "Hundred", "star.fill", "yellow", 1, goal),
    event("break", "Breaks and stumps", "pause.circle.fill", "primary", 3, { history: false }), end("Result"), update,
  ] },
  { id: "tennis", name: "Tennis", icon: "tennisball.fill", follow: "players", poll: 10, multiDay: false, events: [
    start("Match starts"), event("set", "Set won", "tennisball.fill", "green", 1), event("tiebreak", "Tiebreak", "flame.fill", "orange", 2, { history: false }),
    end("Match result"), update,
  ] },
  { id: "basketball", name: "Basketball", icon: "basketball.fill", follow: "teams", poll: 10, multiDay: false, events: [
    start("Tip-off"), period("End of quarter"), half, clutch, overtime(), end("Final score"), update,
  ] },
  { id: "american-football", name: "American Football", icon: "football.fill", follow: "teams", poll: 10, multiDay: false, events: [
    start("Kickoff"), event("touchdown", "Touchdown", "football.fill", "primary", 1, goal), event("fieldgoal", "Field goal", "target", "primary", 1),
    event("safety", "Safety", "shield.fill", "primary", 1), undone("Score overturned"), period("End of quarter"), half, clutch, overtime(), end("Final score"), update,
  ] },
  { id: "baseball", name: "Baseball", icon: "baseball.fill", follow: "teams", poll: 10, multiDay: false, events: [
    start("First pitch"), event("homerun", "Home run", "star.fill", "yellow", 1, goal), event("run", "Runs scored", "baseball.fill", "primary", 1),
    undone("Run overturned"), overtime("Extra innings"), end("Final score"), update,
  ] },
  { id: "hockey", name: "Ice Hockey", icon: "hockey.puck.fill", follow: "teams", poll: 10, multiDay: false, events: [
    start("Face-off"), event("goal", "Goal", "hockey.puck.fill", "primary", 1, goal), undone("Goal overturned"),
    period("End of period"), overtime("Overtime and shootout"), end("Final score"), update,
  ] },
  { id: "rugby-union", name: "Rugby Union", icon: "figure.rugby", follow: "teams", poll: 10, multiDay: false, events: rugby("figure.rugby") },
  { id: "rugby-league", name: "Rugby League", icon: "figure.rugby", follow: "teams", poll: 10, multiDay: false, events: rugby("figure.rugby") },
  { id: "australian-football", name: "Aussie Rules", icon: "figure.australian.football", follow: "teams", poll: 10, multiDay: false, events: [
    start("First bounce"), period("End of quarter"), half, overtime("Extra time"), end("Final score"), update,
  ] },
  { id: "racing", name: "Formula 1", icon: "flag.checkered", follow: "events", poll: 15, multiDay: false, events: [
    start("Race and qualifying start"), event("lead", "New leader", "arrow.up.arrow.down", "primary", 2),
    event("practice", "Practice sessions", "stopwatch.fill", "primary", 3, { history: false }), end("Race and qualifying result", false), update,
  ] },
  { id: "mma", name: "MMA", icon: "figure.boxing", follow: "events", poll: 15, multiDay: false, events: [
    start("Fight starts"), period("End of round"), end("Fight result", false), update,
  ] },
  { id: "golf", name: "Golf", icon: "figure.golf", follow: "events", poll: 60, multiDay: true, events: [
    start("Tournament starts"), event("lead", "New leader", "arrow.up.arrow.down", "primary", 3), event("round", "End of round", "flag.fill", "primary", 2),
    end("Winner", false), update,
  ] },
];

export const sportById = new Map(SPORTS.map((s) => [s.id, s]));
