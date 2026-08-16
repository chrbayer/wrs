#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ToDo #171 — ein Tisch mit ZWEI LLM- und ZWEI Heuristik-Spielern.

    WRS_SIM_BIN=exports/wrs_sim python3 tools/run_mixed_table.py <arm-verzeichnis>

**Warum das noch nie gemessen wurde.** Beide Zweige sind bisher getrennt gelaufen: die Heuristik in
1600-Spiele-Serien, der LLM in Vierertischen aus lauter Modellen. Diese Sitzung hat an BEIDEN grosse
Aenderungen vorgenommen (Heuristik #158-#169, Prompt #139/#148-#165) — ob sie miteinander
funktionieren, ist damit unbelegt.

**VORAB FESTGELEGTE FRAGEN.** Ohne sie wird aus dem Lauf eine Suche nach dem, was gut aussieht.

  1. INTEGRATION (die eigentliche Frage, braucht keine Statistik):
     Entstehen Pakte QUER ueber die Zweige — LLM mit Heuristik? Und wenn nicht: woran scheitern sie?
     ⚠ Konkreter Verdacht, der vorher benannt gehoert: die Heuristik lehnt nach **AI-70** jedes Angebot
     mit einer Zahlung ab. Schlaegt der LLM regelmaessig Terme mit Schiffen vor, kommt KEIN
     zweigübergreifender Pakt zustande — und das saehe nach "die KIs moegen sich nicht" aus, waere aber
     eine Regelkollision. Deshalb werden die Ablehnungsgruende mitgezaehlt.

  2. VERHALTEN je Entscheidung (beschreibend):
     LLM: `seek_ally`/`affirm`/`terminate` je Entscheidung. Heuristik: die Kuendigungsgruende aus AL-83.

  2b. STUFE 4 / #174 — DIE BEIDEN VERTRAGSZAHLEN (vorab festgelegt, 2026-08-14):
     (a) FUELLT das Modell die Slots ueberhaupt? Anteil der `negotiate`-Aktionen mit "term"/"notice".
         ⚠ Ein hoher Anteil ist NICHT der Befund — §7.9 hat zweimal gemessen, dass jeder neue Slot
         reflexhaft gefuellt wird (8 von 8 Pakten gebrochen, 66 % affirm).
     (b) VARIIERT es sie? Verteilung ueber die drei Stufen, je Persona. EIN Wert ueberall heisst, der
         Term ist Dekoration — genau der Vorwurf, den §3.1 gegen das feste `5` erhebt.
     (c) BEGRUENDET es sie? Anteil der `reason`-Texte, die Laufzeit/Frist erwaehnen. **Das ist das
         Pruefkriterium nach §7.9**, nicht (a) und nicht (b).
     (d) Passt die RICHTUNG zur Lage? Fragt eine schwaecher stehende Persona haeufiger LANG an als eine
         staerker stehende? Das ist §3s Behauptung, am Modell geprueft statt an meiner Regel.
     (e) Wird der ABLAUF zum Entscheidungsmoment? Nennt eine `terminate`-Begruendung je die Restlaufzeit
         ("laeuft ohnehin in 3 Runden aus")? Faellt das an, kann das Ereignis-Gate aus #95 schrumpfen.
     (f) Kontrolle: taucht `term_too_long` unter den Heuristik-Absagen auf, und bilden sich weiterhin
         zweigübergreifende Pakte?
     ⚠ Alles nur INNERHALB des Laufs. Ohne Sampling-Seed (#173) ist ein Vorher/Nachher-Vergleich mit
     einem frueheren LLM-Lauf nicht moeglich — dieselbe Einschraenkung wie bei #172.

  2c. #175 — DIE LAGE AN DER OPTION (vorab festgelegt, 2026-08-16). Der Kanal aus Stufe 4 steht, wird
     aber nicht bespielt (`docs/sim-runs/pact-term-174-llm`). #175 stellt die Groessenordnung
     (`mine<N>sys`, `size<X>x`) und die Nennung der beiden Felder AN DIE KANDIDATENOPTION.
     Q1 (Hauptfrage) Wird die LANGE Stufe ueberhaupt je gewaehlt? Vorher: **0 von 30** gesetzten Werten,
        0 in 8 Partien. Ein einziges Vorkommen ist eine qualitative Aenderung; bleibt es bei 0, ist der
        Eingriff gescheitert.
     Q2 Fuellquote im ROHTEXT. Vorher 30/100.
     Q3 §7.9-Kriterium: Begruendungen, die fuer eine GEWAEHLTE Laenge argumentieren. Vorher **0 von 83**
        (7 erwaehnten einen Term, alle Wiedergaben oder Verlaengerungen).
     Q4 Wird der Groessenvergleich zitiert? Vergleichswert aus #115: 0 % -> 5,1 %, als der Fakt an die
        Option wanderte.
     Q5 Kontrollen: Pakte entstehen weiter, der Ablaufanteil bleibt bei ~59 %, die Absagegruende der
        Heuristik verschieben sich nicht qualitativ.
     ⚠ **UNGEPAART.** Der Vergleichsarm ist der archivierte #174-Lauf, nicht ein gleichzeitig gefahrener
     Kontrollarm; das Modell ist ohne Sampling-Seed nichtdeterministisch (#173). Interpretierbar ist nur
     ein KRASSER Unterschied — insbesondere Q1, weil 0 eine harte Untergrenze ist.

  3. AUSGANG (ausdruecklich SCHWACH):
     Wer gewinnt. ⚠ Bei acht Partien hat das praktisch keine Aussagekraft — die Einheit der
     Unabhaengigkeit ist die PARTIE (siehe #170: ein Vorzeichentest braucht 6:0 fuer p = 0,031).
     Wird als Beobachtung berichtet, nicht als Urteil.

**Aufbau.** Zyklische Slot-Rotation von [LLM, LLM, Heuristik, Heuristik]: jeder Slot ist in genau zwei
der vier Rotationen ein LLM. Das ist BALANCE §17a fuer den gemischten Fall — ohne Rotation misst man
Startpositionen statt Zweige. Zwei Seeds x vier Rotationen = acht Partien.

⚠ `--heuristic-diplomacy=1` ist noetig, sonst verhandelt die Heuristik im Simulator gar nicht (#155).
⚠ Maschine ruhig halten — llama.cpp ist single-slot.
"""
import subprocess, json, os, sys, time

PROJ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SC = os.environ.get("WRS_SCRATCH", "/tmp/claude-1000/-home-chrbayer-wrs/scratch")
BIN = os.environ.get("WRS_SIM_BIN", PROJ + "/exports/wrs_sim")
BASE = SC + "/" + (sys.argv[1] if len(sys.argv) > 1 else "mixed")

SEEDS = [42, 43]
MAXT, MAP, VICTORY = 100, "small", "dom60"
# Zwei Personas und zwei Taktiken, als Vierertupel zyklisch rotiert.
BASE_ROW = ["LLM:warlord", "LLM:merchant", "balanced", "fortress"]

os.makedirs(BASE, exist_ok=True)
manifest_path = BASE + "/manifest.json"
manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else []
done = {(m["seed"], m["rotation"]) for m in manifest}

for seed in SEEDS:
    for rot in range(4):
        if (seed, rot) in done:
            print("=== s%d rot%d bereits fertig, uebersprungen ===" % (seed, rot), flush=True)
            continue
        row = BASE_ROW[rot:] + BASE_ROW[:rot]
        tag = "s%d-rot%d" % (seed, rot)
        out = "%s/%s" % (BASE, tag)
        xdg = "%s/xdg/%s" % (BASE, tag)
        os.makedirs(xdg + "/godot/app_userdata/Weltraumschlacht", exist_ok=True)
        env = dict(os.environ, XDG_DATA_HOME=xdg)
        t0 = time.time()
        print("=== %s  slots=%s ===" % (tag, row), flush=True)
        subprocess.run([BIN, "--headless", "--", "--sim", "--players=4",
                        "--tactics=" + ",".join(row), "--games=1", "--map=" + MAP,
                        "--seed=%d" % seed, "--max-turns=%d" % MAXT, "--victory=" + VICTORY,
                        "--allied-victory=1", "--heuristic-diplomacy=1", "--out=" + out],
                       cwd=PROJ, env=env, check=False)
        manifest.append({"tag": tag, "seed": seed, "rotation": rot, "slots": row, "out": out,
                         "xdg": xdg, "max_turns": MAXT, "map": MAP, "victory": VICTORY,
                         "secs": round(time.time() - t0, 1)})
        json.dump(manifest, open(manifest_path, "w"), indent=1)
        print("--- %s done in %.1f min ---" % (tag, (time.time() - t0) / 60.0), flush=True)

print("MIXED_TABLE_ALL_DONE", flush=True)
