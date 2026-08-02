# Druck als Ereignis (#120) — wirkt am Eingang, und widerlegt meine These zum Ausgang (2026-08-02)

**Aufbau.** Zwei Arme, gleicher Seed 42, gleiche Rotation, dom60, 100 Runden, Unterschied nur
`--allied-victory`. Binary `exports/wrs_sim_arms3`, Commit siehe `PIN.txt`.
Vorlauf: `docs/sim-runs/arms2-pressure-reasons`.
Enden: **T19** (geteilter Sieg an) und **T68** (aus), 76 bzw. 240 Entscheidungen.

---

## 1. Das benannte Risiko von #120 ist nicht eingetreten

Der Eintrittsdruck feuert jetzt an **3–4 %** der Züge statt an 77 %. Die Sorge war, `seek_ally` könnte
mitfallen — dann hätte die Dauerfassung doch gewirkt und die Kreuztabelle es nur nicht gesehen.

Sie fällt nicht: **11,7 %** Ja im langen Arm gegen **6,0 %** im Vorlauf, 10,5 % gegen 21 % im kurzen
(ein Spiel je Arm, die Richtung zählt, nicht die Größe). Bündnisse entstehen weiter — 2 bzw. 5 Pakte.

## 2. Und der Druck bewegt die Antwort jetzt — vorher tat er es nicht

| | ja **mit** Druck | ja **ohne** Druck |
|---|---|---|
| shared-on | 2/2 = **100 %** | 6/74 = 8 % |
| shared-off | 6/10 = **60 %** | 22/230 = 10 % |

Einseitiger Fisher-Test auf dem langen Arm: **p = 2,3 · 10⁻⁴**. Vorlauf zum Vergleich: 6 % gegen 5 %,
also nichts. Dieselbe Größe, dieselbe Frage, nur die Auslöser sind Ereignisse statt Zustände.

⚠ **Was der Versuchsaufbau nicht trennen kann:** der Druck feuert genau dann, wenn eine Front aufgeht
oder die Dominanz abrutscht — Momente, in denen ein Pakt ohnehin naheliegt. Ob die **Zeile** wirkt oder
nur mit der Lage zusammenfällt, entscheidet diese Messung nicht. Dafür bräuchte es einen Arm, in dem
`alliance_pressure` leer zurückgibt und sonst alles gleich bleibt. Zu haben für einen Lauf.

## 3. ⚠ Meine These zum Kündigungsdruck ist widerlegt

In #122 hatte ich begründet, warum die Kündigungsseite **nicht** umgebaut werden muss: ihr Text ändere
sich von Runde zu Runde (1,25× → 3,0×, 8t → 19t), inert mache die *Invarianz* und nicht die
*Häufigkeit*. Erstmals gemessen, weil der Druck jetzt mitgeloggt wird:

| shared-off, Züge mit offenem Pakt (117) | mit Kündigungsdruck (94) | ohne (23) |
|---|---|---|
| `terminate` | 4 = **4 %** | 1 = **4 %** |
| `affirm` | 34 = 36 % | 12 = 52 % |

**p = 0,746.** Der Kündigungsdruck liegt an **80 %** der Paktzüge an und verschiebt die
Kündigungsquote um **nichts** — exakt das Bild, das der Eintrittsdruck vor #120 bot. Im kurzen Arm
dasselbe in schwächerer Form: 0/36 gegen 0/14.

**Die These trägt nicht.** Dass der Text sich bewegt, genügt nicht; was zählt, ist, ob er einen
**Moment** markiert. Und damit war meine Begründung von gestern genau das, was ich als Möglichkeit
benannt hatte — eine Rationalisierung dafür, funktionierenden Code nicht anzufassen. Sie stand als
falsifizierbare Aussage im `PIN.txt`, und sie ist gefallen.

ℹ Der `affirm`-Anteil geht unter Druck zurück (36 % gegen 52 %), also schwach in die erwartete
Richtung — bei 23 Vergleichszügen ohne Aussagekraft, und `terminate` ist die Zahl, um die es geht.

## 4. #121 hat das Missverständnis beseitigt

Im Vorlauf kündigte T58, um *„the 5t notice period"* für einen Angriff zu **nutzen** — was AL-23a
verbietet. Nach der Umformulierung lesen alle fünf Kündigungsbegründungen die Frist richtig:

- T20: *„terminating now starts the 5-turn notice period to attack them freely **once it expires**"*
- T29: *„Break pact with p0 now to allow attacking their weak systems **later**"*

Niemand versucht mehr, während der Frist anzugreifen. Die Frist wird jetzt als **Vorlaufzeit** geplant,
was sie ist.

## 5. Der #117-Befund hält

5 Pakte, 5 Kündigungen, **46 `affirm`** im langen Arm. Kein Reihenbruch, keine Rückkehr des
#95-Modus. Kündigungen bei T16/T20/T29/T45/T68, wieder über die ganze Partie verteilt.

## Reproduzieren

`WRS_SIM_BIN=exports/wrs_sim_arms3`, Aufrufe aus `PIN.txt`. Die Kreuztabellen entstehen direkt aus
`llm_eval-*.jsonl` (`seek_ally` × `ally_pressure`, `terminate` × `break_pressure_parts` bei
`pacts_open > 0`) — beide Größen liegen seit #120/#122 als eigene Felder vor, damit die Auswertung
nichts mehr rekonstruieren muss.
