import type { Competitor, Match } from "../types.ts";
import type { Details, Play } from "./details.ts";
import { parseMinute } from "./football-details.ts";
import { END, type Fact, type Memo } from "./moments.ts";
import { sportById } from "./sports.ts";

/** How long the score may run ahead of who scored before the app is told without a name. */
const NAME_WAIT_MS = 25_000;
const LEAD_HOLDS_MS: Record<string, number> = { racing: 60_000, golf: 5 * 60_000 };

export const inPlay = (m: Match) => m.status === "live" || m.status === "break" || m.status === "suspended";
const over = (m: Match) => m.status === "finished";
const num = (c: Competitor | undefined): number => Number(c?.score ?? 0) || 0;

/** Periods of normal time. */
export function regulation(match: Match): number {
  if (match.feed === "basketball-ncaam") return 2;
  return { football: 2, "rugby-union": 2, "rugby-league": 2, hockey: 3, baseball: 9 }[match.sport] ?? 4;
}

export function periodName(match: Match, period: number): string {
  const normal = regulation(match);
  if (period > normal) return period - normal === 1 ? "OT" : `${period - normal}OT`;
  if (match.sport === "hockey") return `P${period}`;
  if (normal === 2) return period === 1 ? "1st half" : "2nd half";
  return `Q${period}`;
}

/** "4:12" → 252, "42.1" → 42. */
export function seconds(clock: string | null): number | null {
  const found = /^(?:(\d+):)?(\d+)(?:\.\d+)?$/.exec(clock?.trim() ?? "");
  return found ? Number(found[1] ?? 0) * 60 + Number(found[2]) : null;
}

const minuteText = (raw: string) => raw.replaceAll("'", "").trim() ? `${raw.replaceAll("'", "").trim()}′` : null;
const ordinal = (n: number) => `${n}${["th", "st", "nd", "rd"][n % 100 > 10 && n % 100 < 14 ? 0 : n % 10] ?? "th"}`;
const joined = (scores: Array<number | string>) => scores.join("–");

