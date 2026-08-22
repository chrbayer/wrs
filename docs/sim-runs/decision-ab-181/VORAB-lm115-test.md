# Vorab festgelegt: wirken die vorgerechneten Größen an der Option? (2026-08-22)

**Anlass.** §10.4 der Schnappschuss-Analyse: die qwen-Modelle zitieren die vorgerechneten Größen am
häufigsten (28/40, 24/40) und sind zugleich am instabilsten (48 % gleiche `posture` über drei Seeds);
llama3.3 zitiert am seltensten (1/40) und ist vollkommen stabil (100 %). Die naheliegende Erzählung
lautet: *wer die Zahlen liest, reagiert auf sie; wer sie ignoriert, folgt einer festen Disposition.*
Sie war eine Beobachtung nach dem Blick auf die Daten. Dieser Lauf prüft sie.

## Eingriff

Aus dem Block `== LEGAL OPTIONS ==` werden die vorgerechneten Größen entfernt — **genau die Token, die
die Kennzahl als „zitiert" zählt**: `estDef`, `CAN-TAKE`, `too-strong`, `prod`, `reveals…-unseen`,
`frees`, `keeps`, `regrows+…`, `VIABLE`, `PAIRING`, `size>=…x`, `TRAP-no-room`, `hit-me`, `said-no`.
IDs, Entfernung, Reisezeit, Besitzer und Richtung **bleiben**. Alles außerhalb des Optionsblocks ist
unverändert (verifiziert: Text davor byte-identisch, 0 Resttreffer im Block, 2656 Token entfernt über
40 Bretter). Datei: `prompts-ohne-zahlen.json`.

## Fragen, VOR dem Lauf festgelegt

**F1 (Hauptfrage, llama3.3).** llama ist über drei Seeds zu 100 % stabil. Genau das macht es zum
empfindlichsten Prüfkörper: **jede** Änderung der `posture` zwischen „mit Zahlen" und „ohne Zahlen"
ist dort Signal, nicht Rauschen. Ändert sich nichts, benutzt llama die Zahlen tatsächlich nicht.
Ändert sich viel, benutzt es sie, ohne sie zu nennen — und die Erzählung aus §10.4 ist widerlegt.

**F2 (qwen-moe).** Bei einem Modell mit 48 % Eigeninstabilität zählt **nur der Überschuss**: die
Änderungsrate zwischen den Bedingungen muss die Änderungsrate INNERHALB einer Bedingung übersteigen.
Ohne diesen Vergleich misst man die Instabilität, nicht den Eingriff.

## Auswertungsregel, ebenfalls vorab

* Einheit ist das **Brett** (40), nicht der Aufruf — Wiederholungen sind verbunden.
* Verglichen wird die **Modalantwort** der drei Wiederholungen je Bedingung, für `posture` und
  `primary_target_owner`.
* Zusätzlich der **seedgleiche Paarvergleich** (Wiederholung r mit Zahlen gegen Wiederholung r ohne).
* Kennzahl je Modell: Anteil geänderter Bretter (zwischen) gegen Anteil uneiniger Bretter (innerhalb).
* Test: McNemar bzw. Fisher auf der Brett-Einheit. **Ein Ergebnis zählt nur, wenn der Überschuss
  besteht** — eine hohe Änderungsrate allein ist bei qwen bedeutungslos.
* ⚠ Zwei Modelle, zwei Felder = 4 Tests. Schwelle entsprechend p < 0,0125.

## Was dieser Lauf NICHT beantwortet

Ob die Zahlen zu **besseren** Zügen führen. Gemessen wird, ob die Entscheidung sich ändert — nicht,
ob sie sich zum Guten ändert.

---

## Nachtrag, ebenfalls VOR dem Ergebnis festgehalten (2026-08-22, llama bei 33/120)

**Frage des Nutzers: müsste der Test nicht für alle sieben Modelle laufen?** Ja — für die eigentliche
Hypothese schon. Sie behauptet einen ZUSAMMENHANG (wer zitiert, reagiert), und ein Zusammenhang
braucht mehr als zwei Punkte: llama und qwen unterscheiden sich in vielem, nicht nur im Zitieren.
Belastbar wäre erst eine Korrelation zwischen Zitierrate (1/40 … 28/40) und Ablations-Empfindlichkeit
über alle sieben.

**Kosten dafür:** ~12,6 h reine Rechenzeit über sieben Ladezyklen (Stufe-1-Mediane: llama 102 s,
Magnum 104 s, gemma dense 60 s, qwen3.8 44 s, Muse 40 s, qwen-moe 16 s, gemma MoE 13 s, je 120 Aufrufe).

**Darum gestuft, mit dieser Regel:**

* **Stufe A (läuft):** die beiden Extreme — llama3.3 (zitiert 1/40, 100 % stabil) und qwen-moe
  (zitiert 28/40, 48 % stabil). ~4 h.
* **Abbruchbedingung:** zeigt sich bei **beiden** keine Änderung über der jeweiligen Eigeninstabilität,
  ist die Erzählung aus §10.4 tot. Dann wird Stufe B **nicht** gefahren — die 12,6 h entfallen, und in
  die Analyse kommt der Nullbefund.
* **Fortsetzungsbedingung:** unterscheiden sich die beiden Extreme wie vorhergesagt, wird Stufe B
  gefahren (die übrigen fünf Modelle), und **erst dann** wird die Korrelation über alle sieben
  gerechnet. Vorher nicht — zwei Punkte ergeben keine Gerade.
* ⚠ Auch bei Fortsetzung bleibt n = 7 klein. Eine Korrelation über sieben Punkte ist ein Hinweis,
  kein Beweis; sie wird als solcher berichtet.
