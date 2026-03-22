# AI Design — Weltraumschlacht

Dieses Dokument beschreibt die aktuelle Implementierung der KI-Spieler
(`scripts/ai_controller.gd`) und dient als Grundlage für weitere Verbesserungen.

Stand: FUT-33 v0.9.2 (2026-03-22) — BOMBER-Taktik entfernt; simulationsbasierte Balance

---

## 1. Architektur

### Einstiegspunkt

```
AiController.execute_turn(player_id, tactic, p_systems, fleets,
                           p_system_memory, p_shield_lines,
                           p_shield_activations, p_stations)
  → { production_changes, fleet_orders, station_actions }
```

Die Funktion ist **vollständig statisch** — kein Zustand zwischen Runden.
Jede KI-Entscheidung wird komplett neu aus den übergebenen Daten berechnet.

### State-Dictionary

`_build_state()` fasst alle Eingaben in ein Dictionary zusammen:

| Schlüssel | Inhalt |
|-----------|--------|
| `player_id` | Eigene Spieler-ID |
| `tactic` | Aktuelle Taktik (Enum) |
| `owned_systems` | Array von `StarSystem`-Objekten, die dieser Spieler besitzt |
| `known_systems` | Array von Dictionaries — bekannte Fremdsysteme aus FoW-Speicher |
| `my_fleets` | Array eigener `Fleet`-Objekte in Bewegung |
| `all_systems` | Alle `StarSystem`-Objekte (Positionen bekannt, Inhalt FoW-gefiltert) |
| `all_stations` | Alle bekannten Stationen |
| `own_stations` | Eigene Stationen |
| `enemy_stations` | Entdeckte feindliche Stationen |
| `shield_lines` | Aktive Schildlinien |
| `shield_activations` | Schildlinien in Aktivierung |

**FoW-Prinzip:** Die KI kennt nur, was `p_system_memory[player_id]` enthält.
Keine Informationen über Flotten in Bewegung (weder eigene noch feindliche),
keine Produktionsmodi fremder Systeme. Kein Cheating.

### Phasenentscheidung

```
execute_turn()
  ├─ _should_early_expand()?  → _execute_early_expansion()   (alle Taktiken)
  ├─ defensive_mode?          → _execute_fortress()          (RUSH, ECONOMY only)
  ├─ consolidation_mode?      → _execute_consolidation()     (RUSH, ECONOMY only)
  ├─ RUSH                     → _execute_rush()
  ├─ FORTRESS                 → _execute_fortress()
  ├─ ECONOMY                  → _execute_economy()
  └─ BALANCED                 → _execute_balanced()
                                  ├─ neutrals > 0  → _execute_balanced_mid()
                                  └─ no neutrals   → _execute_balanced_late()
```

Nach der taktischen Entscheidung läuft immer noch:
- `_add_rebel_reconquest_orders()` — höchste Priorität für alle Taktiken
- `_add_station_orders()` — identisch für alle Taktiken

---

## 2. Gemeinsame Frühphase: Early Expansion

**Bedingung:** Neutrale Systeme bekannt UND noch keine feindlichen Systeme sichtbar.

**Produktionsentscheidung:** Alle Systeme auf Fighter-Produktion.

**Flottenbewegung:** Jedes System mit > 4 Fightern schickt 60 % seiner
verfügbaren Truppen (Garrison = 4) zum wertmäßig besten unentdeckten
neutralen System (`_find_best_expansion_target`).

**Bewertung:** Neutrales System wird nach `production_rate × 100 / distance`
gewichtet — weiter entfernte aber produktivere Systeme werden bevorzugt.

---

## 3. Taktik-Implementierungen

### 3.1 RUSH

**Philosophie:** Maximale Aggressivität, frühe Vernichtung des schwächsten Gegners.

**Besonderheit:** Wechselt zu BALANCED, sobald > 60 % aller sichtbaren
Systeme kontrolliert werden (`_rush_is_dominant`). In dieser Phase lohnt
sich weiteres Rasen nicht mehr.

**Produktion:** 100 % Fighter.

**Expansion:**
- Neutrale Systeme: priority-basiert (`_find_best_expansion_target`),
  Garrison 4, Fraktion 0,75, Mindestschwelle `fighter_count > 6`.
  (War: Garrison 2, Fraktion 0,80 → führte zu unkontrolliertem t40-Snowball.)
- Feindliche Systeme: koordinierter Angriff (`_add_coordinated_attack`) auf
  Nemesis / schwächsten Gegner, Garrison 2, Fraktion 0,75.

**Interior Forwarding:** Garrison 2 — Hinterlandsysteme pumpen fast alle
Truppen zur Front.

**Stärken:** Sehr offensiv; hohe Siegchance wenn frühe Expansion gelingt.

**Schwächen:**
- In der Aufbauphase (vor Feindkontakt) identisch mit anderen Taktiken.
- Koordinierter Angriff nutzt nur einen Zielpunkt pro Runde; wenn das Ziel
  weit weg ist und alle Systeme senden, kann die Heimatfront leer werden.

---

### 3.2 FORTRESS

**Philosophie:** Schildlinien aufbauen, hinter denen Fighter akkumulieren;
dann kraftvoller Gegenstoß. S1-Druck erzwingt Angriff bei Stagnation.

**Produktion:**
- Enemy-Frontier: Batterien bauen bis **4** (cap, nicht MAX_BATTERIES=5),
  dann Fighter. (Cap=5 führt zu zu vielen Timeouts; cap=4 ist der Kompromiss.)
- Hinterland-Systeme: Upgraden bis `MAX_PRODUCTION_RATE`, dann Fighter.

**Shields:** `_find_fortress_shield_partner()` sucht Frontier-Systeme mit
≥ 2 Batterien und aktiviert Schildlinien zwischen ihnen.

**Garrison (S1-Stalemate-Druck):** Zwei separate Garrison-Werte:
- **Defense-Garrison** (für `_add_threat_response`): `lerpf(10, 12, stalemate_scale)` — bleibt hoch, Fortress bleibt widerstandsfähig.
- **Attack-Garrison** (für `_add_coordinated_attack`): `lerpf(6, 10, stalemate_scale)` — sinkt bei Stagnation, erzwingt Angriffscommitment.
- `stalemate_scale = maxf(0.5, 1.0 − max(0, stall_turns−10)/40.0)`

**Expansion + Angriff:** Koordinierter Angriff mit `required_ratio=1.5×` (intern
in `_add_coordinated_attack`) und Threshold `1.5 × stalemate_scale` (Reichweite).
Bei ≥2 eigenen Schildlinien sinkt Angriffsschwelle auf 1,8× (D5).

**Stärken:** Robuste Verteidigung, beste Langzeit-Survivability (16% Elimination).

**Schwächen:**
- Weniger Systemgewinn in der Expansionsphase als Rush/Balanced.
- Bei fehlendem Kartendruck können Timeouts entstehen (cap=4 dämpft dies).

---

### 3.3 ECONOMY

**Philosophie:** Erst maximale Produktionsbasis aufbauen, dann mit Überlegenheit angreifen.

**Angriffsmodus** (`attack_mode`) wird ausgelöst, wenn **eine** der folgenden
Bedingungen erfüllt ist:
- Alle eigenen Systeme auf `MAX_PRODUCTION_RATE` aufgewertet, **oder**
- Durchschnittsproduktion ≥ 4,0, **oder**
- ≥ 30 Fighter total, **oder**
- Eigene Gesamtproduktion > feindliche Gesamtproduktion × 1,3 (Produktionsvorteil).

**Produktion (Aufbaumodus):**
- Systeme unter `MAX_PRODUCTION_RATE`: Upgrade.
- Vollständig aufgewertet: Fighter.

**Produktion (Angriffsmodus):** 100 % Fighter.

**Flottenbewegung (Aufbaumodus):**
- Priority-Expansion zu neutralen Systemen.
- Scouting: 1 Fighter in unbekannte Regionen.

**Flottenbewegung (Angriffsmodus):**
- Koordinierter Angriff auf schwächsten Feind.
- Verbleibende Systeme greifen priority-basiert Neutrale auf.
- Interior Forwarding (Garrison 6).

**Stärken:** Stabile Wirtschaftsbasis, guter Übergang in Angriff.

**Schwächen:**
- Threat Response nur im Aufbaumodus; im Angriffsmodus keine Grenz-Verstärkung.
- Scouting nur im Aufbaumodus; im Angriffsmodus keine Erkundung.
- Bomber werden nie produziert (Lücke).
- `econ_ready`-Trigger (≥3 Systeme ODER avg_prod ≥ 3,0) löst attack_mode zu früh aus — macht Economy faktisch zu einer schwächeren Rush-Taktik.

---

### 3.4 BALANCED

**Philosophie:** Flexible Reaktion auf die aktuelle Spielsituation; wechselt
intern zwischen Mid- und Late-Game-Verhalten.

#### 3.5.1 Balanced Mid (neutrale Systeme vorhanden)

**Produktion (P1/P2):**
- **Kein Battery-Build** unterhalb `MAX_PRODUCTION_RATE` (P1 — früher baute
  Frontier bis 2 Batterien, was Fighter-Output senkte).
- Bei `MAX_PRODUCTION_RATE` und Enemy-Frontier: bis 2 Batterien, dann Fighter.
- Unter `MAX_PRODUCTION_RATE`: Fighter bis Stockpile ≥ 40, dann Upgrade.
  (Schwelle war 20 — zu früh, senkte kurzfristig die Produktion.)
- Vollständig aufgewertet: Fighter.

**Garrison-Logik (dynamisch):**
- `threat_garrison`: 8 unter Angriff / 4 bei offensive_window / 5 sonst.
- `offensive_window`: öffnet nach ≥5 Runden ohne Angriff (`turns_without_attack`).
- `attack_garrison` (Angriffs-Quelle): immer 5 — entkoppelt von threat_garrison.

**Flottenbewegung:**
- Threat Response: Interior → Frontier (Garrison = threat_garrison + prod_rate).
- Counter-Attack (C1): depleted Feindssysteme sofort angreifen (Garrison 6).
- Reconquest (V3): verlorene Systeme sofort zurückerobern (Threshold 1,5×).
- Neutrale Expansion (P2): Garrison **12**, Fraktion 0,7 (war Garrison 4 →
  Outposts kamen mit zu wenigen Fightern an und wurden sofort zurückerobert).
- Koordinierter Angriff (E4): Garrison 5, Reichweite `2,2 × (1,8× bei offensive_window) × stalemate_scale`.
- Per-System Fallback: Threshold 1,7× (1,3× bei offensive_window) × stalemate_scale.
- S1 Stalemate-Druck: `stalemate_scale = maxf(0.5, 1.0 − max(0, stall−10)/40.0)`.
- Interior Forwarding (Garrison 5).
- Scouting: 1 Fighter in unbekannte Regionen.

#### 3.5.2 Balanced Late (keine neutralen Systeme mehr)

**Produktion:** identisch mit Mid — gleiche P1-Regeln (Batteries nur bei MAX).

**Flottenbewegung:**
- Threat Response, Counter-Attack, Reconquest: wie Mid.
- Koordinierter Angriff auf Nemesis/schwächsten Feind: Garrison 5, Fraktion 0,65 (unter Angriff) / 0,75, Reichweite `2,2× (1,8× bei offensive_window) × stalemate_scale`.
- Mop-up (nearest-untargeted): Kraftcheck 1,2×, Fraktion 0,75 F + 0,8 B.
- Opportunistische Nebenangriffe (B3, Garrison 6).
- Interior Forwarding (Garrison 6).
- Scouting: 1 Fighter in unbekannte Regionen.

**Stärken:** Vielseitigste Taktik; starke Expansion (t40: ~9,6 Systeme),
dynamische Garrison-Anpassung, Stalemate-Druck via S1.

**Schwächen:**
- Bomber nur im Mop-up (0,8 B), nicht im koordinierten Angriff — inkonsistent.
- Elimination-Rate noch 56 % (Rush 49 %) — geringere Survivability als Fortress.

---

## 4. Gemeinsame Hilfsfunktionen

### 4.1 Zielauswahl

| Funktion | Beschreibung |
|----------|-------------|
| `_find_nearest_untargeted` | Nächstes System ohne bereits gesendete Flotte |
| `_find_nearest_untargeted_shield_aware` | Wie oben, aber mit Schildlinien-Malus (`dist × shield_cost`) |
| `_find_best_expansion_target` | Score: `production_rate × 100 / distance`; K1: Penalty bis −60% wenn Richtung mit bekanntem Feind aligned (nicht RUSH) |

### 4.2 Stärkenabschätzung

```
_estimate_strength(known_dict):
  fighters  (oder production_rate × 3 wenn unbekannt)
  + bombers × 1.5
  + batteries × BATTERY_DAMAGE_PER_ROUND  (oder 6.0 wenn nur "has_batteries")
```

### 4.3 Kraftverhältnis

```
_can_overpower(available_fighters, target_dict, ratio):
  available_fighters >= _estimate_strength(target) × ratio
```

Typische Ratios: RUSH 0,9 (fast gleich stark reicht), FORTRESS 2,5,
BALANCED coord 2,0–2,5 / per-sys 1,5–2,0, ECONOMY coord 1,5.

### 4.4 Spielerprofil

```
_weakest_enemy_player(state):
  → Spieler-ID mit der niedrigsten Summe _estimate_strength aller bekannten Systeme
```

### 4.5 Truppenfluss

| Funktion | Beschreibung |
|----------|-------------|
| `_add_interior_forwarding` | Hinterlandsysteme senden 60 % überschüssiger Truppen zur nächsten Frontlinie |
| `_add_threat_response` | Stärkstes bedrohtes Frontier-System bekommt Verstärkung vom nächsten Innenbereich-System |
| `_add_coordinated_attack` | Bestes Feindsziel (prod/strength) wird von allen qualifizierenden Systemen in Reichweite angegriffen |
| `_add_scouting_orders` | 1 Fighter vom Hinterland in die nächste völlig unbekannte Region |

### 4.6 Frontier-Erkennung

```
_is_frontier(system, state):
  → true, wenn irgendein anderes System, das NICHT diesem Spieler gehört,
    innerhalb MAX_SYSTEM_DISTANCE liegt
```

