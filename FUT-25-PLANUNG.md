# FUT-25 — Game Browser: Planungsdokument

> Status: **Implementiert** (Commits bbec123 + 6345957, 2026-03-15) — GB-01…GB-09, siehe REQUIREMENTS.md
> Branch: `feature/fut-23-touch-controls`

---

## Ziel

Spieler können offene Multiplayer-Spiele auf dem konfigurierten Server durchsuchen und beitreten, ohne den Game-Code zu kennen.

---

## Design-Entscheidungen

- **Pull-based (kein Push):** Client sendet `list_games` auf Anfrage (Panel öffnen, Refresh-Button). Kein Server-Push / keine Subscription — kein Coupling in `GameSession`.
- **Unauthentifiziert:** `list_games` braucht kein Token, genau wie `create_game`/`join_game`.
- **Nur explizit öffentliche Spiele:** Nur Sessions mit `_public == true` erscheinen in der `game_list`. Der Ersteller legt dies bei `create_game` mit `"public": true` in den Settings fest. Standard ist `false` (privat). Damit ist Information Leakage kein Problem mehr — Spiele sind nur sichtbar, wenn der Host das explizit wünscht.
- **Passwortgeschützte Spiele:** werden mit Lock-Indikator `[pw]` angezeigt; beim Join springt der Fokus auf das Passwort-Feld.
- **IN_PROGRESS-Spiele mit freien Slots:** werden angezeigt (Mid-Game Join, MP-54); Join-Button aktiv wenn `open_human_slots > 0`.
- **IN_PROGRESS-Spiele ohne freie Slots:** werden angezeigt (zeigen Server-Aktivität), Join-Button gedimmt/disabled.
- **Browse-Panel als Klappsection** innerhalb von `ConnectPanel` (kein neues Panel-Tab, kein neuer `LobbyState`-Enum-Wert). Toggle-Button "Browse Open Games".
- **Join-from-list nutzt den bestehenden Join-Flow:** Klick auf Zeile → `game_code_input` befüllen → `_on_join_pressed()` aufrufen. Kein separater Code-Pfad.
- **Browse-Client-Lifecycle:** Eigene kurzlebige `NetworkClient`-Verbindung nur für `list_games`, wird nach Empfang von `game_list_received` getrennt. Beim echten Join wird wie bisher ein frischer Client erzeugt.

---

## Protokoll

### Request

```json
{ "type": "list_games" }
```

Keine weiteren Felder, kein Token erforderlich.

### Response

```json
{
  "type": "game_list",
  "games": [
    {
      "game_code": "ABCD",
      "state": "lobby",
      "password_protected": false,
      "slow_mode": false,
      "galaxy_size": "medium",
      "combat_balance": "standard",
      "fow": true,
      "victory": "conquest",
      "total_human_slots": 3,
      "open_human_slots": 1,
      "players": ["Alice", "Bob"]
    },
    {
      "game_code": "XYZQ",
      "state": "in_progress",
      "password_protected": true,
      "slow_mode": true,
      "galaxy_size": "large",
      "combat_balance": "defensive",
      "fow": true,
      "victory": "dom75",
      "total_human_slots": 2,
      "open_human_slots": 0,
      "players": ["Carol", "Dave"]
    }
  ]
}
```

### Felddefinitionen

| Feld | Typ | Beschreibung |
|---|---|---|
| `game_code` | String | 4-buchstabiger Code (Großbuchstaben) |
| `state` | String | `"lobby"` oder `"in_progress"` |
| `password_protected` | bool | `true` wenn `_password != ""` |
| `slow_mode` | bool | aus `GameSession._slow_mode` |
| `galaxy_size` | String | `"small"`, `"medium"`, `"large"` |
| `combat_balance` | String | `"aggressive"`, `"standard"`, `"defensive"` |
| `fow` | bool | Fog of War aktiv |
| `victory` | String | `"conquest"`, `"dom75"`, `"dom60"` |
| `total_human_slots` | int | Anzahl Slots mit `type == "human"` in `_slot_configs` |
| `open_human_slots` | int | `total_human_slots` minus beanspruchte Human-Einträge in `_players` |
| `players` | Array[String] | Namen der beanspruchten Human-Spieler (verbunden oder getrennt), in Slot-Reihenfolge |

FINISHED-Sessions werden nie eingeschlossen. Reihenfolge: Einfügereihenfolge von `_sessions` (Godot 4 Dictionary ist insertion-ordered).

---

## Betroffene Dateien

### `scripts/server_main.gd`

