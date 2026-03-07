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
| 4a | Patrouille: Datenmodell + Routing | fleet.gd, game_session.gd |
| 4b | Patrouille: FoW-Sichtfeld | main.gd |
| 4c | Patrouille: Radar-Sensor | main.gd |
| 4d | Patrouille: UI | main.gd, main.tscn |
| 5a | Abfangen: Datenmodell + Kollision | fleet.gd, game_session.gd |
| 5b | Abfangen: UI | main.gd, main.tscn |

---

## Phase 1 — Stationäre Radar-Blips (SP/Hotseat)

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
const FLEET_BLIP_COLOR_NOW:      Color = Color(1.0, 0.5, 0.5, 0.85)
const FLEET_BLIP_COLOR_PREV:     Color = Color(0.6, 0.6, 0.6, 0.45)
const INTERCEPT_RADIUS:          float = 25.0   # für Phase 5, jetzt schon eintragen
```

### 1.2 Neue Variable und Hilfsfunktionen (`main.gd`)

- `var _fleet_blip_memory: Dictionary = {}`
- `_fleet_key(fleet)` — normaler Transit-Zweig (ohne Patrol)
- `_fleet_size_hint(signature)` — Kategorien klein/mittel/groß/massiv
- `_closest_point_on_segment(p, a, b)` — Punkt nächster Annäherung
- `_get_fleet_segment(fleet)` — Transit-Zweig (source→target system)
- `_get_sensor_sources()` — Sterne + Stationen (Patrol-Zweig folgt Phase 4c)

### 1.3 Integration in `_update_fog_of_war()` (`main.gd`)

Am Ende der Funktion, nach dem System-FoW-Loop:

```gdscript
if game_fow_enabled:
    # Radar-Scan für feindliche Transitflotten
    var sources = _get_sensor_sources()
    for fleet in fleets_in_transit:
        if fleet.owner_id == current_player or fleet.is_patrol:
            continue
        # ... Segment-Sensor-Prüfung, Memory-Eintrag setzen
else:
    # FoW-Off: alle Feindflotten als Blips ohne Radius-Check
    for fleet in fleets_in_transit:
        if fleet.owner_id == current_player or fleet.is_patrol:
            continue
        # ... Memory-Eintrag mit seg["end"] setzen
```

Memory-Cleanup (ältere als Vorrunde) am Ende derselben Funktion.

### 1.4 Blips zeichnen (`main.gd`)

In `_draw_fleet_arrows()` oder eigenem `_draw_fleet_blips()`:

```gdscript
for key in _fleet_blip_memory:
    var e = _fleet_blip_memory[key]
    if e["turn"] == current_turn:
        draw_circle(e["pos"], ShipTypes.FLEET_BLIP_RADIUS, ShipTypes.FLEET_BLIP_COLOR_NOW)
    elif e["turn"] == current_turn - 1:
        draw_circle(e["pos"], ShipTypes.FLEET_BLIP_RADIUS * 0.8, ShipTypes.FLEET_BLIP_COLOR_PREV)
