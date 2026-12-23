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

/* components.js -- components in the page's designer (v0.59;
   docs/PREPACKAGED.md): the palette's components, a component placed, its
   builder drawn from its descriptor's settings, the data map, and what a run
   needs beside the program.  What a component is, and every rule on it, is
   ooRexx in the page's session (OodComponents.cls, the plugins' settings
   classes, OodDesign~dataMap): this file shows them.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   await OodComponentsPage.setup(sess, { rx, status, design, refresh, select })
   await OodComponentsPage.paletteEntries(lang)   [{id, label}]
   await OodComponentsPage.place(id, x, y)          its name, after the builder
   OodComponentsPage.setUp(name)                    the builder
   OodComponentsPage.dataMap()                      the data map panel
   await OodComponentsPage.runFiles()               { files, env } for rexx.run
   A password typed into "Add a user" goes to the session's HMAC and is
   cleared from its field at once: only the users file's line is kept. */
(function () {
  'use strict';
  const D = document;
  const T = (key, ...a) => window.OodT(key, ...a);
  const lines = (t) => String(t || '').split('\n').filter((l) => l !== '');
  const el = (tag, props, ...kids) => { const e = Object.assign(D.createElement(tag), props || {}); e.append(...kids); return e; };
  let cfg = null, ready = false;
  const files = {};                         // file name -> text: data files for the run (uploaded, or made here)
  async function call(code, ...args) { return cfg.rx(() => cfg.sess.eval(code, ...args)); }
  const lang = () => (window.OodNlsPage && window.OodNlsPage.lang) || 'en';

  async function setup(sess, options) {
    cfg = Object.assign({ status: () => {}, rx: (fn) => fn() }, options, { sess });
    try {
      await sess.loadPackage('OodComponents.cls');
      await call('.local~oodShelf = .OodComponentShelf~new("plugins", .oodPluginsHost); return 0');
      ready = true;
    } catch (e) { ready = false; console.warn('components: none', e); }
  }
  async function paletteEntries() {
    if (!ready) return [];
    return lines(await call('use arg l; return .oodShelf~paletteLines(l)', lang())).map((l) => { const [id, label] = l.split('\t'); return { id, label }; });
  }
  async function place(id, x, y) {
    const name = String(await call('use arg d, i, x, y, l; return .oodShelf~place(d, i, x, y, l)', cfg.design(), id, x, y, lang()));
    await cfg.refresh(name);
    cfg.status(T('studio.componentPlaced', name));
    setUp(name);
    return name;
  }

  /* ---- the builder, drawn from the descriptor's settings -------------------- */
  let box = null;
  async function setUp(name) {
    const rows = lines(await call('use arg d, n, l; return .oodShelf~settingLines(d, n, l)', cfg.design(), name, lang()))
      .map((l) => { const [key, kind, label, value, choices] = l.split('\t'); return { key, kind, label, value: value || '', choices: choices || '' }; });
    if (box) box.remove();
    box = el('div', { id: 'compPanel' });
    const form = el('div', { className: 'cp-box' });
    form.append(el('div', { className: 'cp-head' }, el('strong', { textContent: T('comp.page.setup', name) })));
    const body = el('div', { className: 'cp-body' }); form.append(body);
    const inputs = {};
    for (const r of rows) {
      const row = el('label', { className: 'cp-row' }, el('span', { textContent: r.label }));
      let i;
      if (r.kind === 'choice' || r.kind === 'panel') {
        i = el('select');
        const opts = r.kind === 'panel' ? [['', T('comp.page.nobody')]].concat(r.choices.split('|').filter(Boolean).map((p) => [p, p]))
          : r.choices.split('|').filter(Boolean).map((p) => { const k = p.indexOf('='); return k < 0 ? [p, p] : [p.slice(0, k), p.slice(k + 1)]; });
        for (const [v, t] of opts) i.append(el('option', { value: v, textContent: t }));
        i.value = r.value || (r.kind === 'panel' && opts.length === 2 ? opts[1][0] : (opts[0] ? opts[0][0] : ''));
      } else if (r.kind === 'check') {
        i = el('input', { type: 'checkbox', checked: r.value.toLowerCase() === 'test' });
      } else {
        i = el('input', { type: 'text', value: r.value, size: 40 });
        if (r.kind === 'residency') { i.size = 8; i.placeholder = 'UK'; }
      }
      i.dataset.key = r.key; inputs[r.key] = { i, r };
      row.append(i); body.append(row);
      if (r.kind === 'users') body.append(usersRow(() => i.value || 'users.txt'));
    }
    // data files the program reads beside it (a users file, recorded screens): uploaded here, kept for the page's runs
    const up = el('input', { type: 'file', multiple: true });
    up.addEventListener('change', async () => {
      for (const f of up.files) files[f.name] = await f.text();
      note(T('comp.page.filesKept', Object.keys(files).join(', ')));
    });
    body.append(el('label', { className: 'cp-row' }, el('span', { textContent: T('comp.page.files') }), up));
    const msg = el('div', { className: 'cp-note' }); body.append(msg);
    const note = (t, bad) => { msg.textContent = t; msg.classList.toggle('bad', !!bad); };
    const ok = el('button', { textContent: T('btn.ok'), id: 'cpOk' }), cancel = el('button', { textContent: T('btn.cancel'), id: 'cpCancel' });
    form.append(el('div', { className: 'cp-foot' }, ok, cancel));
    cancel.onclick = () => { box.remove(); box = null; };
    ok.onclick = async () => {
      const v = Object.values(inputs).map(({ i, r }) => r.key + '\t' + (r.kind === 'check' ? (i.checked ? 'test' : '') : i.value)).join('\n');
      const why = String(await call('use arg d, n, v; return .oodShelf~configure(d, n, v)', cfg.design(), name, v));
      if (why) { note(why, true); return; }
      box.remove(); box = null;
      await cfg.refresh(name);
      cfg.status(T('studio.componentSet', name));
    };
    box.append(form); D.body.append(box);
  }
  function usersRow(fileName) {             // "Add a user": its line made in the session, the password cleared at once
    const u = el('input', { type: 'text', size: 10, placeholder: T('comp.page.user') });
    const p = el('input', { type: 'password', size: 10, placeholder: T('comp.page.password') });
    const add = el('button', { textContent: T('comp.page.addUser') });
    const said = el('span', { className: 'hint' });
    add.onclick = async (e) => {
      e.preventDefault();
      const pw = p.value; p.value = '';
      let line = '';
      try { line = String(await call('use arg u, p; return .oodShelf~settingsClass(.oodShelf~entry("logon"))~userLine(.oodShelf, u, p)', u.value, pw)); }
      catch (er) { said.textContent = String(er && er.message || er).split('\n')[0]; return; }
      if (!line) { said.textContent = T('comp.page.userRefused'); return; }
      const f = fileName();
      const keep = lines(files[f]).filter((l) => l.split(':')[0].toLowerCase() !== u.value.trim().toLowerCase());
      files[f] = keep.concat([line]).join('\n') + '\n';
      said.textContent = T('comp.page.userAdded', u.value.trim(), f);
    };
    return el('div', { className: 'cp-row cp-users' }, el('span', { textContent: T('comp.page.addUser') }), u, p, add, said);
  }

  /* ---- the data map --------------------------------------------------------- */
  async function dataMap() {
    const rows = lines(await call('use arg d; return d~dataMapLines', cfg.design())).map((l) => l.split('\t'));
    const res = String(await call('use arg d; return d~getProp("form", "residency")', cfg.design()));
    if (box) box.remove();
    box = el('div', { id: 'compPanel' });
    const form = el('div', { className: 'cp-box wide' });
    form.append(el('div', { className: 'cp-head' }, el('strong', { textContent: T('datamap.title') })));
    const body = el('div', { className: 'cp-body' }, el('div', { textContent: T('datamap.residency', res) }));
    const table = el('table', { className: 'cp-map', id: 'cpMap' });
    let bad = 0;
    for (const [comp, kind, ep, where, prot, problem, flows] of rows) {
      if (problem) bad++;
      table.append(el('tr', { className: problem ? 'bad' : '' }, el('td', { textContent: comp + ' (' + kind + ')' }), el('td', { textContent: ep }),
        el('td', { textContent: where || '?' }), el('td', { textContent: prot }),
        el('td', { textContent: problem ? T('datamap.refused', problem) : T('datamap.ok') }), el('td', { textContent: flows })));
    }
    body.append(table, el('div', { className: 'cp-note', id: 'cpMapSummary', textContent: rows.length ? T('datamap.summary', rows.length, bad) : T('datamap.none') }));
    const close = el('button', { textContent: T('btn.close'), id: 'cpClose' });
    close.onclick = () => { box.remove(); box = null; };
    form.append(body, el('div', { className: 'cp-foot' }, close));
    box.append(form); D.body.append(box);
  }

  /* ---- a run: the base, the runtimes, the samples, the plugins' estate files -- */
  const fetched = {};
  async function text(rel) {
    if (!(rel in fetched)) {
      const r = await fetch(rel);
      if (!r.ok) throw new Error(T('comp.page.noFile', rel));
      fetched[rel] = await r.text();
    }
    return fetched[rel];
  }
  async function runFiles() {
    if (!ready) return { files: {}, env: {} };
    const need = lines(await call('use arg d; return .oodShelf~runLines(d)', cfg.design())).map((l) => l.split('\t'));
    if (!need.length) return { files: {}, env: {} };
    const out = { '/home/rexx/OodComponent.cls': await text('OodComponent.cls') };
    for (const [kind, rel, name] of need) {
      if (kind === 'runtime') out['/home/rexx/' + name] = await text('plugins/' + rel);
      else if (kind === 'sample') { if (!(name in files)) out['/home/rexx/' + name] = await text('plugins/' + rel); }
      else if (kind === 'plugin') {
        for (const f of lines(await text('plugins/' + rel + '/files.txt'))) {
          if (f.startsWith('estate/')) out['/home/rexx/' + f] = await text('plugins/' + f);
        }
      }
    }
    for (const [n, t] of Object.entries(files)) out['/home/rexx/' + n] = t;
    return { files: out, env: { ESTATE_PACKAGES: '/home/rexx/estate' } };
  }
  const has = async () => ready && Number(await call('use arg d; return d~components~items', cfg.design())) > 0;

  window.OodComponentsPage = { setup, paletteEntries, place, setUp, dataMap, runFiles, has, files };
})();
