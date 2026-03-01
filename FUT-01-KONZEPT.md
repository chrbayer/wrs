# FUT-01 Konzept: Spielstand speichern und laden

> Status: Konzept — noch nicht implementiert

---

## 1. Ziele

- Spielstand im Single-Player jederzeit manuell speichern und laden
- Automatisches Speichern am Ende jedes Zugs (Auto-Save)
- Versioniertes Format: ältere Spielstände werden bei Spielaktualisierungen automatisch konvertiert
- Multiplayer-Save als Phase-2-Option: Server speichert, Spieler können Session wiederaufnehmen

---

## 2. Dateiformat

**JSON**, da `GameStateSerializer` bereits alle Spielobjekte in JSON-kompatible Dictionaries serialisiert.
Godot schreibt Dateien unter `user://` — das mappt plattformabhängig auf das richtige Verzeichnis
(z. B. `~/.local/share/godot/app_userdata/Weltraumschlacht/` unter Linux).

### Envelope (äußere Struktur)

```json
{
  "save_version": 1,
  "game_version": "2026-03-01",
  "timestamp": 1741000000,
  "slot_name": "Auto-Save",
  "state": { ... }
}
```

| Feld | Typ | Bedeutung |
|---|---|---|
| `save_version` | int | Interne Versionsnummer des Speicherformats (nicht die Spielversion) |
| `game_version` | string | Spielversion zum Zeitpunkt des Speicherns (für Fehlerreporting) |
| `timestamp` | int | Unix-Timestamp (`Time.get_unix_time_from_system()`) |
| `slot_name` | string | Anzeigename im Lade-Dialog |
| `state` | dict | Ausgabe von `GameStateSerializer.serialize()` |

Das `state`-Feld enthält exakt die Struktur, die der Serializer bereits für das Multiplayer-Netzwerkprotokoll erzeugt — kein neuer Code für die eigentliche Datenserialisierung nötig.

---

## 3. Spielstände (Slots)

```
user://saves/
  autosave.json       — Automatisch überschrieben nach jedem Zug
  slot_1.json         — Manuelle Speicherslots 1–5
  slot_2.json
  slot_3.json
  slot_4.json
  slot_5.json
```

5 manuelle Slots sind für ein Rundenspiel ausreichend. Der Auto-Save-Slot ist immer vorhanden.

---

## 4. Versionierung und Kompatibilität

### 4.1 Save-Versionsnummer

Eine eigenständige `SAVE_VERSION: int`-Konstante in `ship_types.gd` (Konvention: alle Konstanten dort).
Sie ist **unabhängig von der Spielversion** und wird nur erhöht, wenn das `state`-Format sich
inkompatibel ändert — also wenn:

- ein Pflichtfeld hinzukommt oder entfernt wird,
- ein Feld umbenannt oder umstrukturiert wird,
- eine Enum-Wertereihe neu nummeriert wird.

Rein additive Änderungen (neues optionales Feld mit Default) erfordern **keine** Versionserhöhung,
da der Serializer bereits mit `get("field", default)` arbeitet.

```
SAVE_VERSION: int = 1   (aktuell, in ship_types.gd)
```

### 4.2 Migrationskette

Beim Laden wird der gespeicherte `save_version`-Wert mit `SAVE_VERSION` verglichen.
Ist er älter, durchläuft das `state`-Dictionary eine Kette von Migrationsfunktionen:

```
v1 → v2 → v3 → ... → SAVE_VERSION
```

Jede Funktion bekommt das Dictionary der Vorgängerversion und gibt das der Nachfolgerversion zurück.
So kann jeder Spielstand schrittweise auf die aktuelle Version angehoben werden.

### 4.3 Neue Datei: `scripts/save_migrator.gd`

```gdscript
class_name SaveMigrator
extends RefCounted

## Kettenmigration: bringt state-Dict von 'from_version' auf SAVE_VERSION.
## Gibt das konvertierte Dict zurück, oder null bei unüberbrückbarer Inkompatibilität.
static func migrate(data: Dictionary) -> Dictionary:
    var v: int = data.get("save_version", 0)
    while v < ShipTypes.SAVE_VERSION:
        match v:
            0: data = _v0_to_v1(data)
            1: data = _v1_to_v2(data)
            # ...
        if data.is_empty():
            return {}   # Migration fehlgeschlagen
        v += 1
        data["save_version"] = v
    return data

## Beispiel: v0 hatte kein 'standing_orders'-Feld
static func _v0_to_v1(data: Dictionary) -> Dictionary:
    if not data["state"].has("standing_orders"):
        data["state"]["standing_orders"] = {}
    return data
```

