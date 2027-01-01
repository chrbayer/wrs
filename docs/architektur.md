# Architektur (Neubau)

```
app/                     Flutter-App, Online-Teil in app/lib/online/
server/                  Server für Online-Spiele
packages/wrs_core/       Regeln, Spielzustand, Kartengenerator
packages/wrs_ai/         Computergegner, Simulator
packages/wrs_protocol/   Nachrichten zwischen App und Server, dazu der Client
tool/art/make_icons.py   zeichnet das Icon für alle Plattformen (braucht rsvg-convert und ImageMagick)
tool/art/make_sounds.py, make_ambience.py   berechnen alle Geräusche (brauchen numpy, das zweite ffmpeg)
tool/art/make_music.sh   macht aus einer Aufnahme die Musik der Startseite (braucht ffmpeg)
```

`wrs_core` hängt von nichts ab, `wrs_ai` nur davon, `wrs_protocol` zusätzlich vom Gerüst. Der Aufbau folgt Fogfront (`~/Empire`).

## Gemeinsames Gerüst

Was Weltraumschlacht und Fogfront teilen, liegt in einem eigenen Repository ([rundenspiel-geruest](https://github.com/chrbayer/rundenspiel-geruest)) und ist als Git-Submodul im Ordner `frame` eingebunden. F-Droid wünscht Submodule, weil es deren Code mitprüft.

| Paket | benutzt von | Inhalt |
|---|---|---|
| `turn_frame` | `wrs_protocol` | Links, Serveradressen, Rechtliches, Grundteil der Anfragen (`FrameApi`) |
| `turn_frame_app` | `app` | Startseite, Einstellungen, Anleitung, Ton und Musik, Ergebnis- und Statistikseite, Erfolge, Knöpfe der Startseite, Seite „Missionen“ mit Übungen und Kampagnen, Blatt vor dem Start, Hinweiskarte, Ablage von Ergebnissen, Datensicherung, Liste und Wege der Online-Spiele, Tickets, Textspeicher, Rückfragen, Formulare, Impressum, QR-Code, samt ihren Texten |
| `turn_frame_server` | `server` | Einstellungen aus der Umgebung, Bremse gegen Raten, Wecken der Mitspieler, Start und Ende |

- `Frame` in `main.dart` sagt den gemeinsamen Seiten, was sie vom Spiel wissen müssen: Zugang zum Server, Texte für Ablehnungen, üblicher Server.
- Das Spiel liefert den Inhalt: `settings.dart` die Schalter samt Speicherschlüssel, `manual_screen.dart` die Kapitel, `session/backup.dart` die Teile der Sicherung, `online_games.dart` die Beschreibung einer Partie. Neue Schalter kommen nach `Toggles`.
- Eine Sicherung (`weltraumschlacht-DATUM.json`) enthält Spiele, Tickets und Namen. Einlesen ergänzt nur: Vom selben Spiel bleibt der neuere Stand.
- Der Server nennt Ablehnungen als Text. `ServerException.error` macht daraus den `ServerError` dieses Spiels.
- Texte der gemeinsamen Seiten stehen im Gerüst, nicht in den `.arb`-Dateien der App.
- **Ändern:** Änderungen in `frame` wirken sofort im Spiel. Dort `./check.sh`, auf `main` committen und hochladen, danach hier `./check.sh` und `git add frame`. Das Spiel merkt sich den genauen Commit; er muss auf GitHub liegen, sonst kann niemand sonst das Spiel bauen.
- Beim Klonen `git clone --recurse-submodules`, nachträglich `git submodule update --init`. Die Quellarchive von GitHub enthalten keine Submodule.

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
- `RuleSet` nennt die Regelstufe. Was eine Stufe nicht hat, lehnt `check` ab (`notInRules`); Aufstände und Bündnisse schaltet schon die Einstellung selbst aus (`GameConfig`, `ViewConfig`). Die Anleitung zeigt in einer Partie nur deren Regeln.
- Eine Runde ist eine feste Folge von Phasen (`_Round` in `engine.dart`). Neue Mechaniken werden eine eigene Phase oder Teil einer vorhandenen.
- Bündnisse sind eine eigene Phase (`_talk`, Daten in `pact.dart`). Fremde Bündnisse stehen in keiner Sicht.
- `Force` fasst Schiffe zusammen, weitere Schiffstypen werden dort weitere Felder.
- `GameState.history` schreibt je Runde Sterne, Schiffe und Produktion aller Spieler mit, für eine spätere Statistik.
- Spielstände tragen eine Versionsnummer (`GameState.version`). Version 4 kannte keine Regelstufen und wird als Standard gelesen, ihre Taten zählen ab null.

## Computergegner
- `computerCommands(Spielersicht) -> Befehle`. Merkt sich nichts, kann also jederzeit einen Platz übernehmen, und entscheidet immer gleich.
- Eine Taktik ist ein Satz Zahlen (`Tactic`), kein eigenes Programm. `Character` nennt die vier wählbaren.
- `simulate` verteilt Partien auf die Hälfte der Prozessorkerne. `vary=attackOdds:1.6` misst eine geänderte Zahl, mit reihum getauschten Plätzen auf derselben Karte. `rules=basic` nimmt die Basisregeln. `as=rush,economy` lässt verschiedene Arten gegeneinander spielen.

Stand 2026-12-31, mittlere Karte, je 2000 Partien: praktisch alle entschieden. Median zu zweit 48 Runden, zu viert 62 (Eroberung), 48 (75 % Dominanz) und 41 (60 %). Zu viert gewinnt jeder Platz 24 bis 27 %, jede der vier Arten ebenfalls, die Startplätze sind also gleichwertig.

Ein Sprachmodell als Mitspieler ist eine Option, siehe [sprachmodell.md](sprachmodell.md).

## App
- `GameSession` ist die Schnittstelle zum Spiel, `LocalSession` die Umsetzung für dieses Gerät. `OnlineSession` die für ein Spiel auf einem Server. Die Bildschirme sind dieselben. Planen und Zurücknehmen steht in `GameSession`.
- **Übungen** stehen in `session/training.dart` (`Exercise`: feste Karte, Ziel, Hinweise) und beginnen über `startOn` im Regelkern. Nur dort kann ein Spieler allein sein. Das Ziel prüft die App allein aus der Spielersicht, auch ob es unerreichbar geworden ist (`isLost`). `Lesson` (`lessons.dart`) sagt, wann ein Hinweis passt und wann er sich erledigt hat. Je Übung gibt es einen Spielstand, er steht nicht in der Liste der Spiele. Ihr Bild zeichnet `ExerciseScenery`, die Geschichte davor steht in den `.arb`-Dateien (`ex…Story`).
- **Missionen** (`missions_screen.dart`): eine Seite hinter einem Knopf der Startseite, im Gerüst gebaut wie bei Fogfront. Erster Reiter Übungen, zweiter Kampagnen. Sie beginnt bei den Übungen, bis alle geschafft sind oder die erste Mission gewonnen ist, danach bei den Kampagnen.
- **Kampagne** (`session/campaign.dart`, Inhalt und Messung in `docs/kampagne.md`): `Mission` ist aufgebaut wie eine Übung, dazu Frist, Zusatzziele (`Bonus`) und Stufen (`Hardness`). `LocalSession.goal` gilt für beide. `startOn` kennt dafür Bündnisse von Beginn an und Sterne, von denen man schon gehört hat.
- **Erfolge und Bilanz** (`Medal` und `Outcome` in `session/career.dart`) werden aus beendeten Partien, Übungen und Missionen berechnet, nie selbst gespeichert. Eine neue Art zählt deshalb auch für alte Partien. Was im Spiel geschah, zählt der Regelkern mit (`Deeds`), online also auch in Runden, die man nicht gesehen hat. Speicherschlüssel `career.<Partie>`, `training.<Übung>` und `mission.<Mission>.…` nie ändern.
- `Seat` sagt, wer einen Platz spielt: ein Mensch oder eine Art Computer. Spielen mehrere Menschen an einem Gerät, sammelt `LocalSession` ihre Befehle nacheinander. Dazwischen und nach dem Laden (`waits`) zeigt der Bildschirm nur, wer an der Reihe ist.
- Die Anleitung (`manual_screen.dart`, Texte in den `.arb`-Dateien) nimmt alle Zahlen aus `Rules`. Ändert sich eine Regel, gehört sein Text in denselben Commit (HLP-04).
- **Bilder der Anleitung** (`manual_pictures.dart`) zeichnet derselbe `MapPainter` wie in der Partie, aus einer kleinen gebauten Spielersicht. Auch ihre Zahlen kommen aus den Regeln, etwa die Chancen aus `winChance`.
- **Ende einer Partie** (`result_screen.dart`): Bild, Produktion aller Spieler je Runde mit dem Wendepunkt, neue Erfolge, Statistik. Die Zahlen liefert `PlayerView.review`. Es ist leer, solange der Spieler mitspielt; wer ausscheidet, bekommt nur die eigenen, alle anderen erst nach dem Ende.
- **Geräusche** (`lib/sound/sounds.dart`) beginnen nur in `main()`, Tests bleiben stumm. Nach einer Runde klingt erst das wichtigste Ereignis, dann der Ausgang für den Spieler, beides nur aus seinem Bericht.
- **Umgebung** (`lib/sound/soundscape.dart`): Ein Stern nahe der Bildmitte ist zu hören, je größer, desto lauter; eigene je nach Produktion, neutrale als Wind, fremde alle gleich. Sonst klingt der Weltraum, im Unerforschten dunkler. Grundlage ist nur die Spielersicht.
- **Titelmusik** wurde mit Stable Audio 3 Medium erzeugt, die Herkunft steht in der App unter „Lizenzen“. Austauschen: `tool/art/make_music.sh <Datei>`; das Original liegt als `tool/art/music/title.flac` im Git. Das Ende muss in den Anfang übergehen. In der Anleitung spielt sie halb so laut, in der Partie nicht.
- Ogg ist für Android, Linux und Web, MP3 für Windows und ältere Safari-Versionen. Unter Linux braucht der Bau die Entwicklerpakete von GStreamer.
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
- Beschriftungen kommen über Linien und Sterne und suchen sich freie Plätze (`map/labels.dart`). Vorrang: Schiffszahl, Name von Auswahl und Ziel, Flotte, übrige Namen. Nur die übrigen Namen dürfen wegfallen; bei höchstens 12 Sternen, also in Übungen, stehen sie auch auf kleinen Karten. Die Plätze hängen nur vom Zoom ab, nie vom Verschieben, sonst springen sie. Flotten zeigen „Schiffe · Runden“, mit kleiner Uhr, wenn die Linie lang genug ist.
- Auf hochkant gehaltenen Bildschirmen zeichnet `MapCamera` die Karte gedreht.

## Netzwerk
Aus Fogfront 0.55.0 übernommen und an gleichzeitige Runden angepasst. Betrieb: [server.md](server.md).

- **Tickets statt Konten:** Ein sechsstelliger Code führt in eine wartende Partie, ein geheimes Ticket gehört zu einem Platz. Der Server kennt nur den Hash. In Links steht beides hinter dem `#`, kommt also in keinem Protokoll eines Webservers an.
- Die App denkt sich das Ticket selbst aus. Geht die Antwort verloren, fragt sie mit demselben noch einmal und belegt keinen zweiten Platz.
- HTTP (`/api/…`) zum Erstellen, Beitreten und für die Übersicht, WebSocket (`/api/play`) für die Partie.
- **Die App schickt immer den ganzen Rundenplan** (`OrdersMessage`: Runde, Befehle, fertig oder nicht), nicht einzelne Befehle. Wiederholen ist damit gefahrlos, „fertig“ lässt sich zurücknehmen, und bei Fristende gilt der letzte Plan.
- Die Runde wird gerechnet, sobald alle anwesenden Menschen fertig sind, die noch im Spiel sind, oder die Frist endet. Nach `maxMissed` versäumten Runden oder auf Wunsch spielt der Computer den Platz. Ist kein Mensch mehr anwesend, ruht die Partie.
- Der Server prüft jeden Befehl mit demselben `check` wie die App und schickt jedem nur seine `PlayerView`, seine Ereignisse und die Liste der Plätze. Die Art eines Computers bleibt geheim.
- Berichte sammeln sich, bis die App sie abgeholt hat.
- Ein Prozess, eine SQLite-Datei; je Partie läuft alles nacheinander (`Room`). Fristen und Partien überstehen Neustarts.
- Begrenzer gegen Raten und Überlastung, offene Partien für alle.
- Jede Änderung an den Nachrichten hebt `protocolVersion` an; alte Apps werden abgewiesen.

Ein neuer Rundenbericht öffnet sich nie über einem Blatt, das gerade gelesen wird (`GameScreen._tellNews`).

### Benachrichtigungen

Nur auf Android. Der Android-Teil steht ganz in Kotlin im gemeinsamen Gerüst (`turn_frame_app`, `Alerts.kt`), damit im Hintergrund keine Flutter-Umgebung starten muss. Dart übergibt nur die Liste der Tickets und den Wunsch des Spielers (`TurnAlerts`); die Regeln kennt dieser Teil nicht.

- **Regelmäßig:** Android fragt etwa alle 15 Minuten nach, bei ruhendem Gerät seltener. `/api/news` antwortet je Ticket mit `GameNews`: Abschnitt, Runde, ob auf diesen Spieler gewartet wird, Namen, freie Plätze.
- **Sofort:** Ist eine UnifiedPush-App wie ntfy installiert, bekommt der Server deren Adresse (`/api/notify`) und schickt ein Wecksignal (`Waker`): zu Beginn jeder Runde an alle, die planen müssen, an den Ersteller, wenn jemand beitritt, und an alle beim Spielbeginn. Das Signal ist immer gleich und enthält nichts; die App fragt danach selbst nach. Kein Firebase.
- Ausstehende Signale stehen in der Datenbank (`tickets.wake`), gespeichert zusammen mit der Änderung, um die es geht. Nach einem Neustart holt der Server sie nach, bei Fehlern versucht er es bis zu fünfmal.
- Der Server verbindet sich nur mit öffentlichen Adressen, weil Spieler die Adresse frei wählen. Für einen Dienst im eigenen Netz gibt es `WRS_LOCAL_PUSH`.
- Je Runde gibt es höchstens einen Hinweis, und keinen, solange die App offen ist oder die Runde schon gesehen wurde. Antippen öffnet das Spiel.
- Die erste Online-Partie löst die Frage nach der Erlaubnis aus; danach entscheidet der Schalter über der Online-Liste und in den Einstellungen. Wer ihn dort vorher umlegt, wird nicht mehr gefragt.

### Einladen und Scannen

Die Lobby zeigt Code, QR-Code und „Link kopieren“, auf Android auch „Teilen“ (Menü des Systems). Beim Beitreten gibt es auf Android „QR-Code scannen“ (Paket `turn_frame_scanner` im Gerüst, liest mit ZXing auf dem Gerät selbst, ohne Google-Dienste). Ist der Name schon bekannt, tritt man sofort bei; ein Code für einen vergebenen Platz fragt vorher nach. Die App bekommt dadurch das Kamerarecht, gefragt wird beim ersten Scannen.

Nicht übernommen, als Option: Kurznachrichten, Rückblick, Links direkt in die Android-App.
