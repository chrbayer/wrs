# FUT-22 Konzept: Client-Server-Architektur / Netzwerk-Multiplayer

> Status: Konzeptphase — Entscheidungen noch offen (gekennzeichnet mit ❓)

---

## 1. Ziele

- Mehrere menschliche Spieler können von verschiedenen Geräten aus gleichzeitig spielen
- Server ist autoritativ (keine Cheating-Möglichkeit durch Clientmanipulation)
- Fog of War wird serverseitig berechnet (jeder Spieler bekommt nur seine Sicht)
- Single-Player bleibt unverändert funktionsfähig (kein Networking-Overhead)
- Codebase bleibt wartbar — keine doppelte Spiellogik

---

## 2. Programmiersprache und Framework: Server

### Option A — Godot Headless Server (Empfehlung)

Godot kann mit `--headless` als reiner Serverprozess ohne Fenster/Rendering laufen.

```
godot --headless --main-pack server.pck
```

**Vorteile:**
- **Keine Code-Duplikation**: `combat.gd`, `ship_types.gd`, `universe_generator.gd`, `star_system.gd` etc. laufen identisch auf Server und Client
- Eine Sprache (GDScript) für alles
- Godot hat eingebautes Networking (WebSocket, ENet/UDP)
- Spiellogik-Bugs müssen nur an einer Stelle gefixt werden

**Nachteile:**
- Godot als Server ist unkonventionell (kein Standard-Deployment wie Docker+Python)
- Godot-Prozess ist schwergewichtiger als ein reiner Python/Go-Server
- Weniger Tooling für Server-Monitoring, Logging, Load Balancing

### Option B — Externer Server (Python/Go/Node)

Spiellogik wird in einer zweiten Sprache reimplementiert oder als dünne Relay-Schicht gebaut.

**Vorteile:**
- Standard-Webserver-Ökosystem (Docker, Kubernetes, Cloud-Hosting)
- Leichtgewichtig, skalierbar

**Nachteile:**
- Spiellogik muss in zwei Sprachen synchron gehalten werden — sehr fehleranfällig
- Bei jedem Balance-Tweak (z.B. REBELLION_DEFECTION_FACTOR) muss der Server mitgepflegt werden
- Für ein Ein-Team-Projekt nicht empfohlen

### ➡ Empfehlung: Option A (Godot Headless)

Der entscheidende Vorteil für dieses Projekt: Die Spiellogik ist komplex (Rebellion, Schildlinien, Stationen, Kampfauflösung). Sie in zwei Sprachen zu halten wäre ein dauerhafter Wartungsaufwand. Godot Headless ist die pragmatische Lösung.

---

## 3. Interface-Schnitt: Wo läuft die Spiellogik?

### Modell: Autoritativer Server (empfohlen für Rundenspiele)

```
Client (Godot)          Server (Godot Headless)
─────────────────       ──────────────────────────────
UI, Rendering    ←───── Spielzustand (pro Spieler gefiltert)
Eingaben         ───►   Spiellogik: Produktion, Kampf,
                         Rebellion, Schildlinien, FoW-Filter
```

**Turnablauf:**
1. Spieler A & B verbinden sich mit dem Server, Server erstellt Spielzustand
2. Jeder Spieler macht seinen Zug (Flotten schicken, Produktion setzen, Daueraufträge)
3. Jeder Spieler drückt "End Turn" — Client schickt Orderpaket an Server
4. Server wartet, bis **alle** Spieler ihre Orders submitted haben (❓ oder sequenziell?)
5. Server löst die Runde auf (Produktion, Rebellion, Flottenbewegung, Kampf)
6. Server berechnet FoW für jeden Spieler separat
7. Server schickt jeden Spielern seinen persönlichen Spielzustand
8. Clients aktualisieren ihre Darstellung, nächste Runde beginnt

**Fog of War serverseitig:** Jeder Spieler empfängt nur Daten zu Systemen in seiner Sichtweite. Der Server hat den globalen Zustand, schickt aber gefilterte Pakete. Das verhindert, dass Spieler durch Netzwerkinspektion den FoW umgehen.

### Gleichzeitig oder sequenziell? ❓

**Option 1 — Simultane Züge** (Empfehlung):
Alle Spieler ziehen gleichzeitig, Server wartet auf alle, löst dann auf.
- Kürzere Wartezeiten, kein "Spieler B muss warten bis Spieler A fertig ist"
- Entspricht dem aktuellen Spieldesign (alle Züge pro Runde gleichzeitig)

**Option 2 — Sequenzielle Züge:**
Spieler A, dann Spieler B, dann Server-Auflösung.
- Einfacher zu implementieren, kein "alle warten auf alle"
- Gibt dem letzten Spieler einen Informationsvorteil (sieht FoW-Update von A)

---

## 4. Single-Player: Wie funktioniert es weiterhin?

### Option A — Lokaler eingebetteter Server (Empfehlung)

Single-Player startet automatisch einen lokalen Server im selben Prozess (oder als unsichtbarer Kindprozess). Der Client verbindet sich auf `localhost`. Für den Spieler merkt sich nichts.

**Vorteil:** Eine Codebasis, ein Spielfluss für Single- und Multiplayer.
**Nachteil:** Etwas mehr Startaufwand, komplexere Initialisierung.

### Option B — Getrennter Code-Pfad (aktuell, kein Networking)

Single-Player bleibt wie heute in `main.gd` ohne jedes Networking. Multiplayer ist ein separater Modus mit eigenem Scene-Tree.

