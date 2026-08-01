# Stufe 2 OHNE ihre zweite Hälfte — Zwischenstand, kein Abnahmelauf (2026-07-31)


> ⚠ **Vorbehalt (2026-08-01): Kündigungsfristen liefen in diesem Lauf nie ab.**
> `simulation_runner.gd` rief die Fristverarbeitung nie auf, also blieb jeder gekündigte Pakt für immer
> `"terminating"` — und AL-23a lässt einen solchen Pakt **weiter binden**. Zwei Ex-Partner konnten
> einander nie wieder bekämpfen. In diesem Lauf: **6 Kündigungen, 0 Auflösungen.**
>
> **Betroffen sind hier** die Spalten zu geteilten Siegen und Ausgängen sowie der daraus gezogene Verdacht, es entstehe mehr Patt statt mehr Sieg.
>
> **Nicht betroffen** bleibt alles Prompt-Nahe (Zitate, Ausschuss, Latenz) und die Bündnisdauer als
> Zeitspanne zwischen Schließen und Kündigen — das ist die Entscheidung, nicht ihr Ausgang.
> Vollständig: [README-MESSFEHLER-KUENDIGUNGSFRIST.md](../README-MESSFEHLER-KUENDIGUNGSFRIST.md),
> behoben in `8a9224c`.

⚠ **Dieser Lauf misst einen unvollständigen Zustand und ist deshalb abgebrochen worden.**

Stufe 2 nennt in der OBJECTIVE-Zeile, was ein Ausgang **wert** ist (solo 3, geteilt 1, sonst 0). Die
Stelle, an der dieser Wert angewendet würde — die Entscheidung, einen Pakt zu halten oder zu brechen —
trug zum Zeitpunkt dieses Laufs jedoch **keine einzige Zahl**. Der Prompt nannte also die Währung und
verschwieg sie dort, wo damit zu rechnen wäre. Das ist strukturell dasselbe wie Stufe 1a–1f ohne 1g.

Die Beträge an der Kündigungs- und Angebotsoption (LM-96) sind damit **nicht ein Folgeschritt, sondern
die fehlende Hälfte von Stufe 2**. Die eigentliche Abnahme von Stufe 2 fährt gegen den vollständigen
Stand.

## Was dieser Lauf trotzdem zeigt (3 Seeds, gegen `../perception-quantified-lm95`)

| | Bündnisdauern | Median | geteilte Siege | Ausgänge |
|---|---|---|---|---|
| Stufe 1 allein | 1, 2, 2, 3, 19 | 2 | **1 von 3** | T100/kein · T66/solo · T18/geteilt |
| + Punktewertung (unvollständig) | 1, 1, 7, 8, 9, 10 | 8 | **0 von 3** | T100/kein · T38/solo · T100/kein |

- **Geteilte Siege verschwinden** (1 → 0). Der eine Fall ist aufschlussreich: Seed 44 endete vorher in
  **Runde 18 mit geteiltem Sieg**, jetzt läuft dasselbe Spiel bis Runde 100 **ohne Sieger**. Das Paar
  begnügt sich nicht mehr — aber der Alleinsieg tritt nicht an seine Stelle. Genau die Spannung aus
  FUT-49 §5, und ein Hinweis auf die Gefahr, das schmale Band zu verfehlen: **mehr Patt statt mehr Sieg.**
- **Die Bündnisdauern sind NICHT stabil.** Nach zwei Seeds sah es nach Vergleichmäßigung aus (7/9, 8/10);
  Seed 44 liefert 1 und 1. Median 2 → 8 bei fünf gegen sechs Werten ist ein Hinweis, keine Aussage.
  ⚠ Dritter Fall in dieser Sitzung, in dem zwei Seeds in die Irre führten.
- **Die Begründungsquote bleibt schlecht** (40 % → 50 %): die Punktewertung allein behebt den
  Kündigungsreflex nicht — was LM-96 im Nachhinein begründet.
