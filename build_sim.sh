#!/usr/bin/env bash
# Build the Weltraumschlacht headless AI simulator binary.
#
# Usage:
#   ./build_sim.sh            # release build → exports/wrs_sim
#   ./build_sim.sh --debug    # debug build
#
# The resulting binary is invoked like this:
#   ./exports/wrs_sim --headless -- --sim \
#     --players=4 --tactics=RUSH,FORTRESS,BALANCED,ECONOMY \
#     --games=100 --map=medium --seed=42 \
#     --out=/tmp/results --log-level=full

set -euo pipefail

GODOT=godot

PROJECT="$(dirname "$0")/project.godot"
OUT_DIR="$(dirname "$0")/exports"
mkdir -p "$OUT_DIR"

DEBUG=false
for arg in "$@"; do
    case "$arg" in
        --debug) DEBUG=true ;;
    esac
done

EXPORT_CMD="--export-release"
$DEBUG && EXPORT_CMD="--export-debug"

# Swap the main scene in project.godot, export, then restore.
ORIGINAL_SCENE=$(grep 'run/main_scene=' "$PROJECT" | sed 's/run\/main_scene="\(.*\)"/\1/')
restore() { sed -i "s|run/main_scene=.*|run/main_scene=\"$ORIGINAL_SCENE\"|" "$PROJECT"; }
trap restore EXIT

echo "Building SIMULATOR binary (${EXPORT_CMD#--export-})…"
sed -i "s|run/main_scene=.*|run/main_scene=\"res://scenes/simulation.tscn\"|" "$PROJECT"
"$GODOT" --headless $EXPORT_CMD "Simulation" "$OUT_DIR/wrs_sim"
echo "Done: $OUT_DIR/wrs_sim"
