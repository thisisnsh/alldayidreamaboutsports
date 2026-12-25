/* Another match on every visit. The page arrives with one drawn by the build;
   this throws a new score and new opponents, all from the page's own sport. A
   team's page keeps its team on the left. Nothing breaks without this file. */
import * as app from "/app.js";

const data = document.getElementById("game");
if (data) {
  const { sport, ...game } = JSON.parse(data.textContent), m = app.matchFor(sport, game), [a, b] = app.colorsOf(m);
  for (const el of document.querySelectorAll("[data-paint]")) { el.style.setProperty("--a", a); el.style.setProperty("--b", b); }
  for (const el of document.querySelectorAll("[data-screen]")) el.innerHTML = app[el.dataset.screen](m);
}
