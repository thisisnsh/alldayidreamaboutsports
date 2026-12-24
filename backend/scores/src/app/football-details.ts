import type { Match } from "../types.ts";

// Untyped source JSON, read defensively as in normalize.ts.
type Raw = any;

export interface Timing { minute: number | null; extra: number | null }
export interface Sub extends Timing { playerOut: string | null; playerIn: string | null }
export interface VarOutcome extends Timing { side: "home" | "away"; detail: string; player: string | null }
export interface Details {
  subs: { home: Sub[]; away: Sub[] };
  varOutcomes: VarOutcome[];
  secondHalfStart: string | null;
}

/** "45'+2'" → 45, 2. */
export function parseMinute(value: string | null | undefined): Timing {
  const found = /^(\d+)'?(?:\+(\d+)'?)?/.exec(value?.trim() ?? "");
  return { minute: found ? Number(found[1]) : null, extra: found?.[2] ? Number(found[2]) : null };
}

/** Goals given or taken away already show in the score, so they are left out. */
export function varDetail(text: string): string | null {
  const said = /^VAR Decision: (No )?(Penalty|Red Card|Card upgraded?)\b/i.exec(text);
  if (!said) return null;
  const what = said[2]!.toLowerCase();
  if (what.startsWith("card upgrade")) return "Card upgrade";
  return `${what === "penalty" ? "Penalty" : "Red card"} ${said[1] ? "cancelled" : "confirmed"}`;
}

const player = (raw: Raw, index: number): string | null => raw?.participants?.[index]?.athlete?.displayName?.trim() || null;

export function parseDetails(body: Raw, match: Match): Details {
  if (!body?.header) throw new Error("Match details have no header");
  const [home, away] = match.competitors;
  const sideOf = (team: Raw): "home" | "away" | null => {
    for (const [side, c] of [["home", home], ["away", away]] as const) {
      if (c && (String(team?.id) === c.id || (team?.displayName && [c.name, c.shortName].includes(team.displayName)))) return side;
    }
    return null;
  };
  const details: Details = { subs: { home: [], away: [] }, varOutcomes: [], secondHalfStart: null };
  for (const event of Array.isArray(body.keyEvents) ? body.keyEvents : []) {
    const type = event?.type?.type;
    if (type === "substitution") {
      const side = sideOf(event.team);
      if (side) details.subs[side].push({ playerOut: player(event, 1), playerIn: player(event, 0), ...parseMinute(event.clock?.displayValue) });
    } else if (type === "start-2nd-half" && Number.isFinite(Date.parse(event.wallclock))) {
      details.secondHalfStart = new Date(event.wallclock).toISOString();
    }
  }
  const rows: Raw[] = Array.isArray(body.commentary) ? [...body.commentary] : [];
  rows.sort((a, b) => (a?.sequence ?? 0) - (b?.sequence ?? 0));
  for (const row of rows) {
    const detail = varDetail(String(row?.text ?? ""));
    const side = detail ? sideOf(row.play?.team) : null;
    if (detail && side) details.varOutcomes.push({ side, detail, player: player(row.play, 0), ...parseMinute(row.time?.displayValue) });
  }
  return details;
}
