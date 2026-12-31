// Gemeinsame Logik für Renderer, Main-Prozess und Tests: Kategorien, Zuordnung, Filter, Export.
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.Swifty = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  const CATEGORIES = ['Peak', 'Easy', 'Midfield', 'Thrash'];
  // Wischrichtung -> Kategorie
  const DIRECTION = { right: 'Peak', left: 'Easy', up: 'Midfield', down: 'Thrash' };
  const DIRECTION_OF = { Peak: 'right', Easy: 'left', Midfield: 'up', Thrash: 'down' };

  class Classification {
    constructor() { this.assignments = new Map(); this.history = []; }

    assign(id, category) {
      if (!CATEGORIES.includes(category)) throw new Error('Unbekannte Kategorie: ' + category);
      this.assignments.set(id, category);
      this.history = this.history.filter((x) => x !== id);
      this.history.push(id);
    }
    remove(id) {
      this.assignments.delete(id);
      this.history = this.history.filter((x) => x !== id);
    }
    undo() {
      const id = this.history.pop();
      if (id !== undefined) this.assignments.delete(id);
      return id;
    }
    clear() { this.assignments.clear(); this.history = []; }
    categoryOf(id) { return this.assignments.get(id) || null; }
    count(category) { let n = 0; for (const c of this.assignments.values()) if (c === category) n++; return n; }
    get total() { return this.assignments.size; }
    idsIn(category) { return this.history.filter((id) => this.assignments.get(id) === category); }

    // [[id, kategorie], ...] in Zuordnungs-Reihenfolge – wird so gespeichert und exportiert.
    toJSON() { return { history: this.history.map((id) => [id, this.assignments.get(id)]) }; }

    static fromJSON(data) {
      const c = new Classification();
      const list = data && Array.isArray(data.history) ? data.history : [];
      for (const entry of list) {
        if (Array.isArray(entry) && typeof entry[0] === 'string' && CATEGORIES.includes(entry[1])) c.assign(entry[0], entry[1]);
      }
      return c;
    }
  }

  // ---------- Filter ----------
  // filter: 'all' | 'open' | Kategoriename; query: Suchtext (Titel, Interpret, Dateiname)
  function filterTracks(tracks, cls, filter = 'all', query = '') {
    const q = String(query || '').trim().toLowerCase();
    return tracks.filter((t) => {
      const cat = cls.categoryOf(t.id);
      if (filter === 'open' && cat) return false;
      if (CATEGORIES.includes(filter) && cat !== filter) return false;
      if (!q) return true;
      return [t.title, t.artist, t.path.split(/[\\/]/).pop()].some((s) => String(s || '').toLowerCase().includes(q));
    });
  }

  // Nächster unsortierter Titel nach `afterId` (rundet am Ende zum ersten offenen um).
  function nextOpen(tracks, cls, afterId) {
    const open = tracks.filter((t) => !cls.categoryOf(t.id));
    if (!open.length) return null;
    const idx = tracks.findIndex((t) => t.id === afterId);
    return open.find((t) => tracks.indexOf(t) > idx) || open[0];
  }

  function formatTime(sec) {
    if (!Number.isFinite(sec) || sec < 0) return '0:00';
    const s = Math.floor(sec);
    return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
  }

  // ---------- Export ----------
  function escapeXml(s) {
    let out = '';
    for (const ch of String(s ?? '')) {
      const v = ch.codePointAt(0);
      if (ch === '&') out += '&amp;';
      else if (ch === '<') out += '&lt;';
      else if (ch === '>') out += '&gt;';
      else if (ch === '"') out += '&quot;';
      else if (ch === "'") out += '&apos;';
      else if (v === 9 || v === 10 || v === 13) out += ' ';
      else if ((v >= 0x20 && v <= 0xd7ff) || (v >= 0xe000 && v <= 0xfffd) || v >= 0x10000) out += ch;
    }
    return out;
  }

  function location(path) {
    let p = String(path).replace(/\\/g, '/');
    if (!p.startsWith('/')) p = '/' + p; // Windows: C:/x -> /C:/x
    const enc = p.split('/').map((seg) => encodeURIComponent(seg).replace(/%3A/gi, ':')).join('/');
    return 'file://localhost' + enc;
  }

  // tracks: [{id, path, title, artist, duration, bpm?, key?}], cls: Classification
  function exportRekordbox(tracks, cls) {
    const byId = new Map(tracks.map((t) => [t.id, t]));
    const keys = new Map();
    const collection = [];
    for (const cat of CATEGORIES) {
      for (const id of cls.idsIn(cat)) {
        const t = byId.get(id);
        if (t && !keys.has(id)) { collection.push(t); keys.set(id, collection.length); }
      }
    }
    let x = '<?xml version="1.0" encoding="UTF-8"?>\n<DJ_PLAYLISTS Version="1.0.0">\n';
    x += '  <PRODUCT Name="Swifty" Version="1.1" Company="Swifty"/>\n';
    x += `  <COLLECTION Entries="${collection.length}">\n`;
    for (const t of collection) {
      x += `    <TRACK TrackID="${keys.get(t.id)}" Name="${escapeXml(t.title)}" Artist="${escapeXml(t.artist)}"`;
      if (t.bpm > 0) x += ` AverageBpm="${Number(t.bpm).toFixed(2)}"`;
      if (t.key) x += ` Tonality="${escapeXml(t.key)}"`;
      x += ` Kind="MP3 File" TotalTime="${Math.round(t.duration || 0)}" Location="${escapeXml(location(t.path))}"/>\n`;
    }
    x += '  </COLLECTION>\n  <PLAYLISTS>\n';
    x += `    <NODE Type="0" Name="ROOT" Count="${CATEGORIES.length}">\n`;
    for (const cat of CATEGORIES) {
      const ids = cls.idsIn(cat).filter((id) => keys.has(id));
      x += `      <NODE Name="${cat}" Type="1" KeyType="0" Entries="${ids.length}">\n`;
      for (const id of ids) x += `        <TRACK Key="${keys.get(id)}"/>\n`;
      x += '      </NODE>\n';
    }
    x += '    </NODE>\n  </PLAYLISTS>\n</DJ_PLAYLISTS>\n';
    return x;
  }

  // Eine M3U8-Playlist je Kategorie (läuft in fast jeder DJ-Software und jedem Player).
  function exportM3U8(tracks, cls, category) {
    const byId = new Map(tracks.map((t) => [t.id, t]));
    let out = '#EXTM3U\n';
    for (const id of cls.idsIn(category)) {
      const t = byId.get(id);
      if (!t) continue;
      const label = [t.artist, t.title].filter(Boolean).join(' - ').replace(/[\r\n]+/g, ' ');
      out += `#EXTINF:${Math.round(t.duration || 0)},${label}\n${t.path}\n`;
    }
    return out;
  }

  return {
    CATEGORIES, DIRECTION, DIRECTION_OF, Classification,
    filterTracks, nextOpen, formatTime, escapeXml, location, exportRekordbox, exportM3U8,
  };
});
