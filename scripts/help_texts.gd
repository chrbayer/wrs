class_name HelpTexts

## Help screen chapter text constants.
## Extracted from main.gd so main.gd stays lean.

const CHAPTERS_DE: Dictionary = {
	"Ziel & Sieg": """Erobere Sternsysteme und vernichte alle feindlichen Flotten. Der letzte Spieler mit Systemen gewinnt.

Siegbedingungen (wählbar im Setup):
• Conquest — letzter Spieler mit mindestens einem System gewinnt
• 75% Dominanz — wer 75 % aller Systeme kontrolliert, gewinnt sofort
• 60% Dominanz — wer 60 % aller Systeme kontrolliert, gewinnt sofort""",

	"Spieler & KI": """Im Setup-Bildschirm kannst du pro Spielerslot zwischen Mensch und KI wählen.

KI-Taktiken:
• Rush — expandiert schnell, greift früh und aggressiv an; nimmt den schwächsten Gegner ins Visier
• Balanced — ausgewogene Strategie: Batterien an der Frontlinie, koordinierte Angriffe, Bombereinsätze im Spätverlauf
• Fortress — baut viele Batterien und Schildlinien, defensiv; greift nur bei klarer Überlegenheit an
• Economy — priorisiert Produktionsupgrades; schaltet auf Angriff wenn wirtschaftlich dominant
• Bomber — bomberlastig: greift befestigte Systeme an, Fernschläge ohne Moral-Malus, Produktionssabotage (nur manuell wählbar)
• Random — wählt zufällig eine der obigen Taktiken

Mehrere menschliche Spieler am selben Gerät: Hotseat-Modus (s.u.).""",

	"Spieloptionen": """Im Setup-Bildschirm stehen folgende Optionen zur Verfügung:

Galaxiegröße: Small / Medium (Standard) / Large
• Bestimmt die Systemanzahl: 8+3n / 15+5n / 22+7n (n = Spieleranzahl)

Kampfbalance: Aggressive / Standard / Defensive
• Verteidigerbonus: 1.0 / 1.5 / 2.0 — höhere Werte begünstigen den Verteidiger

Kriegsnebel: An (Standard) / Aus
• Aus: alle Systeme und Flotten immer sichtbar

Siegbedingung: Conquest / 75% Dom. / 60% Dom.
• Conquest: letzter Spieler mit mindestens einem System gewinnt
• Dominanz: wer den Schwellwert der Gesamtproduktion kontrolliert, gewinnt

Rebellionen: An (Standard) / Aus
• Aus: kein Aufstandsrisiko, keine Rebellen-Systeme — Spiele enden deutlich schneller, aggressive Taktiken dominieren (nicht empfohlen)

Plünderer: An (Standard) / Aus
• Aus: keine Plünderer-Angriffe ab Runde 50

Umkämpfte Systeme: Aus (Standard) / An
• An: zwei zentrale Systeme werden als umstrittene Ziele markiert (Gold-Ring) mit Boni für Halter""",

	"Hotseat": """Wenn mehrere Slots auf "Human" gestellt sind und kein Netzwerkspiel läuft, spielen alle Spieler nacheinander am selben Gerät.

• Nach jedem Zug erscheint der Übergabe-Bildschirm ("Player X's Turn")
• Der nächste Spieler drückt "Continue" — der vorherige sieht nichts mehr
• Das rote X im Übergabe-Bildschirm bricht das Spiel ab und kehrt zum Hauptmenü zurück""",

	"Speichern & Laden": """• "Save"-Button (Topzeile): Spielstand in einen von mehreren Slots speichern
• "Load Game" im Hauptmenü: gespeichertes Spiel auswählen und laden
• Beim Verlassen eines laufenden Spiels (rotes X, ESC oder Fenster schließen) erscheint ein Dialog mit allen Möglichkeiten: mit oder ohne Speichern ins Hauptmenü oder die Anwendung beenden. Im Browser entfällt „Beenden" — dort ist das Hauptmenü der Endpunkt.
• Im Browser (Webversion): Speichern und Laden funktioniert (Daten werden im IndexedDB des Browsers abgelegt). Die Stände sind browserspezifisch und gehen verloren, wenn der Browser-Cache geleert wird.""",

	"Sternsysteme": """Jedes Sternsystem produziert pro Runde Schiffe. Die Produktionsrate (1–8) kann mit "Upgrade Production" erhöht werden — das dauert so viele Runden wie die aktuelle Rate.

Produktionsmodi (Doppelklick auf eigenes System):
• Produce Fighters — Standard-Jäger produzieren
• Produce Bombers — Bomber produzieren (halbe Rate)
• Upgrade Production — Produktionsrate erhöhen
• Build Battery — Verteidigungsbatterie bauen (max 5). Die Bauzeit hängt von der Produktionsrate ab: produktionsstarke Welten bauen schneller. Dadurch kostet eine Batterie überall gleich viele Schiffe an entgangener Produktion.

Eroberte Systeme verlieren 1 Produktionsstufe.

Neutrale Systeme: Fahre mit der Maus über ein neutrales System (oder tippe es an), um seine potenzielle Produktionskapazität zu sehen.""",

	"Schiffstypen": """Abkürzungen: F = Fighter (Jäger), B = Bomber

Fighter (Jäger):
• Schnell (150 Pixel/Runde)
• Standard-Angriff und Verteidigung
• Moral sinkt nach 2 Runden Reisezeit (-0.2/Runde, min 0.5x)

Bomber:
• Mittelschnell (100 Pixel/Runde, 2/3 der Jägergeschwindigkeit)
• Starker Angriff (1.5x), schwache Verteidigung (0.67x)
• Zerstören feindliche Produktionskapazität bei Eroberung (1–3 Stufen)
• Halbe Batteriewirkung gegen Bomber
• Präzisionsschlag: zerstören Batterien vor dem Kampf (je 4 überlebende Bomber = 1 Batterie); Jäger-Eskorte absorbiert dabei den Batteriebeschuss""",

	"Flotten & Kampf": """Flotte senden: Linksklick auf ein eigenes System (wählt es aus), dann Rechtsklick auf das Zielsystem. Stelle Fighter und Bomber ein und sende. Rechts-Doppelklick auf das Ziel schickt sofort das Maximum. Rechtsklick schließt den offenen Sendedialog. (Touch: erst Quelle antippen, dann Ziel antippen.)

Kampfmechaniken:
• Verteidiger haben 1.5x Bonus
• Batterien verursachen 3 Schaden pro Runde (halbe Wirkung gegen Bomber)
• Flotten über 40 Schiffe kämpfen in Wellen
• Werden beide Seiten restlos vernichtet, behält der Verteidiger das leere System — Besitz hängt nirgends an Schiffen. Der Angreifer gewinnt also nichts, auch die nächste Welle muss regulär erobern
• Batterien nutzen sich gegen jede weitere Welle derselben Runde ab (−12% pro Welle, min. 40%) — massierte Großangriffe überwinden Festungen, einzelne kleine Wellen nicht
• Pfeilfarben zeigen Reisezeit: Cyan=1, Grün=2, Gelb=3, Orange=4, Rot=5+ Runden
• Eigene Flotten in Transit werden als Pfeile auf der Karte angezeigt

Bomber-Präzisionsschlag (Vor-Kampf-Phase):
• Überlebende Bomber zerstören Batterien noch bevor der normale Kampf beginnt
• Pro Welle: floor(überlebende Bomber ÷ 4) Batterien vernichtet
• Zerstörungen sind dauerhaft — auch wenn der Angreifer den Kampf verliert
• Mitgesendete Fighter nehmen den Batteriebeschuss auf sich und schützen die Bomber
• Kampfbericht zeigt BOMBER STRIKE: N batteries destroyed""",

	"Daueraufträge": """Der "Orders"-Button aktiviert den Dauerauftrag-Modus.

• Klicke Quelle (eigenes System/Station), dann Ziel — Config-Panel öffnet sich
• Doppelklick auf Ziel = Sofort-Auftrag (alles senden, Garnison 0)
• Stelle eine Garnison-Schwelle (Fighter/Bomber) für die Quelle ein
• Jede Runde werden automatisch alle Schiffe über der Schwelle gesendet
• Fighter/Bomber werden standardmäßig getrennt gesendet (schnellere Fighter zuerst)
• Jedes System/Station kann nur Quelle eines einzigen Dauerauftrags sein
• Klicke bestehende Auftragspfeile auf der Karte zum Auswählen/Bearbeiten
• Doppelklick auf Pfeil = Auftrag bearbeiten
• Aufträge werden entfernt wenn das Quellsystem verloren geht
• Pfeile auf der Karte zeigen aktive Daueraufträge (nur im Auftragsmodus sichtbar)""",

	"Radar & Blips": """Eigene Systeme und Stationen haben einen Sensorbereich (250 Pixel). Feindliche Flotten, die diesen Bereich durchqueren, werden als Blips erkannt — auch wenn sie nur den Bereich streifen.

Blips (rote/graue Punkte auf der Karte):
• Roter Blip = aktueller Detektionspunkt dieser Runde
• Grauer Blip = Detektionspunkt aus der Vorrunde (für Richtungsbestimmung)
• Zwei Blips -> Geschwindigkeit und Kurs der Flotte ablesbar -> Abfang möglich
• Blips verschwinden nach 2 Runden ohne erneute Detektion
• Kleine Flotten haben einen kleineren Detektionsradius — sie können unentdeckt durch Lücken zwischen Sensoren fliegen
• Auch Patrouillenflotten erzeugen Blips, wenn sie feindlichen Sensorbereich durchqueren""",

	"Patrouillen": """Über den "Patrol"-Button (im Produktionspanel eines eigenen Systems) kannst du eine Patrouille entsenden.

• Klicke Patrol -> wähle ein Zielsystem -> Patrouille pendelt zwischen Quelle und Ziel
• Fighter: geringer Sensorradius, schnell
• Bomber: größerer Sensorradius, langsamer — besser für Aufklärung
• "Continuous Patrol" aktiv: Patrouille pendelt dauerhaft hin und her
• "Continuous Patrol" deaktiviert: Patrouille fliegt einmal zum Ziel und kehrt zurück
• Patrouillen detektieren feindliche Flotten im freien Raum (außerhalb von Systemsensoren)
• "Order Return" schickt die laufende Patrouille sofort zurück
• Patrouillen sind anfällig für Schildlinien-Attrition — eine zerstörte Patrouille kehrt nicht zurück

Zwei-Zonen-Sensor:
• Äußere Zone (voller Sensorradius): Systeme und Flotten werden sichtbar, Schiffszahlen als "?" angezeigt
• Innere Zone (ca. 40% des Radius, heller Kreis in der Vorschau): exakte Fighter-, Bomber- und Batteriezahlen werden aufgedeckt — wie ein eigenes Scan-System""",

	"Abfangflotten": """Wenn ein Blip eine feindliche Flotte anzeigt, kannst du eine Abfangflotte entsenden.

• Klicke Abfangen -> wähle den Blip als Ziel -> Flotte fliegt zum extrapolierten Treffpunkt
• Mit zwei Blips (aktuelle + letzte Runde) ist der Kurs bekannt -> treffsichererer Abfang
• Die Abfangflotte trifft die feindliche Flotte im freien Raum und kämpft dort (kein Verteidigerbonus)
• Abfangflotten fliegen schneller als normale Flotten (heiße Verfolgung), kommen dafür aber weniger gefechtsbereit an (zusätzlicher Moral-Malus)
• Bleibt kein Gegner übrig, kehrt die Abfangflotte zur Quelle zurück
• Schildlinien auf dem Weg zum Abfangpunkt verursachen Attrition — wird die Flotte dabei zerstört, findet kein Kampf statt""",

	"Träger": """Träger sind große Transport-Kapitalschiffe — ein rein menschliches Werkzeug (die KI nutzt sie nicht).

• Gebaut an Stationen (nicht an Sternen) über "Träger bauen". Jeder Träger trägt Fracht (Bomber + Fighter) bis zu seiner Kapazität.
• Ein Träger kämpft nie selbst. Seine Fracht reist mit voller Moral (ausgeruht) und schnell — ein Tiefschlag ins Feindgebiet.
• Geleit-Fighter (Escort) fliegen nebenher und verteidigen den Träger im Abfang, kommen aber mit normalem Moral-Malus an.
• Konter: nur per Abfangflotte. Verliert das Geleit (oder fehlt es), sind Träger + gesamte Fracht verloren. Träger haben eine große Sensor-Signatur → sie werden früh entdeckt.

Träger parken (Vorwärts-Basis):
• "Träger parken" (im Aktionspanel eines Systems mit Träger) → klicke einen Punkt im freien Raum → der Träger fliegt hin und hält dort als geladene Vorwärts-Basis, die du immer wieder neu positionieren kannst.
• Klicke den geparkten Träger an: umparken, den ganzen Träger zu einem Zielsystem schicken, oder nur seine Fighter als Angriff starten (Träger bleibt und ist nachladbar).
• Nachladen: wähle ein eigenes System mit Fightern, dann klicke den geparkten Träger an → Fighter fliegen hin und laden als Fracht (bis zur Kapazität). Was nicht passt oder ankommt, wenn der Träger weg ist, geht verloren.
• Ein geparkter Träger hat kein Geleit. Wird er abgefangen, steigt seine Fracht zur Verteidigung auf — aber mit Malus und ohne Verteidigerbonus (Bomber verteidigen nicht). Hält sie stand, bleibt der Träger (mit weniger Fracht); sonst Totalverlust.""",

	"Schildlinien": """Zwei Systeme (oder Stationen) mit jeweils mind. 2 Batterien können eine Schildlinie aktivieren (2 Runden Bauzeit). Max 2 Linien pro System/Station.

Schildlinien:
• Verursachen Attritionsschaden an durchfliegenden feindlichen Schiffen
• Können Passage komplett blockieren (abhängig von Batteriestärke und Linienabstand)
• Bomber haben doppelte Blockade-Schwelle (schwerer zu stoppen; halber Attritionsschaden)
• Benachbarte Systeme der Linie tragen ihre Batterien anteilig zum Schild bei
• Betreffen auch Patrouillen und Abfangflotten — eine zerstörte Patrouille kehrt nicht zurück, eine zerstörte Abfangflotte kämpft nicht mehr

Schildringe:
• Bilden drei oder mehr eigene Systeme einen geschlossenen Ring aus Schildlinien, erhalten alle Systeme auf dem Ring einen Produktionsbonus (+12 %)
• Systeme, die vollständig vom Ring eingeschlossen sind, erhalten einen noch höheren Bonus (+25 %)""",

	"Raumstationen": """"Build Station"-Button (Topzeile) aktiviert den Platzierungsmodus. Klicke auf eine freie Stelle der Karte, um den Bau zu starten. Im Platzierungsmodus werden feindliche Scanradien als rote Kreise eingeblendet.

Materiallieferung: Sende Schiffe an die Station in Bau — sie werden als Baumaterial verbraucht (Gesamtkosten: 24 Schiffs-Äquivalente, 8 pro Runde, 3 Runden). Der Bau kann auch von einer anderen voll ausgebauten Station aus gekettet werden.

Fertige Stationen können:
• Als Flottenrelais dienen (Flotten senden und empfangen)
• Bis zu 2 Batterien bauen (ebenfalls per Materiallieferung)
• Schildlinien mit Systemen oder anderen Stationen bilden
• Schiffe garnisonieren

Sichtbarkeit — Stationen sind standardmäßig unsichtbar, erkennbar durch:
• Passiver Scan: eigene Systeme (200 px) und Stationen (250 px)
• Flottenscan: Flottengröße > 5 Schiffe -> Scanradius = (Größe - 5) x 3 px
• Waffensignatur: jedes garnisionierte Schiff + 10 px; im Bau ab Fortschritt 1: 30 px Bausignatur
• Eigene Stationen zeigen im Info-Panel ihren aktuellen Signaturradius""",

	"Umkämpfte Systeme": """Zu Spielbeginn werden 2 Sternsysteme als umkämpfte Ziele (goldener Ring) markiert. Alle Spieler sehen diese Markierungen unabhängig vom Fog of War.

Zweistufige Belohnungen:
• Sofort-Bonus: Beim PvP-Sieg (Spieler übernimmt System von einem anderen Spieler) werden sofort kämpfende Einheiten als Belohnung gutgeschrieben (~25% der vollen Belohnung).
• Rotations-Bonus: Alle ~50 Runden rotiert der Status. Wer das System zum Rotationszeitpunkt hält und es vorher mindestens einmal im PvP gewonnen hat, bekommt die volle Belohnung.

Volle Belohnung (Größe skaliert mit den Gesamtfightern im Universum):
• Fighter-Bonus (~5% der Universumsfighter)
• Bomber-Bonus (~2,5% der Universumsfighter)
• +1 Batterie
• 3 Runden doppelte Produktion
(Eine der vier Optionen wird zufällig ausgewählt)

Rotation:
• 5 Runden vorher: Ankündigung welches System den Status verliert und welches neu dazukommt
• Neues contested System wird so gewählt, dass es für mehrere Spieler erreichbar ist

Das eigene Halten alleine belohnt nicht — der Bonus feuert nur wenn das System vorher im Kampf gewechselt hat. Neutrale Übernahmen zählen nicht.""",

	"Plünderer": """Ab Runde 50 greifen unabhängige Plünderer-Flotten (lila) das Universum an. Sie sind keine Spielerfraktion — Diplomatie oder Bündnisse sind nicht möglich.

Stärke und Häufigkeit:
• Stärke: 2,5 % aller Fighter im Universum (Garrison + Transit aller Spieler), mindestens 10 Fighter
• Erster Angriff: Runde 50. Danach alle ~20 Runden, mit ±35 % Zufallsvarianz
• Das Intervall verkürzt sich im Spielverlauf (Minimum: 6 Runden)

Ablauf eines Angriffs:
• Zufälliges Sternsystem wird ausgewählt (jedes System außer anderen Plünderer-Systemen kann Ziel sein)
• Plünderer-Flotte spawnt 200 Einheiten außerhalb der Karte und fliegt auf das Zielsystem zu
• Ankündigungsmeldung: alle nicht eliminierten Spieler erhalten sofort "Plünderers incoming!" mit Zielname und Stärke — unabhängig von Sensorreichweite
• FoW: Die Plünderer-Flotte auf der Karte ist nur sichtbar, wenn das Zielsystem in deiner Sensorreichweite liegt

Kampf und Occupation:
• Plünderer kämpfen wie ein normaler Angreifer (kein Verteidigerbonus für Plünderer)
• Defender-Bonus (1,5×) gilt für den Systemverteidiger normal
• Flotten über 40 Schiffe kämpfen in Wellen
• Wenn Plünderer gewinnen: System wird 5 Runden gehalten (lila), dann aufgegeben und neutral
• Plünderer produzieren nichts in gehaltenen Systemen
• Wenn Plünderer verlieren oder abandonen: System fällt an den vorherigen Besitzer zurück (neutral wenn niemand sonst)

Kampfbericht: Spieler im Sensorbereich des Zielsystems erhalten den vollständigen Kampfbericht. Alle anderen erhalten nur die Ankündigungsmeldung.""",

	"Rebellion": """Wenn ein Spieler zu dominant wird (Systeme, Produktion, Kampfstärke), können neutrale Rebellen in seinen Systemen aufstehen.

Je höher die Dominanz, desto gefährlicher die Rebellion:
• Ein Teil der Garnisons-Fighter läuft zu den Rebellen über (bis zu 50 %, proportional zur Dominanz). Bomber bleiben loyal.
• Rebellen haben keinen Heimvorteil des Verteidigers — sie sind die Einheimischen.
• Rebellensysteme produzieren jede Runde Fighter (anders als normale neutrale Systeme).
• Die Produktionsrate sinkt um 1 pro Runde (Untergrenze: 1) — handle schnell!
• Rückeroberung kostet -2 Produktionspunkte (normal -1, plus -1 Kriegsschaden).
• Batterien schützen vor Rebellion (voll ausgebaute Systeme sind immun).
• Niedergeschlagene Rebellion: Schlägst du einen Aufstand nieder (Garnison siegt) oder eroberst du ein Rebellensystem zurück, ist dieses System 100 Runden lang immun — dasselbe System rebelliert nicht wieder und wieder. Wer die Rebellionswelle übersteht, festigt seine Herrschaft.
• Vernichten sich Garnison und Rebellen gegenseitig, gilt der Aufstand als niedergeschlagen: das System bleibt deins (leer) und ist ebenfalls geschützt.""",

	"Fog of War": """Du siehst nur Systeme und Flotten in Sichtweite deiner eigenen Systeme und Stationen (250 Pixel).

Gedächtnis: Systeme, die du einmal gesehen hast, verschwinden nicht einfach — sie zeigen den letzten bekannten Zustand (Schiffszahl, Produktionsrate, Besitzer). Diese Information kann veraltet sein.

Im Mehrspieler sind feindliche Truppenzahlen immer verborgen (?). Batterien werden als [?] angezeigt, wenn bekannt ist, dass das System welche hat.""",

	"Mehrspieler": """Verbinde dich mit einem WRS-Server (Adresse und Port eingeben; "Secure" für verschlüsseltes wss:// aktivieren).

Spiel erstellen: Spielernamen und Konfiguration (Slots, optionales Passwort) eingeben -> "Create Game". Auf weitere Spieler warten oder allein gegen KI starten.
• "Public game" aktivieren, damit das Spiel im Browser sichtbar ist (nur in der Lobby-Phase).

Spiel beitreten: 4-stelligen Code und Namen eingeben -> "Join Game".
• Wenn du diesen Code bereits gespielt hast, erkennt der Button das gespeicherte Token und verbindet sich automatisch wieder.
• Gespeicherte Spiele: Die Liste zeigt frühere Sitzungen auf diesem Server — Klick startet die Wiederverbindung direkt.

Spiele browsen: "Browse Open Games" aufklappen, um alle öffentlichen Spiele auf diesem Server zu sehen, die sich noch in der Lobby befinden.
• Jede Zeile zeigt Code, Passwort- und Slow-Mode-Indikator, Spieler-Namen, Spielerzahl sowie alle Einstellungen (Galaxie-Groesse, Balance, FoW, Siegbedingung).
• "Join" tritt dem Spiel bei; bei Passwortschutz wird das Passwort-Feld fokussiert.
• "Refresh" laedt die Liste neu (1 s Sperre zwischen Anfragen).

Trennung & Wiederverbindung:
• Bei Verbindungsverlust einfach erneut "Join Game" mit demselben Code — das Token wird lokal gespeichert.
• Kampfberichte, die während der Trennung eingetreten sind, werden beim Wiederverbinden automatisch nachgeliefert.
• Wenn alle Spieler gleichzeitig trennen, friert das Spiel ein (keine KI-Übernahme). Der Server wartet auf Wiederverbindung (Standard: 5 Minuten), dann wird das Spiel gespeichert und beendet.""",

	"Slow Mode": """Beim Spiel erstellen kann unter "Turn Mode" zwischen Echtzeit und Slow Mode gewählt werden.

Konfiguration (nur für den Host sichtbar):
• Resolve at (UTC): Uhrzeit, zu der jede Runde täglich aufgelöst wird (z.B. 23:00 UTC = Mitternacht CET im Winter).
• AI after: Zeit ohne Login/Einreichen, nach der die KI einen Spieler dauerhaft übernimmt (Standard: 48h).

Slow Mode -- Ablauf:
• Jede Runde wird täglich zu der konfigurierten Uhrzeit aufgelöst -- auch wenn alle Spieler bereits eingereicht haben.
• Die Schaltfläche heisst "Submit Orders" statt "End Turn".
• Nach dem Einreichen: Knopf wechselt zu "Retract Orders". Klick darauf macht die Einreichung rückgängig und erlaubt weitere Änderungen.
• Zur Deadline: nicht eingereichte Spieler erhalten KI-Befehle für diese Runde.
• Obere Leiste zeigt "Turn: N | Xh YYm left" — sichtbar ab Rundenstart, auch vor dem Einreichen.
• Wenn alle Spieler getrennt sind, läuft das Spiel weiter (kein Abbruch).
• Nach konfigurierbarer Inaktivität übernimmt die KI den Platz dauerhaft.

Slow Mode eignet sich für Partien, bei denen Spieler nicht gleichzeitig online sein können (Play-by-Mail-Stil).""",

	"Steuerung": """Desktop:
• Linksklick auf System — Auswählen / Info anzeigen
• Rechtsklick auf zweites System — Flotten-Sendedialog öffnen (aus der gewählten Quelle)
• Rechts-Doppelklick auf Ziel — sofort Maximum senden
• Rechtsklick bei offenem Sendedialog — abbrechen
• Doppelklick auf eigenes System — Produktionspanel öffnen
• "Orders"-Button — Dauerauftrag-Modus ein/aus
• ESC — Aktuelle Aktion abbrechen / Panel schließen; auf der leeren Karte öffnet ESC den Verlassen-Dialog
• Leertaste — KI-Spiel pausieren/fortsetzen
• Rotes X (oben rechts) — Verlassen-Dialog öffnen

Touch / Android:
• Tippen auf System — Auswählen / Info anzeigen
• Tippen auf zweites System — Flotten-Sendedialog öffnen
• Doppeltippen / Langes Drücken auf eigenes System — Produktionspanel öffnen
• Zwei-Finger-Ziehen — Karte verschieben
• Zwei-Finger-Pinch — Zoom
• Doppeltippen auf leere Fläche — Karte auf alle Systeme einpassen""",

	"Chat": """Der C-Button (Topzeile) öffnet/schließt das Chat-Panel. Der Button leuchtet cyan, wenn ungelesene Nachrichten vorliegen.

Verfügbar in:
• Hotseat (mind. 2 menschliche Spieler) — nur Privatnachrichten
• Mehrspieler — Privatnachrichten (1:1) und Globaler Chat (an alle)

Empfänger wählen: Im Mehrspieler oben im Panel auswählen ("All" = global, oder einzelner Spieler).

Im Hotseat werden Nachrichten versiegelt — der Empfänger sieht sie erst am Beginn seines eigenen Zuges.

Zeichenlimit: 300 Zeichen; ein Live-Zähler zeigt den Verbrauch. Leere Nachrichten werden nicht gesendet.

Chat-History: Beim Wiederverbinden (Mehrspieler) werden alle verpassten Nachrichten automatisch nachgeliefert.""",

	"Statistik": """Der S-Button (Topzeile, links neben dem C) öffnet den Statistik-Bildschirm. Er ist reine Anzeige — er lässt sich auch öffnen, während du im Mehrspieler auf die anderen wartest.

Wichtig: Der Bildschirm zeigt dir NICHTS, was du nicht ohnehin weißt. Über andere Spieler stammt jede Zahl aus deiner eigenen Aufklärung.

Lage:
- Siegfortschritt: Dein Anteil an der Kartenproduktion gegenüber der Siegschwelle (bei Eroberung stattdessen die Zahl verbleibender Spieler)
- Bei aktivem Bündnis-Sieg zusätzlich der gemeinsame Balken — nur solange das Bündnis intakt ist; nach einer Kündigung ist ein gemeinsamer Sieg nicht mehr möglich
- Machtlage: deine Dominanz gegenüber der Aufstandsschwelle (130%). Darüber drohen Rebellionen.

Wirtschaft:
- Systeme, Produktion, Stationen, Batterien, Schildlinien
- Streitkräfte getrennt nach Garnison und unterwegs — so siehst du, wie viel gerade gebunden ist und nicht verteidigen kann

Verlauf:
- Vier Kurven auf einer gemeinsamen Rundenachse: Produktionsanteil (mit Siegschwelle), Produktion, Jäger in Garnison und die Austauschrate
- Die Austauschrate ist über das ganze Spiel gerechnet, die Linie bei 1.0 ist ausgeglichen — darüber zahlt sich das Kämpfen aus
- Eine unterbrochene Kurve heißt: diese Runden hast du nicht gesehen. Sie wird nie durchgezogen, sonst würde der Bildschirm Wissen behaupten, das du nie hattest
- Die Ratenkurve beginnt erst mit deinem ersten Gefecht — vorher gibt es keine Rate. Solange du noch keine eigenen Verluste hattest, ist sie unbegrenzt und steht als offener Kreis am oberen Rand
- Tippen auf die Kurven wählt eine Runde: eine senkrechte Linie durch alle vier Diagramme, die Werte dieser Runde in den Überschriften und im Text darunter. Ein Tipp direkt auf die Linie hebt die Auswahl auf

Bilanz (im Kapitel Wirtschaft):
- Eigene und gegnerische Verluste, aufsummiert über das ganze Spiel, dazu die Austauschrate — sie sagt, ob sich dein Angreifen rechnet
- Darunter dieselbe Bilanz nach Gegner aufgeteilt, die größte Auseinandersetzung zuerst: je Spieler, dazu Rebellen, Plünderer und Neutrale
- Rebellionen zählen mit: die Niederschlagung eines Aufstands (und die Rückeroberung eines abgefallenen Sterns) steht unter „Rebellen", nicht unter „Neutral"
- Ein Aufstand wird zum Teil gegen die eigenen Schiffe geführt: Übergelaufene zählen als eigener Verlust — sie sind weg, ob sie später fallen oder den Stern halten. Von den gefallenen Rebellen zählt nur der Anteil als Abschuss, der vor Ort aufgestanden ist und nie dir gehörte
- Gezählt wird nur, was in deinen eigenen Kampfberichten steht — verschenkte Schiffe sind kein Verlust, sie wurden übergeben
- Nicht jeder Verlust hat einen Gegner: Schiffe, die an einer zerstörten Station ankommen, und ein Abfangversuch, der niemanden trifft, stehen unter „Nicht zuzuordnen"
- Territorium: darunter stehen eroberte und verlorene Sterne, ebenso nach Gegner aufgeschlüsselt. Gezählt wird jedes Ereignis: ein Stern, den du nimmst und wieder verlierst, steht in beiden Zeilen — der Nettostand ist die Systemzahl oben im Kapitel

Gegner:
- Eine Zeile je Spieler, ausschließlich aus deiner Erinnerung
- „Nichts bekannt" heißt wirklich nichts bekannt — nicht „hat nichts"
- Bei bekannten Zahlen steht dabei, aus welcher Runde sie stammen und wie alt sie sind. Alte Aufklärung ist damit als alt erkennbar.
- Nach Spielende, und für ausgeschiedene Spieler sofort, fällt der Nebel und die echten Zahlen erscheinen.""",

	"Diplomatik": """Der D-Button (Topzeile) öffnet/schließt das Diplomatik-Panel. Der Button leuchtet cyan, wenn neue Ereignisse vorliegen (neues Angebot, geänderte Bedingungen, Zustimmung, Kündigung).

Sichtbar nur wenn mind. 2 menschliche Spieler aktiv sind.

Allianzen und Blöcke:
• Ein Spieler kann MEHRERE Allianzen halten. Alle, die über Pakte miteinander verbunden sind, bilden einen Block
• Zwischen menschlichen und KI-Spielern möglich (nicht eliminierte Spieler)
• Im Block hat JEDER mit JEDEM einen Pakt. Wer jemanden anspricht, der schon Partner hat, tritt dessen Block bei — und das eröffnet gleich mehrere Verhandlungen: eine mit jedem Mitglied
• Jedes Paar handelt seine Bedingungen selbst aus (Zahlungen, Logistik). Erst wenn ALLE Paare einig sind, entstehen alle Pakte gleichzeitig. Ein einziges "Cancel" beendet die ganze Aufnahme
• Deine Zeile zeigt, wie viele Paare der Aufnahme schon einig sind — deine Zustimmung allein schließt also noch nichts ab
• Die Kündigungsfrist gehört dem BLOCK: wer beitritt, übernimmt sie und kann sie nicht als Beitrittsbedingung herunterhandeln — sonst würde ein Dritter den Schutz kürzen, den sich die anderen untereinander gegeben haben. Das Feld ist sichtbar, aber gesperrt; ändern lässt sie sich später nur einstimmig im ganzen Block
• Solange ein Mitglied in einer Kündigungsfrist steht, nimmt der Block niemanden auf — der Neue säße sonst für die Restrunden mit jemandem in einem Pakt, mit dem er nie verhandelt hat
• Der Block hat einen eigenen Chatkanal ("Block"): was du dort schreibst, erreicht alle deine Partner und niemanden sonst. Der Knopf erscheint, sobald ein Pakt steht
• Wer später aufgenommen wird, sieht den bisherigen Verlauf NICHT — die letzten Nachrichten waren womöglich über ihn. Wer den Block verlässt, behält Gelesenes, bekommt aber nichts Neues mehr
• Ein Block bearbeitet immer nur EINE Bewerbung. Wer zuerst kommt, verhandelt zuerst; der nächste darf erst danach anfragen (bei bündnislosen Spielern gilt das nicht, dort sind mehrere Angebote parallel möglich)
• Nicht möglich ist ein Pakt mit jemandem, der schon in deinem Block ist, oder solange einer von beiden in einer Kündigungsfrist steckt
• ⚠ Ein Block darf nie ALLE noch aktiven Spieler umfassen. Sonst gewinnt er in dem Moment, in dem er entsteht — zusammen hält er dann die ganze Karte, jede Schwelle ist schon gerissen. Bei nur noch zwei Überlebenden ist deshalb gar kein neuer Pakt mehr möglich
• ⚠ Entsteht ein solcher Gesamtblock durch Eliminierung — ein Dreierblock, und der vierte Spieler fällt —, dann löst er sich **sofort** auf, ohne Kündigungsfrist, und laufende Verhandlungen enden mit ihm. Die Frist schützt vor Überraschung; hier hat niemand gekündigt und niemand wird hintergangen. Bei eingeschaltetem Bündnis-Sieg gewinnt der Block meist vorher gemeinsam — die Siegprüfung läuft zuerst. Reicht die kombinierte Produktion aber noch nicht, wird auch dieses Paar aufgelöst: wer als Schwächerer so weit gekommen ist, soll den Sieg aus der eigenen Lage holen und nicht aus einer Verabredung in der letzten Runde
• ⚠ Ein Block gewinnt gemeinsam, wenn die SUMME der Produktion die Siegschwelle erreicht — auch dann, wenn ein Mitglied fast nichts beisteuert. Jedes Mitglied bekommt denselben einen Punkt, ein Alleingang bringt drei. Ein Mitläufer aufzunehmen ist deshalb ein echter Preis, kein Gefallen
• ⚠ Für Aufstände zählt die Macht des ganzen Blocks, nicht nur die eigene: ein Bündnis mit einem Riesen schützt dich nicht vor Rebellionen, es bringt dir welche ein

Verhandlung starten (Bereich "New Offer"):
• Partner wählen, Kündigungsfrist (mind. 1 Runde) einstellen
• Optional: eigene Jäger/Bomber als Zahlung an Partner, Partner-Zahlung zurück
• "Send Offer" schickt das Angebot ab; der Partner sieht es in seinem Panel (cyan markiert)
• Beide Seiten können Bedingungen jederzeit ändern — jede Änderung setzt alle Zustimmungen zurück
• Verhandlungen verfallen nach 10 Runden automatisch

Logistik (bei Zahlungen > 0):
• Vor der Zustimmung Quellsystem (ausgehend) und Empfangssystem (eingehend) wählen
• Nur Systeme mit genug verfügbaren Schiffen erscheinen in der Auswahl
• "Confirm Logistics" speichert die Auswahl (Bestätigungs-Button leuchtet cyan wenn ok)

Allianz bilden:
• Sobald jedes Paar der Aufnahme zugestimmt hat und dessen Logistik vollständig ist, entstehen ALLE Pakte gleichzeitig
• Reicht bei einem Zahler das Schiffskontingent nicht, scheitert die ganze Aufnahme — geprüft wird alles, bevor das erste Schiff abfliegt
• Zahlungsflotten werden direkt abgeschickt (gehören ab sofort dem Empfänger)

Allianz-Effekte:
• Kein Angriff auf verbündete Systeme/Stationen möglich
• Geteilte Sicht: verbündete Systeme und Blips sind immer sichtbar (unabhängig von Sensorbereich) — endet für den Kündigenden sofort, siehe \"Allianz kündigen\"
• Verbündete Sensoren decken auch Feinde auf (gemeinsames Radarnetz)
• Eigene Flotten landen in verbündeten Systemen als Garnison statt zu kämpfen
• Kombinierter Angriff: Verbündete Flotten, die im gleichen Zug am selben Feindsystem ankommen, kämpfen als eine gemeinsame Kraft. Verluste werden proportional zum Beitrag aufgeteilt. Das eroberte System geht an den Spieler mit dem größten Flottenanteil (Jäger + Bomber×1,5; bei Gleichstand: niedrigere Spieler-ID). Der Kampfbericht zeigt die Verluste jedes Beteiligten.
• Kombinierte Verteidigung: Stationierte Alliierten-Flotten (Garnison) werden im Kampfbericht als eigener Teilnehmer ausgewiesen; ihre Verluste werden proportional aufgeteilt.

Freiwillige Flottengeschenke:
• "Gift Fleet"-Button (Systemaktions-Panel) aktiviert Geschenk-Modus
• Verbündetes Zielsystem anklicken → normales Sende-Panel öffnet sich

Bündnis-Sieg (optional):
• Standardmäßig kann nur ein einzelner Spieler gewinnen. Die Spieloption "Allied Victory" erlaubt einen gemeinsamen Sieg.
• Ein Alleinsieg wird immer zuerst geprüft — er zählt mehr als ein geteilter Sieg.
• Ist die Option aktiv, siegt ein Block gemeinsam, wenn (Eroberung) alle Überlebenden ein intakter Block sind — nicht nur bei genau zweien — oder (Dominanz) seine KOMBINIERTE Produktion die Schwelle erreicht.
• Gezählt wird nur ein INTAKTER Block: wer gekündigt hat, ist raus. Sonst könnte man Frist ansagen, alle Vorteile behalten und trotzdem mitgewinnen.
• Jedes Mitglied bekommt denselben einen Punkt, ein Alleingang drei. Je größer der Block, desto schlechter das Geschäft.
• Für einen schwachen Partner lohnt ein Bündnis dadurch auch langfristig — ohne die Option hilft es ihm nie bis zum Sieg.

Allianz kündigen:
• ⚠ Im Block kündigt man IMMER den ganzen Block: wer geht, beendet alle seine Pakte auf einmal. Die Zurückbleibenden bleiben untereinander verbündet. Deshalb steht bei mehreren Partnern nur EIN Knopf ("Block verlassen"), nicht einer je Pakt
• Dafür braucht es niemandes Zustimmung — nur das eigene Ausscheiden ist einseitig
• AUSSCHLIESSEN kann der Block jemanden nur einstimmig, und zwar alle außer dem Betroffenen. Die Kündigungsfrist läuft dabei mit: sonst könnte man jemanden rauswerfen und im selben Zug angreifen
• Beim Ausschluss verliert der BLOCK sofort die Sicht auf den Betroffenen, der Betroffene behält sie — wer den Zeitpunkt wählt, zahlt dafür. Aus dem Block-Chat ist er sofort draußen
• Die gemeinsame Kündigungsfrist lässt sich nachträglich ändern: ein Antrag, dem ALLE Mitglieder zustimmen müssen; danach tragen alle Pakte den neuen Wert
• "Terminate Alliance" im Panel starten; Allianz wechselt in Status "Terminating"
• Nach Ablauf der vereinbarten Kündigungsfrist wird die Allianz aufgelöst
• Während der Kündigungsfrist gilt die Allianz WEITER: kein Kampf gegeneinander, Garnison, kombinierte Wellen und Geschenke bleiben. Keiner von beiden kann vorher ein neues Bündnis eingehen.
• ABER: Wer kündigt, verliert die geteilte Sicht SOFORT. Der Gekündigte behält sie bis zur Auflösung — er soll den Aufmarsch sehen können, den er nicht kommen sah.
• Ein gemeinsamer Sieg ist ab der Kündigung nicht mehr möglich (dafür braucht es eine intakte Allianz)
• Bereits unterwegs befindliche Zahlungsflotten verbleiben beim Empfänger

KI-Diplomatie:
• Taktiken FORTRESS, ECONOMY und BALANCED verhandeln aktiv: sie akzeptieren Angebote ohne Zahlungsforderungen und initiieren selbst Bündnisse mit strategisch geeigneten Partnern
• RUSH verhandelt nie und lehnt alle Angebote ab
• KI-Bündnisangebote haben immer Zahlung 0 auf beiden Seiten; Kündigungsfrist fest 5 Runden
• KI kündigt Bündnisse wenn der Partner zu dominant wird (>1,5× eigene Stärke) oder sich mit einem bekannten Feind verbündet
• Verrat zum Sieg (nur ohne Bündnis-Sieg-Option, persona-abhängig): Im 1-gegen-1-Endspiel kündigt jede Taktik (sonst nie ein Sieger); opportunistisch kündigt BALANCED ab ~1,3×, ECONOMY erst ab ~1,6× Überlegenheit, FORTRESS bleibt loyal
• Nach Kündigung: 10 Runden Abkühlphase vor erneuter Verhandlung mit demselben Partner
• Verbündete KI schickt automatisch Flottengeschenke wenn der Garrison des Verbündeten unter 8 Fighter fällt""",

	"Webversion": """Das Spiel ist auch im Browser spielbar (wrs.criby.de). Speichern und Laden funktioniert im Browser — Spielstände werden im IndexedDB des Browsers abgelegt. Hinweis: Die Stände sind browserspezifisch und gehen verloren, wenn der Browser-Cache geleert wird.""",
}


