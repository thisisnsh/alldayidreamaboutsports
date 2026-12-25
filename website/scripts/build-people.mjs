#!/usr/bin/env node
/**
 * Brings players, coaches and captains up to date in src/_data/teamPeople.json.
 * Run it once a week, read what it says has changed, then commit the file.
 *
 *   npm run people                    # every team
 *   npm run people -- arsenal rcb     # only these, by page address
 *
 * It reads each team's Wikipedia article (the title is in teamAbout.json) and, for
 * the American leagues and the IPL, the squad list the article includes. Only facts
 * are taken: names, shirt numbers and positions. A list that comes back much
 * shorter than the one we have is not used, because then the article is broken.
 *
 * Owners, other staff, `stars` and `events` are written by hand. A star who has
 * left the squad is taken out and reported, so that somebody can add another.
 */
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

/* ── reading wiki markup ──────────────────────────────────────────────── */
const ENTITY = { nbsp: " ", thinsp: " ", ndash: "–", amp: "&", dagger: "", Dagger: "" };
const tidy = (s) => s.replace(/<!--[\s\S]*?-->/g, "").replace(/<ref[^>]*\/>|<ref[\s\S]*?<\/ref>/gi, "").replace(/&(\w+);/g, (m, e) => ENTITY[e] ?? m);
/** Every {{template}} whose name matches, as text, nested ones included. */
export const templates = (text, name) => {
  const out = [], re = new RegExp(`\\{\\{\\s*(?:${name})\\s*(?=[|}\\n])`, "gi");
  for (let m; (m = re.exec(text)); ) {
    let depth = 0, i = m.index;
    for (; i < text.length; i++) {
      if (text.startsWith("{{", i)) { depth++; i++; } else if (text.startsWith("}}", i)) { depth--; i++; if (!depth) break; }
    }
    out.push(text.slice(m.index + 2, i - 1));
  }
  return out;
};
/** A template's fields: by name, and by position from 1. */
export const fields = (body) => {
  const parts = [""];
  let depth = 0;
  for (let i = 0; i < body.length; i++) {
    const two = body.slice(i, i + 2);
    if (two === "{{" || two === "[[") { depth++; parts[parts.length - 1] += two; i++; } else if (two === "}}" || two === "]]") { depth--; parts[parts.length - 1] += two; i++; } else if (body[i] === "|" && !depth) parts.push(""); else parts[parts.length - 1] += body[i];
  }
  const out = {};
  let at = 1;
  for (const p of parts.slice(1)) { const m = p.match(/^\s*([\w /-]+?)\s*=([\s\S]*)$/); if (m) out[m[1].toLowerCase()] = m[2].trim(); else out[at++] = p.trim(); }
  return out;
};
const unlinked = (s) => s.replace(/\[\[(?:File|Image):[^\]]*\]\]/gi, "").replace(/\[\[[^\]|]*\|([^\]]*)\]\]/g, "$1").replace(/\[\[([^\]]*)\]\]/g, "$1").replace(/\{\{sortname\|([^|}]*)\|([^|}]*)[^}]*\}\}/gi, "$1 $2").replace(/\{\{[^{}]*\}\}/g, "").replace(/'''?|<[^>]+>/g, "");
const nameOf = (s = "", whole = false) => {
  const link = whole && s.match(/\[\[([^\]|]+)\|/);
  return unlinked((link ? link[1] : s).replace(/<sup>[\s\S]*?<\/sup>/gi, "")).replace(/\((?:[^)]*)\)/g, "").replace(/[*†‡#^]+/g, "").replace(/\b(?:C|VC|captain|wk)\)?$/, "").replace(/\s+/g, " ").trim();
};
/** The name in an infobox line, or nothing when it holds more than one. */
const oneName = (value) => {
  if (!value) return "";
  const first = tidy(value).replace(/\{\{\s*(?:flag\w*|cri?con\w*|crw?)\s*\|[^{}]*\}\}/gi, "").replace(/\{\{(?:ubl|unbulleted list|nowrap|flagicon|small)[^|}]*\|?/gi, "").split(/<br ?\/?>|\n/i)[0], names = nameOf(first.replace(/\{\{[^{}]*\}\}/g, "").replace(/[{}]/g, ""));
  return /^[\p{Lu}'][\p{L}.'’ -]+$/u.test(names) && /\s|^\p{Lu}\p{L}{3,}$/u.test(names) && !/vacant|tba|none|interim/i.test(names) ? names : "";
};

/* ── squads ───────────────────────────────────────────────────────────── */
const GROUP = { GK: "Goalkeepers", DF: "Defenders", MF: "Midfielders", FW: "Forwards" };
const ORDER = ["Goalkeepers", "Goaltenders", "Defenders", "Defensemen", "Midfielders", "Guards", "Forwards", "Centers"];
const group = (list) => {
  const out = {};
  for (const [no, name, where] of list) if (name) (out[where] ??= []).some((p) => p[1] === name) || out[where].push([/^\d+$/.test(no) ? no : "", name]);
  return Object.fromEntries(Object.entries(out).sort((a, b) => ORDER.indexOf(a[0]) - ORDER.indexOf(b[0])));
};
const sections = (text) => text.split(/\n(?===)/);
const names = (players) => Object.values(players || {}).flat().map((p) => p[1]);
const SKIP = /^=+\s*(out on|on loan|loan|recent|reserve|under|youth|academy|former|retired|notable|women|b team|captain|other players|unregistered|transfer)/i;

export function squadOf(raw, list) {
  const text = tidy(raw);
  for (const part of sections(text)) {
    if (SKIP.test(part.trim())) continue;
    const all = templates(part, "fs player|fs2 player|football squad player|football squad2 player|fb si player|nat fs player|nat fs g player");
    if (all.length >= 11) return group(all.map(fields).map((f) => [f.no, nameOf(f.name), GROUP[(f.pos || "").replace(/[^A-Z]/g, "").slice(0, 2)] || "Squad"]));
  }
  const college = templates(text, "CBB roster/Player").map(fields);
  if (college.length) return group(college.map((f) => [f.num, `${nameOf(f.first)} ${nameOf(f.last)}`, { G: "Guards", F: "Forwards", C: "Centers" }[f.pos?.[0]] || "Squad"]));
  if (list) {
    const t = tidy(list);
    const nba = templates(t, "player2|player3|player").map(fields).filter((f) => f.first && f.last);
    if (nba.length > 7) return group(nba.map((f) => [f.num, `${nameOf(f.first)} ${nameOf(f.last)}`, { G: "Guards", F: "Forwards", C: "Centers" }[f.pos?.[0]] || "Squad"]));
    const nhl = templates(t, "Ice hockey team player").map(fields).filter((f) => f.last);
    if (nhl.length) return group(nhl.map((f) => [f.num, `${nameOf(f.first)} ${nameOf(f.last)}`, f.pos === "G" ? "Goaltenders" : f.pos === "D" ? "Defensemen" : "Forwards"]));
    const cricket = templates(t, "cricket squad2 player|cricket squad player|football squad2 player").map(fields);
    if (cricket.length) {
      // The article may have a fuller table of its own.
      const own = tableOf(text), listed = group(cricket.map((f) => [f.no, nameOf(f.name, true), "Squad"]).filter(([, n]) => /[ -]/.test(n)));
      return names(own).length > names(listed).length ? own : listed;
    }
    // A football club's list, with first and last names apart.
    const club = templates(t, "fs2 player").map(fields);
    if (club.length > 10) return group(club.map((f) => [f.no, nameOf(f.name || `${f.first || ""} ${f.last || ""}`), GROUP[f.pos] || "Squad"]));
    // NFL and MLB: "|Quarterbacks=" and then its players, up to the reserves.
    const out = [];
    let where = "";
    for (const line of t.split("\n")) {
      const head = line.match(/^\s*\|\s*([A-Za-z ]+?)\s*=/);
      if (head) where = /reserve|practice|inactive|injured|restricted|suspended|exempt|coach|manager|unsigned|60|10-day|15-day|non.?roster|NRI/i.test(head[1]) ? "" : head[1];
      if (where) for (const f of templates(line, "NFLplayer|MLBplayer").map(fields)) out.push([(f[1] || "").trim(), nameOf(f[2]), where.replace(/ (.)/g, (m) => m.toLowerCase()).replace(/^./, (c) => c.toUpperCase())]);
    }
    if (out.length) return group(out);
  }
  return tableOf(text);
}

/** Cricket: a table, with a wide row for each kind of player. */
function tableOf(text) {
  const part = sections(text).find((s) => /^=+\s*(current |men's )*(squad|players|playing squad)/i.test(s.trim()) && s.includes("{|"));
  if (!part) return null;
  const out = [];
  let where = "Squad";
  // A key can come first, so take the table with the most names in it.
  const table = part.split("{|").slice(1).map((t) => t.split("\n|}")[0]).sort((a, b) => b.split("[[").length - a.split("[[").length)[0];
  for (const row of table.split(/\n\|-/)) {
    const wide = row.match(/colspan[^|\n]*\|\s*([^\n|]+)/i);
    if (wide && !/\[\[[^\]]+\]\][\s\S]*\|\|/.test(row)) { const h = unlinked(wide[1]).trim(); if (/^[A-Za-z' -]{4,30}$/.test(h)) where = h; continue; }
    // The first link that is a person: not a flag, a role or a way of bowling.
    const plain = row.replace(/\{\{\s*sortname\s*\|([^|{}]*)\|([^|{}]*)[^{}]*\}\}/gi, "[[$1 $2]]").replace(/\{\{\s*(?:nowrap|small|nobold)\s*\|([^{}]*)\}\}/gi, "$1").replace(/\{\{[^{}]*\}\}/g, "");
    const link = [...plain.matchAll(/\[\[([^\]|]+)(?:\|([^\]]+))?\]\]/g)].find((l) => /^\p{Lu}\S* ./u.test(nameOf(l[2] || l[1])) && !/:|bowling|spin|break|orthodox|keeper|captain|cricket|batting|handed|rounder|\b(?:kings|indians|royals|capitals|titans|sunrisers|giants|riders|challengers)\b/i.test(l[1].replace(/\(.*/, ""))), no = plain.match(/\|\s*(\d{1,3})\s*(?:\|\||\n)/);
    if (link) out.push([no?.[1] || "", nameOf(link[2] || link[1]), where.replace(/ (.)/g, (m) => m.toLowerCase())]);
  }
  return out.length >= 8 ? group(out) : null;
}

/** The squad list an American, IPL or county article includes. */
export const listTitle = (raw) => [...raw.matchAll(/\{\{\s*([^{}|\n]*(?:roster|squad))\s*(?:\|[^{}]*)?\}\}/gi)].map((m) => m[1].trim()).find((n) => !/navbox|olympic|world cup|19\d\d|list of|sidebar|on pitch/i.test(n));

export function leadersOf(raw) {
  const at = raw.search(/\{\{\s*infobox/i), info = at < 0 ? {} : fields(templates(tidy(raw.slice(at)), "infobox[^|}\\n]*")[0] || "");
  return { coach: oneName(info.coach || info.head_coach || info.manager || info["head coach"]), captain: oneName(info.captain || info.test_captain) };
}
const COACH = /^(head coach|coach|manager|first-team coach)$/i;

/* ── the weekly run ───────────────────────────────────────────────────── */
const nap = (ms) => new Promise((done) => setTimeout(done, ms));
async function articles(titles) {
  const out = {};
  for (let i = 0; i < titles.length; i += 15) {
    const part = titles.slice(i, i + 15), pages = {}, to = {};
    let more = {};
    do {
      let json;
      for (let tries = 0; !json; tries++) {
        const r = await fetch("https://en.wikipedia.org/w/api.php", { method: "POST", headers: { "User-Agent": "team-pages-updater/1.0" }, body: new URLSearchParams({ action: "query", format: "json", formatversion: "2", maxlag: "5", redirects: "1", prop: "revisions", rvprop: "content", rvslots: "main", titles: part.join("|"), ...more }) });
        const body = r.ok ? await r.json() : null;
        if (body && !body.error) json = body;
        else if (tries > 6) throw new Error("Wikipedia keeps refusing, try again later");
        else await nap((Number(r.headers.get("retry-after")) || 5) * 1000 + 500);
      }
      for (const x of [...(json.query.normalized || []), ...(json.query.redirects || [])]) to[x.from] = x.to;
      for (const p of json.query.pages) if (p.revisions) pages[p.title] = p.revisions[0].slots.main.content;
      more = json.continue;
    } while (more);
    for (const t of part) { const once = to[t] || t; out[t] = pages[to[once] || once]; }
    process.stdout.write(`\r${Math.min(i + 15, titles.length)} of ${titles.length} `);
    await nap(1200);
  }
  console.log();
  return out;
}
/** Puts what the articles say into one team's record, and says what changed. */
export function update(old, raw, list) {
  const next = structuredClone(old), said = [];
  const squad = raw && squadOf(raw, list), before = names(old.players), now = names(squad);
  if (!now.length || now.length < before.length * 0.6) said.push(before.length ? `squad not updated, found ${now.length} names` : "no squad found");
  else {
    const joined = now.filter((n) => !before.includes(n)), left = before.filter((n) => !now.includes(n));
    next.players = squad;
    if (before.length && joined.length) said.push(`in: ${joined.join(", ")}`);
    if (before.length && left.length) said.push(`out: ${left.join(", ")}`);
    const gone = (old.stars || []).filter((n) => left.includes(n));
    if (gone.length) { next.stars = old.stars.filter((n) => !gone.includes(n)); said.push(`star has left: ${gone.join(", ")}`); }
  }
  const lead = raw ? leadersOf(raw) : {};
  for (const [name, is] of [[lead.coach, (r) => COACH.test(r)], [lead.captain, (r) => /^(test )?captain$/i.test(r)]]) {
    const row = name && next.staff?.find(([r]) => is(r));
    if (row && row[1] !== name) { said.push(`${row[0]}: ${row[1]} is now ${name}`); row[1] = name; }
  }
  return { next, said };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const DATA = join(dirname(fileURLToPath(import.meta.url)), "..", "src", "_data"), read = (f) => JSON.parse(readFileSync(join(DATA, f), "utf8"));
  const about = read("teamAbout.json"), file = read("teamPeople.json"), only = process.argv.slice(2);
  const slugs = Object.keys(file.teams).filter((s) => !only.length || only.includes(s));
  const pages = await articles(slugs.map((s) => about[s].wiki));
  const lists = Object.fromEntries(slugs.map((s) => [s, pages[about[s].wiki] && listTitle(pages[about[s].wiki])]).filter(([s, t]) => t && !squadOf(pages[about[s].wiki])).map(([s, t]) => [s, `Template:${t}`]));
  const squads = await articles([...new Set(Object.values(lists))]);
  for (const s of slugs) {
    const { next, said } = update(file.teams[s], pages[about[s].wiki], squads[lists[s]]);
    file.teams[s] = next;
    if (said.length) console.log(`${s}\n  ${said.join("\n  ")}`);
  }
  if (!only.length) file.updated = new Date().toISOString().slice(0, 10);
  writeFileSync(join(DATA, "teamPeople.json"), JSON.stringify(file, null, 1) + "\n");
}
