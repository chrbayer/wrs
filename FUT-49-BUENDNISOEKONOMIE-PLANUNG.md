# FUT-49 — Bündnisökonomie: Punktewertung, Laufzeit, Telemetrie als Währung (Planung)

> Status: **Entwurf** (2026-07-30), aus der Diskussion nach den #45/#95-Messungen. Nichts davon ist
> umgesetzt. **Die Grundentscheidungen sind gefallen (§7, 2026-07-30):** 3/1/0-Punktewertung,
> Bündnisse werden **Blöcke** (Beitritt mit Zustimmung aller Mitglieder), Punkte gelten schon
> innerhalb einer Partie als KI-Zielfunktion. **Alle Entscheidungen sind gefallen** (§7). Offen sind nur noch Kalibrierung (Schwellenskalierung nach
> Blockgröße, §7.1) und die Einbindung der Heuristik-KI (§7.7). Umsetzung **gestaffelt** nach §7.5. ToDo-Eintrag: **#96**.
>
> Zwei **unabhängige** Baustellen: die **Anreize** (§2–5, Punktewertung/Laufzeit/Telemetrie) und die
> **Wahrnehmung** der KI (§6, Verdichtung der Kartenlage). §6 ist die kleinere, billigere und
> risikoärmere und lohnt auch dann, wenn §2–5 nie kommt.
>
> Das Dokument beschreibt einen **Zuschnitt des Bündnis-Features**, nicht eine Erweiterung: die
> Basisleistung eines Pakts wird kleiner, seine Verhandelbarkeit größer.

## 1. Ausgangslage — warum das Feature heute keine Entscheidung ist

