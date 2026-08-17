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
beenden. Der Entwurf begegnet dem **nicht mit einer Regel, sondern mit dem Preis** (entschieden 2026-07-31):
die Siegbedingung bleibt „kombinierte Produktion über der Schwelle", **ohne** Skalierung nach Blockgröße und
**ohne** Mindestbeitrag je Mitglied. Was den Dreierblock unattraktiv macht, ist Punkt 4 oben — jedes
Mitglied bekommt **einen** Punkt statt drei, und je größer der Block, desto schlechter das Geschäft für
jeden, der auch allein gewinnen könnte. Dazu kommt die Zustimmungspflicht aller Mitglieder beim Beitritt
(3a): wer führt, muss dem Beitritt eines Dritten aktiv zustimmen und verwässert damit seinen eigenen Sieg.

Der **Mitläufer ist dabei ausdrücklich erlaubt**. Wer 3 % hält und einen Riesen zum gemeinsamen Sieg
überredet, bekommt denselben Punkt wie der, der die Arbeit gemacht hat. Das ist kein Fehler, sondern der
Motor: **der Anreiz lebt von der Ungerechtigkeit** — genau weil das Teilen ärgerlich ist, wird der
Alleingang attraktiv. Und unfair ist es in keinem Sinn, der zu beheben wäre: beide haben dem Pakt
zugestimmt, für den Schwachen ist es ein Verhandlungserfolg, der ihm sonst gar keine Punkte gebracht hätte.

Ein früher Entwurf hatte hier einen **Boden je Mitglied** (jedes Mitglied muss seinen fairen Anteil
erreichen). Er ist verworfen, aus zwei Gründen: er hätte genau die Ungerechtigkeit weggeräumt, die den
Alleingang attraktiv macht, und er hätte einen ohnehin seltenen Ausgang weiter verknappt — geteilte Siege
kommen in **1 von 4** Spielen vor (`docs/sim-runs/scoring-complete-lm96`), und was selten eintritt, kann
man nicht abwägen.

