#!/usr/bin/env bash
# MP integration test — starts a headless server, drives it with a scripted client over the wire,
# and checks the things that previously could only be verified by hand (ToDo #2 / #3):
#
#   modules_on   FUT-45: with stations+patrols ENABLED the orders take effect  (positive control)
#   modules_off  FUT-45: with them DISABLED the same orders are dropped AND the state reports them off
#   standing     FUT-46: standing orders run AFTER the manual orders (TR-06)
#   protocol     NET-13/14: a mismatched protocol version is rejected, the matching one accepted
#   diplomacy    AI-80: heuristic AI diplomacy runs on the MP server (FORTRESS accepts a human offer)
#   multiclient  two human clients + an AI: 1:1 chat routing, alliance visible to both, several rounds
#
# Usage: ./run_mp_test.sh [scenario ...]      (default: all six)
# Exits non-zero if any scenario fails.

set -uo pipefail
cd "$(dirname "$0")"

GODOT="${GODOT:-godot}"
PORT=7778
SCENARIOS=("$@")
if [ ${#SCENARIOS[@]} -eq 0 ]; then
    SCENARIOS=(modules_on modules_off standing protocol diplomacy multiclient)
fi

LOG_DIR="$(mktemp -d)"
SERVER_LOG="$LOG_DIR/server.log"

if lsof -i ":$PORT" >/dev/null 2>&1; then
    echo "ERROR: port $PORT is already in use — stop the running server first." >&2
    exit 2
fi

echo "Starting headless server (log: $SERVER_LOG)…"
"$GODOT" --headless scenes/server.tscn >"$SERVER_LOG" 2>&1 &
SERVER_PID=$!
# Kill only OUR server — never `pkill -f`, which also matches the shell running this script.
trap 'kill "$SERVER_PID" 2>/dev/null; wait "$SERVER_PID" 2>/dev/null' EXIT

for _ in $(seq 1 30); do
    grep -q "listening on port" "$SERVER_LOG" 2>/dev/null && break
    kill -0 "$SERVER_PID" 2>/dev/null || { echo "server died on startup:"; tail -20 "$SERVER_LOG"; exit 2; }
    sleep 0.5
done
sleep 1

FAILED=0
for scenario in "${SCENARIOS[@]}"; do
    echo
    echo "── $scenario ─────────────────────────────────────────────"
    if [ "$scenario" = "multiclient" ]; then
        # Two human clients in one process — its own script (ToDo #5).
        OUT=$("$GODOT" --headless --script res://tools/mp_multiclient_test.gd 2>&1 | grep -E "^\[multi\]")
    else
        OUT=$("$GODOT" --headless --script res://tools/mp_integration_test.gd -- --scenario="$scenario" 2>&1 \
              | grep -E "^\[mp\]")
    fi
    echo "$OUT"
    echo "$OUT" | grep -q "RESULT PASS" || FAILED=1
done

echo
if [ "$FAILED" -eq 0 ]; then
    echo "ALL SCENARIOS PASSED"
else
    echo "FAILURES — see above (server log: $SERVER_LOG)"
fi

# The test creates one saved session per scenario; drop them so they don't pile up on the server.
SAVE_DIR="$HOME/.local/share/godot/app_userdata/Weltraumschlacht/mp_saves"
if [ -d "$SAVE_DIR" ]; then
    # shellcheck disable=SC2046
    rm -f $(grep -l "IntegrationTest\|ClientA" "$SAVE_DIR"/*.json 2>/dev/null) 2>/dev/null || true
fi

exit "$FAILED"
