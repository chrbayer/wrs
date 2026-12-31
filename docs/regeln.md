# Regeln (Neubau, Stufe 1)

Was im Neubau gilt. Alle Zahlen stehen in `packages/wrs_core/lib/src/rules.dart`. Die Regeln des Godot-Spiels stehen in `REQUIREMENTS.md` (Kennungen in Klammern) und dienen als Vorlage.

## Karte
- 2 bis 4 Spieler. Sterne: klein 8 + 3 je Spieler, mittel 15 + 5, groß 22 + 7. Ist kein Platz mehr, werden es weniger (U-08).
- Sterne liegen mindestens 120 auseinander, jeder hat einen Nachbarn in höchstens 250.
- Heimatsterne liegen so weit auseinander wie möglich und werden ausgelost (S-03b). Sie produzieren 3. Zusammen gibt es 30 Schiffe je Spieler, mehr für den mit den schlechteren Nachbarn (20 bis 40, S-04b).
- Neutrale Sterne produzieren 1 bis 5 und haben das 2- bis 5-Fache davon als Besatzung. Sie bauen nichts.

## Ablauf einer Runde
1. Befehle aller Spieler, alle bezogen auf den Rundenanfang. Unmögliche entfallen.
2. Produktion.
3. Ankunft und Kampf.
4. Ausscheiden, Sieg, Sicht.

## Produktion
- *Schiffe bauen:* je Runde so viele Jäger wie die Produktion.
- *Ausbauen:* dauert so viele Runden, wie die Produktion beträgt, und erhöht sie um 1, höchstens auf 8. Unter 3 geht der Ausbau von selbst weiter, danach werden wieder Schiffe gebaut. Umschalten verwirft den Fortschritt.

## Flotten
- 150 Entfernung je Runde, mindestens eine Runde. Ziel darf jeder bekannte Stern sein. Unterwegs ist keine Umkehr möglich.

## Kampf
- Verstärkung kommt vor den Angreifern an. Flotten eines Spielers kämpfen gemeinsam.
- Mehrere Angreifer kämpfen nacheinander gegen den jeweiligen Besitzer, der stärkste zuerst; bei Gleichstand entscheidet das Los.
- Je Durchgang trifft jedes Schiff mit 30 %, der Verteidiger hat 1,5-mal so viele Schüsse (abgerundet). Beide schießen gleichzeitig, bis eine Seite weg ist. Ist niemand übrig, behält der Verteidiger den Stern (RB-22).
- Eroberung eines Spielersterns kostet 1 Produktion, neutrale Sterne verlieren nichts (PR-10, PR-11).

## Sicht
- Eigene Sterne sehen 250 weit: Besitzer und Produktion, nicht die Besatzung. Außer Sicht bleibt die Erinnerung.
- Wer an einem Kampf teilnimmt, kennt danach die Besatzung, bis der Stern den Besitzer wechselt.
- Fremde Flotten sieht man nicht. Radarpunkte kommen in Stufe 2.

## Ende
- Wer weder Sterne noch Flotten hat, scheidet aus.
- *Eroberung:* der letzte übrige Spieler. *Dominanz:* 60 % oder 75 % der Produktion der ganzen Karte.

## Bewusste Abweichungen vom Godot-Spiel
- Der letzte übrige Spieler gewinnt immer, auch bei Dominanz.
- Der Ausbau dauert immer genau so viele Runden wie die Produktion. In Godot können Rundungsfehler eine Runde kosten.
- Keine Kampfwellen ab 40 Schiffen und keine Jägermoral, siehe `NEUBAU-MECHANIKEN.md`.
- Bei gleich starken Angreifern entscheidet das Los.
