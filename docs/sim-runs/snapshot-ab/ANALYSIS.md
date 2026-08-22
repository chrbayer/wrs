# Schnappschuss-Durchgang je Modell — vier Modelle unter derselben Grammatik

**Aufbau (ToDo #182).** 12 eingefrorene Bretter (4 Seeds × Runde 8/16/24), rein heuristisch erzeugt,
für jedes Modell identisch. Das LLM besetzt **jeden Slot einzeln**, die anderen drei Spieler bleiben
Heuristik — nur der gemessene Slot unterscheidet sich. Personas als lateinisches Quadrat: jede genau
dreimal je Slot (in Slot 2 zweimal für zwei Personas, weil dort zwei Bretter ohne p2 sind).
46 Entscheidungen, 55,4 min, **kein** Heuristik-Rückfall.

⚠ **Gemessen wird EINE Runde.** Ein Zug, der kurzfristig verliert, kann langfristig richtig sein; das
entscheidet dieses Werkzeug nicht. Die Materialbilanz wird protokolliert, aber nicht als Qualitätsmaß
verkauft.

⚠ **Die Gültigkeit der GEPARSTEN Züge ist zu 100 % tautologisch** und steht darum nirgends: der Parser
verwirft einen Vorschlag genau dann, wenn Quelle nicht eigen / Ziel nicht angreifbar / Quelle belegt /
zu wenig Schiffe. Gezählt wird, was das Modell **vorschlug** und was durchkam (`snapshot_raw.py`).
Gegenprobe: akzeptiert == `fleet_orders` der Engine in allen 46 Läufen.

---

## 1. Zwei Fehler mussten erst weg, bevor überhaupt gemessen werden konnte

| | vor #183 | nach #183 |
|---|---|---|
| Stufe 2, Dauer | **614 s** | 13,8–25,1 s |
| Stufe 2, Länge | 18 465 Zeichen (99,2 % Leerraum) | 227–643 |
| Vorschläge akzeptiert | **0 von 12** | 20 von 21 |

1. **Unbegrenztes `ws` in der Grammatik** (LM-99). `ws ::= [ \t\n]*` steht an jeder Fuge; an jeder
   durfte das Modell beliebig lange Leerraum erzeugen, nur das Token-Limit beendete den Zug. llama und
   qwen setzen von sich aus EOS und fielen nie hinein — der Fehler war **in unserer Grammatik**, nicht
   im Modell. Er erklärt rückwirkend auch den 56 925-Zeichen-Ausreißer im llama-Stufe-2-Lauf (#181).
2. **Freies `int` für System-IDs** (LM-100). Der Optionsblock nennt Systeme als `S6`, das Schema will
   die nackte `6`. llama und qwen leisten die Umsetzung, gemma wich auf `-1` aus — **jede** ID, alle
   Personas. Seit die legalen IDs in der Grammatik stehen, ist `-1` nicht erzeugbar.

## 2. Was gemma tut, wenn es kann

| | |
|---|---|
| Vorschläge | 80 auf 46 Entscheidungen |
| **akzeptiert** | **73 (91,2 %)** |
| verworfen: Quelle hat schon gesendet | 6 (7,5 %) |
| verworfen: zu wenig Schiffe | 1 (1,2 %) |
| leere Runden | 1 von 46 (2,2 %) |
| Flottenbefehle je Entscheidung | Median 2 |
| Produktionsumstellungen | Median 3, Summe 132 |
| Zeit je Entscheidung | Median 71,2 s |

**Kein einziger illegaler Zielwert** — das ist allerdings Konstruktion, nicht Verdienst: die Grammatik
lässt sie nicht mehr zu.

Der dominante Verlust ist jetzt **„eine Flotte je Quelle pro Runde"** (6 von 80). Diese Regel ist
zustandsabhängig über die Liste hinweg und in GBNF nicht ausdrückbar; sie kann nur im Prompt stehen
oder im Parser greifen. Wer die Quote heben will, muss dort ansetzen.

## 3. ⚠ Was NICHT vergleichbar ist

**llamas Durchgang (`ed0c68c`) lief unter der ALTEN Grammatik.** Seine 5 verworfenen Vorschläge
(„Quelle nicht in Besitz") können unter LM-100 gar nicht mehr entstehen. Die 91,9 % dort und die
91,2 % hier sehen ähnlich aus und **messen verschiedene Regelwerke** — sie gehören nicht in dieselbe
Tabelle. llama muss unter der neuen Grammatik wiederholt werden.

Ebenfalls offen: qwen-moe und qwen3.8 haben noch gar keinen Durchgang.

## 4. Was die Zahlen hier nicht hergeben

Persona- und Slot-Tabellen liegen bei (`snapshot_raw.py`, Abschnitte 3–4), sind mit n = 15–30
Vorschlägen aber **Kontrolle, kein Befund**. Slot 2 steht auf 100 %, Slot 1 auf 85,7 % — bei 19 bzw.
21 Vorschlägen ist das Rauschen.


---

# 5. gemma-4-26B-A4B (MoE) — erstes Modellpaar unter GLEICHER Grammatik

46 Entscheidungen, dieselben 12 Bretter, dieselbe Slot-Rotation, kein Rückfall. Beide gemma-Läufe
liefen unter LM-99 + LM-100, sind also **untereinander** vergleichbar (llama ist es nicht, §3).

| | dense 31B | MoE 26B-A4B |
|---|---|---|
| **Zeit je Entscheidung (Median)** | **71,2 s** | **18,8 s** |
| Gesamtdauer | 55,4 min | 14,1 min |
| Vorschläge | 80 | 82 |
| Vorschläge je Entscheidung | 1,74 | 1,78 |
| akzeptiert (gepoolt) | 73 (91,2 %) | 68 (82,9 %) |
| Flottenbefehle je Entsch. (Median) | 2 | 1 |
| Produktionsumstellungen (Median) | 3 | 2 |
| leere Runden | 1 / 46 | 1 / 46 |

## 5.1 Der einzige belastbare Unterschied ist die ZEIT

**3,8× schneller** bei praktisch gleicher Vorschlagsmenge (1,74 gegen 1,78 je Entscheidung). Das ist
über 46 gepaarte Bretter gemessen und nicht wegzudiskutieren.

## 5.2 ⚠ Der Qualitätsunterschied ist KEINER — er ist ein Poolungsartefakt

Gepoolt sieht es nach 91,2 % gegen 82,9 % aus. Die Vorschläge einer Runde sind aber **nicht
unabhängig**: wer zweimal dieselbe Quelle nimmt, erzeugt korrelierte Ablehnungen in EINER Entscheidung.
Auf der richtigen Einheit:

| | Entscheidungen mit mindestens einer Dublette |
|---|---|
| dense | 5 von 46 (10,9 %) |
| MoE | 10 von 46 (21,7 %) |

**Fisher exakt, zweiseitig: p = 0,259.** Bei n = 46 ist das nicht unterscheidbar. Die Richtung mag
stimmen, die Zahl trägt sie nicht.

## 5.3 ⚠ Ein Werkzeugfehler, der beinahe zwei identische Tabellen erzeugt hätte

`snapshot_raw.py` ordnete die Rohtexte über die **letzten n** eval-Einträge zu und prüfte die
(Runde, Spieler)-Folge. Das ging still schief, sobald ein zweites Modell gelaufen war — denn jedes
Modell bekommt dieselben Bretter in derselben Reihenfolge, **die Prüfung ist gegenüber dem
Modellwechsel blind**. Ausgewertet wurde dann immer der zuletzt gelaufene Satz, unabhängig vom
angegebenen Label; beide Modelle lieferten auf die Zeichen genau dieselbe Tabelle. Aufgefallen ist es
nur, weil zwei Zeilen identisch waren.

Die Zuordnung ankert jetzt an den **`stage2_ms` des Laufs** — 46 Zahlen, die das MODELL erzeugt hat,
nicht der Aufbau. Ein Fingerabdruck, den ein anderes Modell nicht reproduziert.

---

# 6. Vier Modelle, eine Grammatik (2026-08-21)

Alle vier liefen unter LM-99 + LM-100 auf denselben 12 Brettern, slot-rotiert, Persona als lateinisches
Quadrat, ohne Heuristik-Rückfall.

⚠ **Eine Entscheidung ist bei ALLEN herausgerechnet** (`snap_s4000_t24`, Slot 3): dort lief die KI in
SV-27 und entschied aus einem leeren Zustand. qwen3.8 ist das einzige Modell, das nach der Reparatur
lief — ohne den Ausschluss stünden 46 gegen 45 Entscheidungen.

| Modell | n | Vorschl./Entsch. | Entsch. mit Dublette | akzept. (gepoolt) |
|---|---|---|---|---|
| gemma dense 31B | 45 | 1,78 | 5 (11,1 %) | 73 / 80 (91,2 %) |
| gemma MoE 26B-A4B | 45 | 1,82 | 10 (22,2 %) | 68 / 82 (82,9 %) |
| qwen-moe 35B-A3B | 45 | **2,40** | 13 (28,9 %) | 94 / 108 (87,0 %) |
| qwen3.8 27B dense | 45 | 1,82 | 10 (22,2 %) | 69 / 82 (84,1 %) |

## 6.1 ⚠ Die Annahmequoten unterscheiden die Modelle NICHT

82,9 % bis 91,2 % sieht nach einer Rangfolge aus. Auf der Einheit **Entscheidung** — Vorschläge
innerhalb einer Runde sind nicht unabhängig — ist **kein einziges Paar** unterscheidbar:

| | p (Fisher exakt, zweiseitig) |
|---|---|
| gemma dense ↔ gemma MoE | 0,258 |
| gemma dense ↔ qwen-moe | 0,063 |
| gemma dense ↔ qwen3.8 | 0,258 |
| gemma MoE ↔ qwen-moe | 0,629 |
| gemma MoE ↔ qwen3.8 | 1,000 |
| qwen-moe ↔ qwen3.8 | 0,629 |

Bei n = 45 je Modell trägt keine dieser Differenzen. Wer die gepoolten Prozentwerte nebeneinanderstellt,
liest Rauschen.

## 6.2 Was sich SEHR WOHL unterscheidet: die Aktivität

**qwen-moe schlägt 2,40 Züge je Entscheidung vor gegen 1,81 bei den drei anderen** — Permutationstest
über 20 000 Ziehungen, **p = 0,0063**.

Der Mechanismus steht in der Verteilung: qwen-moe schlägt **nie null** vor.

| Vorschläge je Entscheidung | 0 | 1 | 2 | 3 | 4+ |
|---|---|---|---|---|---|
| gemma dense | **9** | 11 | 13 | 7 | 5 |
| gemma MoE | **2** | 20 | 15 | 5 | 3 |
| qwen-moe | **0** | 8 | 18 | 12 | 7 |
| qwen3.8 | **4** | 16 | 15 | 6 | 4 |

gemma dense lässt jede fünfte Entscheidung ungenutzt verstreichen, qwen-moe keine einzige. Ob das
besser SPIELT, sagt dieser Durchgang nicht — gemessen wird eine Runde, und Untätigkeit kann richtig
sein. Es ist eine Verhaltens-, keine Qualitätsaussage.

## 6.3 Zeiten, und warum sie hier wenig taugen

Median je Entscheidung: gemma MoE 18,8 s, qwen-moe 21,6 s, qwen3.8 52,4 s, gemma dense 71,2 s.

⚠ Darin stecken **zwei Modellaufrufe plus ein Godot-Start**. Im `decision-ab`-Strang, wo nur der
Modellaufruf zählt, braucht dasselbe qwen3.8 rund **18 s je Anfrage**. Die Sekunden hier vergleichen
Modelle untereinander unter gleichen Bedingungen — als Aussage über reine Modellgeschwindigkeit taugen
sie nicht.

## 6.4 Der `-1`-Platzhalter bleibt gemma-spezifisch

Im `decision-ab`-Strang ist das ID-Feld weiterhin ein freies `int` (LM-100 lässt sich auf den
eingefrorenen Satz nicht übertragen). Dort greift qwen3.8 in **0 von 651** IDs zum Platzhalter, qwen-moe
in 0 von 848, llama3.3 in 0 von 525. Nur gemma tat es — und zwar bei *jeder* ID. Für qwen und llama
verzerrt die fehlende ID-Einschränkung diesen Strang also nicht.

---

# 7. Muse-Glimmer-30B: erst nicht messbar, dann gemessen (2026-08-21)

**Voller Durchgang NICHT gefahren.** Die Vorprobe (1 Brett, 4 Entscheidungen, 4 min) zeigte in allen
vier Fällen `fallback=True`, `grammar=False`, keine Stufe 2 — das Modell kam über Stufe 1 nie hinaus,
jede Runde entschied die **Heuristik**.

**Ursachenkette, gemessen:**

1. Ohne Grammatik antwortet das Modell — aber `content` ist leer und `reasoning_content` gefüllt:
   es erzeugt **immer** einen Denkblock. Mit `max_tokens=64` gehen alle 64 Tokens dafür drauf
   (`finish: length`, Inhalt leer); mit 1200 kommt nach 400 Zeichen Denken die Antwort.
   ⚠ `--reasoning off --reasoning-budget 0` steht auf der Serverzeile und **greift bei diesem Modell
   nicht**.
2. **Mit** Grammatik antwortet der Server mit **HTTP 500**:
   `"The model produced output that does not match the expected peg-native format"`.
   Der Denkblock und die GBNF-Grammatik schließen einander aus.
3. Der Controller wertet die fehlgeschlagene Anfrage korrekt als Fehler, wiederholt einmal, scheitert
   erneut und fällt auf die Heuristik zurück.

**Das Token-Budget ist nicht schuld:** `LlmConfig.MAX_TOKENS` steht auf 12288.

⚠ **Ohne den Rückfall-Marker wäre der Lauf als Messung durchgegangen.** Das Lauf-Log zeigte
„Flotten=5, gültig=5/5" — plausible Zahlen, die vollständig von der Heuristik stammten. Erst
`fallback=True` im eval-Eintrag deckt es auf. Genau dafür wurde der Marker gestern eingebaut.

**Voraussetzung für eine Messung:** das Reasoning muss für dieses Modell tatsächlich aus sein (anderes
Chat-Template oder ein Ladeweg, bei dem die Flags greifen). Bis dahin ist jede Zahl aus diesem Modell
eine Heuristik-Zahl.

## 7.1 Nach LM-101 messbar — und ein fünftes Modell im Feld

`reasoning_format=none` behebt es (LM-101). Danach: **46 Entscheidungen, 0 Heuristik-Rückfälle**,
Stufe 1 mit 120 Antworten, alle `stop`, keine leere, kein unlesbares JSON.

⚠ **Muse ist das einzige Modell mit `reasoning_format=none`.** Der Parameter schaltet nur die
Template-Auswertung ab und sollte inhaltlich nichts verschieben — es bleibt ein Aufbauunterschied.

| Modell | n | Vorschl./Entsch. | akzeptiert | Entsch. mit Dublette |
|---|---|---|---|---|
| gemma dense 31B | 45 | 1,78 | 73 (91,2 %) | 5 (11,1 %) |
| gemma MoE 26B-A4B | 45 | 1,82 | 68 (82,9 %) | 10 (22,2 %) |
| qwen-moe 35B-A3B | 45 | 2,40 | 94 (87,0 %) | 13 (28,9 %) |
| qwen3.8 27B dense | 45 | 1,82 | 69 (84,1 %) | 10 (22,2 %) |
| **Muse-Glimmer 30B** | 45 | **2,42** | **74 (67,9 %)** | **18 (40,0 %)** |

**Muse schlägt viel vor und wiederholt dabei die Quelle.** Es hat die höchste Vorschlagszahl UND die
niedrigste Annahmequote — beides hängt zusammen: „eine Flotte je Quelle pro Runde" wirft den Rest weg.

| Vorschläge je Entscheidung | 0 | 1 | 2 | 3 | 4 | 5+ |
|---|---|---|---|---|---|---|
| gemma dense | 9 | 11 | 13 | 7 | 3 | 2 |
| gemma MoE | 2 | 20 | 15 | 5 | — | 3 |
| qwen-moe | 0 | 8 | 18 | 12 | 7 | — |
| qwen3.8 | 4 | 16 | 15 | 6 | 3 | 1 |
| **Muse** | 7 | 6 | 12 | 9 | 7 | **4 (bis 8)** |

Muses Verteilung ist die **breiteste** im Feld: 7 leere Runden neben einer mit 8 Vorschlägen.

## 7.2 ⚠ Was davon trägt — und was an der Mehrfachtestung scheitert

| Aussage | p | Urteil |
|---|---|---|
| Muse dupliziert mehr als gemma dense (18/45 gegen 5/45) | 0,003 | trägt |
| Muse dupliziert mehr als das übrige Feld (18/45 gegen 38/180) | 0,0121 | trägt |
| qwen-moe schlägt mehr vor als die anderen drei (§6.2) | 0,0063 | trägt |
| Muse schlägt mehr vor als die anderen vier (2,42 gegen 1,96) | 0,0405 | **trägt nicht** |
| alle paarweisen Annahmequoten (§6.1) | ≥ 0,063 | trägt nicht |

⚠ Über diese Auswertung hinweg sind rund **zehn paarweise Tests** gerechnet worden. Bei α = 0,05 ist
ein bis zwei „signifikante" Ergebnisse allein durch Zufall zu erwarten. Wer die Zahlen als Rangliste
liest, überliest das. Belastbar bleiben nur die beiden Befunde mit p ≤ 0,013 — und auch die sind
Verhaltensaussagen über EINE Runde, keine Aussagen darüber, wer besser SPIELT.

---

# 8. Magnum v4 72B (Qwen-2.5-Basis) — und was die Vorprobe NICHT kann (2026-08-21)

46 Entscheidungen, **0 Heuristik-Rückfälle**, Gegenprobe gegen die Engine bestanden. Ohne
`reasoning_format`, also unter denselben Bedingungen wie die vier regulär vermessenen Modelle.

⚠ **Als Prüfstein ohne Befund** — das erste Modell, das keine Lücke in unserem Code oder unserer
Konfiguration aufdeckt. Nach LM-99, LM-100 und LM-101 ist das eine gute Nachricht: die Pipeline trägt
inzwischen fünf verschiedene Modellfamilien ohne Zwischenfall.

## 8.1 ⚠ Die 95 % der Vorprobe waren Rauschen

Die Vorprobe (4 Entscheidungen, 22 Vorschläge) ergab **21/22 = 95 %** akzeptiert — der höchste Wert im
Feld, und der Anlass, den vollen Durchgang zu fahren. Über 45 Entscheidungen bleiben **82/93 = 88,2 %**,
mitten im Feld.

Das ist die Vorprobe in ihrer eigentlichen Rolle: sie ist ein **Funktionstest**, kein Messinstrument.
Sie hat bei gemma und Muse zuverlässig gezeigt, dass die Pipeline bricht — eine Quote aus 22
Vorschlägen zu lesen war ein Fehler, den erst der volle Lauf korrigiert hat.

## 8.2 Sechs Modelle

| Modell | n | Vorschl./Entsch. | akzeptiert | Entsch. mit Dublette |
|---|---|---|---|---|
| gemma dense 31B | 45 | 1,78 | 73 (91,2 %) | 5 (11,1 %) |
| gemma MoE 26B-A4B | 45 | 1,82 | 68 (82,9 %) | 10 (22,2 %) |
| qwen-moe 35B-A3B | 45 | 2,40 | 94 (87,0 %) | 13 (28,9 %) |
| qwen3.8 27B dense | 45 | 1,82 | 69 (84,1 %) | 10 (22,2 %) |
| Muse-Glimmer 30B | 45 | 2,42 | 74 (67,9 %) | 18 (40,0 %) |
| Magnum v4 72B | 45 | 2,07 | 82 (88,2 %) | 9 (20,0 %) |

Magnum ist gegen **kein** anderes Modell unterscheidbar (alle p ≥ 0,065). Der Hauptbefund aus §6.1
steht damit auch nach dem sechsten Modell: **die Annahmequoten trennen die Modelle nicht.** Belastbar
bleiben allein die beiden Verhaltensbefunde — qwen-moe schlägt mehr vor (p = 0,0063), Muse dupliziert
mehr (p = 0,0121) — und auch die nur unter dem Vorbehalt der Mehrfachtestung aus §7.2.

---

# 9. llama3.3 unter der neuen Grammatik — sieben Modelle vollständig (2026-08-22)

46 Entscheidungen, **0 Heuristik-Rückfälle**, Gegenprobe bestanden. Der alte Durchgang (vor LM-99/
LM-100) liegt als `snapshot-llama33-alte-grammatik.jsonl` daneben und wird NICHT mit den neuen Zahlen
vermischt.

| Modell | n | Vorschl./Entsch. | akzeptiert | Entsch. mit Dublette |
|---|---|---|---|---|
| gemma dense 31B | 45 | 1,78 | 73 (91,2 %) | 5 (11,1 %) |
| gemma MoE 26B-A4B | 45 | 1,82 | 68 (82,9 %) | 10 (22,2 %) |
| qwen-moe 35B-A3B | 45 | 2,40 | 94 (87,0 %) | 13 (28,9 %) |
| qwen3.8 27B | 45 | 1,82 | 69 (84,1 %) | 10 (22,2 %) |
| Muse-Glimmer 30B | 45 | 2,42 | 74 (67,9 %) | 18 (40,0 %) |
| Magnum v4 72B | 45 | 2,07 | 82 (88,2 %) | 9 (20,0 %) |
| **llama3.3 70B** | 45 | **1,40** | **62 (98,4 %)** | **1 (2,2 %)** |

## 9.1 llama ist das sparsamste Modell — und das gilt

**1,40 Vorschläge je Entscheidung gegen 2,05 bei den sechs anderen**, Permutationstest über 20 000
Ziehungen **p = 0,0013**. Seine Verteilung ist die engste im Feld: nie mehr als 3 Vorschläge, in 23 von
45 Entscheidungen genau einer.

Dazu die höchste Annahmequote (98,4 %) und mit 1 von 45 die wenigsten Dubletten — zwei Paare halten
dort der Bonferroni-Schwelle stand (gegen qwen-moe p = 7,6e-4, gegen Muse p = 1,1e-5).

⚠ Das ist **kein Qualitätsurteil**. Wenig vorzuschlagen und dabei selten danebenzuliegen ist genau das,
was ein vorsichtiges Modell tut; ob Vorsicht auf diesen Brettern richtig ist, misst dieser Strang
nicht. Gemessen wird EINE Runde.

## 9.2 ⚠ Eine strangübergreifende Beobachtung, ausdrücklich post hoc

llama steht auf **beiden** Achsen am Ende: die wenigsten Vorschläge (Schnappschuss) und mit 1 von 40
Brettern die seltensten Zitate der vorgerechneten Zahlen (Stufe 1). Das ließe sich als „benutzt die
hingelegte Information nicht und hält sich deshalb zurück" erzählen.

**Diese Erzählung ist nicht geprüft.** Beide Zahlen stammen aus derselben Modelleigenschaft zu
behaupten, wäre eine Hypothese über einen Mechanismus, für den es hier keinen Test gibt — und sie
entstand, nachdem beide Tabellen vorlagen. Wer sie prüfen will, braucht einen Aufbau, der die
Zahlenzitate gezielt variiert (wie #115 es für die Prompt-Position getan hat).

## 9.3 Stand der Messreihe

Sieben Modelle, beide Stränge, alle unter LM-99 + LM-100. Was über die ganze Reihe trägt:

| Aussage | Test | p |
|---|---|---|
| Stufe 1: die Modelle zitieren unterschiedlich oft | 8 von 21 Paaren, Bonferroni | bis 8,7e-11 |
| llama schlägt am wenigsten vor | Permutation | 0,0013 |
| Muse dupliziert mehr als das Feld | Fisher | 0,0121 |
| qwen-moe schlägt mehr vor als drei andere | Permutation | 0,0063 |
| **die Annahmequoten trennen die Modelle NICHT** | 21 Paare | alle ≥ 0,0024 nach Korrektur |

---

# 10. Nachauswertung der vorhandenen Daten (2026-08-22)

⚠ **Drei Fragen, VOR dem Rechnen festgelegt** und dem Nutzer so vorgelegt. Keine weiteren Schnitte —
bei sieben Modellen und einem Dutzend Feldern findet man sonst garantiert etwas.

## 10.1 Die Modelle sind NICHT austauschbar (Stufe 1, 120 Zellen)

Auf demselben Brett, mit derselben Persona (die ist im Prompt-Satz fixiert, also kontrolliert):

| Feld | alle sieben einig |
|---|---|
| `posture` | **21 / 120 (18 %)** |
| `primary_target_owner` | 63 / 120 (52 %) |
| `production_stance` | 31 / 120 (26 %) |

Das ZIEL ist offenbar naheliegend, der Umgang damit nicht. Die Temperamente gehen weit auseinander:
llama wählt 9-mal `attack`, Muse 43-mal; gemma MoE steht auf `expand` (69), gemma dense auf
`consolidate` (67).

## 10.2 ⚠ Und trotzdem ändert die Modellwahl meist nichts am Gebietsstand

Derselbe Schnappschuss, 45 Bretter/Slots, Ergebnis NACH der Runde:

| | bei allen sieben identisch |
|---|---|
| **Systemstand** | **29 / 45 (64 %)** |
| Jägerstand | 7 / 45 (16 %) |

In fast zwei Dritteln der Entscheidungen macht das Modell für den Gebietsstand keinen Unterschied — und
das Gebiet entscheidet das Spiel. ⚠ Gemessen ist EINE Runde, und Gebiet ändert sich langsamer als
Material; die Richtung ist erwartbar, die Größenordnung bleibt bemerkenswert. **Zusammen mit 10.1
heißt das: die Modelle denken verschieden und tun kurzfristig meist dasselbe.**

## 10.3 Die Entscheidungsstabilität ist modellspezifisch — sehr

Drei Wiederholungen je Brett, gleicher Prompt, anderer Sampling-Seed:

| Modell | Wortlaut identisch | `posture` identisch | Ziel identisch |
|---|---|---|---|
| llama3.3 70B | 0 % | **100 %** | **100 %** |
| gemma dense | 0 % | 95 % | 98 % |
| gemma MoE | 0 % | 95 % | 95 % |
| Muse-Glimmer | 0 % | 88 % | 72 % |
| Magnum v4 | 0 % | 78 % | **45 %** |
| qwen3.8 | 0 % | **48 %** | 82 % |
| qwen-moe | 0 % | **48 %** | 78 % |

Der Wortlaut ist nie identisch, die Entscheidung bei llama immer. **Das ist für #173 unmittelbar
brauchbar:** Nichtdeterminismus ist keine Eigenschaft „des LLM", sondern des einzelnen Modells. Wer
reproduzierbare Messungen braucht, bekommt sie bei llama auf Doktrinebene geschenkt und bei qwen nicht.

## 10.4 ⚠ Ein Muster, das ich ausdrücklich NICHT als Befund führe

Die qwen-Modelle zitieren die vorgerechneten Zahlen am häufigsten (28/40, 24/40) und sind zugleich am
instabilsten (48 %). llama zitiert am seltensten (1/40) und ist vollkommen stabil (100 %). Die
naheliegende Erzählung — „wer die Zahlen liest, reagiert auf sie; wer sie ignoriert, folgt einer festen
Disposition" — ist **nicht geprüft** und entstand, nachdem beide Tabellen vorlagen.

Prüfbar wäre sie mit einem Aufbau, der die Zahlen gezielt VARIIERT und misst, ob die Entscheidung
mitgeht: dasselbe Brett, einmal mit und einmal ohne die vorgerechneten Größen an der Option — die
Bauform von #115. Bis dahin ist es eine Beobachtung.
