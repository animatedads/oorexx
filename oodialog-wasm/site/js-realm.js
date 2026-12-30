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
 * ooRexx/WASM: a realm of the JavaScript bridge (.JSObject, see
 * wasm/web-js.cpp and wasm/web/js.cls): orxJsRealm(name, emit, syncCall,
 * hooks) makes one, with handle(op, bytes) -> reply bytes (or a Promise of
 * them) and release(id).
 * Loaded as a --pre-js in the browser build (realm "worker", the Web Worker
 * that hosts the run) and in the Node command-line build (realm "node"),
 * where wasm/js-bridge.js passes it the interpreter's requests, and by
 * ooRexx.js in the page (realm "page", the DOM), which gets the requests for
 * it from the worker by postMessage.  A realm runs on a thread that never
 * blocks.
 *
 *  - handles: every object, function or symbol handed to Rexx gets an id in
 *    its realm, the same id for the same object (so identity holds), counted:
 *    one count per .JSObject made for it, given back when that .JSObject is
 *    garbage collected (its UNINIT).  Id 0 is globalThis, for good;
 *  - names: ooRexx uppercases every message name, so o~getElementById
 *    arrives as GETELEMENTBYID; it is resolved case-insensitively along the
 *    prototype chain (the nearest object that has a match wins; of two
 *    matches there, the one starting in lowercase, as window.document over
 *    window.Document; else an error), with the names of each prototype cached;
 *  - handlers: a .JSHandler (record H) becomes a function of this realm, the
 *    same one each time (so removeEventListener works); called, it does what
 *    its options say to its first argument (preventDefault, stopPropagation,
 *    stopImmediatePropagation).  Synchronous (no option queued, and a realm
 *    given syncCall: the Web Worker, Node), it passes syncCall(bytes) the call
 *    (H "id" + A arguments) and returns what it answers: the Rexx method's
 *    result (or a RexxError thrown) when a Rexx thread was waiting for
 *    JavaScript, else undefined (the method runs on a thread of its own);
 *    queued (option queued, or the page), it passes emit(bytes) the
 *    event (H "id", or "id<tab>L" for option latest, + A arguments, for
 *    js_event in web-js.cpp) and returns undefined at once;
 *  - classes (.js~extend, only with syncCall): a class extending the base
 *    whose overrides pass syncCall M "peer<tab>NAME" (+ S the instance's
 *    reference the first time, U after) + A arguments, as a synchronous
 *    handler; an instance made by Rexx (CONSTRUCT) has a peer, the Rexx
 *    object's id, and goes to Rexx as P "peer"; without one the overrides
 *    run the base's members.  The pair is released by the two collectors
 *    (see Classes below: W, Q);
 *  - values, records and ops: see web-js.cpp.
 */
