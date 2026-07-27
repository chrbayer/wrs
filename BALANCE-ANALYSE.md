# Balance-Analyse: Weltraumschlacht

> Stand: 2026-02-18 -- Komplette Spielmechanik-Analyse unter Berucksichtigung von FUT-19 (Schildlinien) und FUT-20 (Raumstationen). Updates: Graduierte Stations-Sichtbarkeit (SS-09a), Stationszerstorungs-Verluste (SS-13a/38/39), Kampfberichte fur alle Station-Kampfe, Rebellenplaneten-Produktion (RB-12–14), Desertions-Mechanik + kein Defender-Bonus bei Rebellion (RB-15–16).

---

## 1. Aktuelle Mechaniken -- Parameterlandschaft

### 1.1 Produktionssystem

| Modus | Effekt pro Runde | Effektive Rate | Opportunity Cost |
|-------|-----------------|----------------|------------------|
| Fighter | +`prod_rate` Fighter | 1.0x | Keine |
| Bomber | +`prod_rate` Bomber alle 2 Runden | 0.5x (Schiffe/Runde) | 50% Produktionsverlust vs Fighter |
| Upgrade | +1 prod_rate nach `prod_rate` Runden | 0.0x (wahrend Upgrade) | Voller Produktionsausfall |
| Battery Build | +1 Batterie nach `battery_count+1` Runden | 0.0x (wahrend Bau) | Voller Produktionsausfall |

**Analyse:** Fighter-Produktion ist der effizienteste Modus fur sofortige Kampfkraft. Bomber haben durch die 1.5x Angriffskraft eine effektive Kampfkraft von 0.75x pro Runde verglichen mit Fightern (0.5 Produktionsrate x 1.5 Angriff). Allerdings sind Bomber durch ihre niedrigere Defense (0.67x) anfalliger. Die Rechtfertigung fur Bomber liegt im Produktionsschaden und der hoheren Effektivitat gegen Batterien (50% Resistenz gegen Batterie-Feuer).

### 1.2 Upgrade-ROI-Analyse

Ein Upgrade von Rate N auf N+1 kostet N Runden ohne Produktion.

| Start-Rate | Upgrade-Kosten (Runden) | Entgangene Fighter | Amortisation (Runden bis +1/Runde sich lohnt) | Gesamt bis Gewinn |
|------------|------------------------|--------------------|-------------------------------------------------|-------------------|
| 1 -> 2 | 1 | 1 | 1 | **2 Runden** |
| 2 -> 3 | 2 | 4 | 4 | **6 Runden** |
| 3 -> 4 | 3 | 9 | 9 | **12 Runden** |
| 4 -> 5 | 4 | 16 | 16 | **20 Runden** |
| 5 -> 6 | 5 | 25 | 25 | **30 Runden** |
| 6 -> 7 | 6 | 36 | 36 | **42 Runden** |
| 7 -> 8 | 7 | 49 | 49 | **56 Runden** |

**Fazit:** Upgrades bis Rate 4-5 sind in typischen Spiellangen (30-60 Runden) rentabel. Upgrades auf 6+ lohnen sich nur in sehr langen Spielen oder auf sicheren Hinterland-Systemen. Die Economy-AI-Taktik (Upgrade-Fokus bis avg >= 5) ist gut kalibriert.

### 1.3 Batterie-Investitionskosten

| Level | Bauzeit (Runden) | Kumulativ (Runden) | Entgangene Fighter (Rate 3) | Batterie-Kills pro Angriff |
|-------|-----------------|--------------------|-----------------------------|---------------------------|
| 0 -> 1 | 1 | 1 | 3 | 3 F oder 1.5 B |
| 1 -> 2 | 2 | 3 | 9 | 6 F oder 3 B |
| 2 -> 3 | 3 | 6 | 18 | 9 F oder 4.5 B |
| 3 -> 4 | 4 | 10 | 30 | 12 F oder 6 B |
| 4 -> 5 | 5 | 15 | 45 | 15 F oder 7.5 B |

Formel: `Batterie-Kills = battery_count x BATTERY_DAMAGE_PER_ROUND (3.0)`, gegen Bomber nur 50% effektiv.

**Analyse:** 5 Batterien kosten kumulativ 15 Runden Bauzeit (bei Rate 3 = 45 entgangene Fighter). Dafur zerstoren sie pro Angriffswelle 15 Fighter oder 7-8 Bomber. Bei MAX_FLEET_SIZE = 40 vernichten 5 Batterien 37.5% einer reinen Fighter-Welle. Das macht Batterien extrem stark gegen einzelne Wellen, aber Angreifer konnen mehrere Wellen nacheinander schicken (jede Welle trifft auf die gleichen Batterien).

**Batterie-ROI:** 5 Batterien "verdienen" sich bei jedem Angriff 15 Fighter-Aquivalente zuruck. Ab dem 3. abgewehrten Angriff (45 vernichtete Fighter) ist die Investition amortisiert.

**Schildlinien-Batterieunterstützung:** Verbundene Nachbarsterne feuern mit: `Nachbar-Batterien × Schilddichte × 0.5`. Bei 2 Nachbarn mit je 5 Batterien und Dichte 1.0 (120px): +5 effektive Batterien → 30 Kills/Welle statt 15. Bei Dichte 0.5 (185px): +2.5 → 22.5 Kills/Welle. Starke defensive Synergie, aber abhangig von kompakter Sternverteilung.

### 1.4 Kampfsystem

#### Erwartungswerte

| Szenario | Angreifer | Verteidiger | Erwarteter Sieger | Begrundung |
|----------|-----------|-------------|-------------------|------------|
| Gleichstarke Krafte | 20 F | 20 F | Verteidiger | DEFENDER_BONUS 1.5x |
| Numerische Uberlegenheit | 30 F | 20 F | Ausgeglichen | 30 x 1.0 vs 20 x 1.5 = 30 vs 30 |
| Kritische Uberlegenheit | 40 F | 20 F | Angreifer klar | 40 x 1.0 vs 20 x 1.5 = 40 vs 30 |
| Bomber-Angriff | 20F + 10B | 20F | Angreifer | Angriff: 20+15=35 vs 20x1.5=30 |
| Gegen Batterien (3) | 40 F | 10 F + 3 Bat | Angreifer knapp | 31 F nach Bat. vs 10 x 1.5 = 15 |
| Gegen max Batterien (5) | 40 F | 20 F + 5 Bat | Verteidiger | 25 F nach Bat. vs 20 x 1.5 = 30 |

#### Morale-Analyse

| Reisezeit (Runden) | Fighter-Moral | Effektive Angriffskraft (40 F) | Verlust vs volle Moral |
|---------------------|--------------|-------------------------------|------------------------|
| 1-2 | 100% | 40.0 | 0% |
| 3 | 80% | 32.0 | -20% |
| 4 | 60% | 24.0 | -40% |
| 5+ | 50% (Min) | 20.0 | -50% |

**Analyse:** Moral ist ein massiver Faktor. Ein Angriff uber 5+ Runden hat nur die halbe Fighter-Angriffskraft. Das begrenzt effektive Angriffsreichweite auf ~2-3 Systemdistanzen (300-750px bei Fightern). Bomber sind unaffektiert -- ihre 1.5x Angriffskraft bleibt uber jede Distanz erhalten, was Bomber fur Fernangriffe wertvoll macht.

#### Wellen-Splitting-Effekt

MAX_FLEET_SIZE = 40 bewirkt, dass grosse Armeen in 40er-Wellen aufgeteilt werden. Jede Welle trifft einzeln auf Batterien.

| Armee-Grosse | Wellen | Batterie-Verluste (5 Bat) | Uberlebende | Effizienz |
|-------------|--------|--------------------------|-------------|-----------|
| 40 | 1 | 15 | 25 | 62.5% |
| 80 | 2 | 30 | 50 | 62.5% |
| 120 | 3 | 45 | 75 | 62.5% |

Batterien skalieren linear -- sie werden nie ineffizienter. Das Wellen-Splitting verhindert Deathball-Strategien nicht komplett, erhoht aber die Batterie-Wirksamkeit drastisch im Vergleich zu einem System ohne Wellenbegrenzung.

**Moral-geordnete Wellen + Bomber-Spitze (C-20a, 2026-07-16):** Die Wellen werden nicht mehr aus einem globalen Moral-Durchschnitt gebildet, sondern aus den **einzelnen Ankunftsflotten-Moralen** (`merge_fleets_by_owner` → `morale_segments`), **höchste Moral zuerst** gepackt (`build_attack_waves`). Die führende (größte, zuerst kämpfende) Welle besteht damit aus den **frischesten** Schiffen. Innerhalb jedes Moral-Segments **führen die Bomber**, Fighter füllen die Welle auf 40 auf — die Bomber tragen ihren Produktions-/Batterie-Schlag früh und werden von den Fightern derselben Welle abgeschirmt (C-21); spätere Wellen sind reine Fighter. Jede Welle meldet ihre eigene fighter-gewichtete Moral. **Balance-Effekt (zweifach):** (1) massierte Angriffe aus mehreren, unterschiedlich weit gereisten Flotten schlagen mit frischer Spitze härter an statt über alle Wellen gemittelt; (2) Bomber konzentrieren sich in der Führungswelle → früherer Batterie-Abbau, mehr durchkommende Bomber.

**A/B-Sim-Verdikt (2026-07-16, gepaarte Seeds, je 640 Spiele, RUSH/FORTRESS/BALANCED/ECONOMY, medium, dom60, contested+marauders an; Messung per temporärem Legacy-Schalter, nach Verabschiedung entfernt):**

| Taktik | Alt (flach) | Neu (C-20a) | Δ |
|--------|-------------|-------------|-----|
| Balanced | 25,3 % | **30,3 %** | +5,0 |
| Rush | 28,1 % | 28,4 % | +0,3 |
| Economy | 25,8 % | 23,3 % | −2,5 |
| Fortress | 18,3 % | **15,5 %** | −2,8 |

Timeout unverändert (16/640 = 2,5 % in beiden), Ø-Rundenlänge unverändert (151,9 → 151,4). SE ≈ 1,7 pp (gepaart schärfer), also sind +5,0 (Balanced) und −2,8 (Fortress) echt. **Deutung:** Die Bomber-Spitze bricht Batterie-Verteidigung früher → **Fortress (Turtle) verliert**, **Balanced (kombinierte Waffen) gewinnt**; reine Aggression (Rush) unverändert. Der Taktik-Spread weitet sich leicht (9,8 → 14,8 pp), Fortress wird klar schwächste Taktik.