---

## 5. Stationslogik (alle Taktiken)

`_add_station_orders()` läuft nach jeder Taktik:

1. **Bau-Material liefern:** Für eigene Stationen im Bau — nächstes System
   mit > 8 Fightern schickt bis zu `STATION_BUILD_PER_ROUND` Fighter.
2. **Batterie-Material liefern:** Für operative Stationen mit aktivem Batteriebau.
3. **Feindstationen angreifen:** Wenn `fighter_count - 6 >= garrison + batteries × 3 + 5`.
4. **Station bauen:** FORTRESS, ECONOMY, BALANCED — wenn ≥ 3 Systeme und ≥ 20 Fighter;
   Platzierung zwischen Frontier-System und nächstem Feind.
5. **Stationsbatterien bauen:** Nur FORTRESS — aktiviert Batteriebau auf operativen
   Stationen ohne Batterien.

---

## 6. Bekannte Lücken und Verbesserungspotenzial

### 6.1 Offene Lücken pro Taktik

| Taktik | Verbleibt |
|--------|-----------|
| RUSH | Kein Scouting nach early expansion — Feindkontakt nur über Grenzberührung |
| FORTRESS | Keine Bomber-Produktion; kein Threat Response außer Shield-Bau |
| ECONOMY | Kein Threat Response; kein Scouting im Angriffsmodus; keine Bomber-Produktion |
| BALANCED mid | Bomber-Produktion fehlt (nur in Late implementiert) |
| BALANCED late | Bomber-Fraktion 0,8 im Mop-up, aber 0,0 im coordinated attack — inkonsistent |

*Hinweis: FORTRESS hat seit FUT-31 einen koordinierten Angriff (E3). BALANCED mid
hat seit FUT-33 einen koordinierten Angriff (E4). Die alten Einträge sind damit geschlossen.*

### 6.2 Architekturelle Grenzen (erfordern Umbau)

**Kein Rundenspeicher:** Die KI ist vollständig statisch — jede Runde startet
bei null. Rundenübergreifende Pläne sind nicht möglich.

**Feindflotten-Erkennung aus FoW-Delta:** Erfordert Vergleich mit dem
Vorrundenstand der `system_memory` — ohne Persistenz nicht umsetzbar.

**Einheitliche Angriffsrichtung:** `_add_coordinated_attack` wählt ein einziges
bestes Ziel pro Runde. Beide Punkte werden durch die in Abschnitt 9 geplante
Architekturerweiterung gelöst.

---

## 7. Kennzahlen-Übersicht

| Parameter | Wert | Verwendung |
|-----------|------|------------|
| Garrison RUSH — Angriff | 2 | Fast alle Truppen zur Front |
| Garrison RUSH — Expansion | **4** (min `fighter_count > 6`) | Outposts mit Reserve (war 2) |
| Garrison ECONOMY | 4 (attack mode) / 6 (build mode) | Moderater Schutz |
| Garrison BALANCED — threat | 8 unter Angriff / 4 (off. window) / 5 sonst | Dynamisch per Phase |
| Garrison BALANCED — attack | **5** (immer, entkoppelt) | Angriffs-Quellsysteme |
| Garrison BALANCED — expansion | **12** (min `fighter_count > 12`) | Starke Outposts (war 4) |
| Garrison FORTRESS — defense | lerpf(10, 12, stalemate_scale) | 10–12; bleibt hoch |
| Garrison FORTRESS — attack | lerpf(6, 10, stalemate_scale) | 6–10; sinkt bei Stagnation |
| Fraction RUSH | 0,75 | |
| Fraction BALANCED expansion | 0,70 | |
| Fraction BALANCED coord. Angriff | 0,65 (unter Angriff) / 0,75 | |
| Fraction ECONOMY attack | 0,70 | |
| Battery cap FORTRESS | **4** (war 5, dann 3) | Timeout-Kompromiss |
| Battery cap BALANCED | 2 (nur bei MAX prod.) | Kein Battery-Build darunter |
| Force ratio RUSH | 0,9 | Auch leicht unterlegene Angriffe |
| Force ratio ECONOMY | 1,5 (coordinated) | |
| Force ratio BALANCED coord. | intern 1,5 × (Reichweite: 1,8–2,2 × _s_scale) | Je nach offensive_window |
| Force ratio BALANCED per-sys | 1,3–1,7 × stalemate_scale | Je nach offensive_window |
| Force ratio FORTRESS | intern 1,5; Threshold `1,5 × stalemate_scale` (Reichweite) | |
| S1 stalemate_scale | `maxf(0.5, 1.0 − max(0, stall−10)/40.0)` | Alle Taktiken |
| BALANCED upgrade threshold | **40** Fighter (war 20) | Länger auf Fighter-Produktion |
| RUSH dominance threshold | 60 % | Wechsel zu BALANCED |
| ECONOMY avg_prod trigger | ≥ 4,0 | Angriffsmodus |
| ECONOMY fighter trigger | ≥ 30 | Angriffsmodus |
| ECONOMY prod advantage | 1,3× | Angriffsmodus |
| Scouting min garrison | 8 | Nur bei ausreichend Truppen |
| Scout fleet size | 1 Fighter | Minimal invasiv |
| Interior forwarding fraction | 0,6 | 60 % Überschuss zur Front |
| Coordinated attack range default | 2,5 × MAX_DIST | RUSH, ECONOMY |

**Simulations-Referenz (100 Spiele, medium, dom60, seed=42):**

| Taktik | Win% | Elim% | t40-Systeme |
|--------|------|--------|-------------|
| Rush | 27 % | 47 % | ~5,4 |
| Economy | 27 % | 49 % | ~5,1 |
| Balanced | 25 % | 56 % | ~9,6 |
| Fortress | 21 % | 18 % | ~9,0 |
| Timeouts | 37 % | — | — |

---

## 8. Änderungshistorie

### FUT-04a — Erste KI-Implementierung (2026-02-11)

Initiale Umsetzung der KI-Spieler in `ai_controller.gd`.

- 5 konkrete Taktiken: RUSH, FORTRESS, ECONOMY, BOMBER, BALANCED
- Taktikauswahl im Setup-Screen je Spieler; RANDOM als Standardoption
- FoW-Prinzip verankert: KI verwendet ausschließlich `system_memory` — kein Cheating
- Vollständig statische Architektur ohne Rundengedächtnis
- Gemeinsame Frühphase (Early Expansion) für alle Taktiken
- Zustandsbasierte Phasenerkennung (Early/Mid/Late) statt Rundenzähler
- Spektatormodus für Spiele ohne menschliche Spieler (Space-Taste Pause)
- Shield-Awareness: Taktiken meiden Angriffe durch feindliche Schildlinien
  (`_ai_path_shield_cost`); FORTRESS aktiviert eigene Schildlinien
- Stationslogik für alle Taktiken: Material liefern, feindliche Stationen
  angreifen, eigene Stationen bauen (FORTRESS/ECONOMY/BALANCED)

**Bekannte Schwächen zum Zeitpunkt:**
Jedes System wählt sein Ziel unabhängig, keine Kräfteverhältnis-Prüfung,
`_weakest_enemy_player` zählte Systeme statt Stärke, kein Interior Forwarding,
keine Scouting-Logik.

---

### Balance-Patch (2026-02-11, kurz nach FUT-04a)

- Alle Nicht-RUSH-Taktiken expandieren aggressiv zu neutralen Systemen in
  der Mid-Phase (Garrison 4, Fraktion 0,6, keine Distanzlimitierung,
  Neutrale vor Feinden)
- Batterie-Schaden von 2,0 auf 3,0 pro Runde erhöht

---

### FUT-30 — Drastische KI-Verbesserung (2026-03-16)

- **`_weakest_enemy_player`**: Zählt jetzt Stärke-Summe (`_estimate_strength`)
  statt Systemanzahl → trifft bessere Fokusentscheidungen
- **`_can_overpower(available, target, ratio)`**: Neuer Helper — prüft
  Kräfteverhältnis bevor ein Angriff eingeleitet wird
- **`_add_interior_forwarding(state, orders, garrison)`**: Neuer Helper —
  Hinterlandsysteme (nicht an der Frontier) leiten überschüssige Truppen
  jede Runde zur nächsten Frontlinie weiter
- **`_has_fleet_targeting_from`-Guards**: Alle Taktiken prüfen nun, ob ein
  System in dieser Runde bereits eine Flotte entsendet hat → kein
  Doppelversand mehr
- **RUSH**: Garrison 4→2, Fraktion 0,6→0,75; Angriff auf Feinde wird
  übersprungen wenn `available < target_strength × 0,9`; Interior Forwarding
  mit Garrison 2
- **ECONOMY**: Angriffsmodus-Schwelle von avg_prod ≥ 5,0 auf ≥ 4,0 gesenkt;
  zusätzlicher Trigger bei ≥ 30 Fightern; Kraftcheck (1,2×) auf Feindangriffe;
  Interior Forwarding im Angriffsmodus
- **BOMBER**: `_has_fleet_targeting_from`-Guard; Angriff nur wenn
  `_can_overpower(available, target, 1.0)`; Interior Forwarding
- **BALANCED mid**: `_has_fleet_targeting_from`-Guard; Kraftcheck (1,2×)
- **BALANCED late**: `_has_fleet_targeting_from`-Guard; Kraftcheck (1,2×);
  Interior Forwarding

---

### FUT-30 Erweiterung — Weitere Verbesserungen (2026-03-16)

- **FORTRESS**: `_has_fleet_targeting_from`-Guard; Priority-Expansion zu neutralen
  Systemen; Interior Forwarding (Garrison 10); Scouting
- **Multi-Threat Response**: `_add_threat_response` erkennt und verstärkt jetzt
  alle bedrohten Frontier-Systeme gleichzeitig (sortiert nach Bedrohungsgrad)
  statt nur das stärkste bedrohte. `_find_threatened_frontier` entfernt.
- **BOMBER Distanz-Scoring**: Feindsziele werden nicht mehr rein nach
  Produktionsrate sortiert, sondern nach `production_rate × 100 / distance`
  — näher liegende hochwertige Ziele werden bevorzugt
- **Produktionsmodus-Hysterese** (BOMBER, BALANCED late): Wechsel von BOMBERS
  zurück zu FIGHTERS erfordert jetzt `tb × 2,5 >= tf` statt `tb × 2,0 >= tf`
  — verhindert Oszillation zwischen den Modi
- **Scouting für RUSH und BOMBER**: Alle Taktiken senden nun Scouts
  (1 Fighter/Runde aus dem Hinterland in unbekannte Regionen)

### FUT-31 Phase 1 — Persistenter KI-Zustand (2026-03-17)

Implementiert alle in Abschnitt 9 geplanten Verbesserungen (außer deferred):

- **Architektur**: `Player.ai_state: Dictionary` gespeichert je Spieler;
  `AiController.execute_turn` nimmt `p_ai_state` entgegen und gibt `result["ai_state"]`
  zurück; `SaveMigrator` v1→v2 injiziert `ai_state: {}` in alte Spielstände
- **FoW-Delta** (`depleted_systems`): Vergleich `prev_system_memory` vs. aktuellem
  Gedächtnis — Systeme mit >40 % Fighter-Drop gelten als „depleted" (Fleet gesendet)
- **Persistentes Angriffsziel** (`attack_target_id` / `attack_target_age`):
  `_add_coordinated_attack` bevorzugt das gespeicherte Ziel; gibt gewählte System-ID
  zurück; Ziel verfällt nach 5 Runden. RUSH, ECONOMY, BALANCED late updaten State.
- **Depletierung im Angriff**: Depleted-Ziele benötigen nur 1,0× Kraftverhältnis
  (statt 1,5×); Stärke-Schätzung wird mit `depleted.ratio` skaliert
- **FoW-Delta in Threat Response**: `_add_threat_response` addiert abgereiste
  Truppenzahl (`departed × 0.7`) als Bedrohung statt aktueller Stärke für depleted
  Systeme in Reichweite der eigenen Frontier
- **Expansion Stall** (`expansion_stall_turns`): ECONOMY schaltet automatisch in
  `attack_mode` wenn die Systemzahl 3 Runden nicht gewachsen ist (statt nur bei
  vollständigem Upgrade oder großer Truppenanzahl)
- **Bomber Batch-Timing** (`bomber_mode_rounds`): BOMBER und BALANCED late wechseln
  nicht vor 2 gespielten Runden aus BOMBERS-Modus zurück — verhindert Abbruch
  eines laufenden Bomber-Batches

Deferred (benötigen weitere Architekturänderungen):
- Adaptive Kraftverhältnisse (9.5) — braucht `combat_reports`-Parameter
- Nemesis-Tracking, diplomatische Zurückhaltung (9.8) — niedrigere Priorität

### FUT-31 Phase 2 — Combat-Reports-Integration (2026-03-17)

Implementiert die drei verbleibenden deferred Features aus Abschnitt 9:

- **Architektur**: `execute_turn` und `_build_state` bekommen `p_combat_reports: Array = []`.
  Call sites in `main.gd` und `game_session.gd` übergeben
  `pending_combat_reports.get(player_id, [])`. Kampfberichte erhalten neu
  `attacker_id`, `defender_id`, `winner_id` (int) — nötig für KI-Auswertung.
- **Adaptive Kraftverhältnisse** (`force_ratio_modifier`, 9.5): `_compute_combat_derived_state`
  wertet eigene Angriffsergebnisse aus (`attacker_id == player_id`). Bei ≥3 Niederlagen
  in den letzten 5 Angriffen: +0,2 auf `required_ratio` in `_add_coordinated_attack`; bei
  ≥4 Siegen: −0,1 (min 0,0, max 0,6). Modifier wird in `ai_state` persistent gespeichert.
- **Nemesis-Tracking** (`nemesis_id`, 9.8.1): `attacker_history` zählt, wie oft jeder
  Gegner uns angegriffen hat. Der Spieler mit > 2 Angriffen wird zur Nemesis. RUSH,
  ECONOMY und BALANCED late priorisieren Nemesis-Systeme als Angriffsziel vor dem
  „schwächsten Feind"-Kriterium.
