# Der Eingang lehnt einen Zug ab, der sich rechnet — und ohne die Ablehnung wird aus Alleinsieg geteilter Sieg (2026-08-17)

**Frage (ToDo #177).** `TRAP-outgrown` (LLM) und `outgrows_me` am **Eingang** (Heuristik) verbieten den
Pakt mit einem deutlich größeren Partner. Aus #176 kam die Beobachtung, dass der Nebel dieses Urteil
meistens gar nicht auslöst — was zunächst wie ein Defekt aussah. Die Vorfrage lautete deshalb: **ist die
„Falle" überhaupt eine?**

## 1. Der Zug zahlt sich für den Kleinen aus

Über 1600 Spiele, alle Spieler, die irgendwann um Faktor ≥2,5 kleiner waren als ein anderer — **gleiche
Gelegenheit, unterschiedliche Entscheidung**:

| der kleine Spieler | n | eliminiert | Endsysteme | geteilter Sieg | Alleinsieg |
|---|---|---|---|---|---|
| **schließt Pakt mit dem Riesen** | 541 | **46 %** | 1 | **11 %** | 0,4 % |
| schließt ihn nicht | 3928 | 29 % | 2 | 5 % | 1,1 % |

Er stirbt deutlich öfter **und verdoppelt seine Siegchance** — praktisch ausschließlich über den geteilten
Sieg (59 von 61). Nach der spieleigenen 3/1/0-Wertung: **0,121 gegen 0,083 erwartete Punkte**, also rund
**46 % mehr** für den Kleinen. Genau §3s Geschäft: Lebensdauer gegen Anteil am Sieg.

⚠ **Kein Zufallsexperiment.** Die Gruppen sind nach *Gelegenheit* gematcht, nicht randomisiert; wer
unterschreibt, ist womöglich ohnehin bedrängter. Über 4469 Spielerfälle ist die Richtung aber eindeutig.

## 2. Was passiert, wenn die Heuristik aufhört, es abzulehnen

Zwei Arme aus einer Binary, `WRS_ABLATE=no_entry_size_veto` lässt `outgrows_me` **nur am Eingang** weg
(Ausgang und alle anderen Gründe unberührt), 4 Rotationen × 400 Spiele je Arm.

| | keep_veto (heute) | drop_veto |
|---|---|---|
| Absagen `would_leave:outgrows_me` | **1824** | **0** |
| Pakte geschlossen | 4241 | **4855** (+14 %) |
| davon ≥2,5× schief | 631 | **1006** (+59 %) |
| Median-Größenverhältnis | 1,5 | 1,5 |
| **geteilte Siege** | **265** | **291** (+10 %) |
| **Alleinsiege** | **202** | **174** (−14 %) |
| entschiedene Spiele gesamt | 467 | 465 |
| Zeitabläufe | 1141 | 1143 |
| RUSH-Siege (Kontrolle) | 57 | 52 |
| mittlere Spiellänge | 72,5 | 72,3 |
| kleiner Partner eliminiert | 20,2 % | 20,0 % |

**Die Zahl der entschiedenen Partien bewegt sich nicht** (467 gegen 465). Was sich ändert, ist ihre
**Zusammensetzung**: aus Alleinsiegen werden geteilte. Alle Kontrollen stehen still.

Je Rotation (geteilte Siege): 68→74, 54→64, 82→**78**, 61→75 — drei hoch, eine runter, Gesamtabstand rund
**1,7 SE**. Ein realer, moderater Effekt, kein deutlicher.

⚠ Die aggregierte Eliminationsrate des kleineren Partners (20,2 → 20,0 %) ist **keine Entlastung**: der
Anteil schiefer Pakte steigt, ihre eigene Rate bleibt hoch, und beides hebt sich im Mittel auf. Die
Kennzahl war zu grob gewählt.

## 3. Zwei Lesarten, und sie widersprechen sich nicht

**Individuell** spielt die Heuristik ohne das Veto **richtiger**: sie nimmt einen Zug an, der ihr nach der
eigenen Wertung des Spiels rund 46 % mehr Punkte bringt.

**Kollektiv** verschiebt sich der Ausgang von *solo* zu *geteilt* — und die 3/1/0-Wertung ist gerade so
gebaut, dass solo dreimal so viel wert ist. Das ist **kein Widerspruch, sondern genau die Spannung, die
FUT-49 erzeugen wollte**: was für den Einzelnen rational ist, macht das Feld gemeinsamer. Ob das
erwünscht ist, ist eine Design-Entscheidung und keine Messfrage.

## 4. Umgestellt — und die Auslieferung ist NICHT der gemessene Arm

Der Nutzer hat am 2026-08-17 entschieden: das Veto fällt. Umgesetzt aber an einer anderen Stelle als im
Messarm — in `_lead_is_real`, wo der Eingang die Ausgangsregel **wörtlich** fragt: ohne Vorgeschichte
kein Wachstum, also kein Grund. Damit bleibt AL-76 eine Eigenschaft des Codes, statt eine Ausnahme
danebengestellt zu bekommen.

⚠ **Das ist verhaltensmäßig nicht dasselbe, und die Gegenprobe hat es gezeigt.** Der Messarm verwarf das
*ganze* Ergebnis, sobald `outgrows_me` als erster Grund zutraf — und verschluckte damit jeden **späteren**
Grund. Die ausgelieferte Fassung lässt die Prüfung weiterlaufen:

| | keep_veto | drop_veto (gemessen) | **ausgeliefert** |
|---|---|---|---|
| Pakte | 4241 | 4855 | **4819** |
| geteilte Siege | 265 | 291 | **296** |
| Alleinsiege | 202 | 174 | **172** |
| Absagen `fenced_me_in` | 237 | 226 | **319** |
| Zeitabläufe / Spiellänge | 1141 / 72,5 | 1143 / 72,3 | 1141 / 72,2 |

Die 93 zusätzlichen `fenced_me_in`-Absagen sind genau die Gründe, die der Messarm geschluckt hat. Die
ausgelieferte Fassung ist also **etwas strenger und sachlich richtiger**, und sie landet auf denselben
Ausgängen (geteilt 296 statt 291, solo 172 statt 174). Neu gemessen, nicht extrapoliert.

- **LLM: `TRAP-outgrown` ist entfernt** (AL-80 zurückgezogen). Der Fakt bleibt als Größenordnung
  `size>=<X>x` (AL-98) — §7.13: ein Aufruf mit Vorliebe muss zur Magnitude werden.
- **Heuristik: `outgrows_me` verbietet keinen Eingang mehr** (AL-99). `WRS_ABLATE=entry_size_veto` stellt
  die alte Ablehnung wieder her.
