# AI Design — Weltraumschlacht

`scripts/ai_controller.gd` — vollständig statisch, kein Zustand zwischen Runden.

Stand: v0.9.3 (2026-03-31)

---

## 1. Architektur

### Einstiegspunkt

```
AiController.execute_turn(player_id, tactic, p_systems, fleets,
                           p_system_memory, p_shield_lines,
                           p_shield_activations, p_stations,
                           p_ai_state, p_combat_reports, p_current_turn,
                           p_alliances, p_negotiations, p_players_info)
  → { production_changes, fleet_orders, station_actions,
      patrol_orders, intercept_orders, ai_state, diplomacy_actions }
```

`p_alliances`, `p_negotiations`, `p_players_info` sind optional (default `[]`). Werden von `_execute_ai_turn()` (SP/Hotseat) und `_apply_ai_orders()` (MP) befüllt. `diplomacy_actions` enthält diplomatische Aktionen dieser Runde (siehe Abschnitt 8).

### Phasenentscheidung

```
execute_turn()
  ├─ _should_early_expand()?   → _execute_early_expansion()     (alle Taktiken)
  ├─ defensive_mode?           → _execute_fortress()            (RUSH, ECONOMY)
  ├─ consolidation_mode?       → _execute_consolidation()       (RUSH, ECONOMY)
  ├─ RUSH                      → _execute_rush()
  ├─ FORTRESS                  → _execute_fortress()
  ├─ ECONOMY                   → _execute_economy()
  └─ BALANCED                  → _execute_balanced_mid()        (neutrals > 0)
                                  _execute_balanced_late()       (keine Neutralen)

  Nach allen Taktiken (immer):
  ├─ _add_rebel_reconquest_orders()   höchste Priorität
  ├─ _add_station_orders()            identisch für alle
  ├─ _add_gift_fleet_orders()         Flottengeschenke an Verbündete (D1)
  └─ _compute_diplomacy_actions()     diplomacy_actions befüllen (AL-59–AL-68)
```

---

## 2. State-Dictionary

### 2.1 Eingabe-State (`_build_state`)

| Schlüssel | Typ | Inhalt |
|-----------|-----|--------|
| `player_id` | int | Eigene Spieler-ID |
| `tactic` | int | Aktuelle Taktik (Enum) |
| `owned_systems` | Array | `StarSystem`-Objekte dieses Spielers |
| `known_systems` | Array | Bekannte Fremdsysteme aus FoW-Speicher (Dicts) |
| `my_fleets` | Array | Eigene Flotten in Bewegung |
| `all_systems` | Array | Alle `StarSystem`-Objekte (FoW-gefiltert) |
| `own_stations` | Array | Eigene Stationen |
| `enemy_stations` | Array | Entdeckte feindliche Stationen |
| `shield_lines` | Array | Aktive Schildlinien |
| `shield_activations` | Array | Schildlinien in Aktivierung |
| `alliances` | Array | Alle Bündnisse (roh, inkl. dissolved) |
| `negotiations` | Array | Offene Bündnisverhandlungen (roh, mit `negotiation_id`) |
| `players_info` | Array | `Player`-Objekte (indiziert nach player_id); für Eliminiert-Check |

**FoW-Prinzip:** Keine Informationen über feindliche Flotten, keine Produktionsmodi fremder Systeme. `fighter_count` in `known_systems` kann `"?"` (unbekannt) oder `int` (bekannt) sein; alle KI-Entscheidungen prüfen mit `is int` vor Nutzung. Exakte Zahlen entstehen durch Patrol-Innenzone (EF-17a) oder nach Kampf.

### 2.2 Persistenter AI-State (Runden-Gedächtnis)

| Feld | Typ | Beschreibung | TTL |
|------|-----|-------------|-----|
| `attack_target_id` | int | Aktuelles Angriffsziel (−1 = keins) | 5 Runden |
| `attack_target_age` | int | Runden auf aktuellem Ziel | — |
| `expansion_stall_turns` | int | Runden ohne Systemgewinn (S1-Druck) | — |
| `owned_count_last` | int | Systemanzahl Vorrunde | — |
| `stalemate_scale` | float | `maxf(0.5, 1.0 − max(0, stall−10)/40.0)` | — |
| `prev_system_memory` | Dict | FoW-Snapshot Vorrunde (Delta-Erkennung) | — |
| `depleted_systems` | Dict | Systeme die gerade eine Flotte entsandt haben | 2 Runden |
| `damaged_systems` | Dict | Von uns beschädigte Systeme (Score ×1,5, Ratio −0,3) | 3 Runden |
| `failed_attacks` | Dict | Fehlgeschlagene Angriffe (werden übersprungen) | 3 Runden |
| `recently_attacked` | Dict | Kürzlich angegriffene eigene Systeme (Mindestbedrohung 1,5×) | 2 Runden |
| `reconquest_targets` | Dict | Verlorene eigene Systeme (Score ×2,0, Ratio −0,2) | 5 Runden |
| `buildup_warnings` | Dict | Feindliche Systeme mit +>10 Fightern/Runde | — |
| `buildup_mode` | bool | Kräfte sammeln vor Großangriff | — |
| `buildup_target_id` | int | Ziel im Buildup-Modus | — |
| `buildup_since` | int | Runden im Buildup; nach 3: Pflichtangriff (Ratio −0,4) | — |
| `force_ratio_modifier` | float | Adaptiv: +0,2 bei ≥3/5 Niederlagen, −0,1 bei ≥4/5 Siegen | — |
| `force_ratio_history` | Array | Letzte 5 Kampfergebnisse | — |
| `nemesis_id` | int | Spieler mit >2 Angriffen auf uns (Primärangriffsziel) | — |
| `attacker_history` | Dict | Angriffsanzahl pro Gegner | — |
| `turns_without_attack` | int | Runden ohne eingehenden Angriff (BALANCED: offensive_window) | — |
| `defensive_mode` | bool | ≥2 Spieler greifen gleichzeitig an → Fortress-Fallback | — |
| `bomber_mode_rounds` | int | Runden im BOMBERS-Modus (min. 2 vor Wechsel) | — |
| `contested_systems` | Dict | Besitzerwechsel-Zähler (Score-Malus −70%) | — |
| `cumulative_prod_damage` | Dict | Kumulierter Bomber-Produktionsschaden (Score +50%) | — |
| `bomber_strike_target_id` | int | Ziel des laufenden Bomber-Strike (−1 = keiner) | bis Follow-up |
| `bomber_strike_sent_turn` | int | Runde, in der der Strike gestartet wurde | bis Follow-up |
| `alliance_cooldowns` | Dict | `{partner_id: erste_erlaubte_runde}` — Abkühlphase nach Kündigung | — |