/** Everything that has happened in a match, in order, as far as today's data shows. */
export function facts(match: Match, details: Details | null, memo: Memo, now = Date.now(), catchingUp = false): Fact[] {
  const sport = sportById.get(match.sport);
  if (!sport) return [];
  const label = (type: string) => sport.events.find((e) => e.type === type)?.label ?? type;
  const list: Fact[] = [];
  const practice = match.sport === "racing" && /^FP/i.test(match.stage ?? "");
  const [home, away] = match.competitors;
  const versus = match.sport !== "racing" && match.sport !== "golf";

  if (match.status === "postponed" || match.status === "cancelled" || match.status === "abandoned" || match.status === "suspended") {
    const title = match.status === "abandoned" && /no result/i.test(`${match.sourceStatus} ${match.statusText}`) ? "No result"
      : match.status === "suspended" && /delay/i.test(`${match.sourceStatus} ${match.statusText}`) ? "Delayed" : match.status[0]!.toUpperCase() + match.status.slice(1);
    list.push({ key: `update:${title.toLowerCase()}`, type: "update", title, detail: match.sport === "cricket" && match.status !== "postponed" ? match.statusText : null });
  }
  if (!inPlay(match) && !over(match)) return list;
  // Whatever was scored before we were watching is not news, named or not.
  if (catchingUp) for (const side of [0, 1]) { memo[`base${side}`] = num(match.competitors[side]); delete memo[`wait${side}`]; }
  // A tennis walkover was never played.
  const walkover = /walkover/i.test(match.statusText);
  if (!walkover) list.push({ key: "start", type: practice ? "practice" : "start", title: match.sport === "racing" ? `${session(match)} under way` : label("start"), order: 0 });

  switch (match.sport) {
    case "football": list.push(...football(match, details, memo, now)); break;
    case "rugby-union": case "rugby-league": list.push(...rugby(match)); break;
    case "basketball": case "australian-football": list.push(...periods(match)); break;
    case "american-football": case "hockey": case "baseball":
      list.push(...plays(match, details?.plays ?? null, memo, now), ...periods(match)); break;
    case "cricket": list.push(...cricket(match, details, now)); break;
    case "tennis": list.push(...tennis(match)); break;
    case "racing": case "golf": list.push(...field(match, practice, memo, now)); break;
    case "mma": {
      const done = (match.period ?? 1) - (match.status === "break" ? 0 : 1);
      for (let n = 1; n <= done; n++) list.push({ key: `period:${n}`, type: "period", title: `End of round ${n}`, order: n * 10 });
    }
  }

  if (over(match)) {
    const best = versus ? match.competitors.findIndex((c) => c.winner) : match.competitors.findIndex((c) => c.position === 1);
    const winner = best >= 0 ? match.competitors[best]! : null;
    const end: Fact = { key: "end", type: practice ? "practice" : "end", title: label("end"), side: versus && winner ? best : null, order: END, detail: null, score: null };
    if (match.sport === "football") {
      end.title = (match.period ?? 2) >= 5 ? "Full-time, after penalties" : (match.period ?? 2) >= 3 ? "Full-time, after extra time" : "Full-time";
    }
    if (match.sport === "racing") {
      end.title = `${session(match)} result`;
      end.detail = podium(match);
    } else if (match.sport === "golf") {
      end.detail = winner ? `${winner.name} wins at ${winner.score}` : null;
    } else if (match.sport === "mma") {
      end.detail = [winner ? `${winner.shortName} wins` : "No winner", match.method, match.method && match.period ? `Round ${match.period}` : null].filter(Boolean).join(" · ");
    } else if (match.sport === "cricket") {
      end.detail = match.statusText;
    } else if (match.sport === "tennis") {
      end.detail = [winner ? `${winner.shortName} wins` : null, setScores(match, best), /retired|walkover/i.exec(match.statusText)?.[0]].filter(Boolean).join(" · ");
    } else {
      end.detail = winner ? `${winner.shortName} win` : "Draw";
      if (home?.shootoutScore != null && away?.shootoutScore != null) end.detail += ` ${joined([home.shootoutScore, away.shootoutScore])} on penalties`;
      end.score = joined([num(home), num(away)]);
    }
    list.push(end);
  }
  return list;
}

const session = (match: Match) => /^fp/i.test(match.stage ?? "") ? "Practice" : /^qual|^sq|^ss/i.test(match.stage ?? "") ? "Qualifying" : /^sr|sprint/i.test(match.stage ?? "") ? "Sprint" : "Race";

