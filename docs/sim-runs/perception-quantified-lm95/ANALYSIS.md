# Wahrnehmung: eine ZAHL wird zitiert, ein Etikett nie (FUT-49 Stufe 1, LM-95, 2026-07-31)


> ⚠ **Vorbehalt (2026-08-01): Kündigungsfristen liefen in diesem Lauf nie ab.**
> `simulation_runner.gd` rief die Fristverarbeitung nie auf, also blieb jeder gekündigte Pakt für immer
> `"terminating"` — und AL-23a lässt einen solchen Pakt **weiter binden**. Zwei Ex-Partner konnten
> einander nie wieder bekämpfen. In diesem Lauf: **6 Kündigungen, 0 Auflösungen.**
>
> **Betroffen sind hier** nur die Ausgänge (T100/T66/T18/T100, ein geteilter Sieg), die der Text ohnehin ausdrücklich weder als Beleg noch als Gegenbeleg führt. Der Kernbefund — eine Zahl wird zitiert, ein Etikett nie — ist eine Prompt-Messung und steht.
>
> **Nicht betroffen** bleibt alles Prompt-Nahe (Zitate, Ausschuss, Latenz) und die Bündnisdauer als
> Zeitspanne zwischen Schließen und Kündigen — das ist die Entscheidung, nicht ihr Ausgang.
> Vollständig: [README-MESSFEHLER-KUENDIGUNGSFRIST.md](../README-MESSFEHLER-KUENDIGUNGSFRIST.md),
> behoben in `8a9224c`.

**Aufbau.** Binary aus Tag `fut49-stage1` (= 1747824; der Branch `fut49-perception` ist nach dem
Rückmerge auf den Feature-Branch entfallen) — Stufe 1 vollständig, **ohne** Stufe 2/3 — funktional bestätigt:
Marke im Prompt, `SCORING` 0×). Vier Seeds 42–45 mit denselben Persona→Slot-Rotationen wie
`../alliance-reflex-todo95/affirm-gate`, 100 Runden, dom60, allied victory. 870 Entscheidungen.

## Das Ergebnis in einer Tabelle

| Fassung | Zitate der Lage in den Begründungen |
|---|---|
| ohne Wahrnehmung (`affirm-gate`) | 1 von 695 (0 %) |
| Marke in der **Bestandsliste** (1a–1f) | **0 von 392** |
| Etikett `opens-dark` **an der Option** (1g, erste Fassung) | **0 von 141** |
| **Zahl** `revealsN-unseen` an der Option (LM-95) | **44 von 870 = 5,1 %** |

Belege sind inhaltlich passend, nicht bloß Stichwort-Treffer:

> *„S8 is a trivial capture (estDef 3) that secures the southern flank **and reveals fog**."*
> *„attacking nearby low-prod targets grows our empire while **revealing**…"*

Das Modell wägt die Sichtausbeute gegen Produktion und Stärke ab — genau der Zweck.

## Was daran die Lehre ist

Die erste Erklärung für das Scheitern war **falsch**. Nach 1a–1f (0 Zitate) lautete die Hypothese: die
Information sitzt am falschen Ort, denn der Prompt sagt *„every option below is ALREADY scored for you …
trust them and pick"*. Getestet wurde sie, indem **dasselbe Etikett** an die Option wanderte — Ergebnis
weiterhin **0 von 141**, bei 378 Gelegenheiten im Prompt. Erst die **Quantifizierung** wirkte.

Der Grund ist an den Begründungen ablesbar. Worauf sie sich stützen (über dieselben Entscheidungen
gezählt): Dominanz/Aufstand 72 %, Produktion 64 %, Grenze 48 %, Ankunftszeit 46 %, estDef 45 % —
**ausnahmslos Größen mit einem Betrag** (`prod4`, `estDef9`, `arrives turn 4`, `dominance 1.43`). Ein
Etikett hat kein Maß, gegen das sich abwägen ließe.

⚠ **Damit ist auch FUT-40 D neu zu lesen:** die dortige Lehre war nicht „die Information an den
Entscheidungsort", sondern „**mit konkreten Kosten**". Die Platzierung kam dort mit, war aber nicht der
wirksame Teil. Zwei getrennte Messungen waren nötig, um das auseinanderzuhalten — hätte ich Platzierung
und Quantifizierung gleichzeitig geändert, wüsste ich bis heute nicht, welche der beiden es war.

## Zwei Definitionsfehler auf dem Weg (beide durch Ausprobieren gefunden)

1. **„Was liegt dahinter" war die falsche Frage.** Gezählt wurde zuerst Unerkundetes *jenseits* des
   Systems — damit bekam ein System am Kartenrand **0**, obwohl dort am meisten unbekannt ist. Gezählt
   wird jetzt, was seine Eroberung **einbringt**: unerkundete Sektoren im Sensorradius.
2. **Die Rasterweite entschied über den Informationsgehalt.** Bei 4×4 lag die Zahl fast überall bei 2 —
   eine Konstante sagt nichts. Bei 8×8 reicht sie von 4 im eigenen Gebiet bis 12 an der dunklen Grenze.
   Der Test prüft deshalb, dass die Zahl **zur Dunkelheit hin steigt**, nicht dass sie vorhanden ist.

## Keine Verschlechterung

| | Ausschuss | Fallbacks | Latenz (Median) | Prompt |
|---|---|---|---|---|
| ohne Wahrnehmung | 9,0 % | 0 | 13,5 s | 27 751 |
| mit Zahl | **6,9 %** | 0 | 14,7 s | 28 044 |

Ausschuss sogar niedriger, Prompt +293 Zeichen (ein Prozent), Latenz +1,2 s. Das vereinbarte Warnsignal
ist nicht eingetreten.

## Was NICHT gezeigt ist

- **Die diplomatische Hälfte bleibt bei 0 Zitaten** — aber aus Mangel an Gelegenheit: die Partner-Option
  erscheint kaum, weil Eröffnungsgate und laufende Verhandlungen sie unterdrücken. Das braucht einen
  Aufbau, der Diplomatie erzwingt, sonst misst man nichts.
- **Ob die Entscheidungen dadurch besser werden.** Bei vier Spielen dominiert die Startposition; Ausgänge
  (T100/T66/T18/T100, ein geteilter Sieg) sind hier weder Beleg noch Gegenbeleg. Gezeigt ist der
  Mechanismus — die Information kommt an und wird abgewogen — und die Abwesenheit von Verschlechterung.

## Reproduzieren

```bash
python3 tools/analyze_situation_citations.py   # falls angelegt; sonst die Muster aus dieser Datei
```
Vorher-Arm: `../alliance-reflex-todo95/affirm-gate`. Zwischenstände: `../perception-stage1-todo99`.
