#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Auswertung zu run_persona_divergence.py — wirkt die Persona auf die Buendniswahl?

    python3 tools/analyze_persona_divergence.py <arm-verzeichnis>

Die Tabelle steht **je SLOT**, nicht je Persona: derselbe Startplatz, viermal mit anderem Charakter.
Wandert die Wahl mit der Persona mit, wirkt sie. Bleibt sie gleich, entscheidet die Lage — und dann ist
die Buendniswahl vorrechenbar, ohne dass eine Persoenlichkeit verloren geht (FUT-49 §7.13).

⚠ Zwei Dinge werden GETRENNT ausgewiesen, weil sie unterschiedlich belastbar sind:
  * **frueh** — der erste Antrag und der erste Pakt eines Slots. Bis dahin sind die Partien noch
    weitgehend vergleichbar, ein Unterschied ist also der Persona zuzuschreiben.
  * **spaet** — alles danach. Ab der ersten abweichenden Entscheidung laufen die Spiele auseinander;
    Unterschiede koennen blosse Divergenz sein und beweisen nichts.

⚠ n=4 je Slot. Das zeigt Richtung, nicht Groesse — und ein einzelner Unterschied ist Rauschen, genau die
Groessenordnung, die in diesem Projekt schon mehrfach in die Irre gefuehrt hat.
"""
import json, os, sys


def games(base):
    """(rotation, slot_persona, game) je Lauf."""
    man_path = base + "/manifest.json"
    if not os.path.exists(man_path):
        sys.exit("kein manifest.json in %s" % base)
    out = []
    for m in json.load(open(man_path)):
        gj = m["out"] + "/games.jsonl"
        if not os.path.exists(gj) or os.path.getsize(gj) == 0:
            continue
        g = json.loads(open(gj).read().strip().split("\n")[0])
        out.append((m["rotation"], m["slot_persona"], g))
    return out


def alliance_events(g):
    return [e for e in g.get("events", []) if e.get("type") == "alliance_event"]


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    base = sys.argv[1].rstrip("/")
    rows = games(base)
    if not rows:
        sys.exit("noch keine fertigen Spiele in %s" % base)
    print("%d von 4 Rotationen fertig (Seed fest)\n" % len(rows))

    # Je Slot: was hat der Spieler auf DIESEM Platz als erstes getan, mit welcher Persona?
    for slot in range(4):
        print("=== Slot %d (dieselbe Startposition in allen Rotationen) ===" % slot)
        first_offer, first_pact, totals = {}, {}, {}
        for _rot, personas, g in rows:
            who = personas[slot]
            ev = sorted(alliance_events(g), key=lambda e: e.get("turn", 0))
            off = pact = None
            n_pacts = 0
            for e in ev:
                a, b = e.get("player_a", -1), e.get("player_b", -1)
                if slot not in (a, b):
                    continue
                other = b if a == slot else a
                if e["event"] == "negotiation_started" and off is None:
                    off = (e["turn"], other)
                if e["event"] == "formed":
                    n_pacts += 1
                    if pact is None:
                        pact = (e["turn"], other)
            first_offer[who] = off
            first_pact[who] = pact
            totals[who] = n_pacts
        for who in sorted(first_offer):
            o, p = first_offer[who], first_pact[who]
            print("   %-12s erster Antrag: %-12s | erster Pakt: %-12s | Pakte gesamt: %d" % (
                who,
                ("T%d an p%d" % o) if o else "keiner",
                ("T%d mit p%d" % p) if p else "keiner",
                totals[who]))
        # Der Befund in einer Zeile: variiert die WAHL, oder nur der Zeitpunkt?
        partners = {v[1] for v in first_offer.values() if v}
        # ⚠ Mit weniger als zwei Rotationen gibt es nichts zu vergleichen — das als "gleiche Wahl" zu
        # melden waere eine Aussage ueber Daten, die es nicht gibt.
        if len(rows) < 2:
            verdict = "nur %d Rotation(en) — kein Vergleich moeglich" % len(rows)
        elif len(partners) > 1:
            verdict = "PERSONA WIRKT — verschiedene Partner"
        elif partners:
            verdict = "gleiche Wahl bei allen Personas"
        else:
            verdict = "nie ein Antrag"
        print("   -> frueh: %s\n" % verdict)

    # Und der Gegenpol: haengt die Wahl vielleicht nur am Platz?
    print("=== Zusammenfassung ===")
    varied = 0
    for slot in range(4):
        partners = set()
        for _rot, _personas, g in rows:
            for e in sorted(alliance_events(g), key=lambda e: e.get("turn", 0)):
                a, b = e.get("player_a", -1), e.get("player_b", -1)
                if slot in (a, b) and e["event"] == "negotiation_started":
                    partners.add(b if a == slot else a)
                    break
        if len(partners) > 1:
            varied += 1
    if len(rows) < 2:
        print("   (nur %d Rotation(en) — die Frage laesst sich noch nicht stellen)" % len(rows))
        return
    print("   Slots, in denen die Persona die erste Partnerwahl aenderte: %d von 4" % varied)
    print("   ⚠ n=4 je Slot — Richtung, nicht Groesse. Ein einzelner Unterschied ist Rauschen.")


if __name__ == "__main__":
    main()