- **Diplomatische Zurückhaltung** (`defensive_mode`, 9.8.3): Wenn ≥2 verschiedene
  Spieler uns in derselben Runde angreifen, wechselt die KI (außer FORTRESS) für
  diesen Zug in `_execute_fortress` — baut Batterien, antwortet auf Bedrohungen,
  vermeidet aggressive Aktionen bis die Multi-Front-Situation gelöst ist.

---

### FUT-33 — Simulationsbasierte Balance (2026-03-22)

Headless-Simulation (100 Spiele, 16 CPU-Kerne parallel) deckte systematische
Unbalancen auf. Alle Änderungen sind datengetrieben aus Simulations-Metriken abgeleitet.

**BALANCED — Produktions- und Expansionsfixes:**
- **P1 (Produktion):** Kein Battery-Build unterhalb `MAX_PRODUCTION_RATE`; Upgrade-
  Schwelle von 20 auf 40 Fighter angehoben. Effekt: Fighter-Dichte steigt, Frontier
  produziert keine Batterien mehr auf Kosten der Fighter-Ausgabe.
- **P2 (Expansion):** Neutral-Expansions-Garrison von 4 auf **12** angehoben; Fraktion
  0,80 → 0,70. Effekt: weniger Outposts, dafür jeder gut verteidigt (nicht mehr sofort
  zurückeroberbar). t40-Systeme: ~9,6 stabil.
- **Attack-Garrison entkoppelt:** Angriffs-Quellsysteme nutzen immer Garrison 5 statt
  threat_garrison (war 8 unter Angriff) — mehr Fighter für koordinierte Angriffe.
- **Attack-Fraktion:** 0,60 → 0,65 unter Angriff.

**FORTRESS — Garrison-Entkopplung und Battery-Cap:**
- **Battery-Cap:** 3 → 4 (3 war zu wenig; 5 erzeugte zu viele Timeouts).
- **Defense/Attack-Garrison getrennt:** Defense `lerpf(10, 12)` bleibt hoch
  (Survivability); Attack-Garrison `lerpf(6, 10)` sinkt bei Stagnation →
  erzwingt Angriffs-Commitment ohne Fortress zu gefährden.

**RUSH — Expansion gebremst:**
- Neutral-Expansions-Garrison 2 → **4**; Mindestschwelle `fighter_count ≤ 4` → `≤ 6`;
  Fraktion 0,80 → 0,75. Effekt: t40-Systeme von ~6,5 auf ~5,4 gesenkt; Rush-Snowball
  reduziert ohne Rush fundamental zu ändern.

**Ergebnis:** Rush 27 %, Economy 27 %, Balanced 25 %, Fortress 21 %, Timeouts 37 %.
(Vorher: Fortress 42 %, Balanced 9 %, Timeouts 45 %.)

---

## 9. Planung: Persistenter KI-Zustand (FUT-31)

### 9.1 Motivation

Die aktuelle KI ist vollständig stateless. Jede Runde wird die gesamte
Entscheidungslogik neu aus dem momentanen Spielzustand berechnet. Das führt
zu drei konkreten Schwächen:

1. **Kein Angriffsgedächtnis:** Jede Runde wird ein neues "bestes Ziel"
   berechnet. Bei mehreren gleichwertigen Zielen wechselt das Ziel zufällig
   — Truppen werden nie koordiniert akkumuliert, weil der Angriff nie über
   eine Runde hinaus geplant wird.

2. **Keine Feindflotten-Erkennung:** Wenn ein bekanntes Feindssystem in Runde
   N+1 deutlich weniger Truppen zeigt als in Runde N, wurde wahrscheinlich
   eine Flotte entsandt. Ohne Vorrundenstand ist diese Information nicht
   auswertbar.

3. **Keine Lernfähigkeit:** Die KI passt Schwellenwerte (force ratio,
   Garrison, Angriffszeitpunkt) nicht an den Spielverlauf an — ein Spieler,
   der die KI wiederholt austrickst, profitiert immer wieder von denselben
   blinden Flecken.

---

### 9.2 Architektur: `ai_state`-Dictionary

#### 9.2.1 Speicherort

Ein neues Feld `ai_state: Dictionary = {}` in der `Player`-Klasse
(`scripts/player.gd`). Es wird zusammen mit den übrigen Spielerdaten
serialisiert und deserialisiert.

```
Player
  ├─ id, player_name, is_ai, ai_tactic, ...  (bereits vorhanden)
  └─ ai_state: Dictionary                    (neu)
        ├─ attack_target_id: int             # aktuelles Angriffsziel (-1 = keins)
        ├─ attack_target_age: int            # Runden seit Zielwahl
        ├─ prev_system_memory: Dictionary    # FoW-Schnappschuss der Vorrunde
        ├─ force_ratio_history: Array        # letzte N Kampfergebnisse
        └─ expansion_stall_turns: int        # Runden ohne Systemgewinn
```

#### 9.2.2 Änderungen an `execute_turn`

Der AI-State wird als zusätzlicher Ein- und Ausgabe-Parameter geführt:

```gdscript
static func execute_turn(
    player_id: int, tactic: int,
    p_systems: Array, fleets: Array,
    p_system_memory: Dictionary,
    p_shield_lines: Array = [],
    p_shield_activations: Array = [],
    p_stations: Array = [],
    p_ai_state: Dictionary = {}          # NEU: eingehender State
) -> Dictionary:
    # ...
    result["ai_state"] = updated_state   # NEU: ausgehender (aktualisierter) State
    return result
```

#### 9.2.3 Call-Site-Änderungen

Beide Aufrufer müssen den State übergeben und zurückschreiben:

**`scripts/main.gd` (Single-Player):**
```gdscript
var decisions = AiController.execute_turn(
    current_player, player.ai_tactic,
    systems, fleets_in_transit, system_memory,
    shield_lines, shield_activations, stations,
    player.ai_state                      # NEU
)
player.ai_state = decisions.get("ai_state", {})  # NEU
```

**`scripts/game_session.gd` (Multiplayer-Server):**
```gdscript
var decisions = AiController.execute_turn(
    player_id, tactic,
    _game.systems, _game.fleets_in_transit,
    _game.system_memory, _game.shield_lines,
    _game.shield_activations, _game.stations,
    player.ai_state                      # NEU
)
player.ai_state = decisions.get("ai_state", {})  # NEU
```

#### 9.2.4 Serialisierung

In `Player.to_dict()` und `from_dict()` (`scripts/player.gd`):

```gdscript
# to_dict():
"ai_state": ai_state.duplicate(true)

# from_dict():
ai_state = dict.get("ai_state", {})
```

#### 9.2.5 Save-Migration

`ShipTypes.SAVE_VERSION` wird inkrementiert. Eine neue Migration
`_vN_to_vN1()` in `scripts/save_migrator.gd` fügt für jeden Spieler
`"ai_state": {}` ein — leeres Dictionary ist ein valider Startzustand.

---

### 9.3 Feature: Persistentes Angriffsziel

**Problem:** `_add_coordinated_attack` wählt jede Runde neu das Ziel mit
dem besten `production_rate / strength`-Score. Bei zwei gleichwertigen
Zielen kann das Ziel jede Runde wechseln — Truppen werden nie gebündelt.

**Lösung:** Das gewählte Angriffsziel wird in `ai_state["attack_target_id"]`
gespeichert und so lange beibehalten, bis:
- das Ziel nicht mehr in `known_systems` ist (erobert oder aus dem FoW),
- `attack_target_age` einen Schwellenwert überschreitet (Standard: 5 Runden),
- die KI selbst in die Defensive wechselt (erkannter Gegenangriff).

```
Entscheidungsbaum pro Runde:
  if attack_target_id gesetzt und Ziel noch bekannt:
      behalte Ziel, erhöhe attack_target_age
  else:
      wähle neues bestes Ziel, setze attack_target_age = 0
```

**Auswirkung:** Alle Systeme senden über mehrere Runden konsistent in
dieselbe Richtung. Die Truppendichte am Ziel wächst, bevor der Angriff
losgeht — ähnlich einem echten Aufmarsch.

---

### 9.4 Feature: Feindflotten-Erkennung aus FoW-Delta

**Problem:** Wenn Spieler A eine große Flotte von System X nach Y schickt,
ist das für die KI unsichtbar — es gibt keine Flottensicht. In der nächsten
Runde zeigt System X jedoch weniger Truppen als erwartet.

**Lösung:** Am Rundenende wird der aktuelle `system_memory`-Snapshot in
`ai_state["prev_system_memory"]` gespeichert. Zu Rundenbeginn wird verglichen:

```
Für jedes bekannte Feindssystem s:
  expected = prev[s].fighter_count + prev[s].production_rate
  actual   = current[s].fighter_count
  if actual < expected * 0.6:
      → vermutlich Flotte entsandt (delta_fighters = expected - actual)
      → markiere s als "recently_depleted"
```

**Reaktionsmöglichkeiten:**
- **Offensive Reaktion:** Wenn `recently_depleted` das aktuelle Angriffsziel
  ist, sofort angreifen — das System ist geschwächt.
- **Defensive Reaktion:** Wenn `recently_depleted` ein Nachbarsystem unserer
  Frontier ist, fehlen dort Truppen — eigene Frontier absichern.
- **RUSH-Variante:** Direkt auf das entleerte System rasen, bevor die Flotte
  zurückkommt.

---

### 9.5 Feature: Adaptive Kraftverhältnisse

**Problem:** Die force-ratio-Schwellenwerte (0,9× / 1,2× / 1,5×) sind fest
kodiert. Wenn eine KI mit diesen Werten systematisch Kämpfe verliert, ändert
sie ihr Verhalten nicht.

**Lösung:** `ai_state["force_ratio_history"]` speichert die letzten 5 Angriffe
als `{sent: int, target_strength: float, won: bool}`. Daraus wird ein
lokaler Korrekturfaktor berechnet:

```
wenn >= 3 der letzten 5 Angriffe verloren:
    force_ratio_modifier += 0.2  (vorsichtiger)
wenn >= 4 der letzten 5 Angriffe gewonnen:
    force_ratio_modifier -= 0.1  (aggressiver, Minimum 0.0)
```

Kämpfe werden registriert indem `combat_reports` aus der Spiellogik nach
Abschluss der Runde in den AI-State geschrieben werden — erfordert einen
zusätzlichen Übergabeparameter `p_combat_reports` in `execute_turn`.

---

### 9.6 Feature: Expansionsstagnations-Erkennung

**Problem:** Wenn alle nahegelegenen neutralen Systeme bereits besetzt sind
und die KI in der Mid-Phase feststeckt, greift sie möglicherweise trotzdem
nicht an (Kraftcheck schlägt fehl, Distanz zu hoch).

**Lösung:** `ai_state["expansion_stall_turns"]` zählt Runden, in denen die
Systemanzahl konstant geblieben ist (implizit: kein neues System gewonnen).

```
wenn expansion_stall_turns >= 3:
    → Angriffsmodus erzwingen (auch bei nicht erfülltem Kraftcheck)
    → Angriffsschwellen um 20 % lockern
    → ECONOMY: attack_mode = true unabhängig von Produktionswerten
```

---

### 9.7 Übersicht: State-Felder und ihre Verwendung

| Feld | Typ | Beschreibt | Genutzt von |
|------|-----|------------|-------------|
| `attack_target_id` | `int` (-1 = kein) | Aktuelles Angriffsziel | alle Taktiken (Angriff) |
| `attack_target_age` | `int` | Runden auf aktuellem Ziel | alle Taktiken |
| `prev_system_memory` | `Dictionary` | FoW-Snapshot Vorrunde | FoW-Delta-Auswertung |
| `force_ratio_modifier` | `float` | Korrekturfaktor für Kraftcheck | alle Taktiken |
| `force_ratio_history` | `Array` | Letzte 5 Kampfresultate | Ratio-Adaptation |
| `expansion_stall_turns` | `int` | Runden ohne Gebietsgewinn | ECONOMY, BALANCED |
| `owned_count_last` | `int` | Systemanzahl Vorrunde | Stagnationserkennung |

---

### 9.8 Weitere durch Persistenz ermöglichte Verbesserungen

#### 9.8.1 Nemesis-Tracking

```
ai_state["attacker_history"]: Dictionary { player_id: attack_count }
```

Wenn Spieler X uns wiederholt angreift, wird er zur "Nemesis" — das
Angriffsziel wird gezielt auf ihn gelenkt, auch wenn andere Spieler
rein nach Stärke-Score besser wären.

#### 9.8.2 Bomber-Batch-Timing

Die KI weiß nicht, wann der nächste Bomber-Batch geliefert wird. Mit
persistentem State kann die Runde gespeichert werden, in der der Modus
gewechselt hat:

```
ai_state["bomber_mode_since"]: int   # Rundenstand bei Moduswechsel
```

Bombers werden im 2-Runden-Takt geliefert. Die KI kann:
- nicht vor Lieferung auf FIGHTERS wechseln (produzierter Batch geht verloren)
- gezielt den Angriff auf den Lieferzeitpunkt abstimmen

#### 9.8.3 Diplomatische Zurückhaltung (Multiplayer)

In Mehrspielerspielen kann die KI erkennen, dass sie gegen zwei Gegner
gleichzeitig kämpft. Mit State:

```
ai_state["active_conflicts"]: int   # Anzahl Spieler, die uns angreifen
```

Wenn `active_conflicts >= 2`: Wechsel zu Defensiv-Modus (FORTRESS-ähnlich),
auch wenn die eigene Taktik RUSH ist.

---

### 9.9 Implementierungsreihenfolge (empfohlen)

| Schritt | Was | Aufwand | Nutzen |
|---------|-----|---------|--------|
| 1 | Grundgerüst: `ai_state` in Player, Serialisierung, Migration, Call-Sites | mittel | Voraussetzung für alles |
| 2 | Persistentes Angriffsziel (9.3) | gering | sofort spürbarer Strategiegewinn |
| 3 | FoW-Delta Erkennung (9.4) | mittel | neue taktische Dimension |
| 4 | Expansionsstagnation (9.6) | gering | behebt Mid-Game-Stagnation |
| 5 | Bomber-Batch-Timing (9.8.2) | gering | verhindert Batch-Verlust |
| 6 | Adaptive Kraftverhältnisse (9.5) | mittel | benötigt combat_reports-Übergabe |
| 7 | Nemesis-Tracking (9.8.1) | gering | interessante Persönlichkeit |
| 8 | Diplomatische Zurückhaltung (9.8.3) | gering | nur im MP relevant |

