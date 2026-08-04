# Blöcke bei FÜNF Spielern, mit dem Ertragssatz (#128) — die Aufnahme wird jetzt genutzt (2026-08-04)

**Aufbau.** Gepaart: 5 Seeds × 2 Arme, gleicher Seed und gleiche Persona→Slot-Belegung je Paar, zyklisch
rotiert. Nur `--blocs` unterscheidet sich. dom60, geteilter Sieg **an**, 5 Spieler, small, max. 60 Runden.
Binary `exports/wrs_sim_blocs5`, 10,4 h. **0 Heuristik-Fallbacks in allen zehn Spielen** (seit dem
Suspend-Vorfall im Manifest festgehalten, nicht angenommen).
Vorlauf: `docs/sim-runs/blocs-ab-al72` (vier Spieler, ohne #128).

---

## 1. Die Gelegenheit ist NICHT der Grund — der Zugriff ist es

Gemessen mit der **echten Regel** (ein Paar aus verschiedenen Blöcken, dessen Vereinigung unter der
AL-01b-Kappe bleibt, mindestens einer der beiden schon verbündet), nicht mit meiner ersten groben
Näherung „es gibt noch einen Freien":

| | Runden | Aufnahme **legal** | Aufnahmen | **Quote** |
|---|---|---|---|---|
| vier Spieler, ohne #128 | 194 | 46 (24 %) | 1 | **2 %** |
| fünf Spieler, mit #128 | 163 | 44 (27 %) | 6 | **14 %** |

⚠ **Korrigiert am 2026-08-04.** Die erste Fassung meldete 2 und 13 Aufnahmen (4 % und 30 %) — das waren
**Paktzeilen, keine Vorgänge**. Eine Aufnahme in einen Dreierblock erzeugt im Cliquen-Modell drei
`formed`-Ereignisse in derselben Runde; nacheinander gelesen sehen die Geschwisterpakte wie weitere
Aufnahmen aus. Richtig gezählt wird je **atomarem Vorgang**, mit dem Blockzustand **vor** der Runde als
Bezug. Richtung und Größenordnung (~7-fach) bleiben, die Absolutwerte halbieren sich.

⚠ **Damit ist meine eigene Erwartung widerlegt.** Ich hatte fünf Spieler vorgeschlagen, weil dort „die
Kappe nicht dazwischenfunkt" — die Gelegenheit sollte der Engpass sein. Sie ist praktisch **unverändert**
(24 % gegen 27 %). Was sich geändert hat, ist, dass das Modell zugreift: **von 2 % auf 14 % der Runden,
in denen es könnte.**

Blöcke entstehen jetzt in **5 von 5** Spielen (vorher 1 von 4), Größe 3 bis 4.

## 2. Der Ertragssatz wird zitiert

35 % der `negotiate`/`approve`-Begründungen nennen den kombinierten Anteil oder die Schwelle. Wörtlich:

- *„align with bloc for shared dominance win"* (T9)
- *„Accept p4's offer to join the 3-player bloc. Secures flank, shares vision, and **aligns win condition** with stronger partner"* (T10)
- *„Proposing alliance to join the dominant bloc for a **guaranteed shared win**"* (T21)
- *„Join p0-p2-p3 bloc to secure shared win **against lone p1**"* (T22)

Die letzte Zeile ist die zweite Hälfte von #128 — wer draußen bleibt — und sie kommt an.

## ⚠ NACHTRAG 2026-08-04: Abschnitt 1 ist durch den Kontrollarm WIDERLEGT

`docs/sim-runs/ablate128-join-return` hat denselben Lauf mit unterdrücktem Ertragssatz gefahren.
Ergebnis: **Aufnahmen je Spiel 1,20 mit gegen 1,00 ohne**, Blöcke in 5 von 5 Spielen in **beiden** Armen.
Der Satz ändert die Aufnahmen **nicht**.

Die Quote „14 % gegen 2 %" oben ist ein **Längenartefakt**: der Zähler ist fast gleich, der Nenner
unterscheidet sich um das Dreifache, weil Partien ohne den Satz länger laufen. Was der Satz wirklich tut,
steht im Kontrollarm — er wirkt auf die **Umsetzung** eines bestehenden Blocks in einen Sieg (4 von 5
gegen 2 von 5), nicht auf dessen Entstehung.

## 3. ⚠ Was dieser Lauf NICHT trennt

**Zwei Dinge haben sich gleichzeitig geändert: die Spielerzahl UND #128.** Die Zuschreibung an den
Ertragssatz stützt sich darauf, dass die *Gelegenheit* nahezu gleich blieb — die naheliegende Erklärung
„mehr Spieler, mehr Platz" ist damit ausgeschlossen, aber fünf Spieler verändern auch die Lage selbst
(ein Trio gegen zwei ist etwas anderes als ein Trio gegen einen).

**Sauber wäre:** derselbe Lauf mit unterdrücktem Ertragssatz (`WRS_ABLATE`, wie bei #124 für die
Druckzeile) — gleiches Brett, gleiche Spielerzahl, nur der Satz fehlt. Bis dahin ist #128 die
**führende**, nicht die belegte Erklärung. ⚠ **Inzwischen gemessen und widerlegt — siehe den Nachtrag oben.**

## 4. Erst jetzt der Armvergleich — und er dreht sich um

| Arm | Ø Runden | Pakte | Kündigungen | geteilte Siege | ohne Sieger |
|---|---|---|---|---|---|
| blocs | **32,6** | 23 | 5 | **4 von 5** | 1 |
| pairs | **47,2** | 12 | 3 | 3 von 5 | 2 |

Im Blocks-Arm enden die Spiele **schneller**, und der Mechanismus ist sichtbar: zweimal gewinnt ein
Dreierblock gemeinsam bei **T14** (`winner_shared: true`, `co_winners: [1,3,4]` bzw. `[2,3,4]`) — die
kombinierte Produktion erreicht die 60 % lange bevor ein Einzelner es könnte.

⚠ **Beim Vorlauf mit vier Spielern war es umgekehrt** (blocs 48,5 gegen pairs 32,2). Das stützt, was dort
schon im Text stand: jene Differenz war **kein Blockbefund**, weil in drei von vier Spielen gar kein Block
existierte. Hier existieren sie in fünf von fünf, und das Vorzeichen kehrt sich um.

Keine Eliminierungen in zehn Spielen — der Wettlauf geht über die Produktionsschwelle, nicht über
Vernichtung.

## 5. Damit ist FUT-49s Ausgangsfrage beantwortbar geworden

*Machen Blöcke aus dem Bündnis eine Entscheidung?* Bei fünf Spielern und mit dem Ertragssatz: **ja** —
Blöcke entstehen regelmäßig, werden begründet, verkürzen das Spiel und ändern, wie gewonnen wird
(vier geteilte Siege gegen drei, zwei davon durch ein Trio bei T14).

⚠ Zehn Spiele. Für Siegraten zu wenig, und der Persona-Slot-Effekt ist bekanntlich groß. Was diese
Größe trägt, ist das Bündnis**verhalten**.

## Reproduzieren

`RUN_TAG=blocs5 PLAYERS=5 MAXT=60 WRS_SIM_BIN=exports/wrs_sim_blocs5 python3 tools/run_blocs_ab.py`.
Gelegenheit und Aufnahmen aus den `formed`/`dissolved`-Ereignissen der `games-*.jsonl`, mit der
AL-01b-Kappe nachgebildet; Fallbackzahlen je Spiel im `manifest.json`.