---

## 3. Gemeinsame Hilfsfunktionen

### 3.1 Zielauswahl

| Funktion | Beschreibung |
|----------|-------------|
| `_find_best_expansion_target` | Score `production_rate × 100 / distance`; Penalty bis −60% für Richtung mit bekanntem Feind (K1, nicht RUSH); Malus bis −70% für umkämpfte Systeme (C2) |
| `_find_nearest_untargeted` | Nächstes System ohne gesendete Flotte |
| `_find_nearest_untargeted_shield_aware` | Wie oben + Schildlinien-Malus (`dist × shield_cost`) |
| `_weakest_enemy_player` | Spieler-ID mit niedrigster `_estimate_strength`-Summe |

**Zielauswahl-Logik:** `_find_best_expansion_target` bewertet alle neutralen/feindlichen Systeme nach Produktionswert pro Distanzeinheit. Systeme in Richtung bekannter Feinde werden mit bis zu −60% bestraft, damit Expansion in sichere Sektoren priorisiert wird. Umkämpfte Systeme (mehrfacher Besitzerwechsel) erhalten einen −70%-Malus, da sie wahrscheinlich wieder verloren gehen.

### 3.2 Kraftschätzung

```
_estimate_strength(known_dict):
  fighters  (oder production_rate × 3 wenn unbekannt)
  + bombers × 1.5
  + batteries × BATTERY_DAMAGE_PER_ROUND  (oder 6.0 wenn nur "has_batteries")

_can_overpower(available, target, ratio):
  available >= _estimate_strength(target) × ratio

_can_overpower_adj(available, target, ratio, failed_attacks):
  wie _can_overpower; überspringt Ziele in failed_attacks
```

**FoW-Umgang:** Da fremde Systeme unter dem Fog of War stehen, werden fehlende Werte durch Schätzungen ersetzt: unbekannte Fighter → `production_rate × 3` (drei Runden Produktion). Batterien ohne genaue Zahl werden mit 6,0 Schaden/Runde geschätzt. Die `force_ratio_modifier`-Anpassung aus dem persistenten AI-State verändert die benötigte Ratio adaptiv: Wiederholte Niederlagen erhöhen sie (+0,2), wiederholte Siege senken sie (−0,1).

### 3.3 Truppenflussfunktionen

#### `_add_threat_response(garrison, prod_scale)`

Verteidigungs-Dispatcher: Berechnet für jedes Frontier-System den Bedrohungswert und sendet Verstärkungen von Nicht-Frontier-Systemen.

- **Threat-Ratio:** `feind_stärke / eigene_fighter`. Aktion ab Ratio >1,0.
- **Depleted-Erkennung:** Wenn ein bekanntes Feindssystem in letzter Runde eine große Flotte entsendet hat (`depleted`-State), wird `departed × 0,7` als Bedrohung des Ziels dieser Flotte gewertet (pre-emptive defense).
- **`recently_attacked`:** Systeme die kürzlich angegriffen wurden, erhalten Mindest-Ratio 1,5 — sie bekommen mehr Verstärkung als ihre aktuelle Bedrohungslage erfordern würde.
- **`buildup_warnings`:** Feindliche Systeme mit starkem Fighter-Wachstum erhöhen die geschätzte Bedrohung um `+0,5 × Wachstumsrate`.
- **Quelle:** Nur Systeme mit `fighter_count > garrison` können Verstärkungen senden. Quelle-Systeme in `recently_attacked` werden übersprungen (sie brauchen ihre Fighter selbst).

#### `_add_interior_forwarding(garrison, prod_scale)`

Leitet Kräfte aus dem Hinterland zur nächsten Frontlinie weiter.

- **Überschuss-Logik:** Ein Hinterlandsystem sendet, wenn `fighter_count > garrison + production_rate`. Der gesendete Anteil beträgt 60% des Überschusses.
- **Ziel:** Das nächste eigene Frontier-System (nicht das feindliche System selbst).
- **`defensive_mode`:** Wenn ≥2 Feinde gleichzeitig angreifen, wird `garrison +3` gesetzt — Hinterland wird defensiver.
- **Ausnahme:** Systeme in `recently_attacked` werden als Quelle übersprungen, da sie möglicherweise selbst Verstärkung benötigen.

#### `_add_coordinated_attack(garrison, fraction, max_range_mult)`

Wählt das beste Angriffsziel und koordiniert alle Systeme in Reichweite für einen simultanen Angriff.

- **Zielwahl-Score:** `production_rate / estimated_strength`. Modifikatoren:
  - Persistentes Ziel aus Vorperiode: bevorzugt (Kontinuität)
  - Beschädigte Systeme (`damaged`): Score ×1,5
  - Rückeroberungsziele (`reconquest_targets`): Score ×2,0
  - Systeme des dominantesten Feindes: ×1,3
  - Ringsysteme (nahe mehrerer eigener Systeme): ×0,7 Malus (zu exponiert)
