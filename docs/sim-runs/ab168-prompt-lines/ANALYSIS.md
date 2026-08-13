# Bewegen die sieben Prompt-Zeilen das Modell? Richtung ja, Beleg nein (2026-08-13)

**Anlass.** Fünf Prompt-Änderungen (#148, #157, #162, #163, #165, dazu #139s Marke) waren ausgeliefert,
ohne dass ihre **Wirkung am Modell** je gemessen worden wäre. Für jede war die **Häufigkeit des Anlasses**
belegt — das ist eine Spielmechanikfrage — für keine die Wirkung.

**Aufbau.** Zwei Arme, dieselben vier Seeds (42–45), dieselben Persona→Slot-Rotationen, 100 Runden,
dom60, geteilter Sieg an. Arm **„ohne"** setzt
`WRS_ABLATE=sig_lines,trap_outgrown,hold_return,fence_pressure,narrowing,aggressor_mark,refusal_mark`.
13 Stunden Rechenzeit.

---

## 1. ⚠ Zuerst: die Ablation wirkt wirklich

Ohne diesen Nachweis wäre alles Weitere wertlos — genau der Fehler, der #156 seinen ersten Anlauf
gekostet hat, wo die halbe Änderung nie ausgeführt wurde. Gezählt in den echten Prompt-Logs:

| Marke | Arm „mit" | Arm „ohne" |
|---|---|---|
| `PAIRING:` | 182 | **0** |
| `… of the 5 turns it must` (Halten) | 114 | **0** |
| `hit-me…` | 86 | **0** |
| `TRAP-outgrown` | 79 | **0** |
| `said-no…` | 13 | **0** |
| `already larger than you` | 10 | **0** |
| `every neighbour you still border …` | **0** | 0 |
| `a player was eliminated this turn` | **0** | 0 |

⚠ **Zwei der sieben Zeilen hatten in acht Partien keine einzige Gelegenheit** — `fence_pressure` (#162)
und `narrowing` (#163). Dieser Lauf misst also **fünf** Zeilen, nicht sieben; die beiden anderen bleiben
ungeprüft.

## 2. Gepoolt sieht es eindeutig aus

Normiert je Entscheidung, weil die Partien verschieden lang liefen (904 gegen 1192 Entscheidungen):

| je Entscheidung | mit | ohne |
|---|---|---|
| `seek_ally = true` | **4,3 %** | 9,0 % |
| `affirm`-Aktionen | **29,9 %** | 20,2 % |
| `terminate`-Aktionen | **0,7 %** | 1,1 % |
| Verhandlungen begonnen (je 100) | 2,5 | 5,1 |
| Pakte geschlossen (je 100) | 1,4 | 2,3 |
| Median Paktdauer | 19,0 (n=5) | 9,0 (n=19) |

Jede Kennzahl zeigt dieselbe Richtung: **weniger gesucht, seltener gekündigt, öfter bestätigt, doppelt so
lange gehalten.** Dieselbe Richtung wie die Heuristik-Änderungen aus #160.

## 3. ⚠ Und je Seed betrachtet trägt es nicht

Die Partie ist die Einheit der Unabhängigkeit, nicht die Entscheidung — innerhalb einer Partie hängen die
Entscheidungen zusammen.

| Seed | seek_ally mit | ohne | affirm mit | ohne |
|---|---|---|---|---|
| s42 | 2,5 % | 11,3 % | 47,0 % | 20,7 % |
| s43 | 4,7 % | 11,9 % | 16,4 % | 18,3 % ← anders |
| s44 | 6,6 % | 5,8 % ← anders | 22,1 % | 10,0 % |
| s45 | 1,9 % | 7,2 % | 35,4 % | 28,1 % |

**3 von 4 Seeds** je Richtung, nicht 4 von 4. Ein Vorzeichentest bei n=4 liefert für 3:1 nichts
(p ≈ 0,63); selbst 4:4 wäre erst p = 0,125. Die gepoolte Zahl wird von s42 und s45 getragen, und Pooling
über verschieden lange Partien gewichtet sie ungleich.

**Damit ist die Richtung ein Hinweis und kein Beleg.**

## 4. Was der Lauf trotzdem festhält

- Die Zeilen **erscheinen** im Prompt, und zwar oft: PAIRING 182×, Halte-Zeile 114×, `hit-me` 86×,
  `TRAP-outgrown` 79× in vier Partien.
- Die Ablationsschalter sind **verifiziert** und stehen für jede weitere Messung bereit.
- Zwei Zeilen sind seltener, als die Heuristik-Zahlen erwarten ließen: `fenced_me_in` trägt dort 10 % der
  Kündigungen, kam hier in vier LLM-Partien nie vor.

## 5. ⚠ Was ein Beleg kosten würde

Bei diesem Effekt und der Partie als Einheit braucht ein Vorzeichentest mindestens **6 Seeds je Arm**
(6:0 ergibt p = 0,031), besser 8–10. Bei ~90 min je Partie sind das **18–30 Stunden**. Diese Rechnung
gehört vor den nächsten Lauf, nicht danach.

⚠ Und die Aufschlüsselung, welche der fünf Zeilen wirkt, wäre nochmals das Fünffache. Zuerst müsste der
Bündelbefund stehen.

## Reproduzieren

```
WRS_SIM_BIN=exports/wrs_sim python3 tools/run_betrayal_longgame.py ab168-mit
WRS_ABLATE=sig_lines,trap_outgrown,hold_return,fence_pressure,narrowing,aggressor_mark,refusal_mark \
  WRS_SIM_BIN=exports/wrs_sim python3 tools/run_betrayal_longgame.py ab168-ohne
```
