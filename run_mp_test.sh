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
#   blocjoin     three human clients: a sitting bloc member has to consent before a newcomer gets in
#   heartbeat    a peer that stops replying to pings is dropped within the heartbeat timeout, and the
#                drop reaches on_player_disconnected() (reconnect/AI-takeover engages normally)
#   host_takeover  the HOST (slot 0) can reclaim their own seat via a fresh join after AI took it
#                over permanently — join_player() used to exclude slot 0 from that reclaim path
#   postsubmit   an order sent AFTER end_turn is refused with order_rejected and has no effect —
#                it used to be dropped in silence while the sender's own board already showed it
#   reveal       FUT-48 stage 3: a RUNNING game still hands out fog-filtered states (the positive
#                control for the endgame/elimination reveal exception)
#
# Usage: ./run_mp_test.sh [scenario ...]      (default: all ten)
# Exits non-zero if any scenario fails.

set -uo pipefail
cd "$(dirname "$0")"

GODOT="${GODOT:-godot}"
PORT=7778
HB_PORT=7779  # heartbeat gets its own server (needs a fast, non-default heartbeat timeout)
HAT_PORT=7780  # host_takeover gets its own server too (needs a fast --reconnect-timeout)
SCENARIOS=("$@")
if [ ${#SCENARIOS[@]} -eq 0 ]; then
    SCENARIOS=(modules_on modules_off standing protocol diplomacy multiclient blocjoin heartbeat host_takeover postsubmit reveal)
fi

LOG_DIR="$(mktemp -d)"
# The server restores EVERY session in its user:// mp_saves on startup. Run the test servers with
# their own HOME so they never resurrect the developer's saved games — 13 stale sessions (some with
# LLM players hammering an endpoint that is not there) made runs slow and non-deterministic, and one
# runaway session is enough to starve a scenario of its response.
export HOME="$LOG_DIR/serverhome"
mkdir -p "$HOME"
SERVER_LOG="$LOG_DIR/server.log"
HB_SERVER_LOG="$LOG_DIR/hb_server.log"
HAT_SERVER_LOG="$LOG_DIR/hat_server.log"

# -sTCP:LISTEN matters: a plain `lsof -i :7778` also matches an OUTBOUND connection that merely
# uses this port number at the remote end — e.g. your own game client talking to the public server
# — and would abort the whole suite even though nothing is listening locally.
if lsof -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "ERROR: port $PORT is already in use — stop the running server first." >&2
    exit 2
fi

echo "Starting headless server (log: $SERVER_LOG)…"
"$GODOT" --headless scenes/server.tscn >"$SERVER_LOG" 2>&1 &
SERVER_PID=$!
HB_SERVER_PID=""
HAT_SERVER_PID=""
# Kill only OUR server(s) — never `pkill -f`, which also matches the shell running this script.
trap 'kill "$SERVER_PID" 2>/dev/null; wait "$SERVER_PID" 2>/dev/null; \
      [ -n "$HB_SERVER_PID" ] && kill "$HB_SERVER_PID" 2>/dev/null; \
      [ -n "$HB_SERVER_PID" ] && wait "$HB_SERVER_PID" 2>/dev/null; \
      [ -n "$HAT_SERVER_PID" ] && kill "$HAT_SERVER_PID" 2>/dev/null; \
      [ -n "$HAT_SERVER_PID" ] && wait "$HAT_SERVER_PID" 2>/dev/null; true' EXIT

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
    if [ "$scenario" = "reveal" ]; then
        OUT=$("$GODOT" --headless --script res://tools/reveal_test.gd 2>&1 | grep -E "^\[rev\]")
    elif [ "$scenario" = "postsubmit" ]; then
        # Two clients on the shared server: A submits, B stalls, so A stays submitted long enough
        # for the refused order to be answered deterministically.
        OUT=$("$GODOT" --headless --script res://tools/post_submit_test.gd 2>&1 | grep -E "^\[psub\]")
    elif [ "$scenario" = "blocjoin" ]; then
        # THREE human clients: the smallest board on which "every member consents" differs from
        # "both signatories consent" (FUT-49 Stufe 3a).
        OUT=$("$GODOT" --headless --script res://tools/mp_bloc_join_test.gd 2>&1 | grep -E "^\[bjoin\]")
    elif [ "$scenario" = "multiclient" ]; then
        # Two human clients in one process — its own script (ToDo #5).
        OUT=$("$GODOT" --headless --script res://tools/mp_multiclient_test.gd 2>&1 | grep -E "^\[multi\]")
    elif [ "$scenario" = "heartbeat" ]; then
        # Own dedicated server: needs a fast heartbeat window, unlike the shared server above
        # (which intentionally runs production defaults for every other scenario).
        if lsof -iTCP:"$HB_PORT" -sTCP:LISTEN >/dev/null 2>&1; then
            OUT="ERROR: port $HB_PORT is already in use"
        else
            "$GODOT" --headless scenes/server.tscn -- --port=$HB_PORT --heartbeat-interval=1 --heartbeat-timeout=3 \
                >"$HB_SERVER_LOG" 2>&1 &
            HB_SERVER_PID=$!
            for _ in $(seq 1 30); do
                grep -q "listening on port" "$HB_SERVER_LOG" 2>/dev/null && break
                kill -0 "$HB_SERVER_PID" 2>/dev/null || break
                sleep 0.5
            done
            OUT=$("$GODOT" --headless --script res://tools/heartbeat_test.gd -- --port=$HB_PORT --timeout=3 2>&1 \
                  | grep -E "^\[hb\]")
            kill "$HB_SERVER_PID" 2>/dev/null; wait "$HB_SERVER_PID" 2>/dev/null
            HB_SERVER_PID=""
        fi
    elif [ "$scenario" = "host_takeover" ]; then
        # Own dedicated server: needs a fast --reconnect-timeout, unlike the shared server above
        # (production default 60s — the other scenarios don't touch reconnect/AI-takeover timing).
        if lsof -iTCP:"$HAT_PORT" -sTCP:LISTEN >/dev/null 2>&1; then
            OUT="ERROR: port $HAT_PORT is already in use"
        else
            "$GODOT" --headless scenes/server.tscn -- --port=$HAT_PORT --reconnect-timeout=1 --abandon-timeout=60 \
                >"$HAT_SERVER_LOG" 2>&1 &
            HAT_SERVER_PID=$!
            for _ in $(seq 1 30); do
                grep -q "listening on port" "$HAT_SERVER_LOG" 2>/dev/null && break
                kill -0 "$HAT_SERVER_PID" 2>/dev/null || break
                sleep 0.5
            done
            OUT=$("$GODOT" --headless --script res://tools/host_ai_takeover_test.gd -- --port=$HAT_PORT --reconnect-timeout=1 2>&1 \
                  | grep -E "^\[hat\]")
            kill "$HAT_SERVER_PID" 2>/dev/null; wait "$HAT_SERVER_PID" 2>/dev/null
            HAT_SERVER_PID=""
        fi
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
    echo "FAILURES — see above (server log: $SERVER_LOG, heartbeat server log: $HB_SERVER_LOG, host_takeover server log: $HAT_SERVER_LOG)"
fi

# No save cleanup needed any more: HOME is redirected above, so every session this run creates lives
# in the throwaway directory and never reaches the developer's mp_saves.

exit "$FAILED"