function football(match: Match, details: Details | null, memo: Memo, now: number): Fact[] {
  const list: Fact[] = [];
  const period = match.period ?? 1;
  const order = (minute: string) => {
    const t = parseMinute(minute);
    return (t.minute ?? 0) + (t.extra ?? 0) / 100;
  };
  const count: Record<string, number> = {};
  const nth = (key: string) => `${key}:${count[key] = (count[key] ?? 0) + 1}`;
  const goals = [0, 0];
  // The last events read in the match's own order, so each goal's running score adds up.
  const events = match.events.map((e, i) => ({ e, i })).sort((a, b) => order(a.e.minute) - order(b.e.minute) || a.i - b.i);
  for (const { e } of events) {
    const side = match.competitors.findIndex((c) => c.id === e.competitorId);
    if (side < 0) continue;
    const at = minuteText(e.minute);
    if (e.shootout) {
      if (e.type === "penalty" || e.type === "goal") list.push({ key: nth(`kick:${side}`), type: "kick", title: "Penalty scored", detail: e.player, side, order: 121 + (count["kicks"] = (count["kicks"] ?? 0) + 1) / 100 });
    } else if (e.type === "yellow" || e.type === "red") {
      list.push({ key: nth(`${e.type}:${side}`), type: e.type, title: e.type === "red" ? "Red card" : "Yellow card", detail: e.player, side, at, order: order(e.minute) });
    } else {
      const n = ++goals[side]!;
      list.push({ key: `goal:${side}:${n}`, type: "goal", title: e.type === "own_goal" ? "Own goal" : e.type === "penalty" ? "Penalty goal" : "Goal",
        detail: e.player, side, at, score: joined(goals), order: order(e.minute), sideScore: n,
        quiet: n <= Number(memo[`base${side}`] ?? 0) });
    }
  }
  list.push(...unnamed(match, goals as [number, number], memo, now, (side, n) => ({
    key: `goal:${side}:${n}`, type: "goal", title: "Goal", side, at: minuteText(match.clock ?? ""), order: order(match.clock ?? "") || undefined, sideScore: n,
  })));
  const more = details?.football;
  if (more) {
    for (const [side, name] of (["home", "away"] as const).entries()) for (const [i, s] of more.subs[name].entries()) {
      list.push({ key: `sub:${side}:${i + 1}`, type: "sub", title: "Substitution", detail: [s.playerIn && `${s.playerIn} on`, s.playerOut && `${s.playerOut} off`].filter(Boolean).join(", ") || null,
        side, at: s.minute ? minuteText(`${s.minute}${s.extra ? `+${s.extra}` : ""}`) : null, order: (s.minute ?? 0) + (s.extra ?? 0) / 100, fromDetails: true });
    }
    for (const [i, v] of more.varOutcomes.entries()) {
      list.push({ key: `var:${i + 1}`, type: "var", title: `VAR: ${v.detail.toLowerCase()}`, detail: v.player, side: v.side === "home" ? 0 : 1,
        at: v.minute ? minuteText(`${v.minute}${v.extra ? `+${v.extra}` : ""}`) : null, order: (v.minute ?? 0) + (v.extra ?? 0) / 100, fromDetails: true });
    }
  }
  const score = joined(match.competitors.map(num));
  if (period >= 2 || match.status === "break") list.push({ key: "half", type: "half", title: "Half-time", order: 45.9, ...(period === 1 ? { score } : {}) });
  if (period >= 3) list.push({ key: "overtime", type: "overtime", title: "Extra time", order: 90.9, ...(period === 3 ? { score } : {}) });
  if (period >= 5) list.push({ key: "shootout", type: "shootout", title: "Penalty shootout", order: 120.9, score });
  return list;
}

/** Scores that have gone up with nobody named for them yet: after a short wait, say so anyway. */
function unnamed(match: Match, known: [number, number], memo: Memo, now: number, make: (side: number, n: number) => Fact): Fact[] {
  const list: Fact[] = [];
  for (const side of [0, 1]) {
    const from = Math.max(known[side]!, Number(memo[`base${side}`] ?? 0));
    const total = num(match.competitors[side]);
    if (total <= from) { delete memo[`wait${side}`]; continue; }
    const since = Number(memo[`wait${side}`] ??= now);
    if (now - since < NAME_WAIT_MS && inPlay(match)) continue;
    for (let n = from + 1; n <= total; n++) list.push(make(side, n));
  }
  return list;
}

const RUGBY = {
  try: ["try", "Try"], conversion: ["conversion", "Conversion"], penalty_goal: ["kick", "Penalty goal"], drop_goal: ["kick", "Drop goal"],
  yellow: ["yellow", "Yellow card"], red: ["red", "Red card"],
} as const;

