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

## 4b. Der Nutzerentwurf: der Block als EIN Spieler — gemessen, und unspielbar

**Regel** (`WRS_ABLATE=bloc_revolt_allowance`): kombinierte Blockmacht gegen den gewöhnlichen
Durchschnitt, **nicht** durch die Blockgröße geteilt, minus 5 % je Mitglied (Paar −10 %, Trio −15 %).
Ein Wert für den ganzen Block, jedes Mitglied trägt ihn gleich. Einzelspieler unberührt.

Aufstand beginnt damit, wenn ein Block **zusammen** hält (von 100 Gesamtproduktion, vier Spieler):
Einzelner 32,5 · Paar **36,1** · Trio **38,3** — gegen Paritäten von 25 / 50 / 75.

| (Diplo-Arm, 800 Spiele) | V-08 | Deckel 60 % | **ein Spieler** |
|---|---|---|---|
| Aufstände | 6564 | 7745 | **11 645** |
| davon bei Verbündeten | 1468 (22 %) | 2328 (30 %) | **5717 (49 %)** |
| **geteilte Siege** | 330 | 269 | **22** |
| **Zeitabläufe** | 387 | 451 | **713** |
| nie gekündigt | 34 % | 24 % | 14 % |
| Pakte geschlossen | 1526 | 1575 | 1766 |
| Dreierblöcke | 130 | 128 | 121 |

| Siegrate | V-08 | Deckel | ein Spieler |
|---|---|---|---|
| BALANCED | 0,201 | 0,171 | **0,040** |
| FORTRESS | 0,169 | 0,141 | **0,020** |
| ECONOMY | 0,124 | 0,106 | **0,016** |
| RUSH *(ohne Diplomatie)* | 0,025 | 0,021 | **0,037** |

**Die Absicht wird maximal erfüllt** — die Hälfte aller Aufstände trifft Verbündete. Aber:

- **89 % aller Spiele enden im Zeitablauf** (713 von 800). Der Kontrollarm ohne Diplomatie liegt bei
  78 % — Diplomatie ist damit **schädlicher als gar keine**.
- **RUSH, die einzige Persona ohne Diplomatie, wird die stärkste** (0,037 gegen 0,020–0,040). Die KI
  schließt weiter 1766 Pakte und zerlegt sich damit selbst.
- Geteilte Siege fallen von 41 % der Spiele auf **2,75 %**.

### ⚠ Warum das kein Abstimmungsproblem ist

Ein Block aus *n* **durchschnittlichen** Spielern hat als „ein Spieler" gerechnet die Dominanz **n**.
Zwei durchschnittliche Spieler, die sich verbünden, stehen damit sofort bei 2,0 — weit über der Linie
1,3 —, **bevor irgendjemand irgendetwas getan hat**. Das ist keine Kalibrierung, das ist der Faktor *n*
selbst; 5 % je Mitglied können ihn nicht auffangen, und 15 % auch nicht.

Der Kern der Asymmetrie liegt woanders: ein **Alleinsieger** muss die Siegschwelle allein überschreiten
und zahlt dafür Dominanz 2,4; ein **Trio** gewinnt mit denselben 60 %, während jedes Mitglied bei 20 %
und damit Dominanz 0,8 steht. *Dort* wird das Bündnis zum Aufstandsvermeidungsmittel — nicht bei jedem
Block überhaupt. Genau diesen Punkt trifft der Deckel aus Abschnitt 3/4: er macht den Block gefährdet,
sobald er gewinnen **könnte**, und lässt ihn davor in Ruhe.

## 4c. Die ganze Kurve — wo soll der Deckel sitzen?

Einwand: „die Schutzzone ist mir zu groß" (Deckel 60 lässt einem Block 60 gegen 32,5 beim Einzelnen).
Statt einen weiteren Einzelwert zu raten, der Deckel als **Zahl** durchgefahren. `WRS_BLOC_CAP` überschreibt
ihn für die Messung; unbelegt ist er die Siegschwelle.

**Aufstandsbeginn** (von 100 Gesamtproduktion, vier Spieler; Parität: Paar 50, Trio 75):

| Regel | Einzelner | Paar | Trio |
|---|---|---|---|
| V-08 (heute) | 32,5 | 65,0 | **97,5 (nie)** |
| Deckel 60 | 32,5 | 60 | 60 |
| Deckel 55 | 32,5 | 55 | 55 |
| Deckel 50 | 32,5 | 50 | 50 |
| Deckel 45 | 32,5 | 45 | 45 |
| Block als ein Spieler | 32,5 | 36,2 | 38,3 |

**Ergebnis** (800 Spiele je Arm, Kontrollarm ohne Diplomatie **626 Zeitabläufe** in allen):

| Regel | Aufstände | bei Verbünd. | geteilte Siege | Zeitabläufe | BALANCED | RUSH |
|---|---|---|---|---|---|---|
| V-08 (heute) | 6564 | 1468 (22 %) | **330** | **387** | 0,201 | 0,025 |
| Deckel 60 | 7745 | 2328 (30 %) | 269 | 451 | 0,171 | 0,021 |
| Deckel 55 | 8426 | 2877 (34 %) | 214 | 506 | 0,139 | 0,025 |
| Deckel 50 | 9361 | 3674 (39 %) | 154 | 568 | 0,116 | 0,031 |
| Deckel 45 | 10243 | 4637 (45 %) | 105 | **625** | 0,081 | 0,030 |
| ein Spieler | 11645 | 5717 (49 %) | 22 | **713** | 0,040 | **0,037** |

⚠ **Zwei Kipppunkte lesen sich direkt ab:**

- **Bei Deckel 45** erreichen die Zeitabläufe (625) den Kontrollarm ohne Diplomatie (626). Ab dort trägt
  Diplomatie nichts mehr zur Auflösung des Spiels bei.
- **Beim Block-als-ein-Spieler** überholt RUSH (0,037), die einzige Persona ohne Diplomatie, alle anderen.
  Ab dort ist Diplomatie ein Nachteil.

Der Abstand „lohnt sich Diplomatie" (beste diplomatische Persona gegen RUSH) fällt monoton:
8,0× (V-08) · 8,1× (60) · 5,6× (55) · 3,7× (50) · 2,7× (45) · 1,1× (ein Spieler).

**Deckel 50 ist der natürliche Landepunkt**, wenn die Schutzzone kleiner sein soll: „ein Block darf nicht
mehr als die halbe Galaxis halten" — und 50 ist zugleich exakt der faire Anteil eines Paares, das damit
genau auf der Linie steht statt darüber. Diplomatie lohnt sich dort noch klar (3,7×), die Zeitabläufe
liegen mit 568 unter dem Kontrollarm, und die Aufstände bei Verbündeten haben sich gegenüber heute
mehr als verdoppelt (1468 → 3674).

## 5. ⚠ Nicht ausgeliefert, und ein Stellknopf ist unberührt

Die Vorgabe bleibt V-08; `WRS_ABLATE=bloc_revolt_capped` schaltet die Regel ein. Grund: eine Verschiebung
von 8 Prozentpunkten bei den Zeitabläufen ist keine Fehlerbehebung, sondern eine Balance-Entscheidung.

**Der Deckel sitzt ungetunt genau auf der Siegschwelle (60 %).** Ein weicherer Deckel — etwa
`Siegschwelle × 1,15` ≈ 69 % — träfe denselben Fall (Trio bei 97,5 % → 69 %) und nähme dem Paar nichts
(65 % bleibt unter 69 %). Das ist der nächste Messpunkt, falls die Richtung stimmt, aber der Preis nicht.
