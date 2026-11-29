(() => {
  const { CATEGORIES, DIRECTION, Classification } = window.Swifty;
  const COLORS = { Peak: 'var(--peak)', Easy: 'var(--easy)', Midfield: 'var(--midfield)', Thrash: 'var(--thrash)' };
  const ARROWS = { Peak: '→', Easy: '←', Midfield: '↑', Thrash: '↓' };
  const KEYS = { ArrowRight: 'Peak', ArrowLeft: 'Easy', ArrowUp: 'Midfield', ArrowDown: 'Thrash' };
  const THRESHOLD = 110;
  const $ = (id) => document.getElementById(id);

  let tracks = [], cls = new Classification(), current = null, dragging = false;
  const audio = $('audio');

  const byId = (id) => tracks.find((t) => t.id === id);
  const unsorted = () => tracks.filter((t) => !cls.categoryOf(t.id));
  const say = (m) => { $('msg').textContent = m || ''; };

  function render() {
    const counts = $('counts');
    counts.textContent = '';
    for (const c of CATEGORIES) {
      const sp = document.createElement('span');
      sp.textContent = `${ARROWS[c]} ${c} ${cls.count(c)}`;
      sp.style.color = COLORS[c];
      counts.appendChild(sp);
    }
    const list = $('list');
    list.innerHTML = '';
    for (const t of tracks) {
      const li = document.createElement('li');
      if (t.id === current) li.className = 'sel';
      const c = cls.categoryOf(t.id);
      const left = document.createElement('div');
      const name = document.createElement('div'); name.textContent = t.title;
      left.appendChild(name);
      if (t.artist) { const s = document.createElement('small'); s.textContent = t.artist; left.appendChild(s); }
      li.appendChild(left);
      if (c) { const tag = document.createElement('span'); tag.className = 'tag'; tag.textContent = c; tag.style.background = COLORS[c]; li.appendChild(tag); }
      li.onclick = () => select(t.id, true);
      list.appendChild(li);
    }
    $('buttons').innerHTML = '';
    for (const c of CATEGORIES) {
      const b = document.createElement('button');
      b.textContent = `${ARROWS[c]} ${c}`; b.style.background = COLORS[c];
      b.disabled = !canClassify(); b.onclick = () => classify(c);
      $('buttons').appendChild(b);
    }
    $('undo').disabled = cls.total === 0;
    $('export').disabled = cls.total === 0;
    $('play').disabled = !current;
    renderCard();
  }

  function canClassify() { return !!current && !cls.categoryOf(current); }

  function renderCard() {
    const stage = $('stage');
    stage.innerHTML = '';
    const t = current && byId(current);
    if (t && canClassify()) {
      const card = document.createElement('div'); card.id = 'card';
      const hint = document.createElement('div'); hint.className = 'hint';
      const h = document.createElement('h2'); h.textContent = t.title;
      card.append(hint, h);
      if (t.artist) { const a = document.createElement('div'); a.textContent = t.artist; card.appendChild(a); }
      stage.appendChild(card);
      attachDrag(card, hint);
    } else {
      const p = document.createElement('p');
      p.textContent = !tracks.length ? 'Wähle einen Ordner mit MP3-Dateien.' : (unsorted().length ? 'Titel in der Liste wählen.' : 'Alles sortiert – jetzt XML exportieren.');
      stage.appendChild(p);
    }
  }

  function categoryFor(dx, dy) {
    if (Math.max(Math.abs(dx), Math.abs(dy)) < THRESHOLD) return null;
    if (Math.abs(dx) >= Math.abs(dy)) return DIRECTION[dx > 0 ? 'right' : 'left'];
    return DIRECTION[dy < 0 ? 'up' : 'down'];
  }

  function attachDrag(card, hint) {
    let sx = 0, sy = 0;
    card.addEventListener('pointerdown', (e) => { dragging = true; sx = e.clientX; sy = e.clientY; card.setPointerCapture(e.pointerId); card.style.cursor = 'grabbing'; });
    card.addEventListener('pointermove', (e) => {
      if (!dragging) return;
      const dx = e.clientX - sx, dy = e.clientY - sy;
      card.style.transform = `translate(${dx}px,${dy}px) rotate(${dx / 18}deg)`;
      const c = categoryFor(dx, dy);
      hint.style.display = c ? 'flex' : 'none';
      if (c) { hint.textContent = c.toUpperCase(); hint.style.background = COLORS[c] + '55'; hint.style.color = COLORS[c]; }
    });
    const end = (e) => {
      if (!dragging) return; dragging = false; card.style.cursor = 'grab';
      const dx = e.clientX - sx, dy = e.clientY - sy;
      const c = categoryFor(dx, dy);
      if (c) { card.style.transition = 'transform .18s ease-out'; card.style.transform = `translate(${dx * 6}px,${dy * 6}px)`; setTimeout(() => classify(c), 180); }
      else { card.style.transition = 'transform .2s'; card.style.transform = ''; hint.style.display = 'none'; setTimeout(() => (card.style.transition = ''), 220); }
    };
    card.addEventListener('pointerup', end);
    card.addEventListener('pointercancel', end);
  }

  function select(id, play) {
    current = id; render();
    const t = byId(id);
    if (t && play) { audio.src = t.url; audio.play().catch((e) => say('Wiedergabe nicht möglich: ' + e.message)); }
  }

  function classify(category) {
    if (!canClassify()) return;
    const id = current;
    cls.assign(id, category);
    const idx = tracks.findIndex((t) => t.id === id);
    const rest = unsorted();
    const next = rest.find((t) => tracks.indexOf(t) > idx) || rest[0];
    if (next) select(next.id, true); else { audio.pause(); current = null; render(); }
  }

  function undo() { const id = cls.undo(); if (id !== undefined) select(id, true); }

  $('pick').onclick = async () => {
    const r = await window.swiftyApi.pickFolder();
    if (!r) return;
    audio.pause(); cls = new Classification(); tracks = r.tracks; current = null;
    say(tracks.length ? `${tracks.length} Titel aus „${r.folder}“` : `Keine MP3-Dateien in „${r.folder}“ gefunden.`);
    if (tracks.length) select(tracks[0].id, true); else render();
  };
  $('undo').onclick = undo;
  $('export').onclick = async () => {
    try {
      const r = await window.swiftyApi.exportXml({ tracks, history: cls.toJSON().history });
      say(r.saved ? 'Gespeichert: ' + r.path : '');
    } catch (e) { say('Export fehlgeschlagen: ' + e.message); }
  };
  $('play').onclick = () => { if (!audio.src && current) select(current, true); else if (audio.paused) audio.play(); else audio.pause(); };
  audio.onplay = () => ($('play').textContent = '⏸'); audio.onpause = () => ($('play').textContent = '▶︎');
  audio.ontimeupdate = () => { if (audio.duration) $('seek').value = (audio.currentTime / audio.duration) * 1000; };
  audio.onerror = () => say('Datei konnte nicht abgespielt werden.');
  $('seek').oninput = (e) => { if (audio.duration) audio.currentTime = (e.target.value / 1000) * audio.duration; };

  window.addEventListener('keydown', (e) => {
    if (e.target.tagName === 'INPUT') return;
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'z') { e.preventDefault(); undo(); }
    else if (KEYS[e.key]) { e.preventDefault(); classify(KEYS[e.key]); }
    else if (e.code === 'Space') { e.preventDefault(); $('play').click(); }
  });

  render();
})();
