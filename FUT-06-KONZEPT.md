# FUT-06 Konzept: Spieleinstellungen (Game Settings)

> Status: vollständig implementiert (inkl. FUT-06b: FoW-Off für Einzelspieler/Hotseat)

---

## Motivation

Aktuell sind alle Spielparameter hart kodiert:
- **Universumsgröße:** `system_count = 15 + player_count × 5` (fest)
- **Kampfbalance:** `DEFENDER_BONUS = 1.5`, alle Produktionsraten in `ship_types.gd` (fest)
- **Fog of War:** immer aktiv
- **Siegbedingung:** immer Totaleroberung

Ein neues Spiel fühlt sich dadurch für alle Spielgruppen gleich an. FUT-06 ergänzt den Setup-Screen um konfigurierbare Spieloptionen — ohne die bewährte Standardbalance anzutasten.

---

## Designprinzipien

- **Keine rohen Zahlenschieber** — benannte Presets statt editierbarer Konstanten
- **Standard = aktuelles Spiel** — alle Defaults entsprechen dem heutigen Verhalten
- **Multiplayer-kompatibel** — Einstellungen werden vom Host gesetzt, serverseitig in `GameSession` gespeichert und bei jeder Rundenauflösung erzwungen
- **Minimaler Scope** — nur Einstellungen mit klarem Mehrwert

---

## Einstellungen

### 1. Galaxiegröße

| Option | `system_count` | Formel |
|--------|----------------|--------|
| Klein | `8 + player_count × 3` | |
| **Mittel** (Standard) | `15 + player_count × 5` | Aktuelles Verhalten |
| Groß | `22 + player_count × 7` | |

### 2. Kampfbalance

| Option | `defender_bonus` | Beschreibung |
|--------|-----------------|--------------|
| Aggressiv | `1.0` | Kein Verteidigungsvorteil |
| **Standard** (Standard) | `1.5` = `ShipTypes.DEFENDER_BONUS` | Aktuelles Verhalten |
| Defensiv | `2.0` | Starker Festungsvorteil |

Der Parameter existiert bereits als 9. Argument in `Combat.resolve_combat()`.

### 3. Fog of War

| Option | Beschreibung |
|--------|--------------|
| **An** (Standard) | Aktuelles Verhalten |
| Aus | Alle Systeme und Flotten für alle Spieler sichtbar — gut für Einsteiger und Hot-Seat |

FoW-Aus in **Multiplayer**: `GameStateSerializer.serialize_for_player()` erhält ein `fow_enabled`-Flag; bei `false` wird `serialize()` (voller State) zurückgegeben.
FoW-Aus in **Einzelspieler/Hotseat**: separates Sub-Feature (FUT-06b), da die Rendering-Pipeline in `main.gd` direkt auf `system.fow_visible` / `is_remembered` zugreift. In Phase 1 nur für Multiplayer.

### 4. Siegbedingung

| Option | Beschreibung |
|--------|--------------|
| **Totaleroberung** (Standard) | Letzter Spieler mit Systemen gewinnt |
| Dominanz 75 % | Wer ≥ 75 % der Gesamt-Produktionsrate kontrolliert, gewinnt sofort |
| Dominanz 60 % | Wie oben, frühere Entscheidung |

---

## Nicht in Scope

| Idee | Grund |
|------|-------|
| Produktionsraten-Multiplikator | Zu viele Auswirkungen auf Rebellion / Shield / Station-Timing |
| Rebellion an/aus | Würde Balance-Analyse entwerten |
| Startraten editierbar | Zu viel Testaufwand für Grenzfälle |
| Zufalls-Seed eingeben | Nice-to-have, separates kleines Feature |
| FoW-Aus für SP/Hotseat (FUT-06b) | Aufwand in Rendering-Pipeline; separat |

---

## Betroffene Dateien

