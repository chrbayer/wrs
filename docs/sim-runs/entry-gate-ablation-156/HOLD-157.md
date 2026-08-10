# #157: wie oft der Ertrag des Haltens überhaupt zutrifft (2026-08-10)

Dieselbe Vorabfrage wie bei #148: **kommt der Fall vor?** Eine Prompt-Zeile, die selten zutrifft, ist
Dekoration — und #115 hat gezeigt, dass Marken ohne Anlass kaum gewogen werden.

Gerechnet über `docs/sim-runs/sighted-155` (800 Spiele, Diplomatie-Arm).

## Die Halte-Zeile am bestehenden Pakt

| | |
|---|---|
| Paktrunden insgesamt | 13 424 |
| davon mit **laufender Uhr** (`bloc_age < SHARED_WIN_MIN_HOLD_TURNS`) | **7 460 (55,6 %)** |

**In mehr als der Hälfte aller Runden, in denen ein Pakt besteht, läuft seine Uhr** — und in genau diesen
Runden sagte der Prompt bisher nur, was das Teilen KOSTET (`a solo win scores 2 more than sharing`),
direkt neben einem Block mit der Überschrift `PRESSURE TO BREAK`. Es gab dort kein einziges Argument
fürs Bleiben.

⚠ **Begrenzt und damit keine Tapete:** die Zeile erscheint höchstens `SHARED_WIN_MIN_HOLD_TURNS` Runden
je Pakt, die Zahl darin bewegt sich jede Runde, und danach hört sie von selbst auf. Die Gegenprobe ohne
diese Grenze liefert den Satz „this pact has stood **8 of the 5** turns it must" — sichtbar absurd, und
der Test schlägt dann an.

## Die Paarungs-Marke am Eingang

> ⚠ **KORREKTUR (2026-08-10, #158): die Tabelle unten ist auf der FALSCHEN Bezugsgröße gerechnet.**
> „Alle Spielersysteme" lässt die unbesetzten Sterne aus dem Nenner — die Siegregel teilt aber durch die
> Produktion **aller** Systeme, neutrale eingeschlossen. Auf `small`/4 Spieler sind das anfangs 16 von 20.
> Nachgemessen auf der richtigen Basis (447 Pakte, `docs/sim-runs/share-basis-158`): Paare, die bei
> Vertragsschluss schon ≥ 60 % halten, sind nicht 31,9 % sondern **6,0 %**; der Median liegt bei 34,9 %.
> Die Schlussfolgerung unten („bei drei von vier Pakten entscheidungsrelevant") ist damit hinfällig.
> Die Zahl im Abschnitt davor — 55,6 % der Paktrunden mit laufender Uhr — bleibt gültig, sie hängt allein
> an `bloc_age`.

Bei Vertragsschluss, gemessen am kombinierten Anteil der beiden an allen Spielersystemen:

| Lage | Anteil der Pakte |
|---|---|
| Paar hält bereits **≥ 60 %** (Schwelle erreicht, es fehlt nur die Haltedauer) | **31,9 %** |
| Paar bei 45–60 % (in Reichweite) | 44,1 % |
| darunter | 24,0 % |

Bei **drei von vier Pakten** ist die Zahl, die die Marke nennt, also entscheidungsrelevant — bei fast
einem Drittel bedeutet sie sogar „dieser Pakt gewinnt das Spiel, wenn ihr ihn fünf Runden haltet".
`bloc_join_tag` gab für ein einfaches Paar bisher `""` zurück, mit dem Kommentar *„nothing extra to
weigh"*.

## ⚠ Was diese Zahlen nicht sind

- **Sie stammen aus Heuristik-Spielen.** Ein LLM-Spieler schließt andere Pakte; die Verteilung kann sich
  verschieben. Belegt ist die **Größe des Anlasses**, nicht die Wirkung.
- **Sie rechnen mit den ECHTEN Systemzahlen**, der Prompt dagegen nebelehrlich nur mit gesehenen. Die im
  Spiel genannten Prozente liegen also anders — die Häufigkeit, mit der überhaupt etwas zu sagen ist,
  ändert das nicht.
- **Der Verhaltens-A/B am LLM steht weiterhin aus** (Stunden Single-Slot-GPU), wie schon bei #148.

## Nebenbefund

`bloc_join_tag` zählte eigene Systeme über `owner_id`, das die Einträge in `owned_systems` nicht führen
müssen — wo es fehlte, ließ die Rechnung das eigene Reich weg und nannte einen **zu kleinen** Anteil.
Seit #157 rechnen beide Marken über denselben Helfer (`_group_share`), sonst bekäme derselbe Spieler am
Eingang eine andere Zahl als beim Halten.
