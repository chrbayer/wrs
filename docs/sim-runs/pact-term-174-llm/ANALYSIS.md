# Das Ablaufdatum wirkt, die Verhandlung darüber nicht (2026-08-14)

**Frage (FUT-49 §7.9 / ToDo #174).** Die Heuristik-Messung (`pact-term-174`) hat gezeigt, was das
Ablaufdatum *mechanisch* tut. Offen blieb die eigentliche Stufe-4-Frage: **benutzt der LLM-Zweig die
beiden Vertragszahlen als Verhandlungsachse — und begründet er sie?** §7.9s Prüfkriterium ist
ausdrücklich die **Begründung**, nicht die Häufigkeit.

**Aufbau.** Gemischter Tisch (`tools/run_mixed_table.py`): 2 LLM-Personas (warlord, merchant) + 2
Heuristiken (balanced, fortress), zyklische Slot-Rotation, 2 Seeds × 4 Rotationen = **8 Partien**,
915 LLM-Entscheidungen, 5,5 h. Fragen unter **2b** im Runner-Docstring **vor** dem Lauf festgelegt.

⚠ **Nur innerhalb des Laufs.** Ohne Sampling-Seed (ToDo #173) ist ein gepaarter Vorher/Nachher-Vergleich
weiterhin unmöglich — dieselbe Einschränkung wie bei #172.

⚠ **Die Füllquote wird aus dem ROHTEXT gelesen, nicht aus der geparsten Aktion.** Der Parser setzt bei
fehlendem Feld die Vorgabe ein (AL-96, absichtlich — die Ruhestellung muss ohne Wahl erreichbar sein).
Wer die geparste Aktion auszählt, findet **per Konstruktion** 100 % gefüllt und MITTE als häufigsten
Wert, ganz gleich, ob das Modell je ein Feld geschrieben hat. Das wäre eine Tautologie, keine Messung.

---

## 1. Mechanisch funktioniert die Stufe auch am gemischten Tisch

| | |
|---|---|
| Pakte geschlossen | **40** |
| davon durch **Ablauf** beendet | **22** |
| durch Kündigung aufgelöst | 15 |
| bei Spielende noch stehend | 3 |

**59 % der beendeten Pakte enden jetzt durch Ablauf statt durch Kündigung.** Genau das war der Zweck der
Stufe: der Ablauf wird der normale Ausgang, die Kündigung der Bruch. Zweigübergreifende Pakte entstehen
weiterhin (die #171/#172-Frage bleibt beantwortet), und `price_too_high` feuert genau **einmal** — die
AL-93-Reparatur hält.

## 2. Aber das Modell verhandelt die Zahlen nicht (a, b)

| | |
|---|---|
| `negotiate`-Aktionen im Rohtext | 100 |
| davon mit gesetztem `"term"`/`"notice"` | **30 (30 %)** |
| gesetzte Laufzeiten | **20: 27×, 8: 3×, 40: 0×** |
| gesetzte Fristen | **5: 28×, 2: 2×, 12: 0×** |

Je Partie (die Einheit der Unabhängigkeit) schwankt die Füllquote zwischen **0/6** und **8/13**; die
KURZE Stufe erscheint in **2 von 8** Partien, die **LANGE in keiner einzigen**.

Zwei Befunde, und der zweite ist der wichtigere:

**(i) Der Slot wird NICHT reflexhaft gefüllt — das widerspricht §7.9.** Der Abschnitt stützt sich auf zwei
Messungen (8 von 8 Pakten gebrochen, als `terminate` die einzige Aktion war; 66 % `affirm`, sobald es die
gab) und verallgemeinert daraus: *jeder neue Term-Slot wird ausgeübt, weil er angeboten ist.* Hier nicht:
70 % lassen ihn leer. Der Unterschied zu den beiden Belegfällen ist plausibel — dort war der Slot eine
**Aktion in einer Liste**, hier ist er ein **optionales Feld am Ende eines Objekts**. Die
Verallgemeinerung gilt offenbar für Aktionen, nicht für Felder.

**(ii) Wenn er gefüllt wird, steht die VORGABE drin.** 27 von 30 Laufzeiten sind die 20, 28 von 30
Fristen die 5 — dieselben Werte, die ein leeres Feld ohnehin erzeugt. Wirksam laufen **81 von 83**
Pakten über 20 Runden. Das ist genau der Vorwurf, den §3.1 gegen das feste `5` erhoben hat, eine Ebene
höher: *ein verhandelbarer Term, den eine Seite nie variiert, ist kein Verhandlungsgegenstand.*

**§3s Kernbehauptung wurde nie ausgeübt.** „Der Schwache will lang" konnte nicht widerlegt werden — die
LANGE Stufe wurde in 8 Partien **kein einziges Mal** gewählt. Auch keine Persona-Signatur: warlord 100 %
MITTE, merchant 94 %.

## 3. Das Prüfkriterium (c): 7 von 83, und die sieben zerfallen in zwei Sorten

| Sorte | n | was es ist |
|---|---|---|
| **Verlängerung wegen des Ablaufs** | **3** | *„Renew alliance with p2 … before turn 31 expiry"*, *„Pact ends t68; propose renewal…"* |
| Rückgabe der blockfesten Frist | 4 | *„Term fixed end t30"*, *„term fixed t79"* — Wiedergabe der Optionszeile |
| **Argument für eine GEWÄHLTE Laufzeit** | **0** | — |

Nach §7.9 ist das Urteil eindeutig: **die gewählte Zahl ist Reflex, nicht Entscheidung.** Keine einzige
Begründung sagt, *warum diese Laufzeit* — was zu erwarten war, nachdem sie fast immer die Vorgabe ist.

⚠ **Der Filter war zuerst zu eng und hat den interessantesten Fall verschluckt.** Die erste Fassung
suchte nach `term|duration|expir|notice` und fand 3 Treffer; eine *Verlängerung* nennt die Laufzeit aber,
ohne das Wort „term" zu benutzen. Mit `renew` und „ends t\<N\>" werden daraus 7 — und die zwei
zusätzlichen sind die einzigen, in denen das Ablaufdatum wirklich etwas auslöst. Alle Treffer stehen im
Klartext in `tables.txt`, damit die Zahl nachlesbar bleibt.

## 4. Der positive Nebenbefund — und seine Grenze (e)

Der Ablauf erzeugt einen echten Entscheidungsmoment, aber **einen anderen als erwartet**: er löst
**Verlängerungen** aus (3 belegte Fälle), nicht „halten oder brechen". Und:

> **0 von 6** Kündigungsbegründungen nennen die Restlaufzeit.

Das Argument, auf das §3 gehofft hat — *„der Pakt läuft ohnehin in drei Runden aus, ich muss ihn nicht
brechen"* — kommt **nicht** vor. Damit ist die Folgerung aus §3 („das Ereignis-Gate aus #95 wird
größtenteils überflüssig") **auf diesem Lauf nicht belegt**. Das Gate bleibt, wo es ist.

## 5. Diagnose (Hypothese, ausdrücklich ungeprüft)

Beim **Wählen** einer Laufzeit steht dem Modell an der Option nichts über die Laufzeit — außer in dem
einen Fall, in dem der Block sie festlegt. Und genau **diese** Zeile wird gelesen: alle vier
Nicht-Verlängerungs-Zitate geben sie wörtlich wieder. Die Erklärung der beiden Zahlen steht dagegen als
stehender Absatz im Regelteil des System-Prompts — die Form, die #120/#123 als **Tapete** gemessen haben
(Druck auf 80 % aller Pakt-Runden bewegte die Kündigungsrate um nichts) und die #115 quantifiziert hat
(0 Zitate in 392 Entscheidungen, bis derselbe Fakt an die Option wanderte, dann 5,1 %).

Es ist damit **dieselbe Form zum vierten Mal**: Die Information existiert, sie ist korrekt, und sie steht
nicht dort, wo entschieden wird.

## 6. Was daraus folgt

1. **AL-94 (das Datum) ist auch hier abgenommen** — es wirkt, 59 % der Pakte enden dadurch, und es
   erzeugt Verlängerungen.
2. **AL-96 hat den Kanal gebaut, aber nicht den Anlass.** Die Zahlen sind erreichbar (Grammatik geprüft:
   `termv ::= "8" | "20" | "40"`), sie werden nur nicht benutzt. Die Reparatur wäre, die **Lage** an die
   Kandidatenoption zu stellen — als Größenordnung, nicht als Empfehlung (§7.13: ein Urteil filtert, ein
   Score rankt und macht das Modell zur Dekoration). Das ist **ToDo #175**.
3. **AL-95s Annahmeregel (`term_too_long`) ist gegen diesen Gegner wirkungslos** — sie kann nur feuern,
   wenn jemand LANG anbietet, und das tut das Modell nie. Sie wirkt heute ausschließlich unter
   Heuristiken.
4. **Eine Verallgemeinerung aus §7.9 ist einzuschränken:** „jeder neue Slot wird reflexhaft gefüllt" gilt
   für **Aktionen**, nicht für **optionale Felder**. Beide Belege des Abschnitts waren Aktionen.