function rugby(match: Match): Fact[] {
  const league = match.sport === "rugby-league";
  const points: Record<string, number> = league ? { try: 4, conversion: 2, penalty_goal: 2, drop_goal: 1 } : { try: 5, conversion: 2, penalty_goal: 3, drop_goal: 3 };
  const list: Fact[] = [];
  const total = [0, 0];
  const count: Record<string, number> = {};
  const minutes = (raw: string) => { const t = parseMinute(raw); return (t.minute ?? 0) + (t.extra ?? 0) / 100; };
  for (const e of [...match.events].sort((a, b) => minutes(a.minute) - minutes(b.minute))) {
    const known = RUGBY[e.type as keyof typeof RUGBY];
    const side = match.competitors.findIndex((c) => c.id === e.competitorId);
    if (!known || side < 0) continue;
    total[side]! += points[e.type] ?? 0;
    const key = `${e.type}:${side}`;
    list.push({ key: `${key}:${count[key] = (count[key] ?? 0) + 1}`, type: known[0], title: known[1], detail: e.player, side, at: minuteText(e.minute),
      ...(points[e.type] ? { score: joined(total) } : {}), order: minutes(e.minute) });
  }
  // A 7-point penalty try or a missing row makes the running totals wrong, so drop them.
  if (total.some((t, i) => t !== num(match.competitors[i]))) for (const f of list) delete f.score;
  const half = (match.period ?? 1) >= 2 || match.status === "break";
  if (half) list.push({ key: "half", type: "half", title: "Half-time", order: 40.9 });
  if ((match.period ?? 1) > 2) list.push({ key: "overtime", type: "overtime", title: "Extra time", order: 80.9 });
  return list;
}

function periods(match: Match): Fact[] {
  const list: Fact[] = [];
  const period = match.period ?? 1, normal = regulation(match);
  const upTo = (n: number) => joined(match.competitors.map((c) => c.periods.slice(0, n).reduce((sum, p) => sum + (Number(p) || 0), 0)));
  const done = period - (match.status === "break" ? 0 : 1);
  if (match.sport !== "baseball") for (let n = 1; n <= Math.min(done, normal - 1); n++) {
    const isHalf = normal % 2 === 0 && n === normal / 2;
    list.push({ key: isHalf ? "half" : `period:${n}`, type: isHalf ? "half" : "period", title: isHalf ? "Half-time" : `End of ${periodName(match, n)}`,
      ...(match.competitors.every((c) => c.periods.length >= n) ? { score: upTo(n) } : {}), order: n * 10_000 + 1 });
  }
  for (let n = normal + 1; n <= period; n++) {
    const shootout = match.sport === "hockey" && n === normal + 2 && !/ot\d|\dot/i.test(match.statusText);
    // Extra innings are one event, not one an inning.
    if (match.sport === "baseball" && n > normal + 1) break;
    list.push({ key: `overtime:${n}`, type: "overtime", title: match.sport === "baseball" ? "Extra innings" : shootout ? "Shootout" : n === normal + 1 ? "Overtime" : `Overtime ${n - normal}`, order: (n - 1) * 10_000 + 2 });
  }
  const left = seconds(match.clock);
  const margin = Math.abs(num(match.competitors[0]) - num(match.competitors[1]));
  const close = match.sport === "basketball" ? 5 : match.sport === "american-football" ? 8 : null;
  if (close !== null && match.status === "live" && period === normal && left !== null && left > 0 && left <= 300 && margin <= close) {
    list.push({ key: "clutch", type: "clutch", title: "Close finish", detail: `${match.clock} left`, at: `${periodName(match, period)} ${match.clock}`, score: joined(match.competitors.map(num)) });
  }
  return list;
}

/** Scoring plays read from the details, or worked out from the score when they do not come. */
function plays(match: Match, known: Play[] | null, memo: Memo, now: number): Fact[] {
  const list: Fact[] = [];
  const count = [0, 0];
  const top: [number, number] = [0, 0];
  for (const p of known ?? []) {
    top[0] = p.scores[0]; top[1] = p.scores[1];
    const at = match.sport === "baseball" ? ordinal(p.period) : [periodName(match, p.period), p.clock].filter(Boolean).join(" ");
    list.push({ key: `play:${p.side}:${++count[p.side]!}`, type: p.type, title: p.title, detail: p.text, side: p.side, at, score: joined(p.scores),
      // Some clocks count up and some down, but plays always come in order.
      order: p.period * 10_000 - 5_000 + list.length, sideScore: p.scores[p.side]!, fromDetails: true });
  }
  // The point a shootout win adds to a hockey score is not a goal.
  if (match.sport === "hockey" && (match.period ?? 1) > 4) return list;
  for (const side of [0, 1]) {
    const total = num(match.competitors[side]), missing = total - Math.max(top[side]!, Number(memo[`base${side}`] ?? 0));
    if (missing <= 0 || (match.sport === "american-football" && missing === 1)) { delete memo[`wait${side}`]; continue; }
    const since = Number(memo[`wait${side}`] ??= now);
    if (now - since < NAME_WAIT_MS && inPlay(match)) continue;
    const guess = match.sport === "hockey" ? { type: "goal", title: "Goal" }
      : match.sport === "baseball" ? { type: "run", title: "Run scored" }
      : missing >= 6 ? { type: "touchdown", title: "Touchdown" } : missing === 3 ? { type: "fieldgoal", title: "Field goal" } : { type: "safety", title: "Score" };
    list.push({ key: `play:${side}:${count[side]! + 1}`, ...guess, side, score: joined(match.competitors.map(num)), sideScore: total });
  }
  return list;
}

