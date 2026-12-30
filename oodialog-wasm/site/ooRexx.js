/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Rexx Language Association. All rights reserved.         */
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
/* Neither the name of Rexx Language Association nor the names                */
/* of its contributors may be used to endorse or promote products             */
/* derived from this software without specific prior written permission.      */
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
/*
 * ooRexx/WASM in the browser: the page-side API.
 *
 *   <script src="ooRexx.js"></script>
 *   const rexx = await ooRexx.load();            // fetch + compile once
 *   const run = rexx.run({
 *     args: ['prog.rex'], files: {'/home/rexx/prog.rex': source},
 *     onOut: (text) => ..., onErr: (text) => ..., onInput: () => ...,
 *   });
 *   run.write('a line\n'); run.close();           // interactive stdin
 *   run.stop();                                    // terminate the run
 *   const {rc, files, stopped, ms} = await run.done;
 *
 * A session (start) is a run that stays, for the page to call Rexx:
 *
 *   const s = await rexx.start({js: {page: true}});   // the options of run()
 *   await s.eval('use arg a, b; return a + b', 2, 3); // '5'
 *   const r = await s.routine('double', 'use arg x; return x * 2');
 *   await r.call(21);                                 // '42'
 *   const p = await s.loadPackage('bank.cls', '::class Account public ...');
 *   const acct = await (await p.findClass('Account')).new(100);
 *   await acct.deposit(50);                           // any message, a Promise
 *   s.stop();
 *
 * Each run gets a fresh interpreter in its own Web Worker (ooRexx-worker.js),
 * so runs are isolated and stop() always works, even in an endless loop.
 * The wasm module is compiled once and the preloaded file package (rexx.img
 * and the extension classes) fetched once, then handed to every run.
 *
 * Needs a cross-origin isolated page (COOP: same-origin, COEP: require-corp)
 * for SharedArrayBuffer: the interpreter uses threads.
 *
 * run() options:
 *   args   program arguments, as on the command line (default [])
 *   files  {path: string | Uint8Array} written before the run (strings as UTF-8)
 *   cwd    working directory (default '/home/rexx'); the files under it are
 *          returned in done.files
 *   env    environment variables
 *   stdin  undefined: interactive (write/close, onInput when the program
 *          waits); a string or Uint8Array: the whole standard input
 *   onOut, onErr   (text, kind) => void, decoded as UTF-8 as it arrives;
 *                  kind is what the interpreter was writing: 'trace' (trace
 *                  lines, and the traceback of an error), 'error' (an error
 *                  message) or 'plain' (anything else).  Trace and error
 *                  messages go where .traceOutput sends them: .error, so
 *                  onErr, unless the program redirects it.
 *   onInput        ({debug}) => void, the program is waiting for standard
 *                  input; debug is true when it is interactive trace reading
 *                  (.debugInput) rather than the program
 *                  Without onOut / onErr, that stream's lines go to the
 *                  JavaScript console (console.log / console.error).
 *   prefixes       mark what comes from Rexx, as BSF4ooRexx does for Rexx
 *                  run from Java: every line written starts with
 *                  'REXXout>' (standard output), 'REXXerr>' (standard error,
 *                  error messages) or 'REXXtrc>' (trace output), and when the
 *                  program waits for input 'REXXin?>' ('REXXdbgIn?>' for
 *                  interactive trace) is written to the output.  true: on;
 *                  false: off; an object changes the strings, {out, err,
 *                  trace, input, debugInput} (a missing one: the default, ''
 *                  or null: none).  Default: on for a stream that goes to
 *                  the console, off for one the page receives (onOut, onErr)
 *   onJdor         (msg) => void, JDOR (the drawing command handler, see
 *                  jdor.cls) shows something; msg.op is
 *                    'window'  {win, visible, title, frame, x, y, width,
 *                              height, alwaysOnTop, resizable}: create or
 *                              update window win (a number)
 *                    'frame'   {win, bitmap}: what window win shows now (an
 *                              ImageBitmap; e.g. transferFromImageBitmap)
 *                    'close'   {win}   'toFront' / 'toBack' {win}
 *                    'clipboard' {win, bitmap, withoutAlpha}
 *                    'print'   {win, bitmap, scaleToPage, x, y, scaleX, scaleY}
 *                  Report the user's moves with run.jdorEvent({op:'moved',
 *                  win, x, y}) and closes with run.jdorEvent({op:'closed', win}).
 *   screen         {width, height} JDOR's winScreenSize (default: the
 *                  window's inner size)
 *   js             the JavaScript realms the Rexx program may use as objects
 *                  (js.cls: .js, .JSObject), each off by default:
 *                    worker: true   the Web Worker that runs it (.js): fetch
 *                                   (with this site's cookies), IndexedDB,
 *                                   WebSocket, eval, ...
 *                    page: true     this page (.js~page, its window): the DOM,
 *                                   and everything the page's scripts can do
 *                  Each gives the program everything JavaScript can do there:
 *                  grant them only to programs you trust as you trust your own
 *                  scripts.  The page realm loads js-realm.js (next to
 *                  ooRexx.js) on first use; the program's page objects live
 *                  until the run ends, and the event handlers it set up
 *                  (.js~handler) do nothing after it.
 *   dom            {root} where ADDRESS DOM (dom.cls; needs js.page) starts:
 *                  a CSS selector of this page ('#app'), null for nowhere
 *                  (the program must make a panel with NEW, or say ROOT
 *                  PAGE), or by default the page's body.  The program sees it
 *                  as the environment variable ORX_DOM_ROOT ('none' for null)
 *
 * Calling Rexx: a Rexx object that comes to the page (an argument of a
 * handler, a result) is a RexxProxy (js-realm.js; o.name(args), sendMessage,
 * ...).  The page cannot wait, so each call is queued as an event and gives a
 * Promise of its result: the Rexx thread taking events (.js~runEventLoop,
 * .js~nextEvent) runs it (a condition rejects it with a RexxError); while
 * nobody takes events it waits, and when the run ends it is rejected.
 *
 * start(opts) -> a Promise of a session, once the interpreter is ready.  It
 * runs .js~session (js.cls), which takes events for good, so the session's
 * calls run one at a time, in order.  A session has what run() returns (done,
 * write, close, stop, running, jdorEvent) and
 *   rexx                       the .JSSession (a RexxProxy)
 *   eval(source, ...args)      source run as a routine (USE ARG, RETURN): a
 *                              Promise of its result (undefined when none)
 *   routine(name, source)      a Promise of a Routine: r.call(...args)
 *   loadPackage(name, source)  a Promise of a Package (its prolog run); without
 *                              source, the file name (e.g. 'dom.cls')
 *   addCommandEnvironment(name, fn)  .CommandHandler~register(name,
 *                              .JSCommandHandler~new(fn)): ADDRESS name runs
 *                              fn(command, ctx), a function of the page; a
 *                              Promise of the handler it covers (null if none)
 *                              (needs js: {page: true}); ctx's calls give
 *                              Promises; the result is RC
 *   removeCommandEnvironment(name)   .CommandHandler~deregister(name): a
 *                              Promise of the handler removed (a name with no
 *                              handler: rejected, a RexxError)
 * start(opts) also takes commandEnvironments: {NAME: fn, ...}, registered
 * before the session is handed over; one that fails stops it, and start()
 * is rejected with its error.
 * What these make sees js.cls and the public classes and routines of what the
 * session made before.
 *
 * <script type="text/rexx"> (inline, or src="..."): when the page has any,
 * ooRexx.js starts a session once the document is parsed, with js {worker,
 * page} granted (they are the page's own scripts) and output to the console,
 * and runs them in order, each as a routine named after its src (or "script
 * n"); what one defines, the later ones see, and handlers run after them
 * (the session takes events).  ooRexx.scripts is a Promise of that session
 * (null when the page has no Rexx scripts); a script's error is logged and
 * the next one runs.
 *
 * Debugging: with rexx-debug=1 in the page's address (page.html?rexx-debug=1),
 * ooRexx.js first loads ooRexx-debugger.js from its own directory, a debugger
 * that is not part of ooRexx (without it, a warning, and the scripts run as
 * usual).  That file sets ooRexx.debugger, an object with
 *   prepare(options)           before the session starts: may add to its
 *                              options (e.g. files)
 *   attach(session)            once it has started
 *   instrument(name, source)   the source to run for each script
 * (each may return a Promise; if prepare or attach fails, the scripts run
 * without it).
 */
