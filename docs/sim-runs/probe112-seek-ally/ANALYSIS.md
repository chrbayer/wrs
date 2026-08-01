# #112 `seek_ally` — die Oszillation ist weg, und dahinter kommt eine eigene Regel zum Vorschein (2026-08-02)

**Aufbau.** Ein Spiel, Seed 42, dieselbe Persona→Slot-Rotation wie die Vorläufe; 100 Runden erlaubt,
small, dom60, allied victory. Binary `exports/wrs_sim_112` aus Commit `a6a2406` (enthält #105, #108,
#109, #110, #112, #113).

⚠ **Die Vergleichsläufe (probe108/109/110, stage2fix) sind verloren** — sie lagen im Scratchpad und
wurden beim Sitzungsende geräumt. Ihre Zahlen stehen in `ToDo.md` und den Commit-Nachrichten, die
Rohdaten nicht mehr. **Lehre: was als Beleg zitiert wird, gehört sofort nach `docs/sim-runs/`.**

## Ergebnis

| | probe109 | probe110 (+Regelabsatz) | **probe112 (+seek_ally)** |
|---|---|---|---|
| Pakte | 4 | 10 über alle 6 Paare | **2 über 2 Paare** |
| Kündigungen | 3 | 10 | **0** |
| Spielende | T33 | T43 | T28 |
| `seek_ally` = ja | – | – | **5 von 112 Zügen (4,5 %)** |

**Die Oszillation ist vollständig verschwunden.** Beide Pakte entstehen bei T5 und halten bis zum Ende;
`affirm` feuert gleichmäßig von T6 bis T28 durch, das Modell steht also aktiv zu ihnen.

## ⚠ Aber der Befund liegt woanders: nach Runde 5 ist Diplomatie regeltechnisch beendet

**Alle fünf Ja-Entscheidungen fallen auf T4 und T5.** Danach nie wieder — über 23 Runden und ~90
Entscheidungen. Das ist keine Modelleigenschaft, sondern **AL-01b**:

Ab T5 stehen zwei Paare, {0,1} und {2,3}. Jeder Pakt über die Paare hinweg würde beide Blöcke zu
**allen vier aktiven Spielern** verschmelzen — und genau das verbietet die Obergrenze. Nachgerechnet:

```
bloc(0)=[0,1]   bloc(2)=[2,3]
may_negotiate(p0,p2) = false      may_negotiate(p0,p3) = false
may_negotiate(p1,p2) = false      may_negotiate(p1,p3) = false
```

**Es gibt für niemanden mehr einen zulässigen Partner.** `seek_ally` konnte gar nicht mehr ja werden.

### Das reproduziert genau das Muster, das wir als Artefakt diagnostiziert hatten

Der Fristfehler (#104) erzeugte eine Decke von **zwei Bündnissen je Partie** — 37 von 39 Spielen lagen
exakt darauf, und daraus wurde in FUT-49 §7.1 geschlossen, Diplomatie sei ausgehungert.

**AL-01b erzeugt bei vier Spielern dieselbe Decke**, nur diesmal durch Absicht: zwei disjunkte Paare
sind der Endzustand, jeder dritte Pakt ist verboten.

Der Unterschied ist echt, aber schmal: Pakte können sich jetzt **auflösen**, und danach ist wieder Platz.
In diesem Lauf hat nur niemand gekündigt — was nach #112 auch niemand mehr grundlos tut.

## Was das über die Reihenfolge sagt

Die Frage ist **nicht**, ob AL-01b falsch ist — die Regel verhindert, was sie verhindern soll. Die Frage
ist, ob **vier Spieler** genug Raum lassen, damit Bündnisdiplomatie überhaupt ein Verlauf sein kann statt
einer einmaligen Aufteilung. Bei 4 Spielern gibt es nur zwei Zustände: niemand verbündet, oder 2+2 und
Ende. Bei 6 Spielern wären 2+2+2, 3+3, 3+2 und mehr möglich.

## Nebenbefunde

- **LM-96 ist endgültig gescheitert.** Dritte Messung, wieder **0 von 30**. Die Erklärung „Beträge ohne
  Begriff" ist damit widerlegt: #110 liefert den Begriff, und es ändert nichts.
- **Dominanz bleibt bei 83 %** als Begründung — über vier Läufe hinweg zwischen 76 und 91 %, durch
  nichts bewegt.
- **#108 unverändert schwach:** Sicherheit 4 von 30 (13,3 %), die anderen drei Angaben 0–3,3 %. Die
  4 Treffer sind dieselbe absolute Zahl wie in probe110 — die höhere Quote kommt vom kleineren Nenner.
- **Keine Sperrverletzung**, und diesmal ist die Messung belastbar (#113).

## Ein Messfehler auf dem Weg

Der Lauf schien fünfmal langsamer als die Vorläufe (245 min für 25 Runden, Restschätzung 12 h). Ursache
war **eine einzige Lücke von 12 646 s**: die Maschine hat um 21:52 suspendiert und ist um 01:22
aufgewacht. Alle anderen Abstände lagen bei 21–33 s und bestanden praktisch vollständig aus LLM-Zeit.

⚠ `tools/run_progress.py` rechnet die Restzeit aus der **Gesamtlaufzeit** und wird dadurch von einem
Suspend vergiftet — es hätte beinahe zum Abbruch eines gesunden Laufs geführt.
