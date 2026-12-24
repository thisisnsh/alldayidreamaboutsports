/* The menu on small screens, and the search on /teams/. Everything on the site
   works without this file. */
(() => {
  const toggle = document.getElementById("nav-toggle");
  const links = document.getElementById("nav-links");
  if (!toggle || !links) return;
  const set = (open) => {
    links.classList.toggle("open", open);
    toggle.setAttribute("aria-expanded", String(open));
    toggle.setAttribute("aria-label", open ? "Close menu" : "Open menu");
  };
  toggle.addEventListener("click", () => set(!links.classList.contains("open")));
  links.addEventListener("click", (e) => { if (e.target.closest("a")) set(false); });
  document.addEventListener("keydown", (e) => {
    if (e.key !== "Escape" || !links.classList.contains("open")) return;
    set(false);
    toggle.focus();
  });
})();

(() => {
  const input = document.getElementById("team-search");
  const count = document.getElementById("search-count");
  if (!input || !count) return;
  const plain = (text) => text.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().trim();
  const groups = [...document.querySelectorAll("[data-team-group]")].map((group) => ({
    group,
    name: plain(group.querySelector("h2").textContent),
    jump: document.querySelector(`.jumps a[href="#${group.id}"]`),
    teams: [...group.querySelectorAll(".teams li")].map((item) => ({ item, name: plain(item.dataset.searchName) })),
  }));
  const filter = () => {
    const query = plain(input.value);
    let found = 0;
    for (const { group, name, jump, teams } of groups) {
      let shown = 0;
      for (const team of teams) {
        const show = !query || team.name.includes(query) || name.includes(query);
        team.item.hidden = !show;
        if (show) shown++;
      }
      group.hidden = !shown;
      if (jump) jump.hidden = !shown;
      found += shown;
    }
    count.textContent = found ? `${found} ${found === 1 ? "team" : "teams"}` : "Nothing by that name here. The app has many more teams than this page.";
  };
  input.addEventListener("input", filter);
  input.closest(".search-box").hidden = false;
  // A link such as /teams/?q=lakers arrives with the search filled in.
  input.value = new URLSearchParams(location.search).get("q") || "";
  filter();
})();

/* Home: the alert under the notch comes and goes, and brings its ground along. */
(() => {
  const mac = document.getElementById("mac-screen");
  if (!mac || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  const alerts = [["Goal", "Reds 2 – 1 Blues"], ["Wicket", "Reds 184/6, 17.2 overs"], ["Close finish", "Reds 98 – 96 Blues"], ["Home run", "Reds 3 – 2 Blues"]];
  const pins = [["2 – 1", "67′"], ["2 – 1", "71′"], ["2 – 1", "74′"], ["3 – 1", "78′"]];
  const pill = mac.querySelector(".pill"), grounds = mac.querySelectorAll(".ground"), pin = mac.querySelector(".pin");
  let at = 0, timer = 0;
  const wait = (ms, then) => { timer = setTimeout(then, ms); };
  const hide = () => { pill.classList.add("up"); wait(900, show); };
  const show = () => {
    at = (at + 1) % alerts.length;
    grounds.forEach((g, i) => g.classList.toggle("on", i === at));
    [pill.firstChild.textContent, pill.lastChild.textContent] = alerts[at];
    [pin.querySelector("span").textContent, pin.querySelector("small").textContent] = pins[at];
    wait(500, () => { pill.classList.remove("up"); wait(3800, hide); });
  };
  new IntersectionObserver(([e]) => {
    clearTimeout(timer);
    pill.classList.remove("up");
    if (e.isIntersecting) wait(3200, hide);
  }, { threshold: 0.35 }).observe(mac);
})();