export interface Innings { runs: number; wickets: number; allOut: boolean; declared: boolean }
/** "250 & 126/7 (40.1 ov, target 200)" → two innings. */
export function innings(score: string | null): Innings[] {
  return (score ?? "").replace(/\(.*?\)/g, "").split("&").map((part) => /(\d+)(?:\/(\d+))?\s*(d)?/.exec(part.trim())).filter((m) => m !== null)
    .map((m) => ({ runs: Number(m[1]), wickets: m[2] === undefined ? 10 : Number(m[2]), allOut: m[2] === undefined || m[2] === "10", declared: m[3] === "d" }));
}

function cricket(match: Match, details: Details | null, now: number): Fact[] {
  const list: Fact[] = [];
  const sides = match.competitors.map((c) => innings(c.score));
  // Only the innings in progress, or the last one, carries its overs in brackets.
  const current = match.competitors.findIndex((c) => /\([^)]*\bov\b/.test(c.score ?? ""));
  const status = `${match.sourceStatus ?? ""} ${match.statusText}`;
  const pausedBetween = match.status === "break" && /innings/i.test(status);
  for (const [side, list_] of sides.entries()) for (const [i, inn] of list_.entries()) {
    const text = `${inn.runs}${inn.allOut ? "" : `/${inn.wickets}`}${inn.declared ? "d" : ""}`;
    const closed = inn.allOut || inn.declared || i < list_.length - 1 || (current >= 0 && current !== side);
    const batting = !closed && !over(match);
    if (inn.wickets > 0 && !over(match)) {
      const out = details?.justOut?.length && batting && outCount(details, side, match, i) === inn.wickets ? details.justOut.at(-1)! : null;
      list.push({ key: `wicket:${side}:${i}:${inn.wickets}`, type: "wicket", title: "Wicket", detail: out, side, score: text });
    }
    if (!over(match) && (closed || pausedBetween)) {
      const target = /target (\d+)/i.exec(match.competitors[1 - side]?.score ?? "")?.[1];
      const lastOne = i === list_.length - 1;
      list.push({ key: `innings:${side}:${i}`, type: "innings", title: inn.declared ? "Innings declared" : "End of innings", side, score: text,
        detail: target && lastOne ? `${match.competitors[1 - side]!.shortName} need ${target}` : null });
    }
  }
  for (const b of details?.batters ?? []) {
    const side = match.competitors.findIndex((c) => sameTeam(c, b.team));
    if (side < 0 || b.runs < 50) continue;
    const at = `${b.innings}:${b.name}`;
    list.push({ key: `fifty:${at}`, type: "fifty", title: "Fifty", detail: b.name, side, fromDetails: true, quiet: b.runs >= 100 });
    if (b.runs >= 100) list.push({ key: `hundred:${at}`, type: "hundred", title: b.runs >= 200 ? "Double hundred" : "Hundred", detail: `${b.name} ${b.runs}`, side, fromDetails: true });
  }
  if (match.status === "break" && !pausedBetween && !/drinks/i.test(status)) {
    const name = /stumps|lunch|tea|dinner|rain/i.exec(status)?.[0]?.toLowerCase() ?? "break";
    list.push({ key: `break:${name}:${new Date(now).toISOString().slice(0, 10)}`, type: "break", title: name[0]!.toUpperCase() + name.slice(1), detail: match.statusText });
  }
  return list;
}

