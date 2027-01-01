# Regeln (Neubau)

Was im Neubau gilt. Alle Zahlen stehen in `packages/wrs_core/lib/src/rules.dart`. Die Regeln des Godot-Spiels stehen in `REQUIREMENTS.md` (Kennungen in Klammern) und dienen als Vorlage.

## Regelstufen
Beim Anlegen wählt man zuerst die Stufe (`RuleSet`).

| | Basis | Standard |
|---|---|---|
| Schiffe | nur Jäger | dazu Bomber |
| Produktion | Jäger, Ausbau | dazu Bomber, Batterien |
| Nebel und Radar | aus, zuschaltbar | an, abschaltbar |
| Müde Jäger | nein | ja |
| Aufstände | nein | an, abschaltbar |
| Bündnisse (ab drei Spielern) | nein | an, abschaltbar |

- Kartengröße, Siegbedingung und Stärke der Verteidiger sind in beiden Stufen frei wählbar.
- Ohne Nebel sieht jeder alles: Besitzer, Besatzungen und Flotten.
- In Basis wird die Computerart „Festung“ nicht angeboten, sie lebt von Batterien.
- Alles Folgende beschreibt Standard. In Basis entfällt, was die Tabelle ausschließt.

## Karte
- 2 bis 4 Spieler. Der erste Platz ist immer ein Mensch, die anderen sind Menschen am selben Gerät oder Computer (P-01a). Alle können einen Namen bekommen. Sterne: klein 8 + 3 je Spieler, mittel 15 + 5, groß 22 + 7. Ist kein Platz mehr, werden es weniger (U-08).
- Sterne liegen mindestens 120 auseinander, jeder hat einen Nachbarn in höchstens 250.
- Heimatsterne liegen so weit auseinander wie möglich und werden ausgelost (S-03b). Sie produzieren 3. Zusammen gibt es 30 Schiffe je Spieler, mehr für den mit den schlechteren Nachbarn (20 bis 40, S-04b).
- Neutrale Sterne produzieren 1 bis 5 und haben das 2- bis 5-Fache davon als Besatzung. Sie bauen nichts.

## Ablauf einer Runde
1. Befehle aller Spieler, alle bezogen auf den Rundenanfang. Mehrere Menschen an einem Gerät geben ihre Befehle nacheinander ein, erst danach läuft die Runde. Unmögliche entfallen.
2. Produktion.
3. Aufstände.
4. Ankunft und Kampf.
5. Ausscheiden, Sieg, Sicht.

## Produktion
- *Schiffe bauen:* je Runde so viele Jäger wie die Produktion.
- *Ausbauen:* dauert so viele Runden, wie die Produktion beträgt, und erhöht sie um 1, höchstens auf 8. Unter 3 geht der Ausbau von selbst weiter, danach werden wieder Schiffe gebaut. Umschalten verwirft den Fortschritt.
- *Bomber:* alle zwei Runden so viele wie die Produktion, also halb so viele wie Jäger.
- *Batterie:* Die erste kostet 3 Schiffe Produktion, jede weitere 3 mehr. Höchstens 5 je Stern. Unter 2 wird von selbst weitergebaut, danach werden wieder Jäger gebaut.

## Flotten
- 150 Entfernung je Runde, mit Bombern 100, mindestens eine Runde. Ziel darf jeder bekannte Stern sein. Unterwegs ist keine Umkehr möglich.

- *Dauerauftrag:* Ein Stern schickt in jeder Runde alles bis auf eine gewählte Zahl Jäger zu einem anderen eigenen Stern, nach allen anderen Befehlen (TR-06). Jäger und Bomber fliegen getrennt. Je Stern gibt es einen Dauerauftrag. Er ruht, solange das Ziel jemand anderem gehört, und endet, wenn der Stern selbst verloren geht.
- *Müde Jäger:* Ab der dritten Reiserunde verlieren Jäger je Runde 20 % ihrer Kampfkraft im Angriff, höchstens die Hälfte. Bomber werden nicht müde. Kommen mehrere Flotten eines Spielers zusammen an, gilt der Durchschnitt aller Jäger.

