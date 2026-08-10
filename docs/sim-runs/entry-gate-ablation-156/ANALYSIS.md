# Das Eingangsgate wirkt — nachgemessen, nachdem die KI Angebote überhaupt sieht (2026-08-10)

**Aufbau.** Zwei Läufe desselben Treibers, **identische Flags und Seeds**
(`--victory=dom60 --allied-victory=1`, Seed `1000 + rot·100`), vier zyklische Taktik-Rotationen
(BALANCE §17a), 200 Spiele je Rotation und Arm. Einziger Unterschied: `WRS_ABLATE=entry_coherence`
schaltet das Eingangsgate aus #151 ab — es rechnet den Grund weiterhin aus und **verwirft ihn**.

- Gate **an**: `docs/sim-runs/sighted-155`
- Gate **aus**: dieser Lauf

---

## 1. Warum das erst jetzt messbar ist

#151 stellte den Eingang so um, dass er die **echte** Kündigungsregel fragt, statt eine Kopie zu pflegen.
Der damalige Lauf (`hdip-cons151`) fand **keine Wirkung** — und konnte auch keine finden: das Gate für
**eingehende** Angebote sitzt in `_evaluate_incoming_offer`, und bis #155 zeigte der Simulator der
Heuristik nie ein eingehendes Angebot. Gemessen wurde also die halbe Änderung gegen einen blinden Gegner.

## 2. Ergebnis

| (Diplo-Arm, 800 Spiele) | Gate **an** | Gate **aus** |
|---|---|---|
| binnen 1 Runde gekündigt | **22 %** | 34 % |
| vor der 5-Runden-Schwelle | **33 %** | 44 % |
| Median Runden bis Kündigung | **5** | 3 |
| Pakte geschlossen | 1709 | 2296 |
| nie gekündigt | 19 % | 17 % |
| geteilte Siege | 266 | 286 |
| Zeitabläufe | 425 | 419 |
| Spiele mit einem Dreierblock | 102 | 131 |

**Das Gate halbiert beinahe die Sofortfluktuation** (34 % → 22 %) und hebt die mittlere Paktdauer von 3
auf 5 Runden — genau auf `SHARED_WIN_MIN_HOLD_TURNS`, die Schwelle, ab der ein Pakt überhaupt etwas
einbringen kann.

> ⚠ **KORREKTUR (2026-08-10, #158): das „genau" war ein BODEN, kein Ergebnis.** Die Halteklausel (AL-74)
> rechnete ihren Anteil auf einer Basis, die die unbesetzten Sterne aus dem Nenner ließ, und lag damit
> fast immer über der Schwelle — sie unterdrückte also **jede** Kündigung während der ersten
> `SHARED_WIN_MIN_HOLD_TURNS` Runden. Der Median konnte gar nicht unter 5 liegen. Mit richtiger Basis
> (`docs/sim-runs/share-basis-158`) beträgt die Sofortfluktuation dieses Arms **43 %** statt 22 % und der
> Median **1** statt 5.
>
> Der **Vergleich** hier bleibt gültig: beide Arme trugen dieselbe Klausel, und das Gate hat etwas bewegt.
> Die **absoluten Haltbarkeitszahlen** beschreiben aber nicht das Eingangsgate, sondern den Rechenfehler.

**Es kostet Menge.** Ohne Gate werden 34 % mehr Pakte geschlossen und 28 % mehr Dreierblöcke erreicht —
aber sie zerfallen schneller.

| Siegrate | Gate an | Gate aus |
|---|---|---|
| BALANCED | 0,154 | 0,171 |
| FORTRESS | **0,158** | 0,149 |
| ECONOMY | 0,119 | 0,123 |
| RUSH *(ohne Diplomatie — Kontrolle)* | 0,045 | 0,038 |

Kontrollarm ohne Diplomatie: **626 Zeitabläufe in beiden Läufen**, bitgleich. Nur der Diplomatiepfad hat
sich bewegt.

## 3. Wie das zu lesen ist

**Auf das Ergebnis wirkt das Gate nicht.** Geteilte Siege 266 gegen 286 und Zeitabläufe 425 gegen 419
liegen im Rauschen (Differenzen von 20 bzw. 6 bei Erwartungswerten um 275 bzw. 420). Wer das Gate mit
„mehr Siege" begründen wollte, findet hier keinen Beleg.

**Auf die Beschaffenheit der Bündnisse wirkt es deutlich.** Ein Pakt, der im Median drei Runden hält, ist
Rauschen; einer, der fünf hält, ist eine Entscheidung — und FUT-49 ist genau darüber definiert
(„Bündnisse als Entscheidung"). Das Gate liefert, was #151 versprochen hat, und nichts darüber hinaus.

⚠ **Die ehrliche Alternative steht damit auf dem Tisch:** wer viele, kurze Pakte für das lebendigere
Spiel hält, hat mit dem abgeschalteten Gate messbar mehr davon, bei gleichem Ausgang. Das ist eine
Entwurfsfrage, keine Korrektheitsfrage — und sie sollte als solche entschieden werden, nicht implizit.

## Reproduzieren

`GAMES=200 MAXT=80 RUN_TAG=hdip-abl156 WRS_SIM_BIN=exports/wrs_sim_hdip8
WRS_ABLATE=entry_coherence python3 tools/run_heuristic_diplomacy_ab.py`, Vergleich gegen
`hdip-sighted155` mit `tools/analyze_hdip_churn.py`.

⚠ **Erst mit dem Treiber messen, nicht von Hand.** Ein erster Handlauf setzte `--dominance=60` statt
`--victory=dom60 --allied-victory=1` und für alle Rotationen denselben Seed — Ergebnis: 0 geteilte Siege
und 607 Zeitabläufe, also ein anderes Spiel. Die beiden Arme waren untereinander stimmig und mit der
Serie unvergleichbar.