| Datei | Änderung |
|-------|----------|
| `scripts/main.gd` | Neue Instanzvariablen; Setup-UI-Buttons; `_on_start_game_pressed()` liest Einstellungen; `resolve_combat`-Aufruf; `_check_victory()` Dominanz-Logik; `save_game()`/`load_game()` |
| `scripts/game_session.gd` | Neue Instanzvariablen; `add_player()` liest Settings; `_start_game_session()` übergibt an `_game`; `_state_for()` gibt `fow_enabled` weiter; `_broadcast_lobby_state()` enthält Settings; `_save_mp_game()` / `resume_from_save()` |
| `scripts/game_state_serializer.gd` | `fow_enabled`-Parameter in `serialize_for_player()` |
| `scripts/multiplayer_lobby.gd` | Game-Options-UI in Create-Panel; `_on_create_pressed()` liest Settings |
| `scenes/main.tscn` | GameOptions-Nodes im SetupScreen |
| `scenes/multiplayer_lobby.tscn` | GameOptions-Nodes im Create-Panel |
| `REQUIREMENTS.md` | GS-01–GS-12 |

---

## 1. `scripts/main.gd` — Instanzvariablen

Hinzufügen im Block "Game configuration" (nach Zeile 11):

```gdscript
# Game settings (FUT-06)
var game_galaxy_size: String = "medium"               # "small" | "medium" | "large"
var game_defender_bonus: float = ShipTypes.DEFENDER_BONUS  # Effective defender_bonus
var game_fow_enabled: bool = true                     # Multiplayer only in Phase 1
var game_victory_condition: String = "conquest"       # "conquest" | "dom75" | "dom60"
```

`system_count` (Zeile 10) existiert bereits und wird weiterhin für die tatsächliche Systemanzahl genutzt.

---

## 2. `scenes/main.tscn` — GameOptions-Nodes

Neuer `VBoxContainer` mit Name `GameOptions` im SetupScreen VBox, **direkt vor** `StartGameButton`.

```
VBox/
  PlayerCountOption
  PlayerConfigContainer
  [NEU] GameOptions (VBoxContainer)
    [NEU] GameOptionsLabel (Label, text="─── Game Options ───")
    [NEU] GalaxyRow (HBoxContainer)
      GalaxyLbl (Label, text="Galaxy:")
      GalaxySBtn (Button, text="Small",  toggle_mode=true)
      GalaxyMBtn (Button, text="Medium", toggle_mode=true)
      GalaxyLBtn (Button, text="Large",  toggle_mode=true)
    [NEU] CombatRow (HBoxContainer)
      CombatLbl (Label, text="Combat:")
      CombatABtn (Button, text="Aggressive", toggle_mode=true)
      CombatSBtn (Button, text="Standard",   toggle_mode=true)
      CombatDBtn (Button, text="Defensive",  toggle_mode=true)
    [NEU] FowRow (HBoxContainer)
      FowLbl (Label, text="Fog of War:")
      FowOnBtn  (Button, text="On",  toggle_mode=true)
      FowOffBtn (Button, text="Off", toggle_mode=true)
    [NEU] VictoryRow (HBoxContainer)
      VictoryLbl (Label, text="Victory:")
      VictoryConqBtn (Button, text="Conquest",  toggle_mode=true)
      VictoryD75Btn  (Button, text="75% Dom.",  toggle_mode=true)
      VictoryD60Btn  (Button, text="60% Dom.",  toggle_mode=true)
  StartGameButton
  MultiplayerButton
  LoadGameButton
  LanguageBox
```

`_resize_setup_screen()` ist automatisch korrekt — es nutzt `get_combined_minimum_size()`.

---

## 3. `scripts/main.gd` — @onready + _ready()

```gdscript
# Game Options buttons (FUT-06) — SetupScreen
@onready var galaxy_s_btn: Button = $HUD/SetupScreen/VBox/GameOptions/GalaxyRow/GalaxySBtn
@onready var galaxy_m_btn: Button = $HUD/SetupScreen/VBox/GameOptions/GalaxyRow/GalaxyMBtn
@onready var galaxy_l_btn: Button = $HUD/SetupScreen/VBox/GameOptions/GalaxyRow/GalaxyLBtn
@onready var combat_a_btn: Button = $HUD/SetupScreen/VBox/GameOptions/CombatRow/CombatABtn
@onready var combat_s_btn: Button = $HUD/SetupScreen/VBox/GameOptions/CombatRow/CombatSBtn
@onready var combat_d_btn: Button = $HUD/SetupScreen/VBox/GameOptions/CombatRow/CombatDBtn
@onready var fow_on_btn:   Button = $HUD/SetupScreen/VBox/GameOptions/FowRow/FowOnBtn
@onready var fow_off_btn:  Button = $HUD/SetupScreen/VBox/GameOptions/FowRow/FowOffBtn
@onready var victory_conq_btn: Button = $HUD/SetupScreen/VBox/GameOptions/VictoryRow/VictoryConqBtn
@onready var victory_d75_btn:  Button = $HUD/SetupScreen/VBox/GameOptions/VictoryRow/VictoryD75Btn
@onready var victory_d60_btn:  Button = $HUD/SetupScreen/VBox/GameOptions/VictoryRow/VictoryD60Btn
```

