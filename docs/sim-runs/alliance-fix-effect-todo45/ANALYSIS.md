# Wirkt der #45-Fix? Vorher/Nachher auf denselben Aufstellungen (2026-07-30)


> ⚠ **Vorbehalt (2026-08-01): Kündigungsfristen liefen in diesem Lauf nie ab.**
> `simulation_runner.gd` rief die Fristverarbeitung nie auf, also blieb jeder gekündigte Pakt für immer
> `"terminating"` — und AL-23a lässt einen solchen Pakt **weiter binden**. Zwei Ex-Partner konnten
> einander nie wieder bekämpfen. In diesem Lauf: **7 Kündigungen, 0 Auflösungen.**
>
> **Betroffen sind hier** alle Aussagen über Spielausgänge. Der Kernbefund des Laufs — dass Bündnisangebote überhaupt ankommen (#45) — hängt nicht daran.
>
> **Nicht betroffen** bleibt alles Prompt-Nahe (Zitate, Ausschuss, Latenz) und die Bündnisdauer als
> Zeitspanne zwischen Schließen und Kündigen — das ist die Entscheidung, nicht ihr Ausgang.
> Vollständig: [README-MESSFEHLER-KUENDIGUNGSFRIST.md](../README-MESSFEHLER-KUENDIGUNGSFRIST.md),
> behoben in `8a9224c`.

**Vorher-Arm:** die vier `dom60`-Spiele aus `../objective-ab-conquest-dom60` (Stand b7e8e76).
**Nachher-Arm:** dieselben vier Aufstellungen — gleiche Seeds, gleiche Persona→Slot-Rotationen, gleiche
Karte, gleiche Rundengrenze — mit dem gefixten Stand (d3fbf28). Dazwischen liegt genau **eine**
verhaltensrelevante Änderung: `diplomacy_id_sets()` bildet die Ein-Bündnis-Regel ab (LM-88). Der
Ein-Aufruf-Arm aus #17 ist per Default aus, sein Zwei-Stufen-Prompt byte-identisch verifiziert.

## Ergebnis 1 — die Verschwendung ist weg (das war das Ziel)

| | vorher | nachher |
|---|---|---|
| `negotiate`-Aktionen | 267 | **11** |
| davon am Guard gestorben | 253 (**94,8 %**) | **0 (0,0 %)** |
| `negotiation_blocked` | – (Ereignis gab es nicht) | 1 |

Je Seed: 56 / 64 / 65 / 68 tote Angebote → **0 / 0 / 0 / 0**. Das Verhandlungsvolumen fällt um 96 %,
weil die KI nicht mehr anbietet, was ohnehin verworfen wird.

Das eine verbliebene `negotiation_blocked` ist **kein Leck, sondern ein Gleichzeitigkeits-Rennen**:
unter FUT-46 entscheiden alle auf dem Rundenanfangs-Zustand, ein in Runde N geschlossenes Bündnis kann
die Optionen eines Dritten in Runde N nicht mehr erreichen. Die Engine fängt es beim Anwenden ab.

## Ergebnis 2 — es entstehen NICHT mehr Bündnisse

| | vorher | nachher |
|---|---|---|
| Bündnisse geformt | 6 | 7 |
| Bündnis-Runden gesamt | 175 | 233 |
| erstes Bündnis (Ø Runde) | 6,0 | 5,5 |

Je Seed: 2 / 1 / 2 / 1 → 2 / 1 / 2 / **2**. Nur ein einziger Seed ändert sich.

**Damit war die ursprüngliche Deutung von #45 falsch.** Der Guard hat nie Bündnisse verhindert — sie
bildeten sich vorher genauso oft. Er hat den *Eindruck* erzeugt, die KI bekomme keine zustande, weil
95 % ihrer sichtbaren Diplomatie-Aktivität ins Leere lief. „KI-Bündnisse konvergieren nicht" war eine
Fehldiagnose am Symptom.

## Was wirklich dahintersteckt: der Tisch ist strukturell gesättigt

Bei **vier Spielern und einem Bündnis pro Spieler** sind höchstens **zwei** Pakte gleichzeitig möglich —
und die stehen im Schnitt in **Runde 5,5**. Danach gibt es außer Kündigung nichts mehr zu verhandeln.
Die 11 verbliebenen Angebote sind genau das kurze Fenster davor.

Wer lebendigere KI-Diplomatie will, muss deshalb an der **Regel** ansetzen (mehrere Bündnisse? zeitlich
befristete Pakte? Nichtangriffspakt als leichtere Stufe?), nicht am Prompt. Das ist eine
Design-Entscheidung, keine Reparatur.

## Ergebnis 3 — Verrat bleibt unmessbar

`terminate`-Aktionen 6 → 10, verteilt über vier Personas. Unter ~30 Ereignissen je Arm trägt keine
Persona-Aufschlüsselung. Der Grund ist jetzt benennbar: bei 40 Runden Deckel und Bündnissen ab Runde 5,5
erreicht kaum ein Spiel die Endspiel-Lage, in der ein Verrat sich auszahlt. Für die an #45 gehängte
#15-Hälfte braucht es **längere Spiele** (Deckel deutlich über 40) oder deutlich mehr davon — nicht
denselben Aufbau noch einmal.

## Reproduzieren

```bash
python3 tools/analyze_alliance_effect.py docs/sim-runs/alliance-fix-effect-todo45
```

⚠ Das Skript prüft **strikt** gegen den Zustand VOR der Runde (`formed_turn < turn`). Mit `<=` zählt man
das FUT-46-Rennen als Defekt mit — daran hat ein erstes Prüfskript den Fix fälschlich für abwesend
erklärt, und es verschiebt die Vorher-Quote um ~1 pp (96,6 statt 95,7 %).
