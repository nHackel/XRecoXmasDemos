#!/bin/bash
# Regenerates the documentation screenshots (docs/src/assets/screens) from the widget gallery.
# Needs Google Chrome and Node.js.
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
node "$HERE/screenshots.mjs" "http://127.0.0.1:$PORT/" "$PKG/docs/src/assets/screens"
