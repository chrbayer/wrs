# Die Heuristik sah im Simulator keine eingehenden Angebote — ein fehlendes Argument (2026-08-09)

**Aufbau.** Gepaartes A/B auf `--heuristic-diplomacy`, vier zyklische Taktik-Rotationen (BALANCE §17a),
200 Spiele je Rotation und Arm = **800 je Arm, 1600 insgesamt**. 4 Spieler, small, dom60, geteilter Sieg
an, max. 80 Runden. Binary `exports/wrs_sim_hdip7`.

---

## 1. Der Fehler

`GameSession.compute_ai_decisions()` nimmt `p_negotiations`. **Vier** Aufrufstellen übergeben die offene
Verhandlungsliste. Die fünfte — `simulation_runner.gd:209`, also genau der Pfad, dessen einziger Zweck das
Messen ist — übergab sie **nicht**, und der Parameter hatte den Vorgabewert `[]`.

Folge: im Simulator lief die **Phase B** der Heuristik nie. Sie hat weder zugestimmt noch abgelehnt, weil
sie kein einziges eingehendes Angebot sah. Pakte entstanden nur, wenn zufällig **beide** Seiten einander
unabhängig ein Angebot machten.

⚠ **Der Vorgabewert ist die eigentliche Falle.** Er machte aus einem vergessenen Argument ein plausibles
Verhalten. Er ist jetzt entfernt — ohne ihn benennt der Compiler den Aufrufer, der ihn vergisst. Dieselbe
Form wie #45 (stummer Guard), FUT-47 A (vier Aufrufstellen) und #140 (Server verwarf jedes Angebot).

## 2. Wirkung

| (Diplo-Arm, 800 Spiele) | #152 | **#155** |
|---|---|---|
| Pakte geschlossen | 1032 | **1709** (+66 %) |
| **geteilte Siege** | 197 | **266** (+35 %) |
| Zeitabläufe | 484 | **425** |
| binnen 1 Runde gekündigt | 25 % | **22 %** |
| **Spiele mit einem Dreierblock** | **1** | **102** |
| Viererblock | 0 | 0 |

**Blöcke existieren jetzt.** Das war die offene Frage aus #152 und #153, und sie hatte nie mit den
Blockregeln zu tun.

| Blockbeitritt | #154-Stand | #155 |
|---|---|---|
| Verhandlungen begonnen | 117 | **558** |
| zum Pakt geführt | **0** | **166 (29,7 %)** |
| abgelaufen | 116 | 6 |

| Siegrate | #152 | #155 |
|---|---|---|
| BALANCED | 0,180 | 0,154 |
| FORTRESS | 0,106 | **0,158** |
| ECONOMY | 0,081 | 0,119 |
| **RUSH** *(ohne Diplomatie — eingebaute Kontrolle)* | 0,030 | 0,045 |

Kontrollarm ohne Diplomatie: **626 Zeitabläufe**, bitgleich zu allen Vorgängerserien.

## ⚠ 3. Eine Korrektur an `ledger-154`

Dort steht: *„Es wird nicht abgelehnt, es wird ausgesessen. Ein ,Nein' ist keine Handlung."* **Das war
falsch.** Die Ablehnung existierte als Handlung (`_compute_diplomacy_actions` liefert `cancel`, seit jeher)
— die KI bekam die Angebote im Simulator nur nie zu sehen. Aus 0 Abbrüchen wurden mit demselben Code
**5624**, und die Abläufe fielen von 8507 auf 3638.

Der Trichter aus #154 war trotzdem die Voraussetzung: erst als jede Verhandlung einen benannten Ausgang
hatte, fiel auf, dass `cancelled` **exakt null Mal** vorkam — eine Zahl, die es ohne AL-78 gar nicht gab.

## ⚠ 4. Was das für die früheren Läufe dieser Sitzung heißt

`hdip-churn-150`, `hdip-cons151`, `hdip-forgive152` und `ledger-154` wurden **alle** mit der blinden
Heuristik gemessen. Ihre **Vergleiche** bleiben gültig — beide Arme waren gleich blind — aber ihre
absoluten Diplomatiezahlen beschreiben ein Spiel, in dem nur beidseitige Angebote zustande kamen. Wo diese
Berichte „Blöcke entstehen praktisch nie" sagen, gilt das ab hier **nicht mehr**.

## Reproduzieren

`GAMES=200 MAXT=80 RUN_TAG=hdip-sighted155 WRS_SIM_BIN=exports/wrs_sim_hdip7 python3
tools/run_heuristic_diplomacy_ab.py`; Auswertung `tools/analyze_hdip_churn.py` und
`tools/analyze_alliance_funnel.py`.
