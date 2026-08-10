# Eine Siegschwelle, fünf Kopien — und die Haltbarkeit der Pakte war ein Rechenfehler (2026-08-10)

**Aufbau.** Zwei Binaries, gebaut aus HEAD (`e9b88d9`) und aus dem Arbeitsstand von #158. Derselbe Treiber,
identische Flags und Seeds (`--victory=dom60 --allied-victory=1`, Seed `1000 + rot·100`), vier zyklische
Taktik-Rotationen (BALANCE §17a), 200 Spiele je Rotation und Arm.

⚠ **Der Grundlinienarm reproduziert `sighted-155` bitgenau** — 1709 Pakte, 266 geteilte Siege, 425
Zeitabläufe, 102 Dreierblöcke, Kontrollarm 626. Damit ist belegt, dass #156 und #157 (beide reine
Prompt-Arbeit) das Heuristikverhalten nicht angefasst haben und der Vergleich unten sauber ist.

---

## 1. Was gefunden wurde

Die Siegschwelle stand als `0.75 if dom75 else 0.60` an **vier** Stellen, plus ein nacktes `0.6` in der
Halteklausel der Heuristik. Das war der kleinere Teil. Die **Bezugsgröße** war weiter auseinandergelaufen:

| | Nenner | Einheit |
|---|---|---|
| `main._victory_result()` — die Regel, die das Spiel entscheidet | **alle** Systeme, neutral und rebellisch eingeschlossen | Produktion |
| beide KI-Zweige | nur die **gesehenen Spieler**systeme | Systemanzahl |

Auf `small`/4 Spieler sind zu Beginn 16 von 20 Systemen unbesetzt. Der Nenner ließ also den größten Teil
der Karte weg. Ein Paar mit zwei von vier sichtbaren Reichssternen las sich als „50 % des Weges zum
geteilten Sieg", während sein wahrer Anteil bei etwa einem Zehntel der Schwelle lag.

## 2. Wie weit die Zahl danebenlag

Sonde über 200 Spiele: der **wahre** Anteil beider Partner an der Produktion der **ganzen** Karte, im
Moment des Vertragsschlusses (447 Pakte, Medianrunde 16).

| Lage bei Vertragsschluss | Anteil der Pakte |
|---|---|
| Paar hält bereits ≥ 60 % (die dom60-Linie) | **6,0 %** |
| 45–60 % | 19,7 % |
| 30–45 % | 39,4 % |
| unter 30 % | 34,9 % |
| **Median** | **34,9 %** |

> ⚠ **Korrektur an `entry-gate-ablation-156/HOLD-157.md`.** Dort steht „bei fast einem Drittel bedeutet sie
> sogar *dieser Pakt gewinnt das Spiel, wenn ihr ihn fünf Runden haltet*" — gestützt auf **31,9 %**. Diese
> 31,9 % waren auf der neutralenblinden Basis gerechnet. Der wahre Wert ist **6,0 %**, also gut ein
> Fünftel davon. Bei den anderen 94 % hat der Prompt eine Auszahlung in Aussicht gestellt, die nicht
> kommen konnte. Die zweite Zahl derselben Analyse — 55,6 % der Paktrunden mit laufender Uhr — bleibt
> gültig, sie hängt allein an `bloc_age`.

## 3. Und der teurere Teil: die Halteklausel

Die Klausel (AL-74) überschreibt **jeden** Kündigungsgrund, solange die Uhr läuft und der Block über der
Schwelle liegt. Auf der falschen Basis lag er das fast immer. Ergebnis: in den ersten fünf Runden nahezu
jedes Pakts konnte die Heuristik gar nicht kündigen.

| (Diplo-Arm, 800 Spiele) | HEAD | #158 |
|---|---|---|
| binnen 1 Runde gekündigt | 22 % | **43 %** |
| vor der 5-Runden-Schwelle | 33 % | **56 %** |
| Median Runden bis Kündigung | 5 | **1** |
| Pakte geschlossen | 1709 | 1779 |
| nie gekündigt | 19 % | 19 % |
| geteilte Siege | 266 | 262 |
| Zeitabläufe | 425 | 429 |
| Spiele mit einem Dreierblock | 102 | 78 |

