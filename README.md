# Weltraumschlacht

Rundenbasiertes Strategiespiel im Weltraum: Sterne erobern, Schiffe bauen, Flotten schicken. Alle Spieler geben ihre Befehle gleichzeitig, dann wird die Runde ausgerechnet.

Dieser Zweig (`flutter`) ist der **Neubau in Flutter und Dart**. Das bisherige Spiel in Godot liegt vollständig auf dem Zweig `master`.

Stand: Stufe 2, bis zu vier Menschen und Computer, an einem Gerät oder online. Was wann kommt, steht in [NEUBAU-MECHANIKEN.md](NEUBAU-MECHANIKEN.md).

## Aufbau

| Ordner | Inhalt |
|---|---|
| `app` | das Spiel für Android, Web, Linux und Windows |
| `packages/wrs_core` | Regeln, Spielzustand, Kartengenerator; reines Dart |
| `packages/wrs_ai` | Computergegner und Simulator |
| `packages/wrs_protocol` | Nachrichten zwischen App und Server |
| `frame` | gemeinsames Gerüst mit Fogfront, ein [eigenes Repository](https://github.com/chrbayer/rundenspiel-geruest) als Submodul |
| `server` | Server für Online-Spiele, siehe [docs/server.md](docs/server.md) |

Mehr dazu: [Regeln](docs/regeln.md), [Architektur](docs/architektur.md), [Version veröffentlichen](RELEASE.md).

## Entwickeln

Benötigt die Flutter-Fassung aus `.flutter-version`.

```sh
git clone --recurse-submodules https://github.com/chrbayer/wrs.git
flutter pub get                 # im Hauptordner, für alle Pakete
./check.sh                      # alle Prüfungen, vor jedem Commit
(cd app && flutter run)
(cd app && flutter gen-l10n)    # nach Änderungen an app/lib/l10n/*.arb
(cd app && flutter test tool/pictures_test.dart)   # Bilder nach build/agent/bilder
dart run wrs_ai:simulate games=1000 players=4      # Computer gegen Computer
./build_android.sh              # APKs nach build/deliver
```

## Lizenz

Copyright © 2026 Christoph Bayer

- App und Pakete: [GNU GPL, Version 3](LICENSE)
- `server`: [GNU AGPL, Version 3](server/LICENSE)
