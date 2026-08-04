# Kontrollarm zu #128: der Ertragssatz wirkt — aber nicht dort, wo ich es behauptet hatte (2026-08-04)

**Aufbau.** 5 Seeds × 1 Arm, 5 Spieler, `WRS_ABLATE=join_return`, sonst identisch zu
`docs/sim-runs/blocs5-al72`: gleiche Rotation, dom60, geteilter Sieg an, small, max. 60 Runden.
Binary `exports/wrs_sim_ablate128`, 6,8 h, **0 Heuristik-Fallbacks**.

**Ablation belegt, nicht behauptet:** über die fünf Prompt-Logs **1392 `JOINING`-Schilder, davon 0 mit
Ertragssatz**. Das Vergleichsbinary stammt vom selben Stand (vor #131/#132), die Arme unterscheiden sich
also nur in diesem einen Satz.

---

## 1. ⚠ Meine Zuschreibung aus #129 war falsch

|  | mit Ertragssatz | ohne |
|---|---|---|
| **Aufnahmen je Spiel** | **1,20** | **1,00** |
| Pakte gesamt | 23 | 22 |
| Spiele mit Block ≥ 3 | **5 von 5** | **5 von 5** |

**Der Satz bringt das Modell nicht dazu, häufiger jemanden aufzunehmen.** Blöcke entstehen in beiden Armen
in jedem Spiel, gleich groß, aus praktisch gleich vielen Pakten. #129 hatte genau das behauptet — „von 2 %
auf 14 % der Runden, in denen es könnte" — und die Ablation widerlegt es.

⚠ **Und die Quote, auf die ich mich dabei gestützt habe, ist ein Längenartefakt.** Sie steht auch hier:
14 % gegen 4 % je offener Runde. Aber der Zähler ist fast gleich (6 gegen 5), der **Nenner** unterscheidet
sich um das Dreifache (44 gegen 142 offene Runden) — weil die Spiele ohne den Satz länger laufen. Ein
Spiel, das sich hinzieht, sammelt offene Runden ein, ohne dass sich am Verhalten etwas ändert.

**Lehre fürs Maß:** „Aufnahmen je offener Runde" darf nicht allein stehen, wenn die Spiellänge selbst zur
Messgröße gehört. Beides gehört nebeneinander, und wo die beiden auseinanderlaufen, ist das der Befund.

## 2. Der Satz wirkt auf die UMSETZUNG, nicht auf die Bildung

|  | mit | ohne |
|---|---|---|
| **geteilte Siege** | **4 von 5** | **2 von 5** |
| Ø Spiellänge | **32,6** | **48,8** |
| Spiellänge je Seed | 35, 14, 14, 40, 60 | 39, 60, 60, 25, 60 |

Der Block entsteht so oder so. **Mit** dem Satz wird er in einen Sieg umgesetzt, **ohne** ihn bleibt er ein
Arrangement und die Partie läuft aus — dreimal in die vollen 60 Runden, obwohl ein Dreier- oder
Viererblock steht.

Inhaltlich schlüssig: der Satz nennt den kombinierten Anteil **gegen die Schwelle**. Er sagt nicht
„verbünde dich", sondern „ihr seid nah dran" — und darauf spielt das Modell dann.

⚠ **Belastbar ist das nicht.** 4/5 gegen 2/5 ergibt einseitig **p = 0,262**; bei fünf Seeds ist das
Zufall-verträglich. Paarweise ist die Partie mit Satz in 3 von 5 Seeds kürzer, in einem länger, in einem
gleich. **Richtung, keine Größe** — für eine belastbare Aussage bräuchte es etwa das Dreifache.

## 3. Was daraus für #128 folgt

Der Satz bleibt — aber die Begründung ändert sich. Er ist **keine** Aufnahmehilfe, sondern eine
**Zielanzeige**: er macht sichtbar, dass ein bestehender Block gewinnen *kann*. Für die Requirements heißt
das, dass LM-98s „Warum" zu eng formuliert war: es begründete den Satz mit der ungenutzten Aufnahme, und
genau die ändert er nicht.

## Reproduzieren

`RUN_TAG=ablate128 PLAYERS=5 ARMS=blocs WRS_ABLATE=join_return WRS_SIM_BIN=exports/wrs_sim_ablate128
python3 tools/run_blocs_ab.py`. Aufnahmen je **atomarem Vorgang** gezählt (Blockzustand vor der Runde als
Bezug), Gelegenheit mit der echten Regel samt AL-01b-Kappe nachgebildet.
