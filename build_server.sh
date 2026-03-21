#!/usr/bin/env bash
# Build the Weltraumschlacht server and/or client binary.
#
# Usage:
#   ./build_server.sh            # build server (release)
#   ./build_server.sh --client   # build client (release)
#   ./build_server.sh --all      # build both
#   ./build_server.sh --debug    # build server (debug)
#
# Output:
#   exports/wrs_server  — headless server (starts with server.tscn)
#   exports/wrs         — client (starts with main.tscn)

set -euo pipefail

GODOT=godot

PROJECT="$(dirname "$0")/project.godot"
OUT_DIR="$(dirname "$0")/exports"
mkdir -p "$OUT_DIR"

DEBUG=false
BUILD_SERVER=true
BUILD_CLIENT=false

for arg in "$@"; do
    case "$arg" in
        --debug)  DEBUG=true ;;
        --client) BUILD_SERVER=false; BUILD_CLIENT=true ;;
        --all)    BUILD_SERVER=true;  BUILD_CLIENT=true ;;
    esac
done

EXPORT_CMD="--export-release"
$DEBUG && EXPORT_CMD="--export-debug"

# Swap the main scene in project.godot, export, then restore.
swap_main_scene() {
    local scene="$1"
    sed -i "s|run/main_scene=.*|run/main_scene=\"$scene\"|" "$PROJECT"
}

ORIGINAL_SCENE=$(grep 'run/main_scene=' "$PROJECT" | sed 's/run\/main_scene="\(.*\)"/\1/')

restore() {
    swap_main_scene "$ORIGINAL_SCENE"
}
trap restore EXIT

if $BUILD_SERVER; then
    echo "Building SERVER binary (${EXPORT_CMD#--export-})…"
    swap_main_scene "res://scenes/server.tscn"
    "$GODOT" --headless $EXPORT_CMD "Linux Server" "$OUT_DIR/wrs_server"
    echo "Done: $OUT_DIR/wrs_server"
fi

if $BUILD_CLIENT; then
    echo "Building CLIENT binary (${EXPORT_CMD#--export-})…"
    swap_main_scene "res://scenes/main.tscn"
    "$GODOT" --headless $EXPORT_CMD "Linux Client" "$OUT_DIR/wrs"
    echo "Done: $OUT_DIR/wrs"
fi
