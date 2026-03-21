#!/usr/bin/env bash
# Run AI simulation across multiple parallel processes.
# Splits --games evenly across worker slots, merges games.jsonl output.
#
# Usage:
#   ./run_sim_parallel.sh [--workers=N] [same options as run_sim.sh]
#
# Examples:
#   ./run_sim_parallel.sh --tactics=RUSH,FORTRESS,BALANCED,ECONOMY --games=100
#   ./run_sim_parallel.sh --workers=4 --games=200 --map=large --out=/tmp/results

set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
BINARY="$DIR/exports/wrs_sim"

if [[ ! -x "$BINARY" ]]; then
    echo "ERROR: No exported binary found. Run ./build_sim.sh first." >&2
    exit 1
fi

# ── Parse our own --workers and --games/--out; pass the rest through ──────────
WORKERS=$(nproc)
GAMES=100
BASE_SEED=0
OUT_DIR="/tmp/wrs_results"
PASSTHROUGH=()

for arg in "$@"; do
    case "$arg" in
        --workers=*) WORKERS="${arg#--workers=}" ;;
        --games=*)   GAMES="${arg#--games=}";     PASSTHROUGH+=("$arg") ;;
        --out=*)     OUT_DIR="${arg#--out=}" ;;    # handled separately below
        --seed=*)    BASE_SEED="${arg#--seed=}" ;; # parsed here; per-worker seeds derived below
        *)           PASSTHROUGH+=("$arg") ;;
    esac
done

# Cap workers at game count
if (( WORKERS > GAMES )); then WORKERS=$GAMES; fi

mkdir -p "$OUT_DIR"
TMPBASE="$OUT_DIR/.workers"
rm -rf "$TMPBASE"
mkdir -p "$TMPBASE"

# ── Distribute games across workers ──────────────────────────────────────────
# Worker w gets seeds [BASE_SEED+offset .. BASE_SEED+offset+share-1], matching
# the sequential order: game i always uses BASE_SEED+i regardless of worker count.
echo "Running $GAMES games across $WORKERS workers (base seed $BASE_SEED)…"
PIDS=()
REMAINDER=$(( GAMES % WORKERS ))
SEED_OFFSET=0

for (( w=0; w<WORKERS; w++ )); do
    SHARE=$(( GAMES / WORKERS ))
    if (( w < REMAINDER )); then (( SHARE++ )); fi
    (( SHARE == 0 )) && continue

    WOUT="$TMPBASE/w$w"
    mkdir -p "$WOUT"
    WSEED=$(( BASE_SEED + SEED_OFFSET ))
    SEED_OFFSET=$(( SEED_OFFSET + SHARE ))

    "$BINARY" --headless -- --sim \
        "${PASSTHROUGH[@]}" \
        --games="$SHARE" \
        --seed="$WSEED" \
        --out="$WOUT" \
        --log-level=summary \
        > "$WOUT/stdout.log" 2>&1 &
    PIDS+=($!)
done

# ── Wait and report ───────────────────────────────────────────────────────────
FAILED=0
for i in "${!PIDS[@]}"; do
    if wait "${PIDS[$i]}"; then
        printf "  worker %d done\n" "$i"
    else
        printf "  worker %d FAILED (exit %d)\n" "$i" "$?"
        cat "$TMPBASE/w$i/stdout.log" >&2
        (( FAILED++ ))
    fi
done

if (( FAILED > 0 )); then
    echo "ERROR: $FAILED worker(s) failed." >&2
    exit 1
fi

# ── Merge games.jsonl ─────────────────────────────────────────────────────────
MERGED="$OUT_DIR/games.jsonl"
rm -f "$MERGED"
for (( w=0; w<WORKERS; w++ )); do
    [[ -f "$TMPBASE/w$w/games.jsonl" ]] && cat "$TMPBASE/w$w/games.jsonl" >> "$MERGED"
done

ACTUAL=$(wc -l < "$MERGED")
echo "Merged $ACTUAL games → $MERGED"

# ── Quick aggregate summary (Python) ─────────────────────────────────────────
python3 - "$MERGED" "$OUT_DIR/summary.json" <<'PYEOF'
import sys, json, collections

src, dst = sys.argv[1], sys.argv[2]

win_count = collections.Counter()
elim_turns = collections.defaultdict(list)
total_turns = []
all_tactics = set()

with open(src) as f:
    for line in f:
        g = json.loads(line)
        # Build player-index → tactic mapping from players list
        tactic_by_id = {p["id"]: p["tactic"] for p in g.get("players", [])}
        for t in tactic_by_id.values():
            all_tactics.add(t)
        winner = g.get("winner_tactic")
        if winner:
            win_count[winner] += 1
        for pid, et in enumerate(g.get("elimination_turns", [])):
            t = tactic_by_id.get(pid)
            if t and et >= 0:
                elim_turns[t].append(et)
        total_turns.append(g.get("turns", 0))

tactics = sorted(all_tactics)
summary = {
    "games": len(total_turns),
    "avg_turns": round(sum(total_turns) / max(1, len(total_turns)), 2),
    "win_count": dict(win_count),
    "avg_elimination_turn": {
        t: round(sum(elim_turns[t]) / len(elim_turns[t]), 2) if elim_turns[t] else -1
        for t in tactics
    },
    "elimination_count": {t: len(elim_turns[t]) for t in tactics},
}

with open(dst, "w") as f:
    json.dump(summary, f, indent=2)

print(json.dumps(summary, indent=2))
PYEOF

rm -rf "$TMPBASE"
