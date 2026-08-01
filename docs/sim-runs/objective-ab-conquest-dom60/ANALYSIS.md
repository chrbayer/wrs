# OBJECTIVE-Zeile (AL-70) — gepaarter A/B conquest vs dom60 (ToDo #15, 2026-07-29)


> ⚠ **Vorbehalt (2026-08-01): Kündigungsfristen liefen in diesem Lauf nie ab.**
> `simulation_runner.gd` rief die Fristverarbeitung nie auf, also blieb jeder gekündigte Pakt für immer
> `"terminating"` — und AL-23a lässt einen solchen Pakt **weiter binden**. Zwei Ex-Partner konnten
> einander nie wieder bekämpfen. In diesem Lauf: **12 Kündigungen, 0 Auflösungen.**
>
> **Betroffen sind hier** die Ausgänge und damit der Satz, die Endspiel-Lage sei nie eingetreten — sie konnte gar nicht eintreten, solange gekündigte Pakte weiterbinden.
>
> **Nicht betroffen** bleibt alles Prompt-Nahe (Zitate, Ausschuss, Latenz) und die Bündnisdauer als
> Zeitspanne zwischen Schließen und Kündigen — das ist die Entscheidung, nicht ihr Ausgang.
> Vollständig: [README-MESSFEHLER-KUENDIGUNGSFRIST.md](../README-MESSFEHLER-KUENDIGUNGSFRIST.md),
> behoben in `8a9224c`.

**Frage.** Differenziert die echte OBJECTIVE-Zeile im Prompt — die dem Modell sagt, *wie* dieses Spiel
gewonnen wird — die Zielwahl und den persona-getriebenen Verrat?

**Aufbau.** 8 Spiele, 4 Seeds × 2 Arme. Beide Arme eines Paares teilen **Seed und Persona→Slot-Belegung**;
einzig `--victory` unterscheidet sie (`conquest` = alle eliminieren vs. `dom60` = 60 % Produktionsanteil).
Damit hebt sich der Startpositions-Confound **innerhalb** eines Paares auf, und die 4 zyklischen
Rotationen setzen jede Persona genau einmal in jeden der 4 Start-Slots. Karte `small`, 4 LLM-Spieler,
Rundengrenze 40, aktueller Build **mit** Diplomatie/Chat/Ledger. 1 160 Entscheidungen.

Gemessen wird **pro Entscheidung**, nicht als Siegrate: nach `perm24-dom75-persona-seed7` dominiert die
Startposition den Ausgang so stark, dass die Siegrate bei erreichbarem n nichts auflöst (siehe ToDo #12).

> ⚠ **Erhoben VOR dem #45-Fix (LM-88).** Dieser Lauf hat den Defekt selbst aufgedeckt: 97 % aller
> Bündnisangebote starben an einem stillen `return`, weil die Optionen Partner anboten, die die Engine
> kommentarlos verwarf. **Was das für die Ergebnisse heißt:** Der Doktrin-Befund (Abschnitt 1) ist
> unberührt — der Defekt steckte in *beiden* Armen identisch (267 zu 267 Verhandlungen), das Design ist
> gepaart, und `defend` ist keine Diplomatie-Größe. Die **Diplomatie-Zahlen in Abschnitt 2 beschreiben
> dagegen den kaputten Zustand** und sind als Diagnose zu lesen, nicht als Verhalten der gefixten Version.
> Sie sind der Grund, warum die Verrats-Frage dort als *nicht messbar* endet — nach dem Fix ist sie neu
> zu erheben (das ist eine neue Messung, keine Wiederholung dieser).

## Ergebnis 1 — die OBJECTIVE-Zeile erreicht die Doktrin (belegt)

Schärfstes Signal ist `defend`, **in allen vier Paaren gleichgerichtet**:

| Seed | conquest defend % | dom60 defend % | Differenz |
|---|---|---|---|
| 42 | 4,8 | 18,1 | −13,3 |
| 43 | 0,0 | 4,3 | −4,3 |
| 44 | 0,0 | 6,0 | −6,0 |
| 45 | 0,0 | 8,0 | −8,0 |

Unter *conquest* verteidigt das Modell praktisch nie — in 3 von 4 Spielen **exakt 0 %** —, unter *dom60*
zu 4–18 %. Das ist mechanisch stimmig: wer jeden Rivalen eliminieren muss, kommt mit Sitzenbleiben nicht
ans Ziel; wer einen Produktionsanteil braucht, schon.

Gepoolt: `attack` 64 % / `defend` 1 % (conquest) gegen 51 % / 9 % (dom60).

Angriffe pro Zug 1,55 vs. 1,40 zeigt in dieselbe Richtung, ist aber **nur in 3 von 4 Paaren** so
(Seed 44 dreht: 1,65 vs. 1,52 → −1,9 pp bei `attack`-Anteil). Gestützt, nicht gesichert.

## Ergebnis 2 — der Verrats-Teil ist mit diesem Aufbau NICHT messbar

| | conquest | dom60 |
|---|---|---|
| Verhandlungen | 267 | 267 |
| Zustimmungen (Bündnis kommt zustande) | 7 | 6 |
| `terminate` (Verrat) | **8** | **6** |

Das Diplomatie-Volumen ist identisch — 267 gegen 267. Bündnisse entstehen zu selten (6–7 je Arm über je
4 Spiele), und auf 8 bzw. 6 Verratsereignissen ist die Persona×Objective-Tabelle reines Rauschen: warlord
verrät dort unter *dom60* häufiger als unter *conquest*, auf 1 bis 3 Ereignissen.

**Die eigentliche Einschränkung ist aber der Aufbau, nicht das n:** **kein einziges Spiel wurde
entschieden** (alle 8 liefen in die 40-Runden-Grenze, `winner = -1`). Die Lage, in der AL-70 Verrat
treiben *soll* — ein geteilter Sieg lässt sich in einen Alleinsieg umwandeln —, ist damit nie eingetreten.
Ein längerer Lauf allein reicht nicht: solange Bündnisse so selten zustande kommen, gibt es nichts zu
brechen. **Der Verrats-Teil hängt an ToDo #45** („KI-Bündnisse konvergieren nicht") und wird erst danach
sinnvoll messbar.

## Nebenertrag

- **Persona-Verhalten, voll slot-rotiert** (jede Persona in allen 4 Slots) — die Grundlage, auf der
  ToDo #12 geschlossen wurde: opportunist `attack` 78 % / 1,59 Angriffe, warlord 72 % / 1,64,
  merchant `expand` 56 % / 1,35, warden `defend` 22 % / 1,30.
- **Arm-A-Baseline für ToDo #17** (unkontendiert, aktueller Build): Stage 1 median 8,2 s, Stage 2 6,2 s,
  Ausschuss 8,5–8,9 %, 0 Fallbacks.

## Reproduzieren

```bash
python3 tools/analyze_objective_ab.py docs/sim-runs/objective-ab-conquest-dom60
```

Je Spiel liegen `games.jsonl` (Rundenverlauf, Eliminationen, Sieger) und `llm_eval.jsonl`
(eine Zeile je Entscheidung: Doktrin, Diplomatie-Aktionen, Order-Statistik, Latenz) im Verzeichnis
`s<seed>-<arm>/`. `manifest.json` hält die Slot→Persona-Belegung je Spiel.

**Reproduzierbarkeits-Vorbehalt** (wie bei den Persona-Läufen): der Seed fixiert Karte und Engine-RNG,
also den *Aufbau* — die *Spiele* nicht, weil das LLM bei Temperatur sampelt. Das archivierte
`llm_eval.jsonl` ist das reproduzierbare Artefakt.
