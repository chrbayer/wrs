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

## Und der Grund ist strukturell, nicht zufällig

```
s42:  T5 form(p0,p1)   T5 form(p2,p3)   → ab T5 gesperrt
s43:  T6 form(p1,p2)  T13 form(p1,p3)  T13 form(p2,p3)   → Block aus 3
s44:  T8 form(p0,p1)  T27 form(p2,p3)   → ab T27 gesperrt
s45:  T4 form(p2,p3)   T6 form(p0,p1)   → ab T6 gesperrt
```

Bei **vier** Spielern decken zwei disjunkte Paare das ganze Feld ab. Jede weitere Allianz würde die
beiden Paare verbinden — und damit **alle vier aktiven Spieler** in einen Block legen, was AL-01b
verbietet. Ab dem Moment, in dem das zweite disjunkte Paar steht, ist das Blockmodul für den Rest der
Partie **tot**.

Es ist also ein **Wettlauf**: entweder wächst das erste Bündnis durch eine Aufnahme, bevor sich ein
zweites Paar bildet — oder es gibt in diesem Spiel nie einen Block. In diesem Lauf: 1 zu 3.

⚠ **Und das ist speziell für vier Spieler.** Bei fünf oder sechs verbindet die Verschmelzung zweier Paare
nur 4 Spieler, bleibt also unter der Kappe und ist erlaubt. Die gesamte LLM-Messreihe dieses Projekts
läuft bei **vier** Spielern — genau der Zahl, bei der sich das Modul selbst aussperrt.

Dieselbe Regel, dieselbe Art von Nebenwirkung wie in #116, wo AL-01b die Endspiel-Bedingung
(`alive <= 2`) unerreichbar machte. **AL-01b nimmt mehr Entwurfsraum weg, als beim Aufstellen sichtbar war.**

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

Die Frage *„machen Blöcke aus dem Bündnis eine Entscheidung?"* ist bei vier Spielern **nicht messbar**,
weil das Modul dort in aller Regel gar nicht erst anspringt. Zu klären ist zuerst der Entwurf:

1. **Bei 5–6 Spielern messen.** Dort sperrt AL-01b nicht, und Blöcke sind eine echte Option neben Paaren.
2. **Oder AL-01b überdenken** — die Kappe *„nie alle aktiven Spieler"* ist als Regel richtig (ein
   Gesamtblock gewinnt sofort), aber sie schneidet bei vier Spielern die Mechanik mit weg. Denkbar wäre,
   statt der Verhinderung die sofortige Auflösung greifen zu lassen, die es ohnehin schon gibt
   (`dissolved_total_bloc`) — dann bliebe die Aufnahme erlaubt und der Gesamtblock zerfiele bei Abschluss.
   ⚠ Das widerspricht der bewussten Entscheidung aus `project_alliance_bloc_cap`; nicht ohne neuen
   Entschluss anfassen.

## Reproduzieren

`tools/run_blocs_ab.py` (`WRS_SIM_BIN=exports/wrs_sim_blocs`), Manifest in `manifest.json`.
Die Blockgrößen stammen aus den `formed`/`dissolved`-Ereignissen der `games-*.jsonl` als
Zusammenhangskomponenten je Runde.
