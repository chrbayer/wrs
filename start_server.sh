#!/usr/bin/env bash
# Start the Weltraumschlacht server.
# Usage:
#   ./start_server.sh [options]
#
# Options (all optional):
#   --port PORT            WebSocket port (default: 7778)
#   --tls-cert FILE        Path to TLS certificate (enables WSS)
#   --tls-key FILE         Path to TLS private key (required with --tls-cert)
#   --password PASS        Require password to create/join games
#   --abandon-timeout S    Seconds until an all-disconnected game is abandoned (default: 300)
#   --reconnect-timeout S  Seconds a disconnected player can reconnect (default: 60)
#   --inactivity-timeout S Seconds until an idle player is kicked (default: 0 = disabled)
#   --token-expiry S       Seconds until saved-game tokens expire (default: 0 = never)
#   --max-sessions S       Maximum number of simultaneous sessions (default: 0 = unlimited)
#
# Examples:
#   ./start_server.sh
#   ./start_server.sh --port 8888 --password secret
#   ./start_server.sh --tls-cert /etc/ssl/server.crt --tls-key /etc/ssl/server.key

set -euo pipefail

BINARY="$(dirname "$0")/exports/wrs_server"
DIR="$(cd "$(dirname "$0")" && pwd)"

if [[ ! -x "$BINARY" ]]; then
    echo "Server binary not found — starting from source via --path …"
    exec godot --headless --path "$DIR" -- --server "$@"
fi

exec "$BINARY" --headless "$@"
