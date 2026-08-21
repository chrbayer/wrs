# Drei Modelle auf identischen Brettern: das MoE ist schneller UND besser (2026-08-19)

**Frage (ToDo #181).** Wie unterscheidet sich die **Entscheidungsqualität** zwischen qwen-moe
(Qwen3.6-35B-A3B), Qwen3.8-27B (dicht) und Llama-3.3-70B (dicht)?

**Aufbau.** Keine Partien. Alle drei bekommen **denselben eingefrorenen Satz von 40 archivierten
Stage-1-Anfragen**, je 20 aus einem MoE- und einem Qwen3.8-Lauf, je 3 Wiederholungen = 120 Aufrufe je
Modell. Permissive Grammatik fuer alle, Cache vor jedem Aufruf geleert. Damit ist der Vergleich **auf dem
Brett gepaart** — die staerkste Rauschquelle faellt weg —, und die Arme konnten nacheinander laufen, was
der VRAM-Grenze entgegenkommt (nur ein Modell passt gleichzeitig).

⚠ **Vorab festgelegt**, um nicht hinterher die schoenste von acht Spalten zu waehlen:
**Gate** = Gueltigkeit; **primaer** = Diplomatie-Beteiligung und Zitatquote, **je Aufruf**; alles andere
beschreibend.

---

## 1. Gate: alle drei bestehen

| | llama33 | qwen-moe | qwen38 |
|---|---|---|---|
| Aufrufe | 120 | 120 | 120 |
| Fehler / unparsebar / abgeschnitten | **0 / 0 / 0** | **0 / 0 / 0** | **0 / 0 / 0** |

Die permissive GBNF haelt ueber drei verschiedene Modellfamilien hinweg. Kein Fallback, kein Abschneiden.

## 2. Primaere Kennzahlen, je Aufruf

| | llama33 | **qwen-moe** | qwen38 |
|---|---|---|---|
| **zitiert Vorgerechnetes** | **1/120 (0,8 %)** | **58/120 (48 %)** | 48/120 (40 %) |
| **Zug mit Diplomatie-Aktion** | 2/120 (1,7 %) | **41/120 (34 %)** | 9/120 (7,5 %) |
| `seek_ally: true` | 6/120 | **27/120** | 1/120 |
| s je Aufruf (Median) | 102,5 | **15,8** | 43,8 |

**Das MoE gewinnt jede primaere Kennzahl — und ist dabei 2,8x bzw. 6,5x schneller.**

Der Llama-Befund ist der schaerfste: **1 Zitat in 120 Aufrufen**. Seine Begruendungen sind halb so lang
(Median 110 gegen 249 Zeichen) und generische Strategieprosa — *"Continuing to press the attack against
p0 ... provides a secure flank"* — ohne jeden Bezug auf `estDef`, `CAN-TAKE`, `prod<N>`, die der Prompt an
**jede** Option schreibt. Das trifft die Entwurfspraemisse direkt: der Prompt sagt ausdruecklich *"every
option below is ALREADY scored for you — do NOT recompute, trust them and pick"*. Ein Modell, das die
Werte nie nennt, benutzt die Vorberechnung nicht.

⚠ Es *koennte* sie nutzen, ohne sie zu benennen; messbar ist das nicht. Die Zitatquote ist der etablierte
Ersatzindikator dieses Projekts (#115), und die halbierte Begruendungslaenge stuetzt die Lesart.

Eine Feinheit, die gegen ein simples Ranking spricht: **Llama sagt haeufiger `seek_ally: true` als
Qwen3.8** (6 gegen 1), **handelt aber seltener** (2 gegen 9). Absicht und Tat fallen bei ihm auseinander;
Qwen3.8 handelt still. Beide liegen weit unter dem MoE.

## 3. Beschreibendes

| | llama33 | qwen-moe | qwen38 |
|---|---|---|---|
| Laufzeit gesetzt / begruendet | 0 / 0 | 8 / 3 | 1 / 1 |
| #180-Widerspruch | 0 | 2 | 0 |
| gleiche Antwort trotz Seedwechsel | 0/40 | 0/40 | 0/40 |

⚠ Die 0 Widersprueche bei llama und qwen38 sind **keine Tugend** — wer kaum verhandelt, kann sich dabei
auch nicht widersprechen. (Der Widerspruch ist seit LM-98 ohnehin grammatikalisch unmoeglich.)

## 4. Reproduzierbarkeit: fuer keines der Modelle

Gleicher Seed, dieselben 10 Bretter, je 3 Wiederholungen: **0 von 10 bei qwen-moe UND bei Qwen3.8** (mit
`--spec-type draft-mtp`). Alle 60 Antworten verschieden. Die frueher gemessenen "9 von 10" galten einem
**kurzen synthetischen** Prompt (~2k Token); auf echten Brettern (~9k) reproduziert keines.

**Folge:** gepaarte LLM-Vergleiche bleiben unmoeglich. Was traegt, ist die Paarung auf dem **Brett** — also
genau dieses Instrument.

## 5. Ergebnis

**Das MoE bleibt Entscheidungsmodell**, und zwar auf jeder gemessenen Achse zugleich: dreimal so oft eine
Diplomatie-Aktion wie das naechstbeste, 60x so oft ein Zitat wie Llama, und die kuerzeste Antwortzeit.
Fuer ein Spiel, dessen Entwicklungslinie Buendnisoekonomie ist, ist der Diplomatie-Abstand der Unterschied
zwischen Mitspielen und Zuschauen.

⚠ **Was dieser Lauf nicht misst: die Folgen.** Ein Modell, das seltener verhandelt oder die vorgerechneten
Zahlen ignoriert, koennte trotzdem gut spielen. Genau dafuer entsteht als naechstes die
Snapshot-Auswertung — Zustand laden, Zuege anwenden, eine Runde aufloesen, Wirkung messen.

---

# qwen-moe Stufe 2: der Nachlauf ist mit dem ersten Durchgang vergleichbar (2026-08-21)

Der Lauf verlor mitten in Stufe 2 den Server (ein Timeout nach 1800 s, danach 31× „Connection
refused"); 32 der 120 Anfragen wurden später mit **nachweislich demselben Modell** nachgeholt (Alias
und Dateipfad geprüft). Die nachgeholten Antworten waren **kürzer** — Median 248 gegen 428 Zeichen.

⚠ **Durchgang und Brettindex sind konfundiert:** der Brettsatz ist sortiert (0–19 `mixed175`,
20–39 `qwen38-probe`), und der Nachlauf traf ausgerechnet das Ende, also nur eine Quelle. Aus den
Daten selbst ließ sich nicht entscheiden, ob es an den Brettern liegt oder am Neustart.

**Gepaart nachgemessen** — dieselben Bretter 0–9, dasselbe Modell, nur später:

| | |
|---|---|
| Δ Median Gegentest − Original | **+0** (Spanne −55 … +85) |
| Streuung zwischen 3 gewöhnlichen Wiederholungen desselben Bretts | Median **84**, max **331** |

Die Differenz Nachlauf↔Original ist **kleiner als die Streuung zweier gewöhnlicher Wiederholungen**.
Ein Batch-Effekt ist damit ausgeschlossen; die kürzeren Antworten gehören den Brettern. **Der Datensatz
ist vollständig verwendbar, ein Neulauf ist nicht nötig.**

⚠ Der Test kann keine Gleichheit zeigen — das Modell ist nichtdeterministisch (#173). Er zeigt, dass
der Unterschied in der Größenordnung des ohnehin vorhandenen Rauschens liegt, und die drei
Wiederholungen je Brett liefern diesen Vergleichsmaßstab gratis mit. Nebenbefund: 4 der 10 Bretter
reproduzieren zeichengenau — der Nichtdeterminismus ist real, aber nicht überall gleich stark.

---

# ⚠ Stufe 2 dieses Strangs ist EINGESTELLT (Entscheidung des Nutzers, 2026-08-21)

**Nicht wieder aufnehmen, ohne den Grund hier zu entkräften.**

Der eingefrorene Prompt-Satz trägt die Grammatik mit sich, und für System-IDs ist das weiterhin ein
freies `int`. **LM-100 lässt sich hier nicht ehrlich nachziehen:** die Einträge enthalten nur Text,
keinen Brettzustand, und eine Rekonstruktion der legalen IDs aus dem Optionsblock ist gegen dieses
Archiv nicht prüfbar — es hält nicht fest, welche Vorschläge akzeptiert wurden.

Das ist keine Formalie: **gemma setzt unter freiem `int` JEDE ID auf `-1`** (12 von 12 Vorschlägen
verworfen, null Züge). Ein Stufe-2-Lauf misst dort den Platzhalter, nicht das Modell. qwen-moe (0 von
848), qwen3.8 (0 von 651) und llama3.3 (0 von 525) sind nicht betroffen — die Fehlerklasse ist
gemma-spezifisch, aber sie macht den Strang für einen VERGLEICH unbrauchbar.

**Übernommen hat der Schnappschuss-Strang** (`docs/sim-runs/snapshot-ab/`): er misst Zugqualität gegen
die ECHTE aktuelle Grammatik, brettgepaart, slot-rotiert, mit Gegenprobe gegen die Engine, und liegt
für alle vier Modelle vor.

**Stufe 1 bleibt und ist gültig.** Ihre Grammatik enthält gar keine System-IDs — die `int`-Felder sind
`primary_target_owner`, `p`, `to` (Spieler-IDs) und Schiffszahlen. LM-100 hat sie nicht berührt, LM-99
(`ws` begrenzt) ist nachgezogen. Sie misst die DOKTRIN, was der Schnappschuss-Strang nicht tut.

Die vorhandenen Stufe-2-Dateien (`answers-s2-qwen-moe`, `answers-s2-qwen38`, sowie llama unter
`alt-grammatik/`) bleiben als Archiv liegen. Sie haben ihren Zweck erfüllt — aus ihnen stammt die
`-1`-Auszählung, die zeigt, dass die Fehlerklasse gemma-spezifisch ist.

---

# Stufe 1 über sieben Modelle: hier trennt es (2026-08-21/22)

⚠ **Vorab festgelegt**, bevor die Zahlen gesehen wurden: (1) parst die Doktrin sauber? (2) zitiert die
Begründung die **vorgerechneten Zahlen an der Option** (#115)? Alles andere in der Tabelle ist
Beschreibung, kein Befund.

**(1) Parsen: durchweg sauber.** 0 unparsebare Antworten bei allen sechs (Muses 31 Fehlerzeilen
stammen aus dem HTTP-500-Lauf vor LM-101 und sind ausgeschlossen). Keine abgeschnittene Antwort.

**(2) Zitieren — und hier gehen die Modelle weit auseinander:**

| Modell | zitiert (40 Bretter) | je Aufruf (120) |
|---|---|---|
| qwen-moe 35B-A3B | **28/40** | 54/120 |
| qwen3.8 27B dense | 24/40 | 45/120 |
| Muse-Glimmer 30B | 18/40 | 26/120 |
| gemma dense 31B | 11/40 | 13/120 |
| gemma MoE 26B-A4B | 7/40 | 7/120 |
| Magnum v4 72B | 12/40 | 14/120 |
| llama3.3 70B | **1/40** | 1/120 |

Mit Magnum v4 72B (12/40, Mittelfeld) sind es sieben Modelle und 21 Paare, Schwelle p < 0,0024.
**8 von 21 Paaren halten der Korrektur stand**, darunter qwen-moe ↔ llama3.3 (p = 8,7e-11),
qwen3.8 ↔ llama3.3 (p = 1,4e-8) und qwen-moe ↔ gemma MoE (p = 3,9e-6). Der Test ist dabei
**konservativ**: der Aufbau ist gepaart (dieselben 40 Bretter), gerechnet wurde ungepaart.

Die Rangfolge ist stabil: **qwen-moe 28 > qwen3.8 24 > Muse 18 > Magnum 12 ≈ gemma dense 11 >
gemma MoE 7 > llama3.3 1**. Kein benachbartes Paar ist unterscheidbar — was trennt, sind die Enden.

## ⚠ Warum das wichtig ist — und was es NICHT sagt

Der Schnappschuss-Strang fand **keinen** Unterschied zwischen den Modellen (alle Annahmequoten p ≥
0,063). Stufe 1 findet einen, und zwar einen sehr großen. Die beiden Stränge messen also
Verschiedenes: der eine, ob ein Zug legal und ausführbar ist; der andere, ob das Modell die
**hingelegte Information benutzt**. Ein Modell kann brauchbare Züge machen, ohne die Begründung an den
Zahlen festzumachen — llama3.3 ist genau dieser Fall.

⚠ Was hier NICHT steht: dass ein zitierendes Modell **besser spielt**. #115 hat gezeigt, dass eine
Zahl an der Option gelesen wird und eine im Sammelblock nicht — das ist eine Aussage über die
Prompt-Bauweise. Ob das Zitieren zu besseren Zügen führt, misst weder dieser Strang noch der andere.

⚠ **llama3.3 ist der älteste Lauf** und der einzige unter der alten Grammatik. Für Stufe 1 wurde
nachgewiesen, dass das keinen Unterschied macht (längste Leerraumkette: 1 Zeichen, keine Kette über
10, also hätte `ws {0,10}` die Ausgabe nicht verändert). Er ist deshalb hier mitgeführt.

## ⚠ Eine Beobachtung, die NICHT vorab festgelegt war

Magnum nutzt Diplomatie mit Abstand am häufigsten (24 von 40 Brettern) — und produziert dabei **6
`#180`-Widersprüche**: `negotiate`, während `seek_ally` auf `false` steht. Der Parser verwirft solche
Aktionen **lautlos**. Alle anderen Modelle liegen bei 0 oder 1.

| Modell | Züge mit Diplomatie-Aktion | davon still verworfen |
|---|---|---|
| Magnum v4 72B | 24/40 | **6** |
| qwen-moe | 19/40 | 1 |
| gemma dense | 13/40 | 0 |
| gemma MoE | 11/40 | 0 |
| qwen3.8 | 8/40 | 1 |
| Muse-Glimmer | 8/40 | 1 |
| llama3.3 | 1/40 | 0 |

Das ist **kein Befund**, sondern eine Beobachtung: die Frage war nicht vorab festgelegt, und bei sieben
Modellen und mehreren Kennzahlen findet man solche Auffälligkeiten auch im Rauschen. Sie ist aber
notiert, weil sie zu einer bekannten Klasse gehört (`reference_silent_engine_guard`): eine Aktion, die
das Modell setzt und die Engine kommentarlos wegwirft. Wer sie prüfen will, braucht einen eigenen Lauf
mit vorab gestellter Frage.

## ⚠ Lehre zur Kostenschätzung

Magnums Stufe 1 wurde mit **68 Minuten** veranschlagt und brauchte **208**. Der Fehler war, den Median
aus dem Schnappschuss-Strang zu übertragen (34 s). Dort wiederholen sich **12** Bretter, der
Prompt-Cache greift; der `decision-ab`-Satz hat **40 verschiedene** — praktisch keine Wiederverwendung,
104 s je Anfrage. **Latenzen sind zwischen den beiden Strängen nicht umrechenbar**, auch nicht beim
selben Modell.

Nebenbefund aus demselben Lauf: das `timeout 10800` im Treiberskript reichte nicht (Abbruch bei
92/120). Die Wiederholungsschleife fing es auf und setzte bei 92 auf — sie repariert hier aber etwas,
das gar nicht erst kaputtgehen müsste; die Zeitgrenze gehört hochgesetzt.
