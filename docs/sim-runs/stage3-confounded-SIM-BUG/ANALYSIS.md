# Stufe 3 — Lauf VERWORFEN, aber er hat einen Messfehler aufgedeckt (2026-08-01)

**Aufbau.** Binary `exports/wrs_sim_stage3` aus Commit `674a458` (Stufe 3′ vollständig, 3′a–3′g),
vier Seeds 42–45, zyklische Persona→Slot-Rotation, 100 Runden, small, dom60, allied victory.
Vergleich war `../scoring-complete-lm96`.

## ⚠ Warum der Lauf nicht abnehmbar ist

`simulation_runner.gd` rief die **Fristverarbeitung nie auf**. MP tut es (`_resolve_turn`, AL-32),
Hotseat tut es (`_advance_to_next_player`, AL-35) — der Simulationsläufer war der dritte Aufrufer und
hatte sie schlicht nicht.

Folge: ein gekündigter Pakt bleibt für immer `"terminating"`, und AL-23a lässt ihn dabei **weiter
binden**. Zwei Spieler, die ihr Bündnis gebrochen haben, können einander **nie wieder bekämpfen**.

Über alle archivierten Läufe hinweg:

| Lauf | `terminate_initiated` | `dissolved` |
|---|---|---|
| alliance-fix-effect-todo45 | 7 | **0** |
| objective-ab-conquest-dom60 | 12 | **0** |
| perception-quantified-lm95 | 6 | **0** |
| scoring-complete-lm96 | 7 | **0** |
| scoring-incomplete-todo99 | 6 | **0** |
| single-call-ab-todo17 | 6 | **0** |
| stage3run (dieser) | 5 | **0** |

**49 Kündigungen, null Auflösungen.** Das ist kein Balance-Befund, das ist ein Fehler im Messaufbau.

## Was das entwertet

- **Die zwei T100-Patts in `scoring-complete-lm96`** sind sehr wahrscheinlich genau dieser Artefakt und
  keine Eigenschaft der Balance. Damit steht auch der dortige Schluss — „mehr **Patt** statt mehr
  Entscheidung" (§5) — auf wackligem Grund, obwohl er die Motivation für Stufe 3 war.
- **Der auffälligste Unterschied dieses Laufs** (2 Patts → 0, alle vier Spiele enden mit einem Sieger)
  misst zum Teil nur, dass **AL-01b** den Fehler zufällig aufräumt: die Auflösung des Gesamtblocks
  entfernt Pakte, die der Läufer nie aufgelöst hätte. In s45 ist das direkt sichtbar — Pakt p0–p1 bei
  T9 gekündigt, bei T49 noch vorhanden, dort von `dissolved_total_bloc` beseitigt, Spielende T62.

## Was TROTZDEM trägt

Diese beiden Befunde hängen nicht an der Auflösung und bleiben gültig:

1. **Dreierblöcke bilden sich, und zwar früh.** In **3 von 4** Spielen (s42 T6, s43 T9, s44 T7) — im
   Vergleichsarm war die größte Blockgröße durchweg **2**, wie es die alte Regel erzwang.
2. **Sie halten nicht.** In s42 und s44 verlässt kurz darauf ein Mitglied den Block (T10 bzw. T11).
   Das ist der Preis aus §7.10 bei der Arbeit — ein Punkt für jeden statt drei für den Alleingang.
3. **Der erste dreiseitige gemeinsame Sieg** fiel in s43 (T18): Clique p1–p2–p3, zusammen 12 von 16
   gehaltenen Sternen. ⚠ Im Log steht er als **zweiseitig**, weil `co_winner` ein einzelnes Feld ist —
   ebenfalls hier gefunden und behoben (`co_winners` daneben).

## Behoben

- `simulation_runner` ruft jetzt `_hotseat_process_alliance_expirations()` und
  `_hotseat_process_alliance_terminations()` je Runde, wie MP und Hotseat.
- `co_winners` (Liste) neben `co_winner` (Einzelwert, unverändert für alte Auswertungen).
- Bewacht in `tools/bloc_motion_test.gd`: dass eine Frist wirklich abläuft, **und** — als bewusste
  Quelltextprüfung — dass der Simulationsläufer die Verarbeitung überhaupt aufruft. Der Fehler war
  reine Auslassung, und dagegen hilft nur eine Prüfung auf das Vorhandensein des Aufrufs.

## Konsequenz

Lauf wiederholen. Und die Aussagen der archivierten Läufe zu **Patt, Bündnisdauer und Endrunde** sind
mit diesem Vorbehalt zu lesen; ihre Aussagen zu **Entscheidungen** (was das Modell zitiert, wie oft es
kündigt) sind davon nicht betroffen.