```

### 1.5 Tooltip (`main.gd`)

In `_on_map_mouse_moved()` (o.ä.): bei Mausnähe zu einem Blip-Eintrag
Tooltip-Text aus `size_hint` ableiten (siehe Konzept-B-Tabelle).

### Testkriterien Phase 1

- [ ] Große Feindflotte (80 Schiffe) fliegt an eigenem Stern vorbei → roter Blip
- [ ] Kleine Feindflotte (5 Schiffe) → kein Blip (Radius zu klein)
- [ ] Zwei aufeinanderfolgende Runden im Sensorbereich → grauer + roter Blip
- [ ] Station detektiert Flotte, die Stern nicht erkennen würde
- [ ] FoW-Off → alle Feindflotten als Blips ohne Radius-Check
- [ ] Nach 2 Runden ohne Detektion: Memory-Eintrag bereinigt, kein Blip mehr
- [ ] Tooltip zeigt korrekte Größenkategorie

---

## Phase 2 — Save/Load für Blip-Memory

**Ziel:** Blips überleben Speichern und Laden.

### Änderungen

`_fleet_blip_memory` in den Spielstand serialisieren. Beim Laden: Einträge mit
`turn < current_turn - 1` verwerfen (sie wären beim nächsten Zug ohnehin abgelaufen).

Format im Save-Dict:
```json
"fleet_blip_memory": {
  "2_5_8_3": {"pos": [340.0, 215.0], "turn": 7, "size_hint": "mittel"}
}
```

### Testkriterien Phase 2

- [ ] Spiel speichern, laden → Blips der Vorrunde noch sichtbar
- [ ] Blips älter als Vorrunde werden beim Laden verworfen

---

## Phase 3 — Multiplayer-Blips

**Ziel:** Blips funktionieren im Multiplayer; Server berechnet Sensorergebnis,
Client erhält nur `detected_pos` + `size_hint`.

### 3.1 Server-seitige Blip-Berechnung (`game_session.gd`)

Neue Datenstruktur in `GameSession`:
```gdscript
var _blip_history: Dictionary = {}   # player_id → { fleet_key → {pos, turn, size_hint} }
```

Nach Rundenauflösung: für jeden Spieler Sensorberechnung durchführen,
`_blip_history` aktualisieren (aktuell + Vorrunde behalten, ältere verwerfen).

### 3.2 Serialisierung (`game_state_serializer.gd`)

Im Spieler-State: erkannte Feindflotten als Blip-Einträge senden:
```json
"fleet_blips": [
  {"key": "2_5_8_3", "pos": [340.0, 215.0], "turn": 7, "size_hint": "mittel"}
]
```

Kein `source_system_id`, kein `target_system_id`, keine Truppenzahl.

### 3.3 Client-Rekonstruktion (`main.gd`)

In `_apply_network_state()`:
```gdscript
_fleet_blip_memory.clear()
for entry in state.get("fleet_blips", []):
    _fleet_blip_memory[entry["key"]] = {
        "pos": Vector2(entry["pos"][0], entry["pos"][1]),
        "turn": entry["turn"],
        "size_hint": entry["size_hint"],
    }
```

### Testkriterien Phase 3

- [ ] Multiplayer: Blip erscheint auf Client wenn Feindflotte Sensorbereich passiert
- [ ] Vorrundenblip korrekt übertragen
- [ ] Client kennt weder Quelle noch Ziel der detektierten Flotte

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

## Phase 4b — Patrouille: FoW-Sichtfeld

**Ziel:** Patrouille deckt Systeme im dunklen Raum auf (FoW-Sichtfeld um aktuelle Position).

### Änderungen `main.gd`

In `_update_fog_of_war()`: eigene Patrouillen zu `scan_positions` hinzufügen.
Position = Mitte des zurückgelegten Segments (konsistent mit Radar-Sweep):

```gdscript
for fleet in fleets_in_transit:
    if fleet.owner_id == current_player and fleet.is_patrol:
        var seg = _get_fleet_segment(fleet)
        if not seg.is_empty():
            scan_positions.append(seg["start"].lerp(seg["end"], 0.5))
```

### Testkriterien Phase 4b

- [ ] Patrouille deckt System auf, das bisher im Dunkeln lag
- [ ] Aufgedecktes System bleibt in `system_memory` (FoW-Memory), auch nachdem
      Patrouille weiterfliegt

---

## Phase 4c — Patrouille: Radar-Sensor

**Ziel:** Patrouille detektiert feindliche Flotten in ihrem Sensorbereich.

### Änderungen `ship_types.gd`

```gdscript
const SENSOR_BASE_PATROL:      float = 40.0
const SENSOR_PER_SHIP_PATROL:  float = 1.2
const SENSOR_SIZE_RATIO_PATROL: float = 0.45
```

### Änderungen `main.gd`

In `_get_sensor_sources()`: Patrol-Zweig ergänzen (bereits im Konzept beschrieben).

In `_fleet_key()`: `is_patrol`-Check bereits aus Phase 4a vorhanden.

Feindliche Patrouillen werden wie normale Transitflotten als Blips detektiert —
kein Sonderfall nötig, da der Scan alle feindlichen Flotten erfasst.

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
