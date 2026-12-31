# Weltraumschlacht

Rundenbasiertes Strategiespiel im Weltraum: Sterne erobern, Schiffe bauen, Flotten schicken. Alle Spieler geben ihre Befehle gleichzeitig, dann wird die Runde ausgerechnet.

Dieser Zweig (`flutter`) ist der **Neubau in Flutter und Dart**. Das bisherige Spiel in Godot liegt vollständig auf dem Zweig `master`.

Stand: Stufe 1, ein Mensch gegen ein bis drei Computer. Was wann kommt, steht in [NEUBAU-MECHANIKEN.md](NEUBAU-MECHANIKEN.md).

## Aufbau

| Ordner | Inhalt |
|---|---|
| `app` | das Spiel für Android, Web, Linux und Windows |
| `packages/wrs_core` | Regeln, Spielzustand, Kartengenerator; reines Dart |
| `packages/wrs_ai` | Computergegner und Simulator |

Mehr dazu: [Regeln](docs/regeln.md), [Architektur](docs/architektur.md).

## Entwickeln

Benötigt die Flutter-Fassung aus `.flutter-version`.

```sh
flutter pub get                 # im Hauptordner, für alle Pakete
./check.sh                      # alle Prüfungen, vor jedem Commit
(cd app && flutter run)
(cd app && flutter gen-l10n)    # nach Änderungen an app/lib/l10n/*.arb
(cd app && flutter test tool/pictures_test.dart)   # Bilder nach build/agent/bilder
dart run wrs_ai:simulate games=1000 players=4      # Computer gegen Computer
```
