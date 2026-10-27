# FUT-22 Konzept: Client-Server-Architektur / Netzwerk-Multiplayer

> Status: Phase 1 (LAN) vollständig implementiert (alle 11 Schritte) · Phase 2 (Sicherheit) vollständig implementiert · Phase 3 (Cloud-Hosting, Modell A) vollständig implementiert — Phase 4 (Modell B: Lobby-Relay) geplant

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
| 5 | **Verbindungsabbruch** | AI übernimmt automatisch; Reconnect und AI-Rückgabe möglich; Abandon-Timeout nach konfigurierbarer Zeit |
| 6 | **Hosting** | Self-hosted primär (ein Spieler startet Server); Protokoll Cloud-kompatibel |

---

## 3. Server: Godot Headless

Godot läuft mit `--headless` als reiner Serverprozess ohne Fenster/Rendering.

```
godot --headless --main-pack server.pck
# Mit alternativen Parametern (z.B. für Tests):
godot --headless --main-pack server.pck -- --port=8888 --abandon-timeout=60 --reconnect-timeout=90 --inactivity-timeout=120
# Mit TLS (wss://) und Token-Expiry (7 Tage):
godot --headless --main-pack server.pck -- --tls-cert=/certs/fullchain.pem --tls-key=/certs/privkey.pem --token-expiry=604800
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

**Reconnect-Fenster (pro Spieler):** Nach einem Disconnect bekommt jeder Spieler ein individuelles Zeitfenster (`--reconnect-timeout=<s>`, Standard 60 s), in dem er reconnecten kann. Während dieses Fensters spielt die KI seinen Slot vorübergehend. Meldet er sich zurück, übernimmt er wieder die Kontrolle. Nach Ablauf des Fensters übernimmt die KI permanent; der Server sendet `player_ai_takeover`. Reconnects nach Ablauf werden abgelehnt. Das Fenster läuft pro Spieler getrennt.

Die verbliebenen Spieler sehen im Warte-Bildschirm (`waiting_for_players`) für jeden Spieler im Reconnect-Fenster einen laufenden Countdown.

**Abandon-Timeout:** Sobald kein menschlicher Spieler mehr vorhanden ist — weder verbunden noch im Reconnect-Fenster — startet ein Countdown (`ABANDON_TIMEOUT_SEC`, Standard 300 s). Die KI spielt währenddessen weiter, damit der Spielstand für einen Reconnect gültig bleibt. Läuft er ab, wird die Session vollständig freigegeben. Konfigurierbar via `--abandon-timeout=<Sekunden>`.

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
  { "type": "create_game", "player_name": "Alice", "settings": { "max_players": 4, "slots": [...], "password": "optional" } }
  { "type": "join_game", "game_code": "KPQZ", "player_name": "Bob", "password": "optional" }
  { "type": "load_game", "game_code": "KPQZ", "settings": { "password": "optional" } }
  { "type": "set_production", "system_id": 3, "mode": "BOMBERS" }
  { "type": "send_fleet", "source": 3, "target": 7, "fighters": 10, "bombers": 2 }
  { "type": "end_turn" }
  { "type": "reconnect", "token": "abc123" }   ← kein Passwort nötig (Token = Auth)

Server → Client:
  { "type": "game_joined", "player_id": 1, "token": "abc123", "game_code": "KPQZ" }
  { "type": "game_state", "systems": [...], "fleets": [...], "turn": 5 }
  { "type": "waiting_for_players", "ready": [0, 1], "missing": [2] }
  { "type": "combat_reports", "reports": [...] }
  { "type": "player_disconnected", "player_id": 2, "ai_takeover": true, "reconnect_timeout": 60.0 }
  { "type": "player_reconnected", "player_id": 2 }
  { "type": "player_ai_takeover", "player_id": 2 }
  { "type": "game_over", "winner_id": 1 }
```

---

## 8. Authentication & Datensicherheit

### Phase 1: LAN — implementiert ✅

1. Server generiert 4-buchstabigen Game-Code (z.B. `KPQZ`)
2. Host teilt Code + IP mit Mitspielern
3. Kein Passwort, kein Account
4. Server validiert alle Orders (kein Senden von fremden Systemen etc.)
5. Session-Token pro Spieler für Reconnect (128 Bit Entropie, in `user://mp_tokens.json`)
6. Tokens werden beim Spielende serverseitig (Save-Datei) und clientseitig gelöscht