**Kompensation `BATTERY_WAVE_DECAY 0,2→0,12` (gleiche gepaarte Seeds, 640 Spiele):** Spätere Wellen treffen wieder auf mehr Batteriefeuer, was die Bomber-Penetration teilweise ausgleicht.

| Taktik | Alt (flach, 0,2) | C-20a (0,2) | **C-20a + 0,12** |
|--------|-----|-----|-----|
| Balanced | 25,3 % | 30,3 % | 26,4 % |
| Rush | 28,1 % | 28,4 % | 29,2 % |
| Economy | 25,8 % | 23,3 % | 24,5 % |
| Fortress | 18,3 % | 15,5 % | **19,1 %** |
| Timeout | 2,5 % | 2,5 % | **0,8 %** |

**Ergebnis: bestes aller Läufe.** Fortress zurück auf 19,1 % (sogar über Alt), Balanced auf gesunde 26,4 %, Spread nur **10,1 pp** (≈ Alt 9,8, viel enger als C-20a 14,8) — und Timeout **halbiert+ auf 0,8 %** (Batterien entscheiden Nachzügler-Wellen klarer). **Verabschiedet: C-20a behalten + `BATTERY_WAVE_DECAY = 0,12`** — das realistische Wellen-Modell mit gesündester Taktik-Parität. (Kein Stations-/Schild-/Raid-Signal in diesen Heuristik-Läufen — gemessen wird reine Batterie-Penetration; Fortress *nutzt* Schilde bereits in 97 % der Spiele + ~19 Batterien, ist also nicht schild-unterversorgt, sondern strukturell durch die Dominanz-Siegbedingung gedeckelt.)

### 1.5 Rebellions-Mechanik

**Trigger:** Power Score eines Spielers > Durchschnitt × 1.3 (gewichtete Summe: Systemanzahl × 4.0, Kampfkraft × 0.1, Produktion × 0.5).

**Formel:** `effective_chance = (power_ratio − 1.3) × 0.3 × size_factor × (1 − battery_reduction)`

`size_factor = production_rate_system / Ø_production_rate_player` — große Systeme rebellieren wahrscheinlicher als kleine.

**Beispiel (4 Spieler, 35 Systeme, Ø-Produktionsrate 5):**
- Kleines System (Rate 2, size_factor 0.4): Bei power_ratio 1.5: 6% × 0.4 = **2.4%**
- Durchschnittssystem (Rate 5, size_factor 1.0): Bei power_ratio 1.5: **6%**; bei 2.0: **21%**
- Großes System (Rate 10, size_factor 2.0): Bei power_ratio 1.5: 6% × 2.0 = **12%**; bei 2.0: **42%**

**Rebellionsstärke:** `prod_rate × 3` neutrale Fighter + desertierte Garrison-Fighter, ohne Defender-Bonus.

**Desertion (RB-15):** `floor(garrison_f × clamp((power_ratio - 1.3) × 0.5, 0, 0.5))` Fighter laufen über (Bomber bleiben loyal). Bei power_ratio 1.5: 10% desertieren. Bei power_ratio 2.0: 35%. Cap: 50%.

**Kein Defender-Bonus (RB-16):** Rebellen sind Einheimische — kein 1.5×-Heimvorteil für die Garnison.

| System-Rate | Rebel-Fighter base | + Deserteure (10%) | Gesamt vs. 18F Garnison |
|-------------|-------------------|--------------------|------------------------|
| 1 | 3 | +2 | 5 vs 18 |
| 3 | 9 | +2 | 11 vs 18 |
| 5 | 15 | +2 | 17 vs 18 |
| 8 | 24 | +2 | 26 vs 18 |

**Neue Dynamik: Rebellenplaneten produzieren Fighter (2026-02-18)**

Nach einer erfolgreichen Rebellion (is_rebel = true) produziert das System jede Runde Fighter:

| Runde nach Rebellion | Produktion (bei Rate 5) | rebel_decay | Effektive Rate |
|---------------------|------------------------|-------------|----------------|
| 1 | 5 F/Runde | 0 | 5 |
| 2 | 3 F/Runde | 2 | 3 |
| 3 | 1 F/Runde | 4 | 1 (Untergrenze) |
| 4+ | 1 F/Runde | 6+ | 1 (gedeckelt) |

**Strategische Implikation:** Ein Rebellenplanet ist anfangs gefährlicher als ein normaler Neutralplanet, beruhigt sich aber von selbst. Je schneller der dominante Spieler zurückerobert, desto weniger Fighter haben sich angesammelt. Bei Rückeroberung: -2 Produktionspunkte (statt -1) als dauerhafter Kriegsschaden.

**Fazit:** Rebellion ist ein effektiver Snowball-Bremser. Durch Desertion + keinen Defender-Bonus werden auch gut besetzte Systeme angreifbar, wenn der Spieler zu stark dominiert. Bomber-Garnisonen bieten natürliche Stabilität gegen Rebellion. Dominante Spieler müssen schnell reagieren und zahlen dauerhaft mehr Produktionskraft für Rückerobern.

**Batterien als Rebellionsschutz -- Kosten-Nutzen:**
- 1 Batterie: 1 Runde Bau, -20% Rebellionschance
- 2 Batterien: 3 Runden kumulativ, -40% Rebellionschance
- 3 Batterien: 6 Runden kumulativ, -60% Rebellionschance
- 5 Batterien: 15 Runden kumulativ, -100% (immun)

---

## 2. AI-Taktik-Analyse

### 2.1 Taktik-Profile

| Taktik | Starke | Schwache | Optimale Phase |
|--------|--------|----------|----------------|
| **Rush** | Schnelle Expansion, Zahlenuberlegenheit | Keine Upgrades, keine Batterien, keine Bomber | Fruhes Spiel |
| **Fortress** | Starke Verteidigung, Upgrades im Hinterland | Langsame Expansion, passiv gegen Feinde | Mittleres/Spates Spiel |
| **Economy** | Hohe Produktion langfristig | Verletzlich in fruhen Phasen | Spates Spiel |
| **Bomber** | Produktionsschaden, hohe Angriffskraft | Langsame Produktion, langsame Flotten | Mittleres Spiel |
| **Balanced** | Flexibel, moderater Batterie-Bau | Kein klarer Vorteil, "Master of None" | Alle Phasen |

### 2.2 Taktik-Matchups (theoretisch)

| Angreifer vs Verteidiger | Rush | Fortress | Economy | Bomber | Balanced |
|--------------------------|------|----------|---------|--------|----------|
| **Rush** | 50/50 | Schlecht | Gut | Neutral | Neutral |
| **Fortress** | Gut | Stalemate | Neutral | Schlecht | Neutral |
| **Economy** | Schlecht | Neutral | 50/50 | Neutral | Neutral |
| **Bomber** | Neutral | Gut | Neutral | 50/50 | Neutral |
| **Balanced** | Neutral | Neutral | Neutral | Neutral | 50/50 |

**Schlusselmatchups:**
- **Rush vs Economy:** Rush gewinnt fruh durch numerische Uberlegenheit bevor Economy-Upgrades greifen
- **Fortress vs Bomber:** Bomber haben 50% Batterie-Resistenz und verursachen Produktionsschaden -- idealer Gegenpart zur Festungsstrategie
- **Rush vs Fortress:** Fortress hat Batterien + Verteidigungsbonus, Rush kann nicht effizient angreifen

### 2.3 AI-Verhaltensanalyse

**Schwachstellen im aktuellen AI-Code:**

1. **Fehlende Koordination:** Jedes System sendet unabhangig Flotten. Keine koordinierten Doppelangriffe auf ein Ziel.
2. **Keine Flottensammlung:** AI sendet immer sofort, statt auf einem System zu sammeln und als grossere Kraft zuzuschlagen.
3. **Statische Garnisonstarke:** `min_garrison = 4-10` ist fix, unabhangig von Bedrohungslage.
4. **Keine Bomber-Nutzung ausser Bomber-Taktik:** Rush, Fortress, Economy ignorieren Bomber komplett.
5. **Kein Risikomanagement:** AI beachtet keine Rebellion-Gefahr, baut keine praventiven Batterien.

---

## 3. Balance-Bewertung: Aktueller Zustand

### 3.1 Symmetrie & Fairness

| Aspekt | Bewertung | Kommentar |
|--------|-----------|-----------|
| Startpositionen | Gut | Greedy-Maximum-Distanz + Kompensation durch 1-Hop + 2-Hop Nachbar-abhängige Startfighter |
| Produktionsraten | Fair | Zufall (1-5), aber alle Spieler starten mit Rate 3 |
| Fog of War | Gut | Gleiche Sichtweite, Memory-System verhindert totale Blindheit |
| Kampfsystem | Ausbalanciert | DEFENDER_BONUS 1.5x bevorzugt Verteidigung angemessen |

### 3.2 Strategische Spannung

| Spannung | Status | Kommentar |
|----------|--------|-----------|
| Offense vs Defense | **Gut** | Batterien + Verteidigungsbonus vs Bomber + numerische Uberlegenheit |
| Expansion vs Konsolidierung | **Gut** | Rebellion bremst Uber-Expansion, Upgrades belohnen Konsolidierung |
| Fighter vs Bomber | **Akzeptabel** | Fighter effizienter in Produktion, Bomber besser gegen Batterien und fur Fernangriffe |
| Kurz- vs Langstrecke | **Gut** | Moral-Malus bestraft Fernangriffe, Bomber als Alternative |

### 3.3 Bekannte Balance-Probleme

1. **Deathball immer noch stark:** Trotz Wellen-Splitting konnen 120+ Fighter jedes System uberrollen. Batterien verzogern, stoppen aber nicht.
2. **Turtling schwer zu brechen:** 5 Batterien + hohe Garnison = fast uneinnehmbar. Bomber sind der einzige Counter, aber schwierig zu produzieren und langsam.
3. **Keine territoriale Kontrolle:** Flotten konnen frei uberall hinreisen. Kein Konzept von "Frontlinien" oder "Hinterland" ausser durch Sichtweite.
4. **Late-Game Stalemate:** Wenn zwei Spieler gleich stark sind und Batterien haben, kommt es oft zum Stillstand.

---

