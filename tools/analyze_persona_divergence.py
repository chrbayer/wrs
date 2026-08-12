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



def _null_distinct(draws, options):
    """Erwartete Zahl VERSCHIEDENER Wahlen, wenn jede Persona gleichverteilt zieht.

    ⚠ Der Bezugspunkt, der dem alten Urteil fehlte: ohne ihn liest sich jede Streuung als Wirkung.
    """
    if options <= 1 or draws <= 0:
        return 1.0
    return options * (1.0 - ((options - 1.0) / options) ** draws)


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
        # ⚠ KORRIGIERT (ToDo #111, 2026-08-12). Hier stand "len(partners) > 1 -> PERSONA WIRKT". Das ist
        # fast leer: bei vier Personas und drei moeglichen Partnern treffen "nicht alle gleich" schon
        # ZUFAELLIG 96,3 % der Faelle. Der erste Lauf meldete damit "4 von 4 Slots — Persona wirkt",
        # obwohl die Daten in jedem Slot GENAU ZWEI verschiedene Partner zeigten — also WENIGER Streuung,
        # als der Zufall erzeugt (der liefert in 44,4 % drei verschiedene). Gemeldet wird jetzt die Zahl
        # der verschiedenen Wahlen gegen das Nullmodell, statt eines Urteils, das immer ja sagt.
        # ⚠ Die MOEGLICHEN Partner, nicht die beobachteten — sonst ist der Bezugspunkt zirkulaer und
        # faellt immer knapp unter das Beobachtete. Bei vier Spielern hat jeder drei Gegenueber.
        n_choices = max(len(rows), 1)
        # Bei vier Spielern hat jeder drei moegliche Gegenueber; die Rotationen sind die Personas.
        exp = _null_distinct(n_choices, max(len(rows) - 1, 1))
        if len(rows) < 2:
            verdict = "nur %d Rotation(en) — kein Vergleich moeglich" % len(rows)
        elif not partners:
            verdict = "nie ein Antrag"
        else:
            verdict = ("%d verschiedene Wahl(en) bei %d Personas — Zufallserwartung %.1f "
                       "(Nullmodell: Persona ohne Wirkung)") % (
                len(partners), len(rows), exp)
        print("   -> frueh: %s\n" % verdict)

    # Und der Gegenpol: haengt die Wahl vielleicht nur am Platz?
    #
    # ⚠ ToDo #111 — `varied` zaehlt Slots mit MEHR ALS EINER Wahl. Als Befund gelesen ist das fast leer:
    # bei vier Personas und drei Gegenuebern trifft "nicht alle gleich" schon zufaellig in 96,3 % zu.
    # Der Zaehler bleibt als Rohzahl, die Deutung steht daneben — zusammen mit der Zufallserwartung.
    print("=== Zusammenfassung ===")
    varied = 0
    distinct_seen = 0
    distinct_slots = 0
    for slot in range(4):
        partners = set()
        for _rot, _personas, g in rows:
            for e in sorted(alliance_events(g), key=lambda e: e.get("turn", 0)):
                a, b = e.get("player_a", -1), e.get("player_b", -1)
                if slot in (a, b) and e["event"] == "negotiation_started":
                    partners.add(b if a == slot else a)
                    break
        if partners:
            distinct_seen += len(partners)
            distinct_slots += 1
        if len(partners) > 1:
            varied += 1
    if len(rows) < 2:
        print("   (nur %d Rotation(en) — die Frage laesst sich noch nicht stellen)" % len(rows))
        return
    print("   Slots mit mehr als einer Erst-Wahl: %d von 4" % varied)
    if distinct_slots:
        exp_all = _null_distinct(len(rows), max(len(rows) - 1, 1))
        print("   Verschiedene Wahlen je Slot: beobachtet %.1f, Zufallserwartung %.1f" % (
            float(distinct_seen) / distinct_slots, exp_all))
        print("   ⚠ 'mehr als eine Wahl' trifft im Nullmodell schon zu 96,3 % zu — die Zeile darueber")
        print("     ist der Befund, diese hier nur die Rohzahl.")
    print("   ⚠ n=4 je Slot — Richtung, nicht Groesse. Ein einzelner Unterschied ist Rauschen.")


if __name__ == "__main__":
    main()
