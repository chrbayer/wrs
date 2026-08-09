#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""#152/#154 — wo bricht die Aufnahme ab? Trichter je Verhandlung, getrennt nach frischem Paar und
Blockbeitritt, und seit #154 mit dem AUSGANG jeder Verhandlung statt eines Sammelpostens
"spurlos verschwunden" (der 87 % der Faelle verschluckte)."""
import json, glob, collections, sys

base = sys.argv[1]
fresh = collections.Counter()
join = collections.Counter()
lifetimes = collections.defaultdict(list)

# Beide Layouts: der A/B-Treiber legt rot{N}-diplo/ an, ein direkter Sondenlauf r{N}/.
files = sorted(glob.glob(base + "/rot*-diplo/games.jsonl")) or sorted(glob.glob(base + "/*/games.jsonl"))
if not files:
    sys.exit("keine games.jsonl unter " + base)
for f in files:
    for line in open(f):
        g = json.loads(line)
        active = set()                       # aktive Pakte als frozenset({a,b})
        pending = {}                         # pair -> (turn, kind)
        for ev in (g.get("events") or []):
            if ev.get("type") != "alliance_event":
                continue
            e = ev.get("event")
            a, b = int(ev.get("player_a", -1)), int(ev.get("player_b", -1))
            pair = frozenset((a, b))
            turn = int(ev.get("turn", 0))
            if e in ("negotiation_expired", "negotiation_obsolete", "negotiation_dropped",
                     "cancelled", "formation_failed"):
                pair = frozenset((a, b))
                if pair in pending:
                    _t0, kind = pending.pop(pair)
                    (join if kind == "join" else fresh)["out:" + e] += 1
                continue
            if e == "negotiation_started":
                bound = set()
                for p in active:
                    bound |= p
                kind = "join" if (a in bound) != (b in bound) else ("merge" if (a in bound and b in bound) else "fresh")
                (join if kind == "join" else fresh)["started"] += 1
                if kind == "merge":
                    continue
                pending[pair] = (turn, kind)
            elif e == "formed":
                active.add(pair)
                if pair in pending:
                    t0, kind = pending.pop(pair)
                    (join if kind == "join" else fresh)["formed"] += 1
                    lifetimes[kind].append(turn - t0)
                else:
                    fresh["formed_without_start"] += 1
            elif e == "negotiation_blocked":
                bound = set()
                for p in active:
                    bound |= p
                kind = "join" if (a in bound) != (b in bound) else "fresh"
                (join if kind == "join" else fresh)["blocked:" + str(ev.get("reason", ""))] += 1
            elif e == "dissolved":
                active.discard(pair)

for name, c in (("FRISCHES PAAR", fresh), ("BLOCKBEITRITT", join)):
    st, fo = c["started"], c["formed"]
    print("== %s ==" % name)
    print("  Verhandlungen begonnen : %6d" % st)
    print("  davon zum Pakt geführt : %6d  (%.1f %%)" % (fo, 100.0 * fo / st if st else 0))
    # ⚠ Seit #154 gibt es keinen Sammelposten mehr: jede Verhandlung endet mit einem Ereignis. Was hier
    # bleibt, sind die beim Spielende noch OFFENEN — alles andere ist unten benannt.
    accounted = fo + sum(v for k, v in c.items() if k.startswith("out:"))
    print("  beim Spielende offen   : %6d" % max(0, st - accounted))
    for k, v in sorted(c.items()):
        if k.startswith("blocked") or k.startswith("out:"):
            print("  %-26s %6d" % (k, v))
    if lifetimes.get("join" if name.startswith("BLOCK") else "fresh"):
        L = lifetimes["join" if name.startswith("BLOCK") else "fresh"]
        print("  Runden Verhandlung→Pakt: median %.0f" % sorted(L)[len(L) // 2])
    print()
