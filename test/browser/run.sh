#!/bin/bash
# Browser test of the widget gallery: starts it on a free port, clicks through the pages
# (navigate.mjs) and stops it again. Needs Google Chrome and Node.js.
#
#     test/browser/run.sh          # quick: all pages once, every theme and dark mode once, the
#                                  # other layouts on their first page (about 1.5 minutes)
#     test/browser/run.sh --full   # every page in every theme, light and dark, in all layouts
#
# HEADED=1 shows the browser.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
PKG="$(cd "$HERE/../.." && pwd)"
[ -d "$HERE/node_modules" ] || (cd "$HERE" && npm install --silent)
PORT=$(julia -e 'using Sockets; p, s = listenany(ip"127.0.0.1", 49152); close(s); print(Int(p))')
julia --project="$PKG/examples" -e "include(\"$PKG/examples/gallery.jl\"); wait(serve(GALLERY; port = $PORT))" \
    > "$HERE/server.log" 2>&1 &
SERVER=$!
trap 'kill $SERVER 2>/dev/null' EXIT
until curl -s -o /dev/null "http://127.0.0.1:$PORT/"; do
    kill -0 $SERVER 2>/dev/null || { echo "server failed, see $HERE/server.log"; exit 1; }
    sleep 1
done
if [ "${1:-}" = "--full" ]; then
    for layout in sidebar topnav menubar single; do
        echo "== layout $layout"
        node "$HERE/navigate.mjs" "http://127.0.0.1:$PORT/?layout=$layout"
    done
else
    echo "== layout sidebar"
    QUICK=1 node "$HERE/navigate.mjs" "http://127.0.0.1:$PORT/?layout=sidebar"
    for layout in topnav menubar single; do
        echo "== layout $layout"
        QUICK=1 FIRST_PAGE_ONLY=1 node "$HERE/navigate.mjs" "http://127.0.0.1:$PORT/?layout=$layout"
    done
fi
