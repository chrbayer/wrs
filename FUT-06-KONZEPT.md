# FUT-06 Konzept: Spieleinstellungen (Game Settings)

> Status: Konzept — nicht implementiert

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

- **Keine rohen Zahlenschieber** — benannte Presets statt editierbarer Konstanten (weniger Überforderung, leichtere Lokalisierung)
- **Standard = aktuelles Spiel** — alle Defaults entsprechen dem heutigen Verhalten; keine bestehende Erfahrung bricht
- **Multiplayer-kompatibel** — Einstellungen werden vom Host gesetzt, serverseitig in `GameSession` gespeichert und bei jeder Rundenauflösung erzwungen
- **Minimaler Scope** — nur Einstellungen mit klarem Mehrwert; keine experimentellen Regler

---

## Vorgeschlagene Einstellungen

### 1. Galaxiegröße

| Option | `system_count` | Beschreibung |
|--------|----------------|--------------|
| Klein | `8 + player_count × 3` | Enge Karte, schnelle Konflikte |
| **Mittel** (Standard) | `15 + player_count × 5` | Aktuelles Verhalten |
| Groß | `22 + player_count × 7` | Weitläufig, mehr Ausbauzeit |

Implementierung: `_on_start_game_pressed()` und `GameSession.init()` bekommen `system_count` als Parameter.

---

### 2. Kampfbalance

Steuert `defender_bonus` in `Combat.resolve_combat()`:

| Option | `defender_bonus` | Beschreibung |
|--------|-----------------|--------------|
| Aggressiv | 1.0 | Kein Verteidigungsvorteil — Angreifer gleichgestellt |
| **Standard** (Standard) | 1.5 | Aktuelles Verhalten |
| Defensiv | 2.0 | Starker Festungsvorteil — Angriffe kosten mehr |

Der Parameter wird bereits von `Combat.resolve_combat()` akzeptiert und von `GameSession` übergeben — nur der Ursprungswert (bisher immer `ShipTypes.DEFENDER_BONUS`) muss durch den eingestellten Wert ersetzt werden.

---

### 3. Fog of War

| Option | Beschreibung |
|--------|--------------|
| **An** (Standard) | Aktuelles Verhalten |
| Aus | Alle Systeme und Flotten für alle Spieler sichtbar — gut für Einsteiger und Hot-Seat |

Implementierung: `GameStateSerializer.serialize_for_player()` erhält ein `fow_enabled`-Flag; bei `false` wird kein Visibility-Filter angewendet (alle Systeme/Flotten werden übermittelt).

---

### 4. Siegbedingung

| Option | Beschreibung |
|--------|--------------|
| **Totaleroberung** (Standard) | Letzter Spieler mit Systemen gewinnt |
| Dominanz 75 % | Wer ≥ 75 % aller Produktionsrate kontrolliert, gewinnt sofort |
| Dominanz 60 % | Wie oben, frühere Entscheidung |

Implementierung: `GameSession._check_victory()` bekommt die Siegbedingung als Enum; die 75 %/60 %-Varianten addieren die `production_rate` aller eigenen Systeme und vergleichen mit dem Gesamtwert.

---

## Nicht in Scope (bewusst ausgelassen)

| Idee | Grund |
|------|-------|
| Produktionsraten-Multiplikator | Zu viele Auswirkungen auf Rebellion / Shield / Station-Timing |
| Rebellion an/aus | Würde Balance-Analyse entwerten; stattdessen Galaxiegröße/Kampfbalance nutzen |
| Startraten editierbar | Zu viel Testaufwand für Grenzfälle |
| Zufalls-Seed eingeben | Nice-to-have, separates kleines Feature |

---

## UI — Setup-Screen-Erweiterung

Ein neuer Abschnitt **„Game Options"** erscheint unterhalb der Spielerkonfiguration, vor dem „New Game"-Button:

```
┌─────────────────────────────────────────┐
│  Galaxy Size:   [Klein] [Mittel▼] [Groß] │
│  Combat:        [Aggressiv] [Standard▼] [Defensiv] │
│  Fog of War:    [✓ On]  [ Off]           │
│  Victory:       [Conquest▼] [Dom. 75%] [Dom. 60%] │
└─────────────────────────────────────────┘
```

Buttons statt Dropdowns für die wenigen Optionen — sichtbarer, weniger Klicks.
Die Auswahl wird wie `player_count` in `last_setup_*`-Variablen für Restart gespeichert.

---

## Multiplayer — Einstellungen kommunizieren und persistieren

### 1. Einstellungen zum Server übertragen

Beim Erstellen eines Spiels sendet der Host die Einstellungen im `settings`-Dictionary (das bereits für `max_players`, `slots` und `password` genutzt wird):

