// Captures an Electron window into a folder, run in Electron's main process (it keeps capturing while
// Julia is busy). Placeholders: WINDOW_ID, FOLDER (a JS string), INTERVAL_MS, KEY (a JS string).
// Frames are JPEGs named <milliseconds since the start>_<width>x<height>.jpg, the size being the
// window's content size in CSS pixels. Evaluates to the start time (ms since the epoch).
(() => {
  const fs = require("fs"), st = { t0: Date.now(), busy: false };
  st.timer = setInterval(() => {
    const w = BrowserWindow.fromId(WINDOW_ID);
    if (st.busy || !w || w.isDestroyed()) return;
    st.busy = true;
    const t = Date.now() - st.t0, [cw, ch] = w.getContentSize();
    w.webContents.capturePage().then(img => {
      fs.writeFileSync(FOLDER + "/" + String(t).padStart(7, "0") + "_" + cw + "x" + ch + ".jpg", img.toJPEG(90));
    }).catch(() => {}).finally(() => { st.busy = false; });
  }, INTERVAL_MS);
  globalThis.__atelierScreencasts = globalThis.__atelierScreencasts || {};
  globalThis.__atelierScreencasts[KEY] = st;
  return st.t0;
})()
