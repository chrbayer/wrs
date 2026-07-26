# FUT-48 — Statistik-Screen (Planung)

> Status: **abgenommen** (2026-07-26). Offene Punkte aus §10 sind entschieden und eingearbeitet.
> Umsetzung nach dem Stufenplan in §7; Stufe 1 in Arbeit. ToDo-Eintrag: **#30**.

## 1. Ausgangslage — was es heute gibt

| Datenquelle | Inhalt | Verfügbar für den Screen? |
|---|---|---|
| `GameLogger._per_turn` | pro Runde: Systeme, Jäger, Bomber, Batterien, Schildlinien, Stationen — **pro Spieler** | ❌ allwissend, SP-only, standardmäßig aus, schreibt erst am Spielende auf Platte |
| `system_memory[pid][sid]` | letzter gesehener Zustand fremder Sterne (`owner_id`, Jäger, Bomber, Batterien) | ✅ genau das, was der Spieler wissen darf |
| `_get_player_dominance(pid)` | eigene Machtquote gegenüber dem Durchschnitt aller aktiven Spieler | ✅ wird im MP schon vom Server geschickt (`state["dominance"]`) |
| `_relations[a][b]` (FUT-47) | Angriffe, eroberte Systeme, Verrat, Geschenke pro Spielerpaar | ✅ engine-getrackt, bereits perspektivierbar |
| Kampfberichte | Verluste beider Seiten pro Gefecht | ⚠️ vorhanden, aber **nirgends aufsummiert** |
| — | **Zeitreihe dessen, was der Spieler wusste** | ❌ **existiert nicht** |

Zwei Befunde daraus bestimmen den ganzen Entwurf:

1. **Der `GameLogger` ist als Quelle unbrauchbar.** Er sieht alles, auch was hinter dem Nebel
   liegt. Ihn im Spiel anzuzapfen wäre exakt derselbe Fehler wie ein FoW-Leck im
   `game_state_serializer` — nur ohne Netzwerk dazwischen. Er bleibt Analysewerkzeug.
2. **Es fehlt Historie, nicht Inhalt.** Der aktuelle Zustand ist vollständig da; was fehlt, ist
   „wie war es in Runde 12".

## 2. Die eine harte Randbedingung: Fog of War

Der Screen darf keinen neuen Informationskanal öffnen. Heute veröffentlicht das Spiel **genau eine**
allwissende Kennzahl: die eigene Dominanz (sie muss bekannt sein, sonst ist das Rebellionsrisiko
nicht abschätzbar). Alles andere über Gegner ist Erinnerung.

Drei mögliche Haltungen:

| | Beschreibung | Bewertung |
|---|---|---|
| **A — Wissensbasiert** | nur Erinnerung; Gegnerzeilen oft „?" | ehrlich, aber in FoW-Spielen wirkt der Screen defekt |
| **B — Öffentliche Rangliste** | Server veröffentlicht Systemzahl/Produktionsanteil für alle | klassisches 4X-Scoreboard, **verändert aber das Informationsspiel** |
| **C — Hybrid** ✅ | eigene Daten exakt + Historie; Gegner aus Erinnerung, mit „Stand Runde N"; dazu die ohnehin öffentliche Dominanz | kein neuer Kanal, trotzdem aussagekräftig |

**Entschieden: C, fest verdrahtet.** Variante B ist **gestrichen** — auch als abschaltbares Modul.
Begründung des Auftraggebers: eine Rangliste verrät zu viel. Damit entfällt die gesamte
Setup-/Lobby-Verdrahtung, und der Screen kann nie zur Informationsquelle über Gegner werden, die er
nicht ohnehin schon ist.

## 3. Historie — der eigentliche Neubau

**Vorschlag: die Historie entsteht rein clientseitig** aus den Zuständen, die der Client ohnehin
bekommt bzw. lokal hat. Konsequenzen:

- **Kein Protokoll-Bump**, keine Serverarbeit, kein `PROTOCOL_VERSION` (vgl. NET-13/14).
- Reconnect-Lücken bleiben **Lücken** — und das ist richtig so: wer drei Runden weg war, hat diese
  drei Runden nicht gesehen. Die Historie speichert Rundennummern und darf **nicht interpolieren**,
  sonst behauptet der Screen Wissen, das der Spieler nie hatte. Gleiches gilt für Runden, die eine
  KI nach `ai_permanent` gespielt hat.
- Speicherformat: `_stats_history[player_id] = Array[Dictionary]`, ein Eintrag pro Runde, additiv im
  Save (Muster CR-09: optionale Schlüssel, **kein** `SAVE_VERSION`-Bump). Die Ablage **pro Spieler**
  ist im Hotseat zwingend (§10.2), im MP hält jeder Client ohnehin nur seine eigene.

Pro Eintrag (alles aus Sicht `current_player`):