## 4. Impact-Analyse: FUT-19 (Schildlinien)

### 4.1 Neue strategische Dimension

Schildlinien transformieren das Spiel fundamental von "Punkt-Verteidigung" zu "Territorial-Verteidigung":

```
VORHER:                          NACHHER:
Systeme sind isolierte Punkte    Systeme bilden vernetzte Verteidigungslinien

[A]  [B]  [C]                   [A]===SCHILD===[B]===SCHILD===[C]
 |    |    |                     |    Gebiet    |    Gebiet    |
[D]  [E]  [F]                   [D]===SCHILD===[E]===SCHILD===[F]
                                      Ring = +25% innere, +12% Ring
```

### 4.2 Shield-Density-Analyse

`shield_density = 1.0 - (distance - 120) / (250 - 120)`

| Distanz (px) | Density | Effektive Starke | Bewertung |
|-------------|---------|------------------|-----------|
| 120 (min) | 1.00 | Maximum | Undurchdringlich bei hohen Batterien |
| 150 | 0.77 | Hoch | Starke Schildlinie |
| 180 | 0.54 | Mittel | Nutzbare Verteidigung |
| 200 | 0.38 | Schwach | Geringe Attrition |
| 220 | 0.23 | Sehr schwach | Kaum Wirkung |
| 250 (max) | 0.00 | Keine | Wirkungslos |

**Fazit:** Nur Systempaare im Bereich 120-180px bilden effektive Schildlinien. Das bevorzugt naturlich kompakte Reiche mit eng beieinander liegenden Systemen.

### 4.3 Blockade-Analyse

Blockade tritt ein wenn `min(bat_a, bat_b) x density >= 2.5` (Fighter) bzw. `>= 5.0` (Bomber).

| Batterien (min) | Density fur Fighter-Blockade | Distanz (px) | Density fur Bomber-Blockade | Distanz (px) |
|-----------------|-----------------------------|--------------|-----------------------------|--------------|
| 2 | 1.25 (unmoglich) | -- | 2.5 (unmoglich) | -- |
| 3 | 0.83 -> ~142px | 142 | 1.67 (unmoglich) | -- |
| 4 | 0.63 -> ~168px | 168 | 1.25 (unmoglich) | -- |
| 5 | 0.50 -> ~185px | 185 | 1.00 -> 120px | 120 |

**Kritische Erkenntnis:** Fighter-Blockade ist ab 3 Batterien/System bei kurzen Distanzen erreichbar. Bomber konnen nur bei maximalen Batterien und minimaler Distanz blockiert werden. **Bomber sind der primare Counter gegen Schildlinien.**

### 4.4 Attrition-Analyse

Attrition: `(bat_a + bat_b) x density x SHIELD_DAMAGE_FACTOR (0.04) x ship_count`

| Batterien (Summe) | Density | Verluste (40 Fighter) | Verluste (40 Bomber, 50% Resistenz) |
|-------------------|---------|----------------------|-------------------------------------|
| 4 (2+2) | 1.0 | 6.4 (16%) | 3.2 (8%) |
| 6 (3+3) | 0.77 | 7.4 (18.5%) | 3.7 (9.3%) |
| 8 (4+4) | 0.54 | 6.9 (17.3%) | 3.5 (8.6%) |
| 10 (5+5) | 1.0 | 16.0 (40%) | 8.0 (20%) |
| 10 (5+5) | 0.50 | 8.0 (20%) | 4.0 (10%) |

**Analyse:** Schildlinien verursachen 10-40% Verluste pro Durchquerung, abhangig von Batterien und Density. Bei maximalen Batterien und minimaler Distanz verliert eine Fighter-Flotte 40% ihrer Starke -- und trifft dann noch auf die lokalen Batterien (weitere 15 Kills) und die Garnison (mit 1.5x Bonus). **Defense-in-Depth wird extrem machtig.**

### 4.5 Ring-Bonus-Analyse

Geschlossene Ringe gewahren: innere Sterne +25%, Ring-Sterne +12% Produktionsbonus.

**Beispiel -- Ring aus 4 Systemen (Rate 5), 1 innerer Stern (Rate 4):**

| System | Basis-Rate | Bonus | Effektive Rate | Zusatzliche Fighter/Runde |
|--------|-----------|-------|----------------|--------------------------|
| Ring A | 5 | +12% | 5.6 -> 5 (+0.6 Uberlauf) | ~0.6 |
| Ring B | 5 | +12% | 5.6 | ~0.6 |
| Ring C | 5 | +12% | 5.6 | ~0.6 |
| Ring D | 5 | +12% | 5.6 | ~0.6 |
| Inner X | 4 | +25% | 5.0 | +1.0 |

Da Produktionsraten ganzzahlig sind, muss der Bonus entweder abgerundet oder als Fliesskomma-Produktion implementiert werden. Bei Rundung auf Integer ware der Ring-Bonus erst bei hoheren Raten spurbar (Rate 8 + 25% = 10, effektiv +2).

**Empfehlung:** Bonus als zusatzliche Fighter-Produktion (fraktional akkumuliert, ahnlich Bomber-Batch-System) implementieren, nicht als permanente Ratenerhohung.

### 4.6 Investitionskosten vs Ertrag

**Kosten einer Schildlinie (2 Systeme, je 2 Batterien, Aktivierung):**
- 2x 3 Runden Batterie-Bau = 6 Runden Produktionsausfall pro System
- 2 Runden Aktivierung (beide blockiert) = 2 Runden Produktionsausfall pro System
- Gesamt: 8 Runden Produktionsausfall pro System, 16 Runden-Aquivalent total
- Bei Rate 3: 48 entgangene Fighter

**Ertrag:**
- Jede feindliche 40er-Welle verliert ~6-16 Fighter beim Durchqueren
- Blockade ab 3 Batterien/System bei kurzer Distanz
- Komplett-Blockade fur Fighter bei 5+5 Batterien

**Amortisation:**
- Bei 6 Fighter-Verlust pro Welle: ~8 abgewehrte Wellen bis Amortisation (unwahrscheinlich)
- Der wahre Wert liegt in der **Abschreckungswirkung** und **Routenkontrolle**, nicht in den absoluten Kills

---

## 5. Impact-Analyse: FUT-20 (Raumstationen)

### 5.1 Kosten-Analyse

| Komponente | Kosten (FA) | Baurunden | Minimum Lieferzeit |
|------------|------------|-----------|---------------------|
| Station | 24 FA | 3 | 5-10 Runden (Produktion + Reise) |
| Batterie 1 | 4 FA | 1 | 2-3 Runden |
| Batterie 2 | 8 FA | 2 | 3-5 Runden |
| **Voll ausgebaut** | **36 FA** | **6** | **10-18 Runden** |

**Vergleich:** 36 Fighter-Aquivalente = 36 Fighter oder 18 Bomber. Ein Rate-5-System braucht ~7 Runden um 36 Fighter zu produzieren. Die Station hat keinen direkten Kampfwert (keine Produktion), ihre Starke liegt in der **Positionierung**.

### 5.2 Strategischer Wert

**Offensiver Wert:**
- Station hinter feindlicher Schildlinie platziert -> Flotten konnen feindliche Systeme ohne Schildkreuzung angreifen
- Staging-Punkt: Flotten sammeln sich auf Station -> Angriff mit voller Moral (kurze Distanz)
- Eliminiert Fighter-Moral-Malus fur Fernangriffe

**Defensiver Wert:**
- Schliesst Lucken im Schildnetzwerk
- Passiver Scan uber volle Sichtweite (250px, deckt Lucken zwischen Sternen ab)

**Zerstorungskosten (SS-13a):**
Angreifende Schiffe, die eine Station erfolgreich zerstoren, gehen ebenfalls verloren (kein Ruckkehr-Ziel). Das macht Stationsangriffe grundsatzlich teurer als Systemangriffe:
- Angreifer verliert **alle uberlebenden Schiffe** zusatzlich zu den Kampfverlusten
- Ein 40-Fighter-Angriff auf eine garnisonslose Station kostet 40 Fighter (selbst bei null Gegenwehr)
- Gegen Batterien: Batterie-Kills + alle Uberlebenden verloren = 100% Verlustrate
- **Balance-Implikation:** Stationen als "Honeypot" -- Angreifer muss abwagen, ob Zerstorung die Totalverluste wert ist

### 5.3 Sichtbarkeits-Dynamik (Graduierte Sichtbarkeit, SS-09a)

Stationen sind nicht binär sichtbar/unsichtbar, sondern haben eine **Waffen-Signatur**, die proportional zur Garnisonsgrosse wachst:

**Waffen-Signatur:** `signature_range = garrison_size × STATION_SIGNATURE_PER_SHIP (10px)`
**Bau-Signatur:** `STATION_BUILD_SIGNATURE = 30px` (ab build_progress >= 1)

| Garnison | Signatur-Reichweite | Taktische Bedeutung |
|----------|--------------------|--------------------|
| 0 Schiffe | 0px | Unsichtbar (nur passiver Scan entdeckt) |
| 1-5 Schiffe | 10-50px | Praktisch unsichtbar |
| 10 Schiffe | 100px | Von nahen Sternen/Stationen entdeckbar |
| 20 Schiffe | 200px | Von den meisten Nachbarsternen entdeckbar |
| 30+ Schiffe | 300px+ | Grossflachig sichtbar, kaum zu verbergen |
| Im Bau | 30px | Minimale Bau-Signatur, schwer entdeckbar |

| Scan-Methode | Reichweite | Zuverlassigkeit | Kosten |
|--------------|-----------|-----------------|--------|
| Passiver Scan (Sterne) | STATION_PASSIVE_SCAN_RANGE (200px) | 100% | Kostenlos |
| Passiver Scan (Stationen, operativ) | MAX_SYSTEM_DISTANCE (250px) | 100% | 1 Station-Slot |
| Passiver Scan (Stationen, im Bau ≥2/3) | 125px (50% von 250px) | 100% | 1 Station-Slot |
| Waffen-Signatur | garrison × 10px | Proportional zur Starke | Tarnung verloren |
| Bau-Signatur | 30px | Nur wahrend Bau | Gering |
| Flotten-Scan (25+ Schiffe) | 60px | Situativ | Flotte muss vorbei |
| Flotten-Scan (6-24 Schiffe) | 3-57px | Gering | Flotte muss nah vorbei |

