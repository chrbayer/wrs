# WRS Simulation & Game Logging (FUT-32)

## Overview

Two complementary features:

1. **Game Logger** — records game events (combat, fleet dispatches, rebellions) to JSONL files during SP, MP, and headless simulation runs.
2. **Headless Simulator** — runs AI-vs-AI games in batch mode for quantitative balance analysis.

---

## Enabling SP/MP Logging

Logging is **off by default** in SP and MP (`--log-level=off`).

### Single-Player

```bash
./wrs -- --log-level=full
./wrs -- --log-level=summary
./wrs -- --log-level=result
```

Logs are written to `user://logs/game_<TIMESTAMP>_<SEED>.jsonl`.

On Linux the user directory is typically `~/.local/share/Weltraumschlacht/`.

### Multiplayer (server)

```bash
./wrs_server -- --log-level=full
```

Logs are written to `user://logs/mp_<CODE>_<TIMESTAMP>_<SEED>.jsonl` on the server.

---

## Headless Simulator

The simulator runs AI-vs-AI games synchronously in Godot headless mode.

### Quick Start

```bash
godot --headless --path /path/to/wrs -- --sim \
  --players=4 \
  --tactics=RUSH,FORTRESS,BALANCED,ECONOMY \
  --games=100 \
  --map=medium \
  --seed=42 \
  --out=/tmp/wrs_results \
  --log-level=full
```

### Building the Simulator Binary

Use the **Simulation** export preset in the Godot editor (or via `godot --export-release Simulation`).

```bash
godot --headless --export-release "Simulation" exports/wrs_sim
```

Then run:

```bash
./wrs_sim --headless -- --sim --games=500 --tactics=RUSH,FORTRESS --out=/tmp/results
```

### CLI Arguments

| Argument | Default | Description |
|----------|---------|-------------|
| `--players=N` | `4` | Number of AI slots |
| `--tactics=T1,T2,...` | `RUSH,FORTRESS,BALANCED,ECONOMY` | Tactic per slot (cycled if fewer than players) |
| `--games=N` | `100` | Number of games to run |
| `--max-turns=N` | `500` | Turn cap per game (lower for quick LLM smoke tests) |
| `--map=SIZE` | `medium` | Map size: `small`, `medium`, `large` |
| `--seed=N` | `0` | Base RNG seed (game i uses seed + i) |
| `--out=DIR` | `user://sim_results` | Output directory |
| `--log-level=LEVEL` | `full` | `off`, `result`, `summary`, or `full` (simulator ignores `off`, treats it as `full`) |
| `--victory=COND` | `dom60` | Victory condition: `dom60` (≥60% of total production), `dom75` (≥75%), `conquest` (last player standing) |
| `--rebels=0\|1` | `1` | Rebellion mechanic on/off |
| `--marauders=0\|1` | `1` | Marauder attacks on/off |
| `--contested=0\|1` | `0` | Contested Systems mechanic on/off |

Available tactics: `RUSH`, `FORTRESS`, `ECONOMY`, `BOMBER`, `BALANCED`, `RANDOM`, `LLM[:persona]`

### LLM players (FUT-37)

Use `LLM` or `LLM:<persona>` as a tactic per slot. Personas: `warlord`, `merchant`, `warden`,
`opportunist` (empty → `LlmConfig.DEFAULT_PERSONA`). The persona↔slot mapping is fixed per seed, so the
start position is stable — control it, not just the seed, for persona comparisons.

Requires a **reasoning-free** `llama-server` on `LlmConfig.ENDPOINT` (:8001) with GBNF grammar — see
`FUT-37-LLM-KI-PLANUNG.md` §15. LLM turns are async (one HTTP round-trip per stage per player), so games run
**one at a time and slowly** (~10–20 s per player-turn); use `--games=1` and a small map. Each turn is also
appended to `user://llm_eval.jsonl` (per-turn doctrine/latency/legality) for separate analysis.

```bash
godot --headless --path . -- --sim --players=4 \
  --tactics=LLM:warlord,LLM:merchant,LLM:warden,LLM:opportunist \
  --games=1 --map=small --seed=42 --max-turns=80 --out=/tmp/llm_sim
```

Only the source-mode invocation is supported for LLM (the sim binary build breaks on Godot 4.6.3).

---

## Log Format

All logs (SP, MP, simulator) use **JSONL** — one JSON object per line, one line per game.

### Game Object Fields

