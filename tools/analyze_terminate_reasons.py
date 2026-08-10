#!/usr/bin/env python3
"""ToDo #159 — WELCHER Grund traegt die Kuendigungen, und bei welchem Paktalter.

Seit #159 fuehrt `terminate_initiated` den Grund-Token aus `AiController._terminate_reason`
(`outgrows_me`, `fenced_me_in`, `allied_with_my_attacker`, `endgame_deadlock`, `endgame_betray`),
"human" fuer eine menschliche Kuendigung und "" fuer die LLM-Seite, deren Begruendung Prosa ist
und im Entscheidungslog steht.

Das Alter kommt aus dem `formed`-Ereignis desselben `alliance_id` IM SELBEN SPIEL.

  ⚠ Alliance-Ids sind pro Spiel vergeben (`al_0` existiert in jedem), also NIE ueber Spiele hinweg
    zusammenfassen — genau der Fehler, der bei #154 "28 verschiedene Verhandlungen" erzeugt hat.

Aufruf:  python3 tools/analyze_terminate_reasons.py <run-dir> [<run-dir> ...]
         Ein Lauf-Verzeichnis enthaelt rot{0..3}-{diplo,none}/games.jsonl oder direkt games.jsonl.
"""
import json
import os
import sys
import collections

BUCKETS = [(0, 0, "0 (dieselbe Runde)"), (1, 1, "1"), (2, 4, "2-4"),
           (5, 9, "5-9"), (10, 10 ** 9, "10+")]


def bucket(age):
    for lo, hi, name in BUCKETS:
        if lo <= age <= hi:
            return name
    return "?"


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
    by_reason = collections.Counter()
    by_reason_bucket = collections.defaultdict(collections.Counter)
    no_formed = 0
    games = 0
    for path in game_files(run_dir):
        for line in open(path):
            line = line.strip()
            if not line:
                continue
            g = json.loads(line)
            games += 1
            formed = {}
            for e in g.get("events", []):
                if e.get("type") != "alliance_event":
                    continue
                if e.get("event") == "formed":
                    formed[e.get("alliance_id", "")] = int(e.get("turn", 0))
                elif e.get("event") == "terminate_initiated":
                    reason = e.get("reason", "") or "<leer>"
                    by_reason[reason] += 1
                    aid = e.get("alliance_id", "")
                    if aid in formed:
                        age = int(e.get("turn", 0)) - formed[aid]
                        by_reason_bucket[reason][bucket(age)] += 1
                    else:
                        # Pakt aus einem Spielstand oder vor Logbeginn — nicht datierbar.
                        no_formed += 1
    return games, by_reason, by_reason_bucket, no_formed


def report(run_dir):
    games, by_reason, by_bucket, no_formed = analyse(run_dir)
    total = sum(by_reason.values())
    print("=== %s ===" % run_dir)
    print("Spiele %d, Kuendigungen %d%s" % (
        games, total, (", davon %d ohne datierbaren Vertragsschluss" % no_formed) if no_formed else ""))
    if total == 0:
        print("  (keine)")
        return
    print()
    names = [b[2] for b in BUCKETS]
    head = "%-26s %7s  " % ("Grund", "gesamt") + "  ".join("%>9s".replace(">", "") % n for n in names)
    print(head)
    print("-" * len(head))
    for reason, n in by_reason.most_common():
        row = "%-26s %6d %2d%%  " % (reason, n, round(100.0 * n / total))
        cells = []
        for nm in names:
            c = by_bucket[reason][nm]
            cells.append("%9s" % (("%d" % c) if c else "."))
        print(row + "  ".join(cells))
    print()
    early = sum(by_bucket[r][BUCKETS[0][2]] + by_bucket[r][BUCKETS[1][2]] for r in by_reason)
    print("Innerhalb einer Runde gekuendigt: %d von %d (%.0f %%)" % (
        early, total, 100.0 * early / total))
    for reason, n in by_reason.most_common(3):
        e = by_bucket[reason][BUCKETS[0][2]] + by_bucket[reason][BUCKETS[1][2]]
        if n:
            print("  davon %-24s %5d (%.0f %% aller Sofortkuendigungen)" % (
                reason, e, 100.0 * e / early if early else 0.0))


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(2)
    for d in sys.argv[1:]:
        report(d)
        print()
