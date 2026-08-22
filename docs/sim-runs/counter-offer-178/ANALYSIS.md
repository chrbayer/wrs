# Gegenangebote: der Handel funktioniert, das Ergebnis bewegt sich nicht (ToDo #178 / AL-100, 2026-08-22)

**Frage, vorab im ToDo festgelegt.** Nicht die Zahl der Updates — die steigt trivial —, sondern ob ein
Gegenangebot **zu einem Abschluss führt, den die erste Fassung nicht bekommen hätte**: Pakte, deren
Terme sich zwischen Beginn und Abschluss geändert haben.

**Aufbau.** 2 Arme × 4 Taktikrotationen × 25 Partien = **200 Partien**, beide Arme aus DERSELBEN Quelle,
nur `WRS_ABLATE=counter_offer` unterscheidet (#174). `--heuristic-diplomacy=1 --allied-victory=1`,
kleine Karte, 120 Runden. Einheit ist die **Partie** (n = 100 je Arm).

| | mit Gegenangebot | ohne | p (Permutation) |
|---|---|---|---|
| **Pakte je Partie** | **4,00** | 3,16 | **0,0067** |
| davon nach einem Gegenangebot | **101 (25,2 %)** | 21 (6,6 %) | — |
| Updates | 151 | 57 | — |
| abgebrochene Verhandlungen | 520 | 737 | — |
| abgelaufene Verhandlungen | 5,16 | 5,22 | 0,93 |
| aufgelöste Pakte | 1,67 | 1,39 | 0,16 |
| **geteilte Siege** | **42** | 39 | **0,78** |

## 1. Das Kriterium ist erfüllt

**101 Pakte (25,2 %) kommen mit geänderten Termen zustande**, gegen 21 (6,6 %) im Kontrollarm. Und der
Zuwachs insgesamt (+84 Pakte) entspricht fast genau der Differenz dieser Pakte (+80) — der Effekt kommt
aus dem Mechanismus selbst, nicht aus einem allgemeinen Anstieg. Ein Viertel aller Bündnisse entsteht
jetzt durch Feilschen; vorher war „verhandeln" das Ausfüllen von Feldern durch eine Seite.

Die Abbrüche fallen von 737 auf 520: ein zu langes Angebot endet nicht mehr im Nichts, sondern in einer
Gegenzahl.

## 2. Die Entwurfsgefahr ist ausgeblieben

Die im ToDo benannte Sorge war, zwei Heuristiken könnten sich bis zum Verhandlungsablauf gegenseitig
überbieten. **Abgelaufene Verhandlungen: 5,16 gegen 5,22 (p = 0,93)** — unverändert. Die Grenze (höchstens
ein Gegenangebot je Seite, plus `last_modified_by != pid`) trägt.

Auch brüchiger sind die Pakte nicht: Auflösungen +0,28 je Partie bei p = 0,16, und die Auflösungsquote
liegt bei 42 % gegen 44 % — praktisch gleich. Es gibt mehr Pakte, nicht schlechtere.

## 3. ⚠ Aber die geteilten Siege bewegen sich nicht

**42 gegen 39 von 100 Partien, p = 0,78.** Das ist die Kennzahl, um die es FUT-49 geht (Punktewertung
3/1/0), und sie steht still — bei 27 % mehr Pakten.

Das ist kein Widerspruch, sondern eine Aussage über die Wirkungskette: **mehr Bündnisse heißt nicht mehr
gemeinsame Siege.** Ein Pakt mehr zu schließen ändert nichts daran, wer am Ende die Schwelle erreicht.
Denselben Bruch zeigte schon #160: dort bewegte erst die Eingangs-Grundlinie die geteilten Siege
(262 → 341), nicht die Zahl der Verhandlungen.

⚠ **Was daraus NICHT folgt:** dass der Mechanismus nutzlos ist. Er war die Voraussetzung dafür, dass
Stufe 5 überhaupt einen Handel bepreisen kann — §7.6 begründet die Telemetrie-Stufe damit, es bleibe
„eine Zahl gegen eine Zahl, also ein echter Handel", und ein Handel braucht einen Rückweg. Der ist jetzt
da und nachweislich benutzt.

⚠ **Was ebenfalls nicht folgt:** dass eine zweite Verhandlungsachse die Siege bewegen wird. Die erste
bewegt sie nicht.

## Messfehler auf dem Weg, beide gefunden

1. **Erster Lauf ohne `--allied-victory`.** Geteilte Siege waren strukturell unmöglich (0/0), und
   schlimmer: ohne geteilten Sieg fehlt der KI der Anreiz zum Bündnis, `_evaluate_alliance_want` liest
   das Feld. Der Lauf maß ein anderes Spiel und wurde verworfen.
2. **Das Kriterium war zunächst falsch verknüpft.** `formed` trägt `alliance_id`, `negotiation_updated`
   trägt `negotiation_id` — die Zuordnung musste über das SPIELERPAAR und den Zeitraum laufen. Die erste
   Fassung ergab „0 von 433" und hätte den Mechanismus für wirkungslos erklärt.