```jsonc
{
  "source": "sp|mp|sim",
  "game_id": "2026-03-17T14:23:00_42",
  "seed": 42,
  "player_count": 4,
  "players": [
    {"id": 0, "name": "Alice", "is_ai": false, "tactic": ""},
    {"id": 1, "name": "AI_RUSH", "is_ai": true, "tactic": "Rush"}
  ],
  "map_size": "medium",
  "system_count": 35,

  // Result (always present)
  "winner": 1,
  "winner_tactic": "Rush",
  "turns": 73,
  "elimination_turns": [-1, -1, 12, 45],   // -1 = still alive
  "final_systems": [8, 27, 0, 0],
  "final_fighters": [120, 340, 0, 0],
  "timed_out": false,   // simulator only

  // Per-turn snapshots (log-level >= summary)
  "per_turn": [
    {
      "turn": 1,
      "systems": [8, 7, 8, 7],
      "fighters": [30, 28, 32, 29],
      "bombers": [0, 2, 0, 1],
      "batteries": [2, 3, 1, 2],
      "shield_lines": [0, 1, 0, 0],
      "stations": [0, 0, 0, 0]
    }
  ],

  // Detailed events (log-level = full)
  "events": [
    {
      "type": "combat",
      "turn": 15, "system": 7,
      "attacker": 0, "defender": 1,
      "atk_fighters": 25, "atk_bombers": 0,
      "def_fighters": 12, "def_bombers": 0,
      "atk_remaining": 8, "def_remaining": 0,
      "captured": true
    },
    {
      "type": "fleet_sent",
      "turn": 15, "player": 0, "is_ai": false,
      "from": 3, "to": 7,
      "fighters": 20, "bombers": 0,
      "target_owner": 1, "target_fighters": 12
    },
    {
      "type": "rebellion",
      "turn": 28, "system": 5, "player": 1,
      "garrison_fighters": 8, "garrison_bombers": 0,
      "rebel_fighters": 18,
      "rebels_won": false,
      "fighters_remaining": 3
    },
    {
      "type": "eliminated",
      "turn": 43, "player": 2, "by_player": -1
    }
  ]
}
```

### Log Levels

| Level | Content |
|-------|---------|
| `result` | Header + winner/turns only |
| `summary` | + `per_turn` snapshots (system/fleet/battery counts per turn) |
| `full` | + `events` (combat, fleet_sent, rebellion, eliminated) |

---

## Simulator Output

### `games.jsonl`

One JSONL line per completed game (same format as above with `"source": "sim"`).

### `summary.json`

```json
{
  "config": {
    "tactics": ["Rush", "Fortress", "Balanced", "Economy"],
    "games": 100, "map": "medium", "base_seed": 42, "log_level": "full"
  },
  "total_games": 100,
  "games_timed_out": 3,
  "avg_turns": 71.4,
  "win_rates": {"Rush": 0.23, "Fortress": 0.31, "Balanced": 0.28, "Economy": 0.18},
  "avg_elimination_turn_by_tactic": {"Rush": 45.2, "Economy": 38.1, "Balanced": -1.0}
}
```

---

## Python Analysis

```bash
# Analyse simulator output
python3 tools/analyze_sim.py results/games.jsonl

# Analyse SP/MP logs from user dir
python3 tools/analyze_sim.py ~/.local/share/Weltraumschlacht/logs/*.jsonl

# Filter to SP games only
python3 tools/analyze_sim.py *.jsonl --source sp

# Filter to MP games only
python3 tools/analyze_sim.py *.jsonl --source mp
```

The script prints:
- Win rates by tactic
- Average combat survivor rate (attack efficiency)
- Average elimination turn by tactic
- Human vs AI win rates (for SP/MP logs)

---

## Architecture Notes

### GameLogger Class (`scripts/game_logger.gd`)

Shared by SP (`main.gd`), MP server (`game_session.gd`), and the simulator.

```gdscript
var logger := GameLogger.new()
logger.enabled = true
logger.log_level = GameLogger.LOG_FULL

logger.start_game(seed, "sim", player_infos, "medium", 35)
# ... during game:
logger.log_combat_stage(report_data, turn)
logger.log_fleet_sent(turn, player_id, is_ai, from, to, f, b, tgt_owner, tgt_f)
logger.log_eliminated(turn, player_id, by_player)
logger.end_turn(turn, game_node)
# ... at game end:
logger.finish_and_write(winner_id, turns, game_node, "path/to/file.jsonl")
```

### `GameSession.apply_ai_orders` (Architecture 2B)

Static method usable without a full GameSession instance:

```gdscript
# Used by simulation_runner.gd for each AI slot
var new_state := GameSession.apply_ai_orders(
    game, player_id, tactic, ai_state, reports, current_turn
)
```

### Enabling Logging at Runtime

| Mode | How to enable |
|------|--------------|
| SP | `./wrs -- --log-level=full` (or `result`/`summary`) |
| MP server | `./wrs_server -- --log-level=full` |
| Simulator | Always on (`--log-level=off` is treated as `full`) |