Gemessen in dieser Sitzung, über alle Konfigurationen hinweg (Archive
`docs/sim-runs/objective-ab-conquest-dom60`, `alliance-fix-effect-todo45`, plus die #95-Läufe):

| Beobachtung | Zahl |
|---|---|
| Bündnisse pro Spiel | **immer 2** — das strukturelle Maximum bei 4 Spielern |
| Zeitpunkt der Bildung | **immer bis Runde ~5,5** |
| abgelehnte Angebote (`cancel`) | **0** über alle Läufe |
| geteilte Siege, sobald Bündnisse halten | **4 von 4** (vorher 4 von 4 solo) |
| Angebote mit ausgehandelten Konditionen | 365 von 534 = **68 %** |

Daraus die drei Befunde, die den Entwurf tragen:

1. **Ein Bündnis kostet zum Zeitpunkt des Abschlusses nichts.** Der Preis ist „diesen einen Spieler
   nicht angreifen" — in Runde 5 gratis, weil man ihn ohnehin nicht angreifen wollte. Der Nutzen
   (sichere Grenze, geteilte Sicht) ist sofort da. Nutzen jetzt, Kosten vielleicht später und
   vielleicht nie. Eine Option, die ausnahmslos und sofort gezogen wird, ist keine Wahl.
2. **Der geteilte Sieg ist heute leichter als der einsame.** Er nutzt dieselbe Schwelle auf die
   *summierte* Produktion beider Partner. Bei 4 Spielern und Gleichstand (25 % je) braucht ein Paar
   für dom60 nur +5 pp pro Kopf, ein Alleingewinner +35 pp. Dass „solo zuerst geprüft" wird, ist
   dabei eine Formalität — das Paar erreicht seine Schwelle lange vorher. Die Rangfolge
   *solo > geteilt* steht im Prompt und in der Prüfreihenfolge, aber **nicht in den Anreizen**.
3. **Eine Koalition ist unmöglich.** Bei einem Pakt pro Spieler können sich drei nie gegen einen
   Ausreißer zusammentun — der Ausreißer holt einfach einen davon zu sich. Das Feature *schützt*
   den Spitzenreiter, obwohl Diplomatie laut BALANCE §15 das Korrektiv für schwache Startpositionen
   sein soll.

⚠ Alle Zahlen stammen aus **LLM-KI-Simulationen**. Die Heuristik-Diplomatie läuft in der Sim nicht mit
(`reference_heuristic_diplomacy_not_in_sim`), und über menschliches Spiel sagen sie nichts.

## 2. Die Idee: derselbe Ausgang ist für beide Seiten verschieden viel wert

Punktewertung nach Fußball-Muster — **Alleinsieg 3, geteilter Sieg 1, sonst 0**.

Der Kniff ist nicht, dass ein Remis weniger wert ist, sondern die daraus folgende **Asymmetrie ohne
Sonderregel**: für den Starken, der auf 3 spielt, ist ein geteilter Sieg ein Verlust von zwei Punkten;
für den Schwachen, der sonst bei null landet, ein Gewinn von einem. Ein Bündnis wird damit für den
Schwachen attraktiv und für den Starken teuer — allein weil beide unterschiedlich viel zu verlieren
haben. Das Korrektiv aus BALANCE §15 fällt als Nebenprodukt der Anreizstruktur an, statt eingebaut zu
werden.

**Folge für den Zeitpunkt:** ein Bündnis ist eine Wette auf Information, die man in Runde 5 nicht hat.
Wer früh bindet, verkauft Optionen zum Nulltarif. Richtig bepreist müsste die KI (und der Mensch) also
von selbst warten — das heutige „immer bis Runde 5,5" ist korrektes Verhalten in einem falsch
bepreisten System.

**Der Einwand des Schwachen und warum er nicht tödlich ist:** dass der Starke ihn am Ende verwerten
will, durchschaut er. Seine Alternative ist aber nicht „kein Bündnis", sondern oft **null Punkte** durch
Elimination. Der Pakt bleibt trotz absehbaren Verrats seine beste Wette. Damit hat *jede* Seite
Reue-Potenzial: der Starke riskiert, bei einem Punkt zu landen, wenn er den Absprung verpasst; der
Schwache, Nahrung zu sein.

## 3. Laufzeit als Verhandlungsachse

Bei reinem 3/1/0 wollen die Seiten **entgegengesetzte** Werte:

| | will | weil |
|---|---|---|
| **Starker** | kurze Laufzeit | lang genug, um die anderen zu räumen; kurz genug, um den Partner noch selbst zu erledigen |
| **Schwacher** | lange Laufzeit | lang genug, um den geteilten Sieg zu erreichen, bevor er verwertbar wird |

Eine Achse, auf der beide dasselbe wollen, ist keine Verhandlung. Diese ist eine. Und sie ist eine
**Zahl**, also für ein Sprachmodell greifbar — die 68 % konditionierten Angebote belegen, dass Terms
genutzt werden, wenn sie konkret angeboten sind.

**Belegt, dass das Modell so eine Entscheidung überhaupt trifft (#95-Lauf):** sobald „halten oder brechen"
mit einem **Anlass** gestellt wird, argumentiert es — *„Dominance at 1.57 makes solo win viable; terminating
alliance with p1 immediately after taking S0 maximizes payout."* Vier von sechs Kündigungen nannten die
eigene Dominanz. Ohne Anlass war es reiner Reflex (8 von 8 gebrochen bzw. 66 % der Züge bestätigt). Die
Wette dieses Abschnitts — ein Ablaufdatum stellt die Frage von selbst — steht damit nicht mehr nur auf
Analogie.

⚠ **Kalibrierungshinweis aus demselben Lauf:** die Lebensdauern waren **zweigipfelig** — gebrochen nach
2, 2, 2, 5, 5, 9 Runden, oder gar nicht (zwei Pakte über 50 und 36 Runden). Entweder der Pakt taugt nichts
und stirbt früh, oder er hält. Falls sich das bestätigt, sind **mittlere** ausgehandelte Laufzeiten
(„40 Runden") womöglich unnatürlich, und der interessante Verhandlungsbereich liegt kurz.

**Nebeneffekt, der eine offene Baustelle schließt:** eine verhandelte Laufzeit liefert einen
*natürlichen* Moment, an dem „halten oder brechen" gefragt wird — der Ablauf. Das Ereignis-Gate aus
**#95** existiert nur, weil es diesen Moment heute nicht gibt. Es ist damit eine **Zwischenlösung** und
sollte nicht weiter ausgebaut werden.

### 3.1 Braucht es mit Ablaufdatum noch eine Kündigung? Ja — aber sie bedeutet dann etwas anderes

**Ja, und zwar aus einem Grund: Verrat ist eine Frage des Zeitpunkts.** Wer auf den Ablauf warten muss,
kann den Moment nie ergreifen — und genau darum geht es in LM-45 („eine geteilte Position in einen
Alleinsieg verwandeln"). Der #95-Lauf zeigt, wann das Modell tatsächlich bricht: bei Dominanz 1,34 bis
1,92, also sobald der Alleinsieg in Reichweite kommt. Dieser Moment fällt nicht mit einem ausgehandelten
Ablaufdatum zusammen. Ein Entwurf ohne Kündigung zwingt dazu, die Gelegenheit verstreichen zu lassen —
dann ist der Pakt für seine Laufzeit **bedingungslos sicher**, und die einzige Risikogröße ist die Dauer.

**Was sich ändert, ist die Bedeutung.** Heute ist die Kündigung der *normale* Ausgang eines Bündnisses —
deshalb trägt sie kein Stigma und kostet nichts. Mit einem Ablaufdatum wird der normale Ausgang der
**Ablauf**, und die Kündigung wird per Definition der **Bruch**. Erst dadurch verdient sie einen Preis.

**Und der Preis ist bereits gebaut — er heißt `notice_rounds`.** Die Kündigungsfrist ist schon heute ein
**verhandelter Vertragsteil**: sie steht in den Terms, der Mensch stellt sie in der Diplomatie-UI über eine
SpinBox von 1 bis 50 ein, und während sie läuft, bindet sie **beide** Seiten (AL-23a). Das ist exakt der
richtige Bruchpreis: wer früh aussteigt, muss es **ankündigen**, und der Partner kann sich vorbereiten.
Nur zwei Dinge fehlen:

- **Es gibt kein Ablaufdatum**, gegen das sich die Frist abheben könnte — Pakte laufen unbefristet, also ist
  die Kündigung der einzige Ausgang und die Frist bloß eine Verzögerung.
- **Das LLM variiert sie nie**: `_apply_diplomacy_actions` sendet fest `5`. Ein verhandelbarer Term, den
  eine Seite nie benutzt, ist kein Verhandlungsgegenstand.

**Damit ergeben sich zwei Vertragszahlen mit klarer Bedeutung:**

| Zahl | Bedeutung | Starker will | Schwacher will |
|---|---|---|---|
| **Laufzeit** | wann endet der Pakt von selbst | kurz | lang |
| **Kündigungsfrist** | was kostet es, ihn *früher* zu beenden | kurz | lang |

Beide sind gegenläufig bepreist, beide sind Zahlen, und die zweite existiert bereits vollständig
(Datenmodell, UI, AL-23a-Bindung, Test `run_checks.sh notice`).

**Nebenbei fällt „unkündbar" gratis heraus.** Eine sehr lange Frist ist praktisch Unkündbarkeit — die
vorhandene Spanne 1–50 deckt „billiger Ausstieg" bis „faktisch bindend" bereits ab. Das ist genau das,
was ein schwacher Partner wirklich will und was den Starken am meisten kostet: nicht die Dauer an sich,
sondern der Verlust der Option, den Moment zu ergreifen. **Kein neuer Mechanismus nötig — nur ein
Ablaufdatum, gegen das die Frist Bedeutung bekommt, und eine KI, die sie variiert.**

⚠ Offen: ob **zwei** Timer (Ablauf und Frist) nebeneinander verständlich sind oder ob das eine Zahl zu viel
ist. Die Alternative wäre, den Bruch sofort wirksam zu machen und anders zu bepreisen (Schiffe, fortlaufende
Telemetrie an den Betrogenen) — dann verliert man aber die schon vorhandene, getestete Mechanik.

## 4. Telemetrie als Währung — und der Zuschnitt, den sie erzwingt

Vorgeschlagene Form: *„Ich bin mit 40 Runden einverstanden, aber du gewährst mir vollständige
Telemetrie."*

Warum das mehr ist als eine zweite Verhandlungsmasse: **Information ist die einzige Ressource, die ein
Schwacher wirklich besitzen kann.** Flotten und Produktion hat er nicht — aber vielleicht sitzt er an
einer Grenze, die der Starke nicht einsehen kann, oder hat eine Ecke erkundet, die dem anderen fehlt.
Er bekommt endlich etwas zu verkaufen, das seinen Preis wert ist.

**Der Haken — das Basis-Bündnis muss dünner werden.** Geteilte Sicht ist heute im Pakt *gratis*
enthalten (die Sensorreichweite des Verbündeten kommt automatisch dazu, AL-53). Das Design verschenkt
also genau das Wertvollste umsonst. Telemetrie kann nur Währung sein, wenn das Basis-Bündnis auf
**Nichtangriff** reduziert wird und Sicht zur ausdrücklich verhandelten Zugabe wird. Damit wird sie auch
**einseitig** gewährbar — heute ist Sicht immer gegenseitig und deshalb nie ein Zugeständnis.

**Information ist eine andere Währung als Schiffe:** geschenkte Schiffe kann man zurückerobern,
gewährte Information nicht. Wer Telemetrie gegeben hat und dann verraten wird, bleibt dauerhaft
entblößt — der Verräter weiß, wo die Lücken sind, auch nach dem Pakt. Das löst nebenbei ein Problem, das
sonst offen bleibt: **Verrat kostet heute nichts, weil kein Dritter ihn bestraft.** Mit Telemetrie in den
Terms muss das Opfer das Risiko *vorher einpreisen* — die Strafe steckt in der eigenen Verwundbarkeit
statt in einer Reputation, für die es bei 4 Spielern und 2 Pakten oft kein Publikum gibt.

Daraus folgt die Preisrelation: **Telemetrie ist teurer als Schiffe und sollte entsprechend mehr Laufzeit
erkaufen.** „40 Runden gegen vollständige Telemetrie" hat die richtige Größenordnung.

Denkbare Abstufungen statt eines Alles-oder-nichts: (a) eigene Systeme sichtbar, (b) zusätzlich
Flottenbewegungen, (c) alles, was der Partner sieht. ⚠ Offen ist, ob die feinsten Stufen für einen
**Menschen** die interessantesten und für die **KI** die nutzlosesten sind — für ein Sprachmodell ist
Stufe (c) vor allem ein größerer Prompt, für einen Menschen möglicherweise Überflutung.

## 5. Die Spannung, die das Design treffen muss

**Gemeinsamer Sieg und Verrat ziehen gegeneinander.** Ist der geteilte Sieg leicht, verrät niemand —
rational. Ist er unmöglich, verrät jeder — erzwungen. Interessant ist nur ein schmales Band: erreichbar,
aber deutlich schlechter, sodass Halten ein echtes Opfer und Brechen ein echter Gewinn ist. Ob dieses
Band breit genug ist, um es zu treffen, ist **unbekannt** — und mit der Punktewertung wird es zum
erstenmal überhaupt einstellbar (über den Punktabstand, nicht über die Siegschwelle).

Belegt ist, wie scharf die Kippe heute ist: **ein Prompt-Detail hat den Ausgang von 4/4 solo auf
4/4 geteilt umgeworfen** (#95). Das ist kein KI-Befund, das ist ein Anreiz-Befund.

**Präziser, aus dem dritten Arm desselben Laufs:** nicht das *Halten* eines Bündnisses löst den geteilten
Sieg aus, sondern das Halten **bis ins Endspiel**. Mit dem Ereignis-Gate überlebten zwei Pakte 50 bzw.
36 Runden — und alle vier Spiele endeten trotzdem **solo**, weil genug Pakte spät genug brachen. Der
geteilte Sieg feuert also genau dann, wenn ein Pakt bis zur Entscheidung trägt. Das ist das schmale Band
aus dem Absatz darüber, und es ist damit gezeigt statt behauptet.

## 6. Was die KI dafür zusätzlich braucht: Verdichtung, nicht mehr Daten

Unabhängig von den Anreizen fehlt der KI die Grundlage, Bündnispartner *auszuwählen*. Man verbündet sich
gegen den, der **steigt** und gegen den, der **Raum hat** — nicht gegen den, der gerade groß ist.

### 6.1 Die Geometrie steckt schon im Prompt, in der unbrauchbarsten Form

Jedes bekannte System steht als `@(x,y)` im `world_state`, dazu eine Zeile
`MAP (your known area): x 120..880, y 60..540`. Die KI hat die Geometrie also vollständig — als
**Zahlentabelle, die sie im Kopf plotten müsste**. Ein Mensch rechnet nicht mit Koordinaten, er sieht ein
Bild.

Was fehlt, ist deshalb **keine neue Information, sondern eine Reduktion** — und weil es reine Umformung
bereits vorhandener, schon nebelgefilterter Daten ist, gibt es dabei **kein FoW-Risiko**.

### 6.2 Die eine echte Lücke: die Universumsgrenzen

`MAP (your known area)` ist die Ausdehnung dessen, was der Spieler *sieht*, also seine Nachbarschaft.
Daraus ist prinzipiell nicht ableitbar, ob man in einer Ecke oder in der Mitte sitzt.

Der **Mensch weiß es**: `_draw_universe_border()` zeichnet `UniverseGenerator.generation_bounds()` als
gestrichelte Linie, **bedingungslos ab Runde 1 und unabhängig vom Nebel**. Der KI wird dieser Rahmen nie
mitgeteilt.

Das ist die schärfste und billigste Lücke: die Grenzen enthalten kein Spielergeheimnis (sie folgen nur aus
der Kartengröße) und sind menschlich sichtbar. Mit ihnen fällt „ich sitze in der Südwest-Ecke" von selbst
heraus — ohne sie ist es unausdrückbar.

### 6.3 Was ehrlich ableitbar ist — und was nicht

Harte Randbedingung: ein **unerkundeter Stern ist wirklich unsichtbar** (`StarSystem.hide_system()` setzt
`visible = false`). „Dort liegt eine Lücke voller Neutraler" ist damit **nicht** sagbar, solange sie nicht
erkundet ist. Legitim sind dagegen, alles aus eigenen Systemen + `system_memory` + Universumsrand:

| Größe | Formulierung | warum ehrlich |
|---|---|---|
| **Eigene Lage** | Ecke / Rand / Mitte | Schwerpunkt der eigenen Systeme gegen `generation_bounds()` |
| **Richtung der Dunkelheit** | „du hast nichts im Nordosten gesehen" | Aussage über die **eigene Unwissenheit**, nicht über den Inhalt |
| **Wachstumsraum** | „von 6 bekannten unbesetzten Sternen liegen 4 näher an dir, 2 näher an p3" | nur **bekannte** Neutrale, Nähe zu bekanntem Gebiet |
| **Anmarschwege / Engstellen** | „2 Zugänge (S12, S19) — S12 trägt beide" | eigene Grenzsysteme |
| **Grenzbreite pro Rivale** | „entlang 2 Systemen, von Norden" statt „grenzt an" | bekannte Nachbarschaft |
| **Alter der Information** | „p1 seit Runde 14 nicht gesehen, damals weit im Osten" | eigenes Gedächtnis; fehlt heute ganz |

Für „der stärkste Gegner hat noch viel Platz nach Osten" gibt es eine Formulierung, die nicht behauptet,
was man nicht weiß: **„zwischen p3s bekannten Systemen und dem östlichen Rand hast du nichts gesehen."**
Wahr, eine Aussage über die eigene Erkundung, und sie sagt „er *könnte* Raum haben", ohne es zu wissen.
Ein Mensch liest exakt das von der Karte ab. Ebenso gilt für Stärke: ableitbar ist nur „der stärkste, den
du **sehen** kannst".

Skizze, sechs Zeilen, keine Koordinaten:

```
== YOUR SITUATION ON THE MAP ==
You sit in the SOUTH-WEST corner of the universe; 3 of your 7 systems are frontier, facing north and east.
Of the universe you have seen the south-west quarter; you have seen NOTHING in the north-east.
Unclaimed systems you know: 6 — 4 nearest to you, 2 nearest to p3.
Approaches into your space: 2 (via S12 and S19) — S12 carries both.
p3 borders you along 2 systems, from the north; between p3 and the eastern edge you have seen nothing.
p1 not seen since turn 14, then far to the east.
```

### 6.4 Zwei Prinzipien, die wichtiger sind als die Auswahl der Kennzahlen

**Beschreiben, nicht schließen.** Der Block liefert abgeleitete *Fakten*, aber kein Urteil wie „p3 ist
deine größte Bedrohung". Ein Urteil verlagert die Entscheidung in die Engine und nimmt genau die Wahl weg,
die §2–4 erst erzeugen sollen. Bei `upgrade-worth` ist diese Grenze bewusst überschritten und es hat
funktioniert — aber die **Bedrohungsrangfolge ist die Entscheidung selbst**, nicht ihre Vorbereitung.

**Stabilität schlägt Präzision.** Das mentale Bild eines Menschen wackelt nicht von Runde zu Runde. Ändert
der Block seine Formulierung, weil ein Neutraler den Besitzer gewechselt hat, liest das Modell Veränderung,
wo keine ist. Also alles in **Stufen** (Ecke/Rand/Mitte, „nichts im Nordosten", „2 Zugänge") und mit
**Hysterese**, sodass ein Label erst kippt, wenn der Wert die Grenze deutlich überschreitet. Keine
Feinheit: der erste, verworfene Sticky-Ansatz bei den Schilden sprang in zehn Runden über sechs Paare und
ist genau daran gescheitert.

### 6.5 Der Präzedenzfall — und was mitzumessen ist

**FUT-40 D ist dieselbe Bewegung.** Schilde waren für das Modell unerreichbar, obwohl alle Daten im Prompt
standen: **0 Angebote auf 443 Entscheidungen**. Der Hebel war keine neue Information, sondern die Kosten
**am Paar** statt im Regelwerk — danach 69 Angebote, fünf Begründungen zitierten die Kosten. Die
Verdichtung war der Hebel.

Deshalb ist gleich mitzumessen, ob die **Koordinaten danach schaden**: eine Zahlentabelle verleitet zu
Arithmetik, die das Modell schlecht beherrscht. A/B „Block + Koordinaten" gegen „nur Block", mit der
vorhandenen Harness (`tools/run_objective_ab.py`-Muster) direkt fahrbar.

⚠ **Vermutung, die den Aufwand rechtfertigt:** selbst mit perfekter Punktewertung würde die KI ihre Partner
schlecht wählen, weil sie Bedrohung nicht ranken kann. Anreiz (§2–4) und Information (§6) sind zwei
**unabhängige** Baustellen — und die Information ist die kleinere, billigere und risikoärmere.

## 7. Entscheidungen (2026-07-30)

| # | Frage | Entscheidung |
|---|---|---|
| E1 | Sieg oder Platzierung? | **3/1/0** — Alleinsieg 3, geteilter Sieg 1, sonst 0. **Tiebreaker: seltener ausgelöscht worden** (§7.2) |
| E2 | Telemetrie | **Eine geordnete, verhandelbare Stufe 0–4, einseitig gewährt** (§7.6) |
| E3 | Bleibt der Deckel von einem Pakt pro Spieler? | **Nein.** Man soll sich einem bestehenden Bündnis **anschließen** können — alle bisherigen Mitglieder müssen zustimmen. Aus Paaren werden **Blöcke** |
| E4 | Punktewertung schon innerhalb einer Partie als KI-Zielfunktion? | **Ja, definitiv** — sie soll den Anreiz erzeugen, unabhängig von einer späteren Tabelle |
| — | `affirm` behalten? (#95) | **offen halten, Tendenz behalten** — bei der Neuimplementierung der Bündnismechanik neu bewerten |

### 7.1 E3 ist die folgenreichste — aus Paaren werden Blöcke

Der Beitritt mit Zustimmung aller Mitglieder ändert das Feature grundlegend, und zwar an drei Stellen, die
in §1–§5 als Probleme benannt sind:

1. **Koalitionen werden möglich.** Der Einwand aus §1.3 — drei können sich nie gegen einen Ausreißer
   zusammentun, weil der Ausreißer einfach einen davon zu sich holt — fällt weg.
2. **Verrat bekommt endlich ein Publikum.** In §4 steht, dass Verrat heute nichts kostet, weil bei
   4 Spielern und 2 Pakten oft kein Dritter mehr da ist, der ihn bestrafen könnte. In einem Block **sieht
   ein Dritter** den Bruch. Reputation wird wirksam, ohne dass man sie mechanisch erzwingen muss.
3. **Verrat wird überhaupt erst messbar.** Bei einem Pakt je Spieler entstehen ~2 Bündnisse pro Partie,
   also ~2 Verratsgelegenheiten — und das ist die bindende Grenze, nicht die Spiellänge: ein Lauf mit
   100 statt 40 Runden brachte **11 statt 10** `terminate`-Ereignisse. Solange das so bleibt, ist die
   ganze Verrats-Dimension statistisch unsichtbar (ToDo #13/#15 hängen genau daran).
4. **Die Punktewertung verdünnt sich mit der Blockgröße von selbst.** Teilen drei den Sieg, ist er für
   jeden weiter 1 Punkt gegen 3 für den Alleingang. Je größer der Block, desto schlechter das Geschäft —
   **die Rangfolge solo > geteilt verstärkt sich automatisch**, ohne Zusatzregel. Das ist das genaue
   Gegenteil von heute (§1.2), wo ein Paar seine Schwelle *leichter* erreicht als ein Einzelner.

⚠ **Neues Risiko:** ein Dreierblock in einer Viererpartie ist 3 gegen 1 und könnte das Spiel sofort
beenden. Die Siegschwelle muss also mit der Blockgröße **wachsen**, sonst ersetzt der Block den Alleingang
statt ihn zu ergänzen. Das ist die erste Stellschraube, die vor allen anderen kalibriert werden muss — und sie hängt mit §7.8
zusammen: Sieg und Rebellion müssen dieselbe Antwort darauf geben, ob ein Block eine Einheit ist.

### 7.2 Tiebreaker: seltener ausgelöscht zu werden (E1, geklärt 2026-07-30)

Bei Punktgleichstand in der Tabelle steht der Spieler vorn, der **seltener ausgelöscht** wurde. Der
Tiebreaker belohnt also **Zähigkeit, nicht Aggression** — und das ist die konsistente Wahl, denn nach
`FUT-43` ist reine Aggression in diesem Spiel strukturell tot (Verteidigung dominiert, „Rush" funktioniert
nur als disziplinierte Eroberung). Ein Tiebreaker auf erzielte Abschüsse hätte auf einen Spielstil gezeigt,
den die Balance nicht trägt.

Drei Wirkungen, die zum übrigen Entwurf passen:

1. **Er schließt das Loch von reinem 3/1/0.** Ohne ihn hat ein abgeschlagener Spieler gar nichts mehr zu
   spielen — Zweiter und in Runde 12 Eliminierter sind gleich viel wert, nämlich nichts. Mit ihm bleibt
   „nicht ausgelöscht werden" ein Ziel, ohne dass die Partie zur Rangoptimierung wird.
2. **Er macht defensive Bündnisse des Schwachen rational** — auch dann, wenn der geteilte Sieg außer
   Reichweite ist. Zusammen mit E3 (Blöcke) heißt das: einem Block beitreten lohnt sich für den Schwachen
   selbst ohne Siegaussicht, weil es sein Überleben und damit seinen Tiebreaker schützt. Das stärkt die
   Comeback-Funktion aus BALANCE §15 ein zweites Mal.
3. **Er ist absichtlich ein schwacher Anreiz.** Als Tiebreaker greift er nur bei Punktgleichstand. Das ist
   gewollt: er soll das Loch füllen, nicht die Zielfunktion verdrängen.

⚠ **Zu beobachtender Nebeneffekt:** „nicht sterben" kann zu passivem Verschanzen verleiten — der
aussichtslose Spieler igelt sich in einer Ecke ein, statt einen verzweifelten Angriff zu wagen, und das
Endspiel wird zäh. Beim Fußball ist das „auf ein Remis spielen". Weil es nur ein Tiebreaker ist, sollte der
Zug schwach bleiben; falls er sich im Playtest doch aufdrängt, ist das der erste Punkt zum Nachjustieren.

**Voraussetzung:** „seltener ausgelöscht" ist eine Statistik **über mehrere Partien** und braucht damit die
Tabelle aus ToDo **#97** (Anmeldung/Authentifizierung). Innerhalb einer einzelnen Partie ist es binär und
als Tiebreaker wirkungslos — für die KI-Zielfunktion nach E4 zählt daher zunächst nur 3/1/0.

### 7.3 E4 hat einen konkreten Ort

Die KI erfährt ihre Siegbedingung heute über die **OBJECTIVE-Zeile** (AL-70) — „win by DOMINANCE, control
≥ X %". Mit Punktewertung wird daraus eine andere Anweisung: *maximiere die erwarteten Punkte*, also 3
gegen 1 gegen 0 abwägen. Die Maschinerie dafür existiert (AL-70 sagt der KI die echte Bedingung, AL-69/
LM-45 regeln schon das Abwägen solo/geteilt/Patt). Es ist eine Prompt- und eine Heuristik-Änderung, kein
neues Subsystem — und mit §6 (Wahrnehmung) zusammen die billigste Hälfte des ganzen Dokuments.

⚠ Belegt ist, wie empfindlich der Ausgang auf solche Zeilen reagiert: **eine Prompt-Änderung hat 4/4 solo
in 4/4 geteilt gekippt** (#95). Eine Zielfunktion nach Punkten ist deshalb nichts, was man nebenbei
einbaut — sie braucht einen eigenen Messlauf.

### 7.4 Voraussetzung außerhalb dieses Dokuments

Eine echte Rangliste braucht Spieler-Anmeldung und Authentifizierung (ToDo **#97**, „Zurückgestellt").
Für die KI wirkt die Punktewertung nach E4 schon vorher.

### 7.5 Empfehlung zur Reihenfolge

Die Entscheidungen berühren jetzt Punktewertung, Laufzeit, Telemetrie, Blockgröße und Schwellenskalierung
— fünf interagierende Parameter. Diese Sitzung hat gezeigt, wie scharf einzelne Details kippen (0 → 100 %
geteilte Siege durch *eine* Prompt-Zeile; Bündnis-Lebensdauer 8 → 1 Runde durch *einen* Options-Filter).
**Nicht alles auf einmal, sondern gestaffelt mit je einer Messung dazwischen** — sonst ist am Ende nicht
mehr zuzuordnen, welcher Parameter welche Wirkung hatte. Vorschlag für die Reihenfolge:

1. **§6 Wahrnehmung** (Universumsgrenzen + Lage-Block) — unabhängig von allem anderen, kein Balance-Risiko.
2. **Punktewertung 3/1/0 als KI-Zielfunktion** (E4) — verändert Verhalten, aber keine Regeln.
3. **Blöcke statt Paare** (E3) mit skalierender Siegschwelle **und blockweiter Rebellion** (§7.8) — die
   eigentliche Regeländerung. Beide Hälften gehören in denselben Schritt: sähe der Sieg den Block und die
   Bremse nicht, wäre der Block ein dominanter Zug.
4. **Laufzeit** als verhandelter Term (§3).
5. **Telemetrie** als Term (§4) samt Verdünnung des Basis-Bündnisses.

### 7.6 Telemetrie: EINE geordnete Stufe, verhandelbar (E2, entschieden 2026-07-30)

**Entschieden:** live-gegen-Schnappschuss wird **verhandelbar**, aber **nicht als eigene Achse** — Stufe und
Modus fallen zu **einer geordneten Zahl** zusammen, monoton in Wert und Preis:

| Stufe | Bedeutung | Abbildung auf Vorhandenes |
|---|---|---|
| 0 | keine — Basis-Bündnis, nur Nichtangriff | — |
| 1 | Schnappschuss, grob: was ich jetzt sehe, ungenau | normale Sichtbarkeit in `update_system_memory_for_player` |
| 2 | Schnappschuss, exakt: plus genaue Werte | innerer Patrouillenkorridor (`PATROL_DETAIL_RATIO`) |
| 3 | live, exakt: laufende Einsicht für die Pakt-Dauer | eigene/verbündete Systeme |
| (4) | live **plus mein Gedächtnis über Dritte** | `system_memory` des Partners — noch offen, siehe unten |

**Warum eine Stufe und nicht zwei Achsen.** Verhandelbar lohnt nur, was **entgegengesetzte** Präferenzen
hat — das trifft auf live/Schnappschuss zu (der Gebende will Schnappschuss, der Nehmende live). Aber Stufe
und Modus beantworten **dieselbe** Frage: *wie viel Preisgabe*. „Live, aber grob" und „Schnappschuss, aber
exakt" sind wertmäßig ungefähr gleich — zwei Achsen, die in dasselbe Skalar zusammenfallen, erzeugen keinen
Verhandlungsraum, nur Kombinatorik. Laufzeit × Preisgabe sind dagegen wirklich verschieden: **Zeit** gegen
**Exposition**.

Drei praktische Folgen: es bleibt **eine Zahl gegen eine Zahl** (Stufe gegen Laufzeit), also ein echter
Handel; in GBNF ist es eine **Enum** statt eines Flag-Produkts, und ein Modell bewertet „Stufe 3 kostet mehr
als Stufe 2" deutlich leichter als eine Flag-Kombination; und die UI braucht einen Schieber, nicht drei
Häkchen.

⚠ **Reihenfolge:** erst messen, ob **eine** neue verhandelte Achse (Laufzeit, §7.5 Stufe 4) vernünftig
bespielt wird, dann die Telemetrie dazu. Diese Sitzung hat zweimal gezeigt, dass das Modell eine Möglichkeit
ausübt, *weil* sie angeboten ist (8 von 8 Bündnisse gebrochen, als `terminate` die einzige Option war; dann
506 Bestätigungen, als `affirm` dazukam). Bei mehreren Term-Slots gleichzeitig entstehen barocke Deals, die
niemand mehr zuordnen kann.

**Die vier Restfragen sind entschieden (2026-07-30):**

| | Frage | Entscheidung |
|---|---|---|
| E2-i | einseitig oder gegenseitig? | **Einseitig** — zwei getrennte Stufen (meine an dich, deine an mich). „Ich gewähre, du nicht" ist die eigentliche Konzession; symmetrisch wäre es eine Selbstverständlichkeit und verschenkte den Hebel |
| E2-ii | Stufe 4 (Gedächtnis über Dritte)? | **Ja** — die Stufe existiert. Größter Wertsprung, größte Preisgabe, und für den Schwachen das beste Verkaufsargument, weil sie nichts mit seiner Größe zu tun hat |
| E2-iii | was bleibt nach dem Pakt? | **Der letzte Stand bleibt.** Live-Zugang endet, das empfangene Wissen bleibt im `system_memory` des Empfängers stehen. Ausdrücklich gewollt — das ist, was Telemetrie Zähne gibt (§4) |
| E2-iv | Basis-Bündnis ohne geteilte Sicht? | **Ja.** Der Pakt allein ist Nichtangriff, sonst nichts. Sicht wird ausschließlich über die Stufe gekauft |

Damit ist Stufe 0 wirklich leer, und die Stufen 1–4 sind die einzige Quelle von Sicht zwischen Partnern.

### 7.7 Was E2-iv zurücknimmt — und wen es trifft

E2-iv ist die erste Stelle, an der FUT-49 **ausgeliefertes Verhalten zurücknimmt** statt zu ergänzen:

- **AL-53** (geteilte Sicht, einschließlich der Sensorreichweite des Verbündeten) entfällt für das
  Basis-Bündnis. Requirement, Code (`_get_vision_ally_ids`, die Scan-Quellen in
  `update_system_memory_for_player`) und der Prüfschritt **`run_checks.sh blip`** hängen daran — der testet
  genau diese geteilte Sicht. Requirement und Test ziehen also mit um, statt einfach rot zu werden.
- Aus Spielersicht ist es eine **Verschlechterung** („mein Bündnis gab mir früher Sicht"). Bewusst
  akzeptiert, weil die Währung sonst nicht existiert.

⚠ **Wen es zusätzlich trifft, und das ist noch nicht gelöst: die Heuristik-KI.** Nach **AI-70** lehnt sie
*jedes* Angebot mit einer Zahlung in irgendeiner Richtung ab, weil sie die Lieferlogistik nicht beherrscht —
ein KI-Bündnis ist immer zahlungsfrei. Mit E2-iv verliert sie die geteilte Sicht **und kann sie nicht
zurückkaufen**, weil sie Terms grundsätzlich ablehnt. Ihre Bündnisse werden also strikt schlechter als heute,
ohne Kompensation. Drei Wege, keiner davon entschieden:

1. Der Heuristik eine **minimale Term-Bewertung** beibringen (mindestens: Telemetrie-Stufe akzeptieren,
   Schiffe weiterhin ablehnen) — Telemetrie hat keine Lieferlogistik, ist also der einfachste Term für sie.
2. Für heuristische Spieler eine **Standard-Stufe** ohne Verhandlung setzen (etwa Stufe 1 gegenseitig).
3. Diplomatie wird bewusst **LLM-only** — dann ist die Heuristik von der ganzen Bündnisökonomie ausgenommen
   und braucht eine eigene Begründung im Ruleset.

Weg 1 ist der sauberste, weil Telemetrie ohne Logistik auskommt und AI-70s Begründung damit gar nicht greift.

### 7.8 Rebellion muss den Block sehen — sonst ist die Bremse ausgehebelt

**Befund im heutigen Code:** der Aufstands-Check rechnet **rein individuell**. `_get_player_dominance` und
der eigentliche Auslöser bilden je Spieler einen Machtwert (Systeme × `REBELLION_DOMINANCE_WEIGHT_SYSTEMS`,
Kampfkraft × …_COMBAT, Produktion × …_PRODUCTION), teilen ihn durch den Durchschnitt **aller aktiven
Spieler** und lösen ab `REBELLION_DOMINANCE_FACTOR` (1,3) aus. **`alliances` kommt darin nicht vor** — kein
einziges Mal.

**Das ist schon heute eine Lücke, nicht erst mit Blöcken.** Die Rebellion ist die Hauptbremse gegen
Überdehnung, und sie sieht Bündnisse nicht: zwei Verbündete bei je 1,29 halten zusammen weit mehr Macht,
als ein Einzelner je halten könnte, ohne dass ein Stern aufbegehrt. **Ein Bündnis ist damit ein Werkzeug
zur Aufstandsvermeidung.**

**Der Nenner macht es aktiv falsch, nicht nur blind.** Geteilt wird durch den Durchschnitt der **aktiven**
Spieler — also fließt die Macht des Verbündeten sehr wohl ein, nur mit dem verkehrten Vorzeichen:

- Ein **großer Partner hebt den Durchschnitt** und **senkt damit meine Dominanz**. Wer sich einem Riesen
  anschließt, ist heute *sicherer* vor Aufständen. Das ist exakt das Gegenteil des Anreizes, den §2 und
  §7.8 wollen.
- Räumt ein Block Dritte weg, sinkt deren Zahl, der Durchschnitt steigt — und die Dominanz der
  Blockmitglieder **sinkt rechnerisch**, während ihre reale Machtkonzentration gerade zunimmt.

Es stimmt deshalb nicht, dass Aufstände „nur die Einzeldominanz" zählen: sie zählen eine Größe, in die
fremde Macht über den Nenner eingeht — nur eben so, dass ein Bündnis doppelt entlastet (die Blockmacht wird
nicht summiert **und** der Partner drückt die eigene Quote).

Mit E3 (Blöcke, §7.1) würde daraus ein dominanter Zug: drei Mitglieder bei je 1,29 kontrollieren praktisch
die Karte bei null Aufstandsdruck. Die Bremse wäre gegen genau die Struktur wirkungslos, die dieses
Dokument einführt.

**Vorschlag: der Block zählt — Schwelle und Risiko getrennt.**

- Die **Schwelle** wird gegen die **Blockmacht** geprüft (Summe der Mitglieder).
- Das **Aufstandsrisiko je Mitglied** wird nach seinem **Anteil am Block** gewichtet.

Damit trägt der Riese die Hauptlast, der Zwerg spürt es, wird aber nicht zerrissen. Das löst den einzigen
ernsthaften Einwand gegen „Block zählt" — dass ein kleiner Partner Aufstände für fremde Größe bekäme.

**Was dabei als Anreiz herausfällt, ist genau der gewünschte:** wer sich einem Riesen anschließt, bekommt
Aufstände. Die Überlegung „ein schwacher Spieler wird sich kaum mit einem starken verbünden" ist bisher
reine Voraussicht; hiermit wird sie eine **spürbare Rechnung**. Das Bündnis mit dem Führenden wird teuer,
das unter Schwachen bleibt billig — dieselbe Korrektur, die §2 über die Punkte erzeugt, hier ein zweites
Mal über die Mechanik.

⚠ **Es ist dieselbe Frage wie die Schwellenskalierung in §7.1:** sieht das Spiel einen Block als *eine*
Einheit oder als Mitglieder? **Sieg und Rebellion müssen darauf dieselbe Antwort geben**, sonst entsteht
ein Widerspruch — ein Block zählt für den Sieg als Einheit, für die Bremse aber nicht. Genau dieser
Widerspruch besteht heute schon in kleiner Form: der geteilte Sieg summiert die Produktion beider Partner,
die Rebellion nicht.

**Dass der Hebel greift, ist belegt:** im #95-Lauf nennen **vier von sechs Kündigungen** die eigene Dominanz
als Grund (1,92 / 1,77 / 1,57 / 1,34). Dominanz ist für die KI ein nachweislich wirksamer
Entscheidungstreiber — was die Frage, ob sie den Block sieht oder nur den Einzelnen, umso folgenreicher
macht.

### 7.9 Zwei Befunde, die für den ganzen Entwurf gelten

**⚠ Jeder neue Term-Slot wird reflexhaft gefüllt.** In dieser Sitzung **zweimal** gemessen: als `terminate`
die einzige legale Aktion eines Verbündeten war, brach das Modell 8 von 8 Pakten (Median-Lebensdauer
1 Runde) mit Begründungen, die das Bündnis nicht einmal erwähnten; als `affirm` danebentrat, bestätigte es
auf **66 %** aller Züge. Beides ist dasselbe Muster: *eine Möglichkeit wird ausgeübt, weil sie angeboten
wird* — bekannt aus FUT-40 (upgrade, Schilde).

Dieser Entwurf fügt **drei neue Slots** hinzu: Laufzeit, Telemetrie-Stufe, Richtung. Zusammen mit den
vorhandenen Schiffs-Termen sind das fünf. Konsequenzen, die nicht verhandelbar sind:

- **Gestaffelt einführen** (§7.5), je eine Messung dazwischen — sonst ist nicht zuzuordnen, welcher Slot
  welches Verhalten erzeugt.
- **Jeder Slot braucht eine Ruhestellung, die strukturell erreichbar ist** — nicht nur eine Bitte im Prompt.
  Beim Bündnis leistet das das Ereignis-Gate; bei Termen wäre das Gegenstück, sie nur dort anzubieten, wo
  sie sinnvoll sind, statt in jedem Angebot.
- **Die Prüfung ist die Begründung, nicht die Häufigkeit.** Ein Term, der benutzt wird, ohne im `reason`
  vorzukommen, ist Reflex; taucht er dort auf, ist er Entscheidung. Genau dieser Unterschied hat den
  #95-Befund getragen.

**Entwarnung: haltende Bündnisse verlängern die Partien nicht.** Naheliegende Sorge, weil zwei Spieler, die
sich nicht angreifen dürfen, das Spiel bremsen könnten. Über die drei Arme gemessen sind die mittleren
Spiellängen praktisch gleich — **49,8 / 51,5 / 50,0** Runden, obwohl die Bündnis-Lebensdauer zwischen
Median 1 und „hält bis zum Schluss" schwankte. (Auf einem einzelnen Seed sah es anders aus — s42 ging von
T46 auf T72 —, über vier Seeds trägt es nicht. Ein weiterer Fall, in dem n=1 in die Irre führt.)

## 8. Umsetzungsplan

Fünf Stufen, jede für sich lauffähig, jede mit einem Test, der ohne die Änderung fehlschlägt. **Nach jeder
Stufe wird committet**, `run_checks.sh` muss grün bleiben (Ausnahme: der bekannte `exit`-Schritt, ToDo #94).
Reihenfolge nach Risiko: erst was nichts an den Regeln ändert, zuletzt was die Verhandlung umbaut.

> ⚠ Die Staffelung ist kein Formalismus. Diese Sitzung hat zweimal erlebt, dass **eine** Änderung den
> Spielausgang komplett kippt (4/4 solo → 4/4 geteilt; Bündnisdauer 8 → 1 Runde). Wer zwei Stufen bündelt,
> kann die Wirkung nicht mehr zuordnen.

### Stufe 1 — Wahrnehmung: die Lage auf der Karte (§6)

Kein Regel-, kein Balance-Eingriff: die KI bekommt verdichtet, was schon im Prompt steht, plus die
Universumsgrenzen, die der Mensch seit Runde 1 sieht. Lohnt sich auch dann, wenn nichts weiter kommt.

| # | Inhalt | Test |
|---|---|---|
| 1a | Universumsgrenzen in den Prompt; **eigene Lage** (Ecke/Rand/Mitte) | Sterne in eine Ecke gelegt → Block sagt „corner"; in die Mitte → „centre" |
| 1b | **Richtung der Dunkelheit** — welche Himmelsrichtung nichts Bekanntes enthält | bekannte Systeme nur westlich → „nothing seen in the EAST" |
| 1c | **Wachstumsraum**: bekannte Neutrale, wem am nächsten | 3 Neutrale näher an mir, 1 näher an p1 → „3 nearest to you, 1 to p1" |
| 1d | **Anmarschwege** und Grenzbreite je Rivale | ein Grenzsystem trägt beide Zugänge → wird als Engstelle benannt |
| 1e | **Alter der Information** je Rivale („seit Runde 14 nicht gesehen") | erinnertes System behält sein `seen_turn` |
| **1f** | **Richtungsmarke AM SYSTEM** — ohne sie bleibt der Block für die Zielwahl wirkungslos (s. u.) | eine Option in der Nordhälfte traegt `N`; ein System an der Grenze zu p1 traegt `faces p1` |

⚠ **1f ist der Teil, der den Block erst wirksam macht.** Uebersicht und Optionen sprechen heute
verschiedene Sprachen: der Block sagt „du sitzt in der Suedwest-Ecke, p1 grenzt von Norden an“, die
Optionen sagen `S12 @(340,520) F8 estDef 6`. Um „S12 angreifen“ mit „p1 drueckt von Norden“ zu verbinden,
muesste das Modell die Koordinate **selbst** gegen die Universumsgrenzen rechnen — genau die Arbeit, die
der Block abnehmen soll. Damit informiert er die **Haltung** (Stufe 1: angreifen/verteidigen/expandieren),
aber nicht die **Zielwahl** (Stufe 2), weil die konkreten Optionen keine Richtungsmarke tragen.

Der Fix ist derselbe wie bei FUT-40 D, wo die Schildkosten erst wirkten, als sie **am Paar** standen statt
im Regelwerk: die Richtung gehoert **an das System**. Drei Marken bieten sich an — der Sektor (dieselben
Stufen wie im Block), wessen Grenze es zugewandt ist, und ob dahinter Unerkundetes liegt. Die letzte ist
selbst ein Entscheidungsgrund: ein System am Rand des Unbekannten ist mehr wert, als seine Produktion
vermuten laesst.

**Abnahme:** ein LLM-Lauf über die vier Standard-Seeds, gegen `alliance-reflex-todo95/affirm-gate` als
Baseline (gleiche Seeds, gleiche Rotationen, dazwischen genau die Wahrnehmung).

⚠ **Ein anderer Spielverlauf ist KEIN Fehlschlag, sondern der Zweck.** Zwei Dinge sind hier zu trennen:
eine **Balance**-Änderung (die Regeln bevorzugen etwas anderes) findet nicht statt — es wurde keine
Mechanik angefasst; eine **Fähigkeits**-Änderung (die KI entscheidet besser) ist genau das Ziel, und
bessere Entscheidungen verschieben Verläufe. „Keine Regeländerung, also kein anderer Ausgang" ist ein
Fehlschluss.

Damit die drei Größen:

| | erwartet | Bedeutung |
|---|---|---|
| **Begründungen zitieren die Lage** | ja, und zwar bei der **Zielwahl**, nicht nur als vage Himmelsrichtung | der eigentliche Prüfpunkt (Kriterium wie FUT-40 D) |
| **Verläufe/Ausgänge verschieben sich** | möglich, ausdrücklich in Ordnung | die Änderung ist **symmetrisch** — alle vier Spieler bekommen den Block, also gibt es keine gerichtete Erwartung, wer gewinnt |
| **Verschlechterung** | nein — das wäre das Warnsignal | mehr verworfene Orders, mehr Fallbacks, spürbar längere Antwortzeiten durch den größeren Prompt |

⚠ **Was der Lauf NICHT kann:** eine Fähigkeitsverbesserung am Ausgang belegen. Bei vier Spielen dominiert
die Startposition (§1, `perm24-…-seed7`); Siegverschiebungen sind bei diesem n weder Beleg noch Gegenbeleg.
Beobachtbar sind der **Mechanismus** (Begründungen) und die **Abwesenheit von Verschlechterung**
(Ausschussquote, Fallbacks, Latenz).

Zusätzlich das A/B aus §6.5: schaden die Koordinaten jetzt, wo es die Verdichtung gibt?

### Stufe 1g — die Lage AN DIE OPTION, doppelt genutzt (aus der Abnahme, 30.07.)

**Befund der Abnahme** (`docs/sim-runs/perception-stage1-todo99`): der grobe Block wird gelesen
(Raumsprache 12 % → 20 %), die **Marken am System nicht** — 0 Zitate über 392 Entscheidungen. Keine
Verschlechterung, und der Block kostet nur 126 Zeichen.

**Die Erklärung ist strukturell.** Der Prompt sagt ausdrücklich *„every option below is ALREADY scored for
you … trust them and pick"*: entschieden wird aus den **Optionslisten**. Die Marken hängen in der
**Bestandsliste**. Eine Angriffsoption trägt heute `S12[p2 d340 t3 prod4 estDef9 CAN-TAKE regrows+4]` —
Entfernung, Zeit, Produktion, Stärke, **keine Lage**. Exakt FUT-40 D vor dem Fix.

**Dieselbe Rechnung, zwei Verbraucher:**

| | Marke an | Inhalt |
|---|---|---|
| **militärisch** | Angriffs-, Expansions-, Reinforce-Option | Sektor; wessen Grenze sie berührt; ob sie Unerkundetes aufschließt |
| **diplomatisch** | Partner-Option | wie breit er angrenzt; **wie viele unbesetzte Sterne näher an ihm liegen als an mir** |

Die diplomatische Hälfte ist der Punkt, an dem §6 endlich greift: eine Bündniswahl braucht **wer wächst**,
nicht wer *ist* groß — und die Wachstumsraum-Zahl aus 1c beantwortet das, sobald sie am Partner steht statt
in der Übersicht.

**Der grobe Block bleibt.** Er trägt die **Haltung** (Runden-Stufe 1), die Per-Option-Marke die
**Zielwahl** (Runden-Stufe 2). Damit stützt die Wahrnehmung dieselbe Zweiteilung, die #17 verteidigt hat.

⚠ **Zwei Risiken.** Der Token-Preis skaliert anders: eine Marke pro Option multipliziert sich mit der
Kandidatenzahl, während der Block einmalig 126 Zeichen kostet. Und nach §7.9 wird jede angebotene Größe
ausgeübt, *weil* sie angeboten wird — ein „opens the dark east" an jeder zweiten Option könnte das Modell
Ränder jagen lassen statt Produktion. Prüfkriterium unverändert: Nennung in der **Begründung**, und keine
Verschlechterung.

### Stufe 2 — Punktewertung 3/1/0 als KI-Zielfunktion (E4)

Verändert Verhalten, aber keine Regeln: die OBJECTIVE-Zeile (AL-70) sagt statt „erreiche X %" künftig,
was ein Alleinsieg (3), ein geteilter Sieg (1) und eine Niederlage (0) wert sind, und dass solo klar
vorzuziehen ist.

- Test: die Zeile erscheint mit den richtigen Werten je Siegbedingung und bei allied victory an/aus.
- **Messung Pflicht:** vier Seeds gegen das Archiv `alliance-reflex-todo95/affirm-gate`. Erwartet:
  weniger geteilte Siege, mehr späte Kündigungen. ⚠ Genau hier hat eine Prompt-Zeile schon einmal 4/4
  gekippt — ohne Messlauf nicht committen.

### Stufe 3 — Blöcke statt Paare, mit skalierender Schwelle **und** blockweiter Rebellion (E3, §7.1, §7.8)

Die eigentliche Regeländerung, und beide Hälften gehören zusammen: sähe der Sieg den Block und die Bremse
nicht, wäre der Block ein dominanter Zug.

| # | Inhalt | Test |
|---|---|---|
| 3a | Beitritt zu bestehendem Pakt, Zustimmung **aller** Mitglieder | zwei Mitglieder, einer stimmt nicht zu → kein Beitritt |
| 3b | Siegschwelle **wächst mit der Blockgröße** | Dreierblock erreicht die Zweier-Schwelle → gewinnt **nicht** |
| 3c | Rebellion: Schwelle gegen Blockmacht, Risiko je Mitglied nach Anteil | Zwerg im Riesenblock bekommt Aufstandsdruck, aber weniger als der Riese |
| 3d | Statistik-Kapitel zeigt Blöcke > 2 korrekt (SC-28a) | Dreierblock erscheint mit korrektem Anteil |

**Messung Pflicht** (Balance): slot-rotiert, vier Seeds. Kalibriert wird 3b, bis ein Dreierblock nicht
automatisch gewinnt.

### Stufe 4 — Laufzeit als verhandelter Term (§3, §3.1)

- 4a: Pakte bekommen ein **Ablaufdatum**; Ablauf ist der normale Ausgang, Kündigung wird der Bruch.
- 4b: die **KI variiert `notice_rounds`** statt fest `5` zu senden (Term existiert samt UI und AL-23a).
- 4c: beide Zahlen in Prompt, GBNF und Parser — über `diplomacy_id_sets`, wie bei allem anderen.
- Test: ein abgelaufener Pakt endet ohne Kündigung; ein früher Bruch bindet noch `notice_rounds` Runden.
- **Messung:** kommen ausgehandelte Werte vor, oder sendet das Modell immer denselben? Prüfkriterium nach
  §7.9 ist die **Begründung**, nicht die Häufigkeit.
- Danach: das Ereignis-Gate aus #95 auf Notwendigkeit prüfen — der Ablauf liefert den Entscheidungsmoment,
  den es künstlich herstellt.

### Stufe 5 — Telemetrie als einseitige Stufe 0–4 (§4, §7.6)

- 5a: Basis-Bündnis **verliert AL-53** (geteilte Sicht) — Requirement und `run_checks.sh blip` ziehen mit um.
- 5b: Stufe 0–4 je Richtung, abgebildet auf die vorhandenen Intel-Qualitäten.
- 5c: empfangenes Wissen bleibt nach dem Pakt stehen (§7.6 E2-iii).
- 5d: Heuristik-KI — Weg 1 aus §7.7 (Telemetrie-Term akzeptieren, Schiffe weiter ablehnen).
- Test: Stufe 0 gibt keine Sicht; Stufe 3 gibt laufende; nach Paktende bleibt der letzte Stand, aber
  nichts Neues kommt hinzu.

### Was vor Stufe 1 nicht gebaut wird

Die Rangliste über Partien (ToDo #97, braucht Anmeldung/Authentifizierung) und der Tiebreaker „seltener
ausgelöscht" (§7.2), der ohne sie wirkungslos ist.

## 9. Was dieses Dokument nicht weiß

- **Wie sich Bündnisse im menschlichen Spiel anfühlen.** Alle Belege sind LLM-Simulationen. Es ist
  möglich, dass ein Pakt für einen Menschen gerade deshalb spannend ist, weil er dauerhaft und schwer
  ist, und dass die gemessenen Reflexe ein Modellproblem sind und kein Designproblem.
- **Ob „dünneres Basis-Bündnis" eine Verbesserung oder eine Verflachung ist.** Der Zuschnitt nimmt dem
  Pakt seinen Automatik-Nutzen. Das schärft die Verhandlung — es könnte das Feature aber auch so teuer
  machen, dass es niemand mehr nutzt. Ein Playtest, keine Simulation, entscheidet das.
- **Ob die Heuristik-KI mitkommt.** Sie lehnt heute jedes Angebot mit Zahlung ab (AI-70), weil sie die
  Lieferlogistik nicht beherrscht. Verhandelte Laufzeit und Telemetrie wären neue Term-Typen, die sie
  ebenfalls bewerten müsste — sonst wird Diplomatie ein LLM-only-Feature.
