const { app, BrowserWindow, dialog, ipcMain, Menu, shell } = require('electron');
const fs = require('fs');
const path = require('path');
const { pathToFileURL } = require('url');
const Swifty = require('./classification');
const { saveSession, loadSession } = require('./session');

const BG = '#272645';

// ---------- Ordner lesen ----------
function scanMp3(dir) {
  const out = [];
  (function walk(d) {
    let entries;
    try { entries = fs.readdirSync(d, { withFileTypes: true }); } catch { return; }
    for (const e of entries) {
      if (e.name.startsWith('.')) continue;
      const full = path.join(d, e.name);
      if (e.isDirectory()) walk(full);
      else if (e.isFile() && e.name.toLowerCase().endsWith('.mp3')) out.push(full);
    }
  })(dir);
  return out.sort((a, b) => a.localeCompare(b, undefined, { numeric: true, sensitivity: 'base' }));
}

function basicTrack(file) {
  return {
    id: file, path: file, url: pathToFileURL(file).href,
    title: path.basename(file, path.extname(file)), artist: '', duration: 0, bpm: 0, key: '',
  };
}

async function readMeta(file) {
  const meta = {};
  try {
    const mm = require('music-metadata');
    const m = await mm.parseFile(file, { duration: true, skipCovers: true });
    const title = (m.common.title || '').trim();
    if (title) meta.title = title;
    meta.artist = (m.common.artist || '').trim();
    meta.duration = m.format.duration || 0;
    meta.bpm = Number(m.common.bpm) > 0 ? Number(m.common.bpm) : 0;
    meta.key = (m.common.key || '').trim();
  } catch { /* defekte Tags: Dateiname bleibt */ }
  return meta;
}

let job = 0; // neuer Ordner bricht das Nachladen der alten Tags ab
async function streamMeta(sender, files) {
  const mine = ++job;
  let batch = [];
  const flush = () => {
    if (batch.length && !sender.isDestroyed()) sender.send('track-meta', batch);
    batch = [];
  };
  for (const file of files) {
    if (mine !== job || sender.isDestroyed()) return;
    batch.push({ id: file, ...(await readMeta(file)) });
    if (batch.length >= 20) flush();
  }
  flush();
}

function resolveFolder(p) {
  const st = fs.statSync(p);
  return st.isDirectory() ? p : path.dirname(p);
}

// ---------- Fenster ----------
function createWindow() {
  const win = new BrowserWindow({
    width: 1120, height: 760, minWidth: 820, minHeight: 600, title: 'Swifty', backgroundColor: BG,
    titleBarStyle: process.platform === 'darwin' ? 'hiddenInset' : 'default',
    trafficLightPosition: { x: 16, y: 18 },
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: true, nodeIntegration: false },
  });
  win.webContents.setWindowOpenHandler(({ url }) => { if (/^https:/.test(url)) shell.openExternal(url); return { action: 'deny' }; });
  win.webContents.on('will-navigate', (e) => e.preventDefault()); // Drop auf das Fenster darf die Seite nicht ersetzen
  win.loadFile(path.join(__dirname, 'index.html'));
  return win;
}

function buildMenu() {
  const send = (cmd) => () => BrowserWindow.getFocusedWindow()?.webContents.send('command', cmd);
  const mac = process.platform === 'darwin';
  Menu.setApplicationMenu(Menu.buildFromTemplate([
    ...(mac ? [{ role: 'appMenu' }] : []),
    { label: 'Ablage', submenu: [
      { label: 'Ordner öffnen …', accelerator: 'CmdOrCtrl+O', click: send('open') },
      { label: 'Rekordbox-XML exportieren …', accelerator: 'CmdOrCtrl+E', click: send('export-xml') },
      { label: 'M3U8-Playlists exportieren …', accelerator: 'CmdOrCtrl+Shift+E', click: send('export-m3u') },
      { type: 'separator' },
      { label: 'Sortierung zurücksetzen …', click: send('reset') },
      ...(mac ? [] : [{ type: 'separator' }, { role: 'quit', label: 'Beenden' }]),
    ] },
    { label: 'Bearbeiten', submenu: [
      { label: 'Rückgängig', accelerator: 'CmdOrCtrl+Z', click: send('undo') },
      { type: 'separator' }, { role: 'copy' }, { role: 'paste' }, { role: 'selectAll' },
    ] },
    { label: 'Darstellung', submenu: [{ role: 'togglefullscreen' }, { role: 'zoomIn' }, { role: 'zoomOut' }, { role: 'resetZoom' }] },
    { role: 'windowMenu' },
  ]));
}

