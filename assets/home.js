(() => {
  const search = document.querySelector("[data-style-search]");
  const cards = [...document.querySelectorAll("[data-style-card]")];
  const count = document.querySelector("[data-style-count]");
  const empty = document.querySelector("[data-style-empty]");
  if (!search || !cards.length) return;

  const update = () => {
    const query = search.value.trim().toLowerCase();
    let visible = 0;
    cards.forEach(card => {
      const matches = !query || `${card.dataset.search} ${card.textContent}`.toLowerCase().includes(query);
      card.hidden = !matches;
      if (matches) visible++;
    });
    if (count) count.textContent = `${visible} ${visible === 1 ? "style" : "styles"}`;
    if (empty) empty.hidden = visible !== 0;
  };

  search.addEventListener("input", update);
  update();
})();
