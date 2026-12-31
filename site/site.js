// Sprache: Deutsch steht im HTML, Englisch in data-en. Die Wahl bleibt gespeichert.
(() => {
  const nodes = [...document.querySelectorAll("[data-en]")].map((el) => [el, el.innerHTML, el.dataset.en]);
  const attrs = [...document.querySelectorAll("[data-en-alt]")].map((el) => [el, el.alt, el.dataset.enAlt]);
  const title = [document.title, document.documentElement.dataset.enTitle];
  const button = document.querySelector(".lang");
  let lang;
  const store = { get: () => { try { return localStorage.lang; } catch { return null; } }, set: (v) => { try { localStorage.lang = v; } catch {} } };
  const show = (next) => {
    lang = next;
    const en = lang === "en";
    document.documentElement.lang = lang;
    document.title = en ? title[1] : title[0];
    for (const [el, de, text] of nodes) el.innerHTML = en ? text : de;
    for (const [el, de, text] of attrs) el.alt = en ? text : de;
    button.textContent = en ? "Deutsch" : "English";
  };
  button.addEventListener("click", () => { show(lang === "en" ? "de" : "en"); store.set(lang); });
  show(store.get() || (navigator.language.startsWith("de") ? "de" : "en"));

  for (const b of document.querySelectorAll("[data-copy]")) b.addEventListener("click", async () => {
    const code = document.getElementById(b.dataset.copy);
    const label = (de, en) => (b.textContent = lang === "en" ? en : de);
    try { await navigator.clipboard.writeText(code.textContent); label("Kopiert", "Copied"); }
    catch { getSelection().selectAllChildren(code); label("Markiert", "Selected"); }
    setTimeout(() => label("Kopieren", "Copy"), 1800);
  });
})();