### Phase 2: Internet — implementiert ✅

FUT-22 Phase 1 reichte für LAN im Vertrauensnetz. Für Internetbetrieb wurden implementiert:

- **Transportverschlüsselung** ✅ — `wss://` via `TLSOptions`; LAN (`ws://`) bleibt unverändert funktionsfähig
- **Session-Passwortschutz** ✅ — optionales Passwort beim Erstellen; Reconnect via Token benötigt kein Passwort
- **Rate-Limiting** ✅ — IP-basiertes Sliding-Window gegen Brute-Force auf Passwörter und Tokens
- **Token-Expiry** ✅ — Reconnect-Tokens aus wiederhergestellten Sessions werden nach konfigurierbarer Zeit ungültig

#### WSS: WebSocket over TLS

Godot's `WebSocketServer` unterstützt TLS nativ via `TLSOptions`. CLI-Parameter:

```
--tls-cert=<path>     Pfad zum TLS-Zertifikat (PEM, z.B. Let's Encrypt fullchain.pem)
--tls-key=<path>      Pfad zum privaten Schlüssel (PEM)
```

Sind beide angegeben, wechselt der Server auf `wss://`; sonst bleibt er bei `ws://` (LAN-kompatibel). Der Client (`network_client.gd`) erkennt automatisch am URL-Schema, ob TLS aktiv ist — `connect_to_url()` unterstützt beide Schemas nativ. Die Lobby-UI verwendet das Präfix des eingegebenen Server-Feldes (`wss://host` → TLS, sonst `ws://`).

**Zertifikat:** Self-signed für LAN-Tests; Let's Encrypt (Certbot/ACME) für öffentliche Server.

#### Game-Passwortschutz

Optionales Passwort, vom Host beim Erstellen in `settings.password` gesetzt. Serverseitig in `GameSession._password` gespeichert (nicht persistiert — beim Laden einer gespeicherten Session setzt der Host es neu via `load_game` settings).

```
create_game:  { ..., "settings": { ..., "password": "optional" } }
join_game:    { ..., "password": "optional" }
load_game:    { ..., "settings": { "password": "optional" } }
reconnect:    { "token": "..." }  ← kein Passwort nötig

Fehlerantwort: { "type": "error", "message": "wrong password" }
```

Die Lobby zeigt ein Passwortfeld (`secret = true`) unter dem Spielernamen. Falsche-Passwort-Fehler focussieren das Feld automatisch.

#### Rate-Limiting

IP-basiertes Sliding-Window gegen Brute-Force auf Passwörter und Session-Tokens:

- Max. `MAX_FAILED_ATTEMPTS` (10) Credential-Fehler pro IP in `ATTEMPT_WINDOW_SEC` (60 s)
- Fehlversuche werden gezählt bei: falschem Passwort (join), ungültigem Token (reconnect)
- Überschreitung: neue Verbindungen von dieser IP werden sofort getrennt (`"rate limited"`)

#### Token-Expiry bei Server-Restart

Wenn der Server neu startet und eine gespeicherte Session wiederherstellt, können Tokens aus der Save-Datei weiterhin für Reconnects genutzt werden. Mit `--token-expiry` werden solche Tokens nach einer konfigurierbaren Zeit ungültig:

```
--token-expiry=<seconds>   Maximales Alter eines Save-Timestamps für Reconnects (0 = deaktiviert)
```

- Prüfung erfolgt erst nach dem Auffinden des Tokens — keine False Positives bei fremden Sessions
- Reconnect gibt `{"type":"error","message":"token expired"}` zurück (kein Brute-Force-Zähler)
- Der Client zeigt die Fehlermeldung an und entfernt die gespeicherten Tokens für dieses Spiel
- Sinnvoller Richtwert: `604800` (7 Tage); Standard: `0` (abwärtskompatibel, kein Ablauf)

#### Betroffene Dateien (Phase 2)

