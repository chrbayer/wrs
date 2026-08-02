# Geteilter Sieg an gegen aus — erste Messung auf korrigierter Grundlage (2026-08-02)

**Aufbau.** Zwei Arme, **gleicher Seed 42**, gleiche Karte, gleiche Startpositionen, gleiche
Persona→Slot-Rotation, dom60, 100 Runden. Unterschied: **nur** `--allied-victory`.
Binary `exports/wrs_sim_arms`, Commit siehe `PIN.txt`.

Erste Messung, bei der das Modell auf das Ziel spielt, das die Engine wertet (#114), und bei der
Kündigungsfristen ablaufen (#104), die Abkühlzeit wirkt (#105/#109), das Kündigungsgate ein Ereignis ist
(#106) und die Bündnisfrage ausdrücklich gestellt wird (#112).

## Ergebnis

| | shared-on | shared-off |
|---|---|---|
| Ende | **T16**, geteilter Sieg (p0+p2) | **T53**, **Solo**-Sieg (p2) |
| Eliminierungen | keine | 2 (T26, T51) |
| Pakte | 2, erster T6 | 2, erster T5 |
| Kündigungen | 0 | 0 |
| `dissolved_total_bloc` | 0 | **2 (T52)** |
| Entscheidungen | 64 | 183 |
| `seek_ally` = ja | 6 von 64 (9,4 %) | 5 von 183 (2,7 %) |

**Die Zielsetzung ändert den Spielverlauf massiv** — 16 gegen 53 Runden, geteilter gegen alleiniger Sieg,
keine gegen zwei Eliminierungen. Der Arm ohne geteilten Sieg wird tatsächlich ausgefochten.

**Das Bündnis*verhalten* unterscheidet sich dagegen kaum.** Beide Arme: zwei Pakte, beide früh (T5/T6),
in beiden **null Kündigungen**. Die Erwartung „ohne geteilten Sieg entstehen Pakte später und werden
gebrochen" ist in beiden Hälften **nicht eingetreten**.

## AL-01b hat im laufenden Spiel funktioniert

Der interessanteste Vorgang steht im shared-off-Arm bei **T52**: p0 fiel T26, p1 fiel T51, damit waren nur
noch p2 und p3 übrig — und die beiden waren verbündet, also **ein Block aus allen aktiven Spielern**.
`dissolved_total_bloc` löste beide Pakte sofort auf. Bei T53 gewann p2 allein.

⚠ **Erste Fehldeutung, hier festgehalten, weil sie lehrreich ist.** Aus den Begründungen bei T52/T53 —
beide planen Angriffe auf den jeweils anderen — und dem fehlenden Kündigungsangebot hatte ich zunächst
geschlossen, das Modell bleibe bis zur eigenen Niederlage loyal und das Endspiel-Gate sei defekt. Beides
war falsch: die Angriffe waren **erlaubt**, weil der Pakt bereits aufgelöst war, und das Gate schwieg,
weil es **kein Bündnis mehr zu überdenken gab**. Geprüft wurde erst die Funktion (arbeitet korrekt), dann
der echte Zustandsaufbau (liefert korrekt 2 Lebende) — und zuletzt das Ereignisprotokoll, wo die Auflösung
stand. **Die Ereignisliste hätte am Anfang stehen müssen, nicht am Ende.**

## ⚠ Und daraus folgt eine offene Entwurfsfrage

AL-01b **nimmt den letzten beiden die Verratsentscheidung ab.** Genau die Lage, für die AL-69 und LM-45
gebaut wurden — „ein Pakt, der nicht mehr in einen Sieg umgewandelt werden kann, ist ein Patt, also muss
die Entscheidung auf den Tisch" — tritt nie ein, weil die Obergrenze den Pakt vorher auflöst.

Das ist kein Fehler; die Regel tut, was sie soll. Aber es heißt: **die Endspiel-Bedingung des
Kündigungsgates (`alive <= 2`) ist bei vier Spielern toter Code.** Sie kann nur feuern, wenn zwei
Überlebende *nicht* verbündet sind — und dann gibt es nichts zu kündigen.

## Was die Messung NICHT beantworten kann

⚠ **Die Zitatquoten für #115 sind wertlos**: 10 Diplomatie-Entscheidungen je Arm. Vorher waren es 30–59.
`seek_ally` unterdrückt Vorschläge so wirksam, dass der Nenner für diese Messung zusammengebrochen ist —
**die Reparatur hat das Messinstrument unbrauchbar gemacht**. Für #115 braucht es entweder mehr Spiele
oder eine Messung, die nicht an Diplomatie-Aktionen hängt.

- Dominanz bleibt der genannte Grund: 100 % (shared-on) und 80 % (shared-off).
- LM-96: wieder **0**, in beiden Armen. Vierte Messung.

## Reproduzieren

`WRS_SIM_BIN=exports/wrs_sim_arms` und die beiden Aufrufe aus `PIN.txt`; Auswertung mit
`tools/analyze_partner_citations.py`.
