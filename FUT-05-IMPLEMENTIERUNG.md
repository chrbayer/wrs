# FUT-05 Implementierungsplan: Konzept B (stufenweise)

> Referenz: FUT-05-KONZEPT-B.md
> Jede Phase ist einzeln testbar und hinterlässt das Spiel in einem spielbaren Zustand.

---

## Übersicht

| Phase | Inhalt | Scope |
|-------|--------|-------|
| 1 | Stationäre Radar-Blips (SP/Hotseat) | main.gd | ✅ |
| 2 | Save/Load für Blip-Memory | main.gd, local_backend.gd | ✅ |
| 3 | Multiplayer-Blips | game_state_serializer.gd, game_session.gd | ✅ |
| 4a | Patrouille: Datenmodell + Routing | fleet.gd, game_session.gd | ✅ |
| 4b | Patrouille: FoW-Sichtfeld | main.gd | ✅ |
| 4c | Patrouille: Radar-Sensor | main.gd | ✅ |
| 4d | Patrouille: UI | main.gd, main.tscn | ✅ |
| 5a | Abfangen: Datenmodell + Kollision | fleet.gd, game_session.gd | ✅ |
| 5b | Abfangen: UI | main.gd, main.tscn | ✅ |

---

## Phase 1 — Stationäre Radar-Blips (SP/Hotseat) ✅ Implementiert

**Ziel:** Feindliche Flotten werden von eigenen Sternen und Stationen als Blips detektiert
und auf der Karte angezeigt. Patrouillen und Abfangen noch nicht.

### 1.1 Neue Konstanten (`ship_types.gd`)

```gdscript
const SENSOR_BASE_STAR:          float = 50.0
const SENSOR_PER_SHIP_STAR:      float = 1.5
const SENSOR_BASE_STATION:       float = 90.0
const SENSOR_PER_SHIP_STATION:   float = 2.5
const SENSOR_MAX_RADIUS:         float = 220.0
const SENSOR_SIZE_RATIO_STAR:    float = 0.50
const SENSOR_SIZE_RATIO_STATION: float = 0.65
const FLEET_BLIP_RADIUS:         float = 5.0
const INTERCEPT_RADIUS:          float = 25.0   # für Phase 5, jetzt schon eingetragen
# Blip-Farbe = Spielerfarbe des Besitzers (kein statischer Farbwert nötig)
```

### 1.2 Neue Variable und Hilfsfunktionen (`main.gd`)

- `var _fleet_blip_memory: Dictionary = {}` — fleet_key → {pos, turn, size_hint, owner_id}
- `_fleet_key(fleet)` — normaler Transit-Zweig (ohne Patrol)
- `_fleet_size_hint(signature)` — Kategorien klein/mittel/groß/massiv
- `_closest_point_on_segment(p, a, b)` — Punkt nächster Annäherung
- `_get_fleet_segment(fleet)` — Transit-Zweig (source→target system)
- `_get_sensor_sources()` — Sterne + Stationen (Patrol-Zweig folgt Phase 4c)
- `_purge_blip_memory()` — Einträge älter als Vorrunde entfernen
- `_draw_fleet_blips()` — Blips mit Spielerfarbe und Pulsing zeichnen

### 1.3 Integration in `_update_fog_of_war()` (`main.gd`)

Am Ende der Funktion, nach dem System-FoW-Loop:

```gdscript
if game_fow_enabled:
    # Radar-Scan für feindliche Transitflotten
    var sources = _get_sensor_sources()
    for fleet in fleets_in_transit:
        if fleet.owner_id == current_player:
            continue
        # Segment-Sensor-Prüfung; Memory-Eintrag mit pos/turn/size_hint/owner_id setzen
else:
    # FoW-Off: alle Feindflotten als Blips ohne Radius-Check
    for fleet in fleets_in_transit:
        if fleet.owner_id == current_player:
            continue
        # Memory-Eintrag mit seg["end"] und owner_id setzen
```

Memory-Cleanup (`_purge_blip_memory()`) am Ende derselben Funktion.

### 1.4 Blips zeichnen (`main.gd`)

`_draw_fleet_blips()`, aufgerufen nach `_draw_fleet_arrows()`:

