# Stufe 2 vollständig (Punktewertung + Beträge an der Kündigung) — nicht abnehmbar (2026-07-31)


> ⚠ **Vorbehalt (2026-08-01): Kündigungsfristen liefen in diesem Lauf nie ab.**
> `simulation_runner.gd` rief die Fristverarbeitung nie auf, also blieb jeder gekündigte Pakt für immer
> `"terminating"` — und AL-23a lässt einen solchen Pakt **weiter binden**. Zwei Ex-Partner konnten
> einander nie wieder bekämpfen. In diesem Lauf: **7 Kündigungen, 0 Auflösungen.**
>
> **Betroffen sind hier** die Spalten zu geteilten Siegen und Ausgängen der Ergebnistabelle, und damit auch der Schluss, es gebe mehr **Patt** statt mehr Entscheidung — der die Motivation für Stufe 3 war. Der harte Befund des Laufs (Beträge werden 0× in 1103 Entscheidungen zitiert) ist davon unberührt.
>
> **Nicht betroffen** bleibt alles Prompt-Nahe (Zitate, Ausschuss, Latenz) und die Bündnisdauer als
> Zeitspanne zwischen Schließen und Kündigen — das ist die Entscheidung, nicht ihr Ausgang.
> Vollständig: [README-MESSFEHLER-KUENDIGUNGSFRIST.md](../README-MESSFEHLER-KUENDIGUNGSFRIST.md),
> behoben in `8a9224c`.

**Aufbau.** Binary aus Tag `fut49-stage2` (= 2fd68aa; der Branch `fut49-scoring` ist nach dem
Rückmerge entfallen): Stufe 1 in der abgenommenen Fassung + **beide Hälften** von
Stufe 2 — die OBJECTIVE-Zeile mit den Punkten (LM-92) **und** die Beträge an Kündigungs- und
Angebotsoption (LM-96). Kein Stufe 3 (verifiziert: `_bloc_members` 0×). Vier Seeds 42–45, dieselben
Rotationen wie die Baseline `../perception-quantified-lm95`, 100 Runden, allied victory.
1 103 Entscheidungen.

## Ergebnis

| | Bündnisdauern | `terminate` | begründet | geteilte Siege | `affirm` | Ausgänge |
|---|---|---|---|---|---|---|
| Stufe 1 (Baseline) | 1,2,2,3,6,19 | 6 | 3 (50 %) | **1 von 4** | 69 | T100/kein · T66/solo · T18/geteilt · T100/kein |
| Stufe 2 vollständig | 1,1,2,4,7,9,10 | 7 | 5 (71 %) | **1 von 4** | 28 | T100/kein · T100/kein · T97/solo · T18/geteilt |

## Der harte Befund: die Beträge kommen nicht an

| zitiert in den Begründungen | von 1 103 Entscheidungen |
|---|---|
| Kündigungsfrist („bindet noch N Runden") | **0** |
| Punktdifferenz („2 mehr als Teilen") | **0** |
| Bestandsdauer | **0** |
| sichtbare Stärke des Partners | 2 |

Die Begründungen erwähnen das Bündnis zwar häufiger (daher die 71 %), aber der genannte Grund ist
praktisch immer **Dominanz und Aufstandsdruck** — 1,46 / 1,77 / 1,51 / 1,91 / 1,40 / 1,72. Die Kündigung
wird an den Expansionsdruck **angehängt**, nicht gegen ihren Preis abgewogen.

## Warum die Quantifizierung hier NICHT wirkte, bei Stufe 1 aber schon

Bei Stufe 1 hob dieselbe Maßnahme die Zitate von 0 auf 5,1 %. Der Unterschied liegt in der **Häufigkeit
der Entscheidung**: `revealsN-unseen` sitzt an Angriffs- und Expansionsoptionen, die in **jeder** Runde
gewählt werden. Die Kündigung kommt **sieben Mal in vier Spielen** vor. Bei einer so seltenen Entscheidung
setzt sich offenbar durch, was ohnehin jede Runde im Vordergrund steht — die Dominanz.

**Lehre:** „Betrag an die Option" wirkt dort, wo die Option oft gezogen wird. Für seltene Entscheidungen
ist es nicht ausreichend. Das ergänzt LM-95, ersetzt es aber nicht.

## Bewertung: nicht abnehmbar

- Die **Hauptwirkung fehlt**: geteilte Siege 1 von 4 → 1 von 4. Der Befund „1 → 0" aus dem
  unvollständigen Vorlauf (`../scoring-incomplete-todo99`) **hält über vier Seeds nicht**.
- Die **Begründungsquote 50 → 71 %** steht auf 3 von 6 gegen 5 von 7 — zwei Ereignisse Unterschied.
  Das ist Rauschen in genau der Größenordnung, die in dieser Sitzung schon dreimal in die Irre führte.
- Die **Bündnisdauern** überlappen stark (Median 2,5 → 4).

Belastbar ist nur ein Nebenbefund: **`affirm` fällt von 69 auf 28**. Die Bestätigung wird also seltener
reflexhaft gezogen, wenn an der Alternative Zahlen stehen.

## Was daraus folgt

Die naheliegende Deutung ist **nicht**, dass der Prompt noch besser werden muss, sondern dass die
Punktewertung ins Leere greift: **ein geteilter Sieg ist mechanisch selten erreichbar** (1 von 4 Spielen
in beiden Armen), und was man selten erreicht, kann man auch nicht abwägen. Die Anreizänderung setzt an
einem Ausgang an, den die Regeln kaum hergeben.

Damit rückt FUT-49 §7.1/§8 Stufe 3 in den Vordergrund — **wann ein geteilter Sieg überhaupt möglich ist**
ist die Regelfrage, die vor der Bewertungsfrage steht. Und die Ausgänge (dreimal T97–T100 ohne Sieger,
gegen zweimal in der Baseline) verstärken den Verdacht aus §5: mehr **Patt** statt mehr Entscheidung.

## Reproduzieren

Baseline: `../perception-quantified-lm95`. Unvollständiger Vorlauf: `../scoring-incomplete-todo99`.