- **`required_ratio`:** Standardmäßig 1,5. Abzüge: −0,3 wenn Ziel `damaged`, −0,2 wenn `reconquest_target`. Bei depletiertem Quellsystem: Ratio 1,0.
- **Buildup-Modus (B2):** Wenn Kraft 70–100% des Ziels beträgt, wechselt die KI in `buildup_mode` und sammelt Kräfte. Nach 3 Runden Buildup erfolgt Pflichtangriff mit Ratio −0,4.
- **Staggered Departure (K3):** Systeme mit längerer Flugreise starten früher, damit alle gleichzeitig ankommen.
- **Reichweite:** `max_range_mult` filtert Systeme nach maximaler Distanz zum Ziel.

#### `_add_counter_attack_orders(garrison)`

Sofort-Reaktion auf feindlichen Angriff: Greift depleted Feindssysteme an, die gerade ihre Flotte entsandt haben.

- **Bedingung:** Nur aktiv wenn `recently_attacked` (eigene Systeme wurden angegriffen).
- **Ratio:** 1,0 (niedrig) — der Konter ist opportunistisch, nicht kraftvoll.
- **Logik:** Wenn ein Feind uns angreift und dabei sein Heimsystem entblößt, schlagen wir sofort zurück.

#### `_add_opportunistic_attacks(main_owner, garrison)`

Sekundärfront-Angriff: Grenzsysteme mit deutlicher Überlegenheit greifen den Sekundärfeind an.

- **Bedingung:** `fighter_count ≥ 2 × estimated_strength` des Sekundärfeindes.
- **Zweck:** Verhindert, dass alle Kräfte nur auf ein Ziel konzentriert werden. Ermöglicht Expansion an ruhigeren Fronten.
- **`main_owner`:** Der Primärfeind wird aus der Opportunismus-Prüfung ausgeschlossen — diese Angriffe richten sich nur gegen andere Gegner.

#### `_add_scouting_orders()`

Sendet einen einzelnen Fighter in unbekannte Regionen zur FoW-Aufklärung.

- **Quelle:** Hinterlandsystem mit Überschuss.
- **Duplikat-Check:** Wenn bereits eine Flotte in Richtung der unbekannten Region unterwegs ist, wird kein zweiter Scout entsendet.

#### `_find_battery_rich_target(enemies)`

Findet das feindliche System mit den meisten Batterien als Ziel für einen Bomber-Strike.

- **Bedingung:** Batterien ≥ `BOMBER_STRIKE_MIN_TARGET_BATTERIES` (3).
- **Rückgabe:** Bekanntes System-Dict oder leeres Dict, wenn kein Ziel.

#### `_add_bomber_strike(target_id, escort_min)`

Sendet alle Bomber aus dem nächsten geeigneten System zusammen mit einer skalierten Fighter-Eskorte.

- **Eskorte:** `ceil(target_bat × BATTERY_DAMAGE_PER_ROUND)` Fighter — groß genug, um den gesamten Batterie-Ersttreffer zu absorbieren, damit die Bomber unversehrt in den Nahkampf eintreten.
- **Mindest-Garrison:** Quelle muss nach der Entsendung mindestens `max(escort_min, 8)` Fighter behalten — verhindert, dass das Heimsystem nach dem Strike schutzlos ist.
- **Rückgabe:** `true` wenn eine Order hinzugefügt wurde, sonst `false`.

#### `_add_rebel_reconquest_orders()`

Höchste Priorität — wird nach jeder Taktik ausgeführt und überschreibt andere Orders.

- **Bedingung:** Eigene Systeme im Rebellion-Zustand.
- **Logik:** Schickt ausreichend Fighter zur Rückeroberung (Ratio 1,2). Rebellion-Systeme bekämpfen Invasoren mit Rebellion-Bonus 1,0 statt normal 1,5.

### 3.4 Frontier-Erkennung

| Funktion | Beschreibung |
|----------|-------------|
| `_is_frontier(sys)` | Irgendein Nicht-eigenes System innerhalb `MAX_SYSTEM_DISTANCE` |
| `_is_enemy_frontier(sys)` | Feindliches (nicht neutrales) System innerhalb `MAX_SYSTEM_DISTANCE` |

**Verwendung:** Frontier-Systeme sind Angriffs- und Verteidigungsprioritäten. Nicht-Frontier-Systeme dienen als Quellen für Interior Forwarding und Scouting. Die Unterscheidung zwischen "frontier" (auch Neutrale) und "enemy_frontier" (nur Feinde) steuert Produktionsentscheidungen — Batterien werden nur an enemy_frontier gebaut.

### 3.5 Übergreifende Mechaniken

#### S1 — Stalemate-Druck (`stalemate_scale`)

Verhindert, dass die KI in einem Patt einfriert, wenn die Expansion stagniert.

```
stalemate_scale = maxf(0.5, 1.0 − max(0, expansion_stall_turns − 10) / 40.0)
```

- `expansion_stall_turns` zählt Runden ohne Systemgewinn.
- Ab Runde 10 ohne Gewinn sinkt `stalemate_scale` von 1,0 auf 0,5 (über 40 Runden).
- Niedrigeres `stalemate_scale` bedeutet niedrigere Angriffsschwellen → die KI greift mit weniger Kraftvorteil an.
- Verhindert ewige Verteidigung bei ausgeglichener Frontlage.

#### offensive_window (BALANCED)

Schaltet aggressivere Angriffsschwellen frei nach einer Phase ohne Bedrohung.