## Kampf
- Verstärkung kommt vor den Angreifern an. Flotten eines Spielers kämpfen gemeinsam.
- Mehrere Angreifer kämpfen nacheinander gegen den jeweiligen Besitzer, der stärkste zuerst; bei Gleichstand entscheidet das Los.
- *Batterien schießen vor dem Kampf,* auf jeden Angreifer mit voller Stärke: je Batterie 5 Jäger. Sind alle Jäger weg, trifft der Rest halb so viele Bomber.
- *Bomber zerstören Batterien, bevor diese schießen:* je 2 Bomber eine, auch wenn der Angriff scheitert. Gegen viele Batterien sind Bomber damit günstiger als Jäger, gegen offene Sterne nicht.
- Dann kämpfen die Schiffe. Je Durchgang hat jeder Jäger einen Schuss, ein Bomber im Angriff 1,5 und in der Verteidigung 0,8. Der Verteidiger hat 1,5-mal so viele Schüsse (Einstellung: 1, 1,5 oder 2). Jeder Schuss trifft mit 30 %, Bomber werden zuerst getroffen. Beide schießen gleichzeitig, bis eine Seite weg ist. Ist niemand übrig, behält der Verteidiger den Stern (RB-22).
- Eroberung eines Spielersterns kostet 1 Produktion, neutrale Sterne verlieren nichts (PR-10, PR-11). Von den Batterien bleibt die Hälfte (DB-12).
- *Bomber schaden der Produktion* eines Spielersterns, auch wenn der Angriff scheitert: ab 4 Bombern, die durchkommen, um 1, bei mehr Bombern als Verteidigern um 2 und bei mehr als doppelt so vielen um 3.

## Sicht
Gilt mit eingeschaltetem Nebel.
- Eigene Sterne sehen 250 weit: Besitzer, Produktion und Zahl der Batterien, aber nicht die Besatzung. Außer Sicht bleibt die Erinnerung.
- Wer an einem Kampf teilnimmt, kennt danach die Besatzung, bis der Stern den Besitzer wechselt.
- *Radar:* Eigene Sterne bemerken fremde Flotten, die in der letzten Runde nahe genug vorbeigeflogen sind: unter 10 Schiffe bis 90 Entfernung, 10 bis 29 bis 150, 30 bis 59 bis 210, ab 60 bis 250. Man erfährt Besitzer, Größenklasse und Ort, dazu den Ort der Vorrunde, wenn er auch in Reichweite war. Herkunft, Ziel und genaue Zahl bleiben unbekannt.

## Bündnisse
Nur in Standard, abschaltbar beim Anlegen des Spiels, nur ab drei Spielern.
- Jeder kann höchstens ein Bündnis haben. Es entsteht, wenn beide es dem anderen anbieten; Annehmen ist ein Angebot zurück. Ein Angebot gilt 5 Runden und kann abgelehnt oder zurückgezogen werden.
- Verbündete können sich nicht angreifen. Flotten, die beim Partner ankommen, aber vorher losgeflogen sind oder dort auf einen Stern treffen, den er inzwischen erobert hat, kehren um.
- *Schenken:* Schiffe, die zu einem Stern des Partners geschickt werden, gehören ihm ab dem Start (AL-16).
- *Gemeinsam angreifen:* Kommen beide in derselben Runde an, kämpfen sie als eine Flotte (AL-57). Der Stern geht an den mit der größeren Angriffskraft, der Anteil des anderen an den Überlebenden fliegt zurück.
- *Gemeinsam verteidigen:* geht über geschenkte Schiffe, sie kommen vor den Angreifern an.
- *Geteilte Sicht:* nur wenn beide sie wollen. Dann sieht man Sterne, Flotten, Umgebung und Radar des Partners wie die eigenen (AL-48, AL-49).
- *Kündigen:* Das Bündnis gilt noch 5 Runden. Wer kündigt, verliert die geteilte Sicht sofort (AL-23b).
- Sind nur noch die beiden übrig, endet das Bündnis von selbst nach 5 Runden. Gewinnen kann nur einer, auch Dominanz zählt jeder für sich (AL-05).
- Wer mit wem verbündet ist, erfahren nur die beiden.
- Computer verbünden sich auch, außer dem Angreifer: mit jemandem, der nach ihrem Wissen nicht viel stärker ist, gegen einen Stärkeren.

