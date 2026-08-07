#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Paktlebenslaeufe aus einem run_heuristic_diplomacy_ab.py-Lauf.

Wie lange halten die Pakte, die die Heuristik schliesst? Das ist die Kennzahl, an der #147, #149, #150
und #151 haengen — nicht die Siegrate.

⚠ Diese Auswertung war zweimal ein Wegwerf-Skript, und beim zweiten Mal habe ich die Zahlen des ersten
Laufs nicht mehr exakt nachrechnen koennen. Sie liegt jetzt fest, damit zwei Laeufe aus DEMSELBEN Code
verglichen werden.

Aufruf:  python3 tools/analyze_hdip_churn.py <lauf-verzeichnis> [<vergleichs-verzeichnis>]
         Ein Lauf-Verzeichnis enthaelt rot{0..3}-{diplo,none}/games.jsonl.
"""
import json, os, sys, statistics


def pacts_of(game):
    """(formed_turn, terminated_turn|None) je Paktpaar. Ein Paar kann mehrfach schliessen und brechen."""
    open_at = {}
    out = []
    for ev in (game.get("events") or []):
        # ⚠ The stream carries ONE type, `alliance_event`, and the actual event sits in `event`. A first
        # version matched on type == "alliance_formed" and reported 0 pacts across 800 games without
        # complaining — a zero that looks exactly like "the AI made no alliances".
        if ev.get("type") != "alliance_event":
            continue
        t = ev.get("event")
        if t not in ("formed", "terminate_initiated", "dissolved"):
            continue
        pair = tuple(sorted((int(ev.get("player_a", -1)), int(ev.get("player_b", -1)))))
        turn = int(ev.get("turn", 0))
        # ⚠ The pact ENDS, for this question, when the AI DECIDES to leave — `terminate_initiated`. The
        # dissolution follows a notice period, so measuring to `dissolved` adds a constant to every life
        # and makes "no pact died before turn 5" true by construction rather than by behaviour. The #150
        # run measured the decision (`to_term`), so this is also what makes the two comparable.
        if t == "formed":
            open_at[pair] = turn
        elif t == "terminate_initiated" and pair in open_at:
            out.append((open_at.pop(pair), turn))
        elif t == "dissolved" and pair in open_at:
            out.append((open_at.pop(pair), turn))   # ended without a notice (elimination, bloc rules)
    for pair, formed in open_at.items():
        out.append((formed, None))          # stand until the game ended
    return out


def max_bloc(game):
    """Groesster Block (zusammenhaengende Komponente aktiver Pakte), der im Spiel je zustande kam.

    Das ist die Kennzahl, fuer die die Beschwerde-Regel repariert wurde (#151): sie las "mit einem
    gescouteten Spieler verbuendet" als Feindschaft, was in einem Dreierblock immer auf das eigene
    Mitglied zutrifft — jeder Block ueber zwei haette sich in der Runde seiner Entstehung aufgeloest."""
    spans = []
    for formed, ended in pacts_of(game):
        spans.append((formed, ended if ended is not None else 10 ** 6))
    best = 0
    turns = sorted({t for sp in spans for t in sp if t < 10 ** 6} | {0})
    for t in turns:
        parent = {}
        def find(x):
            parent.setdefault(x, x)
            while parent[x] != x:
                parent[x] = parent[parent[x]]
                x = parent[x]
            return x
        active = 0
        for (a, b), (f, e) in zip([p for p in _pairs(game)], spans):
            if f <= t < e:
                ra, rb = find(a), find(b)
                if ra != rb:
                    parent[ra] = rb
                active += 1
        if active:
            sizes = {}
            for node in list(parent):
                r = find(node)
                sizes[r] = sizes.get(r, 0) + 1
            best = max(best, max(sizes.values()))
    return best


def _pairs(game):
    out = []
    open_at = {}
    for ev in (game.get("events") or []):
        if ev.get("type") != "alliance_event":
            continue
        t = ev.get("event")
        if t not in ("formed", "terminate_initiated", "dissolved"):
            continue
        pair = tuple(sorted((int(ev.get("player_a", -1)), int(ev.get("player_b", -1)))))
        if t == "formed":
            open_at[pair] = True
            out.append(pair)
        elif pair in open_at:
            del open_at[pair]
    return out


def read_arm(run_dir, arm):
    games = []
    for rot in range(4):
        p = os.path.join(run_dir, "rot%d-%s" % (rot, arm), "games.jsonl")
        if not os.path.exists(p):
            continue
        with open(p) as fh:
            for line in fh:
                line = line.strip()
                if line:
                    games.append(json.loads(line))
    return games


def stats(run_dir, arm):
    games = read_arm(run_dir, arm)
    lives, never = [], 0
    shared = timeouts = 0
    blocs = []
    for g in games:
        blocs.append(max_bloc(g))
        if g.get("winner_shared"):
            shared += 1
        if g.get("timed_out"):
            timeouts += 1
        for formed, dropped in pacts_of(g):
            if dropped is None:
                never += 1
            else:
                lives.append(max(0, dropped - formed))
    n = len(lives) + never
    return {
        "games": len(games), "pacts": n, "terminated": len(lives), "never_terminated": never,
        "median_life": (statistics.median(lives) if lives else float("nan")),
        "within_1": (sum(1 for x in lives if x <= 1) / n * 100.0) if n else 0.0,
        "before_5": (sum(1 for x in lives if x < 5) / n * 100.0) if n else 0.0,
        "never_pct": (never / n * 100.0) if n else 0.0,
        "shared_wins": shared, "timeouts": timeouts,
        "bloc3": sum(1 for b in blocs if b >= 3),
        "bloc4": sum(1 for b in blocs if b >= 4),
    }


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    runs = [(os.path.basename(d.rstrip("/")), d) for d in sys.argv[1:]]
    rows = [("Kennzahl (Diplo-Arm)",)+tuple(n for n, _ in runs)]
    data = [stats(d, "diplo") for _, d in runs]
    ctrl = [stats(d, "none") for _, d in runs]
    def row(label, key, fmt="%s"):
        rows.append((label,) + tuple(fmt % s[key] for s in data))
    row("Spiele", "games")
    row("Pakte geschlossen", "pacts")
    row("Kuendigungen", "terminated")
    row("Median Runden bis Kuendigung", "median_life", "%.0f")
    row("binnen 1 Runde gekuendigt", "within_1", "%.0f %%")
    row("vor der 5-Runden-Schwelle", "before_5", "%.0f %%")
    row("nie gekuendigt", "never_pct", "%.0f %%")
    row("geteilte Siege", "shared_wins")
    row("Zeitablaeufe", "timeouts")
    row("Spiele mit einem Dreierblock", "bloc3")
    row("Spiele mit einem Viererblock", "bloc4")
    w = [max(len(str(r[i])) for r in rows) for i in range(len(rows[0]))]
    for i, r in enumerate(rows):
        print("  ".join(str(c).ljust(w[j]) for j, c in enumerate(r)))
        if i == 0:
            print("  ".join("-" * x for x in w))
    print()
    print("Kontrollarm OHNE Diplomatie (muss zwischen den Laeufen unveraendert sein):")
    for (n, _), c in zip(runs, ctrl):
        print("  %-24s Zeitablaeufe %4d, Pakte %d" % (n, c["timeouts"], c["pacts"]))


if __name__ == "__main__":
    main()
