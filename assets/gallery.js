(() => {
  const statuses = window.HTTP_STATUS || [];
  const grid = document.querySelector("[data-gallery]");
  const style = document.body.dataset.style;
  if (!grid || !style) return;

  const root = document.body.dataset.root || "";
  const count = document.querySelector("[data-count]");
  const search = document.querySelector("[data-status-search]");
  const empty = document.querySelector("[data-status-empty]");
  const modeButtons = [...document.querySelectorAll("[data-mode]")];
  const filterButtons = [...document.querySelectorAll("[data-status-filter]")];
  let mode = "poster";
  let family = "all";

  const render = () => {
    const query = (search?.value || "").trim().toLowerCase();
    const filtered = statuses.filter(([code, title, note = ""]) => {
      const familyMatch = family === "all" || String(code).startsWith(family);
      const queryMatch = !query || `${code} ${title} ${note}`.toLowerCase().includes(query);
      return familyMatch && queryMatch;
    });
    grid.innerHTML = filtered.map(([code, title, note]) => {
      const image = mode === "poster"
        ? `${root}${style}/status-${code}.png`
        : `${root}${style}/${code}.png`;
      const source = `${root}${style}/status-${code}.png`;
      const details = note ? `<span class="note">${note}</span>` : "";
      return `<article class="status-card status-${String(code)[0]}">
        <a class="art-link" href="${image}" target="_blank" rel="noreferrer" aria-label="Open ${code} ${title} ${mode}">
          <img loading="lazy" src="${image}" alt="${code} ${title}${mode === "poster" ? " meme poster" : " original art without text"}">
        </a>
        <div class="card-caption"><div><span class="code">${code}</span><h2>${title}</h2></div>${details}
          <a class="open-link" href="${source}" target="_blank" rel="noreferrer">Open poster ↗</a>
        </div>
      </article>`;
    }).join("");

    modeButtons.forEach(button => {
      const active = button.dataset.mode === mode;
      button.classList.toggle("active", active);
      button.setAttribute("aria-pressed", String(active));
    });
    filterButtons.forEach(button => {
      const active = button.dataset.statusFilter === family;
      button.classList.toggle("active", active);
      button.setAttribute("aria-pressed", String(active));
    });
    if (count) count.textContent = `${filtered.length} of ${statuses.length} registered status codes`;
    if (empty) empty.hidden = filtered.length !== 0;
  };

  modeButtons.forEach(button => button.addEventListener("click", () => {
    mode = button.dataset.mode;
    render();
  }));
  filterButtons.forEach(button => button.addEventListener("click", () => {
    family = button.dataset.statusFilter;
    render();
  }));
  search?.addEventListener("input", render);
  render();
})();
