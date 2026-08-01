# Der Bündnis-Reflex und wie er geschlossen wurde (ToDo #95, 2026-07-30)


> ⚠ **Vorbehalt (2026-08-01): Kündigungsfristen liefen in diesem Lauf nie ab.**
> `simulation_runner.gd` rief die Fristverarbeitung nie auf, also blieb jeder gekündigte Pakt für immer
> `"terminating"` — und AL-23a lässt einen solchen Pakt **weiter binden**. Zwei Ex-Partner konnten
> einander nie wieder bekämpfen. In diesem Lauf: **15 Kündigungen, 0 Auflösungen.**
>
> **Betroffen sind hier besonders** der Satz, alle vier Spiele endeten im geteilten Sieg, und die Ausgangs-Spalte: ein Paar, das sich getrennt hat, galt der Engine weiter als verbündet und konnte den gemeinsamen Sieg trotzdem einsammeln. Die `affirm`/`terminate`-Zahlen und die Dauer bis zum Bruch sind Entscheidungen und bleiben gültig.
>
> **Nicht betroffen** bleibt alles Prompt-Nahe (Zitate, Ausschuss, Latenz) und die Bündnisdauer als
> Zeitspanne zwischen Schließen und Kündigen — das ist die Entscheidung, nicht ihr Ausgang.
> Vollständig: [README-MESSFEHLER-KUENDIGUNGSFRIST.md](../README-MESSFEHLER-KUENDIGUNGSFRIST.md),
> behoben in `8a9224c`.

Drei Arme, **dieselben vier Seeds und Persona→Slot-Rotationen**, 100 Runden, `--allied-victory=1`.
Zwischen den Armen liegt jeweils genau eine Änderung.

## Das Problem

Nach dem #45-Fix hatte ein verbündeter Spieler nur noch **eine** legale Diplomatie-Aktion: `terminate`.
Das Modell füllt die Liste, statt `[]` zu schreiben — und brach daraufhin **jedes** Bündnis, meist nach
einer Runde. Die Begründungen erwähnten das Bündnis nicht einmal; eine sagte wörtlich „p0 alliance secures
flank", *während* sie es kündigte, und **beide Partner kündigten denselben Pakt in derselben Runde**.

⚠ Der stille Guard vor dem #45-Fix war unbeabsichtigt ein **Sicherheitsventil**: derselbe Reflex lief
vorher in `negotiate`-Angebote, die kommentarlos verworfen wurden — folgenlos. Der Fix hat ihn auf eine
zerstörerische Aktion umgeleitet. Der Defekt ist älter als der Fix, sichtbar wurde er erst durch ihn.

## Ergebnis

| Arm | `affirm` | `terminate` | gebrochen | Median Dauer | Ausgänge |
|---|---|---|---|---|---|
| **ohne affirm** (nur terminate legal) | 0 | 11 | **8 von 8** | **1** | 4/4 solo |
| **affirm, kein Gate** | 506 (**66 %** der Züge) | 1 | 1 von 8 | 13 | **4/4 GETEILT** |
| **affirm + Gate** | 87 (**13 %**) | 6 | 6 von 8 | 4 | 4/4 solo |

Dauer bis zum Bruch je Arm: `[1,1,1,1,1,1,1,3]` — `[13]` — `[2,2,2,9,5,5]`, dazu im Gate-Arm **zwei
ungebrochene** Bündnisse über 50 bzw. 36 Runden.

**Beide Reflexe sind Reflexe.** Ohne `affirm` bricht jeder sofort; mit `affirm` und ohne Gate bricht
niemand mehr und **alle vier Spiele enden im geteilten Sieg** statt solo — eine reine Prompt-Änderung
kippt den Spielausgang vollständig. Erst das Gate erzeugt eine Verteilung: manche Pakte halten, manche
brechen, und der Ausgang ist wieder solo.

## Warum das Gate wirkt

Die Aktionen `terminate`/`affirm` erscheinen nur, wenn ein **Ereignis** sie rechtfertigt
(`LlmPromptBuilder.alliance_action_reason`): Endspiel, Alleinsieg in Reichweite, der Verbündete hat sich
vergangen, oder er hat uns angesprochen. Auf einer ruhigen Runde fehlen die IDs, die Grammatik kennt die
Regeln nicht, und Schweigen ist **strukturell** statt erbeten. Derselbe Befund wie bei den FUT-47-B-Notizen:
**Gating schlägt Instruktion** — der Prompt bittet seit jeher „MOST turns leave it EMPTY []", und das hält
nicht.

## Die Qualitätsprobe: begründen die Kündigungen jetzt etwas?

Vorher erwähnte keine einzige Begründung das Bündnis. Jetzt:

- *„Dominance at 1.57 makes solo win viable; **terminating alliance with p1 immediately after taking S0
  maximizes payout**."* — das ist wörtlich die Entscheidung, die **LM-45** beschreibt: eine geteilte
  Position in einen Alleinsieg verwandeln.
- *„This **eliminates our ally** and secures a key prod-4 system."*
- *„Attacking **p1's weak S4** from S11 bleeds enemy production."*

**Vier von sechs Kündigungen nennen die eigene Dominanz** (1,92 / 1,77 / 1,57 / 1,34) — also genau die
Gate-Bedingung „Alleinsieg in Reichweite". Das Gate erlaubt die Aktion nicht nur, es **rahmt** sie: der
mitgelieferte Grund taucht in der Begründung wieder auf (dasselbe Salienz-Muster wie die Schildkosten am
Paar, FUT-40 D). Kehrseite: die Kündigungen häufen sich damit auf **einem** Auslöser.

## Vorbehalte

- **n = 4 Seeds je Arm.** Die Richtung ist über alle vier gleich, die Größenordnungen sind es nicht.
- **Zwei Brüche nach nur 2 Runden** bleiben schnell. Verdacht: die Gate-Bedingung „der Verbündete hat uns
  angesprochen" ist zu locker — eine Nachricht sollte einen Pakt nicht automatisch zur Disposition stellen.
  Bewusst **nicht** nachgebessert: eine verhandelte Laufzeit (FUT-49 §3) liefert den natürlichen
  Entscheidungsmoment, den das Gate künstlich herstellt, und macht es größtenteils überflüssig.
- Der Lauf sagt nichts über **menschliches** Spiel.

## Reproduzieren

```bash
python3 tools/analyze_alliance_effect.py docs/sim-runs/alliance-reflex-todo95/affirm-gate
```

Je Arm liegen die vier Spiele als `s<seed>-long/` mit `games.jsonl` und `llm_eval.jsonl` vor. Erzeugt mit
`tools/run_betrayal_longgame.py <arm-verzeichnis>`.