**Analyse:** Die graduierte Sichtbarkeit schafft ein fundamentales Dilemma: **Starke vs Tarnung**. Eine leere Station ist unsichtbar, aber nutzlos im Kampf. Eine voll garnisierte Station (30+ Schiffe) ist kampfstark, aber weit sichtbar. Das erzwingt taktische Entscheidungen:

- **Stealth-Staging:** Station leer halten, Fighter erst kurz vor Angriff schicken (Just-in-Time). Risiko: Fighter unterwegs sichtbar, Ankunftszeit kostet Uberraschung.
- **Forward Operating Base:** Station permanent garnisieren. Vorteil: sofortige Einsatzbereitschaft. Nachteil: Signatur verrat Position.
- **Bau-Phase:** STATION_BUILD_SIGNATURE = 30px ist sehr gering -- Station im Bau ist praktisch nur durch passiven Scan (Stern/Station in <30px Nahe) oder Zufall entdeckbar.

**Balance-Implikation:** Die Signatur-Mechanik verhindert "unsichtbare Festungen" (eine Station mit 40 Garnison hat 400px Signatur -- praktisch kartenweit sichtbar) und belohnt taktische Zuruckhaltung bei der Garnisonierung.

### 5.4 Kettenbau-Reichweite

| Stationen | Max Reichweite | Kostet Slots | Risiko |
|-----------|---------------|-------------|--------|
| 1 | 250px | 1/3 | Gering |
| 2 (Kette) | 500px | 2/3 | Mittel |
| 3 (Kette) | 750px | 3/3 | Hoch (alle Slots) |

Bei 750px maximaler Kettenreichweite kann ein Spieler fast die gesamte Karte erreichen. Allerdings bindet das alle 3 Station-Slots und erfordert 72 FA (3 x 24) an Baumaterial -- eine massive Investition.

---

## 6. Interaktionsmatrix: Alle Mechaniken

### 6.1 Synergien und Konflikte

```
                     Fighter  Bomber  Batterie  Upgrade  Schild  Station  Rebellion
Fighter              --       Neutral  Counter   Neutral  Counter  Neutral  Garnison
Bomber               Neutral  --       50%Res    Neutral  50%Res   Baumat.  Irrelevant
Batterie             Counter  Schwach  --        Konflikt Voraus.  Voraus.  Reduktion
Upgrade              Neutral  Neutral  Konflikt  --       Neutral  Neutral  Irrelevant
Schildlinie          Counter  Schwach  Synergie  Bonus    --       Synergie Bricht
Raumstation          Neutral  Baumat.  Moglich   Nein     Synergie --       Immun
Rebellion            Verlust  Verlust  Schutz    Neutral  Bricht   Immun    --
```

### 6.2 Kritische Interaktionen

| Interaktion | Effekt | Balance-Implikation |
|-------------|--------|---------------------|
| Batterien + Schildlinien + Wellen-Split | Dreifach-Verteidigung: Schildverluste -> Batterie-Kills -> Kampf mit Bonus | **Potenziell zu stark** |
| Bomber + Schildlinien | 50% Resistenz -> Bomber als Schild-Durchbrecher | **Gut balanciert** -- gibt Bomber klare Rolle |
| Rebellion + Schildlinien | Rebellion kann Schildlinie brechen (Batterien fallen unter 2) | **Gut** -- verhindert unverwundbare Festungen |
| Rebellion + Produktion | Rebellenplanet produziert Fighter (abklingend) -> Zeitdruck + dauerhafter -2 Prod.-Malus bei Rückeroberung | **Gut** -- verschärft Anti-Snowball ohne Überhang |
| Stationen + Schildlinien | Station hinter Schild -> Umgehung der Verteidigung | **Kerndesign** -- Counter gegen Turtle |
| Moral + Schildlinien | Geschwachte Fighter treffen auf Schild -> doppelte Bestrafung | **Potenziell zu hart** fur Fernangriffe |
| Station + Moral | Station als Staging-Punkt -> volle Moral fur kurze Angriffe | **Gut** -- Counter gegen Moral-Malus |
| Station + Zerstorungsverluste | Angreifer verliert alle Uberlebenden bei Stationszerstorung | **Gut** -- Stationen als "teures Ziel" |
| Signatur + Garnison | Grosse Garnison = hohe Sichtbarkeit, Tarnung vs Kampfkraft | **Gut** -- erzwingt taktische Abwagung |

---

## 7. Szenarioanalyse: Spielphasen mit FUT-19/20

### 7.1 Fruhes Spiel (Runde 1-10)

**Aktuelle Mechanik:** Alle expandieren aggressiv zu neutralen Systemen. Startfighter-Kompensation sorgt fur faire Ausgangslage.

**Mit FUT-19/20:** Unverandert. Schildlinien erfordern min. 2 Batterien (fruuhestens ab Runde 3 verfugbar), Stationen kosten 24 FA (zu teuer in dieser Phase). Fruhes Spiel bleibt rush-orientiert.

### 7.2 Mittleres Spiel (Runde 10-30)

**Aktuelle Mechanik:** Grenzen stabilisieren sich, erste Kampfe um neutrale/feindliche Systeme, Produktions-Upgrades beginnen.

**Mit FUT-19/20:**
- **Fortress/Balanced:** Beginnen Batterien zu bauen (Runde 10-15), konnen erste Schildlinien aktivieren (Runde 15-20)
- **Economy:** Upgrades-first, spater Batterien fur Rebellionsschutz
- **Rush:** Hat keine Batterien, kann aber durch schiere Zahlen Schildlinien uberwaltigen
- **Bomber:** Beginnt Bomber-Produktion, idealer Zeitpunkt um Schildlinien zu durchbrechen

**Neues strategisches Element:** Spieler mussen entscheiden: **"Baue ich Schildlinien oder nutze ich die Ressourcen fur Angriff?"** -- signifikante Opportunity-Cost (16 Runden-Aquivalent pro Linie).

### 7.3 Spates Spiel (Runde 30+)

**Aktuelle Mechanik:** Stalemates wenn Spieler gleich stark, Snowball wenn einer dominiert (gebremst durch Rebellion).

**Mit FUT-19/20:**
- **Schildlinien** definieren klare Frontlinien und Territorien
- **Stalemate-Breaker:** Stationen ermoglichen Flankenangriffe hinter Schildlinien
- **Ringe** gewahren Produktionsbonus -> belohnen territoriale Kontrolle
- **Rebellionen** konnen Schildlinien brechen -> unerwartete Offnungen

**Neues Late-Game-Pattern:**
1. Spieler A baut Schildwall
2. Spieler B baut Station hinter dem Wall (Bau-Signatur 30px, fast unsichtbar)
3. Spieler B schickt Garnison zur Station -- ab ~20 Schiffen Signatur 200px, Entdeckungsgefahr steigt
4. Spieler A muss Scan-Lucken schliessen oder Garnisonen im Hinterland halten
5. Spieler B greift von Station aus an -- Stationszerstorung kostet Spieler A **alle** angreifenden Schiffe
6. Schildlinie wird durch Eroberung eines Endpunkts gebrochen
7. Spieler A muss neue Verteidigung aufbauen

**Neues Dilemma fur Stations-Angriffe:** Die Zerstorung einer feindlichen Station kostet alle uberlebenden Angreifer. Spieler muss abwagen: Station zerstoren (teuer, aber sicher) oder Station ignorieren und direkt Systeme angreifen (riskant, feindliche Station bleibt aktiv).

---

## 8. Balance-Risiken und Empfehlungen

### 8.1 Risiko: Turtle-Meta

**Problem:** Schildlinien + Batterien + Verteidigungsbonus konnen Verteidigung uberproportional begunstigen. Ein Spieler mit einem kompakten Reich, 5 Batterien auf allen Systemen und Schildlinien konnte praktisch unbesiegbar werden.

**Gegengewichte im aktuellen Design:**
- Bomber: 50% Schild-Resistenz, Produktionsschaden
- Rebellion: Bricht Schildlinien, zwingt zu Garnisonierung
- Stationen: Umgehen Schildlinien komplett
- Max 2 Strukturen: Begrenzt Schildnetzwerk-Ausdehnung
- Aktivierungskosten: 2 Runden x 2 Systeme = signifikanter Produktionsverlust

**Bewertung:** Die Counter sind vorhanden aber **nicht stark genug quantifiziert**. Empfehlung:

| Empfehlung | Prioritat | Begrundung |
|------------|----------|------------|
| SHIELD_DAMAGE_FACTOR auf 0.03 statt 0.04 testen | Mittel | 4% konnte bei 10 Batterien (40%) zu viel sein |
| Bomber-Resistenz auf 40% statt 50% erhohen | Niedrig | Nur wenn Bomber zu schwach gegen Schilde |
| Max Strukturen auf 3 erhohen | Niedrig | Nur wenn 2 zu restriktiv fur grosse Reiche |

### 8.2 Risiko: Bomber-Pflicht

**Problem:** Wenn Schildlinien zu stark sind, werden Bomber zur Pflicht fur jeden Angriff. Das reduziert strategische Vielfalt.

**Empfehlung:** Schildlinien sollten **verzogernd** wirken, nicht **verhindernd**. Die Blockade-Schwellwerte sind hier entscheidend:
- Fighter-Blockade bei min x density >= 2.5 ist erreichbar ab 3 Batterien / 142px
- Das konnte zu haufig vorkommen

**Alternative:** Blockade-Schwellwert auf 3.0 erhohen -> nur bei 4+ Batterien und kurzer Distanz.

### 8.3 Risiko: Stalemate-Vertiefung statt -Losung

**Problem:** Schildlinien konnten Stalemates verstarken statt sie aufzulosen, wenn beide Seiten Schildwalle bauen.

**Gegenargument:** Stationen (FUT-20) sind explizit als Stalemate-Breaker designed. Ein Spieler, der hinter dem feindlichen Schild eine Station errichtet, erzwingt eine Reaktion.

**Empfehlung:** FUT-19 und FUT-20 **mussen zusammen** implementiert werden. FUT-19 allein wurde das Turtle-Meta massiv verstarken.

### 8.4 Risiko: AI-Uberforderung

**Problem:** AI muss Schildlinien-Aktivierung, Pfad-Vermeidung, Stations-Bau, Scan-Management und Schildlinien-Durchbruch verstehen. Das ist komplex.

