#!/usr/bin/env python3
"""ToDo #15 — does the OBJECTIVE line (conquest vs dom60) change LLM behaviour?

Reads the paired run produced by run_objective_ab.py. Every metric is PER DECISION (or per player-turn),
never a win rate: with 4 players on one map, the outcome is start-position dominated (docs/sim-runs
seed-7 ANALYSIS), while each game yields ~150 decisions.

Pairing: both arms share seed AND persona->slot assignment, so the start-slot confound cancels inside a
pair; the 4 cyclic rotations spread each persona over all 4 slots for the per-persona rows.
"""
import json, os, sys, collections, statistics

BASE = sys.argv[1] if len(sys.argv) > 1 else \
    "/tmp/claude-1000/-home-chrbayer-wrs/5b96bf16-1e2f-4c39-88e8-f40f7157e680/scratchpad/obj-ab"
manifest = json.load(open(BASE + "/manifest.json"))

rows = []           # one per decision
games = []          # one per game
for m in manifest:
    # Two layouts: the live run (absolute scratch paths) and the ARCHIVED one under docs/sim-runs,
    # where every game is a <tag>/ directory next to the manifest. Archive wins when present, so the
    # analysis stays reproducible after the scratch directory is gone.
    tag = m.get("tag", "s%s-%s" % (m.get("seed"), m.get("arm")))
    arch = os.path.join(BASE, tag)
    ev = os.path.join(arch, "llm_eval.jsonl")
    if not os.path.exists(ev) and m.get("xdg"):
        ev = os.path.join(m["xdg"], "godot/app_userdata/Weltraumschlacht/llm_eval.jsonl")
    if os.path.exists(ev):
        for line in open(ev):
            line = line.strip()
            if not line:
                continue
            try:
                d = json.loads(line)
            except Exception:
                continue
            d["_arm"] = m["arm"]
            d["_seed"] = m["seed"]
            rows.append(d)
    gj = os.path.join(arch, "games.jsonl")
    if not os.path.exists(gj) and m.get("out"):
        gj = os.path.join(m["out"], "games.jsonl")
    if os.path.exists(gj):
        for line in open(gj):
            g = json.loads(line)
            g["_arm"] = m["arm"]
            g["_seed"] = m["seed"]
            g["_slot_persona"] = m["slot_persona"]
            games.append(g)

pairs = sorted({(m["seed"]) for m in manifest if
                sum(1 for x in manifest if x["seed"] == m["seed"]) == 2})
print("Spiele: %d   Entscheidungen: %d   vollstaendige Paare (Seeds): %s\n" % (len(games), len(rows), pairs))

ARMS = ["conquest", "dom60"]


def sel(arm, seeds=None):
    return [r for r in rows if r["_arm"] == arm and (seeds is None or r["_seed"] in seeds)]


def acc(r, c):
    return (r.get("orders", {}).get("accepted") or {}).get(c, 0)


print("== Spielausgang (Kontext, NICHT die Metrik) ==")
for g in sorted(games, key=lambda g: (g["_seed"], g["_arm"])):
    elim = sum(1 for e in g.get("elimination_turns", []) if e >= 0)
    print("  seed %d %-9s turns=%-4d winner=%-3s eliminiert=%d" %
          (g["_seed"], g["_arm"], g.get("turns", -1), str(g.get("winner", -1)), elim))

print("\n== 1. Diplomatie pro Spieler-Zug (der Kern von #15) ==")
print("%-10s%8s%10s%10s%10s%10s" % ("arm", "n", "negotiate", "approve", "terminate", "spricht%"))
for arm in ARMS:
    rs = sel(arm, pairs)
    if not rs:
        continue
    c = collections.Counter()
    for r in rs:
        for a in (r.get("diplomacy") or []):
            c[a.get("type", "?")] += 1
    chat = sum(1 for r in rs if r.get("chat"))
    print("%-10s%8d%10.3f%10.3f%10.3f%10.1f" % (arm, len(rs), c["negotiate"] / len(rs),
          c["approve"] / len(rs), c["terminate"] / len(rs), 100.0 * chat / len(rs)))

print("\n== 2. Verrat (terminate) nach Persona x Objective ==")
print("%-13s%12s%12s%12s%12s" % ("persona", "conq n", "conq term/Zug", "dom60 n", "dom60 term/Zug"))
for p in sorted({r.get("persona") for r in rows}):
    line = [p]
    for arm in ARMS:
        rs = [r for r in sel(arm, pairs) if r.get("persona") == p]
        t = sum(1 for r in rs for a in (r.get("diplomacy") or []) if a.get("type") == "terminate")
        line += ["%d" % len(rs), "%.4f" % (t / len(rs)) if rs else "-"]
    print("%-13s%12s%12s%12s%12s" % tuple(line))

