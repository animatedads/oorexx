#!/usr/bin/env node
// oodserve.mjs: the ooDialog Designer's web server: Josep Maria Blasco's
// serve.mjs from ooRexx/WASM web 0.2.5 (Apache License 2.0, the licence of
// this file too: LICENSE-Apache-2.0.txt), with four changes by Claude
// (Opus 5.5; gzip, v0.69: Fable 5.2), at Tom Dyer's brief, for a demo on a public node:
//   --tls          HTTPS with a self-signed certificate made at start with
//                  node:crypto, its key in memory only (never on disk or
//                  argv). A browser on another machine needs it: ooRexx/WASM
//                  needs a cross-origin isolated page, and a browser isolates
//                  only a secure context (https://, or http://localhost).
//   --name HOST    the certificate also names HOST (repeatable).
//   --log          one line a request on stdout (time, address, method, path,
//                  status); under systemd it goes to the journal.
//   (always)     gzip for Rexx, script, text and wasm files, to a browser that
//                  takes it: a studio of 12 MB goes over the wire as about 2 MB.
//   (always)     ETags: a page opened again downloads only what changed (v0.82).
// Everything else is serve.mjs's: the isolation headers, the types, GET and
// HEAD only, no path out of DIR.
//
// Usage: node oodserve.mjs [DIR] [--port N=8000] [--host H=127.0.0.1] [--tls [--name HOST]...] [--log]
import { createServer as createHttp } from 'node:http';
import { createServer as createHttps } from 'node:https';
import { generateKeyPairSync, randomBytes, sign } from 'node:crypto';
import { networkInterfaces } from 'node:os';
import { createReadStream, readFileSync, statSync } from 'node:fs';
import { gzipSync } from 'node:zlib';
import { resolve, join, extname, sep, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const args = process.argv.slice(2);
let root = dirname(fileURLToPath(import.meta.url));
let port = 8000, host = '127.0.0.1', tls = false, logging = false;
const names = ['localhost'];
for (let i = 0; i < args.length; i++) {
  const a = args[i];
  if (a === '--port' || a === '-p') port = Number(args[++i]);
  else if (a === '--host') host = args[++i];
  else if (a === '--tls') tls = true;
  else if (a === '--name') names.push(args[++i]);
  else if (a === '--log') logging = true;
  else if (a === '--help' || a === '-h') {
    console.log('usage: node oodserve.mjs [DIR] [--port N] [--host H] [--tls [--name HOSTNAME]...] [--log]');
    console.log('  --tls  HTTPS with a self-signed certificate made at start, its key in memory only.');
    console.log('         A browser on another machine needs it: ooRexx/WASM needs a cross-origin isolated');
    console.log('         page, and a browser isolates only a secure context (https://, or http://localhost).');
    console.log('  --name the certificate also names this host (newyork1.rasenfalcon.com); repeatable.');
    console.log('  --log  one line a request on stdout: time, address, method, path, status.');
    process.exit(0);
  } else root = a;
}
root = resolve(root);
if (!Number.isInteger(port) || port < 0 || port > 65535) {
  console.error('oodserve.mjs: bad port');
  process.exit(2);
}

const TYPES = {
  '.html': 'text/html; charset=utf-8', '.htm': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8', '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8', '.json': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm', '.data': 'application/octet-stream',
  '.rex': 'text/plain; charset=utf-8', '.cls': 'text/plain; charset=utf-8',
  '.txt': 'text/plain; charset=utf-8', '.md': 'text/plain; charset=utf-8',
  '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg', '.gif': 'image/gif', '.ico': 'image/x-icon',
  '.woff2': 'font/woff2',
};
const ISOLATION = {
  'Cross-Origin-Opener-Policy': 'same-origin',
  'Cross-Origin-Embedder-Policy': 'require-corp',
  'Cross-Origin-Resource-Policy': 'same-origin',
  'Cache-Control': 'no-cache',
};

function fail(res, status, text) {
  res.writeHead(status, { ...ISOLATION, 'Content-Type': 'text/plain; charset=utf-8' });
  res.end(text + '\n');
}

// (--tls) a self-signed certificate for localhost and every IPv4 address of this machine,
// made here at start with node:crypto: its key is only ever in memory, never on disk or argv.
function der(tag, body) {
  const n = body.length;
  const len = n < 128 ? [n] : n < 256 ? [0x81, n] : [0x82, n >> 8, n & 255];
  return Buffer.concat([Buffer.from([tag, ...len]), body]);
}
const seq = (...xs) => der(0x30, Buffer.concat(xs));
const set = (...xs) => der(0x31, Buffer.concat(xs));
function oid(text) {
  const p = text.split('.').map(Number);
  const out = [40 * p[0] + p[1]];
  for (const v of p.slice(2)) {
    const b = [v & 127];
    for (let x = v >> 7; x > 0; x >>= 7) b.unshift((x & 127) | 128);
    out.push(...b);
  }
  return der(0x06, Buffer.from(out));
}
function time(d) {
  const z = (n) => String(n).padStart(2, '0');
  return der(0x17, Buffer.from(z(d.getUTCFullYear() % 100) + z(d.getUTCMonth() + 1) + z(d.getUTCDate()) +
    z(d.getUTCHours()) + z(d.getUTCMinutes()) + z(d.getUTCSeconds()) + 'Z'));
}
function selfSigned() {
  const ips = new Set(['127.0.0.1']);
  for (const list of Object.values(networkInterfaces())) for (const n of list || []) if (n.family === 'IPv4') ips.add(n.address);
  if (/^\d+\.\d+\.\d+\.\d+$/.test(host) && host !== '0.0.0.0') ips.add(host);
  const { publicKey, privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const sha256rsa = seq(oid('1.2.840.113549.1.1.11'), Buffer.from([0x05, 0x00]));
  const name = seq(set(seq(oid('2.5.4.3'), der(0x0c, Buffer.from('ooDialog demo (self-signed)')))));
  const serial = randomBytes(16); serial[0] &= 0x7f;
  const now = new Date(Date.now() - 60000), until = new Date(Date.now() + 7 * 86400000);
  const san = Buffer.concat([...names.map((n) => der(0x82, Buffer.from(n))), ...[...ips].map((ip) => der(0x87, Buffer.from(ip.split('.').map(Number))))]);
  const tbs = seq(
    der(0xa0, der(0x02, Buffer.from([2]))),             // v3
    der(0x02, serial), sha256rsa, name, seq(time(now), time(until)), name,
    publicKey.export({ type: 'spki', format: 'der' }),
    der(0xa3, seq(seq(oid('2.5.29.17'), der(0x04, seq(san))))));
  const cert = seq(tbs, sha256rsa, der(0x03, Buffer.concat([Buffer.from([0]), sign('sha256', tbs, privateKey)])));
  const pem = '-----BEGIN CERTIFICATE-----\n' + cert.toString('base64').match(/.{1,64}/g).join('\n') + '\n-----END CERTIFICATE-----\n';
  return { key: privateKey.export({ type: 'pkcs8', format: 'pem' }), cert: pem, san: [...names, ...ips].join(', ') };
}
const SQUEEZE = new Set(['.data', '.idx', '.cls', '.rex', '.rxj', '.txt', '.json', '.js', '.mjs', '.html', '.css', '.wasm', '.md', '.svg', '.rc', '.h', '.testgroup', '.frm', '.sql', '.csv', '.xml', '.feel', '.rules', '.layout']);
const packed = new Map();
const handler = (req, res) => {
  if (logging) {
    const head = res.writeHead.bind(res);
    res.writeHead = (status, ...rest) => {
      console.log(`${new Date().toISOString()} ${req.socket.remoteAddress} ${req.method} ${JSON.stringify(req.url)} ${status}`);
      return head(status, ...rest);
    };
  }
  if (req.method !== 'GET' && req.method !== 'HEAD') return fail(res, 405, 'Method Not Allowed');
  let path;
  try {
    path = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  } catch {
    return fail(res, 400, 'Bad Request');
  }
  let file = join(root, path);
  if (file !== root && !file.startsWith(root + sep)) return fail(res, 403, 'Forbidden');
  let st;
  try {
    st = statSync(file);
    if (st.isDirectory()) {
      if (!path.endsWith('/')) {
        res.writeHead(301, { ...ISOLATION, Location: path + '/' });
        return res.end();
      }
      file = join(file, 'index.html');
      st = statSync(file);
    }
  } catch {
    return fail(res, 404, 'Not Found');
  }
  if (!st.isFile()) return fail(res, 404, 'Not Found');
  // (v0.82) no-cache means "ask each time", not "send each time": a browser that has this very file
  // (its size and time) is told so, 304, and downloads nothing.
  const ETag = `W/"${st.size.toString(36)}-${Math.floor(st.mtimeMs).toString(36)}"`;
  if ((req.headers['if-none-match'] || '').split(/\s*,\s*/).includes(ETag)) {
    res.writeHead(304, { ...ISOLATION, ETag, Vary: 'Accept-Encoding' });
    return res.end();
  }
  // (v0.69) gzip for what compresses (Rexx, script, text, wasm), to a browser that takes it:
  // each file packed once and kept while its size and time stand.
  if (SQUEEZE.has(extname(file).toLowerCase()) && st.size >= 1024 && /\bgzip\b/.test(req.headers['accept-encoding'] || '')) {
    let z = packed.get(file);
    if (!z || z.size !== st.size || z.mtimeMs !== st.mtimeMs) {
      try { z = { size: st.size, mtimeMs: st.mtimeMs, body: gzipSync(readFileSync(file)) }; } catch { return fail(res, 404, 'Not Found'); }
      packed.set(file, z);
    }
    res.writeHead(200, {
      ...ISOLATION,
      'Content-Type': TYPES[extname(file).toLowerCase()] || 'application/octet-stream',
      'Content-Encoding': 'gzip', Vary: 'Accept-Encoding', ETag,
      'Content-Length': z.body.length,
    });
    return res.end(req.method === 'HEAD' ? undefined : z.body);
  }
  res.writeHead(200, {
    ...ISOLATION,
    'Content-Type': TYPES[extname(file).toLowerCase()] || 'application/octet-stream',
    'Content-Length': st.size, ETag,
  });
  if (req.method === 'HEAD') return res.end();
  createReadStream(file).on('error', () => res.destroy()).pipe(res);
};
const made = tls ? selfSigned() : null;
const server = tls ? createHttps({ key: made.key, cert: made.cert }, handler) : createHttp(handler);

server.on('error', (e) => {
  console.error('oodserve.mjs: ' + e.message);
  process.exit(1);
});
server.listen(port, host, () => {
  const a = server.address();
  const local = ['127.0.0.1', '::1', '0.0.0.0', '::'].includes(a.address);
  const shown = local ? 'localhost' : a.address.includes(':') ? `[${a.address}]` : a.address;
  if (!tls) {
    console.log(`Serving ${root} at http://${shown}:${a.port}/ (cross-origin isolated). Ctrl+C to stop.`);
    if (local && a.address !== '127.0.0.1' && a.address !== '::1')
      console.log('From another machine, use --tls: a browser isolates a page only on https:// or http://localhost.');
    return;
  }
  console.log(`Serving ${root} at https://${shown}:${a.port}/ (cross-origin isolated). Ctrl+C to stop.`);
  console.log(`Certificate: self-signed, made now, for ${made.san}; a browser asks once to accept it.`);
  if (a.address === '0.0.0.0' || a.address === '::')
    for (const list of Object.values(networkInterfaces())) for (const n of list || [])
      if (n.family === 'IPv4' && !n.internal) console.log(`  https://${n.address}:${a.port}/`);
  for (const n of names.slice(1)) console.log(`  https://${n}:${a.port}/`);
});
