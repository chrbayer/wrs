# Heuristik-Diplomatie an gegen aus — 1600 Spiele (2026-08-05)

**Aufbau.** Gepaartes A/B auf `--heuristic-diplomacy`, sonst identisch: gleiche Seeds, gleiche
Taktik→Slot-Belegung, **vier zyklische Rotationen** (BALANCE §17a). 4 Spieler, small, dom60, geteilter
Sieg an, max. 80 Runden. **200 Spiele je Rotation und Arm = 800 je Arm, 1600 insgesamt.** 25 Minuten.
Binary `exports/wrs_sim_hdip`.

⚠ **RUSH ist absichtlich im Feld:** `_can_use_diplomacy` schließt es aus, es ist damit die **interne
Kontrolle**. Bewegt sich seine Siegrate mit, wirkt etwas anderes als Bündnisse.

**Warum das hier eine echte Serie sein kann**, wo die LLM-Läufe dieser Woche nie über fünf Spiele je Arm
kamen: keine Inferenz, ein Spiel kostet Sekunden. Siegraten sind bei n=800 zum ersten Mal eine Größe.

---

## 1. ⚠ Der erste Blick täuscht

Zählt man geteilte Siege als Sieg für **jeden** Beteiligten, gewinnen alle drei diplomatiefähigen Taktiken
massiv (+6 bis +11 pp, p < 0,001) und RUSH bewegt sich nicht. Das sieht nach einem klaren Erfolg aus —
**ist aber großenteils ein Zähleffekt**: geteilte Siege gibt es nur in einem Arm, und sie erzeugen zwei bis
drei Gutschriften statt einer.

Sauber getrennt kehrt sich das Bild um:

| Taktik | **Alleinsiege** mit | ohne | Differenz | Fisher |
|---|---|---|---|---|
| BALANCED | 7,6 % | 11,0 % | **−3,4 pp** | p = 0,013 |
| FORTRESS | 3,2 % | 2,8 % | +0,5 pp | p = 0,330 |
| ECONOMY | 2,8 % | 4,6 % | **−1,9 pp** | p = 0,031 |
| RUSH *(Kontrolle)* | 2,9 % | 3,8 % | −0,9 pp | p = 0,201 |

**Diplomatie verwandelt Alleinsiege in geteilte Siege.** Sie schafft keine zusätzlichen Siege, sie ändert
ihre Form.

## 2. Ob sich das lohnt, entscheidet die Wertung — und die tut genau das, wofür sie gebaut wurde

Punkte nach 3/1/0, je Spiel:

| Taktik | mit Diplo | ohne | Differenz |
|---|---|---|---|
| **FORTRESS** | **0,201** | **0,083** | **+144 %** |
| ECONOMY | 0,166 | 0,139 | +20 % |
| BALANCED | 0,326 | 0,330 | **−1 %** |
| RUSH *(Kontrolle)* | 0,086 | 0,113 | −23 % |

Das ist der Kern von FUT-49 §2, gemessen: **dasselbe Ergebnis ist für verschiedene Spieler verschieden
viel wert.**

- **FORTRESS**, ohne Diplomatie die mit Abstand schwächste Taktik (0,083), verdreifacht sich fast. Es
  gewinnt kaum je allein — aber es ist der ideale Bündnispartner und wird dafür bezahlt.
- **BALANCED**, die stärkste (0,330), steht **exakt neutral**: es tauscht 27 Alleinsiege (je 3 Punkte)
  gegen 78 Beteiligungen (je 1). 81 gegen 78 — ein Nullsummentausch. Für den Starken ist ein geteilter
  Sieg kein Gewinn, sondern ein Verzicht, und die Zahlen zeigen es auf drei Punkte genau.
- **RUSH** verliert, ohne dass seine eigenen Siege signifikant fielen (p = 0,201). Es verliert, **weil die
  anderen eine Ökonomie betreten, an der es nicht teilnehmen kann.**

Der Abstand zwischen stärkster und schwächster Taktik schrumpft von **4,0-fach auf 1,6-fach**. Diplomatie
ist hier vor allem ein **Ausgleich**.

## 3. Das Spiel selbst

| | mit Diplo | ohne |
|---|---|---|
| Ø Runden | 70,7 | 76,5 |
| Zeitabläufe | 554 | 623 |
| Eliminierungen | 719 | 823 |
| Pakte geschlossen | 942 | 0 |
| Kündigungen | 821 | 0 |

Partien enden **häufiger** und **schneller**, und es wird **weniger vernichtet**. Beides passt zusammen:
Bündnisse verhindern Kämpfe und bündeln Produktion auf die Schwelle.

⚠ **821 Kündigungen auf 942 Pakte** ist viel Umschlag — fast jeder Pakt wird wieder gebrochen. Ob das
lebendige Diplomatie ist oder eine Oszillation wie in #45, ist mit diesen Zahlen nicht zu entscheiden und
wäre der nächste Blick wert.

## Was das nicht sagt

Es misst die **Heuristik**, nicht das Spiel mit Menschen und nicht die LLM-KI. Und es misst das Regelwerk
in seinem heutigen Zustand: Haltedauer, Cliquenpflicht und die Persona-Staffelung aus #141/#142 sind
darin enthalten und nicht einzeln isoliert.

## Reproduzieren

`GAMES=200 MAXT=80 python3 tools/run_heuristic_diplomacy_ab.py` mit
`WRS_SIM_BIN=exports/wrs_sim_hdip`. Archiviert sind `manifest.json`, die acht `summary.json` und
`per-game.jsonl` (eine Kennzahlzeile je Spiel; die vollen `games.jsonl` sind 203 MB und bleiben draußen).