const CHAPTERS_EN: Dictionary = {
	"Objective & Victory": """Conquer star systems and destroy all enemy fleets. The last player with systems wins.

Victory conditions (selectable in setup):
- Conquest -- last player with at least one system wins
- 75% Dominance -- first player to control 75% of all systems wins immediately
- 60% Dominance -- first player to control 60% of all systems wins immediately""",

	"Players & AI": """In the setup screen you can assign each player slot to a human or an AI.

AI tactics:
- Rush -- expands quickly, attacks early and aggressively; targets the weakest opponent
- Balanced -- well-rounded strategy: batteries on the front line, coordinated attacks, bomber strikes in the late game
- Fortress -- builds many batteries and shield lines, plays defensively; attacks only with clear superiority
- Economy -- prioritises production upgrades; switches to attack mode when economically dominant
- Bomber -- bomber-heavy: strikes fortified systems, long-range attacks with no morale penalty, production sabotage (manual selection only)
- Random -- randomly picks one of the above tactics

Multiple human players on one device: use Hotseat mode (see below).""",

	"Game Options": """The setup screen offers the following options:

Galaxy Size: Small / Medium (default) / Large
• Sets system count: 8+3n / 15+5n / 22+7n (n = player count)

Combat Balance: Aggressive / Standard / Defensive
• Defender bonus: 1.0 / 1.5 / 2.0 — higher values favour the defender

Fog of War: On (default) / Off
• Off: all systems and fleets always visible

Victory: Conquest / 75% Dom. / 60% Dom.
• Conquest: last player with at least one system wins
• Dominance: first to control the threshold of total production wins

Rebellions: On (default) / Off
• Off: no uprising risk, no rebel systems — games end much faster and aggressive tactics dominate (not recommended)

Marauders: On (default) / Off
• Off: no marauder attacks from turn 50

Contested Systems: Off (default) / On
• On: two central systems are marked as objectives (gold ring) with bounties for the holder""",

	"Hotseat": """If multiple slots are set to "Human" and no network game is running, all players take turns on the same device.

- After each turn, the handover screen appears ("Player X's Turn")
- The next player presses "Continue" -- the previous player sees nothing
- The red X on the handover screen aborts the game and returns to the main menu""",

	"Save & Load": """- "Save" button (top bar): save the game to one of several slots
- "Load Game" in the main menu: select and load a saved game
- Leaving a running game (red X, ESC or closing the window) opens one dialog with every option: go to the main menu with or without saving, or quit the application. In the browser "Quit" is omitted -- there the main menu is the terminal destination.
- Browser (web version): saving and loading works -- data is stored in the browser's IndexedDB. Note: saves are browser-specific and are lost if you clear the browser cache.""",

	"Star Systems": """Each star system produces ships per turn. The production rate (1-8) can be increased with "Upgrade Production" -- this takes as many turns as the current rate.

Production modes (double-click your own system):
- Produce Fighters -- Produce standard fighters
- Produce Bombers -- Produce bombers (half rate)
- Upgrade Production -- Increase production rate
- Build Battery -- Build defense battery (max 5). Build time depends on the production rate: high-output worlds build faster, so a battery costs the same in forgone ships everywhere.

Conquered systems lose 1 production level.

Neutral systems: hover over (or tap) a neutral system to see its potential production capacity.""",

	"Ship Types": """Abbreviations: F = Fighter, B = Bomber

Fighter:
- Fast (150 pixels/turn)
- Standard attack and defense
- Morale drops after 2 turns of travel (-0.2/turn, min 0.5x)

Bomber:
- Medium speed (100 pixels/turn, 2/3 of fighter speed)
- Strong attack (1.5x), weak defense (0.67x)
- Destroy enemy production capacity on conquest (1-3 levels)
- Batteries are half as effective against bombers
- Precision strike: destroy batteries before combat begins (every 4 surviving bombers = 1 battery); fighter escort absorbs battery fire to protect them""",

	"Fleets & Combat": """Send fleet: Left-click your own system (selects it), then right-click the target system. Set fighters and bombers and send. Right double-click the target to send max instantly. Right-click closes the open send dialog. (Touch: tap the source, then tap the target.)

Combat mechanics:
- Defenders get 1.5x bonus
- Batteries deal 3 damage per round (half effect vs bombers)
- Fleets over 40 ships fight in waves
- If both sides are wiped out completely, the defender keeps the emptied system — ownership never depends on having ships. The attacker gains nothing, and the next wave still has to conquer it properly
- Batteries wear down against each successive wave in the same turn (−12% per wave, min. 40%) — massed assaults overcome fortresses, single small waves do not
- Arrow colors show travel time: Cyan=1, Green=2, Yellow=3, Orange=4, Red=5+ turns
- Your fleets in transit are shown as arrows on the map

Bomber precision strike (pre-combat phase):
- Surviving bombers destroy batteries before normal combat begins
- Per wave: floor(surviving bombers ÷ 4) batteries destroyed
- Destruction is permanent -- even if the attacker loses the battle
- Fighter escort sent alongside absorbs battery fire to protect the bombers
- Combat report shows BOMBER STRIKE: N batteries destroyed""",

	"Standing Orders": """The "Orders" button activates order mode.

- Click source (own system/station), then target -- config panel opens
- Double-click target = instant order (send all, garrison 0)
- Set a garrison threshold (fighters/bombers) for the source
- Each turn, all ships above the threshold are automatically sent
- Fighters/bombers are sent separately by default (faster fighters arrive first)
- Each system/station can only be the source of one standing order
- Click existing order arrows on the map to select/edit
- Double-click an arrow = edit order
- Orders are removed if the source system is lost
- Arrows on the map show active standing orders (only visible in order mode)""",

	"Radar & Blips": """Your systems and stations have a sensor range (250 pixels). Enemy fleets that pass through this range are detected as blips -- even if they only graze the edge without flying directly past.

Blips (red/grey dots on the map):
- Red blip = detection point this turn
- Grey blip = detection point from the previous turn (for direction tracking)
- Two blips -> speed and heading of the fleet readable -> interception possible
- Blips disappear after 2 turns without a fresh detection
- Small fleets have a smaller detection radius -- they can slip through gaps between sensors undetected
- Patrol fleets also produce blips if they enter enemy sensor range""",

	"Patrols": """Use the "Patrol" button (in a system's production panel) to send out a patrol fleet.

- Click Patrol -> select a target system -> patrol shuttles between source and target
- Fighters: small sensor radius, fast
- Bombers: larger sensor radius, slower -- better for scouting
- "Continuous Patrol" on: patrol shuttles back and forth indefinitely
- "Continuous Patrol" off: patrol flies to the target once and returns
- Patrols detect enemy fleets in open space (beyond system sensor range)
- "Order Return" sends the active patrol back to base immediately
- Patrols are subject to shield line attrition -- a destroyed patrol does not return

Two-zone sensor:
- Outer zone (full sensor radius): systems and fleets become visible, ship counts shown as "?"
- Inner zone (~40% of radius, brighter circle in the dispatch preview): exact fighter, bomber, and battery counts are revealed -- equivalent to your own system's scan""",

	"Intercept Fleets": """When a blip reveals an enemy fleet, you can dispatch an intercept fleet.

- Click Intercept -> select the blip as target -> fleet flies to the projected intercept point
- With two blips (this turn + last turn) the heading is known -> more accurate interception
- The intercept fleet engages the enemy fleet in open space (no defender bonus)
- Intercept fleets travel faster than normal fleets (hot pursuit) but arrive less battle-ready (an extra morale penalty)
- If the enemy is destroyed, the intercept fleet returns to its source
- Shield lines along the path to the intercept point deal attrition damage -- if the fleet is destroyed by shields, no combat takes place""",

	"Carriers": """Carriers are large capital transport ships -- a human-only tool (the AI does not use them).

- Built at stations (not stars) via "Build Carrier". Each carrier lifts cargo (bombers + fighters) up to its capacity.
- A carrier never fights itself. Its cargo travels at full morale (rested) and fast -- a deep strike into enemy territory.
- Escort fighters fly alongside and defend the carrier when intercepted, but arrive with the normal morale penalty.
- Counter: intercept only. If the escort loses (or is absent), the carrier and all its cargo are lost. Carriers have a large sensor signature -> they are scouted early.

Parking a carrier (forward base):
- "Park Carrier" (in the action panel of a system holding a carrier) -> click a point in open space -> the carrier flies there and holds as a loaded forward base you can re-position again and again.
- Click the parked carrier: re-park it, send the whole carrier to a target system, or launch just its fighters as a strike (the carrier stays and can be reloaded).
- Reload: select one of your systems that has fighters, then click the parked carrier -> fighters fly over and load as cargo (up to capacity). Fighters that do not fit, or that arrive after the carrier is gone, are lost.
- A parked carrier holds no escort. When intercepted, its cargo scrambles to defend -- but at a penalty and with no defender bonus (bombers do not defend). If it holds, the carrier stays (with less cargo); otherwise total loss.""",

	"Shield Lines": """Two systems (or stations) with at least 2 batteries each can activate a shield line (2 turns build time). Max 2 lines per system/station.

Shield lines:
- Deal attrition damage to enemy ships flying through
- Can completely block passage (depends on battery strength and line length)
- Bombers have double blockade threshold (harder to stop; half attrition damage)
- Neighbouring systems on the line contribute their batteries to the shield's strength
- Also affect patrol and intercept fleets -- a patrol destroyed by attrition does not return; an intercept fleet destroyed this way does not fight

Shield rings:
- If three or more of your systems form a closed ring of shield lines, all systems on the ring receive a production bonus (+12%)
- Systems fully enclosed by the ring receive an even higher bonus (+25%)""",

	"Space Stations": """"Build Station" button (top bar) enters placement mode. Click anywhere on the map to start construction. In placement mode, enemy scan radii are shown as red circles.

Material delivery: send ships to the station under construction -- they are consumed as building material (total cost: 24 ship-equivalents, 8 per turn over 3 turns). Construction can also be chained from another fully built station.

Finished stations can:
- Serve as fleet relays (send and receive fleets)
- Build up to 2 defense batteries (also via material delivery)
- Form shield lines with systems or other stations
- Garrison ships

Visibility -- stations are invisible by default, detected via:
- Passive scan: your systems (200 px) and stations (250 px)
- Fleet scan: fleets larger than 5 ships -- range = (size - 5) x 3 px
- Weapon signature: each garrisoned ship +10 px; under construction from progress 1: 30 px build signature
- Your own stations show their current signature range in the info panel""",

	"Contested Systems": """At game start, 2 star systems are designated as contested objectives (gold ring). All players can see these markers regardless of Fog of War.

Two-tier bounty system:
- Immediate bonus: on a PvP conquest (a player takes a system from another player), fighters are immediately awarded as a conquest bonus (~25% of the full bounty).
- Rotation bonus: every ~50 turns the contested status rotates. The player holding the system at rotation time receives the full bounty — but only if the system has changed hands at least once via PvP conquest.

Full bounty (scales with total universe fighters):
- Fighter bonus (~5% of universe fighters)
- Bomber bonus (~2.5% of universe fighters)
- +1 Battery
- 3 turns of double production
(One of the four options is chosen at random)

Rotation:
- 5 turns before rotation: announcement of which system loses status and which becomes contested
- The new contested system is chosen to be reachable by multiple players

Holding a system passively does not reward — the rotation bounty only fires if the system has been contested in PvP first. Taking a neutral system does not count.""",

	"Marauders": """From turn 50 onward, independent marauder fleets (purple) strike across the universe. They are not a player faction -- diplomacy and alliances are impossible.

Strength and frequency:
- Strength: 2.5% of all fighters in the universe (garrison + in-transit from all players), minimum 10 fighters
- First attack: turn 50. Roughly every 20 turns thereafter, with ±35% random variance
- The interval shortens as the game progresses (minimum: 6 turns)

How a raid works:
- A random star system is chosen as the target (any system except other marauder-held systems)
- The marauder fleet spawns 200 units off the map edge and flies toward the target
- Announcement: all non-eliminated players immediately receive a "Marauders incoming!" message with the target name and fighter count -- regardless of sensor range
- FoW: the marauder fleet is only visible on the map if the target system is within your sensor range

Combat and occupation:
- Marauders fight as a standard attacker (no defender bonus for the marauders themselves)
- The defender's bonus (1.5×) applies normally for the system owner
- Fleets over 40 ships fight in waves
- If the marauders win: the system is held for 5 turns (shown in purple), then abandoned and reverted to neutral
- Marauders produce nothing in held systems
- If the marauders lose or abandon: the system reverts to neutral

Combat report: players whose sensor range covers the target system receive the full combat report. All other players receive only the initial announcement.""",

	"Rebellion": """When a player becomes too dominant (systems, production, combat strength), neutral rebels may rise in their systems.

The higher the dominance, the more dangerous the rebellion:
- Some garrison fighters defect to the rebels (up to 50%, proportional to dominance). Bombers remain loyal.
- Rebels have no defender bonus -- they are the locals.
- Rebel systems produce fighters every turn (unlike normal neutral systems).
- Their production rate drops by 1 per turn (floor: 1) -- act fast!
- Reconquering costs -2 production (normal -1, plus -1 war damage).
- Batteries protect against rebellion (fully upgraded systems are immune).
- Putting a revolt down: if your garrison repels an uprising or you reconquer a rebel system, that system is immune to rebellion for 100 turns -- the same star won't revolt again and again. Ride out the rebellion wave and your rule becomes secure.
- If garrison and rebels wipe each other out, the revolt counts as put down: the system stays yours (empty) and is protected as well.""",

	"Fog of War": """You can only see systems and fleets within range of your own systems and stations (250 pixels).

Memory: systems you have seen before do not disappear -- they show the last known state (ship count, production rate, owner). This information may be out of date.

In multiplayer, enemy ship counts are always hidden (?). Batteries are shown as [?] when it is known that a system has them.""",

	"Multiplayer": """Connect to a WRS server (enter address and port; enable "Secure" for encrypted wss://).

Create game: Enter your player name and configuration (slots, optional password) -> "Create Game". Wait for more players or start alone against AI.
- Check "Public game" to make the lobby visible in the game browser.

Join game: Enter the 4-letter code and your name -> "Join Game".
- If you have previously played this code, the button detects your stored token and reconnects automatically.
- Saved games: The list shows previous sessions on this server -- clicking one reconnects immediately.

Browse games: Open "Browse Open Games" to see all public lobbies on this server waiting for players.
- Each row shows the game code, password/slow-mode indicators, player names, player count, and all settings (galaxy size, balance, FoW, victory condition).
- Click "Join" to join; for password-protected games the password field is focused automatically.
- "Refresh" reloads the list (1 s cooldown between requests).

Disconnect & reconnect:
- If you lose your connection, simply click "Join Game" again with the same code -- your token is saved locally.
- Combat reports that occurred while you were disconnected are delivered automatically on reconnect.
- If all players disconnect simultaneously, the game freezes (no AI takeover). The server waits for reconnect (default: 5 minutes), then saves and ends the session.""",

	"Slow Mode": """When creating a game, choose "Turn Mode": Real-time or Slow Mode.

Configuration (host only):
- Resolve at (UTC): the UTC time at which each turn resolves daily (e.g. 23:00 UTC = midnight CET winter).
- AI after: time without login/submission before AI permanently takes over a player's slot (default: 48 h).

Slow Mode -- how it works:
- Each turn resolves daily at the configured UTC time -- even if all players have already submitted.
- The button is called "Submit Orders" instead of "End Turn".
- After submitting: button changes to "Retract Orders". Click it to take back your submission and adjust orders.
- At the deadline: any player who has not submitted receives AI orders for that turn.
- Top bar shows "Turn: N | Xh YYm left" from the start of the turn -- visible before and after submitting.
- If all players disconnect, the game continues (no session abandon).
- After the configured inactivity period, AI permanently takes over the slot.

Slow Mode is ideal for games where players cannot be online at the same time (play-by-mail style).""",

	"Controls": """Desktop:
- Left-click on system -- Select / show info
- Right-click on second system -- Open fleet send dialog (from the selected source)
- Right double-click on target -- Send max instantly
- Right-click while send dialog open -- Cancel it
- Double-click own system -- Open production panel
- "Orders" button -- Toggle order mode
- ESC -- Cancel current action / close panel; on the bare map ESC opens the exit dialog
- Space -- Pause/resume AI game
- Red X (top right) -- Open the exit dialog

Touch / Android:
- Tap system -- Select / show info
- Tap second system -- Open fleet send dialog
- Double-tap / long press own system -- Open production panel
- Two-finger drag -- Pan map
- Two-finger pinch -- Zoom
- Double-tap empty area -- Fit map to all systems""",

	"Chat": """The C-button (top bar) opens/closes the chat panel. The button glows cyan when there are unread messages.

Available in:
- Hotseat (2+ human players) -- private messages only
- Multiplayer -- private messages (1:1) and global chat (to everyone)

Choose recipient: In multiplayer, select at the top of the panel ("All" = global, or a specific player).

In Hotseat, messages are sealed -- the recipient sees them only at the start of their own turn.

Character limit: 300 characters; a live counter shows usage. Empty messages are not sent.

Chat history: On reconnect (multiplayer), all messages sent while you were offline are delivered automatically.""",

	"Statistics": """The S-button (top bar, left of C) opens the statistics screen. It is read-only — you can open it while waiting for the other players in multiplayer.

Important: the screen shows you NOTHING you do not already know. Every figure about another player comes from your own reconnaissance.

Standing:
- Victory progress: your share of map production against the victory threshold (for conquest, the number of players remaining instead)
- With Allied Victory enabled, the combined bar as well — only while the alliance is intact; once notice has been given a shared win is no longer possible
- Power: your dominance against the rebellion threshold (130%). Above it, rebellions become likely.

Economy:
- Systems, production, stations, batteries, shield lines
- Forces split into garrison and in transit, so you can see how much is currently tied up and cannot defend

History:
- Four curves on one shared turn axis: production share (with the victory threshold), production, fighters in garrison, and the exchange rate
- The exchange rate is cumulative over the whole game; the line at 1.0 is break-even — above it the fighting pays for itself
- A broken curve means you did not see those rounds. It is never drawn through, or the screen would claim knowledge you never had
- The rate curve only starts at your first battle — before that there is no rate. While you have lost nothing at all it is unbounded and sits as a hollow ring on the top edge
- Tapping the curves picks a round: a vertical line across all four charts, that round's values in the headings and spelled out in the text below. Tapping the line itself clears it

Balance (inside the Economy chapter):
- Your losses and the enemy's, accumulated over the whole game, plus the exchange rate — it tells you whether your attacking is paying for itself
- Below it the same balance split by opponent, the biggest fight first: one row per player, plus rebels, marauders and neutrals
- Rebellions count: putting down a revolt (and retaking a star that defected) is booked under "Rebels", not under "Neutral"
- A revolt is fought partly against your own ships: deserters count as your loss — they are gone whether they later fall or hold the star. Of the fallen rebels only the share that rose up locally, and was never yours, counts as a kill
- Only what your own combat reports say is counted — ships given away are not a loss, they were handed over
- Not every loss has an opponent: ships arriving at a destroyed station, and an intercept that meets nobody, are listed as "Unattributed"
- Territory: below it, stars taken and lost, split by opponent in the same way. Every event counts: a star you take and lose again appears in both rows — the net figure is the system count at the top of the chapter

Opponents:
- One row per player, purely from memory
- "Nothing known" means exactly that — not "they have nothing"
- Known figures carry the turn they were observed and how old they are, so stale reconnaissance is recognisable as stale
- After the game ends, and immediately for eliminated players, the fog lifts and the real figures appear.""",

	"Diplomacy": """The D-button (top bar) opens/closes the Diplomacy panel. The button glows cyan when new events are pending (new offer, changed terms, partner approval, termination notice).

Visible only when at least 2 human players are active.

Alliances and blocs:
- A player may hold SEVERAL alliances. Everyone connected through pacts forms a bloc
- Between human and AI players (non-eliminated)
- Inside a bloc EVERYONE holds a pact with EVERYONE. Approaching someone who already has partners means joining their bloc, and that opens several negotiations at once: one with each member
- Each pair settles its own terms (payments, logistics). Only when ALL pairs agree do all the pacts form, at the same moment. A single "Cancel" ends the whole admission
- Your row shows how many pairs of the admission already agree — so your approval alone does not close anything
- The notice period belongs to the BLOC: a newcomer takes it over and cannot haggle it down as a condition of joining — that would cut a protection the sitting members agreed among themselves. The field is shown but disabled; changing it later takes a unanimous decision of the whole bloc
- While any member is serving a notice period the bloc admits nobody — the newcomer would otherwise be bound for the remaining rounds to someone it never negotiated with
- The bloc has its own chat channel ("Bloc"): what you write there reaches all your partners and nobody else. The button appears as soon as a pact stands
- Someone admitted later does NOT see the previous history — the last messages may well have been about them. Someone who leaves keeps what they read but receives nothing new
- A bloc handles ONE application at a time: first come, first served; the next may only apply afterwards (this does not apply between unallied players, who may still hold several offers in parallel)
- What is not possible: a pact with someone already in your bloc, or while either side is serving a notice period
- ⚠ A bloc may never hold ALL remaining active players. It would win the instant it formed — together it holds the whole map, so every threshold is already met. With only two survivors left, no new pact is possible at all
- ⚠ If elimination produces such a total bloc — three allied, and the fourth player falls — it dissolves **immediately**, with no notice period, and pending negotiations end with it. The notice protects against surprise; here nobody gave notice and nobody is being crossed. With allied victory on the bloc usually wins together first — the victory check runs before the dissolution. But if its combined production is not yet enough, even that pair is dissolved: a weak player who has come this far should take the win from its own position, not from a last-round arrangement
- ⚠ A bloc wins together when the SUM of its production reaches the victory threshold — even if one member contributed almost nothing. Every member scores the same single point, while winning alone scores three. Admitting a passenger is a real price, not a favour
- ⚠ Revolts measure the whole bloc's power, not just your own: allying with a giant does not shield you from rebellion, it earns you some

Start a negotiation (New Offer section):
- Select a partner, set a notice period (minimum 1 turn)
- Optionally: fighters/bombers you pay to the partner, and what the partner pays back
- "Send Offer" sends the offer; the partner sees it in their panel (highlighted cyan)
- Either side can change terms at any time -- any change resets all approvals
- Negotiations expire automatically after 10 turns

Logistics (required when payments > 0):
- Before approving, select a source system (outgoing) and a receive target (incoming)
- Only systems with enough available ships appear in the picker
- "Confirm Logistics" saves the selection (button glows cyan when complete)

Forming an alliance:
- As soon as every pair of the admission has agreed and its logistics are complete, ALL pacts form at the same moment
- If any payer is short of ships the whole admission fails — everything is validated before the first ship leaves
- Payment fleets are dispatched at once and belong to the recipient from that moment

Alliance effects:
- Sending fleets to allied systems/stations is blocked
- Shared vision: allied systems and blips are always visible regardless of sensor range — ends at once for whoever gives notice, see \"Terminating an alliance\"
- Allied sensor networks also reveal enemies (shared radar)
- Your fleets land as garrison on allied systems instead of fighting
- Combined attack: allied fleets arriving at the same enemy system in the same turn fight as a single combined force. Losses are split proportionally by contribution. The conquered system goes to the player with the largest share (fighters + bombers×1.5; ties broken by lower player ID). The combat report shows each participant's losses individually.
- Combined defense: allied garrison ships at a defended system are listed as a separate participant in the combat report; their losses are split proportionally.

Voluntary fleet gifts:
- "Gift Fleet" button (system action panel) activates gift mode
- Click an allied target system to open the normal send panel

Allied Victory (optional):
- By default only a single player can win. The "Allied Victory" game option allows a shared win.
- A solo win is always checked first -- it is worth more than a shared win.
- With the option on, a bloc wins together when (conquest) all survivors form one intact bloc -- not only when there are exactly two -- or (dominance) its COMBINED production reaches the threshold.
- Only an INTACT bloc counts: whoever gave notice is out. Otherwise you could serve notice, keep every benefit and still collect the shared win.
- Every member scores the same single point; winning alone scores three. The larger the bloc, the worse the deal.
- This makes an alliance worthwhile for a weak partner in the long run -- without the option it never helps them all the way to victory.

Terminating an alliance:
- ⚠ In a bloc you always leave the WHOLE bloc: whoever goes ends all their pacts at once, and those left behind stay allied among themselves. That is why more than one partner shows a single button ("leave the bloc"), not one per pact
- Leaving needs nobody's consent — your own departure is the one unilateral act
- EXPELLING somebody takes unanimous agreement of everyone except the target. The notice period runs: otherwise you could vote a player out and attack in the same turn
- On an expulsion the BLOC loses sight of the target at once while the target keeps sight of the bloc — whoever picks the moment pays. The target is out of the bloc chat immediately
- The common notice period can be changed afterwards: one motion that EVERY member must agree to, after which all pacts carry the new value
- Click "Terminate Alliance"; status changes to "Terminating"
- After the agreed notice period the alliance is dissolved
- Through the notice period the alliance STILL HOLDS: no combat between you, garrison, combined waves and gifts all continue. Neither side may take a new partner before it expires.
- BUT: whoever gives notice loses shared vision IMMEDIATELY. The other side keeps it until dissolution — they should get to watch the build-up they did not see coming.
- A shared victory is off the table from the moment notice is given (that needs an intact alliance)
- Payment fleets already in transit remain with the recipient

AI diplomacy:
- Tactics FORTRESS, ECONOMY, and BALANCED negotiate actively: they accept zero-payment offers and initiate alliances with strategically suitable partners
- RUSH never negotiates and rejects all offers
- AI alliance offers always have payment 0 on both sides; notice period fixed at 5 turns
- The AI terminates alliances if the partner becomes too dominant (>1.5× own strength) or allies with a known enemy
- Betray-to-win (only without the Allied Victory option, persona-dependent): in a 1-vs-1 endgame every tactic breaks the pact (else no winner); opportunistically BALANCED betrays from ~1.3×, ECONOMY only from ~1.6× superiority, FORTRESS stays loyal
- After termination: 10-turn cooldown before the same AI re-negotiates with the same partner
- Allied AI automatically sends gift fleets when an ally's garrison drops below 8 fighters""",

	"Web Version": """The game is also playable in the browser (wrs.criby.de). Saving and loading works in the browser -- game data is stored in the browser's IndexedDB. Note: saves are browser-specific and are lost if you clear the browser cache.""",
}