In `_ready()`, Signalverbindungen und Defaults:

```gdscript
# FUT-06 Game Options — connect and set defaults
galaxy_s_btn.pressed.connect(func(): _select_galaxy("small"))
galaxy_m_btn.pressed.connect(func(): _select_galaxy("medium"))
galaxy_l_btn.pressed.connect(func(): _select_galaxy("large"))
combat_a_btn.pressed.connect(func(): _select_combat("aggressive"))
combat_s_btn.pressed.connect(func(): _select_combat("standard"))
combat_d_btn.pressed.connect(func(): _select_combat("defensive"))
fow_on_btn.pressed.connect(func(): _select_fow(true))
fow_off_btn.pressed.connect(func(): _select_fow(false))
victory_conq_btn.pressed.connect(func(): _select_victory("conquest"))
victory_d75_btn.pressed.connect(func():  _select_victory("dom75"))
victory_d60_btn.pressed.connect(func():  _select_victory("dom60"))
_select_galaxy("medium")
_select_combat("standard")
_select_fow(true)
_select_victory("conquest")
```

Neue Hilfsfunktionen (visuelle Auswahl — kein ButtonGroup, manuell):

```gdscript
func _select_galaxy(size: String) -> void:
    game_galaxy_size = size
    galaxy_s_btn.button_pressed = (size == "small")
    galaxy_m_btn.button_pressed = (size == "medium")
    galaxy_l_btn.button_pressed = (size == "large")

func _select_combat(mode: String) -> void:
    var bonus_map = {"aggressive": 1.0, "standard": ShipTypes.DEFENDER_BONUS, "defensive": 2.0}
    game_defender_bonus = bonus_map.get(mode, ShipTypes.DEFENDER_BONUS)
    combat_a_btn.button_pressed = (mode == "aggressive")
    combat_s_btn.button_pressed = (mode == "standard")
    combat_d_btn.button_pressed = (mode == "defensive")

func _select_fow(enabled: bool) -> void:
    game_fow_enabled = enabled
    fow_on_btn.button_pressed  = enabled
    fow_off_btn.button_pressed = not enabled

func _select_victory(mode: String) -> void:
    game_victory_condition = mode
    victory_conq_btn.button_pressed = (mode == "conquest")
    victory_d75_btn.button_pressed  = (mode == "dom75")
    victory_d60_btn.button_pressed  = (mode == "dom60")
```

---

## 4. `scripts/main.gd` — `_on_start_game_pressed()`

Bestehende Zeile 763 ersetzen:

```gdscript
# Alt:
system_count = 15 + (player_count * 5)

# Neu:
var size_bases = {"small": 8, "medium": 15, "large": 22}
var size_per_player = {"small": 3, "medium": 5, "large": 7}
system_count = size_bases.get(game_galaxy_size, 15) + player_count * size_per_player.get(game_galaxy_size, 5)
```

`game_defender_bonus`, `game_fow_enabled`, `game_victory_condition` werden bereits in den `_select_*`-Funktionen gesetzt — kein weiterer Code nötig.

`last_setup_*` — zusätzlich speichern:

```gdscript
var last_setup_galaxy_size: String = "medium"
var last_setup_combat: float = ShipTypes.DEFENDER_BONUS
var last_setup_fow: bool = true
var last_setup_victory: String = "conquest"
```

In `_on_start_game_pressed()` nach den bestehenden `last_setup_*`-Zuweisungen:

```gdscript
last_setup_galaxy_size = game_galaxy_size
last_setup_combat      = game_defender_bonus
last_setup_fow         = game_fow_enabled
last_setup_victory     = game_victory_condition
```

In `_on_restart_pressed()` / `_show_setup_screen()` Defaults aus `last_setup_*` wiederherstellen.

---

## 5. `scripts/main.gd` — `resolve_combat`-Aufruf (Zeile 4778)

Normaler Flottenangriff — aktuell (kein explizites `defender_bonus`-Argument → Default `DEFENDER_BONUS`):

