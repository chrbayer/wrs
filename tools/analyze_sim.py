#!/usr/bin/env python3
"""
FUT-32 — WRS Game Log Analyser
Reads JSONL game logs produced by the simulator or SP/MP game logger and
prints aggregated statistics.

Usage:
    python3 analyze_sim.py games.jsonl [games2.jsonl ...]
    python3 analyze_sim.py results_dir/games.jsonl --summary results_dir/summary.json
    python3 analyze_sim.py *.jsonl --filter is_ai=true
"""

import sys
import json
import argparse
import math
from collections import defaultdict
from pathlib import Path


def load_games(paths: list[str]) -> list[dict]:
    games = []
    for path in paths:
        with open(path) as f:
            for line in f:
                line = line.strip()
                if line:
                    try:
                        games.append(json.loads(line))
                    except json.JSONDecodeError as e:
                        print(f"WARN: bad line in {path}: {e}", file=sys.stderr)
    return games


def tactic_of(player: dict) -> str:
    return player.get("tactic") or ("Human" if not player.get("is_ai") else "AI")


def analyse(games: list[dict]) -> None:
    if not games:
        print("No games loaded.")
        return

    total = len(games)
    print(f"=== {total} games ===\n")

    sources = defaultdict(int)
    for g in games:
        sources[g.get("source", "?")] += 1
    print("Sources:", dict(sources))

    # Win rates by tactic
    wins: dict[str, int] = defaultdict(int)
    played: dict[str, int] = defaultdict(int)
    turns_list: list[int] = []
    timed_out = 0

    for g in games:
        players = g.get("players", [])
        winner_id = g.get("winner", -1)
        turns_list.append(g.get("turns", 0))
        if g.get("timed_out"):
            timed_out += 1
        for p in players:
            t = tactic_of(p)
            played[t] += 1
            if p["id"] == winner_id:
                wins[t] += 1

    avg_turns = sum(turns_list) / len(turns_list) if turns_list else 0
    print(f"Avg turns: {avg_turns:.1f}   Timed out: {timed_out}/{total}\n")

    print(f"{'Tactic':<14} {'Played':>7} {'Wins':>6} {'Win%':>7}")
    print("-" * 36)
    for tactic in sorted(played):
        n = played[tactic]
        w = wins.get(tactic, 0)
        print(f"{tactic:<14} {n:>7} {w:>6} {100*w/n:>6.1f}%")

    # Combat efficiency by tactic
    print("\n--- Combat efficiency (attacker fleet survival rate) ---")
    atk_remaining: dict[str, list] = defaultdict(list)
    for g in games:
        players = g.get("players", [])
        pid_to_tactic = {p["id"]: tactic_of(p) for p in players}
        for ev in g.get("events", []):
            if ev.get("type") == "combat":
                atk = ev.get("attacker", -1)
                atk_f = ev.get("atk_fighters", 0) + ev.get("atk_bombers", 0)
                rem = ev.get("atk_remaining", 0)
                if atk_f > 0 and atk in pid_to_tactic:
                    atk_remaining[pid_to_tactic[atk]].append(rem / atk_f)

    print(f"{'Tactic':<14} {'Engagements':>12} {'Avg survivor%':>14}")
    print("-" * 42)
    for tactic in sorted(atk_remaining):
        vals = atk_remaining[tactic]
        avg = 100 * sum(vals) / len(vals)
        print(f"{tactic:<14} {len(vals):>12} {avg:>13.1f}%")

    # Elimination analysis
    print("\n--- Avg elimination turn by tactic (-1 = survived) ---")
    elim_turns: dict[str, list] = defaultdict(list)
    for g in games:
        players = g.get("players", [])
        pid_to_tactic = {p["id"]: tactic_of(p) for p in players}
        et = g.get("elimination_turns", [])
        for pid, turn in enumerate(et):
            if turn >= 0 and pid in pid_to_tactic:
                elim_turns[pid_to_tactic[pid]].append(turn)

    print(f"{'Tactic':<14} {'Eliminated':>11} {'Avg turn':>10}")
    print("-" * 36)
    for tactic in sorted(elim_turns):
        vals = elim_turns[tactic]
        avg = sum(vals) / len(vals)
        print(f"{tactic:<14} {len(vals):>11} {avg:>9.1f}")

    # FUT-42: raid activity
    raid_total = 0
    raid_games = 0
    raid_by_tactic: dict[str, int] = defaultdict(int)
    raid_bat = 0
    raid_prod = 0
    for g in games:
        pid_to_tactic = {p["id"]: tactic_of(p) for p in g.get("players", [])}
        n_here = 0
        for ev in g.get("events", []):
            if ev.get("type") == "raid_attack":
                raid_total += 1
                n_here += 1
                raid_bat += ev.get("batteries_destroyed", 0)
                raid_prod += ev.get("production_damage", 0)
                t = pid_to_tactic.get(ev.get("attacker_id", -1))
                if t:
                    raid_by_tactic[t] += 1
        if n_here:
            raid_games += 1
    print("\n--- Raids (FUT-42) ---")
    print(f"Total raids: {raid_total}  ({raid_total/total:.2f}/game, in {raid_games}/{total} games)")
    if raid_total:
        print(f"  batteries sniped: {raid_bat}   production damage dealt: {raid_prod}")
        for t in sorted(raid_by_tactic):
            print(f"  {t:<12} {raid_by_tactic[t]} raids")

    # FUT-19/20/40: station & shield activity (AI tool usage)
    st_placed = 0
    st_destroyed = 0
    sh_cross = 0
    sh_break = 0
    st_by_tactic: dict[str, int] = defaultdict(int)
    games_with_station = 0
    games_with_shield = 0
    for g in games:
        pid_to_tactic = {p["id"]: tactic_of(p) for p in g.get("players", [])}
        st_here = 0
        sh_here = 0
        for ev in g.get("events", []):
            et = ev.get("type")
            if et == "station_placed":
                st_placed += 1
                st_here += 1
                t = pid_to_tactic.get(ev.get("player", -1))
                if t:
                    st_by_tactic[t] += 1
            elif et == "station_destroyed":
                st_destroyed += 1
            elif et == "shield_crossing":
                sh_cross += 1
                sh_here += 1
            elif et == "shield_break":
                sh_break += 1
        if st_here:
            games_with_station += 1
        if sh_here:
            games_with_shield += 1
    print("\n--- Stations & Shields (FUT-19/20/40) ---")
    print(f"Stations placed: {st_placed}  ({st_placed/total:.2f}/game, in "
          f"{games_with_station}/{total} games)   destroyed: {st_destroyed}")
    if st_by_tactic:
        for t in sorted(st_by_tactic):
            print(f"  {t:<12} {st_by_tactic[t]} placed")
    print(f"Shield crossings: {sh_cross}  ({sh_cross/total:.2f}/game, in "
          f"{games_with_shield}/{total} games)   breaks: {sh_break}")

    # Human vs AI win rates (if mixed games)
    human_wins = 0
    human_games = 0
    for g in games:
        players = g.get("players", [])
        has_human = any(not p.get("is_ai", True) for p in players)
        if has_human:
            human_games += 1
            winner_id = g.get("winner", -1)
            for p in players:
                if p["id"] == winner_id and not p.get("is_ai", True):
                    human_wins += 1
    if human_games:
        print(f"\n--- Human vs AI: {human_wins}/{human_games} human wins "
              f"({100*human_wins/human_games:.1f}%) ---")


def main():
    ap = argparse.ArgumentParser(description="Analyse WRS game logs")
    ap.add_argument("files", nargs="+", help="JSONL log file(s)")
    ap.add_argument("--source", help="Filter by source: sim|sp|mp")
    args = ap.parse_args()

    games = load_games(args.files)
    if args.source:
        games = [g for g in games if g.get("source") == args.source]
        print(f"Filtered to source={args.source}: {len(games)} games")

    analyse(games)


if __name__ == "__main__":
    main()