- `_list_games_cooldowns: Dictionary` (ip → float Unix-Timestamp der letzten Anfrage) hinzufügen.
- `"list_games"` Arm in `_dispatch()` hinzufügen → `_handle_list_games(peer_id)`.
- `_handle_list_games(peer_id: int) -> void` implementieren:
  - IP-Cooldown prüfen (2 s); bei Überschreitung `{"type":"error","message":"list_games rate limited"}` senden und return.
  - `_list_games_cooldowns[ip]` auf aktuelle Zeit setzen.
  - `_sessions` iterieren; für jede Session mit `state == LOBBY` **und `_public == true`** → `session.get_public_info()` aufrufen.
  - `{"type": "game_list", "games": [...]}` an den anfragenden Peer senden.
- Veraltete Einträge in `_list_games_cooldowns` ältiger als 60 s bei jeder Anfrage lazy bereinigen.

### `scripts/game_session.gd`

- `var _public: bool = false` hinzufügen; wird beim Erstellen aus `settings.get("public", false)` gesetzt.
- `_lobby_timeout_public_sec / _lobby_timeout_public_slow_sec`: werden über `init()` übergeben; in `add_player()` nach dem Einlesen der Settings wird der passende Wert als Countdown gestartet (Echtzeit oder Slow).
- `_lobby_timer: float`: Countdown; startet bei `add_player()` wenn `_public == true`; läuft unabhängig von der Spieleranzahl; wird nur bei Spielstart (`state = IN_PROGRESS`) gestoppt.
- `func get_public_info() -> Dictionary` hinzufügen (reine Lesefunktion, keine Zustandsänderung):
  - `state`: `"lobby"` / `"in_progress"` je nach `SessionState`.
  - `password_protected`: `_password != ""`.
  - `total_human_slots`: `_slot_configs` iterieren, Einträge mit `type == "human"` zählen.
  - `players`: `_players` nach `player_id` sortiert, Namen der Non-AI-Einträge sammeln.
  - `open_human_slots`: `total_human_slots` minus Anzahl beanspruchter Human-`_players`-Einträge.
  - Settings aus `_game_settings` (galaxy_size, combat_balance, fow, victory) oder direkt aus den Session-Variablen lesen.
- `_public` im Save-Envelope persistieren (`_save_mp_game`) und beim Restore lesen.

### `scripts/network_client.gd`

- Signal `game_list_received(games: Array)` hinzufügen.
- `func send_list_games() -> void`: sendet `{"type": "list_games"}`.
- `"game_list"` Arm in `_dispatch()`: emittiert `game_list_received(data.get("games", []))`.

### `scripts/multiplayer_lobby.gd`

- `@onready`-Referenz für neuen `PublicGameCheck` (CheckBox) im CreatePanel hinzufügen.
- `_build_create_settings()`: `"public": public_game_check.button_pressed` in den Settings-Dict aufnehmen.
- `@onready`-Referenzen für neue Browse-Nodes hinzufügen (s.u.).
- Zustandsvariablen: `_browse_visible: bool = false`, `_browse_client_mode: bool = false`, `_browse_cooldown: float = 0.0`.
- `_ready()`: Browse-Toggle-Button und Refresh-Button verbinden.
- `_on_browse_toggled()`: `_browse_visible` umschalten, `BrowseContent` zeigen/verstecken; bei Öffnen sofort `_request_game_list()` aufrufen.
- `_request_game_list()`: Client kurzlebig verbinden (nur für `list_games`), Status-Label auf "Fetching…" setzen.
- `_on_browse_refresh_pressed()`: Cooldown prüfen (1 s), dann `_request_game_list()`.
- `_on_game_list_received(games: Array)`: `BrowseGamesList` leeren, Zeilen befüllen, Status-Label aktualisieren.
- `_build_browse_entry(game: Dictionary) -> Control`: PanelContainer → VBoxContainer mit drei Zeilen:
  - **Kopfzeile** (HBoxContainer): Game-Code Label (cyan wenn joinbar, sonst weiß) · `[pw]` wenn passwortgeschützt · `[slow]` wenn slow_mode · State-Label (`"Lobby"` / `"In Progress"`) · Spieler-Label (`"2/3 players"`) · Join-Button (rechts, `size_flags_horizontal = EXPAND`).
  - **Spieler-Zeile** (Label): Komma-separierte Spielernamen, z. B. `"Players: Alice, Bob"` — leer wenn noch niemand joined.
  - **Settings-Zeile** (Label): alle Spielparameter ausgeschrieben, z. B. `"Galaxy: Medium · Balance: Standard · FoW: On · Victory: Conquest"`.
  - Join-Button: aktiv (weiß) wenn `open_human_slots > 0`, gedimmt+disabled sonst. Klick → `game_code_input.text = game["game_code"]` + ggf. `password_input.grab_focus()` + `_on_join_pressed()`.
- `_cleanup_client()`: Browse-Zustandsvariablen zurücksetzen.

### `scenes/multiplayer_lobby.tscn`

Neuer Node im `CreatePanel` (bei den Spieleinstellungen):

```
PublicGameCheck (CheckBox, text="Public game (visible in browser)")
```

Neue Nodes innerhalb von `ConnectPanel`, nach `SavedGamesSection`:

```
BrowseSection (VBoxContainer)
  BrowseToggleBtn (Button, text="Browse Open Games")
  BrowseContent (VBoxContainer, visible=false)
    BrowseTopRow (HBoxContainer)
      BrowseStatusLabel (Label)
      BrowseRefreshBtn (Button, text="Refresh")
    BrowseGamesScroll (ScrollContainer, custom_minimum_size=Vector2(0,160))
      BrowseGamesList (VBoxContainer)
```

Touch-Scaling erfolgt automatisch durch den bestehenden `_scale_lobby_tree()`-Mechanismus.

### `REQUIREMENTS.md`

- Neue Subsection `### Game Browser (FUT-25)` unter `## Multiplayer / Networking (FUT-22)`.
- GB-01 bis GB-08 eintragen (Status: Not implemented → nach Implementierung: ✅ Done).
- FUT-25 Tabellenzeile: `❌ Not implemented` → `✅ Done`.
- Changelog-Eintrag hinzufügen.

---

## Neue Requirements (GB-xx)

| ID | Requirement |
|---|---|
| GB-01 | Der Server soll ein unauthentifiziertes `list_games`-Request beantworten und mit einer `game_list`-Nachricht aller **explizit öffentlichen** (`_public == true`) Sessions im **LOBBY**-Zustand antworten; IN_PROGRESS-, FINISHED- und nicht-öffentliche Sessions werden nie eingeschlossen |
| GB-02 | Jeder Eintrag in `game_list` enthält: `game_code`, `state`, `password_protected`, `open_human_slots`, `total_human_slots`, `players` (Namen) sowie die Spieleinstellungen (`galaxy_size`, `combat_balance`, `fow`, `victory`, `slow_mode`) |
| GB-03 | Der Server soll einen IP-basierten Cooldown von 2 Sekunden zwischen `list_games`-Anfragen durchsetzen; überzählige Anfragen erhalten eine `error`-Antwort (`"list_games rate limited"`) und werden nicht als Auth-Fehler gezählt |
| GB-04 | Die Lobby soll einen "Browse Open Games"-Toggle enthalten, der ein ausklappbares Panel zeigt; beim Öffnen wird die Spielliste vom konfigurierten Server sofort abgefragt |
| GB-05 | Jede Zeile in der Browse-Ansicht zeigt alle relevanten Parameter vollständig: Game-Code, Passwort-Indikator, Slow-Mode-Indikator, Status (Lobby/In Progress), Spieler-Anzahl (aktuell/gesamt), Spielernamen, Galaxy-Größe, Combat-Balance, Fog of War (an/aus) und Victory-Bedingung; der Join-Button ist nur aktiv wenn `open_human_slots > 0` |
| GB-06 | Klick auf "Join" in einer Browse-Zeile befüllt das Game-Code-Feld und startet den Standard-Join-Flow; bei passwortgeschützten Spielen erhält das Passwort-Feld den Fokus |
| GB-07 | Ein "Refresh"-Button im Browse-Panel lädt die Spielliste neu; ein clientseitiger Debounce von 1 Sekunde verhindert schnelle aufeinanderfolgende Anfragen |
| GB-08 | Das CreatePanel soll eine "Public game"-Checkbox enthalten; nur wenn diese aktiv ist, wird das Spiel in der Game-Browser-Liste gelistet; Standard ist deaktiviert (privat) |
| GB-09 | Der Server soll eine öffentliche Lobby automatisch schließen, wenn das Spiel nicht innerhalb eines konfigurierbaren Timeouts gestartet wird: Standard 30 Minuten (Echtzeit) bzw. 7 Tage (Slow Mode); private Lobbys haben keinen Timeout; der Timer startet bei Erstellung und wird nur durch Spielstart gestoppt — unabhängig von der Spieleranzahl |

---

## Risiken & offene Fragen

| # | Risiko / Frage | Einschätzung |
|---|---|---|
| 1 | **Information Leakage:** Game-Codes enumierbar | Kein Problem: nur explizit als öffentlich markierte Spiele werden gelistet (GB-08) |
| 2 | **Stale List:** Spiel füllt sich zwischen Liste laden und Join | Server-seitig bereits abgefangen (`"no open slots"` / `"game not found"`); kein extra Handling nötig |
| 3 | **Browse-Client-Lifetime:** Extra WS-Verbindung nur für `list_games` | Auf LAN vernachlässigbar; auf Public-Server 1–3 s Latenz → Status-Label "Fetching…" sofort zeigen |
| 4 | **Closed IN_PROGRESS-Spiele anzeigen?** | Ja (gedimmter Join-Button) — zeigt Server-Aktivität; alternativ server-seitig filtern |
| 5 | **Sortierung der Spielliste** | Einfügereihenfolge (Godot Dict); alternativ: client-seitig nach Joinbarkeit sortieren |
