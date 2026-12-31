const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs'), os = require('os'), path = require('path');
const { saveSession, loadSession } = require('../src/session');

test('Sitzung wird je Ordner gespeichert und gelesen', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'swifty-s-'));
  assert.deepStrictEqual(loadSession(dir, '/musik/a'), []);
  saveSession(dir, '/musik/a', [['/musik/a/1.mp3', 'Peak']]);
  saveSession(dir, '/musik/b', [['/musik/b/2.mp3', 'Easy']]);
  assert.deepStrictEqual(loadSession(dir, '/musik/a'), [['/musik/a/1.mp3', 'Peak']]);
  assert.deepStrictEqual(loadSession(dir, '/musik/b'), [['/musik/b/2.mp3', 'Easy']]);
  fs.rmSync(dir, { recursive: true });
});

test('Kaputte Sitzungsdatei ergibt eine leere Sortierung statt eines Fehlers', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'swifty-s-'));
  saveSession(dir, '/x', [['a', 'Peak']]);
  for (const f of fs.readdirSync(path.join(dir, 'sessions'))) fs.writeFileSync(path.join(dir, 'sessions', f), '{kaputt');
  assert.deepStrictEqual(loadSession(dir, '/x'), []);
  fs.rmSync(dir, { recursive: true });
});
