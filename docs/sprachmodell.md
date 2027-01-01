# Sprachmodell als Mitspieler (Option, nicht gebaut)

Entscheidung vom 2027-01-01 (Christoph): vorerst nicht im Spiel. Ein Modell ist nicht überall verfügbar, und die erste Fassung brachte dem Spieler nichts. Es wird später ein eigenes Kapitel, in dem es wirklich etwas beiträgt.

## Was es schon gab
Eine erste Fassung ist in der Git-Geschichte, zuletzt in `7408caa` (`advised_turn.dart`, `advisor.dart`, `ask_model.dart`). Das Modell wählte aus Angriffen mit mindestens 50 % Chance, die der Computer ausgerechnet hatte, und eine der vier Arten für alles Übrige.

- Gemessen mit Qwen3.6-35B-A3B auf `llama-server`: etwa 2,4 s je Zug, keine unbrauchbare Antwort bei 282 Fragen, 4 von 6 Partien zu zweit gegen „Ausgewogen“ gewonnen. Zu wenige für ein Urteil, und mit den alten Batterieregeln.
- Es lief nur in Spielen am Gerät und mit einem eigenen Server.
- Für den Menschen war kaum zu merken, dass ein Modell mitspielt.

## Wozu es gut sein soll
Nicht, um stärker zu spielen, dafür reicht der normale Computer. Es soll ein **Gegenüber mit Persönlichkeit** sein. Vorgeschlagene Reihenfolge:

1. **Charakter und kurze Funksprüche:** Name und Art, Meldungen bei Ereignissen wie Angriff oder Verrat. Ändert die Balance nicht.
2. **Gedächtnis:** Das Spiel führt Buch, wer wen angegriffen, beschenkt oder verraten hat (FUT-47). Darauf beziehen sich die Funksprüche.
3. **Bündnisse:** selbst annehmen, ablehnen und kündigen. Im Godot-Spiel der aufwendigste Teil.
4. **Chat:** ihm schreiben und Antwort bekommen (FUT-27).

## Was vorher zu klären ist
- **Verfügbarkeit:** Wo läuft das Modell, damit es jeder nutzen kann? Auf dem Spielserver, auf dem eigenen Rechner oder klein auf dem Gerät? Was ist ohne Modell, auch online?
- Lohnen sich Funksprüche auch **ohne Modell**, aus festen Sätzen je Charakter? Dann hätten alle etwas davon.

## Was sich bewährt hat
- Das Modell wählt nur aus gültigen Möglichkeiten; Mengen und Regeln kommen vom Regelkern. Aussichtslose Angriffe nicht anbieten, es nimmt sie an.
- Zahlen an der Möglichkeit wirken besser als Regeln im Text. Die Anleitung bei jeder Regeländerung anpassen, eine veraltete ist schlimmer als keine.
- Es bekommt nur die Sicht seines Platzes, und der normale Computer springt ein, wenn es nicht brauchbar antwortet.
- Nachdenken im Modell abschalten (`--reasoning-budget 0`), das war ebenso gut und viel schneller.
- Pläne nicht in Funksprüchen verraten; der Gedanke zu einem Zug gehört höchstens in eine Rückschau.
