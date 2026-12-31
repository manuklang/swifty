// Speichert die Zuordnung je Ordner, damit eine angefangene Sortierung weiterläuft.
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const fileFor = (dir, folder) =>
  path.join(dir, 'sessions', crypto.createHash('sha1').update(folder).digest('hex').slice(0, 16) + '.json');

function saveSession(dir, folder, history) {
  const file = fileFor(dir, folder);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  const tmp = file + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify({ folder, history }), 'utf8');
  fs.renameSync(tmp, file); // atomar, damit ein Absturz nichts halb schreibt
}

function loadSession(dir, folder) {
  try {
    const data = JSON.parse(fs.readFileSync(fileFor(dir, folder), 'utf8'));
    return data && data.folder === folder && Array.isArray(data.history) ? data.history : [];
  } catch { return []; }
}

module.exports = { saveSession, loadSession };
