# Entscheidungsqualität auf identischen Brettern: das MoE verhandelt, das dichte Modell schweigt (2026-08-19)

**Frage (ToDo #181).** Wie unterscheidet sich die **Entscheidungsqualität** zwischen qwen-moe
(Qwen3-A3B-35B) und Qwen3.8-27B? Llama-3.3 blieb auf Wunsch außen vor.

**Aufbau — und der Grund, warum er neu ist.** Kein Partienlauf. Beide Modelle bekommen **denselben festen
Satz von 40 archivierten Stage-1-Anfragen**, je 20 aus einem MoE- und einem Qwen3.8-Lauf, je 3
Wiederholungen = 120 Aufrufe je Modell. Damit ist der Vergleich **auf dem Brett gepaart** — die stärkste
Rauschquelle (welches Brett) fällt weg —, und die Arme können nacheinander laufen, was der VRAM-Grenze
entgegenkommt. Permissive Grammatik für beide, Cache vor jedem Aufruf geleert.

---

## 1. Technisch: beide tadellos

| | qwen-moe | qwen38 |
|---|---|---|
| Aufrufe | 120 | 120 |
| Fehler / unparsebar / abgeschnitten | **0 / 0 / 0** | **0 / 0 / 0** |
| s je Aufruf (Median) | **15,8** | 43,8 |

## 2. Diplomatie: der Unterschied ist groß und quellenunabhängig

| | qwen-moe | qwen38 |
|---|---|---|
| `seek_ally: true` | **13/40 (33 %)** | **1/40 (2,5 %)** |
| Zug mit Diplomatie-Aktion | **22/40 (55 %)** | **6/40 (15 %)** |
| Laufzeit gesetzt / begründet | 8 / 3 | 1 / 1 |
| #180-Widerspruch (`negotiate` bei `seek_ally:false`) | 2 | 0 |

⚠ **Robustheitsprüfung, weil die Hälfte der Bretter aus Qwen3.8s eigenen Partien stammt** — der Verdacht
war, das Modell könnte auf fremdem Terrain benachteiligt sein. Es hält in **beide** Richtungen:

| Modell | Brettquelle | `seek_ally` | mit Aktion |
|---|---|---|---|
| qwen-moe | mixed175 (MoE-Partien) | 25 % | 65 % |
| qwen-moe | qwen38-probe | **40 %** | 45 % |
| qwen38 | mixed175 | 0 % | 5 % |
| qwen38 | qwen38-probe (eigene) | 5 % | 25 % |

Das MoE ist auf **fremden** Brettern sogar aktiver; Qwen3.8 bleibt auch auf den **eigenen** passiv. Der
frühere Eindruck aus der Kurzprobe (Partie 1: null Diplomatie, Partie 2: normal) löst sich damit auf:
Partie 2 war die Ausnahme, nicht die Regel.

⚠ Die 0 Widersprüche bei Qwen3.8 sind **keine Tugend** — wer kaum verhandelt, kann sich dabei auch nicht
widersprechen.

## 3. Zitatquote: MoE vorn

| | qwen-moe | qwen38 |
|---|---|---|
| `reason` nennt eine vorgerechnete Größe | **31/40 (78 %)** | 24/40 (60 %) |

⚠ **Nicht mit #115s 5,1 % vergleichen.** Dort ging es um *Diplomatie*-Begründungen und einen Fakt aus dem
Sammelblock; hier ist es das `reason`-Feld der Doktrin, wo `estDef`/`CAN-TAKE` ohnehin zu Hause sind.
Verglichen werden dürfen nur die beiden Spalten miteinander.

## 4. ⚠ Reproduzierbarkeit: die Hoffnung ist auch für das dichte Modell tot

Gleicher Seed (777), dieselben 10 Bretter, je 3 Wiederholungen:

| | 3× wortgleich |
|---|---|
| qwen-moe | **0 von 10** |
| Qwen3.8 + `--spec-type draft-mtp` | **0 von 10** |

Alle 60 Antworten verschieden. **Das korrigiert meinen Befund vom Vortag:** die dort gemessenen „9 von 10"
galten für einen **kurzen synthetischen** Prompt (~2k Token). Auf echten Spielbrettern (~9k Token)
reproduziert **keines** der beiden Modelle. Gegenprobe: der feste Seed war nachweislich gesetzt
(777/777/777), und zwei Einzelaufrufe auf einem echten Brett weichen ebenfalls ab.

**Folge:** gepaarte LLM-Vergleiche bleiben unmöglich — auch mit spekulativem Dekodieren. Was bleibt und
trägt, ist die **Paarung auf dem Brett** (identische Eingaben, Wiederholungen zum Ausmitteln), also genau
das Instrument dieses Laufs.

## 5. Ergebnis

**Das MoE bleibt Entscheidungsmodell**, und diesmal auf Qualitätsgründen statt nur auf Geschwindigkeit:
es sucht viermal so oft ein Bündnis, handelt dreieinhalbmal so oft, zitiert häufiger die vorgerechneten
Größen — bei **2,8× kürzerer** Antwortzeit. Für ein Spiel, dessen aktuelle Entwicklungslinie
Bündnisökonomie ist, ist das der Unterschied zwischen Mitspielen und Zuschauen.

⚠ **Was dieser Lauf nicht misst: die Folgen.** Ein Modell, das seltener verhandelt, könnte damit
richtigliegen. Dagegen steht nur, dass die Partienläufe (#175, #179) keinen Territorialvorteil für
Qwen3.8 zeigen — und dass das Spiel Diplomatie als Mechanik anbietet, die genutzt werden soll.
