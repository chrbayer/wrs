# FUT-22 Konzept: Client-Server-Architektur / Netzwerk-Multiplayer

> Status: Konzept abgeschlossen — alle Entscheidungen getroffen

---

## 1. Ziele

- Mehrere menschliche Spieler können von verschiedenen Geräten aus gleichzeitig spielen
- Server ist autoritativ (keine Cheating-Möglichkeit durch Clientmanipulation)
- Fog of War wird serverseitig berechnet (jeder Spieler bekommt nur seine Sicht)
- Single-Player bleibt unverändert funktionsfähig (kein Networking-Overhead)
- Codebase bleibt wartbar — keine doppelte Spiellogik

---

## 2. Entscheidungen (abgeschlossen)

| # | Frage | Entscheidung |
|---|---|---|
| 1 | **Zielplattform** | LAN zuerst, Internet-Support nachrüstbar |
| 2 | **Zugmodus** | Simultan — alle Spieler ziehen gleichzeitig |
| 3 | **Single-Player-Pfad** | Getrennter Pfad für den Start; Architektur so gestaltet, dass lokaler Server später möglich |
| 4 | **AI in Multiplayer** | Ja — AI läuft serverseitig, füllt freie Slots |
| 5 | **Verbindungsabbruch** | AI übernimmt automatisch; Reconnect und AI-Rückgabe möglich |
| 6 | **Hosting** | Self-hosted primär (ein Spieler startet Server); Protokoll Cloud-kompatibel |

---

## 3. Server: Godot Headless

Godot läuft mit `--headless` als reiner Serverprozess ohne Fenster/Rendering.

```
godot --headless --main-pack server.pck
```

**Begründung:** Die Spiellogik ist komplex (Rebellion, Schildlinien, Stationen, Kampfauflösung mit vielen Parametern). Sie in zwei Sprachen zu halten wäre dauerhafter Wartungsaufwand. Mit Godot Headless laufen `combat.gd`, `ship_types.gd`, `universe_generator.gd` etc. identisch auf Server und Client — kein Code wird dupliziert.

---

## 4. Interface-Schnitt: Autoritativer Server

```
Client (Godot)               Server (Godot Headless)
──────────────────           ──────────────────────────────────
UI, Rendering, Input  ←────  Spielzustand (pro Spieler FoW-gefiltert)
Orders (Flotten,      ────►  Spiellogik: Produktion, Kampf, Rebellion,
 Produktion, Aufträge)        Schildlinien, FoW-Berechnung, AI-Züge
```

**FoW serverseitig:** Jeder Spieler empfängt nur Daten zu Systemen in seiner Sichtweite. Das verhindert, dass Spieler durch Netzwerkinspektion den FoW umgehen.

### Turnablauf (simultan)

1. Server wartet auf Orders aller menschlichen Spieler + berechnet AI-Orders
2. Jeder Spieler macht seinen Zug, drückt "End Turn" → Client schickt Orderpaket
3. Server zeigt Warteindikator ("Warte auf: Alice, Bob...")
4. Sobald alle submitted: Server löst die Runde auf (Produktion → Rebellion → Flotten → Kampf)
5. Server berechnet FoW für jeden Spieler separat
6. Server schickt jedem Spieler seinen persönlichen Spielzustand + Kampfberichte
7. Nächste Runde beginnt

### Verbindungsabbruch

- Server erkennt Disconnect (Timeout oder WebSocket-Close)
- Slot wird sofort von einer AI (Balanced-Taktik) übernommen
- Reconnectender Spieler authentifiziert sich mit seinem Session-Token
- Server gibt den Slot zurück, AI wird deaktiviert
- Spieler sieht aktuellen Spielstand

---

## 5. Single-Player: Getrennter Pfad (mit Zukunftsoption)

**Jetzt:** Single-Player bleibt wie heute in `main.gd` ohne Networking. Kein Regressionsrisiko.

**Architektur-Vorkehrung für späteren lokalen Server:**
- Spiellogik wird in `GameLogic`-Klasse/-Modul gekapselt (unabhängig von UI)
- Client-seitige UI spricht nur über eine `IGameBackend`-Schnittstelle mit der Logik
- Single-Player: `IGameBackend` = lokale Implementierung
- Multiplayer: `IGameBackend` = Netzwerk-Proxy → Server

```
UI (main.gd)
  ↓ calls
IGameBackend
  ├── LocalGameBackend   (Single-Player, wie heute)
  └── NetworkGameBackend (Multiplayer → WebSocket → Server)
```

---

## 6. AI in Multiplayer

