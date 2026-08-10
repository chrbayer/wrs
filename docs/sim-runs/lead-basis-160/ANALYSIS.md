# „Größer als ich" ist nicht „wächst mir davon" — vier Arme (2026-08-10)

**Frage.** #159 hat gemessen, dass 97 % aller Kündigungen `outgrows_me` sind, 751 davon bei Paktalter
genau 1, und die Ursache benannt: der Pakt schenkt Sicht, die Regel zählt gesehene Systeme. Zwei Entwürfe
standen zur Wahl. Dieser Lauf misst sie **einzeln und zusammen**, statt sie zu vermischen — der Fehler,
den FUT-40 D und #120 je einmal gemacht haben.

**Aufbau.** Eine Binary, vier Arme über `WRS_ABLATE`. Je 1600 Spiele (4 zyklische Taktik-Rotationen × 200
× Diplo/Kontroll-Arm, BALANCE §17a), identische Seeds.

| Arm | `WRS_ABLATE` | |
|---|---|---|
| **keins** | `lead_baseline,lead_floor` | Verhalten vor #159 |
| **Grundlinie** | `lead_floor` | nur Entwurf 1 |
| **Sockel** | `lead_baseline` | nur Entwurf 2 |
| **beides** | — | |

⚠ **Der Arm „keins" reproduziert `churn-reasons-159` auf JEDER Kennzahl exakt** (1779 Pakte, 1433
Kündigungen, 43 %, Median 1, 262 geteilte Siege, 429 Zeitabläufe, 78 Dreierblöcke). Damit sind beide
Ablationsschalter und der ganze Aufbau geprüft — ein Arm, der sich selbst nicht reproduziert, misst nichts.

---

## 1. Die Entwürfe

**1 — Wachstum gegen eine Grundlinie.** Beim ersten Zug, in dem der Pakt besteht (also mit voller Sicht),
hält die KI in ihrem eigenen Zustand fest, wie weit der Partner damals vorn lag. `outgrows_me` feuert erst,
wenn der Vorsprung **seither** um `ALLY_LEAD_GROWTH_STEP` gewachsen ist. Für einen **hypothetischen** Pakt
gibt es keine Grundlinie und es wird auch keine erfunden: der Eingang urteilt weiter absolut.

**2 — Absoluter Sockel.** Zusätzlich zum Verhältnis muss der Verbündete `ALLY_LEAD_MIN_GAP = 2` Systeme
mehr halten. Ein Verhältnis ist bei Nenner 2 eine Sprungfunktion.

## 2. Ergebnis

| (Diplo-Arm, 800 Spiele) | keins | Grundlinie | Sockel | beides |
|---|---|---|---|---|
| binnen 1 Runde gekündigt | 43 % | **1 %** | 34 % | **1 %** |
| vor der 5-Runden-Schwelle | 56 % | 24 % | 46 % | **20 %** |
| Median Runden bis Kündigung | 1 | **6** | 2 | **6** |
| nie gekündigt | 19 % | 32 % | 22 % | **35 %** |
| Pakte geschlossen | 1779 | 1548 | 1755 | 1560 |
| **geteilte Siege** | 262 | **335** | 269 | **341** |
| Zeitabläufe | 429 | 388 | 414 | **380** |
| Spiele mit einem Dreierblock | 78 | 121 | 96 | **128** |

Kontrollarm ohne Diplomatie: **626 Zeitabläufe in allen vier Läufen**, bitgleich.

**Entwurf 1 leistet praktisch alles.** Die Sofortfluktuation verschwindet (43 % → 1 %), der Median steigt
von 1 auf 6 Runden.

**Entwurf 2 allein ist eine Nebenkorrektur** — genau wie vorhergesagt (27 % der Auslösungen betrafen eine
Lücke von einem System): 43 % → 34 %.

**Zusammen** bleibt die Sofortfluktuation bei 1 %, aber der Sockel trimmt weiter: vor der Schwelle
24 % → 20 %, nie gekündigt 32 % → 35 %, Dreierblöcke 121 → 128. Klein, aber in jeder Kennzahl gleichgerichtet
— und er wirkt auch am **Eingang**, wo er verhindert, dass ein Ein-System-Verhältnis eine Unterschrift
blockiert.

