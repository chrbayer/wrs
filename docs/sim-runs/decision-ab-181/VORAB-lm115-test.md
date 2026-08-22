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
