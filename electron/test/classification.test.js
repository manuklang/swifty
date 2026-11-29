const test = require('node:test');
const assert = require('node:assert');
const { Classification, exportRekordbox, escapeXml, location, DIRECTION } = require('../src/classification');

test('Richtungen -> Kategorien', () => {
  assert.deepStrictEqual(DIRECTION, { right: 'Peak', left: 'Easy', up: 'Midfield', down: 'Thrash' });
});

test('assign, umsortieren, undo', () => {
  const c = new Classification();
  c.assign('a', 'Peak'); c.assign('b', 'Easy'); c.assign('a', 'Thrash');
  assert.strictEqual(c.categoryOf('a'), 'Thrash');
  assert.strictEqual(c.count('Peak'), 0);
  assert.strictEqual(c.total, 2);
  assert.strictEqual(c.undo(), 'a');
  assert.strictEqual(c.categoryOf('a'), null);
  assert.strictEqual(c.undo(), 'b');
  assert.strictEqual(c.undo(), undefined);
  assert.throws(() => c.assign('x', 'Bogus'));
});

test('escape entfernt Steuerzeichen', () => {
  assert.strictEqual(escapeXml('a\u0000b\u001bc'), 'abc');
  assert.strictEqual(escapeXml('<&>"\''), '&lt;&amp;&gt;&quot;&apos;');
});

test('Location prozent-kodiert, auch Windows-Pfade', () => {
  assert.strictEqual(location('/Music/ü ö/two #1.mp3'), 'file://localhost/Music/%C3%BC%20%C3%B6/two%20%231.mp3');
  assert.strictEqual(location('C:\\Musik\\a.mp3'), 'file://localhost/C:/Musik/a.mp3');
});

test('XML vollständig, 4 Playlists, unsortierte fehlen', () => {
  const tracks = [
    { id: '1', path: '/m/A & B.mp3', title: 'A & B "q"', artist: "Ü'x", duration: 200.4 },
    { id: '2', path: '/m/two.mp3', title: 'two', artist: '', duration: 0 },
    { id: '3', path: '/m/none.mp3', title: 'none', artist: '', duration: 1 },
  ];
  const c = new Classification(); c.assign('1', 'Peak'); c.assign('2', 'Thrash');
  const xml = exportRekordbox(tracks, c);
  assert.match(xml, /<COLLECTION Entries="2">/);
  for (const n of ['Peak', 'Easy', 'Midfield', 'Thrash']) assert.match(xml, new RegExp(`<NODE Name="${n}" Type="1"`));
  assert.match(xml, /<NODE Name="Peak" Type="1" KeyType="0" Entries="1">/);
  assert.match(xml, /<NODE Name="Easy" Type="1" KeyType="0" Entries="0">/);
  assert.ok(!xml.includes('none.mp3'));
  assert.match(xml, /Name="A &amp; B &quot;q&quot;"/);
  assert.ok((xml.match(/<TRACK /g) || []).length === 4); // 2 Collection + 2 Playlist-Keys
});