var orxJsRealm = (function () {
  'use strict';
  const isNode = typeof process !== 'undefined' && !!(process.versions && process.versions.node);

  // a realm: REALM is its name (worker, node, page); emit(bytes) hands the
  // interpreter an event; syncCall(bytes) calls Rexx and waits (where
  // JavaScript can wait: the worker, Node); hooks (the page, from ooRexx.js):
  // call(bytes) -> a Promise of the answer, a call of Rexx queued as an event,
  // and session(object), ooRexx.js's start() getting its session
  // a Rexx condition in a synchronous handler: message, the text; and, from
  // the condition, condition (its name), code ("41.1"), rc and line
  // (numbers), errorText, program, traceback (its lines, joined by "\n"), as
  // far as it has them; description (when it is not empty) and thrown (a
  // boolean: thrown with THROW, not raised); cause, what JavaScript threw,
  // when the condition is the SYNTAX 98.900 that a JavaScript exception became
  const FIELDS = ['condition', 'code', 'rc', 'errorText', 'program', 'line', 'traceback', 'description', 'thrown'];
  // and, hidden, the condition itself (a RexxProxy, for a SYNTAX condition
  // and for a thrown one): thrown back to Rexx untrapped, the RexxError is
  // raised again as it
  const CONDITION = Symbol('condition');
  // and, hidden, what RexxError.throwing() was given: thrown back to Rexx
  // untrapped, such a RexxError is that condition, thrown in the Rexx caller
  const THROWING = Symbol('throwing');
  const plain = (x) => x !== null && typeof x === 'object' &&
    (Object.getPrototypeOf(x) === Object.prototype || Object.getPrototypeOf(x) === null);
  class RexxError extends Error {
    constructor(message, fields) {
      const f = fields || {};
      super(message, 'cause' in f ? { cause: f.cause } : undefined);
      this.name = 'RexxError';
      for (const k of FIELDS) if (f[k] !== undefined) this[k] = f[k];
      if (f.rexx !== undefined) Object.defineProperty(this, CONDITION, { value: f.rexx });
    }
    // throw RexxError.throwing(condition, rc, description, additional): a
    // RexxError that, when JavaScript called by Rexx lets it through, is that
    // condition thrown in the Rexx caller, as THROW throws it.  The arguments
    // are THROW's, in its order (the family's): rc for ERROR, FAILURE and
    // SYNTAX ("40.1") only; in place of rc, an object with any of rc,
    // description and additional names them.  An Array as additional is a
    // Rexx Array of its items
    static throwing(condition, rc, description, additional) {
      if (plain(rc) && description === undefined && additional === undefined) {
        ({ rc, description, additional } = rc);
      }
      const name = String(condition).trim().split(/\s+/).join(' ').toUpperCase();
      const none = (x) => x === undefined || x === null;
      const text = none(description) ? undefined : String(description);
      const e = new RexxError('condition ' + name + ' thrown' + (text ? ': ' + text : ''),
        { condition: name, rc: none(rc) ? undefined : rc, description: text || undefined, thrown: true });
      Object.defineProperty(e, THROWING, { value: { name, rc, description: text, additional } });
      return e;
    }
  }
  // a Rexx object in JavaScript (any but strings, Arrays, Directories,
  // StringTables, which are copied): BSF4ooRexx's RexxProxy names, and any
  // other name sends that message (o.deposit(50) sends DEPOSIT); see
  // makeRealm's rexxProxy() for the rest
  const SEND = Symbol('send'), STR = Symbol('string');
  class RexxProxy {
    sendMessage(name, args) {
      if (args !== undefined && !Array.isArray(args)) throw new TypeError('sendMessage(name, args): args must be an array');
      return this[SEND](name, undefined, args || []);
    }
    sendMessage0(name) { return this[SEND](name, undefined, []); }
    sendMessage1(name, a1) { return this[SEND](name, undefined, [a1]); }
    sendMessage2(name, a1, a2) { return this[SEND](name, undefined, [a1, a2]); }
    sendMessage3(name, a1, a2, a3) { return this[SEND](name, undefined, [a1, a2, a3]); }
    sendMessage4(name, a1, a2, a3, a4) { return this[SEND](name, undefined, [a1, a2, a3, a4]); }
    sendMessage5(name, a1, a2, a3, a4, a5) { return this[SEND](name, undefined, [a1, a2, a3, a4, a5]); }
    sendMessageScope(name, scope, args) {
      if (!(scope instanceof RexxProxy)) throw new TypeError('sendMessageScope(name, scope, args): scope must be a Rexx class');
      if (args !== undefined && !Array.isArray(args)) throw new TypeError('sendMessageScope(name, scope, args): args must be an array');
      return this[SEND](name, scope, args || []);
    }
    toString() { return this[STR]; }               // the Rexx object's string when it last came over
    valueOf() { return this[STR]; }
    [Symbol.toPrimitive]() { return this[STR]; }
  }
  for (const [n, v] of [['RexxError', RexxError], ['RexxProxy', RexxProxy]]) {
    if (!(n in globalThis)) Object.defineProperty(globalThis, n, { value: v, writable: true, configurable: true });
  }
  return function makeRealm(REALM, emit, syncCall, hooks) {
  hooks = hooks || {};
  const enc = new TextEncoder(), dec = new TextDecoder('utf-8');

  // ---- text ---------------------------------------------------------------
  // A Rexx string goes to JavaScript as text: its bytes must be UTF-8 (binary
  // data goes as .js~bytes(s), a Uint8Array); a JavaScript string comes to
  // Rexx as UTF-8, so it must be well-formed (no lone surrogate).  Neither is
  // replaced by U+FFFD: a TypeError instead (SYNTAX 23.900 in Rexx, an
  // invalid data string; in JavaScript, the TypeError).
  // (Descriptive texts, an error's message or a Rexx object's string shown by
  // a RexxProxy, are decoded leniently.)
  const strict = new TextDecoder('utf-8', { fatal: true });
  const NOT_TEXT = Symbol('not text');
  function notText(msg) { const e = new TypeError(msg); e[NOT_TEXT] = true; return e; }
  // the index of the first byte of d that is not part of valid UTF-8
  function badUtf8(d) {
    for (let i = 0; i < d.length;) {
      const b = d[i];
      const n = b < 0x80 ? 0 : b >= 0xC2 && b <= 0xDF ? 1 : b >= 0xE0 && b <= 0xEF ? 2 : b >= 0xF0 && b <= 0xF4 ? 3 : -1;
      if (n < 0) return i;
      const lo = b === 0xE0 ? 0xA0 : b === 0xF0 ? 0x90 : 0x80, hi = b === 0xED ? 0x9F : b === 0xF4 ? 0x8F : 0xBF;
      for (let k = 1; k <= n; k++) {
        const c = d[i + k];
        if (c === undefined || c < (k === 1 ? lo : 0x80) || c > (k === 1 ? hi : 0xBF)) return i;
      }
      i += n + 1;
    }
    return -1;
  }
  const hex2 = (b) => "'" + b.toString(16).toUpperCase().padStart(2, '0') + "'x";
  // the bytes of a Rexx string (what: "argument 2", ...) as a JavaScript string
  function text(d, what) {
    try { return strict.decode(d); } catch (x) { /* below */ }
    const i = badUtf8(d);
    throw notText((what || 'a string') + ' is not valid UTF-8 (byte ' + (i + 1) + ' is ' + hex2(d[i]) +
      '): a Rexx string goes to JavaScript as text; .js~bytes(s) passes its bytes');
  }
  // the index of a lone surrogate in s, or -1
  function loneSurrogate(s) {
    if (typeof s.isWellFormed === 'function' && s.isWellFormed()) return -1;
    for (let i = 0; i < s.length; i++) {
      const c = s.charCodeAt(i);
      if (c >= 0xD800 && c <= 0xDBFF) {
        const d = s.charCodeAt(i + 1);
        if (d >= 0xDC00 && d <= 0xDFFF) { i++; continue; }
        return i;
      }
      if (c >= 0xDC00 && c <= 0xDFFF) return i;
    }
    return -1;
  }
  function checkText(s) {
    const i = loneSurrogate(s);
    if (i < 0) return s;
    throw notText('a JavaScript string that is not well-formed cannot go to Rexx (code unit ' + (i + 1) +
      ' is a lone surrogate, U+' + s.charCodeAt(i).toString(16).toUpperCase() + ')');
  }

  // ---- handles ------------------------------------------------------------
  const objs = [globalThis], counts = [Infinity], free = [];
  const ids = new Map([[globalThis, 0]]);
  function handle(v) {
    let id = ids.get(v);
    if (id === undefined) {
      id = free.length ? free.pop() : objs.length;
      objs[id] = v; counts[id] = 0; ids.set(v, id);
    }
    counts[id]++;
    return id;
  }
  // weak: id -> WeakRef of an extending class's instance that only
  // JavaScript holds (see Classes below); objs[id] is undefined meanwhile
  const weak = new Map();
  function release(id) {
    if (!(id > 0) || !(counts[id] > 0) || --counts[id] > 0) return;
    let o = objs[id];
    if (o === undefined && weak.has(id)) { o = weak.get(id).deref(); weak.delete(id); }
    if (o !== undefined) ids.delete(o);
    objs[id] = undefined; free.push(id);
  }
  function deref(realm, id) {
    if (realm !== REALM) throw new Error('a JavaScript object of realm "' + realm + '" cannot be used in realm "' + REALM + '"');
    let o = objs[id];
    if (o === undefined && weak.has(id)) o = weak.get(id).deref();
    if (!(id in objs) || (id > 0 && o === undefined)) throw new Error('stale JavaScript object reference #' + id);
    return o;
  }

  // ---- records ------------------------------------------------------------
  class Reader {
    constructor(b) { this.b = b; this.p = 0; }
    more() { return this.p < this.b.length; }
    peek() { return String.fromCharCode(this.b[this.p]); }
    rec() {
      const b = this.b, tag = String.fromCharCode(b[this.p++]);
      let n = 0, c;
      while ((c = b[this.p++]) !== 58) n = n * 10 + (c - 48);
      const d = b.subarray(this.p, this.p + n);
      this.p += n;
      return { tag, d };
    }
    str() { return dec.decode(this.rec().d); }
    text(what) { return text(this.rec().d, what); }
  }
  class Writer {
    constructor() { this.parts = []; this.len = 0; this.out = []; }
    rec(tag, data) {
      const d = typeof data === 'string' ? enc.encode(data) : data;
      const h = enc.encode(tag + d.length + ':');
      this.parts.push(h, d); this.len += h.length + d.length;
    }
    // a Rexx object named in this message (R, or the target of M): it goes
    // to Rexx, and so counts as one more crossing of its proxy (held.n), as
    // the Rexx side counts it when it reads the record (see rexxProxy)
    proxy(id) {
      const e = proxies.get(id);
      if (e) this.out.push(e.held);
    }
    bytes() {
      for (const held of this.out) held.n++;  // the message goes now
      this.out = [];
      const out = new Uint8Array(this.len);
      let p = 0;
      for (const x of this.parts) { out.set(x, p); p += x.length; }
      return out;
    }
  }

  // a value from Rexx (what: how an error names it; ARGS: an Array of
  // arguments, named "argument n")
  const ARGS = 'the arguments';
  function val(r, what) {
    const { tag, d } = r.rec();
    const s = () => text(d, what);
    switch (tag) {
      case 'S': return s();
      case 'N': return null;
      case 'U': return undefined;
      case 'F': {
        // Rexx numbers, ooRexx's nan, +infinity and -infinity, and
        // JavaScript's own spellings (NaN, Infinity, -Infinity)
        const t = s().trim();
        if (/^[+-]?nan$/i.test(t)) return NaN;
        if (/^[+-]?infinity$/i.test(t)) return t[0] === '-' ? -Infinity : Infinity;
        const n = Number(t);
        if (Number.isNaN(n)) throw new TypeError('"' + s() + '" is not a number');
        // a number that does not fit is an error, not an infinity or a zero
        // (by name, above, they are fine)
        if (!Number.isFinite(n))
          throw new RangeError('"' + s() + '" is out of range for a JavaScript number (too large)');
        if (n === 0 && /[1-9]/.test(t.replace(/^[+-]/, '').split(/e/i)[0]))
          throw new RangeError('"' + s() + '" is out of range for a JavaScript number (too small: not zero, but it would be 0)');
        return n;
      }
      case 'B': {
        const t = s().trim().toLowerCase();
        if (t === '1' || t === 'true') return true;
        if (t === '0' || t === 'false') return false;
        throw new TypeError('"' + s() + '" is not a logical value');
      }
      case 'I': return BigInt(s().trim());
      case 'Y': return d.slice();
      case 'O': { const [realm, id] = dec.decode(d).split('\t'); return deref(realm, Number(id)); }
      case 'H': return handlerFunction(dec.decode(d));
      case 'V': return byName(s());
      case 'R': return rexxProxy(dec.decode(d));
      // A and T: an Array, a Directory or StringTable, copied: the size, and
      // an id (a tab before it) by which C refers to this copy again (an Array
      // that contains itself, or appears twice); G: too deep to copy
      case 'A': {
        const [size, id] = dec.decode(d).split('\t'), n = Number(size), a = new Array(n);
        if (id) (r.copies || (r.copies = new Map())).set(id, a);
        for (let i = 0; i < n; i++) {
          a[i] = val(r, what === ARGS ? 'argument ' + (i + 1) : 'item ' + (i + 1) + (what ? ' of ' + what : ''));
        }
        return a;
      }
      case 'T': {
        const [size, id] = dec.decode(d).split('\t'), n = Number(size), o = {};
        if (id) (r.copies || (r.copies = new Map())).set(id, o);
        const of = what ? ' of ' + what : '';
        for (let i = 0; i < n; i++) {
          const k = r.text('an index' + of);
          o[k] = val(r, 'the item at "' + k + '"' + of);
        }
        return o;
      }
      case 'C': {
        const copy = r.copies && r.copies.get(dec.decode(d));
        if (copy === undefined) throw new Error('bad copy record ' + dec.decode(d));
        return copy;
      }
      case 'G': throw new RangeError(dec.decode(d));
      default: throw new Error('bad value record ' + tag);
    }
  }

  function className(v) {
    try {
      if (typeof v === 'function') return 'function ' + (v.name || '(anonymous)');
      if (typeof v === 'symbol') return String(v);
      const tag = v[Symbol.toStringTag];
      if (typeof tag === 'string' && tag) return tag;
      const c = v.constructor;
      if (typeof c === 'function' && c.name && c.prototype !== v) return c.name;
      return Object.prototype.toString.call(v).slice(8, -1);
    } catch (e) { return 'object'; }
  }

  function an(what) { return (/^[aeiou]/i.test(what) ? 'an ' : 'a ') + what; }

  // a JavaScript number as Rexx text: the shortest digits that read back as
  // the same double, written as ooRexx writes x + 0 under NUMERIC DIGITS 17
  // (exponential when the integer part needs more than 17 places or the
  // decimals more than 34); -0 kept; NaN and the infinities as ooRexx spells
  // them, "nan", "+infinity", "-infinity"
  function number(n) {
    if (Number.isNaN(n)) return 'nan';
    if (n === Infinity) return '+infinity';
    if (n === -Infinity) return '-infinity';
    if (n === 0) return Object.is(n, -0) ? '-0' : '0';
    const sign = n < 0 ? '-' : '';
    const [m, x] = Math.abs(n).toExponential().split('e');
    const d = m.replace('.', ''), e = Number(x);   // d[0].d[1...] times 10**e
    if (e + 1 > 17 || d.length - e - 1 > 34)
      return sign + d[0] + (d.length > 1 ? '.' + d.slice(1) : '') + 'E' + (e < 0 ? '-' : '+') + Math.abs(e);
    if (e < 0) return sign + '0.' + '0'.repeat(-e - 1) + d;
    if (d.length <= e + 1) return sign + d + '0'.repeat(e + 1 - d.length);
    return sign + d.slice(0, e + 1) + '.' + d.slice(e + 1);
  }

  // a value for Rexx: primitives as strings, anything else by reference
  function put(w, v) {
    switch (typeof v) {
      case 'string': w.rec('S', checkText(v)); return;
      case 'number': w.rec('S', number(v)); return;
      case 'boolean': w.rec('L', v ? '1' : '0'); return;           // .LogicalWrapper~true, ~false
      case 'bigint': w.rec('S', v.toString()); return;
      case 'undefined': w.rec('U', ''); return;
      default:
        if (v === null) { w.rec('N', ''); return; }
        if (v instanceof RexxArray) {
          w.rec('A', String(v.items.length));
          for (const x of v.items) put(w, x);
          return;
        }
        if (v instanceof RefForRexx) { w.rec('S', v.ref); return; }
        {
          const pid = proxyId.get(v);          // a Rexx object: itself
          if (pid !== undefined) { w.rec('R', String(pid)); w.proxy(pid); return; }
        }
        {
          // an instance of a Rexx class extending a JavaScript class: the Rexx
          // object itself
          const p = peers.get(v);
          if (p) { crossing(v, p); w.rec('P', String(p.peer)); return; }
        }
        // a Promise in Rexx's hands is handled: ~await gets its rejection, and
        // nothing else must (Node ends the process on an unhandled rejection)
        if (v instanceof Promise) v.catch(() => {});
        const id = handle(v);
        w.rec('O', REALM + '\t' + id + '\t' + className(v) + ' #' + id);
    }
  }
  class RexxArray { constructor(items) { this.items = items; } }   // an Array for Rexx (a copy)
  class RefForRexx { constructor(ref) { this.ref = ref; } }        // "realm<tab>id<tab>display", counted once

  // ---- handlers -----------------------------------------------------------
  // One function per handler while JavaScript holds it (identity, so that
  // removeEventListener works); when JavaScript collects it, Rexx is told
  // (Y "id") and unpins the handler, as with a RexxProxy.  A function made
  // again meanwhile keeps it pinned (the old one's notice is not sent).
  const handlerFns = new Map();         // id -> {ref: WeakRef of the function, held: {id}}
  const handlerFinals = typeof FinalizationRegistry === 'function' && typeof WeakRef === 'function'
    ? new FinalizationRegistry((held) => {
        const e = handlerFns.get(held.id);
        if (e && e.held !== held) return;
        handlerFns.delete(held.id);
        if (closed || typeof emit !== 'function') return;
        const w = new Writer();
        w.rec('Y', held.id);
        try { emit(w.bytes()); } catch (x) { /* the run is over */ }
      })
    : null;
  let closed = false;
  function handlerFunction(spec) {
    const [id, options = ''] = spec.split('\t');
    const known = handlerFns.get(id);
    let f = known && known.ref.deref();
    if (f) return f;
    const words = options.split(/\s+/).filter(Boolean);
    const opt = new Set(words);
    const max = opt.has('max') ? words[words.indexOf('max') + 1] : '';
    const sync = !opt.has('queued') && typeof syncCall === 'function';
    f = function (...args) {
      if (closed || (!sync && typeof emit !== 'function')) return undefined;
      const e = args[0];
      if (opt.size && e !== null && typeof e === 'object') {
        try {
          if (opt.has('preventDefault') && typeof e.preventDefault === 'function') e.preventDefault();
          if (opt.has('stopPropagation') && typeof e.stopPropagation === 'function') e.stopPropagation();
          if (opt.has('stopImmediatePropagation') && typeof e.stopImmediatePropagation === 'function') e.stopImmediatePropagation();
        } catch (x) { /* not an Event after all */ }
      }
      const w = new Writer();
      w.rec('H', sync ? id : opt.has('latest') ? id + '\tL' : max ? id + '\tM' + max : id);
      putArgs(w, args);
      if (!sync) { emit(w.bytes()); return undefined; }
      return callRexx(w);
    };
    const held = { id };
    handlerFns.set(id, { ref: typeof WeakRef === 'function' ? new WeakRef(f) : new StrongRef(f), held });
    if (handlerFinals) handlerFinals.register(f, held);
    return f;
  }
  function putArgs(w, args) {
    w.rec('A', String(args.length));
    for (const a of args) { try { put(w, a); } catch (x) { if (x && x[NOT_TEXT]) throw x; w.rec('N', ''); } }
  }
  // a synchronous call of Rexx: the method's result, or its condition thrown
  function callRexx(w) {
    return answer(syncCall(w.bytes()));
  }
  function close() {
    closed = true;
    handlerFns.clear();
    for (let i = 1; i < objs.length; i++) objs[i] = undefined;
    ids.clear();
  }

  // ---- Rexx objects in JavaScript (RexxProxy) -----------------------------
  // R "id<tab>string": the Rexx object id (pinned in web-js.cpp, one count
  // each time it comes over) and its string then.  One proxy per id while
  // JavaScript holds it (identity); when it is collected, the counts it got
  // go back by emit (Z "id<tab>n"), and the Rexx object can go when none is
  // left.  Its crossings count both ways: n also counts each message that
  // names it going to Rexx (R, the target of M; Writer.proxy), which Rexx
  // counts when it reads it, so a proxy collected while such a message is
  // on its way does not take the object from under it.  A call is a synchronous call of Rexx (M "id<tab>NAME", U, the
  // scope, A args), as a handler's; in a realm that cannot wait (the page) the
  // same call is queued as an event (hooks.call) and gives a Promise of the
  // result, rejected with a RexxError for a condition.
  const proxies = new Map();            // id -> {ref: WeakRef of the proxy, held: {id, n}}
  const proxyId = new WeakMap();        // proxy -> id
  const finals = typeof FinalizationRegistry === 'function' && typeof WeakRef === 'function'
    ? new FinalizationRegistry((held) => {
        const e = proxies.get(held.id);
        if (e && e.held === held) proxies.delete(held.id);
        if (closed || typeof emit !== 'function') return;
        const w = new Writer();
        w.rec('Z', held.id + '\t' + held.n);
        try { emit(w.bytes()); } catch (x) { /* the run is over */ }
      })
    : null;
  const notMessages = new Set(['then', 'toJSON', 'constructor']);
  const proxyTraps = {
    get(t, k, recv) {
      if (typeof k === 'symbol' || k in t || notMessages.has(k)) return Reflect.get(t, k, recv);
      let f = t.fns.get(k);
      if (!f) { f = (...args) => t[SEND](k, undefined, args); t.fns.set(k, f); }
      return f;
    },
    set() { throw new TypeError('a Rexx object has no properties: send a message (o.name(value))'); },
  };
  class StrongRef { constructor(v) { this.v = v; } deref() { return this.v; } }
  function rexxProxy(spec) {
    const tab = spec.indexOf('\t');
    const id = Number(tab < 0 ? spec : spec.slice(0, tab)), str = tab < 0 ? '' : spec.slice(tab + 1);
    const e = proxies.get(id);
    let p = e && e.ref.deref();
    if (p) { e.held.n++; e.target[STR] = str; return p; }
    const target = Object.create(RexxProxy.prototype);
    target[STR] = str;
    target.fns = new Map();
    Object.defineProperty(target, 'fns', { enumerable: false });
    target[SEND] = (name, scope, args) => sendTo(id, name, scope, args);
    p = new Proxy(target, proxyTraps);
    const held = { id, n: 1 };
    // (no closure here may see p: V8 shares one context per function, and
    // target's closures would keep p alive)
    proxies.set(id, { ref: typeof WeakRef === 'function' ? new WeakRef(p) : new StrongRef(p), held, target });
    proxyId.set(p, id);
    if (finals) finals.register(p, held);
    return p;
  }
  function sendTo(id, name, scope, args) {
    const queued = typeof syncCall !== 'function';
    if (queued && typeof hooks.call !== 'function') {
      return Promise.reject(new Error('calling Rexx from realm "' + REALM + '" is not available'));
    }
    const w = new Writer();
    try {
      w.rec('M', id + '\t' + String(name).toUpperCase());
      w.proxy(id);
      w.rec('U', '');
      if (scope === undefined) w.rec('U', ''); else put(w, scope);
      putArgs(w, args);
    } catch (e) {
      if (queued) return Promise.reject(e);
      throw e;
    }
    if (!queued) return callRexx(w);
    return hooks.call(w.bytes()).then(answer);
  }
  // an answer of Rexx (R + value, or E + message + T the condition's fields):
  // the value, or a RexxError thrown
  function answer(bytes) {
    const r = new Reader(bytes);
    const first = r.rec();
    if (first.tag === 'R') return val(r, 'the result');
    throw new RexxError(dec.decode(first.d), r.more() && r.peek() === 'T' ? conditionFields(r) : undefined);
  }
  // T n, then n pairs: K name, and a string (decoded leniently: descriptive
  // text) or, for cause or rexx, a value (one of another realm is left out)
  function conditionFields(r) {
    const n = Number(r.str()), f = {};
    for (let i = 0; i < n; i++) {
      const k = r.str();
      if (k !== 'cause' && k !== 'rexx') {
        const v = r.str();
        f[k] = k === 'rc' || k === 'line' ? Number(v) : k === 'thrown' ? v === '1' : v;
        continue;
      }
      const at = r.p;
      try { f[k] = val(r, 'the ' + k); } catch (x) { r.p = at; r.rec(); }
    }
    return f;
  }

  // ---- Rexx classes extending JavaScript classes (.js~extend) -------------
  // peers: an instance of an extending class made by Rexx (.MyClass~new) ->
  // {peer: the Rexx object's id in web-js.cpp, ref, fresh, h: its handle,
  // sent: how many times it went to Rexx (P, or an override's call), weak}.
  // The instance's handle is counted once, for the Rexx object.
  //
  // The pair (the Rexx object and this one) lives while either side holds
  // either half; neither collector sees both, so the link that keeps the
  // other half alive points one way at a time:
  //  - while Rexx holds its object, the handle holds this one, and
  //    web-js.cpp holds the Rexx object only weakly;
  //  - when Rexx no longer holds it (its UNINIT, see web-js.cpp), web-js.cpp
  //    holds the Rexx object, and asks (W "h<tab>peer<tab>sent", with the
  //    next request) that the handle hold this one weakly: JavaScript's
  //    collector decides.  If it collects it, Rexx is told (Q "peer") and the
  //    pair is gone; if it goes to Rexx again, it is held again (crossing).
  // The W carries how many crossings web-js.cpp had seen: one still on its
  // way when W arrives would make it wrong, so it is then ignored.
  const peers = new WeakMap();
  const constructing = [];          // [ext, peer id] of the constructions under way
  const peerFinals = typeof FinalizationRegistry === 'function' && typeof WeakRef === 'function'
    ? new FinalizationRegistry((held) => {
        const e = weak.get(held.h);
        if (e && e.deref() === undefined) weak.delete(held.h);   // counts[h]: given back by the Rexx object
        if (closed || typeof emit !== 'function') return;
        const w = new Writer();
        w.rec('Q', String(held.peer));
        try { emit(w.bytes()); } catch (x) { /* the run is over */ }
      })
    : null;
  function bind(o, peer) {
    const id = handle(o);
    const p = { peer, ref: REALM + '\t' + id + '\t' + className(o) + ' #' + id, fresh: true, h: id, sent: 0, weak: false };
    peers.set(o, p);
    return p;
  }
  // o (an instance with a Rexx object) goes to Rexx: held again
  function crossing(o, p) {
    p.sent++;
    if (!p.weak) return;
    objs[p.h] = o; ids.set(o, p.h); weak.delete(p.h);
    peerFinals.unregister(p);
    p.weak = false;
  }
  // W "h<tab>peer<tab>sent": Rexx no longer holds the instance's Rexx object
  function weaken(spec) {
    const [h, peer, sent] = spec.split('\t').map(Number);
    const o = objs[h];
    if (o === undefined || !peerFinals) return;
    const p = peers.get(o);
    if (!p || p.peer !== peer || p.weak || p.sent !== sent) return;
    weak.set(h, new WeakRef(o)); objs[h] = undefined; ids.delete(o);
    p.weak = true;
    peerFinals.register(o, { h, peer }, p);
  }
  // the peer of this (bound here when a base constructor calls an override)
  function peerOf(o) {
    let p = peers.get(o);
    if (p || !constructing.length) return p;
    const [ext, peer] = constructing[constructing.length - 1];
    if (o instanceof ext && (typeof o === 'object' || typeof o === 'function')) p = bind(o, peer);
    return p;
  }
  // a global by name, as a script of the realm sees it (class Car {} at the
  // top level of a script is not a property of globalThis)
  function byName(name) {
    if (!/^[A-Za-z_$][\w$]*(\.[A-Za-z_$][\w$]*)*$/.test(name)) throw new TypeError('"' + name + '" is not a JavaScript name');
    return new Function('return ' + name)();
  }
  // the members of a prototype chain, by upper-cased name: [name, descriptor]
  // of the nearest object that has each (not the constructor, nor __xxx__)
  function members(proto) {
    const m = new Map();
    for (let p = proto; p !== null; p = Object.getPrototypeOf(p)) {
      for (const k of Object.getOwnPropertyNames(p)) {
        if (k === 'constructor' || k.startsWith('__')) continue;
        const u = k.toUpperCase();
        let l = m.get(u);
        if (!l) m.set(u, l = new Map());
        if (!l.has(k)) l.set(k, Object.getOwnPropertyDescriptor(p, k));
      }
    }
    return m;
  }
  // extend(base, class name, Rexx method names, exact names): the new class,
  // and what it overrides: "kind<tab>name<tab>REXXNAME<tab>base?" (kind: C a
  // method, G a getter, S a setter; base?: 1 when the base has one)
  function extend(base, clsName, rexxNames, exact) {
    if (typeof syncCall !== 'function') {
      throw new Error('a Rexx class can only extend a JavaScript class where JavaScript can wait for Rexx ' +
        '(the worker\'s realm, Node), not in realm "' + REALM + '"');
    }
    if (typeof base !== 'function' || typeof base.prototype !== 'object' || base.prototype === null) {
      throw new TypeError(an(className(base)) + ' is not a class');
    }
    const Ext = ({ [clsName]: class extends base {} })[clsName];
    const proto = Ext.prototype, baseProto = base.prototype;
    const rexx = new Set(rexxNames);
    const all = members(baseProto), done = [];
    const call = (o, NAME, args) => {
      const p = peerOf(o);
      if (!p) return undefined;
      crossing(o, p);
      const w = new Writer();
      w.rec('M', p.peer + '\t' + NAME);
      if (p.fresh) { w.rec('S', p.ref); p.fresh = false; } else w.rec('U', '');
      w.rec('U', '');                  // no scope
      putArgs(w, args);
      return callRexx(w);
    };
    const method = (k, NAME) => function (...args) {
      if (!peerOf(this)) {           // no Rexx object (made by JavaScript)
        const f = Reflect.get(baseProto, k, this);
        return typeof f === 'function' ? Reflect.apply(f, this, args) : undefined;
      }
      return call(this, NAME, args);
    };
    for (const [u, l] of all) {
      for (const [k, d] of l) {
        if (typeof d.value === 'function' && rexx.has(u)) {
          Object.defineProperty(proto, k, { value: method(k, u), writable: true, configurable: true });
          done.push('C\t' + k + '\t' + u + '\t1');
        } else if (d.get || d.set) {
          const g = d.get && rexx.has(u), s = d.set && rexx.has(u + '=');
          if (!g && !s) continue;
          Object.defineProperty(proto, k, {
            configurable: true,
            get: g ? function () { return peerOf(this) ? call(this, u, []) : Reflect.get(baseProto, k, this); }
                   : function () { return Reflect.get(baseProto, k, this); },
            set: s ? function (v) { if (peerOf(this)) call(this, u + '=', [v]); else Reflect.set(baseProto, k, v, this); }
                   : function (v) { Reflect.set(baseProto, k, v, this); },
          });
          if (g) done.push('G\t' + k + '\t' + u + '\t1');
          if (s) done.push('S\t' + k + '\t' + u + '=\t1');
        }
      }
    }
    // the exact names asked for that the base does not have (a custom
    // element's connectedCallback, a protocol of one's own): new methods
    for (const k of exact) {
      const u = k.toUpperCase();
      if (Object.prototype.hasOwnProperty.call(proto, k)) continue;
      if (!rexx.has(u)) throw new TypeError(clsName + ' has no method ' + u + ' for ' + k);
      Object.defineProperty(proto, k, { value: method(k, u), writable: true, configurable: true });
      done.push('C\t' + k + '\t' + u + '\t' + (typeof Reflect.get(baseProto, k) === 'function' ? 1 : 0));
    }
    return new RexxArray([Ext, new RexxArray(done)]);
  }
  // new ext(...args) for the Rexx object peer: the instance's reference
  function construct(ext, peer, args) {
    constructing.push([ext, peer]);
    let o;
    try { o = Reflect.construct(ext, args); } finally { constructing.pop(); }
    const p = peers.get(o) || bind(o, peer);
    if (p.peer !== peer) throw new Error('the constructor of ' + className(o) + ' returned another object');
    p.fresh = false;
    return new RefForRexx(p.ref);
  }
  // the base's member: get (G), set (S) or call (C), for self~name:super
  function superMember(t, ext, kind, k, args) {
    const baseProto = Object.getPrototypeOf(ext.prototype);
    if (kind === 'G') return Reflect.get(baseProto, k, t);
    if (kind === 'S') { Reflect.set(baseProto, k, args[0], t); return undefined; }
    const f = Reflect.get(baseProto, k, t);
    if (typeof f !== 'function') throw new TypeError(k + ' is not a function of the base of ' + className(t));
    return Reflect.apply(f, t, args);
  }

  // ---- case-insensitive names --------------------------------------------
  const nameCache = new WeakMap();
  // an array, but not Array.prototype (an array too, for Array.isArray), which
  // holds the methods: join, push, indexOf...
  const isArray = (o) => Array.isArray(o) && !Object.prototype.hasOwnProperty.call(o, 'constructor');
  function namesOf(o, fresh) {
    const cacheable = (typeof o === 'object' || typeof o === 'function') &&
      !isArray(o) && !ArrayBuffer.isView(o) &&
      !(Object.getPrototypeOf(o) === Object.prototype || Object.getPrototypeOf(o) === null);
    let m = cacheable && !fresh ? nameCache.get(o) : undefined;
    if (m) return m;
    m = new Map();
    // an array's own names are its indexes (and length): an index is never resolved here
    const keys = isArray(o) ? ['length'] : ArrayBuffer.isView(o) ? [] : Reflect.ownKeys(o);
    for (const k of keys) {
      if (typeof k !== 'string') continue;
      const u = k.toUpperCase();
      const l = m.get(u);
      if (l) l.push(k); else m.set(u, [k]);
    }
    if (cacheable) nameCache.set(o, m);
    return m;
  }
  // o[i], o[i] = v: an array or typed array counts from 1, as a Rexx Array
  // (and as BSF4ooRexx's Java arrays); any other name is a property, as is
  const fromOne = (t) => isArray(t) || (ArrayBuffer.isView(t) && !(t instanceof DataView));
  function slot(t, name) {
    if (!fromOne(t) || !/^\s*[+-]?[0-9]+(\.0*)?\s*$/.test(name)) return name;
    const n = Number(name);
    if (!Number.isSafeInteger(n) || n < 1) {
      throw new RangeError(name.trim() + ' is not an index of ' + an(className(t)) +
        ': arrays count from 1 here, as Rexx Arrays (o~js.invokeStrict("at", i) is JavaScript\'s own)');
    }
    // past the end: an array grows, as a Rexx Array (undefined, and a write
    // appends); a typed array cannot, so reading or writing there is an error
    if (!isArray(t) && n > t.length)
      throw new RangeError('position ' + n + ' is past the end of ' + an(className(t)) + ' of ' +
        t.length + ' elements (' + (t.length ? 'positions 1 to ' + t.length : 'no positions') +
        '; a typed array cannot grow)');
    return String(n - 1);
  }
  function resolve(t, upper) {
    if (/^(0|[1-9][0-9]*)$/.test(upper)) return upper;          // an index
    const o = Object(t);
    for (const fresh of [false, true]) {
      for (let p = o; p !== null && p !== undefined; p = Object.getPrototypeOf(p)) {
        const l = namesOf(p, fresh).get(upper);
        if (l) {
          if (l.length === 1) return l[0];
          // window.document and window.Document, location and Location, ...:
          // the one in camelCase (the instance), not the interface
          const lower = l.filter((n) => /^[a-z]/.test(n));
          if (lower.length === 1) return lower[0];
          throw new TypeError(upper + ' is ambiguous for a ' + className(t) + ': ' + l.join(', ') +
            ' (use o["name"] or o~js.invokeStrict("name", ...) with the exact name)');
        }
      }
    }
    return undefined;
  }

  // the Rexx message NAME(args) sent to t
  function message(t, upper, args) {
    const name = resolve(t, upper);
    if (name === undefined) {
      if (args.length) throw new TypeError(an(className(t)) + ' has no method ' + upper);
      return undefined;
    }
    const v = t[name];
    if (typeof v === 'function') {
      // o~Map: the constructor itself (o~Map~new), not a call without new
      if (args.length === 0 && /^[A-Z]/.test(name) && Object.prototype.hasOwnProperty.call(v, 'prototype')) return v;
      return Reflect.apply(v, t, args);
    }
    if (args.length) throw new TypeError(name + ' is not a function');
    return v;
  }

  function info(t, what, arg) {
    switch (what) {
      case 'typeof': return typeof t;
      case 'class': return className(t);
      case 'keys': return new RexxArray(Object.keys(t));
      case 'has': return String(arg) in Object(t);
      case 'instanceof': return typeof arg === 'function' && t instanceof arg;
      case 'array': {
        if (t === null || t === undefined || typeof t[Symbol.iterator] !== 'function') {
          throw new TypeError(an(className(t)) + ' is not iterable (DO WITH INDEX k ITEM v OVER o' +
            ' goes over its properties; o~js.propertyNames gives their names)');
        }
        return new RexxArray(Array.from(t));
      }
      case 'supplier': {
        // [indexes, items]: a Map's keys and values; an array's 1..n and
        // items (as o[i]); a list (NodeList, HTMLCollection...: iterable, with
        // a length) 0..n-1 and items, as its o[i]; any other iterable 1..n and
        // values; anything else, its own enumerable properties
        let idx, items;
        if (t instanceof Map) { idx = Array.from(t.keys()); items = Array.from(t.values()); }
        else if (t !== null && t !== undefined && typeof t[Symbol.iterator] === 'function') {
          const base = !fromOne(t) && typeof t.length === 'number' ? 0 : 1;
          items = Array.from(t); idx = items.map((_, i) => i + base);
        } else { idx = Object.keys(t); items = idx.map((k) => t[k]); }
        return new RexxArray([new RexxArray(idx), new RexxArray(items)]);
      }
      // an array or typed array as a Rexx Array (positions from 1): ITEMS the
      // slots present, SIZE and DIMENSION(1) the length, DIMENSION 1,
      // DIMENSIONS an Array of the length, HASINDEX(i) 1 <= i <= length and
      // the slot present
      case 'fromone': return fromOne(t);
      case 'items': {
        if (!isArray(t)) return t.length;
        let n = 0;
        for (let i = 0; i < t.length; i++) if (i in t) n++;
        return n;
      }
      case 'size': return t.length;
      case 'dimension': {
        if (arg === undefined) return 1;
        const d = Number(arg);
        if (!Number.isSafeInteger(d) || d < 1) throw new RangeError('"' + arg + '" is not a dimension (1 or more)');
        return d === 1 ? t.length : 0;
      }
      case 'dimensions': return new RexxArray([t.length]);
      case 'hasindex': {
        const i = Number(arg);
        return Number.isSafeInteger(i) && i >= 1 && i <= t.length && (i - 1) in t;
      }
      case 'bytes': {
        const b = t instanceof ArrayBuffer ? new Uint8Array(t) :
          ArrayBuffer.isView(t) ? new Uint8Array(t.buffer, t.byteOffset, t.byteLength) : null;
        if (!b) throw new TypeError(an(className(t)) + ' is not an ArrayBuffer or a typed array');
        return new BytesForRexx(b);
      }
    }
    throw new Error('unknown info ' + what);
  }
  class BytesForRexx { constructor(b) { this.b = b; } }

  let nodeRequire = null;
  function requireFromCwd(name) {
    if (!nodeRequire) nodeRequire = require('node:module').createRequire;
    return nodeRequire(require('node:path').join(process.cwd(), 'rexx-program.js'))(name);
  }
  const dynamicImport = new Function('s', 'return import(s)');
  function importModule(name) {
    if (isNode && /^\.{0,2}\//.test(name)) {
      name = require('node:url').pathToFileURL(require('node:path').resolve(process.cwd(), name)).href;
    }
    return dynamicImport(name);
  }

  const PENDING = {};
  let pending = null;
  function run(op, r) {
    while (r.more() && (r.peek() === 'X' || r.peek() === 'W')) {
      if (r.peek() === 'W') { weaken(r.str()); continue; }
      const [realm, id] = r.str().split('\t');
      if (realm === REALM) release(Number(id));
    }
    switch (op) {
      case 1: {                                   // GLOBAL realm
        const realm = r.str();
        if (realm === REALM) return globalThis;
        throw new Error('there is no JavaScript realm "' + realm + '" here (this is realm "' + REALM + '")');
      }
      case 2: { const t = val(r, 'the target'), name = r.text('the name'), args = val(r, ARGS); return message(t, name, args); }
      case 3: { const t = val(r, 'the target'), name = r.text('the name'); return t[slot(t, name)]; }
      case 4: { const t = val(r, 'the target'), name = r.text('the name'), v = val(r, 'the value'); t[slot(t, name)] = v; return undefined; }
      case 5: {
        const t = val(r, 'the target'), upper = r.text('the name'), v = val(r, 'the value');
        const name = resolve(t, upper);
        if (name === undefined) {
          throw new TypeError(an(className(t)) + ' has no property ' + upper +
            ' (o["exactName"] = value creates one)');
        }
        t[name] = v;
        return undefined;
      }
      case 6: {
        const t = val(r, 'the target'), name = val(r, 'the name'), args = val(r, ARGS);
        if (name === null) {
          if (typeof t !== 'function') throw new TypeError(an(className(t)) + ' is not a function');
          return Reflect.apply(t, undefined, args);
        }
        const f = t[name];
        if (typeof f !== 'function') throw new TypeError(name + ' is not a function');
        return Reflect.apply(f, t, args);
      }
      case 7: { const t = val(r, 'the target'), args = val(r, ARGS); return Reflect.construct(t, args); }
      case 8: {
        const t = val(r);
        if (t === null || (typeof t !== 'object' && typeof t !== 'function') || typeof t.then !== 'function') return t;
        pending = Promise.resolve(t);
        return PENDING;
      }
      case 9: { const t = val(r, 'the target'), what = r.str(), arg = val(r, 'the argument'); return info(t, what, arg); }
      case 10: {
        if (!isNode) throw new Error('require() is only available under Node');
        return requireFromCwd(r.text('the module name'));
      }
      case 11: return importModule(r.text('the module name'));
      case 12: return val(r, 'the value');
      case 13: {
        const base = val(r, 'the base'), name = r.text('the class name'), rexxNames = val(r), exact = val(r, 'the names');
        return extend(base, name, rexxNames, exact);
      }
      case 14: { const ext = val(r), peer = Number(r.str()), args = val(r, ARGS); return construct(ext, peer, args); }
      case 15: {
        const t = val(r), ext = val(r), kind = r.str(), k = r.str(), args = val(r, ARGS);
        return superMember(t, ext, kind, k, args);
      }
      case 17: {                                  // SESSION: for ooRexx.js's start()
        const v = val(r);
        if (typeof hooks.session !== 'function') throw new Error('nobody is waiting for a session here');
        hooks.session(v);
        return undefined;
      }
    }
    throw new Error('unknown op ' + op);
  }

  function okReply(v) {
    const w = new Writer();
    w.rec('R', '');
    if (v instanceof BytesForRexx) w.rec('S', v.b.slice());
    else put(w, v);
    return w.bytes();
  }
  function errReply(e) {
    const w = new Writer();
    // a string that is not text (see text()): D + the message, for SYNTAX
    // 23.900 (an invalid data string, not an exception of JavaScript's)
    if (e && e[NOT_TEXT]) { w.rec('D', e.message); return w.bytes(); }
    // a RexxError of a Rexx SYNTAX or thrown condition, let through: J + the
    // condition, raised again as itself; one made by RexxError.throwing(): t +
    // the name, rc, description, additional (U: not given), thrown in the
    // Rexx caller
    if (e instanceof RexxError && e[THROWING] !== undefined) {
      const t = e[THROWING], none = (x) => x === undefined || x === null;
      try {
        w.rec('t', t.name);
        if (none(t.rc)) w.rec('U', ''); else put(w, t.rc);
        if (none(t.description)) w.rec('U', ''); else w.rec('S', checkText(t.description));
        if (none(t.additional)) w.rec('U', '');
        else if (Array.isArray(t.additional)) putArgs(w, t.additional);
        else put(w, t.additional);
        return w.bytes();
      } catch (x) { return errReply(x); }                // a value that cannot go: that error
    }
    if (e instanceof RexxError) {
      const pid = e[CONDITION] !== undefined ? proxyId.get(e[CONDITION]) : undefined;
      if (pid !== undefined) { w.rec('J', ''); w.rec('R', String(pid)); w.proxy(pid); return w.bytes(); }
    }
    let msg;
    try {
      msg = e instanceof Error || (e && typeof e === 'object' && 'message' in e && 'name' in e)
        ? e.name + ': ' + e.message : String(e);
    } catch (x) { msg = 'an exception'; }
    w.rec('E', msg);
    try { put(w, e); } catch (x) { w.rec('N', ''); }
    // and its stack, when it has one (condition("O")~additional[3])
    let stack;
    try { stack = e !== null && typeof e === 'object' && typeof e.stack === 'string' ? e.stack : undefined; } catch (x) { /* none */ }
    if (stack) w.rec('S', stack);
    return w.bytes();
  }

  // one request (the records after any X): its reply, now or later (a Promise)
  function handleRequest(op, bytes) {
    let v;
    try { v = run(op, new Reader(bytes)); } catch (e) { return errReply(e); }
    if (v === PENDING) {
      const p = pending; pending = null;
      return p.then((x) => okReply(x), (e) => errReply(e));
    }
    try { return okReply(v); } catch (e) { return errReply(e); }
  }
  // a reply for an error of the bridge itself (no thrown value)
  function errorText(msg) {
    const w = new Writer();
    w.rec('E', msg); w.rec('N', '');
    return w.bytes();
  }

  return { realm: REALM, handle: handleRequest, release, close, errorText, Reader, thrown: errReply };
  };
})();