print("\n== 3. Zielwahl ==")
print("%-10s%8s%14s%14s%14s%12s" % ("arm", "n", "target gesetzt%", "Zielwechsel%", "attacks/Zug", "expand/Zug"))
for arm in ARMS:
    rs = sel(arm, pairs)
    if not rs:
        continue
    tgt = 100.0 * sum(1 for r in rs if (r.get("doctrine") or {}).get("primary_target_owner", -1) != -1) / len(rs)
    # target switches: consecutive decisions of the same player in the same game
    seq = collections.defaultdict(list)
    for r in sorted(rs, key=lambda r: (r["_seed"], r["player"], r["turn"])):
        seq[(r["_seed"], r["player"])].append((r.get("doctrine") or {}).get("primary_target_owner", -1))
    sw = tot = 0
    for v in seq.values():
        for a, b in zip(v, v[1:]):
            tot += 1
            if a != b:
                sw += 1
    print("%-10s%8d%14.1f%14.1f%14.2f%12.2f" % (arm, len(rs), tgt, 100.0 * sw / max(1, tot),
          statistics.mean([acc(r, "attacks") for r in rs]), statistics.mean([acc(r, "expansions") for r in rs])))

print("\n== 4. Doktrin-Mix (posture) ==")
for arm in ARMS:
    rs = sel(arm, pairs)
    if not rs:
        continue
    pm = collections.Counter((r.get("doctrine") or {}).get("posture", "?") for r in rs)
    print("  %-9s %s" % (arm, "  ".join("%s %.0f%%" % (k, 100.0 * v / len(rs)) for k, v in pm.most_common())))

print("\n== 5. Gepaart je Seed (haelt die Startposition fest) ==")
print("%-6s%12s%12s%12s%12s%12s%12s" % ("seed", "conq att", "dom60 att", "conq neg", "dom60 neg", "conq trm", "dom60 trm"))
for s in pairs:
    line = [s]
    for metric in ("att", "neg", "trm"):
        for arm in ARMS:
            rs = sel(arm, [s])
            if not rs:
                line.append("-")
                continue
            if metric == "att":
                line.append("%.2f" % statistics.mean([acc(r, "attacks") for r in rs]))
            else:
                t = "negotiate" if metric == "neg" else "terminate"
                line.append("%.3f" % (sum(1 for r in rs for a in (r.get("diplomacy") or []) if a.get("type") == t) / len(rs)))
    print("%-6s%12s%12s%12s%12s%12s%12s" % (line[0], line[1], line[2], line[3], line[4], line[5], line[6]))

print("\n== 6. Persona-Verhalten, SLOT-ROTIERT (ToDo #12) ==")
print("Die Rotationen setzen jede Persona in verschiedene Start-Slots, deshalb ist dieser Block")
print("nicht startpositions-konfundiert — anders als eine Auswertung ueber den gepoolten llm_eval.jsonl,")
print("in dem jede Persona faktisch auf EINEM festen Slot sitzt.")
byp = collections.defaultdict(list)
for r in rows:
    byp[r.get("persona", "?")].append(r)
print("%-13s%7s%12s%28s%10s%10s" % ("persona", "n", "Slots", "posture-Mix", "att/Zug", "diplo%"))
for p in sorted(byp):
    rs = byp[p]
    slots = sorted({r["player"] for r in rs})
    pm = collections.Counter((r.get("doctrine") or {}).get("posture", "?") for r in rs)
    top = "  ".join("%s %.0f%%" % (k[:3], 100.0 * v / len(rs)) for k, v in pm.most_common(4))
    print("%-13s%7d%12s%28s%10.2f%10.1f" % (p, len(rs), ",".join("p%d" % s for s in slots), top,
          statistics.mean([acc(r, "attacks") for r in rs]),
          100.0 * sum(1 for r in rs if r.get("diplomacy")) / len(rs)))

print("\n== 7. Latenz + Legalitaet (Arm A Baseline fuer #17) ==")
for arm in ARMS:
    rs = sel(arm, pairs)
    if not rs:
        continue
    s1 = [r["stage1_ms"] for r in rs if "stage1_ms" in r]
    s2 = [r["stage2_ms"] for r in rs if "stage2_ms" in r]
    prop = sum(sum((r.get("orders", {}).get("proposed") or {}).values()) for r in rs)
    drop = sum(sum((r.get("orders", {}).get("dropped") or {}).values()) for r in rs)
    fb = sum(1 for r in rs if r.get("fallback"))
    print("  %-9s stage1 %5.0f ms  stage2 %5.0f ms  gesamt %6.0f ms  Ausschuss %.1f%%  fallback %.1f%%" % (
        arm, statistics.median(s1), statistics.median(s2), statistics.median(s1) + statistics.median(s2),
        100.0 * drop / max(1, prop), 100.0 * fb / len(rs)))
