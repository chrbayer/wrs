# Die Verhandlungsbuchführung schließt — und nennt sofort die Ursache (2026-08-09)

**Aufbau.** 800 Spiele (4 Taktik-Rotationen × 200, BALANCE §17a), 4 Spieler, small, dom60, geteilter Sieg
an, max. 80 Runden, `--heuristic-diplomacy=1`. Kein A/B: es geht um den **Trichter**, nicht um einen
Vergleich.

---

## 1. Vorher war der letzte Schritt unsichtbar

Bis #154 endeten **87 %** aller Verhandlungen ohne jedes Ereignis. Der Ablauf einer Frist filterte die
Liste wortlos, und wer eine **Gruppe** abbrach, protokollierte nur das Paar, das er angeklickt hatte —
die Geschwisterpaare verschwanden. Im MP-Zweig ging `negotiation_expired` an die Clients, aber **nie ins
Log**, und der Obsoleszenz-Fall protokollierte dort gar nicht.

Jetzt hat jede Verhandlung genau einen Ausgang (`run_checks.sh nledger` erzwingt es):

| Ereignis | Zahl |
|---|---|
| `negotiation_started` | 10 363 |
| `formed` | **1 085** |
| `negotiation_expired` | **8 653** |
| `negotiation_obsolete` | 96 |
| `negotiation_blocked` | 405 |

> ⚠ **KORREKTUR (2026-08-09, ein Tag später):** Abschnitt 2 unten deutet den Befund FALSCH. Die Ablehnung
> existierte sehr wohl als Handlung — `_compute_diplomacy_actions` liefert seit jeher ein `cancel`. Der
> Simulator übergab der Heuristik nur nie die offene Verhandlungsliste (`compute_ai_decisions`,
> `p_negotiations` mit Vorgabewert `[]`), sodass sie im Sim **kein einziges eingehendes Angebot sah**.
> Mit demselben Code wurden aus 0 Abbrüchen **5624** und aus 8507 Abläufen 3638; Dreierblöcke stiegen von
> 1 auf 102 Spiele. Siehe `docs/sim-runs/sighted-155`. Die Zahlen unten bleiben als Messung korrekt, ihre
> Deutung nicht.

## 2. Der Befund: es wird nicht abgelehnt, es wird ausgesessen

**83 % aller Verhandlungen laufen schlicht ab.** Nicht abgelehnt — **abgelaufen**. Ein „Nein" ist im Spiel
keine Handlung: wer ein Angebot nicht will, tut nichts, und das Angebot steht die vollen
`ALLIANCE_NEGOTIATION_TURNS = 10` Runden weiter.

Damit schließt sich die Kette aus #153:

1. Ein Block lässt **eine Aufnahme gleichzeitig** zu (Stufe 3′b) — die Regel arbeitet korrekt.
2. Eine nicht beantwortete Aufnahme belegt diesen Platz **10 Runden**.
3. Pakte leben im Median 5–10 Runden — der Block löst sich oft auf, bevor sein Platz frei wird.

## 3. Und deshalb entsteht kein einziger Block

| Blockbeitritt (800 Spiele) | |
|---|---|
| Verhandlungen begonnen | 117 |
| **zum Pakt geführt** | **0** |
| abgelaufen | 116 |
| abgewiesen `bloc_busy` / `bloc_under_notice` / Gesamtblock | 52 / 59 / 8 |

**Null von 117.** Eine Aufnahme braucht *k* Paare, die **gemeinsam** abschließen; jedes einzelne Paar
braucht ein aktives Ja der Gegenseite, und ein Nein sieht aus wie Schweigen. Bei zwei Paaren ist die
Wahrscheinlichkeit, dass beide Gegenüber binnen zehn Runden zustimmen, praktisch null.

Frische Paare gelingen zu 10,6 % — das reicht für Zweierbündnisse und für nichts darüber.

## ⚠ 4. Was daraus folgt (nicht in diesem Lauf umgesetzt)

Der Hebel ist, **das Nein zu einer Handlung zu machen**: eine abgelehnte Verhandlung endet sofort statt
nach zehn Runden, und der Aufnahmeplatz des Blocks wird frei. Das ist ToDo **#139**, das damit von einer
Regelfrage zu einer gemessenen Ursache wird.

⚠ **Nicht vorschnell die Sperre lockern.** #153 hat gezeigt, dass Stufe 3′b tut, was sie soll; sie zu
öffnen erzeugte nur mehr gleichzeitig steckende Aufnahmen. Zuerst muss der Abschluss funktionieren.

## Reproduzieren

Vier Rotationen `./exports/wrs_sim --headless -- --sim --games=200 --seed=1000 --players=4 --map=small
--tactics=<rotation> --max-turns=80 --dominance=60 --heuristic-diplomacy=1 --out=<dir>/r<N>`, dann
`python3 tools/analyze_alliance_funnel.py <dir>`.
