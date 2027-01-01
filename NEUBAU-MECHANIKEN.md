# Neubau: Liste aller Spielmechaniken

> Stand 2026-12-31. Christoph hat die Einstufung an diesem Tag bestätigt: am Anfang möglichst einfach, dann erweitern. Die Spalte „Entscheidung" ist für spätere Änderungen.
> Quelle der Regeln ist `REQUIREMENTS.md` (Kennungen in Klammern). **Stufe 1 ist gebaut.** Aus Stufe 2 sind fertig: Bomber, Batterien, gezielte Zerstörung, Jägermoral, Kampfbalance, Radarpunkte, Aufstände (einfache Fassung), Daueraufträge, Taktiken, Hotseat, Bündnisse zu zweit, Regelstufen, Handbuch, ausführliche Kampfberichte, Netzwerk. **Damit ist Stufe 2 vollständig**, alles Weitere sind Optionen. Die geltenden Regeln stehen in [docs/regeln.md](docs/regeln.md).

## Grundsatz

**Nichts wird gestrichen.** Jede Mechanik bleibt als Option erhalten. Gebaut wird erst, wofür wir uns entscheiden. Endgültig verworfen wird nur nach weiteren Tests.

| Stufe | Bedeutung |
|---|---|
| **1** | erster spielbarer Stand |
| **2** | danach, sobald Stufe 1 rund läuft |
| **Option** | beschrieben, aber noch nicht gebaut. „Test" nennt, was die Entscheidung bringen würde |

Damit Optionen später ohne Umbau hineinpassen:
- Jede Option wird ein eigenes, abschaltbares Modul im Regelkern. Vorab entstehen keine leeren Platzhalter.
- Die Runde besteht aus festen, benannten Phasen, in die sich ein Modul einhängt.
- Eine Regel steht an genau einer Stelle, für Einzelspieler, Hotseat, Server und Simulator.

## 1. Grundspiel

| Mechanik | Heute | Vorschlag | Begründung | Entscheidung |
|---|---|---|---|---|
| Zufallskarte mit Seed (U, S) | Mindestabstand, faire Startplätze | **1** | Grundlage; Verteilung ist geprüft und in Erwartung fair | |
| Sterne mit Produktionsrate 1–8 (S, PR) | Start 1–5, ausbaubar | **1** | Kern der Wirtschaft | |
| Jäger (ST) | schnell, Standardwerte | **1** | Kern | |
| Flotten schicken, Reisezeit (F) | nicht umlenkbar, mindestens 1 Runde | **1** | Kern | |
| Kampf mit Verteidigerbonus (C-01…C-09) | 1,5-fach | **1** | Kern | |
| Eroberung senkt Produktion (PR-10) | −1 | **1** | eine Zahl, bremst Schneeballeffekt | |
| Produktionsausbau (PR-05) | Modus „Upgrade" | **1** | wichtigste Wirtschaftsentscheidung | |
| Gleichzeitige Züge (FUT-46) | alle entscheiden auf dem Rundenanfang | **1** | muss von Anfang an im Kern sitzen | |
| Nebel des Krieges mit Erinnerung (S-07, S-08a) | abschaltbar | **1** | prägt das Spiel; nachträglich schwer einzubauen | |
| Sieg durch Eroberung (V-01) | alle Sterne | **1** | einfachste Siegbedingung | |
| Sieg durch Dominanz 60/75 % (GS-05) | Anteil an der Gesamtproduktion | **1** | wenig Aufwand, verkürzt entschiedene Partien | |
| Bomber (ST-05…ST-12) | langsam, stark, senken Produktion | **2** | gibt Flotten Tiefe; Datenmodell gleich für mehrere Schiffstypen anlegen | |
| Verteidigungsbatterien (DB, C-10a) | bis 5 je Stern | **2** | Gegenstück zu Bombern, zusammen einführen | |
| Daueraufträge (FUT-21) | automatische Transfers | **2** | nimmt Routinearbeit ab, vor allem auf dem Handy | |
| Kartengröße, Kampfbalance (GS-01, GS-02) | je 3 Stufen | **2** | nur Einstellungen | |
| Regelstufen (RS) | 13 Schalter, 3 Vorlagen | **2** | leichter Einstieg, wenige Schalter | 2027-01-01: fertig, Basis und Standard. Spätere Optionen werden eine dritte Stufe „Erweitert“, einzeln zuschaltbar |

## 2. Feinheiten im Kampf

