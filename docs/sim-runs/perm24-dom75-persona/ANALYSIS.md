# LLM Persona — confound-free permutation run (FUT-37)

**Run:** 24 permutations of the 4 personas `[warlord, merchant, warden, opportunist]` over the 4 start
slots, seed 42, small map, victory **dom75**, turn cap 120. Each persona appears **6× in every start
slot**, so start position (and adjacency) is fully controlled *within this map* — differences reflect the
*persona*, not the start slot. One game per permutation; **0 timeouts** (every game decisive). Run on the
**fair map generator** (post `universe_generator._select_player_starts` rewrite, commit `ec03dd7`), and with
the binary built **before** the diplomacy work (FUT-37 §25/26) — so this is the persona baseline **without**
LLM diplomacy/chat/ship-trade. **Single map (one seed).**

## Result

| persona | wins | win% | terr% (mean) | terr% (last 10 turns) | elim | mean elim turn |
|---|---|---|---|---|---|---|
| **merchant** | 9 | 37.5% | 27.1% | **30.9%** | 11 | 49 |
| **opportunist** | 7 | 29.2% | 28.4% | 29.7% | 10 | 54 |
| **warden** | 6 | 25.0% | 28.1% | 27.4% | 12 | **62** |
| **warlord** | 2 | **8.3%** | **16.4%** | **11.9%** | **14** | **40** |

Territory-share = mean fraction of all systems a persona holds, averaged over the game; a far better
signal than binary wins at n=24. It confirms the same ranking clearly.

## Interpretation

- **On this map, warlord is clearly the weakest persona** — ~8% wins, ~16% territory, eliminated most often
  (14/24) and earliest (turn ~40); the ranking is stable across all 4 start slots (that is what the 24
  permutations buy). merchant / opportunist / warden are comparable (~25–37% wins, ~27–28% territory).
- **⚠ But the persona ranking is MAP-DEPENDENT — no universal ranking yet.** A prior Latin-square run
  (2026-07-08, also "seed 42") found the **opposite**: warlord *strongest* (34% territory), opportunist
  weakest. The difference is the **map-generation change** in between: that run used the OLD (unfair)
  `_select_player_starts` (where slot 3 was nearly dead), this one the NEW fair generator — so "seed 42" is a
  different map. This run is the better-controlled of the two (fair map + full 24-perm slot balancing), but it
  is still **one map**, and the ranking flipped when the map changed.
- **Takeaway:** persona effects are real and slot-robust *within a map*, but the map geometry dominates which
  persona comes out on top. A map-independent ranking needs **multiple seeds, each slot-balanced** — the
  natural next run. (Pure aggression being fragile is consistent with `FUT-43-BALANCED-RUSH-PLANUNG.md`, but
  do not over-read a single map.)

## Reproduce the analysis

```bash
cd docs/sim-runs/perm24-dom75-persona
tar xzf games.tar.gz                       # -> perm00/games.jsonl ... perm23/games.jsonl
python3 ../../../tools/analyze_persona_perm.py .
```

`manifest.json` holds the slot→persona mapping per permutation; `games.tar.gz` holds the 24 per-game
records (`per_turn` snapshots, `elimination_turns`, `winner`, `turns`, and **`seed`=42 / `map_size`** per
game). Raw data is ~6.8 MB uncompressed. Full provenance (seed, victory, cap, personas, binary, LLM,
per-perm CLI) is in **`run_config.json`**.

**Reproducibility caveat:** seed 42 fixes the map + engine RNG, so the *setup* reproduces — but the *games*
do NOT, because LLM decisions are sampled at temperature (Stage-1 0.7 / Stage-2 0.3). Re-running seed 42
yields different trajectories. The archived `games.jsonl` is the reproducible artefact for the analysis.

**Next:** a diplomacy-enabled run (post FUT-37 §25/26) may shift this — warlord could demand tribute,
merchant could ally — so re-running with the current binary is the natural follow-up.
