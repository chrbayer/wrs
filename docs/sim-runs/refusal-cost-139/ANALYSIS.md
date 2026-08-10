# Ein Nein kostet den Fragenden etwas (2026-08-10)

**Frage.** #139 Punkt 3: nach einer Ablehnung gibt es keine Sperrfrist — wer abgewiesen wird, darf in der
nächsten Runde erneut fragen, beliebig oft. Einzige Bremse war `bloc_busy`.

Das war ein Randfall, solange Angebote nur **abliefen**. Seit #155 der Heuristik eingehende Angebote
überhaupt zeigt, ist die Ablehnung der **häufigste** Ausgang im ganzen Diplomatiepfad.

**Aufbau.** 1600 Spiele gegen `hdip-167-final` (identische Seeds, dieselbe Fassung plus AL-91).

---

## Ergebnis

| Trichter, frisches Paar | vorher | nachher |
|---|---|---|
| Verhandlungen begonnen | 9022 | **8216 (−9 %)** |
| davon zum Pakt geführt | 14,7 % | **15,8 %** |
| Abbrüche | 4276 | **3327 (−22 %)** |
| Abläufe | 3093 | 3271 |

| (Diplo-Arm, 800 Spiele) | vorher | nachher |
|---|---|---|
| Pakte geschlossen | 1540 | 1526 |
| geteilte Siege | 335 | 330 |
| Zeitabläufe | 380 | 387 |
| Dreierblöcke | 129 | 130 |
| Median Runden bis Kündigung | 6 | 6 |

Kontrollarm ohne Diplomatie: **626 in beiden**, bitgleich.

**Rund 800 vergebliche Verhandlungen weniger**, und die Erfolgsquote je Versuch steigt — es wird nicht
weniger erreicht, es wird weniger ins Leere gefragt. Die Ausgänge stehen still.

## ⚠ Was der Lauf nicht misst

Die **zweite** Hälfte von #139 — die Ablehnung als Marke an der Option (`said-no-t14`) — wirkt nur im
LLM-Zweig und ist hier nicht enthalten. Ihre Häufigkeit folgt aber aus denselben Zahlen: 3327 Ablehnungen
auf 800 Spiele sind gut vier je Spiel, jede erzeugt einen Vermerk.

⚠ **Und genau deshalb ist die Marke befristet.** `refused_by` vergisst nie; ohne Fenster stünde sie im
Spätspiel an *jedem* Kandidaten — die Tapete, die #120/#123 gemessen als wirkungslos entlarvt haben.
`ALLY_REFUSAL_MEMORY_TURNS = 15` ist länger als die Sperrfrist (sonst wäre die Marke nie sichtbar, weil
die Option so lange verborgen ist) und läuft ab. Beide Grenzen sind im `situ`-Test zugesichert.
