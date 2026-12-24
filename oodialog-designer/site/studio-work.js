/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer. All rights reserved.                          */
/*                                                                            */
/* This program and the accompanying materials are made available under       */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution. A copy is also available at the following address:           */
/* https://www.oorexx.org/license.html                                        */
/*                                                                            */
/* Redistribution and use in source and binary forms, with or                 */
/* without modification, are permitted provided that the following            */
/* conditions are met:                                                        */
/*                                                                            */
/* Redistributions of source code must retain the above copyright             */
/* notice, this list of conditions and the following disclaimer.              */
/* Redistributions in binary form must reproduce the above copyright          */
/* notice, this list of conditions and the following disclaimer in            */
/* the documentation and/or other materials provided with the distribution.   */
/*                                                                            */
/* Neither the name of Tom Dyer nor the names of the contributors             */
/* may be used to endorse or promote products derived from this               */
/* software without specific prior written permission.                        */
/*                                                                            */
/* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS        */
/* "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT          */
/* LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS          */
/* FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT   */
/* OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,      */
/* SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED   */
/* TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA,        */
/* OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY     */
/* OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING    */
/* NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS         */
/* SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.               */
/*                                                                            */
/*----------------------------------------------------------------------------*/

/* studio-work.js -- the person's files of the studio on the page (studio.html).

   ooRexx/WASM's files are in memory and end with the page.  Those in the
   studio's work folder are kept here, in this browser (IndexedDB), told by
   src/OodPageFiles.cls as they change, and put back when the page is opened
   again.  The Files panel lists them: download one or all (a .zip), upload,
   delete.  Nothing leaves the browser.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).

   const files = await OodStudioWork.open(folder)   {path: Uint8Array}, kept from before
   OodStudioWork.times()                            "seconds path" lines, their times
   window.oodStudioWork                             what the Rexx side calls: keep gone left take */
