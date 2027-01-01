# Kampagne „Die stillen Sterne“

Sieben Missionen mit den Standardregeln, allein gegen Computer. Zu finden auf der Startseite unter „Missionen“, Reiter „Kampagnen“. Code: `app/lib/session/campaign.dart` (Karten, Ziele, Fristen), `app/lib/screens/campaign_screen.dart` (Seite), `app/lib/screens/mission_scenery.dart` (Bilder und Sternkarte). Texte: `ms…` in den `.arb`-Dateien.

## Grundsätze

- Jede Mission hat ein Ziel und zwei Zusatzziele. Jede außer „Haltet Brigg“ hat eine Frist.
- Die nächste Mission öffnet sich, sobald die vorige geschafft ist, gleich auf welcher Stufe.
- Jede Mission hat ihre eigene Aufstellung, es wird nichts mitgenommen. Die Karten sind fest, nur der Zufall im Kampf wechselt.
- Gibt es den Gegner nicht mehr, ist das Ziel immer erreicht.
- Zusatzziele zählen nur, wenn die Mission geschafft ist. Sie bleiben erhalten und lassen sich nacheinander sammeln.
- Texte sind kurz und nüchtern, vor und nach jeder Mission. Alles ist erfunden.

## Missionen

| Nr. | Name | Ziel | Was neu ist |
|---|---|---|---|
| 1 | Kein Signal | Tarn und Esk zurückholen | Nebel: die beiden erscheinen grau, bis man nachsieht |
| 2 | Haltet Brigg | Brigg halten | Batterien und Nachschub |
| 3 | Hinter der Leere | Holm erobern | lange Flüge, müde Jäger |
| 4 | Leere Speicher | Produktion erreichen | Aufstände |
| 5 | Die weiße Lampe | Korvath aus drei Sternen vertreiben | Bündnis mit Oriel |
| 6 | Der Ring von Skarn | Skarn erobern | viele Batterien, Bomber |
| 7 | Nachtfall | Korvath besiegen | alles zusammen, verbündet von Anfang an |

## Stufen

`Hardness` ändert nur die Schiffe, mit denen Korvath beginnt, und die Zeit. Beim Halten ist es umgekehrt: schwer heißt länger.

| Stufe | Schiffe von Korvath | Frist |
|---|---|---|
| Leicht | 75 % | 130 % |
| Normal | 100 % | 100 % |
| Schwer | 125 % | 80 % |

## Ablage

`mission.<Mission>.<Stufe>` heißt auf dieser Stufe geschafft, `mission.<Mission>.<Nummer>` ist ein Zusatzziel. Die Namen und die Reihenfolge der Zusatzziele nie ändern. Je Mission gibt es einen Spielstand (`mission-<Mission>`), er steht nicht in der Liste der Spiele.

## Messen

`(cd app && flutter test tool/missions_test.dart)` spielt jede Mission auf jeder Stufe mit einfachen Spielweisen (`app/test/mission_player.dart`) und zeigt, wie oft sie geschafft wird. `app/test/campaign_test.dart` prüft, dass jede Mission zu schaffen ist und Abwarten auf Normal und Schwer nie reicht. Nach Änderungen an Regeln, Computergegner oder Karten neu messen.
