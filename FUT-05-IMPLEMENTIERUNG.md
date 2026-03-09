# FUT-05 Implementierungsplan: Konzept B (stufenweise)

> Referenz: FUT-05-KONZEPT-B.md
> Jede Phase ist einzeln testbar und hinterlässt das Spiel in einem spielbaren Zustand.

---

## Übersicht

| Phase | Inhalt | Scope |
|-------|--------|-------|
| 1 | Stationäre Radar-Blips (SP/Hotseat) | main.gd |
| 2 | Save/Load für Blip-Memory | main.gd, local_backend.gd |
| 3 | Multiplayer-Blips | game_state_serializer.gd, game_session.gd |
| 4a | Patrouille: Datenmodell + Routing | fleet.gd, game_session.gd | ✅ |
| 4b | Patrouille: FoW-Sichtfeld | main.gd | ✅ |
| 4c | Patrouille: Radar-Sensor | main.gd | ✅ |
| 4d | Patrouille: UI | main.gd, main.tscn |
| 5a | Abfangen: Datenmodell + Kollision | fleet.gd, game_session.gd |
| 5b | Abfangen: UI | main.gd, main.tscn |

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

**Ziel:** Patrouille detektiert feindliche Flotten in ihrem Sensorbereich.

### Änderungen `ship_types.gd`

Bereits vorhanden (eingetragen bei Phase 1):
```gdscript
const SENSOR_BASE_PATROL:       float = 40.0
const SENSOR_PER_SHIP_PATROL:   float = 1.2
const SENSOR_SIZE_RATIO_PATROL: float = 0.45
```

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

## Phase 4d — Patrouille: UI

**Ziel:** Spieler kann eine Patrouille mit Wegpunkt-Klick auf der Karte entsenden.

### Änderungen `main.gd` + `main.tscn`

- Neuer Modus: „Patrouille entsenden" (Button im System-Popup oder separater Modus)
- Nach Klick auf System: Modus aktivieren, nächster Klick auf Karte = Wegpunkt W
- Patrouillengröße konfigurieren (wie beim normalen Flottenversand)
- Patrouille auf der Karte darstellen: z.B. gestrichelter Pfeil A↔W mit „P"-Label
- Patrouille abbrechen: Button im System-Popup

### Testkriterien Phase 4d

- [ ] Wegpunkt per Klick setzen, Patrouille startet
- [ ] Patrouille auf Karte erkennbar (visuell unterscheidbar von Transitflotte)
- [ ] Patrouille abbrechbar; Schiffe kehren nach A zurück (oder bleiben in A, je nach Design)

---

## Phase 5a — Abfangen: Datenmodell + Kollision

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

## Phase 5b — Abfangen: UI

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
