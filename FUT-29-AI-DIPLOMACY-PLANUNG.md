# FUT-29 AI-Diplomacy — Planungsdokument

## Überblick

Erweiterung der KI um diplomatische Fähigkeiten: Bündnisse schließen, ablehnen, kündigen
und Flottengeschenke anbieten. Nur taktisch passende KI-Typen handeln diplomatisch.

---

## Neue Requirements (AL-59 bis AL-68)

| ID     | Beschreibung |
|--------|-------------|
| AL-59  | KI evaluiert jede Runde, ob ein Bündnis mit einem anderen Spieler sinnvoll ist |
| AL-60  | KI initiiert eine Verhandlung (`negotiate`) mit dem geeignetsten Partner |
| AL-61  | KI reagiert auf eingehende Verhandlungen (akzeptieren / ablehnen) |
| AL-62  | KI evaluiert bestehende Bündnisse und kündigt sie ggf. (`terminate`) |
| AL-63  | KI-Bündnisse haben eine Abkühlphase von 10 Runden nach Kündigung |
| AL-64  | Nur KI-Typen FORTRESS, ECONOMY, BALANCED handeln diplomatisch; RUSH nie |
| AL-65  | Zahlungsangebote der KI sind immer 0 (keine Ressourcenlogistik) |
| AL-66  | Kündigungsankündigung: immer 5 Runden (NOTICE_PERIOD) |
| AL-67  | KI nutzt `_get_known_enemies_filtered()` — Rebel-Systeme werden nicht als Feinde gezählt |
| AL-68  | `apply_ai_orders()` in `game_session.gd` verarbeitet `diplomacy_actions` aus `execute_turn()` |

---

## Architektur

### `ai_controller.gd` — execute_turn() Signatur

```gdscript
static func execute_turn(
    p: Player,
    systems: Array,
    players: Array,
    fleets: Array,
    current_turn: int,
    # --- neue optionale Parameter ---
    p_alliances: Array = [],
    p_negotiations: Array = [],
    p_players_info: Array = []
) -> Dictionary:
    # Bisheriger Rückgabe-Dict:
    # { "orders": [...], "ai_state": {...} }
    # Neu:
    # { "orders": [...], "ai_state": {...}, "diplomacy_actions": [...] }
```

### diplomacy_actions — Action-Typen

```gdscript
# Bündnisverhandlung starten
{"type": "negotiate", "partner_id": int, "payment": 0, "notice": 5}

# Eingehende Verhandlung akzeptieren
{"type": "approve", "negotiation_id": String}

# Eingehende Verhandlung ablehnen
{"type": "cancel", "negotiation_id": String}

# Bestehendes Bündnis kündigen
{"type": "terminate", "alliance_id": String}
```

### ai_state — neue Felder

```gdscript
ai_state["alliance_cooldowns"] = {
    partner_id: int   # Runde, ab der Neuverhandlung wieder erlaubt
}
```

---

## Neue statische Funktionen in `ai_controller.gd`

### Hilfsfunktionen

```gdscript
# Gibt IDs aller Bündnispartner von p zurück
static func _get_ally_ids_from_alliances(p: Player, alliances: Array) -> Array:

# Prüft ob zwei KI-Spieler miteinander verbündet sind
static func _are_allied_ai(p1_id: int, p2_id: int, alliances: Array) -> bool:

# Feinde ohne Rebel-Systeme (filtert Systeme mit owner_id = REBEL_OWNER)
static func _get_known_enemies_filtered(p: Player, systems: Array, players: Array) -> Array:
```

### Bewertungsfunktionen

```gdscript
# Möchte p ein Bündnis schließen? Gibt true zurück wenn:
# - Taktik != RUSH
# - p hat gemeinsame Feinde mit potentiellem Partner
# - kein aktives Bündnis mit Partner
# - kein Cooldown aktiv
static func _evaluate_alliance_want(
    p: Player, systems: Array, players: Array,
    alliances: Array, ai_state: Dictionary, current_turn: int
) -> bool:

# Wählt besten Bündnispartner: höchste Stärke unter gemeinsamen Feinden,
# kein Cooldown, noch kein Bündnis
static func _choose_alliance_partner(
    p: Player, systems: Array, players: Array,
    alliances: Array, ai_state: Dictionary, current_turn: int
) -> int:  # -1 wenn keiner gefunden

# Bewertet eingehende Verhandlung: akzeptieren wenn gemeinsame Feinde vorhanden,
# Taktik != RUSH, kein Cooldown
static func _evaluate_incoming_offer(
    p: Player, negotiation: Dictionary,
    systems: Array, players: Array,
    alliances: Array, ai_state: Dictionary, current_turn: int
) -> bool:

# Soll ein bestehendes Bündnis gekündigt werden? Wenn:
# - Partner ist stärker als p um Faktor > 1.5 (Dominanz-Gefahr)
# - oder Partner ist jetzt indirekter Verbündeter des Hauptfeindes
static func _evaluate_terminate_alliance(
    p: Player, alliance: Dictionary,
    systems: Array, players: Array, alliances: Array
) -> bool:
```

