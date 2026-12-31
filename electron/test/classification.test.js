const test = require('node:test');
const assert = require('node:assert');
const S = require('../src/classification');
const { Classification, exportRekordbox, exportM3U8, escapeXml, location, filterTracks, nextOpen, formatTime } = S;

const T = (id, extra = {}) => ({ id, path: '/m/' + id + '.mp3', title: id, artist: '', duration: 0, ...extra });

test('Richtungen -> Kategorien', () => {
  assert.deepStrictEqual(S.DIRECTION, { right: 'Peak', left: 'Easy', up: 'Midfield', down: 'Thrash' });
  for (const [dir, cat] of Object.entries(S.DIRECTION)) assert.strictEqual(S.DIRECTION_OF[cat], dir);
});

test('assign, umsortieren, undo, remove', () => {
  const c = new Classification();
  c.assign('a', 'Peak'); c.assign('b', 'Easy'); c.assign('a', 'Thrash');
  assert.strictEqual(c.categoryOf('a'), 'Thrash');
  assert.strictEqual(c.count('Peak'), 0);
  assert.strictEqual(c.total, 2);
  c.remove('b');
  assert.strictEqual(c.categoryOf('b'), null);
  assert.strictEqual(c.undo(), 'a');
  assert.strictEqual(c.undo(), undefined);
  assert.strictEqual(c.total, 0);
  assert.throws(() => c.assign('x', 'Bogus'));
});

test('JSON-Rundreise ignoriert kaputte Einträge', () => {
  const c = new Classification();
  c.assign('a', 'Midfield'); c.assign('b', 'Peak');
  const back = Classification.fromJSON(JSON.parse(JSON.stringify(c)));
  assert.deepStrictEqual(back.toJSON(), c.toJSON());
  const messy = Classification.fromJSON({ history: [['a', 'Peak'], ['b', 'Nope'], 'x', [1, 'Peak'], null] });
  assert.deepStrictEqual(messy.toJSON().history, [['a', 'Peak']]);
  assert.strictEqual(Classification.fromJSON(null).total, 0);
});

test('Filter: offen, Kategorie, Suche', () => {
  const tracks = [T('one', { artist: 'Ünal' }), T('two'), T('three')];
  const c = new Classification(); c.assign('one', 'Peak');
  assert.deepStrictEqual(filterTracks(tracks, c, 'open').map((t) => t.id), ['two', 'three']);
  assert.deepStrictEqual(filterTracks(tracks, c, 'Peak').map((t) => t.id), ['one']);
  assert.deepStrictEqual(filterTracks(tracks, c, 'all', 'ÜNAL').map((t) => t.id), ['one']);
  assert.deepStrictEqual(filterTracks(tracks, c, 'all', 'thr').map((t) => t.id), ['three']);
});

test('nextOpen: danach, am Ende zurück an den Anfang, null wenn fertig', () => {
  const tracks = [T('a'), T('b'), T('c')];
  const c = new Classification(); c.assign('b', 'Easy');
  assert.strictEqual(nextOpen(tracks, c, 'a').id, 'c');
  assert.strictEqual(nextOpen(tracks, c, 'c').id, 'a');
  c.assign('a', 'Easy'); c.assign('c', 'Easy');
  assert.strictEqual(nextOpen(tracks, c, 'a'), null);
});

test('formatTime', () => {
  assert.strictEqual(formatTime(0), '0:00');
  assert.strictEqual(formatTime(65.9), '1:05');
  assert.strictEqual(formatTime(NaN), '0:00');
  assert.strictEqual(formatTime(-3), '0:00');
});

test('escape entfernt Steuerzeichen', () => {
  assert.strictEqual(escapeXml('a\u0000b\u001bc'), 'abc');
  assert.strictEqual(escapeXml('<&>"\''), '&lt;&amp;&gt;&quot;&apos;');
});

test('Location prozent-kodiert, auch Windows-Pfade', () => {
  assert.strictEqual(location('/Music/ü ö/two #1.mp3'), 'file://localhost/Music/%C3%BC%20%C3%B6/two%20%231.mp3');
  assert.strictEqual(location('C:\\Musik\\a.mp3'), 'file://localhost/C:/Musik/a.mp3');
});

test('Rekordbox-XML: vollständig, vier Playlists, nur sortierte Titel, BPM und Tonart', () => {
  const tracks = [
    T('1', { path: '/m/A & B.mp3', title: 'A & B "q"', artist: "Ü'x", duration: 200.4, bpm: 126, key: 'Am' }),
    T('2'), T('3'),
  ];
  const c = new Classification(); c.assign('1', 'Peak'); c.assign('2', 'Thrash');
  const xml = exportRekordbox(tracks, c);
  assert.match(xml, /<COLLECTION Entries="2">/);
  for (const n of S.CATEGORIES) assert.match(xml, new RegExp(`<NODE Name="${n}" Type="1"`));
  assert.match(xml, /<NODE Name="Peak" Type="1" KeyType="0" Entries="1">/);
  assert.match(xml, /<NODE Name="Easy" Type="1" KeyType="0" Entries="0">/);
  assert.ok(!xml.includes('/m/3.mp3'));
  assert.match(xml, /Name="A &amp; B &quot;q&quot;"/);
  assert.match(xml, /AverageBpm="126.00" Tonality="Am"/);
  assert.strictEqual((xml.match(/<TRACK /g) || []).length, 4);
});

test('M3U8 je Kategorie in Zuordnungs-Reihenfolge', () => {
  const tracks = [T('a', { artist: 'X', title: 'Song', duration: 61.2 }), T('b')];
  const c = new Classification(); c.assign('b', 'Peak'); c.assign('a', 'Peak');
  assert.strictEqual(exportM3U8(tracks, c, 'Peak'), '#EXTM3U\n#EXTINF:0,b\n/m/b.mp3\n#EXTINF:61,X - Song\n/m/a.mp3\n');
  assert.strictEqual(exportM3U8(tracks, c, 'Easy'), '#EXTM3U\n');
});