```gdscript
# Alt:
var combat_result = Combat.resolve_combat(
    wave["fighters"], wave["bombers"], attacker_id,
    result["remaining_fighters"], result["remaining_bombers"], result["winner"],
    0, wave["fighter_morale"]
)

# Neu — game_defender_bonus als 9. Argument:
var combat_result = Combat.resolve_combat(
    wave["fighters"], wave["bombers"], attacker_id,
    result["remaining_fighters"], result["remaining_bombers"], result["winner"],
    0, wave["fighter_morale"], game_defender_bonus
)
```

Rebellionskampf (Zeile 3355) übergibt explizit `1.0` und bleibt unverändert — Rebellen haben unabhängig von den Spieleinstellungen keinen Verteidigungsbonus.

---

## 6. `scripts/main.gd` — `_check_victory()` (Zeile 3436)

**Totaleroberung:** Station-Check entfernen — Stationen können ohne Heimsystem keine Schiffe mehr bauen und verhindern die Auslöschung nicht. Nur Systeme und Flotten zählen.

**Dominanz-Basis:** Summe der `production_rate` **aller Systeme der Karte** (inkl. neutral + rebel), unabhängig vom Besitzer. Dadurch ist die Schwelle fix und spiegelt die echte Kartenmacht wider.

```gdscript
func _check_victory() -> bool:
    if game_victory_condition == "conquest":
        var system_counts: Dictionary = {}
        for i in range(player_count):
            system_counts[i] = 0
        for system in systems:
            if system.owner_id >= 0:
                system_counts[system.owner_id] += 1
        var players_with_systems: Array[int] = []
        for player_id in system_counts:
            if system_counts[player_id] > 0:
                players_with_systems.append(player_id)
        # Fleets keep a player alive — stations do NOT (can't produce without a home system)
        for fleet in fleets_in_transit:
            if fleet.owner_id not in players_with_systems:
                players_with_systems.append(fleet.owner_id)
        if players_with_systems.size() == 1:
            _show_game_over(players_with_systems[0])
            return true
        return false

    # --- Dominanz-Siegbedingung ---
    # Basis: ALLE Systeme der Karte (inkl. neutral + rebel) — Gesamtkarten-Rate
    var threshold = 0.75 if game_victory_condition == "dom75" else 0.60
    var total_prod := 0.0
    for system in systems:
        total_prod += system.production_rate
    if total_prod <= 0.0:
        return false
    var prod_per_player: Dictionary = {}
    for i in range(player_count):
        prod_per_player[i] = 0.0
    for system in systems:
        if system.owner_id >= 0:
            prod_per_player[system.owner_id] += system.production_rate
    for pid in prod_per_player:
        if prod_per_player[pid] / total_prod >= threshold:
            _show_game_over(pid)
            return true
    return false
```

---

## 7. `scripts/main.gd` — `save_game()` und Restore

In `save_game()` (Zeile 5843) den Envelope um `game_settings` ergänzen:

```gdscript
var envelope = {
    "save_version": ShipTypes.SAVE_VERSION,
    "game_version": ShipTypes.GAME_VERSION,
    "timestamp": ...,
    "slot_name": slot_name,
    "game_settings": {                      # NEU
        "galaxy_size":        game_galaxy_size,
        "defender_bonus":     game_defender_bonus,
        "fow":                game_fow_enabled,
        "victory":            game_victory_condition,
    },
    "state": state,
}
```

In `load_game()` nach `SaveMigrator.migrate()`:

```gdscript
var gs = migrated.get("game_settings", {})
game_galaxy_size       = gs.get("galaxy_size", "medium")
game_defender_bonus    = gs.get("defender_bonus", ShipTypes.DEFENDER_BONUS)
game_fow_enabled       = gs.get("fow", true)
game_victory_condition = gs.get("victory", "conquest")
```

`_start_game_from_state()` braucht keinen Extra-Code — die Instanzvariablen sind gesetzt, bevor `_init_universe_from_state()` aufgerufen wird, und `_check_victory()` / `resolve_combat` lesen sie direkt.

---

## 8. `scripts/game_state_serializer.gd`

Signatur erweitern:

```gdscript
# Alt:
static func serialize_for_player(game: Node, player_id: int) -> Dictionary:

# Neu:
static func serialize_for_player(game: Node, player_id: int, fow_enabled: bool = true) -> Dictionary:
    if not fow_enabled:
        return serialize(game)  # Voller State für alle Spieler
    # --- restlicher Code unverändert ---
```