**Empfehlung:** Schrittweise AI-Erweiterung:
1. **Phase 1:** AI meidet Pfade durch feindliche Schildlinien (Pfadkosten-Berechnung)
2. **Phase 2:** AI baut Schildlinien an Frontlinien (Fortress-Taktik priorisiert)
3. **Phase 3:** AI baut Stationen (Rush: offensiv, Fortress: defensiv)
4. **Phase 4:** AI reagiert auf feindliche Stationen (Scan + Zerstorung)

### 8.5 Risiko: Signatur-Tuning

**Problem:** `STATION_SIGNATURE_PER_SHIP = 10px` konnte zu niedrig oder zu hoch sein:
- **Zu niedrig:** Stationen mit 20+ Garnison bleiben unsichtbar -> "unsichtbare Festungen" dominieren
- **Zu hoch:** Jede Garnison verrat die Station sofort -> Stealth-Aspekt verliert Bedeutung

**Analyse:** Bei 10px/Schiff ist eine 20-Fighter-Garnison bei 200px sichtbar, was dem passiven Scan-Radius von Sternen entspricht. Das bedeutet: eine moderat garnisierte Station wird von Nachbarsternen (typische Distanz 150-250px) mit hoher Wahrscheinlichkeit entdeckt. Nur leere oder schwach garnisierte Stationen (<10 Schiffe) bleiben verborgen.

**STATION_BUILD_SIGNATURE = 30px** ist bewusst niedrig gehalten. Nur Sterne/Stationen in unmittelbarer Nahe (<30px) entdecken eine Station im Bau. Das ermoglicht verdeckten Stationsbau in Lucken des feindlichen Scan-Netzwerks, was strategisch gewunscht ist.

**Empfehlung:** 10px/Schiff als Startwert beibehalten, durch Playtesting validieren. Wenn "Just-in-Time"-Garnisonierung (Schiffe erst kurz vor Angriff schicken) zu dominant wird, auf 15-20px erhohen.

### 8.6 Risiko: Kleine vs grosse Reiche

**Problem:** Das Design bevorzugt explizit kleine, kompakte Reiche (kurze Distanzen = starke Schilder, 2 Strukturen reichen, 3 Stationen = volle Offensivkapazitat). Grosse Reiche haben mehr Lucken als Strukturen schliessen konnen.

**Bewertung:** Dies ist **beabsichtigt** als Anti-Snowball-Mechanik (zusammen mit Rebellion). Ein dominanter Spieler hat:
- Mehr Systeme zu verteidigen
- Rebellionsgefahr
- Mehr Schildlinien-Lucken
- Gleiche Anzahl Stationen/Strukturen wie der Underdog

**Empfehlung:** Parameter-Tuning uber Playtesting. Falls grosse Reiche zu stark benachteiligt werden, `MAX_SHIELD_STRUCTURES` auf 3 erhohen.

---

## 9. Gesamtbewertung

### 9.1 Balance-Scorecard

| Dimension | Ohne FUT-19/20 | Mit FUT-19/20 | Tendenz |
|-----------|---------------|---------------|---------|
| Strategische Tiefe | Mittel | Hoch | Deutliche Verbesserung |
| Offense/Defense-Balance | Leicht defensiv | Stark defensiv | Erfordert Monitoring |
| Snowball-Kontrolle | Gut (Rebellion) | Sehr gut (Rebellion + Schildbruch) | Verbesserung |
| Stalemate-Risiko | Mittel-Hoch | Mittel (dank Stationen) | Leichte Verbesserung |
| Taktik-Vielfalt | 5 Taktiken, akzeptabel | Mehr Entscheidungen, besser | Verbesserung |
| Information-Asymmetrie | Gering (nur FoW) | Hoch (Signatur, Scan, Stealth) | Deutliche Verbesserung |
| Komplexitat | Moderat | Hoch | Erfordert gute UI/UX |
| AI-Qualitat | Akzeptabel | Erfordert signifikante Erweiterung | Risiko |

### 9.2 Empfohlene Implementierungsreihenfolge

1. **FUT-19 zuerst** (Schildlinien) -- schafft das territoriale Fundament
2. **FUT-20 direkt danach** (Stationen) -- liefert den Counter gegen Turtle-Meta
3. **AI-Erweiterung parallel** -- ohne AI-Support sind Schildlinien nur fur Human-Spieler nutzbar
4. **Parameter-Tuning durch Playtesting** -- insbesondere SHIELD_DAMAGE_FACTOR und Blockade-Schwellwerte

### 9.3 Kritische Parameter zum Tuning

| Parameter | Startwert | Bereich | Empfindlichkeit |
|-----------|----------|---------|-----------------|
| `SHIELD_DAMAGE_FACTOR` | 0.04 | 0.02-0.06 | **Sehr hoch** -- bestimmt Attrition-Starke |
| `SHIELD_BLOCKADE_THRESHOLD` | 2.5 | 2.0-4.0 | **Hoch** -- bestimmt wann Fighter blockiert werden |
| `SHIELD_BOMBER_RESISTANCE` | 0.5 | 0.3-0.7 | **Mittel** -- bestimmt Bomber-Wert als Counter |
| `MAX_SHIELD_STRUCTURES` | 2 | 2-4 | **Mittel** -- bestimmt territoriale Ausdehnung |
| `STATION_BUILD_COST` | 24 FA | 16-32 | **Mittel** -- bestimmt Stations-Haufigkeit |
| `MAX_STATIONS_PER_PLAYER` | 3 | 2-4 | **Mittel** -- bestimmt offensives Potential |
| `SHIELD_RING_BONUS_INNER` | 0.25 | 0.15-0.35 | **Niedrig** -- Bonus-Feintuning |
| `SHIELD_RING_BONUS_RING` | 0.12 | 0.05-0.20 | **Niedrig** -- Bonus-Feintuning |
| `STATION_SIGNATURE_PER_SHIP` | 10 px/Schiff | 5-20 | **Hoch** -- bestimmt Tarnung vs Sichtbarkeit der Stationen |
| `STATION_BUILD_SIGNATURE` | 30 px | 15-50 | **Mittel** -- Bau-Entdeckungsrisiko |

---

## 10. Zusammenfassung

Das aktuelle Spiel ist **solide balanciert** mit einem leichten Defensiv-Uberhang (Batterien + Verteidigungsbonus). Die Rebellion-Mechanik ist ein effektiver Snowball-Bremser. Bomber haben eine klare Rolle, aber ihre langsame Produktion und Geschwindigkeit begrenzen ihren Einsatz.

**FUT-19 (Schildlinien)** fugt eine dringend benotigte **territoriale Dimension** hinzu. Die Balance-Risiken (Turtle-Meta, Stalemate) sind real, werden aber durch das Design adressiert (Bomber-Resistenz, Rebellion, Max-Strukturen, Aktivierungskosten).

**FUT-20 (Raumstationen)** ist der **essentielle Counter** gegen das von FUT-19 potentiell verstarkte Turtle-Meta. Stationen ermoglichen Flankenangriffe, Staging-Punkte und Informationsasymmetrie. Die hohen Baukosten (24-36 FA) und die begrenzte Anzahl (3) verhindern Missbrauch.

**Stationszerstorung (SS-13a)** erhoht den defensiven Wert von Stationen signifikant: Angreifer verlieren bei erfolgreicher Zerstorung **alle uberlebenden Schiffe**. Das macht Stationsangriffe zu einer Kosten-Nutzen-Abwagung -- lohnt sich die Zerstorung der feindlichen Station den Totalverlust der Angriffsflotte? Kampfberichte (SS-38) und Verlustmeldungen (SS-39) stellen sicher, dass alle Verluste transparent kommuniziert werden.

**Graduierte Sichtbarkeit (SS-09a)** schafft ein neues strategisches Dilemma: **Tarnung vs Kampfkraft**. Die Waffen-Signatur (`garrison × 10px`) sorgt dafur, dass starke Stationen sichtbar werden, wahrend leere oder schwach garnisierte Stationen verborgen bleiben. Das belohnt taktische Entscheidungen wie Just-in-Time-Garnisonierung und macht pauschales "Stealth-Stacking" unmogloch. Die Bau-Signatur (30px) erlaubt weiterhin verdeckten Stationsbau in feindlichen Lucken.

**Beide Features mussen zusammen implementiert werden.** FUT-19 allein wurde das Spiel zu defensiv-lastig machen. FUT-20 allein ergibt ohne Schildlinien wenig Sinn (keine Barriere zum Umgehen).

Die grosste verbleibende Herausforderung ist die **AI-Erweiterung**. Ohne intelligente AI-Nutzung von Schildlinien und Stationen werden diese Features nur Human-Spielern zugute kommen, was die Balance in gemischten Spielen (Human vs AI) verschiebt.

---

## 11. Balance-Pass 2026-06-25 (sim-validiert)

Gepaarte parallele Simulation (4 Bedingungen × 160 Spiele, 4P medium, identische Per-Worker-Seeds). Alle Läufe **inkl.** des unten genannten Taktik-Bugfix.

### 11.1 Voraussetzung: Taktik-Bugfix
`_add_coordinated_attack()` verglich `state["tactic"]` (int-Enum) gegen die Strings `"Rush"/"Fortress"/"Economy"`. Folge: der Force-Ratio-`match` traf nie → **alle** Taktiken nutzten `AI_RATIO_BALANCED` (1.6) statt ihrer eigenen Werte (Rush/Economy 1.5, **Fortress 2.0**); Rush' Batterie-Ausweich-Penalty war tot. Das verfälschte das KI-Verhalten im ausgelieferten Spiel und hätte jede Balance-Messung wertlos gemacht. Fix → Enum-Vergleiche, `match`→`if/elif`.

