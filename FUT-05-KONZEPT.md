# FUT-05 Konzept: Feindliche Flotten sichtbar auf der Karte

> Status: Konzept — nicht implementiert

---

## Motivation

FUT-02 zeigt eigene Flotten als farbige Pfeile auf der Karte (Abfahrt → Ziel, mit Truppenzahl).
FUT-05 erweitert das um **feindliche Flotten innerhalb der eigenen Sichtweite** — ein taktisch
wichtiger Info-Layer: „Kommt da gerade eine Angriffswelle auf mein System zu?"

---

## Sichtbarkeitsregel

Eine feindliche Flotte ist für Spieler P sichtbar, wenn mindestens eine der folgenden Bedingungen
erfüllt ist:

| Bedingung | Erläuterung |
|-----------|-------------|
| `fleet.source_system_id ∈ visible_systems(P)` | Abflugort liegt im Sichtbereich |
| `fleet.target_system_id ∈ visible_systems(P)` | Zielort liegt im Sichtbereich |
| FoW deaktiviert (`game_fow_enabled == false`) | Alle Flotten immer sichtbar |

**Sichtbereich** entspricht der FoW-Definition: alle Systeme in einem Radius von
`UniverseGenerator.MAX_SYSTEM_DISTANCE` (250 px) um eigene Systeme + operative Stationen.
Gleiche Logik wie `_update_fog_of_war()`, kein neues Konzept.

### Was wird *nicht* gezeigt

- Flotten, deren Abflug- **und** Zielort außerhalb des Sichtbereichs liegen.
- Flotten, die durch den Sichtbereich **durchfliegen** ohne Start/Ziel dort zu haben — kein
  Korridor-Tracking, zu komplex für den Mehrwert.

---

## Visuelles Design

### Eigene vs. feindliche Pfeile

| Eigenschaft | Eigene Flotte | Feindliche Flotte |
|-------------|--------------|-------------------|
| Farbe | `ARROW_COLORS[turns_remaining]` | `ARROW_COLORS[turns_remaining]` |
| Alpha | `FLEET_ARROW_ALPHA = 0.6` | `FLEET_ARROW_ENEMY_ALPHA = 0.35` |
| Linienbreite | `FLEET_ARROW_WIDTH = 2.0` px | `FLEET_ARROW_WIDTH = 2.0` px (gleich) |
| Pfeilspitze | gefüllt | gefüllt (gleiche Form) |
| Truppenzahl | `xF yB` am Mittelpunkt | `xF yB` am Mittelpunkt (gleich) |

Die Farbcodierung (Cyan=1 Runde, Grün=2, Gelb=3, Orange=4, Rot=5+) gilt für eigene wie feindliche
Flotten — die Warndringlichkeit ist für beide identisch. Der niedrigere Alpha-Wert (0.35 vs. 0.6)
signalisiert auf einen Blick „das ist nicht meins".

**Keine gestrichelten Linien** — Godot's `draw_line()` unterstützt kein natives Dashing,
manuelle Segmentierung lohnt sich für diesen Mehrwert nicht.

---

## Implementierung

### Übersicht geänderter Dateien

| Datei | Änderung |
|-------|----------|
| `scripts/main.gd` | Neue Konstante + Variable, 3 Funktionen angepasst |
| `REQUIREMENTS.md` | EF-01–EF-08 hinzufügen, FUT-05 auf ✅ Done setzen |

`game_state_serializer.gd`, `fleet.gd`, `game_session.gd` — **keine Änderungen nötig**.
Der Serializer sendet feindliche Flotten in `serialize_for_player()` bereits korrekt
(Zeile 97: `visible_ids.has(target) or visible_ids.has(source)`).

---

### 1. Neue Konstante und Variable (`main.gd`)

```gdscript
# Neue Konstante im Konstantenblock bei FLEET_ARROW_ALPHA:
const FLEET_ARROW_ENEMY_ALPHA: float = 0.35

# Neue Instanzvariable (bei den anderen var-Deklarationen am Dateianfang):
var _fow_visible_system_ids: Dictionary = {}   # system_id -> true, für current_player
```