---

## 9. `scripts/game_session.gd`

### Neue Instanzvariablen (nach `_password`)

```gdscript
var _galaxy_size: String = "medium"
var _combat_balance: String = "standard"
var _fow_enabled: bool = true
var _victory_condition: String = "conquest"
```

### `add_player()` — Settings aus Dict lesen

Im bestehenden Block nach `_password = settings.get(...)`:

```gdscript
_galaxy_size      = settings.get("galaxy_size", "medium")
_combat_balance   = settings.get("combat_balance", "standard")
_fow_enabled      = settings.get("fow", true)
_victory_condition = settings.get("victory", "conquest")
```

### `_start_game_session()` — Einstellungen an `_game` übergeben

Nach `_game.player_count = player_configs.size()` (Zeile 355) und vor `_game.server_mode = true`:

```gdscript
# Galaxy size → system_count
var size_bases = {"small": 8, "medium": 15, "large": 22}
var size_per = {"small": 3, "medium": 5, "large": 7}
_game.system_count = size_bases.get(_galaxy_size, 15) + player_configs.size() * size_per.get(_galaxy_size, 5)

# Combat balance → defender_bonus
var balance_map = {"aggressive": 1.0, "standard": ShipTypes.DEFENDER_BONUS, "defensive": 2.0}
_game.game_defender_bonus = balance_map.get(_combat_balance, ShipTypes.DEFENDER_BONUS)

_game.game_fow_enabled      = _fow_enabled
_game.game_victory_condition = _victory_condition
```

Gleiches Schema in `resume_from_save()` nach dem `_game`-Instantiieren (Zeile 948):

```gdscript
_game.system_count           = saved_state["systems"].size()  # bereits korrekt aus State
_game.game_defender_bonus    = ...                            # aus _combat_balance
_game.game_fow_enabled       = _fow_enabled
_game.game_victory_condition = _victory_condition
```

### `_state_for()` — fow_enabled weitergeben

```gdscript
func _state_for(pid: int) -> Dictionary:
    _game.update_system_memory_for_player(pid)
    return GameStateSerializer.serialize_for_player(_game, pid, _fow_enabled)
```

### `_broadcast_lobby_state()` — Settings mitsenden

Im bestehenden `_broadcast(...)`:

```gdscript
_broadcast({
    "type": "lobby_state",
    "slots": slots_out,
    "game_code": game_code,
    "game_settings": {                  # NEU
        "galaxy_size":    _galaxy_size,
        "combat_balance": _combat_balance,
        "fow":            _fow_enabled,
        "victory":        _victory_condition,
    },
})
```

### `_save_mp_game()` — game_settings in Envelope

```gdscript
var envelope = {
    "save_version": ShipTypes.SAVE_VERSION,
    "game_version": ShipTypes.GAME_VERSION,
    "timestamp": ...,
    "slot_name": ...,
    "mp_player_tokens": tokens,
    "game_settings": {                  # NEU
        "galaxy_size":    _galaxy_size,
        "combat_balance": _combat_balance,
        "fow":            _fow_enabled,
        "victory":        _victory_condition,
    },
    "state": GameStateSerializer.serialize(_game),
}
```

### `resume_from_save()` — Settings lesen

Nach `_save_timestamp = ...`:

```gdscript
var gs = envelope.get("game_settings", {})
_galaxy_size       = gs.get("galaxy_size", "medium")
_combat_balance    = gs.get("combat_balance", "standard")
_fow_enabled       = gs.get("fow", true)
_victory_condition = gs.get("victory", "conquest")
```

---

## 10. Multiplayer-Lobby: Create-Panel Game Options

### `scenes/multiplayer_lobby.tscn`

Neuer `VBoxContainer` `GameOptions` im `CreatePanel`, zwischen `PlayerConfigContainer` und `CreateBtn` — gleiche Struktur wie in `main.tscn`:

```
CreatePanel/
  ...
  PlayerConfigContainer
  [NEU] GameOptions (VBoxContainer)
    GameOptionsLabel
    GalaxyRow / CombatRow / FowRow / VictoryRow   (analog zu main.tscn)
  CreateBtn
```

### `scripts/multiplayer_lobby.gd`

