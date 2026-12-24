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
