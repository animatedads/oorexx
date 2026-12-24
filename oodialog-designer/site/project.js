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

/* project.js -- the project in the page's designer (v0.71): the forms of
   one application and its documentation pages on tabs, as in the studio
   (v0.60), with the code layout (v0.63).  Architecture: Tom Dyer.  Code:
   Claude (Opus 5.5).

   The project is an OodProject (OodProject.cls) in the ooRexx/WASM session,
   kept in .local["OOD.PAGE.PROJECT"]: the same class the studio uses.  This
   file only draws it and reports what the user does; it makes no decision
   of its own.  The tabs are drawn from the project's summary; a form's tab
   gives designer.js that form's design (useDesign); a page's tab edits the
   page's text, which every view of the page shares (OodProjectDoc~setText);
   the overview shows the forms, what each opens and its documentation.
   The project is saved as one file, its bundle (OodProject~bundle), and
   kept in the browser between visits: the Project menu offers it back (the
   page itself always starts with a new project).

   Layout: Code layout... in the code pane.  The layout in force is the
   model's choice (OodLayout~chosen): the project's, else the person's
   (kept in the browser), else the designer's; laying out is OodLayout's
   format and formatDesign, refused when the code's meaning would change. */
(function () {
  'use strict';
  const D = document, $ = (id) => D.getElementById(id);
  const T = (...a) => window.OodT(...a);
  const P = '.local["OOD.PAGE.PROJECT"]';
  const OPENING = '.local["OOD.PAGE.PROJECT.OPENING"]';
  const KEEP = 'oodDesigner.project', MINE = 'oodDesigner.layout';
  let sess = null, h = null;
  const at = { kind: 'FORM', name: '' };        // the tab shown: FORM name, DOC name, or OVERVIEW
  const open = [];                              // the page and overview tabs open: {kind, name}
  let sum = { forms: [], docs: [], links: [], layout: '' };
  let docTimer = null, docMode = 'write';

  const ev = (code, ...a) => h.rx(() => sess.eval(code, ...a));
  const esc = (t) => String(t).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const kept = (key = KEEP) => { try { return localStorage.getItem(key) || ''; } catch (e) { return ''; } };
  const BEFORE = KEEP + '.before';               // (v0.84) the project that was open before this one, one click away in the menu
  async function putAside() { await flushAll(); try { localStorage.setItem(BEFORE, String(await sess.eval(`return ${P}~bundle`))); } catch (e) { /* storage may be off */ } }
  const flushAll = async () => { await h.flushCode(); await flushDoc(); };
  const mine = () => { try { return localStorage.getItem(MINE) || ''; } catch (e) { return ''; } };

  async function summary() {
    const text = String(await ev(`return ${P}~summary`));
    const s = { forms: [], docs: [], links: [], layout: '' };
    for (const line of text.split('\n')) {
      const f = line.split('\t');
      if (f[0] === 'FORM') s.forms.push({ name: f[1], title: f[2], doc: f[3], dirty: f[4] === '1' });
      else if (f[0] === 'DOC') s.docs.push({ name: f[1], file: f[2], dirty: f[3] === '1' });
      else if (f[0] === 'LINK') s.links.push([f[1], f[2]]);
      else if (f[0] === 'LAYOUT') s.layout = f[1] || '';
    }
    sum = s;
    return s;
  }

  /* ---- the tab strip ---- */
  function drawTabs() {
    const bar = $('tabs'); bar.textContent = '';
    const add = (kind, name, label, closable) => {
      const b = D.createElement('button');
      b.className = 'tab' + (at.kind === kind && (kind === 'OVERVIEW' || at.name === name) ? ' on' : '');
      b.setAttribute('role', 'tab'); b.dataset.kind = kind; b.dataset.name = name;
      b.textContent = label;
      b.addEventListener('click', () => show(kind, name).catch((e) => h.status(String(e), true)));
      if (closable) {
        const x = D.createElement('span'); x.className = 'x'; x.textContent = '×'; x.title = T('proj.tab.close');
        x.addEventListener('click', (e) => { e.stopPropagation(); closeTab(kind, name).catch(() => {}); });
        b.appendChild(x);
      }
      bar.appendChild(b);
    };
    for (const f of sum.forms) add('FORM', f.name, f.name, false);
    for (const o of open) {
      if (o.kind === 'DOC') { if (sum.docs.some((d) => d.name === o.name)) add('DOC', o.name, '📄 ' + o.name, true); }
      else add('OVERVIEW', '', T('proj.tab.overview'), true);
    }
  }
  async function closeTab(kind, name) {
    const i = open.findIndex((o) => o.kind === kind && o.name === name);
    if (i >= 0) open.splice(i, 1);
    if (at.kind === kind && at.name === name) await show('FORM', sum.forms[0].name);
    else drawTabs();
  }
  function openTab(kind, name) {
    if (!open.some((o) => o.kind === kind && o.name === name)) open.push({ kind, name });
  }

  /* ---- showing a tab ---- */
  function panes(kind) {
    const form = kind === 'FORM';
    $('work').hidden = !form; $('events').hidden = !form;
    $('docView').hidden = kind !== 'DOC'; $('overView').hidden = kind !== 'OVERVIEW';
    D.body.classList.toggle('onPage', !form);
  }
  async function show(kind, name = '') {
    await h.flushCode();
    await flushDoc();
    if (kind === 'FORM') {
      const d = await ev(`use arg n; return ${P}~formNamed(n)~design`, name);
      at.kind = 'FORM'; at.name = name;
      panes('FORM');
      await h.useDesign(d);                      // (designer.js: the form drawn, its code pane, refreshed)
    } else if (kind === 'DOC') {
      openTab('DOC', name);
      at.kind = 'DOC'; at.name = name;
      panes('DOC');
      $('docName').value = name;
      $('docText').value = String(await ev(`use arg n; return ${P}~docNamed(n)~text`, name));
      drawDoc();
    } else {
      openTab('OVERVIEW', '');
      at.kind = 'OVERVIEW'; at.name = '';
      panes('OVERVIEW');
      await drawOverview();
    }
    await summary();
    drawTabs();
  }

  /* ---- a documentation page: written as Markdown, previewed ---- */
  function drawDoc() {
    $('docWrite').classList.toggle('on', docMode === 'write'); $('docPreviewBtn').classList.toggle('on', docMode === 'preview');
    $('docText').hidden = docMode !== 'write'; $('docPreview').hidden = docMode !== 'preview';
    if (docMode === 'preview') $('docPreview').innerHTML = markdown($('docText').value);
  }
  async function flushDoc() {
    if (!docTimer) return;
    clearTimeout(docTimer); docTimer = null;
    if (at.kind === 'DOC') await ev(`use arg n, t; ${P}~docNamed(n)~setText(t); return ""`, at.name, $('docText').value);
    keepSoon();
  }
  // a small, safe Markdown: everything escaped first, then headings, lists, code, emphasis
  function markdown(src) {
    const out = []; let list = false, code = false, para = [];
    const inline = (t) => esc(t).replace(/`([^`]+)`/g, '<code>$1</code>').replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>').replace(/\*([^*]+)\*/g, '<em>$1</em>');
    const endPara = () => { if (para.length) { out.push('<p>' + para.map(inline).join(' ') + '</p>'); para = []; } };
    const endList = () => { if (list) { out.push('</ul>'); list = false; } };
    for (const line of String(src).split('\n')) {
      if (/^```/.test(line)) { endPara(); endList(); out.push(code ? '</code></pre>' : '<pre><code>'); code = !code; continue; }
      if (code) { out.push(esc(line) + '\n'); continue; }
      const hd = line.match(/^(#{1,6})\s+(.*)$/);
      if (hd) { endPara(); endList(); out.push(`<h${hd[1].length}>${inline(hd[2])}</h${hd[1].length}>`); continue; }
      const li = line.match(/^\s*[-*]\s+(.*)$/);
      if (li) { endPara(); if (!list) { out.push('<ul>'); list = true; } out.push('<li>' + inline(li[1]) + '</li>'); continue; }
      if (!line.trim()) { endPara(); endList(); continue; }
      endList(); para.push(line);
    }
    endPara(); endList(); if (code) out.push('</code></pre>');
    return out.join('');
  }

  /* ---- the overview ---- */
  async function drawOverview() {
    const s = await summary();
    const name = String(await ev(`return ${P}~name`));
    const mermaid = String(await ev(`return ${P}~overview`));
    const opens = (f) => s.links.filter((l) => l[0] === f).map((l) => l[1]);
    const box = $('overView'); box.textContent = '';
    const h2 = D.createElement('h2'); h2.textContent = T('proj.ov.title', name); box.appendChild(h2);
    const t = D.createElement('table'); t.className = 'ov';
    t.innerHTML = `<thead><tr><th>${esc(T('proj.ov.form'))}</th><th>${esc(T('proj.ov.titleCol'))}</th><th>${esc(T('proj.ov.opens'))}</th><th>${esc(T('proj.ov.docs'))}</th></tr></thead>`;
    const tb = D.createElement('tbody');
    for (const f of s.forms) {
      const tr = D.createElement('tr');
      const cell = (content) => { const td = D.createElement('td'); if (content instanceof Node) td.appendChild(content); else td.textContent = content; tr.appendChild(td); };
      const link = (label, go) => { const a = D.createElement('a'); a.href = '#'; a.textContent = label; a.addEventListener('click', (e) => { e.preventDefault(); go().catch(() => {}); }); return a; };
      cell(link(f.name, () => show('FORM', f.name)));
      cell(f.title);
      const o = D.createElement('span');
      opens(f.name).forEach((n, i) => { if (i) o.append(', '); o.append(link(n, () => show('FORM', n))); });
      if (!opens(f.name).length) o.textContent = T('proj.ov.none');
      cell(o);
      cell(f.doc ? link(f.doc, () => show('DOC', f.doc)) : T('proj.ov.none'));
      tb.appendChild(tr);
    }
    t.appendChild(tb); box.appendChild(t);
    const pages = s.docs.filter((d) => !s.forms.some((f) => f.doc === d.name));
    if (pages.length) {
      const p = D.createElement('p'); p.append(T('proj.ov.pages') + ': ');
      pages.forEach((d, i) => { if (i) p.append(', '); const a = D.createElement('a'); a.href = '#'; a.textContent = d.name; a.addEventListener('click', (e) => { e.preventDefault(); show('DOC', d.name).catch(() => {}); }); p.append(a); });
      box.appendChild(p);
    }
    const lp = D.createElement('p'); lp.textContent = T('proj.ov.layout', s.layout || T('proj.ov.none')); box.appendChild(lp);
    const cp = D.createElement('p'); cp.className = 'hint'; cp.textContent = T('proj.ov.chart'); box.appendChild(cp);
    const pre = D.createElement('pre'); pre.className = 'mermaid-src'; pre.textContent = mermaid; box.appendChild(pre);
  }

  /* ---- the project menu ---- */
  function menu(x, y, title, items) {
    const m = $('menu'); m.textContent = '';
    const hd = D.createElement('div'); hd.className = 'mh'; hd.textContent = title; m.appendChild(hd);
    for (const it of items) {
      const d = D.createElement('div'); d.dataset.item = it.id || '';
      d.append(it.label); if (it.note) d.append(Object.assign(D.createElement('small'), { textContent: it.note }));
      if (it.on) d.classList.add('chosen');
      d.addEventListener('click', () => { m.hidden = true; Promise.resolve(it.go()).catch((e) => h.status(String(e && e.message || e), true)); });
      m.appendChild(d);
    }
    h.openMenu(x, y);
  }
  function projectMenu() {
    const r = $('btnProject').getBoundingClientRect();
    menu(r.left, r.bottom + 2, T('proj.menu'), [
      { id: 'newForm', label: T('proj.newForm'), go: newForm },
      { id: 'docs', label: T('proj.docs'), go: docsOfForm },
      { id: 'newPage', label: T('proj.newPage'), go: newPage },
      { id: 'overview', label: T('proj.overview'), go: () => show('OVERVIEW') },
      { id: 'save', label: T('proj.save'), go: save },
      { id: 'open', label: T('proj.open'), go: () => $('projFile').click() },
      { id: 'new', label: T('proj.new'), go: fresh },
      ...(kept(BEFORE) ? [{ id: 'restore', label: T('proj.restore'), go: () => openBundle(kept(BEFORE), T('proj.restore.name')) }] : []),
    ]);
  }
  async function newForm() {
    await h.flushCode();
    const n = String(await ev(`return ${P}~newForm~name`));
    await show('FORM', n);
    h.status(T('proj.formAdded', n)); keepSoon();
  }
  async function docsOfForm() {
    if (at.kind !== 'FORM') return;
    await h.flushCode();
    const n = String(await ev(`use arg f; return ${P}~docFor(${P}~formNamed(f))~name`, at.name));
    await show('DOC', n); keepSoon();
  }
  async function newPage() {
    const n = String(await ev(`p = ${P}; i = 1; n = "Notes"
      do while p~docNamed(n) \\== .nil; i += 1; n = "Notes" || i; end
      p~addDoc(n, n || ".md", "# " || n || "0a"x); return n`));
    await show('DOC', n);
    h.status(T('proj.pageAdded', n)); keepSoon();
  }
  async function renamePage() {
    const to = $('docName').value.trim(), from = at.name;
    if (!to || to === from) { $('docName').value = from; return; }
    const ok = String(await ev(`use arg a, b; p = ${P}; if p~docNamed(b) \\== .nil then return 0
      p~docNamed(a)~name = b; do f over p~forms; if f~docName == a then f~docName = b; end; p~dirty = .true; return 1`, from, to));
    if (ok !== '1') { $('docName').value = from; h.status(T('proj.nameTaken', to), true); return; }
    const o = open.find((x) => x.kind === 'DOC' && x.name === from); if (o) o.name = to;
    at.name = to; await summary(); drawTabs(); h.status(T('proj.renamed', to)); keepSoon();
  }

  /* ---- one file: save, open, kept in the browser ---- */
  async function bundle() { await h.flushCode(); await flushDoc(); return String(await ev(`return ${P}~bundle`)); }
  async function save() {
    const text = await bundle();
    const name = String(await ev(`return ${P}~name`)) + '.oodbundle';
    const a = D.createElement('a'); a.href = URL.createObjectURL(new Blob([text], { type: 'text/plain' }));
    a.download = name; D.body.appendChild(a); a.click(); a.remove();
    h.status(T('proj.saved', name));
  }
  async function openBundle(text, label) {
    await ev(`use arg t; ${OPENING} = .OodProject~fromBundle(t); return ""`, text);   // (refused here if it is not one: nothing is put aside)
    await putAside();
    await ev(`${P} = ${OPENING}; return ""`);
    open.length = 0;
    const s = await summary();
    await show('FORM', s.forms[0].name);
    h.status(T('proj.opened', label, s.forms.length, s.docs.length)); keepSoon();
    return true;
  }
  async function fresh() {
    await putAside();
    await ev(`p = .OodProject~new("MyProject"); p~addForm(.OodDesign~new("MyDialog")); ${P} = p; return ""`);
    open.length = 0;
    const s = await summary();
    await show('FORM', s.forms[0].name);
    h.status(T('proj.started')); keepSoon();
  }
  let keepTimer = null, keepFailed = false;
  function keepSoon() {                          // the project kept in the browser, for the next visit
    clearTimeout(keepTimer);
    keepTimer = setTimeout(async () => {
      let text = '';
      try { text = String(await sess.eval(`return ${P}~bundle`)); localStorage.setItem(KEEP, text); keepFailed = false; }
      catch (e) { if (text && !keepFailed) { keepFailed = true; h.status(T('proj.notKept'), true); } }   // said once: storage off or full
    }, 800);
  }

  /* ---- the code layout ---- */
  async function layoutMenu() {
    const r = $('btnLayout').getBoundingClientRect();
    const list = String(await ev('s = ""; do a over .OodLayout~available; s = s || a[1] || "09"x || a[2] || "0a"x; end; return s'))
      .split('\n').filter(Boolean).map((l) => l.split('\t'));
    const force = String(await ev(`use arg m; c = .OodLayout~chosen(${P}, m); return c[1]~name || "09"x || c[2]`, mine())).split('\t');
    const s = await summary();
    const items = [
      { id: 'this', label: T('lay.this'), go: layOutThis },
      { id: 'all', label: T('lay.all'), go: layOutAll },
    ];
    for (const [id, name] of list) items.push({ id: 'mine:' + id, label: T('lay.mine', name), note: id, on: mine() === id, go: () => chooseMine(id, name) });
    if (s.layout) items.push({ id: 'projectOff', label: T('lay.projectOff', s.layout), go: () => projectLayout('') });
    else items.push({ id: 'project', label: T('lay.project'), go: () => projectLayout(mine()) });
    menu(r.left, r.bottom + 2, T('lay.inForce', force[0], T('lay.origin.' + force[1])), items);
  }
  async function chooseMine(id, name) {
    try { localStorage.setItem(MINE, id); } catch (e) { /* storage may be off */ }
    h.status(T('lay.chosen', name));
  }
  async function projectLayout(id) {
    await ev(`use arg l; ${P}~layout = l; ${P}~dirty = .true; return ""`, id);
    h.status(id ? T('lay.projectSet', id) : T('lay.projectNone')); keepSoon();
  }
  async function layOutThis() {
    const code = $('code'); if (code.disabled) return;
    const r = String(await ev(`use arg t, m; l = .OodLayout~chosen(${P}, m)[1]; return l~name || "09"x || l~format(t)`, code.value, mine()));
    const k = r.indexOf('\t'), name = r.slice(0, k), text = r.slice(k + 1);
    if (text === code.value) { h.status(T('layout.unchanged', name)); return; }
    code.value = text;
    code.dispatchEvent(new Event('input', { bubbles: true }));   // (designer.js keeps it, as if typed)
    await h.flushCode();
    h.status(T('layout.done', name));
  }
  async function layOutAll() {
    if (at.kind !== 'FORM') return;
    await h.flushCode();
    const r = String(await ev(`use arg f, m; l = .OodLayout~chosen(${P}, m)[1]; n = l~formatDesign(${P}~formNamed(f)~design); return n || "09"x || l~name`, at.name, mine())).split('\t');
    await h.redrawCode();
    h.status(T('layout.doneAll', r[0], r[1])); keepSoon();
  }

  /* ---- what designer.js calls ---- */
  window.OodProjectPage = {
    async setup(s, hooks) {
      sess = s; h = hooks;
      $('btnProject').addEventListener('click', projectMenu);
      $('btnLayout').addEventListener('click', () => layoutMenu().catch(() => {}));
      $('projFile').addEventListener('change', async () => {
        const f = $('projFile').files[0]; if (!f) return;
        await openBundle(await f.text(), f.name).catch(() => {}); $('projFile').value = '';
      });
      $('docText').addEventListener('input', () => { clearTimeout(docTimer); docTimer = setTimeout(() => flushDoc().catch(() => {}), 600); });
      $('docName').addEventListener('change', () => renamePage().catch(() => {}));
      $('docWrite').addEventListener('click', () => { docMode = 'write'; drawDoc(); });
      $('docPreviewBtn').addEventListener('click', async () => { await flushDoc(); docMode = 'preview'; drawDoc(); });
    },
    // what was being worked on, kept in this browser (v0.84: before, only offered in the menu, and written over by the
    // first change); else a new project with one form.  Answers .true when it is the kept one.
    async start() {
      let back = false;
      if (kept()) back = await sess.eval(`use arg t; ${P} = .OodProject~fromBundle(t); return ${P}~forms~items`, kept()).then((n) => Number(n) > 0, () => {
        try { localStorage.setItem(BEFORE, kept()); } catch (e) { /* kept as it is */ } return false; });
      if (!back) await ev(`p = .OodProject~new("MyProject"); p~addForm(.OodDesign~new("MyDialog")); ${P} = p; return ""`);
      const s = await summary();
      back = back && (s.forms.length > 1 || s.docs.length > 0 || Number(await sess.eval(`d = ${P}~forms[1]~design; return d~controls~items + d~events~items + d~methods~items`)) > 0);
      at.kind = 'FORM'; at.name = s.forms[0].name;
      panes('FORM');
      drawTabs();
      return back;
    },
    async formDesign() { return ev(`use arg n; return ${P}~formNamed(n)~design`, at.name); },
    async place(source) {                        // a program opened (a file, an example): its design on a new tab, or in place of the form of its name
      const r = String(await ev(`use arg t; d = .OodDesign~fromSource(t); p = ${P}; e = p~formNamed(d~getProp("form", "name"))
        if e == .nil then do; e = p~addForm(d); return "ADDED" || "09"x || e~name; end
        e~design~history; e~design~takeState(d~state); e~replaceDesign(e~design)   -- in place: Undo brings back the form it replaced (v0.84)
        return "REPLACED" || "09"x || e~name`, source)).split('\t');
      at.kind = 'FORM'; at.name = r[1];
      panes('FORM');
      await summary(); drawTabs();
      h.status(T(r[0] === 'ADDED' ? 'proj.formAdded' : 'proj.formReplaced', r[1])); keepSoon();
    },
    newForm,
    async changed() {                            // the design changed (a form renamed: its tab follows)
      if (!sess || at.kind !== 'FORM') return;
      const before = sum.forms.map((f) => f.name).join('|');
      await summary();
      if (!sum.forms.some((f) => f.name === at.name)) {
        const was = before.split('|').indexOf(at.name);
        if (was >= 0 && sum.forms[was]) at.name = sum.forms[was].name;
      }
      drawTabs(); keepSoon();
    },
    show, bundle, openBundle,
    get at() { return { ...at }; },
    markdown,
  };
})();
