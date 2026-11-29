const { app, BrowserWindow, dialog, ipcMain } = require('electron');
const fs = require('fs');
const path = require('path');
const { pathToFileURL } = require('url');
const Swifty = require('./classification');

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

async function readTrack(file) {
  const base = path.basename(file, path.extname(file));
  let title = base, artist = '', duration = 0;
  try {
    const mm = require('music-metadata');
    const meta = await mm.parseFile(file, { duration: true });
    title = (meta.common.title || '').trim() || base;
    artist = (meta.common.artist || '').trim();
    duration = meta.format.duration || 0;
  } catch { /* defekte Tags: Dateiname verwenden */ }
  return { id: file, path: file, url: pathToFileURL(file).href, title, artist, duration };
}

async function loadFolder(dir) {
  const files = scanMp3(dir);
  const tracks = [];
  for (const f of files) tracks.push(await readTrack(f));
  return { folder: path.basename(dir), tracks };
}

function createWindow() {
  const win = new BrowserWindow({
    width: 1000, height: 700, minWidth: 720, minHeight: 520, title: 'Swifty',
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: true, nodeIntegration: false },
  });
  win.loadFile(path.join(__dirname, 'index.html'));
}

ipcMain.handle('pick-folder', async (e) => {
  const win = BrowserWindow.fromWebContents(e.sender);
  const r = await dialog.showOpenDialog(win, { properties: ['openDirectory'] });
  if (r.canceled || !r.filePaths[0]) return null;
  return loadFolder(r.filePaths[0]);
});

ipcMain.handle('export-xml', async (e, { tracks, history }) => {
  const win = BrowserWindow.fromWebContents(e.sender);
  const c = new Swifty.Classification();
  for (const [id, cat] of history) c.assign(id, cat);
  const xml = Swifty.exportRekordbox(tracks, c);
  const r = await dialog.showSaveDialog(win, {
    defaultPath: 'Swifty-Playlists.xml', filters: [{ name: 'XML', extensions: ['xml'] }],
  });
  if (r.canceled || !r.filePath) return { saved: false };
  fs.writeFileSync(r.filePath, xml, 'utf8');
  return { saved: true, path: r.filePath };
});

if (require.main === module || process.versions.electron) {
  app.whenReady().then(() => {
    createWindow();
    app.on('activate', () => { if (BrowserWindow.getAllWindows().length === 0) createWindow(); });
  });
  app.on('window-all-closed', () => { if (process.platform !== 'darwin') app.quit(); });
}
module.exports = { scanMp3, loadFolder };
