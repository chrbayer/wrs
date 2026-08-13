# Zwei LLM gegen zwei Heuristiken — die Zweige vertragen sich, aber eine Regel blockiert die Hälfte (2026-08-13)

**Anlass.** Beide Zweige liefen bisher **getrennt**: die Heuristik in 1600-Spiele-Serien, der LLM in
Vierertischen aus lauter Modellen. Diese Sitzung hat an beiden Großes geändert (Heuristik #158–#169,
Prompt #139/#148–#165) — ob sie **miteinander** funktionieren, war unbelegt.

**Aufbau.** Zyklische Slot-Rotation von [LLM, LLM, Heuristik, Heuristik]; jeder Slot ist in genau zwei
der vier Rotationen ein LLM (BALANCE §17a für den gemischten Fall). 2 Seeds × 4 Rotationen = **8 Partien**,
100 Runden, dom60, `--heuristic-diplomacy=1`. 6,1 Stunden.

Die drei Fragen standen **vor** dem Lauf fest (`tools/run_mixed_table.py`).

---

## 1. Integration: ja — und der vorab benannte Verdacht trifft zu

**Pakte entstehen quer über die Zweige**, in 7 von 8 Partien: **22 HEU-LLM-Pakte**.

| Paarung | Verhandlungen | Pakte | Erfolgsquote | je möglichem Paar |
|---|---|---|---|---|
| HEU-LLM | 90 | **22** | **24,4 %** | 22,5 Verh. / 5,5 Pakte |
| HEU-HEU | 32 | 12 | 37,5 % | 32,0 / 12,0 |
| LLM-LLM | 9 | 7 | **77,8 %** | 9,0 / 7,0 |

⚠ **Zweigübergreifend gelingt es am seltensten.** Die Ursache ist eindeutig und war vorab benannt:

> **51,9 % aller `negotiate`-Aktionen des LLM (27 von 52) tragen eine Zahlung im Term** — und die
> Heuristik lehnt nach **AI-70** *jedes* Angebot mit einer Zahlung ab, ohne jede Abwägung.

Rund die Hälfte aller LLM-Angebote an eine Heuristik ist damit **bei der Zustellung tot**, aus einem
Regelgrund und nicht aus einer Entscheidung. Genau dafür wurde der Verdacht vorher aufgeschrieben: ohne
ihn läse sich die Zahl als „die KIs mögen sich nicht".

**Und die Ablehnung ist einseitig:** von 58 Abbrüchen kommen **57 von der Heuristik**, einer vom LLM. Die
Heuristik hat ein explizites Eingangsgate (AL-76/AL-77), der LLM sagt praktisch nie nein — er lässt
auslaufen oder stimmt zu.

`negotiation_blocked` meldet ausschließlich `bloc_busy` (23×) — die AI-70-Ablehnung erscheint dort nicht,
weil sie ein stilles `return false` in `_evaluate_incoming_offer` ist. **Sie ist im Log unsichtbar**; nur
die Kreuzung von LLM-Aktionen mit Ablehnungen macht sie sichtbar.

## 2. Verhalten je Entscheidung (LLM-Seite, 1014 Entscheidungen)

| | je Entscheidung |
|---|---|
| `seek_ally` | 8,8 % |
| `negotiate` | 5,1 % |
| `approve` | 3,3 % |
| `affirm` | 18,0 % |
| `terminate` | **0,6 %** |
| `cancel` | 0,1 % |

Kündigungsgründe der **Heuristik** (AL-83): `outgrows_me` 19, `allied_with_my_attacker` 4. Sieben
Kündigungen kamen von der LLM-Seite (dort steht die Begründung als Prosa im Entscheidungslog).

ℹ `allied_with_my_attacker` feuert hier **4×** — in den reinen Heuristik-Serien waren es 1–2 % der
Kündigungen. Am gemischten Tisch entstehen offenbar öfter Blöcke, in denen ein Angreifer sitzt.

## 3. Ausgang — ausdrücklich schwach

| Partie | Sieger | Runden |
|---|---|---|
| s42-rot0 | LLM (merchant) | 19 |
| s42-rot1 | Timeout | 100 |
| s42-rot2 | HEU (fortress) | 49 |
| s42-rot3 | Timeout | 100 |
| s43-rot0 | Timeout | 100 |
| s43-rot1 | LLM (merchant) | 44 |
| s43-rot2 | HEU (balanced) | 76 |
| s43-rot3 | LLM (warlord) | 85 |

**LLM 3 · Heuristik 2 · Timeout 3.**

⚠ **Das ist keine Aussage.** Bei acht Partien und der Partie als Einheit der Unabhängigkeit (#170) trägt
3:2 nichts — ein Vorzeichentest bräuchte 6:0 für p = 0,031. Die Zahl steht hier, weil sie vorab als
Beobachtung angekündigt war, nicht als Ergebnis.

## 4. Was daraus folgt

- **Die Zweige arbeiten zusammen.** Pakte über die Grenze entstehen, halten und werden gekündigt; die
  Diplomatie-Maschinerie funktioniert gemischt. Das war die eigentliche Frage.
- ⚠ **AI-70 ist am gemischten Tisch teuer.** Es kostet rund die Hälfte aller LLM→Heuristik-Angebote, und
  zwar unsichtbar. Das ist derselbe Vorbehalt, den FUT-49 §7.7 für Stufe 5 aufgeschrieben hat („die
  Heuristik lehnt jeden bezahlten Term ab") — hier wird er zum ersten Mal **gemessen**, und er wirkt
  schon heute, nicht erst mit der Telemetrie.
- **Empfehlung:** §7.7 **Weg 1** (Heuristik lernt eine minimale Term-Bewertung) wird damit von einer
  Vorbedingung für Stufe 5 zu einer eigenständigen Verbesserung. Mindestens aber sollte die AI-70-
  Ablehnung **protokolliert** werden — eine Regel, die die Hälfte aller Angebote verwirft und im Log
  nicht vorkommt, ist die Form von Defekt, die diese Sitzung sechsmal gefunden hat.

## Reproduzieren

```
WRS_SCRATCH=<dir> WRS_SIM_BIN=exports/wrs_sim python3 tools/run_mixed_table.py mixed171
```
