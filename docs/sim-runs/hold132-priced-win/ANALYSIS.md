# Der bezahlte geteilte Sieg (#132–#135) — das Risiko blieb aus, die Entscheidung kam (2026-08-05)

**Aufbau.** 5 Seeds × 2 Arme, 5 Spieler, gleiche Rotation, dom60, geteilter Sieg an, small, max. 80
Runden. Binary `exports/wrs_sim_hold132`, **11,8 h, 0 Heuristik-Fallbacks**.
Direkt vergleichbar mit `docs/sim-runs/blocs5-al72` (gleicher Aufbau, ohne die neuen Regeln).

⚠ **Vier Änderungen zugleich**, nicht einzeln isoliert: #131 (keine Fusion), #132 (Haltedauer,
Bestätigungsrunde, Cliquenpflicht), #133 (Prompt), #135 (ohne geteilten Sieg gesperrt — hier inaktiv).
Die Frage ist „verhält sich das neue Regelwerk vernünftig", nicht „welche Regel wirkt wie".

---

## 1. Das Hauptrisiko ist ausgeblieben

|  | vorher | jetzt |
|---|---|---|
| geteilte Siege (blocs) | 4 von 5 | **4 von 5** |
| Zeitabläufe (blocs) | 1 | **0** |
| Ø Runden (blocs) | 32,6 | **41,6** |

Die Sorge war, `SHARED_WIN_MIN_HOLD_TURNS = 5` könnte geteilte Siege **verhindern** statt sie zu
verteuern. Sie tut es nicht: gleich viele Siege, der eine Zeitablauf ist sogar verschwunden. Die Spiele
laufen **neun Runden länger** — genau das, was eine Fünf-Runden-Frist tun soll.

## 2. Die Entscheidung findet jetzt statt

| Kündigungen (blocs) | vorher | jetzt |
|---|---|---|
| | 5 | **15** |

**Verdreifacht.** Das ist der Kern von #132: aus einem verbotenen Zug wurde ein Zug mit Preis, und er wird
getroffen. Dazu erstmals ein **Solo-Sieg im blocs-Arm** (s45, T56) — jemand ist ausgestiegen und hat allein
gewonnen, was unter der alten Kappe nicht vorkam.

## 3. Die Haltedauer wird gewogen, nicht nur gelesen

**79 von 699** Diplomatie-Begründungen (11 %) nennen sie. Wörtlich:

- *„Keep p4 alliance stable… **No reason to break yet (breaking costs 5 turns notice** and loses…)"*
- *„Keep p3 pact for now to secure flank… **Breaking takes**…"*

Das ist die Frist als **Kostenposten in einer Abwägung**, nicht als Regelzitat.

## 4. Der pairs-Arm zum Vergleich

| | vorher | jetzt |
|---|---|---|
| geteilte Siege | 3 von 5 | 2 von 5 |
| Zeitabläufe | 2 | 3 |
| Ø Runden | 47,2 | 49,4 |

Leicht schlechter, aber bei fünf Spielen nicht zu unterscheiden. Wichtig ist nur, dass die Haltedauer den
paarweisen Arm nicht auffällig härter trifft als den Block-Arm — sie gilt beiden.

## ⚠ Was das nicht sagt

Fünf Spiele je Arm. Die Arme sind **nicht gepaart** — andere Regeln erzeugen andere Bretter, vergleichbar
sind die Quoten. Und die Verdreifachung der Kündigungen ist ein Verhältnis auf 15 gegen 5 Ereignissen:
Richtung, nicht Größe.

Vor allem: **welche der vier Änderungen das bewirkt, sagt dieser Lauf nicht.** Die Haltedauer ist die
naheliegende Erklärung für längere Spiele und mehr Kündigungen, aber #131 (keine Fusion) und #133 (Prompt)
liefen mit.

## Reproduzieren

`RUN_TAG=hold132 PLAYERS=5 MAXT=60 WRS_SIM_BIN=exports/wrs_sim_hold132 python3 tools/run_blocs_ab.py`.
Fallbackzahlen je Spiel im `manifest.json`.
