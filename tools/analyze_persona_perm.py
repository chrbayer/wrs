#!/usr/bin/env python3
"""Confound-free persona analysis for a position-balanced LLM permutation run (FUT-37).

Reads <run_dir>/manifest.json (a list of {perm, slot_persona[N], ...}) and each permutation's
games.jsonl, maps game slots -> personas, and reports wins / territory-share / elimination per persona.
Because every persona appears equally often in every start slot, start-position (and adjacency) is fully
controlled, so differences reflect the persona itself, not where it started.

Usage:
    # extract the archived data next to the manifest first:
    tar xzf games.tar.gz            # creates perm00/games.jsonl ...
    python3 tools/analyze_persona_perm.py docs/sim-runs/perm24-dom75-persona

Territory-share (mean fraction of all systems held over the game, and over the last 10 turns) is a far
better signal than binary wins at small n. Metric notes: game record has winner, elimination_turns[],
per_turn[].systems[].
"""
import json, statistics, sys, os


def main(run_dir: str) -> None:
    manifest = json.load(open(os.path.join(run_dir, "manifest.json")))
    personas = sorted({p for m in manifest for p in m["slot_persona"]})
    wins = {p: 0 for p in personas}
    elim = {p: 0 for p in personas}
    elim_turn = {p: [] for p in personas}
    share = {p: [] for p in personas}      # per-game mean territory share
    share_end = {p: [] for p in personas}  # mean over the last 10 turns
    n = 0
    for m in manifest:
        sp = m["slot_persona"]
        gp = os.path.join(run_dir, "perm%02d" % m["perm"], "games.jsonl")
        if not os.path.exists(gp) and m.get("out"):
            gp = os.path.join(m["out"], "games.jsonl")
        if not os.path.exists(gp):
            continue
        g = json.loads(open(gp).readline())
        n += 1
        w = g.get("winner", -1)
        if 0 <= w < len(sp):
            wins[sp[w]] += 1
        for slot, et in enumerate(g.get("elimination_turns", [])):
            if et >= 0:
                elim[sp[slot]] += 1
                elim_turn[sp[slot]].append(et)
        allshare = {slot: [] for slot in range(len(sp))}
        for t in g.get("per_turn", []):
            sysc = t.get("systems", [])
            tot = sum(sysc)
            if tot <= 0:
                continue
            for slot in range(len(sp)):
                allshare[slot].append(sysc[slot] / tot)
        for slot in range(len(sp)):
            if allshare[slot]:
                share[sp[slot]].append(statistics.mean(allshare[slot]))
                share_end[sp[slot]].append(statistics.mean(allshare[slot][-10:]))

    print("n = %d games (each persona balanced across all start slots)\n" % n)
    print("%-12s%5s%7s%8s%10s%6s%8s" % ("persona", "wins", "win%", "terr%", "terr%end", "elim", "elimT"))
    for p in sorted(personas, key=lambda x: -wins[x]):
        ts = statistics.mean(share[p]) * 100 if share[p] else 0.0
        tse = statistics.mean(share_end[p]) * 100 if share_end[p] else 0.0
        et = statistics.mean(elim_turn[p]) if elim_turn[p] else float("nan")
        print("%-12s%5d%6.1f%%%7.1f%%%9.1f%%%6d%8.1f" % (p, wins[p], 100 * wins[p] / n, ts, tse, elim[p], et))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