- AI-Taktiken (`ai_controller.gd`) laufen vollständig auf dem Server
- Server behandelt AI-Spieler wie menschliche: berechnet Orders, submitted sie automatisch
- Lobby-Setup: Host wählt Spielerzahl + AI-Taktiken (wie im aktuellen Setup-Screen)
- Bei Disconnect: AI übernimmt mit Balanced-Taktik (sicher, keine aggressiven Entscheidungen)

---

## 7. Protokoll: WebSocket + JSON

Godot hat eingebauten WebSocket-Support. JSON ist lesbar und debuggbar — kein Performance-Druck bei einem Rundenspiel.

### Nachrichtentypen

```
Client → Server:
  { "type": "create_game", "player_name": "Alice", "settings": {...} }
  { "type": "join_game", "game_code": "KPQZ", "player_name": "Bob" }
  { "type": "set_production", "system_id": 3, "mode": "BOMBERS" }
  { "type": "send_fleet", "source": 3, "target": 7, "fighters": 10, "bombers": 2 }
  { "type": "end_turn" }
  { "type": "reconnect", "token": "abc123" }

Server → Client:
  { "type": "game_joined", "player_id": 1, "token": "abc123", "game_code": "KPQZ" }
  { "type": "game_state", "systems": [...], "fleets": [...], "turn": 5 }
  { "type": "waiting_for_players", "ready": [0, 1], "missing": [2] }
  { "type": "combat_reports", "reports": [...] }
  { "type": "player_disconnected", "player_id": 2, "ai_takeover": true }
  { "type": "player_reconnected", "player_id": 2 }
  { "type": "game_over", "winner_id": 1 }
```

---

## 8. Authentication & Datensicherheit

### Phase 1: LAN (einfach)

1. Server generiert 4-buchstabigen Game-Code (z.B. `KPQZ`)
2. Host teilt Code + IP mit Mitspielern
3. Kein Passwort, kein Account
4. Server validiert alle Orders (kein Senden von fremden Systemen etc.)
5. Session-Token pro Spieler für Reconnect

### Phase 2: Internet (nachrüstbar)

- WSS (WebSocket over TLS) für Transportverschlüsselung
- Session-Tokens bereits in Phase 1 vorhanden — weiterverwendbar
- Optional: Passwortschutz für Game-Session
- Kein OAuth/Account-System — ephemere Token für Spieldauer reichen

---

## 9. Hosting

**Self-hosted (primär):**
- Ein Spieler startet den Server (Knopf "Spiel hosten" im Menü oder separates Binary)
- Andere verbinden sich per IP + Game-Code
- Für LAN: IP im lokalen Netz, keine Port-Forwarding-Probleme
- Für Internet: Host muss Port freigeben (z.B. 7777)

**Cloud-kompatibel:**
- Protokoll ist identisch — ein Cloud-Server verhält sich wie ein Self-hosted Server
- Zukünftig: Lobby-Server der Game-Codes zu IPs auflöst (verhindert manuelle IP-Eingabe)

---

## 10. Neue Dateien (Übersicht)

```
scripts/
  server_main.gd        — Server Entry Point, WebSocket-Server, Lobby
  game_session.gd       — Eine Spielsitzung: globaler Zustand, Spielerliste, Rundenauflösung
  network_client.gd     — Client: WebSocket-Verbindung, Order-Queue, State-Empfang
  game_backend.gd       — Interface IGameBackend (Abstraktion Single-/Multiplayer)
  local_backend.gd      — Implementierung für Single-Player (wraps existing main.gd logic)
scenes/
  multiplayer_lobby.tscn — Lobby-UI: Spiel erstellen / beitreten, Spielerliste, Start
```

Bestehende Dateien bleiben **unverändert**: `combat.gd`, `ship_types.gd`, `universe_generator.gd`, `star_system.gd`, `fleet.gd`, `player.gd`, `ai_controller.gd`.

---

## 11. Implementierungsreihenfolge

1. **Spielzustand-Serialisierung** — alle Spielobjekte JSON-serialisierbar machen
2. **Server-Grundgerüst** — WebSocket-Server, Lobby, Game-Code-System, Spieler-Join
3. **FoW-Filter serverseitig** — separaten gefilterten State pro Spieler berechnen
4. **Order-Submission & Validierung** — Client schickt Züge, Server prüft und speichert
5. **AI-Integration auf Server** — `ai_controller.gd` serverseitig für AI-Slots
6. **Runden-Auflösung** — Server löst Runde auf, schickt Updates an alle
7. **Kampfberichte verteilen** — korrekte Empfänger pro Report
8. **Disconnect & Reconnect** — AI-Übernahme, Token-basierter Wiedereinstieg
9. **`IGameBackend`-Abstraktion** — Vorbereitung für späteren lokalen Server
10. **Lobby-UI im Client** — Erstellen/Beitreten, Wartescreen, Spielerliste
