// The top of the home page: a ball rolls over the moment painted on the ground,
// and every few seconds the ground turns into another sport's. Without WebGL,
// with reduced motion or with data saving on, the still picture stays.
import { program, turn, times } from "./field.js";

const FIELDS = [
  ["football", 0, ["GOAL"]], ["cricket", 1, ["WICKET"]], ["american-football", 4, ["TOUCH", "DOWN"]],
  ["tennis", 2, ["SET", "WON"]], ["hockey", 7, ["SHOOT", "OUT"]], ["basketball", 3, ["OVER", "TIME"]],
  ["rugby-union", 8, ["TRY"]], ["baseball", 6, ["HOME", "RUN"]], ["racing", 5, ["NEW", "LEADER"]],
  ["rugby-league", 11, ["RED", "CARD"]], ["golf", 9, ["WINNER"]], ["mma", 10, ["RESULT"]],
  ["australian-football", 12, ["FIRST", "BOUNCE"]],
];
const RADIUS = { basketball: 0.42, golf: 0.2, "american-football": 0.32, "rugby-union": 0.33, "rugby-league": 0.32, "australian-football": 0.32, racing: 0.32, hockey: 0.3, baseball: 0.3, tennis: 0.29, cricket: 0.29 };
const LONG = new Set([4, 8, 11, 12]); // these roll about their long axis
const HOLD = 6, WIPE = 1.1;
const WIDTHS = ["ultra-condensed", "extra-condensed", "condensed", "semi-condensed", "normal", "semi-expanded", "expanded", "extra-expanded"];

const hero = document.getElementById("hero");
const canvas = document.getElementById("field");
const still = matchMedia("(prefers-reduced-motion: reduce)").matches || navigator.connection?.saveData;
if (hero && canvas && !still) start().catch(() => canvas.remove());

/** The word as white letters, stretched to fill the ground like field paint. */
function letters(lines, W, H) {
  const c = document.createElement("canvas");
  c.width = W; c.height = H;
  const x = c.getContext("2d");
  const tall = W < H * 1.2;
  if (tall && lines.length === 1 && lines[0].length > 4) lines = [lines[0].slice(0, 3), lines[0].slice(3)];
  const bw = W * 0.91, bh = H * (lines.length > 1 ? 0.76 : tall ? 0.5 : 0.64), gap = H * 0.035;
  const lh = (bh - gap * (lines.length - 1)) / lines.length;
  x.fillStyle = "#fff";
  lines.forEach((word, n) => {
    let best;
    const setFont = (stretch) => { x.font = `900 ${stretch} 400px Anybody`; x.letterSpacing = word.length > 5 ? "26px" : "14px"; };
    for (const stretch of WIDTHS) {
      setFont(stretch);
      const m = x.measureText(word), w = m.actualBoundingBoxRight + m.actualBoundingBoxLeft, h = x.measureText("H").actualBoundingBoxAscent;
      const off = Math.abs(Math.log((bw / w) / (lh / h)));
      if (!best || off < best.off) best = { off, stretch, w, h, left: m.actualBoundingBoxLeft };
    }
    setFont(best.stretch);
    const sx = bw / best.w, sy = Math.min(lh / best.h, sx * 1.9);
    x.setTransform(sx, 0, 0, sy, (W - bw) / 2 + best.left * sx, (H - bh) / 2 + n * (lh + gap) + lh / 2 + (best.h * sy) / 2);
    x.fillText(word, 0, 0);
  });
  return c;
}

