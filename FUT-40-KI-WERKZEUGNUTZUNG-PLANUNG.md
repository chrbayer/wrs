# FUT-40 — KI nutzt ihre Werkzeuge (Schilde, Stationen, Bomber-Taktik)

> Status: **In Arbeit.** Die KI lässt zwei Hauptfeatures (FUT-19 Schildlinien, FUT-20 Stationen) in
> KI-Spielen brachliegen und baut kaum Bomber. Ziel: diese Werkzeuge in KI-Partien lebendig machen.
> Jede Änderung per Simulation verifizieren, bevor committet wird.

## Befunde (aus Simulationsanalyse, 160 Spiele)

- **Schilde:** ⌀ 2.5 Kreuzungen/Spiel. Gebaut **nur von Fortress** (`_find_fortress_shield_partner`
  wird ausschließlich aus `_execute_fortress` aufgerufen). Rush/Economy/Balanced bilden nie Schilde.
- **Stationen:** 8 Platzierungen in 160 Spielen. `_ai_consider_station_build` blockt bei
  `neutrals.size() > 0` — durch memory-basierte „bekannte" (auch unerreichbare) Neutrale praktisch nie erfüllt.
- **Bomber:** Nur Balanced baut nennenswert; Rush nie. Kein dedizierter Bomber-Spielstil mehr
  (Enum: NONE/RANDOM/RUSH/FORTRESS/ECONOMY/BALANCED).

## Arbeitsstränge

### A — Stationsbau-Gate lockern  *(zuerst, am isoliertesten/messbarsten)*
`_ai_consider_station_build`: `neutrals.size() > 0` ersetzen durch „keine **erreichbaren** Neutralen
nahe der Front" (z.B. innerhalb `MAX_SYSTEM_DISTANCE × 1.5` eines eigenen Systems). Erhält die Absicht
(erst in echte Systeme expandieren), entsperrt aber den Bau, wenn lokale Expansion erschöpft ist.
Messung: `station_placed`/Spiel sowie Win%/Timeout (Stationen kosten 24+ FÄ — dürfen nicht schaden).
**Status: implementiert, in Simulation.**

### A2 — Defensiver Stationsbau (Schildlinien-Lücken füllen)
Stationen sind nicht nur offensives Staging. Eine Station kann eine **Schildlinien-Lücke überbrücken**:
zwei eigene batteriestarke Systeme, die für eine direkte Linie zu weit auseinander liegen (>`MAX_SYSTEM_DISTANCE`),
lassen sich über eine dazwischen gesetzte Station **verketten** (System↔Station↔System; die L1-System↔Station-
Schildlinien existieren bereits). Aktuell platziert `_find_station_build_position` Stationen nur Richtung
nächstem Feind. Erweiterung: Kandidatenposition auch am Mittelpunkt zweier eigener ≥2-Batterie-Systeme,
deren Abstand im Bereich (`MAX_SYSTEM_DISTANCE`, `2 × MAX_SYSTEM_DISTANCE`) liegt und deren beide Teilstrecken
≤`MAX_SYSTEM_DISTANCE` werden — schließt eine sonst unschützbare Frontlücke. Danach Schildaktivierung über
die neue Station (Strang B / vorhandene L1-Logik). Priorität gegenüber offensiver Platzierung je nach Lage
(unter Druck defensiv, sonst offensiv).

### B — Schilde über Fortress hinaus  *(Naiver Versuch verworfen)*
Erster Versuch (`_add_shield_activation` Post-Step: Balanced/Economy aktivieren Schilde auf ruhigen
Fronten, sobald ein batteriestarkes Paar existiert) **regressierte hart** und wurde zurückgenommen:

| Metrik | A2 (vorher) | B (naiv) |
|--------|-------------|----------|
| shield_crossing | 490 | 2278 (14/Spiel) |
| Win% Rush/Eco/Fort/Bal | 23/19/13/26 | 31/26/**0**/17 |
| Timeout | 19% | 26% |

**Ursache:** Trigger zu aggressiv — aktiviert Schilde, wann immer *irgendein* Paar vorhanden ist, jede
ruhige Runde. Folge: flächendeckende Schilde → defensiveres Meta → **Fortress gewinnt 0 Spiele**, Patts
steigen, die schild-ignorierenden Tempo-Taktiken (Rush/Economy) übernehmen. Entspricht dem bereits im
Code dokumentierten „runaway"-Problem (Balanced+Fortress-Fallback), hier als Schild-Variante.