## 3. Die Gründe verteilen sich neu

| Grund | keins | beides |
|---|---|---|
| `outgrows_me` | 1392 (97 %) | 903 (88 %) |
| `fenced_me_in` | 27 (2 %) | **101 (10 %)** |
| `allied_with_my_attacker` | 14 (1 %) | 17 (2 %) |
| Gipfel bei Alter 1 | **751** | **3** |

Der Gipfel ist weg; `outgrows_me` verteilt sich jetzt über 2–4, 5–9 und 10+ Runden — die Form echten
Wachstums. Und `fenced_me_in` **vervierfacht** sich: die Regel wurde vorher nicht seltener erfüllt, sie
kam nur nie zum Zug, weil die Rauschregel zuerst feuerte. Eine unabhängige Bestätigung dafür, dass die
alte Verteilung ein Artefakt war.

## 4. ⚠ Der Ausgang bewegt sich — zum ersten Mal in dieser Serie

Geteilte Siege **262 → 341**, also von 33 % auf 43 % aller Spiele; Zeitabläufe 429 → 380. Das liegt weit
außerhalb des Rauschens (#158 und #156 lagen beide bei Differenzen um 20 auf ~270).

Siegraten je Persona, über die vier Rotationen gemittelt (RUSH ist ohne Diplomatie und damit die Kontrolle):

| Persona | keins | Grundlinie | Sockel | beides |
|---|---|---|---|---|
| BALANCED | 0,169 | 0,186 | 0,194 | 0,203 |
| FORTRESS | 0,156 | 0,180 | 0,146 | 0,166 |
| ECONOMY | 0,113 | 0,121 | 0,110 | 0,128 |
| RUSH *(Kontrolle)* | 0,033 | 0,031 | 0,037 | **0,031** |

Keine Persona bricht weg, die Kontrolle steht. **Das ist trotzdem eine Balance-Verschiebung und keine
reine Fehlerbehebung:** Bündnisse werden zu einem deutlich stärkeren Weg zum Sieg. Man kann das als „FUT-49
funktioniert endlich" lesen — die Prämisse war „Bündnisse als Entscheidung" — aber es sollte benannt
werden, nicht nebenbei passieren.

## 5. ⚠ Was diese Entwürfe kosten

- **AL-62-Selbstschutz feuert am AUSGANG nicht mehr.** Ein Verbündeter, der von Anfang an dreimal so groß
  war, wird nach der Unterschrift dauerhaft geduldet. Nur der Eingang kann ihn noch ablehnen — und der
  sieht ihn laut #159 in 21 % der Fälle zu klein. Diese Pakte sind jetzt endgültig. Das ist der bewusste
  Preis von Entwurf 1, kein Nebeneffekt.
- **Der Sockel macht das BALANCED-Nachtragen (`ALLY_GRUDGE_BALANCED`) auf `small` unerreichbar.** Das Band
  1,1–1,25 öffnet sich erst ab neun eigenen Systemen; so groß ist auf dieser Karte schon fast dominant.
  Auf `medium`/`large` bleibt es lebendig. Ein Test-Fixture musste dafür von 7:6 auf 14:12 wachsen — das
  ist im Test vermerkt, statt es durch stillschweigendes Skalieren zu verstecken.
- **Weniger Pakte insgesamt** (1779 → 1560). Kein Verlust: ein Pakt, der eine Runde hält, gibt seinen
  Partner sofort wieder für den nächsten frei. Die alte Zahl zählte überwiegend Wiederholungen.

## Reproduzieren

```
for arm in "neither:lead_baseline,lead_floor" "baseline:lead_floor" \
           "floor:lead_baseline" "both:"; do
  GAMES=200 MAXT=80 RUN_TAG=hdip-160-${arm%%:*} WRS_SIM_BIN=exports/wrs_sim \
    WRS_ABLATE="${arm#*:}" python3 tools/run_heuristic_diplomacy_ab.py
done
python3 tools/analyze_hdip_churn.py <vier Verzeichnisse>
python3 tools/analyze_terminate_reasons.py <neither> <both>
```
