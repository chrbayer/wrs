# Der Pakt selbst erzeugt den Grund, ihn zu verlassen (2026-08-10)

**Frage.** #158 hat aufgedeckt, dass 43 % der Pakte binnen einer Runde sterben. #159 fragt: **welcher
Grund trägt das?** Nicht raten — #149/#150 waren zwei wirkungslose Reparaturen, die genau daraus entstanden.

**Aufbau.** 1600 Spiele (4 Rotationen × 200 × zwei Arme, BALANCE §17a), `--victory=dom60
--allied-victory=1`. Seit #159 führt `terminate_initiated` den Grund-Token mit; das Paktalter kommt aus
dem `formed`-Ereignis derselben `alliance_id` **im selben Spiel**.

---

## 1. Ein Grund trägt fast alles

| Grund | gesamt | Alter 0 | 1 | 2–4 | 5–9 | 10+ |
|---|---|---|---|---|---|---|
| `outgrows_me` | **1392 (97 %)** | 5 | **751** | 228 | 283 | 125 |
| `fenced_me_in` | 27 (2 %) | – | 6 | 3 | 11 | 7 |
| `allied_with_my_attacker` | 14 (1 %) | – | 1 | 2 | 11 | – |

**99 % aller Sofortkündigungen sind `outgrows_me`, und 751 davon liegen bei Paktalter genau 1.** Ein
Gipfel bei exakt einer Runde ist kein Verschleiß, das ist ein **Sprung**.

ℹ `endgame_deadlock` und `endgame_betray` feuern 0×. Das ist hier korrekt und kein toter Code: beide
sitzen hinter `if not allied_victory`, und dieser Arm spielt mit geteiltem Sieg. Der Abdeckungswächter in
`run_checks.sh cons` erreicht sie mit 1810 bzw. 415 Brettern.

## 2. Woher der Sprung kommt: der Pakt schenkt Sicht

Geteilte Sicht ist der Hauptvorteil eines Bündnisses (AL-48/AL-49, „the one benefit"). `outgrows_me`
vergleicht `theirs_t` — die Zahl der **gesehenen** Systeme des Partners — gegen die eigenen. Der Eingang
prüft dieselbe Regel, aber **vor** dem Vertrag, also auf der kleineren Sicht.

Sonde über 100 Spiele, an beiden Stellen:

| Am EINGANG (2586 als annehmbar beurteilte Kandidaten) | |
|---|---|
| Partner nur teilweise gesehen (`known < true`) | **59 %** |
| Gate sagt ja, obwohl die WAHRE Größe schon über 1,25× lag | **21 %** |
| Median gesehen / Median wahr | **2 / 3** |

| Am AUSGANG (167 Runden, in denen `outgrows_me` feuert) | |
|---|---|
| `known == true` — der Verbündete ist jetzt voll sichtbar | **99 %** |
| Median eigene / gesehene / wahre Systeme | **2 / 5 / 5** |

**Die Kette ist damit geschlossen.** Ich sehe zwei deiner Systeme und unterschreibe. Der Pakt öffnet mir
deine Karte. Eine Runde später sehe ich fünf, meine eigene Regel sagt „dieser Verbündete ist mir
davongewachsen", und ich kündige. **Der Partner ist nicht gewachsen — ich habe ihn vorher nur nicht
gesehen.**

Der Eingang kann das nicht abfangen: er müsste eine Information verwenden, die es erst nach der
Unterschrift gibt. Das ist keine Lücke im Gate, sondern eine Regel, die eine Größe misst, **die der Pakt
selbst verändert**.

## 3. Und ein zweiter, unabhängiger Beitrag: der Nenner ist zu klein

| Am Ausgang | |
|---|---|
| eigenes Reich ≤ 3 Systeme | **83 %** |
| ein Systém weniger beim Verbündeten hätte NICHT ausgelöst | **56 %** |

`lead_bar` ist ein **Verhältnis**. Bei zwei eigenen Systemen ist jeder einzelne Stern des Partners ein
Sprung von 0,5. Über die Hälfte dieser Kündigungen hängt an genau einem System — das ist keine Entscheidung
über einen Bündnispartner, das ist Rundungsrauschen mit einer Kündigungsfrist.

## 4. ⚠ Was NICHT gemessen wurde

- **Ob eine Reparatur hilft.** Dieser Lauf sagt, *warum* gekündigt wird, nicht, was ein anderer Entwurf
  bewirkt. Jede der Optionen unten braucht ihr eigenes gepaartes A/B.
- **Der LLM-Zweig.** Er kündigt über Prosa, nicht über diese Token; sein Gegenstück zu `outgrows_me` ist
  seit #123 **ereignisförmig** („pulled ahead THIS turn", „widened the gap") und seit #148 um eine
  einmalige Zeile bei Vertragsschluss ergänzt. Genau die Unterscheidung, die der Heuristik fehlt.

## 5. Optionen (nicht umgesetzt — Entwurfsentscheidung)

1. **Wachstum gegen eine Grundlinie messen, nicht gegen den Absolutwert.** Bei Vertragsschluss die
   (dann voll sichtbare) Größe des Partners festhalten; `outgrows_me` feuert erst, wenn er **ab da**
   davonzieht. Deckt sich mit dem, was der Regelkommentar immer behauptet hat („keeps pulling ahead"),
   und bringt die Heuristik auf dieselbe Ereignisform, die der LLM-Zweig seit #123 hat.
   ⚠ Preis: die AL-62-Selbstschutzlage („der Partner IST viel größer") feuert dann nie mehr — sie müsste
   an den Eingang, und dort ist sie unsichtbar.
2. **Absoluter Sockel neben dem Verhältnis** (der Verbündete muss auch *n* Systeme mehr halten).
   Behebt Abschnitt 3, nicht Abschnitt 2.
3. **Schonfrist**: `outgrows_me` erst ab Paktalter *n*. Billig und wirksam gegen den Gipfel bei 1 — aber
   willkürlich, und es verdeckt die Ursache, statt sie zu beheben. Genau die Art Pflaster, die #158 gerade
   entfernt hat.

Empfehlung: **1 plus 2**, und 1 zuerst, weil es die eigentliche Ursache trifft. Beides gepaart messen.

## Reproduzieren

```
GAMES=200 MAXT=80 RUN_TAG=hdip-reasons159 WRS_SIM_BIN=exports/wrs_sim python3 \
  tools/run_heuristic_diplomacy_ab.py
python3 tools/analyze_terminate_reasons.py <run-dir>
```

Abschnitt 2/3 stammen aus einer **temporären** Sonde in `AiController` (zwei `print`s: am Eingang, wenn
`_would_leave_at_once` einen Kandidaten durchlässt, und am Ausgang, wenn `outgrows_me` feuert; jeweils
eigene / gesehene / wahre Systemzahl). Sie ist nicht committet; `visibility-probe.txt` ist ihre Rohausgabe.

⚠ **Die Sonde ging beim ersten Versuch im Fortschrittsbalken unter.** Der Simulator schreibt Punkte ohne
Zeilenumbruch, also klebten die `print`s an dieser Zeile und `grep "^PROBE"` fand nur ein Sechstel davon.
Rohausgabe in eine Datei, dann `grep -o` — nicht am Anker filtern.
