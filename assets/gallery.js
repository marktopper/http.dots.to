(() => {
  const statuses = window.HTTP_STATUS;
  const grid = document.querySelector("[data-gallery]");
  const style = document.body.dataset.style;
  if (!grid || !style) return;

  const root = document.body.dataset.root || "";
  const modeButtons = [...document.querySelectorAll("[data-mode]")];
  let mode = "poster";
  const render = () => {
    grid.innerHTML = statuses.map(([code, title, note]) => {
      const image = mode === "poster"
        ? `${root}${style}/${code}.jpg`
        : `${root}${style}/originals/${code}.png`;
      const source = `${root}${style}/${code}.jpg`;
      const details = note ? `<span class="note">${note}</span>` : "";
      return `<article class="status-card"><a class="art-link" href="${image}" target="_blank" rel="noreferrer" aria-label="Open ${code} ${title} ${mode}"><img loading="lazy" src="${image}" alt="${code} ${title}${mode === "poster" ? " meme poster" : " original art without text"}"></a><div class="card-caption"><div><span class="code">${code}</span><h2>${title}</h2></div>${details}<a class="open-link" href="${source}" target="_blank" rel="noreferrer">Open poster ↗</a></div></article>`;
    }).join("");
    modeButtons.forEach(button => {
      const active = button.dataset.mode === mode;
      button.classList.toggle("active", active);
      button.setAttribute("aria-pressed", String(active));
    });
    document.querySelector("[data-count]").textContent = `${statuses.length} registered status codes`;
  };
  modeButtons.forEach(button => button.addEventListener("click", () => {
    mode = button.dataset.mode;
    render();
  }));
  render();
})();