```gdscript
settings = {
    "max_players": count,
    "slots": slots,
    "password": ...,
    "galaxy_size": "medium",      # "small" | "medium" | "large"
    "combat_balance": "standard", # "aggressive" | "standard" | "defensive"
    "fow": true,
    "victory": "conquest",        # "conquest" | "dom75" | "dom60"
}
```

`GameSession.add_player()` liest diese Felder und speichert sie als Instanzvariablen:

```gdscript
var _galaxy_size: String = "medium"
var _combat_balance: String = "standard"
var _fow_enabled: bool = true
var _victory_condition: String = "conquest"
```

### 2. Einstellungen im Save-Envelope speichern

`_save_mp_game()` muss die Einstellungen ins Envelope schreiben, damit sie beim Server-Neustart (`_restore_sessions()` / `resume_from_save()`) wiederhergestellt werden:

```gdscript
var envelope = {
    "save_version": ShipTypes.SAVE_VERSION,
    "game_version": ShipTypes.GAME_VERSION,
    "timestamp": ...,
    "slot_name": ...,
    "mp_player_tokens": tokens,
    "game_settings": {              # NEU
        "galaxy_size": _galaxy_size,
        "combat_balance": _combat_balance,
        "fow": _fow_enabled,
        "victory": _victory_condition,
    },
    "state": GameStateSerializer.serialize(_game),
}
```

### 3. Einstellungen beim Restore wiederherstellen

`resume_from_save()` liest `envelope["game_settings"]` und füllt die Instanzvariablen:

```gdscript
var gs = migrated.get("game_settings", {})
_galaxy_size      = gs.get("galaxy_size", "medium")
_combat_balance   = gs.get("combat_balance", "standard")
_fow_enabled      = gs.get("fow", true)
_victory_condition = gs.get("victory", "conquest")
```

Fehlende Felder (ältere Saves) fallen auf die jeweiligen Defaults zurück — kein Migrationsbedarf.

### 4. Einstellungen den Clients mitteilen

Die Lobby-Anzeige und der Client müssen die Einstellungen kennen (z. B. für FoW-Darstellung). Der Server fügt sie dem `lobby_state`-Message und dem initialen `game_started`-State hinzu:

```gdscript
# in _send_lobby_state():
"game_settings": { "galaxy_size": ..., "combat_balance": ..., "fow": ..., "victory": ... }
```

### 5. Einzelspieler / Local Backend

Für Single-Player liest `_on_start_game_pressed()` die Einstellungen aus dem Setup-Screen und übergibt sie an `_start_game()`. Die Einstellungen werden im normalen Einzelspieler-Spielstand (`saves/<Name>.json`) als `"game_settings"`-Block gespeichert und beim Laden wiederhergestellt.

---

## Betroffene Dateien

| Datei | Änderung |
|-------|----------|
| `scripts/main.gd` | Setup-Screen-Erweiterung (Game Options UI); `_on_start_game_pressed()` liest Einstellungen; `_start_game()` übergibt sie |
| `scripts/local_backend.gd` | Übernimmt `game_settings` und reicht sie an `main.gd`-Spiellogik weiter |
| `scripts/game_session.gd` | Liest Einstellungen aus `settings`-Dict; speichert als Instanzvariablen; schreibt `game_settings` ins Save-Envelope; liest sie in `resume_from_save()` zurück; übergibt `defender_bonus` an Combat, `fow_enabled` an Serializer, prüft Siegbedingung; sendet Einstellungen in `lobby_state` und `game_started` |
| `scripts/game_state_serializer.gd` | `fow_enabled`-Parameter in `serialize_for_player()` |
| `scripts/combat.gd` | Kein Code-Änderung — `defender_bonus`-Parameter existiert bereits |
| `scripts/ship_types.gd` | Ggf. neue Enum/Konstanten für Preset-Werte |
| `scenes/main.tscn` | Game-Options-UI-Nodes |

---

## Implementierungsreihenfolge

| # | Schritt | Aufwand |
|---|---------|---------|
| 1 | `GameSession`: Instanzvariablen + Lesen aus `settings`-Dict + `game_settings` ins Save-Envelope + `resume_from_save()` + Clients informieren | Klein — Grundgerüst zuerst |
| 2 | Galaxiegröße — Setup-UI + `_start_game()` + `_on_start_game_pressed()` | Klein |
| 3 | Kampfbalance — Preset-Wert an `Combat.resolve_combat()` durchreichen | Klein |
| 4 | Fog of War an/aus — Flag durch Serializer | Mittel |
| 5 | Siegbedingung Dominanz | Mittel |
| 6 | Einzelspieler: Einstellungen im lokalen Save-Format persistieren | Klein |