### 4.4 Wenn Migration nicht möglich ist

Zwei Fälle, die bewusst **nicht** migriert werden:

| Fall | Beispiel | Verhalten |
|---|---|---|
| **Zu alt** | `save_version < MIN_SUPPORTED_VERSION` | Fehlermeldung + Spielstand verwerfen |
| **Strukturbruch** | Karte komplett neu generiert, System-IDs nicht mehr kompatibel | `migrate()` gibt `{}` zurück → Fehlermeldung |

`MIN_SUPPORTED_VERSION` ist ebenfalls eine Konstante in `ship_types.gd`. Solange keine
inkompatiblen Änderungen gemacht wurden, gilt `MIN_SUPPORTED_VERSION = 1`.

---

## 5. Single-Player — Implementierung (Phase 1)

### 5.1 Speichern

```gdscript
func save_game(slot: String) -> void:
    var state = GameStateSerializer.serialize(self)
    var envelope = {
        "save_version": ShipTypes.SAVE_VERSION,
        "game_version": ShipTypes.GAME_VERSION,
        "timestamp": int(Time.get_unix_time_from_system()),
        "slot_name": slot,
        "state": state,
    }
    var path = "user://saves/%s.json" % slot
    DirAccess.make_dir_recursive_absolute("user://saves")
    var f = FileAccess.open(path, FileAccess.WRITE)
    f.store_string(JSON.stringify(envelope, "\t"))
```

Wird aufgerufen:
- Manuell über Menü-Button „Speichern" (Slot 1–5 wählbar)
- Automatisch am Ende jedes Zugs in `_process_turn_end()` → Slot `autosave`

### 5.2 Laden

```gdscript
func load_game(slot: String) -> bool:
    var path = "user://saves/%s.json" % slot
    if not FileAccess.file_exists(path):
        return false
    var f = FileAccess.open(path, FileAccess.READ)
    var envelope = JSON.parse_string(f.get_as_text())
    if envelope == null:
        _show_error("Spielstand ist beschädigt.")
        return false

    var sv: int = envelope.get("save_version", 0)
    if sv > ShipTypes.SAVE_VERSION:
        _show_error("Spielstand wurde mit einer neueren Spielversion erstellt.")
        return false

    var migrated = SaveMigrator.migrate(envelope)
    if migrated.is_empty():
        _show_error("Spielstand ist nicht mehr kompatibel und konnte nicht konvertiert werden.")
        return false

    _start_game_from_state(migrated["state"])
    return true
```

### 5.3 `_start_game_from_state(state)`

Wiederverwendet die bereits vorhandene Logik aus `_apply_network_state_full()` (der Code-Pfad,
der beim Multiplayer-Reconnect eine vollständige State-Dictionary anwendet):

1. Bisherigen Spielstand bereinigen (wie `_start_game()`)
2. `GameStateSerializer.deserialize(state, self)` aufrufen
3. StarSystem-Nodes aus den System-Dicts neu aufbauen (Logik aus `_init_from_server_state`)
4. UI aktualisieren, Übergangsscreen zeigen

Dieser Code-Pfad existiert bereits fast vollständig. Die Funktion muss nur aus dem
Multiplayer-Pfad herausgezogen und generisch gemacht werden.

---

## 6. Multiplayer — Server-seitiges Speichern (Phase 2)

Im Multiplayer hat nur der Server den vollständigen Spielstand (Clients haben nur FoW-gefilterte
Sichten). Daher speichert ausschließlich der Server.

### 6.1 Wann wird gespeichert?

- **Automatisch** nach jeder Rundenauflösung (`_resolve_turn` → am Ende)
- **Bei Abandon-Timeout** kurz bevor die Session freigegeben wird (ermöglicht späteren Neustart)

### 6.2 Speicherort auf dem Server

```
user://mp_saves/<game_code>.json
```

Das Envelope-Format ist identisch zum Single-Player, mit einem zusätzlichen Feld:

