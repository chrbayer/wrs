# ⚠ Messfehler in allen Simulationsläufen bis 2026-08-01: Kündigungsfristen liefen nie ab

Gefunden am 2026-08-01 bei der Auswertung der Stufe-3-Pflichtmessung. Behoben in `8a9224c`.

## Was falsch war

`simulation_runner.gd` rief die Fristverarbeitung **nie** auf. MP tut es (`_resolve_turn`, AL-32),
Hotseat tut es (`_advance_to_next_player`, AL-35) — der Simulationsläufer war der dritte Aufrufer und
hatte den Aufruf schlicht nicht.

Nicht etwa als Regression: `git log -S"process_alliance" -- scripts/simulation_runner.gd` liefert nur
den Fix-Commit. Der Aufruf war seit der Entstehung des Simulators (`f3661d8`, 2026-03-17) nie da.

**Folge:** ein gekündigter Pakt bleibt für immer `"terminating"`. Und AL-23a lässt einen solchen Pakt
**weiter binden** — kein Kampf gegeneinander, Garnison, kombinierte Wellen. Zwei Spieler, die ihr
Bündnis gebrochen haben, konnten einander in der Simulation **nie wieder bekämpfen**.

## Wer betroffen ist

| Lauf | Spiele | `terminate_initiated` | `dissolved` |
|---|---|---|---|
| alliance-fix-effect-todo45 | 4 | 7 | **0** |
| alliance-reflex-todo95 | 12 | 15 | **0** |
| objective-ab-conquest-dom60 | 8 | 12 | **0** |
| perception-quantified-lm95 | 4 | 6 | **0** |
| scoring-complete-lm96 | 4 | 7 | **0** |
| scoring-incomplete-todo99 | 3 | 6 | **0** |
| single-call-ab-todo17 | 4 | 6 | **0** |
| stage3-confounded-SIM-BUG | 4 | 5 | **0** |

**64 Kündigungen, null Auflösungen.**

**Nicht betroffen:** `perm24-dom75-persona` und `perm24-dom75-persona-seed7`. Beide liefen auf einem
Binary von vor der FUT-37-Diplomatie — dort gab es überhaupt keine Bündnisse und damit keine
Kündigungen (geprüft: 0 Ereignisse). Ihre Aussagen stehen unverändert.

## Was das entwertet — und was nicht

**Betroffen** (neu zu messen, bevor man sich darauf beruft):

- **Endrunde, Patt, Timeout-Quote.** Direkt: die beiden Ex-Partner können den Konflikt nie austragen.
  Ein „T100 ohne Sieger" ist hier zuerst als Artefakt zu lesen, nicht als Balance-Aussage.
- **Geteilte Siege.** Ein Paar, das sich getrennt *hat*, gilt der Engine weiter als verbündet und kann
  einen gemeinsamen Sieg einsammeln, den es verwirkt hätte — in beide Richtungen möglich.
- **Alles, was auf dem Spielausgang aufbaut**, insbesondere Siegraten je Persona oder Taktik.

**Nicht betroffen** (bleibt gültig):

- **Bündnisdauer als „geschlossen → gekündigt".** Das ist die *Entscheidung*, protokolliert beim Fällen.
- **Zitatquoten und alles Prompt-Nahe** (LM-93/94/95/96, Ein- gegen Zweiphasen-Zug, Ausschussquote,
  Latenz, Promptlänge). Das misst, was das Modell liest und schreibt, nicht wie die Partie ausgeht.
- **Zahl und Zeitpunkt von Bündnisschlüssen und Kündigungen.**
- **Strukturelle Aussagen**, z. B. „größte Blockgröße 2 unter AL-01" — das erzwang die Regel, das war
  nie eine Messung.

## Warum es so lange unentdeckt blieb

Der Fehler ist eine **Auslassung**, und Auslassungen erzeugen keine Fehlermeldung. Der Prüfschritt `sim`
prüft, dass Spiele zu einem Ergebnis kommen — was sie taten, nur eben oft ins Rundenlimit. Aufgefallen
ist er erst, als eine Zahl nicht zusammenpasste: ein Pakt, der 40 Runden nach seiner Kündigung noch
existierte (`stage3-confounded-SIM-BUG`, s45: gekündigt T9, bei T49 noch da).

Bewacht ist er jetzt in `tools/bloc_motion_test.gd`, mit zwei Prüfungen: dass eine Frist tatsächlich
abläuft, **und** — bewusst als Quelltextprüfung — dass der Simulationsläufer die Verarbeitung überhaupt
aufruft. Gegen reine Auslassung hilft nur eine Prüfung auf das Vorhandensein des Aufrufs.
