# AI Design — Weltraumschlacht

Dieses Dokument beschreibt die aktuelle Implementierung der KI-Spieler
(`scripts/ai_controller.gd`) und dient als Grundlage für weitere Verbesserungen.

Stand: FUT-30 + FUT-31 (2026-03-16)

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
  ├─ RUSH                     → _execute_rush()
  ├─ FORTRESS                 → _execute_fortress()
  ├─ ECONOMY                  → _execute_economy()
  ├─ BOMBER                   → _execute_bomber()
  └─ BALANCED                 → _execute_balanced()
                                  ├─ neutrals > 0  → _execute_balanced_mid()
                                  └─ no neutrals   → _execute_balanced_late()
```

Nach der taktischen Entscheidung ruft jede Variante `_add_station_orders()`
auf — dieser Code läuft für alle Taktiken identisch.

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
- Neutrale Systeme: priority-basiert (`_find_best_expansion_target`), Garrison 2, Fraktion 0,75.
- Feindliche Systeme: koordinierter Angriff (`_add_coordinated_attack`) auf
  den schwächsten Gegner (`_weakest_enemy_player`), Garrison 2, Fraktion 0,75.

**Interior Forwarding:** Garrison 2 — Hinterlandsysteme pumpen fast alle
Truppen zur Front.

**Stärken:** Sehr offensiv, frühe Snowball-Chance.

**Schwächen:**
- In der Aufbauphase (vor Feindkontakt) identisch mit anderen Taktiken.
- Kein Scounting — Feindkontakt erfolgt zufällig über Grenzberührung.
- Koordinierter Angriff nutzt nur einen Zielpunkt pro Runde; wenn das Ziel
  weit weg ist und alle Systeme senden, kann die Heimatfront leer werden.

---

### 3.2 FORTRESS

**Philosophie:** Schildlinien aufbauen, hinter denen Fighter akkumulieren;
dann kraftvoller Gegenstoß.

**Produktion:**
- Frontier-Systeme: Batterien bauen bis `MAX_BATTERIES`, dann Fighter.
- Hinterlang-Systeme: Upgraden bis `MAX_PRODUCTION_RATE`, dann Fighter.

**Shields:** `_find_fortress_shield_partner()` sucht Frontier-Systeme mit
≥ 2 Batterien und aktiviert Schildlinien zwischen ihnen.

**Expansion:**
- Neutrale: `_find_nearest_untargeted` (noch keine priority-Funktion — Lücke!).
- Feinde: Nur wenn `fighter_count - 10 >= estimated_strength × 2.5 × shield_cost`
  und Distanz ≤ `MAX_SYSTEM_DISTANCE × 1.5`. Sehr konservativ.

**Threat Response:** Nicht implementiert (Lücke).

**Stärken:** Robuste Verteidigung, gute Langzeitperformance wenn ungestört.

**Schwächen:**
- Angriffsschwelle extrem hoch (2,5×); FORTRESS greift praktisch nie an,
  solange Gegner Schilde haben.
- Koordinierter Angriff fehlt komplett — jedes System entscheidet im Angriff allein.
- Kein Threat Response.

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
- Kein Threat Response — defensiv völlig blind.
- Scouting nur im Aufbaumodus; im Angriffsmodus keine Erkundung.
- Bomber werden nie produziert (Lücke).
- ECONOMY greift nur den schwächsten Feind an; wenn alle ähnlich stark sind,
  kann das Ziel schlecht gewählt sein.

---

### 3.4 BOMBER

**Philosophie:** Produktionsaufbau bis Rate 4, dann gemischte Fighter/Bomber-Flotten
für Angriffe auf hochwertige Ziele.

**Produktion:**
- Systeme mit Rate < 4: Upgrade.
- Wenn `bombers × 2 < fighters` und > 6 Fighter: Bomber bauen.
- Sonst: Fighter.

**Flottenbewegung:**
- Neutrale: Priority-Expansion mit Fightern (Garrison 4, Fraktion 0,6).
- Feinde: Sortiert nach Produktionsrate (höchste zuerst); Angriff nur wenn
  `_can_overpower(available, target, 1.0)`. Sendet 60 % Fighter + 80 % Bomber.

**Interior Forwarding:** Garrison 6.

**Stärken:** Bomber sind gegen gut verteidigte Systeme sehr effektiv
(überwinden Batterien besser als Fighter).

**Schwächen:**
- Kein Threat Response.
- Kein koordinierter Angriff — jedes System wählt Feindsziel einzeln.
- Garrison-Threshold für Bomber-Strike (6) kann dazu führen, dass
  wertvolle Bomber-Flotten nie abgeschickt werden, wenn Systeme klein sind.

---

### 3.5 BALANCED

**Philosophie:** Flexible Reaktion auf die aktuelle Spielsituation; wechselt
intern zwischen Mid- und Late-Game-Verhalten.

#### 3.5.1 Balanced Mid (neutrale Systeme vorhanden)

**Produktion:**
- Frontier mit < 2 Batterien: Battery Build.
- Unter `MAX_PRODUCTION_RATE`: Upgrade.
- Vollständig aufgewertet: Fighter.

**Flottenbewegung:**
- Threat Response: Verstärkung der bedrohten Grenze aus dem Hinterland.
- Neutrale: Priority-Expansion (Garrison 4, Fraktion 0,6).
- Feinde: Nur bei > 8 Fightern und `_can_overpower(available, target, 1.2)`,
  Angriff auf nächstes unbedrohtes Feindssystem (Garrison 8, Fraktion 0,5).

#### 3.5.2 Balanced Late (keine neutralen Systeme mehr)

**Produktion:**
- Wenn `bombers × threshold < fighters` und > 10 Fighter: Bomber bauen
  (threshold = 2,5 wenn bereits im BOMBERS-Modus, sonst 2,0 — Hysterese).
- Sonst: Fighter.

**Flottenbewegung:**
- Koordinierter Angriff auf schwächsten Feind (Garrison 6, Fraktion 0,6 F + 0,8 B).
- Verbleibende Systeme greifen nearest-untargeted an (mit Kraftcheck 1,2×).
- Interior Forwarding (Garrison 6).
- Scouting: 1 Fighter in unbekannte Regionen.

**Stärken:** Vielseitigste Taktik; kombiniert Batterien, Bomber und Koordination.

**Schwächen:**
- Balanced Mid hat keinen koordinierten Angriff auf Feinde.
- Scouting nur in Late Game — in Mid könnte man früher scouten.

---

## 4. Gemeinsame Hilfsfunktionen

### 4.1 Zielauswahl

| Funktion | Beschreibung |
|----------|-------------|
| `_find_nearest_untargeted` | Nächstes System ohne bereits gesendete Flotte |
| `_find_nearest_untargeted_shield_aware` | Wie oben, aber mit Schildlinien-Malus (`dist × shield_cost`) |
| `_find_best_expansion_target` | Score: `production_rate × 100 / distance` — bevorzugt produktive Systeme |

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

Typische Ratios: RUSH 0,9 (fast gleich stark reicht), ECONOMY/BALANCED 1,2,
Fortress 2,5, koordinierter Angriff 1,5 (kombinierte Kraft).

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
| FORTRESS | Koordinierter Angriff auf Feinde; Threat Response |
| BOMBER | Threat Response; koordinierter Angriff |
| ECONOMY | Threat Response; Scouting im Angriffsmodus; Bomber-Produktion |
| BALANCED mid | Koordinierter Angriff auf Feinde |

### 6.2 Architekturelle Grenzen (erfordern Umbau)

**Kein Rundenspeicher:** Die KI ist vollständig statisch — jede Runde startet
bei null. Rundenübergreifende Pläne (z. B. ein Angriffsziel über mehrere Runden
halten) sind daher nicht möglich.
Lösung: persistentes `ai_state`-Dictionary pro Spieler in `GameSession`, das
zwischen Runden erhalten bleibt und als zusätzlicher Parameter an `execute_turn`
übergeben wird.

**Feindflotten-Erkennung aus FoW-Delta:** Wenn ein bekanntes Feindssystem in
der Folgerunde deutlich weniger Truppen zeigt, wurde wahrscheinlich eine Flotte
entsandt — die KI könnte reagieren. Erfordert ebenfalls persistenten Zustand
(Vergleich mit Vorrundenstand).

**Einheitliche Angriffsrichtung:** `_add_coordinated_attack` wählt ein einziges
bestes Ziel pro Runde. Bei mehreren annähernd gleich guten Zielen wird immer
dasselbe gewählt — kein Abwechseln, keine Mehrziel-Strategie.

---

## 7. Kennzahlen-Übersicht

| Parameter | Wert | Verwendung |
|-----------|------|------------|
| Garrison RUSH | 2 | Aggressive Taktik, fast alle Truppen zur Front |
| Garrison ECONOMY/BOMBER/BALANCED | 6 | Moderater Schutz |
| Garrison FORTRESS | 10 (Angriff) | Sehr defensiv |
| Fraction RUSH | 0,75 | 75 % der verfügbaren Truppen |
| Fraction ECONOMY attack | 0,70 | + 50 % Bomber |
| Fraction BALANCED | 0,60 | + 80 % Bomber in Late |
| Force ratio RUSH | 0,9 | Auch leicht unterlegene Angriffe |
| Force ratio ECONOMY/BALANCED | 1,2 | Moderate Überlegenheit nötig |
| Force ratio FORTRESS | 2,5 | Starke Überlegenheit nötig |
| Force ratio coordinated | 1,5 | Kombinierte Kraft |
| RUSH dominance threshold | 60 % | Wechsel zu BALANCED |
| ECONOMY avg_prod trigger | ≥ 4,0 | Angriffsmodus |
| ECONOMY fighter trigger | ≥ 30 | Angriffsmodus |
| ECONOMY prod advantage | 1,3× | Angriffsmodus |
| Scouting min garrison | 8 | Nur bei ausreichend Truppen |
| Scout fleet size | 1 Fighter | Minimal invasiv |
| Interior forwarding fraction | 0,6 | 60 % Überschuss zur Front |
| Coordinated attack range | 2,5 × MAX_DIST | Maximale Reichweite |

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

### FUT-31 — Weitere KI-Verbesserungen (offen)

Noch nicht implementiert. Enthält insbesondere die architekturabhängigen
Verbesserungen aus Abschnitt 6.2 (persistenter Zustand, FoW-Delta-Auswertung)
sowie alle weiteren Ideen, die sich aus dem Spieltest ergeben.