### Haupt-Diplomacy-Funktion

```gdscript
static func _compute_diplomacy_actions(
    p: Player,
    systems: Array,
    players: Array,
    alliances: Array,
    negotiations: Array,
    ai_state: Dictionary,
    current_turn: int
) -> Array:
    # 1. Eingehende Verhandlungen beantworten (approve/cancel)
    # 2. Bestehende Bündnisse prüfen (terminate)
    # 3. Neue Verhandlung initiieren falls sinnvoll (negotiate)
    # Gibt Array von Action-Dicts zurück
```

---

## Implementierung in `main.gd` — `_execute_ai_turn()`

```gdscript
func _execute_ai_turn(player: Player) -> void:
    # Bereits vorhanden: orders, ai_state
    var result = AiController.execute_turn(
        player, _systems, _players, _fleets, current_turn,
        _alliances,       # neu
        _negotiations,    # neu
        _players          # players_info = players selbst (Stärkeinfo bereits vorhanden)
    )
    # Neue Verarbeitung:
    for action in result.get("diplomacy_actions", []):
        match action["type"]:
            "negotiate":
                _initiate_negotiation(player.id, action["partner_id"], 0, 5)
            "approve":
                _accept_negotiation(action["negotiation_id"], player.id)
            "cancel":
                _cancel_negotiation(action["negotiation_id"])
            "terminate":
                _terminate_alliance(action["alliance_id"], player.id)
```

---

## Implementierung in `game_session.gd` — `apply_ai_orders()`

```gdscript
func apply_ai_orders(player_id: int, orders: Dictionary) -> void:
    # Bestehender Code: fleet_orders, build_orders, etc.
    # Neu:
    for action in orders.get("diplomacy_actions", []):
        match action["type"]:
            "negotiate":
                _initiate_negotiation(player_id, action["partner_id"], 0, 5)
            "approve":
                _accept_negotiation(action["negotiation_id"])
            "cancel":
                _cancel_negotiation(action["negotiation_id"])
            "terminate":
                _terminate_alliance(action["alliance_id"])
```

---

## Bewertungslogik — Details

### Stärke-Metrik

Für alle Stärkenvergleiche: `Σ(fighter + bomber * 1.5)` aller Flotten + Systeme eines Spielers.

### Partner-Auswahl (_choose_alliance_partner)

1. Kandidaten: alle lebenden Spieler ohne aktives Bündnis, ohne Cooldown
2. Für jeden Kandidaten: gemeinsame Feinde zählen (Feinde von p UND von Kandidat)
3. Gewählt wird: meiste gemeinsame Feinde → bei Gleichstand: stärkster Kandidat
4. Kein Kandidat → -1

### Kündigung (_evaluate_terminate_alliance)

Kündigen wenn:
- `partner_strength / p_strength > 1.5` (Partner dominiert)
- ODER Partner ist auch mit Hauptfeind von p verbündet (Interessenkonflikt)

### Cooldown-Verwaltung

Nach jeder Kündigung (egal ob durch KI oder Gegner):
```gdscript
ai_state["alliance_cooldowns"][partner_id] = current_turn + 10
```

---

## Implementierungsphasen

### Phase A — Signatur + Filter (Voraussetzung)
1. `execute_turn()` Signatur erweitern (neue optionale Parameter + `diplomacy_actions` in Rückgabe)
2. `_get_known_enemies_filtered()` implementieren
3. Bisherige Feind-Ermittlung in `execute_turn()` auf gefilterte Version umstellen
4. `apply_ai_orders()` in `game_session.gd` für `diplomacy_actions` erweitern

### Phase B — Reaktive KI
5. `_evaluate_incoming_offer()` implementieren
6. In `_compute_diplomacy_actions()`: eingehende Verhandlungen beantworten
7. In `_execute_ai_turn()` (main.gd): approve/cancel verarbeiten

### Phase C — Aktive KI
8. `_evaluate_alliance_want()` + `_choose_alliance_partner()` implementieren
9. `_evaluate_terminate_alliance()` implementieren
10. In `_compute_diplomacy_actions()`: negotiate + terminate erzeugen
11. Cooldown-Verwaltung in ai_state

### Phase D — Kooperative KI
12. `_evaluate_gift_fleet()` (optional, FUT-29 Flottengeschenke)
13. Flottengeschenke in `_compute_diplomacy_actions()` einbauen

---

## Ausgeschlossene Mechaniken

- **Zahlungen:** KI bietet immer 0 — keine Ressourcenlogistik nötig
- **RUSH-Taktik:** Nie diplomatisch — passt nicht zum Angriffsstil
- **Rebel-Systeme als Feinde:** Gefiltert via `_get_known_enemies_filtered()`

---

## Betroffene Dateien

| Datei | Änderung |
|-------|---------|
| `scripts/ai_controller.gd` | Neue Funktionen + Signaturerweiterung |
| `scripts/main.gd` | `_execute_ai_turn()` erweitern |
| `scripts/game_session.gd` | `apply_ai_orders()` erweitern |
| `REQUIREMENTS.md` | AL-59 bis AL-68 eintragen |
