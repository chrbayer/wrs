# Weltraumschlacht

Ein rundenbasiertes Strategiespiel, entwickelt mit [Godot 4.6](https://godotengine.org/) und GDScript.

## Spielprinzip

2–4 Spieler (Mensch oder KI) kämpfen um die Vorherrschaft in einem zufällig generierten 2D-Universum aus Sternsystemen. Ziel ist es, alle Systeme zu erobern.

- **Sternsysteme** produzieren jede Runde Schiffe – je nach Produktionsrate und Produktionsmodus.
- **Fighter** sind schnelle Kampfschiffe, deren Moral bei langen Reisen sinkt.
- **Bomber** sind langsamer, treffen dafür härter, widerstehen Schilden und beschädigen die feindliche Produktion.
- **Kampf**: Verteidiger erhalten einen Bonus (1,5×). Batterien feuern vor dem Schiffskampf. Große Flotten werden in Wellen aufgeteilt.
- **Fog of War**: Nur Systeme in Reichweite eigener Sterne/Stationen sind sichtbar. Zuvor gesehene Systeme bleiben ausgegraut in Erinnerung.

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
- Fog of War mit Erinnerungssystem und Kampf-Intel
- Kampfberichte mit Systemhervorhebung
- Flottenentsendung mit Reisezeitanzeige (farbcodierte Pfeile)
- Schildkreuzungs-Vorschau im Flottenentsende-Dialog

## Starten

### Single-Player / Hot-Seat

Das Projekt in Godot 4.6 öffnen und die Hauptszene (`scenes/main.tscn`) starten.
Im Setup-Screen Spieleranzahl und KI-Taktiken wählen, dann „New Game" klicken.

### Netzwerk-Multiplayer

Der Netzwerk-Multiplayer besteht aus einem **Server** und einem oder mehreren **Clients**.

#### Server starten

Aus dem Projektordner (Entwicklung):

```bash
godot --headless res://scenes/server.tscn
```

Für eine exportierte Binärdatei:

```bash
./weltraumschlacht-server --headless res://scenes/server.tscn
```

Der Server lauscht standardmäßig auf Port **7777**. Im LAN ist keine weitere Konfiguration nötig.

#### Client verbinden (Spieler)

1. Spiel normal starten (`scenes/main.tscn`)
2. Im Hauptmenü **„Multiplayer"** wählen
3. **Server-Adresse** eingeben (z. B. `192.168.1.10:7777` oder `127.0.0.1:7777` für lokale Tests)
4. **Namen** eingeben
5. **„Create Game"** → Spiel erstellen und einen 4-buchstabigen Code erhalten, den andere Spieler zum Beitreten verwenden
   **oder „Join Game"** → Code des Hosts eingeben und beitreten
6. Sobald alle Spieler in der Lobby sind, startet der Host das Spiel mit **„Start Game"**

#### Spielablauf (simultan)

- Alle Spieler planen ihre Züge gleichzeitig: Produktion setzen, Flotten entsenden
- „End Turn" einreichen — der Server zeigt, wer noch nicht fertig ist
- Sobald alle eingereicht haben, löst der Server die Runde auf (Produktion → Rebellion → Flottenbewegung → Kampf)
- Jeder Spieler erhält seinen persönlichen Spielzustand (Fog of War serverseitig gefiltert) und Kampfberichte

#### Verbindungsabbruch

Bricht ein Spieler die Verbindung ab, übernimmt automatisch eine **Balanced-KI** seinen Slot.
Nach der Rückkehr: Server-Adresse und Namen erneut eingeben und den ursprünglichen **Spielcode** verwenden — der Server erkennt den Token und gibt den Slot zurück.

## Projektstruktur

```
scenes/
  main.tscn                  — Hauptspielszene (Single-Player & Hot-Seat)
  server.tscn                — Headless-Server-Einstiegspunkt
  star_system.tscn           — Sternsystem-Node
  multiplayer_lobby.tscn     — Netzwerk-Lobby (Join/Create/Warteraum)
scripts/
  main.gd                    — Spiellogik, UI, Rendering
  server_main.gd             — Headless-Server (WebSocket, Lobby, Routing)
  game_session.gd            — Spielsitzung (Rundenauflösung, Orders, KI)
  network_client.gd          — Client WebSocket-Wrapper
  game_backend.gd            — IGameBackend Interface
  local_backend.gd           — Single-Player-Backend
  network_game_backend.gd    — Multiplayer-Backend (Proxy → Server)
  multiplayer_lobby.gd       — Lobby-UI Script
  game_state_serializer.gd   — JSON-Serialisierung + FoW-Filter
  [weitere Spiellogik-Skripte]
assets/                       Grafiken und Ressourcen
```

## Lizenz

Siehe Repository für Lizenzinformationen.
