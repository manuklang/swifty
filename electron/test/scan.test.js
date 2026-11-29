const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs'), os = require('os'), path = require('path');
const Module = require('module');
// main.js benötigt 'electron'; für den Scan-Test wird ein Stub eingehängt.
const orig = Module._load;
Module._load = function (req, ...r) { return req === 'electron' ? { app: { whenReady: () => new Promise(() => {}), on() {} }, BrowserWindow: class {}, dialog: {}, ipcMain: { handle() {} } } : orig.call(this, req, ...r); };
const { scanMp3 } = require('../src/main');
Module._load = orig;

test('scanMp3 rekursiv, ohne versteckte/fremde Dateien', () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'swifty-'));
  fs.mkdirSync(path.join(root, 'sub'));
  for (const p of ['a.mp3', 'B.MP3', 'c.wav', 'sub/d.mp3', '.hidden.mp3', 'x10.mp3', 'x2.mp3']) fs.writeFileSync(path.join(root, p), 'x');
  const names = scanMp3(root).map((f) => path.relative(root, f));
  assert.deepStrictEqual(names, ['a.mp3', 'B.MP3', path.join('sub', 'd.mp3'), 'x2.mp3', 'x10.mp3']);
  fs.rmSync(root, { recursive: true });
});
