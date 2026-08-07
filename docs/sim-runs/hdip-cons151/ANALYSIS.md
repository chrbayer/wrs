# Ein- und Ausgang vollständig abgeglichen — und die Fluktuation bewegt sich NICHT (2026-08-07)

**Aufbau.** Identisch zu `hdip-churn-150`: gepaartes A/B auf `--heuristic-diplomacy`, vier zyklische
Taktik-Rotationen (BALANCE §17a), 200 Spiele je Rotation und Arm = **800 je Arm, 1600 insgesamt**.
4 Spieler, small, dom60, geteilter Sieg an, max. 80 Runden. Binary `exports/wrs_sim_hdip5`, 3,6 Minuten.

---

## 1. Das Ergebnis zuerst, weil es negativ ist

| (Diplo-Arm, 800 Spiele) | #150 | **#151** |
|---|---|---|
| Pakte geschlossen | 799 | **753** |
| Median Runden bis Kündigung | 5 | **5** |
| binnen 1 Runde gekündigt *(je Kündigung)* | 26,5 % | **27,3 %** |
| vor der 5-Runden-Schwelle *(je Kündigung)* | 40,1 % | **43,3 %** |
| nie gekündigt | 18,3 % | **18,2 %** |
| geteilte Siege | 136 | **129** |
| Zeitabläufe | 528 | **540** |

**Die vollständige Abstimmung von Ein- und Ausgang senkt die Fluktuation um nichts.** Die kleinen
Verschlechterungen liegen im Rauschen (7 bzw. 12 Spiele bei Erwartungswerten um 130 und 530), aber eine
Verbesserung ist hier nirgends.

⚠ **Das war vorhersehbar, und es stand schon im Vorgängerbericht.** `hdip-churn-150`, Abschnitt „Was
offen bleibt": *der Rest kommt aus dem Größenverhältnis, das am Eingang zwar geprüft wird — aber gegen den
Zustand beim Abschluss; ein Partner, der in der Runde danach erobert, überschreitet die Schwelle sofort.*
Ein Widerspruch zwischen zwei Regeln lässt sich abstellen; ein Brett, das sich **ändert**, nicht. Die
restlichen 27 % sind kein Widerspruch, sondern ein Zustandswechsel — dieselbe Regel, neue Lage.

## 2. Was der Lauf trotzdem wert war

Die Änderung war als Kohärenzarbeit begonnen, nicht als Fluktuationsfix, und dabei kamen vier Defekte
heraus, die keine Messung je gezeigt hätte, weil sie sich alle als **Nullen** tarnen:

| Befund | wie er aussah | wie er gefunden wurde |
|---|---|---|
| Zaunregel (2) fragte `border.is_empty()` — „ich grenze an NIEMANDEN", Verbündete mitgezählt | feuerte 0 von 62 | Abdeckungszähler der neuen Prüfung |
| Regel (3) „schwächerer Rivale frei" bekam durch #149 die Bedingung von Regel (1), die vorher zurückkehrt | feuerte 0 von 11664 | dito |
| Beschwerderegel las „mit einem gescouteten Spieler verbündet" als Feindschaft | feuerte 0 — weil Dreierblöcke nie entstanden | Codelesen, dann Fixture |
| Eingang prüfte die beiden **Endspiel**-Gründe gar nicht | 1005 widersprüchliche Bretter | Eigenschaftsprüfung |

Ein Grund, der nie feuert, und ein Grund, den es nicht gibt, sehen von außen gleich aus. Genau deshalb hat
die Prüfung jetzt einen **Abdeckungszähler**: sie scheitert, wenn ein Ausgangsgrund von keinem Brett
erreicht wird.

## 3. Der Kontrollarm — und eine Korrektur am Vorgängerbericht

Der Arm **ohne** Diplomatie: **626 Zeitabläufe**, exakt wie in `hdip-churn-150` und `hdip-ab-143`. Alle
drei Serien sind hier bitgleich.

⚠ `hdip-churn-150/ANALYSIS.md` nannte **623** — das war ein Übertragungsfehler von mir; die dort
archivierten `summary-rot*-none.json` sagen 626. Die Aussage („bitgleich") stimmte, die Zahl nicht. Im
Vorgängerbericht korrigiert.

## 4. Blöcke entstehen weiterhin praktisch nicht

| | #150 | #151 |
|---|---|---|
| Spiele mit einem Dreierblock | 2 von 800 | **1 von 800** |
| Spiele mit einem Viererblock | 0 | **0** |

Die Beschwerderegel hätte jeden Dreierblock in der Runde seiner Entstehung gesprengt — das ist repariert,
aber es war **nicht** der Grund, warum keine entstehen. Die Ursache liegt woanders (Eintrittsweg über eine
bilaterale Verhandlung je Mitglied, atomare Aufnahme) und ist damit **offen**. Für FUT-49, dessen ganze
Prämisse Blöcke sind, ist das der wichtigere Befund dieses Laufs.

## Reproduzieren

`GAMES=200 MAXT=80 RUN_TAG=hdip-cons151 WRS_SIM_BIN=exports/wrs_sim_hdip5 python3
tools/run_heuristic_diplomacy_ab.py`, Auswertung mit `python3 tools/analyze_hdip_churn.py <lauf>`.

⚠ **Die Prozente hängen am Nenner.** Der #150-Bericht rechnete „binnen 1 Runde" über die **Kündigungen**,
ein erster Entwurf dieses Berichts über **alle Pakte** — 26,5 % gegen 21,7 % für exakt dieselben Daten.
Die Tabelle oben nennt beide Läufe je Kündigung. `analyze_hdip_churn.py` weist beides aus, damit die
Verwechslung nicht ein drittes Mal passiert.

⚠ **Gemessen wird bis zur ENTSCHEIDUNG** (`terminate_initiated`), nicht bis zur Auflösung: dazwischen
liegt die Kündigungsfrist. Bis `dissolved` gerechnet ergäbe „0 % vor Runde 5" — wahr durch Bauart, nicht
durch Verhalten.
