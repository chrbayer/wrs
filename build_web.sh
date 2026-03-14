#!/usr/bin/env bash
# Build the Weltraumschlacht Web (HTML5) export.
#
# Usage:
#   ./build_web.sh            # release build → exports/web/index.html
#   ./build_web.sh --debug    # debug build
#
# Serve locally for testing (SharedArrayBuffer requires COOP/COEP headers):
#   ./build_web.sh --serve

set -euo pipefail

DIR="$(dirname "$0")"
PROJECT="$DIR/project.godot"
OUT_DIR="$DIR/exports/web"
mkdir -p "$OUT_DIR"

DEBUG=false
SERVE=false
for arg in "$@"; do
    case "$arg" in
        --debug) DEBUG=true ;;
        --serve) SERVE=true ;;
    esac
done

# Web export must use main.tscn (client scene)
ORIGINAL_SCENE=$(grep 'run/main_scene=' "$PROJECT" | sed 's/run\/main_scene="\(.*\)"/\1/')
restore_scene() { sed -i "s|run/main_scene=.*|run/main_scene=\"$ORIGINAL_SCENE\"|" "$PROJECT"; }
trap restore_scene EXIT

sed -i "s|run/main_scene=.*|run/main_scene=\"res://scenes/main.tscn\"|" "$PROJECT"

if $DEBUG; then
    echo "Building Web DEBUG…"
    godot --headless --export-debug "Web" "$OUT_DIR/index.html"
else
    echo "Building Web RELEASE…"
    godot --headless --export-release "Web" "$OUT_DIR/index.html"
fi

echo "Done: $OUT_DIR/index.html"

if $SERVE; then
    echo ""
    echo "Serving on http://localhost:8060 (Ctrl+C to stop)"
    echo "Note: SharedArrayBuffer requires these headers (already set by this server):"
    echo "  Cross-Origin-Opener-Policy: same-origin"
    echo "  Cross-Origin-Embedder-Policy: require-corp"
    python3 - <<'PYEOF'
import http.server, os, sys
os.chdir(os.path.join(os.path.dirname(sys.argv[0]) if sys.argv[0] != '-' else '.', 'exports/web'))

class Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Cross-Origin-Opener-Policy', 'same-origin')
        self.send_header('Cross-Origin-Embedder-Policy', 'require-corp')
        super().end_headers()
    def log_message(self, fmt, *args):
        pass  # silence request log

http.server.HTTPServer(('', 8060), Handler).serve_forever()
PYEOF
fi
