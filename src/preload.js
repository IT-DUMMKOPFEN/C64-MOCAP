const { contextBridge, ipcRenderer } = require('electron');
contextBridge.exposeInMainWorld('host', { save:(n,d)=>ipcRenderer.invoke('save',n,d), open:()=>ipcRenderer.invoke('open'),
  settings:()=>ipcRenderer.sendSync('settings'), set:c=>ipcRenderer.send('set',c), link:k=>ipcRenderer.send('link',k), showLog:()=>ipcRenderer.invoke('log'), join:()=>ipcRenderer.send('join'), onConf:f=>ipcRenderer.on('conf',(_e,c)=>f(c)) });
