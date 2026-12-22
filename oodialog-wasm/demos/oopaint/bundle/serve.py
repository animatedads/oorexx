#!/usr/bin/env python3
# serve.py: serves ooPaint's web folder on this computer only and opens it in the browser.
# Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
# Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  Licence: CPL 1.0 (file LICENSE).
#
# ooRexx/WASM uses threads (SharedArrayBuffer), which a browser gives only to a page sent with
# the two cross-origin isolation headers below; a plain file:// page or "python3 -m http.server"
# does not work. Python 3.7 or later, standard library only. Listens on 127.0.0.1 only.
import http.server, os, socket, sys, threading, webbrowser

WEB = os.path.join(os.path.dirname(os.path.abspath(__file__)), "web")

class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = dict(http.server.SimpleHTTPRequestHandler.extensions_map,
                          **{".wasm": "application/wasm", ".data": "application/octet-stream",
                             ".js": "text/javascript", ".rex": "text/plain", ".cls": "text/plain",
                             ".bmp": "image/bmp"})

    def __init__(self, *args, **kw):
        super().__init__(*args, directory=WEB, **kw)

    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def log_message(self, fmt, *args):
        pass

def free_port():
    for port in range(8765, 8865):
        with socket.socket() as s:
            try:
                s.bind(("127.0.0.1", port))
                return port
            except OSError:
                pass
    sys.exit("serve.py: no free port between 8765 and 8864")

port = free_port()
server = http.server.ThreadingHTTPServer(("127.0.0.1", port), Handler)
url = "http://localhost:%d/" % port
print("ooPaint is at", url)
print("Leave this window open while you paint. Close it, or press Ctrl+C, to stop.")
if "--no-browser" not in sys.argv:
    threading.Timer(0.5, lambda: webbrowser.open(url)).start()
try:
    server.serve_forever()
except KeyboardInterrupt:
    pass