async function start() {
  const gl = canvas.getContext("webgl", { antialias: false, alpha: false, powerPreference: "low-power" });
  if (!gl) throw 0;
  await Promise.all(WIDTHS.map((w) => document.fonts.load(`900 ${w} 100px Anybody`, "GOAL")));
  const quad = gl.createBuffer();
  gl.bindBuffer(gl.ARRAY_BUFFER, quad);
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0);

  const texture = (W, H, source) => {
    const t = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, t);
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true);
    if (source) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, source);
    else gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, W, H, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
    for (const [k, v] of [[gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE], [gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
    return t;
  };
  const use = (p, W, H) => {
    gl.useProgram(p);
    const a = gl.getAttribLocation(p, "a");
    gl.enableVertexAttribArray(a);
    gl.vertexAttribPointer(a, 2, gl.FLOAT, false, 0, 0);
    gl.uniform2f(gl.getUniformLocation(p, "uRes"), W, H);
    gl.uniform1f(gl.getUniformLocation(p, "uZoom"), 2);
  };
  const ready = new Map();
  let W = 0, H = 0;

  // Draw one ground, once.
  function lay(i) {
    if (ready.has(i)) return ready.get(i);
    const [name, sport, words] = FIELDS[i];
    const bake = program(gl, sport, 1, "BAKE");
    use(bake, W, H);
    gl.viewport(0, 0, W, H);
    const at = (n) => gl.getUniformLocation(bake, n);
    gl.activeTexture(gl.TEXTURE0);
    const word = texture(W, H, letters(words, W, H));
    gl.uniform1i(at("uWord"), 0);
    gl.uniform1f(at("uHasWord"), 1);
    gl.uniform1f(at("uKerb"), name === "racing" ? W / H - 1.38 : name === "american-football" ? W / H - 1.05 : 0);
    const out = [2, 3].map((mode) => {
      const t = texture(W, H);
      const f = gl.createFramebuffer();
      gl.bindFramebuffer(gl.FRAMEBUFFER, f);
      gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t, 0);
      gl.bindTexture(gl.TEXTURE_2D, word);
      gl.uniform1f(at("uMode"), mode);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
      gl.deleteFramebuffer(f);
      return t;
    });
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.deleteTexture(word);
    gl.deleteProgram(bake);
    const p = program(gl, sport, 1, "LIVE");
    const u = {};
    for (const n of ["uRes", "uBall", "uR", "uRoll", "uRot", "uZoom", "uTime", "uCol", "uNrm"]) u[n] = gl.getUniformLocation(p, n);
    const field = { name, sport, p, u, col: out[0], nrm: out[1], r: (RADIUS[name] || 0.34) * (W < H * 1.2 ? 0.86 : 1) };
    ready.set(i, field);
    return field;
  }
  function size() {
    const scale = Math.min(devicePixelRatio || 1, 1.5, 2000 / hero.clientWidth);
    const w = Math.round(hero.clientWidth * scale), h = Math.round(hero.clientHeight * scale);
    if (Math.abs(w - W) < 3 && Math.abs(h - H) < 60) return;
    W = canvas.width = w; H = canvas.height = h;
    for (const f of ready.values()) { gl.deleteTexture(f.col); gl.deleteTexture(f.nrm); gl.deleteProgram(f.p); }
    ready.clear();
  }

  const ball = { x: 0.9, y: -0.3, vx: 0, vy: 0, yaw: 0.4, spin: 0, rot: turn([-0.5, 1.1, 0]) };
  let aim = null, aimed = 0, now = 0, since = 0, current = 0, next = null, wipe = 0, last = 0, seen = true, running = true, frame = 0;
  hero.addEventListener("pointermove", (e) => {
    const b = canvas.getBoundingClientRect();
    aim = [((e.clientX - b.left - b.width / 2) / b.height) * 2, (-(e.clientY - b.top - b.height / 2) / b.height) * 2];
    aimed = now;
  }, { passive: true });

  function step(dt) {
    const edge = W / H;
    const wander = [Math.sin(now * 0.42 + 1.1) * edge * 0.66, Math.sin(now * 0.63 + 3.7) * 0.42];
    const to = aim && now - aimed < 2.5 ? aim : wander;
    const pull = to === aim ? 5 : 1.6;
    ball.vx += ((to[0] - ball.x) * pull - ball.vx * 2.6) * dt;
    ball.vy += ((to[1] - ball.y) * pull - ball.vy * 2.6) * dt;
    const dx = ball.vx * dt, dy = ball.vy * dt;
    ball.x += dx; ball.y += dy;
    return [dx, dy];
  }
  function draw(f, from, to) {
    if (to <= from) return;
    use(f.p, W, H);
    gl.scissor(from, 0, to - from, H);
    const long = LONG.has(f.sport);
    const yaw = long ? ball.yaw : 0, rot = long ? turn([-ball.spin / f.r, 0, 0]) : ball.rot;
    gl.uniform2f(f.u.uBall, ball.x, ball.y);
    gl.uniform1f(f.u.uR, f.r);
    gl.uniform3f(f.u.uRoll, ball.spin * 0.6, 0, yaw);
    gl.uniformMatrix3fv(f.u.uRot, false, rot);
    gl.uniform1f(f.u.uTime, now % 10);
    gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, f.col); gl.uniform1i(f.u.uCol, 0);
    gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, f.nrm); gl.uniform1i(f.u.uNrm, 1);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
  }
  const link = document.getElementById("hero-sport");
  const label = () => { const [name] = FIELDS[current]; const s = JSON.parse(hero.dataset.sports)[name]; link.href = `/sports/${s[0]}/`; link.textContent = s[1]; };

  function tick(t) {
    frame = 0;
    if (!seen || !running) return;
    const dt = Math.min(0.04, (t - last) / 1000 || 0.016);
    last = t; now += dt; since += dt;
    const d = step(dt);
    // A ball that moves by d has turned by d / radius about the axis across it.
    ball.rot = times(ball.rot, turn([d[1] / 0.33, -d[0] / 0.33, 0]));
    const go = Math.hypot(d[0], d[1]);
    if (go > 1e-5) {
      const head = Math.atan2(d[1], d[0]) + Math.PI / 2;
      let off = ((-head - ball.yaw) % Math.PI + Math.PI * 1.5) % Math.PI - Math.PI / 2;
      ball.yaw += off * Math.min(1, dt * 1.6);
      ball.spin += go;
    }
    if (next === null && since > HOLD) { next = (current + 1) % FIELDS.length; wipe = 0; lay(next); }
    if (next !== null) wipe += dt / WIPE;
    const k = Math.min(1, wipe), ease = k < 0.5 ? 4 * k ** 3 : 1 - (-2 * k + 2) ** 3 / 2;
    const x = next === null ? W : Math.round(W * (1 - ease));
    const here = lay(current), there = next === null ? null : lay(next);
    gl.viewport(0, 0, W, H);
    gl.enable(gl.SCISSOR_TEST);
    draw(here, 0, x);
    if (there) draw(there, x, W);
    gl.disable(gl.SCISSOR_TEST);
    if (next !== null && k === 1) {
      const old = ready.get(current);
      gl.deleteTexture(old.col); gl.deleteTexture(old.nrm); gl.deleteProgram(old.p);
      ready.delete(current);
      current = next; next = null; since = 0; wipe = 0;
      label();
    }
    canvas.classList.add("on");
    frame = requestAnimationFrame(tick);
  }
  const wake = () => { if (!frame && seen && running) { last = performance.now(); frame = requestAnimationFrame(tick); } };
  new ResizeObserver(() => { size(); wake(); }).observe(hero);
  new IntersectionObserver(([e]) => { seen = e.isIntersecting; wake(); }).observe(hero);
  canvas.addEventListener("webglcontextlost", () => { running = false; canvas.remove(); });
  const pause = document.getElementById("hero-pause");
  pause.hidden = false;
  pause.addEventListener("click", () => {
    running = !running;
    pause.setAttribute("aria-pressed", String(!running));
    pause.textContent = running ? "Pause" : "Play";
    wake();
  });
  size();
  wake();
}
