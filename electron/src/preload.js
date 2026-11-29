const { contextBridge, ipcRenderer } = require('electron');
contextBridge.exposeInMainWorld('swiftyApi', {
  pickFolder: () => ipcRenderer.invoke('pick-folder'),
  exportXml: (payload) => ipcRenderer.invoke('export-xml', payload),
});
