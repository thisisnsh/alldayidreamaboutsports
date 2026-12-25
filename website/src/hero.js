/* The picture at the top of the home page. A match is on, then something
   happens in it: the alert drops from the notch, and the score changes on the
   Mac and the iPhone together. Then it's the next sport's turn.
   The teams are real, the scores are thrown new each time (app.js).
   The page is complete without this file, and nothing here moves for people who
   ask for less motion: they can still pick a sport. */
import { matchFor, amongOthers, colorsOf, dropHtml, dropColor, pinsHtml, listHtml } from "/app.js";
import GAMES from "/sides.js";

const duo = document.getElementById("duo"), pause = document.getElementById("pause");
const links = [...document.querySelectorAll("#picker a")], root = document.documentElement;
const [drop, pins, list] = [".drop", ".pins", ".list"].map((s) => duo.querySelector(s));
const still = matchMedia("(prefers-reduced-motion: reduce)");
const BEFORE = 1300, STAY = 6800;
let at = 0, stopped = false, seen = false, landing = 0, leaving = 0;

const matchOf = (sport) => { const { sport: id, ...game } = GAMES[sport]; return matchFor(id, game); };
const draw = (m, how) => { pins.innerHTML = pinsHtml(m, how); list.innerHTML = listHtml(m, how); };
const next = () => {
  clearTimeout(leaving);
  if (!stopped && seen && !still.matches && !document.hidden) leaving = setTimeout(() => show((at + 1) % links.length), STAY);
};
const show = (index) => {
  const m = amongOthers(matchOf(links[index].dataset.sport), matchOf), [a, b] = colorsOf(m), moving = !still.matches;
  at = index;
  clearTimeout(landing);
  links.forEach((l, i) => l.classList.toggle("on", i === index));
  root.style.setProperty("--a", a);
  root.style.setProperty("--b", b);
  const land = () => {
    drop.style.setProperty("--t", dropColor(m));
    drop.innerHTML = dropHtml(m);
    drop.classList.remove("up");
    draw(m, { fresh: moving });
  };
  if (moving) {
    drop.classList.add("up");
    draw(m, { before: true });
    landing = setTimeout(land, BEFORE);
  } else land();
  next();
};

links.forEach((l, i) => {
  const choose = () => { if (i !== at) show(i); };
  l.addEventListener("pointerenter", (e) => { if (e.pointerType === "mouse") choose(); });
  l.addEventListener("focus", choose);
});
links[0].classList.add("on");
pause.addEventListener("click", () => {
  stopped = !stopped;
  pause.classList.toggle("stopped", stopped);
  pause.setAttribute("aria-label", stopped ? "Play the pictures" : "Pause the pictures");
  next();
});
const motion = () => { pause.hidden = still.matches; next(); };
still.addEventListener("change", motion);
document.addEventListener("visibilitychange", next);
new IntersectionObserver(([e]) => { seen = e.isIntersecting; next(); }, { threshold: 0.2 }).observe(duo);
motion();
