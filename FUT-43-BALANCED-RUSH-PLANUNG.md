# FUT-43 — Balanced/Rush-Taktik-Neuprofilierung

> Status: **Schritt 1 committed (Balanced-Fokus, 6→14 %). Restliche Identitäts-/Mechanik-Arbeit erkundet
> und bewusst verworfen — pure Aggression ist strukturell nicht tragfähig (s. Schlussfolgerung).** Der
> „pure Rush via Strukturumbau" ist als eigenes Projekt geparkt.
> Auslöser: Untersuchung „warum ist Balanced so schwach?" (Win% ~9 %).

## Diagnose (datenbelegt, 160-Spiele-Sim, 4P medium)

**Die Taktik-Identitäten waren vertauscht:**
- „**Rush**" spielte wie ein geduldiger Spätspiel-**Schneeballer**: Fighter-Anteil 23 % @ R10 → 36 % @ R300.
- „**Balanced**" spielte wie ein schlechter **Rush**: 36 % @ R25 (klare Frühführung) → 14 % @ R150 (Kollaps).

**Balanced-Versagensart — Über-Expansion ohne Halten:**
- Eliminiert **am häufigsten** (95/320), gewinnt **am seltensten** (28), Tod ~R178 (Mittelspiel).
- Netto-Territorium (Eroberungen − Verluste) pro Phase: **früh +2333** (doppelt so viel wie alle anderen),
  **Mitte −446** (einzige Taktik mit *negativem* Netto → wird zurückgerollt), spät +92.
- Überlebensrate: 98 % @ R75 → 68 % @ R150 → 46 % @ R300.

**Ursache (Code):** `_execute_balanced_mid` greift mit **mehreren gestapelten Pässen alle Gegner gleichzeitig**
an (koordinierter Angriff auf *alle* Feinde + Per-System-Fallback, bei dem jedes Frontsystem seinen nächsten
Feind angreift). → Multi-Front-Zersplitterung → dünn gehaltene Eroberungen → Mid-Kollaps.

**Warum Duell 64 % vs FFA 9 %:** Im 1:1 gibt es nur *eine* Front → „alle angreifen" = automatisch fokussiert.
Im 4er-FFA = drei Fronten gleichzeitig → Ausbluten. Rush bleibt durch **Einziel-Fokus** (Nemesis/schwächster)
auch im FFA konzentriert.

## Schritt 1 — Balanced bekommt Rushs Fokus ✅ (sim-validiert)
`_execute_balanced_mid`: koordinierter Angriff **und** Per-System-Fallback auf *einen* Owner gerichtet
(`bal_focus_owner` = Nemesis, sonst schwächster Gegner; `bal_focus_enemies` = dessen Systeme). Frontsysteme
verstärken eine Front statt jeweils zum eigenen Nachbarn abzuschwenken.

**Ergebnis (160 Spiele, gleiche Seeds wie Baseline):**

| | Baseline | Schritt 1 |
|---|---|---|
| Balanced | 6.2 % | **14.4 %** |
| Timeout | 37 % | **23 %** |
| Rush | 25 % | 32 % |
| Economy | 20 % | 21 % |
| Fortress | 12 % | 9 % |

Balanced mehr als verdoppelt, Patts stark gesenkt — Mechanismus bestätigt. **Neuer Ausreißer: Rush (32 %).**

## Umorientierung (2026-06-26): erst saubere DNA, dann tunen
EXP2 (Rush greift Nachbar statt global schwächsten an) war **balance-neutral** (R33, unverändert) → reine
Zielwahl ist nicht der Hebel. Erkenntnis (User): Rushs Stärke ist die *lean-fokussierte Aggression*, und
das ganze Roster (R33>E21>B14>F8) ist ein **monotones Aggressions-Gefälle** — kein RPS, weil Expansion/
Aggression mechanisch strikt belohnt wird. Eine Taktik *künstlich* zu nerfen behandelt das Symptom.

Gegen-Test: `CONQUEST_PRODUCTION_LOSS` 1→3 (Eroberung teurer machen) → **verschlechterte** alles (Balanced
14→9 %, Timeout 23→33 %, ⌀334 Runden). Grund: Eroberungs-Ökonomie zu nerfen bestraft die *Umwandlung*
Eroberung→Wirtschaft (trifft Balanced/Economy), nicht den reinen Aggressor (Rush nimmt Territorium, nicht
Produktionsrate). Lektion: Parameter erst tunen, wenn die Taktiken ihre DNA sauber ausdrücken.

