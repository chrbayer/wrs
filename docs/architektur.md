# Architektur (Neubau)

```
app/                 Flutter-App
packages/wrs_core/   Regeln, Spielzustand, Kartengenerator
packages/wrs_ai/     Computergegner, Simulator
```

`wrs_core` hängt von nichts ab, `wrs_ai` nur davon. Der Aufbau folgt Fogfront (`~/Empire`).

## Regelkern

```
newGame(Einstellungen) -> Zustand
viewFor(Zustand, Spieler) -> Spielersicht
Spielersicht.check(Befehl) -> null | Regelverstoß
Spielersicht.after(Befehl) -> geplante Sicht
resolveRound(Zustand, Befehle je Spieler) -> neuer Zustand + Ereignisse je Spieler
```

- **Eine Regel steht an genau einer Stelle.** App, KI und Rundenauflösung prüfen Befehle mit demselben `check`.
- App und KI arbeiten nur mit der Spielersicht. Sie enthält weder verdeckte Besatzungen noch den Startwert der Karte.
- **Deterministisch:** gleicher Zustand und gleiche Befehle ergeben dasselbe Spiel, nativ und im Web. Eigener Zufallsgenerator, Entfernungen in ganzen Zahlen.
- Eine Runde ist eine feste Folge von Phasen (`_Round` in `engine.dart`). Neue Mechaniken werden eine eigene Phase oder Teil einer vorhandenen.
- `Force` fasst Schiffe zusammen, weitere Schiffstypen werden dort weitere Felder.
- `GameState.history` schreibt je Runde Sterne, Schiffe und Produktion aller Spieler mit, für eine spätere Statistik.
- Spielstände tragen eine Versionsnummer (`GameState.version`).

## Computergegner
- `computerCommands(Spielersicht) -> Befehle`. Merkt sich nichts, kann also jederzeit einen Platz übernehmen, und entscheidet immer gleich.
- Eine Taktik ist ein Satz Zahlen (`Tactic`), kein eigenes Programm.
- `simulate` verteilt Partien auf die Hälfte der Prozessorkerne. `vary=attackOdds:1.6` misst eine geänderte Zahl, mit reihum getauschten Plätzen auf derselben Karte.

Stand 2026-12-31, mittlere Karte, je 2000 Partien: alle entschieden. Median 59 Runden zu zweit, 68 zu viert (Eroberung), 44 und 36 bei 75 % und 60 % Dominanz. Zu viert gewinnt jeder Platz 23 bis 26 %. Diese Zahlen entstanden mit etwas vorsichtigeren Werten als den jetzigen.

## App
- `GameSession` ist die Schnittstelle zum Spiel, `LocalSession` die Umsetzung für dieses Gerät. Eine Online-Partie wird eine weitere Umsetzung, die Bildschirme bleiben gleich.
- Befehle einer Runde bleiben bis zum Rundenende zurücknehmbar.
- Gespeichert wird nach jedem Befehl und jeder Runde, samt geplanter Befehle.
- Auf hochkant gehaltenen Bildschirmen zeichnet `MapCamera` die Karte gedreht.

## Netzwerk (Stufe 2, noch nicht gebaut)
Übernommen wird das System aus Fogfront in seinem dann aktuellen Stand; vor Beginn dort nachsehen (`docs/architektur.md`, `server/`, `packages/empire_protocol/`). Stand 0.50.0:

- **Tickets statt Konten:** Ein sechsstelliger Code führt in eine wartende Partie, ein geheimes Ticket gehört zu einem Platz. Der Server kennt nur den Hash. In Links steht beides hinter dem `#`.
- Die App denkt sich das Ticket selbst aus. Geht die Antwort verloren, fragt sie mit demselben noch einmal und belegt keinen zweiten Platz.
- HTTP zum Erstellen, Beitreten und für die Übersicht, WebSocket für die Partie. Befehle tragen eine Kennung und werden nur einmal ausgeführt.
- Ein Prozess, eine SQLite-Datei; je Partie läuft alles nacheinander (`Room`). Fristen und Partien überstehen Neustarts.
- Begrenzer gegen Raten und Überlastung, offene Partien für alle, Benachrichtigungen ohne Firebase.

**Anzupassen ist vor allem eines:** In Fogfront wird nacheinander gezogen, hier gleichzeitig. Statt eines aktuellen Spielers gibt es je Platz „Befehle abgegeben oder nicht". Die Runde wird ausgerechnet, sobald alle abgegeben haben oder die Frist endet.