(function (global) {
  'use strict';
  const here = (global.document && document.currentScript && document.currentScript.src) || '';

  // prefixes: BSF4ooRexx's (BSF.CLS, bsf.redirectTo), the same in every bridge
  const PREFIXES = { out: 'REXXout>', err: 'REXXerr>', trace: 'REXXtrc>', input: 'REXXin?>', debugInput: 'REXXdbgIn?>' };
  function prefixStrings(option, onConsole) {
    const on = option === undefined ? onConsole : !!option;
    if (!on) return null;
    const p = Object.assign({}, PREFIXES);
    if (option && typeof option === 'object') {
      for (const k of Object.keys(PREFIXES)) if (k in option) p[k] = option[k] || '';
    }
    return p;
  }
  // a stream sink: text -> the page's callback, or whole lines -> the console;
  // with prefixes, each line starts with the one for its kind of output
  function sink(callback, log, prefixes, plainKey) {
    let atStart = true, line = '';
    const emit = callback || ((text) => {
      line += text;
      let i;
      while ((i = line.indexOf('\n')) >= 0) { log(line.slice(0, i)); line = line.slice(i + 1); }
    });
    return {
      write(text, kind) {
        if (!text) return;
        if (prefixes) {
          const p = prefixes[kind === 'trace' ? 'trace' : kind === 'error' ? 'err' : plainKey];
          let out = '';
          for (const piece of text.split(/(?<=\n)/)) {
            if (atStart && p) out += p;
            out += piece;
            atStart = piece.endsWith('\n');
          }
          text = out;
        }
        emit(text, kind || 'plain');
      },
      prompt(text) { if (text) { emit(text, 'plain'); atStart = true; } },
      flush() { if (!callback && line) { log(line); line = ''; } },
    };
  }

  // js-realm.js (orxJsRealm), loaded once, when a run grants the page realm
  // or is a session
  let realmScript = null;
  function loadRealm(base) {
    if (!realmScript) {
      realmScript = new Promise((resolve, reject) => {
        if (global.orxJsRealm) { resolve(); return; }
        const s = document.createElement('script');
        s.src = base + 'js-realm.js';
        s.onload = () => resolve();
        s.onerror = () => reject(new Error(base + 'js-realm.js could not be loaded'));
        document.head.appendChild(s);
      });
    }
    return realmScript;
  }
  // an error reply in the bridge's records (wasm/web-js.cpp), without js-realm.js
  function errorBytes(msg) {
    const e = new TextEncoder(), m = e.encode(msg);
    return e.encode('E' + m.length + ':' + msg + 'N0:');
  }

  // the environment, with ORX_DOM_ROOT for the dom option
  function domEnv(opts) {
    const env = Object.assign({}, opts.env || {});
    if (opts.dom && 'root' in opts.dom) env.ORX_DOM_ROOT = opts.dom.root ? String(opts.dom.root) : 'none';
    return env;
  }

  // a session's program (start): .js~session takes events for good
  const SESSION_PATH = '/tmp/ooRexx-session.rex';
  const SESSION_SOURCE = '.js~session\n::requires "js.cls"\n';
  const OP_SESSION = 17;          // the request that hands start() its session (web-js.cpp)

  class ooRexx {
    static async load(base) {
      base = new URL(base || here.slice(0, here.lastIndexOf('/') + 1) || './', global.location.href).href;
      if (!global.crossOriginIsolated) {
        throw new Error('ooRexx/WASM needs a cross-origin isolated page ' +
          '(Cross-Origin-Opener-Policy: same-origin, Cross-Origin-Embedder-Policy: require-corp)');
      }
      const wasmP = WebAssembly.compileStreaming(fetch(base + 'rexx.wasm'));
      const dataP = fetch(base + 'rexx.data').then((r) => {
        if (!r.ok) throw new Error('rexx.data: HTTP ' + r.status);
        return r.arrayBuffer();
      });
      const [wasmModule, data] = await Promise.all([wasmP, dataP]);
      return new ooRexx(base, wasmModule, data);
    }

    constructor(base, wasmModule, data) {
      this.base = base;
      this.wasmModule = wasmModule;
      this.data = data;
    }

    run(opts = {}) {
      return this.launch(opts, null);
    }

    start(opts = {}) {
      let ready, failed;
      const got = new Promise((resolve, reject) => { ready = resolve; failed = reject; });
      const files = Object.assign({}, opts.files || {}, { [SESSION_PATH]: SESSION_SOURCE });
      const run = this.launch(Object.assign({}, opts, { args: [SESSION_PATH], files }), ready);
      run.done.then((r) => failed(new Error('the ooRexx session ended before it started' +
        (r.error ? ': ' + r.error : r.stopped ? ' (stopped)' : ' (rc ' + r.rc + ')'))));
      return got.then(async (rexx) => {
        const s = Object.assign(run, {
          rexx,
          eval: (source, ...args) => rexx.eval(source, ...args),
          routine: (name, source) => rexx.routine(name, source),
          loadPackage: (name, source) => source === undefined ? rexx.loadPackage(name) : rexx.loadPackage(name, source),
          addCommandEnvironment: (name, fn) => rexx.addCommandEnvironment(name, fn),
          removeCommandEnvironment: (name) => rexx.removeCommandEnvironment(name),
        });
        // a registration that fails stops the session: start() is rejected
        try {
          for (const [name, fn] of Object.entries(opts.commandEnvironments || {})) await s.addCommandEnvironment(name, fn);
        } catch (e) { s.stop(); throw e; }
        return s;
      });
    }

    launch(opts, onSession) {
      const enc = new TextEncoder();
      const bytes = (v) => (typeof v === 'string' ? enc.encode(v) : v);
      const cwd = opts.cwd || '/home/rexx';
      const files = {};
      for (const [p, v] of Object.entries(opts.files || {})) files[p] = bytes(v);
      const outDec = new TextDecoder('utf-8'), errDec = new TextDecoder('utf-8');
      const out = sink(opts.onOut, (l) => console.log(l), prefixStrings(opts.prefixes, !opts.onOut), 'out');
      const errs = sink(opts.onErr, (l) => console.error(l), prefixStrings(opts.prefixes, !opts.onErr), 'err');
      const prompts = prefixStrings(opts.prefixes, !opts.onOut);
      const worker = new Worker(this.base + 'ooRexx-worker.js', { name: 'ooRexx-host' });
      const t0 = performance.now();
      let settle, finished = false;
      const done = new Promise((resolve) => { settle = resolve; });
      // the page realm of this run (.js~page), if granted; a session has one
      // anyway, for its Rexx objects (RexxProxy) and calls
      const pageGranted = !!(opts.js && opts.js.page);
      let pageRealm = null;
      const pageEvent = (bytes) => { if (!finished) worker.postMessage({ type: 'jsEvent', bytes }, [bytes.buffer]); };
      // the page's calls of Rexx waiting for their answer: id -> resolve
      let callSeq = 0;
      const calls = new Map();
      const hooks = {
        call(bytes) {
          if (finished) return Promise.reject(new Error('the ooRexx run has ended'));
          const id = ++callSeq;
          return new Promise((resolve, reject) => {
            calls.set(id, { resolve, reject });
            worker.postMessage({ type: 'jsCall', id, bytes }, [bytes.buffer]);
          });
        },
        session(rexx) { if (onSession) onSession(rexx); },
      };
      const pageReady = pageGranted || onSession
        ? loadRealm(this.base).then(() => { pageRealm = global.orxJsRealm('page', pageEvent, undefined, hooks); })
        : null;
      const jsRequest = (m) => {
        if (m.type === 'callReply') {
          const c = calls.get(m.id);
          calls.delete(m.id);
          if (c) c.resolve(m.bytes);
          return;
        }
        const reply = (bytes) => { if (!finished) worker.postMessage({ type: 'jsReply', id: m.id, bytes }, [bytes.buffer]); };
        if (!pageReady || (!pageGranted && m.type === 'call' && m.op !== OP_SESSION)) {
          if (m.type === 'call') reply(errorBytes('Error: the page realm was not granted'));
          return;
        }
        pageReady.then(() => {
          if (!pageRealm) return;
          if (m.type === 'release') { for (const id of m.ids) pageRealm.release(id); return; }
          Promise.resolve(pageRealm.handle(m.op, m.bytes)).then(reply);
        }, (e) => { if (m.type === 'call') reply(errorBytes('Error: ' + e.message)); });
      };
      const end = (result, exited) => {
        if (finished) return;
        finished = true;
        out.write(outDec.decode(), 'plain'); errs.write(errDec.decode(), 'plain');
        out.flush(); errs.flush();
        // a run that exited by itself: its runtime is gone, nothing runs any
        // more; terminating the worker a moment later lets Chromium finish
        // tearing down the worker's own threads first (see wasm/web-pre.js)
        if (exited) setTimeout(() => worker.terminate(), 50);
        else worker.terminate();
        if (pageRealm) pageRealm.close();       // its handlers' functions do nothing now
        pageRealm = null;
        for (const c of calls.values()) c.reject(new Error('the ooRexx run has ended'));
        calls.clear();
        result.ms = performance.now() - t0;
        settle(result);
      };
      worker.onmessage = (ev) => {
        if (finished) return;
        const m = ev.data;
        switch (m.type) {
          case 'out': out.write(outDec.decode(m.bytes, { stream: true }), m.kind); break;
          case 'err': errs.write(errDec.decode(m.bytes, { stream: true }), m.kind); break;
          case 'input':
            if (prompts) out.prompt(m.debug ? prompts.debugInput : prompts.input);
            if (opts.onInput) opts.onInput({ debug: !!m.debug });
            break;
          case 'js': jsRequest(m.msg); break;
          case 'jdor': if (opts.onJdor) opts.onJdor(m.msg); else if (m.msg.bitmap) m.msg.bitmap.close(); break;
          case 'exit': end({ rc: m.rc, files: m.files, stopped: false }, true); break;
          case 'error': end({ rc: null, files: {}, stopped: false, error: m.message }); break;
        }
      };
      worker.onerror = (e) => end({ rc: null, files: {}, stopped: false, error: e.message || 'worker error' });
      worker.postMessage({
        type: 'run', scriptUrl: this.base + 'rexx.js', wasmModule: this.wasmModule,
        data: this.data.slice(0), args: opts.args || [], files, cwd, env: domEnv(opts),
        stdin: opts.stdin === undefined || opts.stdin === null ? null : bytes(opts.stdin),
        screen: opts.screen || { width: global.innerWidth || 1280, height: global.innerHeight || 800 },
        js: { worker: !!(opts.js && opts.js.worker), page: !!(opts.js && opts.js.page) },
      });
      return {
        done,
        write(text) { if (!finished) worker.postMessage({ type: 'stdin', bytes: bytes(text) }); },
        close() { if (!finished) worker.postMessage({ type: 'eof' }); },
        jdorEvent(event) { if (!finished) worker.postMessage({ type: 'jdor', event }); },
        stop() { end({ rc: null, files: {}, stopped: true }); },
        get running() { return !finished; },
      };
    }
  }

  global.ooRexx = ooRexx;

  // <script type="text/rexx">: a session for the page's Rexx scripts
  ooRexx.scripts = null;
  if (global.document && document.querySelector) {
    const base = here.slice(0, here.lastIndexOf('/') + 1) || './';
    const go = () => {
      const scripts = Array.from(document.querySelectorAll('script[type="text/rexx"]'));
      if (!scripts.length) return;
      ooRexx.scripts = runScripts(base, scripts);
      ooRexx.scripts.catch((e) => console.error('ooRexx: ' + (e && e.message || e)));
    };
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', go);
    else go();
  }
  // ?rexx-debug=1: the debugger, ooRexx-debugger.js next to this file (or null)
  function debugRequested() {
    try { return new URLSearchParams(global.location.search).get('rexx-debug') === '1'; }
    catch (e) { return false; }
  }
  function loadDebugger(base) {
    if (ooRexx.debugger) return Promise.resolve(ooRexx.debugger);
    return new Promise((resolve) => {
      const s = document.createElement('script');
      s.src = base + 'ooRexx-debugger.js';
      s.onload = () => resolve(ooRexx.debugger || null);
      s.onerror = () => {
        console.warn('ooRexx: rexx-debug=1, but there is no debugger (' + s.src + ')');
        resolve(null);
      };
      document.head.appendChild(s);
    });
  }
  async function runScripts(base, scripts) {
    const rexx = await ooRexx.load(base);
    let debug = debugRequested() ? await loadDebugger(base) : null;
    const options = { js: { worker: true, page: true } };
    try { if (debug) await debug.prepare(options); }
    catch (e) { console.error('ooRexx: the debugger: ' + (e && e.message || e)); debug = null; }
    const session = await rexx.start(options);
    try { if (debug) await debug.attach(session); }
    catch (e) { console.error('ooRexx: the debugger: ' + (e && e.message || e)); debug = null; }
    let n = 0;
    for (const el of scripts) {
      n++;
      const name = el.src || 'script ' + n;
      try {
        let source = el.textContent;
        if (el.src) {
          const r = await fetch(el.src);
          if (!r.ok) throw new Error(el.src + ': HTTP ' + r.status);
          source = await r.text();
        }
        if (debug) source = await debug.instrument(name, source);
        const routine = await session.routine(name, source);
        await routine.call();
      } catch (e) {
        console.error('ooRexx: ' + name + ': ' + (e && e.message || e));
      }
    }
    return session;
  }
})(typeof self !== 'undefined' ? self : this);
