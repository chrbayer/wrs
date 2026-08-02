# Druckanzeige statt Gate (#117) + Begründung je Entscheidung (#119) — beide Arme (2026-08-02)

**Aufbau.** Zwei Arme, **gleicher Seed 42**, gleiche Karte, gleiche Startpositionen, gleiche
Persona→Slot-Rotation (`warlord, merchant, warden, opportunist`), dom60, 100 Runden.
Unterschied: **nur** `--allied-victory`. Binary `exports/wrs_sim_arms2`, Commit siehe `PIN.txt`.
Vorlauf ohne #117/#119: `docs/sim-runs/arms-shared-on-off`.

| | shared-on | shared-off |
|---|---|---|
| Ende | T12, geteilter Sieg | T62, Solo-Sieg |
| Eliminierungen | 0 | **0** |
| Entscheidungen | 48 | 235 |
| Pakte geschlossen | 3 | 5 |
| `affirm` | 2 | **25** |
| `terminate` | 1 | 4 |
| `dissolved_total_bloc` | 0 | 1 (T59) |

---

## 1. Die Hauptfrage ist beantwortet: **nein**, das Modell bricht nicht alles

Das war das benannte Risiko von #117 — ohne Gate könnte der #95-Modus zurückkehren, damals
**8 von 8 gebrochenen Pakten**. Gemessen im langen Arm: **25 `affirm` gegen 4 `terminate`**, also
rund **6:1 zugunsten des Haltens**. Im kurzen Arm 2:1. Die drei Stützen, die #95 nicht hatte, tragen
also: `affirm` als echter Zug, die ausgesprochene Vermutung *„STANDS unless you act"*, und der
quantifizierte Druck statt eines versteckten Angebots.

## 2. Und der Verrat sitzt jetzt dort, wo er hingehört

Die Kündigungen im shared-off-Arm fallen auf **T20, T38, T41, T58** — über das ganze Spiel verteilt,
und in diesem Lauf war zu **keinem** Zeitpunkt ein Spieler eliminiert. Der Verrat ist damit aus dem
Endspiel heraus in die Mitte der Partie gewandert. Genau das war die Forderung aus #116: *„der Verrat
sollte schon viel früher passieren, nicht erst wenn alle Gegner eliminiert sind."*

Am deutlichsten in einer einzigen Zeile, T14, warlord, bei einem `affirm`:

> *„Keep p2 stable to focus on crushing p3. **Break pact later when ready for p2.**"*

Das ist ein **terminierter Plan** — Halten als Zwischenschritt, nicht als Zustand. Ein binäres Gate
kann so etwas nicht ausdrücken; es hätte hier gar nicht ausgelöst.

## 3. Die Kündigungsfrist wird zum Argument — erstmals

Die Frist taucht in den Begründungen als **Kostenposten** auf, nicht als Randnotiz:

| Runde | Persona | Zug | Begründung |
|---|---|---|---|
| T19 | warden | affirm | *„breaking costs 5t notice and they are currently aggressive"* |
| T41 | merchant | affirm | *„It's too early to break (5t notice), and we need their staging area at S4"* |
| T41 | warden | terminate | *„Notice period binds us for 5 turns, **but we can win before it matters**"* |

Die dritte Zeile ist die interessanteste: das Modell rechnet die Frist gegen den erwarteten
Siegzeitpunkt auf. Das ist der Kern von FUT-49 — die Laufzeit als Verhandlungsachse — und er kommt
hier ohne weiteres Zutun an.