---

### 2. `_update_fog_of_war()` — Cache befüllen (`main.gd`)

Der Cache `_fow_visible_system_ids` wird am Anfang der Funktion geleert und beim Durchlauf
mit allen sichtbaren Systemen befüllt. Dadurch muss `_draw_fleet_arrows()` keinen eigenen
FoW-Scan machen.

```gdscript
func _update_fog_of_war() -> void:
    _fow_visible_system_ids.clear()          # <-- NEU, ganz oben

    # FoW-Off: alle Systeme sichtbar
    if not game_fow_enabled:
        if not system_memory.has(current_player):
            system_memory[current_player] = {}
        for system in systems:
            system.show_system()
            _fow_visible_system_ids[system.system_id] = true   # <-- NEU
            system_memory[current_player][system.system_id] = { ... }
        return

    # FoW-On: bestehende Logik, im `if system_visible:`-Zweig ergänzen:
    if system_visible:
        _fow_visible_system_ids[system.system_id] = true       # <-- NEU
        system.show_system()
        ...
```

---

### 3. `_apply_network_state()` — Cache im Multiplayer-Pfad befüllen (`main.gd`)

Im MP-Pfad wird `_update_fog_of_war()` nie aufgerufen (der Server übernimmt die Filterung).
Damit `_draw_fleet_arrows()` denselben Cache nutzen kann, wird er aus dem empfangenen State
rekonstruiert: alle Systeme die **nicht** `fow_remembered` sind, gelten als sichtbar.

```gdscript
func _apply_network_state(state: Dictionary) -> void:
    # ... (bestehende Wiederherstellung: system_memory, standing_orders) ...

    _fow_visible_system_ids.clear()   # <-- NEU
    for sd in state["systems"]:
        if not sd.get("fow_remembered", false):
            _fow_visible_system_ids[sd["system_id"]] = true   # <-- NEU

    # ... (restliche bestehende Logik unverändert) ...
```

---

### 4. `_draw_fleet_arrows()` — Feindflotten zeichnen (`main.gd`)

Die bestehende Funktion überspringt alle Nicht-Eigentümer-Flotten mit `continue`. Das wird
durch eine FoW-Prüfung ersetzt. Das eigentliche Zeichnen (Linie, Pfeilspitze, Label) ist
identisch für eigene und feindliche Flotten — nur der Alpha-Wert unterscheidet sich.

```gdscript
func _draw_fleet_arrows() -> void:
    for fleet in fleets_in_transit:
        var is_own: bool = fleet.owner_id == current_player

        if not is_own:
            # Feindflotte nur zeichnen wenn in Sichtweite
            var fow_visible: bool = not game_fow_enabled \
                or _fow_visible_system_ids.has(fleet.target_system_id) \
                or _fow_visible_system_ids.has(fleet.source_system_id)
            if not fow_visible:
                continue

        var source_pos = _get_entity_position(fleet.source_system_id)
        var target_pos = _get_entity_position(fleet.target_system_id)
        if source_pos == Vector2.ZERO or target_pos == Vector2.ZERO:
            continue

        # ... (Interpolation, arrow_end-Berechnung — unverändert) ...

        var base_alpha: float = FLEET_ARROW_ALPHA if is_own else FLEET_ARROW_ENEMY_ALPHA
        var color_index = clampi(turns_remaining - 1, 0, ARROW_COLORS.size() - 1)
        var arrow_color = Color(ARROW_COLORS[color_index], ARROW_COLORS[color_index].a * base_alpha)

        # ... (Linie, Pfeilspitze, Label — Code unverändert) ...
```

---

## Multiplayer-Besonderheit

Der `GameStateSerializer` sendet feindliche Flotten bereits korrekt gefiltert an den Client
(eigene Flotten immer, feindliche nur wenn `source` oder `target` in `visible_ids` liegt).
`fleets_in_transit` enthält am Client also **nur die sichtbaren** Flotten.

