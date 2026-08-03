# Blöcke an gegen aus (AL-72) — und der Grund, warum die Frage so nicht beantwortbar ist (2026-08-03)

**Aufbau.** Gepaart: 4 Seeds × 2 Arme, gleicher Seed **und** gleiche Persona→Slot-Belegung je Paar, vier
zyklische Rotationen (BALANCE §17a). Nur `--blocs` unterscheidet sich. dom60, geteilter Sieg **an**,
4 Spieler, small, max. 60 Runden. Binary `exports/wrs_sim_blocs`. 7,4 h Rechenzeit.

---

## Der Befund ist nicht die Tabelle, sondern was in ihr FEHLT

| Spiel | Arm | Runden | Pakte | größter Block |
|---|---|---|---|---|
| s42 | blocs | 28 | 2 | **2** |
| s43 | blocs | 46 | 3 | **3** |
| s44 | blocs | 60 | 2 | **2** |
| s45 | blocs | 60 | 3 | **2** |

**In drei von vier Spielen des Blocks-Arms ist nie ein Block entstanden.** Es bildeten sich zwei
getrennte Zweierbündnisse — also exakt das, was der Paarweise-Arm auch produziert. Die gesamte Maschinerie
aus Stufe 3 (Aufnahme, einstimmige Zustimmung, Anträge, Blockchat) lief in **einem** von vier Spielen an.

## Der Grund ist ZWEIGETEILT — und meine erste Lesart war falsch

```
s42:  T5 form(p0,p1)   T5 form(p2,p3)     → gesperrt
s43:  T6 form(p1,p2)  T13 form(p1,p3)  T13 form(p2,p3)   → Block aus 3
s44:  T8 form(p0,p1)  T27 form(p2,p3)     → gesperrt ab T27
s45:  T4 form(p2,p3)   T6 form(p0,p1)  T28 diss(p0,p1)  T35 form(p0,p1)
```

Bei vier Spielern decken zwei disjunkte Paare das ganze Feld ab; jede weitere Allianz verbände beide und
legte alle vier aktiven Spieler in einen Block, was AL-01b verbietet.

⚠ **Zuerst hatte ich daraus geschlossen, das Modul sei ab diesem Moment „für den Rest der Partie tot“.
Das ist falsch, und s45 widerlegt es im selben Datensatz:** bei T28 löste sich p0/p1 auf, das Feld war
sieben Runden offen — und die beiden schlossen bei T35 **wieder dasselbe Paar**. Eine Kündigung öffnet
das Feld also sehr wohl wieder. Die Kappe macht Blöcke nicht unmöglich, sie verlangt eine Kündigung samt
Frist als Vorleistung.

Gezählt, wie viele Runden eine Aufnahme überhaupt **legal** gewesen wäre (mindestens ein Verbündeter und
mindestens ein Freier):

| Spiel | Runden | kein Pakt | **Aufnahme möglich** | durch Kappe gesperrt |
|---|---|---|---|---|
| s42 | 28 | 4 | **0** | 24 |
| s43 | 46 | 5 | **41** | 0 |
| s44 | 60 | 7 | **19** | 34 |
| s45 | 60 | 3 | **9** | 48 |
| **Summe** | **194** | 19 (10 %) | **69 (36 %)** | **106 (55 %)** |

**In diesen 69 offenen Runden gab es genau EINE Aufnahme** (s43, T13). Der schärfste Einzelfall ist s44:
19 Runden offen, kein Block.

Also zwei Ursachen, nicht eine:

1. **Die Kappe kostet Gelegenheit** — 55 % aller Runden gesperrt. Umkehrbar, aber nur über eine Kündigung
   und deren Frist.
2. **Das Modell greift auch dann kaum zu, wenn es könnte** — 1 Aufnahme in 69 offenen Runden. In s45 stand
   die Gelegenheit sieben Runden und wurde benutzt, um das alte Paar neu zu schließen.

Der zweite Punkt ist ein **Prompt-Befund, kein Regelbefund**, und er hat dieselbe Form wie #110: dort war
nicht klar, was ein Bündnis BRINGT, bis es dastand. Was eine **Erweiterung** bringt, steht bis heute
nirgends — dass ein Dreierblock die kombinierte Schwelle schneller erreicht als jedes Paar, und dass der
Vierte dann allein gegen drei steht.

⚠ **Nicht bestätigt: „dom60 beendet die Spiele zu früh."** Zwei der vier liefen die vollen 60 Runden, s43
lief 46. Zeit war da; s44 hatte 19 offene Runden und nutzte keine.

## Was die aggregierten Zahlen deshalb NICHT sagen

| Arm | Spiele | Ø Runden | Pakte | Kündigungen | Ø Haltedauer |
|---|---|---|---|---|---|
| blocs | 4 | 48,5 | 10 | 3 | 32,0 |
| pairs | 4 | 32,2 | 7 | 2 | 20,6 |

Der Blocks-Arm läuft länger und hält Pakte länger, in jedem der vier Paare. **Diese Differenz darf man
den Blöcken nicht zuschreiben** — in drei der vier Spiele gab es keinen. Was zwischen den Armen
tatsächlich immer unterschiedlich war, ist der **Regeltext im Prompt** (*„a pact can GROW"* gegen
*„a pact is strictly BETWEEN TWO"*), nicht die Mechanik. Ob das die Spiellänge erklärt oder ob vier
Paare schlicht zu wenig sind, entscheidet dieser Lauf nicht.

Keine Eliminierungen in acht Spielen — auch das begrenzt, was sich hier ablesen lässt.

## Konsequenz

Die Frage *„machen Blöcke aus dem Bündnis eine Entscheidung?"* bleibt bei vier Spielern unbeantwortet —
aber aus zwei trennbaren Gründen, die verschiedene Antworten verlangen:

1. **Gegen die fehlende Gelegenheit (55 % gesperrt): bei 5–6 Spielern messen.** Dort verbindet die
   Verschmelzung zweier Paare nur vier Spieler, bleibt unter der Kappe und ist erlaubt. Der billigste
   Schritt, und er ändert keine Regel.
2. **Gegen den fehlenden Zugriff (1 Aufnahme in 69 offenen Runden): sagen, was eine Erweiterung BRINGT.**
   Heute nennt der Prompt nur die Bedingung (*„nur wenn JEDES Mitglied zustimmt"*) — also den Preis, nicht
   den Ertrag. Dieselbe Lücke, die #110 für das Bündnis selbst geschlossen hat.
3. **AL-01b anzufassen ist NICHT nötig** und wäre nach diesem Befund auch nicht die richtige Stelle: die
   Kappe verhindert Blöcke nicht, sie verteuert sie. Der Vorschlag aus der ersten Fassung dieser Analyse
   (Aufnahme erlauben, Gesamtblock sofort auflösen) widerspricht `project_alliance_bloc_cap` und wird
   hiermit zurückgezogen.

## Reproduzieren

`tools/run_blocs_ab.py` (`WRS_SIM_BIN=exports/wrs_sim_blocs`), Manifest in `manifest.json`.
Die Blockgrößen stammen aus den `formed`/`dissolved`-Ereignissen der `games-*.jsonl` als
Zusammenhangskomponenten je Runde.