- **Bedingung:** `turns_without_attack ≥ 5` (5 Runden ohne eingehenden Feindangriff).
- **Effekt:** Koordinierter Angriffs-Threshold sinkt von 2,2 auf 1,8 × `_s_scale`; Per-System-Threshold von 1,7 auf 1,3 × `_s_scale`.
- **`threat_garrison`:** Im `offensive_window` auf 4 gesenkt (sonst 5), damit mehr Fighter für Angriffe verfügbar sind.
- **Logik:** Wenn niemand angreift, ist es sicher, aggressiver zu expandieren.

#### Nemesis-Targeting

Identifiziert den Feind, der uns am häufigsten angegriffen hat, und priorisiert ihn als Angriffsziel.

- `attacker_history` zählt Angriffe pro Feind.
- Ab >2 Angriffen: `nemesis_id` gesetzt → `_add_coordinated_attack` bevorzugt diesen Spieler als Ziel.
- **Zweck:** Verhindert, dass die KI immer den Schwächsten angreift und dabei den aggressivsten Feind ignoriert.

#### Buildup-Modus (B2)

Sammelt Kräfte für einen kraftvollen Einzelangriff statt sofortiger schwacher Angriffe.

- Aktiviert wenn: `available_fighters ≥ 0,7 × required_fighters` aber noch nicht 1,5×.
- Nach 3 Runden: Pflichtangriff mit `required_ratio − 0,4` (greift auch mit Unterzahl an).
- **Zweck:** Verhindert, dass die KI in kleinen Wellen angreift, die einzeln besiegt werden.

#### Adaptive Force Ratio

Die KI lernt aus Kampfergebnissen und passt ihre Risikobereitschaft an.

- `force_ratio_history`: letzte 5 Kämpfe (Sieg/Niederlage).
- ≥3/5 Niederlagen: `force_ratio_modifier += 0,2` → vorsichtiger.
- ≥4/5 Siege: `force_ratio_modifier -= 0,1` → aggressiver.
- Der Modifier wird auf alle `required_ratio`-Berechnungen addiert.

---

## 4. Taktiken

### 4.1 Early Expansion (alle Taktiken)

**Bedingung:** Neutrale sichtbar UND noch kein Feindkontakt.

Vor dem ersten Feindkontakt verhalten sich alle Taktiken identisch: maximale Expansion mit minimaler Garrison. Sobald ein Feind entdeckt wird, wechselt jede Taktik sofort in ihre spezifische Logik. Die einheitliche Startphase sorgt dafür, dass kein Spieler durch seine Taktikwahl in der Expansion benachteiligt wird.

| Aspekt | Wert |
|--------|------|
| Produktion | 100% Fighter |
| Garrison | 4 |
| Fraktion | 0,60 |
| Zielwahl | `_find_best_expansion_target` (Score: `prod × 100 / dist`) |
| Schwelle | `fighter_count > 4` |

---

### 4.2 RUSH

**Philosophie:** Maximale Aggressivität, frühe Elimination des schwächsten Gegners. Wechselt zu Consolidation bei >60% Dominanz.

RUSH produziert ausschließlich Fighter und greift mit niedriger Garrison an — das Ziel ist, den schwächsten Feind zu eliminieren, bevor andere Taktiken ihre Produktionsbasis aufgebaut haben. Die niedrige Expansion-Garrison (4) akzeptiert bewusst schwache Außenposten, da Geschwindigkeit wichtiger ist als Stärke. Batterie-Bau ist auf 1 pro System begrenzt und nur bei eigener Dominanz erlaubt, damit Ressourcen nicht von Fighter-Produktion abgezogen werden.

**Defensive Fallbacks:**
- `defensive_mode` (≥2 gleichzeitige Angreifer): Wechselt in `_execute_fortress()` statt RUSH.
- `consolidation_mode` (>60% Dominanz): Sichert Gebiete, reduziert Überdehnung.

#### Produktion

| Zustand | Modus |
|---------|-------|
| Standard | 100% Fighter |
| `own_dominance ≥ 1.2` und System ohne Batterie | 1 Battery (H4, dann Fighter) |

#### Flottenbewegung

| Schritt | Funktion | Garrison | Fraktion | Schwelle | Ziel |
|---------|----------|----------|----------|----------|------|
| 1. Koordinierter Angriff | `_add_coordinated_attack` | 2 | 0,75 | intern 1,5× | Nemesis → Schwächster |
| 2. Opportunismus | `_add_opportunistic_attacks` | 2 | — | 2× Überstärke | Sekundärfront |
| 3. Neutral-Expansion | `_build_fleet_order` | **4** | 0,75 | `fighter_count > 6` | `_find_best_expansion_target` |
| 4. Threat Response | `_add_threat_response` | 2 | — | nur wenn `recently_attacked` | Frontier |
| 5. Interior Forwarding | `_add_interior_forwarding` | 2 | 0,60 | — | Frontier |
| 6. Scouting | `_add_scouting_orders` | — | — | — | Unbekannte Region |

---

### 4.3 FORTRESS

**Philosophie:** Schildlinien aufbauen, dann kraftvoller Gegenstoß. S1-Stalemate-Druck erzwingt Angriff bei Stagnation.

FORTRESS priorisiert Batterien an Feind-Frontlinien (max. 4 pro System), um Schildlinien zu aktivieren. Schildlinien geben Attrition-Boni und Blockade-Effekte, die FORTRESS im Verteidigungskampf stärker machen als reine Fighter-Zahl suggeriert. Das Hinterland upgradet Produktionssysteme auf MAX, um später eine starke Fighter-Produktion zu haben.

**Garrison-Split:** Defense-Garrison (10–12) bleibt hoch für Threat Response — FORTRESS gibt keine Systeme kampflos auf. Attack-Garrison (6–10) sinkt unter S1-Druck, damit FORTRESS bei Stagnation trotzdem angreift. Ohne diesen Split würde FORTRESS endlos warten bis zur perfekten Situation.