---

## 10. Weitere Verbesserungspotenziale (FUT-31 Backlog)

Diese Verbesserungen bauen auf der persistenten `ai_state`-Architektur auf und wurden
nach Abschluss von Phase 1+2 identifiziert. Sie sind in drei Prioritätsgruppen aufgeteilt.

---

### Gruppe A — Hohe Priorität (implementiert in Phase 3)

#### A1 — Verwundete-Ziel-Priorisierung (`damaged_systems`)

**Problem:** Die KI merkt sich nicht, welche Systeme sie bereits beschädigt hat —
ein halb geschlagener Gegner wird gleich behandelt wie ein unberührter.

**Lösung:**
```
ai_state["damaged_systems"]: Dictionary { system_id: ttl_remaining (3 Runden) }
```

Ein System gilt als „verwundet", wenn unser Angriff dort `production_damage > 0`
verursacht hat oder ≥5 Verteidigereinheiten vernichtet wurden.

**Effekt:**
- Scoring: ×1.5 Bonus für verwundete Ziele in `_add_coordinated_attack`
- Kraftcheck: `required_ratio -= 0.3` (Minimum 0.8) → KI traut sich Follow-up-Angriff früher
- TTL: 3 Runden, danach automatisch vergessen

#### A2 — Angriffserfolglosigkeits-Erkennung (`failed_attacks`)

**Problem:** Die KI wiederholt erfolglose Angriffe auf stark verteidigte Systeme —
das ist eine bekannte Schwäche, die frustrierend für den Spieler ist.

**Lösung:**
```
ai_state["failed_attacks"]: Dictionary { system_id: ttl_remaining (3 Runden) }
```

Ein Angriff gilt als gescheitert, wenn `attacker_id == player_id`, `winner_id != player_id`
und ≥5 Einheiten gesendet wurden.

**Effekt:**
- Persistentes Angriffsziel: `attack_target_id` wird zurückgesetzt, wenn es in `failed_attacks`
- Scoring: Fehlgeschlagene Ziele werden im Score-Durchlauf übersprungen
- TTL: 3 Runden, dann erneut angreifbar

#### A3 — Konkretes Verteidigungsgedächtnis (`recently_attacked`)

**Problem:** Die KI reagiert auf Bedrohungen nur über das FoW (sichtbare Feinde in Reichweite).
Wenn ein System gerade angegriffen wurde, fehlt das oft aus dem aktuellen FoW-Bild.

**Lösung:**
```
ai_state["recently_attacked"]: Dictionary { system_id: ttl_remaining (2 Runden) }
```

Ein eigenes System wird in `recently_attacked` eingetragen, wenn `defender_id == player_id`.

**Effekt:**
- `_add_threat_response`: Kürzlich angegriffene Systeme erscheinen immer in der Bedrohungsliste
  mit mindestens `ratio = 1.5`, auch wenn sie aktuell nicht im FoW-Umfeld sind
- Auch Nicht-Grenz-Systeme werden einbezogen (falls der Feind tief eingedrungen ist)
- TTL: 2 Runden

---

### Gruppe B — Mittlere Priorität (implementiert in Phase 4)

#### B1 — Feindlicher Truppenaufbau-Alarm

**Problem:** Die KI kann nicht erkennen, wenn ein Gegner gezielt Truppen an der Grenze
aufbaut, ohne anzugreifen (Vorbereitung eines Großangriffs).

**Lösung:**
```
ai_state["buildup_warnings"]: Dictionary { system_id: observed_growth }
```

FoW-Delta: Wenn ein bekanntes feindliches System >+10 Kämpfer in einer Runde gewinnt
und die KI dort noch keinen Angriff erwartet → Warnung. Reaktion: `_add_threat_response`
reagiert mit höherer Priorität auf das nächste eigene Grenzsystem.

#### B2 — Koordinierter Aufbau vor Großangriff

**Problem:** Offensive Taktiken (RUSH, ECONOMY) greifen immer an, sobald das Kraftverhältnis
stimmt — auch wenn ein koordinierter Angriff aus mehreren Systemen noch 1-2 Runden mehr
Vorbereitung gebraucht hätte.

**Lösung:**
```
ai_state["buildup_mode"]: bool
ai_state["buildup_target_id"]: int
ai_state["buildup_since"]: int
```

Wenn ein Ziel attraktiv ist, das Kraftverhältnis aber knapp unter 1.5× liegt: Modus
`buildup_mode = true`. In diesem Modus alle Systeme in Reichweite auf FIGHTERS halten,
Truppen sammeln. Nach 3 Runden oder bei erreichtem Kraftverhältnis: Angriff.

#### B3 — Multi-Front-Opportunismus

**Problem:** Die KI fokussiert auf einen einzigen Gegner (Nemesis oder Schwächsten) und
ignoriert Gelegenheiten, einen zweiten Gegner opportunistisch zu schwächen, wenn das eigene
Grenzgebiet zu einem anderen Feind gut besetzt ist.

**Lösung:** Wenn frontier-Systeme gegenüber einer zweiten Bedrohung übermäßig stark sind
(≥2× required_ratio), erlaubt die KI einen Sekundär-Angriff auf das nahegelegenste schwache
feindliche System — unabhängig von Nemesis/Weakest-Fokus.

---

### Gruppe C — Geringe Priorität (implementiert in Phase 5)

#### C1 — Produktionsschaden-Tracking

Wenn eigene Bomber-Angriffe `production_damage > 0` verursacht haben, trackt die KI die
kumulative Produktionsminderung pro System. Systeme mit hohem akkumulierten Schaden werden
in der Expansion-Score-Funktion höher bewertet (lohnt sich früher zu kapitalisieren).

#### C2 — Risikoreiches-System-Meidung

Systeme, die wiederholt den Besitzer gewechselt haben (combat_intel zeigt hohe Kampfaktivität),
werden in der Expansion-Score-Funktion abgewertet. Die KI bevorzugt stabile Randgebiete
statt umkämpfte Frontsysteme.

---

### 10.1 Implementierungsstatus

| Feature | Gruppe | Status | Runde |
|---------|--------|--------|-------|
| A1 Verwundete-Ziel-Priorisierung | A | ✅ Implementiert | FUT-31 Phase 3 |
| A2 Angriffserfolglosigkeits-Erkennung | A | ✅ Implementiert | FUT-31 Phase 3 |
| A3 Konkretes Verteidigungsgedächtnis | A | ✅ Implementiert | FUT-31 Phase 3 |
| B1 Feindlicher Truppenaufbau-Alarm | B | ✅ Implementiert | FUT-31 Phase 4 |
| B2 Koordinierter Aufbau vor Großangriff | B | ✅ Implementiert | FUT-31 Phase 4 |
| B3 Multi-Front-Opportunismus | B | ✅ Implementiert | FUT-31 Phase 4 |
| C1 Produktionsschaden-Tracking | C | ✅ Implementiert | FUT-31 Phase 5 |
| C2 Risikoreiches-System-Meidung | C | ✅ Implementiert | FUT-31 Phase 5 |
| D1 BOMBER koordinierter Angriff | D | ✅ Implementiert | FUT-31 Phase 6 |
| D2 Defensive Garrison-Anpassung | D | ✅ Implementiert | FUT-31 Phase 6 |
| D3 Rückeroberungspriorität | D | ✅ Implementiert | FUT-31 Phase 6 |
| D4 Scouting-Deduplizierung | D | ✅ Implementiert | FUT-31 Phase 6 |
| D5 FORTRESS Offensiv-Trigger | D | ✅ Implementiert | FUT-31 Phase 6 |
| E1 FORTRESS Bedrohungsreaktion | E | ✅ Implementiert | FUT-31 Phase 7 |
| E2 RUSH Bedrohungsreaktion | E | ✅ Implementiert | FUT-31 Phase 7 |
| E3 FORTRESS koordinierter Angriff | E | ✅ Implementiert | FUT-31 Phase 7 |
| E4 BALANCED_MID koordinierter Angriff | E | ✅ Implementiert | FUT-31 Phase 7 |
| F1 Garrison-Anpassung bei Gefahr | F | ✅ Implementiert | FUT-31 Phase 8 |
| F2 Buildup-Fokus (keine Expansion) | F | ✅ Implementiert | FUT-31 Phase 8 |
| F3 ECONOMY Garrison im attack_mode | F | ✅ Implementiert | FUT-31 Phase 8 |
| F4 damaged_systems TTL verlängern | F | ✅ Implementiert | FUT-31 Phase 8 |
| F5 Scouting strategische Priorisierung | F | ✅ Implementiert | FUT-31 Phase 8 |
| G1 FORTRESS Bomber-Produktion | G | ✅ Implementiert | FUT-31 Phase 9 |
| G2 recently_attacked TTL verlängern | G | ✅ Implementiert | FUT-31 Phase 9 |
| G3 BOMBER Fallback-Scoring | G | ✅ Implementiert | FUT-31 Phase 9 |
| H1 Dominanzüberwachung | H | ✅ Implementiert | FUT-31 Phase 10 |
| H2 Dominante Feinde priorisieren | H | ✅ Implementiert | FUT-31 Phase 10 |
| H3 Rebel-Systeme zurückerobern | H | ✅ Implementiert | FUT-31 Phase 10 |
| H4 Batteriebau gegen Rebellion | H | ✅ Implementiert | FUT-31 Phase 10 |
| I1 Patrouille / Intercept | I | ⛔ Deaktiviert | FUT-31 Phase 12 |
| I3 Ring-Bonus-Bewusstsein | I | ✅ Implementiert | FUT-31 Phase 11 |
| I4 Stationsbatterien ECONOMY/BALANCED | I | ✅ Implementiert | FUT-31 Phase 11 |
| I5 Bomber gegen Stationen | I | ✅ Implementiert | FUT-31 Phase 11 |
| I6 Batteriebau RUSH/ECONOMY/BOMBER | I | ✅ Implementiert | FUT-31 Phase 11 |
| J1 Aktiver Intercept bei bekanntem Abgang | J | ⛔ Deaktiviert | FUT-31 Phase 13 |
| J2 Schildring-Schließung priorisieren | J | ✅ Implementiert | FUT-31 Phase 13 |
| K1 RUSH: Feinde vor Neutralen angreifen | K | ✅ Implementiert | FUT-31 Phase 14 |
| K2 Verteidigerbonus-Check vor Neutralexpansion | K | ✅ Implementiert | FUT-31 Phase 14 |
| K3 Gestaffelter koordinierter Angriff | K | ✅ Implementiert | FUT-31 Phase 14 |
| L1 System↔Station Schildlinie | L | ✅ Implementiert | FUT-31 Phase 15 |
| L2 Stationsverteidigung bei Bedrohung | L | ✅ Implementiert | FUT-31 Phase 15 |
| L3 Garnison-Verbrauch bei Batteriebau (SS-35) | L | ✅ Implementiert | FUT-31 Phase 15 |
| L4 Verbesserte Stationsbauposition | L | ✅ Implementiert | FUT-31 Phase 15 |

---

### 10.2 Changelog FUT-31 Phase 3 (2026-03-17)

- **A1** `damaged_systems`: TTL-Dict (3 Runden) in `_compute_combat_derived_state`;
  Score-Bonus ×1.5 und `required_ratio -= 0.3` in `_add_coordinated_attack`
- **A2** `failed_attacks`: TTL-Dict (3 Runden); Ziel-Reset in `_build_state`;
  übersprungen in `_add_coordinated_attack`
- **A3** `recently_attacked`: TTL-Dict (2 Runden); Minimum-Ratio 1.5 in `_add_threat_response`,
  auch für Nicht-Grenzsysteme

### 10.3 Changelog FUT-31 Phase 4 (2026-03-17)

- **B1** `buildup_warnings`: FoW-Delta (Kämpfer +>10 in einer Runde) → verstärkte Bedrohungspunkte
  in `_add_threat_response` (+0.5 × Wachstum)
- **B2** `buildup_mode/target/since`: in `_add_coordinated_attack`: bei 70–100% Kraftverhältnis
  → Aufbaumodus aktiv; nach 3 Runden Pflichtangriff mit gesenkter Ratio (−0.4); in ECONOMY
  löst `buildup_mode` frühzeitig `attack_mode` aus
- **B3** `_add_opportunistic_attacks`: Grenzsysteme mit ≥2× Überstärke gegenüber Sekundärfeind
  starten Opportunitätsangriff; aufgerufen von RUSH, ECONOMY (attack), BALANCED_LATE

### 10.4 Changelog FUT-31 Phase 5 (2026-03-17)

- **C1** `cumulative_prod_damage`: kumulierter Produktionsschaden durch eigene Bomber;
  in `_find_best_expansion_target` Bonus bis +50% für stark beschädigte Systeme
- **C2** `contested_systems`: Zähler für Besitzerwechsel zwischen FoW-Beobachtungen;
  in `_find_best_expansion_target` Malus bis −70% für umkämpfte Systeme

---

### Gruppe D — Taktische Lücken (implementiert in Phase 6)

#### D1 — BOMBER: Koordinierter Angriff + Persistentes Ziel

**Problem:** `_execute_bomber` ist der einzige offensive Taktikzweig ohne
`_add_coordinated_attack`. Jedes eigene System entscheidet unabhängig, was zu
zersplitterten Angriffen führt und Bomber-Batches verpuffen lässt.

**Lösung:**
- `_execute_bomber` erhält denselben Nemesis/Weakest-Targetingflow wie RUSH/ECONOMY
- `_add_coordinated_attack` übernimmt die Hauptangriffskoordination
- Per-System-Bomberangriffe bleiben als Fallback für Systeme außerhalb der
  koordinierten Hauptangriffsgruppe
- `attack_target_id` wird in `new_ai_state` persistiert

#### D2 — Defensive Garrison-Anpassung

**Problem:** Garrison-Schwellen sind statisch pro Taktik. `defensive_mode = true`
oder Systeme in `recently_attacked` ändern nichts daran, wie viele Truppen die KI
zu Hause lässt — sie schickt bei Bedrohung genau so viel weg wie im Normalfall.

