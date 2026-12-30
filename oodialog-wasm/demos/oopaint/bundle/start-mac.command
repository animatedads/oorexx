#!/bin/sh
# start-linux.sh (start-mac.command is the same): starts ooPaint in your browser.
# Leave this window open while you paint.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
cd "$(dirname "$0")" || exit 1
if command -v python3 >/dev/null 2>&1 && python3 -c "import http.server" >/dev/null 2>&1; then
  exec python3 serve.py "$@"
elif command -v node >/dev/null 2>&1; then
  echo "ooPaint is at http://localhost:8765/  (open it in your browser; Ctrl+C here to stop)"
  ( sleep 1; (xdg-open http://localhost:8765/ || open http://localhost:8765/) >/dev/null 2>&1 ) &
  exec node web/serve.mjs web --port 8765
else
  echo "ooPaint needs Python 3 or Node.js to serve the page to your browser; neither was found."
  echo "On a Mac: install the command line tools with:  xcode-select --install"
  exit 1
fi