**D5-Offensiv-Trigger:** Sobald ≥2 eigene Schildlinien aktiv sind, senkt FORTRESS die Angriffsschwelle zusätzlich — die Schildlinien geben genug Verteidigungsvorteil, um offensiver agieren zu können.

**G1 — Bomber-Produktion:** Sobald ≥5 Systeme vorhanden sind und Fighter-Überschuss >12× Systemzahl besteht, wird ein Hinterland-MAX-Prod-System auf BOMBERS umgestellt (Ziel: Bomber-Anteil <50% der Fighter). Nur ein System gleichzeitig.

**Strike Package:** Wenn ≥15 Bomber verfügbar sind, sendet FORTRESS einen Präzisionsangriff auf das batteriereiche Feindsystem (≥3 Batterien). Eskorte = `ceil(bat_count × 3.0)` Fighter absorbiert Batteriefeuer; Bomber zerstören Batterien (`floor(bomber / 4)` pro Phase). Fighter-Angriffe laufen parallel weiter; nach `BOMBER_STRIKE_FOLLOW_UP_DELAY` Runden wird der koordinierte Angriff auf das geschwächte Ziel fokussiert.

#### Produktion

| System-Typ | Modus | Bedingung |
|------------|-------|-----------|
| Enemy-Frontier | BATTERY_BUILD | `battery_count < 4` |
| Enemy-Frontier | FIGHTERS | `battery_count ≥ 4` |
| Neutral-Frontier | BATTERY_BUILD (≥2) → FIGHTERS | Mindest-2-Batterien |
| Hinterland MAX-Prod | **BOMBERS** (G1) | ≥5 Systeme, Fighter >12×n, Bomberanteil <50% |
| Hinterland | UPGRADE → FIGHTERS | bis `MAX_PRODUCTION_RATE` |

#### Garrison (S1-abhängig)

| Zweck | Wert | Formel |
|-------|------|--------|
| Defense (Threat Response) | 10–12 | `lerpf(10, 12, stalemate_scale)` |
| Attack (Coordinated Attack) | 6–10 | `lerpf(6, 10, stalemate_scale)` |
| **S1 stalemate_scale** | 0,5–1,0 | `maxf(0.5, 1.0 − max(0, stall−10)/40.0)` |

#### Flottenbewegung

| Schritt | Funktion | Garrison | Fraktion | Threshold | Ziel |
|---------|----------|----------|----------|-----------|------|
| 1. Threat Response | `_add_threat_response` | fort_garrison (10–12) | 0,60 | ratio >1,0 | Frontier |
| 2. Koordinierter Angriff (E3) | `_add_coordinated_attack` | fort_attack_garrison (6–10) | 0,50 | `1,5 × stalemate_scale` (Reichweite) | Nemesis → Schwächster |
| 3. Offensiv-Trigger (D5) | wie oben, gesenkte Schwelle | — | — | bei ≥2 eigenen Schildlinien | Feind |
| 4. Neutral-Expansion | `_find_nearest_untargeted` | 10 | 0,60 | — | Neutral |
| 5. Interior Forwarding | `_add_interior_forwarding` | push_garrison | 0,60 | — | Frontier |
| 6. Scouting | `_add_scouting_orders` | — | — | — | Unbekannte Region |

---

### 4.4 ECONOMY

**Philosophie:** Maximale Produktionsbasis, dann Überlegenheitsangriff.

ECONOMY upgradet alle Systeme auf MAX Produktionsrate bevor es angreift. Im Aufbaumodus (keine Angriffe) wird ausschließlich UPGRADE produziert, Scouting aktiv und auf Expansion gesetzt. Sobald einer der Angriffsmodus-Trigger ausgelöst wird, wechselt die gesamte Produktion auf FIGHTERS und der koordinierte Angriff beginnt.

**Angriffsmodus-Trigger:** Der Übergang erfolgt wenn die Produktionsbasis stark genug ist. Mehrere alternative Bedingungen (z. B. Buildup-Warnung, stagnierte Expansion) verhindern, dass ECONOMY zu lange wartet und von RUSH früh eliminiert wird.

**Kein Scouting im Angriffsmodus** (bekannte Lücke): ECONOMY scoutet nur im Aufbaumodus. Im Angriffsmodus fehlen möglicherweise aktuelle FoW-Informationen.

**G1 — Bomber-Produktion:** Im Angriffsmodus, wenn ≥4 Systeme vorhanden, Fighter-Überschuss >8× Systemzahl und kein `buildup_mode`, wird ein hinterland-MAX-Prod-System auf BOMBERS umgestellt. Bomber-Anteil wird unter 33% der Fighter gehalten.

**Strike Package:** Identisch mit FORTRESS — parallel zu normalen Fighter-Angriffen.

#### Angriffsmodus-Trigger (ODER-Verknüpfung)

| Bedingung | Wert |
|-----------|------|
| Alle Systeme auf MAX Production | — |
| Durchschnittsproduktion | ≥ 4,0 |
| Fighter total | ≥ 30 |
| Eigene Prod > feindliche Prod × | 1,3× |
| Buildup-Modus erkannt | — |
| Expansion stagniert ≥ 3 Runden | — |

#### Produktion

| Modus | Zustand | Modus |
|-------|---------|-------|
| Aufbau | unter MAX | UPGRADE |
| Aufbau | bei MAX | FIGHTERS |
| Angriff | alle | FIGHTERS |

#### Flottenbewegung