⚠ **Ein Missverständnis dagegen bei T58** (opportunist, terminate):
*„Exploit the 5t notice period to attack p2's weaker systems before they can fully reinforce."*
Das geht **nicht**: `_alliance_binds()` (AL-23a) hält den Pakt während der Frist ausdrücklich
bindend, und der Prompt sagt es auch (*„during which the pact still binds you both"*). 3 von 4
Kündigungsbegründungen behandeln die Frist korrekt, eine liest sie als Angriffsfenster. Kein Defekt,
aber ein Hinweis, dass die Zeile beim Kündigen selbst wiederholt gehören könnte statt nur im Regelteil.

## 4. ⚠ Die Druckanzeige **zum Bündnis hin** wirkt nicht

Das ist der negative Befund des Laufs, und er ist sauber, weil er in beiden Armen gleich ausfällt.
`ally_pressure` gegen `seek_ally`, aufgeteilt danach, ob der Spieler schon verbündet war:

| | ja bei Druck | ja ohne Druck |
|---|---|---|
| shared-off, ohne Pakt | 5/80 = **6 %** | 2/42 = **5 %** |
| shared-off, schon verbündet | 6/102 = **6 %** | 1/11 = 9 % |

**Der Druck verschiebt die Antwort nicht.** Dazu kommt: er liegt im langen Arm an **182 von 235
Zügen (77 %)** an. Ein Signal, das drei von vier Runden feuert, ist kein Ereignis mehr, sondern ein
Hintergrundrauschen — **exakt der Defekt, den #106 auf der Kündigungsseite beseitigt hat** (ein
*Zustand* als Gate statt eines *Ereignisses*). Auf der Eingangsseite steckt er noch drin.

Der Arm shared-on hat für diese Frage zu kleine Zellen (3 / 28 / 16 / 1) und wird nicht gewertet.

## 5. Die `why`-Felder tragen — 100 % Abdeckung, und sie sagen etwas

Alle 43 Diplomatie-Aktionen (5+5+1+2 und 7+6+25+4) führen ihre eigene Begründung; kein leeres Feld,
kein Fallback. Inhaltlich sind sie überwiegend **zweckgebunden im Sinne von #110** — das Bündnis
kauft eine Front frei:

- *„Keep p1 alliance to close their border (3 systems) while we crush p0. Breaking now risks p1 attacking our weak flank during the assault on S4."* (T39)
- *„p3 is hostile but alliance binds us; keeping it prevents them from attacking S6/S7 while we strike neutrals."* (T13)
- *„p1 is most aggressive (10 attacks); allying with p3 or p2 frees the NW front."* (T35, `ally_why`)
- *„We are weaker (dom 0.92); a pact with p2 buys time/production to crush them solo."* (T59, `ally_why`)

Die letzten beiden zitieren **Zahlen aus dem Prompt** (Angriffszähler aus dem Ledger, eigene
Dominanz) — das Format aus #115 kommt an.

⚠ **Slot-Konfundierung:** 18 der 25 `affirm` stammen von *warden*. Das ist der Spieler, der in diesem
Seed lange lebt und lange verbündet ist — **keine Aussage über die Persona.** Für Persona-Fragen
gilt weiter BALANCE §17a (slot-rotiert), siehe #111.

## 6. Zwischen den Armen

Anders als beim Vorlauf unterscheidet sich das Bündnis*verhalten* jetzt deutlich — aber das ist
fast vollständig eine Frage der **Spiellänge** (12 gegen 62 Runden), nicht der Zielsetzung. Pro
Entscheidung gerechnet liegen `seek_ally`-Quote (21 % gegen 6 %) und Kündigungsanteil auseinander,
doch bei 48 Entscheidungen im kurzen Arm ist das nicht belastbar. **Ein Spiel je Arm: Richtung,
nicht Größe.**

## Reproduzieren

`WRS_SIM_BIN=exports/wrs_sim_arms2` und die beiden Aufrufe aus `PIN.txt`.
Auswertung: `tools/analyze_partner_citations.py`; die Tabellen aus §4 stammen aus einer
Ad-hoc-Auszählung über `llm_eval-*.jsonl` (`doctrine.seek_ally` × `ally_pressure` ×
Mitgliedschaft, rekonstruiert aus `formed`/`dissolved` in `games-*.jsonl`).

⚠ **`seek_ally` steht nicht als eigenes Feld im Eval-Log**, sondern nur innerhalb von `doctrine`.
Für §4 reicht das; wer nur die Diplomatie-Aktionen liest, kann ein „Ja ohne Vorschlag" jedoch nicht
von einem „Nein" unterscheiden. Beim nächsten Eingriff mitziehen.