(() => {
  'use strict';
  const D = document, FS = '\x1f';
  const kept = new Map();                            // path -> {data, stamp, at}
  const inbox = [];
  let db = null, folder = '', trouble = '', ended = false, button = null, panel = null, list = null, note = null;
  const el = (tag, props, ...kids) => { const e = Object.assign(D.createElement(tag), props || {}); e.append(...kids); return e; };

  // ---- the browser's database: one store, path -> {data, stamp, at}
  const asked = (rq) => new Promise((yes, no) => { rq.onsuccess = () => yes(rq.result); rq.onerror = () => no(rq.error); });
  async function store(change) {
    if (!db) return;
    try {
      const t = db.transaction('files', 'readwrite'); change(t.objectStore('files'));
      await new Promise((yes, no) => { t.oncomplete = yes; t.onabort = t.onerror = () => no(t.error || new Error('not written')); });
    } catch (e) { say('This browser could not keep a file (' + (e && e.message || e) + '). Download what matters.'); }
  }
  async function open(dir) {
    folder = dir.replace(/\/$/, '');
    try {
      const rq = indexedDB.open('oodStudioWork', 1);
      rq.onupgradeneeded = () => rq.result.createObjectStore('files');
      db = await asked(rq);
      const s = db.transaction('files').objectStore('files');
      const [keys, values] = await Promise.all([asked(s.getAllKeys()), asked(s.getAll())]);
      keys.forEach((k, i) => kept.set(k, values[i]));
      if (navigator.storage && navigator.storage.persist) navigator.storage.persist().catch(() => {});   // asked not to clear them when space runs short
    } catch (e) { db = null; say('This browser keeps no files for this page (a private window?): they end with it. Download what matters.'); }
    if (navigator.locks) navigator.locks.request('oodStudioWork', { ifAvailable: true }, (lock) => {
      if (!lock) { say('The studio is open in another tab too: a file saved in both is kept as the last one saved.'); return undefined; }
      return new Promise(() => {});                  // held while this page is open
    }).catch(() => {});
    const files = {}; for (const [p, f] of kept) files[p] = f.data; return files;
  }
  const times = () => [...kept].map(([p, f]) => f.stamp + ' ' + p + '\n').join('');

  // ---- what the Rexx side calls
  const bytes = (b64) => Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
  const base64 = (data) => { let s = ''; for (let i = 0; i < data.length; i += 32768) s += String.fromCharCode.apply(null, data.subarray(i, i + 32768)); return btoa(s); };
  window.oodStudioWork = {
    keep(path, b64, stamp) {          // (not "put": js.cls has a put of its own)
      const f = { data: bytes(String(b64)), stamp: String(stamp), at: Date.now() };
      kept.set(String(path), f); store((s) => s.put(f, String(path))); show(); return '1';
    },
    gone(path) { kept.delete(String(path)); store((s) => s.delete(String(path))); show(); return '1'; },
    left(path, size) { say(shortName(String(path)) + ' is too big to keep (' + sizeOf(Number(size)) + '): it ends with this page.'); return '1'; },
    take() { return inbox.length ? inbox.shift() : ''; },
  };

  // ---- the panel
  const own = (p) => p.startsWith(folder + '/');
  const shortName = (p) => own(p) ? p.slice(folder.length + 1) : 'unsaved work';
  const sizeOf = (n) => n < 1024 ? n + ' bytes' : n < 1048576 ? (n / 1024).toFixed(1) + ' KB' : (n / 1048576).toFixed(1) + ' MB';
  const mine = () => [...kept.keys()].filter(own).sort((a, b) => a.localeCompare(b));
  function say(text) { trouble = text; if (note) { note.textContent = text; note.hidden = !text; } if (button && text) button.classList.add('warn'); }
  function hand(data, name, type) {
    const a = el('a', { href: URL.createObjectURL(new Blob([data], { type: type || 'application/octet-stream' })), download: name });
    D.body.appendChild(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(a.href), 10000);
  }
  function drop(path) {                              // the studio's copy goes too, and it tells of that; when it has ended, only this one
    inbox.push('DELETE' + FS + path + FS); if (ended) window.oodStudioWork.gone(path);
  }
  async function take(chosen) {
    for (const f of chosen) {
      const data = new Uint8Array(await f.arrayBuffer()), path = folder + '/' + f.name.replace(/[\\/\x00-\x1f]/g, '_');
      inbox.push('WRITE' + FS + path + FS + base64(data));
    }
    if (chosen.length) say(chosen.length === 1 ? chosen[0].name + ' is in the work folder: File > Open... in the studio opens it.' : chosen.length + ' files are in the work folder.');
  }
  function show() {
    const names = mine();
    if (button) button.textContent = 'Files (' + names.length + ')';
    if (!panel || panel.hidden) return;
    list.textContent = '';
    if (!names.length) list.append(el('p', { textContent: 'No files yet: what you save in the studio is listed here.' }));
    const rows = new Map();                          // a folder is one row, whatever is in it (a database is many files)
    for (const p of names) { const n = shortName(p), cut = n.indexOf('/'), row = cut < 0 ? n : n.slice(0, cut + 1); if (!rows.has(row)) rows.set(row, []); rows.get(row).push(p); }
    for (const [row, paths] of rows) {
      const folderRow = row.endsWith('/'), all = paths.map((p) => kept.get(p)), sure = el('button', { textContent: 'Delete' });
      sure.onclick = () => { if (sure.dataset.sure) paths.forEach(drop); else { sure.dataset.sure = 1; sure.textContent = 'Really delete?'; setTimeout(() => { delete sure.dataset.sure; sure.textContent = 'Delete'; }, 4000); } };
      const save = () => folderRow ? hand(zip(paths.map((p) => [shortName(p), kept.get(p)])), row.slice(0, -1) + '.zip', 'application/zip') : hand(all[0].data, row);
      list.append(el('div', { className: 'file' }, el('b', { textContent: row }),
        el('span', { textContent: (folderRow ? paths.length + ' files, ' : '') + sizeOf(all.reduce((n, f) => n + f.data.length, 0)) + ', ' + new Date(Math.max(...all.map((f) => f.at))).toLocaleString() }),
        el('button', { textContent: 'Download', onclick: save }), sure));
    }
  }
  function bar(where) {                              // the button, in the page's bar, and its panel
    D.head.append(el('style', { textContent: '#work{position:fixed;left:8px;bottom:34px;width:min(620px,calc(100vw - 16px));max-height:60vh;overflow:auto;background:#fff;color:#1b1f24;border:1px solid #333;' +
      'box-shadow:0 6px 24px rgba(0,0,0,.4);padding:10px 12px;font:13px system-ui,sans-serif;box-sizing:border-box;z-index:2147483646}#work[hidden]{display:none}#work .file{display:flex;gap:8px;align-items:center;padding:3px 0;border-top:1px solid #e3e6ea}' +
      '#work .file b{flex:1;font-weight:500;overflow-wrap:anywhere}#work .file span{color:#555;white-space:nowrap}#work p{margin:6px 0}#work .note{background:#fff4d6;padding:5px 8px}#bar button.warn{background:#ffd77a}' }));
    button = el('button', { id: 'work-button', textContent: 'Files' });
    note = el('p', { className: 'note', textContent: trouble, hidden: !trouble }); list = el('div');
    const pick = el('input', { type: 'file', multiple: true, hidden: true }); pick.onchange = () => { take([...pick.files]); pick.value = ''; };
    panel = el('div', { id: 'work', hidden: true }, el('p', {}, el('b', { textContent: 'Your files. ' }), 'They are kept in this browser, on this computer, and nowhere else. Clearing this site\'s data deletes them, so download what matters.'), note,
      el('p', {}, el('button', { textContent: 'Upload...', onclick: () => pick.click() }), ' ', el('button', { textContent: 'Download all (.zip)', onclick: () => { if (mine().length) hand(zip(mine().map((p) => [shortName(p), kept.get(p)])), 'ooDialog-Designer-files.zip', 'application/zip'); } })), pick, list);
    button.onclick = () => { panel.hidden = !panel.hidden; if (trouble) button.classList.remove('warn'); show(); };
    if (trouble) button.classList.add('warn');
    where.after(button); D.body.append(panel); show();
  }

  // ---- a .zip, its files stored as they are
  const table = new Uint32Array(256).map((_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xEDB88320 ^ (n >>> 1) : n >>> 1; return n; });
  const crc = (d) => { let c = ~0; for (let i = 0; i < d.length; i++) c = table[(c ^ d[i]) & 255] ^ (c >>> 8); return ~c >>> 0; };
  function zip(entries) {
    const out = [], middle = []; let at = 0;
    const rec = (parts) => { const b = new Uint8Array(parts.reduce((n, [size]) => n + size, 0)), v = new DataView(b.buffer); let o = 0; for (const [size, x] of parts) { if (size === 2) v.setUint16(o, x, true); else v.setUint32(o, x, true); o += size; } return b; };
    for (const [name, f] of entries) {
      const n = new TextEncoder().encode(name), t = new Date(f.at), c = crc(f.data), size = f.data.length;
      const time = t.getHours() << 11 | t.getMinutes() << 5 | t.getSeconds() >> 1, day = (t.getFullYear() - 1980) << 9 | (t.getMonth() + 1) << 5 | t.getDate();
      const same = [[2, 20], [2, 0x800], [2, 0], [2, time], [2, day], [4, c], [4, size], [4, size], [2, n.length], [2, 0]];
      const head = rec([[4, 0x04034b50], ...same]);
      middle.push(rec([[4, 0x02014b50], [2, 20], ...same, [2, 0], [2, 0], [2, 0], [4, 0], [4, at]]), n);
      out.push(head, n, f.data); at += head.length + n.length + size;
    }
    const size = middle.reduce((n, b) => n + b.length, 0);
    return new Blob([...out, ...middle, rec([[4, 0x06054b50], [2, 0], [2, 0], [2, entries.length], [2, entries.length], [4, size], [4, at], [2, 0]])]);
  }
  window.OodStudioWork = { open, times, bar, ended: () => { ended = true; } };
})();
