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
- Bündnisse sind eine eigene Phase (`_talk`, Daten in `pact.dart`). Fremde Bündnisse stehen in keiner Sicht.
- `Force` fasst Schiffe zusammen, weitere Schiffstypen werden dort weitere Felder.
- `GameState.history` schreibt je Runde Sterne, Schiffe und Produktion aller Spieler mit, für eine spätere Statistik.
- Spielstände tragen eine Versionsnummer (`GameState.version`).

## Computergegner
- `computerCommands(Spielersicht) -> Befehle`. Merkt sich nichts, kann also jederzeit einen Platz übernehmen, und entscheidet immer gleich.
- Eine Taktik ist ein Satz Zahlen (`Tactic`), kein eigenes Programm. `Character` nennt die vier wählbaren.
- `simulate` verteilt Partien auf die Hälfte der Prozessorkerne. `vary=attackOdds:1.6` misst eine geänderte Zahl, mit reihum getauschten Plätzen auf derselben Karte. `as=rush,economy` lässt verschiedene Arten gegeneinander spielen.

Stand 2026-12-31, mittlere Karte, je 2000 Partien: praktisch alle entschieden. Median zu zweit 48 Runden, zu viert 62 (Eroberung), 48 (75 % Dominanz) und 41 (60 %). Zu viert gewinnt jeder Platz 24 bis 27 %, jede der vier Arten ebenfalls, die Startplätze sind also gleichwertig.

### Sprachmodell
- `AdvisedTurn` (in `wrs_ai`) macht aus der Spielersicht Frage und Antwortform und aus der Antwort gültige Befehle. Das Modell wählt nur Nummern aus, Mengen und Regeln kommen vom Regelkern.
- `HttpAdvisor` (App) spricht mit jedem Server nach OpenAI-Art, etwa `llama-server` oder Ollama. Adresse und Modellname stehen beim Anlegen eines Spiels, ohne Kennwort. Gesendet wird nur die Spielersicht dieses Platzes.
- Gefragt wird zu Beginn der Runde, während der Mensch plant, mehrere Modelle nacheinander, höchstens 60 s je Frage.
- `dart run wrs_ai:ask_model` lässt ein Modell gegen Computer spielen. Nachdenken im Modell abschalten: `llama-server … --reasoning-budget 0`.
- Android braucht dafür das Internet-Recht und erlaubt unverschlüsselte Verbindungen, weil Server im eigenen Netz meist kein https haben.

## App
- `GameSession` ist die Schnittstelle zum Spiel, `LocalSession` die Umsetzung für dieses Gerät. Eine Online-Partie wird eine weitere Umsetzung, die Bildschirme bleiben gleich.
- `Seat` sagt, wer einen Platz spielt: ein Mensch oder eine Art Computer. Spielen mehrere Menschen an einem Gerät, sammelt `LocalSession` ihre Befehle nacheinander. Dazwischen und nach dem Laden (`waits`) zeigt der Bildschirm nur, wer an der Reihe ist.
- Das Handbuch (`manual_screen.dart`, Texte in den `.arb`-Dateien) nimmt alle Zahlen aus `Rules`. Ändert sich eine Regel, gehört sein Text in denselben Commit (HLP-04).
- Befehle einer Runde bleiben bis zum Rundenende zurücknehmbar.
- Gespeichert wird nach jedem Befehl und jeder Runde, samt geplanter Befehle.
- Maus und Touch werden bei jeder Eingabe einzeln erkannt, nicht je Gerät. `MapView` meldet Taste oder Finger, `GameScreen` entscheidet. Alles, was die Maus kann, geht auch mit dem Finger:

  | Aktion | Maus | Touch |
  |---|---|---|
  | Stern auswählen, Auswahl aufheben | links, nochmal links | tippen, nochmal tippen |
  | Ziel wählen, aufheben | rechts, nochmal rechts | zweiten Stern antippen, nochmal tippen |
  | Alle Schiffe schicken | rechts doppelt | doppelt tippen |
  | Direkt einen anderen eigenen Stern auswählen | links | lange drücken |
  | Infos zu einem Stern | überfahren | antippen, steht im Sternfeld |
  | Alle bekannten Sterne zeigen | links doppelt ins Leere | doppelt ins Leere tippen |
  | Karte schieben, zoomen | links oder Mitte ziehen, Mausrad | ziehen, zwei Finger |

  Der Knopf „Ganze Karte“ zeigt auch alles Unerforschte. Esc hebt erst das Ziel, dann die Auswahl auf und verlässt danach die Partie. `E` beendet die Runde.
- Ein Tipp wirkt sofort, der zweite macht daraus einen Doppeltipp. Es gibt also keine Wartezeit.
- Die Übersichtskarte (`map/overview.dart`, nach Fogfront) erscheint, sobald nicht die ganze Karte zu sehen ist. Anders als dort wechselt sie nie die Ecke: Die große Karte lässt sich um ihre Größe weiter schieben, damit jeder Stern darunter hervorkommt. Ihr Rahmen ändert seine Größe nur beim Zoomen.
- Beschriftungen kommen über Linien und Sterne und suchen sich freie Plätze (`map/labels.dart`). Vorrang: Schiffszahl, Name von Auswahl und Ziel, Flotte, übrige Namen. Nur die übrigen Namen dürfen wegfallen. Die Plätze hängen nur vom Zoom ab, nie vom Verschieben, sonst springen sie. Flotten zeigen „Schiffe · Runden“, mit kleiner Uhr, wenn die Linie lang genug ist.
- Auf hochkant gehaltenen Bildschirmen zeichnet `MapCamera` die Karte gedreht.

## Netzwerk (Stufe 2, noch nicht gebaut)
Übernommen wird das System aus Fogfront in seinem dann aktuellen Stand; vor Beginn dort nachsehen (`docs/architektur.md`, `server/`, `packages/empire_protocol/`). Stand 0.50.0:

- **Tickets statt Konten:** Ein sechsstelliger Code führt in eine wartende Partie, ein geheimes Ticket gehört zu einem Platz. Der Server kennt nur den Hash. In Links steht beides hinter dem `#`.
- Die App denkt sich das Ticket selbst aus. Geht die Antwort verloren, fragt sie mit demselben noch einmal und belegt keinen zweiten Platz.
- HTTP zum Erstellen, Beitreten und für die Übersicht, WebSocket für die Partie. Befehle tragen eine Kennung und werden nur einmal ausgeführt.
- Ein Prozess, eine SQLite-Datei; je Partie läuft alles nacheinander (`Room`). Fristen und Partien überstehen Neustarts.
- Begrenzer gegen Raten und Überlastung, offene Partien für alle, Benachrichtigungen ohne Firebase.

**Anzupassen ist vor allem eines:** In Fogfront wird nacheinander gezogen, hier gleichzeitig. Statt eines aktuellen Spielers gibt es je Platz „Befehle abgegeben oder nicht". Die Runde wird ausgerechnet, sobald alle abgegeben haben oder die Frist endet.