Der Cache `_fow_visible_system_ids` wird in `_apply_network_state()` trotzdem befüllt
(Systeme ohne `fow_remembered`-Flag), sodass `_draw_fleet_arrows()` dieselbe Logik verwendet
wie im Einzelspieler-Pfad — ohne Sonderfall für MP.

---

## Hotseat

Im Hotseat-Modus wechselt `current_player` bei jedem Rundenende. `_update_fog_of_war()` wird
pro Spieler aufgerufen und befüllt `_fow_visible_system_ids` neu. Die Pfeil-Sichtbarkeit passt
sich automatisch an — kein gesonderter Hotseat-Pfad nötig.

---

## Nicht im Scope

- **Flotten, die ein Sichtbereichssystem durchqueren** ohne dort zu starten/enden. Würde
  Strecken-Interpolation gegen Sichtkreise erfordern — Aufwand nicht gerechtfertigt.
- **Letzter bekannter Ort** (FoW-Memory für Flotten). Flotten sind mobil; ein "erinnerte
  Position" wäre nach einer Runde irreführend. Out of scope.
- **Eigene Alarmierung** bei feindlicher Flotte auf Kurs. Notification-System ist separates
  Feature.

---

## Requirements (EF-01 – EF-08)

Werden in `REQUIREMENTS.md` unter `## Enemy Fleet Visibility (FUT-05)` eingetragen.

| ID    | Requirement |
|-------|-------------|
| EF-01 | Eine feindliche Flotte ist auf der Karte sichtbar, wenn ihr Abflugsystem oder ihr Zielsystem im Sichtbereich des aktuellen Spielers liegt (`MAX_SYSTEM_DISTANCE`) |
| EF-02 | Der Sichtbereich nutzt dieselbe Definition wie das FoW-System: Radius `MAX_SYSTEM_DISTANCE` um eigene Systeme + operative Stationen |
| EF-03 | Truppenzahlen werden auf feindlichen Flottenpfeilen identisch zu eigenen angezeigt (`xF yB`-Label am Pfeilmittelpunkt) |
| EF-04 | Feindliche Flottenpfeile verwenden `FLEET_ARROW_ENEMY_ALPHA = 0.35` (vs. 0.6 bei eigenen), gleiche Farb- und Formsprache |
| EF-05 | Bei deaktiviertem FoW (`game_fow_enabled = false`) sind alle feindlichen Flotten unabhängig vom Sichtbereich sichtbar |
| EF-06 | Im Hotseat-Modus wird die Sichtbarkeit pro Spieler evaluiert (FoW-Regeln greifen wie im Einzelspieler) |
| EF-07 | Im Multiplayer sendet der Server bereits gefilterte Flottenlisten; der Client rekonstruiert `_fow_visible_system_ids` aus dem empfangenen State (Systeme ohne `fow_remembered`-Flag) |
| EF-08 | `_fow_visible_system_ids` wird in `_update_fog_of_war()` (SP/Hotseat) und `_apply_network_state()` (MP) aktualisiert; `_draw_fleet_arrows()` liest ausschließlich diesen Cache |

---

## Verifikation

1. **SP, FoW an:** Eigenes System A in Reichweite von feindlichem System B. Feind schickt Flotte
   von B nach C (C außerhalb Sichtweite). → Pfeil sichtbar (Abflug B liegt in Sichtweite).
2. **SP, FoW an:** Feind schickt Flotte zwischen zwei Systemen, die beide außerhalb des
   Sichtbereichs liegen. → Kein Pfeil.
3. **FoW aus:** Alle feindlichen Flotten sichtbar, unabhängig von Position.
4. **Hotseat:** Spieler 0 und Spieler 1 haben unterschiedliche Sichtbereiche. Nach Rundenwechsel
   sieht jeweils nur der aktive Spieler seine sichtbaren Feindflotten.
5. **Multiplayer, FoW an:** Client empfängt vom Server nur Flotten mit source/target im
   Sichtbereich. `_apply_network_state()` befüllt Cache. `_draw_fleet_arrows()` zeichnet alle
   empfangenen Flotten (eigene + feindliche).
6. **Alpha-Unterschied:** Feindpfeile sind deutlich transparenter als eigene Pfeile.