// ---------- IPC ----------
ipcMain.handle('pick-folder', async (e) => {
  const win = BrowserWindow.fromWebContents(e.sender);
  const r = await dialog.showOpenDialog(win, { properties: ['openDirectory'], title: 'Ordner mit MP3-Dateien wählen' });
  return r.canceled || !r.filePaths[0] ? null : r.filePaths[0];
});

ipcMain.handle('open-folder', async (e, p) => {
  let dir;
  try { dir = resolveFolder(p); } catch { return { error: 'Der Ordner wurde nicht gefunden.' }; }
  const files = scanMp3(dir);
  const tracks = files.map(basicTrack);
  const ids = new Set(files);
  const history = loadSession(app.getPath('userData'), dir).filter(([id]) => ids.has(id)); // gelöschte Dateien fallen weg
  fs.promises.writeFile(path.join(app.getPath('userData'), 'last-folder.txt'), dir, 'utf8').catch(() => {});
  streamMeta(e.sender, files);
  return { folder: path.basename(dir) || dir, folderPath: dir, tracks, history };
});

ipcMain.handle('last-folder', async () => {
  try {
    const dir = fs.readFileSync(path.join(app.getPath('userData'), 'last-folder.txt'), 'utf8');
    return fs.statSync(dir).isDirectory() ? dir : null;
  } catch { return null; }
});

ipcMain.handle('save-session', (e, { folderPath, history }) => {
  try { saveSession(app.getPath('userData'), folderPath, history); return true; } catch { return false; }
});

function buildClassification(history) {
  return Swifty.Classification.fromJSON({ history });
}

ipcMain.handle('export-xml', async (e, { tracks, history }) => {
  const win = BrowserWindow.fromWebContents(e.sender);
  const xml = Swifty.exportRekordbox(tracks, buildClassification(history));
  const r = await dialog.showSaveDialog(win, {
    defaultPath: 'Swifty-Playlists.xml', filters: [{ name: 'Rekordbox-XML', extensions: ['xml'] }],
  });
  if (r.canceled || !r.filePath) return { saved: false };
  try { fs.writeFileSync(r.filePath, xml, 'utf8'); } catch (err) { return { saved: false, error: err.message }; }
  return { saved: true, path: r.filePath };
});

ipcMain.handle('export-m3u', async (e, { tracks, history }) => {
  const win = BrowserWindow.fromWebContents(e.sender);
  const r = await dialog.showOpenDialog(win, { properties: ['openDirectory', 'createDirectory'], title: 'Ordner für die Playlists wählen', buttonLabel: 'Hier speichern' });
  if (r.canceled || !r.filePaths[0]) return { saved: false };
  const cls = buildClassification(history);
  try {
    for (const cat of Swifty.CATEGORIES) {
      if (cls.count(cat) === 0) continue;
      fs.writeFileSync(path.join(r.filePaths[0], `Swifty ${cat}.m3u8`), Swifty.exportM3U8(tracks, cls, cat), 'utf8');
    }
  } catch (err) { return { saved: false, error: err.message }; }
  return { saved: true, path: r.filePaths[0] };
});

ipcMain.handle('confirm', async (e, { message, detail, ok }) => {
  const win = BrowserWindow.fromWebContents(e.sender);
  const r = await dialog.showMessageBox(win, { type: 'question', message, detail, buttons: [ok || 'OK', 'Abbrechen'], defaultId: 1, cancelId: 1 });
  return r.response === 0;
});

ipcMain.handle('reveal', (e, p) => { shell.showItemInFolder(p); });

if (process.versions.electron) {
  app.whenReady().then(() => {
    buildMenu();
    createWindow();
    app.on('activate', () => { if (BrowserWindow.getAllWindows().length === 0) createWindow(); });
  });
  app.on('window-all-closed', () => { if (process.platform !== 'darwin') app.quit(); });
}
module.exports = { scanMp3, basicTrack };
