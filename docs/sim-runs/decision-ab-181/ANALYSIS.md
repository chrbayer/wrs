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
