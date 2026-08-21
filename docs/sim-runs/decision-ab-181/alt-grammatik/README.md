# Antworten unter der ALTEN Grammatik (bis 2026-08-19)

Alles hier entstand mit `ws ::= [ \t\n]*` (unbegrenzt, LM-99) und einem freien `int` für System-IDs
(LM-100). **Nicht mit neueren Läufen in eine Tabelle stellen.**

Zwei Dinge sind dadurch verzerrt:

- **Der Leerraum-Ausreißer.** `answers-s2-llama33.jsonl` enthält eine Antwort mit 56 925 Zeichen aus
  300 Wiederholungen eines Einrückungsblocks. Das sah nach einer Modellmacke aus und war die
  Grammatiklücke — sie konnte an JEDER Fuge auftreten, nur unterschiedlich oft je Modell.
- **Freie IDs.** Modelle konnten `-1` oder ein beliebiges System schreiben; solche Vorschläge fallen
  beim Parser durch. Unter LM-100 sind sie nicht mehr erzeugbar, die Fehlerklasse existiert nicht mehr.

⚠ `prompts.json` wurde für neue Läufe auf `ws {0,10}` nachgezogen. **LM-100 lässt sich hier nicht
ehrlich nachziehen:** die Einträge tragen nur Text, keinen Brettzustand. Eine Rekonstruktion der
legalen IDs aus dem Optionsblock ist gegen dieses Archiv nicht prüfbar, weil nicht festgehalten ist,
welche Vorschläge akzeptiert wurden — 39 von 142 IDs aus llamas Antworten liegen außerhalb der
rekonstruierten Mengen, und ob das an der Rekonstruktion oder an illegalen Vorschlägen liegt, ist
nicht entscheidbar. Wer LM-100 auch auf diesem Strang messen will, braucht einen NEUEN Brettsatz aus
Partien unter dem neuen Code.

---

⚠ **`answers-llama33.jsonl` (Stufe 1) wurde ins Hauptverzeichnis zurückgeholt.** Für Stufe 1 wurde
NACHGEMESSEN, dass die alte Grammatik keinen Unterschied macht: längste Leerraumkette 1 Zeichen, keine
einzige über 10 — `ws {0,10}` hätte die Ausgabe nicht verändert. Der Satz ist damit gleichwertig zu
einem Neulauf und wird im Sechs-Modell-Vergleich mitgeführt. Das spart einen 3,5-Stunden-Lauf.
Stufe 2 (`answers-s2-llama33.jsonl`) bleibt hier: dort steht eine Leerraumkette von 56 872 Zeichen.