`AI-DESIGN.md` ist dem Code treu (keine heimliche Verwässerung), aber zwei Tiefen-Probleme: (A) Balanceds
DNA ist selbst inkohärent („Aggressive Expansion + reaktive Verteidigung" ≠ „ausgewogen"); (B) alle Taktiken
sind *eine* Engine mit Garnison-/Ratio-Knöpfen + angeflanschten vorsichtigen Sicherheitsnetzen → muddy
Variationen statt distinkter Strategien.

### Verbindliche DNA (User-gelockt 2026-06-26)
1. **Rush** — *front-loaded* Aggressor: nächsten Nachbarn früh/hart eliminieren, Fragilität akzeptieren,
   kaum Ökonomie/Defense, verblasst spät. (Sicherheitsnetze abbauen.)
2. **Economy** — *Tech-Schneeball*: alles auf MAX upgraden, friedlich expandieren, Kämpfe meiden bis
   produktions-dominant, dann umsetzen.
3. **Fortress** — *Turtle*: Batterien/Schilde, halten + Konterstoß, Sieg durch Abnutzung (schon kohärent).
4. **Balanced** — *fokussierter, nachhaltiger Allrounder*: moderate Ökonomie + fokussiertes Einziel-Militär
   + Eroberungen halten; keine glaringe Schwäche (EXP1-Fokus ist Teil davon).
5. **Bomber** *(nur `SELECTABLE_TACTICS`)* — *Produktionsschaden-Disruptor*: bomberlastig, gewinnt durch
   Abnutzung/Moral-Immunität/Defense-Umgehung; FFA-Spoiler, daher nicht im Auto-Pool.

### Frühphase E1 — DNA-Overlay (statt erzwungener Homogenität)
Problem: Vor Feindkontakt sind alle Taktiken identisch (max. Expansion), weil Nicht-Maximal-Grabben =
sofort zurückfallen = verlieren. Lösung E1: geteilte Expansion bleibt (Überlebenszwang), aber ab kleiner
Basis (≥3 Systeme) legt jede Taktik eine *leichte* Signatur drüber: Economy upgradet ein sicheres Interior-
System; Fortress baut erste Frontier-Batterie; Bomber startet Bomber-Produktion; Rush expandiert Richtung
Feind und bricht bei **Erstkontakt sofort** zur Aggression ab; Balanced bleibt der neutrale Allrounder-Boden.
Echte divergente Frühstrategien (E2: Expansion mechanisch weniger dominant machen) bleiben der Tuning-Phase
vorbehalten.

## Experiment-Log (alle gegen dieselben Seeds: 16×10 = 160 Spiele, 4P medium, Seed 1000+w·50)

Ausgangs-Baseline (committeter Stand nach Schritt 1): **R32 / E21 / F9 / B14, Timeout 23 %**.

| # | Änderung | R | E | F | B | TO | Verdikt |
|---|----------|---|---|---|---|----|---------|
| Schritt 1 | Balanced Einziel-Fokus | 32 | 21 | 9 | **14** | 23 | ✅ **committed** (Balanced 6→14) |
| EXP2 | Rush Ziel: Nachbar statt schwächster | 33 | 21 | 8 | 14 | 23 | balance-**neutral** → verworfen |
| E1 | Frühphasen-DNA-Overlay | 23 | 23 | 9 | 13 | **31** | gemischt → verworfen |
| Rush-Rebuild | Sicherheitsnetze ab (rein aggressiv) | **8** | 20 | **27** | 24 | 21 | Identität ✓, aber **tot** → verworfen |
| Option C | + schlanke Front-Verteidigung (Garn. 6) | **7** | 20 | 29 | 22 | 21 | half nicht → verworfen |
| Mechanik: CONQUEST_PRODUCTION_LOSS 1→3 | | 9 | 18 | 10 | 9 | 33 | **verschlechtert** → zurück |
| Mechanik: DEFENDER_BONUS 1.5→1.3 | | 8 | 24 | 31 | 22 | 15 | half den Geduldigen → zurück |
| Mechanik: MAX_PRODUCTION_RATE 8→6 | | **5** | **27** | 29 | 22 | 16 | Economy stärker, Rush schwächer → zurück |

## Detaillierte Erkenntnisse

### E1 (Frühphasen-Overlay) — verworfen, aber lehrreich
- **Economy-Tech-Tint funktioniert** (verifiziert via Fighter-Trajektorie: @25 64 statt 67 Fighter = upgradet,
  @75 170 statt 148 = Tech zahlt sich aus). Economy drückt seine DNA jetzt früh aus → 21→23 %.
- **Rushs „front-loaded"-Tint ist ein No-op:** Erster Angriff auf einen Spieler unverändert ~Runde 25.
  **Grund: Rushs Angriffszeitpunkt ist durch die Feind-Entdeckung begrenzt** (FoW/Map-Distanz, ~R20-25),
  nicht durch das Expansions-Gate. Man kann keinen Feind angreifen, den man nicht gefunden hat. → Rushs
  Identität liegt nicht im *Wann*, sondern im *Wie* es kämpft.
