# Seed-7 Persona-Map-Dependence — Auswertung (2026-07-10)

Voller 24-Permutations-Lauf (4! über 4 Personas × 4 Start-Slots → **jede Persona genau 6× pro Slot**,
Start-Position damit *perfekt* kontrolliert). Karte seed 7, dom75, small, cap 120, pre-diplomacy Binary.
Quelle: `manifest.json` (slot_persona pro perm) × `perm{i}/games.jsonl` (winner=slot).

## Ergebnis: Start-Position dominiert Persona

**Per Persona (Start-Slot herausgemittelt):**

| persona     | wins | win% | avg_sys | elim | avg_elimturn |
|-------------|------|------|---------|------|--------------|
| opportunist | 8    | 33%  | 6.7     | 10   | 31.4         |
| warlord     | 5    | 21%  | 5.0     |  9   | 44.8         |
| merchant    | 5    | 21%  | 4.5     | 11   | 40.4         |
| warden      | 4    | 17%  | 3.1     | 14   | 37.7         |

**Per Start-Slot (Persona herausgemittelt = reiner Start-Positions-Effekt):**

| Slot | wins | win% |
|------|------|------|
| 2    | 12   | 50%  |
| 3    | 7    | 29%  |
| 0    | 2    | 8%   |
| 1    | 1    | 4%   |

**Spread Persona-Wins = 4 · Spread Slot-Wins = 11.** (n=24, 2 Timeouts.)

## Schlussfolgerungen

1. **Start-Position dominiert.** Wer in **Slot 2 startet, gewinnt 50 %** der Spiele — unabhängig von der
   Persona. Der Slot-Effekt (Spread 11) ist ~3× so groß wie der Persona-Effekt (Spread 4). Bestätigt den
   seed-42-Befund und FUT-37 §16 ("Startposition ≥ Persona") auf einer zweiten Karte.
2. **Kein universelles Persona-Ranking.** seed-42 fand *warlord* am schwächsten; hier ist *warden* am
   schwächsten (17 %), warlord mittelfeld (21 %), *opportunist* am stärksten (33 %). Das Ranking **kippt**
   zwischen Karten → dritte unabhängige Bestätigung, dass Persona-Aussagen map-/startpositions-konfundiert
   sind. "warlord stirbt zuerst" ist NICHT persona-intrinsisch.
3. **Persona-Signal schwach.** Selbst mit perfekter Start-Kontrolle ist der Persona-Spread klein (8 vs 4
   Siege über 24) und reitet auf einem dominanten Start-Effekt — bei n=24 kaum von Rauschen zu trennen.

## Methodische Konsequenz (für die Werkzeug-Validierung)

Da die Start-Position den Ausgang so stark bestimmt, ist **Gewinnrate ein verrauschtes Maß** für den Wert
eines Werkzeugs (Stationen/Schilde). Werkzeug-Nutzen daher über **Telemetrie** messen (Bau-/Aktivierungs-
raten, Platzierungs-Sinnhaftigkeit aus `llm_eval.jsonl`), nicht über Win-Rate.