| Schritt | Funktion | Garrison | Fraktion | Modus |
|---------|----------|----------|----------|-------|
| 1. Threat Response | `_add_threat_response` | 4/6 | 0,60 | beide Modi |
| 2. Koordinierter Angriff | `_add_coordinated_attack` | 4 | 0,70 | Angriff |
| 3. Opportunismus (B3) | `_add_opportunistic_attacks` | 4 | — | Angriff |
| 4. Neutral-Expansion | `_find_best_expansion_target` | 4 | 0,60 | beide |
| 5. Interior Forwarding | `_add_interior_forwarding` | 6 | 0,60 | Angriff |
| 6. Scouting | `_add_scouting_orders` | — | — | Aufbau |

---

### 4.5 BALANCED Mid (neutrale Systeme vorhanden)

**Philosophie:** Aggressive Expansion + reaktive Verteidigung; offensive_window öffnet nach 5 ruhigen Runden.

BALANCED versucht gleichzeitig zu expandieren und zu verteidigen. Das zentrale Problem ist die Garrison-Balance: zu niedrig → Außenposten werden sofort zurückerobert; zu hoch → keine sinnvollen Flottenbewegungen mehr.

**P1 (Produktion):** Kein Batterien-Bau unter MAX Produktionsrate — Ressourcen werden zuerst in Fighter investiert. Batterien erst wenn alle Systeme MAX prod haben. Upgrade-Schwelle bei 40 Fightern (Hysterese), damit kein ständiger Moduswechsel.

**P2 (Expansion):** Garrison 12 verhindert, dass Außenposten mit 3–4 Fightern ankommen und sofort zurückerobert werden. Der höhere Garrison-Wert reduziert zwar die Expansionsgeschwindigkeit, erhöht aber die Haltewahrscheinlichkeit deutlich.

**Garrison-Entkopplung:** `attack_garrison=5` ist immer konstant, unabhängig vom Bedrohungslevel. Nur `threat_garrison` variiert (4–8). Damit blockiert erhöhte Verteidigungsbereitschaft nicht die Angriffsfähigkeit.

**`offensive_window`:** Nach 5 ruhigen Runden (kein eingehender Angriff) sinken Angriffsschwellen und Garrison. Logik: In Phasen ohne Bedrohung ist es sicher, mehr Risiko einzugehen.

**G1 — Bomber-Produktion:** Bei ≥5 Systemen und Fighter-Überschuss >8× Systemzahl und kein `buildup_mode` wird ein hinterland-MAX-Prod-System auf BOMBERS umgestellt. Bomber-Anteil unter 33% der Fighter.

**Strike Package:** Identisch mit FORTRESS — parallel zu E4 koordiniertem Angriff; Follow-up fokussiert E4 auf das struck system.

#### Produktion (P1)

| System-Typ | Modus | Bedingung |
|------------|-------|-----------|
| Enemy-Frontier bei MAX prod | BATTERY_BUILD | `battery_count < 2` |
| Enemy-Frontier bei MAX prod | FIGHTERS | `battery_count ≥ 2` |
| Unter MAX prod, `fighter_count < 40` | FIGHTERS | — |
| Unter MAX prod, `fighter_count ≥ 40` | UPGRADE | Hysterese mit UPGRADE-Modus |
| Bei MAX prod | FIGHTERS | — |

#### Garrison-Matrix (dynamisch)

| Variable | Wert | Bedingung |
|----------|------|-----------|
| `threat_garrison` | 8 | `under_attack = true` |
| `threat_garrison` | 4 | `offensive_window = true` |
| `threat_garrison` | 5 | Normalzustand |
| `attack_garrison` | **5** | immer (entkoppelt) |
| `offensive_window` | true | `turns_without_attack ≥ 5` |

#### Flottenbewegung (in Ausführungsreihenfolge)

| Schritt | Funktion | Garrison | Fraktion | Threshold | Ziel |
|---------|----------|----------|----------|-----------|------|
| 1. Threat Response (V4/V5) | `_add_threat_response` | threat_garrison + prod_rate | 0,60 | ratio >1,0 | Frontier |
| 2. Counter-Attack (C1) | `_add_counter_attack_orders` | 6 | 0,80 | nur wenn under_attack | Depleted Feind |
| 3. Reconquest (V3) | direkte Orders | 6 | 0,70 | 1,5× | Verlorene eigene Systeme |
| 4. C4 Worn-Down | direkte Orders | 4 | 0,80 | 1,0× | ≥2× angegriffene depletierte Feinde |
| 5. Neutral-Expansion (P2) | `_build_fleet_order` | **12** | 0,70 | `fighter_count > 12` | Safe-Corridor Neutral |
| 6. Koordinierter Angriff (E4) | `_add_coordinated_attack` | attack_garrison=5 | 0,65/0,75 | Reichweite `(1,8/2,2) × _s_scale` | Feind |
| 7. Per-System Fallback | direkte Orders | 5 | 0,75 | `(1,3/1,7) × _s_scale` | Nearest Untargeted Feind |
| 8. Interior Forwarding | `_add_interior_forwarding` | 5 | 0,60 | — | Frontier |
| 9. Scouting | `_add_scouting_orders` | — | — | — | Unbekannte Region |

*(Schwellen-Paare: erster Wert bei offensive_window, zweiter ohne)*

---

### 4.6 BALANCED Late (keine neutralen Systeme)

**Garrison-Logik:** identisch mit Mid. Produktion: identisch mit Mid (P1-Regeln, keine Neutralen-Sonderlogik).

Sobald alle neutralen Systeme vergeben sind, wechselt BALANCED in die Late-Phase. Der Hauptunterschied: Neutral-Expansion (Schritt 5 in Mid) entfällt, stattdessen gibt es Mop-up (alle verbleibenden Feinde/Neutrale) und Opportunismus (B3) als Schritte. Bomber werden im Mop-up eingesetzt (Fraktion 0,8), um feindliche Produktion zu schädigen.

#### Flottenbewegung

