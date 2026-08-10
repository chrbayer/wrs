# Sperrfrist ab Auflösung statt ab Kündigung — die Regel tut endlich, was sie sagt (2026-08-10)

**Frage (Nutzer).** Wie ändert sich der Spielverlauf, wenn die Abkühlzeit erst ab dem **tatsächlichen
Auslaufen** des Pakts zählt statt ab der Kündigung?

**Aufbau.** Eine Binary, zwei Arme über `WRS_ABLATE=cooldown_from_dissolution`. Je 1600 Spiele (4
zyklische Taktik-Rotationen × 200 × Diplo/Kontroll-Arm, BALANCE §17a), identische Seeds. Die
Auslieferung bleibt unverändert — der Schalter schaltet die Alternative **ein**, die Vorgabe ist der
heutige Stand.

⚠ **Der Arm „ab Kündigung" reproduziert `hdip-166` auf jeder Kennzahl exakt** (1553 Pakte, 1014
Kündigungen, 340 geteilte Siege, 378 Zeitabläufe, 128 Dreierblöcke, Kontrollarm 626). Erst danach ist die
zweite Spalte etwas wert.

---

## 1. Warum es überhaupt einen Unterschied macht

`ALLIANCE_COOLDOWN_TURNS = 10` wurde auf die Runde der **Kündigung** addiert. Die Kündigungsfrist
(`notice_rounds`, Vorgabe 5) läuft darin mit — nach der Auflösung blieben also 5 Runden. Bei einer
verhandelten Frist ≥ 10 war die Abkühlzeit beim Auflösen schon abgelaufen und wirkte **gar nicht**.

## 2. Das Ergebnis: die Verteilung, nicht der Ausgang

| Runden zwischen Auflösung und Neuabschluss | ab Kündigung | ab Auflösung |
|---|---|---|
| **vor Runde 10** | **19** (alle bei genau 5) | **0** |
| ab Runde 10 | 95 | 96 |
| **Wiederabschlüsse gesamt** | **114 (7,3 %)** | **96 (6,2 %)** |

**Der Gipfel bei genau 5 verschwindet vollständig.** In der zweiten Spalte gibt es vor Ablauf der vollen
Sperrfrist keinen einzigen Wiederabschluss — die Regel hält, was ihr Name verspricht.

| (Diplo-Arm, 800 Spiele) | ab Kündigung | ab Auflösung |
|---|---|---|
| Pakte geschlossen | 1553 | 1540 |
| Kündigungen | 1014 | 1006 |
| binnen 1 Runde gekündigt | 1 % | 1 % |
| vor der 5-Runden-Schwelle | 20 % | 20 % |
| Median Runden bis Kündigung | 6 | 6 |
| nie gekündigt | 35 % | 35 % |
| geteilte Siege | 340 | 335 |
| Zeitabläufe | 378 | 380 |
| Dreierblöcke | 128 | 129 |

Kontrollarm ohne Diplomatie: **626 in beiden**, bitgleich.

| Siegrate | ab Kündigung | ab Auflösung |
|---|---|---|
| BALANCED | 0,204 | 0,204 |
| FORTRESS | 0,169 | 0,166 |
| ECONOMY | 0,126 | 0,125 |
| RUSH *(ohne Diplomatie — Kontrolle)* | 0,031 | 0,033 |

## 3. Wie das zu lesen ist

**Der Spielverlauf ändert sich kaum.** 13 Pakte weniger von 1553 (−0,8 %), geteilte Siege 340 gegen 335,
Zeitabläufe 378 gegen 380 — alles im Rauschen, und keine Persona bewegt sich um mehr als 0,003.

**Was sich ändert, ist genau die Eigenschaft, um die es ging.** Vorher konnte ein Paar den Pakt fünf
Runden nach der Auflösung erneut schließen, obwohl die Sperrfrist zehn Runden lautet — und bei einer
langen verhandelten Frist sofort. Nachher gilt die Sperrfrist so, wie sie dasteht.

⚠ **Das ist deshalb ein ungewöhnlich billiger Kandidat:** die Änderung kostet praktisch nichts und macht
eine Regel ehrlich, die heute etwas anderes tut als sie sagt. Anders als bei #160 gibt es hier **keine**
Balance-Verschiebung, die man abwägen müsste — die Befürchtung aus `pact-cycles-166` („Frist und
Abkühlzeit addieren sich dann") trifft rechnerisch zu, ist aber am Ergebnis nicht messbar.

⚠ **Was der Lauf NICHT sagt:** er misst die Heuristik. Ein LLM-Spieler verhandelt Fristen anders (die
Heuristik sendet nach AI-70 keine eigenen Terme), und gerade bei langen Fristen ist der Effekt
naturgemäß größer. Der Befund ist eine Untergrenze, keine Obergrenze.

## 4. Nachtrag (Vorgabe umgestellt, Nutzerentscheidung)

Beim Umstellen kam heraus, dass die Sperrfrist an **drei** Stellen geschrieben wurde, nicht an einer:
`AiController._compute_diplomacy_actions` (Entscheidungszeit), `main._apply_diplomacy_actions` (der
#105-Fix) und die Kaskade aus AL-89. Der Schalter griff zunächst nicht, weil die ersten beiden weiter zur
Kündigungszeit schrieben.

⚠ **Die Messung oben bleibt trotzdem gültig:** der spätere Schreibvorgang überschrieb den früheren mit dem
größeren Wert, der Arm hatte also die gemeinte Semantik. Nachgeprüft statt behauptet — die ausgelieferte,
auf einen Schreiber aufgeräumte Fassung reproduziert `hdip-167-dissolution` **bitgenau**
(`shipped-reproduces-arm.txt`: 1540 Pakte, 1006 Kündigungen, 335 geteilte Siege, 380 Zeitabläufe,
129 Dreierblöcke, 96 Wiederabschlüsse, Kontrollarm 626).

## Reproduzieren

```
# ⚠ Der Schalter ist seit der Umstellung INVERTIERT: die Auflösungs-Zählung ist die Vorgabe,
# `cooldown_from_notice` stellt die alte wieder her. Die Läufe oben entstanden mit der
# umgekehrten Bezeichnung; die Arme selbst sind dieselben.
for arm in "notice:cooldown_from_notice" "dissolution:"; do
  GAMES=200 MAXT=80 RUN_TAG=hdip-167-${arm%%:*} WRS_SIM_BIN=exports/wrs_sim \
    WRS_ABLATE="${arm#*:}" python3 tools/run_heuristic_diplomacy_ab.py
done
python3 tools/analyze_pact_cycles.py <notice> <dissolution>
```