Die Kopplung zu §7.8 bleibt: Sieg und Rebellion müssen dieselbe Antwort darauf geben, ob ein Block eine
Einheit ist. Der Sieg summiert den Block (V-07), die Rebellion misst ihn ebenfalls (V-08) — das schließt
das Schlupfloch, das ein Bündnis heute zum Aufstandsvermeidungswerkzeug macht.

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
4. **Laufzeit** als verhandelter Term (§3). — ✅ umgesetzt und gemessen (Stufe 4, AL-94/95/96/97/98).
4b. **Gegenangebote überhaupt möglich machen** (ToDo #178) — **nachträglich eingeschoben, 2026-08-17.**
   Die Engine kann Nachverhandeln vollständig (ein Angebot an ein Paar mit offener Verhandlung ist ein
   Update, ein geändertes löscht die Zustimmungen), aber **beide KI-Zweige haben es abgeschaltet**:
   gemessen **2,3 %** Updates bei der Heuristik (585 von 24 982) und 3,5 % am gemischten Tisch. Ursache
   sind die Sperren aus #143/#144 gegen ein Ping-Pong unter simultaner Auflösung — nötig, aber zu grob.
   ⚠ **Das gehört vor 5**, und zwar aus §7.6s eigener Begründung: die Telemetrie-Stufe wird damit
   gerechtfertigt, es bleibe „eine Zahl gegen eine Zahl, also ein **echter Handel**". Ein Handel braucht
   einen Rückweg. Ohne Gegenangebot sind es zwei Felder, die eine Seite ausfüllt und die andere nur
   annehmen oder ablehnen kann — und §7.5s Staffelungsregel wäre mit einer zweiten Achse beantwortet,
   bevor die erste verhandelbar ist.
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

### 7.10 Der Block ist eine Clique — Aufnahme, Austritt, Ausschluss (geklärt 2026-08-01)

Die erste Umsetzung von 3a hatte **eine** Verhandlung zwischen den beiden Unterzeichnern; die übrigen
Mitglieder durften nur zustimmen. Das ist verworfen, und zwar wegen eines Semantikfehlers, nicht wegen
der Bedienung: dabei entsteht eine Bindung zwischen A und C, der **niemand zugestimmt hat** und die
niemand ausgestalten konnte. Nachgemessen an der gebauten Fassung:

```
Block von A:               [0, 1, 2]
gewinnt A gemeinsam mit C?  true          ← V-07 summiert beide
_are_allied(A, C):          false         ← Nichtangriff gilt NICHT
_get_ally_ids(A):           [1]           ← keine geteilte Sicht, keine Garnison
```

A und C sind ein Block für Sieg und Aufstand, dürfen einander aber **angreifen**. Genau die
Inkonsistenz, die §7.8 für Sieg und Rebellion beseitigt hat — nur eine Ebene weiter. Und ausnutzbar:
beitreten, den geteilten Sieg mitnehmen, das Mitglied schlagen, mit dem man keinen Pakt hat.

**Der Block ist deshalb eine Clique: jeder hat mit jedem einen Pakt.**

#### Was daraus folgt

| | Regel |
|---|---|
| **Aufnahme** | Ein Antrag eröffnet **N unabhängige bilaterale Verhandlungen** — der Bewerber mit jedem Mitglied. Jedes Paar verhandelt seine eigenen Bedingungen. Erst wenn **alle** zugestimmt haben, entstehen alle Pakte **gleichzeitig**. Eine Absage tötet die ganze Gruppe, eine Verfallsfrist gilt für alle. |
| **Reihung** | Ein Block führt **immer nur einen Aufnahmeantrag zugleich**: wer sich zuerst bewirbt, verhandelt zuerst; der nächste darf erst danach. Verworfen wurde die Alternative, parallele Gruppen bei jeder Blockänderung neu zu synchronisieren — zu kompliziert, und die Reihung erledigt zusätzlich die Obergrenzenprüfung (AL-01b kann nicht mehr durch zwei je für sich zulässige Gruppen gemeinsam gerissen werden). Für zwei **bündnislose** Spieler bleibt alles wie bisher; die Reihung gilt erst ab Blockgröße 2. |
| **Getrennte Bedingungen** | Zweiseitig ist, was nur zwei betrifft: Schiffszahlungen und — künftig, siehe §7.11 — die gegenseitige Sichtbarkeit. |
| **Gemeinsame Bedingungen** | Die **Kündigungsfrist** gehört dem Block. Beim Beitritt **übernimmt der Neue sie unverändert**. Sonst könnte ein Dritter seinen Beitritt davon abhängig machen, dass sie sinkt — und hätte damit A's Schutz gegen B verkürzt, den A nie zur Verhandlung gestellt hat. Der Bewerber kennt die Frist vorher und kann ablehnen; das ist informierte Zustimmung. |
| **Änderung** | Die gemeinsame Frist ist **nachgelagert** änderbar, als eigene Handlung: ein Vorschlag geht ans **Plenum** und gilt, wenn alle zugestimmt haben. ⚠ Das ist die einzige Stelle mit einem **echten N-seitigen** Objekt — bei der Aufnahme sind es N Zweierverhandlungen, hier ist es EIN Vorschlag mit N Zustimmungen. Ohne diese Handlung bliebe die wichtigste Verhandlungsachse (Stufe 4) für immer auf dem eingefroren, was das Gründungspaar zufällig vereinbart hat. |
| **Austritt** | Einseitig, ohne Zustimmung. Betrifft **immer den ganzen Block**: alle eigenen Pakte enden, die übrigen Mitglieder bleiben unter sich verbündet. Die Frist läuft. |
| **Ausschluss** | Einstimmig unter den **Übrigen**. Die Frist läuft **zwingend** — ohne sie wäre der Ausschluss ein Freifahrtschein für den Erstschlag: einstimmig rauswerfen und im selben Zug angreifen. |
| **Sicht beim Ausschluss** | AL-23b sinngemäß: der **ausschließende Block** verliert den Betroffenen sofort aus den Augen, der Betroffene behält den Block bis zur Auflösung. Wer den Zeitpunkt wählt, zahlt — und das macht den Ausschluss teuer, was er sein soll. |
| **Aufnahme während einer Frist** | **Gesperrt**, solange ein Mitglied in einer Kündigungsfrist steht. Spiegelt AL-23a. Die Alternative — aufnehmen, den Austretenden nicht mitstimmen lassen — hätte dem Neuen für die Restrunden ein **nicht verhandeltes** Bündnis mit dem Austretenden aufgezwungen. |
| **Einstimmigkeit** | Gilt, solange das Bündnis besteht: für Aufnahme, Ausschluss und Änderung. Nur der eigene Austritt braucht niemanden. |

#### Zwei erfreuliche Nebenwirkungen

1. **Die Kettenfrage entfällt.** Weil eine Kündigung nie einen einzelnen Pakt trifft, kann aus der Clique
   nie eine Kette werden. Damit ist `_are_allied` (paarweise) automatisch dasselbe wie blockweit, und
   Sieg, Aufstand und Nichtangriff geben dieselbe Antwort — **durch Konstruktion**, nicht durch eine
   Sonderregel. `_bloc_members` bleibt trotzdem nötig: es ist der Weg von den paarweisen Sätzen zur Clique.
2. **Das MP-Protokoll wird schlanker.** ⚠ **Korrektur zur ersten Fassung dieses Absatzes:** ich hatte
   geschrieben, der Client könne fortan alles selbst ausrechnen, auch die zulässigen Partner. Das ist
   **falsch**. Er kennt seine eigenen Pakte, also seinen Block — aber die Obergrenze AL-01b braucht
   `|Block(a) ∪ Block(b)|`, und den Block des *anderen* sieht er nicht, weil die personalisierte Form
   `player_a`/`player_b` weglässt (#56). `alliance_candidates` **bleibt** deshalb. Weg fallen nur die
   Zustimmungsfelder `i_am_signatory`, `approvers_total` und `approvers_pending`; an ihre Stelle treten
   die beiden Gruppenzähler `group_total` und `group_settled` (v8).

#### Wo die gemeinsame Frist wohnt

**In jedem Pakt repliziert**, nicht in einem Blocksatz. Eine Plenumsänderung schreibt alle gleichzeitig.
Damit bleiben Speicherformat, MP-Protokoll und der AL-71-Filter unangetastet — genau der Grund, aus dem
der Block überhaupt abgeleitet statt gespeichert wird (V-07).

### 7.12 Der Block braucht einen eigenen Chatkanal (geklärt 2026-08-01)

Bei einem Zweierpakt reichte 1:1. Mit dem Block wird ein eigener Kanal **zwingend**, aus zwei Gründen —
der erste steht schon in §7.1:

1. **Verrat braucht ein Publikum.** §7.1 setzt darauf, dass „ein Dritter den Bruch **sieht**" und
   Reputation dadurch wirksam wird, ohne sie mechanisch erzwingen zu müssen. Dieser Dritte kann heute
   nichts sehen außer dem mechanischen Ereignis: der Chat kennt nur `recipient_id = -1` (global) oder eine
   Spieler-ID (1:1), **keine Gruppe**. Die Kraft, auf die der Entwurf baut, hat also keinen Ort.
2. **Einstimmigkeit ohne gemeinsamen Raum ist unbedienbar.** Wer einen Ausschluss will, müsste jedes
   Mitglied einzeln überzeugen. Und die Plenumsänderung ist wörtlich ein Plenumsakt: ohne Kanal kann man
   den Vorschlag stellen, aber nicht **begründen** — eine Abstimmung statt einer Verhandlung.

Für die LLM-Seite kommt hinzu, dass sie sonst N−1 fast gleichlautende 1:1-Nachrichten absetzen müsste.
Auf einem Single-Slot-Server ist das teuer und verunreinigt die Logs mit Dubletten.

#### Entscheidungen

- **Kein Rückblick für Neue.** Wer aufgenommen wird, sieht den bisherigen Verlauf **nicht** — die letzten
  Nachrichten waren mit einiger Wahrscheinlichkeit *über ihn*. Wer geht, behält Gesehenes, bekommt aber
  nichts Neues mehr.
- **Wer kündigt oder ausgeschlossen wird, verlässt den Raum sofort** — in beide Richtungen, unabhängig
  davon, wer den Zeitpunkt gewählt hat. ⚠ Die Analogie zu AL-23b ist hier bewusst **nicht** gezogen: Sicht
  kann einseitig sein, ein Chatraum nicht. „Du hörst uns, wir dich nicht" wäre kein Raum, sondern eine
  Wanze. Die Sichtasymmetrie bleibt als eigene Mechanik davon unberührt.
- **AL-71 gilt sinngemäß:** nur aktuelle Mitglieder empfangen, und der Kanal darf in Statistik und Log
  nicht an Außenstehende durchschlagen.
- **`speak` bekommt ein Ziel** (an alle / an einen / an den Block). ⚠ **Korrektur:** ich hatte hier eine
  GBNF-Änderung und damit das Unterstrich-Risiko angekündigt. Es trat **nicht** ein — das ausgelieferte
  `int ::= "-"? ( "0" | [1-9] [0-9]* )` lässt negative Zahlen längst zu, also genügte `"to": -3` plus
  eine Zeile Prompt-Text. Die Grammatik blieb unangetastet.

#### Einordnung

**Kein Blocker für 3′a** — die Gruppenaufnahme funktioniert mechanisch auch ohne. Aber **zwingend vor
Ausschluss und Plenumsänderung**, die ohne den Kanal zwar implementierbar, aber nicht spielbar wären.
Deshalb als 3′e vor beide gezogen.

### 7.13 Was vorgerechnet werden darf — filtern statt ranken (2026-08-01)

Aus drei gescheiterten Anläufen (#108, wahrscheinlich #110) und der Frage, was ein LLM hier überhaupt
beiträgt, ist ein Prinzip geworden, das für jede künftige Prompt-Arbeit gilt.

**Der Prompt sagt dem Modell ausdrücklich, dass es NICHT abwägen soll:**

> *„BE DECISIVE: every option below is ALREADY scored for you (distance, travel turns, estDef, CAN-TAKE,
> revolt risk, regrowth). Do NOT recompute or re-derive these numbers — trust them and pick."*

Damit war #108 zum Scheitern verurteilt: es legte **Rohzahlen** an die Bündnisoption, aus denen sich das
Modell ein Urteil hätte herleiten sollen — genau die Tätigkeit, die zwei Absätze weiter oben untersagt
wird. Zum Vergleich ist `estDef` ein Eingabewert, **`CAN-TAKE` aber ein Urteil**: vorberechnet, binär,
nur zu lesen. Deshalb funktioniert die Angriffsseite.

**Die Grenze verläuft nicht zwischen „Zahl" und „Text", sondern zwischen Filtern und Ranken:**

| | |
|---|---|
| **Ein Urteil filtert** | entfernt, was objektiv falsch ist (`CAN-TAKE`, „Falle: kein Wachstumsraum mehr"). Die Entscheidung bleibt stehen. |
| **Ein Score rankt** | drückt eine Präferenz aus. Damit ist die Entscheidung getroffen, und das Modell ist Dekoration. |

⚠ **Daraus folgt die Zulässigkeitsregel: vorrechnen darf man nur, was eine eindeutige Antwort hat.**
Sobald eine Rechnung eine Vorliebe ausdrückt, hat sie die Persona ersetzt — und die Persona ist der
Grund, warum hier überhaupt ein Modell steht.

Was nach dem Filtern übrig bleiben soll, sind Optionen, die sich nicht in „besser/schlechter" sortieren
lassen, sondern in **Arten**: der ruhige Pakt, der den Rücken freihält; der aggressive mit dem Fernen,
der den Führenden in die Zange nimmt; oder gar keiner. Zwischen diesen dreien gibt es keine objektiv
richtige Antwort — und **genau dort sollen Warlord und Merchant auseinanderlaufen**.

### 7.14 Die richtige Messung ist Persona-Divergenz, nicht die Zitatquote

⚠ Selbstkorrektur. Drei Läufe lang wurde gemessen, ob das Modell die neuen Angaben **erwähnt**. Das ist
nicht die Frage. Die Frage ist:

> **Wählen verschiedene Personas in derselben Lage verschiedene Partner?**

Wenn ja, ist die Information angekommen und die Persönlichkeit wirkt — unabhängig davon, was in den
Begründungen steht. Wenn nein, hilft keine Zitatquote weiter.

Das Projekt hatte diesen Maßstab schon: ToDo #12 endete mit dem Befund, dass die **Siegrate** für
Persona-Fragen das falsche Maß ist und **Verhalten pro Entscheidung** das richtige. Er wurde hier wieder
vergessen.

**Aufbau:** vier Läufe, **derselbe Seed**, dieselbe Karte und dieselben Startpositionen, nur die
Persona→Slot-Zuordnung rotiert. Dann steht viermal dieselbe Position mit einem anderen Charakter da.
⚠ Die bisherigen Vierseed-Läufe können das **nicht** beantworten: dort wechseln Seed und Persona
gemeinsam, Karte und Charakter sind also konfundiert — genau der Fehler, vor dem die Slot-Rotationsregel
(BALANCE §17a) warnt.

⚠ **Grenze des Aufbaus:** ab der ersten abweichenden Entscheidung laufen die Partien auseinander.
Vergleichbar sind deshalb vor allem die **frühen** Entscheidungen — der erste Antrag und der erste Pakt.
Spätere Unterschiede können auch bloße Divergenz sein.

### 7.11 Verhandelbare Sichtbarkeit — offen, aber wichtig

Heute ist geteilte Sicht **automatisch** (AL-48/AL-49) und nicht verhandelbar. Als zweiseitige Bedingung
wäre sie ein echter Zugewinn: „ich sehe dich, du mich nicht" ist ein Preis, den man zahlen oder verlangen
kann. Das berührt `_get_vision_ally_ids`, `serialize_for_player` und AL-23b und ist deshalb **keine
Beigabe zum Aufnahmeumbau**, sondern eine eigene Stufe. Nachzuholen (ToDo #102).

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

**Abnahme:** ein LLM-Lauf über die vier Standard-Seeds; erwartet wird *keine* Verhaltensänderung im
Ausgang, wohl aber, dass die Begründungen die Lage zitieren (dasselbe Kriterium wie FUT-40 D: taucht die
neue Information im `reason` auf?). Zusätzlich das A/B aus §6.5: schaden die Koordinaten jetzt?

### Stufe 2 — Punktewertung 3/1/0 als KI-Zielfunktion (E4)

Verändert Verhalten, aber keine Regeln: die OBJECTIVE-Zeile (AL-70) sagt statt „erreiche X %" künftig,
was ein Alleinsieg (3), ein geteilter Sieg (1) und eine Niederlage (0) wert sind, und dass solo klar
vorzuziehen ist.

**Stufe 2 hat ZWEI Hälften** — die Ansage und die Anwendung:

1. die **OBJECTIVE-Zeile** nennt, was ein Ausgang wert ist (LM-92);
2. die **Kündigungs- und Angebotsoption** nennen die Beträge, mit denen dieser Wert dort ausgerechnet
   wird: Bestandsdauer, Kündigungsfrist als Preis des Ausstiegs, sichtbare Stärke des Partners, und um
   wie viel ein Alleinsieg das Teilen schlägt (LM-96).

⚠ **Diese zweite Hälfte ist kein Folgeschritt.** Ein erster Lauf ohne sie
(`docs/sim-runs/scoring-incomplete-todo99`) maß den Zustand, in dem der Prompt die Währung *nennt* und
sie genau dort *verschweigt*, wo damit zu rechnen wäre — strukturell dasselbe wie Stufe 1a–1f ohne 1g.
Er wurde nach drei Seeds abgebrochen. Belege daraus, mit Vorbehalt: geteilte Siege 1 → 0 (ein Spiel ging
von „Runde 18, geteilt" auf „Runde 100, kein Sieger" — **mehr Patt statt mehr Sieg**, die Gefahr aus §5),
Bündnisdauern **nicht stabil** (nach zwei Seeds sah es nach Vergleichmäßigung aus, der dritte lieferte
1 und 1), Begründungsquote der Kündigungen unverändert schlecht (40 → 50 %).

- Test: die Zeile erscheint mit den richtigen Werten je Siegbedingung und bei allied victory an/aus; die
  ALLY- und OFFER-Option tragen ihre Beträge (beides in `run_checks.sh score` bzw. `situ`).
- **Messung Pflicht, gegen `perception-quantified-lm95` (Stufe 1 abgenommen):** erwartet weniger geteilte
  Siege und begründetere Kündigungen. ⚠ Genau hier hat eine Prompt-Zeile schon einmal 4/4 gekippt — ohne
  Messlauf nicht abnehmen. Und **zwei Seeds reichen nicht**: sie haben in dieser Sitzung dreimal in die
  Irre geführt.

### Stufe 3 — Blöcke statt Paare, mit skalierender Schwelle **und** blockweiter Rebellion (E3, §7.1, §7.8)

Die eigentliche Regeländerung, und beide Hälften gehören zusammen: sähe der Sieg den Block und die Bremse
nicht, wäre der Block ein dominanter Zug.

| # | Inhalt | Test |
|---|---|---|
| 3a ✅ | Beitritt zu bestehendem Pakt, Zustimmung **aller** Mitglieder (AL-01a) | `tools/bloc_join_test.gd` (Engine) und `run_mp_test.sh blocjoin` (drei Peers über die Leitung): einstimmig → Block von drei; ein Mitglied lehnt ab → kein Beitritt. Beide gegengeprüft — mit der alten Zwei-Unterschriften-Regel scheitern sie am gemeldeten Symptom |
| 3b | Geteilter Sieg = **kombinierte** Produktion über der Schwelle, ohne Boden je Mitglied (V-07) | Riese trägt Mitläufer über die Linie → gewinnt, Block knapp darunter → gewinnt nicht |
| 3c | Rebellion: Schwelle gegen Blockmacht, Risiko je Mitglied nach Anteil | Zwerg im Riesenblock bekommt Aufstandsdruck, aber weniger als der Riese |
| 3d ✅ | Statistik-Kapitel zeigt Blöcke > 2 korrekt (SC-28a) | `bloc_rules_test`: Kette A-B-C erscheint A als `[0,1,2]`; Kontrolle, dass ein Bündnisloser gar kein Kapitel bekommt. Dazu die Aufstandszeile auf V-08 korrigiert — sie behauptete das Gegenteil der Engine |

**Umgesetzt 2026-07-31 (3a, 3b, 3c).** Die Regel liegt in `scripts/alliance_rules.gd` und wird von
`main.gd`, `game_session.gd` und `llm_prompt_builder.diplomacy_id_sets()` **aus derselben Quelle** gefragt.
Das war die Lehre aus #45: dort standen drei Kopien einer Regel nebeneinander, die Engine wies still ab,
und der Prompt bot weiter an. Hätten die Kopien überlebt, wäre der Filter jetzt in die *andere* Richtung
falsch und würde jeden Beitritt verbergen.

Was 3a zusätzlich gekostet hat, weil ein Block mehr ist als ein Paar: die Verhandlung muss die
Blockmitglieder überhaupt **erreichen** (Prompt-Option, MP-Snapshot, UI-Zeile), die Zustimmung zählt jetzt
gegen `required_approvers` statt gegen zwei Unterschriften, die Absage ist die Ablehnung eines Mitglieds,
und die Formation räumt nicht mehr alle anderen Verhandlungen ab. Im MP kam ein Protokollsprung dazu
(v7): der Client kann den Block **nicht** selbst ausrechnen, weil die personalisierte Bündnisform
`player_a`/`player_b` weglässt (#56) — der Server schickt darum `alliance_candidates` und die
Zustimmungszähler mit.

**Nachtrag 2026-08-01 — Obergrenze und Gesamtblock (AL-01b).** Ein Block darf nie **alle aktiven**
Spieler umfassen; sonst gewinnt er in dem Moment, in dem er entsteht, weil seine kombinierte Produktion
dann die ganze spielergehaltene Karte ist. Beim Schmieden wird das verweigert, und weil eine Eliminierung
denselben Zustand herstellen kann, ohne dass jemand etwas tut, wird es **jede Runde** nachgeprüft: ein
Gesamtblock löst sich **sofort** auf, ohne Kündigungsfrist.

Die Reihenfolge gegen V-07 trägt: die **Siegentscheidung läuft zuerst**. Bei eingeschaltetem gemeinsamem
Sieg gewinnt so ein Block also einfach zusammen; die Auflösung greift nur dort, wo er eine Sackgasse ist.

⚠ Meine erste Empfehlung dazu war falsch und ist es wert, festgehalten zu werden: ich hielt einen bloßen
Hinweis für ausreichend, weil die 3/1/0-Wertung das Halten streng dominiert (0 statt 3 Punkte). Das
übersieht **AL-23b** — wer kündigt, verliert die geteilte Sicht sofort, der Partner behält sie. Beide
wollen den Pakt weg, aber wer sich zuerst bewegt, zahlt. Ein Feiglingsspiel mit Strafe fürs Handeln, kein
Anreiz. Sofort statt nach Frist, weil die Frist vor **Überraschung** schützt: hier hat niemand gekündigt,
niemand wird hintergangen, und ohne Kündigenden entfällt die Asymmetrie aus AL-23b von selbst.

⚠ **Die Siegprüfung war nicht verdrahtet.** `_bloc_may_win` hatte null Aufrufer außer seinem Test —
V-07 stand auf „erledigt" und war tot. Und `simulation_runner` trug eine vierte Kopie der Siegprüfung,
offen als „mirrors _check_victory in main.gd" beschriftet; die Pflichtmessung hätte also die **alte**
Regel gemessen. Beides behoben über `_victory_result()` (V-07a), eine UI-freie Entscheidung, die Engine
und Simulation gemeinsam aufrufen.

**Messung Pflicht** (Balance): slot-rotiert, vier Seeds, gegen `docs/sim-runs/scoring-complete-lm96`.
Die offene Frage ist **nicht** 3b (dort gibt es nichts mehr zu kalibrieren), sondern ob der Preis allein
trägt: bilden sich Dreierblöcke, und beenden sie Partien früh? Zu messen sind Blockgrößen über die Zeit,
die Zahl geteilter Siege und die Rundenzahl beim Spielende. Fällt der Alleingang aus, ist der Punktabstand
zu schwach — dann ist die Stellschraube `SCORE_SOLO_WIN`/`SCORE_SHARED_WIN`, nicht ein Boden.

### Stufe 3′ — die Clique (§7.10, ersetzt die Zustimmungsfassung von 3a)

Gestaffelt, weil jede Teilstufe für sich prüfbar ist und die spätere auf der früheren aufsetzt.

| # | Inhalt | Test |
|---|---|---|
| 3′a ✅ | Aufnahme als **Gruppe von N bilateralen Verhandlungen**; alle Pakte entstehen gleichzeitig, eine Absage tötet die Gruppe, eine Verfallsfrist für alle | Dreierblock entsteht als Clique (3 Pakte, nicht 2); `_are_allied` gilt für **jedes** Paar; eine Absage eines Mitglieds lässt **null** Pakte zurück |
| 3′b ✅ | **Reihung**: ein Block führt nur einen Antrag zugleich (ab Blockgröße 2, AL-01c) | zweiter Bewerber wird abgewiesen, solange die erste Gruppe offen ist; nach deren Ende geht es |
| 3′c ✅ | Der Neue **übernimmt** die gemeinsame Frist (AL-01d); Aufnahme **gesperrt**, solange jemand in einer Frist steht (AL-01e) | Beitritt kann die Frist nicht ändern; Block mit Austretendem nimmt niemanden auf |
| 3′d ✅ | **Austritt** trifft immer den ganzen Block (alle eigenen Pakte, AL-22a), Frist läuft | A tritt aus [A,B,C] aus → B und C bleiben verbündet, A ist mit keinem mehr im Pakt |
| 3′e ✅ | **Block-Chatkanal** (§7.12, CH-30/CH-31) — neuer Empfängertyp neben global und 1:1 | Nachricht erreicht **alle** Mitglieder und **keinen** Außenstehenden; ein Aufgenommener sieht den bisherigen Verlauf **nicht**; wer kündigt, ist sofort draußen |
| 3′f ✅ | **Ausschluss** (AL-22b): einstimmig unter den Übrigen, **mit** Frist; ausschließender Block verliert die Sicht sofort, der Betroffene behält sie | ein Nein verhindert den Ausschluss; während der Frist bindet der Pakt weiter (kein Erstschlag); Sichtasymmetrie in beide Richtungen geprüft |
| 3′g ✅ | **Plenumsänderung** (AL-22c) der gemeinsamen Frist: EIN Vorschlag, N Zustimmungen, schreibt alle Pakte gleichzeitig | ein Nein verhindert sie; nach dem Ja tragen **alle** Pakte den neuen Wert |

**Ein Mechanismus für 3′f und 3′g.** Ausschluss und Friständerung haben dieselbe Form — ein Vorschlag,
N Zustimmungen — und teilen sich deshalb eine Liste (`bloc_motions`) und ein Regelpaar
(`motion_approvers` / `motion_carried`). Sie unterscheiden sich nur darin, **wer abstimmt** (beim
Ausschluss alle außer dem Betroffenen) und **was das Durchkommen bewirkt**. Zwei getrennte Umsetzungen
derselben Form wären genau die Doppelung gewesen, die #45 möglich gemacht hat.

⚠ Beim Ausschluss fällt die AL-23b-Asymmetrie **ohne neuen Code** an: `terminated_by` wird je Pakt auf
das **ausschließende** Mitglied gesetzt, und die vorhandene Sichtlogik erledigt den Rest.

**Was aus der Zustimmungsfassung bleibt:** `scripts/alliance_rules.gd` als einzige Quelle der Regel,
`_bloc_members` als Weg von den paarweisen Sätzen zur Clique, die Obergrenze AL-01b, und der
Dreipeer-Test `run_mp_test.sh blocjoin` (angepasst auf die Gruppenform).

**Was entfällt:** die Zustimmungszeile ohne Bedingungen, `i_am_signatory`, `approvers_total`,
`approvers_pending` und `alliance_candidates` — in der Clique kann der Client das selbst ausrechnen
(§7.10). Das Protokoll wird dadurch **kleiner**; die Version steigt trotzdem (NET-14).

### Stufe 4 — Laufzeit als verhandelter Term (§3, §3.1) — **umgesetzt 2026-08-14 (AL-94/95/96)**

- 4a ✅: Pakte bekommen ein **Ablaufdatum**; Ablauf ist der normale Ausgang, Kündigung wird der Bruch.
- 4b ✅: die **KI variiert beide Zahlen** statt fest `5`/unbefristet zu senden.
- 4c ✅: beide Zahlen in Prompt, GBNF und Parser — aus denselben Konstanten, wie bei allem anderen.
- Test: `run_checks.sh term` (`tools/pact_term_test.gd`).

**Drei Entwurfsentscheidungen, die beim Bauen erst entstanden sind:**

1. **Gespeichert wird ein absolutes Datum, verhandelt eine Dauer.** Sonst kann ein Block keine Laufzeit
   haben: ein Neuling, der in Runde 15 „20 Runden" übernimmt, endet nach den Gründern, und die Clique
   fällt paarweise auseinander — Mitglieder wären für den Sieg verbündet und dürften sich zugleich
   angreifen. Beim Verschmelzen zweier Blöcke gewinnt das **frühere** Datum (spiegelbildlich zum Maximum
   bei `admission_notice`: eine längere Frist nimmt niemandem etwas, ein späteres Datum bindet jemanden
   über seine Zusage hinaus).
2. **Der Ablauf schreibt weder `terminated_by` noch Cooldown.** Damit entsteht AL-23bs Sichtasymmetrie gar
   nicht erst, und das Paar darf sofort verlängern — auslaufen lassen ist kein Bruch. Genau das macht
   `terminate` zum Bruch, den `notice_rounds` immer schon bepreisen sollte.
3. **Die Annahmeseite gehört dazu** (`term_too_long`), sonst fordert dieselbe KI eine kurze Laufzeit und
   unterschreibt eine lange — AL-76s Kohärenz einen Term weiter. Nur EINE Richtung: ein zu kurzer Pakt ist
   für den Schwachen immer noch besser als keiner (verlängerbar), ein zu langer nimmt dem Starken genau
   die Option, für die er unterschrieben hat.

**Messung (`docs/sim-runs/pact-term-174`, 4 Arme × 1600 Spiele, Heuristik).** Das **Datum allein ist
ergebnisneutral** (geteilte Siege 305 → 297, Zeitabläufe und Spiellänge still) und verändert nur den
Lebenszyklus: 27,5 % der Pakte enden durch Ablauf, +16 % Pakte, die Klasse „> 20 Runden" verschwindet
restlos. Die **variierten Zahlen kosten ~10 % der geteilten Siege** (297 → 265) — eine Balance-Folge aus
§3, kein Fehler: der Starke will kurz, und wegen AL-84s Eingangsboden IST die Heuristik beim Vorschlagen
fast immer der Starke. Die **LANGE Stufe ist deshalb auf ihrem Vorschlagspfad unerreichbar** und wird nur
beim Bewerten gelesen; geprüft wird sie erst im LLM-Zweig.

**Messung LLM-Zweig (`docs/sim-runs/pact-term-174-llm`, gemischter Tisch, 8 Partien, 915
Entscheidungen).** Mechanisch trägt die Stufe auch hier — **59 % der beendeten Pakte enden durch Ablauf**
statt durch Kündigung. **Die Verhandlung darüber findet aber nicht statt:** das Modell setzt eine
Vertragszahl in 30 von 100 Vorschlägen, und wenn, dann zu 27/30 die Vorgabe; die **LANGE Stufe wurde in
acht Partien nie gewählt**, §3s Kernbehauptung ist damit nie ausgeübt worden. Nach §7.9s Kriterium ist
die Zahl **Reflex**: 7 von 83 Begründungen erwähnen die Laufzeit, davon 3 Verlängerungen wegen des
Ablaufs, 4 Wiedergaben der blockfesten Frist — und **0 Argumente für eine gewählte Länge**.

⚠ **Diese Passage oben ist damit NICHT belegt** („eine verhandelte Laufzeit liefert den natürlichen
Entscheidungsmoment, das Ereignis-Gate aus #95 wird größtenteils überflüssig"): **0 von 6** Kündigungen
nennen die Restlaufzeit. Was der Ablauf tatsächlich auslöst, ist die **Verlängerung** — ein anderer und
schwächerer Moment als „halten oder brechen". **Das Gate bleibt.**

⚠ **Eine Verallgemeinerung aus §7.9 ist einzuschränken:** „jeder neue Term-Slot wird reflexhaft gefüllt"
gilt für **Aktionen** (beide Belege — `terminate`, `affirm` — waren Listeneinträge), nicht für **optionale
Felder**; hier bleiben 70 % leer.

- **Offen:** warum die Achse nicht bespielt wird. Hypothese: beim Wählen steht an der Kandidatenoption
  nichts über die Laufzeit außer der Zeile mit dem blockfesten Termin — und genau die wird zitiert. Die
  Erklärung der beiden Zahlen ist stehender Prosatext im Regelteil, also die Tapetenform aus #120/#123.
  → **ToDo #175**. ⚠ Ohne Sampling-Seed (ToDo #173) bleibt jede Aussage eine Innerhalb-Lauf-Aussage.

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
