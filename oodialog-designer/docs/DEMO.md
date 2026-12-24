# The demo bundle (v0.66)

Architecture: Tom Dyer. Code: Claude (Opus 5.5). `oodserve.mjs` is Josep
Maria Blasco's `serve.mjs` (ooRexx/WASM web 0.2.5, Apache License 2.0) with
three changes, which are stated in the file.

The demo is three pages, served from one folder:

| Page | What it is |
| --- | --- |
| `index.html` | the landing page |
| `designer.html` | the designer page |
| `studio.html` | the studio: `oodstudio.rex`, the designer written in ooDialog itself, run by ooDialog/WASM |

The bundle also carries ooDialog/WASM's own samples page, in `samples/`.

`studio.html` does three things:

1. It loads ooDialog/WASM from `ood/`.
2. It loads the files that `tools/wiretree.rex` laid out for the studio:
   the designer's classes, its plugins and the estate files they need. They
   are in `studio/`, and `studio-files.json` lists them.
3. It runs `oodstudio.rex` in `/home/rexx/studio`.

`tools/make.sh` builds all of the pages.

## Why HTTPS

ooRexx/WASM only starts on a cross-origin isolated page. A browser isolates
a page only in a secure context: `https://`, or `http://localhost`. Over
plain `http://` from another machine, the runtime refuses to start.

`oodserve.mjs --tls` therefore serves HTTPS:

- The certificate is self-signed and made at start with `node:crypto`. Its
  key is only in memory, never on disk or on the command line.
- The certificate names `localhost`, each `--name`, and the machine's IPv4
  addresses.
- It is good for 7 days.

`--log` writes one line per request: time, address, method, path and status.

The server also gzips Rexx, script, text and wasm files, and the runtime's
image, for a browser that accepts it (v0.69). Each file is packed once and
kept in memory. The studio then needs about 4.5 MB over the wire where it
needed about 17 MB.

## Making it and running it

```
sh tools/make.sh
rexx tools/demo.rex . ESTATE_PACKAGES OODIALOG_WASM_DIR OUT_DIR
```

The second command writes `OUT_DIR/ooddemo.tar.gz`. `OODIALOG_WASM_DIR` must
be a built ooDialog/WASM, so that its `site/` holds the runtime and
`ooDialog.cls`.

On a node, as root:

```
tar xzf ooddemo.tar.gz
sh ooddemo/start.sh 8080 newyork1.rasenfalcon.com
```

The start script:

- installs Node.js with dnf when it is missing;
- opens the port in firewalld until the next reload or reboot;
- runs the server as the transient systemd unit `ooddemo`.

Stop it with `systemctl stop ooddemo`, and see the visitors with
`journalctl -u ooddemo`.

## Where it has been tried

- Chromium: the `studio` and `tls` dztest scenarios.
- Firefox: by Tom, on newyork1, 2026-12-13.
- Safari: not yet tried.
