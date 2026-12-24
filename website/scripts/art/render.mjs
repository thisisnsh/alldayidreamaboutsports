#!/usr/bin/env node
/**
 * Draws the pictures in src/assets/art/ and the logo from src/field.js.
 * Only needed when the shader or a composition changes. Needs a Mac (sips),
 * cwebp, and Chrome or Chromium with a working graphics card.
 *
 *   CHROME="/path/to/Chrome" node scripts/art/render.mjs            everything
 *   CHROME="/path/to/Chrome" node scripts/art/render.mjs golf,mma   some sports
 *   CHROME="/path/to/Chrome" node scripts/art/render.mjs brand      logo, icons, share picture
 */
import { createServer } from "node:http";
import { execFileSync, spawn } from "node:child_process";
import { mkdtempSync, readFileSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { basename, dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const ART = join(ROOT, "src", "assets", "art");
const CHROME = process.env.CHROME || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const TYPES = { ".html": "text/html", ".js": "text/javascript", ".woff2": "font/woff2" };
// Sports with teams also get a ground without words, and its ball on its own.
const PITCHES = ["football", "cricket", "basketball", "american-football", "baseball", "hockey", "rugby-league", "australian-football"];

const what = process.argv[2];
const raw = mkdtempSync(join(tmpdir(), "art-"));
const run = (cmd, ...args) => execFileSync(cmd, args, { stdio: "ignore" });
const avif = (name, width) => run("sips", "-s", "format", "avif", "-s", "formatOptions", "34", "--resampleWidth", String(width), join(raw, `${name}.png`), "--out", join(ART, `${name}.avif`));
const png = (name, size, to) => run("sips", "-z", String(size), String(size), join(raw, `${name}.png`), "--out", join(ROOT, "src", to));

let finished;
const server = createServer((req, res) => {
  const { pathname } = new URL(req.url, "http://localhost");
  if (req.method === "POST") {
    const parts = [];
    req.on("data", (d) => parts.push(d)).on("end", () => {
      writeFileSync(join(raw, basename(pathname)), Buffer.concat(parts));
      res.writeHead(204).end();
      if (basename(pathname) === "done.txt") finished(Buffer.concat(parts).toString());
    });
    return;
  }
  try {
    const file = join(ROOT, normalize(pathname));
    const body = readFileSync(file);
    res.writeHead(200, { "content-type": TYPES[extname(file)] || "application/octet-stream" }).end(body);
  } catch { res.writeHead(404).end(); }
});
await new Promise((r) => server.listen(0, "127.0.0.1", r));

async function draw(query) {
  const done = new Promise((r) => (finished = r));
  const profile = mkdtempSync(join(tmpdir(), "art-chrome-"));
  const chrome = spawn(CHROME, ["--headless=new", "--use-angle=metal", "--enable-gpu", "--ignore-gpu-blocklist", "--remote-debugging-port=0", `--user-data-dir=${profile}`, `http://127.0.0.1:${server.address().port}/scripts/art/index.html?${query}`], { stdio: "ignore" });
  const exited = new Promise((r) => chrome.on("exit", r));
  const late = setTimeout(() => finished("took too long"), 120000);
  const result = await done;
  clearTimeout(late);
  chrome.kill();
  await exited;
  rmSync(profile, { recursive: true, force: true, maxRetries: 5 });
  if (result !== "ok") throw new Error(result);
}

try {
  const sports = what === "brand" ? [] : what ? what.split(",") : null;
  if (what !== "brand") {
    const { ORDER } = await import("../../src/field.js");
    const list = sports || ORDER.filter((s) => s !== "mark");
    const pitches = list.filter((s) => PITCHES.includes(s));
    await draw(`k=wide,square,tall,band&only=${list}`);
    if (pitches.length) await draw(`k=field,ball&only=${pitches}`);
    for (const s of list) { avif(`wide-${s}`, 2000); avif(`square-${s}`, 900); avif(`tall-${s}`, 640); avif(`band-${s}`, 1000); }
    for (const s of pitches) { avif(`field-${s}`, 1800); run("cwebp", "-q", "82", "-alpha_q", "90", "-resize", "1800", "0", join(raw, `ball-${s}.png`), "-o", join(ART, `ball-${s}.webp`)); }
  }
  if (!what || what === "brand") {
    await draw("only=&mark=1&brand=1");
    avif("brand-wide", 2000); avif("brand-square", 900);
    run("sips", "-s", "format", "jpeg", "-s", "formatOptions", "68", join(raw, "og.png"), "--out", join(ROOT, "src", "assets", "og-image.jpg"));
    run("cwebp", "-q", "88", "-resize", "160", "0", join(raw, "mark.png"), "-o", join(ROOT, "src", "assets", "mark.webp"));
    for (const [size, file] of [[16, "favicon-16x16"], [32, "favicon-32x32"], [192, "android-chrome-192x192"], [512, "android-chrome-512x512"]]) png("mark", size, `${file}.png`);
    png("icon-light", 180, "apple-touch-icon.png");
    // favicon.ico is the two small ones in one file.
    const small = [16, 32].map((n) => [n, readFileSync(join(ROOT, "src", `favicon-${n}x${n}.png`))]);
    const head = Buffer.alloc(6 + 16 * small.length);
    head.writeUInt16LE(1, 2); head.writeUInt16LE(small.length, 4);
    let at = head.length;
    small.forEach(([n, data], i) => { const o = 6 + 16 * i; head[o] = n; head[o + 1] = n; head.writeUInt16LE(1, o + 4); head.writeUInt16LE(32, o + 6); head.writeUInt32LE(data.length, o + 8); head.writeUInt32LE(at, o + 12); at += data.length; });
    writeFileSync(join(ROOT, "src", "favicon.ico"), Buffer.concat([head, ...small.map((s) => s[1])]));
  }
  console.log("Pictures are in src/assets/art/.");
} finally {
  server.close();
  rmSync(raw, { recursive: true, force: true });
}
