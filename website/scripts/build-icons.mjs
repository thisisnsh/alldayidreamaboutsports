#!/usr/bin/env node
/**
 * Makes every icon and the share picture from the logo in src/_lib/art.js.
 * Only needed after the logo changes. Needs a Mac (sips) and Chrome; set CHROME
 * if it isn't in /Applications.
 *
 *   npm run icons                     writes into src/
 *   npm run icons -- app-icon.png     a square 1024px one for the app instead
 */
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { mark, scene } from "../src/_lib/art.js";

const SRC = join(dirname(fileURLToPath(import.meta.url)), "..", "src");
const CHROME = process.env.CHROME || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const work = mkdtempSync(join(tmpdir(), "icons-"));
let n = 0;

const shoot = (body, w, h) => {
  const page = join(work, `${++n}.html`), out = join(work, `${n}.png`);
  writeFileSync(page, `<!doctype html><meta charset="utf-8"><style>body{margin:0}svg{display:block}</style>${body}`);
  execFileSync(CHROME, ["--headless=new", "--hide-scrollbars", "--allow-file-access-from-files", "--default-background-color=00000000", `--user-data-dir=${join(work, "profile")}`,
    `--window-size=${Math.max(w, 500)},${Math.max(h, 500)}`, `--screenshot=${out}`, `file://${page}`], { stdio: "ignore" });
  // Chrome won't open a window as small as an icon, so cut it out of a larger one.
  if (w < 500 || h < 500) execFileSync("sips", ["-c", String(h), String(w), "--cropOffset", "0", "0", out], { stdio: "ignore" });
  return readFileSync(out);
};
const icon = (size, options) => shoot(mark({ size, ...options }), size, size);

/** An .ico holding PNGs. */
const ico = (images) => {
  const head = Buffer.alloc(6 + 16 * images.length);
  head.writeUInt16LE(1, 2); head.writeUInt16LE(images.length, 4);
  let at = head.length;
  images.forEach(([size, png], i) => {
    const o = 6 + 16 * i;
    head[o] = size; head[o + 1] = size;
    head.writeUInt16LE(1, o + 4); head.writeUInt16LE(32, o + 6); head.writeUInt32LE(png.length, o + 8); head.writeUInt32LE(at, o + 12);
    at += png.length;
  });
  return Buffer.concat([head, ...images.map((x) => x[1])]);
};

try {
  if (process.argv[2]) {
    writeFileSync(resolve(process.argv[2]), icon(1024, { radius: 0 }));
  } else {
    const small = [16, 32, 48].map((size) => [size, icon(size, { simple: true })]);
    writeFileSync(join(SRC, "favicon.svg"), mark({ simple: true, size: 48 }));
    writeFileSync(join(SRC, "favicon.ico"), ico(small));
    writeFileSync(join(SRC, "favicon-16x16.png"), small[0][1]);
    writeFileSync(join(SRC, "favicon-32x32.png"), small[1][1]);
    writeFileSync(join(SRC, "apple-touch-icon.png"), icon(180, { radius: 0 })); // iOS rounds it
    for (const size of [192, 512]) writeFileSync(join(SRC, `android-chrome-${size}x${size}.png`), icon(size));

    const tiles = ["football", "tennis", "basketball", "cricket", "racing", "golf"].map((s, i) => `<div style="border-radius:34px;overflow:hidden">${scene(s, { w: 260, h: 260, key: `o${i}-` })}</div>`).join("");
    const share = `<style>@font-face{font-family:"SN Pro";src:url("file://${join(SRC, "assets", "sn-pro.woff2")}");font-weight:200 900}</style>
      <div style="box-sizing:border-box;width:1200px;height:630px;padding:0 0 0 64px;background:#fff;color:#0b1020;font-family:'SN Pro';display:grid;grid-template-columns:470px 1fr;gap:50px;align-items:center;overflow:hidden">
      <div>${mark({ size: 116 })}<div style="font-size:64px;line-height:1.07;font-weight:750;letter-spacing:-.022em;margin-top:34px">Live sports scores</div><div style="font-size:30px;line-height:1.35;color:#565e72;margin-top:20px">Free, on Mac and iPhone.<br>All Day I Dream About Sports</div></div>
      <div style="display:grid;grid-template-columns:260px 260px 260px;gap:20px;transform:translateY(0)">${tiles}</div></div>`;
    writeFileSync(join(work, "og.png"), shoot(share, 1200, 630));
    execFileSync("sips", ["-s", "format", "jpeg", "-s", "formatOptions", "88", join(work, "og.png"), "--out", join(SRC, "assets", "og-image.jpg")], { stdio: "ignore" });
  }
} finally {
  rmSync(work, { recursive: true, force: true });
}