## Aufstände
Nur in Standard, abschaltbar beim Anlegen des Spiels.
- Die Stärke eines Spielers ist 40 je Stern, 1 je Jäger (Bomber nach ihrem Angriffswert) und 5 je Produktion. Wer mehr als 130 % des Durchschnitts hat, muss mit Aufständen rechnen (RB-01a).
- Die Gefahr je Stern und Runde beträgt 0,3 % für jedes Prozent über 130. Sterne mit viel Produktion sind stärker gefährdet, jede Batterie senkt die Gefahr um ein Fünftel, bei 5 Batterien gibt es keine (RB-02a, RB-06). Die App zeigt die Gefahr an jedem eigenen Stern und in der Kopfzeile.
- Sicher sind alle Heimatsterne, auch eroberte, und der letzte Stern eines Spielers (RB-05, RB-10).
- Aufständische sind Jäger, dreimal so viele wie die Produktion. Die Besatzung kämpft ohne Verteidigerbonus (RB-03, RB-16). Bleibt niemand übrig, behält der Besitzer den Stern (RB-22).
- Gewinnen sie, wird der Stern neutral und behält die Hälfte seiner Batterien. Er verhält sich danach wie jeder neutrale Stern.
- Nach jedem Aufstand ist an diesem Stern 100 Runden Ruhe.

## Online spielen
- Alle planen gleichzeitig, jeder an seinem Gerät. Sind alle fertig, wird die Runde sofort gerechnet. Bis dahin lässt sich der eigene Plan wieder öffnen.
- Je Partie gilt eine Zeit je Runde: keine, 5 Minuten, 1 Stunde, 24 Stunden, 3 oder 7 Tage. Endet sie, gilt der Plan, wie er ist.
- Wer dreimal nacheinander die Frist versäumt, wird vom ausgewogenen Computer vertreten, bis er zurückkommt. Man kann den Platz auch selbst abgeben und wieder übernehmen. Der Computer ändert dabei keine Bündnisse.
- Freie Plätze übernimmt beim Start der Computer. Welche Art ein Computer spielt, erfährt niemand.

## Ende
- Wer weder Sterne noch Flotten hat, scheidet aus.
- *Eroberung:* der letzte übrige Spieler. *Dominanz:* 60 % oder 75 % der Produktion der ganzen Karte.

## Computergegner
Sie halten sich an dieselben Regeln und wissen nur, was ein Mensch an ihrer Stelle wüsste. Vier Arten zur Wahl, oder zufällig:
- *Ausgewogen.*
- *Angreifer:* greift früher an und baut kaum aus.
- *Festung:* baut viele Batterien an der Grenze.
- *Wirtschaft:* baut länger aus. Zu viert gleichwertig, zu zweit die schwächste.

## Bewusste Abweichungen vom Godot-Spiel
- Zwei Regelstufen statt einzelner Module und Vorlagen. In Basis sind auch Bomber und Batterien aus, was in Godot nie ging (RS-01, RS-07).
- Online übernimmt der Computer erst nach drei versäumten Fristen, nicht schon bei einem Verbindungsabbruch, und man kann immer zurückkehren (MP-27, MP-35, MP-39).
- Das Radar hängt nur von der Größenklasse ab, und die Klasse ist immer bekannt. In Godot wächst die Reichweite stufenlos und die Größe zeigt sich erst näher am Stern (EF-02, EF-05).
- Aufstände in einfacher Fassung: Befreite Sterne bauen keine Schiffe (RB-07, RB-12), kosten beim Zurückerobern nicht mehr als andere neutrale Sterne (RB-14), und niemand läuft über (RB-15). Die Ruhe gilt auch nach einem verlorenen Stern, nicht erst nach dem Zurückerobern (RB-20).
- Der letzte übrige Spieler gewinnt immer, auch bei Dominanz.
- Der Ausbau dauert immer genau so viele Runden wie die Produktion. In Godot können Rundungsfehler eine Runde kosten.
- Weniger als 4 Bomber schaden der Produktion nicht. In Godot senkt sie jeder einzelne geopferte Bomber.
- Daueraufträge gehen nur zu eigenen Sternen, und Bomber fliegen immer mit. In Godot ist jedes Ziel erlaubt, und für Bomber gibt es eine eigene Untergrenze (UI-34).
- Bündnisse in einfacher Fassung: höchstens zwei Spieler, feste Frist, keine Zahlungen und keine fremde Besatzung auf eigenen Sternen; Hilfe zur Verteidigung ist ein Geschenk (AL-01a, AL-07, AL-49).
- Bomber zerstören Batterien vor deren Schüssen, und die Zahl fremder Batterien ist in Sichtweite bekannt (C-21, DB-07). In Godot schießen die Batterien zuerst; gemessen lohnten sich Bomber so nie, mit keinem Zahlenwert.
- Keine Kampfwellen ab 40 Schiffen, siehe `NEUBAU-MECHANIKEN.md`.
- Bei gleich starken Angreifern entscheidet das Los.
