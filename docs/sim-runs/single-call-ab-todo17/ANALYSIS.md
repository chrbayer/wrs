# Zwei-Stufen vs. Ein-Aufruf — verdient Stage 1 seine Latenz? (ToDo #17, 2026-07-29)


> ⚠ **Vorbehalt (2026-08-01): Kündigungsfristen liefen in diesem Lauf nie ab.**
> `simulation_runner.gd` rief die Fristverarbeitung nie auf, also blieb jeder gekündigte Pakt für immer
> `"terminating"` — und AL-23a lässt einen solchen Pakt **weiter binden**. Zwei Ex-Partner konnten
> einander nie wieder bekämpfen. In diesem Lauf: **6 Kündigungen, 0 Auflösungen.**
>
> **Betroffen sind hier** etwaige Aussagen über Spielausgänge. Der Kernbefund — ein Aufruf gegen zwei Phasen — ist eine Prompt- und Ausschussmessung und steht.
>
> **Nicht betroffen** bleibt alles Prompt-Nahe (Zitate, Ausschuss, Latenz) und die Bündnisdauer als
> Zeitspanne zwischen Schließen und Kündigen — das ist die Entscheidung, nicht ihr Ausgang.
> Vollständig: [README-MESSFEHLER-KUENDIGUNGSFRIST.md](../README-MESSFEHLER-KUENDIGUNGSFRIST.md),
> behoben in `8a9224c`.

**Frage.** Das LLM entscheidet in zwei grammatikbeschränkten Aufrufen: Stage 1 setzt die Doktrin (heiß,
Temperatur 0,7), Stage 2 die Orders (kalt, 0,3). Lohnt der zweite Aufruf?

**Aufbau.** Arm A sind die vier `dom60`-Spiele aus `../objective-ab-conquest-dom60` — Arm B fährt dieselben
Seeds, dieselben Persona→Slot-Rotationen und denselben Prompt noch einmal mit `--llm-single-call`:
Doktrin und Orders in **einem** Aufruf, aus einer aus beiden Stufen-Grammatiken **gemergten** GBNF, damit
die Arme nicht auseinanderdriften können. Der Zwei-Stufen-Prompt wurde byte-identisch zu HEAD verifiziert
(22 984 Bytes). 1 218 Entscheidungen. Ein Aufruf kann nur EINE Temperatur haben — gewählt wurde die kalte
Order-Temperatur, weil Legalität die Hälfte ist, die ein Fehlgriff sichtbar bricht.

## Ergebnis 1 — die Ersparnis ist 20 %, nicht 53 %

| Seed | zwei-stufig | ein Aufruf | Ersparnis |
|---|---|---|---|
| 43 | 14 130 ms | 11 130 ms | 21 % |
| 44 | 14 498 ms | 11 948 ms | 18 % |
| 45 | 14 830 ms | 11 166 ms | 25 % |

Stabil über alle Rundenfenster (14–25 %), Median **20 %**.

⚠ **Der naheliegende Fehlschluss, den dieser Lauf korrigiert:** Stage 1 macht **53 % der Wandzeit** aus
(Median 6,8 s von 13,1 s über 6 780 Entscheidungen) — daraus folgt *nicht*, dass sein Wegfall 53 % spart.
Die Tokens müssen weiterhin erzeugt werden, nur eben innerhalb eines Aufrufs; weg fällt allein der zweite
Prefill samt Request-Overhead. Wer die Stufe nach der 53-%-Zahl streicht, kauft ein Fünftel und zahlt
dafür Abschnitt 3.

⚠ **Seed 42 ist aus dem Latenzvergleich ausgeschlossen** — in *beiden* Armen kontaminiert (Arm A durch eine
Einzelaufruf-Probe während des Laufs, Arm B durch zwei `run_checks.sh`-Durchläufe: 55 Godot-Prozesse für
`parse`, und der `exit`-Schritt schickt eine echte Anfrage an :8001, während llama-server mit `--threads 16`
läuft). Für Verhalten und Legalität bleibt Seed 42 drin, die hängen nicht an der Wandzeit.

## Ergebnis 2 — Legalität kauft Stage 1 nicht

| | zwei-stufig | ein Aufruf |
|---|---|---|
| Ausschuss gesamt | 8,9 % | 9,8 % |
| reinforce | 30,5 % | 30,5 % |
| expansions | 42,4 % | 41,8 % |
| attacks | 9,9 % | 13,0 % |

Praktisch ein Gleichstand; einzig Angriffe werden etwas schlechter. Das bestätigt, was schon im
Sammel-Log stand: die Legalität leistet die **Grammatik**, nicht die Doktrin. Fallbacks: 0 in beiden Armen.

## Ergebnis 3 — was Stage 1 wirklich kauft: die `defend`-Doktrin

| | zwei-stufig | ein Aufruf |
|---|---|---|
| `defend` insgesamt | 55× (**9,4 %**) | **1× (0,2 %)** |
| warden: posture-Mix | exp 41 % / **def 40 %** / att 17 % | exp 55 % / att 44 % / **def 1 %** |
| warden: Angriffe/Zug | 1,25 — der defensivste Spieler | **1,83 — der aggressivste am Tisch** |

Die defensive Persona kippt in ihr Gegenteil. Und `defend` ist nach `../objective-ab-conquest-dom60` genau
die Achse, auf der die OBJECTIVE-Zeile (AL-70) überhaupt wirkt: unter *conquest* fällt sie auf 0 %, unter
*dom60* steigt sie auf 4–18 %. Ohne diese Achse verliert die KI die Fähigkeit, auf die Siegbedingung des
Spiels zu reagieren — sie spielt dann immer dasselbe Spiel.

Die *Spannweite* der Angriffsrate bleibt dagegen gleich (0,40 vs 0,42): die Personas unterscheiden sich
weiterhin, aber alle auf der Aggressionsachse. Verloren geht die **Art** der Differenzierung, nicht ihr Maß.

## Urteil

**Stage 1 bleibt.** 20 % Antwortzeit für die `defend`-Doktrin und die Persona-Identität ist ein guter Preis.
Der Ein-Aufruf-Pfad bleibt als abgeschalteter Experimentschalter erhalten (`--llm-single-call` /
`WRS_LLM_SINGLE_CALL=1`, Default aus) — er ist die Referenzimplementierung, falls die Frage wiederkommt,
etwa auf schnellerer Hardware oder mit einem Modell, das Personas robuster hält.

⚠ **Erhoben vor dem #45-Fix (LM-88)**, in beiden Armen gleich. Der Vergleich ist davon unberührt; die
absoluten Diplomatie-Zahlen (`diplo%` 47,3 gegen 62,5) beschreiben den Zustand mit dem stillen Guard.

## Reproduzieren

```bash
python3 tools/analyze_single_call_ab.py docs/sim-runs/single-call-ab-todo17
```

Arm A liest das Skript aus `docs/sim-runs/objective-ab-conquest-dom60`. Erzeugt wurde Arm B mit
`tools/run_single_call_ab.py`. **Der Lauf muss allein auf der Maschine liegen** — der llama.cpp-Server ist
single-slot, jede Nebenlast verfälscht die Latenz (siehe Vorbehalt zu Seed 42).