Kontrollarm ohne Diplomatie: **626 Zeitabläufe in beiden Läufen**, bitgleich.

**Auf den Ausgang wirkt es nicht** (262 gegen 266 geteilte Siege, 429 gegen 425 Zeitabläufe — Rauschen).
**Auf die Beschaffenheit der Bündnisse wirkt es stark, und in die unangenehme Richtung.**

## 4. ⚠ Was das über #156 sagt

`entry-gate-ablation-156/ANALYSIS.md` schreibt: *„hebt die mittlere Paktdauer von 3 auf 5 Runden — genau
auf `SHARED_WIN_MIN_HOLD_TURNS`, die Schwelle, ab der ein Pakt überhaupt etwas einbringen kann."* Ich habe
dieses „genau" als Bestätigung gelesen. Es war ein **Boden**, kein Ergebnis: die Halteklausel unterdrückte
jede Kündigung während der ersten fünf Runden, also konnte der Median gar nicht darunter liegen.

Der **Vergleich** in #156 bleibt gültig — beide Arme trugen dieselbe Klausel, und das Gate bewegte etwas.
Die **absoluten Haltbarkeitszahlen** aus #156 beschreiben jedoch nicht das Eingangsgate, sondern einen
Rechenfehler. Die echte Grundlinie der Sofortfluktuation ist 43 %, nicht 22 %.

## 5. Was daraus folgt (NICHT in diesem Lauf umgesetzt)

43 % der Pakte sterben binnen einer Runde. Das widerspricht der Prämisse von FUT-49 („Bündnisse als
Entscheidung") direkt — und es ist kein neuer Schaden, sondern ein **immer schon vorhandener**, den die
falsche Bezugsgröße verdeckt hat. Die Heuristik hat, richtig gerechnet, schlicht keinen Grund, einen
frischen Pakt zu behalten: der geteilte Sieg ist bei Vertragsschluss im Median 25 Punkte entfernt.

→ **ToDo #159.** Erst messen, welcher Grund die Sofortkündigungen trägt (die Gründe sind seit #151
benannt und protokollierbar), dann entscheiden. Nicht raten — #149/#150 waren zwei wirkungslose
Reparaturen, die genau daraus entstanden.

⚠ **Die Reparatur trotzdem ausliefern.** Die Alternative wäre, wissentlich eine falsche Zahl im Prompt
stehen zu lassen und die Heuristik einen eingebildeten Sieg schützen zu lassen. Der Fehler wird hier
sichtbar gemacht, nicht erzeugt.

## Reproduzieren

```
# Grundlinie: Binary aus e9b88d9 bauen (git stash, ./build_sim.sh, git stash pop)
GAMES=200 MAXT=80 RUN_TAG=hdip-old158 WRS_SIM_BIN=exports/wrs_sim_old158 \
  python3 tools/run_heuristic_diplomacy_ab.py
GAMES=200 MAXT=80 RUN_TAG=hdip-new158 WRS_SIM_BIN=exports/wrs_sim_new158 \
  python3 tools/run_heuristic_diplomacy_ab.py
python3 tools/analyze_hdip_churn.py <old> <new>
```

Die Sonde aus Abschnitt 2 war eine **temporäre** Einfügung in `main.gd` an der Stelle, an der ein Pakt
protokolliert wird (Paar-Produktion / Gesamtproduktion, ungefiltert). Sie ist nicht committet;
`signature-shares.txt` in diesem Verzeichnis ist ihre Rohausgabe.

⚠ **Erst `./run_checks.sh parse`, dann `./build_sim.sh`.** Das Build-Skript meldet „Done" auch für einen
Baum, dessen Skripte nicht übersetzen — genau so entstand bei #156 eine halbe Stunde Suche.
