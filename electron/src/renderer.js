(() => {
  const S = window.Swifty;
  const api = window.swiftyApi;
  const { CATEGORIES } = S;
  const ARROW = { Peak: '→', Easy: '←', Midfield: '↑', Thrash: '↓' };
  const THRESHOLD = 100;
  const $ = (id) => document.getElementById(id);
  const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; return e; };

  if (api.platform === 'darwin') document.body.classList.add('mac');

  let tracks = [];
  let cls = new S.Classification();
  let folderPath = null;
  let current = null;
  let filter = 'all';
  let query = '';
  let jumpStep = 0;
  const rows = new Map();
  const audio = $('audio');

  // ---------- Einstellungen (nur Komfort, die App läuft auch ohne) ----------
  const store = {
    get(k, d) { try { const v = localStorage.getItem('swifty.' + k); return v === null ? d : JSON.parse(v); } catch { return d; } },
    set(k, v) { try { localStorage.setItem('swifty.' + k, JSON.stringify(v)); } catch { /* egal */ } },
  };
  $('vol').value = store.get('vol', 85);
  $('preview').checked = store.get('preview', true);

  const byId = (id) => tracks.find((t) => t.id === id);
  const say = (m, ms = 5000) => { const n = $('msg'); n.textContent = m || ''; clearTimeout(say.t); if (m && ms) say.t = setTimeout(() => { if (n.textContent === m) n.textContent = ''; }, ms); };
  const fill = (input) => input.style.setProperty('--fill', ((input.value - input.min) / (input.max - input.min)) * 100 + '%');

  // ---------- Speichern ----------
  let saveTimer;
  function persist() {
    clearTimeout(saveTimer);
    saveTimer = setTimeout(() => { if (folderPath) api.saveSession({ folderPath, history: cls.toJSON().history }); }, 250);
  }

  // ---------- Ordner laden ----------
  async function openFolder(p) {
    if (!p) return;
    const r = await api.openFolder(p);
    if (r.error) { say(r.error); return; }
    audio.pause(); audio.removeAttribute('src');
    folderPath = r.folderPath;
    tracks = r.tracks;
    cls = S.Classification.fromJSON({ history: r.history });
    filter = 'all'; query = ''; $('search').value = '';
    current = (S.nextOpen(tracks, cls, null) || tracks[0] || {}).id || null;
    $('folder-name').textContent = r.folder;
    if (!tracks.length) say(`Keine MP3-Dateien in „${r.folder}“ gefunden.`);
    else if (r.history.length) say(`${r.history.length} von ${tracks.length} Titeln waren schon sortiert – es geht dort weiter.`);
    renderAll();
    if (current) loadTrack(current, false);
  }

  api.onTrackMeta((batch) => {
    for (const m of batch) {
      const t = byId(m.id);
      if (!t) continue;
      if (m.title) t.title = m.title;
      t.artist = m.artist || ''; t.duration = m.duration || 0; t.bpm = m.bpm || 0; t.key = m.key || '';
      updateRow(t);
      if (t.id === current) { renderDeck(); updateTimes(); }
    }
  });

  // ---------- Anzeige ----------
  function renderAll() { renderFilters(); renderList(); renderZones(); renderDeck(); renderButtons(); }

  function renderFilters() {
    const box = $('filters');
    box.textContent = '';
    const open = tracks.length - cls.total;
    const defs = [['all', `Alle ${tracks.length}`], ['open', `Offen ${open}`], ...CATEGORIES.map((c) => [c, `${c} ${cls.count(c)}`])];
    for (const [id, label] of defs) {
      const b = el('button', 'chip', label);
      b.type = 'button'; b.setAttribute('role', 'tab'); b.setAttribute('aria-selected', String(filter === id));
      b.onclick = () => { filter = id; renderFilters(); renderList(); };
      box.appendChild(b);
    }
  }

  function makeRow(t) {
    const li = el('li');
    li.setAttribute('role', 'option');
    const left = el('div'); left.append(el('div', 't'), el('div', 'a'));
    const side = el('div', 'side');
    const rm = el('button', 'rm', '×'); rm.type = 'button'; rm.title = 'Zuordnung entfernen'; rm.setAttribute('aria-label', 'Zuordnung entfernen');
    rm.onclick = (e) => { e.stopPropagation(); cls.remove(t.id); persist(); afterChange(t.id); };
    side.append(el('span'), rm);
    li.append(left, side);
    li.onclick = () => select(t.id, true);
    li.ondblclick = () => select(t.id, true);
    rows.set(t.id, li);
    updateRow(t);
    return li;
  }

  function updateRow(t) {
    const li = rows.get(t.id);
    if (!li) return;
    li.querySelector('.t').textContent = t.title;
    li.querySelector('.a').textContent = [t.artist, t.bpm ? Math.round(t.bpm) + ' BPM' : '', t.key].filter(Boolean).join(' · ');
    const cat = cls.categoryOf(t.id);
    const tag = li.querySelector('.side > span');
    tag.className = cat ? 'tag' : ''; tag.textContent = cat || '';
    if (cat) tag.dataset.cat = cat; else delete tag.dataset.cat;
    li.querySelector('.rm').style.display = cat ? '' : 'none';
    li.setAttribute('aria-selected', String(t.id === current));
  }

  function renderList() {
    const list = $('list');
    list.textContent = '';
    rows.clear();
    const shown = S.filterTracks(tracks, cls, filter, query);
    const frag = document.createDocumentFragment();
    for (const t of shown) frag.appendChild(makeRow(t));
    list.appendChild(frag);
    if (!shown.length) list.appendChild(el('li', 'empty-list', tracks.length ? 'Nichts gefunden.' : 'Noch keine Titel.'));
    $('list-foot').textContent = tracks.length ? `${shown.length} von ${tracks.length} Titeln · ${cls.total} sortiert` : '';
    markCurrent();
  }

  function markCurrent() {
    for (const [id, li] of rows) li.setAttribute('aria-selected', String(id === current));
    rows.get(current)?.scrollIntoView({ block: 'nearest' });
  }

  function renderZones() {
    for (const z of document.querySelectorAll('.zone')) z.querySelector('.n').textContent = cls.count(z.dataset.cat);
  }

  function renderButtons() {
    const has = !!current;
    $('undo').disabled = cls.total === 0;
    $('skip').disabled = !has || tracks.length - cls.total < 1;
    $('export').disabled = cls.total === 0;
    $('play').disabled = !has; $('seek').disabled = !has; $('jump').disabled = !has;
  }

  // ---------- Karte ----------
  function renderDeck() {
    const deck = $('deck');
    deck.textContent = '';
    const t = byId(current);
    if (!t) {
      const box = el('div', 'empty');
      if (!tracks.length) {
        box.append(el('h2', null, 'Ordner mit MP3s wählen'), el('p', null, 'Zieh einen Ordner ins Fenster oder öffne ihn. Dann wischst du jeden Titel in eine von vier Kategorien.'));
        const b = el('button', 'pill prominent', 'Ordner öffnen'); b.type = 'button'; b.onclick = pick;
        box.appendChild(b);
        api.lastFolder().then((p) => {
          if (!p || tracks.length || !box.isConnected) return;
          const last = el('button', 'pill', 'Zuletzt: ' + p.split(/[\\/]/).filter(Boolean).pop()); last.type = 'button'; last.onclick = () => openFolder(p);
          box.appendChild(last);
        });
      } else {
        box.append(el('h2', null, 'Alles sortiert'), el('p', null, 'Exportiere jetzt die Playlists für deine DJ-Software.'));
        const b = el('button', 'pill prominent', 'Rekordbox-XML exportieren'); b.type = 'button'; b.onclick = () => run('export-xml');
        box.appendChild(b);
      }
      deck.appendChild(box);
      return;
    }
    const card = el('div', 'swipe');
    card.tabIndex = 0;
    card.setAttribute('aria-label', `${t.title}. Pfeiltasten zum Sortieren.`);
    const stamp = el('div', 'stamp');
    const cat = cls.categoryOf(t.id);
    const chips = el('div', 'chips');
    for (const c of [t.bpm ? Math.round(t.bpm) + ' BPM' : '', t.key, t.duration ? S.formatTime(t.duration) : ''].filter(Boolean)) chips.appendChild(el('span', null, c));
    card.append(stamp, el('h2', 'title', t.title));
    if (t.artist) card.appendChild(el('div', 'artist', t.artist));
    if (chips.childNodes.length) card.appendChild(chips);
    if (cat) card.appendChild(el('div', 'badge', 'Sortiert: ' + cat));
    card.appendChild(el('div', 'file', t.path.split(/[\\/]/).pop()));
    deck.appendChild(card);
    attachSwipe(card, stamp);
  }

  function categoryFor(dx, dy) {
    if (Math.max(Math.abs(dx), Math.abs(dy)) < THRESHOLD) return null;
    if (Math.abs(dx) >= Math.abs(dy)) return dx > 0 ? 'Peak' : 'Easy';
    return dy < 0 ? 'Midfield' : 'Thrash';
  }

  function setHot(cat) {
    for (const z of document.querySelectorAll('.zone')) z.classList.toggle('hot', z.dataset.cat === cat);
  }

  function attachSwipe(card, stamp) {
    let sx = 0, sy = 0, active = false;
    const hold = (cat) => {
      card.classList.toggle('hint', !!cat);
      if (cat) { stamp.textContent = ARROW[cat] + ' ' + cat.toUpperCase(); card.style.setProperty('--c', `var(--${cat.toLowerCase()})`); }
      setHot(cat);
    };
    card.addEventListener('pointerdown', (e) => { active = true; sx = e.clientX; sy = e.clientY; card.setPointerCapture(e.pointerId); card.classList.add('dragging'); card.style.transition = ''; });
    card.addEventListener('pointermove', (e) => {
      if (!active) return;
      const dx = e.clientX - sx, dy = e.clientY - sy;
      card.style.transform = `translate(${dx}px, ${dy}px) rotate(${dx / 22}deg)`;
      hold(categoryFor(dx, dy));
    });
    const end = (e) => {
      if (!active) return;
      active = false; card.classList.remove('dragging');
      const dx = e.clientX - sx, dy = e.clientY - sy;
      const cat = e.type === 'pointercancel' ? null : categoryFor(dx, dy);
      if (cat) {
        card.style.transition = 'transform .18s ease-in, opacity .18s';
        card.style.transform = `translate(${dx * 5}px, ${dy * 5}px) rotate(${dx / 8}deg)`; card.style.opacity = '0';
        setTimeout(() => { setHot(null); classify(cat); }, 170);
      } else {
        card.style.transition = 'transform .22s cubic-bezier(.2,.9,.3,1.3)'; card.style.transform = '';
        hold(null);
      }
    };
    card.addEventListener('pointerup', end);
    card.addEventListener('pointercancel', end);
  }

  // ---------- Sortieren ----------
  function afterChange(id) {
    renderFilters(); renderZones(); renderButtons();
    if (filter !== 'all') renderList(); else { const t = byId(id); if (t) updateRow(t); $('list-foot').textContent = `${tracks.length} von ${tracks.length} Titeln · ${cls.total} sortiert`; }
    if (id === current) renderDeck();
  }

  function classify(cat) {
    const t = byId(current);
    if (!t) return;
    const wasOpen = !cls.categoryOf(t.id);
    cls.assign(t.id, cat);
    persist();
    const z = document.querySelector(`.zone[data-cat="${cat}"]`);
    z.classList.remove('pulse'); void z.offsetWidth; z.classList.add('pulse');
    if (wasOpen) {
      const next = S.nextOpen(tracks, cls, t.id);
      afterChange(t.id);
      if (next) select(next.id, true);
      else { current = null; stop(); renderDeck(); renderButtons(); markCurrent(); say('Alle Titel sortiert.'); }
    } else afterChange(t.id);
  }

  function undo() {
    const id = cls.undo();
    if (id === undefined) return;
    persist();
    current = id;
    afterChange(id);
    select(id, true);
    say('Letzte Zuordnung rückgängig gemacht.', 2500);
  }

  function skip() {
    const next = S.nextOpen(tracks, cls, current);
    if (next && next.id !== current) select(next.id, true);
  }

  // ---------- Wiedergabe ----------
  function stop() { audio.pause(); audio.removeAttribute('src'); audio.load(); updateTimes(); }

  function select(id, play) {
    current = id;
    markCurrent(); renderDeck(); renderButtons();
    loadTrack(id, play);
  }

  function loadTrack(id, play) {
    const t = byId(id);
    if (!t) return;
    audio.src = t.url;
    jumpStep = 0;
    audio.dataset.seeked = '';
    if (play) audio.play().catch(() => {});
  }

  audio.addEventListener('loadedmetadata', () => {
    if ($('preview').checked && !audio.dataset.seeked && audio.duration > 60) audio.currentTime = audio.duration * 0.35;
    updateTimes();
  });
  audio.addEventListener('timeupdate', updateTimes);
  audio.addEventListener('play', () => { $('play').textContent = '❚❚'; $('play').setAttribute('aria-label', 'Pause'); });
  audio.addEventListener('pause', () => { $('play').textContent = '▶'; $('play').setAttribute('aria-label', 'Abspielen'); });
  audio.addEventListener('error', () => { if (audio.getAttribute('src')) say('Diese Datei lässt sich nicht abspielen. Du kannst sie trotzdem sortieren.'); });

  function updateTimes() {
    const d = Number.isFinite(audio.duration) ? audio.duration : (byId(current)?.duration || 0);
    $('t-cur').textContent = S.formatTime(audio.currentTime || 0);
    $('t-dur').textContent = S.formatTime(d);
    const seek = $('seek');
    seek.value = d ? Math.round((audio.currentTime / d) * 1000) : 0;
    fill(seek);
  }

  $('seek').addEventListener('input', (e) => {
    if (Number.isFinite(audio.duration)) { audio.currentTime = (e.target.value / 1000) * audio.duration; audio.dataset.seeked = '1'; }
    fill(e.target);
  });
  $('vol').addEventListener('input', (e) => { audio.volume = e.target.value / 100; store.set('vol', Number(e.target.value)); fill(e.target); });
  audio.volume = $('vol').value / 100; fill($('vol'));
  $('preview').addEventListener('change', (e) => store.set('preview', e.target.checked));

  function togglePlay() { if (!audio.getAttribute('src')) { if (current) loadTrack(current, true); } else if (audio.paused) audio.play().catch(() => {}); else audio.pause(); }
  function jump() {
    if (!Number.isFinite(audio.duration)) return;
    const stops = [0.25, 0.5, 0.75];
    audio.currentTime = audio.duration * stops[jumpStep % stops.length]; jumpStep++;
    audio.dataset.seeked = '1';
    if (audio.paused) audio.play().catch(() => {});
  }

  // ---------- Befehle ----------
  async function pick() { const p = await api.pickFolder(); if (p) openFolder(p); }

  const payload = () => ({
    tracks: tracks.map(({ id, path, title, artist, duration, bpm, key }) => ({ id, path, title, artist, duration, bpm, key })),
    history: cls.toJSON().history,
  });

  async function run(cmd) {
    if (cmd === 'open') return pick();
    if (cmd === 'undo') return undo();
    if (cmd === 'reset') {
      if (!tracks.length || cls.total === 0) return;
      if (!(await api.confirm({ message: 'Sortierung zurücksetzen?', detail: `Alle ${cls.total} Zuordnungen werden gelöscht. Deine Dateien bleiben unverändert.`, ok: 'Zurücksetzen' }))) return;
      cls.clear(); persist(); current = tracks[0]?.id || null; renderAll(); if (current) loadTrack(current, false);
      return;
    }
    if (cmd === 'export-xml' || cmd === 'export-m3u') {
      if (cls.total === 0) { say('Sortiere zuerst ein paar Titel, dann kannst du exportieren.'); return; }
      const r = await (cmd === 'export-xml' ? api.exportXml(payload()) : api.exportM3u(payload()));
      if (r.error) say('Export fehlgeschlagen: ' + r.error, 9000);
      else if (r.saved) say('Gespeichert: ' + r.path, 9000);
    }
  }
  api.onCommand(run);

  // ---------- Bedienelemente ----------
  $('pick').onclick = pick;
  $('undo').onclick = undo;
  $('skip').onclick = skip;
  $('play').onclick = togglePlay;
  $('jump').onclick = jump;
  $('search').addEventListener('input', (e) => { query = e.target.value; renderList(); });

  const menu = $('export-menu');
  const setMenu = (open) => { menu.hidden = !open; $('export').setAttribute('aria-expanded', String(open)); };
  $('export').onclick = (e) => { e.stopPropagation(); setMenu(menu.hidden); };
  menu.addEventListener('click', (e) => { const b = e.target.closest('button'); if (b) { setMenu(false); run(b.dataset.cmd); } });
  document.addEventListener('click', () => setMenu(false));

  const KEY = { ArrowRight: 'Peak', ArrowLeft: 'Easy', ArrowUp: 'Midfield', ArrowDown: 'Thrash' };
  window.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') setMenu(false);
    if (e.target.tagName === 'INPUT' && e.target.type !== 'range' && e.target.type !== 'checkbox') return;
    if (e.metaKey || e.ctrlKey || e.altKey) return;
    if (KEY[e.key]) { e.preventDefault(); classify(KEY[e.key]); }
    else if (e.code === 'Space') { e.preventDefault(); togglePlay(); }
    else if (e.key === 's' || e.key === 'S') skip();
    else if (e.key === 'j' || e.key === 'J') jump();
  });

  // Ordner per Drag & Drop
  let depth = 0;
  window.addEventListener('dragenter', (e) => { e.preventDefault(); depth++; $('drop').hidden = false; });
  window.addEventListener('dragover', (e) => e.preventDefault());
  window.addEventListener('dragleave', () => { if (--depth <= 0) { depth = 0; $('drop').hidden = true; } });
  window.addEventListener('drop', (e) => {
    e.preventDefault(); depth = 0; $('drop').hidden = true;
    const f = e.dataTransfer.files[0];
    if (f) openFolder(api.pathForFile(f));
  });

  renderAll();
})();
