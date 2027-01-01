# CLAUDE.md — Weltraumschlacht (WRS), Neubau in Flutter

Zuerst `MEMORY.md` im Hauptordner lesen und dort weiterpflegen; Hilfsskripte und Protokolle nach `build/agent/`.

Rundenbasiertes Strategiespiel im Weltraum in Flutter/Dart. Dieser Zweig (`flutter`) ist der Neubau. Das bisherige Godot-Spiel liegt vollständig auf `master` und lokal zum Nachschlagen in `build/agent/godot`; dort nichts Neues entwickeln.

## Grundsätze

- **Klein anfangen, dann erweitern.** Gebaut wird nur, was in `NEUBAU-MECHANIKEN.md` an der Reihe ist oder beauftragt wurde. Mechaniken werden nicht gestrichen, sondern bleiben als Option; verworfen wird erst nach Tests.
- **Eine Regel steht an genau einer Stelle**, für App, KI, Simulator und später den Server.
- **Vor jeder Netzwerkarbeit** `~/Empire` (Fogfront) ansehen und den dortigen Stand von Server, Netzwerk und Tickets übernehmen. Dort nur lesen, nie ändern. Aufbau hier: `docs/architektur.md`.
- **Was beide Spiele brauchen, gehört ins gemeinsame Gerüst** (Submodul `frame`, eigenes Repository `rundenspiel-geruest`): Startseite, Einstellungen, Anleitung, Sicherung, Online-Seiten, Serverteile. Spielinhalt bleibt hier. Vor Änderungen dort dessen `README.md` lesen, danach erst das Gerüst hochladen und dann hier `git add frame`.

## Projektstruktur

```
app/lib/
  main.dart, theme.dart, texts.dart   Start, Farben, zusammengesetzte Texte
  l10n/*.arb                          Texte Deutsch/Englisch (app_localizations*.dart sind erzeugt)
  map/                                Kamera, Gesten, Zeichnen der Karte
  screens/                            Start, neues Spiel, Partie, Sternfeld, Bericht, Bündnisse, Anleitung
  online/                             Online-Spiele: Tickets, Erstellen, Beitreten, OnlineSession
  session/                            GameSession (Schnittstelle), LocalSession, SaveStore
app/test/                             App-Tests
app/tool/pictures_test.dart           Bilder der Bildschirme nach build/agent/bilder
packages/wrs_core/lib/src/
  rules.dart                          alle Zahlen des Spiels
  state.dart, new_game.dart           Zustand, Kartengenerator
  view.dart                           Spielersicht; prüft und plant Befehle
  engine.dart, battle.dart            Rundenauflösung in Phasen, Kampf
  uprising.dart, pact.dart            Aufstände, Bündnisse
  command.dart, event.dart, rng.dart  Befehle, Ereignisse, Zufall
packages/wrs_ai/
  lib/src/computer_player.dart        Computergegner; eine Taktik ist ein Satz Zahlen
  bin/simulate.dart                   Simulator, nutzt mehrere Kerne
packages/wrs_protocol/                Nachrichten zwischen App und Server, dazu der Client (client.dart)
frame/                                gemeinsames Gerüst mit Fogfront (Submodul)
server/                               Server für Online-Spiele, Dockerfile, build_docker.sh
check.sh                              alle Prüfungen
```

## Regeln für den Code

- `wrs_core` bleibt reines Dart: kein Flutter, keine Ein-/Ausgabe, keine Uhrzeit. `wrs_ai` und `wrs_protocol` kennen nur `wrs_core`.
- Neue Spielwerte nur in `rules.dart`, nicht verstreut.
- App und KI arbeiten nur mit `PlayerView`, nie mit `GameState`. Was ein Spieler nicht wissen darf, darf auch nicht in Sicht oder Ereignissen stehen.
- Gleicher Zustand und gleiche Befehle müssen nativ und im Web dasselbe ergeben: nur den eigenen `Rng`, möglichst ganze Zahlen, Maps beim Speichern sortieren.
- Neue Mechaniken als eigene Phase oder klar abgegrenzter Teil einer Phase in `engine.dart`. Keine leeren Platzhalter auf Vorrat.
- Ändert sich die Speicherform, `GameState.version` anheben; ändern sich Nachrichten an den Server, `protocolVersion`.
- Sichtbare Texte immer in beide `.arb`-Dateien; Platzhalter `@…` nur in `app_en.arb`.
- Bezeichner und Kommentare auf Englisch, Dokumente auf Deutsch.

## Befehle

Flutter-Fassung: `.flutter-version`.

```bash
flutter pub get                                     # im Hauptordner, für alle Pakete
./check.sh                                          # vor jedem Commit
(cd app && flutter gen-l10n)                        # nach Änderungen an .arb
(cd app && flutter test tool/pictures_test.dart)    # Aussehen prüfen
dart run wrs_ai:simulate games=2000 players=4       # Computer gegen Computer
dart run wrs_ai:simulate games=2000 vary=attackOdds:1.6   # eine geänderte Zahl messen
(cd app && flutter build web)                       # ebenso: linux, apk --debug
./build_android.sh                                  # signierte APKs nach build/deliver, --github nur auf Auftrag
server/build_docker.sh                              # Image mit Server und Web-Version, --push nur auf Auftrag
```

Keine Prozesse zurücklassen:
- `flutter test` nie direkt an `head` oder `grep -m` hängen: Schließt die Ausgabe vorzeitig, bricht Flutter ab und lässt `flutter_tester` laufen. Erst in eine Datei unter `build/agent/` schreiben, dann lesen.
- F-Droid-Probebau nur über `build/agent/fdroid/probebau.sh <Codes>`. `sandbox.sh` dort gibt Gradle `-Dorg.gradle.daemon.idletimeout=300000` mit (über `GRADLE_OPTS`), sonst bleibt der Gradle-Dienst drei Stunden im Speicher. Beim Neuanlegen der Sandbox wieder eintragen.

## Dokumentation

| Datei | Inhalt |
|---|---|
| `docs/regeln.md` | **geltende Regeln** und bewusste Abweichungen vom Godot-Spiel |
| `docs/architektur.md` | Aufbau, Gründe, Netzwerk |
| `docs/server.md` | Server bauen und betreiben |
| `RELEASE.md` | Android-Version signieren und veröffentlichen, Weg zu F-Droid |
| `NEUBAU-MECHANIKEN.md` | alle Mechaniken nach Stufe 1, Stufe 2, Option |
| `REQUIREMENTS.md` | Anforderungen des Godot-Spiels als Vorlage; Abweichungen des Neubaus in der betroffenen Zeile hinter „➜ Neubau:“ |
| `BALANCE-ANALYSE.md`, `FUT-*.md`, `ToDo.md` | Godot-Spiel, nur Vorlage; nicht weiterpflegen |

Die Dokumente dürfen sich nie widersprechen. Im selben Commit anpassen:
- nach Regeländerungen `docs/regeln.md`, die Zeile in `REQUIREMENTS.md` und den Text der Anleitung in beiden `.arb`-Dateien
- nach fertigen Mechaniken `NEUBAU-MECHANIKEN.md`
- nach Änderungen am Aufbau `docs/architektur.md`

## Workflow

- Branch: `flutter`
- Nach Änderungen an Regeln, KI oder Balance simulieren, bevor committet wird. Verbesserungen auf neuen Karten (`seed=`) bestätigen.
- Commits auf Englisch: kurze imperative Zeile, dann Aufzählung der Änderungen.