| Mechanik | Heute | Vorschlag | Begründung / Test | Entscheidung |
|---|---|---|---|---|
| Jägermoral auf langen Reisen (ST-11) | ab Runde 3 je −20 %, mindestens 50 % | **2** | einfache Regel gegen Angriffe quer über die Karte | |
| Kampfwellen ab 40 Schiffen (C-20) | Aufteilung großer Flotten | **Option** | schwer zu durchschauen. Test: Simulation mit und ohne Wellen | |
| Wellen nach Moral, Bomber zuerst (C-20a) | samt Batterie-Abschwächung (C-23) | **Option** | gehört zu den Wellen; einzeln verschob es die Balance | |
| Bomber zerstören Batterien gezielt (C-21) | je 4 Bomber eine Batterie | **2** | klare Rolle für Bomber | 2027-01-01: je 2 Bomber eine, und zwar bevor sie schießt; Batterien treffen 5 Jäger, ihre Zahl ist in Sichtweite bekannt. Vorher lohnten sich Bomber nie |
| Überfall (RD, FUT-42) | eine Kampfrunde, dann Rückzug | **Option** | praktisch nur Menschen nutzen ihn. Test: Playtest | |

## 3. Gegengewichte und Ereignisse

| Mechanik | Heute | Vorschlag | Begründung / Test | Entscheidung |
|---|---|---|---|---|
| Aufstände gegen Dominante (RB) | Überläufer, Rebellensterne, 100 Runden Schutz | **2** | wichtigster Schutz gegen Schneeballeffekt; mit einfacher Fassung beginnen | |
| Aufstands-Zusatzregeln (RB-12, RB-14, RB-15) | Rebellenproduktion, Extrakosten, Überläufer | **Option** | Test: Simulation, ob die einfache Fassung reicht | |
| Marodeure (FUT-34) | Überfälle ab Runde 50 | **Option** | glich in der Simulation die Taktiken an, ist aber nicht nötig zum Spielen | |
| Umkämpfte Sterne (FUT-35) | 2 Bonussterne, wechseln alle 50 Runden | **Option** | senkte Zeitabläufe, begünstigte aber Economy. Test: Simulation | |

## 4. Aufklärung und Bauwerke

| Mechanik | Heute | Vorschlag | Begründung / Test | Entscheidung |
|---|---|---|---|---|
| Radarpunkte fremder Flotten (EF, FUT-05) | aktuell und Vorrunde | **2** | macht Nebel spannend; Sensorformel vereinfachen | |
| Patrouille (EF, Phase 4) | Wegpunkte im freien Raum | **Option** | KI nutzt sie nur zum Spähen. Test: Playtest | |
| Abfangen (EF-20) | Flotten im freien Raum stellen | **Option** | nur Menschen. Test: Playtest, zusammen mit Trägern | |
| Schildlinien (FUT-19) | Schaden, Blockade, Ring-Bonus | **Option** | brachte in zwei Tests nichts (20,0 % Siege mit und ohne). Test: verstärkte Fassung | |
| Raumstationen (FUT-20) | 3 je Spieler, unsichtbar bis entdeckt | **Option** | aufwendig, von der KI kaum genutzt. Test: Playtest | |
| Träger (FUT-38) | trägt 30 Schiffe, wird an Stationen gebaut | **Option** | braucht Stationen; Abfangen ist das Gegenmittel | |

## 5. Bündnisse

| Mechanik | Heute | Vorschlag | Begründung / Test | Entscheidung |
|---|---|---|---|---|
| Bündnis zu zweit, Nichtangriff (AL-20 ff.) | Angebot, Annahme, Kündigung mit Frist | **2** | Hilfe für schwache Startplätze; eine feste Frist genügt zunächst | |
| Geteilte Sicht | heute verhandelt über 5 Telemetriestufen (AL-101) | **2**, nur an/aus | die Stufen bleiben **Option** | |
| Schiffe schenken | Flotte geht in die Garnison über | **2** | einziger Weg, einem Partner zu helfen | |
| Gemeinsam angreifen und verteidigen (FUT-31) | Verluste anteilig | **2** | ohne das wirkt ein Bündnis leer | |
| Geteilter Sieg (FUT-44, AL-74) | abschaltbar, mit Haltedauer | **Option** | Test: Playtest, ob Bündnisse ohne ihn reizvoll sind | |
| Blöcke ab drei Spielern (AL-72…AL-75) | Aufnahme, Ausschluss, Blockregeln | **Option** | viele Sonderregeln, bei höchstens 4 Spielern selten nötig | |
| Laufzeit und Frist verhandeln (AL-94…AL-96) | 3 Stufen | **Option** | Ablaufdatum war fast ergebnisneutral, variable Laufzeiten kosteten rund 10 % der geteilten Siege | |
| Gegenangebote und Zahlungen (AL-100) | Schiffe fordern oder bieten | **Option** | Handeln funktionierte, änderte das Ergebnis aber nicht | |
| Punktewertung 3/1/0 | Alleinsieg, geteilter Sieg, kein Sieg | **Option** | lohnt sich erst mit einer Rangliste | |

## 6. Computergegner

