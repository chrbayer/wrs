# Wahrnehmung (FUT-49 Stufe 1a–1f) — der Block wird gelesen, die Marken am System nicht (2026-07-30)

**Aufbau.** Binary `exports/wrs_sim_stage1` (Tag `fut49-stage1`, also 1a–1f), dieselben Seeds und
Persona→Slot-Rotationen wie `../alliance-reflex-todo95/affirm-gate`, das als Vorher-Arm dient. 100 Runden,
dom60, allied victory. **Nach zwei Seeds abgebrochen** — die Begründung steht unten.

## Ergebnis 1 — der grobe Lage-Block kommt an

Anteil der Begründungen mit Raumsprache (`north/south/east/west`, `flank`, `corner`, `centre`):

| | vorher | nachher |
|---|---|---|
| s42 (vollständig) | 8 % | **22 %** |
| s43 (gleiches Rundenfenster) | 16 % | 18 % |
| **beide zusammen** | 47/394 = **12 %** | 77/390 = **20 %** |

⚠ **Stark seed-abhängig.** Nach dem ersten Spiel sah es nach einer Verdreifachung aus; der zweite Seed
bringt fast nichts. Dasselbe Muster wie bei FUT-47 B, wo ein Vier-Seed-Lauf die n=1-Schätzung korrigierte.

## Ergebnis 2 — die 1f-Marken am System werden NICHT beargumentet

Über 392 Entscheidungen, drei unterschiedlich weite Suchmuster:

| Muster | Treffer |
|---|---|
| eng — nur die Wendungen des Blocks (`unexplored`, `faces p`, `seen nothing`, `turns old`) | **0 (0,0 %)** |
| mittel — plus Rand-Bezug (`on the edge`, `beyond it`) | 2 (0,5 %) |
| weit — jedes `edge`/`unclaimed` | 8 (2,0 %) |

Die Treffer im weiten Muster sind Fehltreffer: „secures **interior**", „low-prod **frontier** systems" —
das gewöhnliche englische Wort, nicht die Marke.

⚠ **Erste Auswertung war zu optimistisch:** ein loseres Muster ergab „3 % konkret", was ausschließlich am
Wort `edge` in gewöhnlicher Bedeutung hing. Wer das nachmisst, muss das gewöhnliche Wort ausschließen.

## Ergebnis 3 — keine Verschlechterung, und der Block ist billig

| | Ausschuss | Fallbacks | Latenz (Median) | Prompt (Median) |
|---|---|---|---|---|
| vorher | 8,9 % | 0 | 13,0 s | 27 727 Zeichen |
| nachher | 8,9 % | 0 | 12,5 s | 27 853 Zeichen |

Der ganze Lage-Block samt Marken kostet **126 Zeichen** — ein halbes Promille. Das vereinbarte Warnsignal
(mehr Ausschuss, Fallbacks, Latenz) ist nicht eingetreten.

## Warum nach zwei Seeds abgebrochen

**0 Zitate über 392 Entscheidungen sind kein knappes Ergebnis, das mehr n bräuchte** — sie haben eine
strukturelle Erklärung, und die ist in diesem Projekt belegt. Der Prompt sagt dem Modell ausdrücklich
*„every option below is ALREADY scored for you … trust them and pick"*: entschieden wird aus den
**Optionslisten**. Die 1f-Marken hängen dagegen in der **Bestandsliste** (`YOUR SYSTEMS`), zwischen `HOME`,
`frontier`, `bat2` und `revolt~12%/turn`. Eine Angriffsoption trägt heute
`S12[p2 d340 t3 prod4 estDef9 CAN-TAKE regrows+4]` — Entfernung, Zeit, Produktion, Stärke, **keine Lage**.

Das ist FUT-40 D vor dem Fix: die Schilddaten standen im Prompt und wurden 443 Entscheidungen lang
ignoriert, bis die Kosten **am Paar** in den Optionen standen. Zwei weitere Seeds hätten eine Zahl
verfeinert, die an der Konsequenz nichts ändert.

⚠ **Genauigkeit:** 0 Zitate zeigen, dass die Marken nicht *beargumentiert* werden — nicht, dass sie gar
nichts bewirken. Eine stille Wirkung wäre bei n=4 ohnehin nicht nachweisbar, und die strukturelle
Erklärung macht sie unwahrscheinlich. Der Abbruch beruht auf einem starken Schluss, nicht auf einem Beweis.

## Konsequenz: Stufe 1g

Die Information muss dorthin, wo entschieden wird — und dieselbe Rechnung trägt **zwei** Entscheidungen:

- **militärisch**, an die Angriffs-/Expansions-/Reinforce-Option: welchen Sektor sie betrifft, wessen
  Grenze sie berührt, ob sie Unerkundetes aufschließt;
- **diplomatisch**, an die Partner-Option, dieselben Fakten auf den *Spieler* gedreht: wie breit er
  angrenzt, und wie viele unbesetzte Sterne näher an ihm liegen als an mir — also **wer wächst**, nicht
  wer *ist* groß. Das ist die Größe, die eine Bündniswahl wirklich braucht (§6).

Der grobe Block bleibt: er trägt die **Haltung** (Stufe 1 der Runde), die Per-Option-Marke die
**Zielwahl** (Stufe 2). ⚠ Risiko dabei — eine Marke pro Option multipliziert sich mit der Kandidatenzahl,
anders als die 126 Zeichen des Blocks; und nach §7.9 wird jede angebotene Größe ausgeübt, *weil* sie
angeboten wird. Prüfkriterium bleibt: taucht sie in der **Begründung** auf, und verschlechtert sich nichts.

## Reproduzieren

`s42-long/` ist vollständig, `s43-long-teilweise/` bricht bei Runde 69 ab (Vorher-Spiel endete bei 56).
Vorher-Arm: `../alliance-reflex-todo95/affirm-gate`.
