#!/usr/bin/env node
/**
 * Makes the picture shown when someone shares a link, from the app's screens in
 * src/_lib/app.js. Only needed after those or src/style.css change. Raise the
 * number after the picture in _data/site.js too, or other sites keep showing the
 * old one. Needs a Mac (sips) and Chrome; set CHROME if it isn't in /Applications.
 *
 *   npm run share
 */
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { amongOthers, mac, phone } from "../src/_lib/app.js";
import { playGame, seeded, sportGame } from "../src/_lib/sides.js";

const SRC = join(dirname(fileURLToPath(import.meta.url)), "..", "src");
const CHROME = process.env.CHROME || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const work = mkdtempSync(join(tmpdir(), "share-"));

try {
  // The page has no server, so the font and the badges go in by hand.
  const css = readFileSync(join(SRC, "style.css"), "utf8").replace("/assets/sn-pro.woff2", `file://${join(SRC, "assets", "sn-pro.woff2")}`);
  const inline = (html) => html.replace(/\/assets\/crests\/([\w.-]+\.webp)/g, (_, file) => `data:image/webp;base64,${readFileSync(join(SRC, "assets", "crests", file)).toString("base64")}`);
  const icon = `data:image/png;base64,${readFileSync(join(SRC, "assets", "app-icon.png")).toString("base64")}`;
  const play = (sport) => playGame(sportGame(sport), `share ${sport}`);
  const match = amongOthers(play("football"), play, seeded("share"));
  const share = `<style>${css}
    body{width:1200px;height:630px;overflow:hidden}.sky{height:630px}.text{position:absolute;left:64px;top:104px}.text img{width:104px;height:104px}
    .text h1{font-size:66px;line-height:1.06;margin:32px 0 0;max-width:none}.text p{font-size:24px;line-height:1.45;color:var(--soft);margin-top:20px}
    .on-mac{position:absolute;left:470px;top:62px;width:690px}.shell.m{border-radius:24px}.m .ui{border-radius:17px}.on-phone{position:absolute;left:424px;top:206px;width:206px}</style>
    <div class="sky"></div><div class="text"><img src="${icon}" alt=""><h1>Live sports<br>scores</h1><p>All Day I Dream About Sports<br>Free, on Mac and iPhone</p></div>${inline(`<div class="on-mac">${mac(match)}</div><div class="on-phone">${phone(match)}</div>`)}`;
  const page = join(work, "share.html"), png = join(work, "share.png");
  writeFileSync(page, `<!doctype html><meta charset="utf-8">${share}`);
  execFileSync(CHROME, ["--headless=new", "--hide-scrollbars", "--allow-file-access-from-files", "--blink-settings=preferredColorScheme=1", `--user-data-dir=${join(work, "profile")}`,
    "--window-size=1200,630", `--screenshot=${png}`, `file://${page}`], { stdio: "ignore" });
  execFileSync("sips", ["-s", "format", "jpeg", "-s", "formatOptions", "88", png, "--out", join(SRC, "assets", "og-image.jpg")], { stdio: "ignore" });
} finally {
  rmSync(work, { recursive: true, force: true });
}