| Schritt | Funktion | Garrison | Fraktion | Threshold | Ziel |
|---------|----------|----------|----------|-----------|------|
| 1. Threat Response | `_add_threat_response` | threat_garrison + prod_rate | 0,60 | ratio >1,0 | Frontier |
| 2. Counter-Attack (C1) | `_add_counter_attack_orders` | 6 | 0,80 | nur wenn under_attack | Depleted Feind |
| 3. Koordinierter Angriff | `_add_coordinated_attack` | attack_garrison=5 | 0,65/0,75 | `(1,8/2,2) × _s_scale` | Nemesis → Schwächster |
| 4. Mop-up | `_find_nearest_untargeted` | 6 | 0,75 F + 0,8 B | 1,2× | Alle Feinde/Neutralen |
| 5. Opportunismus (B3) | `_add_opportunistic_attacks` | 6 | — | 2× Überstärke | Sekundärfront |
| 6. Interior Forwarding | `_add_interior_forwarding` | 6 | 0,60 | — | Frontier |
| 7. Scouting | `_add_scouting_orders` | — | — | — | Unbekannte Region |

---

### 4.7 BOMBER (FUT-40 C)

**Nur manuell wählbar** (`SELECTABLE_TACTICS`), nicht im Auto-Pool (`CONCRETE_TACTICS`) — eine dedizierte Bomber-KI ist im Duell die stärkste Taktik (74% head-to-head), spoilert aber das 4er-FFA (zu langsamer Sieg + flächiger Produktionsschaden → 48% Timeout).

**Profil:** Anti-Festungs-Disruptor. Bomberlastige Produktion (Anteil ~1/3 der Flotte via `tb*2 < tf`; *alle* Interior-MAX-Systeme speisen Bomber, anders als BALANCED mit nur einem Slot). Enemy-Frontier baut 2 Batterien (Defense), dann Fighter (Garrison/Eskorte/Expansion). Sub-MAX-Systeme upgraden bei Bestand ≥30, sonst Fighter.

**Offensive:** Bomber-Strike-Package feuert aggressiv (Schwelle 10 Bomber statt `BOMBER_STRIKE_MIN_BOMBERS`=15) auf das batteriereichste Ziel; koordinierter Angriff trägt Bomber (bomber_fraction 0,7) mit erhöhter Reichweite (max_range_mult 3,0, da Bomber keinen Moral-Malus haben); Per-System-Fallback schickt Fighter + alle Bomber. Force-Ratio `AI_RATIO_BOMBER` (1,6).

**Stärke/Schwäche:** Gewinnt Abnutzungskriege über Produktionsschaden, Moral-Immunität und Batterie-/Schild-Umgehung — *nicht* über Kampfwerte (`BOMBER_DEFENSE` 0,67 vs 0,8 ergibt im Duell identische Ergebnisse). Schwäche: zu wenige Schiffe zum schnellen Erobern → im Mehrspieler-FFA Spoiler statt Sieger.

---

## 5. Parameter-Referenz

| Parameter | RUSH | FORTRESS | ECONOMY | BALANCED |
|-----------|------|----------|---------|---------|
| **Garrison Angriff** | 2 | lerpf(6,10) | 4 | 5 |
| **Garrison Defense** | 2 | lerpf(10,12) | 6 | 4–8 (dynamisch) |
| **Garrison Expansion** | 4 | 10 | 4 | **12** |
| **Fraktion Angriff** | 0,75 | 0,50 | 0,70 | 0,65/0,75 |
| **Fraktion Expansion** | 0,75 | 0,60 | 0,60 | 0,70 |
| **Battery-Cap Frontier** | — | **4** | — | 2 (nur MAX prod) |
| **Force ratio (coord.)** | 0,9 | intern 1,5 | 1,5 | intern 1,5 |
| **Reichweite coord.** | 2,5× | 1,5× _s | 2,5× | 1,8–2,2× _s |
| **Per-sys Threshold** | — | — | — | 1,3–1,7× _s |
| **S1 stalemate_scale** | ✓ | ✓ | — | ✓ |
| **Nemesis-Targeting** | ✓ | — | ✓ | ✓ |
| **Opportunismus (B3)** | ✓ | — | ✓ | ✓ |
| **Counter-Attack (C1)** | — | — | — | ✓ |
| **offensive_window** | — | — | — | ✓ (≥5 ruhige Runden) |
| **Dominanz-Trigger** | 60% → Consolidation | ≥2 Schildlinien → D5 | — | — |
| **Upgrade-Schwelle** | — | MAX prod | MAX prod | 40 Fighter |
| **G1 Bomber-Prod** | — | ✓ (≥5 Sys, >12×n) | ✓ (≥4 Sys, >8×n) | ✓ (≥5 Sys, >8×n) |
| **Strike Package** | — | ✓ | ✓ | ✓ |
| **Simulation Win%** | 20% | 13% | 14% | 15% |

*`_s` = `stalemate_scale = maxf(0.5, 1.0 − max(0, expansion_stall_turns−10)/40.0)`*

---

## 6. Stationslogik (alle Taktiken)

`_add_station_orders()` wird nach jeder Taktik ausgeführt und ist taktik-unabhängig (außer Bau-Bedingungen). Stationen sind unsichtbar bis zur Entdeckung und werden bei Systemeroberung zerstört.

**Bau-Platzierung:** Die Station wird zwischen einem Frontier-System und dem Feind platziert — idealerweise im "toten Winkel" zwischen zwei feindlichen Systemen, um maximale Sichtweite und Schildlinien-Potential zu erzielen.

`_add_station_orders()` nach jeder Taktik:

