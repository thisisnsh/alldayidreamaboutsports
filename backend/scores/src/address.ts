/**
 * Where scores are read from. The addresses belong in `.env`, not in the code,
 * and starting without them stops with a clear message.
 */
function address(name: string): string {
  const value = process.env[name];
  if (!value) throw new Error(`${name} is not set. Copy .env.example to .env and fill it in.`);
  if (!URL.canParse(value)) throw new Error(`${name} is not a web address`);
  return value.replace(/\/+$/, "");
}

/** Scoreboards, team lists and match details. */
export const API = address("SOURCE_API");
/** The cricket scoreboard and its match details. */
export const API_2 = address("SOURCE_API_2");
/** Team and league badges. */
export const IMAGES = address("SOURCE_IMAGES");