| Datei | Änderung | Status |
|-------|----------|--------|
| `scripts/server_main.gd` | TLS-Variablen + CLI-Parsing, `accept_stream` mit TLS, Passwort-Extraktion in join/load, Rate-Limiting, `--token-expiry` CLI-Parsing, `_handle_reconnect` routet "token expired" separat | ✅ Done |
| `scripts/game_session.gd` | `_password`, `_token_expiry_sec`, `_save_timestamp`; `init()` + `reconnect_player()` + `resume_from_save()` erweitert | ✅ Done |
| `scripts/network_client.gd` | `send_join_game` + password-Parameter (wss:// bereits nativ unterstützt) | ✅ Done |
| `scripts/multiplayer_lobby.gd` | `password_input` (`@onready`), Passwort in create/join settings, Fehlerbehandlung "wrong password" | ✅ Done |
| `scenes/multiplayer_lobby.tscn` | `PasswordLabel` + `PasswordInput` (secret=true) nach `PlayerNameInput` | ✅ Done |

---

## 9. Hosting

### Self-hosted (primär) — implementiert ✅

- Ein Spieler startet den Server (Knopf "Spiel hosten" im Menü oder separates Binary)
- Andere verbinden sich per IP + Game-Code
- Für LAN: IP im lokalen Netz, keine Port-Forwarding-Probleme
- Für Internet: Host muss Port freigeben (Standard: 7778, konfigurierbar via `--port=<n>`)

### Cloud-Hosting & Lobby-Server

#### Modell A: Zentraler Cloud-Spielserver (✅ implementiert)

Ein fest gehosteter Server mit bekannter Domain. Spieler geben nur den Game-Code ein, keine IP.

**Mehrere parallele Spiele — bereits unterstützt:** Die Serverarchitektur war von Anfang an für Parallelspiele ausgelegt. `server_main.gd` verwaltet beliebig viele Sessions gleichzeitig:

- `_sessions: Dictionary` — `game_code → GameSession` — unbegrenzt viele Sessions
- `_peer_map` — routet jeden Peer per `game_code` zur richtigen Session
- `_generate_game_code()` — prüft bereits auf Kollisionen mit laufenden Sessions
- Jede `GameSession` ist ein eigenständiger Szenen-Node ohne geteilten Zustand

Es ist **kein Code-Aufwand** nötig, damit ein Cloud-Server mehrere Gruppen gleichzeitig bedient. Der gesamte Aufwand für Modell A beschränkt sich auf:

| Schritt | Aufwand |
|---------|---------|
| Server öffentlich erreichbar (Domain + Port) | Infrastruktur |
| WSS/TLS (Phase 2) | ~50 Zeilen |
| „Öffentlicher Server"-Button in Lobby-UI | ~10 Zeilen + UI |
| `server_config.gd` mit konfigurierbarer Domain | ~5 Zeilen |
| Optionales `MAX_SESSIONS`-Limit | ~5 Zeilen |

```
Spieler A (Client)        Spieler B (Client)
       │  wss://wrs.example.com:7778  │
       └──────────────┬───────────────┘
                      │
              ┌───────▼────────┐
              │  Cloud-Server  │
              │  (Godot Head.) │
              └────────────────┘
```

**Deployment via Docker:**

```dockerfile
FROM debian:bookworm-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      libgl1 libgles2 libx11-6 libxext6 \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY exports/wrs_server /app/wrs_server
RUN chmod 755 /app/wrs_server
RUN useradd --system --uid 10001 --home-dir /data --shell /usr/sbin/nologin wrs
# Godot 4 schreibt user:// nach $XDG_DATA_HOME/godot/app_userdata/<projekt>/
# Mit XDG_DATA_HOME=/data und Volume /data bleiben Saves außerhalb des Containers —
# Container-Updates (Neubauen des Images) zerstören keine laufenden Spielsessions.
ENV XDG_DATA_HOME=/data XDG_CONFIG_HOME=/tmp/config XDG_CACHE_HOME=/tmp/cache
VOLUME /data
EXPOSE 7778
USER 10001:10001
ENTRYPOINT ["/app/wrs_server", "--headless", "--"]
CMD ["--log-level=full"]
```

**Beispiel-Run:**
```bash
docker run -d \
  --read-only --tmpfs /tmp --cap-drop=ALL --security-opt no-new-privileges --pids-limit 256 \
  -v /var/lib/wrs/saves:/data \
  -v /var/lib/wrs/certs:/certs:ro \
  -p 7778:7778 \
  wrs-server \
  --log-level=full --tls-cert=/certs/fullchain.pem --tls-key=/certs/privkey.pem \
  --token-expiry=604800 --max-sessions=20
```

Build-Skript: `./build_docker.sh [TAG]` — ruft `build_server.sh` auf, dann `docker build`.

TLS-Zertifikat via Let's Encrypt, als Volume `/certs/` gemounted. Empfohlene Mindest-VM: 1 vCPU, 512 MB RAM.

**Client-Änderung:** „Öffentlicher Server"-Option in der Lobby-UI. Konfigurierbare Konstante in einer neuen `server_config.gd`:

```gdscript
const PUBLIC_SERVER_HOST: String = "wrs.example.com"
const PUBLIC_SERVER_PORT: int = 7778
const PUBLIC_SERVER_TLS: bool = true
```

**Session-Restore nach Server-Restart:** Beim Start liest `server_main.gd` alle `user://mp_saves/*.json` ein und stellt Sessions wieder her. Clients reconnecten wie gewohnt via Token.

#### Modell B: Lobby-Relay + Self-hosted Server (Erweiterungsoption)

Separater leichtgewichtiger Dienst, der laufende Self-hosted Server registriert und Game-Codes zu Verbindungsadressen auflöst. Relevant wenn mehrere unabhängige Server-Instanzen unterstützt werden sollen (Community-Hosting, Turniere).

```
Self-hosted Server A          Self-hosted Server B
   wrs-clan.dyndns.org          192.168.1.5:7777
          │  register { code, url }  │
          └──────────┬───────────────┘
                     │
             ┌───────▼──────────┐
             │   Lobby-Server   │   REST-API (außerhalb Godot)
             │  code → url Map  │
             └───────┬──────────┘
                     │  resolve(code) → url
              ┌──────▼──────┐
              │   Client    │
              └─────────────┘
```

Neue CLI-Parameter (Server, Modell B):

| Argument | Beschreibung |
|----------|--------------|
| `--lobby-url=<url>` | URL des Lobby-Servers (aktiviert Modell B) |
| `--lobby-secret=<token>` | Auth-Token für Lobby-Registrierung |
| `--public-host=<host>` | Öffentlich erreichbare Adresse dieses Servers |

#### Betroffene Dateien (Cloud-Hosting)

| Datei | Änderung | Modell |
|-------|----------|--------|
| `scripts/multiplayer_lobby.gd` | „Öffentlicher Server"-Option | A |
| `scenes/multiplayer_lobby.tscn` | UI-Erweiterung | A |
| `scripts/server_main.gd` | Session-Restore, Lobby-Registrierung | A + B |
| neu: `scripts/server_config.gd` | Konfigurierbare Server-Konstanten | A |
| neu: `Dockerfile` | Container-Build | A |
| neu: `lobby_server/` | Eigenständiger Relay-Dienst (separates Repo) | B |

---

## 10. Neue Dateien (Übersicht, Phase 1)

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

## 11. Implementierungsreihenfolge (Phase 1 — abgeschlossen)

| # | Schritt | Datei(en) | Status |
|---|---------|-----------|--------|
| 1 | **Spielzustand-Serialisierung** — alle Spielobjekte JSON-serialisierbar | `game_state_serializer.gd`, `to_dict()`/`apply_dict()` in `star_system.gd`, `fleet.gd`, `player.gd` | ✅ Done |
| 2 | **Server-Grundgerüst** — WebSocket-Server, Lobby, Game-Code-System | `server_main.gd`, `game_session.gd` | ✅ Done |
| 3 | **FoW-Filter serverseitig** — `serialize_for_player()` filtert nach Sichtbarkeit | `game_state_serializer.gd` | ✅ Done |
| 4 | **Order-Submission & Validierung** — Client schickt Züge, Server prüft | `game_session.gd` (`_validate_order`) | ✅ Done |
| 5 | **AI-Integration auf Server** — `ai_controller.gd` serverseitig | `game_session.gd` (`_apply_ai_orders`) | ✅ Done |
| 6 | **Runden-Auflösung** — Server ruft `_process_turn_end()` auf | `game_session.gd` (`_resolve_turn`) | ✅ Done |
| 7 | **Kampfberichte verteilen** — korrekte Empfänger pro Report | `game_session.gd` (`_distribute_turn_results`) | ✅ Done |
| 8 | **Disconnect & Reconnect** — AI-Übernahme, Token-Wiedereinstieg, Abandon-Timeout | `game_session.gd`, `server_main.gd` | ✅ Done |
| 9 | **`IGameBackend`-Abstraktion** — Single-Player weiterhin unverändert | `game_backend.gd`, `local_backend.gd`, `network_game_backend.gd` | ✅ Done |
| 10 | **Lobby-UI im Client** — Erstellen/Beitreten, Wartescreen, Spielerliste | `multiplayer_lobby.gd`, `multiplayer_lobby.tscn` | ✅ Done |
| 11 | **UI-Integration** — `main.gd` nutzt `NetworkGameBackend`; Szenenumschaltung | `main.gd` (Hauptmenü + Multiplayer-Button) | ✅ Done |

## 12. Implementierungsreihenfolge (Phase 2: Sicherheit — abgeschlossen ✅)

| # | Schritt | Status |
|---|---------|--------|
| 1 | WSS-Unterstützung Server + Client (`--tls-cert`, `--tls-key`) | ✅ Done |
| 2 | Game-Passwortschutz (Create/Join) | ✅ Done |
| 3 | Rate-Limiting gegen Brute-Force | ✅ Done |
| 4 | Token-Expiry-Timestamp bei Server-Restart (`--token-expiry=<s>`) | ✅ Done |

## 13. Implementierungsreihenfolge (Phase 3: Cloud-Hosting — ✅ abgeschlossen)

| # | Schritt | Modell | Status |
|---|---------|--------|--------|
| 1 | `server_config.gd` mit konfigurierbarer Public-Server-URL | A | ✅ Done |
| 2 | „Öffentlicher Server"-Button in Lobby-UI | A | ✅ Done |
| 3 | `Dockerfile` + `build_docker.sh` + Deployment-Anleitung | A | ✅ Done |
| 4 | Session-Restore beim Serverstart (`_restore_sessions()`) | A + B | ✅ Done |
| 5 | `--max-sessions`-Limit für Cloud-Betrieb | A | ✅ Done |

## 14. Phase 4: Modell B — Lobby-Relay (Low-Prio, separates Repo)

Separater leichtgewichtiger Dienst für mehrere unabhängige Self-hosted Server. Relevant für Community-Hosting und Turniere.

| # | Schritt | Modell | Priorität |
|---|---------|--------|-----------|
| 1 | Lobby-Relay-Dienst (REST-API, separates Repo) | B | Niedrig |
| 2 | Server-Registrierung bei Lobby (`--lobby-url`, `--lobby-secret`, `--public-host`) | B | Niedrig |
| 3 | Client-seitige Lobby-Auflösung (Game-Code → Server-URL) | B | Niedrig |

## 15. TODO: MP-Order-Ketten-Lücke — fortgeschrittene Fleet-Aktionen fehlen (Analyse 2026-07-08)

**Nicht umgesetzt — nur Analyse.** Die MP-Order-Kette deckt aktuell nur die „Kern"-Befehle ab.
`game_session.handle_message` akzeptiert von Clients nur: `set_production`, `send_fleet`,
`build_station`, `build_station_battery`, `build_station_carrier`, `activate_shield`. Mehrere
menschliche Spieleraktionen haben **keinen** Netzwerk-Pfad und sind für MP-Spieler damit nicht verfügbar:

| Aktion | Client-Send | Server Queue-Match | Server Apply-Code | Status |
|---|---|---|---|---|
| **Patrouille** | ✅ | ✅ | ✅ (`_apply_patrol`) | ✅ **verdrahtet (2026-07-08)** |
| **Intercept** | ✅ | ✅ | ✅ (`_apply_intercept`, inkl. EF-20a-Speed) | ✅ **verdrahtet (2026-07-08)** |
| **Gift Fleet** | ✅ (via `send_fleet`) | ✅ | ✅ (`_apply_send_fleet`) | ✅ **funktioniert bereits** (kein eigener Order-Typ) |
| **Daueraufträge** | ✅ | ✅ | ✅ (`_execute_standing_orders`) | ✅ **verdrahtet (2026-07-08)** |
| **Schildlinien mit Station** (Station↔System / Station↔Station) | ✅ | ✅ | ✅ (`_activate_shield_by_entities`) | ✅ **verdrahtet (2026-07-09)** |
| **Träger park/launch/reload/re-task** (FUT-38) | ✅ | ✅ | ✅ (`_apply_park_carrier` etc.) | ✅ **verdrahtet (2026-07-09)** |

**Muster (vgl. MP-71/72):** eine MP-Order braucht drei Beine — (1) Client-Send (`network_client.gd` +
`network_game_backend.gd`), (2) Server-Queue-Match (`handle_message`), (3) Validate/Apply
(`game_session.gd`).

**Erledigt 2026-07-08 — Patrouille + Intercept:** `send_patrol`/`send_intercept`; `PatrolController`
benachrichtigt bei MP den Backend (optimistischer lokaler Fleet, per Server-State reconciled);
`handle_message` reiht `patrol`/`intercept` ein; `_apply_patrol`/`_apply_intercept` +
`_validate_patrol_intercept`. Intercept nutzt server-seitig die EF-20a-Reisezeit.

**Korrektur — Gift Fleet ist KEIN eigener Order-Typ:** client-seitig ist „Gift Fleet" nur ein UI-Modus,
der `_start_send_fleet` auf ein *verbündetes* System auslöst → er läuft über die (bereits MP-verdrahtete)
`send_fleet`-Kette. Der Server akzeptiert jedes gültige Ziel (keine Verbündeten-Ablehnung in
`_validate_send_fleet`), die Fracht wird bei Ankunft am verbündeten System übergeben. **Funktioniert im
MP bereits ohne Zusatzarbeit.**

**Erledigt 2026-07-08 — Daueraufträge:** persistenter Config-Zustand, kein per-Runde-Order.
`send_standing_orders` sendet die *volle* Liste des Spielers (idempotenter Replace); der Client synct
nach jeder Änderung (Save/Edit/Delete/Instant, `_sync_standing_orders_mp`). Server-Handler
`_handle_set_standing_orders` (nur während Planung, `not orders_submitted`) sanitisiert + ersetzt
`_game.standing_orders[player_id]`; die Ausführung (`_execute_standing_orders`, Schritt 2 der Auflösung)
prunt selbst Orders mit fremd gewordener Quelle. Im MP führt **nur der Server** aus (kein Doppel-Dispatch,
da der Client-Hotseat-Pfad `_on_continue_pressed` im MP nicht läuft).

**Erledigt 2026-07-09 — Schildlinien mit Station:** die gemischten `StationController
.try_activate_shield_mixed_*` senden jetzt `activate_shield(entity_a, entity_b)` mit Entity-IDs an den
Backend; server-seitig löst `_activate_shield_by_entities` (in `main.gd`) beide Endpunkte als System
*oder* Station auf und ruft die passende `_try_activate_shield` / `_try_activate_shield_mixed_*`;
`_validate_activate_shield` ist entity-aware (`_get_entity_owner`). **Latenten Bug mit-behoben:** die
Schild-Funktionen prüfen Besitz gegen `current_player`, das der Server nie umsetzte (blieb 0) → System↔
System-Schilde (MP-64) funktionierten faktisch nur für Spieler 0. Der Apply setzt `current_player` jetzt
für die Dauer der Aktivierung auf den handelnden Spieler (save/restore).

**Erledigt 2026-07-09 — Träger (FUT-38 Scheibe 6):** vier Order-Typen. `park_carrier` / `reload_carrier`
(von einem System/Station, wie `send_fleet` mit `is_parked`/`is_reload`); `carrier_dispatch` (mode 0 =
ganzer Träger → Ziel, mode 1 = nur Fighter starten) und `carrier_repark` operieren auf einem
**bestehenden** geparkten Träger, der server-seitig über seinen **Wegpunkt** identifiziert wird
(`_find_held_carrier_at(player_id, point)`). Apply reüsiert die geteilten `main.gd`-Funktionen
(`_dispatch_carrier_to_system` / `_launch_fighters_to_system` / `_repark_carrier` — server-sicher, da
`_update_fog_of_war` einen `server_mode`-Zweig hat). Client benachrichtigt bei jeder Aktion (optimistisch,
per Server-State reconciled). Freiraum-Wegpunkte werden bereits serialisiert (`Fleet.to_dict`, additiv).

**MP ist damit vollständig:** alle menschlichen Aktionen sind MP-fähig — Kern-Orders, Patrouille,
Intercept, Gift-Fleet, Daueraufträge, Stationsbau/Batterie/Träger-Bau, Flotten von/zu Stationen,
Schildlinien inkl. Stationen, sowie alle Träger-Funktionen (Parken/Nachladen/Dispatch/Re-park).