```
{ turn, own_systems, own_production, map_production_total,
  own_fighters_garrison, own_bombers_garrison, own_carriers,
  own_fighters_transit, own_bombers_transit,
  own_batteries, own_stations, own_shield_lines,
  dominance, losses_f, losses_b, kills_f, kills_b }
```

Geschrieben an derselben Stelle, an der die FoW-Erinnerung aktualisiert wird — dann ist garantiert,
dass Historie und Wissensstand nie auseinanderlaufen.

`losses_*` / `kills_*` müssen **neu aufsummiert** werden: die Zahlen stehen in den Kampfberichten,
werden aber heute nirgends akkumuliert.

## 4. Inhalt — was tatsächlich hilft

Nicht „alles, was man zählen kann", sondern die Zahlen, an denen im Spiel Entscheidungen hängen:

### 4.1 Siegfortschritt (wichtigste Kachel)
Bei `dom60`/`dom75` ist der Sieg **eine einzige Zahl**: eigener Produktionsanteil an der
Gesamtkarte. Fortschrittsbalken mit markierter Schwelle. Bei `conquest` stattdessen: verbleibende
Spieler. Bei aktivem Bündnis-Sieg zusätzlich der **kombinierte** Balken — mit dem Hinweis, dass er
nur bei intaktem Bündnis zählt (AL-23a-Ausnahme).

### 4.2 Machtverlauf
Kurve der eigenen Dominanz über die Runden, mit waagerechter Linie bei `REBELLION_DOMINANCE_FACTOR`
(1.3). Direkt handlungsrelevant: darüber drohen Aufstände. Die Formel existiert bereits
(`_get_player_dominance`), es fehlt nur das Gedächtnis.

### 4.3 Wirtschaft & Militär
Zwei Kurven: Produktionsrate und Flottenstärke (Garnison vs. unterwegs getrennt). Die Trennung
beantwortet die Frage „wie viel ist gerade gebunden und kann nicht verteidigen".

### 4.4 Verluste & Abschüsse
Kumuliert, und als Verhältnis. Interessanter als die Absolutzahlen: **Austauschrate** (eigene
Verluste je gegnerischem Verlust) — sie zeigt, ob die eigenen Angriffe sich rechnen.

### 4.5 Bekannte Gegner
Tabelle aus `system_memory`: Spieler, bekannte Systeme, letzte gesehene Stärke, **„Stand Runde N"**
je Eintrag. Veraltete Einträge sichtbar ausgegraut. Das macht den Nebel zum Feature statt zum
Loch — man sieht auf einen Blick, wo die eigene Aufklärung blind ist.

### 4.6 Diplomatie-Chronik
Zeitstrahl aus `_relations` (FUT-47) und den Bündnisdaten: Bündnis geschlossen/gekündigt/aufgelöst,
Angriffe, Eroberungen, Geschenke, Verrat — aus eigener Perspektive. Die Daten liegen bereits
vollständig vor; es ist reine Darstellung.

## 5. UI-Einbettung

- **Vollbild-Overlay** wie `HelpScreen`, mit Kapitelliste links (Verlauf / Wirtschaft / Militär /
  Gegner / Diplomatie) und Inhalt rechts — dasselbe Muster, das die Hilfe schon nutzt.
- **Öffnen** über einen Button in `TopBar/RightButtons` — Beschriftung und Position siehe §11.
- **Programmatisch aufgebaut** wie das Diplomatie-Panel, nicht in `main.tscn` — hält die Szene klein
  (Präzedenz: FUT-42 `raid_check`, FUT-38 Träger-Regler).
