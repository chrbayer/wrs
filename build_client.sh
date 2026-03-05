#!/usr/bin/env bash
# Build the Weltraumschlacht client binary.
# Usage:
#   ./build_client.sh          # release build → exports/wrs
#   ./build_client.sh --debug  # debug build   → exports/wrs

set -euo pipefail

DIR="$(dirname "$0")"

if [[ "${1:-}" == "--debug" ]]; then
    exec "$DIR/build_server.sh" --client --debug
else
    exec "$DIR/build_server.sh" --client
fi
