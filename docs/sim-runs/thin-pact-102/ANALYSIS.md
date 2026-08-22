# Das dünne Basis-Bündnis: haltbarer, weil blinder (FUT-49 Stufe 5a, 2026-08-22)

**Frage.** Wie viel trägt die geteilte Sicht zum Wert eines Bündnisses bei? Gemessen als Ablation
(`WRS_ABLATE=thin_pact`), nicht als Vorgabeänderung — ein Basis-Bündnis ohne Sicht ist als
AUSGELIEFERTER Zustand nicht schlüssig, solange weder KI noch UI die Stufe setzen können (5b/5d).

**Aufbau.** 2 Arme × 4 Taktikrotationen × 25 Partien = 200 Partien, beide aus derselben Quelle,
`--heuristic-diplomacy=1 --allied-victory=1`. Einheit ist die Partie (n = 100 je Arm).

| | mit Sicht (heute) | dünner Pakt | p |
|---|---|---|---|
| Pakte je Partie | 4,00 | 4,49 | 0,19 |
| Verhandlungen | 15,08 | 15,35 | 0,84 |
| **Auflösungen je Partie** | **1,67** | **0,61** | **< 0,0001** |
| geteilte Siege | 42 | 48 | 0,48 |
| Patt | 35 | 38 | 0,77 |

## 1. Bündnisse werden NICHT seltener — sie werden haltbarer

Die Erwartung war, dass ein wertloserer Pakt seltener geschlossen wird. **Er wird es nicht** (p = 0,19).
Stattdessen bricht die Auflösungsrate um **63 %** ein.

## 2. Und der Grund ist genau EINER

| Kündigungsgrund | mit Sicht | dünner Pakt |
|---|---|---|
| **`outgrows_me`** | **175** | **31** (−82 %) |
| `fenced_me_in` | 17 | 38 |
| `allied_with_my_attacker` | 11 | 13 |

Die gesamte Differenz steckt in `outgrows_me`. Das ist die direkte Bestätigung von **#159**: *„Der Pakt
schenkt Sicht — und erzeugt damit den Grund, ihn zu verlassen."* Dort waren 97 % aller Kündigungen
`outgrows_me`, und am Ausgang war der Verbündete zu 99 % erst jetzt voll sichtbar. Nimmt man die Sicht
weg, verschwindet der Anlass.

Dass `fenced_me_in` STEIGT (17 → 38), passt dazu: Pakte, die vorher früh an `outgrows_me` starben,
leben jetzt lange genug, dass ein anderer Grund greifen kann.

## 3. ⚠ Das ist keine Verbesserung, sondern eine Blindheit

**Der Pakt hält nicht, weil er besser wäre, sondern weil der Spieler nicht mehr sieht, dass er
überflügelt wird.** `outgrows_me` ist kein Fehlalarm — es ist eine berechtigte Reaktion auf eine echte
Lage. Die Ablation entfernt nicht den Anlass, sondern die Wahrnehmung.

Für die Entwurfsentscheidung heißt das: „dünneres Basis-Bündnis" ist **nicht** neutral und auch nicht
bloß „weniger Nutzen". Es verändert die Bündnisdynamik grundlegend, indem es der KI eine reale
Information entzieht. Ob das ein besseres Spiel ergibt, ist eine Design-, keine Messfrage — genau wie
§9 des Planungsdokuments es sagt („ein Playtest, keine Simulation, entscheidet das").

## ✅ ENTSCHIEDEN (Nutzer, 2026-08-22): die Blindheit ist gewollt

> „ich finde das nicht schlecht, wenn man sicht nicht vereinbart, merkt man eben nicht, dass man
> überflügelt wird."

Damit ist der Befund oben **kein Einwand mehr, sondern die Begründung**: Sicht ist eine Leistung, die
man aushandelt, und wer sie nicht aushandelt, zahlt mit Unkenntnis. Das macht die Telemetriestufe zu
einer Ware mit echtem Preis — der Nehmende bekommt Frühwarnung, der Gebende macht sich durchschaubar.
`outgrows_me` ist damit kein Nebeneffekt der Sicht, sondern **das, wofür man sie kauft**.

⚠ Was das für den Rest von Stufe 5 heißt: die Stufe muss **setzbar** werden, bevor die Vorgabe auf 0
kippt. Sonst verschwindet Sicht aus dem Spiel, statt verhandelbar zu werden — der Unterschied zwischen
„Ware mit Preis" und „Ware nicht im Sortiment".

## 4. Was sich NICHT bewegt

**Geteilte Siege: 42 → 48, p = 0,48.** Haltbarere Bündnisse setzen sich nicht in gemeinsame Siege um.
Damit steht dieselbe Kennzahl zum dritten Mal still — nach #178 (Gegenangebote) und der Laufzeit aus
Stufe 4.

## ⚠ Wie dieser Lauf beinahe nichts gezeigt hätte

Der ERSTE Versuch ergab in beiden Armen **bis auf die letzte Stelle identische Zahlen** (400 = 400,
1508 = 1508, alle p = 1,0000). Das war kein Nullbefund, sondern eine nicht greifende Ablation: der
Bündnissatz trug gar keine `terms` — er flacht `notice_rounds` und `expires_turn` heraus und verwarf
den Rest, also fiel die Sicht still auf die Vorgabe zurück.

Der zugehörige Test war grün, weil er den Bündnissatz **von Hand** baute, mitsamt `terms`, die der
Produzent nie schreibt. ⚠ **Ein Fixture kann nicht zeigen, dass der Erzeuger ein Feld vergisst.**
Aufgefallen ist es nur an der Ablation — zwei Arme, die sich unterscheiden MUSSTEN. Die Prüfkette war
grün, der Test war grün, verdrahtet war nichts.