- **Read-only ⇒ unter der Wartesperre erlaubt** (#57): der Screen gehört zu Chat/Diplomatie/Auswahl,
  nicht zu den Order-Handlern. `_orders_locked()` fasst ihn nicht an.
- **Diagramme ohne Fremdbibliothek**: eigenes `Control` mit `_draw()`, Polylinien in Spielerfarbe.
  Zwei Diagrammtypen reichen (Linie, gestapelter Balken). Lücken in der Historie werden als
  **Unterbrechung** gezeichnet, nicht durchverbunden.
- **Lokalisiert** über `ui_strings.gd` (DE+EN) und touch-skaliert wie die übrigen Screens.

## 6. Endstand-Bildschirm — der billigste Zusatznutzen

Der Game-Over-Screen zeigt heute nur den Namen des Siegers. Sobald die Historie existiert, kann
derselbe Screen am Spielende **mit gelüftetem Nebel** gezeigt werden — dann ist die volle Sicht
legitim, weil das Spiel vorbei ist. Das ist der attraktivste Teil des Features und kostet fast
nichts extra.

## 7. Stufenplan

| Stufe | Inhalt | Risiko |
|---|---|---|
| **1** | Aktueller Stand ohne Historie: Siegfortschritt, eigene Wirtschaft/Flotte, bekannte Gegner | sehr gering, keine Persistenz |
| **2** | Historie + Kurven (Machtverlauf, Wirtschaft, Militär, Verluste) | Save-Serialisierung, Reconnect-Lücken |
| **3** | Endstand-Vollansicht (Spielende für alle, sofort für Ausgeschiedene) | Server-Ausnahme in `serialize_for_player()`, muss getestet werden |

Stufe 1 ist allein schon nützlich und lässt sich an einem Abend bauen. Stufe 2 ist der eigentliche
Aufwand.

## 8. Risiken und was sie entschärft

- **FoW-Leck** — die einzige ernste Gefahr. Entschärfung: der Screen liest **ausschließlich**
  `system_memory`, eigene Objekte und die bereits veröffentlichte Dominanz. Der `GameLogger` wird
  nicht angefasst. Ein Test kann das festnageln (siehe unten).
- **Historie behauptet zu viel** — Lücken nach Reconnect/KI-Übernahme. Entschärfung: Rundennummern
  speichern, Lücken zeichnen statt interpolieren.
- **Balance** — keine. Reine Anzeige; mit gestrichener Rangliste entsteht kein neuer
  Informationskanal, über den sich überhaupt etwas verschieben könnte.
- **KI** — unberührt.

## 9. Testbarkeit

Nach dem Muster von `_build_raid_report_text()` (#58): die **Datenaufbereitung** von der Darstellung
trennen (`_build_stats_snapshot()` / `_build_stats_rows()`), dann ist sie headless prüfbar und kann
als Schritt in `run_checks.sh`. Zwei Prüfungen lohnen sich besonders:

1. **Kein FoW-Leck:** Snapshot für einen Spieler bauen, dessen Gegner nie gesichtet wurde — es darf
   keine echte Stärke des Gegners auftauchen, nur „unbekannt". Mit Positivkontrolle (nach Sichtung
   erscheint der Stand *dieser* Runde).
2. **Lücken bleiben Lücken:** Historie mit fehlenden Runden füttern, prüfen dass die Ausgabe die
   Unterbrechung meldet statt durchzurechnen.
3. **Vollansicht nur für Ausgeschiedene:** ein eliminierter Spieler bekommt den ungefilterten
   Zustand, ein noch lebender im selben Spiel **nicht** — die Positivkontrolle ist hier die
   eigentliche Prüfung, sonst testet man nur, dass irgendetwas ankommt.

## 10. Entschieden

1. **Keine öffentliche Rangliste** — Haltung C fest verdrahtet, Variante B gestrichen (siehe §2).
2. **Hotseat: Historie pro Spieler getrennt** — `_stats_history` wird wie `system_memory` je
   `player_id` geführt, nicht global. Sonst sähe Spieler 2 die Kurve von Spieler 1; dieselbe Klasse
   Problem wie der Hotseat-Snapshot beim Menschenwechsel. Die Historie muss entsprechend in
   Snapshot/Restore einbezogen werden.
3. **Ausgeschiedene MP-Spieler sehen sofort die Vollansicht** — wer raus ist, kann niemandem mehr
   schaden, und der Rückblick ist der eigentliche Abschluss der Partie. Im Hotseat stellt sich die
   Frage nicht.
   ⚠️ Umsetzungshinweis: der Server muss dafür einem eliminierten Spieler einen **ungefilterten**
   Zustand schicken — eine bewusste Ausnahme in `serialize_for_player()`, die genau dort hingehört
   und getestet werden muss, sonst wird daraus versehentlich ein Leck für noch lebende Spieler.

## 11. Bedienung — der Button

Die Topbar hat eine gewachsene Sprache: **links ganze Wörter** für Aktionen am Spiel (`Orders`,
`Save`, `Build Station`, `End Turn`), **rechts einzelne Zeichen** für Screens (`C`, `D`, `?`, `X`).
Der Statistik-Screen gehört in die rechte Gruppe.

**Beschriftung: `S`** (Statistik / Statistics — in beiden Sprachen derselbe Buchstabe).
Ein `I` für „Info" wurde erwogen und verworfen: es ist das dünnste Zeichen im Satz (auf dem Handy
kaum sichtbar), und „Info" ist im Spiel bereits durch die Sternstatuszeile (`system_info_label`)
belegt. Mit dem `Save`-Button beißt sich `S` nicht — der steht als ganzes Wort links und ist im MP
ohnehin ausgeblendet.

**Reihenfolge: `S C D ? X`** — also *vor* dem `C`, nicht dazwischen. `C` und `D` gehören zusammen
(beides Panels über andere Spieler; `D` wird bei abgeschaltetem Diplomatie-Modul ausgeblendet), ein
Knopf dazwischen zerreißt das Paar. `X` bleibt rot und ganz außen.

Weiter:
- **Kein Ungelesen-Highlight.** Die `D`-Konvention (cyan bei ungesehenen Ereignissen, AL-51) hat hier
  keine Entsprechung — es gibt keinen Ungelesen-Zustand.
- **Touch:** ob die Topbar einen fünften Glyph-Button verträgt, ist am Gerät zu prüfen. Eng wird es
  dort eher durch die Wort-Buttons links als durch das zusätzliche Zeichen rechts.