| Schritt | Bedingung | Aktion |
|---------|-----------|--------|
| 1. Bau-Material | Station im Bau, eigenes System `fighter_count > 8` | Schickt bis `STATION_BUILD_PER_ROUND` Fighter |
| 2. Batterie-Material | Operative Station mit aktiver Batterie | Liefert Material |
| 3. Station angreifen | `fighter_count − 6 ≥ garrison + batteries × 3 + 5` | Angriff auf Feindstation |
| 4. Station bauen | FORTRESS/ECONOMY/BALANCED, ≥3 Systeme, ≥20 Fighter (L4) | Platzierung zwischen Frontier und Feind |
| 5. Stationsbatterien | FORTRESS only, operative Station ohne Batterie (I4) | `BATTERY_BUILD` |
| 6. System↔Station Schild | ≥2 Stationsbatterien + benachbartes eigenes System (L1) | Schildlinie aktivieren |
| 7. Stationsverteidigung | Bedrohte eigene Station, nächstes System mit Überschuss (L2) | Verstärkungsflotte |
| 8. Garrison-Verbrauch (L3) | Station baut Batterie + Feind in Reichweite | Garrison erhöht (Verbrauch antizipiert) |

---

## 8. Diplomatie-Logik (AL-59–AL-68)

Implementiert in `_compute_diplomacy_actions()` und `_add_gift_fleet_orders()` am Ende von `execute_turn()`.

### Berechtigte Taktiken

| Taktik | Kann initiieren | Akzeptiert Angebote | Flottengeschenke |
|--------|----------------|---------------------|-----------------|
| RUSH | ✗ | ✗ | ✗ |
| FORTRESS | ✓ | ✓ | ✓ |
| ECONOMY | ✓ | ✓ | ✓ |
| BALANCED | ✓ | ✓ | ✓ |

### Phase B — Reaktiv: eingehende Verhandlungen

`_evaluate_incoming_offer()` gibt `true` (approve) zurück wenn:
- Taktik ≠ RUSH
- Zahlung auf beiden Seiten = 0 (KI hat keine Logistik)
- Partner nicht in `known_enemies` (kein bekanntes Feind-System des Partners sichtbar)
- Kein Cooldown für diesen Partner aktiv
- Nicht bereits mit diesem Partner verbündet

Andernfalls: `cancel`.

### Phase C — Aktiv: Bündnis initiieren / kündigen

**Partner-Auswahl** (`_choose_alliance_partner()`):
1. Kandidaten: nicht eliminiert, nicht selbst, keine aktive Allianz, kein Cooldown, nicht in `known_enemies`
2. Score = Anzahl bekannter Feinde, die **nicht** der Kandidat sind (gemeinsame Feinde)
3. Gleichstand → höchste bekannte Stärke des Kandidaten (Jäger + Bomber×1,5 aus `known_systems`)
4. Kein Kandidat → kein Angebot

**Bündnis initiieren** (`_evaluate_alliance_want()`): initiiert wenn kein aktives/kündigendes Bündnis, ≥1 bekannter Feind, ≥1 Kandidat vorhanden, kein laufendes eigenes Angebot.

**Kündigung** (`_evaluate_terminate_alliance()`): kündigt wenn:
- Partner-Stärke > eigene × 1,5 (Dominanz-Gefahr)
- ODER Partner ist mit einem bekannten Feind verbündet (Interessenkonflikt)

Nach Kündigung: `ai_state["alliance_cooldowns"][partner_id] = current_turn + 10`

### Phase D — Kooperativ: Flottengeschenke

`_add_gift_fleet_orders()` — einmal pro Runde, RUSH ausgeschlossen:

| Konstante | Wert | Bedeutung |
|-----------|------|-----------|
| `GIFT_GARRISON_THRESHOLD` | 8 | Verbündetes System braucht Hilfe wenn Fighter < 8 |
| `GIFT_SURPLUS_MIN` | 20 | Eigenes Quellsystem braucht mind. 20 Fighter |
| `GIFT_AMOUNT` | 10 | Zu verschenkende Fighter |

Wählt das verbündete System mit dem niedrigsten Garrison (< Schwelle), das noch nicht in `fleet_orders` angesteuert wird, und schickt `GIFT_AMOUNT` Fighter vom nächstgelegenen Überschuss-System. Loggt als `fleet_sent` mit `subtype="gift"`.

### diplomacy_actions — Rückgabe-Format

```gdscript
[
  {"type": "negotiate", "partner_id": int},          # Verhandlung initiieren
  {"type": "approve",   "negotiation_id": String},   # Angebot annehmen
  {"type": "cancel",    "negotiation_id": String},   # Angebot ablehnen
  {"type": "terminate", "alliance_id": String},      # Bündnis kündigen
]
```

---

## 7. Bekannte Lücken

| Bereich | Lücke | Auswirkung |
|---------|-------|------------|
| ECONOMY | G1 Bomber-Produktion selten ausgelöst | Economy produziert kaum Bomber in der Praxis (hinterland + buildup-Bedingungen zu restriktiv) |
| BALANCED late | Bomber-Fraktion 0,8 im Mop-up, 0,0 im koordinierten Angriff — inkonsistent | Bomber werden nicht koordiniert im Late-Angriff eingesetzt |
| ECONOMY | Kein Scouting im Angriffsmodus | Veraltete FoW-Informationen während des Angriffs |
| Patrouille / Intercept | Deaktiviert (I1, J1): kein GameLogger-Nachweis der Wirksamkeit | Feindliche Flotten können ungehindert passieren |
| Multi-Front-Angriff | `_add_coordinated_attack` wählt pro Runde nur ein Ziel | Alle Angriffskräfte konzentrieren sich auf einen Feind |
| Adaptive Ratio Persistenz | `force_ratio_modifier` wird nie zurückgesetzt | Kann nach vielen Niederlagen dauerhaft defensiv werden |
| Strike Package Timing | Follow-up-Delay ist fix (8 Runden), unabhängig von Distanz zum Ziel | Bei nahen Zielen zu lang; bei fernen Zielen zu kurz |
