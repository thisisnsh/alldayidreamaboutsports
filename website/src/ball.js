/* The picture at the top of a sport's page. Its ball goes after the cursor,
   rolling, and rolls home when the cursor leaves. MMA has no ball, so its rings
   lean toward the cursor instead. Nothing moves for people who ask for less
   motion. */
const stage = document.getElementById("stage"), svg = stage.querySelector("svg");
const still = matchMedia("(prefers-reduced-motion: reduce)");
const part = svg.querySelector(".ball, .rings"), rings = [...svg.querySelectorAll(".ring")];
const [x0, y0, r, tilt] = part.dataset.at.split(",").map(Number);
const ball = { x: x0, y: y0, vx: 0, vy: 0, angle: 0 };
let aim = null, last = 0, frame = 0;

// The cursor and the picture's visible edges, in the picture's own units.
const inside = (x, y) => new DOMPoint(x, y).matrixTransform(svg.getScreenCTM().inverse());

const draw = () => {
  if (rings.length) {
    const dx = ball.x - x0, dy = ball.y - y0, near = Math.min(1, (r * 1.4) / (Math.hypot(dx, dy) || 1)) * 0.12;
    rings.forEach((e, i) => e.setAttribute("transform", `translate(${(dx * near * i).toFixed(1)} ${(dy * near * i).toFixed(1)})`));
  } else part.firstElementChild.setAttribute("transform", `translate(${ball.x.toFixed(1)} ${ball.y.toFixed(1)}) rotate(${(tilt + ball.angle).toFixed(1)}) scale(${(r / 100).toFixed(4)})`);
};
const step = (now) => {
  const dt = Math.min(0.032, (now - last) / 1000 || 0.016), box = stage.getBoundingClientRect();
  last = now;
  const a = inside(box.left, box.top), b = inside(box.right, box.bottom), keep = (v, from, to) => Math.min(to - r * 0.6, Math.max(from + r * 0.6, v));
  const to = aim || { x: x0, y: y0 }, x = aim ? keep(to.x, a.x, b.x) : x0, y = aim ? keep(to.y, a.y, b.y) : y0;
  const pull = aim ? 14 : 5, drag = aim ? 5.4 : 4;
  ball.vx += ((x - ball.x) * pull - ball.vx * drag) * dt;
  ball.vy += ((y - ball.y) * pull - ball.vy * drag) * dt;
  ball.x += ball.vx * dt;
  ball.y += ball.vy * dt;
  ball.angle += ((ball.vx * dt) / r) * 57.3;
  draw();
  const resting = Math.hypot(ball.vx, ball.vy) < 2 && Math.hypot(x - ball.x, y - ball.y) < 1;
  frame = resting || still.matches ? 0 : requestAnimationFrame(step);
};
const run = () => { if (!frame && !still.matches) { last = 0; frame = requestAnimationFrame(step); } };
const chase = (e) => { aim = inside(e.clientX, e.clientY); run(); };
stage.addEventListener("pointermove", chase, { passive: true });
stage.addEventListener("pointerdown", chase, { passive: true });
stage.addEventListener("pointerleave", () => { aim = null; run(); });
stage.addEventListener("pointercancel", () => { aim = null; run(); });
