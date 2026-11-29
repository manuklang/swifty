// Geteilte Logik (Renderer + Main + Tests): Kategorien, Zuordnung, Undo, Rekordbox-XML.
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.Swifty = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  const CATEGORIES = ['Peak', 'Easy', 'Midfield', 'Thrash'];
  const DIRECTION = { right: 'Peak', left: 'Easy', up: 'Midfield', down: 'Thrash' };

  class Classification {
    constructor() { this.assignments = new Map(); this.history = []; }
    assign(id, category) {
      if (!CATEGORIES.includes(category)) throw new Error('Unbekannte Kategorie: ' + category);
      this.assignments.set(id, category);
      this.history = this.history.filter((x) => x !== id);
      this.history.push(id);
    }
    undo() {
      const id = this.history.pop();
      if (id !== undefined) this.assignments.delete(id);
      return id;
    }
    categoryOf(id) { return this.assignments.get(id) || null; }
    count(category) { let n = 0; for (const c of this.assignments.values()) if (c === category) n++; return n; }
    get total() { return this.assignments.size; }
    idsIn(category) { return this.history.filter((id) => this.assignments.get(id) === category); }
    toJSON() { return { history: this.history.map((id) => [id, this.assignments.get(id)]) }; }
  }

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

  // tracks: [{id, path, title, artist, duration}], classification: Classification
  function exportRekordbox(tracks, classification) {
    const byId = new Map(tracks.map((t) => [t.id, t]));
    const keys = new Map();
    const collection = [];
    for (const cat of CATEGORIES) {
      for (const id of classification.idsIn(cat)) {
        const t = byId.get(id);
        if (t && !keys.has(id)) { collection.push(t); keys.set(id, collection.length); }
      }
    }
    let x = '<?xml version="1.0" encoding="UTF-8"?>\n<DJ_PLAYLISTS Version="1.0.0">\n';
    x += '  <PRODUCT Name="Swifty" Version="1.0" Company="Swifty"/>\n';
    x += `  <COLLECTION Entries="${collection.length}">\n`;
    for (const t of collection) {
      x += `    <TRACK TrackID="${keys.get(t.id)}" Name="${escapeXml(t.title)}" Artist="${escapeXml(t.artist)}"`;
      x += ` Kind="MP3 File" TotalTime="${Math.round(t.duration || 0)}" Location="${escapeXml(location(t.path))}"/>\n`;
    }
    x += '  </COLLECTION>\n  <PLAYLISTS>\n';
    x += `    <NODE Type="0" Name="ROOT" Count="${CATEGORIES.length}">\n`;
    for (const cat of CATEGORIES) {
      const ids = classification.idsIn(cat).filter((id) => keys.has(id));
      x += `      <NODE Name="${cat}" Type="1" KeyType="0" Entries="${ids.length}">\n`;
      for (const id of ids) x += `        <TRACK Key="${keys.get(id)}"/>\n`;
      x += '      </NODE>\n';
    }
    x += '    </NODE>\n  </PLAYLISTS>\n</DJ_PLAYLISTS>\n';
    return x;
  }

  return { CATEGORIES, DIRECTION, Classification, escapeXml, location, exportRekordbox };
});
