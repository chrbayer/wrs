#!/usr/bin/env python3
"""ToDo #166 — schliesst DASSELBE PAAR den Pakt wieder, den es gerade verlassen hat?

Ein Bündnis, das ohne Änderung der äusseren Umstände sofort wieder zustande kommt, ist kein
Entschluss, sondern ein Zyklus: Ausgangs- und WIEDEREINTRITTSbedingung widersprechen sich dann.

Gemessen wird die Lücke zwischen `dissolved` (nicht `terminate_initiated` — dazwischen liegt die
Kündigungsfrist, in der ohnehin nichts geht) und dem nächsten `formed` DESSELBEN Paares im
SELBEN Spiel. Ein Gipfel bei genau `ALLIANCE_COOLDOWN_TURNS` bedeutet: es wird wieder
geschlossen, sobald es erlaubt ist — die Sperrfrist ist dann das Einzige, was den Zyklus bremst,
und nicht die Regel.

  ⚠ Paare pro Spiel, niemals über Spiele hinweg zusammenfassen — `al_0` existiert in jedem Spiel
    (der Fehler, der bei #154 "28 verschiedene Verhandlungen" erzeugte).

Aufruf:  python3 tools/analyze_pact_cycles.py <run-dir> [<run-dir> ...]
"""
import json
import os
import sys
import collections

COOLDOWN = 10  # ShipTypes.ALLIANCE_COOLDOWN_TURNS


def game_files(run_dir):
    direct = os.path.join(run_dir, "games.jsonl")
    if os.path.exists(direct):
        yield direct
        return
    for rot in range(4):
        for arm in ("diplo", "none"):
            p = os.path.join(run_dir, "rot%d-%s" % (rot, arm), "games.jsonl")
            if os.path.exists(p):
                yield p


def analyse(run_dir):
    formed = 0
    refor = 0
    gaps = collections.Counter()
    reasons = collections.Counter()
    for path in game_files(run_dir):
        for line in open(path):
            line = line.strip()
            if not line:
                continue
            g = json.loads(line)
            # pair -> (turn of last dissolution, reason of the termination that led to it)
            last_end = {}
            pending = {}
            for e in g.get("events", []):
                if e.get("type") != "alliance_event":
                    continue
                a, b = int(e.get("player_a", -1)), int(e.get("player_b", -1))
                if a < 0 or b < 0:
                    continue
                key = (min(a, b), max(a, b))
                ev = e.get("event", "")
                turn = int(e.get("turn", 0))
                if ev == "formed":
                    formed += 1
                    if key in last_end:
                        refor += 1
                        gaps[turn - last_end[key][0]] += 1
                        reasons[last_end[key][1] or "<leer>"] += 1
                        del last_end[key]
                elif ev == "terminate_initiated":
                    pending[key] = e.get("reason", "")
                elif ev == "dissolved":
                    last_end[key] = (turn, pending.pop(key, ""))
    return formed, refor, gaps, reasons


def report(run_dir):
    formed, refor, gaps, reasons = analyse(run_dir)
    print("=== %s ===" % run_dir)
    print("Pakte geschlossen              %d" % formed)
    print("davon WIEDER mit demselben Paar %d (%.1f %%)" % (
        refor, 100.0 * refor / formed if formed else 0.0))
    if not refor:
        print("  keine Wiederholungen — Ausgang und Wiedereintritt widersprechen sich nicht")
        return
    print()
    print("Runden zwischen Auflösung und Neuabschluss (Sperrfrist = %d):" % COOLDOWN)
    at_cd = 0
    for gap in sorted(gaps):
        mark = "  <-- sofort nach Ablauf der Sperrfrist" if gap <= 1 else ""
        if gap <= 1:
            at_cd += gaps[gap]
        print("  %3d  %4d %s%s" % (gap, gaps[gap], "#" * min(50, gaps[gap]), mark))
    print()
    print("innerhalb einer Runde nach der Auflösung neu geschlossen: %d von %d (%.0f %%)" % (
        at_cd, refor, 100.0 * at_cd / refor))
    print()
    print("Grund der vorangegangenen Kündigung:")
    for r, n in reasons.most_common():
        print("  %-26s %4d" % (r, n))


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(2)
    for d in sys.argv[1:]:
        report(d)
        print()