**Lösung:**
- `_add_interior_forwarding`: bei `defensive_mode = true` Garnison +3; Systeme
  in `recently_attacked` werden als Forwarding-Quelle übersprungen
- FORTRESS-Angriffsschwelle: bei `defensive_mode` Threshold auf 3.5× erhöht

#### D3 — Rückeroberungspriorität (`reconquest_targets`)

**Problem:** Wenn ein eigenes System verloren geht, behandelt die KI es wie ein
normales feindliches Ziel. Kein Rückeroberungsimpuls, keine erhöhte Priorität.

**Lösung:**
```
ai_state["reconquest_targets"]: Dictionary { system_id: ttl_remaining (5 Runden) }
```

Quelle: Combat-Report mit `defender_id == player_id`, `winner_id != player_id`
und `conquest_occurred == true`.

**Effekt:**
- In `_add_coordinated_attack`: Rückeroberungs-Systeme erhalten Score ×2.0
  und `required_ratio -= 0.2` — die KI kämpft gezielt darum, verlorenes
  Territorium zurückzugewinnen
- TTL: 5 Runden

#### D4 — Scouting-Deduplizierung

**Problem:** `_add_scouting_orders` berücksichtigt keine in-transit Aufklärungsflotten.
Wenn bereits ein Scout zu einem unbekannten System unterwegs ist, wird dasselbe
System erneut als Ziel gewählt.

**Lösung:**
- In `_add_scouting_orders`: unbekannte Systeme, zu denen bereits eine eigene
  Flotte unterwegs ist (`_has_fleet_targeting`), aus der Kandidatenliste ausschließen
- Kein persistenter Zustand nötig — `my_fleets` enthält alle laufenden Flotten

#### D5 — FORTRESS Offensiv-Trigger

**Problem:** FORTRESS bleibt passiv, auch wenn die Verteidigung bereits gesichert ist
(≥2 aktive Schildlinien). Die KI baut weiter Batterien, statt den Vorteil
offensiv auszunutzen.

**Lösung:**
- In `_execute_fortress`: Angriffsschwelle von 2.5× auf 1.8× senken, sobald
  der Spieler ≥2 eigene aktive Schildlinien besitzt
- Produkionsmodus-Logik bleibt unverändert (BATTERY_BUILD weiterhin aktiv)

---

### 10.5 Changelog FUT-31 Phase 6 (2026-03-17)

- **D1** BOMBER: `_add_coordinated_attack` + Nemesis/Weakest-Targeting integriert;
  Per-System-Strikes bleiben als Fallback; `attack_target_id` persistiert
- **D2** `_add_interior_forwarding`: bei `defensive_mode` Garrison +3; `recently_attacked`
  Systeme werden als Forwarding-Quelle übersprungen; FORTRESS-Schwelle bei
  `defensive_mode` auf 3.5× erhöht
- **D3** `reconquest_targets`: TTL-Dict (5 Runden) aus `conquest_occurred`-Reports;
  Score ×2.0 + `required_ratio −0.2` in `_add_coordinated_attack`
- **D4** Scouting: `_has_fleet_targeting`-Check auf unbekannte Systeme verhindert
  Doppel-Scouts
- **D5** FORTRESS: Angriffsschwelle 2.5× → 1.8× wenn ≥2 eigene Schildlinien aktiv

---

### Gruppe E — Hohe Priorität (Taktische Lücken, Phase 7 Backlog)

#### E1 — FORTRESS: Bedrohungsreaktion fehlt

**Problem:** `_execute_fortress` ruft `_add_threat_response` nie auf. Koordinierte
Angriffe auf Frontsysteme werden ignoriert — keine Verstärkung zieht nach. Die
Festung steht, während ihre Grenzen ausgeblutet werden.

**Lösung:**
- `_add_threat_response(state, fleet_orders, 10)` nach dem Produktions-Block einfügen
  (garrison=10 entspricht der defensiven Haltung von FORTRESS)

**Effekt:** FORTRESS-Spieler ziehen Reserven aus dem Hinterland, wenn Frontsysteme
unter Druck kommen. Verhindert Ausnutzung durch koordinierte Scheinangriffe.

---

#### E2 — RUSH: Bedrohungsreaktion fehlt

**Problem:** `_execute_rush` hat keinerlei Bedrohungsreaktion. Gegen koordinierte
Mehrfrontenangriffe ist RUSH komplett blind — solange keine `_rush_is_dominant`-
Bedingung greift.

**Lösung:**
- Nach dem koordinierten Angriff-Block: wenn `recently_attacked.size() > 0`,
  `_add_threat_response(state, fleet_orders, 2)` aufrufen (garrison=2 spiegelt
  die aggressive Haltung von RUSH wider)

**Effekt:** RUSH behält seine offensive Identität, entwickelt aber minimale Überlebens-
reflexe bei simultanen Angriffen.

---

#### E3 — FORTRESS: Angriffe unkoordiniert

**Problem:** Jedes Frontier-System von FORTRESS wählt unabhängig ein Angriffsziel
(Zeilen 1024–1037). Kein `_add_coordinated_attack`-Aufruf. Kräfte splittern sich,
Angriffe haben selten kritische Masse.

**Lösung:**
- `_add_coordinated_attack(state, fleet_orders, enemies, 10, 0.5, 1.5)` vor der
  Per-System-Schleife einfügen; Per-System-Schleife als Fallback belassen
  (analog BOMBER-Struktur)
- `attack_target_id` in `new_ai_state` persistieren

**Effekt:** FORTRESS-Angriffe konzentrieren sich auf ein Ziel pro Runde statt
zersplittert zu feuern. `max_range_mult=1.5` hält Angriffe lokal zur Festung.

---

#### E4 — BALANCED_MID: Kein koordinierter Angriff

**Problem:** `_execute_balanced_mid` expandiert intelligent (dank `_find_best_expansion_target`),
greift Feinde aber nur per System an — ohne Koordination, ohne Zielgedächtnis.
BALANCED_LATE hat diese Fähigkeit; BALANCED_MID fehlt der Übergang.

**Lösung:**
- Nach `_add_threat_response` in `_execute_balanced_mid`:
  `_add_coordinated_attack(state, fleet_orders, enemies, 4, 0.5, 2.0)` einfügen
- `attack_target_id` und `attack_target_age` in `new_ai_state` persistieren

**Effekt:** Smoother Übergang zwischen Mid- und Late-Phase. BALANCED_MID kann
Territorium konsolidieren und gleichzeitig koordiniert angreifen.

---

### Gruppe F — Mittlere Priorität (Verfeinerungen, Phase 7 Backlog)

#### F1 — Garrison-Anpassung bei konkreter Gefahr

**Problem:** Garrison-Schwellen sind statisch pro Taktik. Ein System in `recently_attacked`
schickt genauso viele Kämpfer weg wie im Normalfall — gleich nach einem überstandenen
Angriff. Folge-Eroberungen sind damit trivial.

**Lösung:**
- In `_build_fleet_order`: wenn `source.system_id` in `recently_attacked` ist,
  `min_garrison` um 4 erhöhen (entspricht ~einer Produktionsrunde Puffer)

**Effekt:** Kürzlich angegriffene Systeme halten einen Sicherheitspuffer zurück.
Reduktion von Folgeangriff-Eroberungen.

---

#### F2 — Buildup-Fokus: Keine Expansion im Aufbaumodus

**Problem:** `buildup_mode = true` signalisiert, dass die KI kurz vor einem Großangriff
steht. Trotzdem expandiert sie weiterhin zu Neutralen und streut ihre Kräfte.

**Lösung:**
- In `_execute_economy` und `_execute_bomber`: Neutral-Expansion überspringen,
  wenn `buildup_mode == true` und bereits ≥60% der benötigten Kraft vorhanden
  (entspricht dem internen 70%-Schwellwert von `_add_coordinated_attack`)

**Effekt:** Die KI konzentriert Kräfte für den entscheidenden Schlag, statt sich
in alle Richtungen zu verzetteln.

---

#### F3 — ECONOMY Garrison im `attack_mode` senken

**Problem:** ECONOMY ruft `_add_coordinated_attack` mit `garrison=6` auf, auch im
`attack_mode`. RUSH verwendet garrison=2. Im Angriffsmodus sollte ECONOMY aggressiver
streifen.

**Lösung:**
- Im `attack_mode`-Zweig von `_execute_economy`: garrison=4 statt 6 für
  `_add_coordinated_attack`-Aufruf

**Effekt:** ECONOMY-Angriffe schicken 20–30% mehr Kämpfer pro System. Stärkere
Angriffswellen bei gleichem Risiko.

---

#### F4 — `damaged_systems` TTL auf 4 Runden verlängern

**Problem:** `damaged_systems` TTL = 3 Runden. Bei bomber-lastigen Taktiken
(BALANCED_LATE, BOMBER) arbeiten Bomber auf 2-Runden-Zyklen. Ein Schaden in
Runde 1 verfällt in Runde 4 — bevor das zweite Bomber-Batch in Runde 3 landet.

**Lösung:**
- TTL-Initialisierung für `damaged_systems` von 3 auf 4 erhöhen
  (in `_compute_combat_derived_state`, Zeile ~313)

**Effekt:** Bomber-Follow-up-Angriffe bleiben koordiniert über mehrere Produktionszyklen.

---

#### F5 — Scouting: Strategische Priorisierung

**Problem:** `_add_scouting_orders` schickt Scouts zum nächsten unbekannten System,
ohne strategischen Wert zu bewerten. Scouts gehen in Sackgassen statt zu
Schlüsselverbindungen.

**Lösung:**
- Unbekannte Systeme nach Nähe zu bekannten Feind-Systemen gewichten:
  `score = 1.0 / (dist_to_unknown + 1) + enemy_proximity_bonus`
- Systeme nahe bekannter Feindgrenzen erhalten höheres Gewicht

**Effekt:** Frühzeitigere Aufklärung feindlicher Kerngebiete. Schnellere strategische
Reaktion auf Bedrohungen aus unbekannten Richtungen.

---

### Gruppe G — Geringe Priorität (Nischenoptimierungen, Phase 7 Backlog)

#### G1 — FORTRESS: Bomber-Produktion im späten Spiel

**Problem:** FORTRESS ist hart kodiert auf BATTERY_BUILD und UPGRADE. Auch wenn
≥2 Schildlinien aktiv sind und die Verteidigung gesichert ist, baut FORTRESS keine
Bomber. Offensive Übergänge sind nicht möglich.

**Lösung:**
- In `_execute_fortress`: wenn `own_shield_count >= 2` und `total_bombers < total_fighters / 4`,
  ein Nicht-Frontier-System auf BOMBERS schalten

**Effekt:** FORTRESS gewinnt einen Spätspiel-Übergang zu offensiver Stärke.
Verhindert Stagnation in vollständig befestigten Positionen.

---

#### G2 — `recently_attacked` TTL auf 3 Runden verlängern

**Problem:** TTL = 2 Runden. Wenn Bedrohungsreaktion eine Runde braucht, um
Verstärkung heranzuführen, ist das System in `recently_attacked` bereits vergessen,
bevor die Hilfe ankommt.

**Lösung:**
- TTL-Initialisierung von 2 auf 3 erhöhen (in `_compute_combat_derived_state`)

**Effekt:** Bedrohungsgedächtnis hält länger durch. Systeme an der Grenze werden
zuverlässiger verstärkt.

---

#### G3 — BOMBER Fallback-Scoring konsistent mit koordiniertem Angriff

**Problem:** Der Fallback-Loop in `_execute_bomber` (Zeilen 1252–1270) bewertet
Ziele nach `production_rate × 100 / distance`. `_add_coordinated_attack` verwendet
`production_rate / strength`. Diese Inkonsistenz führt zu widersprüchlichen
Zielentscheidungen.

**Lösung:**
- Im Fallback-Loop: Score auf `target.production_rate / _estimate_strength(target)`
  umstellen (ohne Distanzfaktor, da bereits nach Distanz sortiert)

**Effekt:** Einheitliches Bewertungsschema für alle BOMBER-Angriffspfade.

---

### Gruppe H — Rebellion (komplett fehlend, Phase 8 Backlog)

Die Rebellionsmechanik (`is_rebel`, Dominanzfaktor, Desertion) wird von der KI
vollständig ignoriert. Kein Dominanzcheck, keine Rebellionsvorsorge, keine
Reaktion auf eigene Rebel-Systeme.

**Verfügbare Spielmechanik:**
- `StarSystem.is_rebel: bool` — System ist aufständisch
- `ShipTypes.REBELLION_DOMINANCE_FACTOR = 1.3` — Schwellwert für Aufstandsrisiko
- Dominanzberechnung: `sys_count × 4.0 + combat × 0.1 + prod × 0.5` normiert auf
  Durchschnitt aller aktiven Spieler
- Batteriebau reduziert Aufstandswahrscheinlichkeit proportional

---

#### H1 — Dominanzüberwachung

**Problem:** Die KI weiß nicht, ob sie dominant ist und Aufstände riskiert. Ein
KI-Spieler der kurz vor dem Sieg steht, kann durch Rebellionen massiv geschwächt
werden, ohne dass die KI darauf reagiert.

**Lösung:**
- In `_build_state`: eigene Dominanz berechnen (gleiche Formel wie `_get_player_dominance`
  in main.gd, aus bekannten Systemdaten approximiert)
- `state["own_dominance"]` eintragen (float; -1.0 wenn nicht bestimmbar)
- In `_execute_*`: bei `own_dominance >= 1.25` (nahe Schwellwert):
  - Expansion verlangsamen (garrison +2 bei allen Flottenbefehlen)
  - Priorität auf Batteriebau erhöhen (→ H4)

**Erforderliche neue State-Felder:** `own_dominance: float`

**Effekt:** Die KI vermeidet es, durch übermäßige Expansion in den Aufstandsbereich
zu rutschen. Mehr Kontrolle, weniger Verluste durch Desertion.

---

#### H2 — Dominante Feinde priorisieren

