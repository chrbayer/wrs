# Wird ein verlassener Pakt sofort wieder geschlossen? Drei Löcher, zwei geschlossen (2026-08-10)

**Frage (Nutzer).** Sind Ausgangs- und **Wiedereintritts**bedingung aufeinander abgestimmt? Ein Bündnis,
das ohne Änderung der äußeren Umstände sofort wieder zustande kommt, ist kein Entschluss, sondern ein
Zyklus.

**Aufbau.** Gemessen an den bereits archivierten Läufen — kein neuer Simulationslauf nötig, um die Frage
zu *stellen*. `tools/analyze_pact_cycles.py` paart je Spiel `dissolved` mit dem nächsten `formed`
desselben Paares. Gemessen wird ab der **Auflösung**, nicht ab der Kündigung: dazwischen liegt die Frist,
in der ohnehin nichts geht.

⚠ Paare **pro Spiel**, nie über Spiele hinweg — `al_0` existiert in jedem Spiel (der Fehler, der bei #154
„28 verschiedene Verhandlungen" erzeugte).

---

## 1. Die gute Nachricht zuerst: strukturell hält es

Seit #151 fragt der Eingang die **echte** Kündigungsregel (`_would_leave_at_once` → `_terminate_reason`).
Solange der Grund fortbesteht, verweigert der Eingang den Wiedereintritt von selbst — für **jeden** der
fünf Gründe, nicht nur für den Größenvergleich. Das ist der eigentliche Schutz, und er ist es, der die
Frage überhaupt beantwortbar macht.

Sichtbar in der Zahl: Wiederabschlüsse desselben Paares gingen von **14,2 % (vor #160) auf 7,8 %** zurück,
ohne dass jemand an der Sperrfrist gedreht hätte. Die schärfere Kündigungsregel hat den Zyklus mit
verkleinert.

## 2. Drei Löcher — und die Daten trennen sie sauber

| Lücke Auflösung→Neuabschluss | Fälle (vor #166) | Signatur |
|---|---|---|
| **0–1 Runden** | **8** | **8 von 8** hatten einen Kündigenden mit **mehr als einem Pakt** |
| **genau 5** | **19** | nur 3 im Block — **16 von 19** einfache Paare |
| 6+ | 94 | breit gestreut, unauffällig |

**Loch A — der Austritt ist blockweit, die Sperrfrist war es nicht.** AL-22a/Stufe 3′d: eine Kündigung
setzt **jeden** Pakt des Austretenden unter Frist. Beide Schreiber von AL-63 vermerkten die Abkühlzeit
aber nur für den *einen* Partner, dessen `alliance_id` in der Aktion stand. In einem Dreierblock war der
zweite Ex-Partner damit **sofort** wieder verfügbar. Die Signatur ist eindeutig: **8 von 8**.

**Loch B — im Mehrspieler wurde gar keine geschrieben.** `game_session._handle_alliance_terminate()` hat
nie eine Abkühlzeit vermerkt. #105 hatte das Loch im SP-Anwendungspfad geschlossen und diesen Zweig nie
angefasst: ein LLM-Spieler im MP konnte einen Pakt verlassen und im Moment der Auflösung neu schließen.
Dieselbe Form wie #45/#114 — eine Regel, die in einem Pfad lebt und im anderen fehlt.

**Loch C — die Sperrfrist läuft ab der KÜNDIGUNG, nicht ab der Auflösung.** `ALLIANCE_COOLDOWN_TURNS = 10`
wird auf `current_turn` bei der Kündigung addiert; die Frist (`notice_rounds`, Vorgabe 5) läuft darin mit.
Nach der Auflösung bleiben also 5 Runden übrig — und **genau dort liegt der Gipfel von 19**. Bei einer
verhandelten Frist von 10 oder mehr ist die Abkühlzeit beim Auflösen bereits abgelaufen und wirkt gar
nicht mehr.

## 3. Was #166 repariert (A und B)

Die Abkühlzeit wird jetzt dort geschrieben, **wo der Pakt tatsächlich stirbt** — im Kaskadendurchlauf
beider Maschinen (`main._hotseat_alliance_terminate`, `game_session._handle_alliance_terminate`), für
jeden aufgelösten Pakt. Am Aufrufort kann sie damit keinen mehr übersehen.

| (Diplo-Arm, 800 Spiele) | vor #166 | nach #166 |
|---|---|---|
| Wiederabschluss desselben Paares | 121 (7,8 %) | **114 (7,3 %)** |
| davon **binnen 1 Runde** | **8** | **0** |
| Pakte geschlossen | 1560 | 1553 |
| geteilte Siege | 341 | 340 |
| Zeitabläufe | 380 | 378 |
| Dreierblöcke | 128 | 128 |

Kontrollarm ohne Diplomatie: **626 in beiden**, bitgleich. Der Ausgang bewegt sich nicht — die Reparatur
trifft genau das, was sie treffen soll, und sonst nichts.

## 4. ⚠ Loch C ist NICHT repariert — das ist eine Entwurfsfrage

Nach Ihrem eigenen Maßstab („ohne Änderung der äußeren Umstände nicht sofort wieder") ist C ein Defekt:
mit einer verhandelten Frist ≥ 10 gibt es faktisch keine Abkühlzeit. Es ist aber auch verteidigbar — wer
eine lange Frist aushandelt, hat bereits gewartet.

Die Reparatur wäre klein (die Abkühlzeit beim **Auflösen** setzen statt beim Kündigen) und **verschiebt
die Balance**: Frist und Abkühlzeit addieren sich dann, statt sich zu überlappen. Der Gipfel von 19 bei
Lücke 5 zeigt, wie viel daran hängt. Deshalb nicht stillschweigend mitgebaut. → ToDo **#167**

## Reproduzieren

```
GAMES=200 MAXT=80 RUN_TAG=hdip-166 WRS_SIM_BIN=exports/wrs_sim \
  python3 tools/run_heuristic_diplomacy_ab.py
python3 tools/analyze_pact_cycles.py <vorher> <nachher>
```