**Vorteil:** Single-Player bleibt einfach und risikolos.
**Nachteil:** Spiellogik existiert zweimal (lokal in `main.gd` + serverseitig). Bei Bugfixes müssen beide Pfade gepflegt werden.

### ➡ Empfehlung: Option B (getrennter Pfad) für den Start

Pragmatisch: Single-Player bleibt unberührt. Multiplayer wird als neuer Modus aufgebaut. Erst wenn Multiplayer stabil ist, kann man konsolidieren. Verhindert, dass Single-Player durch Networking-Refactoring kaputt geht.

---

## 5. Protokoll: Wie kommunizieren Client und Server?

### WebSocket + JSON (Empfehlung)

- Godot hat eingebauten WebSocket-Support (`WebSocketServer`, `WebSocketClient`)
- JSON ist lesbar, debuggbar, flexibel
- Kein Binary-Protokoll nötig für ein Rundenspiel (kein Performance-Druck)

**Nachrichtentypen (Entwurf):**

```
Client → Server:
  { "type": "join_game", "game_code": "ABCD", "player_name": "Alice" }
  { "type": "submit_orders", "orders": { "fleets": [...], "production": {...} } }
  { "type": "end_turn" }

Server → Client:
  { "type": "game_state", "systems": [...], "fleets": [...], "turn": 5 }
  { "type": "combat_report", "reports": [...] }
  { "type": "waiting_for_players", "ready": [0, 1], "missing": [2] }
  { "type": "game_over", "winner": 1 }
```

---

## 6. Authentication & Datensicherheit

### Anforderungen (abhängig von Zielplattform) ❓

| Szenario | Auth-Bedarf | Verschlüsselung |
|---|---|---|
| **LAN** (Heimnetz, Freunde vor Ort) | Minimal: Game-Code reicht | Optional (Netz ist vertrauenswürdig) |
| **Internet** (über das Web) | Session-Tokens, kein Account nötig | WSS (TLS) zwingend |

### Empfehlung für Start: LAN-First

1. Server generiert 4-buchstabigen Game-Code (z.B. `KPQZ`)
2. Mitspieler geben Code + Name ein und verbinden sich per IP
3. Kein Passwort, kein Account — für Freundesgruppen ausreichend
4. Datenvalidierung auf dem Server (Server verwirft ungültige Orders, z.B. Flotte von fremdem System)

### Falls Internet-Multiplayer gewünscht:

- WSS (WebSocket over TLS) für Transportverschlüsselung
- Server generiert pro Spieler einen Session-Token nach dem Join
- Token wird bei jeder Nachricht mitgeschickt und serverseitig validiert
- Kein OAuth/Account-System nötig — ephemere Token für die Spieldauer reichen

---

## 7. Architektur-Übersicht

```
┌─────────────────────────────────────────────────────────┐
│                    Godot Client                          │
│  main.gd (UI, Rendering, Input)                         │
│  network_client.gd  ←──── neu                           │
│    WebSocket → sendet Orders, empfängt Spielzustand     │
└────────────────────────┬────────────────────────────────┘
                         │ WebSocket (JSON)
                         │
┌────────────────────────▼────────────────────────────────┐
│                 Godot Headless Server                    │
│  server_main.gd       ←──── neu (Entry Point)           │
│  game_session.gd      ←──── neu (Spielzustand, FoW)     │
│  ────────────────────────────────────────────────────   │
│  combat.gd            (unverändert)                     │
│  ship_types.gd        (unverändert)                     │
│  universe_generator.gd (unverändert)                    │
│  star_system.gd       (unverändert, als Resource)       │
└─────────────────────────────────────────────────────────┘
```

**Neue Dateien (geschätzt):**
- `scripts/network_client.gd` — Client-seitiger WebSocket-Manager
- `scripts/server_main.gd` — Server Entry Point, Lobby-Verwaltung
- `scripts/game_session.gd` — Eine Spielsitzung (Spielzustand + Spieler)
- `scenes/multiplayer_lobby.tscn` — Lobby-UI (Game erstellen / beitreten)

---

## 8. Offene Entscheidungen ❓

| # | Frage | Optionen |
|---|---|---|
| 1 | **Zielplattform** | LAN only vs. Internet |
| 2 | **Zugmodus** | Simultan (alle gleichzeitig) vs. Sequenziell |
| 3 | **Single-Player-Pfad** | Getrennter Pfad (empfohlen) vs. über lokalen Server |
| 4 | **AI in Multiplayer** | AI-Slots auf dem Server vs. nur menschliche Spieler |
| 5 | **Spieler-Reconnect** | Was passiert bei Verbindungsabbruch? Auto-AI-Übernahme? |
| 6 | **Hosting** | Jeder kann Server starten (P2P-ähnlich) vs. dedizierter Cloud-Server |

---

## 9. Empfohlene Implementierungsreihenfolge

1. **Server-Grundgerüst**: Lobby, Verbindungsmanagement, Game-Code-System
2. **Spielzustand-Serialisierung**: Alle Spielobjekte als JSON-serialisierbar machen
3. **FoW-Filter serverseitig**: Separater Zustand pro Spieler
4. **Order-Submission**: Client schickt Züge, Server validiert und speichert
5. **Runden-Auflösung**: Server löst Runde auf, schickt Updates
6. **Kampfberichte**: Berichte korrekt an involvierte Spieler verteilen
7. **Reconnect-Handling**
8. **Lobby-UI im Client**
