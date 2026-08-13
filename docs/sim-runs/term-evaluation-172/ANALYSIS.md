# Die Preisregel greift nie — und der Engpass ist ein anderer (2026-08-13)

**Frage.** #171 hat gemessen, dass AI-70 **51,9 %** aller LLM-Angebote verwirft, weil sie eine Zahlung
tragen. #172 ersetzt das Pauschalverbot durch eine Bewertung (AL-93) und macht die Ablehnung sichtbar
(AL-92). Wirkt es?

**Aufbau.** Identisch zu `mixed-table-171`: 2 LLM + 2 Heuristiken, zyklische Slot-Rotation, 2 Seeds ×
4 Rotationen = 8 Partien, 100 Runden, dom60.

---

## 1. ⚠ Zuerst eine Einschränkung, die ich vor dem Lauf hätte prüfen müssen

**Der LLM ist nichtdeterministisch** — Temperatur 0,7 (Doktrin) / 0,3 (Orders) / 0,85 (Chat), und es wird
**kein Sampling-Seed** gesendet. Zwei Läufe **derselben** Fassung ergeben verschiedene Partien.

Bestätigt: die beiden Läufe unterscheiden sich in Prüfsumme, Entscheidungszahl (1014 gegen 1012) und
Partieverlauf (erste Partie 19 gegen 26 Runden).

**Damit ist der Vorher/Nachher-Vergleich der Paktquoten wertlos** — er mischt die Codeänderung mit
Sampling-Rauschen, bei n=8. Was bleibt, sind Messungen **innerhalb** eines Laufs, die keine Grundlinie
brauchen.

## 2. Was gemessen ist: die Preisregel verwirft nichts

| Ablehnungsgründe, erstmals sichtbar (AL-92) | n=60 | |
|---|---|---|
| `attacks_me_now` | 33 | **55,0 %** |
| `cooldown` | 13 | 21,7 % |
| `would_leave:outgrows_me` | 9 | 15,0 % |
| `would_leave:allied_with_my_attacker` | 2 | 3,3 % |
| `would_leave:fenced_me_in` | 1 | 1,7 % |
| `<leer>` (LLM-Seite) | 2 | 3,3 % |
| **`price_too_high`** | **0** | **0 %** |

**Kein einziges Angebot wurde am Preis abgelehnt.** Alle 27 zahlungstragenden Angebote passieren die
Prüfung jetzt — das ist die Wirkung von AL-93, und sie braucht keine Grundlinie, weil vorher **alle 27**
verworfen wurden.

## 3. Replikation: die 51,9 % sind belastbar

| | Angebote | mit Zahlung |
|---|---|---|
| #171 | 52 | 27 = **51,9 %** |
| #172 | 52 | 27 = **51,9 %** |

Zwei unabhängige Läufe, verschiedene Partien, **exakt derselbe Anteil**. Die Neigung des Modells,
Schiffe in den Term zu schreiben, ist stabil — die Zahl aus #171 ist damit repliziert statt geschätzt.

## 4. Der neue Engpass: der Angreifer-Veto

Nach dem Wegfall der Zahlungssperre ist **`attacks_me_now` mit 55 % der mit Abstand häufigste
Ablehnungsgrund** — AL-77, die Zehn-Runden-Sperre nach einem Angriff.

Das ist genau der Ertrag der Protokollierung aus Schritt 1: die Regel, die vorher die Hälfte verwarf, ist
weg, und das Log zeigt sofort, was als Nächstes bremst. Ob das zu streng ist, ist eine eigene Frage —
#152 hat die Sperre bewusst von „nie vergeben" auf zehn Runden gesetzt, und am gemischten Tisch greift
sie offenbar häufig, weil dort mehr angegriffen wird als in reinen Heuristik-Partien.

## 5. ⚠ Was NICHT gemessen ist

- **Jede Änderung der Paktquote.** Siehe Abschnitt 1. Die Zahlen (HEU-LLM 25,9 % → 18,7 %) stehen im
  Rohmaterial, sind aber nicht zuschreibbar.
- **Der Ausgang.** LLM 3 · Heuristik 3 · Timeout 2 — bei acht nichtdeterministischen Partien keine
  Aussage.
- **Ob die Heuristik durch Zahlungen schwächer wird.** `price_too_high` feuert nie, also zahlt sie auch
  nie mehr als 20 % — der Deckel ist ungetestet, weil er nie erreicht wurde.

## 6. Methodische Lehre

⚠ **Vor einem gepaarten Vergleich prüfen, ob das System überhaupt deterministisch ist.** Für die
Heuristik-Serien gilt das (gleiche Seeds → bitgleiche Ergebnisse, wiederholt nachgewiesen); für den
LLM-Zweig gilt es **nicht**, und ich habe zwei Läufe à 6 Stunden angesetzt, ohne das zu prüfen. Ein
Sampling-Seed im Request wäre die Reparatur — llama.cpp nimmt `seed` entgegen.

## Reproduzieren

```
WRS_SCRATCH=<dir> WRS_SIM_BIN=exports/wrs_sim python3 tools/run_mixed_table.py mixed172
```
