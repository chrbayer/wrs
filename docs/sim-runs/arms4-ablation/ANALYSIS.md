# #123 (Kündigungsdruck als Ereignis) und der Kontrollarm zu #120 (2026-08-02)

**Aufbau.** Drei Arme, Seed 42, gleiche Rotation, dom60, 100 Runden. Binary `exports/wrs_sim_arms4`.
Enden: **T54** (geteilt an), **T75** (aus), **T60** (aus + abladiert). 216 / 284 / 213 Entscheidungen.
Der dritte Arm läuft mit `WRS_ABLATE=ally_pressure`: der Eintrittsdruck wird berechnet und **geloggt**,
aber **nicht in den Prompt gestellt**.

**Ablation nachgewiesen**, nicht bloß behauptet: im Prompt-Log 17 echte `PRESSURE TO ALLY (what
CHANGED…)`-Zeilen im Kontrollarm gegen **0** im abladierten.

---

## 1. #123 wirkt — aber die Antwort steht auf sechs Kündigungen

Die beiden shared-off-Arme **gepoolt** (zulässig: die Ablation berührt nur den *Eintritts*druck, den
Kündigungsdruck lässt sie unangetastet):

| | mit Kündigungsdruck | ohne |
|---|---|---|
| `terminate` | 4/46 = **9 %** | 2/134 = **1 %** |

Einseitiger Fisher: **p = 0,038**. Vorlauf mit der Zustandsfassung: 4 % gegen 4 %, **p = 0,746**.
Die Größe, die vorher nichts unterschied, unterscheidet jetzt etwas.

Und der Wortlaut kommt an — T35: *„p3 **widening gap**; end pact in 5 turns"*, T30: *„p1 **outgrew
us**, missed aid"*. Beides zitiert genau die neuen Ereignisformulierungen.

⚠ **Drei Einschränkungen, die zusammen schwerer wiegen als das p.**
1. **Sechs Kündigungen insgesamt.** Einzeln erreicht kein Arm etwas (1/25 gegen 1/107, p = 0,344;
   im geteilten Arm null Kündigungen überhaupt).
2. **Das Poolen habe ich entschieden, nachdem ich die Einzelarme als zu schwach gesehen hatte.**
   Vorab begründbar war es — die Ablation trifft diese Seite nicht — aber entschieden wurde es danach.
3. **#123 hat den Nenner selbst geschrumpft:** der Kündigungsdruck liegt jetzt an 9–44 % der Paktzüge
   an statt an 80 %, und die Kündigungen fielen von 5 auf 2 im Vergleichsarm. Dasselbe Muster wie bei
   `seek_ally` und den Zitatquoten (#117): **die Reparatur verkleinert das Messinstrument.**

## 2. ⚠ Zeile oder Lage? **Unentschieden** — und das ist die ehrliche Antwort

Die Frage hinter dem Kontrollarm: #120 maß am Eingang 60 % gegen 10 % (p = 2,3·10⁻⁴), aber der Druck
feuert genau dann, wenn ein Pakt ohnehin naheliegt. Misst die Kreuztabelle den **Text** oder die **Lage**?

| Ja-Quote `seek_ally` | unter Druck | ohne Druck |
|---|---|---|
| Zeile **gezeigt** (arms4-off) | 6/17 = **35 %** | 17/267 = 6 % |
| Zeile **verborgen** (arms4-ablate) | 4/24 = **17 %** | 16/189 = 8 % |

Der Ausschlag halbiert sich, wenn die Zeile fehlt — aber der Direktvergleich der beiden Quoten unter
Druck ergibt **p = 0,159**. Bei 17 und 24 Druckzügen ist das nicht auflösbar.

**Beides bleibt möglich:** die Zeile trägt etwa die Hälfte, oder sie trägt nichts und der Unterschied
ist Rauschen. Was der Arm **ausschließt**, ist die stärkste Lesart — dass die Zeile allein den Effekt
macht: auch ohne sie liegt die Ja-Quote unter Druck doppelt so hoch wie sonst (17 % gegen 8 %). **Ein
guter Teil des p = 2,3·10⁻⁴ aus dem Vorlauf ist die Situation, nicht der Text.**

Die Grundraten ohne Druck stimmen zwischen den Armen überein (6 % gegen 8 %) — die Arme sind also
sonst vergleichbar, was den Vergleich überhaupt erst erlaubt.

⚠ **Und die Ablation war nicht sauber.** Der abladierte Arm bekam **213 mal** weiter den Hinweis
*„see PRESSURE TO ALLY"* im Antwortschema — einen Verweis auf einen Abschnitt, den es nicht gab. Ein
hängender Verweis kann `seek_ally` allein durch Verwirrung drücken, also genau die Größe, die der Arm
misst, und zwar **in die Richtung des gefundenen Ergebnisses**. Behoben (`_ablated()` entfernt jetzt
auch den Zeiger, mit Test), aber dieser Lauf trägt den Mangel.

**Was es bräuchte:** rund fünf Spiele je Arm, damit 35 % gegen 17 % auflösbar wird — nicht eines.

## 3. #117 und #121 halten

53 `affirm` gegen 2 `terminate` im Vergleichsarm; kein Reihenbruch. Die Frist wird durchweg als
**Vorlaufzeit** gelesen: *„end pact in 5 turns to allow future attack"*, *„attack p2 next turn once
notice ends"*. Kein Versuch mehr, während der Frist anzugreifen.

Das Alter des Pakts erscheint nach #123 nur noch als Beiwerk (4 von 53 `affirm`-Begründungen) — die
Begründungen sind dadurch nicht ärmer geworden, sie nennen jetzt Ereignisse statt Dauer.

## Reproduzieren

`exports/wrs_sim_arms4`, Aufrufe aus `PIN.txt`; der dritte Arm zusätzlich mit
`WRS_ABLATE=ally_pressure`. Kreuztabellen direkt aus `llm_eval-*.jsonl`
(`seek_ally` × `ally_pressure`; `terminate` × `break_pressure_parts` bei `pacts_open > 0`).
