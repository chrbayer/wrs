# Der Kandidatenpool war zugewachsen — Aktualität sperrt, Erinnerung rabattiert (2026-08-08)

**Aufbau.** Identisch zu `hdip-cons151`: gepaartes A/B auf `--heuristic-diplomacy`, vier zyklische
Taktik-Rotationen (BALANCE §17a), 200 Spiele je Rotation und Arm = **800 je Arm, 1600 insgesamt**.
4 Spieler, small, dom60, geteilter Sieg an, max. 80 Runden. Binary `exports/wrs_sim_hdip6`.

---

## 1. Zuerst gemessen, dann geändert

Ausgangsfrage war #152: *warum entstehen in der Heuristik praktisch keine Blöcke?* Der Verdacht lag auf
dem Aufnahmeweg. Eine Sonde über 120 Spiele, die **jede Kandidatenprüfung** mit ihrem Ausgang protokolliert
(`tools/analyze_alliance_funnel.py` für den Trichter, die Sonde selbst temporär im Controller), zeigte
etwas anderes:

| Runden | Kandidatenprüfungen | wegen Angriffsvorgeschichte gesperrt |
|---|---|---|
| 1–10 | 1 041 | 5,6 % |
| 21–30 | 4 555 | 51,7 % |
| 41–50 | 5 043 | 79,4 % |
| 71–80 | 3 167 | **95,2 %** |

`attacker_history` zählt **nur hoch und wird nie vergeben**. Ein Angriff in Runde 3 sperrte das Bündnis
mit diesem Spieler für die restlichen 77 Runden. Und weil ein Block einen bestehenden Pakt **plus** einen
dritten Bewerber braucht, kann er nur spät entstehen — genau dann, wenn die Tür schon zu ist.

⚠ **Es war derselbe Widerspruchstyp wie #151**, nur in der Richtung, die die dortige Eigenschaftsprüfung
nicht sieht: der **Eingang** las die Vorgeschichte als absolutes Veto, der **Ausgang** dieselbe
Vorgeschichte als **Rabatt** (`ALLY_GRUDGE_*`). Ein zu strenger Eingang verletzt „unterschreibe nichts,
was du sofort fallen lässt" nicht — er kostet nur Pakte. Hier kostete er fast alle.

## 2. Die Änderung

**Aktualität sperrt, Erinnerung rabattiert.** `recent_attackers` ist eine TTL über
`ALLY_ATTACK_VETO_TURNS = 10`, die wie `damaged_systems` jede Runde altert; `attacker_history` bleibt
daneben und behält seine eine verbliebene Aufgabe, den Geduldsrabatt. Das ist genau die Trennung, die der
hdip-Test schon in Worten hinschrieb: *ein Partner, der vor dem Pakt angriff, senkt die Schwelle — und ein
ehemaliger Feind ist genau der, mit dem ein Pakt am meisten wert ist.*

## 3. Ergebnis

| (Diplo-Arm, 800 Spiele) | #151 | **#152** |
|---|---|---|
| Pakte geschlossen | 753 | **1032** (+37 %) |
| **geteilte Siege** | 129 | **197** (+53 %) |
| Zeitabläufe | 540 | **484** (−10 %) |
| nie gekündigt | 18 % | **23 %** |
| Median Runden bis Kündigung | 5 | 5 |
| binnen 1 Runde gekündigt *(je Pakt)* | 22 % | 25 % |

| Siegrate | #151 | #152 |
|---|---|---|
| BALANCED | 0,167 | 0,180 |
| FORTRESS | 0,070 | **0,106** |
| ECONOMY | 0,059 | 0,081 |
| **RUSH** *(ohne Diplomatie — eingebaute Kontrolle)* | 0,033 | **0,030** |

Die drei diplomatischen Personas steigen, **RUSH steht still** — es hat keine Diplomatie, dort darf sich
nichts bewegen. Der Kontrollarm ohne Diplomatie ist mit **626 Zeitabläufen** bitgleich zu allen
Vorgängerserien. Beides zusammen belegt, dass ausschließlich der Diplomatiepfad betroffen ist.

FORTRESS gewinnt am meisten (+51 % relativ), was zur Persona passt: der loyale Verteidiger ist der, dem
ein Bündnispartner am meisten nützt und den das Veto am härtesten traf.

## ⚠ 4. Die Ausgangsfrage ist NUR ZUR HÄLFTE beantwortet

**Blöcke entstehen weiterhin nicht:** 1 Spiel von 800 mit einem Dreierblock, keines mit einem Viererblock —
**unverändert** gegenüber #151, trotz 37 % mehr Pakten. Der Trichter zeigt, wo es jetzt klemmt:

| | #151 | #152 |
|---|---|---|
| Beitrittsverhandlungen begonnen | 100 | 161 |
| davon zum Pakt geführt | 2 (2,0 %) | **2 (1,2 %)** |
| abgelehnt `bloc_busy` | 43 | **67** |
| abgelehnt `bloc_under_notice` | 21 | **34** |
| spurlos verschwunden | 34 | 58 |

**63 % aller Beitrittsversuche scheitern an `bloc_busy` / `bloc_under_notice`.** Beides sind gewollte
Regeln (Stufe 3′b: eine Aufnahme je Block gleichzeitig; 3′c: kein Beitritt in einen Block unter
Kündigungsfrist) — aber eine Aufnahme braucht **eine bilaterale Verhandlung je Mitglied**, und ob die
Heuristik diese gemeinsam eröffnet oder nacheinander (womit die erste die zweite als „busy" abweist), ist
**noch nicht gemessen**. Das ist die nächste Sonde, nicht die nächste Vermutung.

Zweiter offener Posten, der beide Läufe betrifft: **von 9890 Verhandlungen führen 1030 zum Pakt**, 8589
verschwinden **ohne jedes Ereignis**. Es gibt keinen Log-Eintrag für Ablehnung, Ablauf oder Rücknahme —
das ist dieselbe Lücke, die ToDo #139 beschreibt, und sie macht 87 % des Trichters unbeobachtbar.

## Reproduzieren

`GAMES=200 MAXT=80 RUN_TAG=hdip-forgive152 WRS_SIM_BIN=exports/wrs_sim_hdip6 python3
tools/run_heuristic_diplomacy_ab.py`; Auswertung `tools/analyze_hdip_churn.py <lauf> [<vergleich>]` und
`tools/analyze_alliance_funnel.py <lauf>`.