**Selektiver Redesign — ebenfalls verworfen.** Zweiter Versuch: Schild nur bei `expansion_stall_turns ≥ 15`,
max. *eine* Linie pro Nicht-Fortress-Spieler, ruhige Front. Ergebnis:

| Metrik | A2 | naive B | selektive B2 |
|--------|----|---------|--------------|
| shield_crossing | 490 | 2278 | 1081 (6.7/Spiel) |
| Win% R/E/F/B | 23/19/13/26 | 31/26/0/17 | 26/11/**3**/32 |
| Timeout | 19% | 26% | **28%** |

Weniger extrem, aber **immer noch klare Regression** (Fortress 3%, Economy halbiert, Timeout 28%). Grund:
der Stall-Trigger feuert im Spätspiel für *jeden* Spieler → fast alle bauen ihre eine Linie → das Meta
verklebt trotzdem. Stillstand ist genau der Moment, in dem die Schildwand am meisten schadet.

**Fazit B — abgeschlossen, nicht weiterverfolgen.** Schilde sind ein **komparatives Gut**: stark, wenn nur
*einer* sie hat (überlebt länger, konvertiert spät), wertlos/schädlich, wenn *alle* sie haben (universelles
Patt; die spät-gewinnende Fortress verliert ihren Siegpfad). Das **validiert das ursprüngliche Design**
(Schilde nur von Fortress) als korrekt — der „KI baut kaum Schilde"-Befund ist für Schilde *gewollt*, kein Bug.
Schilde bleiben Fortress' Alleinstellungsmerkmal.

### C — Bomber-Taktik zurückholen  *(umgesetzt — als optionale Nicht-Default-Taktik)*
Neuer Enum-Wert `BOMBER`; `_execute_bomber`: bomberlastige Produktion (~1/3 Flottenanteil, alle Interior-
MAX-Systeme), Ziele = batterie-/schildstarke Systeme, Bomber in Hauptangriffen, Fernschläge (kein Moral-Malus).

**Befund per 1:1-Round-Robin (Idee: alle Taktikpaare, 2 Spieler, 64 Spiele/Paar — isoliert reine Matchup-
Stärke ohne FFA-Kingmaking/Spoiler-Confound):**

| Taktik | Head-to-head | | Taktik | Head-to-head |
|--------|--------------|---|--------|--------------|
| Bomber | **74%** | | Rush | 44% |
| Balanced | 64% | | Fortress | **4.7%** |
| Economy | 60% | | | |

Fast strikte Rangleiter (kein RPS): Bomber › Balanced › Economy › Rush › Fortress. Erkenntnisse:
1. **Bomber ist im Duell die stärkste Taktik** (schlägt jeden; Fortress 60:0) — über *strategische*
   Eigenschaften (Produktionsschaden, Moral-Immunität, Defense-Umgehung), **nicht** Kampfwerte:
   `BOMBER_DEFENSE` 0.67 vs 0.8 ergibt bytegleiche Matchups (Bomber ist Offensiv-Einheit, Defense fast irrelevant).
2. **Aber im 4er-FFA ist Bomber ein Spoiler** (15% Siege, **48% Timeout** statt 19%): zermürbt alle per
   Produktionsschaden, gewinnt selbst zu langsam → Patt. Ratio-Tuning (50%→33% Bomberanteil) ändert die FFA-Quote nicht.
3. **Fortress ist die eigentlich kaputte Taktik** (4.7% Duell, verliert jedes Matchup) — funktioniert nur im
   FFA via Überleben/Kingmaking, ergreift nie die Initiative. → **FUT-41-Kandidat.**
4. **Economy ist gesund** (60% Duell) — *kein* Wackelkandidat; Prämisse „Economy raus" damit widerlegt.

**Entscheidung:** Economy bleibt in der Default-/Auto-Rotation (`CONCRETE_TACTICS` — FFA bleibt ausbalanciert).
Bomber ist als starker Duellist erhalten, aber **nur manuell wählbar** (`SELECTABLE_TACTICS`, Setup-/Lobby-
Dropdowns), *nicht* auto-zugewiesen — sonst spoilert er das FFA. `class_name`-Cache nicht betroffen (kein neues Skript).

## Offene Fragen
- ~~Sollen Stationen auch *defensiv* gebaut werden?~~ **Ja** (Strang A2): Schildlinien-Lücken füllen.
- Bomber-Taktik: eigener Force-Ratio-Wert (`AI_RATIO_*`)?
- Verhältnis zu den deaktivierten Subsystemen (Patrouille I1 / Intercept J1) — reaktivieren oder entfernen?
