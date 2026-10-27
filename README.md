# Weltraumschlacht

Ein rundenbasiertes Strategiespiel, entwickelt mit [Godot 4.6](https://godotengine.org/) und GDScript.

## Spielprinzip

2–4 Spieler (Mensch oder KI) kämpfen um die Vorherrschaft in einem zufällig generierten 2D-Universum aus Sternsystemen. Ziel ist es, alle Systeme zu erobern.

- **Sternsysteme** produzieren jede Runde Schiffe – je nach Produktionsrate und Produktionsmodus.
- **Fighter** sind schnelle Kampfschiffe, deren Moral bei langen Reisen sinkt.
- **Bomber** sind langsamer, treffen dafür härter, widerstehen Schilden und beschädigen die feindliche Produktion.
- **Kampf**: Verteidiger erhalten einen Bonus (1,5×). Batterien feuern vor dem Schiffskampf. Große Flotten werden in Wellen aufgeteilt.
- **Fog of War**: Nur Systeme in Reichweite eigener Sterne/Stationen sind sichtbar. Zuvor gesehene Systeme bleiben ausgegraut in Erinnerung. Feindliche Transitflotten, die den Sensorradius eigener Systeme passieren, erscheinen als **Radar-Blips** (pulsierend = aktuell, gedimmt = Vorrunde).

## Features

- Zufällig generiertes Universum mit variabler Sternanzahl
- Rundenbasiertes Hot-Seat-Multiplayer für 2–4 Spieler
- **Netzwerk-Multiplayer** (LAN/Internet): autoritativer Server, simultane Züge, Fog of War serverseitig
- **KI-Gegner** mit 5 wählbaren Taktiken (Rush, Fortress, Economy, Bomber, Balanced)
- Zwei Schiffstypen: Fighter und Bomber mit gemischten Flotten
- Produktionssystem: Fighter, Bomber, Upgrades, Batteriebau, Schildaktivierung
- Verteidigungsbatterien (bis zu 5 pro System) mit Vorkampf-Phase
- **Schildlinien**: Territoriale Verteidigung zwischen Systemen mit Attrition, Blockade und Ring-Produktionsbonus
- **Raumstationen**: Offensive Vorposten hinter feindlichen Linien, gebaut durch Materiallieferung (Fighter/Bomber als FÄ)
- Graduierte Stations-Sichtbarkeit: Waffensignatur skaliert mit Garnisonsgröße
- **Rebellionsmechanik** als Anti-Snowball: Rebellensysteme produzieren aktiv Fighter (sinkende Rate, Untergrenze 1), Rückeroberung kostet -2 Produktion (statt normal -1)
- Fighter-Moral bei Fernangriffen
- Fog of War mit Erinnerungssystem, Kampf-Intel und Radar-Blips für feindliche Transitflotten
- Kampfberichte mit Systemhervorhebung
- Flottenentsendung mit Reisezeitanzeige (farbcodierte Pfeile)
- Schildkreuzungs-Vorschau im Flottenentsende-Dialog
- **Android/Touch:** Vollständige Touch-Bedienung (Tap, Doppeltap, Long-Press, Pinch-Zoom, Zwei-Finger-Pan); UI skaliert automatisch mit DPI; APK-Export via `build_android.sh`

## Starten

### Single-Player / Hot-Seat

Das Projekt in Godot 4.6 öffnen und die Hauptszene (`scenes/main.tscn`) starten.
Im Setup-Screen Spieleranzahl und KI-Taktiken wählen, dann „New Game" klicken.

Verfügbare Spieloptionen:

| Option | Default | Beschreibung |
|--------|---------|--------------|
| Galaxy Size | Medium | Kartengröße: Small / Medium / Large |
| Combat Balance | Standard | Verteidigerbonus: Aggressive / Standard / Defensive |
| Fog of War | On | Kriegsnebel an/aus |
| Victory | Conquest | Siegbedingung: Conquest / 75% Dom. / 60% Dom. |
| Rebellions | On | Rebellionsmechanik an/aus |
| Marauders | On | Marauder-Angriffe ab Runde 50 an/aus |
| Contested Systems | Off | FUT-35 Contested-Systems-Feature an/aus |

### Android (APK)

```bash
# Release-APK (ohne Signierung):
./build_android.sh

# Release-APK mit Keystore-Signierung (Umgebungsvariablen):
WRS_KEYSTORE_PATH=/path/to/release.keystore \
WRS_KEYSTORE_ALIAS=wrs \
WRS_KEYSTORE_PASS=geheim \
./build_android.sh

# Debug-APK:
./build_android.sh --debug
```

Ausgabe: `exports/wrs.apk` (Release) bzw. `exports/wrs_debug.apk` (Debug).

**Touch-Steuerung** (wird automatisch erkannt, wenn ein Touchscreen verfügbar ist):

| Geste | Aktion |
|-------|--------|
| Tap | System/Station/Waypoint auswählen |
| Doppeltap auf System | Fleet-Dialog öffnen |
| Doppeltap auf leere Fläche | Zoom-to-Fit (alle Systeme einpassen) |
| Long-Press | Fleet-Dialog / Patrol-Return (ersetzt Doppelklick) |
| Pinch | Karte zoomen |
| Zwei-Finger-Drag | Karte verschieben |
| Ein-Finger-Drag (leere Fläche) | Karte verschieben |
| Ein-Finger-Drag (Patrol-/Intercept-Modus) | Wegpunkt verschieben → Finger heben bestätigt |

### Netzwerk-Multiplayer

Der Netzwerk-Multiplayer besteht aus einem **Server** und einem oder mehreren **Clients**.

#### Öffentlicher Cloud-Server (empfohlen)

Unter `wrs.criby.de:7778` läuft ein fest gehosteter Server. Kein eigener Server nötig — einfach in der Lobby auf **„Use Public Server"** klicken, Namen eingeben und Spiel erstellen oder beitreten.

#### Eigenen Server starten (LAN / selbst gehostet)

Exportierte Binärdatei:

```bash
./start_server.sh
# Mit TLS (WSS):
./start_server.sh --tls-cert /etc/ssl/fullchain.pem --tls-key /etc/ssl/privkey.pem
```

Via Docker:

```bash
docker run -d --name wrs-server \
  --read-only --tmpfs /tmp --cap-drop=ALL --security-opt no-new-privileges --pids-limit 256 \
  -v /var/lib/wrs/saves:/data \
  -v /var/lib/wrs/certs:/certs:ro \
  -p 7778:7778 \
  chrbayer/wrs-server:latest \
  --log-level=full --tls-cert=/certs/fullchain.pem --tls-key=/certs/privkey.pem \
  --token-expiry=604800 --max-sessions=20 \
  --llm-endpoint=http://192.168.1.50:8001/v1/chat/completions
```

Der Container läuft als UID/GID **10001** (nicht root): beide Host-Verzeichnisse müssen `10001:10001`
gehören (`privkey.pem` 600). Geschrieben wird nur nach `/data` (Saves, Logs) und `/tmp`, daher funktioniert
`--read-only`. Argumente hinter dem Image **ersetzen** das Standard-`CMD` (`--log-level=full`) — ohne
erneutes `--log-level=full` ist das MP-Spiel-Logging aus. Kein führendes `--` nötig, das steht im Entrypoint.

Der Server lauscht standardmäßig auf Port **7778**. Im LAN ist keine weitere TLS-Konfiguration nötig.

**LLM-KI-Spieler (FUT-37):** Der Reasoning-freie `llama-server` läuft auf einem **separaten Rechner im LAN**
(nicht im Container, nicht auf dem Docker-Host). Zeige den Server per Parameter darauf:
`--llm-endpoint=http://<lan-ip>:8001/v1/chat/completions` (optional `--llm-grammar-endpoint=…` für eine
getrennte Grammatik-Instanz; sonst folgt sie automatisch dem Haupt-Endpoint). Der `llama-server` dort muss
auf einer erreichbaren Adresse lauschen — mit `--host 0.0.0.0` (oder seiner LAN-IP) starten; der Default
`--host 127.0.0.1` ist vom Container aus **nicht** erreichbar. Alternativ statt des Parameters die Env-Variable
`WRS_LLM_ENDPOINT` (`docker run -e WRS_LLM_ENDPOINT=…`); der Parameter hat Vorrang. Ohne Konfiguration fällt
der Default auf `127.0.0.1:8001` zurück (= der Container selbst → nicht nutzbar), d. h. LLM-Spieler brauchen
diese Angabe. Beim Start loggt der Server die aktiven Endpoints (`Server: LLM endpoint = …`).

#### Client verbinden (Spieler)

1. Spiel normal starten (`scenes/main.tscn`)
2. Im Hauptmenü **„Multiplayer"** wählen
3. **„Use Public Server"** klicken (füllt `wss://wrs.criby.de:7778` automatisch aus)
   — oder **Server-Adresse** manuell eingeben (z. B. `ws://192.168.1.10:7778` für LAN)
4. **Namen** eingeben
5. **„Create Game"** → Spiel erstellen und einen 4-buchstabigen Code erhalten, den andere Spieler zum Beitreten verwenden
   **oder „Join Game"** → Code des Hosts eingeben und beitreten
6. Sobald alle Spieler in der Lobby sind, startet der Host das Spiel mit **„Start Game"**

#### Spielablauf (simultan)

- Alle Spieler planen ihre Züge gleichzeitig: Produktion setzen, Flotten entsenden
- „End Turn" einreichen — der Server zeigt, wer noch nicht fertig ist
- Sobald alle eingereicht haben, löst der Server die Runde auf (Produktion → Rebellion → Flottenbewegung → Kampf)
- Jeder Spieler erhält seinen persönlichen Spielzustand (Fog of War serverseitig gefiltert) und Kampfberichte

#### Verbindungsabbruch & Wiederverbindung

- **Ein Spieler trennt die Verbindung:** Eine Balanced-KI übernimmt vorübergehend seinen Slot. Nach Rückkehr einfach erneut „Join Game" mit dem ursprünglichen Code eingeben — der gespeicherte Token wird automatisch erkannt und der Slot zurückgegeben.
- **Alle Spieler trennen gleichzeitig:** Das Spiel friert ein (keine KI-Übernahme). Der Server wartet 5 Minuten (konfigurierbar) auf Wiederverbindung. Bei Ablauf wird der Spielstand gespeichert und die Sitzung beendet.

#### Einem laufenden Spiel beitreten

Solange noch menschlich konfigurierte Slots frei sind (beim Start noch nicht belegt), kann ein neuer Spieler auch nach Spielbeginn beitreten. Einfach Code + Name eingeben und „Join Game" klicken.

---

## Datenspeicherung

Alle Daten werden im Godot-Benutzerdatenverzeichnis abgelegt (`user://`):

| Betriebssystem | Pfad |
|---|---|
| Linux | `~/.local/share/godot/app_userdata/Weltraumschlacht/` |
| Windows | `%APPDATA%\Godot\app_userdata\Weltraumschlacht\` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Weltraumschlacht/` |

### Server

| Datei/Verzeichnis | Inhalt |
|---|---|
| `mp_saves/<CODE>.json` | Gespeicherter Multiplayer-Spielstand pro Sitzungscode (wird nach jeder Runde aktualisiert; bei Abandon-Timeout überschrieben) |

### Client

| Datei/Verzeichnis | Inhalt |
|---|---|
| `saves/<Name>.json` | Single-Player-Spielstände (manuell gespeichert/geladen) |
| `mp_tokens.json` | Multiplayer-Sitzungstokens: enthält für jeden Spielcode den Server-URL und den eigenen Token zur Wiederverbindung; veraltete Einträge werden automatisch entfernt, sobald der Server bestätigt, dass die Sitzung nicht mehr existiert |

> **Hinweis:** In Godot ist `user://` am Projektnamen gebunden, nicht am Startverzeichnis. Laufen Server und Client auf demselben Rechner (auch aus verschiedenen Verzeichnissen), teilen sie sich dasselbe `user://`-Verzeichnis. Das ist unkritisch, da Server nur `mp_saves/` und Clients nur `saves/` und `mp_tokens.json` nutzen.

## Projektstruktur

```
scenes/
  main.tscn                  — Hauptspielszene (Single-Player & Hot-Seat)
  server.tscn                — Headless-Server-Einstiegspunkt
  star_system.tscn           — Sternsystem-Node
  multiplayer_lobby.tscn     — Netzwerk-Lobby (Join/Create/Warteraum)
scripts/
  main.gd                    — Spiellogik, UI, Rendering; Touch-Modus & Map-Pan/Zoom
  touch_handler.gd           — Touchgesten-State-Machine (tap/pinch/drag/long-press)
  server_main.gd             — Headless-Server (WebSocket, Lobby, Routing)
  game_session.gd            — Spielsitzung (Rundenauflösung, Orders, KI)
  network_client.gd          — Client WebSocket-Wrapper
  game_backend.gd            — IGameBackend Interface
  local_backend.gd           — Single-Player-Backend
  network_game_backend.gd    — Multiplayer-Backend (Proxy → Server)
  multiplayer_lobby.gd       — Lobby-UI Script (Touch-Scaling, Virtuelle Tastatur)
  server_config.gd           — Öffentlicher Server-Konstanten (URL, Port, TLS)
  game_state_serializer.gd   — JSON-Serialisierung + FoW-Filter
  [weitere Spiellogik-Skripte]
build_android.sh             — Android-APK-Export (Release/Debug)
build_client.sh              — Linux-Client-Export
build_server.sh              — Linux-Server-Export
build_docker.sh              — Docker-Image-Build für den Cloud-Server
export_presets.cfg           — Godot-Exportpresets (Linux Server/Client, Android)
assets/                      — Grafiken und Ressourcen
```

## Lizenz

Siehe Repository für Lizenzinformationen.
