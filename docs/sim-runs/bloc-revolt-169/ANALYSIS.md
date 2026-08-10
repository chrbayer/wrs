# Kann eine Rebellion sich gegen einen Block richten? Heute praktisch nicht (2026-08-10)

**Anlass (Nutzer).** „Rebellion kennt keine Blöcke halte ich für schlecht — gerade Rebellion kann ein
Mittel gegen einen starken Block sein."

⚠ **Erste Richtigstellung:** der Aufstands-Check **kennt** Blöcke, seit V-08. Meine Darstellung in der
Runde davor war falsch. Aber die zweite Prüfung zeigt, dass „kennt" und „wirkt" hier auseinanderfallen.

---

## 1. Warum V-08 den Block nicht erreicht

`_revolt_pressure()` nimmt das **Maximum** aus eigener Dominanz und einem Blockterm. Das Maximum schließt
das Schlupfloch „Verbünden senkt meinen Druck" — und nur das. Der Blockterm misst den Block gegen
`1,3 × seine eigene Parität`, und Parität ist `Blockgröße / Spielerzahl`:

| Block aus | Aufstandslinie, als Anteil der GESAMTMACHT |
|---|---|
| 1 (allein) | 32,5 % |
| 2 | 65,0 % |
| **3** | **97,5 %** |

Ein Dreierblock in einer Viererpartie müsste 97,5 % aller Macht halten — mehr, als übrig ist, solange der
Vierte lebt. Sonde über 100 Spiele (4891 Prüfungen an Spielern in einem Block):

- Blockterm ist der **bindende** in **50,2 %** der Prüfungen, Median-Aufschlag **+0,248**
- er hebt ein Mitglied **allein** über die Linie in **2,5 %**
- bei **Blockgröße 3: 1 von 444**; höchster je beobachteter Blockterm dort **1,32**

## 2. Die naive Reparatur ist schlechter

Parität unterlinear wachsen zu lassen (`1 + (n−1)·0,5`) setzt die Linie eines **Paares** auf 48,75 % —
**unter** seinen fairen Anteil von 50 %. Jedes Bündnis stünde vom Tag der Unterschrift unter
Aufstandsdruck. Im Test als Gegenprobe festgehalten.

## 3. Der Deckel an der Siegschwelle

Stattdessen: **1,3 × Parität ODER die Siegschwelle, was zuerst kommt.** Das verbindet die beiden Regeln,
von denen FUT-49 §7.1 selbst sagt, sie müssten dieselbe Antwort geben — wenn ein Block über der
Siegschwelle das Spiel *gewinnt*, ist ein Block an dieser Schwelle genau der, gegen den sich der Rest
wehren können sollte. Ohne anteilsbasierte Siegbedingung (Conquest) gibt es keine solche Zahl, und die
Regel fällt auf 1,3 × Parität zurück.

Linien mit dom60: allein 32,5 % (unverändert), Paar 60 % (statt 65), Trio **60 % (statt 97,5)**.

## 4. Gemessen — die Regel wirkt, und sie kostet

⚠ Der Arm „v08" reproduziert `hdip-139` auf jeder Kennzahl exakt.

| (Diplo-Arm, 800 Spiele) | V-08 | gedeckelt |
|---|---|---|
| **Aufstände gesamt** | 6564 | **7745 (+18 %)** |
| **davon bei einem Verbündeten** | 1468 (22 %) | **2328 (30 %, +59 %)** |
| Pakte geschlossen | 1526 | 1575 |
| Kündigungen | 1000 | **1193 (+19 %)** |
| nie gekündigt | 34 % | **24 %** |
| **geteilte Siege** | 330 | **269 (−18 %)** |
| **Zeitabläufe** | 387 | **451 (+17 %)** |
| Dreierblöcke | 130 | 128 |

| Siegrate | V-08 | gedeckelt |
|---|---|---|
| BALANCED | 0,201 | 0,171 |
| FORTRESS | 0,169 | 0,141 |
| ECONOMY | 0,124 | 0,106 |
| RUSH *(ohne Diplomatie)* | 0,025 | 0,021 |

Kontrollarm ohne Diplomatie: **626 in beiden**, bitgleich.

**Die Absicht ist erfüllt:** Aufstände bei Verbündeten steigen um 59 %, ihr Anteil an allen Aufständen von
22 auf 30 %. Rebellion wird zum Mittel gegen den Block.

⚠ **Der Preis ist steil.** Zeitabläufe steigen von 48 % auf 56 % der Spiele, geteilte Siege fallen um
18 %, und **alle** Siegraten sinken — auch RUSH, das gar keine Diplomatie hat, weil schlicht mehr Spiele
ohne Sieger enden. Blöcke entstehen weiter (128 gegen 130), sie zahlen sich nur seltener aus.

## 4a. Nachtrag: der Deckel darf den EINZELSPIELER nicht anfassen

Auf die Frage „wird ein Block damit exakt wie ein Einzelspieler gewertet?" nachgerechnet — und dabei einen
Fehler in der ersten Fassung gefunden. Der Deckel greift, sobald `1,3 × Größe/Spielerzahl > Siegschwelle`.
Für **Größe 1** ist das bei **zwei Spielern** der Fall (1,3 × ½ = 65 % > 60 %): dort verschob der Deckel
die Linie des **Alleinspielers** von 65 % auf 60 %.

Die Kontrolle, die das hätte fangen sollen, lief mit vier Spielern — dort kann der Deckel bei Größe 1
gar nicht greifen (32,5 %). Der Fall existiert bei genau zwei Spielern. Jetzt auf `bloc.size() > 1`
begrenzt und mit einem Zweispieler-Brett zugesichert.

**Und die Antwort auf die Frage selbst:**

| | Einzelspieler | Block (gedeckelt) |
|---|---|---|
| **Sieg** (V-07) | Anteil ≥ Siegschwelle | **dieselbe** Schwelle, kombiniert |
| **Aufstand** | ab 32,5 % der Gesamtmacht | ab 60 % |

Beim **Sieg** ja — exakt gleich, ohne Skalierung und ohne Mindestbeitrag. Beim **Aufstand** nein: der
Block behält eine deutlich größere Schonzone (60 % statt 32,5 %).

⚠ Eine Folge, die dabei auffällt: für den Block fallen Aufstandslinie und Siegschwelle **zusammen**. Er
wird gefährdet, genau wenn er gewinnen könnte — und weil ein geteilter Sieg `SHARED_WIN_MIN_HOLD_TURNS`
Runden gehalten werden muss, ist der Aufstand damit das Gegenspiel **im Haltefenster**. Das ist plausibel
die Mechanik hinter den −18 % geteilten Siegen, aber es ist eine Herleitung, keine Messung.

## 5. ⚠ Nicht ausgeliefert, und ein Stellknopf ist unberührt

Die Vorgabe bleibt V-08; `WRS_ABLATE=bloc_revolt_capped` schaltet die Regel ein. Grund: eine Verschiebung
von 8 Prozentpunkten bei den Zeitabläufen ist keine Fehlerbehebung, sondern eine Balance-Entscheidung.

**Der Deckel sitzt ungetunt genau auf der Siegschwelle (60 %).** Ein weicherer Deckel — etwa
`Siegschwelle × 1,15` ≈ 69 % — träfe denselben Fall (Trio bei 97,5 % → 69 %) und nähme dem Paar nichts
(65 % bleibt unter 69 %). Das ist der nächste Messpunkt, falls die Richtung stimmt, aber der Preis nicht.