- **Kosten:** Timeout 23→31 % (ökonomischere Meta zieht Spiele in die Länge). Netto nicht committbar.

### Rush-Rebuild (reiner Aggressor) — Identität erreicht, aber strukturell nicht tragfähig
- Entfernt: Fortress-Fallback bei `defensive_mode`, Consolidation bei Dominanz; Ziel = Nachbar.
  Verhaltens-Check: Rush spielt zu **90 % „rush"** (vorher mit „defensive"/„consolidation"-Phasen). ✓
- **Resultat R8 %** — der reine Aggressor wird im 4er-FFA gefarmt. Und: **Fortress springt auf 27-29 %** —
  der Turtle *dominiert* jetzt. Option C (schlanke Front-Verteidigung) half nicht (R7 %), weil Rushs
  Todesursache **nicht** das Doppel-Team ist, sondern fundamental: fokussierte Aggression zahlt sich nicht aus.
- **Schlüssel-Spannung (bewiesen):** Die Sicherheitsnetze **SIND es**, die Rush viabel machen — und genau
  sie verwässern die Identität. EXP2 (Netze behalten) = R33 viabel/mild; Rebuild (Netze ab) = R7 tot.
  Es gibt keinen Mittelweg, der *beides* liefert. Was als „Rush" mit 32 % gewann, war ein **getarnter
  disziplinierter Schneeballer**, kein Rush.

### Mechanik-Hebel (Strang B) — drei Versuche, alle verfehlt
Mit *sauberen* Identitäten lag das Roster bei **F29 / B22 / E20 / R7** — die freigelegte **Struktur-
Verzerrung**: das Spiel belohnt Geduld/Verteidigung, bestraft Aggression. Drei zielgerichtete globale Hebel:
1. **CONQUEST_PRODUCTION_LOSS ↑** bestraft die *Umwandlung* Eroberung→Wirtschaft → trifft Balanced/Economy,
   nicht den reinen Aggressor (nimmt Territorium, nicht Produktionsrate). Verschlechterte alles.
2. **DEFENDER_BONUS ↓** macht Angreifen leichter — half aber den *geduldigen* Angreifern (Economy/Fortress,
   die aus starker Basis zuschlagen), nicht dem Früh-Aggressor. Fortress sogar 29→31 %.
3. **MAX_PRODUCTION_RATE ↓** (Schneeball flachen) — Economy erreicht die niedrigere Decke *zuerst* und wird
   *stärker* (27 %), Rush schwächer (5 %).

**Muster (robust):** Jeder globale Hebel hilft entweder allen (die Geduldigen kapitalisieren besser) oder
direkt der Ökonomie. **Keine einzelne Konstante kehrt die „Geduld > Aggression"-Verzerrung um.**

## Schlussfolgerung (User-Entscheidung 2026-06-26)
Dies ist ein **wirtschaftszentriertes Spiel** — per Design legitim. Drei Taktiken (Economy, Fortress,
Balanced) haben saubere, viable Identitäten. **Pure Früh-Aggression ist strukturell nicht tragfähig**
(datenbelegt, 3 Mechanik-Hebel + 2 KI-Rebuilds). „Rush" als *reiner* Aggressor passt nicht — seine
erfolgreiche Identität ist der **disziplinierte, fokussierte Eroberer** (die 32 %-Version mit Sicherheits-
netzen). Den reinen Rush zu erzwingen erzeugt eine tote 7 %-Nicht-Taktik.

Eine echte Rush-Identität bräuchte einen **strukturellen Umbau** (anderes Früh-Ökonomie-Modell, Momentum-/
Anti-Snowball-Mechaniken) — **eigenes Design-Projekt, geparkt**, kein Konstanten-Tweak.

## Endstand
- ✅ **Behalten/committed:** Schritt 1 (Balanced-Fokus, 6→14 %) — der einzige durchgängige Netto-Gewinn.
- ↩️ **Verworfen (zurückgenommen):** EXP2, E1, Rush-Rebuild, Option C, alle drei Mechanik-Hebel.
- 🗺️ **Bleibender Wert:** vollständige, datenbelegte Landkarte — die Roster-Imbalance wurzelt in der
  *Spielstruktur*, nicht in KI-Bugs; 3/4 Taktiken können saubere Identitäten haben; die fünf DNA-Definitionen
  + E1-Idee stehen bereit, falls der strukturelle Umbau je angegangen wird.
- ⏸️ **Geparkt:** „pure Rush viabel machen" = struktureller Umbau (eigene Session, erst Konzept).