const sameTeam = (c: Competitor, name: string) => name !== "" && [c.name, c.shortName, c.abbreviation].some((n) => n && (n === name || n.endsWith(` ${name}`)));
const outCount = (details: Details, side: number, match: Match, inningsIndex: number) => {
  const mine = (details.batters ?? []).filter((b) => sameTeam(match.competitors[side]!, b.team));
  const numbers = [...new Set(mine.map((b) => b.innings))].sort((a, b) => a - b);
  return mine.filter((b) => b.innings === numbers[inningsIndex] && b.out).length;
};

const games = (raw: string | undefined) => Number.parseInt(raw ?? "0", 10) || 0;

/** "6–4 3–6 7–5", from one side's point of view. */
function setScores(match: Match, side: number): string {
  const mine = match.competitors[Math.max(side, 0)]?.periods ?? [], theirs = match.competitors[side === 1 ? 0 : 1]?.periods ?? [];
  return mine.map((p, i) => `${games(p)}–${games(theirs[i])}`).join(" ");
}

function tennis(match: Match): Fact[] {
  const list: Fact[] = [];
  const [a, b] = match.competitors;
  if (!a || !b) return list;
  const won = num(a) + num(b);
  for (let n = 1; n <= won; n++) {
    const x = games(a.periods[n - 1]), y = games(b.periods[n - 1]);
    if (x === y) continue;
    const side = x > y ? 0 : 1;
    list.push({ key: `set:${n}`, type: "set", title: `Set ${n}`, detail: joined([Math.max(x, y), Math.min(x, y)]), side, order: n * 10, quiet: over(match) && n === won });
  }
  const current = Math.max(a.periods.length, b.periods.length);
  if (current > won && games(a.periods[current - 1]) === 6 && games(b.periods[current - 1]) === 6) {
    list.push({ key: `tiebreak:${current}`, type: "tiebreak", title: "Tiebreak", detail: `Set ${current}`, order: current * 10 - 1 });
  }
  return list;
}

const podium = (match: Match) => [...match.competitors].filter((c) => c.position !== null && c.position <= 3).sort((a, b) => a.position! - b.position!).map((c) => `${c.position} ${c.shortName}`).join(" · ") || null;

function field(match: Match, practice: boolean, memo: Memo, now: number): Fact[] {
  const list: Fact[] = [];
  const leader = match.competitors.find((c) => c.position === 1);
  const race = match.sport === "golf" || (!practice && !/^qual|^s[qs]/i.test(match.stage ?? ""));
  // Pit stops and shared leads swap the top spot back and forth, so a new leader has to last.
  if (race && leader && match.status === "live") {
    if (memo.leader === undefined) memo.leader = leader.name;
    else if (memo.leader === leader.name) { delete memo.next; delete memo.since; }
    else if (memo.next !== leader.name) { memo.next = leader.name; memo.since = now; }
    else if (now - Number(memo.since) >= LEAD_HOLDS_MS[match.sport]!) {
      memo.leader = leader.name; memo.leads = Number(memo.leads ?? 0) + 1; memo.leadAt = lapOrRound(match) ?? "";
      delete memo.next; delete memo.since;
    }
  }
  if (memo.leads) list.push({ key: `lead:${memo.leads}`, type: "lead", title: "New leader", detail: String(memo.leader), at: String(memo.leadAt ?? "") || null });
  if (match.sport === "golf") {
    const done = (match.period ?? 1) - (match.status === "break" ? 0 : 1);
    for (let n = 1; n <= Math.min(done, 3); n++) {
      list.push({ key: `round:${n}`, type: "round", title: `Round ${n} complete`, detail: n === done && leader ? `${leader.shortName} leads at ${leader.score}` : null, order: n * 10 });
    }
  }
  return list;
}

export function lapOrRound(match: Match): string | null {
  if (!match.period) return null;
  return match.sport === "golf" ? `Round ${match.period}` : `Lap ${match.period}`;
}
