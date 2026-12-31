const { contextBridge, ipcRenderer, webUtils } = require('electron');
contextBridge.exposeInMainWorld('swiftyApi', {
  pickFolder: () => ipcRenderer.invoke('pick-folder'),
  openFolder: (p) => ipcRenderer.invoke('open-folder', p),
  lastFolder: () => ipcRenderer.invoke('last-folder'),
  saveSession: (payload) => ipcRenderer.invoke('save-session', payload),
  exportXml: (payload) => ipcRenderer.invoke('export-xml', payload),
  exportM3u: (payload) => ipcRenderer.invoke('export-m3u', payload),
  confirm: (payload) => ipcRenderer.invoke('confirm', payload),
  reveal: (p) => ipcRenderer.invoke('reveal', p),
  pathForFile: (file) => webUtils.getPathForFile(file),
  onTrackMeta: (cb) => ipcRenderer.on('track-meta', (_e, batch) => cb(batch)),
  onCommand: (cb) => ipcRenderer.on('command', (_e, cmd) => cb(cmd)),
  platform: process.platform,
});