### 11.2 Maßnahmen
- **B — Batterie-Sättigung:** Batterien verlieren gegen jede *folgende* Angriffswelle derselben Runde an Wirkung (`max(BATTERY_WAVE_MIN 0.4, 0.8^i)`, größte Welle zuerst). Massierte Angriffe brechen Festungen progressiv — **Turtle-Konter ohne Bomber-Zwang.**
- **E — `BOMBER_DEFENSE` 0.67→0.8:** Der Bomber-nutzende Balanced war chancenlos (4.4% Win); 0.8 macht ihn konkurrenzfähig.
- **Shield (Tuning für menschliches Spiel):** `SHIELD_BLOCKADE_THRESHOLD` 2.5→3.0 (Fighter werden von mittel-distanten 5+5-Linien nicht mehr total ausgesperrt; Schilde *verzögern* statt *verhindern*); `SHIELD_BATTERY_SUPPORT_FACTOR` 0.5→0.3 (entschärft das Nachbar-Batterie-Stacking der „Dreifach-Verteidigung").
- **Zwei-Achsen-Attrition bestätigt:** Attrition = `sum_bat` (Gesamtfeuerkraft beider Enden), Blockade = `min_bat` (schwächstes Glied). Ein Experiment mit `2×min_bat` wurde als Regression verworfen; das Modell ist jetzt in `combat.gd` kommentiert.

### 11.3 Ergebnisse

| Bedingung | Rush | Economy | Fortress | Balanced | Timeout | Ø Runden |
|-----------|------|---------|----------|----------|---------|----------|
| Baseline (nur Bugfix) | 34% | 15% | 8% | 4% | 39% | 376 |
| nur E | 19% | 15% | 9% | 13% | 44% | 376 |
| nur B | 31% | 10% | 13% | 20% | 26% | 342 |
| **B+E** | **24%** | **19%** | **12%** | **26%** | **19%** | **314** |

**Fazit:** Taktik-Parität-Spanne von 30 auf 14 Punkte verengt, Patts halbiert (39%→19%). B löst das Stalemate-Problem (Fortress kann sich nicht mehr endlos einigeln, fragile Expandierer fallen, wenn Offensive funktioniert); E macht den Bomber-Pfad viabel. Shield-Konstanten sind sim-neutral (Schilde ⌀ 2.5×/Spiel in KI-Partien) und wurden per Direktmathematik geprüft.

### 11.4 Offener Befund (vertagt → FUT-40-Kandidat)
Die KI baut **Schilde selten und Stationen praktisch nie** (8 Platzierungen in 160 Spielen). Ursachen identifiziert: (1) Schilde baut nur Fortress (`_find_fortress_shield_partner` wird ausschließlich aus `_execute_fortress` aufgerufen); (2) Stationsbau ist hinter `neutrals.size()==0` blockiert, was durch memory-basierte „bekannte" Neutrale fast nie erfüllt ist. FUT-19/20 liegen in KI-Spielen brach — exakt das in Abschnitt 8.4 genannte Risiko. Generell: die KI ist mikro-getuned, aber makro-inkohärent (Feature-Silos pro Taktik, deaktivierte Subsysteme Patrouille/Intercept). Eigenes KI-Verhaltens-Projekt, kein Konstanten-Tweak. Ebenfalls erwägenswert: **Bomber-Taktik zurückholen** (jetzt da Bomber mit E viabel sind). Parallel: LLM-KI-Konzept in `FUT-37-LLM-KI-PLANUNG.md`.

**FUT-40-Ergebnis (2026-06-25):** Stationen — Gate gelockert (A) + defensive Lückenfüllung (A2): Bau ~4× häufiger (8→30/160), keine Regression. Schilde über Fortress hinaus (B) — **verworfen**: jede Verbreitung (naiv *und* selektiv) homogenisiert das Defensiv-Meta und regressiert die Balance (Fortress 0–3% Siege, Timeouts hoch). Erkenntnis: Schilde sind ein *komparatives Gut* — „nur Fortress baut Schilde" ist **gewolltes Design**, kein Bug. Bomber-Taktik (C) zurückgestellt. Details: `FUT-40-KI-WERKZEUGNUTZUNG-PLANUNG.md`.

## 12. Rebellions-Schutz (RB-20) — sim-validiert 2026-06-29
Problem: Bei `dom60/75`-Siegbedingung + Rebellionen an konnte ein dominanter Spieler **nie gewinnen** — seine Systeme rebellierten wieder und wieder und kappten den Produktionsanteil unter die Schwelle (Endlos-Patt). RB-20: nach Niederschlagung/Rückeroberung ist ein System `REBELLION_PROTECTION_TURNS` immun.

**Sweep** (120 Spiele je Wert, gleiche Seeds 3000+, dom75, Rebellionen an, Taktiken RUSH/FORTRESS/BALANCED/ECONOMY):

| Schutz | Timeout | ⌀Runden | Rush | Balanced | Economy | Fortress |
|--------|---------|---------|------|----------|---------|----------|
| 0 (Baseline) | 66% | 433 | 16 | 4 | 15 | 6 |
| 50  | 16% | 300 | 50 | 32 | 16 | 3 |
| **100** (gewählt) | 7% | 238 | 54 | 36 | 20 | 2 |
| 150 | 6% | 221 | 51 | 35 | 21 | 6 |

**Befunde:**
1. Schutz löst das Patt massiv: Timeout 66% → 7% (bei 100). Schon 50 hilft stark; 100 vs 150 marginal → **100 gewählt**.
2. **Die Schutzdauer steuert den Rush-Vorteil NICHT** — Rush gewinnt bei 50/100/150 praktisch gleich (50/54/51). `REBELLION_PROTECTION_TURNS` ist also **kein** Balancing-Hebel gegen Aggression.
3. **Mess-Artefakt entlarvt:** Der „economy-centric / Aggression schwach"-Befund (FUT-43) war teils Folge des Patts — Rush *war* gut darin, Dominanz zu erreichen, konnte sie aber nicht in Siege umwandeln (66% Timeout verdeckten das). Mit Schutz konvertiert Aggression → Rush ~48% der entschiedenen Spiele. Das ist eine **eigene** Balance-Frage (Dominanz-/Defection-Parameter oder Rush-spezifisch), nicht über die Schutzdauer lösbar.

### 12.1 Erfüllt RB-20 noch den Anti-Snowball-Zweck? (sim-validiert 2026-06-29)
Sorge: Macht der 100-Runden-Schutz den Anti-Snowball wirkungslos? **Nein** — Rebellion AN (mit Schutz) vs. AUS, 120 Spiele, gleiche Seeds, dom75:

| | Timeout | ⌀Runden | Rush | Balanced | Economy | Fortress |
|---|---|---|---|---|---|---|
| Rebellion AUS | 1% | 102 | 44 | **58** | 13 | 4 |
| Rebellion AN (Schutz=100) | 7% | 238 | **54** | 36 | 20 | 2 |

- **Fängt den Führenden:** ohne Rebellion gewinnt der effiziente Ökonom Balanced ungebremst (58). Mit Rebellion stürzt Balanced auf 36; die Siege wandern zu Rivalen (Rush +10, Economy +7). Der Schneeball-Sieger wird also real eingefangen und Siege umverteilt.
- **Fenster für andere:** Rebellion verdoppelt die Spieldauer (102→238) — die umkämpfte Phase, in der der Führende unter der Schwelle gehalten wird.
- **Schutz neutralisiert nichts:** er behebt nur das *endlose* Patt (Timeout 66%→7%), nicht das Einfangen.
- Nuance: Rebellion verschiebt das Meta von „Ökonomie gewinnt" (aus) zu „Aggression gewinnt" (an) — sie trifft den effizienten Marktführer, der Aggressor nutzt das Chaos. Der economy-centric-Befund (FUT-43) gilt nur OHNE Rebellion.

## 13. Faire Startpositionen ändern das Balance-Bild (2026-07-08, S-03b)

Nach dem Startpositions-Fix (Commit `ec03dd7`: globale Max-Min-Dispersion + Shuffle, Slot-Siegraten-Spreizung
28pp→5pp) neu gemessen — **medium / dom60 / 200 Spiele, RUSH/FORTRESS/BALANCED/ECONOMY:**

| Taktik | Fair (neu) | Unfaire Karten (alt) |
|--------|-----------:|---------------------:|
| Rush | **42.5 %** | — |
| Economy | 25.5 % | — |
| Balanced | **24.0 %** | ~9 % |
| Fortress | **4.0 %** | — |
| Timeout | **4 %** | ~30–37 % |

Zwei große Verschiebungen:
- **Faire Karten machen Spiele entscheidbar — Timeout 33 %→4 %.** Die alte Timeout-Welle war großteils Patt
  durch einen Spieler in toter Startposition. Der Fairness-Fix eliminiert nebenbei das größte Balance-Problem.
- **„Balanced schwach" war großteils ein Karten-Artefakt** (9 %→24 %, = Durchschnitt) — aufgeblähter
  Timeout-Nenner + Positions-Rauschen, nicht die Taktik.

**Echte Balance-Ziele auf fairen Karten:** Rush zu stark (42.5 %), Fortress tot (4 %) — nicht mehr Balanced.
Die frühere „Balanced ~9%"-Baseline gilt nur für unfaire Karten (vgl. Reihenfolge-Bias in S-03a).

## 14. Fortress wiederbelebt — „defensive Economy" (FUT-41, 2026-07-08)

Auf fairen Karten (§13) war Fortress **tot: 3.9%** (bei gleichstarken Gegnern). Ursache: es turtelte sich in
ein Territoriums-Defizit — jedes Interior-System baute erst 2 Batterien, Enemy-Front stapelte 4, und es hortete
Fighter hinter hohen Angriffs-Schwellen. Batterien addieren ~nichts zur Dominanz → reine Produktions-
Verschwendung, während Rush/Economy vorbeiexpandierten.

Neu als **defensive Economy** (expandiert + überproduziert, bleibt an der Front fortifiziert):
- tiefes Interior **upgraded von Anfang an** (Economy), keine verschwendeten Interior-Batterien;
- Neutral-nahe Frontier-Systeme bauen Fighter zum Expandieren;
- Enemy-Front-Batterien auf 2 gedeckelt (war 4) — überlebensfähig, kein Sink;
- aggressiver: Angriffs-Garnison 6-10→4-7, Schwelle 1.8/3.5/2.0→1.5/2.5/1.6, Push-Trigger 1.5×→1.25×.

**Sim-validiert (medium/dom60, 160 Spiele, 16 parallele Worker, gleiche Seeds, inkrementell):**

| Stufe | Rush | Balanced | Economy | Fortress | Timeout |
|-------|-----:|---------:|--------:|---------:|--------:|
| baseline | 45.5 | 26.0 | 24.7 | **3.9** | 4% |
| −Batterien | 41.9 | 21.3 | 25.2 | 11.6 | 3% |
| def-economy | **31.0** | 22.8 | 29.7 | **16.5** | 1% |

Fortress **3.9%→16.5%** (4×), Feld gesund: Rush entdominiert (45.5→31.0), alle vier Taktiken 16.5-31% (war
3.9-45.5), Timeout ~0%. Der große Einzelhebel war die **Batterie-Reduktion** (6.5→11.6% allein). Fortress ist
jetzt viabel *und* eigenständig (fortifizierte Front + Ökonomie), kein Economy-Klon. 16.5% ist der schwächste,
aber konkurrenzfähig — weiter pushen würde die Identität Richtung Economy verwässern.

## 15. Startpositions-Schieflage — abschließende Bewertung (2026-07-10, abgehakt)

Frage: Muss die Kartengenerierung *weiter* fair gemacht werden, oder ist die Rest-Schieflage akzeptabel?
Auslöser war der Seed-7-LLM-Perm-Lauf (eine Position gewann 50 %, unabhängig von der Persona — `docs/sim-runs/
perm24-dom75-persona-seed7/`).

**Diagnose (all-BALANCED, 25 Karten je small/medium/large, jeder Slot = BALANCED → jeder Slot-Unterschied =
reine Kartengeometrie):** Beste-Schlechteste-Spread **43–58 % der Karte auf ALLEN Größen** (kein Small-Map-
Artefakt); in **92–100 %** der Spiele wird ein gleichstarker Spieler eliminiert.

**Das überzeichnet aber die Unfairness — es ist großteils ein Symmetrie-Artefakt:**
- In symmetrischer 4×-gleiche-Taktik-FFA wird *immer* jemand zusammengeschossen; das misst **FFA-Natur, nicht
  Position**. §13 zeigt das Gegenteil für **gemischte** Taktiken: nach dem `ec03dd7`-Fairness-Fix Slot-Siegraten-
  Spread nur **5pp**, Timeout **4 %** → reale Spiele sind entscheidbar und fair genug. Der Dead-Start-Patt war
  schon 2026-07-08 gelöst.
- Position→Slot ist **geshuffelt** (`_select_player_starts`) → **fair in Erwartung**, kein Spieler/Slot
  systematisch benachteiligt. Der Seed-7-„Slot 2 = 50 %"-Effekt ist nur, weil bei *gleichem* Seed dieselbe
  starke Position immer auf Slot 2 fällt; über verschiedene Spiele randomisiert der Shuffle das weg.

**Zwei Fix-Hebel getestet, beide erfolglos:**
- **Reject-Sampling auf erreichbare Neutrale** (k-Hop): kein Effekt (feuert kaum → Karten sind auf der Metrik
  schon ausgewogen). Die Schieflage liegt *nicht* an der Expansions-Gelegenheit.
- **max-Summe-der-Abstände als Tiebreak** (statt nur max-min): ändert ~½ der Karten, aber die neuen sind
  **gleich schief** — kein Balance-Gewinn. (Für 4 Spieler gilt max-Summe ≈ max-min → beide drücken in die
  Ecken; Unterschied erst ab 5+ Spielern relevant.)
- ⇒ Die Rest-Schieflage ist **weder Abstand noch Neutralen-Erreichbarkeit**; der wahre Treiber (vermutlich
  **Zentralität / Anzahl der Fronten**) ist ungemessen und bräuchte eine teure *positions-fixierte* Diagnose
  (viele Spiele je identischer Karte, per-Position-Winrate) mit unsicherem Nutzen.

**Verdict: AKZEPTABEL** — nicht weiter fixen. (1) `ec03dd7` löste die reale (gemischte) Schieflage bereits
(5pp/4 %). (2) Fair in Erwartung (Shuffle). (3) Die in symmetrischen Läufen sichtbare Per-Karte-Swinginess ist
teils FFA-Natur, teils Charakter (wie unterschiedliche RTS-Maps). (4) Zwei plausible Fixes bringen nichts.

**Das Design-Ventil für den schwachen Spawn ist DIPLOMATIE.** Wer zufällig eine schwache Position zieht, hat
ein **In-Game-Gegenmittel** gegen die Auslöschung: ein Bündnis (Nichtangriff, geteilte Sicht/Radar, Geschenk-
Flotten — und mit FUT-44 sogar ein *gemeinsamer* Sieg). Das macht die Restschieflage nicht nur akzeptabel,
sondern gibt der Diplomatie einen klaren Zweck: **Comeback-/Überlebensmechanik für benachteiligte Spieler**
(genau das zeigt der laufende LLM-Test — schwächere Spieler verhandeln früh Bündnisse). Die Restschieflage ist
damit *bewusster Teil des Spiels*, kein Bug.

**Methodik-Notiz (Diagnose-Harness steht jetzt):** `build_sim.sh` → `exports/wrs_sim` (Binary; **foreground-
only** — `&`/Pipe lassen es nach dem Banner sterben) für Einzelläufe; **massiv-parallele Source-godot-Läufe**
mit isoliertem `XDG_DATA_HOME` je Instanz + **INLINE-Args** (unquoted `$C` in zsh wird NICHT zerlegt → 0 Spiele).
⚠ Metrik-Warnung: Win-Rate/dead% aus symmetrischen All-gleiche-Taktik-Läufen misst **FFA-Natur, nicht Karten-
Fairness** — für Positions-Fairness gemischte Taktiken (§13) oder positions-fixierte Messung nutzen.

## 16. Mechanik-Re-Verifikation (2026-07-12, slot-rotiert, 640 Spiele, 0 Fehler)

Vollständige Nachprüfung des aktuellen committeten Stands: **8 parallele Source-Worker, medium/dom60,
Taktiken über alle Startslots zyklisch rotiert** (jede Taktik gleich oft in jedem Slot → slot-unkonfundiert),
je 160 Spiele pro Konfiguration. Zweck: laufen die integrierten Mechaniken fehlerfrei, und hält die Balance?

| Konfig (slot-rotiert) | Rush | Balanced | Economy | Fortress | Spread | Timeout |
|-----------------------|-----:|---------:|--------:|---------:|-------:|--------:|
| FUT-41-Baseline (§14) | 31.0 | 22.8 | 29.7 | 16.5 | 14.5pp | ~1% |
| jetzt, marauders **aus** | 25.6 | 23.8 | 28.1 | 20.6 | 7.5pp | 1.9% |
| jetzt, marauders **an**  | 23.1 | 26.2 | 24.4 | 24.4 | **3.1pp** | 1.9% |
| jetzt, contested **an** | (Economy 35.6 dominant) | | | | | **0.6%** |

**Drei sauber isolierte Befunde:**
1. **Committete Balance-Arbeit seit FUT-41 wirkt** (schon bei marauders=aus sichtbar): **Aggression runter**
   (Rush 31→26), **Defensive hoch** (Fortress 16.5→20.6). Passt zur FUT-43-Economy-Zentrik („pure aggression
   dead", defence-dominant) — in der Sim bestätigt. Fortress ist nicht länger der klare Nachzügler.
2. **Marauder komprimieren das Feld** weiter (Spread 7.5pp→**3.1pp**): sie greifen Führende an → Anti-Snowball;
   den Timeout berühren sie kaum (~2%).
3. **Contested** ist ein starker Stalemate-Brecher: Timeout ~2%→**0.6%**, verschiebt das Feld Richtung Economy
   (Doppelprod-Bounty belohnt den Produktions-Maximierer).

> **Überholt (2026-07-22):** diese Zahlen sind *sequenziell* gemessen und liegen vor der C-20a-Wellenänderung.
> Aktuelle Baseline = **§18** (simultane Auflösung). Der Methodenbefund (slot-rotiert messen) gilt weiter.

**Verdict:** Alle Mechaniken (Rebellion/Marauder/Contested/Kampf) laufen über 640 Spiele **fehlerfrei**; das
Spiel löst **entschieden auf** (~2% Timeout, mit Contested ~0.6%); die Taktik-Balance ist **die gesündeste
bisher gemessene** (3.1–7.5pp Spread, keine tote Taktik). Die alte „Balanced ~9% / Timeout 30–37%"-Baseline
ist damit endgültig überholt. **Nebenbefund:** Heuristik-KI baut nie Stationen/Schilde und raidet nie
(0 in allen Läufen) — diese bleiben Mensch/LLM-exklusiv; ihre LLM-Balance-Wirkung steht als separate
Verifikation aus (LLM-Sim).

---

## 17. Batteriebau an die Produktionsrate gekoppelt (PR-08d, 2026-07-20, gepaartes A/B)

**Anlass (kein Balance-Ziel, sondern eine Unlogik):** Die Batterie-Bauzeit war `battery_count + 1` Runden
— unabhängig von der Produktionsrate. Da der Bau-Modus die Schiffsproduktion blockiert, verzichtete eine
Rate-8-Welt auf `(k+1)·8` Schiffe, eine Rate-1-Welt auf `(k+1)·1`: **Faktor 8 Aufpreis fürs Verteidigen bei
identischer Batterie.** Genau dort, wo etwas zu verteidigen war, lohnte Verteidigung am wenigsten.

**Änderung (PR-08d/DB-11b):** Baufortschritt skaliert mit dem Output —
`effective_rate / (BATTERY_BUILD_REFERENCE_RATE × (battery_count + 1))`, REF = 3. Damit sind die **entgangenen
Schiffe konstant über alle Raten** (`(k+1)·REF`); starke Welten zahlen schnell, schwache langsam.

**Methode:** gepaartes A/B, je 160 Spiele, **identische Seeds 100–259**, medium/4P, binäre Snapshots beider
Arme (`build_sim.sh`), 16 Worker. ⚠ **Nicht slot-rotiert** (feste CLI-Taktikreihenfolge) — die Absolutwerte
sind daher *nicht* mit §16 vergleichbar; die gepaarten Deltas gelten (beide Arme teilen Seeds *und*
Slot-Zuordnung), können aber einen slot-spezifischen Anteil tragen.

| Taktik | Baseline | **REF=3** | REF=2 | Δ (REF=3) | p (McNemar) |
|--------|---------:|----------:|------:|----------:|------------:|
| Rush     | 32.5 | 26.2 | 28.8 | −6.2pp | 0.087 |
| Fortress | 23.8 | **17.5** | **17.5** | −6.2pp | 0.076 |
| Balanced | 16.9 | **25.0** | 21.2 | **+8.1pp** | **0.029** |
| Economy  | 26.2 | 29.4 | 30.6 | +3.1pp | 0.50 |
| Spread   | 15.6pp | **11.9pp** | 13.1pp | | |
| Timeout  | 0.6% | 1.9% | 1.9% | | |

**Befunde:**
1. **Einziger signifikanter Effekt: Balanced +8.1pp** (p=0.029) — hebt die lange schwächste Taktik. Spread
   engt sich 15.6→11.9pp. Fortress/Rush je −6.2pp sind richtungskonsistent, einzeln aber nicht signifikant.
2. **Der Referenzwert ist KEIN Stellhebel.** REF=2 landet Fortress auf **exakt 17.5 %**, identisch zu REF=3,
   und ist sonst überall schlechter (Spread 13.1pp, kein einziger Effekt signifikant, bestes p=0.099). Der
   Fortress-Verlust stammt aus der **Kopplung selbst**, nicht aus ihrer Kalibrierung. Hypothese „niedrigerer
   Referenzwert → schwache Welten fortifizieren schneller → Fortress erholt sich" ist **widerlegt**.
3. **Mechanismus gegenläufig zur Intuition:** die Variante hat **weniger** Batterien (Peak-Median 54.5→51).
   Die meisten Welten liegen unter Rate 3 und bauen nun langsamer — die Änderung **konzentriert** Verteidigung
   auf produktionsstarke Welten, statt sie dünn zu verteilen. Daher verliert Fortress (fortifiziert überall)
   und gewinnt Balanced.
4. **Keine Performance-Regression:** bei identischer Last ist die Variante schneller (27.6s vs 32.7s / 8
   Spiele). Eine Batch-Laufzeitspreizung (~40min vs ~5min) war ein Ausläufer-Effekt weniger Langpartien —
   Batch-Dauer ist kein taugliches Performance-Signal, immer gleichlastig gegenmessen.

**Verdict:** übernommen. Die Mechanik-Unlogik ist real und wird behoben; der Spread wird enger; der einzige
belastbare Effekt ist positiv. **Preis:** Fortress fällt auf 17.5 % und ist neues Schlusslicht (vgl. §16:
20.6 % slot-rotiert). Bewusste Entscheidung: eine zu schwache Taktik gehört an der Taktik repariert, nicht
durch Verschlechtern der Mechanik kompensiert. **Offen:** Fortress-Nachjustierung als eigene Aufgabe, und
eine slot-rotierte Nachmessung, bevor diese Deltas als allgemein gelten.

### 17a. Nachmessung slot-rotiert — §17 korrigiert (2026-07-20)

Die in §17 berichteten Effekte stammten aus einem Lauf mit **fester CLI-Taktikreihenfolge**. Die dort
angekündigte slot-rotierte Nachmessung (4 zyklische Reihenfolgen × 40 Spiele auf **denselben** Seeds
100–139, gepaart über *(Rotation, Seed)*, je 160 Spiele/Arm) **widerlegt beide Kernaussagen von §17**:

| Taktik | Baseline | PR-08d | Δ | p (McNemar) |
|--------|---------:|-------:|------:|------------:|
| Rush     | 30.0 | 27.5 | −2.5pp | 0.50 |
| Fortress | 22.5 | **20.0** | −2.5pp | 0.52 |
| Balanced | 18.1 | 20.6 | +2.5pp | 0.60 |
| Economy  | 28.1 | 31.2 | +3.1pp | 0.36 |
| Spread   | 11.9pp | **11.2pp** | | |
| Timeout  | 1.2% | 0.6% | | |

1. **„Balanced +8.1pp (p=0.029), einziger signifikanter Effekt"** → real **+2.5pp (p=0.60)**. Der Effekt
   war überwiegend ein Slot-Artefakt.
2. **„Fortress −6.2pp auf 17.5 %, neues Schlusslicht"** → real **−2.5pp auf 20.0 %**, im Einklang mit den
   20.6 % aus §16 (marauders aus). Fortress steht, wo es stand.

**Korrigiertes Verdict:** PR-08d ist **balance-neutral** — kein Effekt auch nur nahe Signifikanz, Spread
praktisch unverändert (11.9→11.2pp), Timeout niedrig. Das ist für die Änderung ein *gutes* Ergebnis: sie
behebt die Mechanik-Unlogik (konstante Schiffskosten einer Batterie über alle Produktionsraten) **ohne
messbaren Balance-Preis**. Die in §17 als „Preis" gebuchte Fortress-Schwäche existiert nicht.

**Folge:** die dort angekündigte Fortress-Nachjustierung ist **gegenstandslos** und wurde nicht umgesetzt
(ein vorbereiteter Patch — Feindfront-Systeme erst auf `BATTERY_BUILD_REFERENCE_RATE` hochziehen, dann
fortifizieren — liegt ungenutzt, da es keinen gemessenen Defekt zu beheben gibt).

**Methodenlehre:** ein 4P-A/B mit fester Taktikreihenfolge kann Effekte in der Größenordnung ±6pp allein
aus der Slot-Zuordnung erzeugen — auch bei identischen Seeds in beiden Armen und p<0.05. **Balance-Aussagen
nur slot-rotiert treffen** (vgl. §16, §15).

---

## 18. Simultane Rundenauflösung (FUT-46) — die aktuelle Baseline (2026-07-13, gepaart, 640 Spiele)

**Was sich geändert hat:** Bis FUT-46 entschieden die KIs *reaktiv* — sie sahen die bereits angewandten Züge
derselben Runde. Seitdem entscheiden **alle** Spieler auf den Zustand am **Runden-Anfang**, und erst danach
werden alle Orders angewandt (TR-01/TR-02). Kampf und Bewegung sind davon unberührt (Flotten starten ohnehin
in derselben Runde und werden in `_process_turn_end` aufgelöst) — verschoben hat sich ausschließlich die
**Informationslage der KI-Entscheidung**. Genau deshalb mussten die Sim-Baselines neu gemessen werden.

| Taktik | sequenziell (= §1.4 „C-20a + 0,12") | **simultan (heute)** | Δ |
|--------|-----:|-----:|-----:|
| Rush     | 29,2 % | **30,2 %** | +1,0 pp |
| Balanced | 26,4 % | **26,1 %** | −0,3 pp |
| Economy  | 24,5 % | **24,2 %** | −0,3 pp |
| Fortress | 19,1 % | **17,7 %** | −1,4 pp |
| Timeout  | 0,8 % | **1,9 %** | +1,1 pp |

Ø-Rundenzahl ~148. **Verdict (FUT-46 §7 S2): kein Nachtuning.** Die Verschiebung ist minimal (max 1,4 pp) und
zeigt in die plausible Richtung — wer nicht mehr auf die Züge der Vorredner reagieren kann, verliert etwas
Verteidigungswert, also leichter Vorteil für Aggression und ein Hauch mehr Patt.

**⚠ Auflösungs-Vorbehalt (2026-07-22 nachgetragen):** Ob dieser Lauf **slot-rotiert** war, ist in der
Quellnotiz *nicht vermerkt* — und `run_sim_parallel.sh` rotiert **nicht** von selbst (es verteilt eine feste
`--tactics`-Reihenfolge über Seeds). Nach §17a kann eine feste Reihenfolge allein aus der Slot-Zuordnung
Effekte von **±6 pp** erzeugen. Eine Differenz von 1,4 pp liegt damit **unterhalb der Auflösung dieses
Designs**: die Zahlen taugen als Bestätigung, dass der Umbau die Balance *nicht umwirft*, aber die
Fortress-Delle ist **kein belegter Effekt**. Das Verdict „kein Nachtuning" bleibt davon unberührt (es
schreibt nichts fest), aber niemand sollte Fortress auf Basis dieser −1,4 pp nachjustieren — dafür bräuchte
es einen slot-rotierten Lauf (4 zyklische Reihenfolgen × N Spiele auf denselben Seeds, gepaart über
*(Rotation, Seed)*).

**Diese Sektion ist die Referenz für künftige Vergleiche.** §16 (2026-07-12) misst den *sequenziellen* Stand
und liegt zusätzlich vor der C-20a-Wellenänderung — beides ist überholt.

## 19. Gegenseitige Auslöschung — zu selten zum Messen (RB-22, 2026-07-27)

**Frage:** Bei beidseitiger Vernichtung fiel der umkämpfte Stern an *niemanden* (neutral). Soll
stattdessen der Verteidiger ihn leer behalten — und gilt das auch für Aufstände?

**Zuerst gemessen, wie oft der Fall überhaupt eintritt** (96 Spiele, 13.945 Runden, `--log-level=full`):

| | Anzahl | Anteil |
|---|---|---|
| Kämpfe gesamt | 38.984 | |
| davon beidseitige Auslöschung | 29 | **0,07 %** |
| … davon an einem Spielerstern | 14 | 0,04 % |
| Aufstände gesamt | 2.992 | |
| davon beidseitig ausgelöscht | 6 | **0,20 %** |

Rund **0,3 Vorkommen pro Spiel**, davon 0,15 an einem Spielerstern. **Damit ist die Frage nicht
sim-entscheidbar:** eine feste Taktikreihenfolge erzeugt allein aus der Slot-Zuordnung ±6 pp
Scheineffekt (§17a) — ein Effekt dieser Größe verschwindet darin restlos. Jeder A/B-Lauf hätte nur
Rauschen geliefert, das sich als Befund lesen lässt. Entschieden wurde deshalb auf **Konsistenz**:
nirgends sonst hängt Besitz an Schiffen (ein entblößter Stern bleibt deiner und produziert weiter),
nur dieser Zweig ließ Besitz verdampfen — und schenkte der zweiten Angriffswelle einen Stern ohne
Eroberungsstrafe.

**Kontrolllauf über dieselben 96 Seeds nach der Änderung:** Siegverteilung **identisch**
(Balanced 25, Economy 33, Fortress 8, Rush 27, 3 ohne Sieger), Runden 13.945 → 13.934,
beidseitige Auslöschungen 29 → 28, Aufstands-Unentschieden 6 → 8 (regelunabhängig gezählt:
niemand steht am Ende noch da). Wie vorhergesagt keine messbare Balance-Wirkung.

⚠️ Methodenhinweis für später: der naive Detektor „`rebels_won` und 0 Überlebende" zählt nach der
Änderung **null** Aufstands-Unentschieden — nicht weil sie aufhörten, sondern weil ein
Unentschieden jetzt als niedergeschlagener Aufstand gilt. Regelabhängige Felder taugen nicht als
Messgröße über eine Regeländerung hinweg.