**Problem:** Wenn ein Feind Dominanzfaktor ≥ 1.3 überschreitet, riskiert er selbst
Aufstände. Die KI sollte diesen Spieler aktiv unter Druck halten — Angriffe
beschleunigen Desertionen und schwächen ihn.

**Lösung:**
- In `_build_state`: für alle bekannten Spieler Dominanz schätzen
  (aus `known_systems` mit `owner_id != player_id`)
- Dominant-Spieler als neue Nemesis-Kandidaten eintragen
- In `_add_coordinated_attack`: Systeme dominanter Spieler erhalten Score-Bonus ×1.3

**Erforderliche neue State-Felder:** `dominant_enemy_id: int` (oder in `nemesis_id` integrieren)

**Effekt:** Die KI nutzt die Rebellionsmechanik strategisch als Waffe gegen
überproportional starke Gegner.

---

#### H3 — Rebel-Systeme zurückerobern

**Problem:** Wenn eigene Systeme aufständisch werden (`is_rebel == true`), behandelt
die KI diese wie normale feindliche Systeme mit normaler Priorität. Rebel-Systeme
erzeugen kein `conquest_occurred`-Combat-Report, fallen daher auch nicht in
`reconquest_targets` (D3). Die -2 Produktionsstrafe bei Rückeroberung wird ignoriert.

**Lösung:**
- In `_build_state`: eigene Systeme mit `is_rebel == true` direkt in
  `state["rebel_systems"]` (Array von `system_id`) eintragen
- In `_add_coordinated_attack`: Rebel-Systeme erhalten Score ×1.8 (leicht unter
  reconquest_targets ×2.0, da die KI selbst der Angreifer ohne Verteidiger-Bonus ist)
- In `_execute_*`: Rebel-Systeme in `known_enemies`-äquivalenter Liste für Angriffsziele

**Erforderliche neue State-Felder:** `rebel_systems: Array[int]`

**Effekt:** Aufstände werden schnell niedergeschlagen. Die KI verhindert, dass
Rebel-Ketten (aufständisches System → weiteres Desertieren benachbarter Systeme)
eskalieren.

---

#### H4 — Batteriebau gegen Rebellion

**Problem:** Batterien reduzieren die Aufstandswahrscheinlichkeit (`1 - battery_reduction`
in `_process_rebellions`). Die KI baut Batterien nur für Schildlinien (BALANCED_MID/FORTRESS),
nie präventiv gegen Rebellion.

**Lösung:**
- In `_execute_economy` und `_execute_rush` (Taktiken mit hohem Dominanzrisiko):
  wenn `own_dominance >= 1.2` und ein System keine Batterien hat, BATTERY_BUILD
  aktivieren (max. ein System pro Runde, Priorität nach Rebellionswahrscheinlichkeit:
  große Systeme zuerst, da `size_factor` in `_process_rebellions`)

**Effekt:** Die KI baut passiv Batterien in großen Systemen auf, bevor Aufstände
ausbrechen. Reduktion von Desertionsverlusten in der kritischen Expansionsphase.

---

### Gruppe J — Erweiterte taktische Manöver (Phase 13 Backlog)

Vertiefung bereits implementierter Mechaniken für höhere taktische Präzision.

---

#### J1 — Aktiver Intercept bei bekanntem Abgang ⛔ Deaktiviert

**Problem:** Die KI setzt zwar Patrouillerouten (I1), reagiert aber nie aktiv auf
bekannte feindliche Truppenabgänge. Wenn `depleted_systems` eine feindliche
Abgangsbewegung meldet (Truppenzahl > 40 % gefallen), fliegt eine feindliche
Flotte bereits Richtung eigenes Territorium — die KI wartet passiv.

**Lösung:** Neue Funktion `_add_intercept_orders(state, intercept_orders)`:
- Alle Taktiken außer RUSH (defensiv sinnvoll)
- Wenn ein bekanntes Feind-System ≥ 5 Fighter verlor (`depleted_systems`):
  - Nächste eigene System mit Truppen-Surplus (> garrison+3) suchen
  - Intercept-Punkt 40% des Wegs vom Feind-System zu eigenem System setzen
  - 5 Fighter als Intercept-Flotte entsenden
- Separates `intercept_orders`-Feld im AI-Ergebnis

**Effekt:** Feindliche Flotten werden proaktiv auf ihrer erwarteten Route abgefangen.
Reduziert Schäden an Frontsystemen und gibt dem Verteidiger Initiative.

**Deaktiviert (FUT-33):** Intercept-Kämpfe werden nicht im GameLogger erfasst, daher
ist kein Nachweis der Wirksamkeit möglich. Simulationsanalysen zeigen, dass
BALANCED/ECONOMY Fighter für Verteidigung und Gegenangriff dringender benötigen.
Die Funktion `_add_intercept_orders` bleibt im Code, wird aber nicht mehr aufgerufen.
Reaktivierung setzt voraus, dass Intercept-Kämpfe im Logger erfasst und analysiert werden.

---

#### J2 — Schildring-Schließung priorisieren ✅

**Problem:** `_find_fortress_shield_partner` wählt beliebige Paare von
Batterie-Systemen für neue Schildlinien. Es wird kein Unterschied gemacht
zwischen einer isolierten neuen Linie und einer Linie, die einen bestehenden
Ring schließt — obwohl Letzteres `SHIELD_RING_BONUS_INNER` (+25 %) und
`SHIELD_RING_BONUS_RING` (+12 %) für alle beteiligten Systeme auslöst.

**Lösung:** Vor dem bestehenden Pairing-Algorithmus einen Ring-Closing-Pass:
- Aufbau Adjacency-Graph aus eigenen Schildlinien + Aktivierungen
- Für jedes Kandidaten-Paar (A, C): prüfen ob ein gemeinsamer Nachbar B existiert
  (A-B und B-C bereits verbunden)
- Falls ja und A-C noch nicht verbunden und innerhalb MAX_SYSTEM_DISTANCE:
  → dieses Paar bevorzugt zurückgeben (schließt Ring A-B-C)

**Effekt:** FORTRESS wählt ring-schließende Linien bevorzugt vor isolierten.
Führt deutlich früher zu geschlossenen Schildringen und damit erheblichen
Kampfbonussen auf innenliegenden Systemen.

---

### Gruppe I — Fehlende Mechanikenintegration (Phase 8 Backlog)

Folgende Spielmechaniken existieren vollständig im Spiel, werden von der KI aber
gar nicht oder nur rudimentär genutzt.

---

#### I1 — Patrouille / Intercept ⛔ Deaktiviert

**Problem:** Die KI setzte nie Patrouillerouten (`Fleet.is_patrol`) und startete
keine Abfangmanöver. Patrouillien kreisen zwischen Heimsystem und Wegpunkt und
fangen feindliche Flotten im Transit ab — ohne die statische Garnison dauerhaft
zu binden.

**Lösung:** Neue Funktion `_add_patrol_orders(state, patrol_orders)`:
- Nur für FORTRESS, BALANCED, ECONOMY (RUSH/BOMBER sind offensiv ausgerichtet)
- Frontier-Systeme mit ≥ garrison+4 Fighters und noch keiner laufenden Patrouille
  senden 4 Fighter auf zyklischen Kurs
- Wegpunkt: 40% des Weges zum nächsten bekannten Feind-System
- Separates `patrol_orders`-Feld im AI-Ergebnis (kein Eingriff in `fleet_orders`)
- main.gd erstellt daraus echte Patrol-Flotten (cyclic, `is_patrol=true`)

**Effekt:** Frontier-Systeme werden passiver geschützt. Feindliche Flotten werden
im Transit abgefangen, bevor sie Systeme erreichen. Bindet weniger Kämpfer als
statische Garnison-Erhöhung.

**Deaktiviert (FUT-33):** Zwei Gründe:
1. Die KI nutzt `system_memory` für FoW — Patrouille zur Aufklärung ist redundant.
2. `_is_frontier` zählt auch neutrale Systeme, weshalb viele "Frontier"-Systeme
   tief im eigenen Gebiet lagen und sinnlose Kurzstrecken-Patrouillien erzeugten.
3. Intercepts sind ebenfalls deaktiviert (J1), womit der einzige Kampfnutzen entfällt.
Die Funktion `_add_patrol_orders` bleibt im Code, wird aber nicht mehr aufgerufen.

---

#### I2 — Daueraufträge / Standing Orders (nicht sinnvoll für KI)

**Bewertung:** Kein Mehrwert. Daueraufträge sind für menschliche Spieler gedacht,
die ihre Konfiguration zwischen Zügen erhalten wollen. Die KI berechnet
`_add_interior_forwarding` ohnehin jede Runde neu — mit vollem Situationsbewusstsein.
Daueraufträge wären statischer, störungsanfälliger (Systemverlust) und würden mit
dem bestehenden Forwarding-Code kollidieren. **Kein Handlungsbedarf.**

---

#### I3 — Ring-Bonus-Bewusstsein (fehlend)

**Problem:** Die KI baut Schildlinien (FORTRESS, BALANCED_MID), versucht aber
nie, **geschlossene Ringe** zu formen. Geschlossene Ringe gewähren:
- Innenliegende Systeme: +25% Kampfbonus (`SHIELD_RING_BONUS_INNER`)
- Ring-Systeme selbst: +12% (`SHIELD_RING_BONUS_RING`)

Die KI wertet diesen Bonus weder beim Angriff (Feindring meiden) noch beim
eigenen Aufbau (Ring anstreben) aus.

**Lösung:**
- In `_find_fortress_shield_partner`: bevorzuge Paare, die einen Ring schließen
  würden (3. Schildlinie als Ring-Abschluss prüfen)
- In `_find_best_expansion_target` und `_add_coordinated_attack`: Systeme die
  Teil eines aktiven Feindrings sind erhalten Malus (schwerer zu halten)
- In `_execute_fortress`: Batteriebau priorisiert Systeme, die einen Ring
  vervollständigen würden

**Erforderliche neue State-Felder:** `enemy_ring_systems: Array[int]` aus
bekannten Schildlinien berechnet; `own_ring_potential: Array[int]`

**Effekt:** FORTRESS-Spieler bilden strategisch stärkere Ringverteidigungen.
Angreifer meiden teure Ringangriffe.

---

#### I4 — Stationsbatterien bei ECONOMY/BALANCED (teilweise fehlend)

**Problem:** Nur FORTRESS baut Batterien auf eigene operative Stationen (Schritt 5
in `_add_station_orders`). ECONOMY und BALANCED bauen Stationen, bewaffnen sie
aber nie. Unbewaffnete Stationen sind leicht zu zerstören und bieten keine
Schildliniengrundlage.

**Lösung:**
- `_add_station_orders` Schritt 5 auf alle Taktiken ausweiten (statt nur FORTRESS)
- Priorität: operative Stationen nahe Feindgrenzen zuerst bewaffnen

**Effekt:** KI-Stationen sind robuster und können Schildlinien aktivieren.
Minimaler Implementierungsaufwand.

---

#### I5 — Bomber gegen Stationen (fehlend)

**Problem:** Bei Stationsangriffen schickt die KI immer `"bombers": 0`
(Zeile ~1580 in `_add_station_orders`). Der BOMBER-Taktikzweig nutzt seine
Bomber nie gezielt gegen feindliche Stationen, obwohl Bomber dort besonders
wirksam sind (Bomber ignorieren Stationsverteidigung effizienter).

**Lösung:**
- In `_add_station_orders` Schritt 3 (Feindstationsangriff): für BOMBER-Taktik
  `"bombers": min(sys.bomber_count, needed_bombers)` mitschicken
- Kraftberechnung für Stationsangriff um Bomberstärke erweitern

**Effekt:** BOMBER-Taktik nutzt ihre Spezialstärke auch gegen Stationen.

---

#### I6 — Batteriebau bei RUSH/ECONOMY/BOMBER (fehlend)

**Problem:** RUSH, ECONOMY und BOMBER bauen nie Batterien — weder für Schildlinien
noch defensiv. Diese Taktiken sind damit komplett blind gegenüber Schildlinien-
vorteilen und bieten Gegnern risikofreie Durchmarschkorridore.

**Lösung:**
- ECONOMY (`attack_mode = false`): ein Frontier-System pro Runde auf BATTERY_BUILD,
  wenn `battery_count < 1` (Minimalschutz)
- RUSH: kein Batteriebau im Normalfall; aber bei `recently_attacked.size() > 1`
  (Mehrfrontangriff) ein System auf BATTERY_BUILD als Notmaßnahme
- BOMBER: analog ECONOMY, da Bomber von eigenen Schildlinien profitieren
  (Verteidiger-Bonus schützt die Basis)

**Effekt:** Diese Taktiken sind nicht mehr komplett schutzlos gegen
Schildlinienangriffe. Minimaler Produktionsverlust für signifikanten
Verteidigungsgewinn.

### 10.6 Changelog FUT-31 Phase 7 (2026-03-17)

- **E1** FORTRESS: `_add_threat_response(state, fleet_orders, 10)` nach
  Produktionsblock — zieht Reserven nach, wenn Frontsysteme angegriffen werden
- **E2** RUSH: `_add_threat_response(state, fleet_orders, 2)` wenn
  `recently_attacked.size() > 0` — minimale Überlebensreaktion bei Mehrfrontangriff
- **E3** FORTRESS: `_add_coordinated_attack(enemies, 10, 0.5, 1.5)` vor
  Per-System-Schleife; Per-System-Schleife bleibt als Fallback;
  `attack_target_id` persistiert
- **E4** BALANCED_MID: `_add_coordinated_attack(enemies, 4, 0.5, 2.0)` nach
  `_add_threat_response`; Per-System-Angriffe als Fallback;
  `attack_target_id`/`attack_target_age` persistiert

### 10.7 Changelog FUT-31 Phase 8 (2026-03-17)

- **F1** `_build_fleet_order`: optionaler `recently_attacked`-Parameter; Garrison +4
  für angegriffene Systeme; `_add_coordinated_attack` übergibt `recently_attacked`
- **F2** ECONOMY: "Mop-up"-Neutralerweiterung in `buildup_mode` übersprungen;
  BOMBER: Neutral-Expansion in `buildup_mode` übersprungen
- **F3** ECONOMY `attack_mode`: garrison=4 (war 6) in `_add_coordinated_attack`
  und `_add_opportunistic_attacks` → stärkere Angriffswellen
