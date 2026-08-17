# Die Laufzeit an der Option: aus Reflex wird Entscheidung — und die lange Laufzeit bleibt trotzdem tot (2026-08-17)

**Frage (ToDo #175 / AL-97).** Stufe 4 hat den Kanal gebaut (AL-96: Prompt, GBNF, Parser), aber die
Messung `pact-term-174-llm` fand ihn ungenutzt: das Modell setzte eine Vertragszahl in **30 von 100**
Vorschlägen, schrieb dabei zu 27/30 die **Vorgabe**, und **0 von 83** Begründungen argumentierten für
eine gewählte Länge. Zugleich wurde die eine Term-Zeile, die an der Option stand (der blockfeste Termin),
in 4 von 7 Erwähnungen wörtlich zitiert. Hypothese: **das Modell liest die Option, nicht das Regelbuch.**

**Der Eingriff.** `mine<N>sys` und `size<X>x` an die Kandidatenzeile (und damit auch an die
Angebotszeile), plus die Nennung der beiden Felder samt Ruhestellung, wo der Block sie nicht festlegt.
**Keine Empfehlung** — §7.13: `size0.5x` ist ein Eingabewert wie `estDef`, „du bist der Stärkere, frag
kurz" wäre ein Score und machte die Persona zur Dekoration.

**Aufbau.** Gemischter Tisch, 2 LLM + 2 Heuristik, 2 Seeds × 4 Rotationen = 8 Partien, 1088
Entscheidungen, ~8 h.

⚠ **UNGEPAART.** Vergleichsarm ist der archivierte `pact-term-174-llm`-Lauf, kein gleichzeitig gefahrener
Kontrollarm; ohne Sampling-Seed (ToDo #173) ist das Modell nichtdeterministisch. Interpretierbar ist nur
ein krasser Unterschied — deshalb war **Q1 (wird die LANGE Stufe je gewählt?)** die vorab festgelegte
Hauptfrage: 0 ist eine harte Untergrenze.

---

## 1. Der Eingriff wirkt, und zwar auf dem Kriterium, das zählt

| | #174 (ohne) | #175 (mit) |
|---|---|---|
| Slots im **Rohtext** gesetzt | 30 / 100 (30 %) | **76 / 124 (61 %)** |
| Begründungen, die die Laufzeit erwähnen | 7 / 83 (8 %) | **33 / 102 (32 %)** |
| davon **Argument für eine gewählte Länge** | **0** | **25** |
| davon Wiedergabe der blockfesten Frist | 4 | 4 |

**Das ist §7.9s Prüfkriterium, und es kippt.** Vorher gab es kein einziges Argument für eine Länge; die
sieben Erwähnungen waren Wiedergaben oder Verlängerungen. Jetzt reproduziert das Modell §3s Logik
beinahe wörtlich:

> *„Short term (8) to allow quick exit if solo win becomes viable."*
> *„offer short term (8) / notice (2) to keep option open for solo break later."*
> *„Short notice (5) allows betrayal later."*
> *„Term 20/Notice 5 balances security with flexibility."*
> *„Propose long pact with reliable p1 to secure shared win path."*

Damit ist die Zahl nach §7.9 **Entscheidung, nicht Reflex** — der Übergang, den Stufe 4 gebraucht hat.

**Persona-Signatur, in der vorhergesagten Richtung:**

| | n | KURZ (8) | LANG (40) |
|---|---|---|---|
| warlord | 68 | **22 (32 %)** | 1 |
| merchant | 34 | 5 (15 %) | 0 |

Der Warlord fragt die kurze Laufzeit **doppelt so oft** wie der Merchant — genau die Divergenz, für die
§7.13 die Empfehlung weglässt. Kleine Zahlen, aber die richtige Richtung.

## 2. Die LANGE Laufzeit bleibt tot — und der Grund ist nicht der Prompt

**Q1, die Hauptfrage: 0 → 1.** Genau ein Vorschlag in acht Partien wählt `term 40`. Formal eine
qualitative Änderung, praktisch nichts.

Die Ursache lässt sich diesmal direkt zeigen. Über **98 Kandidatenzeilen** hinweg, die die
Größenangabe tragen:

| was die Option dem Modell zeigt | Anteil |
|---|---|
| **ich bin klar größer** (≤ 0,62×) | **77 (79 %)** |
| ähnlich groß | 15 (15 %) |
| **ich bin klar kleiner** (≥ 1,6×) | **6 (6 %)** |

Median **0,30×**. Und in den 14 Entscheidungen, bei denen sich die gesehene Größe eindeutig der
gewählten Laufzeit zuordnen ließ, lagen **alle 14** im Feld „ich bin klar größer" — dort wählte das
Modell zu 43 % KURZ und sonst MITTE, nie LANG.

**§3s Kernbehauptung („der Schwache will lang") beschreibt damit eine Lage, die an der Option in 6 %
der Fälle überhaupt vorkommt.** Das ist dieselbe Struktur wie auf der Heuristik-Seite, wo AL-84s
Eingangsboden dafür sorgt, dass die Heuristik nie nach oben verhandelt. Die lange Laufzeit ist nicht
unbeliebt, sie ist unerreichbar.

## 3. ⚠ Und der Grund dafür ist zum Teil meine eigene neue Zahl

Ein Median von **0,30×** ist als echtes Größenverhältnis in einer Vierer-Partie unplausibel. Der
Zähler ist **nebelbegrenzt** (`seen<N>sys` — nur was der Betrachter gesehen hat), der Nenner **nicht**
(`mine<N>sys` — die eigenen Systeme sind vollständig bekannt). Das Verhältnis ist damit systematisch
nach „du bist größer" verzerrt, und zwar genau in der Richtung, die die LANGE Stufe unterdrückt.

**⚠ Nachgemessen, statt vermutet (2026-08-17, #176/AL-98).** Über dieselben 98 Kandidatenzeilen, mit
`per_turn.systems` als Wahrwert:

| | gesehen (im Prompt) | wahr |
|---|---|---|
| Median-Verhältnis | **0,30×** | **1,00×** |
| „ich bin klar größer" | 79 % | 29 % |
| „ähnlich groß" | 15 % | 45 % |
| **„ich bin klar kleiner"** | **6 %** | **27 %** |

Der Kandidat wird in **91 von 98 Fällen (93 %) zu klein gesehen** — 171 gesehene gegen 392 wirkliche
Systeme, das Modell sieht **44 %** seines Gegenübers, und **null** Fälle zu groß. Die fehlende lange
Laufzeit ist damit **kein Kartenbefund**: die Lage, für die §3 sie vorsieht, kommt viermal so oft vor wie
der Prompt zeigt.

**Und es trifft mehr als diese Zahl.** `TRAP-outgrown` (AL-80) schwellt auf demselben Verhältnis
(1,6× **und** Boden +2 Systeme): auf gesehenen Zahlen feuert es auf **6 von 98** Brettern, auf wahren auf
**26 von 98** — es **verfehlt 77 %** dessen, was es verurteilen soll, bei **null** Fehlalarmen. Genau
diese Form garantiert eine untere Schranke: das Urteil ist **korrekt, aber unvollständig**. Die Schranke
zu senken kauft Abdeckung gegen Korrektheit und ist eine Balance-Entscheidung, keine Reparatur.

Das ist kein neuer Befund, sondern **AL-83 an einer neuen Stelle**: dort war der Satz *„der Verbündete
ist nicht gewachsen — er ist sichtbar geworden"*, gemessen als 21 % zu klein gesehene Partner am
Eingang gegen `known == true` in 99 % der Fälle am Ausgang. `TRAP-outgrown` liest dieselbe verzerrte
Zahl seit jeher; #175 hat sie nur zum ersten Mal **hingeschrieben**.

AL-82 hat die gleiche Verzerrung bei `bloc_share` ausdrücklich als „die ehrliche Richtung" akzeptiert und
dokumentiert. Hier ist sie es nicht, weil die beiden Seiten des Bruchs **verschieden** behandelt werden.

**✅ Repariert am selben Tag (AL-98):** die Zahl steht jetzt als untere Schranke — `size>=0.3x`. Zwei
Zeichen, keine erfundene Information, und die falsche Genauigkeit ist weg. Was ausdrücklich **nicht**
mitrepariert wurde, ist die Schranke von `TRAP-outgrown`: sie zu senken kauft Abdeckung gegen
Korrektheit und ist damit eine Balance-Entscheidung, keine Reparatur (siehe ToDo #176).

## 4. Was NICHT passiert ist (e) und Kontrollen (f)

| | #174 | #175 |
|---|---|---|
| Pakte geschlossen | 40 | 49 |
| durch **Ablauf** beendet | 22 (59 %) | 20 (50 %) |
| durch Kündigung | 15 | 20 |
| `term_too_long` (Heuristik) | 0 | 1 |
| **Kündigungen, die die Restlaufzeit nennen** | **0 / 6** | **0 / 10** |

Der Ablauf bleibt ein **Verlängerungs**-Anlass und wird nicht zum „halten oder brechen"-Moment: keine
einzige Kündigung argumentiert mit der Restlaufzeit. **§3s Folgerung, das Ereignis-Gate aus #95 werde
überflüssig, ist damit auch im zweiten Lauf nicht belegt.** Das Gate bleibt.

**Der Größenvergleich selbst wird kaum zitiert: 1 von 102 (1 %)** — *„Viable partner, borders us, low
power (0.2x)"* — gegen #115s Vergleichswert von 5,1 %. Die beiden Hälften des Eingriffs lassen sich mit
einem Arm nicht trennen, aber die naheliegende Lesart ist: gewirkt hat die **Nennung der Felder**, nicht
die Größenangabe. Wer das trennen will, braucht `WRS_ABLATE=pact_position` gegen einen halbierten
Schalter — und dafür zwei weitere Läufe à 8 h.

## 5. Was daraus folgt

1. **AL-97 ist abgenommen**, auf dem Kriterium, das §7.9 festlegt: 0 → 25 Argumente für eine gewählte
   Länge, Füllquote 30 % → 61 %, Persona-Divergenz in der vorhergesagten Richtung.
2. **Die Verhandlungsachse ist trotzdem einseitig.** Die kurze Laufzeit wird gewählt und begründet, die
   lange praktisch nie — weil die Lage, die sie rechtfertigt, an der Option zu 6 % vorkommt. Ob das ein
   Kartenbefund ist (vier Spieler, `small`) oder eine Folge der Nebelverzerrung, entscheidet **#176**.
3. **Die Nebelverzerrung von `size<X>x` gehört benannt**, bevor jemand die 6 % für eine Aussage über das
   Spiel hält. Sie ist es vorerst nicht.
