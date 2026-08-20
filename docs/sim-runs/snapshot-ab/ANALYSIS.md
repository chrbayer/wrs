# Schnappschuss-Durchgang je Modell — gemma dense gegen gemma MoE (2026-08-20)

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