```json
{
  "save_version": 1,
  "game_version": "2026-03-01",
  "timestamp": 1741000000,
  "slot_name": "KPQZ – Turn 12",
  "mp_player_tokens": {
    "0": "a3f1...",
    "1": "9b2c..."
  },
  "state": { ... }
}
```

`mp_player_tokens` mappt `player_id → session_token`. Spieler, die eine gespeicherte Session
wiederaufnehmen, müssen sich mit ihrem originalen Token authentifizieren — exakt wie beim Reconnect.

### 6.3 Session-Wiederaufnahme

1. Host sendet `{ "type": "load_game", "game_code": "KPQZ" }` an den Server
2. Server lädt `mp_saves/KPQZ.json`, migriert den Spielstand falls nötig
3. Server erstellt neue `GameSession` mit `state=WAITING_RECONNECT`
4. Spieler verbinden sich mit `{ "type": "reconnect", "token": "..." }`
5. Sobald alle ursprünglichen menschlichen Spieler verbunden sind (oder Timeout → AI füllt auf),
   beginnt die Runde
6. Clients, die mit einem neuen Token joinen, bekommen nur freie Slots (fehlende Originalspieler)

### 6.4 Abgrenzung zu Phase 1

Phase 2 ist optional und komplex. Phase 1 (Single-Player) liefert sofort nutzbaren Mehrwert
und kann vollständig unabhängig implementiert werden.

---

## 7. UI

### Single-Player

- **Hauptmenü / Setup-Screen:** Button „Laden" öffnet Lade-Dialog (zeigt Slots mit Timestamp,
  Rundenanzahl, Spielerzahl; leere Slots grau)
- **Ingame-Menü (Pause/HUD):** Buttons „Speichern" und „Laden"; Speichern öffnet Slot-Auswahl
- **Auto-Save:** kein eigener Button — passiert unsichtbar; im Lade-Dialog als eigener Eintrag
  „Auto-Save (Runde N, Datum)"

### Multiplayer

- Server-Konsole: `load KPQZ` Kommando (Phase 2, kein GUI nötig)
- Optional: Host-Client bekommt nach dem Spiel einen „Erneut laden"-Button

---

## 8. Implementierungsreihenfolge

| # | Schritt | Dateien | Phase |
|---|---------|---------|-------|
| 1 | `SAVE_VERSION` und `GAME_VERSION` in `ship_types.gd` | `ship_types.gd` | 1 |
| 2 | `SaveMigrator` mit leerer Migrationskette (v1 ist aktuell) | `save_migrator.gd` | 1 |
| 3 | `save_game()` / `load_game()` in `main.gd` | `main.gd` | 1 |
| 4 | `_start_game_from_state()` aus Multiplayer-Code generalisieren | `main.gd` | 1 |
| 5 | Auto-Save-Hook in `_process_turn_end()` | `main.gd` | 1 |
| 6 | Save/Load-UI (Slots, Dialog, Fehlermeldungen) | `main.gd`, ggf. neue Scene | 1 |
| 7 | `SaveMigrator` in `.godot/global_script_class_cache.cfg` eintragen | Config | 1 |
| 8 | Server-seitiges Speichern nach Rundenauflösung | `game_session.gd` | 2 |
| 9 | `load_game`-Nachricht + Session-Wiederaufnahme mit Tokens | `server_main.gd`, `game_session.gd` | 2 |
| 10 | Host-UI für MP-Ladevorgang | `multiplayer_lobby.gd` | 2 |

---

## 9. Offene Fragen / Entscheidungen

| Frage | Empfehlung |
|---|---|
| Wie viele manuelle Slots? | 5 (einfach erweiterbar) |
| Soll der Auto-Save vor oder nach dem Übergansscreen gespeichert werden? | Nach der Rundenauflösung, vor dem Übergangsscreen — dann ist der gespeicherte Zustand der Beginn des nächsten Zugs |
| Sollen Spielstände komprimiert werden? | Nein — JSON ist klein genug für Rundenspiele, lesbar und debuggbar |
| `MIN_SUPPORTED_VERSION` initial? | 1 (wird erhöht wenn eine Migration zu aufwändig wird) |
| Sollen Spielstände exportierbar sein (z.B. Cloud-Sync)? | Spätere Erweiterung — `user://`-Pfad ist dokumentiert |
