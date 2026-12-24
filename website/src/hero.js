/* The moving picture at the top of the home page. The ball goes after the
   cursor, rolling, and wanders when there's no cursor
   to follow. Every few seconds the ground turns into another sport's.
   The page is complete without this file, and nothing here moves for people
   who ask for less motion: they can still pick a sport. */
const stage = document.getElementById("stage"), picker = document.getElementById("picker");
const links = [...picker.querySelectorAll("a")], name = stage.querySelector(".stage-name"), pause = stage.querySelector(".stage-pause");
const still = matchMedia("(prefers-reduced-motion: reduce)");
const STAY = 5200;
const cache = new Map();
let at = 0, turn = 0, timer = 0, stopped = false, seen = false, count = 0;

const load = (id) => {
  if (!cache.has(id)) cache.set(id, fetch(`/assets/art/${innerWidth < 700 ? "square" : "wide"}-${id}.svg`).then((r) => (r.ok ? r.text() : Promise.reject(r.status))));
  return cache.get(id);
};

/* Everything below is in the stage's own pixels, so the ball keeps its place
   when the ground changes under it. */
const layers = new Set();
const ball = { x: 0, y: 0, vx: 0, vy: 0, angle: 0 };
let aim = null, aimed = -1e9, clock = 0, last = 0, frame = 0, W = 0, H = 0;

// Where one picture's ball is, and how its units map to the stage.
const read = (el) => {
  const part = el.querySelector(".ball, .rings"), [x, y, r, tilt] = part.dataset.at.split(",").map(Number);
  return { el, x, y, r, tilt, ball: part.matches(".ball") && part.firstElementChild, rings: [...el.querySelectorAll(".ring")] };
};
const fit = (l) => {
  const box = stage.getBoundingClientRect(), m = l.el.querySelector("svg").getScreenCTM();
  l.k = m.a; l.ox = m.e - box.left; l.oy = m.f - box.top;
  W = box.width; H = box.height;
};

const draw = () => {
  for (const l of layers) {
    const x = (ball.x - l.ox) / l.k, y = (ball.y - l.oy) / l.k;
    if (l.ball) l.ball.setAttribute("transform", `translate(${x.toFixed(1)} ${y.toFixed(1)}) rotate(${(l.tilt + ball.angle).toFixed(1)}) scale(${(l.r / 100).toFixed(4)})`);
    // MMA has no ball: its rings lean toward the cursor, the inner ones most.
    const dx = x - l.x, dy = y - l.y, near = Math.min(1, (l.r * 1.4) / (Math.hypot(dx, dy) || 1)) * 0.12;
    l.rings.forEach((e, i) => e.setAttribute("transform", `translate(${(dx * near * i).toFixed(1)} ${(dy * near * i).toFixed(1)})`));
  }
};

// Puts the ball where the picture has it.
const settle = (l) => Object.assign(ball, { x: l.ox + l.x * l.k, y: l.oy + l.y * l.k, vx: 0, vy: 0, angle: 0 });

const step = (now) => {
  const dt = Math.min(0.032, (now - last) / 1000 || 0.016), l = [...layers].pop(), r = l.r * l.k;
  last = now;
  const following = aim && now - aimed < 2500;
  if (!stopped) clock += dt;
  let to = ball;
  if (following) to = aim;
  else if (!stopped) to = { x: W * (0.5 + 0.3 * Math.sin(clock * 0.55 + 0.6)), y: H * (0.47 + 0.2 * Math.sin(clock * 0.83 + 5.9)) };
  const x = Math.min(W - r * 0.6, Math.max(r * 0.6, to.x)), y = Math.min(H - r * 0.6, Math.max(r * 0.6, to.y));
  const pull = following ? 14 : 1.6, drag = following ? 5.4 : 2.6;
  ball.vx += ((x - ball.x) * pull - ball.vx * drag) * dt;
  ball.vy += ((y - ball.y) * pull - ball.vy * drag) * dt;
  const dx = ball.vx * dt, dy = ball.vy * dt;
  ball.x += dx; ball.y += dy;
  ball.angle += (dx / r) * 57.3;
  draw();
  const resting = stopped && !following && Math.hypot(ball.vx, ball.vy) < 2;
  frame = seen && !still.matches && !document.hidden && !resting ? requestAnimationFrame(step) : 0;
};
const run = () => { if (!frame && seen && !still.matches && !document.hidden) { last = 0; frame = requestAnimationFrame(step); } };

const chase = (e) => {
  if (still.matches) return;
  const box = stage.getBoundingClientRect();
  aim = { x: e.clientX - box.left, y: e.clientY - box.top };
  aimed = performance.now();
  run();
};
stage.addEventListener("pointermove", chase, { passive: true });
stage.addEventListener("pointerdown", chase, { passive: true });

const show = async (index, moving = !still.matches) => {
  const link = links[index], id = link.dataset.sport, mine = ++turn;
  let svg;
  try { svg = await load(id); } catch { return; }
  if (mine !== turn) return;
  at = index;
  const layer = document.createElement("div");
  layer.className = "layer";
  // Ids have to stay unique while two pictures overlap.
  const key = `h${++count}-`;
  layer.innerHTML = svg.replace(/id="s/g, `id="${key}`).replace(/url\(#s/g, `url(#${key}`);
  const old = stage.querySelectorAll(".layer");
  old[old.length - 1].after(layer);
  name.textContent = link.textContent;
  name.href = link.href;
  links.forEach((l, i) => l.classList.toggle("on", i === index));
  const next = read(layer);
  fit(next);
  if (moving) {
    layers.add(next);
    draw();
    const from = `${ball.x.toFixed()}px ${ball.y.toFixed()}px`;
    await layer.animate([{ clipPath: `circle(0px at ${from})` }, { clipPath: `circle(${Math.hypot(W, H).toFixed()}px at ${from})` }], { duration: 750, easing: "cubic-bezier(.6,0,.2,1)" }).finished.catch(() => {});
  } else { layers.clear(); layers.add(next); settle(next); }
  for (const l of layers) if (l !== next && [...old].includes(l.el)) layers.delete(l);
  old.forEach((l) => l.remove());
};

const wait = () => {
  clearTimeout(timer);
  if (stopped || !seen || still.matches || document.hidden) return;
  load(links[(at + 1) % links.length].dataset.sport).catch(() => {});
  timer = setTimeout(async () => { await show((at + 1) % links.length); wait(); }, STAY);
};

links.forEach((l, i) => {
  const choose = () => { if (i !== at) { show(i); wait(); } };
  l.addEventListener("pointerenter", (e) => { if (e.pointerType === "mouse") choose(); });
  l.addEventListener("focus", choose);
});
links[0].classList.add("on");
pause.addEventListener("click", () => {
  stopped = !stopped;
  pause.classList.toggle("stopped", stopped);
  pause.setAttribute("aria-label", stopped ? "Play the pictures" : "Pause the pictures");
  wait();
  run();
});
const motion = () => { pause.hidden = still.matches; wait(); run(); };
still.addEventListener("change", motion);
document.addEventListener("visibilitychange", () => { wait(); run(); });
new IntersectionObserver(([e]) => { seen = e.isIntersecting; wait(); run(); }, { threshold: 0.3 }).observe(stage);
const first = read(stage.querySelector(".layer"));
fit(first);
layers.add(first);
settle(first);
new ResizeObserver(() => { for (const l of layers) fit(l); if (still.matches) return; draw(); }).observe(stage);
motion();
