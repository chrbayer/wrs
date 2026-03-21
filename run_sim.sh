#!/usr/bin/env bash
# Run the AI simulation.
# Prefers the exported wrs_sim binary; falls back to source mode.
#
# Usage:
#   ./run_sim.sh [options passed to simulation_runner.gd]
#
# Examples:
#   ./run_sim.sh --players=4 --tactics=RUSH,FORTRESS,BALANCED,ECONOMY --games=100
#   ./run_sim.sh --games=50 --map=large --seed=42 --out=/tmp/results

set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
BINARY="$DIR/exports/wrs_sim"

if [[ -x "$BINARY" ]]; then
    exec "$BINARY" --headless -- --sim "$@"
else
    echo "No exported binary found — build first with: ./build_sim.sh"
    echo "Falling back to source mode…"
    exec godot --headless --path "$DIR" -- --sim "$@"
fi
