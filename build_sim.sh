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
# ⚠ Godot meldet einen fehlgeschlagenen Export mit Exit-Code 0 und schreibt den Fehler nur ins Log.
# Ohne die folgende Prüfung meldete dieses Skript trotzdem "Done", liess die ALTE Binary liegen — und
# eine Messung, die darauf aufbaute, verglich zweimal denselben Stand. Genau das ist am 2026-08-19
# passiert, nachdem Godot auf 4.7.2 aktualisiert wurde und die Exportvorlagen noch für 4.7.1 dalagen:
# eine 400-Spiele-Verifikation kam "bit-identisch" zurueck, weil beide Laeufe den Vorher-Code fuhren.
BEFORE=$(stat -c %Y "$OUT_DIR/wrs_sim" 2>/dev/null || echo 0)
if ! "$GODOT" --headless $EXPORT_CMD "Simulation" "$OUT_DIR/wrs_sim" 2>&1 | tee /tmp/wrs_export.$$.log; then
    echo "FEHLER: Export-Kommando mit Fehlercode beendet." >&2; rm -f /tmp/wrs_export.$$.log; exit 1
fi
if grep -qiE "Cannot export|export.*failed|Keine Exportvorlage|No export template" /tmp/wrs_export.$$.log; then
    echo "FEHLER: Export gemeldet fehlgeschlagen (siehe oben) — alte Binary bleibt liegen." >&2
    rm -f /tmp/wrs_export.$$.log; exit 1
fi
rm -f /tmp/wrs_export.$$.log
AFTER=$(stat -c %Y "$OUT_DIR/wrs_sim" 2>/dev/null || echo 0)
if [ "$AFTER" -le "$BEFORE" ]; then
    echo "FEHLER: $OUT_DIR/wrs_sim wurde nicht neu geschrieben (Zeitstempel unveraendert)." >&2
    exit 1
fi
echo "Done: $OUT_DIR/wrs_sim"