```gdscript
for key in _fleet_blip_memory:
    var entry = _fleet_blip_memory[key]
    var base_color: Color = players[entry["owner_id"]].color
    if entry["turn"] == current_turn:
        var pulse: float = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
        draw_circle(entry["pos"], ShipTypes.FLEET_BLIP_RADIUS,
                    Color(base_color.r, base_color.g, base_color.b, pulse))
    elif entry["turn"] == current_turn - 1:
        draw_circle(entry["pos"], ShipTypes.FLEET_BLIP_RADIUS * 0.8,
                    Color(base_color.r, base_color.g, base_color.b, 0.45))
```

Pulsing-Animation: `_process()` ruft `queue_redraw()` auf solange current-turn-Blips vorhanden.

### 1.5 Tooltip (`main.gd`)

In `_unhandled_input()` Mouse-Motion-Handler: bei Mausnähe (≤ FLEET_BLIP_RADIUS + 8) zu einem
Blip-Eintrag Tooltip-Text aus `size_hint` ableiten (klein/mittel/groß/massiv oder „unbekannte Flotte").

### Testkriterien Phase 1

- [x] Große Feindflotte (80 Schiffe) fliegt an eigenem Stern vorbei → pulsierender Blip in Spielerfarbe
- [x] Kleine Feindflotte (5 Schiffe) → kein Blip (Sensorradius zu klein)
- [x] Zwei aufeinanderfolgende Runden im Sensorbereich → gedimmter Blip (Vorrunde) + pulsierender Blip (aktuelle Runde)
- [x] Station detektiert Flotte, die Stern nicht erkennen würde
- [x] FoW-Off → alle Feindflotten als Blips ohne Radius-Check
- [x] FoW-Off, Mehrrunden-Transit → aktiver Blip an aktueller Position + dim Blip (Trail) an Vorrundenposition
- [x] FoW-Off, Flotte kommt an → dim Blip an letzter Transitposition bleibt eine Runde, danach nichts
- [x] Nach 2 Runden ohne Detektion: Memory-Eintrag bereinigt, kein Blip mehr
- [x] Tooltip zeigt korrekte Größenkategorie
- [x] Besitzerfarbe korrekt: Blip in Farbe des Flottenbesitzers, nicht in eigener Spielerfarbe

---

## Phase 2 — Save/Load für Blip-Memory ✅ Implementiert

**Ziel:** Blips überleben Speichern und Laden.

### Änderungen

#### `game_state_serializer.gd`

- `_serialize_fleet_blip_memory(mem)` — schreibt `px/py` statt Vector2
- `_deserialize_fleet_blip_memory(d, min_turn)` — verwirft Einträge mit `turn < min_turn`
- `restore_fleet_blip_memory(d, min_turn)` — öffentlicher Wrapper
- `serialize()` ergänzt um `"fleet_blip_memory": _serialize_fleet_blip_memory(...)`
- `deserialize()` ergänzt um Blip-Memory-Restore (`min_turn = turn - 1`)

#### `scripts/main.gd`

- `_apply_network_state()`: nach `current_turn = state["turn"]` wird `_fleet_blip_memory`
  über `GameStateSerializer.restore_fleet_blip_memory(state.get(...), current_turn - 1)`
  wiederhergestellt. Im MP-Pfad (kein `fleet_blip_memory`-Key) → no-op.

Save-Format:
```json
"fleet_blip_memory": {
  "2_5_8_3": {"px": 340.0, "py": 215.0, "turn": 7, "size_hint": "mittel", "owner_id": 2}
}
```

### Testkriterien Phase 2

- [x] Spiel speichern, laden → Blips der Vorrunde noch sichtbar (gedimmte Spielerfarbe)
- [x] Aktuelle Blips nach Laden wieder pulsierend in Spielerfarbe
- [x] Blips älter als Vorrunde werden beim Laden verworfen
- [x] Kein Fehler bei Saves ohne `fleet_blip_memory`-Key (Rückwärtskompatibilität)

---

## Phase 3 — Multiplayer-Blips ✅ Implementiert

**Ziel:** Blips funktionieren im Multiplayer; Server berechnet Sensorergebnis,
Client erhält nur `detected_pos` + `size_hint` + `owner_id` (kein Quell-/Zielsystem, keine Truppenzahl).

### 3.1 Server-seitige Blip-Berechnung (`main.gd`)

Neue Variable auf dem Game-Node:
```gdscript
var _mp_blip_memory: Dictionary = {}   # player_id → { fleet_key → {pos, turn, size_hint, owner_id} }
```

Neue Funktion `update_blip_memory_for_player(player_id: int)`:
- Baut Sensor-Quellen für diesen Spieler (Sterne + operative Stationen)
- Scannt alle feindlichen Transitflotten mit demselben Segment-Sensor-Algorithmus wie `_update_fog_of_war()`
- Speichert Detektionen in `_mp_blip_memory[player_id]`
- Bereinigt Einträge älter als Vorrunde für diesen Spieler

### 3.2 Aufruf in `game_session.gd`

```gdscript
func _state_for(pid: int) -> Dictionary:
    _game.update_system_memory_for_player(pid)
    if _fow_enabled:
        _game.update_blip_memory_for_player(pid)
    return GameStateSerializer.serialize_for_player(_game, pid, _fow_enabled)
```

Wird aufgerufen bei: Spielstart, nach Rundenauflösung, bei Reconnect.

### 3.3 Serialisierung (`game_state_serializer.gd`)

In `serialize_for_player()` (FoW-On-Pfad):
```gdscript
"fleet_blip_memory": _serialize_fleet_blip_memory(game._mp_blip_memory.get(player_id, {}))
```

Dasselbe Format wie Phase 2 (`px`/`py` floats). Kein `source_system_id`, kein `target_system_id`, keine Truppenzahl.

### 3.4 Client-Rekonstruktion (`main.gd`)

`_apply_network_state()` nutzt bereits `GameStateSerializer.restore_fleet_blip_memory()` aus Phase 2:
```gdscript
_fleet_blip_memory = GameStateSerializer.restore_fleet_blip_memory(
    state.get("fleet_blip_memory", {}), current_turn - 1)
```

Im MP-Pfad ist `fleet_blip_memory` jetzt in der Server-State enthalten → wird korrekt befüllt.

### Testkriterien Phase 3

- [x] Multiplayer: Blip erscheint auf Client wenn Feindflotte Sensorbereich passiert
- [x] Vorrundenblip (gedimmte Spielerfarbe) korrekt übertragen
- [x] Client kennt weder Quelle noch Ziel der detektierten Flotte
- [x] FoW-Off in MP: aktive Blips werden client-seitig aus `fleets_in_transit` generiert; Trail-Dim und Arrival-Dim gelten identisch wie in SP/Hotseat (EF-11a/EF-11b)
- [x] FoW-Off in MP: Server schreibt Arrival-Dim-Blip in `fleet_blip_memory` für Flotten, die in der nächsten Runde ankommen; `game_session` bereinigt Blip-Memory nach jedem Turn-Advance
- [x] Reconnect: Spieler erhält aktuellen Blip-Stand sofort

---

## Phase 4a — Patrouille: Datenmodell + Routing

**Ziel:** Patrouillflotten existieren und fliegen A↔W↔A, ohne UI oder Sensorfunktion.

### Änderungen `fleet.gd`

Neue Felder:
```gdscript
var is_patrol: bool = false
var waypoint: Vector2 = Vector2.ZERO
var outbound: bool = true   # true = A→W, false = W→A
```

`_fleet_key()` in `main.gd`: Patrol-Zweig ergänzen (Waypoint-Koordinaten statt
`target_system_id`).

`_get_fleet_segment()` in `main.gd`: Patrol-Zweig (outbound/inbound, waypoint).

### Änderungen `game_session.gd`

In `_resolve_transit()`: Bei Ankunft einer Patrouille am Wegpunkt:
- `outbound` umschalten
- Neue Transitzeit berechnen (Distanz waypoint→A)
- Flotte neu in `fleets_in_transit` einreihen

Bei Ankunft in A (inbound, `outbound == false` nach Umschalten):
- Patrouille erneut starten (outbound = true) — Dauerschleife
- Oder beenden, wenn der Spieler die Patrouille abgebrochen hat

### Testkriterien Phase 4a

- [ ] Patrouille fliegt A→W, dreht um, fliegt W→A, dreht um, …
- [ ] Patrouille trifft feindliches System direkt auf Route → normaler Kampf, Route endet
- [ ] `_get_fleet_segment()` liefert korrekte Positionen für beide Richtungen

---

## Phase 4b — Patrouille: FoW-Sichtfeld ✅ Implementiert

**Ziel:** Patrouille deckt Systeme im dunklen Raum auf (FoW-Sichtfeld um aktuelle Position).

### Änderungen `main.gd`

In `_update_fog_of_war()`, `update_system_memory_for_player()`: eigene Patrouillen zu
`scan_positions` hinzufügen. Position = Mitte des zurückgelegten Segments:

```gdscript
for fleet in fleets_in_transit:
    if fleet.is_patrol and fleet.owner_id == current_player:
        var seg = _get_fleet_segment(fleet)
        if not seg.is_empty():
            scan_positions.append(seg["start"].lerp(seg["end"], 0.5))
```

Gleiches Muster in `game_state_serializer.gd` `serialize_for_player()` für MP FoW-Filter.

### Testkriterien Phase 4b

- [ ] Patrouille deckt System auf, das bisher im Dunkeln lag
- [ ] Aufgedecktes System bleibt in `system_memory` (FoW-Memory), auch nachdem
      Patrouille weiterfliegt

---

## Phase 4c — Patrouille: Radar-Sensor ✅ Implementiert

**Ziel:** Patrouille detektiert feindliche Flotten in ihrem Sensorbereich. Zwei-Zonen-Sensorkonzept für Systemintelligenz (EF-17a).

### Änderungen `ship_types.gd`

```gdscript
const SENSOR_BASE_PATROL:       float = 40.0
const SENSOR_PER_SHIP_PATROL:   float = 1.2
const SENSOR_SIZE_RATIO_PATROL: float = 0.45
const PATROL_DETAIL_RATIO:      float = 0.4  # Inner detail zone fraction
```

### Zwei-Zonen-Sensorkonzept (EF-17a)

Patrol-FoW-Scan hat zwei konzentrische Zonen:

| Zone | Radius | Sternensystem-Intel |
|------|--------|---------------------|
| **Äußere Zone** | `sensor_r` | System sichtbar; Schiff-/Batterie-Zahlen als `"?"` |
| **Innere Zone** | `sensor_r × PATROL_DETAIL_RATIO` | Exakte Fighter/Bomber/Batterie-Zahlen in `system_memory` |

In `_update_fog_of_war()` und `update_system_memory_for_player()`:
```gdscript
var patrol_detail := false
for corridor in patrol_corridors:
    var d := _point_to_segment_distance(system.position, corridor["start"], corridor["end"])
    if d <= corridor["radius"]:
        system_visible = true
        if d <= corridor["radius"] * ShipTypes.PATROL_DETAIL_RATIO:
            patrol_detail = true
            break

# When writing system_memory for enemy systems:
if patrol_detail:
    # Exact intel: fighter_count, bomber_count, battery_count from system node
else:
    # "?" for ships, -1 for batteries (as before)
```

Visualisierung: zwei konzentrische Kreise bei Patrouille-Auswahl und Platzierungs-Vorschau.
Innerer Kreis: höhere Opazität (alpha 0.6 vs. 0.25), gleiche Spielerfarbe.

### Änderungen `main.gd`

In `_get_sensor_sources()` und `update_blip_memory_for_player()`: Patrol-Zweig ergänzt.
Position = Segment-Mittelpunkt (konsistent mit Phase 4b scan_positions).

Feindliche Patrouillen werden wie normale Transitflotten als Blips detektiert —
kein Sonderfall nötig, da der Scan alle feindlichen `fleets_in_transit` erfasst.

### Testkriterien Phase 4c

- [ ] Patrouille detektiert feindliche Transitflotte im dunklen Raum → Blip
- [ ] Patrouille-Sensorradius kleiner als Stern-Sensorradius bei gleicher Flottengröße
- [ ] Feindliche Patrouille fliegt an eigenem System vorbei → Blip sichtbar

---

## Phase 4d — Patrouille: UI ✅ Implementiert

**Ziel:** Spieler kann eine Patrouille entsenden (cyclic oder einmalig) und geordnet abbrechen.

---

### Design-Entscheidungen

**Cyclisch vs. einmalig:**
Eine Checkbox „Dauerpatrouille" im `patrol_panel` (default: an) steuert das neue Feld
`fleet.cyclic: bool`. Wenn an: Flotte dreht am Wegpunkt und zu Hause immer wieder um
(bisheriges Verhalten). Wenn aus: Flotte fliegt A→W→A einmal, landet dann wie eine normale
Flotte am Heimatstern.

**Abbrechen = geordnete Rückkehr:**
„Rückkehr anordnen" setzt `fleet.cyclic = false` für alle Patrouillen dieses Sterns.
Schiffe werden **nicht** sofort gutgeschrieben — die Flotte fliegt ihr aktuelles Bein
fertig und kommt dann nach Hause. Outbound-Flotten drehen noch am Wegpunkt um (Inbound-Bein
bleibt, aber dann kein erneutes Outbound mehr). Inbound-Flotten kommen beim nächsten
Zugende normal an. Der Button zeigt „Rückkehr anordnen" wenn cyclic, „(Rückkehr läuft)"
wenn bereits non-cyclic.

**Wie erkennt man den Heimatstern einer Patrouille?**
- Outbound-Bein: `fleet.source_system_id == system.system_id`
- Inbound-Bein:  `fleet.target_system_id == system.system_id`

**Bomber = besserer Scan, aber langsamer:**
Keine neue Mechanik nötig — die Sensor-Konstanten gewichten Bomber bereits mit
`signature = fighter_count + bomber_count × 1.5`, Bomber-Flotten sind durch `BOMBER_SPEED`
langsamer. Im `patrol_panel` wird ein Info-Label angezeigt, das bei Bomber-Anteil auf den
Tradeoff hinweist: _„Bomber: größerer Sensorradius, niedrigere Geschwindigkeit"_.

**Einstiegspunkt:** Button „Patrouille" in `action_panel`, sichtbar für eigene Sterne
mit verfügbaren Schiffen.

**Ablauf entsenden:**
1. Eigenen Stern anklicken → action_panel
2. „Patrouille" → `patrol_mode = true`, `patrol_panel` öffnet sich mit Slidern + Checkbox
3. Schiffzahl einstellen, „Dauerpatrouille"-Checkbox setzen, dann Karte anklicken
4. Waypoint W gesetzt → Patrouille startet sofort

**Ablauf geordnet abbrechen:**
1. Heimatstern anklicken → action_panel
2. „Rückkehr anordnen" → setzt `fleet.cyclic = false` für alle Patrouillen dieses Sterns
3. Schiffe kommen beim nächsten Heimankommen normal an, kein erneutes Starten

---

### Datenmodell-Erweiterung (`fleet.gd`)

```gdscript
var cyclic: bool = true   # true = Dauerpatrouille; false = einmalig (A→W→A, dann fertig)
```

In `to_dict()` / `from_dict()`: `cyclic` bei `is_patrol = true` mitserialisiseren.

**`_requeue_patrol_fleet()` in `main.gd` — Logik für non-cyclic:**

```gdscript
func _requeue_patrol_fleet(fleet: Fleet) -> void:
    # ... bestehende Logik zum Bein wechseln ...

    # Non-cyclic inbound-Bein: kein erneutes Starten nach Heimankunft
    # (wird in _process_turn_end behandelt, nicht hier)
```

**`_process_turn_end()` — Anpassung für non-cyclic:**

```gdscript
if fleet.is_patrol:
    if fleet.outbound or fleet.cyclic:
        # Bein wechseln und weiter in fleets_in_transit
        _requeue_patrol_fleet(fleet)
        remaining_fleets.append(fleet)
    else:
        # Non-cyclic, inbound, gerade angekommen → als normale Flotte landen
        fleet.is_patrol = false
        # fall-through zur normalen Ankunftsverarbeitung (Schiffe dem Stern gutschreiben)
    if fleet.is_patrol:
        continue
```

---

### Neue State-Variablen (`main.gd`)

```gdscript
var patrol_mode: bool = false
var patrol_source_system: StarSystem = null
```

---

### Neue UI-Elemente (`main.tscn`)

**In `action_panel` VBox — zwei neue Buttons:**
```
patrol_btn:        Button  „Patrouille"
cancel_patrol_btn: Button  „Rückkehr anordnen"  /  „(Rückkehr läuft)"
```

**Neues `patrol_panel: Panel`** (analog `send_panel`):
```
patrol_panel
└── VBox
    ├── TitleLabel                  „Patrouille entsenden"
    ├── InfoLabel                   „Klick auf Karte = Wegpunkt (ESC = Abbruch)"
    ├── FighterLabel                „Jäger: X"
    ├── patrol_fighter_slider       HSlider
    ├── BomberLabel                 „Bomber: X"           (hidden wenn 0)
    ├── patrol_bomber_slider        HSlider               (hidden wenn 0)
    ├── bomber_info_label           „Bomber: stärker Scan, langsamer"  (hidden wenn 0)
    ├── patrol_cyclic_check         CheckBox  „Dauerpatrouille"  (default: on)
    └── CancelButton                „Abbrechen"
```

---

### Neue / geänderte Funktionen (`main.gd`)

#### `_get_patrols_from_system(system_id: int) -> Array[Fleet]` — neu

```gdscript
func _get_patrols_from_system(system_id: int) -> Array[Fleet]:
    var result: Array[Fleet] = []
    for f in fleets_in_transit:
        if not f.is_patrol:
            continue
        if f.outbound and f.source_system_id == system_id:
            result.append(f)
        elif not f.outbound and f.target_system_id == system_id:
            result.append(f)
    return result
```

#### `_show_action_panel(system)` — erweitern

```gdscript
patrol_btn.visible = (system.owner_id == current_player
        and system.fighter_count + system.bomber_count > 0)

var patrols = _get_patrols_from_system(system.system_id)
cancel_patrol_btn.visible = system.owner_id == current_player and patrols.size() > 0
var returning = patrols.all(func(f): return not f.cyclic)
cancel_patrol_btn.text = "(Rückkehr läuft)" if returning else "Rückkehr anordnen"
cancel_patrol_btn.disabled = returning
```

#### `_on_patrol_pressed()` — neu

```gdscript
func _on_patrol_pressed() -> void:
    patrol_source_system = selected_system
    patrol_mode = true
    action_panel.visible = false
    patrol_fighter_slider.max_value = patrol_source_system.fighter_count
    patrol_fighter_slider.value = ceili(patrol_source_system.fighter_count / 2.0)
    patrol_bomber_slider.max_value = patrol_source_system.bomber_count
    patrol_bomber_slider.value = ceili(patrol_source_system.bomber_count / 2.0)
    var has_bombers := patrol_source_system.bomber_count > 0
    patrol_bomber_slider.visible = has_bombers
    bomber_info_label.visible = has_bombers
    patrol_cyclic_check.button_pressed = true
    patrol_panel.visible = true
    _position_panel_near_system(patrol_panel, patrol_source_system)
    queue_redraw()
```

#### `_on_cancel_patrol_pressed()` — neu

```gdscript
func _on_cancel_patrol_pressed() -> void:
    var patrols = _get_patrols_from_system(selected_system.system_id)
    for f in patrols:
        f.cyclic = false   # kein sofortiger Refund — Schiffe kommen selbst zurück
    _show_action_panel(selected_system)
    queue_redraw()
```

#### `_confirm_patrol(waypoint: Vector2)` — neu

```gdscript
func _confirm_patrol(waypoint: Vector2) -> void:
    var fighters := int(patrol_fighter_slider.value)
    var bombers  := int(patrol_bomber_slider.value)
    if fighters + bombers == 0:
        return
    var dist := patrol_source_system.global_position.distance_to(waypoint)

    var fleet := Fleet.new(current_player, fighters,
            patrol_source_system.system_id, -1, current_turn, dist, bombers)
    fleet.is_patrol = true
    fleet.waypoint  = waypoint
    fleet.outbound  = true
    fleet.cyclic    = patrol_cyclic_check.button_pressed

    patrol_source_system.fighter_count -= fighters
    patrol_source_system.bomber_count  -= bombers
    fleets_in_transit.append(fleet)

    patrol_mode = false
    patrol_panel.visible = false
    patrol_source_system = null
    queue_redraw()
```

#### `_unhandled_input()` — Karten-Klick

```gdscript
if patrol_mode and event is InputEventMouseButton:
    if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
        _confirm_patrol(get_global_mouse_position())
        get_viewport().set_input_as_handled()
        return
```

#### ESC-Behandlung

```gdscript
if patrol_mode:
    patrol_mode = false
    patrol_panel.visible = false
    patrol_source_system = null
    queue_redraw()
    return
```

---

### Zeichnen (`_draw()` / `_draw_patrol_routes()`) — neu

```gdscript
func _draw_patrol_routes() -> void:
    for fleet in fleets_in_transit:
        if not fleet.is_patrol or fleet.owner_id != current_player:
            continue
        var home_id := fleet.source_system_id if fleet.outbound else fleet.target_system_id
        var home_sys := _find_system_node(home_id)
        if home_sys == null:
            continue
        var a   := home_sys.global_position
        var w   := fleet.waypoint
        var col := players[fleet.owner_id].color

        # Gestrichelte Linie A↔W (gedimmt wenn non-cyclic = auf Rückkehr)
        var alpha := 0.35 if not fleet.cyclic else 0.55
        _draw_dashed_line(a, w, Color(col.r, col.g, col.b, alpha), 8.0, 6.0, 1.5)

        # Pfeilspitze am Waypoint
        _draw_arrow_head(w, (w - a).normalized(), Color(col.r, col.g, col.b, alpha + 0.15), 7.0)

        # Label: „P" (cyclic) oder „P→" (non-cyclic = Rückkehr)
        var label := "P" if fleet.cyclic else "P→"
        draw_string(get_theme_default_font(), a.lerp(w, 0.5) + Vector2(6, -4),
                label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)

# Hilfsfunktionen (neu anlegen falls nicht vorhanden):
# _draw_dashed_line(from, to, color, dash, gap, width)
# _draw_arrow_head(tip, dir, color, size)
```

`_draw_patrol_routes()` in `_draw()` nach `_draw_fleet_arrows()` aufrufen.

---

### Vorschau während Patrol-Modus

In `_draw()`, wenn `patrol_mode == true`:
```gdscript
if patrol_mode and patrol_source_system != null:
    var mouse := get_global_mouse_position()
    _draw_dashed_line(patrol_source_system.global_position, mouse,
            Color(1, 1, 1, 0.4), 8.0, 6.0, 1.5)
```

`_process()` ruft `queue_redraw()` auf während `patrol_mode == true` (Maus-Tracking).

---

### Serialisierung

`fleet.cyclic` wird in `to_dict()` / `from_dict()` mitgenommen (Teil des
`is_patrol`-Blocks in Phase 4a). Kein separater Aufwand außer dem neuen Feld.

---

### Testkriterien Phase 4d

- [ ] Wegpunkt per Klick setzen, Patrouille startet — Schiffe vom Stern abgezogen
- [ ] Dauerpatrouille (cyclic): Flotte dreht am Waypoint und zu Hause immer wieder um
- [ ] Einmalige Patrouille (cyclic aus): Flotte fliegt A→W→A, landet dann am Heimatstern
- [ ] Gestrichelte Linie A↔W in Spielerfarbe + „P"-Label (cyclic) bzw. „P→" (Rückkehr)
- [ ] Non-cyclic: Linie gedimmt, kein erneutes Outbound nach Heimankunft
- [ ] Vorschaulinie folgt Maus während patrol_mode aktiv
- [ ] ESC bricht patrol_mode ab, Schiffe bleiben am Stern
- [ ] „Rückkehr anordnen" setzt cyclic = false — Schiffe kommen selbst zurück, kein Sofortrefund
- [ ] Button zeigt „(Rückkehr läuft)" und ist deaktiviert wenn bereits non-cyclic
- [ ] Mehrere Patrouillen desselben Sterns möglich und gleichzeitig sichtbar
- [ ] Bomber-Info-Label erscheint wenn Bomber im Slider; Scan/Geschwindigkeit-Tradeoff
- [ ] Patrouille wird korrekt gespeichert/geladen inkl. cyclic-Flag

---

## Phase 5a — Abfangen: Datenmodell + Kollision ✅ Implementiert

**Ziel:** Abfangflotten existieren, Kollisionserkennung im freien Raum funktioniert.
Noch kein UI; Abfangflotten per Code/Debug-Eingabe erstellen.

### Änderungen `fleet.gd`

Neue Felder:
```gdscript
var is_intercept: bool = false
var intercept_pos: Vector2 = Vector2.ZERO
var intercept_turn: int = 0
```

### Neue Hilfsfunktion (`game_session.gd`)

Segment-zu-Segment-Mindestabstand (für Kollisionserkennung):
```gdscript
func _seg_seg_distance(a1: Vector2, a2: Vector2, b1: Vector2, b2: Vector2) -> float:
    # Minimum der vier Punkt-Segment-Abstände + Segment-Schnittpunkt-Check
```

### Kollisionserkennung in `_resolve_transit()` (`game_session.gd`)

Pro Runde:
```gdscript
for intercept_fleet in intercept_fleets:
    for target_fleet in enemy_fleets:
        var seg_i = _get_fleet_segment(intercept_fleet)
        var seg_t = _get_fleet_segment(target_fleet)
        if _seg_seg_distance(seg_i.start, seg_i.end, seg_t.start, seg_t.end) \
           <= ShipTypes.INTERCEPT_RADIUS:
            _resolve_free_space_combat(intercept_fleet, target_fleet)
```

Kampf ohne Defender-Bonus. Ergebnis: Zielflotte fliegt weiter (wenn gewonnen),
Abfangflotte immer vernichtet.

Wenn `intercept_turn` erreicht ohne Treffer: Abfangflotte vernichtet.

### Testkriterien Phase 5a

- [ ] Abfangflotte trifft Patrouille an korrekter Koordinate → Kampf, beide vernichtet
      (oder Patrouille fliegt weiter wenn sie gewinnt)
- [ ] Abfangflotte verfehlt → nach `intercept_turn` vernichtet
- [ ] Kein Defender-Bonus im Kampf

---

## Phase 5b — Abfangen: UI ✅ Implementiert

**Ziel:** Spieler kann eine Abfangflotte zu einer Kartenkoordinate schicken.

### Änderungen `main.gd` + `main.tscn`

- Neuer Modus: „Abfangflotte entsenden" (z.B. aus System-Popup heraus)
- Klick auf Karte = Zielkoordinate; `intercept_turn` wird automatisch aus
  Distanz / Geschwindigkeit berechnet und angezeigt
- Abfangflotte auf Karte: Pfeil zum Koordinatenpunkt, ohne Zielsystem-Label
- Hinweis in UI: „Abfangflotte kehrt nicht zurück"

### Testkriterien Phase 5b

- [ ] Abfangflotte per Klick entsenden, `intercept_turn` korrekt berechnet
- [ ] Abfangflotte auf Karte sichtbar (unterscheidbar von normaler Transit- und Patrouillflotte)
- [ ] Spieler erhält Feedback wenn Abfangflotte vernichtet wird (Meldung/Event)

---

## Abhängigkeiten zwischen Phasen

```
Phase 1 (Blips)
    ↓
Phase 2 (Save/Load)   Phase 3 (Multiplayer)
    ↓                      ↓
Phase 4a (Patrol Routing)
    ↓
Phase 4b (FoW)   Phase 4c (Radar)
    ↓                  ↓
         Phase 4d (UI)
              ↓
         Phase 5a (Interception Logic)
              ↓
         Phase 5b (Interception UI)
```

Phase 2 und 3 können parallel zu 4a entwickelt werden.
Phase 4b und 4c können parallel entwickelt werden.

---

## Betroffene Dateien (Gesamtübersicht)

| Datei | Phasen |
|-------|--------|
| `ship_types.gd` | 1, 4c |
| `scripts/main.gd` | 1, 2, 4b, 4c, 4d, 5b |
| `scripts/fleet.gd` | 4a, 5a |
| `scripts/game_session.gd` | 3, 4a, 5a |
| `scripts/game_state_serializer.gd` | 3 |
| `scenes/main.tscn` | 4d, 5b |
| `REQUIREMENTS.md` | nach jeder Phase |