| Mechanik | Heute | Vorschlag | Begründung / Test | Entscheidung |
|---|---|---|---|---|
| Normale KI | eine Datei mit rund 4.200 Zeilen | **1**, eine Taktik | Balanced zuerst; dieselbe Schnittstelle wie Menschen | |
| Weitere Taktiken: Rush, Fortress, Economy | wählbar | **2** | als Gewichte derselben KI statt eigener Abläufe | |
| Bomber-Taktik | nur von Hand wählbar | **Option** | im Duell stark, zu viert störend | |
| Simulator (SIM) | viele Partien ohne Oberfläche | **1** | entscheidet später über die Optionen | |
| LLM-Gegner, Grundfassung (FUT-37) | Zahlen und gültige Züge, Rückfall auf normale KI | **Option** | brachte allein nichts Spürbares und ist nicht überall verfügbar | 2027-01-01: wieder herausgenommen, wird später ein eigenes Kapitel mit den Zeilen darunter, siehe [docs/sprachmodell.md](docs/sprachmodell.md) |
| LLM-Diplomatie und Chat | Verhandeln, Nachrichten | **Option** | erst sinnvoll, wenn Bündnisse stehen | |
| Beziehungsgedächtnis (FUT-47) | Fakten plus Notizen des Modells | **Option** | Fakten zuerst. Test: ändert es die Zielwahl? | |
| Personas | 4 Charaktere | **Option** | bei Bündnissen nicht messbar. Test: Charakter als Zahl an der Option | |
| Zweites Modell für Chattext | eigenes Schreibmodell | **Option** | Nutzen nie hart gemessen (#16) | |

## 7. Spielarten und Drumherum

| Funktion | Heute | Vorschlag | Begründung | Entscheidung |
|---|---|---|---|---|
| Einzelspieler | ja | **1** | | |
| Oberfläche für Maus **und** Touch | Touch nachgerüstet | **1** | Hauptgrund für den Neubau, also von Anfang an | |
| Speichern und Laden (SV) | ja | **1** | hilft auch beim Testen | |
| Kampfberichte | ausführlich, einzeln | **1**, schlicht | ausführliche Fassung in Stufe 2 | |
| Deutsch und Englisch | ja | **1** | nachträglich mühsam | |
| Hotseat | ja | **2** | mit gemeinsamem Regelkern wenig Aufwand | |
| Netzwerk-Mehrspieler (FUT-22) | eigener Server | **2** | fertig: Server und Tickets aus Fogfront, siehe [docs/architektur.md](docs/architektur.md) | |
| Spielsuche, Wiederverbinden, KI-Übernahme | ja | **2** | fertig, gehört zum Netzwerkspiel | |
| Handbuch im Spiel (heißt dort „Anleitung“) | zweisprachig | **2** | wächst mit den Mechaniken, ein Bild je Kapitel | |
| Einstellungen | fehlt | **2** | fertig, aus dem gemeinsamen Gerüst; Aussehen (System, Hell, Dunkel), Ton, Übersichtskarte und Lizenzen | |
| Spiele sichern und einlesen | fehlt | **2** | fertig, aus dem gemeinsamen Gerüst: eine Datei mit allen Spielen und Online-Plätzen | |
| Übungen | fehlt | **2** | leichter Einstieg | 2027-01-01: neun fertig, fünf mit Basis- und vier mit Standardregeln, jede mit Bild und kurzer Geschichte |
| Erfolge | fehlt | **2** | Ansporn, auch andere Regeln und Gegner zu probieren | 2027-01-01: 18 fertig |
| Kampagne | fehlt | **2** | baut auf den Übungen auf | 2027-01-01: fertig, sieben Missionen in drei Stufen (`docs/kampagne.md`) |
| Spieler-Chat (FUT-27) | global, privat, Lobby | **Option** | sinnvoll, seit es Netzwerk und Bündnisse gibt | |
| Langsames Spiel, eine Runde am Tag (FUT-28) | ja | **Option** | weitgehend abgedeckt durch die Zeit je Runde bis 7 Tage; Benachrichtigungen gibt es auf Android; es fehlt die feste Uhrzeit | |
| Statistik-Bildschirm (FUT-48) | Verlauf, Bilanz | **2** | 2027-01-01: fertig nach dem Ende einer Partie, dazu die Bilanz aller Partien auf der Startseite; während der Partie bleibt **Option** | |
| Ton (FUT-03) | fehlt | **2** | 2027-01-01: fertig, mit Umgebungsgeräuschen und Titelmusik | |
| Benutzerkonten und Rangliste (FUT-26, #97) | fehlt | **Option** | neu, braucht Serverbetrieb | |

## Reihenfolge der Tests für Optionen

1. **Per Simulation:** Wellen, Aufstands-Zusatzregeln, umkämpfte Sterne, Marodeure. Immer mit getauschten Startplätzen (`BALANCE-ANALYSE.md` §17a).
2. **Per Playtest:** Überfall, Patrouille, Abfangen, Stationen, Träger, geteilter Sieg. Die KI nutzt sie nicht oder kaum, oder es geht um den Spielreiz.
3. **Nur mit neuem Entwurf:** Schilde und Personas. Die heutige Fassung noch einmal zu messen lohnt nicht.

Vor jedem Test wird festgelegt, welches Ergebnis „einbauen" und welches „verwerfen" bedeutet.