- **F4** `damaged_systems` TTL: 3 → 4 Runden (überlebt zweiten Bomber-Batch-Zyklus)
- **F5** `_add_scouting_orders`: Score = `1/(dist+1) + 0.5/(enemy_dist+1)` je Feind;
  unbekannte Systeme nahe Feindgrenzen werden bevorzugt erkundet

### 10.8 Changelog FUT-31 Phase 9 (2026-03-17)

- **G1** FORTRESS: wenn ≥2 eigene Schildlinien aktiv und Bomber < Fighter/4,
  schaltet ein vollständig upgegradetes Nicht-Frontier-System auf BOMBERS
- **G2** `recently_attacked` TTL: 2 → 3 Runden (Verstärkung erreicht das System
  bevor die Bedrohungserinnerung verfällt)
- **G3** BOMBER Fallback-Scoring: `production_rate / strength` statt
  `production_rate × 100 / distance` — konsistent mit `_add_coordinated_attack`

### 10.9 Changelog FUT-31 Phase 10 (2026-03-17)

- **H1** `_compute_dominance_info`: berechnet eigene Dominanz aus FoW-Daten
  (owned_systems + known_systems); `own_dominance` im State
- **H2** `dominant_enemy_id`: Spieler mit Dominanz ≥ REBELLION_DOMINANCE_FACTOR
  in `_add_coordinated_attack` Score ×1.3; integriert in `_build_state`
- **H3** `rebel_systems`: KI findet eigene `is_rebel`-Systeme in `_build_state`;
  `_add_rebel_reconquest_orders` schickt Flotten von nächstem nicht-rebellischem
  System; wird in `execute_turn` vor Stationslogik aufgerufen (alle Taktiken)
- **H4** ECONOMY + RUSH: wenn `own_dominance >= 1.2`, wird ein System ohne
  Batterie (production_rate ≥ 3) auf BATTERY_BUILD gesetzt (max. 1 pro Runde)

### 10.10 Changelog FUT-31 Phase 11 (2026-03-17)

- **I3** `enemy_ring_systems`: Systeme mit ≥2 feindlichen Schildlinien erkannt;
  Score ×0.7 in `_add_coordinated_attack` (schwer zu halten nach Eroberung);
  `_find_best_expansion_target`: Shield-Cost als Distanzfaktor integriert
- **I4** Station battery building: jetzt für alle Taktiken (war nur FORTRESS);
  max. eine Station pro Runde
- **I5** BOMBER-Taktik: bei Stationsangriffen wird `bombers = min(bomber_count, needed/2)`
  mitgeschickt statt 0
- **I6** BOMBER: ein Frontier-System ohne Batterien (prod ≥ 3) wird auf
  BATTERY_BUILD gesetzt; RUSH + ECONOMY: bereits über H4 abgedeckt

### 10.11 Changelog FUT-31 Phase 12 (2026-03-17)

- **I1** Patrouille: neue Funktion `_add_patrol_orders`; FORTRESS/BALANCED/ECONOMY
  senden 4 Fighter von Frontier-Systemen (Surplus > garrison+4) auf zyklischen Kurs
  zum Wegpunkt 40% Richtung nächstes bekanntes Feind-System; separates
  `patrol_orders`-Feld in AI-Ergebnis; main.gd erstellt Patrol-Flotten daraus

### Gruppe K — Angriffsqualität und Koordination (implementiert in Phase 14)

#### K1 — RUSH: Feinde vor Neutralen angreifen

**Problem:** RUSH-Taktik führte zuerst Neutral-Expansion durch, was `_has_fleet_targeting_from`
alle Systeme als "committed" markierte. Dadurch stand für den nachfolgenden koordinierten
Feindangriff kaum noch Flottenmasse zur Verfügung. Feindliche Spieler blieben unangegriffen,
während RUSH wertlos neutrale Systeme attackierte.

**Lösung:**
- In `_execute_rush` den koordinierten Angriff auf Feinde (`_add_coordinated_attack`) **vor**
  die Neutral-Expansion-Schleife verschoben
- Erst danach nutzt die Expansion die verbleibenden nicht-committed Systeme

**Effekt:** RUSH übt echten Druck auf feindliche Spieler aus. Neutrale werden nur
mit Überschussressourcen angegriffen, nicht auf Kosten der Hauptoffensive.

---

#### K2 — Verteidigerbonus-Check vor Neutralexpansion (alle Taktiken)

**Problem:** Alle Taktiken schickten Expansionsflotten zu neutralen Systemen, ohne
zu prüfen, ob die Flotte stark genug ist, den `DEFENDER_BONUS = 1.5` zu überwinden.
Ergebnis: Fighter-Verluste in aussichtslosen Kämpfen, geschwächte Grenzverteidigung.

**Lösung:**
- Neuer Helper `_neutral_is_attackable(sys, target, fraction, garrison)`:
  ```gdscript
  var avail: int = int((sys.fighter_count - garrison) * fraction)
  return _can_overpower(avail, target, Combat.DEFENDER_BONUS)
  ```
- An allen 7 Expansions-Call-Sites eingebaut:
  `_execute_early_expansion`, `_execute_rush`, `_execute_fortress`,
  `_execute_economy` (×2), `_execute_bomber`, `_execute_balanced_mid`

**Effekt:** KI greift neutrale Systeme nur an, wenn sie die Verteidigung
(inklusive 1,5× Bonus) mit hoher Wahrscheinlichkeit überwältigen kann.
Keine sinnlosen Angriffsversuche mehr gegen stark besetzte Neutralziele.

---

#### K3 — Gestaffelter koordinierter Angriff (rundenübergreifend)

**Problem:** `_add_coordinated_attack` schickte alle beteiligten Systeme in derselben
Runde los, unabhängig von ihrer Entfernung zum Ziel. Weit entfernte Systeme kamen
viele Runden nach näheren an — der koordinierte Effekt war illlusorisch.

**Lösung:**
- `execute_turn` erhält neuen Parameter `p_current_turn: int = 0`
- `ai_state["scheduled_attacks"]`: persistiertes Array von
  `{source_id, target_id, fighters, bombers, departure_turn}` über Runden hinweg
- `_add_coordinated_attack` berechnet in zwei Pässen:
  1. **Pass 1**: maximale Travel-Time `max_tt` über alle Beiträger ermitteln
  2. **Pass 2**: Systeme mit `tt < max_tt` bekommen `departure_turn = current_turn + (max_tt - tt)`;
     sofortige Abfahrten landen in `fleet_orders`, verzögerte in `scheduled_attacks`
- In `execute_turn`: fällige scheduled attacks werden mit `fleet_orders` zusammengeführt;
  abgelaufene (Ziel bereits besetzt o.ä.) werden verworfen
- `_has_fleet_targeting_from` prüft auch `state["new_ai_state"]["scheduled_attacks"]`,
  damit kein System doppelt committed wird

**Effekt:** Alle Teilflotten eines koordinierten Angriffs kommen **gleichzeitig** beim
Ziel an, unabhängig von der Startdistanz. Der kombinierte Aufprall ist deutlich stärker
als gestückelte Einzelangriffe.

---

### Gruppe L — Stationsintegration (Phase 15)

Schließt die verbleibenden Lücken in der KI-Stationslogik.

---

#### L1 — System↔Station Schildlinie

**Problem:** `_find_fortress_shield_partner` paart nur Systeme mit Systemen.
Operative Stationen mit ≥2 Batterien könnten als gemischte Schildendpunkte
dienen (SL-36a ist implementiert), werden von der KI aber nie berücksichtigt.
Gut platzierte Außenposten bleiben ohne Schildanbindung.

**Lösung:** Neuer Fallback-Pass in `_find_fortress_shield_partner` nach den
System-System-Pässen:
- Kandidaten-Systeme mit eigenen operativen Stationen mit ≥2 Batterien paaren
- Prüfung: nicht aktivierend, Schildlinien-Limit, Distanz, keine Duplikate
- Gibt `{"source": system_id, "station_target": station_id}` zurück
- `_execute_fortress` erzeugt `{"system_id": ..., "shield_partner_station": ...}`
  in `production_changes`
- `main.gd` und `game_session.gd` wenden dies via
  `_try_activate_shield_mixed_system_to_station` bzw. inline-Aktivierung an

**Effekt:** FORTRESS verknüpft Außenposten in das Schildnetz, schützt Stationen
und erweitert die Schildreichweite in Feindesgebiet.

---

#### L2 — Stationsverteidigung bei Bedrohung

**Problem:** `_add_threat_response` reagiert nur auf Angriffe auf Systeme
(`recently_attacked`). Greift ein Feind eine operative Station an, schickt die
KI keine Verstärkung — die Station kann still verloren gehen.

**Lösung:** Neuer Block am Anfang von `_add_station_orders`:
- Für jede operative eigene Station mit `fighter_count < 5`:
  - Prüfen ob bekanntes Feind-System innerhalb `MAX_SYSTEM_DISTANCE × 1.5`
    mit mehr Fightern als die Station
  - Wenn bedroht: nächstes eigenes System mit Surplus schickt 5 Fighter zur Station

**Effekt:** Bedrohte Stationen werden proaktiv verteidigt. Verhindert stille
Stationsverluste ohne Kampfbericht.

---

#### L3 — Garnison-Verbrauch bei Batteriebau (SS-35-Konsistenz)

**Problem:** Die KI setzt `build_battery`-Aktionen ohne zu prüfen, ob vorhandene
Garnison-Fighter als Material verbraucht werden (SS-35: Garnison wird sofort
beim Batteriebaustart konsumiert). Zwei Folgeprobleme:
1. **Regel-Inkonsistenz:** Die KI-Pfade in `main.gd` und `game_session.gd`
   setzten `building_battery = true` ohne Garnisonsabbau — im Gegensatz zum
   menschlichen UI-Pfad.
2. **Taktischer Fehler:** Start des Batteriebaus an einer bedrohten Station
   würde deren Verteidiger vernichten.

**Lösung:**
- `main.gd` und `game_session.gd` `build_battery`-Handler: Garnison via
  `ships_to_fae` in `battery_material` umrechnen und Garnison auf 0 setzen
- `_add_station_orders` Schritt 5: Batteriebau nur starten, wenn Station
  keine Garnison hat ODER kein bekannter Feind im Umkreis ist

**Effekt:** KI-Batteriebau ist regelkonform und vernichtet keine Verteidiger
an bedrohten Stationen.

---

#### L4 — Verbesserte Stationsbauposition

**Problem:** `_find_station_build_position` testete exakt einen Kandidaten und
gab bei Kollision sofort `Vector2.ZERO` zurück. In dichten Karten (viele nahe
Systeme) findet die Funktion dadurch fast nie eine gültige Position.

**Lösung:** Zwei verschachtelte Schleifen statt eines fixen Kandidaten:
- 5 Winkel: 0°, ±25°, ±50° zur Feindrichtung
- 3 Abstände: 0.8×, 0.6×, 1.0× `MAX_SYSTEM_DISTANCE`
- Erste gültige Position wird zurückgegeben

**Effekt:** KI findet deutlich häufiger gültige Stationsbaupositionen, auch
in dichteren Sternensystemen.

---

### 10.12 Changelog FUT-31 Phase 13 (2026-03-17)

- **J1** Intercept: neue Funktion `_add_intercept_orders`; alle Taktiken außer RUSH;
  wenn `depleted_systems` ≥ 5 Fighter Abgang zeigt, sendet nächste Frontier-System
  mit Surplus 5 Fighter auf Intercept-Punkt (40% vom Feind zu uns); separates
  `intercept_orders`-Feld im AI-Ergebnis; main.gd erstellt Intercept-Flotten daraus
- **J2** Schildring: `_find_fortress_shield_partner` priorisiert jetzt Paare (A, C)
  die über gemeinsamen Nachbarn B einen bestehenden Ring schließen;
  Adjacency-Graph aus eigenen Linien + Aktivierungen; Ring-Closing-Pass vor
  bestehendem Pairing-Algorithmus

### 10.13 Changelog FUT-31 Phase 14 (2026-03-17)

- **K1** RUSH: Feindangriff (`_add_coordinated_attack` auf enemies) jetzt **vor**
  Neutral-Expansion-Schleife in `_execute_rush`; Expansion nutzt nur noch Systeme,
  die nicht für den Feindangriff committed sind
- **K2** `_neutral_is_attackable(sys, target, fraction, garrison)` neu; berechnet
  verfügbare Fighter (`fighter_count - garrison) × fraction`) und prüft via
  `_can_overpower(..., Combat.DEFENDER_BONUS)`; an allen 7 Expansions-Call-Sites
  in allen Taktiken eingebaut
- **K3** Gestaffelter Angriff: `execute_turn`-Signatur um `p_current_turn: int = 0`
  erweitert; `ai_state["scheduled_attacks"]` als persistiertes Array;
  `_add_coordinated_attack` zwei-Pass-Stagger (max_tt bestimmen, dann
  sofort oder scheduled); `_has_fleet_targeting_from` prüft auch scheduled_attacks;
  `main.gd` übergibt `current_turn` als 11. Argument an `execute_turn`

### 10.14 Changelog FUT-31 Phase 15 (2026-03-17)

- **L1** System↔Station Schildlinie: `_find_fortress_shield_partner` neuer
  Fallback-Pass für System+Station-Paare; gibt `{"source", "station_target"}`
  zurück; `_execute_fortress` erzeugt `shield_partner_station` in
  `production_changes`; `main.gd` ruft `_try_activate_shield_mixed_system_to_station`
  auf; `game_session.gd` aktiviert inline (kein `current_player`-Abhängigkeit)
- **L2** Stationsverteidigung: neuer Block am Anfang von `_add_station_orders`;
  operative Stationen mit `fighter_count < 5` und bekanntem Feind im Umkreis
  erhalten Verstärkung (5 Fighter) vom nächsten surplus-System
- **L3** Garnison-Konsistenz (SS-35): `main.gd` und `game_session.gd`
  `build_battery`-Handler konsumieren jetzt Garnison via `ships_to_fae`;
  `_add_station_orders` Schritt 5 überspringt Batteriebau wenn Garnison > 0
  und Feind in Reichweite
