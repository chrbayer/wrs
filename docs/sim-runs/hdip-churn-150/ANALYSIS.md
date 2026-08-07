# Die Fluktuation halbiert — der Maßwechsel war die Ursache (2026-08-05)

**Aufbau.** Gepaartes A/B auf `--heuristic-diplomacy`, vier zyklische Taktik-Rotationen (BALANCE §17a),
200 Spiele je Rotation und Arm = **800 je Arm, 1600 insgesamt**. 4 Spieler, small, dom60, geteilter Sieg
an, max. 80 Runden. Binary `exports/wrs_sim_hdip4`. **3,6 Minuten** (acht Arme parallel).

Vergleichsreihe: `docs/sim-runs/hdip-ab-143` (Ausgangsstand) sowie zwei nicht archivierte Zwischenstände
mit #147 und #149, deren Zahlen unten mitgeführt sind.

---

## 1. Was sich bewegt hat

| (Diplo-Arm, 800 Spiele) | Ausgang | +#147 | +#149 | **+#150** |
|---|---|---|---|---|
| Median Runden bis Kündigung | 1 | 1 | 1 | **5** |
| binnen 1 Runde gekündigt | 56 % | 55 % | 56 % | **26 %** |
| vor der 5-Runden-Schwelle | 76 % | 76 % | 76 % | **40 %** |
| Pakte, die nie gekündigt werden | 13 % | – | – | **18 %** |
| Pakte geschlossen | 942 | 896 | 858 | 799 |
| Kündigungen | 821 | 779 | 737 | 653 |
| **geteilte Siege** | 114 | 111 | 114 | **136** |
| Zeitabläufe | 554 | 556 | 547 | **528** |

**Die Fluktuation ist halbiert**, und die Pakte überleben jetzt im Median genau die Haltedauer, die ein
geteilter Sieg verlangt (`SHARED_WIN_MIN_HOLD_TURNS = 5`). Der Anteil, der **vor** dieser Schwelle endet,
fällt von 76 % auf 40 %. Entsprechend **19 % mehr geteilte Siege** und weniger Zeitabläufe.

## 2. Warum die beiden Vorgänger nichts bewirkten

#147 und #149 richteten Eintritt und Austritt auf **Sterne** aus. Der Auslöser wurde aber in **Flotten**
gemessen (`partner_str > own_str * 1.5`) und stand als erste Prüfung der Funktion. Eine Sonde über 60
Spiele zeigte es in einem Lauf:

| Kündigungsgrund | Auslösungen |
|---|---|
| Flottenstärke | **46 von 62** |
| Größenverhältnis (Sterne) | 16 |
| alle übrigen zusammen | **0** |

⚠ **Meine Vermutung war eine andere** — „Partner ist mit einem gescouteten Spieler verbündet" — und die
feuert **null Mal**. Zwei Reparaturen ohne Wirkung waren der Preis dafür, vorher nicht gemessen zu haben;
die dritte saß, weil die Sonde vor dem Eingriff kam.

⚠ **Und „ersatzlos streichen" wäre falsch gewesen**: `al69_test` verlangt die Regel namentlich (AL-62
Selbstschutz, ausdrücklich für jede Persona). Ausgeliefert ist deshalb ein **Maßwechsel** — der
Selbstschutz lebt in `_lead_bar` weiter, in Sternen, mit FORTRESS bei 1,5 statt Unendlich. Daraus wird
eine Staffel (BALANCED 1,25 · FORTRESS 1,5 · ECONOMY 1,6), und der Eingang spiegelt sie umsonst, weil
beide Seiten dieselbe Funktion fragen.

## 3. Die Kontrolle

Der Arm **ohne** Diplomatie ist **bitgleich** zur ersten Serie: 76,5 Runden, 626 Zeitabläufe, Alleinsiege
88 / 22 / 37 / 30. Das belegt zweierlei — die Änderungen berühren ausschließlich den Diplomatie-Pfad, und
die Parallelisierung der acht Arme hat am Ergebnis nichts verändert.

⚠ **Korrektur (2026-08-07):** hier stand **623**. Die archivierten `summary-rot*-none.json` dieses Laufs
summieren sich auf **626**, ebenso die von `hdip-ab-143` und `hdip-cons151`. Die Aussage „bitgleich" war
richtig, die Zahl abgeschrieben — und sie hat mich beim nächsten Lauf eine halbe Stunde Fehlersuche in
einem Arm gekostet, der nie ein Problem hatte.

## 4. Punkte nach 3/1/0

| | jetzt | Ausgang |
|---|---|---|
| BALANCED | 0,366 | 0,326 |
| FORTRESS | 0,199 | 0,201 |
| ECONOMY | 0,188 | 0,166 |
| RUSH *(ohne Diplomatie)* | 0,098 | 0,086 |

Alle vier steigen leicht, auch RUSH — dessen eigene Regeln unverändert sind. Es profitiert davon, dass die
anderen weniger Zeit mit dem Schließen und Brechen von Pakten verbringen. **Der Abstand zwischen den
Personas bleibt** (0,366 gegen 0,188), die Staffel aus #141/#142 ist also nicht eingeebnet worden.

## ⚠ Was offen bleibt

- **26 % binnen einer Runde** sind immer noch viel. Der Rest kommt jetzt aus dem Größenverhältnis, das am
  Eingang zwar geprüft wird — aber gegen den Zustand **beim Abschluss**; ein Partner, der in der Runde
  danach erobert, überschreitet die Schwelle sofort.
- **Der LLM-Zweig ist unberührt.** #148 hält fest, dass dort dieselbe Abstimmung fehlt und zwei der vier
  Gründe wegen der Ereignisform gar nicht feuern, wenn die Lage schon beim Abschluss bestand.

## Reproduzieren

`GAMES=200 MAXT=80 RUN_TAG=hdip-fix3 WRS_SIM_BIN=exports/wrs_sim_hdip4 python3
tools/run_heuristic_diplomacy_ab.py`. Archiviert sind Manifest, die acht `summary.json` und
`per-game.jsonl` mit einer Zeile je Spiel **samt Paktlebensläufen** (`formed` und Runden bis zur
Kündigung), damit die Fluktuationszahlen ohne die 200 MB Rohdaten nachrechenbar bleiben.
