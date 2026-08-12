# Wirkt die Persona auf die Partnerwahl? Nein — und das Kriterium war fast leer (2026-08-12)

**Aufbau** (`tools/run_persona_divergence.py`). Vier Rotationen, **Seed 42 FEST**: dieselbe Karte,
dieselben Startpositionen, dieselben Nachbarn. Nur die Persona→Slot-Zuordnung rotiert, viermal steht also
dieselbe Position mit einem anderen Charakter da. 100 Runden je Partie, dom60, geteilter Sieg an.

Das ist die Messung, die ToDo #12 als die richtige bestimmt hat — **Verhalten pro Entscheidung statt
Siegrate** — und die bei #108/#110 zugunsten von Zitatquoten vergessen wurde. Die bisherigen
Vierseed-Läufe können die Frage nicht beantworten: dort wechseln Seed und Persona gemeinsam.

---

## 1. ⚠ Zuerst: das Urteil des Auswerters war fast leer

`analyze_persona_divergence.py` meldete **„PERSONA WIRKT — 4 von 4 Slots"**. Das Kriterium dahinter war
„nicht alle vier Personas wählten denselben Partner".

Bei vier Personas und drei möglichen Gegenübern trifft das **im Zufall zu 96,3 %** zu.

| verschiedene Erst-Wahlen unter 4 Personas | Wahrscheinlichkeit ohne jede Persona-Wirkung |
|---|---|
| genau 1 (alle gleich) | 3,7 % |
| genau 2 | 51,9 % |
| genau 3 | 44,4 % |

Der Auswerter ist korrigiert: er nennt jetzt die beobachtete Zahl **gegen die Zufallserwartung**, statt
eines Urteils, das praktisch immer ja sagt.

## 2. Der Befund: kein Persona-Effekt auf die Wahl

| Slot | Erst-Partner der vier Personas | verschiedene |
|---|---|---|
| 0 | p2 · p1 · p1 · p2 | 2 |
| 1 | p0 · p0 · p3 · p0 | 2 |
| 2 | p0 · p0 · p0 · p1 | 2 |
| 3 | p2 · p0 · p2 · p2 | 2 |

**Beobachtet 2,0 verschiedene Wahlen je Slot, Zufallserwartung 2,4.** Die Personas streuen also
**weniger** als der Zufall — der liefert in 44 % der Fälle drei verschiedene Partner, hier kam das nie vor.
Die Wahl hängt sichtbar an der **Position**, nicht am Charakter.

## 3. Ein Hinweis, der kein Befund ist: der Zeitpunkt

| Persona | Runde des ersten Antrags (vier Slots) | Median |
|---|---|---|
| merchant | 4 · 14 · 12 · 10 | **11,0** |
| opportunist | 6 · 6 · 4 · 7 | 6,0 |
| warden | 6 · 6 · 6 · 13 | 6,0 |
| warlord | 6 · 6 · 8 · 4 | 6,0 |

`merchant` fragt später. Exakter Permutationstest über alle 1820 Vierergruppen der 16 Werte:
p = **0,038**.

⚠ **Das ist trotzdem kein Befund.** Ich habe `merchant` ausgewählt, *weil* es extrem aussah — bei vier
Personas korrigiert sich das auf **p ≈ 0,15**. Ein Hinweis, den ein größerer Lauf prüfen müsste, mehr
nicht.

Pakte insgesamt: merchant 7 · opportunist 7 · warden 6 · warlord 6 — kein Unterschied.

## 4. Die naheliegende Erklärung — geprüft und WIDERLEGT

Weniger Streuung als der Zufall liest sich zunächst so: die Wahl ist **überdeterminiert**. Wenn nur ein
Nachbar überhaupt in Frage kommt, kann kein Charakter sich unterscheiden — dann wäre nicht die Persona zu
schwach, sondern die Entscheidung zu eng.

Nachgemessen mit einer Sonde auf `_choose_alliance_partner` (100 Heuristik-Spiele, 4226 Entscheidungen;
gezählt wird, wie viele Kandidaten die Filter überhaupt übriglassen):

| Kandidaten zur Wahl | alle Entscheidungen | nur Runde ≤ 15 |
|---|---|---|
| 0 | 64,0 % | |
| 1 | 21,6 % | |
| 2 | 9,6 % | |
| 3 | 4,8 % | |
| **keine echte Wahl (0–1)** | **85,6 %** | **11,6 %** |
| **echte Wahl (≥ 2)** | **14,4 %** | **88,4 %** |

⚠ **Über das ganze Spiel stimmt die Erklärung — im Fenster, das #111 vergleicht, gerade nicht.** Früh
hat die KI in **88 %** der Fälle zwei oder drei Kandidaten. Der Raum ist da; die Personas nutzen ihn
nicht.

Damit ist das Nullergebnis **kein Artefakt eines engen Bretts**, sondern ein Befund über die Personas.
(Die Sonde misst die Heuristik; der LLM-Zweig filtert am Eingang **weniger** streng — er hat also
mindestens so viele Kandidaten.)

Nebenbefund: in **64 %** aller Aufrufe gibt es überhaupt keinen Kandidaten. Der „will ich ein Bündnis"-
Gate feuert also weit öfter, als es jemanden zu fragen gibt.

## 5. ⚠ Grenzen

- **n = 4 je Slot**, eine Partie je Rotation. Richtung, nicht Größe.
- Ab der ersten abweichenden Entscheidung laufen die Partien auseinander; belastbar sind nur die
  **frühen** Entscheidungen, und genau die sind oben ausgewertet.
- Gemessen am Stand `d61056d`. Die Prompt-Zeilen aus #148/#157/#162/#163/#165 sind darin enthalten, ihr
  eigener Wirkungsnachweis steht aber weiter aus (#168).

## Reproduzieren

```
WRS_SIM_BIN=exports/wrs_sim python3 tools/run_persona_divergence.py <arm>
python3 tools/analyze_persona_divergence.py <arm>
```

⚠ Der Treiber hängt seinen eigenen Scratchpad-Pfad vor das Argument — ein **relativer** Name übergeben,
sonst landet die Ausgabe unter einem verdoppelten Pfad (hier passiert, Daten waren vollständig).