- **L4** Stationsbauposition: `_find_station_build_position` testet jetzt
  5 Winkel × 3 Abstände statt eines fixen Kandidaten; gibt erste gültige
  Position zurück statt bei erster Kollision aufzugeben

---

## 10. Mechanismustabelle und Iststand-Analyse (v0.9.2)

### 10.1 Vollständige Mechanismustabelle

Alle implementierten Mechanismen je Taktik. ✅ = implementiert, ❌ = nicht vorhanden, ⚠️ = teilweise/eingeschränkt.

#### Produktion

| Mechanismus | RUSH | FORTRESS | ECONOMY | BAL-MID | BAL-LATE |
|-------------|------|----------|---------|---------|----------|
| 100 % Fighter | ✅ (immer) | ❌ | ✅ (attack mode) | ❌ | ❌ |
| Upgrade bis MAX | ❌ | ✅ (interior) | ✅ (build mode) | ✅ (stockpile-gated) | ✅ (interior) |
| Batterie (Frontier) | ⚠️ H4: 1 Bat wenn dom ≥ 1,2 | ✅ MAX_BAT (enemy-front) | ⚠️ H4: 1 Bat wenn dom ≥ 1,2 | ✅ max 2 (enemy-front) | ✅ max 2 (enemy-front) |
| Batterie (Interior) | ❌ | ✅ min 2 | ❌ | ❌ | ❌ |
| Bomber-Produktion | ❌ | ✅ G1: wenn ≥2 Shields + 4:1 | ❌ | ❌ | ✅ wenn 2:1 F/B-Ratio |
| Bomber Batch-Timing | ❌ | ❌ | ❌ | ❌ | ✅ min 2 Runden |
| Bomber Hysterese (2,5×) | ❌ | ❌ | ❌ | ❌ | ✅ |
| Shield-Aktivierung | ❌ | ✅ `_find_fortress_shield_partner` | ❌ | ❌ | ❌ |

#### Flottenbewegung — Offensive

| Mechanismus | RUSH | FORTRESS | ECONOMY | BAL-MID | BAL-LATE |
|-------------|------|----------|---------|---------|----------|
| Neutral Expansion (Priority) | ✅ Gar 2, Fr 0,8 | ✅ Gar 4, Fr 0,6 | ✅ Gar 4–6, Fr 0,6 | ✅ Gar 4, Fr 0,7 | ⚠️ Mop-up |
| Safe-Corridor-Expansion (K1) | ❌ | ✅ | ✅ | ✅ | ❌ |
| Koordinierter Angriff | ✅ Gar 2, Fr 0,75 | ✅ E3 Gar 10, Fr 0,5 | ✅ Gar 4, Fr 0,7 | ✅ E4 Gar 4–12, Fr 0,6–0,75 | ✅ Gar 4–12, Fr 0,6–0,75 |
| Nemesis-Priorisierung | ✅ | ❌ | ✅ | ❌ | ✅ |
| Schwächster-Feind-Fokus | ✅ | ❌ | ✅ | ❌ | ✅ |
| Persistentes Angriffsziel | ✅ | ✅ | ✅ | ✅ | ✅ |
| Opportunistische Nebenangriffe (B3) | ✅ | ❌ | ✅ | ✅ | ✅ |
| Buildup Mode (B2) | ✅ (via coord) | ✅ (via coord) | ✅ | ✅ | ✅ |
| Per-System Feindangriff (Fallback) | ❌ | ✅ (nach coord) | ❌ | ✅ (nach coord) | ⚠️ Mop-up |
| Staggered Attack (Ankunfts-Sync) | ✅ | ✅ | ✅ | ✅ | ✅ |
| Bomber im Angriff | ❌ | ❌ | ❌ | ❌ | ✅ Fr 0,8 (Mop-up) |
| Rush-Dominanz-Wechsel zu Balanced | ✅ (> 60 %) | ❌ | ❌ | ❌ | ❌ |

#### Flottenbewegung — Defensiv

| Mechanismus | RUSH | FORTRESS | ECONOMY | BAL-MID | BAL-LATE |
|-------------|------|----------|---------|---------|----------|
| Threat Response | ⚠️ E2: nur wenn recently_attacked, Gar 2 | ✅ E1 Gar 10 | ✅ Gar 4 | ✅ V4/V5 Gar 4–12 dyn. | ✅ V4 Gar 4–12 dyn. |
| Counter-Attack (C1) | ❌ | ❌ | ✅ (build mode) | ✅ | ✅ |
| Interior Forwarding | ✅ Gar 2 | ✅ Gar 6–10 | ✅ Gar 4–6 | ✅ Gar 5 | ✅ Gar 6 |
| Rebel Reconquest (H3) | ✅ (global) | ✅ (global) | ✅ (global) | ✅ (global) | ✅ (global) |
| Reconquest Lost Systems (V3) | ❌ | ❌ | ❌ | ✅ | ❌ |
| C4 Worn-Down Target | ❌ | ❌ | ❌ | ✅ | ❌ |
| Defensive Mode Override | ✅ → Fortress | ❌ (ausgenommen) | ✅ → Fortress | ❌ (ausgenommen) | ❌ (ausgenommen) |
| Consolidation Mode | ✅ Gar 10, 2:1 | ❌ (ausgenommen) | ✅ Gar 8, 2:1 | ❌ (ausgenommen) | ❌ (ausgenommen) |
| Offensive Window (C2, 5 Runden) | ❌ | ❌ | ❌ | ✅ | ✅ |

#### Intelligenz / Zustand

| Mechanismus | RUSH | FORTRESS | ECONOMY | BAL-MID | BAL-LATE |
|-------------|------|----------|---------|---------|----------|
| FoW-Delta (depleted_systems) | ✅ | ✅ | ✅ | ✅ | ✅ |
| Buildup Warnings (B1) | ✅ (in threat resp.) | ✅ | ✅ | ✅ | ✅ |
| Nemesis Tracking | ✅ | ❌ | ✅ | ❌ | ✅ |
| Adaptive Force Ratio (combat feedback) | ✅ (in coord) | ✅ (in coord) | ✅ (in coord) | ✅ (in coord) | ✅ (in coord) |
| Failed Attack Memory (A2) | ✅ (in coord) | ✅ (in coord) | ✅ (in coord) | ✅ | ✅ |
| Damaged System Bonus (A1) | ✅ (in coord) | ✅ (in coord) | ✅ (in coord) | ✅ (in coord) | ✅ (in coord) |
| Reconnaissance (Scouting) | ✅ | ✅ | ✅ (nur build) | ❌ | ✅ |
| Contested System Penalty (C2) | ✅ (in expansion) | ✅ (in expansion) | ✅ (in expansion) | ✅ | ✅ |
| Dominanz-Erkennung (H1/H2) | ✅ H4 | ✅ H2 in coord | ✅ H4 | ❌ | ❌ |
| Shield-Awareness (Pfadkosten) | ✅ (in expansion) | ✅ | ✅ (in expansion) | ✅ | ✅ |
| Enemy Ring Penalty (I3) | ✅ (in coord) | ✅ (in coord) | ✅ (in coord) | ✅ | ✅ |

#### Stationslogik (alle Taktiken gleich)

| Mechanismus | Alle |
|-------------|------|
| Material zu eigenen Stationen im Bau | ✅ |
| Eigene Stationen mit niedriger Garnison verstärken (L2) | ✅ |
| Feindstationen angreifen | ✅ |
| Neue Station bauen (FORTRESS, ECONOMY, BALANCED) | ✅ |
| Stationsbatterien (nur FORTRESS) | ✅ |

---

### 10.2 Abgleich mit AI-DESIGN.md (Abschnitt 3)

Abweichungen zwischen Dokumentation (Abschnitt 3) und tatsächlicher Implementierung:

| Punkt | Dokumentation (Abschnitt 3) | Implementierung |
|-------|----------------------------|-----------------|
| FORTRESS Threat Response | „Nicht implementiert (Lücke)" | **Implementiert**: `_add_threat_response(state, fleet_orders, 10)` in `_execute_fortress` |
| FORTRESS Koordinierter Angriff | „fehlt komplett" | **Implementiert**: E3 `_add_coordinated_attack` mit Gar 10, Fr 0,5 |
| BALANCED mid Koordinierter Angriff | „keinen koordinierten Angriff" | **Implementiert**: E4 seit FUT-33 |
| BALANCED mid Garrison | „8, Fraktion 0,5" | Dynamisch: 4–12 je nach offensive_window/under_attack |
| ECONOMY Threat Response | „Nicht implementiert" | **Implementiert** (build mode UND attack mode) |
| BALANCED late Bomber | „Garrison 6, Fraktion 0,6 F + 0,8 B" | Coord-Angriff: Fr 0,0 B; Mop-up: Fr 0,8 B — inkonsistent |
| BALANCED late Interior Forwarding | „Garrison 6" | Garrison 6 ✅ |
| Garrison Tabelle | „ECONOMY/BOMBER/BALANCED = 6" | ECONOMY attack: 4; BAL-MID: 4–12 dyn.; BAL-LATE: 4–12 dyn. |

---

### 10.3 Iststand-Analyse (Simulation v0.9.2)

**Simulationsergebnisse** (100 Spiele, seed 42, medium map, 4 Spieler):

| Taktik | Siege | Eliminiert | Timeout | Net Combat (Sys/Spiel) |
|--------|-------|------------|---------|------------------------|
| Fortress | 23 % | ~ | 38 % | positiv |
| Rush | 19 % | ~ | 38 % | ~ |
| Economy | 12 % | ~ | 38 % | ~ |
| **Balanced** | **8 %** | **70 %** | **38 %** | **−5,0** (31,2 gewonnen / 36,1 verloren) |

Phasenverteilung Balanced (nach Konsolidierungs-Fix):
- balanced_mid: 84 %, balanced_late: 9 %, early: 7 %, consolidation: 0 %

#### Diagnose je Taktik

**FORTRESS (23 % — Bester):**
- Stärken: Hohe Überlebensdauer durch Batteries + Shields; koordinierter Angriff mit konservativem Threshold schützt vor Fehlinvestitionen; D6 Push-Mode schaltet bei Überlegenheit in aggressiven Modus.
- Schwächen: Kein Nemesis-Tracking → verteilt Kraft auf alle Feinde statt zu fokussieren. Keine Bomber in Angriffsphase außer G1 (nur 1 System nach 2 eigenen Shields). Angriff mit Garrison 10 und Range 1,5× sehr eingeschränkt.
- Warum führend: Lange Überlebensdauer schlägt frühe Aggressivität in Timeout-reichen Spielen (38 % Timeouts).

**RUSH (19 %):**
- Stärken: Frühe Systemgewinne, Garrison 2 → maximale Truppenmobilisierung. Nemesis-Fokus gut.
- Schwächen: Hohe Eliminierungsrate wenn frühe Expansion scheitert; kein Threat Response außer `recently_attacked`. Kein Scouting nach early expansion.
- Warum hinter Fortress: Snowball-Strategie scheitert wenn Gegner ebenfalls aggressiv expandiert und Balanced/Fortress Konter-attackieren.

**ECONOMY (12 %):**
- Stärken: Stabiler Wirtschaftsaufbau, gute Produktionsbasis.
- Schwächen: attack_mode wird durch `econ_ready` (≥3 Sys ODER avg_prod ≥ 3) zu früh ausgelöst → Economy kämpft bevor Wirtschaftsvorteil wirklich etabliert ist. Kein Threat Response in attack_mode → Frontier-Systeme ungeschützt.
- Warum schwach: Trigger `econ_ready` macht aus Economy faktisch eine schlechtere Rush-Taktik ohne deren Garrison-Aggressivität.

**BALANCED (8 % — Schlechtester):**

Kernproblem: **Over-aggressive nach Konsolidierungs-Entfernung.**

Balanced sendet 207 Flotten/Spiel zu Feinden (vs. 92 vor dem Fix). Das führt zu:
- Net −5,0 Systeme/Spiel aus Kampf: gewinnt 31,2, verliert 36,1 Systeme.
- 70 % Eliminierungsrate (war 42 % mit Konsolidierung, aber da 0 % Fortschritt durch Horten).
- T100: 29 Fighter/System (gut, war 80 beim Horten), aber zu viele werden in losing fights verschwendet.

**Konkrete Ursachen der Over-Aggressivität (v0.9.2):**
1. **E4 Coordinated Attack mit coord_threshold = 2.0 → wurde zu leicht ausgelöst.** Offensive Window (5 Runden Ruhe) senkte auf 1,5×, aber Balanced ist selten 5 Runden ohne Angriff → in der Praxis lief es meist bei 2,0. Das Problem: combined force aus ALLEN Systemen wird gemessen, aber jedes System sendet nur fraction 0,75. Wenn 5 Systeme zusammen 50 Fighter haben (> 2× Ziel), schicken sie je 7–9 — zu wenig.
2. **Per-System Fallback (>10 Fighter, threshold 1,2–1,5) nach coord attack:** Systeme die sich nicht am coord-Angriff beteiligen, griffen dann mit nur 1,2× eigener Stärke an → viele kleine, verlusthafte Einzelangriffe.
3. **Neutral expansion BEFORE coord attack:** Gut (verhindert dass Neutr-Expansion Truppen verbraucht), aber führte dazu dass noch mehr Systeme Einzelangriffe starteten.
4. **Garrison 4 im Angriffsmodus:** Zu niedrig → Systeme wurden nach Entsendung leicht rückerobert.

**Verbesserungen implementiert (commit 1ccb704 + 99a93a9):**
- [x] coord_threshold von 2,0 auf 2,5 angehoben (offensive_window: 2,0 statt 1,5).
- [x] Per-System Fallback-Threshold von 1,2/1,5 auf 1,5/2,0 angehoben.
- [x] Garrison im Angriff von 4 auf 6 erhöht.
- [x] Scouting in BAL-MID aktiviert.
- [x] K1 Safe-Corridor-Expansion: Neutral-Expansion bevorzugt sichere Korridore weg von bekannten Feinden (alle Taktiken außer Rush).
- [ ] Fraction coord-attack von 0,75 auf 0,65 senken — zurückgestellt, Buildup-Mode puffert bereits.

