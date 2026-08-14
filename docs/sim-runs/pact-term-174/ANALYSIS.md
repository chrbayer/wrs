# Der Pakt bekommt ein Ablaufdatum — und das Datum kostet nichts, die verhandelten Zahlen schon (2026-08-14)

**Frage (FUT-49 §3, Stufe 4 / ToDo #174).** Bis hierher war die **Kündigung der einzige Ausgang** eines
Bündnisses und damit der *normale*. Was ändert sich, wenn ein Pakt von selbst endet — und was ändert
sich zusätzlich, wenn die KI die beiden Vertragszahlen (Laufzeit, Kündigungsfrist) nach ihrer Lage
**variiert**, statt fest `5` und „unbefristet" zu senden?

**Aufbau.** Eine Binary, **vier Arme** über `WRS_ABLATE`, je 1600 Spiele (4 zyklische Taktik-Rotationen ×
400, BALANCE §17a), identische Seeds, `small`/4 Spieler/dom60/allied-victory/max-turns 80,
`--heuristic-diplomacy=1`.

| Arm | Schalter | Was er ist |
|---|---|---|
| `base` | `pact_term,varied_terms` | die Welt vor Stufe 4 |
| `term_only` | `varied_terms` | **AL-94 allein**: jeder Pakt läuft `ALLIANCE_TERM_DEFAULT` = 20 Runden |
| `full` | — | **AL-94 + AL-95**: die Heuristik stellt ihre beiden Zahlen selbst |
| `full_strict` | `strict_term_refusal` | wie `full`, aber `term_too_long` lehnt auch ein **mittleres** Angebot ab |

⚠ **Validierung zuerst, und diesmal gegen den richtigen Bezugspunkt.** Der erste Anlauf verglich `base`
mit den in AL-90 dokumentierten Zahlen (1553 Pakte, 340 geteilte Siege, 378 Zeitabläufe) — die passten
überhaupt nicht. **Sie konnten es auch nicht:** jene Serie liegt vor #139, #169 und #172, ihre absoluten
Werte sind längst nicht mehr die Grundlinie. Der brauchbare Bezugspunkt ist eine Binary aus dem
**vorherigen Commit** (`95d2c25`, gebaut in einem sauberen `git worktree`), auf denselben Seeds:

| | HEAD 95d2c25 | Arm `base` |
|---|---|---|
| Spiele / Pakte / Kündigungen | 1600 / 3277 / 2744 | **identisch** |
| Auflösungen / Abläufe / Absagen | 2701 / 0 / 8753 | **identisch** |
| geteilte Siege / Zeitabläufe / RUSH-Siege | 305 / 1114 / 53 | **identisch** |
| Median-Paktdauer / Summe aller Runden | 11 / 115510 | **identisch** |

Elf von elf Kennzahlen gleich. Erst damit ist der Rest der Tabelle etwas wert.

---

## 1. Das Ablaufdatum allein ist ergebnisneutral (Q2)

| | `base` | `term_only` |
|---|---|---|
| Pakte geschlossen | 3277 | **3803** (+16 %) |
| davon durch **Ablauf** beendet | 0 | **1046** (27,5 %) |
| durch Kündigung aufgelöst | 2701 | 2293 |
| **geteilte Siege** | **305** | **297** |
| Zeitabläufe | 1114 | 1117 |
| RUSH-Siege (Kontrolle) | 53 | 53 |
| mittlere Spiellänge | 72,2 | 72,3 |

Die offene Frage vor dem Lauf war, ob eine 20-Runden-Decke die geteilten Siege beschneidet — ein
geteilter Sieg braucht einen intakten Block, der `SHARED_WIN_MIN_HOLD_TURNS` gestanden hat. **Antwort:
nein.** 305 → 297 sind 0,5 Standardfehler (SE ≈ 15,7 bei n=1600); Zeitabläufe, Spiellänge und die
RUSH-Kontrolle stehen still.

Was sich ändert, ist ausschließlich der **Lebenszyklus**:

| Paktdauer | `base` | `term_only` |
|---|---|---|
| 6–10 t | 44 % | 39 % |
| 11–20 t | 35 % | **60 %** |
| 21–40 t | 17 % | **0 %** |
| > 40 t | 4 % | **0 %** |

Die 554 langen Pakte (21 % aller beendeten) verschwinden restlos und stapeln sich vor der Decke. Dass
trotzdem 16 % **mehr** Pakte entstehen, ist genau der beabsichtigte Effekt: ein ausgelaufener Pakt
hinterlässt keinen Cooldown (AL-94), das Paar darf sofort verlängern — und tut es.

## 2. Die variierten Zahlen kosten geteilte Siege (Q3)

| | `term_only` | `full` |
|---|---|---|
| Pakte geschlossen | 3803 | **4241** (+11,5 %) |
| Median-Paktdauer | 12 | **8** |
| Anteil 2–5 t | 1 % | **12 %** |
| Anteil 11–20 t | 60 % | 32 % |
| **geteilte Siege** | **297** | **265** (−10,8 %) |
| Zeitabläufe | 1117 | 1141 |
| RUSH-Siege (Kontrolle) | 53 | 57 |

**Der Mechanismus ist kein Fehler, sondern die Regel bei der Arbeit.** AL-84s Eingangsboden lehnt einen
Partner ab, der zugleich `lead_bar`-mal größer und zwei Systeme voraus ist — ein strikt weiteres Netz als
AL-95s 1,6×-Schranke. Die Heuristik ist beim **Vorschlagen** deshalb fast immer die größere Seite und
fragt fast immer die **kurze** Laufzeit an. Kürzere Pakte zahlen seltener aus; §3 sagt genau das voraus.

⚠ **Nicht einheitlich über die Rotationen**, und das gehört dazu: geteilte Siege `base`→`full` je
Rotation 91→68, 63→54, 78→**82**, 73→61. Drei von vier fallen, eine steigt. Der Gesamtabstand liegt bei
rund 2 SE — ein realer, aber moderater Effekt, keine deutliche Verschiebung.

Solosiege bleiben flach (195 / 200 / 202 über die drei ersten Arme), die Spiellänge ebenfalls (72,2 →
72,5). §7.9s „Entwarnung" — haltende Bündnisse verlängern die Partien nicht — gilt auch für eine Decke.

## 3. `term_too_long` musste weicher werden, und der Lauf zeigt warum (Q4)

Die **erste** Fassung lehnte jedes Angebot ab, das länger war als das, was die Regel selbst gefragt
hätte. Die vorregistrierte Erwartung dazu war **falsch** und ist es wert, festgehalten zu werden: ich
hatte notiert, sie werde „so gut wie nie feuern, weil beide Seiten dieselbe Regel fahren". Beide Seiten
rechnen das Verhältnis aber von **entgegengesetzten Enden** und durch **verschiedenen Nebel** — wer das
Brett als ausgeglichen liest, bietet die MITTLERE Stufe jemandem an, der KURZ will.

| | `full` (nur LANG wird abgelehnt) | `full_strict` (auch MITTEL) |
|---|---|---|
| `term_too_long` | **218** (2,2 % der Absagen) | **2493** |
| Pakte geschlossen | 4241 | **3859** (−9 %) |
| Spiele mit überhaupt einem Pakt | 1572 | 1551 |
| geteilte Siege | 265 | 251 |

Die strenge Lesart kostet knapp jeden zehnten Pakt und bringt nichts dafür. Ausgeliefert wird die weiche:
abgelehnt wird nur die **lange** Laufzeit, und das ist auch der einzige Fall, den §3 als Konflikt
beschreibt — „binde mich 40 Runden" an jemanden, der das Brett hält.

## 4. Was NICHT bewegt wurde (Q5)

| | base | term_only | full | full_strict |
|---|---|---|---|---|
| RUSH-Siege | 53 | 53 | 57 | 59 |
| mittlere Spiellänge | 72,2 | 72,3 | 72,5 | 72,7 |
| Spiele mit Pakt | 1573 | 1573 | 1572 | 1551 |

⚠ **Die RUSH-Kontrolle ist schwächer, als der Runner behauptet.** RUSH ist von der Diplomatie
ausgeschlossen (`_can_use_diplomacy`), aber es **profitiert**, wenn die Diplomaten schlechter fahren —
die Kontrolle kann also nicht zwischen „etwas anderes hat sich bewegt" und „die Bündnisse tragen weniger"
unterscheiden. Als reine Rausch-Schranke taugt sie (+6 auf n≈53 ist unter 1 SE), als Diskriminierung
nicht. Für den nächsten Lauf wäre ein echter Arm ohne Diplomatie (`--heuristic-diplomacy=0`) der bessere
Kontrollarm.

Der Anstieg von `attacks_me_now` (4458 → 5468) ist **Volumen, kein Verhaltenswechsel**: mehr endende
Pakte heißt mehr Neuanläufe heißt mehr Angebote und damit mehr Absagen jeder Art.

---

## 5. Was daraus folgt

1. **AL-94 ist abgenommen.** Ergebnisneutral über alle Kennzahlen, verändert nur die Form der
   Paktbeendigung — und macht damit das, wofür die Stufe da ist: der Ablauf wird der normale Ausgang,
   die Kündigung der Bruch.
2. **AL-95 ist eine Balance-Entscheidung, keine reine Reparatur.** Rund 10 % weniger geteilte Siege,
   nicht über alle Rotationen gleichgerichtet. Sie folgt direkt aus §3 („der Starke will kurz") und aus
   der Tatsache, dass die Heuristik strukturell fast immer der Starke ist. Wer mehr geteilte Siege will,
   dreht an `ALLIANCE_TERM_SHORT` (8) oder an der 1,6×-Schranke — **nicht** an der Regel selbst.
3. **Die LANGE Stufe ist auf dem Vorschlagspfad der Heuristik unerreichbar** (AL-84s Boden lehnt jedes
   Brett ab, auf dem sie zustande käme). Sie wird nur beim **Bewerten** eines Angebots gelesen. Geprüft
   wird sie erst durch den LLM-Zweig, dessen Gegenstück ein Urteil ist, das die Persona abwägt.
4. **Offen, und Sache des LLM-Laufs:** ob das Modell die beiden Zahlen VARIIERT und ob es sie im `reason`
   **begründet**. §7.9s Prüfkriterium ist die Begründung, nicht die Häufigkeit — und ein gepaarter
   Vorher/Nachher-Vergleich ist ohne Sampling-Seed weiterhin unmöglich (**ToDo #173**).