Neue `@onready`-Variablen (analog zu `main.gd`):

```gdscript
@onready var mp_galaxy_s_btn: Button = $Background/Center/Panel/MarginContainer/VBox/CreatePanel/GameOptions/GalaxyRow/GalaxySBtn
# ... (alle 11 Buttons)
```

Neue Instanzvariablen:

```gdscript
var _mp_galaxy_size: String = "medium"
var _mp_combat_balance: String = "standard"
var _mp_fow_enabled: bool = true
var _mp_victory_condition: String = "conquest"
```

In `_ready()` — gleiche Signale + Defaults wie in `main.gd`:

```gdscript
mp_galaxy_s_btn.pressed.connect(func(): _mp_select_galaxy("small"))
# ... (alle Verbindungen)
_mp_select_galaxy("medium")
_mp_select_combat("standard")
_mp_select_fow(true)
_mp_select_victory("conquest")
```

In `_on_create_pressed()` — Settings in Dict:

```gdscript
# Alt:
var settings = {"max_players": count, "slots": slots, "password": password_input.text.strip_edges()}

# Neu:
var settings = {
    "max_players":    count,
    "slots":          slots,
    "password":       password_input.text.strip_edges(),
    "galaxy_size":    _mp_galaxy_size,
    "combat_balance": _mp_combat_balance,
    "fow":            _mp_fow_enabled,
    "victory":        _mp_victory_condition,
}
```

---

## 11. Implementierungsreihenfolge

| # | Schritt | Aufwand |
|---|---------|---------|
| 1 | `main.gd`: Instanzvariablen + `_select_*`-Helfer + `_check_victory()` Dominanz | Klein |
| 2 | `main.gd`: `resolve_combat`-Aufruf mit `game_defender_bonus` | Trivial |
| 3 | `main.gd`: `_on_start_game_pressed()` `system_count` aus galaxy_size | Trivial |
| 4 | `main.gd`: `save_game()` / `load_game()` mit `game_settings` | Klein |
| 5 | `scenes/main.tscn`: GameOptions-Nodes | Klein |
| 6 | `main.gd`: `@onready` + `_ready()` Signale | Klein |
| 7 | `game_state_serializer.gd`: `fow_enabled`-Parameter | Trivial |
| 8 | `game_session.gd`: Variablen + `add_player()` + `_start_game_session()` + `_state_for()` + `_broadcast_lobby_state()` + `_save_mp_game()` + `resume_from_save()` | Mittel |
| 9 | `scenes/multiplayer_lobby.tscn`: GameOptions-Nodes | Klein |
| 10 | `multiplayer_lobby.gd`: `@onready` + Helfer + `_on_create_pressed()` | Klein |
| 11 | `REQUIREMENTS.md`: GS-01–GS-12 | Klein |

---

## 12. Verifikation

1. **Galaxiegröße:** SP-Spiel mit „Klein" und 2 Spielern → `system_count = 14`; mit „Groß" → `system_count = 36`. Server: erstelle Spiel mit „Groß" → Server-Log zeigt `system_count = 36`.
2. **Kampfbalance „Aggressiv":** `game_defender_bonus = 1.0` → normaler Flottenangriff 50 vs. 50 → kein Heim-Vorteil; Rebellionskampf weiterhin `1.0` (unverändert).
3. **Dominanz 75 %:** Spieler kontrolliert alle Systeme bis auf einen neutralen → kein Sieg. Nimmt letztes System → Sieg.
4. **FoW off (Multiplayer):** Client sieht alle Systeme inkl. feindlicher Truppenzahlen — kein „?" mehr.
5. **Session-Restore:** Server neu starten → `resume_from_save()` stellt `_combat_balance = "aggressive"` korrekt aus Envelope wieder her → Spiel läuft mit `game_defender_bonus = 1.0`.
6. **SP-Save/Load:** Spiel mit „Defensiv" + „75 % Dom." speichern, laden → Einstellungen erhalten.

---

## FUT-06b: FoW-Aus für Einzelspieler / Hot-Seat (✅ implementiert)

- Früher Return-Zweig am Anfang von `_update_fog_of_war()` in `main.gd`
- Bei `game_fow_enabled == false`: alle Systeme werden als voll sichtbar markiert (`show_system()`); `system_memory[current_player]` wird mit echten Truppenzahlen befüllt (kein „?").
- Requirement: GS-11
