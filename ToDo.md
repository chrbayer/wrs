> **Zweig `flutter`:** Dieses Dokument beschreibt das Godot-Spiel (Zweig `master`) und dient hier als Vorlage. Für den Neubau gelten [docs/regeln.md](docs/regeln.md) und [NEUBAU-MECHANIKEN.md](NEUBAU-MECHANIKEN.md).

> **Nummern (`#N`) sind dauerhafte IDs**, keine Reihenfolge und keine Priorität. Sie werden **nie neu
> vergeben**: ein erledigter Punkt behält seine Nummer beim Umzug nach `# Erledigt`, und ein neuer Punkt

> bekommt die nächste freie. **Nächste freie Nummer: `#185`** (bei Vergabe hier hochzählen).

# Findings aktuelle Testrunde

- **#174 ✅ FUT-49 Stufe 4 — Laufzeit als verhandelter Term** (beide Zweige gemessen; Folgearbeit → #175) (Plan §3/§3.1, Stufen 4a–4c).
  Bis hierher war die **Kündigung der einzige Ausgang** eines Bündnisses und damit der *normale* — genau
  deshalb trug sie kein Stigma und kostete nichts, und `notice_rounds` war ein vollständig gebauter,
  getesteter Term (Datenmodell, SpinBox 1–50, AL-23a-Bindung), der eine Handlung bepreiste, die ohnehin
  jeder ausführte. Mit einem Ablaufdatum wird der Ablauf der normale Ausgang und die Kündigung per
  Definition der **Bruch**.
  - **4a ✅ Ablaufdatum (AL-94).** `term_rounds` in den Terms, `expires_turn` am Pakt, Ablauf in derselben
    Runde-Auflösung wie die Kündigungen (SP + MP), Ereignis `expired`. **Drei bewusste Auslassungen am
    Ablauf:** keine Frist (beide haben diese Runde bei Vertragsschluss zugesagt), kein `terminated_by`
    (damit die AL-23b-Sichtasymmetrie gar nicht entsteht) und **kein AL-63-Cooldown** (auslaufen lassen
    ist kein Bruch — das Paar darf sofort verlängern). Protokoll **v13**.
    - ⚠ **Gespeichert wird ein absolutes Datum, verhandelt eine Dauer.** Das ist die Bedingung dafür, dass
      ein *Block* überhaupt eine Laufzeit haben kann: ein Neuling, der in Runde 15 „20 Runden" übernimmt,
      endete fünf Runden nach den Gründern — die Clique fiele paarweise auseinander, Mitglieder wären für
      den Sieg verbündet und dürften sich zugleich angreifen. Datum gehört darum dem Block
      (`bloc_expiry`, `term_locked`), und beim Verschmelzen zweier Blöcke gewinnt das **frühere** — genau
      spiegelbildlich zum Maximum bei `admission_notice`, weil eine längere Frist niemandem etwas nimmt,
      ein späteres Datum aber jemanden über das hinaus bindet, was er zugesagt hat.
    - ⚠ `expires_turn` **-1 = unbefristet** — das ist jeder Pakt aus der Zeit davor und jeder alte
      Spielstand.
    - Nebenbei aufgeräumt: `_flip_terms`/`_blank_terms` standen in `main.gd` **und** `game_session.gd`,
      beide mit handgeschriebener Schlüsselliste. Stufe 4 hätte `term_rounds` in **fünf** solche Literale
      eintragen müssen — jetzt `AllianceRules.TERM_KEYS`/`make_terms`/`flip_terms`/`blank_terms`.
    - ⚠ **Selbst hineingelaufen:** beim Gegencheck `git checkout scripts/main.gd` benutzt, um eine
      Testmanipulation zurückzudrehen — und damit **alle** uncommitteten Änderungen der Datei gelöscht.
      Steht so in den Notizen, ist trotzdem passiert. Gegenchecks ab jetzt über eine Kopie.
  - **4b ✅ KI variiert die beiden Zahlen (AL-95)** statt fest `5` und unbefristet zu senden.
    `AllianceRules.proposed_contract()`: klar schwächer → LANG/LANG, klar stärker → KURZ/KURZ, dazwischen
    MITTE, eine Schranke (`ALLY_LEAD_BAR_ECONOMY`) für beide Richtungen. Dazu die Annahmeseite
    (`term_too_long`), weil sonst dieselbe KI eine kurze Laufzeit fordert und eine lange unterschreibt —
    AL-76s Kohärenz einen Term weiter.
    - ⚠ **Die LANGE Stufe ist auf dem VORSCHLAGSPFAD der Heuristik unerreichbar**, und zwar wegen AL-84,
      nicht wegen dieser Regel: der Eingangsboden lehnt jedes Brett ab, auf dem sie zustande käme. Sie
      wird nur beim BEWERTEN gelesen. Wäre beinahe als „Regel, die nie feuert" durchgerutscht — der Test
      war zuerst auf den unerreichbaren Fall geschrieben und bestand, weil die Partnerwahl einen
      **ungescouteten** Spieler nahm (der als „klein" zählt).
  - **4c ✅ beide Zahlen in Prompt, GBNF und Parser (AL-96)** — optionale Felder `"term"`/`"notice"`, die
    drei Stufen als GBNF-Enum aus denselben Konstanten, aus denen der Prompt-Absatz formatiert wird.
    Fakten stehen **an der Option** (#115): das ANGEBOT nennt, worauf es einen festlegt, der PAKT, wann er
    von selbst endet, und ein Kandidat mit blockfester Frist sagt das, statt ein Feld anzubieten, das die
    Engine überschreibt. `WRS_ABLATE=pact_terms` entfernt Absatz UND Grammatikfelder zusammen.
  - **Messung ✅ (`docs/sim-runs/pact-term-174`, 4 Arme × 1600 Spiele).**
    - ⚠ **Validierung gegen den falschen Bezugspunkt gekostet:** ich verglich `base` zuerst mit den in
      AL-90 dokumentierten Zahlen — die liegen vor #139/#169/#172 und sind nicht mehr die Grundlinie.
      Richtig ist eine Binary aus dem **vorherigen Commit** (sauberer `git worktree`, gleiche Seeds): elf
      von elf Kennzahlen identisch.
    - **AL-94 ist ergebnisneutral** (geteilte Siege 305→297 = 0,5 SE, Zeitabläufe und Spiellänge still)
      und verändert nur den Lebenszyklus: 27,5 % der Pakte enden durch Ablauf, +16 % Pakte, die Klasse
      „> 20 Runden" (21 % aller Pakte) verschwindet restlos.
    - **AL-95 kostet ~10 % der geteilten Siege** (297→265, ~2 SE, nicht über alle Rotationen
      gleichgerichtet: 91→68, 63→54, 78→**82**, 73→61). Folgt direkt aus §3 — der Starke will kurz, und
      die Heuristik IST beim Vorschlagen fast immer der Starke. **Balance-Entscheidung, keine Reparatur;**
      Stellschraube wäre `ALLIANCE_TERM_SHORT` oder die 1,6×-Schranke.
    - ⚠ **Eine vorregistrierte Erwartung war schlicht falsch** und der Arm hat sie widerlegt: ich hatte
      notiert, `term_too_long` werde „so gut wie nie feuern, weil beide Seiten dieselbe Regel fahren".
      Beide rechnen das Verhältnis von entgegengesetzten Enden und durch verschiedenen Nebel. Die strenge
      Lesart feuerte 2493-mal und kostete 9 % aller Pakte; ausgeliefert wird die weiche (218 Treffer).
    - ⚠ **Die RUSH-Kontrolle diskriminiert nicht.** RUSH ist von der Diplomatie ausgeschlossen, profitiert
      aber, wenn die Diplomaten schlechter fahren. Als Rausch-Schranke brauchbar, als Kontrolle nicht —
      der nächste Lauf braucht einen echten `--heuristic-diplomacy=0`-Arm.
  - **LLM-Messung ✅** (`docs/sim-runs/pact-term-174-llm`, gemischter Tisch 2 LLM + 2 Heuristik,
    8 Partien, 915 Entscheidungen, 5,5 h; Fragen unter **2b** im Docstring von `run_mixed_table.py`
    vorab festgelegt, Auswertung `tools/analyze_pact_term_llm.py`).
    ⚠ **Ein Zwischenstand hat hier kurzzeitig „abgebrochen" behauptet** (Commit `9145095`): zu dem
    Zeitpunkt war `s42-rot1` mitten in der Partie und ihre `games.jsonl` deshalb leer. Der Lauf lief
    weiter und ist **vollständig** — 8 von 8 Partien, 20–70 min je Partie, 5,5 h gesamt. Merksatz: eine
    leere `games.jsonl` heißt bei diesem Runner „läuft noch", nicht „tot"; die Datei wird erst am
    Partieende geschrieben. Prüfgröße ist der Prozess, nicht die Dateigröße.
    - ⚠ **Ein Messfehler wäre beinahe eingebaut worden** und ist der Grund, warum der Analyzer den
      **ROHTEXT** liest: der Parser setzt bei fehlendem Feld die Vorgabe ein (absichtlich, AL-96 — die
      Ruhestellung muss ohne Wahl erreichbar sein). Wer die geparste Aktion auszählt, findet **per
      Konstruktion** 100 % gefüllt und MITTE als häufigsten Wert, ganz gleich, ob das Modell je ein Feld
      geschrieben hat.
    - **Mechanisch trägt die Stufe auch am gemischten Tisch:** von 37 beendeten Pakten enden **22 (59 %)
      durch Ablauf** statt durch Kündigung; `price_too_high` feuert genau einmal (AL-93 hält);
      zweigübergreifende Pakte entstehen weiterhin.
    - **Aber das Modell verhandelt die Zahlen nicht.** Gesetzt in **30 von 100** `negotiate`-Aktionen, und
      wenn gesetzt, steht zu 27/30 die **Vorgabe** drin. Wirksam laufen **81 von 83** Pakten über 20
      Runden. Die **LANGE Stufe wurde in 8 Partien kein einziges Mal gewählt** — §3s Kernbehauptung („der
      Schwache will lang") wurde damit nie ausgeübt, nicht widerlegt. Keine Persona-Signatur (warlord
      100 % MITTE, merchant 94 %).
    - **Prüfkriterium §7.9 (Begründung): 7 von 83** — davon 3 **Verlängerungen** wegen des Ablaufs, 4
      Wiedergaben der blockfesten Frist, und **0 Argumente für eine gewählte Laufzeit**. Urteil: Reflex,
      nicht Entscheidung. ⚠ Mein Filter war zuerst zu eng (3 statt 7) und verschluckte ausgerechnet die
      Verlängerungen — eine nennt die Laufzeit, ohne das Wort „term" zu benutzen.
    - **0 von 6 Kündigungen** nennen die Restlaufzeit. Das Argument „läuft ohnehin aus, ich muss nicht
      brechen" kommt nicht vor → **§3s Folgerung, das #95-Ereignis-Gate werde überflüssig, ist NICHT
      belegt.** Gate bleibt.
    - ⚠ **Eine Verallgemeinerung aus §7.9 ist einzuschränken:** „jeder neue Slot wird reflexhaft gefüllt"
      gilt für **Aktionen**, nicht für **optionale Felder** — hier bleiben 70 % leer. Beide Belege des
      Abschnitts (8/8 terminate, 66 % affirm) waren Aktionen in einer Liste.
    - **Diagnose (Hypothese):** beim WÄHLEN steht an der Kandidatenoption nichts über die Laufzeit — außer
      der einen Zeile mit dem blockfesten Termin, und **genau die wird gelesen** (alle vier
      Nicht-Verlängerungs-Zitate geben sie wörtlich wieder). Die Erklärung der beiden Zahlen steht als
      stehender Absatz im Regelteil — die Tapetenform aus #120/#123, dieselbe Gestalt wie #115. Vierter
      Fall desselben Musters. → **#175**.

- **#158 ✅ Eine Siegschwelle, fünf Kopien — und die Bezugsgröße war weiter auseinander als die Zahl**
  (AL-82, `docs/sim-runs/share-basis-158`). Entstanden als Nebenprodukt der Frage, ob Heuristik und LLM
  untereinander stimmig sind: beim Einsammeln der letzten Literale fiel auf, dass `0.75 if dom75 else 0.60`
  an vier Stellen steht und die Heuristik daneben ein nacktes `0.6` führt.
  - **Der kleinere Teil war die Zahl, der größere der Nenner.** `main._victory_result()` teilt **Produktion**
    durch **alle** Systeme, neutrale und rebellische eingeschlossen. Beide KI-Zweige zählten **Systeme** und
    teilten nur durch die **gesehenen Spieler**systeme. Auf `small`/4 Spieler sind anfangs 16 von 20
    Systemen unbesetzt — der Nenner ließ also den größten Teil der Karte weg.
  - Reparatur: `AllianceRules.victory_share()` und `AllianceRules.bloc_share()` sind die einzigen Stellen;
    beide KI-Zweige, die Siegprüfung und der Statistik-Screen fragen sie. Dazu die letzten vier Literale
    der Bündnislogik nach `ship_types.gd` (`ALLY_BETRAY_LEAD_*`, `ALLY_LEAD_GAP_STEP`,
    `ALLY_PACT_AGE_MENTION_TURNS`) und die 1,25 im Prompt auf `ALLY_LEAD_BAR_BALANCED`.
  - ⚠ **Eine Falle beim Vereinheitlichen selbst:** `victory_share()` liefert 0.0 für einen unbekannten
    Modus, und `anteil >= 0.0` ist für **jeden** Spieler wahr. Der alte Ausdruck brauchte keinen Schutz,
    der neue schon — sonst hätte eine Zeile „eine Quelle statt fünf" den Sofortsieg aller eingebaut.
  - **Was die Sonde ergab** (447 Pakte, wahrer Anteil an der Gesamtkarte bei Vertragsschluss): Paare, die
    schon ≥ 60 % halten, sind **6,0 %** — nicht die in `HOLD-157.md` behaupteten 31,9 %. Median 34,9 %.
    Bei 94 % der Pakte hat der Prompt eine Auszahlung zugesagt, die nicht kommen konnte. Korrekturblöcke
    stehen in `HOLD-157.md` und in AL-81.
  - ⚠ **Der eigentliche Befund war die Halteklausel.** Sie überschreibt jeden Kündigungsgrund, solange die
    Uhr läuft und der Block über der Schwelle liegt — auf der falschen Basis lag er das fast immer. Damit
    konnte die Heuristik in den ersten fünf Runden nahezu jedes Pakts gar nicht kündigen.

    | (Diplo-Arm, 800 Spiele) | HEAD | #158 |
    |---|---|---|
    | binnen 1 Runde gekündigt | 22 % | **43 %** |
    | Median Runden bis Kündigung | 5 | **1** |
    | geteilte Siege | 266 | 262 |
    | Zeitabläufe | 425 | 429 |

    Ausgang unverändert, Kontrollarm bitgleich (626). → **#159**
  - ⚠ **Korrektur an #156.** Dort steht, das Eingangsgate hebe die Paktdauer „genau auf
    `SHARED_WIN_MIN_HOLD_TURNS`". Das war ein **Boden**, kein Ergebnis. Der Vergleich in #156 bleibt gültig
    (beide Arme trugen dieselbe Klausel), die absoluten Haltbarkeitszahlen nicht.
  - Grundlinienarm reproduziert `sighted-155` bitgenau — damit ist belegt, dass #156/#157 reine
    Prompt-Arbeit waren und der Vergleich sauber ist.
  - Neu abgesichert: `run_checks.sh alli` (neutralenreiches Brett muss 58 % lesen, nicht die
    neutralenblinden 88 %; dom75 als 75 %; Kontrollbrett ohne Neutrale, wo beide Basen übereinstimmen) und
    `hdip` (Halteklausel folgt der Siegbedingung, drei Bretter bei 83/71/36 %) — **plus** eine Zusicherung
    über einen **echten `StarSystem`-Knoten**: sämtliche Fixtures beider Dateien sind Dictionaries, der
    Objektzweig von `_prod` lief in keinem Test, obwohl er in jedem Spiel läuft.
  - Gegenprobe in beide Richtungen gefahren: alte Basis wieder eingesetzt → jede neue Zusicherung
    scheitert am **gemeldeten** Symptom (88 %/80 %, dom75 ignoriert, Conquest nicht still); Objektzweig
    kaputtgemacht → 33 % statt 60 %, wie vorhergesagt.

> ℹ Die ursprüngliche Fassung von #159 („erst messen, welcher Grund trägt") stand hier als offener Punkt
> und ist von den beiden Einträgen darunter vollständig beantwortet. Von den drei dort notierten
> Vermutungen trafen (a) und (b) zu, (c) nicht. Entfernt am 2026-08-10, damit kein doppelter Stand steht.

- **#159 ✅ GEMESSEN — der Pakt erzeugt selbst den Grund, ihn zu verlassen** (AL-83,
  `docs/sim-runs/churn-reasons-159`). (a) und (b) treffen beide zu, (c) nicht. Reparatur bewusst noch
  offen, siehe unten.
  - Erst die Telemetrie: der Grund-Token wurde in `ai_controller` berechnet und **weggeworfen**. Er reist
    jetzt mit der Aktion und steht in `terminate_initiated`. `reason` ist an beiden Handlern ein
    **Pflichtparameter** über sieben Aufrufstellen — mit Vorgabewert hätte ausgerechnet die Stelle, die
    einen Token besitzt, weiter nichts übergeben können (die Lehre aus #155).
  - **97 % aller Kündigungen sind `outgrows_me`**, 99 % der sofortigen — und **751 davon bei Paktalter
    genau 1**. Ein Gipfel bei exakt einer Runde ist kein Verschleiß, sondern ein Sprung.
  - **Der Sprung ist geteilte Sicht.** AL-48/AL-49 machen sie zum Hauptvorteil des Bündnisses;
    `outgrows_me` zählt die **gesehenen** Systeme des Partners. Sonde an beiden Enden derselben Regel:

    | | |
    |---|---|
    | Eingang: Partner nur teilweise gesehen | 59 % (Median 2 gesehen gegen 3 wahre) |
    | Eingang: wahre Größe schon über 1,25×, Gate sagt trotzdem ja | **21 %** |
    | Ausgang: `known == true`, Verbündeter voll sichtbar | **99 %** |
    | Ausgang: Median eigene / gesehene Systeme | 2 / 5 |

    Ich sehe zwei deiner Systeme und unterschreibe; der Pakt öffnet mir deine Karte; eine Runde später
    sehe ich fünf und kündige. **Der Partner ist nicht gewachsen — ich habe ihn vorher nicht gesehen.**
    Das ist keine Lücke im Eingangsgate: es müsste eine Information verwenden, die es erst nach der
    Unterschrift gibt.
  - **Zweiter, unabhängiger Beitrag:** 83 % dieser Bretter haben ≤ 3 eigene Systeme, und bei **56 %**
    hätte ein System weniger beim Verbündeten nicht ausgelöst. Ein Verhältnis ist bei Nenner 2 eine
    Sprungfunktion.
  - ℹ `endgame_*` feuern 0× — korrekt, sie sitzen hinter `if not allied_victory`, und dieser Arm spielt
    mit geteiltem Sieg. `run_checks.sh cons` erreicht sie mit 1810 bzw. 415 Brettern.
  - **Offen: die Reparatur.** Drei Entwürfe, jeder mit eigenem gepaartem A/B:
    1. **Wachstum gegen eine bei Vertragsschluss festgehaltene Grundlinie** statt gegen den Absolutwert.
       Deckt sich mit dem, was der Regelkommentar immer behauptet („keeps pulling ahead"), und bringt die
       Heuristik auf dieselbe Ereignisform, die der LLM-Zweig seit #123/#148 hat. ⚠ Preis: die
       AL-62-Selbstschutzlage („der Partner IST viel größer") feuert dann nie mehr.
    2. **Absoluter Sockel neben dem Verhältnis.** Behebt den Nenner, nicht die Sicht.
    3. Schonfrist. Billig, wirksam — und ein Pflaster über der Ursache, also die Art Reparatur, die #158
       gerade entfernt hat.

    Empfehlung: **1 + 2**, mit 1 zuerst. ⚠ Das ist eine **Entwurfsentscheidung**, keine Korrektheitsfrage
    — wie bei #156 gehört sie ausdrücklich entschieden, nicht stillschweigend eingebaut.

- **#160 ✅ Beide Entwürfe gebaut und in vier Armen einzeln gemessen** (AL-84,
  `docs/sim-runs/lead-basis-160`). Eine Binary, vier Arme über `WRS_ABLATE`, je 1600 Spiele.
  ⚠ Der Arm **„keins"** reproduziert `churn-reasons-159` auf **jeder** Kennzahl exakt — damit sind beide
  Schalter und der Aufbau geprüft, bevor irgendeine Zahl gedeutet wird.

  | (Diplo-Arm, 800 Spiele) | keins | Grundlinie | Sockel | beides |
  |---|---|---|---|---|
  | binnen 1 Runde gekündigt | 43 % | **1 %** | 34 % | **1 %** |
  | Median Runden bis Kündigung | 1 | 6 | 2 | **6** |
  | nie gekündigt | 19 % | 32 % | 22 % | **35 %** |
  | geteilte Siege | 262 | 335 | 269 | **341** |
  | Zeitabläufe | 429 | 388 | 414 | **380** |
  | Dreierblöcke | 78 | 121 | 96 | **128** |

  Kontrollarm ohne Diplomatie: 626 in allen vieren, bitgleich.
  - **Entwurf 1 (Grundlinie) leistet praktisch alles**, Entwurf 2 (Sockel) allein ist die vorhergesagte
    Nebenkorrektur (43 → 34 %). Zusammen trimmt der Sockel weiter — vor der Schwelle 24 → 20 %, nie
    gekündigt 32 → 35 %, Blöcke 121 → 128 — klein, aber in jeder Kennzahl gleichgerichtet, und er wirkt
    zusätzlich am **Eingang**.
  - **Unabhängige Bestätigung:** `fenced_me_in` vervierfacht sich (27 → 101). Die Regel wurde nicht öfter
    erfüllt, sie kam nur nie zum Zug, weil die Rauschregel zuerst feuerte. Der Gipfel bei Alter 1 fällt
    von 751 auf 3.
  - ⚠ **Der Ausgang bewegt sich — zum ersten Mal in dieser Serie.** Geteilte Siege 33 % → 43 % aller
    Spiele. Keine Persona bricht weg (BALANCED 0,169→0,203, FORTRESS 0,156→0,166, ECONOMY 0,113→0,128,
    RUSH als Kontrolle 0,033→0,031). **Das ist eine Balance-Verschiebung, keine reine Fehlerbehebung.**
  - ⚠ **Zwei bewusst gezahlte Preise:** AL-62-Selbstschutz feuert am Ausgang nicht mehr für einen
    Verbündeten, der immer schon groß war (nur der Eingang kann ihn ablehnen, und der sieht ihn in 21 %
    der Fälle zu klein); und der Sockel macht das BALANCED-Nachtragen auf `small` unerreichbar (Band
    1,1–1,25 öffnet erst ab neun eigenen Systemen), auf `medium`/`large` bleibt es lebendig.
  - Fixtures: sieben Bretter mussten wachsen, weil sie Verhältnisse über eine Lücke von **einem** System
    ausdrückten (3:2 → 6:4 usw.) — im Test vermerkt statt stillschweigend skaliert. `al69` traf es auch.
  - ℹ Nebenbefund, **vorbestehend und nicht von #160**: `al69_test`s Fixture-Klasse `Sys` hat kein
    `position`, also wirft `AllianceRules.front_situation()` dort 11× einen Skriptfehler und liefert für
    diese Bretter Unsinn. Die Zusicherungen von `al69` hängen nicht daran (sie prüfen Verrat und
    Selbstschutz, nicht die Zaunregel), aber die Datei sollte ein `position` bekommen. → **#161**

- **#160 — ANGENOMMEN (Nutzerentscheidung, 2026-08-10).** Die Balance-Verschiebung (geteilte Siege
  33 % → 43 % der Spiele) bleibt. Damit ist die Entwurfsfrage aus #156 („viele kurze Pakte oder wenige
  haltbare?") ebenfalls erledigt — sie war unter der kaputten Halteklausel gestellt, und die kurzen Pakte
  gibt es nicht mehr.

- **#162 ✅ Heuristik und LLM sind synchron, bis auf einen Punkt, der eine Nebelfrage ist** (AL-85,
  Prüfschritte `situ` + `alli`). Drei Lücken aus dem Abgleich geschlossen:
  - **(a)** `TRAP-outgrown` kennt jetzt den absoluten Sockel aus AL-84. Ohne ihn hätte der Eingang
    verurteilt, was der Ausgang seit #160 nicht mehr als Grund behandelt — die Drift, gegen die AL-76 da
    ist, nur spiegelverkehrt.
  - **(b)** `fenced_me_in` hat eine Druckzeile: ereignisförmig in der Runde, in der der letzte freie Stern
    in Reichweite verschwindet und alle verbleibenden Grenzen Verbündete sind, plus die Einmalzeile bei
    Vertragsschluss nach AL-80. Der Anlass ist belegt (101 von 1021 Kündigungen, über das Spiel verteilt).
  - **(c)** Die Endspielzeile fragt jetzt `allied_victory`. Sie sagte **„it can now take the shared win"
    in einem Regelwerk ohne geteilten Sieg** — das Gegenteil von AL-75. Wahrscheinlich unerreichbar, weil
    AL-75 den Block sofort auflöst; „wahrscheinlich unerreichbar" waren in #151 aber vier Regeln, die es
    nicht waren. Ohne geteilten Sieg wird jetzt die Patt-Lage benannt (`endgame_deadlock`).
  - Beide Gegenproben gefahren: ohne die Änderungen scheitert jede Zusicherung am gemeldeten Symptom.

- **#163 ✅ gebaut** (AL-86, Prüfschritt `alli`) — das Gegenstück zu `endgame_betray`, ereignisförmig.
  `llm_prev_alive` wird wie `prev_fronts`/`prev_free_near` an drei Stellen mitgeführt (Seed in
  `AiController.new_ai_state`, Lesen und Schreiben im `LlmAiController`). Die Zeile meldet die Runde, in
  der jemand ausgeschieden ist — nicht den Dauerzustand „nur noch drei". Drei Kontrollen: dieselben drei
  Überlebenden eine Runde später müssen schweigen, ein Regelwerk mit geteiltem Sieg bekommt kein
  Alleinsieg-Argument, und eine fehlende Vorgeschichte (`-1`) liest sich als *unbekannt*, nie als *gerade
  passiert*. Gegenprobe in beide Richtungen: ohne Wächter scheitern die Tapeten-Kontrollen, ohne Zeile die
  Anwesenheitszusicherung. Bewusst **keine** Schwelle darauf, wer vorn liegt — die Heuristik braucht eine,
  weil sie entscheiden muss; der Prompt nennt die Größe und die Persona entscheidet (§7.13).
  Ursprünglich: **`endgame_betray` hat am LLM keine Entsprechung — und ein einfacher Satz wäre der falsche.**
  Die Heuristik verrät bei ≤3 Lebenden ohne geteilten Sieg, wenn sie klar vorn liegt (AL-62). Der LLM
  erfährt davon nichts. ⚠ Eine Zeile „nur noch drei übrig" **steht dann bis zum Spielende** und ist damit
  die Tapete, die #120/#123 gemessen entfernt haben. Sie braucht ein mitgeführtes `prev_alive` (gleiche
  Form wie `prev_fronts`/`prev_free_near` aus #120), damit sie das **Zusammenschrumpfen des Feldes**
  meldet statt eines Dauerzustands. Deshalb bewusst NICHT im selben Zug gebaut.

- **#166 ✅ Ausgang und Wiedereintritt geprüft — strukturell in Ordnung, drei Löcher in der Sperrfrist**
  (AL-89, `docs/sim-runs/pact-cycles-166`, Prüfschritt `cool`). Nutzerfrage: kommt ein verlassener Pakt
  ohne Änderung der Umstände sofort wieder zustande?
  - **Strukturell hält es**, und zwar wegen #151: der Eingang fragt die echte Kündigungsregel, also
    verweigert ein fortbestehender Grund den Wiedereintritt von selbst — für alle fünf Gründe. Sichtbar:
    Wiederabschlüsse desselben Paares **14,2 % → 7,8 %** allein durch #160, ohne Zutun der Sperrfrist.
  - **Loch A** (behoben): der Austritt ist blockweit (AL-22a), die Sperrfrist war es nicht — beide
    Schreiber vermerkten nur den *einen* Partner aus der Aktion. Signatur in den Daten: von den
    Wiederabschlüssen **binnen einer Runde 8 von 8** mit einem Kündigenden im Block. Nach der Reparatur
    ist dieser Eimer **leer**.
  - **Loch B** (behoben): im MP wurde **gar keine** Sperrfrist geschrieben. #105 hatte den SP-Pfad
    geschlossen und diesen nie angefasst — #45/#114 zum wiederholten Mal.
  - Gemessen: Ausgänge unverändert (geteilte Siege 341→340, Zeitabläufe 380→378, Blöcke 128→128,
    Kontrollarm 626 bitgleich). Die Reparatur trifft genau ihr Ziel und sonst nichts.
  - ⚠ **Loch C offen, weil Entwurfsfrage** → **#167**.

- **#167 ✅ Vorgabe umgestellt** (AL-90, Nutzerentscheidung 2026-08-10) — die Sperrfrist beginnt jetzt bei
  der **Auflösung**. `WRS_ABLATE=cooldown_from_notice` stellt die alte Zählweise wieder her.
  ⚠ **Beim Umstellen kam heraus, dass es DREI Schreiber gab, nicht einen.** Der Schalter wirkte zunächst
  nicht, weil `AiController._compute_diplomacy_actions` und `main._apply_diplomacy_actions` weiter zur
  Kündigungszeit schrieben. Beide sind entfernt; es gibt jetzt genau **einen** Schreiber. Der Kommentar am
  ersten („simulation_runner ruft `_apply_diplomacy_actions` nur für LLM-Spieler") war seit #143 falsch.
  Drei Schreiber einer Regel sind der Grund, warum AL-63 zwei Löcher hatte.
  ⚠ Die Messung blieb dennoch gültig: der spätere Schreibvorgang überschrieb den früheren mit dem größeren
  Wert. **Nachgeprüft** — die ausgelieferte Fassung reproduziert `hdip-167-dissolution` bitgenau
  (1540 Pakte, 96 Wiederabschlüsse, 335 geteilte Siege, Verteilung ab Runde 10).
  ℹ Nebenbei repariert: `alliance_cooldown_test.gd` sammelte seine Fehlermeldungen und **druckte sie nie**
  — als einziger Test im Repo. Ursprünglich gemessen (`docs/sim-runs/cooldown-timing-167`):
  Beide Arme aus einer Binary über `WRS_ABLATE=cooldown_from_dissolution`; der Arm „ab Kündigung"
  reproduziert `hdip-166` auf jeder Kennzahl exakt.

  | Runden Auflösung→Neuabschluss | ab Kündigung | ab Auflösung |
  |---|---|---|
  | **vor Runde 10** | **19** (alle bei genau 5) | **0** |
  | Wiederabschlüsse gesamt | 114 (7,3 %) | **96 (6,2 %)** |
  | Pakte | 1553 | 1540 |
  | geteilte Siege | 340 | 335 |
  | Zeitabläufe | 378 | 380 |

  - **Der Spielverlauf ändert sich kaum**: −0,8 % Pakte, alle Ausgänge im Rauschen, keine Persona bewegt
    sich um mehr als 0,003, Kontrollarm 626 bitgleich.
  - **Was sich ändert, ist genau die Eigenschaft, um die es ging:** der Gipfel bei Lücke 5 verschwindet
    vollständig, vor Ablauf der vollen Sperrfrist gibt es keinen einzigen Wiederabschluss mehr.
  - ⚠ Die Befürchtung aus #166 („Frist und Abkühlzeit addieren sich dann") trifft rechnerisch zu, ist am
    Ergebnis aber **nicht messbar**. Damit ist das ein ungewöhnlich billiger Kandidat: er kostet nichts
    und macht eine Regel ehrlich, die heute etwas anderes tut als sie sagt.
  - ⚠ Gemessen an der **Heuristik**. Ein LLM-Spieler verhandelt Fristen (die Heuristik sendet nach AI-70
    keine eigenen Terme), und bei langen Fristen ist der Effekt naturgemäß größer — der Befund ist eine
    Untergrenze.
  - **Offen: die Vorgabe umstellen?** Der Schalter liegt in beiden Maschinen (`main.gd`,
    `game_session.gd`), die Auslieferung ist unverändert. Ursprünglich: **Die Sperrfrist läuft ab der KÜNDIGUNG, nicht ab der Auflösung.**
  `ALLIANCE_COOLDOWN_TURNS = 10` wird bei der Kündigung gesetzt; die Frist (`notice_rounds`, Vorgabe 5)
  läuft darin mit, es bleiben also 5 Runden. **Signatur: 19 Wiederabschlüsse bei Lücke genau 5, davon 16
  einfache Paare.** Bei einer verhandelten Frist ≥ 10 ist die Abkühlzeit beim Auflösen bereits abgelaufen
  und wirkt gar nicht. Nach dem Maßstab „ohne Änderung der Umstände nicht sofort wieder" ist das ein
  Defekt; verteidigbar ist es auch (wer lange Frist aushandelt, hat schon gewartet). ⚠ Die Reparatur ist
  klein — Sperrfrist beim **Auflösen** setzen — aber sie **verschiebt die Balance**: Frist und Abkühlzeit
  addieren sich dann. Deshalb nicht stillschweigend mitgebaut.

- **#165 ✅ Der Angreifer steht jetzt an der Option** (AL-88, Prüfschritt `situ`). Beim Vollabgleich
  gefunden: die Heuristik **lehnt** ein Angebot eines Spielers ab, der innerhalb von
  `ALLY_ATTACK_VETO_TURNS` angegriffen hat (AL-77) — der LLM hatte die Tatsache nur im
  `relations_digest`, einem Bestandsblock. **Gemessen: 358 von 771 eingehenden Angeboten = 46,4 %**
  kommen von genau so einem Spieler. Nach #108/#115 werden Fakten in Bestandslisten **0×** zitiert.
  Jetzt `hit-me3x-t26` an der Option, quantifiziert. Bewusst eine **Größe, kein Urteil** — AL-77 trennt
  Aktualität (sperrt) von Erinnerung (rabattiert), und der harte Veto ist die Vereinfachung, die nur eine
  Heuristik braucht. Zwei Kontrollen und Gegenprobe in beide Richtungen.
  - ⚠ Die zweite Lücke desselben Abgleichs, `allied_with_my_attacker`, ist **gemessen zu selten**:
    17 von 1021 Kündigungen = 1,7 %. Nach dem Maßstab dieser Serie (38,5 / 35,1 / 55,6 / 10 %) wäre eine
    Prompt-Zeile dafür Dekoration. Abgelegt mit der Zahl, damit sie nicht in einem halben Jahr wieder als
    „offene Lücke" auftaucht.

- **#164 ⚠ MEINE DIAGNOSE WAR ZU WEIT GEGRIFFEN — nachgeprüft und korrigiert (2026-08-10).**
  Behauptet hatte ich: „beide KI-Zweige lesen die Bündnisse Dritter". Nachgeprüft:
  - **`allied_with_my_attacker` ist sauber.** Es liest die Verbündeten meines *Partners* — und die sind
    per Definition der Zusammenhangskomponente **in meinem eigenen Block**. Kein Nebelbruch. Die
    Behauptung war schlicht falsch.
  - **Übrig bleibt eine enge, aber echte Ungleichheit:** `bloc_join_tag` sagt dem LLM an der Option
    „would bind 3 players (p2, p3)". Der Mensch bekam im Kandidatenwähler eine reine **Namensliste**
    (`main.gd:13292`) und erfuhr die Größe erst mit offener Verhandlung (`group_total`, Zeile 13118).
  - ✅ **Geschlossen als AL-87 (Protokoll v12):** der Kandidat wird annotiert, wenn ein Pakt mit ihm mehr
    als zwei Spieler bindet. In MP liefert der Server `alliance_candidate_blocs` — der Client kann es
    nicht rechnen, weil die personalisierte Bündnisform `player_a/player_b` verliert (AL-30/#56).
    Gleichstand, **kein** neuer Informationskanal: dieselbe Zahl nennt die Maschinerie ohnehin, sobald die
    Verhandlung offen ist, und AL-71 bleibt unangetastet.
  - ⚠ **„Weg 3" (verhandelbare Sichtbarkeit) wurde bewusst NICHT gebaut**, und der Grund ist nicht
    Aufwand: die Prämisse trug nicht. Verhandelbar machen kann man nur, was nicht ohnehin jeder hat — und
    §7.11/§7.6 meint mit verhandelbarer Sichtbarkeit die **Telemetrie-Stufen 0–4 über Systeme**, nicht den
    Bündnisgraphen. Das ist **#102** und bleibt dort. Ursprünglich: **⚠ Beide KI-Zweige lesen die Bündnisse Dritter — der Mensch darf sie laut AL-71 nicht sehen.**
  Gefunden beim Abgleich zu #162, und die Richtung ist die umgekehrte von der, die ich erwartet hatte:
  nicht dem LLM fehlt etwas, sondern **beide KIs wissen mehr als der Mensch**.
  - AL-71: die Diplomatie-Anzeige zeigt dem Betrachter **nur eigene** Bündnisse; `_personalized_alliances()`
    filtert fremde Paare heraus.
  - Die **Heuristik** liest die globale Liste und *handelt* danach (`allied_with_my_attacker`: „mein
    Partner ist mit meinem Angreifer verbündet").
  - Der **LLM** bekommt sie ebenfalls, über `bloc_join_tag` („would bind 3 players (p2, p3)").
  ⚠ **Deshalb wurde die dritte Kohärenzlücke NICHT geschlossen.** `allied_with_my_attacker` dem LLM zu
  erzählen hätte eine Asymmetrie vertieft statt eine Lücke geschlossen.
  **Drei Wege, keiner entschieden:** (1) fremde Bündnisse werden allgemein sichtbar — dann ist AL-71 zu
  ändern und die KIs sind im Recht; (2) die KIs verlieren den Zugriff — dann fällt `allied_with_my_attacker`
  und `bloc_join_tag` muss auf Eigenes zurückgebaut werden; (3) Sichtbarkeit wird **verhandelbar**, was
  genau **#102** ist. Weg 3 ist der einzige, der die Information zu einer Spielentscheidung macht statt zu
  einem Buchhaltungsdetail.

- **#161 ✅ behoben (2026-08-10)** — `Sys` hat jetzt ein `position` (bewusst `Vector2.ZERO`, also genau
  das, was der fehlschlagende Aufruf faktisch erzeugte, damit die Fixture ihre Bedeutung behält).
  11 Skriptfehler je Lauf → 0, Zusicherungen unverändert. Ursprünglich: **`al69_test`s Fixture-Klasse `Sys` hat kein `position`** — `front_situation()` wirft dort 11
  Skriptfehler pro Lauf und rechnet mit Müll. Betrifft heute keine Zusicherung, ist aber eine Mine für die
  nächste Regel, die `free_near` oder `border` liest. Ein Feld hinzufügen, dann prüfen, ob eine Zusicherung
  ihre Bedeutung ändert.

- **#99 ✅ FUT-49: ALLE Stufen stehen** (Stufe 4 = #174, Stufe 5 = #102, beide abgeschlossen 2026-08-23).
  Der Eintrag unten ist der Stand von 2026-08-13 und nur noch Historie.
  Ursprünglich: **Stufen 1–3′ stehen, offen sind nur noch Stufe 4 und 5** (Stand 2026-08-13).
  **Stufe 1 abgenommen** (`perception-quantified-lm95`, Korrekturblock unten), **Stufe 2** (Punktewertung)
  und **Stufe 3/3′** (Blöcke, Clique, blockweite Rebellion) gebaut und gemessen. **Offen: Stufe 4**
  (Laufzeit als verhandelter Term, ungebaut) und **Stufe 5** = **#102**. Damit deckt sich #99 inhaltlich
  mit #96 — dort steht dieselbe Feststellung.
  Ursprünglich: **FUT-49 Umsetzung läuft** — Plan in `FUT-49-BUENDNISOEKONOMIE-PLANUNG.md` §8, fünf Stufen, jede
  für sich lauffähig und mit einem Test, der ohne die Änderung fehlschlägt.
  - **Stufe 1a ✅ erledigt** (LM-90, Prüfschritt `run_checks.sh situ`): die KI erfährt, wo sie im Universum
    sitzt — Ecke/Rand/Mitte aus dem Schwerpunkt der eigenen Systeme gegen `generation_bounds()`. Kein neuer
    Informationskanal: der Mensch sieht dieses Rechteck seit Runde 1 gestrichelt und nebelunabhängig.
    In **Stufen** statt Koordinaten, damit das Bild nicht von Runde zu Runde wackelt.
  - **Stufe 1b–1e ✅ erledigt** (LM-91): Richtung der Dunkelheit, Wachstumsraum über Neutralen-Nähe,
    Grenzbreite je Rivale, Alter der Information (`STALE_INTEL_TURNS`). Beispielausgabe:
    *„You sit in the SOUTH-WEST corner. You have seen NOTHING in the NORTH and EAST. Unclaimed systems you
    know of: 2 — 1 nearest to you, 1 to p2. p1 borders you along 2 of your systems. Your picture of p2 is
    19 turns old."* Fünf Zeilen, keine Koordinaten.
  - **Stufe 1g ✅ gebaut** (LM-94): die Lage sitzt jetzt **an der Option** — militärisch Sektor und
    `opens-dark` am Angriffs-/Expansionskandidaten, diplomatisch am Partner (wie breit er angrenzt, wie
    viele bekannte unbesetzte Sterne näher an ihm liegen). Grund: dieselben Fakten in der Bestandsliste
    wurden **0×** in 392 Entscheidungen zitiert.
  - ℹ Stufe 1 wurde auf einem eigenen Branch gemessen, damit sie ohne Einfluss von Stufe 2
    (Punktewertung) und 3 (Blöcke) beurteilt werden konnte. Der Branch ist seit dem Rückmerge
    (2026-07-31) entfallen; der Stand liegt als Tag **`fut49-stage1`** (= 1747824) fest.
  - **✅ Stufe 1 ABGENOMMEN** (`docs/sim-runs/perception-quantified-lm95`, 4 Seeds, 870 Entscheidungen):
    die Lage wird zitiert — **44 Zitate = 5,1 %** gegen **0** in allen Vorfassungen, mit inhaltlich
    passenden Belegen („secures the southern flank **and reveals fog**"). Keine Verschlechterung:
    Ausschuss 9,0 % → **6,9 %**, 0 Fallbacks, Prompt +1 %, Latenz +1,2 s.
    ⚠ **Die Lehre war nicht die, die ich zuerst gezogen hatte.** Nach 1a–1f (0 Zitate) tippte ich auf die
    **Platzierung**; der Test dieser Hypothese — dasselbe Etikett an die Option — ergab weiter 0 von 141
    bei 378 Gelegenheiten. Erst die **Quantifizierung** wirkte. Damit ist auch FUT-40 D neu zu lesen: dort
    war nicht der Ort der Hebel, sondern die **konkreten Kosten**. Zwei getrennte Messungen waren nötig,
    um das auseinanderzuhalten.
    ⚠ **Diplomatische Hälfte weiterhin 0 Zitate** — aus Mangel an Gelegenheit (Partner-Option erscheint
    kaum). Braucht einen Aufbau, der Diplomatie erzwingt.
  - **Stufe 1 ist damit fertig bis auf die Abnahme.** Offen: der Abnahme-Lauf über die vier Standard-Seeds
    — erwartet wird *keine* Ausgangsänderung, wohl aber, dass die Begründungen die Lage zitieren (Kriterium
    wie FUT-40 D), plus das A/B aus §6.5, ob die Koordinaten jetzt schaden.
  - Stufen 2–5 (Punktewertung, Blöcke, Laufzeit, Telemetrie) siehe §8 — jede mit Pflichtmessung.
  - > ⚠ **KORREKTUR (2026-08-12): der Absatz hier ist überholt.** Die Abnahme IST gelaufen und liegt als
    > `docs/sim-runs/perception-quantified-lm95` vor — dieselben vier Seeds 42–45, dieselben
    > Persona→Slot-Rotationen, 100 Runden, dom60, 870 Entscheidungen, Kriterium (Zitate der Lage) bei
    > **5,1 % gegen 0** in allen Vorfassungen. Der Vorbehalt aus #104 betrifft dort ausdrücklich nur die
    > AUSGÄNGE, nicht das Prompt-Nahe — also genau nicht das Abnahmekriterium. Ich hatte den Lauf am
    > 2026-08-12 erneut gestartet (13 h veranschlagt) und nach 6 Minuten abgebrochen, als der Widerspruch
    > im Eintrag auffiel. **Stufe 1 ist abgenommen.**
  - ⚠ Überholt: **Stufe 1 ist gebaut, aber NICHT abgenommen — bewusst verschoben am 30.07.** Der Code ist committet
    (`d3a43b0`, `796b44a`) und headless getestet; was fehlt, ist der **Wirkungsnachweis am Modell**:
    - **Der Lauf hängt am Stufe-1-Commit `796b44a`, nicht am dann aktuellen Baum.** Dafür ist das Binary
      festgenagelt: `exports/wrs_sim_stage1` (gebaut 30.07. aus einem Baum, dessen `scripts/` mit
      `796b44a` identisch ist — geprüft per `git diff 796b44a HEAD -- scripts/`). Damit misst der Lauf
      garantiert Stufe 1, egal was bis dahin dazukommt. `exports/` ist gitignored, das Binary also nicht
      versioniert — falls es verloren geht, ist der Ersatzweg: Worktree auf `796b44a`, `.godot` aus dem
      Hauptbaum hineinkopieren (sonst `class_name`-Kaskade), dann `./build_sim.sh`.
    - Ein LLM-Lauf über die vier Standard-Seeds (42–45, gleiche Rotationen), ~2,5 h:
      `python3 tools/run_betrayal_longgame.py situ-abnahme` — dort `BIN` auf `wrs_sim_stage1` zeigen lassen.
    - Erwartet wird **keine Änderung im Ausgang** — Stufe 1 ist absichtlich kein Balance-Eingriff.
    - Der eigentliche Prüfpunkt ist, ob die **Begründungen die Lage zitieren** (Ecke, Dunkelheit,
      Wachstumsraum). Dasselbe Kriterium wie FUT-40 D: dort standen die Schild-Daten längst im Prompt und
      wurden trotzdem nie benutzt — erst die Erwähnung im `reason` bewies, dass sie ankommen. Ohne diesen
      Nachweis ist unbekannt, ob der Block wirkt oder nur Tokens kostet.
    - Dazu das A/B aus §6.5: schaden die `@(x,y)`-Koordinaten jetzt, wo es die Verdichtung gibt?
    ⚠ **Konsequenz für die Staffelung:** §8 verlangt je eine Messung zwischen den Stufen. Wer Stufe 2
    (Punktewertung) beginnt, bevor Stufe 1 abgenommen ist, gibt genau die Zuordenbarkeit auf, für die die
    Staffelung existiert — dann wirken zwei Prompt-Änderungen gleichzeitig auf dieselben Entscheidungen.
    Das ist vertretbar, aber es ist eine Entscheidung, keine Nachlässigkeit.
  - **Stufe 2 ✅ gebaut** (LM-92, Prüfschritt `run_checks.sh score`): die OBJECTIVE-Zeile sagt jetzt, was
    ein Ausgang **wert** ist statt nur, was höher rankt — solo 3, geteilt 1, sonst 0, samt der Lücke von
    2 Punkten, die ein geteilter Sieg kostet. Bei abgeschaltetem allied victory erscheint der geteilte
    Wert **nicht** (das Modell soll nichts über einen Ausgang lernen, den die Regeln nicht anbieten).
    Der Systemprompt zeigt auf diese Zeile, statt die Rangfolge zu wiederholen — sonst driften beide.
    ⚠ **Noch nicht gemessen.** §8 verlangt für Stufe 2 einen Pflichtlauf gegen
    `alliance-reflex-todo95/affirm-gate`: erwartet werden **weniger geteilte Siege und mehr späte
    Kündigungen**. Genau hier hat eine Prompt-Zeile schon einmal 4/4 gekippt.
  - **Stufe 2 gemessen auf eigenem Branch** (Stufe 1 in der **abgenommenen** Fassung + Punktewertung,
    **ohne** Stufe 3 — verifiziert: Zahl an der Option 12×, `SCORING` 4×, `_bloc_members` 0×).
    Branch seit dem Rückmerge entfallen, Stand als Tag **`fut49-stage2`** (= 2fd68aa) festgehalten.
    **Warum getrennt von Stufe 3:** beide wirken auf dieselbe Größe — wie oft ein geteilter Sieg zustande
    kommt. Stufe 2 senkt, was er der KI *wert* ist; Stufe 3 ändert, wann er überhaupt *möglich* ist
    (V-07) und wie Aufstände rechnen (V-08). Zusammen gemessen wäre ein Rückgang nicht zuzuordnen.
    ⚠ Das Gegenargument „Stufe 3 wirkt ohne 3a ohnehin nicht" trägt nicht: V-07 und V-08 greifen **auch
    bei Paaren**.
    **Baseline steht schon**: `docs/sim-runs/perception-quantified-lm95` (gleiche Seeds, Stufe 1 allein) —
    es braucht also nur den einen neuen Lauf. Erwartet: **weniger geteilte Siege, mehr späte Kündigungen**.
    ⚠ Das alte `wrs_sim_stage2` (Stufe 1a–1e + Punktewertung) ist als
    `wrs_sim_stage2_alt_1ae_verworfen` beiseitegelegt — es enthielt die **gescheiterte** Etikett-Fassung
    von Stufe 1 und hätte den Vergleich verfälscht.
  - ⚠ **Stufe 2 gemessen und NICHT abnehmbar** (`docs/sim-runs/scoring-complete-lm96`, 4 Seeds,
    1 103 Entscheidungen, beide Hälften: Punktewertung **und** Beträge an der Kündigung):
    - **Die Hauptwirkung fehlt**: geteilte Siege **1 von 4 → 1 von 4**. Der Befund „1 → 0" aus dem
      unvollständigen Vorlauf hält über vier Seeds nicht.
    - **Die Beträge werden nicht zitiert**: Kündigungsfrist **0**, Punktdifferenz **0**, Bestandsdauer
      **0** von 1 103. Die Begründungen nennen das Bündnis zwar öfter (50 → 71 %, aber das sind 3/6
      gegen 5/7 — zwei Ereignisse), der genannte Grund ist jedoch fast immer **Dominanz**.
    - Belastbar ist ein Nebenbefund: **`affirm` fällt von 69 auf 28** — die Bestätigung wird seltener
      reflexhaft gezogen, wenn an der Alternative Zahlen stehen.
    ⚠ **Lehre, die LM-95 ergänzt:** „Betrag an die Option" wirkt dort, wo die Option **oft** gezogen wird
    (Angriff/Expansion: jede Runde → 0 auf 5,1 % Zitate). Die Kündigung kommt **7× in 4 Spielen** vor; bei
    so seltenen Entscheidungen setzt sich durch, was ohnehin jede Runde vorn steht.
    ⚠ **Die naheliegende Deutung ist nicht „besserer Prompt", sondern:** ein geteilter Sieg ist
    **mechanisch selten erreichbar** (1 von 4 in beiden Armen) — eine Bewertung greift ins Leere, wenn der
    bewertete Ausgang kaum vorkommt. Damit steht **Stufe 3 (wann ist ein geteilter Sieg möglich)** vor
    Stufe 2. Zusätzlich: dreimal T97–T100 ohne Sieger gegen zweimal in der Baseline — der Patt-Verdacht
    aus §5 verstärkt sich.
  - Stufen 3–5 (Blöcke, Laufzeit, Telemetrie) siehe §8 — jede mit Pflichtmessung.
  - **Stufe 3b/3c ✅ gebaut** (V-07, V-08, Prüfschritt `run_checks.sh bloc`): ein **Block** ist die
    Zusammenhangskomponente der Bündnisse — Pakte bleiben paarweise, der Block wird abgeleitet, damit
    Speicherformat, MP-Protokoll, Diplomatie-UI und AL-71-Filter unangetastet bleiben. Gemeinsamer Sieg
    nur, wenn **jedes** Mitglied seinen fairen Anteil erreicht (sonst trägt ein Riese Passagiere über die
    Linie); Aufstände messen den Block über das **Maximum** aus Einzel- und Blockterm.
    ⚠ Das Maximum ist nicht kosmetisch: mein erster Entwurf maß nur den Block und **senkte** damit die Last
    des Riesen von 2,50 auf 1,63 — er vertiefte die Lücke, die er schließen sollte. Der Test hat es gefangen.
    ⚠ **Der Mitglieder-Boden ist am 31.07. wieder entfallen** (siehe unten): ein geteilter Sieg verlangt nur
    noch die **kombinierte** Produktion über der Schwelle. Der Mitläufer ist ausdrücklich erlaubt, weil der
    Anreiz von der Ungerechtigkeit lebt — jedes Mitglied bekommt denselben einen Punkt, ein Alleingang drei.
  - **Stufe 3a ✅ gebaut** (AL-01a/AL-02a/AL-14a/AL-30a/AL-41a/AL-44a, Prüfschritt `run_checks.sh join`):
    ein Spieler darf mehrere Pakte halten, der Beitritt braucht die Zustimmung **aller** Mitglieder beider
    Blöcke. Die Regel liegt **einmal** in `scripts/alliance_rules.gd` und wird von `main.gd`,
    `game_session.gd` (Mensch + KI) und `diplomacy_id_sets()` von dort gefragt — genau die drei Kopien
    waren #45. Weiter blockiert: schon im selben Block, oder einer steckt in einer Kündigungsfrist.
    Dazu Protokoll **v7** (`alliance_candidates`, Zustimmungszähler), weil der Client den Block wegen #56
    nicht selbst ausrechnen kann, eine eigene UI-Zeile für Zustimmende und zweisprachige Hilfetexte.
    ⚠ Gegenprobe gemacht: mit der alten Zwei-Unterschriften-Regel scheitert `bloc_join_test` am
    gemeldeten Symptom („der Pakt formte sich nach 2 von 3 Zustimmungen").
  - **MP-Szenario `blocjoin` ✅** (`tools/mp_bloc_join_test.gd`, drei menschliche Peers — die kleinste
    Aufstellung, auf der „alle Mitglieder" sich von „beide Unterzeichner" überhaupt unterscheidet).
    ⚠ Zwei Anläufe waren **leer**, beide nur durch die Gegenprobe gegen die alte Regel aufgefallen:
    (1) auf A's Bündniszähler zu prüfen sagt nichts, weil `_alliances_for` nur die *eigenen* Pakte
    liefert und A am Pakt B↔C nie beteiligt ist; (2) im Moment der *gesendeten* Zustimmungen zu prüfen
    ist ein Rennen. Die Barriere ist jetzt eine **aufgelöste Runde** — erst danach ist „C ist noch
    draußen" eine Beobachtung.
  - **Stufe 3d ✅** Statistik-Kapitel zeigt den ganzen Block. Es sammelte nur die **direkten** Partner —
    solange ein Pakt je Spieler galt, war das dasselbe; seit 3a ist eine Kette erreichbar, und A hätte
    einen Zweierblock ohne C gesehen, also genau die Konzentration unterschätzt, die das Kapitel misst.
    ⚠ Schwerwiegender war die **Aufstandszeile**: sie sagte seit V-08 das Gegenteil der Engine („Der
    Aufstand summiert die Blockmacht NICHT"). Jetzt steht dort der echte Druck je Mitglied, Einzel-
    dominanz in Klammern. Gegengeprüft: mit der alten Sammlung meldet der Test `[0, 1]` statt `[0,1,2]`.
  - **Blockgrenze + Gesamtblock-Auflösung ✅** (AL-01b, geklärt mit dem Nutzer 2026-08-01): ein Block darf
    nie **alle aktiven** Spieler umfassen — sonst gewinnt er in dem Moment, in dem er entsteht. Entsteht
    er trotzdem durch Eliminierung, löst er sich **sofort** auf, ohne Frist: die Frist schützt vor
    Überraschung, und hier gibt es keinen Kündigenden und keinen Hintergangenen.
    ⚠ Meine erste Empfehlung („nur ein Hinweis, der Anreiz erledigt es") war **falsch** — AL-23b bestraft
    das Kündigen mit sofortigem Sichtverlust, also warten beide, obwohl beide dasselbe wollen.
  - **⚠ Siegprüfung war NICHT verdrahtet** (gefunden 2026-08-01): `_bloc_may_win` hatte **null Aufrufer**
    außer seinem eigenen Test, `_check_victory` summierte weiter genau zwei Spieler. V-07 stand auf
    „erledigt" und war tot. Schlimmer: `simulation_runner` trug eine **vierte** Kopie der Siegprüfung
    („mirrors _check_victory in main.gd") — die Balancemessung hätte also die alte Regel gemessen.
    Behoben durch `_victory_result()` (V-07a): eine UI-freie Entscheidung, die beide aufrufen.
  - **⚠ 3a wird umgebaut — der Block ist eine CLIQUE** (§7.10, geklärt 2026-08-01). Die gebaute
    Zustimmungsfassung hat einen Semantikfehler: A und C landen in einem Block für Sieg und Aufstand,
    `_are_allied(A,C)` ist aber **false** — sie dürfen einander angreifen, teilen keine Sicht, keine
    Garnison. Ausnutzbar: beitreten, geteilten Sieg mitnehmen, das paktlose Mitglied schlagen.
    Neu: jeder hat mit jedem einen Pakt, die Aufnahme ist eine **Gruppe von N bilateralen
    Verhandlungen**, ein Block führt nur **einen** Antrag zugleich, Kündigung trifft immer den ganzen
    Block, Ausschluss ist einstimmig unter den Übrigen und läuft mit Frist. Stufen 3′a–3′f in §8.
    ℹ Nebenwirkung: die Kettenfrage entfällt durch Konstruktion, und das MP-Protokoll wird **kleiner**.
    ⚠ Dazu gehört ein **Block-Chatkanal** (§7.12): der Chat kennt heute nur global und 1:1, keine Gruppe —
    damit hat „ein Dritter sieht den Verrat" (§7.1) keinen Ort, und Einstimmigkeit ist unbedienbar. Kein
    Blocker für 3′a, aber zwingend vor Ausschluss und Plenumsänderung.
  - **3′a ✅ gebaut** (AL-01a/AL-14a/AL-30a/AL-41a neu, Protokoll **v8**): eine Aufnahme eröffnet eine
    **Gruppe** bilateraler Verhandlungen, eine je Kreuzpaar; jedes Paar handelt selbst aus, alle Pakte
    entstehen gleichzeitig, eine Absage tötet die Gruppe, eine Verfallsfrist für alle. Alle Zahlungen
    werden geprüft, **bevor** die erste abgebucht wird — sonst gäbe es halbe Aufnahmen.
    ⚠ Beide Tests gegengeprüft: nur einen Pakt zu bilden meldet „opened 1 negotiation(s), expected 2",
    die Gruppenprüfung im MP zu umgehen meldet „newcomer stayed OUT until it answered: **false**".
    ℹ Korrektur zu §7.10: `alliance_candidates` **bleibt** im Protokoll — der Client kennt seinen eigenen
    Block, aber für AL-01b braucht es den Block des *anderen*, und den sieht er wegen #56 nicht.
  - **3′b ✅ gebaut** (AL-01c): ein Block bearbeitet nur **eine** Bewerbung zugleich. `bloc_busy` liegt
    bewusst **neben** `may_negotiate` — dort geht es um strukturelle Zulässigkeit, hier um Reihung.
    ⚠ Gegengeprüft: ohne die Regel meldet der Test „a second application was accepted while the first
    was open — 4 negotiations now". Bündnislose Spieler behalten mehrere parallele Angebote.
  - **3′c ✅ gebaut** (AL-01d/AL-01e): die Kündigungsfrist gehört dem **Block** — repliziert in jedem
    Pakt, vom Neuen übernommen, im Formular sichtbar aber gesperrt. Und keine Aufnahme, solange ein
    Mitglied in einer Frist steht. ⚠ Gegengeprüft in beide Richtungen: Frist wieder vom Antragsteller →
    „carries notice 1, not the bloc's 7"; Sperre wieder paarweise → „an admission opened while a member
    of the bloc was under notice".
  - **3′d ✅ gebaut** (AL-22a): Austritt trifft **immer den ganzen Block** — welcher Pakt angeklickt
    wurde, ist gleichgültig, die ID sagt nur, wer geht. Die Zurückbleibenden bleiben untereinander
    verbündet. UI: **ein** Knopf „Block verlassen", nicht einer je Pakt. FUT-47 bucht den Verrat gegen
    **jeden** verlassenen Partner. ⚠ Gegengeprüft: nur den angeklickten Pakt zu kündigen meldet
    „pact al_1 is 'active', expected 'terminating' after p0 left".
    ℹ **Das ist die Regel, die die Clique trägt** — wären Einzelpakte kündbar, könnte A den C fallen
    lassen und bliebe über B mit ihm im selben Block: ein Block für Sieg und Aufstand, aber gegenseitig
    angreifbar. Genau das Loch, das AL-01a schließt.
  - **3′e ✅ gebaut** (CH-30/CH-31, Prüfschritt `run_checks.sh bchat`): Block-Chatkanal als dritter
    Empfängertyp (−3, senderrelativ). ⚠ **Kein eigenes Mitgliederverzeichnis**: jede Nachricht trägt
    einen `recipients`-Schnappschuss, und dieses eine Feld erledigt beide §7.12-Entscheidungen —
    später Aufgenommene sehen keinen Verlauf, Ausgetretene bekommen nichts Neues.
    ℹ Die angekündigte GBNF-Änderung entfiel: `int` lässt negative Zahlen längst zu, `"to": -3` genügte.
    ⚠ Der Prompt-Digest hätte Blocknachrichten für **jedes Mitglied außer dem Sender** verschluckt —
    gefangen durch die Gegenprobe, die auch das Leck in die andere Richtung prüft.
  - **3′f + 3′g ✅ gebaut** (AL-22b/AL-22c, Prüfschritt `run_checks.sh motion`, Protokoll **v9**):
    **ein** Mechanismus für beide, weil sie dieselbe Form haben — ein Vorschlag, N Zustimmungen.
    Ausschluss: einstimmig unter allen **außer** dem Betroffenen, **mit** Frist (sonst wäre er ein
    Freifahrtschein für den Erstschlag). Friständerung: Plenum, schreibt alle Pakte gleichzeitig.
    ℹ Die AL-23b-Asymmetrie fiel **ohne neuen Code** an — `terminated_by` je Pakt auf das ausschließende
    Mitglied, den Rest erledigt die vorhandene Sichtlogik.
    ⚠ Dabei ist ein Fehler in 3′e aufgefallen: der Chatraum nahm `_bloc_members` und hätte einen
    Austretenden die ganze Frist über mithören lassen. Jetzt `intact_bloc_members`.
    ⚠ Gegengeprüft: Ausschluss ohne Frist → 4 Fehlschläge, Einstimmigkeit ignoriert → 5.
  - **Offen in Stufe 3:** nur noch die Pflicht-Balancemessung, slot-rotiert — jetzt sinnvoll, weil das
    Bündnismodell steht.
    ⚠ Die Messung erst NACH dem Umbau — vorher misst sie ein Bündnismodell, das so nicht bleibt.
  - **Geklärt (2026-08-01): die Auflösung bleibt bedingungslos**, auch bei eingeschaltetem Bündnis-Sieg.
    Folge: bei **zwei** Überlebenden ist jedes Paar „alle Aktiven", ein NEUER Pakt also unmöglich, und ein
    bestehendes Paar unterhalb der Dominanzschwelle wird aufgelöst statt gemeinsam weiterzuwachsen. Das
    beschneidet FUT-44 bewusst: wer als Schwächerer bis dahin überlebt hat, **hat sich eingeigelt oder
    andere Mittel gefunden** — er soll den Sieg dann aus eigener Lage holen, nicht aus einer Verabredung
    in der letzten Runde. Der Konquest-Fall bleibt unberührt, dort gewinnt ein bestehender Pakt weiter
    gemeinsam. **Nicht ohne neuen Playtest-Befund neu aufmachen.**
    Gemessen wird **nicht** 3b — dort gibt es nichts mehr zu kalibrieren —, sondern ob der Preis allein
    trägt: Blockgrößen über die Zeit, Zahl geteilter Siege, Rundenzahl beim Spielende.
  - Stufen 4–5 (Laufzeit, Telemetrie) siehe §8 — jede mit Pflichtmessung.

- **#103 ✅ GEGENSTANDSLOS** (2026-08-04, Nutzerentscheidung) — **die Verschmelzung zweier Blöcke ist
  abgeschafft**, siehe #131. Die Frage „wessen Kündigungsfrist gilt?" gab es nur, weil beide Seiten eine
  mitbrachten; ein unverbündeter Beitretender bringt keine mit. Damit **entfällt** die Frage, statt
  beantwortet werden zu müssen.


- **#108 ✅ gebaut** (Prüfschritt `situ`, Messung `tools/analyze_partner_citations.py`) — **die Partner-Option zeigte nur die halbe Entscheidung.**
  Ein Bündnis nimmt eine Front weg, **schließt aber auch eine Expansionsrichtung**. Für einen
  Eingekesselten ist der Pakt mit dem Umzingler deshalb nie sinnvoll: er tauscht Sicherheit gegen die
  Garantie, klein zu bleiben — also gegen null Punkte. Sein Zug ist, dem Umzingler eine **zweite Front**
  aufzuzwingen, und dafür braucht er einen Verbündeten, der **den Umzingler** berührt, nicht ihn selbst.
  - ⚠ **Genau den kann das Modell heute nicht sehen.** `partner_situation` liefert **leeren Text**, wenn
    der Partner nicht an einen grenzt und keinen Wachstumsraum beansprucht. Der wertvollste Verbündete
    erscheint damit als die **informationsloseste Option** der Liste.
  - Drei Angaben je Partner, alle aus `known_systems` berechenbar und damit FoW-ehrlich:
    1. **Sicherheit** — grenzt an dich entlang N deiner Sterne *(gibt es schon)*
    2. **Preis** — schließt M von K erreichbaren unbeanspruchten Sternen; ist K−M ≈ 0, das **ausdrücklich
       sagen** („du hast dann keinen Weg mehr außer durch ihn")
    3. **Hebel** — grenzt an p*X* entlang J Sternen, setzt p*X* also zwischen zwei Fronten *(fehlt ganz)*
  - **Gebaut als vier Angaben:** „macht N Sterne frei", „es blieben K−M (beste: S7 prod 5)" bzw. bei
    null ausdrücklich „kein Weg mehr außer durch ihn", „grenzt an p*X*, setzt ihn zwischen zwei Fronten",
    und „du siehst N seiner Sterne — der Pakt öffnet den Rest".
  - **Abnahme ist die Zitatquote, nicht das Gefühl.** Vorher am alten Lauf: Sicherheit **0 %**,
    Preis **0 %**, Hebel **0,9 %**, Sicht **0 %** — bei **83 % Dominanz**.
  - ⚠ **Erste Richtungsprobe (1 Spiel, Seed 42): KEIN Effekt gezeigt.** 2,6 % / 1,3 % / **0 %** / 1,3 %,
    Dominanz 75,6 %. Das sind **4 Treffer gegen 1** — Rauschen in genau der Größenordnung, die in dieser
    Sitzung schon dreimal in die Irre führte. Zum Vergleich bewegte LM-95 0 von 141 auf **44** von 870.
    Der Hebel — die Angabe, für die #108 überhaupt gebaut wurde — ging sogar auf null.
  - ⚠ **Wiederholung nach #109 (probe109): #108 ist GESCHEITERT.** 0 % / 0 % / 0 % / 2,3 % von 44
    Entscheidungen, Dominanz **90,9 %**. Über alle drei Läufe: **4 Treffer in 234** Diplomatie-
    Entscheidungen. Das vorab festgelegte Kriterium ist damit erfüllt — **nicht nachbessern**.
  - Der Grund steht in **#110** und war keine meiner drei Vorab-Vermutungen: nicht „zu viele Angaben"
    und nicht „Dominanz erdrückt durch Menge", sondern **der Prompt erklärt nie, wozu ein Bündnis gut
    ist**. Die Angaben trafen auf keinen Begriff, an den sie hätten andocken können.
  - Zusammen mit #106: das **Gate** ist dann das kleinere Problem. Sieht das Modell die Geometrie,
    schlägt es aus den richtigen Gründen vor; Dominanz als Gate-Grund kann trotzdem weg.

- **#109 ✅ behoben** (Prüfschritt `alli`) — **der Parser prüfte `negotiate` gegen NICHTS.**
  Jede andere Diplomatie-Aktion wird gegen ihre gültige Menge geprüft (`valid_offers`, `valid_alliances`);
  `negotiate` nahm eine **frei getippte Spieler-ID** und ließ sie durch, sobald das Eröffnungsgate offen
  war. Damit war jede Regel, die in der Optionsliste lebt, nur ein Vorschlag: die AL-63-Sperre,
  `may_negotiate` (gleicher Block, Kündigungsfrist, AL-01b-Deckel) und die Reihung aus 3′b.
  - **Gemessen**, nicht vermutet: p0 kündigte bei T7 und schlug demselben Partner bei T12 wieder vor —
    mitten in der eigenen Sperre. Deshalb halbierte #105 die Oszillation nur (13→6 Pakte), statt sie zu
    beenden.
  - ⚠ **Dritter Fall derselben Form in diesem Feature**: #45 (Engine wies ab, Prompt bot weiter an),
    #105 (Regel nur in einem Pfad geschrieben), jetzt der Parser, der beiden widerspricht. Die Menge
    kommt aus `diplomacy_id_sets`, damit Prompt, Grammatik und Parser nicht auseinanderlaufen können —
    genauso, wie #95 es für `alliance_ids` gemacht hat.

- **#113 ✅ behoben** — **`negotiation_started` protokollierte das sortierte Paar statt des Antragstellers.**
  Seit 3′a kommen die Paare aus `pairs_to_negotiate()` **sortiert**; die Log-Zeile `a=p0 b=p1` sagte damit
  nur „Paar {0,1}" und nicht mehr, wer wen angesprochen hat.
  - ⚠ **Das hat meine eigene Messung verdorben:** der Zähler für Sperrverletzungen („schlägt jemand
    innerhalb 10 Runden nach der EIGENEN Kündigung wieder vor?") unterstellte eine Richtung, die es nicht
    mehr gab. Die gemeldeten Verletzungen in probe108 (3) und probe110 (1) sind daher **nicht belastbar**;
    die zwei in `stage2fix` schon, weil dort noch der alte Code lief.
  - Jetzt wird der Antragsteller zuerst protokolliert. **Vor der nächsten Auswertung neu erheben.**
  - Lehre: eine Auswertung, die eine Richtung braucht, muss prüfen, ob das Log sie überhaupt noch trägt.

- **#116 ✅ geklärt (Nutzer, 2026-08-02): die Verratsentscheidung bleibt** — und das starre Gate war der Fehler, nicht AL-01b.
  Gemessen im shared-off-Arm (`docs/sim-runs/arms-shared-on-off`): bei T52 waren nur noch p2 und p3
  übrig **und verbündet**, also ein Block aus allen Aktiven — `dissolved_total_bloc` löste beide Pakte
  sofort auf, p2 gewann T53 allein.
  - Die Regel tut damit genau, was sie soll. Aber die **Endspiel-Bedingung des Kündigungsgates**
    (`alive <= 2` → „ihr beide seid die letzten, dieser Pakt entscheidet das Spiel") kann bei vier
    Spielern **nie feuern**: entweder sind die letzten beiden verbündet — dann löst AL-01b vorher auf —
    oder sie sind es nicht, dann gibt es nichts zu kündigen.
  - ⚠ Damit tritt die Lage, für die **AL-69 und LM-45** gebaut wurden, nie ein. Zu klären: ist das
    gewollt (die Obergrenze ersetzt die Entscheidung) oder soll der Verrat die Gelegenheit behalten?
  - ⚠ **Die Auflösung war nie der Mechanismus, sondern der letzte Ausweg.** Verrat gehört viel früher:
    wenn ein schwächerer Partner sieht, dass sein Verbündeter davonzieht, und noch ein **schlagbarer
    Gegner** auf dem Brett steht. Sich dann mit dem Schwächeren zusammenzutun ist der einzige Zug, der
    gegen einen übermächtigen Partner überhaupt etwas ausrichtet — und **wie schnell** ein Spieler dazu
    greift, ist genau das, was eine Persona entscheiden soll. Ein binäres Gate kann das gar nicht
    ausdrücken.
  - **Umgesetzt als #117:** kein Gate mehr, sondern eine **Druckanzeige jede Runde**, spiegelbildlich zu
    `seek_ally`/`PRESSURE TO ALLY` am Eingang. Der Pakt **steht, sofern man nicht handelt**; `affirm`
    bleibt ein echter Zug; die Gründe sind quantifiziert und wachsen mit der Lage.
  - ⚠ **Zweitbefund zur Messbarkeit:** `seek_ally` unterdrückt Vorschläge so wirksam, dass nur noch
    **10 Diplomatie-Entscheidungen je Arm** anfielen (vorher 30–59). Die Zitatquote für #115 hat damit
    keinen tragfähigen Nenner mehr — **die Reparatur hat das Messinstrument unbrauchbar gemacht.**
    Entweder mehr Spiele oder ein Maß, das nicht an Diplomatie-Aktionen hängt.

- **#118 ⚠ MEINE ZITATMESSUNG HAT UNTERZÄHLT — #110/#115 wirken doch.**
  Die Muster verlangten das Wort *„free"*; das Modell schreibt aber meist *„secure the flank"* oder
  *„without fearing a two-front war"*. Im Kopfkommentar meines eigenen Skripts steht „inhaltlich statt
  wörtlich — wer den exakten Wortlaut sucht, misst Papageien statt Verstehen", und genau daran habe ich
  mich nicht gehalten.
  - **Von Hand nachgezählt** über beide Arme: 14 von 20 Bündnisentscheidungen erwähnen das Bündnis,
    **7 von 10 Zweckangaben sind echt darüber** — mit genau dem Begriff, den #110 beibringen sollte:
    *„close the eastern front, freeing ships"*, *„without fearing a two-front war"*,
    *„neutralize the northern threat, freeing my forces"*.
  - **Korrigierte Quoten** („Front frei"): shared-on **50 %**, shared-off **50 %**, probe112 **60 %** —
    gemeldet waren 20 / 0 / 13 %. Zum Vergleich galt LM-95 mit **5,1 %** als klarer Erfolg.
  - **Was weiterhin NICHT ankommt:** der **Hebel** (`squeezes-pN`, den Rivalen zwischen zwei Fronten
    setzen) liegt bei 0–3 %. Die Sicherheitshälfte trägt, die offensive nicht.
  - ⚠ **Damit ist auch das Urteil „#108 ist gescheitert" fraglich** — es wurde mit denselben zu engen
    Mustern gefällt. Nachmessen geht nicht mehr: probe108/109/110 lagen im Scratchpad und sind gelöscht.
  - **Und die `reason` ist EINE pro Zug**, gemeinsam für Haltung, Produktion und Diplomatie. In 6 von 20
    Fällen sagt sie über das Bündnis gar nichts — nicht weil die Information fehlt, sondern weil der Zug
    von etwas anderem handelte. Eine **eigene Begründung für die Bündnisentscheidung** würde beides
    verbessern: die Entscheidung und ihre Messbarkeit.

- **#149/#150 ✅ Die Fluktuationsursache ist gefunden — durch MESSEN, nicht durch Raten** (Prüfschritt
  `hdip`). #147 und #149 richteten Eintritt und Austritt auf **Sterne** aus und bewegten die Fluktuation
  **nicht** (56 % → 55 % → 56 % binnen einer Runde gekündigt). Eine Sonde über 60 Spiele zeigte warum:

  | Kündigungsgrund | Auslösungen |
  |---|---|
  | `partner_str > own_str * 1.5` (**FLOTTE**) | **46** |
  | Größenverhältnis (Sterne) | 16 |
  | alle übrigen zusammen | **0** |

  - **Der Auslöser wurde in FLOTTEN gemessen, meine Eingangsfilter in STERNEN.** Ein Partner mit gleich
    vielen Sternen, aber größerer Flotte kam durch den Eingang und flog in der nächsten Runde raus.
    Deshalb blieben zwei sachlich richtige Reparaturen ohne jede Wirkung.
  - ⚠ **Meine Vermutung war falsch**: ich hatte auf „Partner ist mit einem gescouteten Spieler verbündet"
    getippt — dieser Grund feuert **null Mal**. Gut, dass die Sonde vor der Reparatur kam.
  - ⚠ **Und mein Vorschlag „ersatzlos streichen" war es auch.** `al69_test` verlangt namentlich, dass
    FORTRESS einen viel stärker gewordenen Partner fallen lässt — **AL-62 Selbstschutz, ausdrücklich für
    jede Persona, defensiv statt opportunistisch.** Der Testlauf hat mich davor bewahrt, eine gewollte
    Regel zu löschen.
  - ✅ **Umgesetzt ist deshalb ein MASSWECHSEL, keine Streichung:** der Selbstschutz lebt in `_lead_bar`
    weiter, in **Sternen** statt Flotten, und FORTRESS bekommt dort **1,5** statt Unendlich. Damit
    entsteht eine durchgehende Staffel — BALANCED 1,25, FORTRESS 1,5, ECONOMY 1,6 — und der **Eingang
    spiegelt sie umsonst**, weil beide Seiten dieselbe Funktion fragen.
  - **Warum Sterne:** sie sind Produktion und damit der Weg zur Siegschwelle. Eine Flotte ist in der Runde
    verbraucht, in der sie angreift, und schwankt jede Runde — sie kann keine Entscheidung tragen, deren
    Rücknahme eine Kündigungsfrist kostet.
  - ⚠ **Zwei Zusicherungen mussten fallen**, beide aus meiner Fehllesart „loyal heißt: nie über Größe":
    die Festung geht bei 1,5× sehr wohl. Der neue Trennfall steht im Test — bei **1,33×** geht BALANCED,
    die Festung bleibt.
  - ⚠ **Die FORTRESS-Weiche musste unter die Größenprüfung wandern.** Sie stand darüber, was richtig war,
    solange die Festung keine Schwelle hatte — danach hätte die Regel für genau die Persona nie feuern
    können, deren Test sie benennt.
  - ✅ **VERIFIZIERT** (`docs/sim-runs/hdip-churn-150`, 1600 Spiele, 3,6 min parallel):

    | (Diplo-Arm) | Ausgang | #147 | #149 | **#150** |
    |---|---|---|---|---|
    | Median Runden bis Kündigung | 1 | 1 | 1 | **5** |
    | binnen 1 Runde gekündigt | 56 % | 55 % | 56 % | **26 %** |
    | vor der 5-Runden-Schwelle | 76 % | 76 % | 76 % | **40 %** |
    | geteilte Siege | 114 | 111 | 114 | **136** |

    Die Pakte überleben jetzt im Median **genau die Haltedauer**, die ein geteilter Sieg verlangt.
  - ✅ **Kontrolle bitgleich:** der Arm OHNE Diplomatie liefert exakt die Zahlen der ersten Serie
    (76,5 Runden, 623 Zeitabläufe, Alleinsiege 88/22/37/30). Die Änderungen berühren nur den
    Diplomatie-Pfad — und die Parallelisierung der acht Arme hat am Ergebnis nichts verändert.
  - ⚠ **26 % binnen einer Runde bleiben.** Der Rest kommt aus dem Größenverhältnis, das am Eingang gegen
    den Zustand **beim Abschluss** geprüft wird; wer in der Runde danach erobert, überschreitet die
    Schwelle sofort. Nächster Blick, falls es sich lohnt.
  - **Nebenbei behoben:** der Serientreiber lief **sequenziell** — ein Prozess, 1 von 32 Kernen, ~3 % der
    Maschine. Acht Arme sind unabhängig (eigener Seed, eigenes Verzeichnis), laufen jetzt gleichzeitig:
    **25 min → 3,6 min**, Ergebnis bitgleich. Die Spiele INNERHALB eines Arms bleiben bewusst seriell —
    das Aufteilen würde jedem Arbeiter einen anderen Seed-Bereich geben und die Paarung still entkoppeln.

- **#151 ✅ Ein- und Ausgang vollständig abgeglichen — vier Defekte, die sich alle als NULLEN tarnten**
  (Prüfschritt `cons`, `tools/alliance_consistency_test.gd`). Ausgangsfrage war: *sind die Drücke
  Persona-abhängig und ist es über alle Personas stimmig?* Antwort war nein, an vier Stellen.

  | Befund | wie er aussah | wie er gefunden wurde |
  |---|---|---|
  | Zaunregel (2) fragte `border.is_empty()` — „ich grenze an NIEMANDEN", **Verbündete mitgezählt**; man grenzt aber fast immer an den Verbündeten, den man gerade unterschrieben hat | 0 Auslösungen, sah aus wie „kommt halt nicht vor" | Abdeckungszähler |
  | Regel (3) „schwächerer Rivale frei" bekam durch **#149** die Bedingung von Regel (1), die vorher zurückkehrt | 0 von 11664 Brettern | Abdeckungszähler |
  | Beschwerderegel las `_get_known_enemies_filtered` = jeden **gescouteten** Spieler als „Feind" | 0 — weil Dreierblöcke nie entstanden; **#150 hätte die Mine scharf gemacht** | Codelesen |
  | Eingang prüfte die beiden **Endspiel**-Gründe gar nicht | **1005 widersprüchliche Bretter** | Eigenschaftsprüfung |

  - ✅ **Der Eingang fragt jetzt die ECHTE Ausgangsregel** (AL-76): er baut das Brett, das die Unterschrift
    erzeugen würde, und ruft `_terminate_reason`. Vorher war es ein handgepflegter Spiegel — und ein
    Spiegel driftet. Damit gibt es nichts mehr synchron zu halten; das ist, was #147 mit „eine Regel,
    beide Seiten" gemeint hatte und nur für den ersten Grund einlöste.
  - ⚠ **Eine Ausnahme, und sie steht ausdrücklich in der Req:** die Klausel „ein geteilter Sieg ist nah,
    wirf ihn nicht weg" gilt am Eingang NICHT. Sie schützt eine bereits angelaufene Haltedauer; für einen
    Pakt, den es nicht gibt, gibt es keine. Geerbt hat sie jeden Einwand überstimmt — Partner mit
    doppelter Größe eingeschlossen.
  - ✅ **FORTRESS trägt jetzt auch nach** (`ALLY_GRUDGE_FORTRESS 0.88`). `_lead_bar` gab für die Festung
    `return 1.5` **oberhalb** des Groll-Zweigs zurück, ihre Geduld bewegte sich also als einzige nicht.
    Loyal heißt „ich verrate nicht opportunistisch", nicht „ich ignoriere, was du mir getan hast".
  - ✅ **Die Staffel liegt in `ship_types.gd`** (`ALLY_LEAD_BAR_*`, `ALLY_GRUDGE_*`, `ALLY_ROOM_BAR_*`),
    nach Projektregel und weil verstreute Literale genau so auseinanderlaufen: die Raumschwelle war am
    Ausgang persona-gestaffelt und am Eingang eine hartcodierte 0.
  - ⚠ **DIE MESSUNG IST NEGATIV, und das gehört hierher:** `docs/sim-runs/hdip-cons151`, 1600 Spiele,
    gepaart. Fluktuation binnen einer Runde **26,5 % → 27,3 %**, geteilte Siege 136 → 129, Zeitabläufe
    528 → 540 — alles im Rauschen, **keine** Verbesserung. Das war absehbar: der #150-Bericht hatte selbst
    notiert, dass der Rest aus Brettern kommt, die sich **ändern**. Ein Widerspruch lässt sich abstellen,
    ein Zustandswechsel nicht. Der Wert dieser Arbeit liegt in den vier Defekten und der Prüfung, nicht
    in der Kennzahl.
  - ⚠ **Die Prüfung hat einen ABDECKUNGSZÄHLER**, und der ist der eigentliche Ertrag. Ihre erste Fassung
    war nach zehn Minuten grün — über ein Raster, das zwei der Regeln gar nicht erreichen konnte. Sie
    scheitert jetzt, wenn ein Ausgangsgrund von keinem Brett ausgelöst wird: **ein Grund, der nie feuert,
    und ein Grund, den es nicht gibt, sehen von außen gleich aus.** Beide Gegenproben belegt (alte
    Zaunbedingung → Abdeckung schlägt an; Endspielgründe am Eingang übersprungen → 1005 Widersprüche).
  - ⚠ **Auch die hdip-Bretter waren betroffen:** sie hatten keinen freien Stern und nur den Verbündeten
    als Nachbarn, also feuerte die neu lebendige Zaunregel in allen und überdeckte jede andere
    Zusicherung — sieben Fixtures brauchten zwei neutrale Sterne, eines für ECONOMY sogar zwei statt
    eines. Tests, die geschrieben wurden, während eine Regel tot war, prüfen sie nicht.
  - ⚠ **Korrektur an `hdip-churn-150/ANALYSIS.md`:** dort standen 623 Zeitabläufe im Kontrollarm, die
    archivierten Summaries sagen **626** — wie in allen drei Serien. Übertragungsfehler; hat mich in
    diesem Lauf eine halbe Stunde Suche in einem Arm gekostet, der nie ein Problem hatte.
  - **Offen daraus: Blöcke entstehen praktisch nicht** (1 Dreierblock in 800 Spielen, vorher 2). Die
    Beschwerdemine hätte jeden gesprengt — sie war aber nicht der Grund, dass keine entstehen. Für
    FUT-49, dessen Prämisse Blöcke sind, ist das der wichtigere Befund. → **#152**

- **#152 ✅ GESCHLOSSEN (2026-08-10) — die Blöcke entstehen, die Frage war von einem Messfehler erzeugt.**
  Ursprünglich: „1 von 800 Spielen erreicht einen Dreierblock, keines einen Viererblock". Beide Hälften
  sind erledigt, keine davon durch eine Änderung an der Aufnahmeregel:
  - Die **erste** Hälfte war der zugewachsene Kandidatenpool (unten, `attacker_history` wurde nie
    vergeben) — behoben.
  - Die **zweite** war überhaupt kein Blockproblem, sondern **#155**: der Simulator übergab der Heuristik
    nie die offene Verhandlungsliste, sie sah also kein einziges eingehendes Angebot. Stand heute
    (`docs/sim-runs/lead-basis-160`, Arm „beides"): **230 von 974 Aufnahmen kommen zustande (23,6 %)**,
    **128 von 800 Spielen** erreichen einen Dreierblock.
  - „Nie ein Viererblock" ist **kein Defekt, sondern AL-01b**: bei vier Spielern wäre ein Viererblock der
    Gesamtblock, und der ist verboten. Die Frage war falsch gestellt.
  - #153 hat davon unabhängig belegt, dass Stufe 3′b tut, was sie soll. Die Aufnahmeregel wurde nie
    angefasst — und das war richtig.
  ⚠ **Die Lehre:** die Frage „warum entsteht X nicht" stand vier Einträge lang, und die Antwort war
  jedes Mal ein nicht verdrahteter Messpfad, keine Regel. Siehe #155.

- **#152 ✅ zur Hälfte — der Kandidatenpool war zugewachsen** (die Blockfrage schloss danach **#155**, siehe oben)
  (`docs/sim-runs/hdip-forgive152`). Gefragt war, warum keine Blöcke entstehen. **Erst gemessen**, jede
  Kandidatenprüfung protokolliert — und die Ursache lag woanders als vermutet:

  | Runden | Kandidatenprüfungen | wegen Angriffsvorgeschichte gesperrt |
  |---|---|---|
  | 1–10 | 1 041 | 5,6 % |
  | 41–50 | 5 043 | 79,4 % |
  | 71–80 | 3 167 | **95,2 %** |

  - **`attacker_history` zählt nur hoch und wird nie vergeben.** Ein Angriff in Runde 3 sperrte das
    Bündnis mit diesem Spieler für die restlichen 77 Runden. Ein Block braucht einen bestehenden Pakt
    **plus** einen dritten Bewerber, entsteht also spät — wenn die Tür längst zu ist.
  - ⚠ **Derselbe Widerspruchstyp wie #151, in der Richtung, die dessen Prüfung nicht sieht:** der Eingang
    las die Vorgeschichte als **absolutes Veto**, der Ausgang dieselbe als **Rabatt**. Ein zu strenger
    Eingang verletzt die Eigenschaft „unterschreibe nichts, was du sofort fallen lässt" nicht — er kostet
    nur Pakte. Die `cons`-Prüfung ist einseitig, und das steht jetzt in ihrem Kopf.
  - ✅ **Umgesetzt (AL-77): Aktualität sperrt, Erinnerung rabattiert.** `recent_attackers` als TTL über
    `ALLY_ATTACK_VETO_TURNS = 10`, altert wie `damaged_systems`; `attacker_history` behält den
    Geduldsrabatt. Genau die Trennung, die der hdip-Test seit #142 in Worten hinschrieb.
  - **Gemessen, 1600 gepaarte Spiele:** Pakte 753 → **1032** (+37 %), geteilte Siege 129 → **197**
    (+53 %), Zeitabläufe 540 → **484**. FORTRESS gewinnt am meisten (+51 % relativ) — der loyale
    Verteidiger ist der, den das Veto am härtesten traf. **RUSH steht still** (0,033 → 0,030), es hat
    keine Diplomatie; Kontrollarm bitgleich bei 626.
  - ⚠ **Die Blockfrage ist damit NICHT beantwortet:** weiterhin **1 Dreierblock in 800 Spielen**, trotz
    37 % mehr Pakten. **63 % der Beitrittsversuche** scheitern an `bloc_busy` (67) und
    `bloc_under_notice` (34). Beides sind gewollte Regeln (Stufe 3′b/3′c) — aber eine Aufnahme braucht
    eine Verhandlung **je Mitglied**, und ob die Heuristik die gemeinsam oder nacheinander eröffnet
    (womit die erste die zweite als „busy" abweist), ist **noch nicht gemessen**. → **#153**

- **#153 ✅ gemessen — die Regel ist NICHT schuld; meine Vermutung war wieder falsch**
  (Sonde über 791 Spiele, vier Rotationen). Vermutet war eine **Selbstblockade**: eine Aufnahme braucht
  eine Verhandlung je Mitglied, Stufe 3′b lässt nur eine Aufnahme je Block zu — also weist die erste die
  zweite ab. **Das ist schon am Code widerlegt**, bevor die Sonde lief: `bloc_busy` überspringt
  ausdrücklich alle Verhandlungen zwischen genau diesen beiden Blöcken (`if (na in mine and nb in theirs)
  … continue`). Eine Aufnahme kann sich nicht selbst blockieren.

  Wer blockiert dann? 69 blockierende Verhandlungen zu 52 `bloc_busy`-Abweisungen:

  | Art der blockierenden Verhandlung | Fälle |
  |---|---|
  | Mitglied verhandelt mit einem **anderen freien Spieler** (= eine ANDERE Aufnahme) | **61** |
  | betrifft den Bewerber selbst | 8 |
  | anderer **Block** (Zusammenschluss) | **0** |

  - **Stufe 3′b tut also genau, was sie soll.** Eine Verhandlung zwischen einem Blockmitglied und einem
    freien Spieler IST eine Aufnahme — die 61 Fälle sind konkurrierende Bewerber, nicht Fremdverkehr.
  - ⚠ **Tödlich wird sie erst durch die Lebensdauer:** das Alter der blockierenden Verhandlung ist im
    Median **4 Runden**, Maximum 9 — sauber unter `ALLIANCE_NEGOTIATION_TURNS = 10`. Es sind also keine
    Leichen, sondern laufende Versuche. Nur schließt fast keiner ab (#154: 87 % enden ohne jedes
    Ereignis), und **jeder Fehlversuch sperrt den Block bis zu 10 Runden** für alle anderen. Bei
    Paktlebensdauern um 5–10 Runden löst sich der Block oft auf, bevor sein Platz wieder frei wird.
  - **Damit ist der Hebel nicht die Sperre, sondern der Abschluss.** #154 (Beobachtbarkeit) und #139
    (was nach einer Ablehnung passiert) sind die Vorbedingungen; eine Lockerung von 3′b würde nur mehr
    gleichzeitig steckende Aufnahmen erzeugen.

  ⚠ **Drei eigene Messfehler in diesem Durchgang**, alle festgehalten, weil jeder das Ergebnis verfälscht
  hätte:
  - **`grep` puffert blockweise**, wenn die Ausgabe kein Terminal ist. Beim Lesen der Sondendatei
    *während* der Lauf lief standen 2 Treffer gegen 52 Ereignisse — reine Pufferung, kein Codegeheimnis.
    Immer erst das Ende der Pipeline abwarten oder `--line-buffered`.
  - **`build_sim.sh` meldet „Done" auch für einen Build mit kaputtem Skript.** Eine Sonde war mitten in
    einen mehrzeiligen Aufruf geraten; das Binary lief weiter mit gemischten Ständen. **Nach jedem Patch
    an Skripten `./run_checks.sh parse`, bevor gebaut und gemessen wird.**
  - **`pkill -f` hat wieder die eigene Shell getroffen** (Exit 144) — diesmal sogar mit Bracket-Trick, weil
    das Muster den ganzen Rest der Invocation mitriss. **`pkill` nur noch als alleiniges Kommando.**

- **#154 ✅ Die Verhandlungsbuchführung schließt — und nennt sofort die Ursache** (Prüfschritt
  `nledger`, AL-78). Vorher endeten **87 %** aller Verhandlungen ohne jedes Ereignis. Vier stille Stellen:

  | Stelle | war | ist |
  |---|---|---|
  | SP-Ablauf (`_hotseat_process_alliance_expirations`) | filterte die Liste wortlos | `negotiation_expired` |
  | SP-Gruppenabbruch (`_hotseat_drop_group`) | nur das angeklickte Paar protokolliert | Geschwister als `negotiation_dropped` |
  | MP-Ablauf | ging an die Clients, **nie ins Log** | beides |
  | MP-Obsoleszenz nach einer Aufnahme | protokollierte gar nichts | `negotiation_obsolete` wie im SP |

  - ⚠ **Die Buchführung darf auch nicht ÜBERschließen.** Das angeklickte Paar ist schon als `cancelled`
    (bzw. `formation_failed`) gemeldet und wird beim Abräumen der Gruppe per `except_id` ausgenommen —
    sonst trüge es zwei Abschlussereignisse. Genau das produziert die naheliegende Reparatur „protokolliere
    jede Entfernung", und der Test prüft beide Richtungen.
  - ✅ **Gegenprobe belegt:** gegen den Stand vor #154 meldet der Test alle drei Löcher namentlich.

  **Und jetzt ist sichtbar, woran es liegt** (`docs/sim-runs/ledger-154`, 800 Spiele):

  | | |
  |---|---|
  | Verhandlungen begonnen | 10 363 |
  | zum Pakt geführt | 1 085 (10,6 %) |
  | **abgelaufen** | **8 653 (83 %)** |
  | Blockbeitritte begonnen → geschlossen | **117 → 0** |

  - **Es wird nicht abgelehnt, es wird ausgesessen.** Ein „Nein" ist keine Handlung: wer nicht will, tut
    nichts, und das Angebot steht die vollen `ALLIANCE_NEGOTIATION_TURNS = 10` Runden.
  - **Damit schließt sich die Kette aus #153:** ein Block lässt eine Aufnahme gleichzeitig zu (korrekt),
    eine unbeantwortete belegt den Platz zehn Runden, und Pakte leben 5–10 Runden — der Block vergeht,
    bevor sein Platz frei wird. **Null von 117 Aufnahmen** kommen zustande.
  - → Der Hebel ist **#139**: das Nein zu einer Handlung machen. Aus einer Regelfrage ist eine gemessene
    Ursache geworden.

- **#155 ✅ DIE URSACHE: die Heuristik sah im Simulator keine eingehenden Angebote**
  (`docs/sim-runs/sighted-155`). `GameSession.compute_ai_decisions()` nimmt `p_negotiations` — **vier**
  Aufrufstellen übergeben die Liste, die fünfte (`simulation_runner.gd:209`, also genau der Messpfad)
  nicht. Der Parameter hatte den Vorgabewert `[]`.

  - **Damit lief Phase B der Heuristik im Sim nie.** Sie hat weder zugestimmt noch abgelehnt, weil sie
    kein Angebot sah. Pakte entstanden nur, wenn beide Seiten einander **unabhängig** ein Angebot machten.
  - ✅ **Der Vorgabewert ist entfernt** — ohne ihn benennt der Compiler den Aufrufer, der ihn vergisst.
    Das ist die eigentliche Reparatur; das fehlende Argument war nur ihr Symptom. Gleiche Form wie #45
    (stummer Guard), FUT-47 A (vier Aufrufstellen), #140 (Server verwarf jedes Angebot).

  | (Diplo-Arm, 800 Spiele) | #152 | **#155** |
  |---|---|---|
  | Pakte | 1032 | **1709** |
  | geteilte Siege | 197 | **266** |
  | Zeitabläufe | 484 | **425** |
  | **Spiele mit Dreierblock** | **1** | **102** |
  | Blockbeitritte begonnen → geschlossen | 117 → **0** | 558 → **166 (29,7 %)** |
  | Ablehnungen / Abläufe | 0 / 8507 | **5624** / 3638 |

  - **Damit ist #152/#153/#154s offene Frage beantwortet** — „warum entstehen keine Blöcke" hatte nie mit
    den Blockregeln zu tun. Stufe 3′b arbeitet korrekt (#153), die Buchführung war nur der Weg dorthin.
  - ⚠ **KORREKTUR an meiner #154-Deutung:** ich schrieb „ein Nein ist keine Handlung". Falsch — die
    Ablehnung existierte immer (`_compute_diplomacy_actions` liefert `cancel`). Sie kam nur nie zum
    Zuge. Der #154-Trichter war trotzdem die Voraussetzung: erst als jede Verhandlung einen benannten
    Ausgang hatte, fiel auf, dass `cancelled` **exakt null Mal** vorkam.
  - ⚠ **Alle Diplomatie-Läufe dieser Sitzung** (`hdip-churn-150`, `hdip-cons151`, `hdip-forgive152`,
    `ledger-154`) wurden mit der blinden Heuristik gemessen. Ihre **Vergleiche** bleiben gültig (beide
    Arme waren gleich blind), ihre Aussagen über Blöcke nicht.

- **#156 ✅ Das Eingangsgate aus #151 wirkt — nachgemessen mit sehender KI**
  (`docs/sim-runs/entry-gate-ablation-156`). Neuer Ablationsschalter `WRS_ABLATE=entry_coherence`
  (gleiche Redeweise wie #124/#130 im Prompt-Builder): das Gate rechnet den Grund weiter aus und
  **verwirft** ihn. Gegenprobe: mit gesetztem Schalter meldet `run_checks.sh cons` **14 291**
  widersprüchliche Bretter statt PASS.

  | (Diplo-Arm, 800 Spiele, gleiche Seeds) | Gate **an** | Gate **aus** |
  |---|---|---|
  | binnen 1 Runde gekündigt | **22 %** | 34 % |
  | Median Runden bis Kündigung | **5** | 3 |
  | Pakte geschlossen | 1709 | 2296 |
  | geteilte Siege | 266 | 286 |
  | Zeitabläufe | 425 | 419 |
  | Dreierblöcke | 102 | 131 |

  - **Die Sofortfluktuation sinkt um ein Drittel**, die mittlere Paktdauer steigt von 3 auf 5 Runden —
    genau `SHARED_WIN_MIN_HOLD_TURNS`, ab der ein Pakt überhaupt etwas einbringt.
  - **Auf den Ausgang wirkt es nicht** (geteilte Siege 266 gegen 286, Zeitabläufe 425 gegen 419 — beides
    Rauschen). Das Gate kauft **Haltbarkeit, keine Siege**, und genau das hatte #151 behauptet.
  - ⚠ **Damit ist `hdip-cons151`s „keine Wirkung" erklärt und überholt:** das Gate für EINGEHENDE
    Angebote sitzt in `_evaluate_incoming_offer`, und bis #155 sah die Heuristik im Sim nie ein
    eingehendes Angebot. Gemessen wurde die halbe Änderung gegen einen blinden Gegner.
  - ⚠ **Offene Entwurfsfrage, nicht Korrektheitsfrage:** ohne Gate gibt es 34 % mehr Pakte und 28 % mehr
    Dreierblöcke bei gleichem Ausgang. Wer viele kurze Bündnisse für das lebendigere Spiel hält, hat
    dafür jetzt Zahlen. Das sollte entschieden werden, nicht nebenbei passieren.
  - ⚠ **Messfalle festgehalten:** ein erster Handlauf setzte `--dominance=60` statt
    `--victory=dom60 --allied-victory=1` und denselben Seed für alle Rotationen — 0 geteilte Siege, 607
    Zeitabläufe, ein anderes Spiel. **Vergleichsläufe nur über `run_heuristic_diplomacy_ab.py`.**

- **#157 ✅ Der Ertrag des Haltens steht jetzt auf beiden Seiten** (AL-81, Prüfschritt `alli`).
  Nutzerfrage nach #148: sind Eingang und **Halten** auch abgeglichen? Waren sie nicht — #148 hatte die
  Kündigungsgründe abgeglichen, die Haltegründe nicht. Zwei Lücken in entgegengesetzte Richtungen:

  - **Die Heuristik hatte einen Haltegrund, den der LLM nicht kannte:** `_terminate_reason` kehrt seit
    #132 mit „bleiben" zurück, solange die Blockuhr läuft und der Anteil trägt. Im Prompt gab es dazu
    nichts — nur die Endspielzeile aus #133, und die feuert erst, wenn **alle Lebenden** im Block sind.
  - **Am Eingang war die Rahmung einseitig andersherum:** an der Option stand der Preis des Teilens, der
    Ertrag nur im allgemeinen Regelblock (also Tapete nach #120s eigenem Maßstab). #128 hatte das für den
    **Blockbeitritt** geschlossen; ein einfaches Paar bekam `""` mit dem Kommentar „nothing extra to
    weigh" — dabei ist es der häufigste Zug im Spiel.

  ✅ Gebaut: (a) die Halte-Zeile im **Einsatz**-Anhang (nicht im Block `PRESSURE TO BREAK` — ein
  Haltegrund unter „Druck zu brechen" wäre sinnwidrig), **begrenzt auf die laufende Uhr**; (b) dieselbe
  Rechnung als `PAIRING`-Marke am einfachen Paar.

  | Häufigkeit (800 Spiele) | |
  |---|---|
  | Paktrunden mit **laufender Uhr** | **55,6 %** (7 460 von 13 424) |
  | Paare, die beim Abschluss schon **≥ 60 %** halten | **31,9 %** |
  | Paare bei 45–60 % (in Reichweite) | 44,1 % |

  - ⚠ **Die Begrenzung ist das, was es von Tapete unterscheidet.** Gegenprobe ohne sie: „this pact has
    stood **8 of the 5** turns it must". Drei Gegenproben belegt (jede Hälfte stumm, Grenze entfernt).
  - ⚠ **Nebenbefund:** `bloc_join_tag` zählte eigene Systeme über `owner_id`, das `owned_systems` nicht
    führen muss — wo es fehlte, fiel das eigene Reich aus der Rechnung und der genannte Anteil war zu
    klein. Beide Marken rechnen jetzt über **einen** Helfer, sonst nennt dasselbe Brett am Eingang eine
    andere Zahl als beim Halten.
  - ⚠ **Meine erste Fassung der Fixtures war falsch, nicht der Code:** ohne `victory_condition` ist
    `_victory_share()` 0 und beide Zeilen schweigen zu Recht. Daraus ist eine zusätzliche Kontrolle
    geworden (Eroberungsspiel → beide still).
  - ⚠ **Zahlen aus Heuristik-Spielen und mit ECHTEN Systemzahlen** gerechnet, der Prompt dagegen
    nebelehrlich. Belegt ist die Größe des Anlasses, nicht die Wirkung; der Verhaltens-A/B am LLM bleibt
    offen wie bei #148.

- **#148 ✅ LLM-Zweig abgeglichen — und der Anlass ist gemessen** (AL-80, Prüfschritte `situ` + `alli`).
  Der Heuristik-Teil war mit #151 schon erledigt (der Eingang fragt dort die echte Kündigungsregel).
  Offen war der LLM-Zweig, in zwei Hälften:

  - ✅ **Eingang:** die Partner-Option trägt jetzt `TRAP-outgrown` neben `TRAP-no-room`. Schwelle ist
    `ALLY_LEAD_BAR_ECONOMY` (1,6) — die **toleranteste** der drei Personas, weil ein Urteil filtert
    (§7.13) und nur verwerfen darf, was jeder Charakter verwerfen würde. Die Wahl unter dem Rest bleibt
    beim Modell.
  - ✅ **Ausgang:** was beim Abschluss schon galt, wird **einmal** gesagt („you signed with a partner
    already larger than you", „p2 was already weaker … when you signed") und ab der nächsten Runde nicht
    mehr.
  - ⚠ **Das ist kein Rückfall hinter #123.** Dessen Ereignisform war richtig gegen Tapete — hatte aber
    als Kehrseite Sätze, die **nie** dastehen: Grund 1 verlangt einen Übertritt über 1,25×, Grund 2 ein
    Auftauchen der Alternative. Ein Partner, der beim Unterschreiben schon 3× so groß war, erzeugt
    weder das eine noch das andere. **Der Pakt selbst ist das Ereignis.**
  - ⚠ **Ein bestehender Test verlangte genau das falsche Verhalten** („keine Vorgeschichte → schweigen").
    Er ist umgeschrieben, nicht gelöscht: er prüft jetzt beides — einmal sagen UND ab der Folgerunde
    schweigen. Beide Gegenproben belegt (Urteil entfernt → `situ` scheitert; Signatur-Zeilen stummgelegt
    → `alli` scheitert).

  **Wie oft der Fall überhaupt eintritt** (`docs/sim-runs/entry-gate-ablation-156/LLM-148.md`, 3412
  Paktseiten aus 800 Spielen):

  | Lage beim Abschluss | Anteil |
  |---|---|
  | Partner ≥ 1,25× → neue Zeile | **38,5 %** |
  | davon ≥ 1,6× → `TRAP-outgrown` | 21,9 % |
  | schwächerer freier Dritter → zweite Zeile | 35,1 % |

  - **Mehr als ein Drittel aller Pakte** betrifft es; dort sagte der Prompt bisher **nie** etwas.
  - ⚠ **Nicht am LLM gemessen, und das steht so da:** ein Kurzlauf brachte in vier Minuten 8
    Partner-Optionen und keinen Pakt — zu wenig für irgendeine Aussage. Die Zahlen oben stammen aus
    Heuristik-Spielen und belegen die **Größe des Anlasses**, nicht die Wirkung. Der Verhaltens-A/B
    kostet Stunden Single-Slot-GPU und bleibt offen — ebenso, ob 1,6 oder 1,25 die bessere Filterlinie
    ist (mit 1,25 stünde das Urteil an 38,5 % statt 21,9 % der Optionen).

- **#146 ✅ GEMESSEN: Heuristik-Diplomatie, 1600 Spiele** (`docs/sim-runs/hdip-ab-143`, 25 min).
  Gepaartes A/B auf `--heuristic-diplomacy`, vier zyklische Rotationen, 800 Spiele je Arm. **Erste
  Messung dieser Sitzung, bei der Siegraten überhaupt eine Größe sind.**

  | Punkte nach 3/1/0 je Spiel | mit Diplo | ohne | |
  |---|---|---|---|
  | **FORTRESS** | **0,201** | **0,083** | **+144 %** |
  | ECONOMY | 0,166 | 0,139 | +20 % |
  | BALANCED | 0,326 | 0,330 | **−1 %** |
  | RUSH *(Kontrolle)* | 0,086 | 0,113 | −23 % |

  - ⚠ **Der erste Blick täuschte, und ich hätte ihn fast berichtet:** zählt man geteilte Siege für jeden
    Beteiligten, gewinnen alle drei diplomatiefähigen Taktiken +6 bis +11 pp bei p<0,001. Das ist
    großenteils ein **Zähleffekt** — geteilte Siege gibt es nur in einem Arm und sie erzeugen zwei bis drei
    Gutschriften. Sauber getrennt **fallen** die Alleinsiege (BALANCED −3,4 pp, p=0,013).
  - **Diplomatie schafft keine Siege, sie ändert ihre FORM** — aus Alleinsiegen werden geteilte.
  - **Und die Wertung tut genau, wofür sie gebaut wurde:** die schwächste Taktik verdreifacht sich fast,
    die stärkste steht **exakt neutral** (27 Alleinsiege à 3 gegen 78 Beteiligungen à 1 = 81 gegen 78).
    Der Abstand stärkste/schwächste schrumpft von **4,0- auf 1,6-fach**. Das ist FUT-49 §2 gemessen:
    dasselbe Ergebnis ist für verschiedene Spieler verschieden viel wert.
  - **RUSH als interne Kontrolle verhält sich richtig:** eigene Siege unverändert (p=0,201), Punkte fallen
    trotzdem — **weil die anderen eine Ökonomie betreten, an der es nicht teilnehmen kann.**
  - Spiele enden häufiger und schneller (554 statt 623 Zeitabläufe, 70,7 statt 76,5 Runden), es wird
    weniger vernichtet (719 statt 823 Eliminierungen).
  - ⚠ **821 Kündigungen auf 942 Pakte** — hoher Umschlag. Ob lebendige Diplomatie oder eine Oszillation
    wie in #45, entscheiden diese Zahlen nicht. **Nächster Blick.**
  - ⚠ Misst die **Heuristik**, nicht Menschen und nicht die LLM-KI; und das Regelwerk als Ganzes, nicht
    einzelne Regeln.

- **#145 ✅ Der bezahlte geteilte Sieg ist GEMESSEN — Risiko aus, Entscheidung da**
  (`docs/sim-runs/hold132-priced-win`, 5 Seeds × 2 Arme, 11,8 h, **0 Fallbacks**).

  | | vorher | jetzt |
  |---|---|---|
  | geteilte Siege (blocs) | 4/5 | **4/5** |
  | Zeitabläufe (blocs) | 1 | **0** |
  | Ø Runden (blocs) | 32,6 | **41,6** |
  | **Kündigungen (blocs)** | 5 | **15** |

  - **Das benannte Hauptrisiko blieb aus:** `SHARED_WIN_MIN_HOLD_TURNS = 5` verhindert geteilte Siege
    nicht, es verteuert sie. Gleich viele Siege, ein Zeitablauf weniger, neun Runden länger.
  - **Die Kündigungen haben sich verdreifacht** — das ist der Kern von #132: aus einem verbotenen Zug
    wurde einer mit Preis, und er wird getroffen. Dazu erstmals ein **Solo-Sieg im blocs-Arm** (s45, T56).
  - **79 von 699** Diplomatie-Begründungen (11 %) nennen die Frist, und zwar als Kostenposten:
    *„No reason to break yet (breaking costs 5 turns notice…)"*.
  - ⚠ **Vier Änderungen liefen zugleich** (#131/#132/#133/#135). Welche davon wirkt, sagt der Lauf nicht.
  - ⚠ Fünf Spiele je Arm, Arme nicht gepaart. Richtung, nicht Größe.

- **#142 ✅ JEDE Druckursache ist jetzt persona-individuell — und zwei Zählfehler kamen dabei ans Licht**
  (Prüfschritt `hdip`). Vorher waren nur Fronten und Größenverhältnis gestuft; „kein Wachstumsraum" wirkte
  für **alle drei gleich**, „unter dem Schnitt" für zwei von dreien gleich, und der Groll-Faktor einheitlich.

  | Ursache | FORTRESS | BALANCED | ECONOMY |
  |---|---|---|---|
  | Fronten | ≥ 1 | ≥ 2 | nie |
  | Wachstumsraum | — | = 0 | **≤ 1** (vorausschauend) |
  | unter dem Schnitt | — | < 1,0 | < 1,0 |
  | Verbündeter zieht davon | — | 1,25× | 1,6× |
  | Vorgeschichte senkt die Schwelle | — | **×0,8** | **×0,92** |
  | eingemauert | — | ✅ | ✅ (neu) |
  | schwächerer Rivale | — | ✅ | — (Opportunismus) |

  - ⚠ **ECONOMY kam vorher gar nicht bis „eingemauert"** — es sprang vorher zu den Beschwerden zurück.
    Ausgerechnet der Grund, der ganz von WACHSTUM handelt, erreichte die Persona nicht, deren Zweck
    Wachstum ist.
  - ⚠ **Zählfehler 1: `free_near` zählte PAARE, keine Sterne.** Je eigenem System wurde hochgezählt, bei
    drei eigenen Systemen und einem freien Stern stand dort 3. Für den bisherigen Test `== 0` folgenlos —
    für eine Schwelle wie `≤ 1` falsch. Jetzt distinkte Systeme.
  - ⚠ **Zählfehler 2: FORTRESS hatte tote Zweige.** Mein erster Entwurf gab ihm auch Wachstumsraum- und
    Dominanzklauseln; der Test zeigte, dass sie **nie etwas entscheiden können** — mit einer Front will es
    ohnehin, ohne Front lehnt `border.is_empty()` ohnehin ab. Entfernt und im Test ausdrücklich
    festgehalten, damit die fehlende Staffelung nicht als Versäumnis gelesen wird.
  - ⚠ **Und eine vakuume Zusicherung, wieder von der Gegenprobe entlarvt:** die Staffelung des Grolls prüfte
    ich auf einem Brett bei 1,17× — das liegt unter BEIDEN Schwellen, also änderte ein einheitlicher Faktor
    nichts. Jetzt bei 1,40×, genau zwischen 1,28 und 1,47.
  - **Gegengeprüft in drei Richtungen**, alle lassen den Test fallen: Wachstumsraum wieder einheitlich,
    Groll wieder einheitlich, `free_near` wieder als Paare.
  - **Offen bleibt** `--heuristic-diplomacy=1`: alles hier ist durch Tests belegt, **nicht durch Spiele**.

- **#141 ✅ Persona erreicht jetzt auch WOLLEN und PARTNERWAHL** (Prüfschritt `hdip`).
  Vorher wirkte sie nur beim Kündigen: eine Festung, ein Händler und ein Opportunist wollten unter
  identischen Bedingungen ein Bündnis und wählten denselben Partner — `tactic` stand in der Signatur von
  `_choose_alliance_partner` und wurde **kein einziges Mal gelesen**.
  - **Wollen:** FORTRESS schon bei **einer** bedrängten Grenze (Absicherung ist sein Zweck), BALANCED beim
    Zweifrontenproblem, ECONOMY erst wenn das Wachstum steht oder es zurückfällt.
  - **Partnerwahl:** FORTRESS nimmt den **stärksten** Nachbarn (ein mächtiger Verbündeter ist der bessere
    Schild), BALANCED und ECONOMY die **breiteste Grenze**, bei Gleichstand den Schwächeren.
  - **Warum überhaupt:** auf der LLM-Seite halten wir die Zahlen für alle Personas gleich, **weil** das
    Modell sie deutet (§7.13). Die Heuristik hat keinen Deuter — dort lebt die Persona in den Schwellen
    oder gar nicht.
  - ⚠ **Mein Vorschlag „Angriff als Kündigungsgrund" war falsch, und die Prüfung hat es gezeigt:**
    **AL-21 verbietet Angriffe zwischen Verbündeten**, `attacker_history` kann also nur Angriffe von VOR
    dem Pakt enthalten. Daraus eine Kündigung abzuleiten hieße, jeden Pakt mit einem ehemaligen Gegner
    sofort zu brechen — und genau mit dem lohnt sich ein Pakt am meisten. Umgesetzt ist er deshalb als
    **Maßstab**: eine Vorgeschichte senkt die Geduldsschwelle (×0,8).
  - ⚠ **Und der Test fand gleich den nächsten Fehler darin:** ohne Untergrenze drückte der Faktor die
    Schwelle bei BALANCED auf **genau 1,0** — dann gilt schon „nicht kleiner als ich" als Davonziehen.
    Jetzt bei 1,1 gedeckelt.
  - ⚠ **Gegengeprüft in drei Richtungen**, alle lassen den Test fallen: Persona im Wollen entfernt, Persona
    in der Partnerwahl entfernt, Vorgeschichte ohne Wirkung.
  - **Offen bleibt** der Schalter `--heuristic-diplomacy=1`: ohne ihn ist das alles durch Tests
    abgesichert, aber **nicht gemessen**.

- **#140 ✅ Der Server verwarf JEDES Angebot eines Menschen an eine KI — stumm, seit jeher.**
  In `_handle_alliance_negotiate` stand vor jeder Regelprüfung:
  `if _game.players[target_id].is_ai or ...: return`.
  - **Die Engine unterstützt den Pfad:** eine KI beantwortet eingehende Angebote in
    `_compute_diplomacy_actions` Phase B über `_evaluate_incoming_offer` — genau das, was das
    MP-Diplomatie-Szenario zu prüfen behauptet.
  - ⚠ **Das Szenario war grün aus dem falschen Grund.** Die Nachricht des Menschen wurde verworfen; das
    Bündnis entstand nur, weil die **KI in die Gegenrichtung** vorschlug und der Mensch annahm. Von außen
    sieht eine Verhandlung von beiden Enden gleich aus, der Testclient kann es nicht unterscheiden.
    Beleg nach dem Entfernen: Bündnis aktiv in **Runde 2** statt in 6–8.
  - **Gefunden nur, weil #137 die Partnerwahl änderte:** die KI wählte plötzlich einen anderen Partner,
    das Szenario brach zusammen — und **keine Regel hatte etwas abgelehnt** (`negotiation_blocked`: null).
    Genau diese Lücke zwischen „bricht zusammen" und „nichts wurde abgelehnt" hat mich hierher geführt.
    Ohne #138 (Ablehnungsgründe) hätte ich weiter im Nebel gestochert.
  - ✅ **Damit sind beide geparkten Stücke aus #137 entparkt und grün:** das WOLLEN aus der Frontlage und
    die ANNAHME nach echter Aggression statt bloßer Sichtbarkeit.
  - ⚠ **Lehre, teuer bezahlt:** ein Test, der eine Richtung behauptet, muss die Richtung auch prüfen.
    Dieser hier hätte scheitern müssen, sobald der Mensch nicht mehr der Vorschlagende ist — er tat es nie,
    weil er nur auf „Bündnis aktiv" schaute.

- **#139 ✅ GESCHLOSSEN** (AL-91, `docs/sim-runs/refusal-cost-139`, Prüfschritte `cool` + `situ`). Die
  beiden Reste sind gebaut:
  - **(a) Ein Nein kostet den Fragenden etwas.** `ALLIANCE_REJECT_COOLDOWN_TURNS = 5`, einseitig gegen den
    Fragenden, und nur wenn der Abbrechende nicht selbst der Anbietende war — die eigene Offerte
    zurückzuziehen lehnt niemanden ab. **Gemessen:** Verhandlungen 9022 → **8216 (−9 %)**, Abbrüche
    4276 → **3327 (−22 %)**, Erfolgsquote je Versuch 14,7 % → **15,8 %**; Pakte, geteilte Siege,
    Zeitabläufe, Blöcke und Kontrollarm stehen still. Rund 800 vergebliche Verhandlungen weniger, ohne
    dass weniger erreicht wird.
  - **(b) Die Ablehnung ist am Kandidaten sichtbar** (`said-no-t14`), aus `ai_state.refused_by` — bewusst
    dort und nicht im Beziehungs-Ledger, das in Spielstand und MP-Schnappschuss wandert.
    ⚠ **Befristet, und das ist keine Kosmetik:** `refused_by` vergisst nie, ohne Fenster stünde die Marke
    im Spätspiel an *jedem* Kandidaten — die Tapete aus #120/#123. `ALLY_REFUSAL_MEMORY_TURNS = 15` ist
    länger als die Sperrfrist (sonst wäre sie nie sichtbar) und läuft ab; beide Grenzen sind zugesichert.
  - Die anderen beiden Punkte waren schon vorher erledigt (#144 und #154, siehe unten).
  Ursprünglich: **Was geschieht mit einem ABGELEHNTEN Angebot? — vier Fragen, ein Kern.**
  Der Nutzer hat sie als eine gestellt, und das ist richtig: Ablehnen, Festsetzen durch Dauerangebote,
  Gruppeneintritt mit einem Neinsager, Verfall — es ist überall die Frage, **wann ein Angebot vom Tisch
  kommt**. Bestand aufgenommen 2026-08-04, bevor entschieden wird:

  > ⚠ **KORREKTUR (2026-08-10): die Überschrift „GEMESSENER HEBEL" und die Zahlen darunter waren falsch
  > gedeutet.** Es hieß hier, 83 % der Verhandlungen liefen ab statt abgelehnt zu werden, ein „Nein" sei
  > keine Handlung. Der `cancel` existierte immer; der Simulator zeigte der Heuristik nur nie ein
  > eingehendes Angebot (**#155**). Stand heute (`docs/sim-runs/lead-basis-160`, Arm „beides"): frische
  > Paare **4276 Abbrüche gegen 3093 Abläufe**, Blockbeitritte **362 Abbrüche gegen 4 Abläufe** — die
  > Ablehnung ist der Regelfall. Und Blockbeitritte kommen zu 23,6 % zustande statt zu 0 %.
  > Damit ist dieser Eintrag wieder das Regeldetail, als das er begonnen hat.

  1. ✅ **Ablehnen wirkt sofort und ganzheitlich.** `cancel` ruft `_hotseat_drop_group()` — die gesamte
     Aufnahmegruppe fällt, nicht nur das eine Paar. Für den Gruppeneintritt ist die Frage damit
     beantwortet: **ein Nein beendet den Vorgang für alle**, sofort.
  2. ✅ **Erledigt (#144).** Ein wiederholter Vorschlag setzt `approved_by` nur noch zurück, wenn sich die
     Konditionen wirklich geändert haben (`AllianceRules.same_terms`); der Code nennt #139 als den
     Belästigungsweg, den er schließt. Ursprünglicher Befund: ⚠ **Ein WIEDERHOLTER Vorschlag setzt `approved_by` zurück** (`_open_negotiation_group`: ein
     bestehendes Paar wird als UPDATE behandelt, `ex["approved_by"] = []`). Damit kann ein Spieler durch
     Vorschlagen in jeder Runde die Zustimmung des Partners **immer wieder löschen** — das Angebot lässt
     sich nie abschließen. Das ist genau das „beliebig festsetzen", und es ist heute möglich.
  3. ⚠ **Es gibt KEINE Sperrfrist nach einer Ablehnung.** `alliance_cooldowns` wird nur nach einer
     KÜNDIGUNG gesetzt (AL-63, und nur im Heuristik-Pfad). Wer abgelehnt wird, darf in der nächsten Runde
     erneut fragen — beliebig oft. Die einzige Bremse ist `bloc_busy` (eine Aufnahme je Block).
  4. ✅ **Erledigt (#154).** `main._hotseat_process_alliance_expirations()` läuft im Rundenwechsel
     (`main.gd:5529`) und im Simulator (`simulation_runner.gd:274`), protokolliert `negotiation_expired`
     und ist über `run_checks.sh nledger` bewacht. Ursprünglicher Befund: ⚠ **Der Verfall existiert nur im MEHRSPIELER.** `ALLIANCE_NEGOTIATION_TURNS = 10` wird in
     `game_session._process_alliance_expirations()` ausgewertet; in `main.gd` gibt es **keine**
     Verfallsprüfung für Verhandlungen (die dortige `expires_turn`-Prüfung bei 14003 gilt den ANTRÄGEN).
     In Einzelspieler und Hotseat liegt ein Angebot also **für immer** auf dem Tisch.
     ⚠ Dieselbe Form wie #45/#105/#114: eine Regel, die in einem Pfad existiert und im anderen fehlt.

  **Was davon noch zu entscheiden ist (Stand 2026-08-10, nur noch zwei Punkte):**
  - Soll eine Ablehnung eine **Sperrfrist** gegen denselben Antragsteller setzen (analog
    `ALLIANCE_COOLDOWN_TURNS`)? `alliance_cooldowns` wird bis heute nur nach einer **Kündigung** gesetzt,
    nicht nach einem `cancel` — wer abgelehnt wird, darf in der nächsten Runde erneut fragen, beliebig
    oft. Einzige Bremse ist `bloc_busy`. ⚠ Jetzt, wo die Ablehnung der Regelfall ist (4276 gegen 3093),
    ist das kein Randfall mehr, sondern der häufigste Vorgang im Diplomatiepfad.
  - Ein abgelehntes Angebot sollte im Prompt **als abgelehnt sichtbar** sein — heute erfährt das Modell
    nur, dass die Option wieder dasteht, nicht dass sie schon einmal verneint wurde. Gehört zur selben
    Familie wie die zwei offenen Kohärenzlücken (`fenced_me_in` und `allied_with_my_attacker` haben am
    LLM-Ausgang kein Gegenstück).

- **#138 ✅ Eine abgelehnte Verhandlung sagt jetzt, WORAN sie scheitert** (Prüfschritt `bloc`).
  `negotiate_block_reason()` liefert ein Token statt eines stummen `false`: `same_bloc`, `merger_barred`,
  `pairwise_only`, `bloc_under_notice`, `total_bloc_without_shared_win`, `bloc_busy`, `not_a_pair`.
  `may_negotiate()` ist nur noch ihr Wrapper — **ein Rumpf, damit beide nie auseinanderlaufen**.
  - **Warum:** genau diese Stummheit war #45 — 97 % von 534 Vorschlägen starben an einem `return`, während
    die Optionsliste sie weiter anbot. Und sie ist der Grund, warum die #137-Untersuchung feststeckt: eine
    KI, die gegen eine Wand vorschlägt, sieht aus wie eine, die nie vorschlägt.
  - **Der Server protokollierte bisher GAR NICHT**, wenn er ein `alliance_negotiate` ablehnte; `main.gd`
    protokollierte ohne Grund. Beide Pfade schreiben ihn jetzt, ebenso `bloc_busy` (Stufe 3′b), das als
    zweite, ebenfalls stumme Sperre danebenstand.
  - **Reihenfolge korrigiert:** zwei Mitglieder desselben Blocks sind beide gebunden, also meldete die
    Fusionsregel zuerst — wahr, aber nutzlos. Der **genauere** Grund gewinnt.
  - ⚠ **Gegengeprüft**: alle Gründe zu einem Token verschmelzen lässt den Test fallen, ebenso ein Wrapper,
    der von den Gründen abweicht. Dazu die Kontrolle, dass ein **erlaubter** Pakt `""` liefert — sonst
    bestünde jede Prüfung auch gegen eine Funktion, die alles ablehnt.
  - **Erster Ertrag, noch bevor ein Log gelesen war:** mit wieder eingeschalteter Annahme-Änderung zeigte
    der Testclient `human approved negotiation neg_1 (partner p1)` — das Angebot an FORTRESS war zur
    **Aufnahme in dessen Block** geworden, und die verlangt die Zustimmung JEDES Mitglieds. Ein Mitglied
    mit einer Beschwerde legt die ganze Gruppe still. Damit ist die Prämisse des Szenarios („der Mensch
    bietet FORTRESS an, FORTRESS nimmt an") nicht mehr wohlgestellt, sobald FORTRESS in einem Block sitzt.
  - ⚠ **Trotzdem nicht gelöst:** die Füll-KIs auf RUSH zu setzen (diplomatieunfähig, FORTRESS bleibt also
    frei) ließ die Verhandlung *ganz* verschwinden statt sie durchzulassen. Die Ursache bleibt **offen**;
    die Annahme-Änderung aus #137 bleibt geparkt. **Nächster Schritt ist jetzt aber billig:** das
    Serverspielprotokoll trägt den Grund, es muss nur noch aus dem temporären Verzeichnis von
    `run_mp_test.sh` gesichert werden.

- **#137 ✅ Die Bündnis-Erfahrung im HEURISTIK-Zweig** (Prüfschritt `hdip`). **Vollständig, seit #140.**
  Die Analysen lagen im Prompt-Builder und wurden dort zu **Text**; die Heuristik entschied derweil aus
  „habe ich keinen Pakt UND kenne einen Feind“ — ab dem ersten Scout dauerhaft wahr, also gar keine
  Entscheidung. `front_situation()` liegt jetzt in `AllianceRules`: **der Prompt formatiert sie, die
  Heuristik schwellt sie ab.** Geteilte Quelle ist die einzige Reparatur, die gegen den häufigsten Fehler
  dieses Projekts hält — eine Regel in einem Pfad, im anderen fehlend (#45, #105, #114).
  - ✅ **Partnerwahl**: läuft durch `AllianceRules.may_negotiate` und räumt damit eine ganze Klasse ab
    (Vorschläge an Blockgenossen über eine Kette, Fusionen seit #131, gesperrte Bretter seit #135). Und
    sie bewertet, **wie viele meiner Systeme die Grenze dieses Nachbarn bindet** — das freigewordene
    Aufmerksamkeitsargument. Vorher: meiste gemeinsame Feinde, bei Gleichstand der STÄRKSTE, also nahezu
    das Gegenteil von FUT-49 §7.
  - ✅ **Kündigen, wenn der Pakt nur hindert**: Verbündeter davongezogen (in SYSTEMEN, nicht in Flotte),
    eingemauert, schwächerer Rivale frei. **Persona-gegatet** — FORTRESS bleibt loyal (AL-69). Dieses Gate
    fehlte in der ersten Fassung; gefangen hat es der **MP-Test**, nicht der Unit-Test, der nur BALANCED
    fuhr.
  - ✅ **Haltedauer als Grund zu BLEIBEN**: ein Block über der Schwelle und innerhalb der Frist wird nicht
    gebrochen. Sonst zerstört die Heuristik einen Sieg, den sie sonst nicht kommen sieht.
  - ✅ **Verklemmung behoben**: wer vorschlägt, stimmte seinem eigenen Antrag nie zu („ich warte auf die
    Antwort“) — auch dann nicht, wenn der Partner längst zugestimmt hatte. Latent, solange die Heuristik
    praktisch nie vorschlug.
  - ✅ **Das WOLLEN** entscheidet aus der Frontlage (zwei Fronten / kein Raum mehr / unter dem Schnitt).
    War geparkt, weil es das MP-Szenario brach; **#140 fand die wahre Ursache** und es läuft.
  - ✅ **Die ANNAHME** liest echte Aggression (`attacker_history`) statt bloßer Sichtbarkeit. Vorher
    lehnte eine KI jedes Angebot eines **gescouteten** Spielers ab — also jedes Nachbarn, des einzigen
    Partners, der etwas bringt. Ebenfalls durch #140 entsperrt.
  - **Was die Bisektion BELEGT** (nicht vermutet): mit der Annahme-Änderung verbünden sich die drei KIs
    untereinander, und danach wird das `alliance_negotiate` des Menschen **vom Server abgelehnt, bevor
    FORTRESS es überhaupt sieht** — im Zustand des Menschen erscheint keine einzige Verhandlung. Weder
    geteilter Sieg an (gegen AL-75) noch das Bestätigen ALLER Verhandlungen der Aufnahmegruppe ließ sie
    erscheinen. **Die Ursache bleibt offen.**
  - ℹ **Das Parken hat sich gelohnt:** statt einen roten Schritt zu akzeptieren (#94) blieb der Lauf
    grün, bis die Ursache gefunden war — und sie lag gar nicht in diesem Code, sondern in #140.
  - ⚠ **Und ungemessen:** `simulation_runner` wendet `diplomacy_actions` weiter nur im LLM-Zweig an
    („so heuristic-only sim baselines stay diplomacy-free“). Für eine Wirkungsaussage fehlt ein Schalter
    `--heuristic-diplomacy=1`.

- **#136 ⚠ DER KONTROLLARM WIDERLEGT MEINE ZUSCHREIBUNG AUS #129** — der Ertragssatz wirkt, aber
  woanders. `docs/sim-runs/ablate128-join-return`: 5 Seeds, `WRS_ABLATE=join_return`, 6,8 h, 0 Fallbacks,
  Ablation im Prompt belegt (1392 Beitrittsschilder, **0** mit Ertragssatz).

  | | mit | ohne |
  |---|---|---|
  | Aufnahmen je Spiel | **1,20** | **1,00** |
  | Spiele mit Block ≥ 3 | 5/5 | 5/5 |
  | **geteilte Siege** | **4/5** | **2/5** |
  | Ø Spiellänge | 32,6 | 48,8 |

  - **Nicht die Bildung, die UMSETZUNG.** Blöcke entstehen ohne den Satz genauso. Mit ihm werden sie in
    Siege umgesetzt; ohne ihn bleiben sie ein Arrangement und die Partie läuft aus — dreimal in die
    vollen 60 Runden, obwohl ein Dreier- oder Viererblock steht.
  - ⚠ **Und mein Maß war irreführend.** „Aufnahmen je offener Runde" zeigt auch hier 14 % gegen 4 % —
    aber der Zähler ist fast gleich (6 gegen 5), der **Nenner** dreifach (44 gegen 142), weil die Spiele
    ohne den Satz länger laufen. **Die Quote darf nicht allein stehen, wenn die Spiellänge selbst zur
    Messgröße gehört.** Gilt rückwirkend für die 2-%-gegen-14-%-Zahl in #129.
  - ⚠ **Nicht belastbar:** 4/5 gegen 2/5 ist einseitig **p = 0,262**. Richtung, keine Größe; für eine
    Aussage bräuchte es etwa das Dreifache an Seeds.
  - **#128 bleibt**, mit anderer Begründung: keine Aufnahmehilfe, sondern eine **Zielanzeige** — der Satz
    macht sichtbar, dass ein bestehender Block gewinnen KANN. LM-98s „Warum" ist entsprechend korrigiert,
    ebenso der Nachtrag in `blocs5-al72/ANALYSIS.md`.

- **#135 ✅ Ohne geteilten Sieg bleibt der Gesamtblock verboten** (AL-75, Prüfschritt `bloc`).
  - ⚠ **Regression aus #132, vom Nutzer gefunden:** ich hatte `_dissolve_total_bloc()` ersatzlos
    gelöscht. Damit konnte eine Partie mit ausgeschaltetem geteilten Sieg **dauerhaft feststecken** —
    der geteilte Zweig der Siegprüfung ist auf `allied` gegated, also gewinnt niemand, und AL-21
    verbietet Verbündeten den Angriff aufeinander. Das Spiel wäre bis zum Rundenlimit gelaufen.
  - **Zwei Hälften, beide nötig:** die **Bildung** ist gesperrt (die alte AL-01b-Kappe, jetzt an
    `allied_victory` gebunden und wie `blocs` durchgereicht), und was durch **Eliminierung** entsteht,
    löst sich sofort auf. Das Sperren allein genügt nicht — der letzte Außenstehende fällt, ohne dass
    jemand etwas tut.
  - **Warum nicht wie bei eingeschaltetem geteilten Sieg:** dort ist der Gesamtblock ein **Ergebnis**
    (1 Punkt je Mitglied), hier eine **Sackgasse** (nie ein Punkt). Es gibt nichts zu entscheiden;
    „willst du drinbleiben?" hieße dort „willst du, dass niemand gewinnt?".
  - ⚠ **Gegengeprüft in vier Richtungen**, alle lassen den Test fallen: Sperre wirkungslos; Sperre greift
    immer (auch mit geteiltem Sieg); Auflösung wieder bedingungslos; Auflösung fehlt ganz — die letzte
    ist genau die Regression, die ich gebaut hatte.
  - Nebenbei: die Prompt-Test-Vorlage setzte `allied_victory` nicht und lief damit still im
    Sperr-Modus. Jetzt ausdrücklich auf `true`, passend zum FULL-Ruleset.

- **#132/#133/#134 ✅ Der geteilte Sieg wird BEZAHLT, nicht verboten** (AL-74, UI-44; Prüfschritte
  `bloc` und `tbloc`). Ersetzt die AL-01b-Kappe.
  - **Haltedauer** `SHARED_WIN_MIN_HOLD_TURNS = 5`, am **jüngsten** aktiven Pakt gemessen — wer jemanden
    aufnimmt, fängt von vorn an. Gegen das Archiv gewählt, nicht nach Gefühl: über 16 geteilte Siege
    stand der Block im **Median 25 Runden**, nur 3 unter 5.
  - **Bestätigungsrunde** `TOTAL_BLOC_CONFIRM_TURNS = 1`, sobald der Block alle Überlebenden hält.
    Niemand hat diesen Moment gewählt — er kommt, weil ein Dritter gefallen ist.
  - **Cliquenpflicht**: jedes Paar im Block muss `active` sein.
  - ⚠ **AUSTRITT IST PERSÖNLICH** (Nutzerkorrektur): wer geht, nimmt sich selbst aus dem Sieg und lässt
    den anderen freie Bahn. **Ich hatte es zweimal falsch:** erst „Kündigen ist ein Veto" behauptet (gilt
    nur für Zweierblöcke), dann eine Regel gebaut, die es zu einem echten Veto macht. Die Engine tat
    ohnehin das Richtige — `_hotseat_alliance_terminate` kündigt blockweit, der Austretende fällt aus dem
    aktiven Graphen, die übrigen behalten ihre Clique. Falsch war mein TEST, der einen Zustand nachbaute,
    den das Spiel nicht erzeugen kann.
  - **Prompt (#133)**: Haltedauer und der persönliche Austritt stehen im Regelabsatz UND in der
    Endspiel-Druckzeile. Ohne das plant das Modell auf einen Sieg, den es nicht mehr gibt — #114.
  - **Dialog (#134)**: einmalig, für Menschen, mit „Drinbleiben" als Vermutung. Unterdrückt, wenn der
    Spieler schon kündigt.
  - ⚠ **Zwei vakuume Zusicherungen, beide von Gegenproben entlarvt, die NICHTS meldeten:** die
    Cliquenregel (im Zweierblock blockiert schon `bloc_age`) und das Dialog-Gate (im Zweierblock ist der
    Block nach eigener Kündigung gar nicht mehr vollständig). Beide Vorlagen auf ein **Trio** umgebaut,
    wo die geprüfte Regel die einzige ist, die greifen kann.
  - ⚠ **Und ein Eigentor:** `git checkout scripts/alliance_rules.gd`, um eine Gegenprobe zurückzudrehen —
    hat die uncommittete #132-Arbeit in der Datei gelöscht. Genau die Falle aus den eigenen Notizen. Von
    Hand wiederhergestellt; danach nur noch Dateikopien.
  - **Offen:** ein Messlauf. Die Haltedauer verschiebt, wann geteilte Siege fallen — 3 der 16
    archivierten Ausgänge lägen unter der Schwelle. **Vor einer Balance-Aussage neu messen.**

- **#131 ✅ Blöcke wachsen durch ANWERBUNG, nicht durch Fusion** (AL-73, Prüfschritt `bloc`).
  Eine Verhandlung ist nur legal, wenn **mindestens eine Seite ungebunden** ist. Ein Pakt in der Frist
  bindet weiter (AL-23a), Kündigen macht den Platz also nicht früher frei.
  - **Vorher gemessen, nicht vermutet:** in neun Partien des blocs-Arms **eine** Verschmelzung gegen
    **sechs** Einzelaufnahmen. Bei vier Spielern verbietet die Kappe sie ohnehin; bei fünf passt sie
    durch eine einzige Lücke (2+2), und die eine beobachtete erzeugte bei T14 einen geteilten Sieg von
    vier der fünf Spieler — formal unter der Kappe, faktisch der „lass uns alle gewinnen"-Knopf,
    gegen den AL-01b gebaut wurde.
  - **Der Aufwand ist multiplikativ:** Aufnahme in einen Block der Größe *k* = *k* Verhandlungen,
    Verschmelzung von *m* und *n* = *m·n*, alle gemeinsam abzuschließen.
  - ⚠ **Die Bedingung muss am ANTRAGSTELLER hängen**, nicht an „einer nach dem anderen": ein
    Blockmitglied, das anderswo beitritt, zieht seinen Block mit — das IST eine Fusion.
  - **Nichts wird unerreichbar:** ein Block kann sich auflösen, die Mitglieder treten einzeln bei. Das
    kostet Runden statt Optionen — in einem Spiel über Fristen und Verbindlichkeit der richtige Preis.
  - Protokoll **v11**: die Drahtform ändert sich nicht, aber ein alter Client böte einen Zug an, den der
    Server jetzt ablehnt.
  - ⚠ **Gegengeprüft in drei Richtungen**, alle lassen den Test fallen: Bedingung wirkungslos; Bedingung
    zu scharf (jeder Gebundene abgelehnt, also auch die Anwerbung); Frist zählt nicht mehr als gebunden.

- **#129 ✅ Die Aufnahme wird jetzt GENUTZT — und meine Begründung für fünf Spieler war falsch.**
  `docs/sim-runs/blocs5-al72`: 5 Seeds × 2 Arme, 5 Spieler, mit #128, 10,4 h, **0 Fallbacks**.

  | | Runden | Aufnahme legal | Aufnahmen | Quote |
  |---|---|---|---|---|
  | vier Spieler, ohne #128 | 194 | 46 (24 %) | 1 | **2 %** |
  | fünf Spieler, mit #128 | 163 | 44 (27 %) | 6 | **14 %** |

  - ⚠ **Ich hatte fünf Spieler vorgeschlagen, weil dort die Kappe nicht dazwischenfunkt — die Gelegenheit
    sollte der Engpass sein. Sie ist praktisch unverändert (24 % gegen 27 %).** Geändert hat sich der
    ZUGRIFF. ⚠ **Zahlen am 2026-08-04 korrigiert** (waren 4 %/30 %): gezählt waren Paktzeilen statt
    Vorgänge — eine Aufnahme erzeugt im Cliquen-Modell mehrere `formed`-Zeilen je Runde. Faktor bleibt. Nebenbei war meine erste Kennzahl („es gibt noch einen Freien") zu grob; nachgerechnet
    wurde mit der echten Regel samt AL-01b-Kappe.
  - Blöcke in **5 von 5** Spielen (vorher 1 von 4), Größe 3–4. **35 %** der `negotiate`/`approve`-Gründe
    zitieren Anteil oder Schwelle: *„aligns win condition with stronger partner"*, *„join the dominant
    bloc for a guaranteed shared win"*, *„secure shared win against lone p1"*.
  - **Armvergleich, jetzt aussagekräftig:** blocs **32,6** Runden gegen pairs 47,2; 4 von 5 geteilten
    Siegen gegen 3 von 5; zweimal gewinnt ein Trio gemeinsam bei **T14**. Beim Vorlauf war das Vorzeichen
    umgekehrt — was bestätigt, dass jene Differenz kein Blockbefund war.
  - ⚠ **NICHT getrennt: Spielerzahl und #128 haben sich gleichzeitig geändert.** Dass die Gelegenheit
    gleich blieb, schließt „mehr Platz" aus, aber fünf Spieler ändern auch die Lage. **Sauber wäre ein
    Arm mit unterdrücktem Ertragssatz** (`WRS_ABLATE`, wie #124 für die Druckzeile) — gleiches Brett,
    gleiche Spielerzahl. Bis dahin ist #128 die führende, nicht die belegte Erklärung.

- **#128 ✅ Der Beitritt sagt jetzt, was er BRINGT** (LM-98, Prüfschritt `alli`). Folgt direkt aus #127:
  eine Aufnahme war in 69 Runden legal und geschah einmal. Das Schild nannte durchweg nur den **Preis**
  (wie viele zustimmen müssen, dass ein geteilter Sieg jedem nur einen Punkt zahlt) und nie den Ertrag.
  - Neu, beides aus dem, was der Spieler sehen kann: **der kombinierte Anteil** des erweiterten Blocks an
    den sichtbaren Reichssternen **gegen die Siegschwelle** dieses Spiels, und **wer draußen bliebe** —
    bei vier Spielern steht dann genau einer allein gegen drei, und das ist der ganze Witz daran.
  - Neutrale zählen nicht in den Anteil; unter `conquest` wird **keine** Schwelle genannt, weil es keine
    gibt (dieselbe Disziplin wie LM-92 bei der OBJECTIVE-Zeile).
  - **Dieselbe Lücke wie #110, eine Ebene höher.** Dort war nicht klar, was ein Bündnis bringt; hier
    nicht, was seine Erweiterung bringt.
  - ⚠ **Gegengeprüft:** ohne den Ertragsteil fallen alle vier neuen Zusicherungen; die Conquest-Kontrolle
    verhindert, dass eine Schwelle genannt wird, wo die Regeln keine kennen.
  - **Offen: der Messlauf bei FÜNF Spielern** — dort bleibt die Verschmelzung zweier Paare unter der
    AL-01b-Kappe, die Gelegenheit ist also nicht mehr der Engpass, und der Ertragssatz kann zeigen, ob er
    den Zugriff ändert.

- **#127 ✅ beide Folgerungen abgearbeitet** (nachgeprüft 2026-08-10). Schritt 2 („sagen, was eine
  ERWEITERUNG bringt") ist **#128**; Schritt 1 („bei 5–6 Spielern messen") ist **#129**
  (`docs/sim-runs/blocs5-al72`, 5 Seeds × 2 Arme) — und der hat die Vermutung dieses Eintrags widerlegt:
  die Gelegenheit war nie der Engpass (24 % gegen 27 % legale Runden), der Zugriff war es. Blöcke in
  5 von 5 Spielen. Ursprünglich: **⚠ Blöcke entstehen bei vier Spielern kaum — ZWEI Ursachen, und meine erste Diagnose war halb falsch.**
  Gepaarter Lauf `docs/sim-runs/blocs-ab-al72` (4 Seeds × 2 Arme, slot-rotiert, 7,4 h): im Blocks-Arm
  entstand in **drei von vier** Spielen nie ein Block, sondern zwei getrennte Zweierbündnisse.
  - **Erste, zu starke Lesart (Nutzer-Einwand, zu Recht):** ich hatte geschlossen, ab dem zweiten
    disjunkten Paar sei das Modul „für den Rest der Partie tot“. **Falsch** — eine Kündigung öffnet das
    Feld wieder, und s45 zeigt genau das: T28 löst p0/p1 auf, sieben Runden offen, und bei T35 schließen
    dieselben beiden **wieder dasselbe Paar**. Die Kappe macht Blöcke nicht unmöglich, sie verlangt eine
    Kündigung samt Frist als Vorleistung.
  - **Nachgezählt**, in wie vielen Runden eine Aufnahme überhaupt legal war (ein Verbündeter + ein Freier):
    **69 von 194 Runden = 36 % offen**, 55 % durch die Kappe gesperrt, 10 % ganz ohne Pakt.
  - ⚠ **In diesen 69 offenen Runden: genau EINE Aufnahme.** Schärfster Fall s44 — 19 Runden offen, kein
    Block. **Das ist ein Prompt-Befund, kein Regelbefund.**
  - **Nicht bestätigt: „dom60 endet zu früh“** (zweite Vermutung des Nutzers). Zwei der vier Spiele liefen
    die vollen 60 Runden, s43 lief 46. Zeit war da, sie wurde nicht genutzt.
  - **Konsequenz, zwei trennbare Schritte:**
    1. **bei 5–6 Spielern messen** — dort bleibt die Verschmelzung zweier Paare unter der Kappe; ändert
       keine Regel und ist der billigste Schritt.
    2. **sagen, was eine ERWEITERUNG bringt.** Der Prompt nennt bisher nur die Bedingung („nur wenn jedes
       Mitglied zustimmt“) — den Preis, nicht den Ertrag: dass ein Dreierblock die kombinierte Schwelle
       schneller erreicht als jedes Paar und der Vierte allein gegen drei steht. **Dieselbe Lücke, die
       #110 für das Bündnis selbst geschlossen hat.**
  - ✅ **AL-01b bleibt unangetastet.** Der Vorschlag aus der ersten Fassung (Aufnahme erlauben, Gesamtblock
    sofort auflösen) ist zurückgezogen — die Kappe verhindert Blöcke nicht, sie verteuert sie, und
    `project_alliance_bloc_cap` steht.
  - ⚠ **Die aggregierten Zahlen bleiben KEIN Blockbefund**: Blocks-Arm 48,5 gegen 32,2 Runden, Haltedauer
    32,0 gegen 20,6 — aber drei der vier Spiele enthielten keinen Block. Immer verschieden war nur der
    Regeltext im Prompt.

- **#126 ✅ `blocs` als Ruleset-Schalter — endlich lässt sich FUT-49s eigene Frage prüfen** (AL-72,
  Prüfschritt `bloc`). Aus heißt **paarweise**: wer einen Partner hat, bekommt keinen zweiten, von keiner
  Seite; ein Pakt in der Frist belegt den Platz weiter (AL-23a). Alles andere bleibt gleich — Konditionen,
  Frist, geteilte Sicht, geteilter Sieg, Aufstandsdruck.
  - **Warum das nötig war:** Stufe 3 behauptet, dass wachsende Bündnisse aus einer Abmachung eine
    Entscheidung machen. Dagegen gemessen wurde nie. Der naheliegende Vergleich gegen `fut49-stage2`
    ginge nicht — dieser Stand trägt #104 (Fristen liefen nie ab) und #114 (falsches Siegziel), man
    würde die Fehler messen, nicht den Entwurf.
  - Und es ist ein **echter Spielparameter**, kein Testgerüst: paarweise Bündnisse sind eine Spielart,
    die man wollen kann.
  - Protokoll auf **v10**: die serialisierte Ruleset-Form hat einen Schlüssel mehr, ein alter Client
    spielte sonst still die andere Regel, statt abgewiesen zu werden.
  - ⚠ **Gegengeprüft:** mit wirkungslos gemachtem Schalter fallen beide Paarweise-Zusicherungen. Der
    Test prüft BEIDE Richtungen samt blocs-an-Kontrolle — ein Schalter, der alles sperrt, bestünde eine
    einseitige Prüfung genauso.
  - **Offen: der Messlauf.** Mehrere Spiele je Arm, slot-rotiert (BALANCE §17a). Grobkörnige Größen
    (Siegraten, Paktzahlen, Spiellänge, Eliminierungen) statt Quoten pro Entscheidung — der Nenner
    bricht dabei nicht weg, anders als bei #115/#117/#123.


- **#123 ✅ WIRKT — Kündigungsdruck unterscheidet jetzt** (`docs/sim-runs/arms4-ablation`).
  Beide shared-off-Arme gepoolt (zulässig: die Ablation berührt den Kündigungsdruck nicht):
  `terminate` **4/46 = 9 %** mit Druck gegen **2/134 = 1 %** ohne, **p = 0,038**. Vorlauf mit der
  Zustandsfassung: 4 % gegen 4 %, p = 0,746. Der Wortlaut wird zitiert — *„p3 widening gap"*,
  *„p1 outgrew us"*.
  - ⚠ **Sechs Kündigungen insgesamt.** Einzeln erreicht kein Arm etwas (1/25 gegen 1/107, p = 0,344).
  - ⚠ **Das Poolen habe ich entschieden, NACHDEM die Einzelarme zu schwach aussahen.** Vorab begründbar,
    aber nicht vorab entschieden — der Unterschied gehört benannt.
  - ⚠ **#123 hat den eigenen Nenner geschrumpft:** Druck an 9–44 % der Paktzüge statt 80 %, Kündigungen
    von 5 auf 2. Dasselbe Muster wie bei `seek_ally`/#117: **die Reparatur verkleinert das Instrument.**
  - **Vorgeschichte (urspr. Eintrag, hier eingegliedert):** **⚠ MEINE THESE AUS #122 IST GEFALLEN — die Kündigungsseite ist jetzt auch ereignisbasiert.**
    Gemessen in `docs/sim-runs/arms3-event-pressure`, erstmals möglich durch die Instrumentierung aus #122:
    der Kündigungsdruck liegt an **80 % der Paktzüge** an und verschiebt die Kündigungsquote um **nichts** —
    **4 % mit gegen 4 % ohne, p = 0,746**. Exakt das Bild, das der Eintrittsdruck vor #120 bot (6 % gegen 5 %).
    - **Damit war meine Begründung genau die Rationalisierung, die ich als Möglichkeit benannt hatte.**
      Das Argument lautete: der Text bewegt sich (1,25× → 3,0×), also ist er nicht invariant, also wirkt er.
      Falsch. **Eine sich bewegende Zahl ist kein Moment.** Was zählt, ist nicht ob der Satz sich ändert,
      sondern ob er etwas markiert, das GERADE passiert ist.
    - ✅ Umgebaut wie #120: der Verbündete **zog diese Runde davon** (Übertritt über 1,25× oder Zuwachs
      ≥ 0,25), die schwächere Alternative **tauchte auf**, Angriff/Verrat bleiben Ereignisse, Endspiel bleibt.
    - ✅ **Das Alter ist kein eigener Grund mehr.** „hält seit 8 Runden" feuerte ab Runde 8 jede Runde und war
      das klarste Stück Tapete im Block. Es reitet jetzt mit, wenn etwas passiert ist, und setzt dort den
      Maßstab — allein erscheint es nie.
    - ✅ `llm_prev_ally` je Partner durchgereicht **und in `new_ai_state` zurückgeseedet** (#105/#106-Falle).
    - ⚠ **Gegengeprüft**: mit zurückgedrehter Zustandslogik fallen drei der neuen Zusicherungen, darunter
      beide Hälften des Paar-Tests. Der Test hat die Form aus #120 — dasselbe Brett, einmal verändert,
      einmal bloß andauernd —, denn die alte Ein-Brett-Prüfung hätte die wirkungslose Fassung durchgelassen.
      **Sie hat sie durchgelassen, vier Läufe lang.**

- **#121 ✅ erledigt** (nachgeprüft 2026-08-10: `llm_prompt_builder.gd` führt den geforderten Wortlaut
  wörtlich, und der `situ`-Test prüft Länge und Verbot statt der Phrase). Der Eintrag stand ohne Haken
  im offenen Teil. Ursprünglich: **Frist-Zeile umformuliert** (Teil von #120, LM-96): aus *„breaking still binds you both 5t"* wird
  *„breaking takes 5t to take effect, and until it does NEITHER of you may attack the other"*.
  T58 in `arms2-pressure-reasons` kündigte, um *„the 5t notice period"* für einen Angriff zu **nutzen** —
  `_alliance_binds()` (AL-23a) verbietet genau das. Die alte Zeile las sich als Countdown, nicht als
  Schutz. Der `situ`-Test verlangte dabei meinen **exakten Wortlaut** und brach an der Umformulierung —
  #118 noch einmal, diesmal im eigenen Test; jetzt prüft er Länge **und** Verbot statt der Phrase.

- **#119 ✅ gemessen** — **jede Diplomatie-Aktion trägt ihre eigene Begründung**, 43 von 43, kein
  leeres Feld, kein Fallback. Inhaltlich überwiegend zweckgebunden im Sinne von #110 („das Bündnis
  kauft eine Front frei"), und die `ally_why` zitieren **Zahlen aus dem Prompt**: *„p1 is most
  aggressive (10 attacks)"* (Ledger), *„We are weaker (dom 0.92)"*. Das #115-Format kommt an.
  - ⚠ **Slot-Konfundierung:** 18 der 25 `affirm` stammen von *warden* — dem Spieler, der in diesem
    Seed lange lebt und lange verbündet ist. **Keine Aussage über die Persona**; dafür gilt weiter
    BALANCE §17a (slot-rotiert), siehe #111.
  - ⚠ **Loglücke:** `seek_ally` steht nur innerhalb von `doctrine`, nicht als eigenes Feld. Wer nur
    die Diplomatie-Aktionen liest, kann ein „Ja ohne Vorschlag" nicht von einem „Nein" unterscheiden.
    Beim nächsten Eingriff mitziehen.

- **#117 ✅ gebaut** (Prüfschritt `alli`) — **Druckanzeige statt Gate beim Kündigen.**
  Kehrt die Hälfte von #95 bewusst um. Der Fix machte damals **zwei** Dinge zugleich — `affirm` als Zug
  benennen **und** die Optionen an stillen Zügen verstecken — und gemessen wurde nur das Paar. Das
  Verstecken hat den Verrat an den falschen Ort gelegt.
  - **Vier quantifizierte Drücke**, die mit der Lage wachsen: *dein Verbündeter hält das 3,0-fache deiner
    Sterne*, *der Pakt hält seit 19 Runden*, *p2 ist schwächer und noch frei — mit ihm setzt du deinen
    Verbündeten zwischen zwei Fronten*, dazu die echten Ereignisse (Angriff, früherer Bruch, Endspiel).
  - Der dritte Punkt ist der Zug, den das alte Gate **nie vorschlagen konnte**.
  - ⚠ **Risiko benannt:** ohne Gate könnte das Modell wieder jedes Bündnis brechen (der #95-Befund:
    8 von 8). Dagegen stehen jetzt die ausdrückliche Vermutung („STANDS unless you act"), `affirm` als
    echter Zug und der quantifizierte Druck — statt eines versteckten Angebots. **Das ist zu messen.**
  - ✅ **GEMESSEN, Risiko nicht eingetreten** (`docs/sim-runs/arms2-pressure-reasons`, beide Arme):
    **25 `affirm` gegen 4 `terminate`** im langen Arm, rund **6:1 zugunsten des Haltens**. Kein
    #95-Modus.
  - ✅ **Und der Verrat sitzt jetzt richtig:** Kündigungen bei **T20/T38/T41/T58**, verteilt über die
    Partie, bei **null Eliminierungen** im ganzen Lauf. Klarster Beleg, T14, warlord, an einem
    `affirm`: *„Keep p2 stable to focus on crushing p3. **Break pact later when ready for p2.**"* —
    ein terminierter Plan, den ein binäres Gate gar nicht ausdrücken kann.
  - ✅ **Die Kündigungsfrist wird zum Argument**, erstmals: *„breaking costs 5t notice"* (T19),
    *„too early to break (5t notice)"* (T41), und am schärfsten *„Notice period binds us for 5 turns,
    but we can win before it matters"* (T41) — die Frist gegen den erwarteten Siegzeitpunkt gerechnet.
    Das ist FUT-49s Laufzeit-als-Verhandlungsachse, und sie kommt ohne weiteres Zutun an.
  - ⚠ **Ein Missverständnis** bei T58: *„Exploit the 5t notice period to attack p2's weaker systems"* —
    geht nicht, `_alliance_binds()` (AL-23a) hält den Pakt während der Frist bindend, und der Prompt
    sagt es im Regelteil auch. 3 von 4 Kündigungen behandeln die Frist korrekt. Erwägen, die Zeile
    **beim Kündigen selbst** zu wiederholen statt nur in den Regeln.
  - Gegengeprüft in beide Richtungen: ohne Druck bleiben die Größen leer, mit wiederhergestelltem Gate
    verschwinden `affirm`/`terminate` aus Text und Grammatik.

- **#106 ✅ behoben** (Prüfschritt `alli`) — **das Kündigungsgate schließt wieder.**
  Die Dominanzbedingung war ein **Zustand** („deine Dominanz ist hoch"), drei der vier Gate-Gründe sind
  **Ereignisse**. Ein anhaltender Zustand ist kein Gate, sondern eine Dauereinladung: p1s Dominanz fiel in
  58 von 58 Nennungen nie unter 1,41, die Kündigungsoption stand also jede Runde auf dem Tisch.
  - Jetzt feuert der **Übergang**: einmal in der Runde, in der die Schwelle überschritten wird, danach
    nicht mehr, solange der Vorsprung bloß anhält. Dafür wird `llm_prev_dominance` weitergereicht —
    dieselbe Auslassung wie bei der Abkühlzeit (#105), vom LLM-Pfad geschrieben, nie zurückgeseedet.
  - ℹ **Die Vermutung zugunsten des Haltens fällt daraus ab** und braucht kein eigenes Feld: wenn das
    Gate selten ist, steht der Pakt an allen anderen Runden ungefragt.
  - ⚠ Der alte Test hatte die entscheidende Behauptung nicht — deshalb überlebte der Defekt #95. Jetzt
    geprüft: Übergang öffnet, **anhaltender Vorsprung öffnet nicht**, echte Ereignisse öffnen weiterhin.
  - **Vorgeschichte (urspr. Eintrag, hier eingegliedert):** **⚠ Das Kündigungs-Gate (#95) schließt für einen Führenden nie — es mischt Ereignis und Zustand.**
    `alliance_action_reason` öffnet u. a. bei `own_dominance >= REBELLION_DOMINANCE_FACTOR` (1,3). Gemessen
    in Seed 42: p1s Dominanz lag in **58 von 58** Nennungen darüber (min 1,41), p3 in 29 von 43. Für den
    führenden Spieler war die Kündigungsoption also in **jeder Runde** auf dem Tisch — genau das, was #95
    abstellen sollte („the gate must be SHUT on a quiet turn").
    - **Die Diagnose ist allgemeiner als der Zahlenwert:** „Verbündeter hat angegriffen" und „Verbündeter
      hat gesprochen" sind **Ereignisse**. „Dominanz ≥ X" ist ein **Zustand**, und ein anhaltender Zustand
      ist kein Gate, sondern eine Dauereinladung. Zu ändern ist die Bedingung, nicht die Schwelle:
      z. B. „Dominanz hat die Schwelle seit dem letzten Angebot **überschritten**" oder ein Mindestanstieg.
    - ⚠ #95 konnte das nicht sehen: unter dem Fristfehler (#104) war ein Wiederbündnis nach zwei Pakten
      ohnehin unmöglich, also blieb die Oszillation unsichtbar. Erst #104 + #105 machen sie messbar.
    - Zusammen mit **#105** ergibt das den beobachteten Kreis: Dauereinladung zum Bruch **plus** keine
      Sperre für den Wiedereintritt.

- **#115 gebaut** (Partnerwahl im **Angriffsformat**, Prüfschritt `situ`) — **#108s Prosa ist ersetzt.**
  Ein Angriffsziel steht als `S8[NEUTRAL d199 t2 prod1 estDef3 CAN-TAKE reveals7-unseen]`: knappe Marken
  plus ein **binäres Urteil**. `estDef` ist ein Eingabewert, `CAN-TAKE` ist das Urteil — und das Urteil
  trägt. #108 legte dieselben Fakten als Fließtext daneben und erreichte 4 Zitate in 234 Entscheidungen,
  obwohl der Prompt zwei Bildschirme weiter oben sagt: *„Do NOT recompute or re-derive these numbers —
  trust them and pick."*
  - Neu: `p1[frees2 keeps1 seen1sys VIABLE]`, `p2[frees0 keeps1 seen1sys squeezes-p1 VIABLE]`,
    Falle als `TRAP-no-room` an der Stelle, an der `too-strong` steht.
  - Nach §7.13 **filtert** das, ohne zu **ranken**: es entfernt den Pakt, nach dem kein Wachstumsraum
    bleibt, und überlässt jede verbleibende Wahl der Persona.
  - ⚠ Über einen **nie gesehenen** Spieler wird **kein Urteil** gefällt (`[unseen]`) — ein VIABLE ohne
    Grundlage wäre schlimmer als #108s leere Option.
  - **Vorab-Kriterium unverändert:** die Zitatquoten müssen deutlich über die bisherigen 0–2,6 %.

- **#114 ✅ behoben — ⚠ DAS MODELL SPIELTE IN JEDEM LLM-LAUF AUF DAS FALSCHE ZIEL.**
  `simulation_runner.gd` setzte `game.game_victory_condition` **nie**. Die Variable blieb auf main.gds
  Vorgabe `"conquest"`, während der Läufer auswertete, was `--victory` sagte. Also stand im Prompt
  *„win by CONQUEST — be the last empire standing"*, und die Engine beendete das Spiel über den
  **Produktionsanteil**. Beide Hälften desselben Laufs waren sich uneinig, was Gewinnen heißt.
  - **Belegt an probe112:** Spielende T28 mit geteiltem Sieg, `elimination_turns` = `[-1,-1,-1,-1]` —
    niemand war eliminiert, es kann also kein Konquest-Sieg gewesen sein. Und 16 von 112 Begründungen
    sprechen ausdrücklich vom Eliminieren („need to kill targets to feed the win condition").
  - ⚠ **Dritte Auslassung derselben Art in derselben Datei** (nach #104 Fristen und #105 Abkühlzeit):
    der Simulationsläufer ist der dritte Aufrufer und hatte die Verdrahtung nicht, die MP
    (`game_session:1399`) und Hotseat längst haben. `game_allied_victory` wurde gesetzt, die
    Siegbedingung daneben nicht.
  - **Entwertet alle bisherigen LLM-Läufe** in allem, was von der Zielsetzung abhängt: Bündnisverhalten
    (unter Konquest ist „die letzten zwei gewinnen gemeinsam" die Siegregel, unter dom60 zählt der
    Produktionsanteil — völlig andere Rechnung), Verrat, Endspielverhalten. **Nicht** betroffen sind
    reine Prompt-Messungen wie Zitatquoten.
  - Bewacht in `tools/bloc_motion_test.gd` als Quelltextprüfung — eine Auslassung wirft keinen Fehler,
    der Lauf kommt durch und die Zahlen sehen plausibel aus.

- **#112 ✅ gebaut** (Prüfschritt `alli`) — **„unabhängig bleiben" war keine Antwort, nur eine Leerstelle.**
  Dieselbe Asymmetrie wie #95, nur am anderen Ende: dort war *Bündnis halten* nur die Abwesenheit von
  `terminate`, und das Modell brach jedes Bündnis, bis `affirm` als eigener Zug existierte. Am Eingang
  gab es bisher nur `negotiate` — wer nicht verhandelte, hatte nichts entschieden.
  - ⚠ **Und es war verkehrt herum gewichtet:** der **Ausstieg** ist ereignisgesteuert
    (`alliance_action_reason`), der **Eingang** nicht — nach dem Eröffnungsgate standen die Partner
    **jede Runde** auf der Liste. Es wurde also dauernd nach dem Schließen gefragt und nur bei Anlass
    nach dem Halten.
  - **Gebaut als `seek_ally`** im Muster von `speak`: voreingestellt **false**, muss aktiv umgedreht
    werden, und es **bindet** — ein `negotiate` wird verworfen, solange es false ist. Ein Feld, das die
    Engine ignoriert, wäre Zierde.
  - **Dazu der Gegendruck** (`alliance_pressure`), damit kein Spiegelfehler entsteht: ein bloßes
    Vorgabe-Nein würde den Reflex nur umdrehen. Die Lage muss FÜR einen Pakt argumentieren können, so wie
    `alliance_action_reason` für das Verlassen argumentiert. Drei berechnete Gründe: an **zwei oder mehr
    Fronten** gedrückt, **kein freier Stern mehr in Reichweite**, oder **unter dem Durchschnitt** (dann
    gewinnt der Schwächere am meisten und kann am meisten bieten). Nach §7.13 sind das **Gründe, kein
    Ranking** — sie sagen *ob*, nie *mit wem*.
  - ⚠ **Grammatik gegen den echten Server geprüft** (POST an :8001 → HTTP 200), und die Regelnamen jetzt
    dauerhaft offline bewacht: ein Unterstrich sprengt bei llama.cpp die **ganze** Grammatik, still, und
    jeder Zug fällt auf die Heuristik zurück. Genau das ist hier schon einmal passiert.

- **#110 gemessen (probe110, 1 Spiel): TEILERGEBNIS, Kriterium nicht erfüllt.**
  Vorab galt: **beides** muss sich bewegen — Zitatquoten hoch **und** Dominanzanteil runter.
  | | ohne Absatz | mit Absatz |
  |---|---|---|
  | Sicherheit (Front frei) | 0 von 44 | **4 von 59 (6,8 %)** |
  | Preis / Hebel / Sicht | 0 / 0 / 1 | 0 / 1 / 0 |
  | **Dominanz** | 90,9 % | **89,8 %** |
  - **Eine** Angabe wurde erstmals über vier Läufe hinweg zitiert (4 Ereignisse). Die **Dominanz bewegte
    sich nicht** — der Rahmen hat sie also nicht als Linse verdrängt. Nach eigenem Vorab-Kriterium:
    Teilerfolg, kein Erfolg.
  - ⚠ **Aber ein Effekt, den die Zitatquote NICHT misst:** die Pakte stiegen von 4 auf **10**, und
    erstmals war **jedes** der sechs Paare beteiligt. Der Absatz verkauft Bündnisse also wirksam — er
    ändert das **Verhalten**, ohne die **Begründung** zu ändern.
  - Das ist genau das Argument für **#112**: wenn der Rahmen den Appetit weckt, braucht es die
    ausdrückliche Ja/Nein-Entscheidung, damit daraus eine Wahl wird und keine Gier.
  - **Vorgeschichte (urspr. Eintrag, hier eingegliedert):** **✅ gebaut** (Prüfschritt `alli`) — **der Prompt erklärte, was ein Bündnis VERBIETET, nie was es bringt.** Gemessen an einem
    echten Prompt (probe109): der einzige erklärende Satz über Bündnisse lautet
    *„An alliance means you cannot attack that player while it holds."* — eine reine **Einschränkung**.
    Kein Wort über geteilte Sicht (`shared vision`: **0×** im Prompt), Garnisonsrecht, gebündelte Angriffe
    oder freigewordene Grenzen.
    - **Dominanz dagegen** bekommt eine Formel *(systems×4 + …)*, ihre Gewichte und eine Handlungsanweisung
      („each extra SYSTEM raises your dominance the most"). Das Modell hat gelernt, **damit zu rechnen**.
    - ⚠ **Nicht die Menge ist das Problem:** `ally`/`alliance` kommen 45/19× vor, `dominance` nur 16×.
      Bündnisse sind häufiger — aber nur als **Syntax und Optionsliste**. Erklärt ist einzig der Verzicht.
    - **Damit ist #108s Fehlschlag erklärt:** vier Angaben an der Option saßen auf einem Rahmen, der sagt,
      ein Bündnis sei ein Verzicht. Fakten ohne Begriff.
    - **Gebaut als Regelabsatz** im Muster des Rebellions-Absatzes: zuerst der **Rahmen** („ein Bündnis
      ist eine Umschichtung von Aufmerksamkeit — es ist so viel wert wie das, wofür die freigewordenen
      Schiffe eingesetzt werden"), dann die vier Gegenleistungen (kein Angriff/Abfangen, geteilte Sicht,
      Garnison als Korridor, gebündelter Angriff und Verteidigung), dann die Kosten (Wachstumsraum,
      Kündigungsfrist, bei aktiver Rebellion die Blockmacht), dann der **Aufklärungsrahmen**: man sieht
      die Stärke erst nach der Unterschrift, ein erster Fehlgriff ist ein normaler Preis — ein zweiter
      mit demselben Partner kauft nichts Neues.
    - Prompt wächst um ~1200 Zeichen (~4 %); Latenz als Nebenmessung mitführen.
    - **Vorab festgelegt:** Abnahme, wenn die vier Zitatquoten deutlich über die bisherigen 0–2,6 %
      steigen **und** der Dominanzanteil unter die bisherigen 76–91 % fällt. Bewegt sich nur das eine,
      ist das ein Teilerfolg und gehört als solcher notiert, nicht als Erfolg.

- **#111 ✅ GEMESSEN — kein Persona-Effekt auf die Partnerwahl** (`docs/sim-runs/persona-divergence-111`).
  Vier Rotationen, Seed 42 fest, 100 Runden je Partie, 62 min je Rotation.
  - ⚠ **Der Auswerter meldete zuerst „PERSONA WIRKT — 4 von 4 Slots".** Sein Kriterium war „nicht alle
    vier Personas wählten denselben Partner" — das trifft bei vier Personas und drei Gegenübern **im
    Zufall zu 96,3 %** zu. Korrigiert: er nennt jetzt die beobachtete Zahl gegen die Zufallserwartung.
  - **Befund:** beobachtet **2,0** verschiedene Erst-Wahlen je Slot, Zufallserwartung **2,4** — die
    Personas streuen *weniger* als der Zufall (der liefert in 44 % drei verschiedene, hier nie).
  - **Hinweis ohne Befundstatus:** `merchant` fragt später (Median Runde 11 gegen 6). Exakter
    Permutationstest p = 0,038 — aber merchant wurde ausgewählt, *weil* es extrem aussah; bei vier
    Personas korrigiert das auf p ≈ 0,15. Pakte gesamt 7/7/6/6, kein Unterschied.
  - ⚠ **Die naheliegende Erklärung geprüft und WIDERLEGT.** „Weniger Streuung als der Zufall" liest sich
    als überdeterminierte Wahl. Sonde auf `_choose_alliance_partner` (100 Spiele, 4226 Entscheidungen):
    über das ganze Spiel haben **85,6 %** der Entscheidungen 0 oder 1 Kandidaten — im Fenster, das #111
    vergleicht (Runde ≤ 15), aber nur **11,6 %**. Früh hat die KI in **88 %** der Fälle zwei oder drei
    Kandidaten. **Der Raum ist da; die Personas nutzen ihn nicht.** Das Nullergebnis ist damit ein Befund
    über die Personas, kein Artefakt des Bretts.
  - **Nachtrag (Nutzereinwand): die Persona könnte auch das SUCHEN und das HALTEN treffen.** Aus
    denselben Daten nachgerechnet, ohne neue Rechenzeit (1065 Entscheidungen):
    - **Suchen — messbar, wieder Null.** Gepoolt `seek_ally` opportunist 6,7 % gegen merchant 2,8 %,
      `affirm` warden 53,3 % gegen opportunist 27,8 %. Je Slot ist **keine** Persona in allen vier erste;
      der Opportunist führt in dreien (p ≈ 0,20 nach Auswahlkorrektur), und der Wächter ist bei `affirm`
      in zwei Slots erster und in einem **letzter** (74,2 % gegen 20,5 %).
    - **Halten — mit diesem Aufbau NICHT messbar.** Nur **5 `terminate`-Aktionen** im ganzen Lauf.
      ⚠ Und die Paktdauer ist eine Eigenschaft des **Paares**, nicht einer Persona — jeder Pakt hat zwei
      Charaktere; sie beiden zuzuschreiben zählt doppelt. Zuschreibbar ist nur der **Kündigende**, und
      davon gibt es fünf. Messbarer Stellvertreter ist die `affirm`-Rate (396 Ereignisse) — die zeigt
      dasselbe Muster.
  - **Konsequenz — was NICHT zu tun ist:** kein größerer Persona-Lauf auf die Partnerwahl, bevor
    feststeht, ob an dieser Entscheidung überhaupt etwas das Modell bewegt. Genau das misst **#168**
    gerade: es abladiert sieben Zeilen AN DER OPTION. Ändert sich die Wahl, dominieren die Optionszahlen;
    ändert sie sich nicht, liegt es an der Doktrin. #168 beantwortet die Folgefrage von #111 nebenbei.
  - ℹ Nebenbefund: in **64 %** aller Aufrufe gibt es gar keinen Kandidaten — das „will ich ein Bündnis"-
    Gate feuert weit öfter, als es jemanden zu fragen gibt.
  - ℹ `run_persona_divergence.py` hängt seinen Scratchpad-Pfad vor das Argument — **relativen** Namen
    übergeben. Ursprünglich: **Wirkt die Persona auf die Bündniswahl? — der Aufbau, der die richtige Frage stellt.**
  ⚠ **Selbstkorrektur:** drei Läufe lang wurde gemessen, ob das Modell die neuen Angaben **erwähnt**.
  Das ist nicht die Frage. Die Frage ist: **wählen verschiedene Personas in derselben Lage verschiedene
  Partner?** Wenn ja, ist die Information angekommen und die Persönlichkeit wirkt — unabhängig von den
  Begründungen. ToDo #12 hatte genau das schon festgestellt (Verhalten pro Entscheidung statt Siegrate)
  und es wurde hier wieder vergessen.
  - **Aufbau** (`tools/run_persona_divergence.py`): vier Läufe, **Seed fest**, gleiche Karte, gleiche
    Startpositionen — nur die Persona→Slot-Zuordnung rotiert. ⚠ Die bisherigen Vierseed-Läufe können das
    **nicht** beantworten: dort wechseln Seed und Persona gemeinsam, Karte und Charakter sind konfundiert.
  - **Auswertung** (`tools/analyze_persona_divergence.py`) steht **je Slot** und trennt **früh** (erster
    Antrag, erster Pakt — noch vergleichbar) von **spät** (nach der ersten Abweichung laufen die Partien
    auseinander, Unterschiede beweisen dort nichts).
  - **Was das Ergebnis bedeutet, in beide Richtungen:** wandert die Wahl mit der Persona, wirkt sie und
    darf nicht wegoptimiert werden. Bleibt sie gleich, entscheidet die **Lage** — und dann ist die
    Partnerwahl vorrechenbar, ohne dass Persönlichkeit verloren geht (FUT-49 §7.13).
  - Kosten ~4 h. Läuft nach #110.

- **#105 ✅ behoben** (Prüfschritt `run_checks.sh cool`) — **die Abkühlzeit hatte ZWEI Löcher.** Gesetzt wird
  sie nur in `ai_controller.gd:3297`, also im **Heuristik**-Zweig; `llm_prompt_builder` **liest** sie nur.
  Der LLM kündigt über seinen eigenen Diplomatie-Pfad und trägt nichts ein, also ist der Partner direkt
  nach der Auflösung wieder im Angebot. **Dieselbe Form wie #45**: eine Regel, die in einem Pfad existiert
  und im anderen fehlt.
  - Sichtbar geworden, sobald Fristen überhaupt abliefen (#104). In Seed 42 des korrigierten
    Stufe-2-Laufs: p2–p3 schließen/kündigen/lösen **sechsmal** in Folge auf, Periode ~7 Runden, danach
    p0–p1 dasselbe. 13 Bündnisse in einer Partie, davon der Großteil aus zwei Zyklen.
  - ⚠ **Der tiefere Fehler lag woanders und traf BEIDE Pfade:** `alliance_cooldowns` wurde aus
    `new_ai_state` gelesen und geschrieben — aber `new_ai_state` ist jede Runde ein **frisches Literal**
    und übernahm den Wert nie aus dem Vorzustand. Eine Sperre überlebte also genau **eine Entscheidung**.
    AL-63 hat damit **nie** funktioniert, auch nicht für die Heuristik. Behoben durch Weiterreichen
    (mit `int()`-Normalisierung der Schlüssel gegen die JSON-Float-Falle).
  - Zwei Schreibstellen bleiben mit Absicht: der Simulationsläufer ruft `_apply_diplomacy_actions`
    **nur für LLM-Spieler** auf, die Heuristik erreicht die zentrale Stelle dort also nie.
  - Begründung der Sperre, statt einer Zahl aus der Luft: ein Bündnis gewährt geteilte Sicht, das erste
    ist also ein **Informationskauf**. Ein sofort erneuerter Pakt kauft dieselbe Information zweimal.

- **#104 ✅ behoben und dokumentiert** (`8a9224c`, bewacht in `tools/bloc_motion_test.gd`) — steht hier
  weiter, weil es ein **Vorbehalt zu sieben archivierten Läufen** ist, nicht eine offene Aufgabe.
  ⚠ **Messfehler in ALLEN Simulationsläufen bis 2026-08-01: Kündigungsfristen liefen nie ab.**
  `simulation_runner.gd` rief die Fristverarbeitung nie auf (MP und Hotseat schon) — seit der Simulator
  im März entstand, also kein Regress. Ein gekündigter Pakt blieb für immer `terminating`, und AL-23a
  lässt ihn dabei **weiter binden**: zwei Ex-Partner konnten einander nie wieder bekämpfen.
  **64 Kündigungen über 8 Läufe, null Auflösungen.** Behoben in `8a9224c`, bewacht in
  `tools/bloc_motion_test.gd` (Fristablauf **und** Quelltextprüfung auf den Aufruf — gegen reine
  Auslassung hilft nur eine Prüfung auf das Vorhandensein).
  - Vollständige Bewertung: `docs/sim-runs/README-MESSFEHLER-KUENDIGUNGSFRIST.md`; Vorbehalt in allen
    sieben betroffenen `ANALYSIS.md` eingetragen. Die beiden `perm24`-Läufe sind **nicht** betroffen
    (Vor-Diplomatie-Binary, 0 Kündigungen).
  - ⚠ **Die schwerste Folge: die Diplomatie war GEDECKELT, nicht ausgehungert.** Bei 4 Spielern,
    einem Pakt je Spieler und Pakten, die nie sterben, sind **zwei Bündnisse das strukturelle Maximum**
    — danach ist jeder gebunden und niemand kann mehr handeln. Nachgezählt: **37 von 39 Spielen lagen
    exakt auf dieser Decke**, keines darüber.
    **Das trifft die Begründung von FUT-49 §7.1**, die aus „~2 Bündnisse je Partie, und mehr Runden
    helfen nicht" ableitete, Diplomatie sei zu eng, und darauf die **Blöcke** begründete. Genau dieses
    Muster erzeugt der Fehler. Blöcke sind damit nicht widerlegt, aber nie als **nötig** gezeigt.
  - **Läuft (2026-08-01):** Stufe-2-Baseline mit dem Fix, `exports/wrs_sim_stage2fix` aus einem Worktree
    auf Tag `fut49-stage2` (Kontrolle: `_bloc_members`/`AllianceRules` 0×, nur der Zweizeiler ist neu).
    **Vor** der Stufe-3-Messung, weil sie die größere Frage beantwortet: steigt die Zahl der Bündnisse
    je Spiel deutlich über zwei, war die Prämisse ein Artefakt.

- **#171 ✅ GEMESSEN — die Zweige vertragen sich, aber AI-70 blockiert die Hälfte**
  (`docs/sim-runs/mixed-table-171`, 8 Partien, 6,1 h). `tools/run_mixed_table.py`.
  Beide Zweige liefen bisher **getrennt**: die Heuristik in 1600-Spiele-Serien, der LLM in Vierertischen
  aus lauter Modellen. Diese Sitzung hat an beiden Großes geändert (Heuristik #158–#169, Prompt
  #139/#148–#165) — ob sie **miteinander** funktionieren, ist unbelegt.
  - **Aufbau:** zyklische Slot-Rotation von [LLM, LLM, Heuristik, Heuristik] — jeder Slot ist in genau
    zwei der vier Rotationen ein LLM (BALANCE §17a für den gemischten Fall; ohne Rotation misst man
    Startpositionen statt Zweige). 2 Seeds × 4 Rotationen = **8 Partien**, 100 Runden, dom60,
    `--heuristic-diplomacy=1` (sonst verhandelt die Heuristik im Simulator gar nicht, #155).
  - **Vorab festgelegte Fragen** (sonst wird der Lauf eine Suche nach dem, was gut aussieht):
    1. **Integration** — entstehen Pakte QUER über die Zweige? ⚠ Konkreter Verdacht vorab benannt: die
       Heuristik lehnt nach **AI-70** jedes Angebot mit einer Zahlung ab. Schlägt der LLM regelmäßig
       Schiffe als Term vor, kommt **kein** zweigübergreifender Pakt zustande — das sähe nach „die KIs
       mögen sich nicht" aus, wäre aber eine Regelkollision. Ablehnungsgründe werden mitgezählt.
    2. **Verhalten je Entscheidung** — LLM `seek_ally`/`affirm`/`terminate`; Heuristik die
       Kündigungsgründe aus AL-83.
    3. **Ausgang** — ausdrücklich **schwach**: bei acht Partien praktisch ohne Aussagekraft (#170: die
       Einheit ist die Partie, ein Vorzeichentest braucht 6:0). Wird als Beobachtung berichtet, nicht als
       Urteil.
  - **Ergebnis Frage 1 — Integration: ja.** Pakte quer über die Zweige in 7 von 8 Partien, **22
    HEU-LLM-Pakte**. Erfolgsquoten: HEU-LLM **24,4 %**, HEU-HEU 37,5 %, LLM-LLM 77,8 %.
    ⚠ **Der vorab benannte Verdacht trifft zu:** **27 von 52 (51,9 %)** aller `negotiate`-Aktionen des
    LLM tragen eine **Zahlung** im Term, und die Heuristik lehnt nach **AI-70** jede davon ab — ohne
    Abwägung. Rund die Hälfte aller LLM→Heuristik-Angebote ist damit bei der Zustellung tot, aus einem
    Regelgrund. Ohne den Vorabverdacht hätte sich die Zahl als „die KIs mögen sich nicht" gelesen.
    ⚠ **Die Ablehnung ist einseitig:** 57 von 58 Abbrüchen kommen von der **Heuristik**. Sie hat ein
    explizites Eingangsgate (AL-76/AL-77), der LLM sagt praktisch nie nein.
    ⚠ **Und sie ist im Log unsichtbar:** `negotiation_blocked` meldet nur `bloc_busy` (23×); die
    AI-70-Ablehnung ist ein stilles `return false` in `_evaluate_incoming_offer`.
  - **Frage 2 — Verhalten je Entscheidung (LLM, n=1014):** `seek_ally` 8,8 %, `negotiate` 5,1 %,
    `approve` 3,3 %, `affirm` 18,0 %, `terminate` 0,6 %. Heuristik-Kündigungsgründe: `outgrows_me` 19,
    `allied_with_my_attacker` **4** (in reinen Heuristik-Serien 1–2 % — am gemischten Tisch entstehen
    offenbar öfter Blöcke mit einem Angreifer darin).
  - **Frage 3 — Ausgang:** LLM 3 · Heuristik 2 · Timeout 3. ⚠ **Keine Aussage** — bei acht Partien trägt
    3:2 nichts (#170). Steht hier, weil vorab als Beobachtung angekündigt.
  - **Folgerung:** §7.7 **Weg 1** (Heuristik lernt eine minimale Term-Bewertung) ist damit nicht länger
    nur Vorbedingung für Stufe 5, sondern eine eigenständige Verbesserung — der Vorbehalt aus §7.7 wirkt
    schon heute, nicht erst mit der Telemetrie. **Mindestens** sollte die AI-70-Ablehnung protokolliert
    werden: eine Regel, die die Hälfte aller Angebote verwirft und im Log nicht vorkommt, ist genau die
    Form von Defekt, die diese Sitzung sechsmal gefunden hat. → **#172**

- **#172** **AI-70 protokollieren, und dann bewerten lassen.** Aus #171: die Heuristik verwirft jedes
  Angebot mit einer Zahlung (`_evaluate_incoming_offer`, stilles `return false`) — am gemischten Tisch
  **51,9 %** aller LLM-Angebote. Zwei Schritte, in dieser Reihenfolge:
  1. ✅ **Sichtbar gemacht** (AL-92, Prüfschritte `nledger` + `hdip`). `_evaluate_incoming_offer` war ein
     `bool` und heißt jetzt `_offer_refusal_reason` — Token statt Wahrheitswert: `pays_ships`,
     `cooldown`, `attacks_me_now`, `already_allied`, `no_diplomacy`, `would_leave:<Grund>`. Der Grund
     hängt an der `cancel`-Aktion und steht in `games.jsonl`; Menschen schreiben `human`.
     ⚠ `reason` ohne Vorgabewert über fünf Aufrufstellen (AL-79-Lehre). Gegenprobe in beide Richtungen:
     ohne den Grund an der Aktion scheitert `hdip`, ohne den Grund im Log scheitert `nledger`.
  2. ✅ **§7.7 Weg 1 gebaut — als Bewertung statt als Verbot** (AL-93, Prüfschritt `hdig`/`hdip`).
     ⚠ Der Plan formuliert Weg 1 als „Telemetrie-Stufe akzeptieren, Schiffe weiter ablehnen" — die
     Telemetrie-Stufe gibt es aber erst mit Stufe 5. Die **gemessene** Kollision betrifft Schiffe, also
     wurde die Regel dort repariert, wo sie wirkt.
     ⚠ **AI-70s Begründung ist überholt:** `_auto_alliance_logistics()` gibt es in beiden Maschinen,
     läuft VOR dem Zustimmen und **klemmt** die Zahlung auf das reichste eigene System — die Lieferung
     kann nicht scheitern. Und die Regel lehnte Zahlungen in **beide** Richtungen ab, also auch
     Geschenke; das fiel nie auf, weil die Heuristik selbst nie Terme stellt.
     Neu: eingehende Zahlung nie ein Ablehnungsgrund; ausgehende nur über `ALLY_MAX_PAYMENT_SHARE = 0,2`
     der eigenen Schiffe (`price_too_high`).
     ⚠ **Mein eigener Test aus Schritt 1 hatte den Defekt mitgeschrieben** — seine Fixture liess den
     ANDEREN zahlen und erwartete trotzdem eine Ablehnung. Jetzt drei Fälle plus Kontrolle.
     **Regressionsnachweis:** gegen die 1600-Spiele-Heuristikserie **bitgenau identisch**
     (`hdip-ship50` gegen `hdip-172`) — die Änderung ist genau dort wirkungslos, wo sie nicht wirken kann.
     ✅ **Wirkungsmessung durch** (`docs/sim-runs/term-evaluation-172`, 8 Partien):
     - **`price_too_high` feuert in 60 Ablehnungen NULL Mal.** Alle 27 zahlungstragenden Angebote
       passieren jetzt — vorher wurden alle 27 verworfen. Das ist die Wirkung, und sie braucht keine
       Grundlinie.
     - **Die 51,9 % sind repliziert:** zwei unabhängige Läufe, verschiedene Partien, exakt 27 von 52.
     - **Neuer Engpass sichtbar:** `attacks_me_now` ist mit **55 %** der häufigste Ablehnungsgrund
       (AL-77, Zehn-Runden-Sperre), dann `cooldown` 22 %, dann die Ausgangsregeln 20 %. Genau der Ertrag
       der Protokollierung aus Schritt 1.
     - ⚠ **Was NICHT gemessen ist:** jede Änderung der Paktquote. Der LLM ist **nichtdeterministisch**
       (Temperatur 0,7/0,3/0,85, kein Sampling-Seed) — zwei Läufe derselben Fassung ergeben verschiedene
       Partien, bestätigt an Prüfsumme und Entscheidungszahl. Der Vorher/Nachher-Vergleich mischt
       Codeänderung und Rauschen, bei n=8. **Das hätte ich vor dem Lauf prüfen müssen.**
     - ⚠ Auch ungetestet: der 20-%-Deckel selbst — er wurde nie erreicht.

- **#173 ✅ Sampling-Seed an den LLM senden — gebaut; gepaarte Läufe bleiben trotzdem unmöglich**
  (LM-97, 2026-08-17). Negatives Ergebnis mit genauer Ursache.
  Aus #172: der Zweig ist nichtdeterministisch, damit ist **kein** gepaarter Vorher/Nachher-Vergleich am
  LLM möglich — zwei Läufe derselben Fassung unterscheiden sich (1014 vs 1012 Entscheidungen, 19 vs 26
  Runden). Für die Heuristik gilt Determinismus und ist wiederholt nachgewiesen.
  - **Gebaut:** `LlmConfig.SAMPLING_SEED`; `_sampling_seed()` mischt Spiel-Seed, Runde, Spieler und den
    **Aufruf-Index innerhalb der Runde**. Der Index ist tragend: `_resolve_turn` wiederholt eine leere
    Doktrin **einmal**, und ein Seed ohne Versuchsnummer würde genau die Antwort reproduzieren, vor der
    die Wiederholung ausweichen soll. Auf 31 Bit maskiert (llama.cpp: negativ = zufällig). Gesetzt auch
    auf dem **Wiederverwendungs**pfad von `_get_llm_controller` — der Simulator verwendet Controller am
    stärksten wieder und ist damit der Messpfad (AL-79/#155-Muster).
  - **⚠ Gemessen und NICHT ausreichend** (`tools/check_llm_determinism.py`, spielt dieselbe kurze Partie
    zweimal): **0 von 24** Entscheidungen reproduziert, Abweichung schon bei Runde 1.
  - **Die Ursache ist isoliert, und es ist nicht der Seed.** Drei Sonden:
    | Sonde | Ergebnis |
    |---|---|
    | gierig (temp 0), mit einer fremden Anfrage dazwischen | **identisch** → die Arithmetik ist stabil |
    | gleicher Seed, **gleiche Anfragen-Historie** | **identisch** |
    | gleicher Seed, **eine** fremde Anfrage dazwischen | **verschieden** |
    | **ohne** Seed, gleiche Historie | verschieden → der Seed ist **nötig** |
    llama.cpp verwendet den KV-Cache der zuletzt beantworteten Anfrage weiter; ein teilweise
    wiederverwendetes Präfix verschiebt die Logits in den letzten Bits — unter gierigem Dekodieren
    unsichtbar, bei Temperatur 0,7 entscheidend. Lauf B startete also mit Lauf A's ganzer Partie im
    Cache. Eine feste Aufwärm-Anfrage vor jedem Lauf gleicht das **nicht** aus (gemessen).
  - **⚠ Der Cache war es auch nicht — und die Antwort liegt eine Schicht tiefer.** Nach dem Neustart mit
    `--slot-save-path` (Nutzer, 2026-08-17) leert der Prüfer den Slot vor jedem Arm; die Wiederholung
    scheitert **trotzdem**, 0 von 24. Also eine Sonde ohne jedes Sampling: zwei identische, frisch
    vorgerechnete **gierige** Anfragen, Logprobs verglichen.

    | Modell | kurzer Prompt | spielgroßer Prompt |
    |---|---|---|
    | **MoE** (Qwen3.6-35B-A3B, Entscheidungen) | max\|Δ\| **0,14** | **1,06** |
    | dicht (Llama-3.3-70B, :8002) | 0,0086 | 0,00097 |

    **Der Vorwärtspass ist nicht reproduzierbar.** Beim dichten Modell ist es gewöhnliches
    CUDA-Reduktionsrauschen; beim MoE ist es **drei Größenordnungen** mehr und kippt sogar das gierige
    Token — typisch für Expert-Routing, das mit der Batch-Zusammensetzung variiert. Damit ist es **kein
    Seed-Problem, kein Cache-Problem und nichts, was clientseitig zu reparieren wäre.**
  - **Der Seed bleibt drin und ist weiterhin nötig** (bei gleicher Historie und ohne Seed weicht die
    Ausgabe ab) — er ist nur nicht hinreichend.
  - **Konsequenz für die Methodik, und die ist die eigentliche Ausbeute:** LLM-Vergleiche bleiben
    **ungepaart**. Sie brauchen vorab festgelegte Fragen und sind nur bei krassem Unterschied lesbar —
    genau so sind AL-96, AL-97 und AL-98 schon geschrieben. Wer es doch gepaart will, muss am
    **Deployment** ansetzen (dichtes Modell für Messläufe, oder CPU-Inferenz), und das ändert, *was*
    gemessen wird — eine Entscheidung des Nutzers, keine Reparatur.
  - ⚠ **Zwei falsche Fährten, beide von mir, beide plausibel:** erst der Seed („llama.cpp nimmt `seed`
    entgegen" — stimmt, reicht nicht), dann der KV-Cache („gleiche Historie reproduziert" — stimmt auch,
    war aber nicht die Ursache). Erst die Sonde **ohne Sampling** (gierig + Logprobs) hat die Frage
    entschieden. Merksatz: bei Reproduzierbarkeit **zuerst die Arithmetik prüfen**, dann den Zustand,
    dann den Zufall — ich bin die Reihenfolge zweimal falsch herum gegangen.

- **#170 ⚖ Die Persona wirkt im Bündnisbereich nicht nachweisbar — VORERST AKZEPTIERT**
  (Entscheidung 2026-08-13). Zusammenfassung von #12, #111 und #168.
  - **Drei unabhängige Verhaltensweisen, dreimal dasselbe Muster:** die **Wahl** des Partners
    (2,0 verschiedene je Slot gegen 2,4 Zufallserwartung), das **Suchen** (`seek_ally`, keine Persona in
    allen vier Slots erste) und das **Halten** (`affirm`, Wächter in zwei Slots erster, in einem letzter).
    Jedes Mal ein gepoolter Unterschied, der unter Slot-Kontrolle verschwindet.
  - **Die bequeme Ausrede trägt nicht:** der Entscheidungsraum ist da — in **88 %** der frühen
    Entscheidungen stehen zwei oder drei Kandidaten zur Wahl (Sonde, 4226 Entscheidungen).
  - **Es liegt auch nicht an konkurrierenden Optionszahlen:** #168 abladiert sieben Zeilen an genau
    dieser Option, und die Partnerwahl ändert sich zwischen den Armen nicht erkennbar.
  - **Vorbefund passt dazu:** #12 fand kein Persona-Ranking über Siegraten (Slot-Effekt ~3×
    Persona-Effekt).
  - ⚠ **Wahrscheinlichste Ursache, und sie ist in diesem Projekt zweimal gemessen:** ein **Etikett** wird
    nicht gewogen, eine **Zahl** schon (LM-95: 0 Zitate gegen 5,1 %; FUT-40 D: Regeln im Prompt ungenutzt,
    erst die Kosten AM PAAR wirkten). Die Persona ist heute ein Prosasatz in einem ~27 600 Zeichen langen
    Prompt — genau die Form, die nachweislich nicht ankommt. Die **Heuristik** hat sie als Schwellen
    (`ALLY_LEAD_BAR_*`, `_room_bar`, `_tie_better`), und dort wirkt sie messbar.
  - **ENTSCHEIDUNG: vorerst akzeptiert.** Die Persona bleibt Farbe in der Prosa. Keine weiteren
    Persona-Messläufe.
  - ⚠ **Warum nicht einfach größer messen:** die Einheit ist die **Partie**, nicht die Entscheidung. Ein
    Vorzeichentest braucht 6:0 für p = 0,031, also 6–10 Seeds je Arm = **20–30 h je Frage**, bei drei
    Fragen 60–90 h GPU — für eine Wirkung, die vier Anläufe nicht andeuten konnten.
  - **Was den Befund umstoßen würde** (falls die Persona wirken *soll*): **ein enger Entwurfsversuch**,
    kein größerer Lauf — eine Persona-Schwelle als **Zahl an der Entscheidung** ausgeben, dieselbe Leiter,
    die die Heuristik hat („dein Charakter verlässt einen Verbündeten ab 1,25×"), und *ein* A/B darauf.
    ⚠ Das widerspricht §7.13 nicht: es rangiert keine Optionen, es sagt, was dieser Charakter wichtig
    findet.

- **#169 ⚙ Rebellion gegen einen Block: gemessen, Schalter gebaut, Vorgabe unverändert**
  (`docs/sim-runs/bloc-revolt-169`). Nutzereinwand: „gerade Rebellion kann ein Mittel gegen einen starken
  Block sein."
  - ⚠ **Erste Richtigstellung:** der Aufstands-Check **kennt** Blöcke seit V-08. Meine Darstellung in
    #96 („`alliances` kommt darin gar nicht vor") war falsch und stammte aus dem veralteten Eintrag.
  - ⚠ **Zweite, wichtigere:** „kennt" und „wirkt" fallen auseinander. Der Blockterm misst gegen
    `1,3 × Parität`, und Parität ist `Blockgröße / Spielerzahl` — die Aufstandslinie liegt damit bei
    32,5 % / 65 % / **97,5 %** der Gesamtmacht für 1/2/3 Mitglieder. Ein Trio kann sie nicht erreichen,
    solange der Vierte lebt. Sonde: Blockterm bindend in 50,2 % der Prüfungen, aber allein über der
    Linie in 2,5 % — bei Blockgröße 3 in **1 von 444**.
  - Die naive Reparatur (Parität unterlinear) ist schlechter: ein **Paar** stünde ab 48,75 % unter Druck,
    bei fairem Anteil 50 %. Als Gegenprobe im Test festgehalten.
  - Gebaut: **1,3 × Parität ODER die Siegschwelle, was zuerst kommt** — die Kopplung, die FUT-49 §7.1
    selbst verlangt. Linien mit dom60: 32,5 % / 60 % / **60 %**.
  - **Gemessen** (Arm „v08" reproduziert `hdip-139` exakt): Aufstände 6564 → **7745**, davon bei
    Verbündeten 1468 → **2328 (+59 %)**, Anteil 22 → 30 %. **Die Absicht ist erfüllt.**
    ⚠ **Preis:** Zeitabläufe 387 → **451** (48 % → 56 % der Spiele), geteilte Siege 330 → **269**,
    alle Siegraten sinken. Blöcke entstehen weiter (128 gegen 130), zahlen sich nur seltener aus.
  - **Vorgabe bleibt V-08**, `WRS_ABLATE=bloc_revolt_capped` schaltet um. Acht Prozentpunkte mehr
    Zeitabläufe sind eine Balance-Entscheidung, keine Fehlerbehebung.
  - ⚠ **Nachtrag auf Nutzerfrage („wird ein Block damit exakt wie ein Einzelspieler gewertet?"):** der
    Deckel griff in der ersten Fassung auch bei **Größe 1**, wenn `1,3 × 1/Spielerzahl > Siegschwelle` —
    also bei **zwei** Spielern, wo er die Linie des Alleinspielers von 65 % auf 60 % zog. Die Kontrolle
    lief mit vier Spielern, wo der Fall gar nicht existiert. Auf `bloc.size() > 1` begrenzt, mit
    Zweispieler-Brett zugesichert und gegengeprüft.
    **Antwort:** beim **Sieg** ja (V-07, dieselbe Schwelle, kombiniert), beim **Aufstand** nein — der
    Block behält 60 % gegen 32,5 % Schonzone. Für den Block fallen Aufstandslinie und Siegschwelle
    allerdings zusammen, der Aufstand wird damit zum Gegenspiel **im Haltefenster**.
  - ⚠ **Nutzerentwurf gemessen und NEGATIV** (`bloc_revolt_allowance`): Block als EIN Spieler gewertet,
    kombinierte Macht gegen den Durchschnitt, minus 5 % je Mitglied. Aufstände bei Verbündeten
    1468 → **5717 (49 % aller)** — die Absicht wird maximal erfüllt. Aber **713 von 800 Spielen enden im
    Zeitablauf (89 %)**, der Kontrollarm ohne Diplomatie liegt bei 78 % — Diplomatie wird damit
    **schädlicher als gar keine**. Geteilte Siege 330 → **22**. Und **RUSH, die einzige Persona ohne
    Diplomatie, wird die stärkste** (0,037 gegen 0,016–0,040); die KI schließt weiter 1766 Pakte und
    zerlegt sich selbst.
    ⚠ **Kein Abstimmungsproblem:** ein Block aus *n* durchschnittlichen Spielern hat als „ein Spieler"
    gerechnet die Dominanz *n* — zwei Durchschnittliche stehen sofort bei 2,0, bevor irgendetwas
    geschehen ist. Der Faktor *n* lässt sich mit 5 oder 15 % nicht auffangen.
    **Der eigentliche Punkt liegt woanders:** ein Alleinsieger überschreitet die Siegschwelle allein und
    zahlt Dominanz 2,4; ein Trio gewinnt mit denselben 60 %, während jedes Mitglied bei 0,8 steht. *Dort*
    ist das Bündnis ein Aufstandsvermeidungsmittel — nicht bei jedem Block überhaupt. Genau das trifft
    der Deckel.
  - **Deckel als Kurve durchgefahren** (Nutzereinwand „die Schutzzone ist mir zu groß"), 800 Spiele je
    Arm, Kontrollarm ohne Diplomatie **626 Zeitabläufe** in allen:

    | Deckel | Paar/Trio ab | Aufstände b. Verb. | geteilte Siege | Zeitabläufe | BALANCED | RUSH |
    |---|---|---|---|---|---|---|
    | V-08 heute | 65 / **97,5** | 1468 (22 %) | 330 | 387 | 0,201 | 0,025 |
    | 60 | 60 / 60 | 2328 (30 %) | 269 | 451 | 0,171 | 0,021 |
    | **55** | 55 / 55 | 2877 (34 %) | 214 | 506 | 0,139 | 0,025 |
    | **50** | 50 / 50 | 3674 (39 %) | 154 | 568 | 0,116 | 0,031 |
    | 45 | 45 / 45 | 4637 (45 %) | 105 | **625** | 0,081 | 0,030 |
    | ein Spieler | 36 / 38 | 5717 (49 %) | 22 | **713** | 0,040 | **0,037** |

    ⚠ **Zwei Kipppunkte:** bei Deckel **45** erreichen die Zeitabläufe den Kontrollarm — Diplomatie
    trägt dann nichts mehr bei. Beim Block-als-ein-Spieler **überholt RUSH** alle anderen — Diplomatie
    wird zum Nachteil. Der Abstand „lohnt sich Diplomatie" fällt monoton: 8,0× / 8,1× / 5,6× / 3,7× /
    2,7× / 1,1×.
  - ✅ **AUSGELIEFERT: Deckel 50 %, absolut** (V-08a, Nutzerentscheidung 2026-08-11).
    ⚠ **Absolut und nicht an der Siegschwelle** — auf Nutzerfrage („das ist für dom60, was ist mit 75
    oder Sieg?"): mit 50 gegen dom60 ist die §7.1-Kopplung ohnehin gelöst, und die übrige
    Aufstandsmechanik kennt die Siegbedingung nicht (die Linie eines Einzelnen ist unter dom60, dom75
    und Conquest dieselbe). Ein Deckel, der sie kennt, wäre der Fremdkörper. Unter Conquest gab es
    bisher gar keinen Deckel — jetzt gilt er dort auch.
    Ausgeliefert reproduziert `hdip-cap-0.50` bitgenau; `WRS_ABLATE=bloc_revolt_uncapped` stellt V-08 her.
  - Ursprüngliche Empfehlung: **Deckel 50** — „ein Block darf nicht mehr als die halbe Galaxis halten", zugleich exakt
    der faire Anteil eines Paares. Aufstände bei Verbündeten mehr als verdoppelt (1468 → 3674),
    Diplomatie noch klar lohnend (3,7×), Zeitabläufe unter dem Kontrollarm. **Offen: welcher Wert.** Ein weicherer,
    `Siegschwelle × 1,15` ≈ 69 %, träfe denselben Fall (Trio 97,5 → 69) und ließe das Paar unberührt.

- **#168 ✅ ERLEDIGT — Schalter gebaut, Lauf durchgeführt, Ergebnis: Richtung ja, Beleg nein.** Was offen bleibt, ist keine Aufgabe mehr, sondern eine bezifferte Entscheidung (18–30 h für einen Beleg) — siehe **#170**. Sieben Ablationsschalter, jeder beidseitig geprüft (Prüfschritt `alli`).
  Der A/B war **nicht startbar**: die fünf Prompt-Änderungen hatten keine Schalter, nur `ally_pressure`
  und `join_return` existierten. Jetzt je einer: `sig_lines` (#148 Einmalzeilen), `trap_outgrown`
  (#148 Urteil), `hold_return` (#157 Halten + PAIRING), `fence_pressure` (#162), `narrowing` (#163),
  `aggressor_mark` (#165), `refusal_mark` (#139).
  ⚠ **Der Test prüft beide Richtungen je Schalter** — ohne ihn muss die Zeile da sein, mit ihm weg. Ein
  Schalter, der nichts tut, macht aus dem Lauf zwei identische Arme, und das Nullergebnis läse sich als
  „die Zeile wirkt nicht". Genau diese Verwechslung hat #156 an `entry_coherence` gekostet.
  ⚠ Die Kontrollhälfte fängt zusätzlich das Brett ab, das den Fall gar nicht auslöst — dann prüft der
  Schaltertest nichts.
  **✅ Lauf durchgeführt (2026-08-13, `docs/sim-runs/ab168-prompt-lines`, 13 h)** — Ergebnis:
  **Richtung ja, Beleg nein.**
  - ⚠ **Ablation verifiziert** in den echten Prompt-Logs: PAIRING 182→0, Halte-Zeile 114→0, `hit-me`
    86→0, `TRAP-outgrown` 79→0, `said-no` 13→0, Einmalzeile 10→0. Ohne diesen Nachweis wäre alles
    Weitere wertlos (die #156-Falle).
  - ⚠ **Zwei der sieben Zeilen hatten in acht Partien keine Gelegenheit** — `fence_pressure` (#162) und
    `narrowing` (#163). Gemessen wurden also **fünf**. `fenced_me_in` trägt in der Heuristik 10 % der
    Kündigungen und kam im LLM-Zweig nie vor.
  - **Gepoolt eindeutig** (je Entscheidung, weil die Partien verschieden lang liefen): `seek_ally`
    4,3 % gegen 9,0 %, `affirm` 29,9 % gegen 20,2 %, `terminate` 0,7 % gegen 1,1 %, Median Paktdauer
    19 gegen 9. Dieselbe Richtung wie die Heuristik nach #160: weniger, überlegter, haltbarer.
  - ⚠ **Je Seed trägt es nicht: 3 von 4** in jede Richtung, nicht 4 von 4. Die Partie ist die Einheit der
    Unabhängigkeit, nicht die Entscheidung. Vorzeichentest bei n=4 liefert für 3:1 nichts (p ≈ 0,63);
    selbst 4:4 wäre erst p = 0,125. Die gepoolte Zahl tragen s42 und s45.
  - ⚠ **Was ein Beleg kostet:** mindestens **6 Seeds je Arm** (6:0 → p = 0,031), besser 8–10, bei ~90 min
    je Partie also **18–30 Stunden**. Die Aufschlüsselung nach einzelnen Zeilen wäre nochmals das
    Fünffache — erst müsste der Bündelbefund stehen.
  - **Nebenertrag für #111:** die Partnerwahl ändert sich zwischen den Armen nicht erkennbar; die
    Optionszahlen dominieren die Doktrin also nicht. Die Frage aus #111 bleibt damit offen, aber die
    billigere Hälfte ihrer Antwort ist ausgeschlossen. Ursprünglich: **Der LLM-Verhaltens-A/B steht seit fünf Prompt-Änderungen aus** — #148 (Einmalzeile bei
  Vertragsschluss + `TRAP-outgrown`), #157 (Ertrag des Haltens), #162 (`fenced_me_in`, Endspiel-Regelwerk),
  #163 (Feld schrumpft), #165 (Angreifer an der Option). Für jede ist die **Häufigkeit des Anlasses**
  gemessen, für keine die **Wirkung am Modell**. Das ist zulässig — die Frage „kommt der Fall vor" ist eine
  Spielmechanikfrage — aber es sammelt sich. ⚠ Der Lauf ist single-slot und kostet Stunden; das
  Ablationsmuster (`WRS_ABLATE`) liegt für jede Zeile bereit. Zusammen mit #111 zu planen, das denselben
  Aufbau braucht.

- **#102 ⚙ Gegenseitige Sichtbarkeit verhandelbar machen — **Stufe 5 VOLLSTAENDIG gebaut** (FUT-49 §7.11/§7.6,
  Stufe 5; begonnen 2026-08-22).
  - **Gebaut (AL-101):** der Term existiert und die Sicht liest ihn. `telemetry_a`/`telemetry_b`, 0–4,
    **einseitig** (§7.6 E2-i); `flip_terms` tauscht sie wie die Zahlungen. Live-Sicht ab Stufe 3.
    Prüfschritt `run_checks.sh tele`, gegengeprüft — er fängt auch eine **vertauschte Richtung**, die
    sonst lautlos bliebe.
  - ⚠ **Vorgabe 3, mit Absicht:** das ist genau, was ein Pakt heute automatisch gibt (AL-53). Der
    Schritt ist damit verhaltenserhaltend — alle 33 Prüfschritte grün, ohne dass sich etwas ändert.
  - ⚠ **Reihenfolge gegenüber §8 getauscht, mit Begründung:** der Plan nennt 5a (Sicht wegnehmen)
    zuerst. Das erzeugt einen Zwischenstand, in dem Bündnisse schlechter sind und es keinen Ersatz
    gibt — nicht sinnvoll messbar. Erst den Term mit verhaltenserhaltender Vorgabe, dann die Vorgabe
    kippen, folgt §8s eigenem Prinzip „erst was nichts an den Regeln ändert".
  - **5a gemessen (als ABLATION, nicht als Vorgabe)** — `docs/sim-runs/thin-pact-102/ANALYSIS.md`,
    200 Partien: Bündnisse werden **nicht seltener** (4,00 → 4,49, p = 0,19), aber die Auflösungen
    brechen um **63 %** ein (1,67 → 0,61, p < 0,0001). Die ganze Differenz steckt in EINEM Grund:
    `outgrows_me` 175 → 31. Das bestätigt #159 direkt — der Pakt schenkt Sicht und erzeugt damit den
    Grund, ihn zu verlassen.
    - ⚠ **Das ist keine Verbesserung, sondern eine Blindheit.** Der Pakt hält, weil der Spieler nicht
      mehr sieht, dass er überflügelt wird; `outgrows_me` war kein Fehlalarm. Ob das ein besseres Spiel
      ergibt, ist eine Design-, keine Messfrage (§9: „ein Playtest, keine Simulation").
    - Geteilte Siege bewegen sich **nicht** (42 → 48, p = 0,48) — dieselbe Kennzahl steht damit zum
      dritten Mal still, nach #178 und der Laufzeit aus Stufe 4.
  - ⚠ **Der erste Anlauf war WIRKUNGSLOS und fiel fast durch.** Der Bündnissatz trug keine `terms`
    (`notice_rounds`/`expires_turn` werden herausgeflacht, der Rest verworfen), also fiel die Sicht
    still auf die Vorgabe zurück. Der Test war grün, weil er den Bündnissatz VON HAND baute — ein
    Fixture kann nicht zeigen, dass der Erzeuger ein Feld vergisst. Aufgefallen ist es nur an der
    Ablation: beide Arme lieferten bis auf die letzte Stelle identische Zahlen. Behoben in BEIDEN
    Schreibern (`game_session.gd`, `main.gd`); der Test fährt jetzt `_hotseat_try_form_group`.
  - **✅ Design-Entscheidung getroffen (Nutzer, 2026-08-22):** die Blindheit ist GEWOLLT — „wenn man
    Sicht nicht vereinbart, merkt man eben nicht, dass man überflügelt wird". Damit ist `outgrows_me`
    kein Nebeneffekt der Sicht, sondern das, wofür man sie kauft: der Nehmende bekommt Frühwarnung, der
    Gebende macht sich durchschaubar. Das dünne Basis-Bündnis bleibt.
  - ⚠ **Reihenfolge daraus:** die Stufe muss SETZBAR sein, bevor die Vorgabe auf 0 kippt — sonst
    verschwindet Sicht aus dem Spiel, statt verhandelbar zu werden.
  - **Gebaut (AL-102): die HEURISTIK setzt beide Stufen.** `AllianceRules.proposed_telemetry(mine,
    theirs)` bildet das Systemverhältnis auf eine geforderte und eine gewährte Stufe ab, mit
    **entgegengesetzten Vorzeichen**: der Kleine fordert am meisten (er wird überflügelt und merkt es
    ohne Sicht nicht) und gewährt am wenigsten (Durchschaubarkeit ist genau das, was dem Partner den
    Grund zum Gehen gibt). Verdrahtet an BEIDEN Vorschlagsstellen — Neuangebot und AL-100-Gegenangebot.
    ⚠ Bewusst **nicht** symmetrisch zu AL-95: dort will der Kleine lang gebunden sein, hier viel sehen.
    Hätte ich sie gleichgesetzt, wäre die zweite Achse nur eine Kopie der ersten.
  - **Gemessen (25 Partien, `--heuristic-diplomacy=1 --allied-victory=1`, Seed 8000):** 136 Pakte, und
    die Stufen streuen entlang der LAGE statt auf einer Konstante zu stehen — 3/2 + 2/3 = 44,1 %
    (ähnlich groß), 1/0 + 0/1 = 44,1 % (einer klar größer), 4/1 + 1/4 = 6,6 % (starkes Gefälle). Damit
    ist die Achse im echten Spiel verhandelt, nicht nur im Test.
  - ⚠ **Dabei ein DRITTER Schreiber aufgefallen:** 5,1 % der Pakte tragen 3/3 — eine Kombination, die
    die Regel nie erzeugt. Sie stammt aus `AllianceRules.blank_terms` (die übrigen Paare einer
    Blockaufnahme, Stufe 3′a). Deren eigene Begründung lautet „der Vorschlagende darf nicht
    diktieren, was zwei andere einander zahlen" — und setzt für Zahlungen darum 0. Für Telemetrie
    setzt sie **nichts** und landet auf der Vorgabe 3, also der großzügigsten Stufe: inhaltlich das
    Gegenteil der eigenen Begründung. **Gehört zu 5a** (dieselbe Frage: was bedeutet eine NICHT
    vereinbarte Stufe), dort mit umstellen auf `TELEMETRY_MIN`.
  - **Neu im Log:** das `formed`-Ereignis trägt jetzt `telemetry_a`/`telemetry_b`. Ohne das war der
    Term nicht messbar — und ein Term, den man nicht messen kann, lässt sich auch nicht abstimmen.
  - **Gebaut (AL-103): der LLM-Zweig kann die Stufen setzen.** `"show"` (was ich zeige) und `"see"`
    (was ich sehen will) in der negotiate-Aktion, GBNF-Sprossen aus den Konstanten erzeugt statt
    literal — sonst kann der Prompt eine Stufe versprechen, die der Parser nicht annimmt. Offene
    Angebote und AL-100-Gegenangebote NENNEN die Stufen auf dem Tisch, richtungsaufgelöst: ohne diese
    Hälfte stimmt das Modell blind zu bzw. wiederholt die vorliegende Stufe (die No-Op-Gefahr aus #178).
    ⚠ Ein FEHLENDES Feld bleibt `TELEMETRY_UNSET` — es zu klemmen machte aus „nichts gesagt" die Stufe
    0 und nähme §7.9 die Ruheposition. Eigener Schalter `WRS_ABLATE=telemetry`, getrennt von `pact_terms`.
  - **Gemessen (qwen-moe, je 3 Partien, Seed 9100, gleiche Bretter):** der Absatz allein im REGELBLOCK
    wirkt **gar nicht** — 0 von 14 Verhandlungen nannten eine Stufe, alle 10 Pakte standen auf der
    Vorgabe. Mit der Zeile AN DER OPTION: 4 von 16 (p = 0,10, Fisher). ⚠ **Aber Nennen ist nicht
    Wählen:** 3 der 4 genannten Stufen sind 3/3, also exakt die Vorgabe; abweichend ist **1 von 16**
    (p = 1,00). Damit ist die Achse im LLM-Zweig **erreichbar, aber praktisch ungenutzt** — dasselbe
    Muster wie #174 bei den Vertragszahlen (30 von 100 gesetzt, davon 27 die Vorgabe).
    - ⚠ **Kein Signifikanzanspruch:** 14 bzw. 16 Verhandlungen sind eine winzige Basis, und LLM-Läufe
      sind nicht paarbar. Das ist ein Richtungssignal für die PLATZIERUNG, kein Wirksamkeitsbeleg.
    - Vor der Deutung ausgeschlossen, dass das Feld gar nicht ankommen kann: eigener Riegel prüft die
      LIVE-Regel `dneg` (nicht die zustandslose Variante), Gegenprobe schlägt fehl wie gewollt. Ohne
      diesen Schritt wäre „totes Feld" von „Modell will nicht" nicht zu unterscheiden gewesen.
  - ⚠ **Der Grammatiktest hätte leer bestanden:** die Sprossen über die GANZE Grammatik zu suchen findet
    `"0"` schon in `int ::= "-"? ( "0" | [1-9] [0-9]* )` und weitere Ziffern in den Fristsprossen. Er
    prüft jetzt die `telv`-Zeile selbst; Gegenprobe mit entfernter Sprosse schlägt fehl wie gewollt.
  - **Gebaut (AL-104): der UI-Schieber, und der MP-Draht.** Je Richtung ein `HSlider` 0–4 mit der Stufe
    als Zahl daneben, in BEIDEN Formularen (Neuangebot, Terme bearbeiten); das Bearbeiten-Formular ist
    richtungsaufgelöst vorbelegt. Ein Schieber statt drei Häkchen, weil die Stufe eine GEORDNETE Größe
    ist — Häkchen ließen eine Skala wie drei unabhängige Rechte aussehen.
  - ⚠ **VIERTE Stelle derselben Bauform:** `game_session._handle_alliance_negotiate` baut die Terme neu
    und ließ die Stufen fallen — der Schieber wäre im Mehrspieler wirkungslos gewesen, und zwar lautlos,
    weil ein Vertrag mit der Vorgabestufe völlig normal aussieht. (Vorher: Bündnissatz,
    `_hotseat_alliance_negotiate`, `blank_terms`.) **Vor dem Ändern die SCHREIBER zählen, nicht die Leser.**
  - **MP-Riegel mit Gegenprobe:** das `diplomacy`-Szenario schickt 1 / `TELEMETRY_MAX` — bewusst keine
    Vorgabewerte, sonst bestünde es auch bei verworfenen Stufen. Ungeprüft zählt als FEHLSCHLAG, nicht
    als stilles Bestehen. Zurückgedrehter Server ⇒ FAIL, wie gewollt.
  - **⚠ `PROTOCOL_VERSION` 13 → 14** — die Stufen reisen in den `terms`.
  - **Gebaut (AL-105): jede Sprosse tut etwas anderes.** Nach §7.6s eigener Tabelle, alles auf
    vorhandene Mechanik abgebildet: 1 = einmaliger Schnappschuss (Besitzer, keine Stärken), 2 = plus
    genaue Werte, 3 = laufende Einsicht, 4 = zusätzlich das Gedächtnis des Partners über DRITTE.
    Die Schnappschüsse altern (`seen_turn` bleibt stehen) — derselbe Zustand, den E2-iii nach Paktende
    ohnehin vorsieht.
  - ⚠ **Stufe 4 darf nie schlechter informieren als keine:** nur STRIKT NEUERE Einträge überschreiben.
    Ohne den `seen_turn`-Vergleich überschreibt der alte Partnerstand frische eigene Aufklärung — die
    höchste Stufe machte den Empfänger blinder, und beim Spielen fiele das fast nicht auf. Gegenprobe
    vorhanden.
  - ⚠ **Der Riegel prüft ALLE FÜNF Sprossen gegeneinander**, nicht 0 gegen 3. Er fand dabei sofort
    einen Fehler in sich selbst: ohne einen DRITTEN Spieler im Szenario sind 3 und 4 nicht
    unterscheidbar, weil Stufe 4 genau aus dem Wissen über Dritte besteht.
  - ⚠ **Reihenfolge-Entscheidung, benannt statt versteckt:** der Merge hängt am Ende der
    Pro-Spieler-Aktualisierung (sechs Aufrufstellen, kein gemeinsamer Durchgang). Folge ist eine
    Asymmetrie von einer Runde — ich bekomme, was mein Verbündeter beim LETZTEN Blick wusste.
  - **Simulation (25 Partien, Seed 8000):** Pakte 5,44 → 4,52 je Partie (p = 0,21, Mann-Whitney),
    Auflösungen unverändert (42 → 41). ⚠ Kein Befund: ab der ersten Divergenz sind die Läufe trotz
    gleichem Seed **nicht gepaart**, und n = 25 trägt diesen Unterschied nicht. Festgehalten als
    „keine auffällige Verschiebung", nicht als Effekt.
  - **Gebaut (AL-106): 5a — der Pakt allein gibt nichts mehr.** `TELEMETRY_DEFAULT` = 0, `blank_terms`
    ausdrücklich auf `TELEMETRY_MIN`. ⚠ **Eine Konstante war zwei Fragen:** „im Angebot nicht genannt"
    und „im Datensatz nicht vorhanden" waren dieselbe Zahl, weil beide 3 waren. Jetzt getrennt —
    `TELEMETRY_LEGACY` = 3 hält die Sicht eines Bündnisses aus einem ALTEN Spielstand, das sie aus dem
    bloßen Bestehen hatte. Beide Hälften einzeln gegengeprüft; als Paar geprüft, weil jede allein
    trivial erfüllbar wäre (überall 0 = alte Stände verlieren lautlos Sicht; überall 3 = 5a wirkungslos).
  - **Speicherformat:** der Round-Trip-Test handelt 1/4 aus (weder Vorgabe noch Legacy) und prüft sie
    nach dem Laden; Terme werden an der Ladegrenze auf `int` koerziert (SV-25-Lehre). Gegenprobe schlägt an.
  - ⚠ **Der erste Messversuch hat NICHTS gemessen — und das ist der Fund.** Beide Arme lieferten bis auf
    die letzte Stelle identische Zahlen bei identischer Stufenverteilung. Ursache ist kein Fehler,
    sondern eine Folge von AL-102: **die Heuristik nennt IMMER beide Stufen**, also wird
    `default_telemetry()` nie befragt und ein Schalter auf der VORGABE ist im Heuristik-Zweig
    wirkungslos. Ich hatte den Schalter vorher verifiziert — aber am Aufruf, den die Sim nie macht.
    - **Folge, festzuhalten:** 5a wirkt nur dort, wo niemand eine Stufe nennt — **LLM-Zweig** (drei
      Viertel der Verhandlungen) und **menschliches Spiel**. Im Heuristik-Zweig ist die Vorgabe toter Code.
    - Der Arm stellt jetzt die alte WELT her statt der alten Vorgabe (`fat_pact` überschreibt auch
      genannte Stufen); verifiziert an beiden Fällen, mit und ohne Nennung.
  - **Messung 5a (2 × 200 Partien, Seed 5000, vorregistriert, Bonferroni p < 0,0125):**
    - **Auflösungen 2,09 → 1,57 je Partie (−25 %), p = 0,0007 — hält.** Das ausgehandelte Regime löst
      seltener auf als die alte Welt mit immer voller Sicht. Dieselbe Richtung wie #159/#160, aber
      **nicht mehr über Blindheit**: die Stufen werden ja verhandelt.
    - Pakte 4,33 → 4,92 (p = 0,037) — **hält der Korrektur NICHT stand**, kein Befund.
    - Geteilte Siege 44 → 59 von 200 (p = 0,19), Alleinsiege 80 → 64 (p = 0,17), Zeitabläufe unverändert
      — nichts davon trägt.
    - ⚠ Erste Auswertung las `winners`/`winner_ids`; das Feld heißt `winner_shared`. Ergebnis war
      **0,00 mit SD 0 in beiden Armen** — eine Kennzahl exakt auf einer Konstante ist verdächtig, nicht
      bestätigend.
  - **5c ✅ gilt — durch die BAUART, nicht durch neuen Code.** `update_system_memory_for_player` schreibt
    nur für SICHTBARE Systeme und nichts löscht Einträge, also bleibt nach Paktende der letzte Stand
    stehen und altert (E2-iii). ⚠ Trotzdem verriegelt: eine Eigenschaft, die niemand HERGESTELLT hat,
    kann jederzeit von jemandem entfernt werden, der nicht weiß, dass sie eine Zusage ist.
  - **5d ⛔ gebaut, gemessen, VERWORFEN.** Eine `telemetry_too_low`-Ablehnung für den eindeutig
    einseitigen Fall (mir die Mindeststufe, von mir mehr).
    - *Als echte Absage:* Pakte 4,92 → 3,71 (p = 0,00001), **alle** Ergebniskennzahlen unbewegt. Reine
      Kosten — die Bauform „ein zu strenger Eingang verletzt nie eine Eigenschaft und kostet alles".
    - *Als Gegenangebot ohne Absage* (widerspricht einmal, nimmt dann an): Pakte kommen zurück, einseitige
      Pakte 51 % → 38 % — aber Auflösungen 1,65 → 2,13 (p = 0,011), und geteilte Siege rühren sich nicht.
    - *Auf der KORRIGIERTEN Grundlage (#186) wiederholt* — die Hoffnung war, dass der Prior die
      einseitigen Angebote ohnehin dämpft und 5d sich erübrigt. Halb richtig: die Grundlinie fiel 57 % →
      51 %, der Auflösungsanstieg blieb unverändert.
    - **✅ Ursache geklärt (2026-08-23, #187) — und mein Befund war zweimal falsch beschrieben.**
      - ⚠ **Es waren nie „mehr Auflösungen".** Gleich viele Pakte enden (798 gegen 745), die
        Lebensdauer steigt sogar leicht (Median 8 → 9): Abläufe −32 %, Kündigungen +30 %. Eine
        **Umschichtung** von „regulär abgelaufen" zu „gekündigt". Die Kennzahl „Auflösungen je Partie"
        war schon falsch gewählt — sie mischt das NORMALE Ende (AL-94, kostet nichts) mit dem Verrat.
      - ⚠ Meine Fristen-Hypothese (kürzere Frist ⇒ Kündigungen werden häufiger fertig) ist **widerlegt**:
        Abstand `terminate_initiated`→`dissolved` ist in beiden Armen Median 5.
      - **Der Mechanismus, gemessen** (`WRS_ABLATE=counter_offer`, 2 × 200 Partien): Gegenangebote
        ERZEUGEN Pakte, 698 → 913, und **praktisch alle Zusatzpakte sind KURZE** (8 Runden: 233 → 449;
        20er und 40er unverändert). Kurze Pakte laufen schnell AB — daher die vielen regulären Enden.
      - **Warum 5d das Gegenteil tat:** 3,6-mal so viele Gegenangebote (1497 gegen 417) und trotzdem
        WENIGER Pakte (855 gegen 913). Entscheidend ist die SEITE der Entscheidung: `term_too_long`
        feuert auf ein Angebot, das sonst ABGELEHNT würde — das Gegenangebot rettet eine verlorene
        Verhandlung. 5d feuerte auf ein Angebot, das sonst ANGENOMMEN würde (die Telemetrieprüfung lief
        erst nach Preis und Laufzeit, also nur auf sonst akzeptablen Angeboten) — es unterbrach eine
        funktionierende Verhandlung.
      - **Regel zum Mitnehmen:** *ein Gegenangebot zahlt sich aus, wenn es eine ABSAGE ersetzt, und
        kostet, wenn es eine ZUSAGE ersetzt.* 5d saß auf der falschen Seite; das erklärt beide Fassungen.
    - **Entschieden:** in dieser Form nicht ausliefern.
  - **✅ Ersetzt durch AL-107: Sicht erkauft LAUFZEIT** (2026-08-23, auf Wunsch des Nutzers umgebaut
    statt weggelassen). Die Stufe wird als PREIS verhandelt, nicht als Bedingung geprüft.
    - ⚠ **Erster Anlauf war WIRKUNGSLOS — beide Arme byte-identisch** (p = 1,00000 durchgehend). Nur die
      Annahmeregel zu ändern konnte nichts bewirken: `proposed_telemetry` gewährte höchstens Stufe 2,
      und weil BEIDE Achsen aus derselben Größenquote kommen, verlangte ausgerechnet der Kleine die
      lange Laufzeit und gab am wenigsten. **Die Kombination „lang gebunden gegen Sicht" kam in 913
      Pakten kein einziges Mal vor.**
    - ⚠ **Damit ist eine Annahme aus §7.6 gemessen widerlegt:** dort heißt es, Laufzeit und Preisgabe
      seien „wirklich verschieden: Zeit gegen Exposition". Als Funktion DERSELBEN Quote waren sie
      dieselbe Variable zweimal — die zweite Achse war eine Umbenennung der ersten, kein Handelsraum.
    - **Umbau in zwei Hälften:** (a) der Kleine GEWÄHRT jetzt Stufe 3 statt 1 — er zahlt für die lange
      Bindung mit Einsicht in sich; (b) ein Angebot, das mir Stufe ≥ 3 gewährt, hebt die
      `term_too_long`-Schranke auf `ALLIANCE_TERM_MAX`. ⚠ Nur nach OBEN, nach der #187-Regel.
    - **Messung (alt gegen neu, je 200 Partien, Bonferroni p < 0,010):** Laufzeit 40 Runden 9 % → 23 %,
      8 Runden 49 % → 27 %, Lebensdauer Median 8 → 11. Pakte 4,57 → 3,85 (p = 0,0039), **Kündigungen
      unverändert** (1,65 → 1,72, p = 0,56) — die längere Bindung erzeugt keinen zusätzlichen Verrat.
      Abläufe 2,35 → 1,67 (p = 0,0007), Kehrseite der Laufzeit.
    - ⚠ **Erste Fassung (Freibrief) war falsch — Einwand des Nutzers, dann gemessen bestätigt.**
      „Als schwacher Spieler kann man Sicht gegen lange Dauer nicht 1:1 durchsetzen, er muss mehr
      Kompromisse eingehen." Die Schranke ganz aufzuheben kostete Pakte (4,57 → 3,85, p = 0,0039) und
      geteilte Siege (0,34 → 0,24, p = 0,069).
    - **Ausgeliefert ist der WECHSELKURS:** die Schranke bleibt, ein langes Angebot wird weiter
      abgelehnt — aber das GEGENANGEBOT wird eine Sprosse großzügiger (kurz → mittel), wenn mir
      laufende Einsicht geboten wird.
      - Sitzt damit auf der Seite, die #187 als tragfähig ausgewiesen hat: das Gegenangebot ersetzt eine
        ABSAGE und erzeugt Pakte; die Annahme aufzuweichen ersetzte eine ZUSAGE und kostete welche.
      - Nutzt die Skala, statt sie zu überspringen — §7.6s „man kann sich in der Mitte treffen".
    - **Messung (2 × 400 Partien, Bonferroni p < 0,010):** Laufzeit 20 Runden 43 % → 65 %, 8 Runden
      49 % → 27 %, **40 Runden unverändert 8 %** (der Schwache setzt sich eben NICHT durch),
      Lebensdauer 8 → 10. Pakte 4,14 gegen 4,46 (p = 0,16), Kündigungen unverändert (p = 0,24),
      **geteilte Siege 0,34 gegen 0,34 (p = 0,95)** — der Rückgang der ersten Fassung ist vollständig weg.
      Gegen den Zustand VOR dem ganzen Umbau: geteilte Siege 0,34 gegen 0,34 (p = 0,84), Pakte
      p = 0,090, Kündigungen p = 0,87 — die Bilanz bleibt, die Bündnisse werden tiefer.
    - Inhaltlicher Grund gegen die strenge Fassung, unabhängig von den Zahlen: §7.6 nennt den beidseitig
      dunklen Pakt ausdrücklich ein gültiges Nichtangriffsbündnis. Die Stufe ist ein **Preis**, kein
      Zutrittskriterium.
    die Schwelle bei 3) · 5c empfangenes Wissen bleibt nach Paktende · 5d Heuristik bewertet den Term ·
    UI-Schieber · GBNF-Enum · Speicherformat · ⚠ **MP-Protokoll** (Terme gehen über die Leitung, also
    `PROTOCOL_VERSION` hoch).
  - Ursprünglich: Heute ist geteilte Sicht
  automatisch (AL-48/AL-49) und nicht Teil der Bedingungen. Als zweiseitige Bedingung wäre sie ein echter
  Preis — „ich sehe dich, du mich nicht" kann man verlangen oder zahlen. Berührt `_get_vision_ally_ids`,
  `serialize_for_player` und AL-23b, ist also **keine Beigabe zum Cliquen-Umbau**, sondern eine eigene
  Stufe. Vom Nutzer als wichtig eingestuft und ausdrücklich nachzuholen.

- **#186 ✅ Größe unbeobachteter Gegner wird geschätzt statt gezählt** (AI-82; Frage vom Nutzer,
  2026-08-23). Wer seine eigene Dominanz kennt, weiß etwas über Gegner, die er nie gesehen hat — das ging
  bisher **nicht** in die Rechnung ein.
  - ⚠ **Die Verzerrung ist einseitig, und das ist der Punkt.** `_seen_systems_of` zählt nur Gesehenes,
    der Nenner der Quote ist die EXAKTE eigene Zahl. Gemessen an 939 Pakten: 527 mal „ich bin der
    Größere" geglaubt, 376 mal wahr; sich zu überschätzen war **elfmal** häufiger als umgekehrt; „ich bin
    der Kleinere" 30 mal geglaubt, 157 mal wahr. Nur 62 % richtig. Gleiche Bauform wie #158 — die
    Kennzahl driftet im NENNER.
  - Das erklärt einen Befund aus #102 nachträglich: dass 44 % aller Pakte auf „einer klar größer"
    landeten, war kein Spielzustand, sondern der Messfehler.
  - **Schätzer:** unerklärte Masse (Gesamt − eigene − erinnerte) × beobachteter Rivalenanteil, verteilt
    nach **Unkenntnis** `1/(1+gesehen)`. Der Anteil kommt aus dem Gesehenen statt aus einer Konstante,
    korrigiert sich also im Spielverlauf selbst — Neutrale werden dadurch nicht den Rivalen zugeschlagen.
  - ⚠ **Nur legitimes Wissen:** Kartengröße ja, `all_systems[i].owner_id` ist Grundwahrheit und tabu.
    Der Riegel fährt dieselbe Karte zweimal mit UMGEDREHTER Grundwahrheit; ändert sich das Ergebnis,
    schummelt der Schätzer. Neuer Prüfschritt `prior` (34 Schritte).
  - **Zwei Fehlversuche, beide gemessen statt geraten:**
    - *v1, gleichverteilt:* Auflösungen 1,57 → 2,94. Ursache: Verbündete sind gut sichtbar, bekamen aber
      trotzdem geschätzte Masse.
    - *v2, gewichtet, überall:* 2,52 — nur ein Siebtel des Weges zurück. **Meine Erklärung trug also
      nicht**, und der Rest kam von der Aufrufstelle, nicht von der Formel.
  - **v3 (ausgeliefert): Schätzung nur am EINGANG**, `outgrows_me` benutzt weiter das Gesehene. Passt zu
    Stufe 5: wer keine Sicht gekauft hat, kann seinen Partner nicht beurteilen — die Unsicherheit ist der
    Preis, kein Rechenfehler.
  - **Messung (2 × 200 Partien, Seed 5000, 5d in beiden Armen aus):** Treffer 62 % → 70 %
    (p = 0,0007 je Partie), Verzerrungsfaktor 11,2 → 2,2. Pakte 4,92 → 4,57 (p = 0,26), Auflösungen
    1,57 → 1,65 (p = 0,58), geteilte Siege (p = 0,39) — **keine Nebenwirkung**.
  - ⚠ **Zwei eigene Auswertungsfehler in einer Sitzung, beide „Feld angenommen statt nachgesehen":**
    geteilte Siege über `winners` statt `winner_shared` (Ergebnis: 0,00 mit SD 0 in beiden Armen), und
    der Kündigungsgrund über `dissolved` statt `terminate_initiated` — `dissolved` trägt **kein**
    `terminated_by`, der Fallback nahm blind `player_a`. Die korrigierte Zahl kehrte die Aussage um
    (23 % vs 26 % → 68 % vs 82 %).

- **#187 ✅ `formed` trägt Laufzeit und Frist** (Diagnose-Lücke, 2026-08-23). An genau dieser Lücke ist
  die Ursachensuche zu 5d hängengeblieben: ohne die Vertragszahlen im Log liess sich nicht
  unterscheiden, ob ein Arm mehr Pakte KÜNDIGT oder nur weniger regulär ABLAUFEN lässt. Dieselbe
  Begründung wie bei den Telemetriestufen — was das Log nicht trägt, lässt sich nicht diagnostizieren.
  Beide Schreiber (`main.gd`, `game_session.gd`).

- **#188 ✅ Telemetrie hat einen EIGENEN Eingang — die zweite Achse ist real** (AL-102 revidiert;
  Nutzerfrage, 2026-08-23).
  - ⚠ **Der Befund zuerst:** `proposed_contract` und `proposed_telemetry` hingen an DERSELBEN
    Größenquote. Die vier verhandelten Zahlen hatten damit nur **drei** mögliche Kombinationen — die
    Telemetrie war keine zweite Achse, sondern eine Umbenennung der ersten. §7.6 begründet sie
    ausdrücklich damit, Laufzeit und Preisgabe seien „wirklich verschieden: Zeit gegen Exposition";
    das traf auf die gebaute Fassung nicht zu.
  - **Kandidaten gemessen (198 Entscheidungen, instrumentierter Lauf):** *Unkenntnis über den Partner*
    streut INNERHALB jedes Größenzweigs über den vollen Bereich (Quartile 0,00-0,67 / 0,00-0,50 /
    0,00-0,33) — echte zweite Dimension. *„Sammle Kräfte"* ist flach über die Zweige (9/19/11 %,
    r = −0,02). ⚠ **Bedrohung fällt aus:** „hat mich angegriffen" und „defensiv" sind bei **0 %** der
    Bündnisentscheidungen aktiv, weil die KI Angreifern gar keinen Pakt anbietet — mein erster
    Kandidat existierte nur in meinem Kopf.
  - **Neue Regel:** fordern ← Unkenntnis (≥0,5 → Stufe 4, ≥0,15 → 3, sonst 1); gewähren ← eigene
    Verwundbarkeit (Angriffsvorbereitung → 0, sonst 3). Telemetrie ist ihrem Wesen nach die
    Information, die FEHLT.
  - **Messung (2 × 400 Partien, Bonferroni p < 0,0125):** Stufenkombinationen 7 → 12, **Laufzeit­
    verteilung unverändert** (8/20/40 Rd: 27/65/8 % → 30/63/7 %) — genau das beweist die Entkopplung.
    Pakte 4,14 → 3,87 (p = 0,082), geteilte Siege 0,34 → 0,32 (p = 0,76) — beides unbewegt.
  - ⚠ **Kündigungen 1,61 → 1,91 (p = 0,0057)** — das vorab benannte Risiko trat ein. Aber sie sind
    **genauso gut begründet**: `outgrows_me` zu 78 % gegen 77 % wirklich überflügelt, und von den 135
    ZUSÄTZLICHEN Kündigungen sind 113 berechtigt (84 %, über der Grundrate). Die KI kündigt nicht
    wahllos häufiger, sie merkt häufiger zu Recht, dass sie überflügelt wird.
  - Riegel gegen Rückfall: die Regel wird zweimal mit DERSELBEN Größenlage aufgerufen, einmal blind und
    friedlich, einmal allwissend und angriffsbereit. Kommt dasselbe heraus, hängt sie wieder an der
    Größe; die Ablation `size_telemetry` fällt genau dort durch.

- **#189 ✅ Der LLM-Prompt lehrte eine überholte Regel** (AL-103 erweitert; Nutzerfrage, 2026-08-23:
  „profitiert der LLM-Pfad schon von all den neuen Rechnungen?").
  - **Antwort war nein — und teilweise schlimmer als nein.** Stand vor dem Fix: Vorgabe 0 ✅ (aus der
    Konstante formatiert) · Sprossen 1/2/4 ⚠ nur halb erklärt · AL-107 (Sicht erkauft Laufzeit) ❌ gar
    nicht erwähnt · AL-102 ❌ **der Prompt erklärte die alte, größengesteuerte Fassung** („the WEAKER
    side wants a high see, the STRONGER side needs little warning") · AI-82-Schätzer ❌ nicht benutzt.
  - ⚠ **Ein Prompt, der eine überholte Regel erklärt, ist schlimmer als einer, der schweigt** — das
    Modell befolgt sie. Dazu behauptete der Vertragsabsatz noch, Laufzeit und Frist seien „the only
    terms where you and the partner want OPPOSITE values"; seit Stufe 5 falsch.
  - **Behoben:** Sprossen einzeln benannt (Schnappschuss / exakt / live / plus Dritte), Maßstab auf
    UNKENNTNIS umgestellt, AL-107s Preis genannt, Alleinstellungssatz korrigiert. Die Zahl selbst reist
    als `unseen=NN%` AN DER OPTION — `size>=Xx` sagt nur DASS beschnitten wurde, nicht um wie viel, und
    das Modell kann es nicht ausrechnen (#175-Lehre).
  - **Riegel:** prüft, dass der Absatz „IGNORANCE" nennt, die Sprossen unterscheidbar erklärt, die
    Vorgabe aus `TELEMETRY_DEFAULT` formatiert und `unseen=` in der Optionszeile steht.
  - **✅ Nachgezogen in #190** (siehe unten).

- **#190 ✅ Der LLM bekommt dieselben Zahlen wie die Heuristik** (AL-98/AL-103 erweitert, 2026-08-23).
  - **Punktschätzung NEBEN der Schranke:** `size>=Xx` (was sicher ist) plus `size~Xx` (AI-82s
    Erwartungswert) plus `unseen=NN%`. ⚠ Nicht statt der Schranke — AL-98s Begründung bleibt gültig,
    aber die Korrektur beim Modell liegen zu lassen war willkürlich, seit die Heuristik eine gemessen
    bessere Schätzung hat (Treffer 62 % → 70 %). Beide Zweige entscheiden jetzt aus denselben Zahlen.
  - **Eigene Verwundbarkeit:** `YOUR EXPOSURE` im Zustandsblock, aus `buildup_mode`. Sie kam im Prompt
    ÜBERHAUPT nicht vor — seit AL-102 hängt daran, wie viel Sicht gewährt wird, der LLM-Zweig konnte
    die halbe Regel also gar nicht anwenden.
  - Beide Zusätze mit Gegenprobe verriegelt: fehlt eine, schlägt der Riegel an.
  - ⚠ **Das ist eine Struktur-Aussage, keine Wirkungs-Aussage.** Ausdrücklich so vom Nutzer abgegrenzt:
    „was daraus gemacht wird, steht auf einem anderen Papier."
  - **Verifikationslauf (qwen-moe, 3 Partien, 348 Züge, Seed 9100):** **0 % Heuristik-Rückfall** — die
    Prompt- und Grammatikänderungen brechen nichts. Das war der Zweck des Laufs.
  - Nebenbefund, **nicht als Wirkung geführt:** 20 von 23 Verhandlungen (87 %) nennen eine Stufe, über
    6 verschiedene Kombinationen; 10 Pakte auf 5 verschiedenen Paaren. Vorher 0 von 14 bzw. 4 von 16.
    ⚠ **Der Vergleich ist nicht sauber:** zwischen den Messungen hat sich die VORGABE geändert
    (3/3 → 0/0), „Stufe genannt" bedeutet also nicht dasselbe — heute ist jede Nennung eine echte
    Entscheidung, damals war 3/3 die Ruheposition. Dazu 23 Verhandlungen als Basis und nicht paarbare
    LLM-Läufe. Ein belastbarer Vergleich bräuchte beide Prompt-Fassungen unter derselben Vorgabe.

# Offene Tests

> Stand 2026-07-29: **keine offenen.** Alles über die Leitung oder headless Erreichbare deckt
> `./run_checks.sh` ab (17 Schritte); die vier verbliebenen UI-gebundenen Prüfungen (#1, #4, #6, #8)
> wurden am 29.07. manuell gefahren und sind positiv — siehe Erledigt #91.

# Balance — offene Entscheidungen

- **#9** **Schild-MECHANIK zahlt sich nicht aus** (2 unabhängige Tests, 2026-07-21): (1) Heuristik-Fortress mit/ohne
  Schilde exakt 20,0%/20,0% (p=1.000, slot-rotiert 160/Arm). (2) LLM mit vollem FUT-40-D-Feature
  (selektiv/Support-Bonus/Ketten): Sieger baute in 3/4 KEINE Schilde, 0 Überquerungen + 0 zerstörte Flotten
  über 4 Spiele, `shield_break` = Sterne fielen trotz Schild, Feature erzeugte Timeouts. Nicht das KI-Finden
  ist das Problem, sondern die Mechanik. OPTIONEN: (a) Mechanik stärken (Attrition/Blockade/Support-Bonus
  hochziehen) — echte Balance-Arbeit; (b) als schwaches Werkzeug akzeptieren; (c) über Game-Config abschalten
  (geht schon: SP-Setup/MP-Lobby ShieldsRow + classic-Preset). Memory: `project_fortress_shields_worthless.md`.
  ⚠ „Bauer verlieren" startpositions-konfundiert (n=4, Warden fix Slot 2 → Rotation nötig für Kausalität).
- **#10** FUT-46 Balance-Shift: **gemessen** (FUT-46 §7 S2, 640 Spiele, gepaarte Seeds, seq→sim): Balanced
  26,4→26,1, Rush 29,2→30,2, Economy 24,5→24,2, Fortress 19,1→**17,7**, Timeout 0,8→1,9 %. In
  BALANCE-ANALYSE **§18 nachgetragen** (2026-07-22) und als aktuelle Referenz markiert; §16 trägt jetzt
  einen Überholt-Hinweis. **Offen bleibt nur noch die Fortress-Frage — und die ist mit diesem Lauf NICHT
  entscheidbar:** ob er slot-rotiert war, ist nirgends vermerkt, `run_sim_parallel.sh` rotiert nicht von
  selbst, und nach §17a erzeugt eine feste Taktikreihenfolge ±6 pp allein aus der Slot-Zuordnung. 1,4 pp
  liegen darunter. Wer Fortress anfassen will, braucht vorher einen slot-rotierten Lauf (4 zyklische
  Reihenfolgen × N Spiele, gepaart über (Rotation, Seed)).
- **#96 ✅ FUT-49 Bündnisökonomie — inhaltlich abgeschlossen** (2026-08-23). Alle drei Säulen gebaut und
  gemessen: **Punktewertung 3/1/0** (Stufe 2), **Laufzeit als Verhandlungsachse** (Stufe 4, #174),
  **Telemetrie als Währung** samt dünnem Basis-Bündnis (Stufe 5, #102 — AL-101 bis AL-107). Dazu aus der
  Serie: der Größenschätzer (#186/AI-82) und die Entkopplung der beiden Verhandlungsachsen (#188).
  **Nicht Teil davon und weiter offen:** nur noch #97 (Rangliste über Partien hinweg, braucht Konten
  und Authentifizierung). Die Konfundierungsprüfung aus #120 ist am 2026-08-23 gefahren und
  abgeschlossen — Ergebnis: die Druckzeile wirkt nicht, der frühere Beleg war konfundiert.
  Ursprünglich: **FUT-49 Bündnisökonomie** (`FUT-49-BUENDNISOEKONOMIE-PLANUNG.md`, Entwurf 2026-07-30) — großer
  Punkt, aus der Diskussion nach #45/#95. Kern: **Punktewertung 3/1/0** (Alleinsieg 3, geteilter Sieg 1)
  macht denselben Ausgang für Starke und Schwache verschieden wertvoll und erzeugt das Korrektiv aus
  BALANCE §15 ohne Sonderregel; **Laufzeit** wird die Verhandlungsachse mit gegenläufigem Interesse
  (Starker will kurz, Schwacher lang); **Telemetrie als Währung**, was das Basis-Bündnis auf Nichtangriff
  verdünnt, weil geteilte Sicht heute gratis mitkommt und damit nie ein Zugeständnis ist. Belege für die
  Ausgangslage: Bündnisse bilden sich in JEDEM Spiel bis Runde ~5,5, 0 Ablehnungen über alle Läufe, und
  der geteilte Sieg ist heute *leichter* als der einsame (gleiche Schwelle auf die Summe beider). **Grundentscheidungen gefallen (§7, 30.07.):** 3/1/0; Bündnisse werden **Blöcke** — Beitritt mit
  Zustimmung aller Mitglieder, damit fällt der Ein-Pakt-Deckel; Punkte gelten schon innerhalb einer
  Partie als KI-Zielfunktion. Tiebreaker = **seltener
  ausgelöscht worden** (Zähigkeit, nicht Aggression — konsistent mit FUT-43; füllt das „nichts mehr zu
  spielen"-Loch von reinem 3/1/0 und macht defensive Bündnisse des Schwachen rational). Braucht die
  Tabelle aus #97, ist innerhalb einer Partie wirkungslos. **E2 entschieden:** Telemetrie ist **eine geordnete, einseitig gewährte Stufe 0–4** (0 keine …
  3 live-exakt, 4 plus Gedächtnis über Dritte), nicht zwei Achsen — Stufe und live/Schnappschuss fallen in
  dieselbe Skalarzahl „wie viel Preisgabe" zusammen, während Laufzeit × Preisgabe wirklich orthogonal ist.
  Empfangenes Wissen bleibt nach dem Pakt stehen (das gibt der Währung Zähne). **Das Basis-Bündnis verliert
  AL-53 (geteilte Sicht)** — bewusst, damit die Währung überhaupt existiert.
  > ⚠ **KORREKTUR (2026-08-10): von den „drei offenen Dingen" waren zwei längst erledigt.** §7.1
  > (Schwellenskalierung) wurde am 31.07. entschieden — keine Skalierung, kein Mindestbeitrag — und ist
  > als **V-07** umgesetzt. §7.8 (Rebellion) ist als **V-08** umgesetzt; offen war dort nicht die
  > Existenz, sondern die **Wirksamkeit** → **#169**. Es bleibt §7.7, und auch das nur als Vorbedingung
  > von Stufe 5 (#102); der Plan hat sich in §8 selbst auf Weg 1 festgelegt. **Faktisch besteht #96 aus
  > Stufe 4 (Laufzeit, ungebaut) und Stufe 5 (#102).**

  Ursprünglich: ⚠ **Damit sind alle Entscheidungen gefallen, aber drei Dinge offen:** die Schwellenskalierung nach
  Blockgröße (§7.1), die **Heuristik-KI** — sie lehnt nach AI-70 jeden bezahlten Term ab, verliert also die
  Sicht und kann sie nicht zurückkaufen (§7.7, drei Wege, keiner entschieden) — und die **Rebellion**
  (§7.8): der Aufstands-Check rechnet rein individuell, `alliances` kommt darin **gar nicht** vor. Damit ist
  ein Bündnis schon heute ein Werkzeug zur Aufstandsvermeidung, und mit Blöcken würde die Hauptbremse des
  Spiels gegen genau die neue Struktur wirkungslos. Vorschlag: Schwelle gegen die Blockmacht, Risiko je
  Mitglied nach Anteil gewichtet. Sieg und Rebellion müssen dieselbe Antwort geben, ob ein Block eine
  Einheit ist.
  Mit AL-53 ziehen Requirement **und** der Prüfschritt `run_checks.sh blip` um, statt rot zu werden. Umsetzung **gestaffelt** nach §7.5, je eine Messung dazwischen.
  **§3.1:** mit Ablaufdatum bleibt die Kündigung nötig (Verrat ist eine Frage des Zeitpunkts, gemessen:
  gebrochen wird bei Dominanz 1,34–1,92), wird aber vom *normalen Ausgang* zum **Bruch** — und ihr Preis
  existiert schon: `notice_rounds` ist ein verhandelter Term mit UI (SpinBox 1–50) und beidseitiger
  Bindung (AL-23a). Es fehlt nur das Ablaufdatum, gegen das sie Bedeutung bekommt, und eine KI, die sie
  variiert statt immer `5` zu senden. „Unkündbar" fällt als lange Frist gratis heraus.
  **§7.9:** jeder neue Term-Slot wird reflexhaft gefüllt — diese Sitzung hat es zweimal gemessen, und der
  Entwurf fügt drei hinzu (Laufzeit, Telemetrie-Stufe, Richtung). Prüfkriterium ist die **Begründung**,
  nicht die Häufigkeit. Entwarnung aus demselben Lauf: haltende Bündnisse verlängern die Partien **nicht**
  (49,8 / 51,5 / 50,0 Runden im Mittel über die drei Arme — der gegenteilige Eindruck kam von Seed 42 allein).
  **§6 ist eine eigene, unabhängige Baustelle: die Wahrnehmung der KI.** Die Geometrie steckt schon im
  Prompt, nur als Koordinatentabelle — es fehlt die Verdichtung, nicht die Information (kein FoW-Risiko,
  reine Umformung). Eine echte Lücke gibt es: `_draw_universe_border()` zeichnet die Universumsgrenzen
  für den Menschen ab Runde 1 und nebelunabhängig, die KI kennt nur ihre *eigene* bekannte Ausdehnung —
  „ich sitze in der Ecke" ist damit unausdrückbar. Billigster Einzelgewinn im ganzen Dokument.
  ⚠ Das Ereignis-Gate aus #95 wird davon größtenteils überflüssig — eine verhandelte Laufzeit liefert den
  natürlichen Entscheidungsmoment, den das Gate künstlich herstellt. Gate deshalb **nicht weiter ausbauen**.
- **#175 ✅ Die LAGE an die Kandidatenoption stellen, damit die Laufzeit verhandelt wird** (AL-97,
  2026-08-17; Folgebefund → #176). Folge aus #174s LLM-Messung. Der Kanal steht (AL-96: Grammatik, Prompt, Parser), aber das Modell setzt
  die Laufzeit in nur 30 % der Vorschläge und schreibt dann zu 90 % die Vorgabe hin; die LANGE Stufe wurde
  in 8 Partien nie gewählt. Beim Wählen steht an der Option nichts über die Laufzeit — außer der Zeile mit
  dem blockfesten Termin, und **genau die wird zitiert**. Das ist zum vierten Mal die Form aus
  #115/#120/#123: der Fakt existiert, steht aber nicht dort, wo entschieden wird.
  - Vorschlag: an der Kandidatenzeile die **Größenordnung** nennen (wie viele Systeme halte ich, wie viele
    hält der Kandidat — die Zahlen, aus denen `proposed_contract` seine Stufe zieht), **nicht** eine
    Empfehlung. §7.13: ein Urteil filtert, ein Score rankt — und ranken hieße, die Persona zu ersetzen,
    die hier gerade auseinanderlaufen soll (warlord kurz, merchant lang).
  - **Gebaut:** `mine<N>sys` + `size<X>x` in `partner_situation` (wirkt damit auch an der ANGEBOTS-Zeile,
    wo dieselbe Entscheidung von der anderen Seite ansteht), und an der Kandidatenzeile die Nennung der
    beiden Felder samt Ruhestellung — als `elif` zur blockfesten Zeile, damit nie beides zugleich
    dasteht („ist deins" und „wird ignoriert" wäre ein Widerspruch am Entscheidungspunkt).
    Ein Schalter für beide Hälften: `WRS_ABLATE=pact_position`.
  - **Messung ✅ (`docs/sim-runs/pact-position-175`, 8 Partien, 1088 Entscheidungen, ~8 h).**
    ⚠ **Ungepaart** gegen den archivierten #174-Lauf; ohne Sampling-Seed (**#173**) ist nur ein krasser
    Unterschied lesbar — deshalb war Q1 die Hauptfrage.
    - **Auf §7.9s Kriterium kippt es:** Argumente **für eine gewählte Länge 0 → 25**, Füllquote im
      Rohtext 30 % → **61 %**, Erwähnungen 8 % → **32 %**. Das Modell reproduziert §3s Logik fast
      wörtlich („Short term (8) to allow quick exit if solo win becomes viable", „Short notice (5) allows
      betrayal later"). Damit ist die Zahl **Entscheidung statt Reflex**.
    - **Persona-Divergenz in der vorhergesagten Richtung:** warlord fragt KURZ in 32 % der Vorschläge,
      merchant in 15 %.
    - ⚠ **Q1 bleibt praktisch negativ: 0 → 1.** Und der Grund ist nicht der Prompt: über 98
      Kandidatenzeilen zeigt die Option den Betrachter zu **79 % als klar größer** und nur zu **6 % als
      klar kleiner** (Median 0,30×); alle 14 zuordenbaren Entscheidungen lagen im Feld „ich bin größer".
      §3s „der Schwache will lang" beschreibt eine Lage, die an der Option jede sechzehnte Gelegenheit
      vorkommt — dieselbe Struktur, die auf der Heuristik-Seite AL-84s Boden erzeugt.
    - **0 von 10 Kündigungen** nennen die Restlaufzeit (vorher 0 von 6). §3s Folgerung, das
      #95-Ereignis-Gate werde überflüssig, ist damit **im zweiten Lauf** nicht belegt. Gate bleibt.
    - ⚠ Der Größenvergleich selbst wird in **1 von 102** Begründungen zitiert (#115-Vergleichswert:
      5,1 %). Die naheliegende Lesart ist, dass die **Nennung der Felder** gewirkt hat, nicht die
      Größenangabe — mit einem Arm nicht trennbar.
  - ⚠ Zweitfrage aus demselben Lauf: `term_too_long` (AL-95) kann gegen den LLM gar nicht feuern, weil er
    nie LANG anbietet. Die Regel wirkt heute ausschließlich unter Heuristiken — kein Fehler, aber ihre
    gemessene Wirkung (~10 % geteilte Siege) betrifft damit nur den Heuristik-Tisch.
- **#176 ✅ `size<X>x` war nebelverzerrt und sagte es nicht** (AL-98; die `TRAP-outgrown`-Folge bleibt offen) (Befund aus #175s Messung). Der Zähler ist
  nebelbegrenzt (`seen<N>sys` — nur Gesehenes), der Nenner nicht (`mine<N>sys` — eigene Systeme sind
  vollständig bekannt). Das Verhältnis ist damit systematisch nach „du bist größer" verzerrt: Median
  **0,30×** über 98 Kandidatenzeilen, und die Lage „ich bin klar kleiner" erscheint in **6 %** — genau die
  Lage, in der §3 die LANGE Laufzeit vorsieht, die deshalb tot bleibt.
  - **Das ist AL-83 an neuer Stelle** („der Verbündete ist nicht gewachsen — er ist sichtbar geworden":
    21 % zu klein gesehene Partner am Eingang, `known == true` in 99 % am Ausgang). `TRAP-outgrown` liest
    dieselbe verzerrte Zahl seit jeher; #175 hat sie nur zum ersten Mal **hingeschrieben**.
  - **Billigste ehrliche Reparatur:** die Verzerrung benennen (`size0.3x(seen)`), nicht verstecken — es
    entsteht dadurch keine neue Information, und AL-82 hat bei `bloc_share` dieselbe Verzerrung
    ausdrücklich dokumentiert statt korrigiert. Dort sind aber **beide** Seiten des Bruchs nebelbegrenzt,
    hier nur eine — das ist der Unterschied, der es hier zu einem Fehler statt zu einer Konvention macht.
  - ✅ **Vorfrage beantwortet, und die Antwort ist deutlich** (Sonde über dieselben 98 Kandidatenzeilen
    des #175-Laufs, `per_turn.systems` als Wahrwert — kein neuer LLM-Lauf nötig):

    | | gesehen (was im Prompt steht) | wahr |
    |---|---|---|
    | Median-Verhältnis | **0,30×** | **1,00×** |
    | „ich bin klar größer" | 79 % | 29 % |
    | „ähnlich groß" | 15 % | 45 % |
    | **„ich bin klar kleiner"** | **6 %** | **27 %** |

    Der Kandidat wird in **91 von 98 Fällen (93 %) zu klein gesehen** — 171 gesehene gegen 392 wirkliche
    Systeme, das Modell sieht also **44 %** des Gegenübers. Es ist **kein** Kartenbefund: die Lage, in der
    §3 die lange Laufzeit vorsieht, kommt in Wahrheit in **27 %** der Gelegenheiten vor, der Prompt zeigt
    sie in 6 %.
  - ⚠ **Damit ist es größer als #175.** `TRAP-outgrown` (AL-80) schwellt auf **derselben** verzerrten Zahl
    bei 1,6×: gesehen erreichen 6 % der Bretter die Schranke, wahr 27 %. Das Urteil verfehlt also grob
    drei Viertel der Lagen, die es verurteilen soll — und dasselbe gilt für `outgrows_me` der Heuristik am
    **Eingang** (AL-83 hat das für den Ausgang gemessen: dort `known == true` in 99 %).
  - **✅ Umgesetzt (AL-98, 2026-08-17):** das Verhältnis steht als **untere Schranke** an der Option —
    `size>=0.3x`. Kostet zwei Zeichen, erfindet nichts (Weglassen macht die Zahl zu klein, nie zu groß)
    und nimmt ihr die falsche Genauigkeit. ⚠ Keine Theorem-Behauptung: `known_systems` ist **Gedächtnis**,
    ein als ihres erinnertes, längst verlorenes System könnte die Zahl prinzipiell nach oben ziehen — das
    Weglassen überwiegt aber deutlich (93 % zu klein, 7 % exakt, **0 von 98** zu groß).
  - **⚠ Offen und ausdrücklich als BALANCE-ENTSCHEIDUNG stehengelassen: `TRAP-outgrown`.** Präzise
    nachgerechnet (Schranke 1,6× **und** Boden +2 Systeme, dieselben 98 Zeilen):
    | | feuert |
    |---|---|
    | auf **gesehenen** Zahlen | 6 von 98 (6 %) |
    | auf **wahren** Zahlen | 26 von 98 (27 %) |
    | **verfehlt** | **20 von 26 = 77 %** |
    | **falsch positiv** | **0** |
    Das ist genau die Form, die eine untere Schranke garantiert: das Urteil ist **korrekt, aber
    unvollständig**. Die Schranke zu senken kauft Abdeckung gegen Korrektheit — eine Balance-Frage, keine
    Reparatur, und darum nicht von mir entschieden. Dasselbe gilt für `outgrows_me` am **Eingang** der
    Heuristik (AL-83 hat die Verzerrung am **Ausgang** gemessen, dort `known == true` in 99 %).
  - **Messung des Prompt-Effekts steht aus** und ist bewusst **zurückgestellt**: die Frage („wählt das
    Modell jetzt öfter LANG?") ist dieselbe wie in #175 und ohne gepaarte Läufe nur bei krassem
    Unterschied lesbar. Sie gehört in den ersten gepaarten A/B, sobald **#173** den Server-Cache
    steuerbar hat (`--slot-save-path`). Am Verhalten der Heuristik ändert AL-98 nichts — sie liest keinen
    Prompt.
- **#177 ✅ `TRAP-outgrown` verurteilte einen Zug, der sich auszahlt** (Folge aus #176; Entscheidung mit
  dem Nutzer am 2026-08-17 getroffen). Aus der 77-%-Verfehlung wurde beim Nachmessen eine ganz andere
  Frage: **ist die „Falle" überhaupt eine?**
  - **Gemessen, 1600 Spiele, nur Spieler, die irgendwann um Faktor ≥2,5 kleiner waren als ein anderer —
    gleiche Gelegenheit, unterschiedliche Entscheidung:**

    | der kleine Spieler | n | eliminiert | Endsysteme | geteilter Sieg | Alleinsieg |
    |---|---|---|---|---|---|
    | **schließt Pakt mit dem Riesen** | 541 | **46 %** | 1 | **11 %** | 0,4 % |
    | schließt ihn nicht | 3928 | 29 % | 2 | 5 % | 1,1 % |

    Er stirbt öfter **und verdoppelt seine Siegchance**, praktisch nur über den geteilten Sieg (59 von 61).
    Nach der 3/1/0-Wertung: **0,121 gegen 0,083 erwartete Punkte** — der Pakt ist dem Kleinen rund 46 %
    mehr wert. Genau §3s Geschäft: Lebensdauer gegen Anteil am Sieg.
    ⚠ **Kein Zufallsexperiment** — wer unterschreibt, ist womöglich ohnehin bedrängter. Richtung über
    4469 Spielerfälle aber eindeutig.
  - **AL-80s Begründung trägt nicht mehr.** Sie lautete „ein Grund zu gehen ist ein Grund, nicht zu
    unterschreiben" — aber **AL-84** hat dem Ausgang genau diese Reaktion auf einen *immer schon* großen
    Verbündeten weggenommen (der Vorsprung muss seit Vertragsschluss gewachsen sein). Das Verdikt
    spiegelte also eine Ausgangsregel, die es so nicht mehr gibt.
  - ⚠ **Damit dreht sich #176s Befund um:** dass der Nebel das Verdikt auf 6 statt 27 % drückt, war kein
    Defekt, sondern ein Glücksfall. Die Abdeckung zu erhöhen hätte einen einträglichen Zug **häufiger**
    verboten.
  - **✅ LLM: Verdikt entfernt.** Ersatz ist nichts Zusätzliches — `size>=<X>x` (AL-98) ist derselbe Fakt
    als **Größenordnung**, und §7.13 sagt, dass ein Aufruf mit Vorliebe genau das werden muss. Dieselbe
    Bewegung wie AL-88, wo `hit-me<N>x` bewusst Magnitude statt Veto ist. Der Schalter `trap_outgrown`
    ist mit ausgemustert; `run_checks.sh situ` prüft jetzt die **Abwesenheit** des Verdikts.
  - **✅ Heuristik: umgestellt (AL-99, Entscheidung des Nutzers).** `WRS_ABLATE=no_entry_size_veto` lässt `outgrows_me` **nur am Eingang**
    weg, Ausgang und alle anderen Gründe unberührt. Zwei Arme × 1600 Spiele, slot-rotiert.
    ⚠ Das ist die **zweite Ausnahme** von AL-76 („der Eingang fragt die Ausgangsregel selbst"), und
    Ausnahmen davon sind der Anfang von Drift — die Begründung steht darum im Code: der Ausgang hat diese
    Regel für einen immer schon großen Verbündeten gar nicht mehr, also spiegelt der Eingang hier keine
    Ausgangsregel, sondern eine eigene, die AL-76 nie gedeckt hat.
    **Ergebnis:** Absagen 1824 → 0, Pakte 4241 → 4819, **geteilte Siege 265 → 296**, Alleinsiege
    202 → 172 — entschiedene Partien, Zeitabläufe, Spiellänge und RUSH-Kontrolle stehen still. Das Veto
    verwandelt also Alleinsiege in geteilte, es entscheidet keine zusätzlichen Partien.
    - ⚠ **Umgesetzt an anderer Stelle als gemessen, und die Gegenprobe hat den Unterschied gefunden.**
      Der Messarm verwarf das *ganze* Ergebnis, sobald `outgrows_me` als erster Grund zutraf, und
      verschluckte damit jeden **späteren** Grund. Ausgeliefert ist die Änderung in `_lead_is_real` —
      dort fragt der Eingang die Ausgangsregel wörtlich (ohne Vorgeschichte kein Wachstum), die Prüfung
      läuft weiter, und es kommen 93 `fenced_me_in`-Absagen dazu. Etwas strenger, sachlich richtiger,
      **neu gemessen statt hochgerechnet**.
    - ⚠ **Der Deckungs-Wächter in `cons` hat sofort zugeschlagen:** mit dem Baseline-tragenden Brett wurde
      `outgrows_me` unerreichbar. Zu Recht — das Raster konnte „der Verbündete ist gewachsen" gar nicht
      darstellen und lief bisher über AL-84s Fallback ohne Baseline. Jetzt gibt es einen zweiten
      Durchlauf **nur für die Deckung**, mit einer Baseline von VOR dem Wachstum.
  - **Vorregistrierte Fragen:** (1) Wieviele Pakte kommen dazu, und mit welchem Größenverhältnis?
    (2) Bewegt sich die Zahl der geteilten Siege — das ist die Kennzahl, an der der Zug hängt?
    (3) Kontrolle RUSH (diplomatiefrei) und Spiellänge. (4) Steigt die Eliminationsrate der Kleinen, also
    zahlt die Heuristik den gemessenen Preis auch wirklich?
- **#178 ✅ Gegenangebote gebaut (AL-100) — der Handel funktioniert, das Ergebnis bewegt sich nicht**
  (Frage des Nutzers, 2026-08-17; gebaut und gemessen 2026-08-22).
  - **Gebaut, beide Zweige:** die Heuristik antwortet auf ein zu langes Angebot mit dem **eigenen**
    `proposed_contract` statt mit `cancel`; im LLM-Zweig fiel der Partner bisher BEDINGUNGSLOS aus den
    Optionen, sobald eine Verhandlung mit ihm lief (`if in_neg: continue`) — jetzt bleibt er, wenn wir
    am Zug sind, und die Optionszeile weist das Gegenangebot samt der Terme aus, die auf dem Tisch
    liegen (sonst wiederholt das Modell sie und erzeugt einen No-Op).
  - Beides behält #143s Bedingung: wer zuletzt bot, muss warten. Dazu **höchstens ein Gegenangebot je
    Seite und Verhandlung**; der Merker liegt im `ai_state` (kein neues Feld an der Verhandlung, also
    weder Speicherformat noch Protokoll) und wird ausdrücklich über die Rundengrenze getragen — sonst
    wäre die Grenze wirkungslos, die Bauform von AL-63 (#105).
  - **Messung** (`docs/sim-runs/counter-offer-178/ANALYSIS.md`): 200 Partien, beide Arme aus derselben
    Quelle über `WRS_ABLATE=counter_offer`, slot-rotiert, Einheit ist die Partie.
    - **Kriterium erfüllt:** **101 Pakte (25,2 %) mit geänderten Termen** gegen 21 (6,6 %). Der Zuwachs
      insgesamt (+84) entspricht fast genau der Differenz dieser Pakte (+80).
    - Pakte je Partie **3,16 → 4,00** (p = 0,0067), Abbrüche 737 → 520.
    - **Entwurfsgefahr ausgeblieben:** abgelaufene Verhandlungen unverändert (p = 0,93); Pakte nicht
      brüchiger (Auflösungsquote 44 % → 42 %).
  - ⚠ **Aber die geteilten Siege stehen still: 39 → 42, p = 0,78** — bei 27 % mehr Pakten. Mehr
    Bündnisse heißt nicht mehr gemeinsame Siege. Denselben Bruch zeigte #160, wo erst die
    Eingangs-Grundlinie das Ergebnis bewegte (262 → 341), nicht die Zahl der Verhandlungen.
  - ⚠ **Folge für Stufe 5, ausdrücklich festgehalten:** §7.5s Staffelungsregel („erst messen, ob EINE
    Achse vernünftig bespielt wird") ist damit beantwortet — sie WIRD bespielt, und es ändert am
    Ergebnis nichts. Dass eine ZWEITE Achse es tut, ist danach weniger wahrscheinlich, nicht mehr.
    Stufe 5 bleibt möglich, braucht aber eine bewusste Begründung als Mechanik-Ausbau statt der
    Erwartung, die Punktewertung zu bewegen.
  - ⚠ **Zwei Messfehler auf dem Weg**, beide gefunden und dokumentiert: der erste Lauf lief ohne
    `--allied-victory` (geteilte Siege strukturell unmöglich, und der KI fehlte der Bündnisanreiz), und
    das Kriterium war zunächst über `negotiation_id` verknüpft, während `formed` eine `alliance_id`
    trägt — das ergab „0 von 433" und hätte den Mechanismus für wirkungslos erklärt.
  - Ursprüngliche Fassung: **Vor Stufe 5** einzuordnen, siehe unten.
  - **Die Engine kann es vollständig.** Eine Verhandlung ist ein stehender Datensatz; ein Angebot an ein
    Paar mit offener Verhandlung ist ein **Update** (#144), ein GEÄNDERTES Angebot löscht alle
    Zustimmungen, ein unverändertes tut nichts. Laufzeit 10 Runden
    (`ALLIANCE_NEGOTIATION_TURNS`). Der Mensch hat dafür „Edit Terms" in der Diplomatie-UI.
  - **Beide KIs benutzen es praktisch nicht** — gemessen: Heuristik **585 Updates auf 24 982**
    Verhandlungen (**2,3 %**), gemischter Tisch 6 auf 173 (3,5 %).
    - **Heuristik:** `_compute_diplomacy_actions` Phase B kennt nur `approve` und `cancel`; ein
      Gegenvorschlag existiert nicht. Zusätzlich sperrt `has_pending_outgoing` jeden neuen Vorschlag,
      solange irgendeine eigene Verhandlung offen ist (#143).
    - **LLM:** `diplomacy_id_sets` bietet `negotiate` nur `if allow_new and not has_pending_outgoing` —
      wer zuletzt an einer Verhandlung gedreht hat, verliert den Kandidaten aus den Optionen. Die 6
      Updates entstanden nur, weil die **Gegenseite** zuletzt dran war.
  - **Woher die Sperren kommen:** aus #143/#144. Unter simultaner Auflösung (FUT-46) schrieben zwei KIs
    einander die Verhandlung endlos um, ohne je zu unterschreiben (290 Zustimmungen, 247 Updates, **null**
    Bündnisse). Die Sperre hat das behoben **und das Feilschen gleich mit abgeschafft** — eine
    Vorsichtsmaßnahme, die zu grob geraten ist.
  - **Vorschlag, gezielter:** ein Gegenangebot nur als **Antwort** erlauben, also wenn
    `last_modified_by != pid`. Das ist genau die Bedingung, die Phase B schon fährt, und schließt das
    Ping-Pong weiter aus (wer zuletzt bot, muss warten).
    - Heuristik: statt `cancel` mit `term_too_long` (AL-95) das **eigene** `proposed_contract` gegenbieten
      — die Regel dafür existiert seit Stufe 4 bereits.
    - LLM: der Kandidat erscheint wieder, aber die Optionszeile muss sagen, dass es ein **Gegenangebot**
      ist und was gerade auf dem Tisch liegt (die OFFER-Zeile trägt die Terme seit AL-96). Sonst
      wiederholt das Modell dieselben Terme und erzeugt einen No-Op.
    - ⚠ **Entwurfsgefahr, vorher benennen:** zwei Heuristiken mit gegenläufigen Wünschen könnten sich bis
      zum Verhandlungsablauf gegenseitig überbieten. Grenze nötig (höchstens ein Gegenangebot je Seite je
      Verhandlung), und die 10-Runden-Frist ist nur die zweite Sicherung, nicht die erste.
  - **⚠ Reihenfolge: VOR Stufe 5 (#102).** §7.6 begründet die Telemetrie-Stufe damit, es bleibe „**eine
    Zahl gegen eine Zahl** (Stufe gegen Laufzeit), also ein **echter Handel**". Ein Handel braucht
    mindestens einen Rückweg. Ohne Gegenangebot wären es zwei Felder, die eine Seite ausfüllt und die
    andere nur annehmen oder ablehnen kann — und §7.5s Staffelungsregel („erst messen, ob EINE Achse
    vernünftig bespielt wird") wäre mit einer zweiten Achse beantwortet, bevor die erste verhandelbar ist.
  - **Prüfkriterium**, wenn gebaut: nicht die Zahl der Updates (die steigt trivial), sondern ob ein
    Gegenangebot **zu einem Abschluss führt, den die erste Fassung nicht bekommen hätte** — also Pakte,
    deren Terme sich zwischen Start und Abschluss geändert haben.
- **#179 ✅ Modelltest Qwen3.8-27B (dicht, Q6_K) gegen Qwen3-A3B-35B (MoE)** — auf Wunsch des Nutzers,
  2026-08-18. Nur **ein** Entscheidungsmodell passt gleichzeitig ins VRAM, also sequenziell; das
  Chat-Modell auf :8002 blieb oben, damit genau eine Variable wechselt.
  ⚠ Kein Codeänderungsbedarf: llama.cpp **ignoriert das `model`-Feld** (nachgemessen) und stolpert nicht
  über `chat_template_kwargs`.
  - **1. Determinismus: WIDERLEGT — und meine Erklärung aus #173 gleich mit.**

    | max\|Δ\|, spielgroßer Prompt | Wiederholungen | gieriger Text verschieden |
    |---|---|---|
    | **Qwen3.8-27B (dicht)** | **0,052 / 0,387** | **2 von 3** |
    | Llama-3.3-70B (dicht) | 0,0045 / 0,0039 | 0 von 3 |
    | Qwen3-A3B (MoE) | 0,10–1,06 | — |

    „Dicht statt MoE" war **nicht** die erklärende Variable — das neue dichte Modell ist hundertmal
    verrauschter als das dichte 70B. Warum die Llama-Installation stabil ist, bleibt **ungeklärt**.
    **Operative Regel:** Reproduzierbarkeit ist eine Eigenschaft des konkreten Modells samt Installation
    und muss **je Modell** gemessen werden — die Sonde kostet zwei Minuten. LM-97 und die Notizen sind
    korrigiert.
  - **2. Geschwindigkeit: ~4,5× langsamer.** 61 s je Spielerzug (Stage 1+2) gegen ~13,5 s beim MoE,
    gemessen über 17 Züge. Folge: ein voller gemischter Tisch **~27 h statt 5,5 h** — das trifft jede
    künftige LLM-Messung, nicht nur diesen Test.
  - **3. Qualität: läuft sauber, Aussage steht aus.** 0 Fallbacks, Grammatik greift, Begründungen zitieren
    die vorberechneten Werte („S4 (estDef6) and S13 (estDef15) are too strong to take this turn").
    Kurzprobe (2 Partien × 40 Runden) läuft; ⚠ n=2 trägt statistisch nichts, die Einheit ist die Partie.
  - **3b. ⚠ Mein Befund aus Partie 1 war falsch und ist zurückgezogen.** Dort: 0 Diplomatie-Aktionen,
    80× `seek_ally: false` bei 111 angebotenen Kandidatenzeilen — ich hatte „das Modell macht keine
    Diplomatie" berichtet. **Partie 2: 34 Aktionen und mehr Territorium als das MoE.** Partie-spezifisch,
    nicht modell-spezifisch. Die Bedingung dafür hatte ich vorher benannt; sie ist eingetreten.
    Über beide Partien: Territorium 5,63 gegen 5,34, Diplomatie 34 gegen 64 Aktionen — **auf n=2 kein
    behauptbarer Unterschied**. 0 Fallbacks, Grammatik sauber.
  - **Ergebnis (Stand 2026-08-18): offen, und es hängt an EINER noch fehlenden Zahl.**
    ⚠ Mein erstes Urteil („kein Wechsel", `docs/sim-runs/qwen38-probe-179`) beruhte darauf, dass
    Reproduzierbarkeit **nirgends** zu haben sei. Das gilt nicht mehr: **spekulatives Dekodieren geht nur
    mit dem neuen Modell** (Nutzer, 2026-08-18) — beim MoE ist `--spec-type` nicht ohne Weiteres möglich.
    Damit steht ~90 % Reproduktion je Aufruf gegen ~3,2× Messkosten.

    | | MoE (Qwen3-A3B) | Qwen3.8-27B + spec |
    |---|---|---|
    | s je Spielerzug | ~13,5 | ~43 |
    | Logit-Abweichung, spielgroß | bis 1,06 | **0** |
    | Reproduktion je Aufruf | **ungemessen** | ~90 % |
    | gepaarte Einzelentscheidungen | ? | möglich |
    | Spielstärke / Diplomatie | ununterscheidbar bei n=2 | ununterscheidbar |

  - **⚠ Die fehlende Zahl ist die Reproduktionsrate des MoE — und sie kostet zwei Minuten.** Ich habe beim
    MoE nur **Logit-Abweichungen** gemessen, nie die **Ausgabe-Reproduktion**. Δ bis 1 nat legt eine
    niedrige Rate nahe, aber das ist eine Vermutung. Zehn identische Anfragen mit gleichem Seed, Cache je
    vorher geleert, verschiedene Ausgaben zählen — **sobald das MoE wieder geladen ist, vor jeder weiteren
    Modellentscheidung.**
    - Rate hoch (≳70 %): Einzelentscheidungs-A/B geht auch dort → das MoE gewinnt über die Geschwindigkeit.
    - Rate nahe null: der dichte Weg ist der **einzige** zu gepaarten Messungen, und dann sind 3,2 % …
      3,2× Messkosten der Preis dafür.
  - **Warum das mehr wert ist, als es klingt:** ein Einzelentscheidungs-A/B braucht **gar keine Partien** —
    es spielt archivierte Prompts erneut ab. 200 Bretter × 2 Varianten sind ein paar Stunden statt eines
    8-Partien-Laufs, und es beantwortet genau die Fragen, die #176 und #178 mangels Paarung offenlassen
    mussten.
  - **Nebenfund, der beide Modelle betrifft → #180.**
  - **⚠ NACHTRAG 2026-08-18: das dichte Modell wurde beschleunigt (`--spec-type draft-mtp`) — nachgeprüft.**
    - **Grammatik hält** (gültiges JSON, `finish_reason: stop`) — spekulatives Dekodieren und GBNF
      vertragen sich hier.
    - **Tempo: 42,4 / 44,6 s je Spielerzug** gegen vorher 61 s, also ~1,4×. ⚠ Der zweite Wert entstand auf
      **freier** Maschine und ist der langsamere — die Bandbreitenkonkurrenz war nicht der Engpass.
      Gegenüber dem MoE (~13,5 s) bleiben ~3,2×.
    - **Arithmetik jetzt reproduzierbar:** Vorwärtspass-Sonde `max|Δ| = 0` für kurze wie spielgroße
      Prompts (vorher 0,05–0,39 auf demselben Modell).
    - **Der Partie-Replay scheitert trotzdem: 0 von 24.** Prompts der ersten Runde identisch, Antworten
      nicht — der Unterschied entsteht in der Erzeugung.
    - **Auflösung: es ist eine RATE, kein Faktor.** 10 identische Anfragen (gleicher Seed, Cache je
      vorher geleert): **9 von 10 gleich** → ~90 % je Aufruf, **0,9²⁴ ≈ 8 %** für eine ganze Partie.
    - ⚠ **Eigener Fehler, wert festgehalten zu werden:** ich habe Grammatik, `cache_prompt` und
      Promptlänge nacheinander als Ursache geprüft — mit je **einem** Vergleich. Bei 10 % Kippchance ist
      das ein Münzwurf; zwei meiner Zwischenergebnisse widersprachen sich dann auch prompt („Grammatik
      bricht es" / „Grammatik hält"). **Bei sporadischen Effekten zuerst die Rate messen, dann Faktoren
      trennen.**
    - **Was es praktisch ändert:** gepaarter **Partie**-Replay bleibt unerreichbar; ein gepaarter
      Vergleich auf **Einzelentscheidungen** wird möglich, weil das Rauschen durch Wiederholung
      bezifferbar ist. Das wäre der Weg für #180 und #178.
- **#180 ✅ `negotiate` bei `seek_ally: false` stirbt lautlos — behoben (LM-98, 2026-08-19)**
  (Nebenfund aus #179). Das Modell gibt einen Vorschlag aus und antwortet im selben Objekt „ich suche
  keinen Verbündeten"; #112 macht `seek_ally` bindend, der Parser setzt `allow_new = false` und **verwirft
  die Aktion, ohne dass irgendetwas zurückkommt**.
  | T ≤ 40 | ausgegebene `negotiate` | davon verworfen |
  |---|---|---|
  | Qwen3.8 rot1 | 12 | **10 (83 %)** |
  | MoE rot0 | 10 | 2 (20 %) |
  | MoE rot1 | 12 | 4 (33 %) |
  Über die MoE-Läufe rund **27 %** aller Vorschläge — eine Aktion, die das Modell für getan hält, und aus
  der es nie etwas lernt. **Die Bindung selbst ist richtig** (#112 wollte „unabhängig bleiben" als
  *Antwort* erzwingen); falsch ist, dass die Grammatik den Widerspruch zulässt.
  - **Reparatur mit Präzedenzfall:** `_diplo_rules` macht die falsche Typ/Id-Paarung schon heute
    **unerreichbar** statt sie hinterher zu verwerfen. Hier geht dasselbe, weil `seek_ally` im
    Wurzelobjekt **vor** `diplomacy` steht: `allypart` verzweigt in „false → Liste ohne `negotiate`" und
    „true → mit". Kostet keine Serveränderung und keinen zweiten Aufruf.
  - **✅ Gebaut:** die Wurzel verzweigt auf `seek_ally` — der `false`-Zweig trägt `diplons`, dieselbe
    Aktionsliste **ohne** `negotiate`; der `true`-Zweig die volle. Der Parser-Check bleibt als
    Zweitsicherung für alle grammatikfreien Pfade.
    - ⚠ **Beim Bauen prompt hineingelaufen:** `diplons` unbedingt oben angehängt referenzierte `dactns`
      auch dort, wo es keine negotiate-freie Alternative gibt. Eine **unaufgelöste Regel macht die GANZE
      Grammatik ungültig** — jeder Zug wäre still in die Heuristik gefallen, und es sieht nach allem aus,
      nur nicht nach einem Grammatikproblem (dieselbe Klasse wie der Unterstrich im Regelnamen). Jetzt
      wird `diplons` **pro Zweig** gesetzt.
    - **Neuer Dauerwächter** in `run_checks.sh term`: über drei Grammatikzustände muss **jede
      referenzierte Regel definiert** sein. ⚠ Meine erste Gegenprobe war wertlos — ich hatte `dactXX`
      eingesetzt, und die Regex `[a-z][a-z0-9-]*` kürzt das auf `dact`, das **existiert**. Mit
      kleingeschriebenem Namen schlägt der Wächter an. *Gegenproben brauchen selbst eine Gegenprobe.*
  - ⚠ **Vor der Messung klären, was das Kriterium ist:** nicht „mehr Pakte" (trivial), sondern ob die
    zusätzlich *durchkommenden* Vorschläge zu Abschlüssen führen — und ob `seek_ally: true` dadurch
    häufiger wird, was die eigentliche Absicht von #112 war. Das Instrument dafür ist
    `tools/decision_ab.py` (#181), nicht ein Partienlauf.
- **#182 ✅ Schnappschuss-Replay: eine Runde aus festem Zustand, zwei Schichten** (Wunsch des Nutzers,
  2026-08-18/19: „können wir auch schon die snapshot Variante vorbereiten? das können wir auch später
  immer noch als Schnelltest für die Absicherung von Release verwenden" — und dann: „Dann muss es aber
  auch eindeutig sein und nicht Persona getrieben, das soll ja am Ende nicht nur aus der Heuristik
  sondern insbesondere aus dem LLM Zweig kommen.").
  - **Die Zweiteilung ist der ganze Punkt.**
    - **Schicht A — `--replay-orders`:** die Züge kommen als DATEN aus einer eingefrorenen Datei. Es
      läuft **keine KI**, also ist der Goldwert persona-frei und misst ausschließlich die ENGINE
      (Kampf, Produktion, Rebellion, Bündnisauflösung, Sieg). Das ist der Release-Riegel
      (`run_checks.sh snap`). Strukturell garantiert, nicht nur gemessen: `compute_ai_decisions` wird
      auf diesem Pfad nie aufgerufen; drei `WRS_ABLATE`-Varianten bestätigen es.
    - **Schicht B — ohne die Option:** die Züge kommen von der KI. **Der LLM-Zweig gehört ausdrücklich
      dazu** — `AiTactic.LLM` läuft über `execute_turn_async`, dieselbe Verzweigung wie im normalen
      Lauf. Das ist eine MESSUNG, nie ein Goldwert: für das LLM wäre einer ohnehin unmöglich
      (Reproduktion 0 von 10 auf echten Brettern, #173).
  - **Abgenommen wurde nicht „es läuft", sondern: erzeugt der Replay dieselben Züge wie die
    Originalpartie in genau dieser Runde?** Das hängt nicht am Kampf-Zufall und ist darum der scharfe
    Test. Ergebnis nach vier Reparaturen: **T10 und T20 exakt identisch** (Spieler, Quelle, Ziel,
    Jäger, Bomber).
  - ⚠ **Vier Fehler, die diese Prüfung gefunden hat — und die der Augenschein alle durchgelassen hätte:**
    1. **Der Schnappschuss stand am falschen Punkt der Runde.** Die Zeile lag „vor der Auflösung", was
       stimmte — aber hinter den Daueraufträgen und hinter PHASE 1+2. Die Züge der Runde waren also
       schon erteilt UND angewandt. Der Replay fragte die KI nach einer Runde, die sie bereits
       entschieden hatte: Garnison verplant, Flotten unterwegs, **null Flottenbefehle bei allen vier
       Spielern**. Das sah zwei Stunden lang nach einem KI-Fehler aus. Jetzt ganz am Rundenanfang, und
       nachgewiesen: Schnappschuss bei T == `per_turn` T−1, exakt.
    2. **⚠ Erinnerte Zahlen kamen als Float zurück — und das ist KEIN Werkzeugfehler, sondern ein
       Spielfehler.** JSON kennt eine Zahl; `fighter_count: 26` wird 26.0. Die KI unterscheidet an
       **sieben** Stellen mit `x is int`, ob sie eine Feindstärke KENNT oder nur `"?"` erinnert. Ein
       Float ist kein int — also galt nach **jedem Laden** die ganze erinnerte Lage als unbekannt, und
       die KI rechnete mit ihren Ersatzwerten (5 Jäger, 0.0). Still, ohne Meldung, in jedem geladenen
       Spielstand und jeder MP-Synchronisierung. → SV-25.
    3. **Der Replay verletzte FUT-46s gather↔apply-Trennung**: er wandte je Spieler sofort an, also
       entschied p1 gegen ein Brett, auf dem p0s Flotten schon abgeflogen waren.
    4. **Der Zugsatz war unvollständig und nicht round-trip-fähig**: `patrol_orders` fehlte (eine
       eingefrorene Fixture hätte die Patrouillen still verloren — im Vergleich fällt das nicht auf,
       weil **beide Seiten dieselbe Lücke** hätten), und `JSON.stringify` macht aus dem Vector2-Wegpunkt
       den String `"(385.9, 488.9)"`, der erst beim ANWENDEN auseinanderfliegt, nicht beim Schreiben.
  - **Zwei weitere Vakuum-Fallen geschlossen:** der Simulator endete unbedingt in `quit(0)` — ein
    Abnahmeschritt, der immer 0 zurückgibt, besteht auch dann, wenn er nichts geprüft hat. Und der
    Ausgang hing an den Aufbau-Argumenten (`--map=small` → 180 Jäger, ohne → 186), weil der Aufbau vor
    dem Laden Zufall verbraucht; jetzt wird nach dem Laden neu geseedet (SIM-12).
  - ⚠ **Was der Replay NICHT kann:** die Originalauflösung bitgenau nachbilden. Der Kampf-Zufallsstrom
    steht nicht im Spielstand. Reproduzierbar sind die ZÜGE (exakt) und der Replay in sich (gleicher
    Seed → gleiches Ergebnis) — und genau das braucht ein Goldwert.
  - ⚠ **Gemessen wird EINE Runde.** Ein Zug, der kurzfristig verliert, kann langfristig richtig sein;
    das entscheidet dieses Werkzeug nicht.
  - **Requirements:** SIM-10 (Zeitpunkt), SIM-11 (die zwei Schichten), SIM-12 (Reseed), SIM-13
    (vollstaendiger, round-trip-faehiger Zugsatz), SIM-14 (`--expect` + Exit-Code), SV-25 (int-Typen),
    SV-26 (Kampfmeldungen im Spielstand).
  - **Fixture:** `tools/fixtures/snap_s1000_t20.json` mit ZWEI eingefrorenen Zugsätzen auf demselben
    Brett — `orders_s1000_t20.json` (Heuristik) und `orders_llm_s1000_t20.json` (LLM-Zweig, Persona
    warlord), je mit eigenem Goldwert. Beim Prüfen läuft **kein Modell und keine KI**; der zweite Satz
    bringt Engine-Fläche, weil das LLM andere Ziele angreift (201 statt 196 Jäger). Der Goldwert ist bei einer Balance-Änderung **bewusst** neu zu setzen, mit
    Begründung im Commit — er ist kein Rauschen, das man wegdrückt.
  - **Schicht B ist gefahren (2026-08-19, llama3.3):** `tools/snapshot_ab.py` legt jedem Modell
    DIESELBEN 12 eingefrorenen Bretter vor (4 Seeds × Runde 8/16/24, `docs/sim-runs/snapshot-ab/`),
    slot-rotiert mit Persona als lateinischem Quadrat. 46 Entscheidungen, 43 min.
    - ⚠ **Die naheliegende Kennzahl war wertlos.** Die Gültigkeit der GEPARSTEN Züge ergab exakt
      100,0 % in jeder Aufschlüsselung — weil `LlmAiController` einen Vorschlag genau dann verwirft,
      wenn Quelle nicht eigen / Ziel nicht angreifbar / Quelle belegt / zu wenig Schiffe. Wer den
      Zugsatz auszählt, misst den **Parser**. Ersetzt durch `tools/snapshot_raw.py`, das den ROHTEXT
      liest und zählt, was vorgeschlagen wurde und was durchkam. Gegenprobe: akzeptiert == die
      `fleet_orders` der Engine in allen 45 Läufen, die Regeln sind also exakt nachgebildet.
    - **Befund llama3.3:** 63 Vorschläge, **58 akzeptiert (92,1 %)**, **5 verworfen (7,9 %) —
      ausnahmslos „Quelle gehört dem Spieler nicht"**. Kein unbekanntes Ziel, kein Selbstangriff.
      3 von 45 Runden ohne einen Zug. Median 35,5 s je Entscheidung.
    - ⚠ **Der Rückfall verfälscht jeden Modellvergleich.** Der Controller fällt bei JEDEM Fehler
      still auf die Heuristik zurück; eine Runde lief in einen 900-s-Timeout und stand danach in den
      Ergebnissen, als hätte das Modell entschieden. Das dreht die Messung um — ein **langsameres**
      Modell sähe besser aus, weil die Heuristik einspringt. Der Treiber liest den Marker jetzt aus
      `llm_eval.jsonl`, beide Auswertungen schließen solche Runden aus und benennen sie.
    - ⚠ Persona-/Slot-Tabellen liegen bei, sind mit n=10–12 aber **Kontrolle, kein Befund**.
    - Offen: dieselbe Messung für qwen-moe und qwen3.8 (je ein Modellwechsel, ein Aufruf).
  - **✅ erledigt für vier Modelle** (gemma dense, gemma MoE, qwen-moe, qwen3.8) — Auswertung in
    `docs/sim-runs/snapshot-ab/ANALYSIS.md` §6. Kernbefund: die Annahmequoten unterscheiden die
    Modelle NICHT (alle Fisher-p ≥ 0,063 auf der Einheit Entscheidung), die **Aktivität** schon
    (qwen-moe 2,40 Vorschläge je Entscheidung gegen 1,81, p = 0,0063 — es schlägt nie null vor).
  - ⚠ **Muse-Glimmer-30B ist in diesem Aufbau NICHT messbar** (Vorprobe 2026-08-21, voller Durchgang
    nicht gefahren): es erzeugt immer einen Denkblock — `--reasoning off/--reasoning-budget 0` greifen
    bei diesem Modell nicht —, und **mit** GBNF-Grammatik antwortet der Server mit HTTP 500
    („does not match the expected peg-native format"). Jede Runde fiel still auf die Heuristik zurück.
    Das Lauf-Log zeigte dabei plausible „Flotten=5, gültig=5/5" — **nur der gestern eingebaute
    Rückfall-Marker deckte auf, dass keine einzige Zahl vom Modell stammte.** Messbar erst, wenn das
    Reasoning tatsächlich aus ist.
  - ⚠ **Stufe 2 des `decision-ab`-Strangs ist eingestellt** (Entscheidung des Nutzers, 2026-08-21):
    ihr eingefrorener Satz kann LM-100 nicht tragen, und gemma setzt unter freiem `int` jede ID auf
    `-1` — der Lauf misst dort den Platzhalter. Der Schnappschuss-Strang übernimmt die Zugqualität.
    **Stufe 1 bleibt gültig** (keine System-IDs in ihrer Grammatik) und misst die Doktrin.
  - Offen: `run_checks.sh snap` deckt eine Runde eines Bretts ab. Ein zweiter Schnappschuss aus einer
    Partie mit Stationen und aktiven Schildlinien würde mehr Engine-Fläche treffen (→ #183 bei Bedarf).

- **#184 ✅ ⚠ Die KI stand nach JEDEM Laden ohne Zustand da — eine Zeile, jahrelang unbemerkt** (SV-27,
  gefunden 2026-08-21 aus EINER `-1` in 109 Vorschlägen des qwen-moe-Modellvergleichs).
  - `nemesis_id = eid` über `attacker_history`: nach dem JSON-Round-Trip ist der Schlüssel ein
    **String**. Die Zuweisung an ein `int` warf, `_compute_combat_derived_state` brach ab und lieferte
    `{}`, `_build_state` scheiterte darauf an `cds["force_ratio_history"]` und gab **selbst `{}`**
    zurück. Ergebnis: die KI bekam einen **völlig leeren Zustand** — keine eigenen Systeme, kein
    Gedächtnis — in jedem geladenen Spielstand und jeder wiederaufgenommenen MP-Partie.
  - **Warum es nie auffiel:** die Zuweisung wird nur erreicht, wenn ein Angreifer die Nemesis-Schwelle
    (> 2) überschreitet. Auf dem Fundbrett traf das genau einen von vier Spielern — p2 hatte `{"1": 2}`
    und lief normal, p3 hatte `{"0": 3}` und war blind. Alle **benachbarten** Schleifen derselben
    Funktion sichern längst mit `int(str(k))` ab, mit Kommentar zum JSON-Round-Trip; diese eine nicht.
  - **Der Weg dorthin war eine Kette von sechs widerlegten Vermutungen** — Serialisierung, Typ von
    `owner_id`, Überschreiben von `owned`, früher Ausstieg, verrutschtes Argument, Grammatikloch. Jede
    klang plausibel, jede fiel bei der nächsten Messung. Entschieden hat es erst das **Lesen der
    Fehlermeldung**: `SCRIPT ERROR … ai_controller.gd:644`. Die stand die ganze Zeit im Log.
  - **Riegel:** `run_checks.sh state` (`tools/build_state_test.gd`) fährt denselben Aufruf mit int- und
    mit String-Schlüsseln und prüft zusätzlich, dass die Schwelle überhaupt überschritten wird —
    sonst bestünde er, ohne die Zeile je zu erreichen. Gegengeprüft: mit wieder eingebautem Fehler rot.
  - **Folge für die Messungen — ausgezählt:** je **1 von 46** Entscheidungen (2,2 %) bei gemma dense,
    gemma MoE und qwen-moe, und zwar **dasselbe Brett und derselbe Slot** (`snap_s4000_t24`, Slot 3).
    Der Modellvergleich ist damit **nicht verzerrt** — alle drei sind identisch betroffen. Die drei
    Entscheidungen selbst sind unbrauchbar (die KI entschied aus dem Leeren) und wären bei Gelegenheit
    nachzumessen; an den Quoten (91,2 / 82,9 / 86,2 %) ändert eine einzelne Entscheidung nichts.

- **#183 ✅ Grammatikleck: die Wurzelregel endete auf `ws`, das Modell hörte nie auf** (LM-99, gefunden
  beim Vorscreening von gemma-4-31B am 2026-08-19).
  - `ws ::= [ \t\n]*` ist unbegrenzt, und `ws` steht an **jeder Fuge** der Grammatik — an jeder darf das
    Modell beliebig lange Leerraum erzeugen, nur das Token-Limit beendet den Zug. llama und qwen setzen
    von sich aus EOS und fielen nie hinein.
  - ⚠ **Mein erster Anlauf war unvollständig und sah trotzdem nach Erfolg aus:** ich entfernte nur das
    `ws` am ENDE der Wurzelregel; die erste Entscheidung danach lief in 78 s statt 678 s. Der nächste
    Leerraumblock saß einfach eine Fuge weiter innen (hinter `},` im attacks-Array), und Entscheidung 3
    brauchte wieder 615 s. **Ein Loch zu stopfen genügt nicht, wenn die Regel selbst unbegrenzt ist.**
    Behoben durch `{0,10}` an `ws`; begrenzte Wiederholung vorher gegen den Server geprüft.
  - **gemma fiel jedes Mal hinein:** Stufe 2 dauerte **614 s** statt 3–9 s und lieferte **18 526 Zeichen,
    davon 99,2 % Leerraum** — das eigentliche JSON waren 250 Zeichen. Nach der Reparatur: **13,9 s und
    250 Zeichen**, also 44× schneller.
  - ⚠ **Rückwirkend erklärt es den llama-Ausreißer aus #181**: die 56 925-Zeichen-Antwort mit 300
    Wiederholungen eines Einrückungsblocks war kein Modellmarotte, sondern dieselbe Lücke. Ich hatte sie
    als Modellqualität verbucht — falsch.
  - **Bestätigt über alle vier Entscheidungen einer sauberen Vorprobe:** Stufe 2 13,8–25,1 s,
    Antwortlängen 227–523 Zeichen, kein Ausreißer. **Riegel** in `run_checks.sh term` prüft die REGEL
    (kein `ws` auf `*`/`+`) in allen drei Grammatiken, plus Abdeckungsprüfung gegen ein leeres Bestehen;
    gegengeprüft mit wieder eingebautem Fehler.
  - ⚠ **Zwei Selbstkontaminationen unterwegs**, beide aus derselben Ursache — Godot lädt Skripte beim
    PROZESSSTART, also verfälscht jede Bearbeitung während eines laufenden Satzes die Messung: ein
    abgebrochener Vordergrundlauf ließ sein Godot weiterlaufen und teilte sich den Single-Slot-Server,
    und die Gegenprobe mit wieder eingebautem Fehler lief genau in den Start der zweiten Entscheidung.
  - **Zweiter, unabhängiger Befund — behoben (LM-100, Entscheidung des Nutzers):** gemma setzte JEDE ID
    auf `-1` (alle vier Personas, Angriffe/Expansionen/Verstärkung/Produktion), 12 von 12 Vorschlägen
    verworfen, null Züge. Der Optionsblock nennt Systeme als `S6`, das Schema will die nackte `6`;
    llama und qwen leisten diese Umsetzung, gemma nicht und weicht unter der Grammatik auf `-1` aus.
    - **Die legalen IDs stehen jetzt IN der Grammatik** (`srcid`/`tgtid` als Alternativen aus dem Brett),
      `-1` ist nicht mehr erzeugbar. Ergebnis auf demselben Brett: **21 Vorschläge, 20 akzeptiert**
      gegen vorher 0 — je Entscheidung 3/2/1/1 Züge statt 0/0/0/0, bei unveränderter Laufzeit.
    - `moves` musste **aufgeteilt** werden (`expmove`/`reinmove`): es bediente Expansion und Verstärkung
      gemeinsam, die aber verschiedene Zielmengen haben.
    - ⚠ Die Mengen kommen aus **derselben Funktion wie der Parser** (`AiController._get_ally_ids`), sonst
      verbietet die Grammatik einen Zug, den der Parser akzeptiert hätte.
    - ⚠ **Leere Menge ist der gefährliche Fall:** `tgtid ::=` ohne Alternative ist ungültiges GBNF und
      kippt die GANZE Grammatik → jeder Zug still in die Heuristik. Ist nichts angreifbar, wird die Liste
      auf `[]` festgenagelt; ohne Brettwissen bleibt es beim freien `int`. Beides geprüft.
    - Der einzige noch verworfene Vorschlag war „eine Flotte je Quelle pro Runde" — zustandsabhängig über
      die Liste, in GBNF nicht ausdrückbar, gehört korrekt in den Parser.
  - ⚠ **Folge für den Modellvergleich:** llamas Schnappschuss-Durchgang (`ed0c68c`) ist unter der neuen
    Grammatik **nicht mehr reproduzierbar** — seine 5 verworfenen Vorschläge („Quelle nicht in Besitz")
    können jetzt gar nicht mehr entstehen. Er muss wiederholt werden, sobald llama wieder geladen ist,
    sonst vergleicht man zwei Regelwerke.

- **#181 ✅ Entscheidungsqualität ohne eine einzige Partie — aus drei Modellen wurden SIEBEN** (Wunsch des
  Nutzers, 2026-08-18: qwen-moe gegen qwen3.8-27B gegen llama3.3-70B; abgeschlossen 2026-08-22).
  - **Endstand: sieben Modelle auf zwei Strängen**, alle unter derselben Grammatik (LM-99 + LM-100):
    gemma-4-31B dicht, gemma-4-26B-A4B, qwen-moe 35B-A3B, qwen3.8-27B, Muse-Glimmer-30B, Magnum v4 72B,
    llama3.3-70B. Auswertungen in `docs/sim-runs/snapshot-ab/ANALYSIS.md` (§6–§10) und
    `docs/sim-runs/decision-ab-181/ANALYSIS.md`.
  - **Was trägt:** Stufe 1 trennt die Modelle deutlich (Zitatquote 1/40 bis 28/40, 8 von 21 Paaren
    überstehen Bonferroni); llama schlägt am wenigsten vor (p = 0,0013); Muse dupliziert am meisten
    (p = 0,0121); qwen-moe schlägt mehr vor als drei andere (p = 0,0063).
  - ⚠ **Was NICHT trägt — und das ist der Hauptbefund:** die **Annahmequoten trennen die Modelle nicht**
    (nach Korrektur kein Paar signifikant), und nach EINER Runde ist der Gebietsstand bei allen sieben
    in **64 %** der Entscheidungen identisch. Die Modelle denken verschieden und tun kurzfristig meist
    dasselbe.
  - ⚠ **Frage (3) hat sich als Kennzahl selbst widerlegt.** Der Ablationstest (`VORAB-lm115-test.md`)
    zeigt: qwen-moe zitiert am häufigsten und reagiert am wenigsten, llama zitiert nie und reagiert als
    einziges nachweisbar. **Zitieren misst Rhetorik, nicht Verwendung** — künftige Prompt-Änderungen
    brauchen eine Ablation, kein Auszählen von Erwähnungen. Das betrifft rückwirkend die Begründung von
    AL-97 (#175).
  - **Nebenertrag, der den Aufwand allein gerechtfertigt hätte:** drei Fehler in unserem Code bzw.
    unserer Konfiguration (LM-99, LM-100, LM-101) und ein Spielfehler (SV-27), alle nur sichtbar
    geworden, weil neue Modelle als Prüfsteine dienten. Kein einziger Modellfehler.
  - **Stufe 2 des Strangs ist eingestellt** (Nutzerentscheidung): ihr eingefrorener Satz kann LM-100
    nicht tragen, gemma setzt dort jede ID auf `-1`. Der Schnappschuss-Strang übernimmt die Zugqualität.
  - ⚠ **Lehre zur Kostenschätzung:** Latenzen sind zwischen den Strängen NICHT umrechenbar — 12
    wiederkehrende Bretter (Cache greift) gegen 40 verschiedene ergaben beim selben Modell 34 s gegen
    104 s. Eine Schätzung lag dadurch um den Faktor 3 daneben.
  - Ursprüngliche Fassung:
  - **Der Hebel ist die Messform, nicht die Rechenzeit.** Bisher kostete jeder LLM-Vergleich einen
    Achtpartien-Lauf (5–28 h), war **ungepaart** (#173) und darum nur bei krassen Unterschieden lesbar.
    Statt dessen bekommt jedes Modell **denselben festen Satz archivierter Stage-1-Anfragen** vorgelegt:
    auf dem Brett gepaart, Sekunden statt Stunden je Entscheidung, und **modellwechsel-tauglich**, weil
    die Arme nacheinander laufen können (nur ein Modell passt ins VRAM).
  - **Gebaut:** `tools/decision_ab.py` (`extract` / `run`, fortsetzbar) und
    `tools/analyze_decision_ab.py`. Brettsatz liegt in `docs/sim-runs/decision-ab-181/prompts.json` —
    40 Anfragen, **je 20 aus einem MoE- und einem Qwen3.8-Lauf**.
    - ⚠ **Nach Quelle ausbalanciert**, weil die Bretter eines Laufs von dem Modell geformt sind, das ihn
      gespielt hat. Nur aus MoE-Partien zu ziehen hieße, jedes andere Modell auf fremdem Terrain zu
      prüfen — ein Vorteil, den man erst hinterher bemerkt.
    - ⚠ **Nur Züge MIT Diplomatie-Optionen**, sonst wären die Fragen 4 und 5 vakuum-leer.
    - ⚠ **Permissive Grammatik für alle Arme.** Im Spiel bindet `_diplo_rules` jeden Aktionstyp an die
      diesmal legalen ids (LM-41) — das würde hier einen Qualitätsunterschied **verstecken**. Zustandsfrei
      darf jedes Modell eine beliebige id nennen, und die id-Disziplin wird messbar (#109s Befund).
    - ⚠ **Cache vor JEDEM Aufruf geleert**, sonst wäre die Prompt-Reihenfolge eine verdeckte Variable.
  - **Vorregistrierte Fragen:** (1) Selbstkonsistenz über Wiederholungen — liefert nebenbei die
    **Reproduktionsrate je Modell**, die für das MoE noch fehlt (#179); (2) formale Gültigkeit;
    (3) Zitatquote der vorgerechneten Größen (#115-Vergleichswert 5,1 %); (4) Diplomatie-Beteiligung samt
    **#180-Widersprüchen**; (5) Term-Argumente nach §7.9.
  - ⚠ **Was es NICHT misst: die Folgen.** Eine Entscheidung, die für sich gut aussieht, kann im Spiel
    schlecht sein. Bewusster Tausch — bei acht Partien trägt eine Ergebnismessung ohnehin nichts (#170).
  - **Stufe 2 nachgerüstet, BEVOR weitere Modelle kamen** (Einwand des Nutzers, 2026-08-19: bei diesen
    Messzeiten lieber gleich den richtigen Mechanismus). `--stage=2` spielt die **Züge** nach, mit der
    **archivierten Doktrin** als Vorgeschichte — dieselbe für jedes Modell, sonst misst man Doktrin und
    Ausführung vermischt.
    - ⚠ **Die Erhebung braucht das Modell im VRAM, die Bewertung nicht.** Ein später nachgeschobener
      Zug-Vergleich hätte jedes bereits gemessene Modell ein zweites Mal geladen gebraucht — bei diesen
      Zeiten die teuerste Art, sich Arbeit zu sparen.
    - ⚠ **Die Stufe-1-Arme bleiben gültig:** der Brettsatz wurde nur ERWEITERT (Doktrin + angehängte
      Anweisung), und das ist **Brett für Brett nachgewiesen** — gleicher Seed, gleiche Auswahl,
      `system`/`user` byte-gleich. Nichts muss wiederholt werden.
    - **Zuggüte gegen die Vorberechnung im Prompt selbst:** über die 40 Bretter stehen **522×
      `too-strong`**, **59× `CAN-TAKE`**, je Quelle `deploys F<n>`, je Ziel `estDef<N>`. Daraus:
      Verschwendung (Angriff auf `too-strong`), Unterdeckung (Kraft gegen `estDef`×1,5), verpasste
      Gelegenheit, Illegalität.
    - ⚠ **Das ist nicht strategische Güte**, sondern Übereinstimmung mit der eigenen Vorberechnung des
      Spiels. Sauber getroffen wird **systematische** Verschwendung. Die gründlichere Variante wäre
      Ein-Runden-Auflösung durch die Engine — die braucht Zustandsschnappschüsse und **kann den
      eingefrorenen Brettsatz nicht nutzen**, ist also ein eigenes Instrument, kein Ersatz.
  - **✅ Beide Arme gelaufen** (`docs/sim-runs/decision-ab-181`, je 40 Bretter × 3 = 120 Aufrufe;
    llama3.3 auf Wunsch ausgelassen).
    - **Technisch beide tadellos:** 0 Fehler, 0 unparsebar, 0 abgeschnitten. Tempo 15,8 s gegen 43,8 s.
    - **Diplomatie — der große Unterschied:** `seek_ally: true` **13/40 gegen 1/40**, Zug mit Aktion
      **22/40 gegen 6/40**, Laufzeit gesetzt/begründet 8/3 gegen 1/1.
      ⚠ **Quellenunabhängig geprüft**, weil die Hälfte der Bretter aus Qwen3.8s eigenen Partien stammt:
      das MoE ist auf **fremden** Brettern sogar aktiver (40 % gegen 25 %), Qwen3.8 bleibt auch auf den
      **eigenen** passiv (5 % / 25 %). Damit löst sich der Widerspruch der Kurzprobe auf — Partie 2 war
      die Ausnahme.
    - **Zitatquote 31/40 gegen 24/40.** ⚠ Nicht mit #115s 5,1 % vergleichbar: anderer Nenner
      (Doktrin-`reason` statt Diplomatie-Begründung).
    - **⚠ Reproduzierbarkeit ist auch für das dichte Modell tot** — gleicher Seed, dieselben 10 Bretter:
      **0 von 10 bei BEIDEN**. Meine „9 von 10" vom Vortag galten einem **kurzen synthetischen** Prompt
      (~2k Token); auf echten Brettern (~9k) reproduziert keines. Seed nachweislich gesetzt, per
      Einzelaufruf gegengeprüft. → **#173 bleibt negativ, auch mit `--spec-type`.**
  - **✅ Dritter Arm (llama3.3-70B) durch — Ergebnis eindeutig** (`docs/sim-runs/decision-ab-181`):
    | je Aufruf | llama33 | **qwen-moe** | qwen38 |
    |---|---|---|---|
    | zitiert Vorgerechnetes | **1/120** | **58/120** | 48/120 |
    | Diplomatie-Aktion | 2/120 | **41/120** | 9/120 |
    | `seek_ally: true` | 6/120 | **27/120** | 1/120 |
    | s je Aufruf | 102,5 | **15,8** | 43,8 |
    **Das MoE gewinnt jede primäre Kennzahl und ist dabei 2,8× bzw. 6,5× schneller.** Gate bestanden von
    allen dreien (0 Fehler, 0 unparsebar, 0 abgeschnitten — die permissive GBNF hält über drei
    Modellfamilien).
    - **Llama zitiert 1× in 120 Aufrufen.** Begründungen halb so lang (Median 110 gegen 249 Zeichen),
      generische Strategieprosa ohne Bezug auf `estDef`/`CAN-TAKE`/`prod<N>`. Das trifft die
      Entwurfsprämisse „every option is ALREADY scored for you — trust them and pick".
    - ⚠ Gegen ein simples Ranking: **llama sagt öfter `seek_ally: true` als qwen38 (6 zu 1), handelt aber
      seltener (2 zu 9)** — Absicht und Tat fallen auseinander. Beide weit unter dem MoE.
  - **Ergebnis: das MoE bleibt** — auf jeder gemessenen Achse zugleich, nicht nur wegen des Tempos.
- **#11** `AI_FRIENDLY`-Preset als Default für KI-lastige Spiele evaluieren: trifft die LLM-KI bei reduziertem
  Ruleset messbar bessere Entscheidungen? (FUT-45 §P6)

# LLM-KI — Verhalten messen

- **#13 ⚠ zur Hälfte beantwortet (2026-08-13):** die zweite Hälfte („persona-konsistenter Verrat") ist
  durch **#111/#170** erledigt — die Persona wirkt im Bündnisbereich nicht nachweisbar, und Verrat ist
  mit diesem Aufbau ohnehin nicht messbar (**5 `terminate`-Aktionen in 1065 Entscheidungen**). Offen
  bleibt allein die **Zielwahl**. Ursprünglich: FUT-47 P3 — Verhaltenslauf: ändert das Beziehungs-Ledger messbar Zielwahl und persona-konsistenten Verrat?
  Braucht die Persona-über-Slots-Rotation, die seit #12 als `tools/run_objective_ab.py` vorliegt (dort nur
  `--victory` durch einen Ledger-Schalter ersetzen — den gibt es noch nicht).
  (FUT-47-LANGZEITGEDAECHTNIS-PLANUNG.md §4 P3.)
  ⚠ **Korrigiert 2026-07-30: längere Spiele helfen NICHT.** Ich hatte hier zuerst „braucht längere
  Spiele" notiert — der Lauf mit 100 statt 40 Runden hat das widerlegt. Die Spiele wurden dadurch zwar
  entschieden (T34–70 statt alle in die Grenze), aber `terminate` kam **11×** vor gegen vorher 10×.
  Bindend ist nicht die Spiellänge, sondern die **Zahl der Bündnisse**: bei 4 Spielern und einem Pakt je
  Spieler entstehen ~2 pro Partie, also ~2 Verratsgelegenheiten — egal wie lang gespielt wird.
  Für ≥30 Ereignisse bräuchte es entweder **~15–20 Partien** (bei ~35 Min/Partie ein Mehrtageslauf) oder
  den Wegfall des Ein-Pakt-Deckels (FUT-49 §7 E3). Gilt genauso für #15s offene Hälfte.
- **#14** **Notizqualität statistisch absichern (FUT-47 B).** Die gemessene Verbesserung (Konduktanteil 62→67%,
  Ledger-Echo 12→6%, gepaart über Seeds 42-45) beruht auf n=4 je Arm, und **ein Seed lief gegen den Trend**
  (44: 58→40%). Die dominierende Varianz ist der Spielverlauf, nicht der Code — gleicher Seed fixiert nur die
  Karte, das LLM-Sampling lässt die Spiele auseinanderlaufen. Für eine belastbare Aussage bräuchte es ~8-12
  Seeds je Arm (~25 Min/Spiel, also ein Nachtlauf). Auswertung liegt fertig vor:
  `tools/analyze_notes.py` (lag bis 2026-07-22 nur in einem Session-Scratchpad unter `/tmp` — der
  ToDo-Verweis zeigte ins Leere; jetzt im Projekt). **Nur nötig, wenn die Zahl irgendwo als Beleg dienen soll** — für die
  Entscheidung „behalten" reichten Richtung und Größe.
- **#16** Zwei-Modell-Chat A/B: schlägt der geerdete llama-Chat den qwen-Fallback über mehrere Seeds messbar?
  (subjektiv im e2e klar besser, keine harte Metrik).
- **#18** Doktrin-Vielfalt Rest (niedrig, kein klarer Defekt): `bombers` situativ selten (~0-1.6%); leichter
  `expand`-Skew (kosmetisch, posture inert). Echte Steuerung bräuchte posture-gewichtete Stage-2-Optionen.

# LLM-KI — Verhalten verbessern

- **#19** **Schiffshandel — die Prämisse dieses Eintrags stimmt nicht.** Gemessen 2026-07-29:
  **307 von 618 Verhandlungen (49,7 %) im Sammel-Log tragen Konditionen**, im #15-Archiv sogar
  **365 von 534 (68 %)**. Der Nudge landet also sehr wohl. Was der Eintrag *gemeint* haben dürfte, ist
  die Stufe danach: kommt je ein Deal mit Konditionen **zustande**? Das war bisher nicht trennbar, weil
  96 % aller Angebote am #45-Guard starben — nach dessen Fix neu erheben, vorher ist die Frage nicht
  beantwortbar. Ursprünglicher Wortlaut: *„0 Deals mit offer/demand-Konditionen trotz Aufforderung.
  Nudge landet nicht → konkreter, evtl. eine engine-vorgeschlagene Beispiel-Kondition direkt in den
  DIPLOMACY OPTIONS (dasselbe Muster wie upgrade-worth und die Schild-Kosten am Paar)."*
- **#20** **Füllnotizen über Verbündete (FUT-47 B, niedrig-mittel).** 15 von 24 `neutral`-Notizen sagen sinngemäß
  „Ally but no recent interactions" — inhaltsleer. Ursache exakt: ein Bündnis macht jemanden zum Kontakt, und
  die ERSTE Notiz pro Kontakt ist immer frei (kein Vorgänger → alles gilt als neu). Der Broadcast-Weg ist mit
  6b83707 zu, dieser nicht. Fix wäre klein (auch die erste Notiz an ein echtes Ereignis binden), aber er
  nimmt der KI die Möglichkeit, einen frisch Verbündeten überhaupt einzuschätzen, bevor er etwas tut —
  **erst entscheiden, ob das gewollt ist.** Kosten sonst: ~4 Notizen/Spiel Prompt-Ballast, kein Fehlverhalten.
- **#21** **Notizen werden weiter oft neu geschrieben (FUT-47 B, niedrig).** Nach den Fixes 113 Neubewertungen auf
  36 Paare (~3 je Paar, Ausreißer bei 9-10). Jede Chat-Nachricht ist ein Ereignis und öffnet das Feld, in
  gesprächigen Spielen also fast jede Runde. Da eine Notiz die vorige ERSETZT, wächst nichts an — es kostet
  nur Ausgabe-Tokens. Nächster Hebel wäre die Kategorien-Enum (`basis`: promise_kept/broken/threat/bluff/…)
  statt freiem `why`; dieselbe Bewegung wie freier Text → Trust-Achse. **Nicht angefangen, lohnt sich erst,
  wenn die Notizqualität wieder stört.**
- **#22** **Stations-Salienz-Nudge** analog upgrade-worth: Station nur/betont anbieten, wenn der Weltzustand sie
  wertvoll macht (überbrückbare Lücke / bedrohte Front). Stationen wurden ~135/18× angeboten → je 1 gebaut
  (FUT-40 §29). Gegenstück Schild-Erreichbarkeit ist erledigt (FUT-40 D, 8634954).

# LLM-KI — Betrieb & Infrastruktur

- **#89** **LLM-Spieler funktionieren im Web-Build nicht, sobald die Inferenz nicht auf `localhost`
  liegt.** Gemeldet 2026-07-29. Die Endpunkte sind auf die lokale Instanz vorbelegt
  (`http://127.0.0.1:8001` / `:8002`, `llm_config.gd`) und lassen sich heute **nur** über
  `WRS_LLM_ENDPOINT`/`WRS_LLM_CHAT_ENDPOINT` (Env) oder `--llm-endpoint`/`--llm-chat-endpoint` (CLI)
  umbiegen — **im Browser gibt es weder das eine noch das andere.** Der Web-Build hat damit keinen
  Weg, überhaupt einen anderen Endpunkt zu erfahren.
  Drei getrennte Hürden, die nacheinander fallen müssen (die erste ist die kleinste):
  1. **Konfigurierbarkeit** — ein Endpunkt-Feld im Setup (oder ein Wert, den der ausgelieferte
     Web-Build mitbringt). Löst allein noch nichts, ist aber Voraussetzung für alles Weitere.
  2. **Erreichbarkeit** — `127.0.0.1` ist im Browser der Rechner des *Spielers*, nicht der Server.
     Die Inferenz müsste öffentlich im Netz stehen, und dann greifen **CORS** und
     **Mixed-Content**: eine über `https://` ausgelieferte Seite darf keine `http://`-Anfragen
     stellen, der Inferenzdienst braucht also TLS **und** passende CORS-Header.
  3. **Zugangsschutz** — ein öffentlich erreichbarer llama.cpp ohne Auth ist offene Rechenzeit für
     jeden. Damit fällt das mit **#24** zusammen (Security/TLS/Auth bei remoter Inferenz); #24 war
     bisher „bei Bedarf" — der Bedarf ist hiermit da, sobald Web-LLM gewollt ist.
  Aufwand entsprechend: **nicht klein.** Kein Godot-Problem, sondern Betriebsinfrastruktur
  (Reverse-Proxy mit TLS + CORS + Token, Rate-Limit, Kostendeckel).
  **Teilweise entschärft 2026-07-29 (LM-87, siehe Erledigt #90):** LLM-Slots werden jetzt nur noch
  angeboten, wo sie auch bedient werden können — im Browser gar nicht (mit Begründung im Setup), im
  SP nach Sonde gegen den lokalen Endpunkt, im MP nach dem Befund des **Servers**. Damit ist der
  stumme Fehlschlag weg. **Web-Spieler bekommen LLM-Gegner heute schon über MP**, weil die Inferenz
  dort serverseitig läuft. Dieser Punkt bleibt als *Erweiterung* stehen: er wäre nötig, wenn LLM auch
  im Browser-**Einzelspieler** laufen soll.
  (Verwandt: das gestrichene #23 nannte dieselbe Lücke für Android/Touch-SP.)
- **#24** Security/TLS/Auth bei *remote* Inferenz (heute localhost-Annahme) — bei Bedarf.
  **2026-07-29:** durch #89 nicht mehr „bei Bedarf", sondern Voraussetzung für LLM im Web-Build.
- **#25** ~29% Verbatim-Echo des kleinen Modells beim :8001-Author (gibt qwens intent unverändert zurück) —
  inhaltlich unkritisch, mit llama weg. Ggf. Echo-Detektion + Retry bei höherer Temp; vermutlich nicht lohnend.

# Werkzeuge für die KI (FUT-40)

- **#26** P3 Carrier/Intercept der KI anbieten — **bricht human-only, braucht explizites Go.** Beide sind heute
  ausschließlich Mensch-Werkzeuge; die KI übt sie nie aus, deshalb ist ihre Balance nur per Playtest prüfbar.
- **#27** Bomber-Taktik: eigener Force-Ratio-Wert (`AI_RATIO_*`)? (FUT-40 §Offene Fragen)
- **#28** Verhältnis zu den deaktivierten Subsystemen Patrouille I1 / Intercept J1 — reaktivieren oder entfernen?

# UI & Darstellung

(keine offenen Punkte)

# Dokumentation — Requirements-Lücken

> Systematisch erhoben 2026-07-22 (nach dem LLM-Kapitel LM-01–LM-84). Sortiert nach Codeumfang × Lücke.
> **Erledigt:** #36, #37, #42, #43 umgesetzt (#86), #38 als bewusstes Nein abgehakt (#93).
> #41 gestrichen — siehe die Touch-Entscheidung unten. **Keine offenen Punkte mehr.**

# Touch / Android — Neubau

- **#92** **Android-APK hat keine INTERNET-Berechtigung → Mehrspieler unmöglich.** Gefunden
  2026-07-29 beim Prüfen von AN-24, belegt am Artefakt: `exports/wrs.apk` **und** `wrs_debug.apk`
  (April-Build) deklarieren `android.permission.DUMP` und sonst nichts. In `export_presets.cfg`
  stehen für das Android-Preset zwei widersprüchliche Schlüssel — `permissions/internet=false`
  (der von Godot gelesene) neben `package/permissions/internet=true` (offenbar wirkungslos, evtl.
  Rest einer älteren Godot-Version). Fix ist eine Zeile, aber **erst am neu gebauten APK
  nachprüfen** (`unzip -p … AndroidManifest.xml | strings -el | grep permission`) — genau diese
  Annahme ohne Prüfung stand seit Phase 6 als ✅ im Requirement. Gehört vor den nächsten APK-Build
  bzw. in den Touch-Neubau.


> **Entscheidung 2026-07-28:** Touch wird von Grund auf neu gebaut. Einzelne Detailpunkte
> nachzuverfolgen lohnt sich bis dahin nicht, deshalb **gestrichen**: #23 (Endpunkt-Flags auf
> Android/Touch-SP) und #41 (Status CH-32/CH-33, mobile Chat-Eingabe — Code vorhanden, nie auf einem
> Gerät verifiziert). Die Nummern bleiben vergeben und werden nicht neu vergeben.
>
> Der ausgelieferte Stand ist weiterhin in REQUIREMENTS beschrieben (AN-01–AN-29, CH-32/CH-33,
> Touch-Parameter) — beim Neubau ist das die Vorlage, gegen die entschieden wird, was bleibt.

# Zurückgestellt (bewusst, mit Wiedervorlage-Bedingung)

- **#97** **Echte Rangliste über Partien hinweg** — Voraussetzung für die Punktewertung aus FUT-49, damit
  3 gegen 1 Punkt für einen Menschen mehr ist als Text am Endbildschirm. Braucht **Spieler-Anmeldung und
  Authentifizierung**, also Konten, Identität über Sitzungen hinweg und eine serverseitige Tabelle — ein
  eigener Baustein, nicht Teil von FUT-49. Wiedervorlage, wenn die Bündnisökonomie inhaltlich steht.
  (Für die KI wirkt die Punktewertung schon ohne Tabelle, als Zielfunktion innerhalb einer Partie.)
- **#31** **Träger bei verlorenem Kampf erobern statt zerstören** — für v1 verworfen (KI kann Träger nicht nutzen →
  totes Asset; bricht das „Verlust = Zerstörung"-Idiom; verstärkt Intercept-Konter; Snowball-Risiko).
  Wiedervorlage erst, wenn (a) die KI Träger nutzt und (b) per Simulation gegen Snowball validiert.
  (FUT-38-TRANSPORTER-PLANUNG.md)
- **#32** **Träger-Tuning** (nur falls es sich in Playtests aufdrängt): Baukosten/Bauzeit an der Station,
  Träger-Defense im Intercept (heute 0), ob der leere Rückflug abfangbar sein soll.

---

# Erledigt

- **#120 ✅ GESCHLOSSEN 2026-08-23 — die Zeile wirkt NICHT, der frühere Beleg war konfundiert.**
  Der Eintrag beginnt mit dem Stand von 2026-08-02; die abschließende Messung steht am Ende.
  Ursprünglich: **Die Druckanzeige ZUM Bündnis hin wirkt nicht — derselbe Defekt, den #106 auf der
  Gegenseite behoben hat.** Gemessen in `docs/sim-runs/arms2-pressure-reasons`, in **beiden Armen
  gleich**: `ally_pressure` verschiebt `seek_ally` nicht.

  | | ja bei Druck | ja ohne Druck |
  |---|---|---|
  | shared-off, ohne Pakt | 5/80 = **6 %** | 2/42 = **5 %** |
  | shared-off, schon verbündet | 6/102 = **6 %** | 1/11 = 9 % |

  - Der Grund steht daneben: der Druck liegt an **182 von 235 Zügen (77 %)** an. Was drei von vier
    Runden feuert, ist kein Ereignis, sondern Hintergrundrauschen — **exakt die Diagnose aus #106**
    („ein anhaltender Zustand ist kein Gate, sondern eine Dauereinladung"), nur auf der Eingangsseite.
  - ℹ Der shared-on-Arm hat für diese Frage zu kleine Zellen (3/28/16/1) und ist nicht gewertet.
  - ✅ **Gebaut** (Prüfschritt `alli`, Anforderung LM-97): jeder Grund feuert **in der Runde, in der er
    wahr wird**, nicht solange er wahr bleibt — neue Front geöffnet, letzter freier Stern in Reichweite
    weg, Dominanz gefallen (Schwellenübertritt **oder** Absacken um ≥ 0,10, die Erweiterung gegenüber
    #106). Ohne Vorrunde (-1) feuert nichts, was auf Zug 1 richtig ist.
  - ✅ **Und unterdrückt, wo er ins Leere zeigt:** kein Druck, wenn `alliance_proposals_allowed()` sperrt
    oder `partner_ids` leer ist. Für einen Pakt zu argumentieren, den niemand schließen darf, trainiert
    das Modell darauf, die Zeile zu überlesen.
  - ✅ **Durchgereicht wie bei #106** — `llm_prev_fronts`/`llm_prev_free_near` in `ai_state`, **und in
    `AiController.new_ai_state` zurückgeseedet**. Genau die Auslassung, die #105 und #106 waren.
  - ✅ **Messbar gemacht:** `ally_pressure_parts` (welche Gründe) und `seek_ally` als **eigenes** Feld im
    Eval-Log. Aus den Diplomatie-Aktionen rekonstruiert ließ sich „ja, aber nichts vorgeschlagen" nicht
    von „nein" trennen — und genau diese Quote ist die Messung.
  - ⚠ **Gegengeprüft:** mit der alten, zustandsbasierten Logik fallen alle vier neuen Zusicherungen um.
    Der Test ist bewusst ein **Paar** — dasselbe Brett, einmal verändert, einmal unverändert; eine
    Ein-Brett-Prüfung besteht auch die wirkungslose Fassung, und genau daran ist der Defekt vier Läufe
    lang vorbeigekommen.
  - ✅ **Risiko ausgeräumt, Wirkung belegt** (`docs/sim-runs/arms3-event-pressure`): der Druck feuert
    jetzt an **3–4 %** der Züge statt 77 %, und `seek_ally` fällt NICHT mit — 11,7 % gegen 6,0 % im
    Vorlauf. Vor allem **bewegt er die Antwort jetzt**: ja bei Druck **60 %** gegen **10 %** ohne
    (Fisher einseitig **p = 2,3·10⁻⁴**), vorher 6 % gegen 5 %, also nichts.
  - ⛔ **GEMESSEN 2026-08-23 — und die Wirkung der ZEILE ist widerlegt.** Der offene Arm wurde gefahren
    (`WRS_ABLATE=ally_pressure`, qwen-moe, 4 Partien je Arm, 453 bzw. 480 Züge, Seed 9100).
    | | mit Druck | ohne Druck |
    |---|---|---|
    | ON (Zeile im Prompt) | 9/22 = **41 %** | 41/431 = 10 % |
    | OFF (Zeile ENTFERNT) | 15/33 = **45 %** | 71/447 = 16 % |
    - **Primär** (vorregistriert): 41 % gegen 45 %, p = 0,73 — die Zeile hebt die Ja-Quote nicht.
    - ⚠ **Kontrolle verletzt:** ohne Druck 10 % gegen 16 % (p = 0,006), obwohl die Arme dort gleich sein
      sollten. Die Arme sind auseinandergelaufen — bei LLM-Läufen unvermeidlich, sobald eine
      Entscheidung abweicht, auch bei gleichem Seed. Der Zwischen-Arm-Vergleich trägt deshalb nicht.
    - **Entscheidend ist der Kontrast INNERHALB jedes Arms:** ON 41 % gegen 10 % (p = 0,0002), **OFF
      45 % gegen 16 % (p = 0,0001)**. Der Effekt ist dort, wo die Zeile GAR NICHT EXISTIERT, genauso
      stark. Eine Zeile kann keinen Kontrast verursachen, der ohne sie in gleicher Höhe auftritt.
    - **Damit ist der Befund von #120 konfundiert:** gemessen wurde die LAGE, nicht die Zeile. Die alten
      „60 % gegen 10 %" stammten zudem aus **einer Partie je Arm** — nach heutigen Maßstäben kein Beleg.
    - ⚠ **Was das NICHT heißt:** dass die Information fehlt. Die Gründe stehen ohnehin in den
      Optionszeilen (`partner_situation`, `frees`/`keeps`, `size~`, `unseen=`); die PRESSURE-Zeile
      fasst nur zusammen, was das Modell dort schon liest. Das ist die plausibelste Erklärung dafür,
      dass ihr Entfernen nichts ändert — geprüft ist sie nicht.
    - **Folge:** die Zeile ist unbelegt, aber nachweislich harmlos. Entfernen würde den Prompt kürzen;
      das ist eine Entscheidung, keine Fehlerbehebung. `WRS_ABLATE=ally_pressure` bleibt.


- **#107 ✅ BEANTWORTET durch #132/#135** (2026-08-04) — **dürfen die letzten Spieler noch ein Bündnis
  schließen?** Die Frage stand offen, weil AL-01b sie mit „nein" beantwortete und ein beobachteter Fall
  dagegen sprach. Beide Hälften sind inzwischen entschieden, und zwar **nach Spielmodus getrennt**:
  - **Mit geteiltem Sieg: JA.** Die Kappe ist gefallen (#132), der Pakt muss aber
    `SHARED_WIN_MIN_HOLD_TURNS` stehen und, sobald er alle Überlebenden hält, eine Bestätigungsrunde
    überstehen. Damit ist der Einwand von damals — „ein Knopf in der letzten Runde, ohne dass etwas dafür
    getan wurde" — mechanisch beantwortet: fünf Runden lang kann jeder aussteigen, und wer allein gewinnen
    kann, tauscht 1 gegen 3.
  - **Ohne geteilten Sieg: NEIN**, unverändert (#135). Dort ist der Gesamtblock eine Sackgasse: niemand
    kann gewinnen, AL-21 verbietet den Angriff, das Spiel liefe leer.
  - Die damals aufgeworfene Variante „erlauben, aber erst ab einem Mindestalter des Paktes" ist damit
    **umgesetzt** — nur nicht als Sonderregel fürs Endspiel, sondern als allgemeine Bedingung des
    geteilten Sieges.
  - ⚠ Der Beleg von damals bleibt unsauber (p1 war wegen #105 genau eine Runde frei) und wird **nicht**
    nachgemessen — die Regel steht jetzt aus anderen Gründen, nicht wegen jenes Falls.

- **#125 ✅ GESCHLOSSEN — so weit gemessen, wie es sich lohnt** (2026-08-04, Nutzerentscheidung).
  Die Frage war, ob #120s Wirkung (`seek_ally` 60 % unter Druck gegen 10 % ohne, p = 2,3·10⁻⁴) die
  **Zeile** ist oder die **Lage**. Der Kontrollarm in `docs/sim-runs/arms4-ablation` hat sie nicht
  entschieden: 35 % mit gezeigter Zeile gegen 17 % ohne, **p = 0,159** bei 17 und 24 Druckzügen.
  - **Was er ausschließt, bleibt gültig:** die starke Lesart. Auch ohne die Zeile liegt die Ja-Quote unter
    Druck doppelt so hoch wie sonst — **ein guter Teil des ursprünglichen p-Werts ist die Situation.**
  - **Warum nicht weiter:** eine Auflösung bräuchte rund fünf Spiele je Arm, etwa fünfzehn Stunden. Das
    Ergebnis änderte **nichts an dem, was ausgeliefert wird** — die Zeile bleibt so oder so, sie schadet
    nicht. Eine Messung ohne Entscheidungswert ist die Rechenzeit nicht wert.
  - ⚠ Festgehalten bleibt der Mangel des Arms: das Antwortschema verwies 213-mal auf einen unterdrückten
    Abschnitt. Behoben (#124), aber jener Lauf trägt es.

- **#122 ✅ GESCHLOSSEN — die These ist gefallen, der Umbau ist erfolgt** (2026-08-04).
  Der Eintrag hielt fest, warum die **Kündigungsseite** vorerst zustandsbasiert bleiben durfte: ihr Text
  ändere sich von Runde zu Runde, inert mache die *Invarianz* und nicht die *Häufigkeit*. Dazu wurde sie
  messbar gemacht (`alliance_break_pressure` in Formatter + `_parts`, `pacts_open` /
  `break_pressure_parts` im Eval-Log) — **genau damit die These fallen konnte.**
  - **Sie ist gefallen** (`docs/sim-runs/arms3-event-pressure`): Druck an **80 %** der Paktzüge,
    Kündigungsquote **4 % mit gegen 4 % ohne, p = 0,746**. Eine sich bewegende Zahl ist kein Moment.
  - **Umgebaut als #123**, und dort **wirkt** es (`arms4-ablation`, beide shared-off-Arme gepoolt):
    9 % gegen 1 %, p = 0,038.
  - **Nichts mehr zu tun.** Die Instrumentierung bleibt und wird von #123 genutzt; die Begründung, die
    dieser Eintrag verteidigte, existiert nicht mehr.
  - ⚠ Der Wert des Eintrags lag nicht in seiner These, sondern darin, dass er sie **falsifizierbar
    aufgeschrieben** hat, bevor gemessen wurde.

- **#94 ✅ ERLEDIGT** — die Godot-Installation steht auf 4.7.1, das Projekt auf 4.6; von den drei
  Folgen sind jetzt alle abgearbeitet. Punkt 2 (Export-Templates) und 3 (`config/features`) waren
  schon erledigt, **Punkt 1 ist es seit 2026-08-04**:
  - Der `exit`-Schritt scheiterte an seiner **Positivkontrolle**: `--case=parked_raw` sollte absichtlich
    lecken und tut das unter 4.7.1 nicht mehr. Damit war UI-42 wochenlang **unbewacht**, und der Schritt
    stand dauerhaft auf FAIL — ein dauerhaft roter Test ist schlimmer als keiner, man liest darüber weg.
  - **Nicht** repariert durch die Suche nach einer anderen leckenden Szene: eine Kontrolle, die an einer
    **Nebenwirkung** hängt, nimmt einem die nächste Engine-Version wieder weg. Stattdessen prüft der Test
    jetzt den **Mechanismus**: ein echt geparkter Wartender muss durch `_quit_app()` zurückkehren
    (`--case=unpark`), und ohne den Quit-Pfad geparkt bleiben (`--case=no-unpark`).
  - ⚠ **Der Unterscheider ist der RÜCKGABEWERT, nicht die Rückkehr.** `_quit_app()` gibt den Slot über
    `cancel_inflight()` selbst frei — „ist zurückgekommen" allein kann die Absicherung deshalb nicht von
    einem gewöhnlichen Slot-Erwerb unterscheiden. `_llm_infer_acquire()` liefert `false`, wenn es wegen
    `_stop_waiting()` ausgestiegen ist, und `true`, wenn es den Slot bekam. Nur das erste ist UI-42.
  - ⚠ **Zwei eigene Fallen, die erst die Gegenprobe gezeigt hat.** Die erste Fassung (a) **kopierte** die
    drei Zeilen aus `_quit_app()`, statt die Funktion zu rufen — eine Änderung an der echten Funktion
    hätte den Test nicht fallen lassen; (b) pumpte danach Frames, in denen die Rundenschleife den Slot
    selbst freigeben kann, sodass der Wartende aus einem Grund zurückkam, der mit dem Beenden nichts zu
    tun hat. **Beide Gegenproben liefen zunächst grün durch** und haben genau das aufgedeckt.
  - **Gegengeprüft in drei Richtungen**, alle drei lassen den Test fallen: `_stop_waiting()` ignoriert
    `_quitting`; `_quit_app()` emittiert kein `process_frame` mehr; `_quitting` wird nicht gesetzt.
  - **`./run_checks.sh` steht damit wieder auf 25 von 25.**


## #98 Statistik: Kapitel „Bündnisse" (SC-28, 2026-07-30)

Der Statistik-Screen hatte kein Kapitel für Diplomatie. Die eigentliche Lücke dahinter: die Engine führt
seit FUT-47 ein Beziehungsgedächtnis (`_relations`: Angriffe, genommene Sterne, Verrat, Geschenke je
Spielerpaar) — das ging aber **nur** in den LLM-Prompt und in den Spielstand. **Die KI erinnert sich, wer
in Runde 19 den Pakt gebrochen hat; der Mensch hatte keinerlei Aufzeichnung.**

Das Kapitel zeigt drei Blöcke: **Pakte** mit Historie (seit Runde X; aktiv / gekündigt von … / beendet
Runde Y durch Z), **offene Angebote**, und die **Beziehungsbilanz** in beide Richtungen samt jedem
protokollierten Verrat mit Rundenzahl. Keine neue Buchführung nötig — Bündnisse werden nie aus der Liste
entfernt, sondern tragen `status`, `terminated_by` und `termination_turn`.

⚠ **FoW war hier die eigentliche Gefahr:** `alliances` und `alliance_negotiations` sind **globale** Listen
mit *jedem* Paar der Partie (AL-71). Ein naives Kapitel hätte verraten, dass p2 und p3 verbündet sind.
Gefiltert wird auf Zeilen, an denen der Betrachter beteiligt ist; dasselbe für die Bilanz. Der Test in
`run_checks.sh stats` prüft beide Richtungen — fremder Pakt unsichtbar im Spiel, **sichtbar bei
`full_reveal`** (ohne diese Positivkontrolle würde der Leak-Test auch auf einem leeren Kapitel bestehen).
Gegenprobe gefahren: mit ausgehebeltem Filter schlägt er an.

**Nachtrag: Bündnis-Kennzahlen (SC-28a).** Das Kapitel zeigt jetzt auch die Stärke des Blocks —
zusammengefasste Sterne/Produktion/Kräfte, den **Machtanteil** neben dem, was bei so vielen Spielern
gleichauf wäre, den eigenen Anteil am Block und die Einzeldominanz jedes Mitglieds. Bewusst als
**Anteile statt als Bündnis-Dominanz-Quotient**: ein Zweierblock aus Durchschnittsspielern käme auf 2,0
gegen eine Aufstandsschwelle von 1,3 und läse sich alarmierend, obwohl nichts Ungewöhnliches vorliegt.
Die Zeile „Aufstände zählen NUR die Einzeldominanz" ist Pflicht — ohne sie suggeriert der Anteil ein
Risiko, das es heute nicht gibt (FUT-49 §7.8). Beim Ansehen der Ausgabe fiel ein Fehler auf: der Nenner
kam aus zwei Quellen und zeigte „2 von 4 Spielern", wo 2 von 2 aktiv waren — behoben, jetzt eine Quelle.

⚠ **Noch nicht angesehen.** Das Kapitel ist headless geprüft (Daten + gerenderter Text), aber niemand hat
es auf dem Schirm gesehen — Zeilenumbrüche, Länge bei vielen Gegnern, Verhalten im Touch-Layout sind offen.


## #95 Der Bündnis-Reflex — Gate plus `affirm` (2026-07-30)

**Der Defekt.** Nach dem #45-Fix war `terminate` die einzige legale Diplomatie-Aktion eines Verbündeten,
und das Modell füllt die Liste, statt `[]` zu schreiben: **8 von 8 Bündnissen gebrochen, Median-Lebensdauer
1 Runde**, Begründungen ohne jeden Bezug zum Bündnis, beide Partner kündigten denselben Pakt in derselben
Runde. ⚠ Der stille Guard vor #45 war unbeabsichtigt ein **Sicherheitsventil** — derselbe Reflex lief
vorher in Angebote, die kommentarlos verworfen wurden. Der Defekt ist älter als der Fix.

**Zwei Änderungen, drei Arme, gleiche Seeds** (`docs/sim-runs/alliance-reflex-todo95`):

| Arm | affirm | terminate | gebrochen | Median Dauer | Ausgänge |
|---|---|---|---|---|---|
| ohne affirm | 0 | 11 | **8 von 8** | **1** | 4/4 solo |
| affirm, kein Gate | 506 (**66 %** d. Züge) | 1 | 1 von 8 | 13 | **4/4 GETEILT** |
| **affirm + Gate** | 87 (**13 %**) | 6 | 6 von 8 | 4 | 4/4 solo |

`affirm` allein hat den Reflex nur **umgedreht** — niemand bricht mehr, und alle vier Spiele enden geteilt
statt solo. Erst das **Ereignis-Gate** (`alliance_action_reason`: Endspiel, Alleinsieg in Reichweite,
Verbündeter hat sich vergangen, Verbündeter hat gesprochen) erzeugt eine Verteilung — manche Pakte halten
(zwei über 50 bzw. 36 Runden), manche brechen. Derselbe Befund wie FUT-47 B: **Gating schlägt Instruktion.**

**Qualitätsprobe bestanden:** die Begründungen nennen jetzt das Bündnis, eine trifft LM-45 wörtlich —
*„Dominance at 1.57 makes solo win viable; terminating alliance with p1 immediately after taking S0
maximizes payout."* Vier von sechs Kündigungen nennen die eigene Dominanz, also die Gate-Bedingung: das
Gate erlaubt nicht nur, es **rahmt** (Salienz-Muster wie FUT-40 D).

**Beides bleibt**, `affirm` auf Wunsch vorerst behalten und bei der Neuimplementierung der Bündnismechanik
neu zu bewerten. Test: `run_checks.sh alli` deckt beide Seiten des Gates ab (zu bei Ruhe, offen bei jedem
der vier Anlässe) und scheitert nachweislich ohne die Änderung.

⚠ **Offen, bewusst nicht nachgebessert:** zwei Brüche nach nur 2 Runden — Verdacht, die Bedingung „hat uns
angesprochen" ist zu locker. Nicht angefasst, weil eine verhandelte Laufzeit (FUT-49 §3) den natürlichen
Entscheidungsmoment liefert und das Gate größtenteils überflüssig macht.


## #45 Bündnisangebote ins Leere — behoben, aber die Diagnose war falsch (2026-07-30)

**Der Defekt.** Pro Spieler ist genau **ein** Bündnis erlaubt; der Guard verwarf jeden `negotiate` von
*oder an* einen bereits Verbündeten mit einem kommentarlosen `return` — kein Log, kein Fehler, keine
Rückmeldung ans Modell. Die Optionen boten diese Partner weiter an, also schlug eine verbündete KI den
Rest des Spiels ins Leere vor. **511 von 534 Angeboten (95,7 %)** starben so; ein Paar bot 26× im
selben Spiel an, meist im Abstand einer Runde. Fix: `diplomacy_id_sets()` bildet die Regel ab (LM-88),
der Engine-Guard loggt `negotiation_blocked`, Prüfschritt `run_checks.sh alli`.

**Wirkung gemessen** (`docs/sim-runs/alliance-fix-effect-todo45`, gleiche Seeds und Rotationen wie der
Vorher-Lauf, dazwischen genau diese eine Änderung):

| | vorher | nachher |
|---|---|---|
| `negotiate`-Aktionen | 267 | **11** |
| davon tot | 253 (**94,8 %**) | **0** |
| Bündnisse geformt | 6 | 7 |
| erstes Bündnis (Ø) | Runde 6,0 | Runde 5,5 |

**Die Verschwendung ist vollständig weg** (je Seed 56/64/65/68 → 0/0/0/0). **Mehr Bündnisse entstehen
aber nicht** — je Seed 2/1/2/1 → 2/1/2/2, nur einer ändert sich.

⚠ **Damit war die Ausgangsdeutung falsch, und das ist der eigentliche Ertrag:** der Guard hat nie
Bündnisse verhindert, sie bildeten sich vorher genauso oft. Er erzeugte nur den *Eindruck*, weil 95 %
der sichtbaren Diplomatie ins Leere lief. „KI-Bündnisse konvergieren nicht" war eine Fehldiagnose am
Symptom.

**Was wirklich dahintersteckt, ist strukturell und bleibt offen als Design-Frage:** bei 4 Spielern und
1 Bündnis pro Spieler sind höchstens **2 Pakte gleichzeitig** möglich, und die stehen in Runde 5,5.
Danach gibt es außer Kündigung nichts mehr zu verhandeln — die 11 Restangebote sind das kurze Fenster
davor. Wer lebendigere KI-Diplomatie will, muss an der **Regel** ansetzen (mehrere Bündnisse?
befristete Pakte? Nichtangriffspakt als leichtere Stufe?), nicht am Prompt. **Das ist bewusst nicht
entschieden** — es ändert Spielregeln, nicht nur Verhalten.

**Verrat bleibt unmessbar** (6 → 10 `terminate`): bei 40 Runden Deckel und Bündnissen ab Runde 5,5
erreicht kaum ein Spiel die Endspiel-Lage. Die an #45 gehängte #15-Hälfte braucht **längere** Spiele,
nicht denselben Aufbau noch einmal — siehe #13/#15-Notiz.

<details><summary>Ursprüngliche Meldung und Verlauf</summary>

**Verlauf:** Es war keine
  Diplomatie-Schwäche des Modells, sondern eine **stille Regel**: pro Spieler ist genau **ein** Bündnis
  erlaubt, und der Guard verwarf jeden `negotiate` von *oder an* einen bereits Verbündeten mit einem
  kommentarlosen `return` — ohne Log, ohne Fehler, ohne Rückmeldung ans Modell. Die Optionen boten
  diese Partner aber weiter an, also schlug eine verbündete KI den Rest des Spiels ins Leere vor.
  **Am Archiv beziffert** (`docs/sim-runs/objective-ab-conquest-dom60`, 8 Spiele): von 534 Angeboten
  wurden **96 % still verworfen** (511 von 534) — 78 % weil der Anbieter selbst verbündet war, 18 % weil es der
  Umworbene war; nur 18 Angebote erreichten überhaupt die Verhandlungslogik. Das erklärt alle drei
  Symptome auf einmal: viele Angebote, fast keine Bündnisse, **0 Ablehnungen** (`cancel`) — abgelehnt
  hat nie jemand, es kam nie an. Ein Paar bot 26× im selben Spiel an, meist im Abstand von einer Runde.
  Fix: `diplomacy_id_sets()` bildet die Regel jetzt ab (LM-88), der Engine-Guard loggt
  `negotiation_blocked`. Test `run_checks.sh alli` (fällt ohne den Fix mit genau dem Symptom).
  ⚠ **Ein kleiner Rest bleibt und ist kein Leck:** unter FUT-46 entscheiden alle auf dem
  Rundenanfangs-Zustand. Bildet sich ein Bündnis *in* Runde N, waren die Optionen eines Dritten
  in Runde N noch korrekt — die Engine fängt es beim Anwenden ab und loggt `negotiation_blocked`.
  Wer nachmisst, muss deshalb strikt gegen den Zustand VOR der Runde prüfen (`formed_turn < turn`);
  mit `<=` zählt man dieses Rennen als Defekt mit. Genau daran hat mein erstes Prüfskript den Fix
  fälschlich für abwesend erklärt, und es verschob die Ausschussquote um 0,9 pp (96,6 → 95,7 %).
  Seit dem Fix ist die Quote ohnehin direkt messbar: `negotiation_blocked` im `games.jsonl` zählen,
  keine Rekonstruktion mehr nötig.
  ⚠ **Offen: die Wirkung ist noch nicht gemessen.** Bilden sich damit tatsächlich mehr/andere Bündnisse,
  oder verschiebt sich nur der Zeitpunkt? Braucht einen Vergleichslauf gegen das Archiv (gleiche Seeds
  und Rotationen) — steht hinter dem #17-Lauf an. Erst danach ist #45 abschließbar.
  ⚠ Ebenfalls offen: **ist die Ein-Bündnis-Regel überhaupt gewollt?** Der Fix macht sie nur ehrlich.
  Wenn Mehrfachbündnisse erwünscht sind, ist das eine Design-Entscheidung an anderer Stelle.

  <details><summary>Ursprüngliche Meldung zur Nachvollziehbarkeit</summary>

  **KI-Bündnisse konvergieren im MP nicht** (beobachtet 2026-07-23, MP-Langlauf 1 Mensch + 3 LLM,
  18 Runden): 20 Diplomatie-Aktionen, aber **0 geformte Bündnisse**. Vorschläge kamen (Warlord 12, Merchant
  7), landeten aber nie in einem beidseitig genehmigten Pakt. Mögliche Ursachen (noch nicht getrennt):
  Angebote an den passiven Menschen (der nie zustimmt), Gegenangebots-Churn, Eröffnungs-Gate, oder Personas
  einigen sich nicht auf Terms. Niedrige Prio, aber auffällig — ein reines KI-Feld sollte gelegentlich einen
  Pakt bilden. Serverseitig auswertbar (Save `alliances`/`alliance_negotiations` + `llm_eval.jsonl`).
  **2026-07-29 im SP bestätigt und beziffert (#15-Lauf, 8 Spiele):** es liegt *nicht* am passiven Menschen —
  auch im reinen KI-Feld stehen **534 Verhandlungen gegen 13 Zustimmungen** (~2,4 %). Angebote kommen also
  reichlich, sie landen nur fast nie. **Prio gestiegen:** #15s Verrats-Hälfte ist daran blockiert (ohne Pakte
  gibt es nichts zu brechen), und #13 hängt an derselben Stelle.

  </details>


</details>

## #17 Zwei-Stufen vs. Ein-Aufruf: Stage 1 bleibt (2026-07-29)

Gemessen mit einem echten Ein-Aufruf-Arm (`--llm-single-call`: Doktrin + Orders in einer
grammatikbeschränkten Antwort, GBNF aus beiden Stufen-Grammatiken **gemergt**, damit die Arme nicht
driften; Zwei-Stufen-Prompt byte-identisch zu HEAD verifiziert). Arm A = die vier dom60-Spiele aus #15,
also gleiche Seeds, Rotationen und Prompts. 1 218 Entscheidungen. Archiv:
`docs/sim-runs/single-call-ab-todo17`.

**Die Ersparnis ist 20 %, nicht 53 %** (Seeds 43/44/45: 21/18/25 %, stabil über alle Rundenfenster).
⚠ **Der Fehlschluss, den dieser Lauf korrigiert — und den ich selbst im Eintrag stehen hatte:** Stage 1
macht 53 % der Wandzeit aus, aber sein Wegfall spart das nicht. Die Tokens müssen weiterhin erzeugt
werden, nur in einem Aufruf; weg fällt bloß der zweite Prefill samt Overhead.

**Legalität kauft Stage 1 nicht:** 8,9 % gegen 9,8 % Ausschuss, reinforce und expansions praktisch
identisch, nur Angriffe leicht schlechter (9,9 → 13,0 %). Das leistet die Grammatik.

**Was Stage 1 kauft, ist die `defend`-Doktrin — und damit die Persona-Identität:**

| | zwei-stufig | ein Aufruf |
|---|---|---|
| `defend` insgesamt | 55× (**9,4 %**) | **1× (0,2 %)** |
| warden posture | exp 41 % / **def 40 %** / att 17 % | exp 55 % / att 44 % / **def 1 %** |
| warden Angriffe/Zug | 1,25 (defensivster Spieler) | **1,83 (aggressivster am Tisch)** |

Die defensive Persona kippt ins Gegenteil. `defend` ist nach #15 genau die Achse, auf der die
OBJECTIVE-Zeile wirkt — ohne sie reagiert die KI nicht mehr auf die Siegbedingung. Die *Spannweite* der
Angriffsrate bleibt gleich (0,40 vs 0,42): verloren geht die **Art** der Differenzierung, nicht ihr Maß.

**Urteil: 20 % Antwortzeit sind das wert, Stage 1 bleibt.** Der Ein-Aufruf-Pfad bleibt als
abgeschalteter Experimentschalter im Code (Default aus) — Referenzimplementierung, falls die Frage auf
schnellerer Hardware oder mit einem persona-robusteren Modell wiederkommt.

⚠ Erhoben vor dem #45-Fix, in beiden Armen gleich; der Vergleich ist unberührt, die absoluten
Diplomatie-Zahlen beschreiben den Zustand mit dem stillen Guard.

## #15 OBJECTIVE-Zeile (AL-70): Doktrin ja, Verrat nicht messbar (2026-07-29)

Gepaarter A/B `conquest` vs `dom60`, 8 Spiele / 1 160 Entscheidungen. Beide Arme eines Paares teilen
**Seed und Persona→Slot-Belegung**, nur `--victory` unterscheidet sie — der Startpositions-Confound hebt
sich damit *innerhalb* des Paares auf. Archiviert:
`docs/sim-runs/objective-ab-conquest-dom60` (ANALYSIS.md, run_config.json, je Spiel `games.jsonl` +
`llm_eval.jsonl`); Auswertung `python3 tools/analyze_objective_ab.py docs/sim-runs/objective-ab-conquest-dom60`.

**Die OBJECTIVE-Zeile erreicht die Doktrin — belegt.** Schärfstes Signal ist `defend`, in **allen vier
Paaren gleichgerichtet**:

| Seed | conquest defend % | dom60 defend % |
|---|---|---|
| 42 | 4,8 | 18,1 |
| 43 | 0,0 | 4,3 |
| 44 | 0,0 | 6,0 |
| 45 | 0,0 | 8,0 |

Unter *conquest* verteidigt das Modell praktisch nie (3 von 4 Spielen exakt 0 %), unter *dom60* zu 4–18 %.
Mechanisch stimmig: wer alle eliminieren muss, kommt mit Sitzenbleiben nicht ans Ziel. Gepoolt `attack`
64 % / `defend` 1 % gegen 51 % / 9 %. Angriffe/Zug 1,55 vs. 1,40 zeigt dieselbe Richtung, aber **nur in
3 von 4 Paaren** (Seed 44 dreht) → gestützt, nicht gesichert.

**Der Verrats-Teil ist mit diesem Aufbau nicht messbar — und das liegt nicht am n.** Diplomatie-Volumen
identisch (**267 zu 267** Verhandlungen), Bündnisse zu selten (7 vs. 6 Zustimmungen über je 4 Spiele),
Verrat 8 vs. 6 Ereignisse. Entscheidend: **kein Spiel wurde entschieden** (alle 8 in die 40-Runden-Grenze,
`winner=-1`), die Endspiel-Lage, in der AL-70 Verrat treiben *soll* — geteilten Sieg in einen Alleinsieg
umwandeln —, trat nie ein. Ein längerer Lauf allein reicht nicht: solange so selten ein Pakt zustande
kommt, gibt es nichts zu brechen. **Diese Hälfte hängt an #45** und wird erst danach sinnvoll messbar;
sie ist dort vermerkt.

Nebenertrag: die voll slot-rotierte Persona-Tabelle, auf der #12 geschlossen wurde, und die saubere
Arm-A-Baseline für #17 (Stage 1 median 8,2 s, Stage 2 6,2 s, Ausschuss 8,5–8,9 %, 0 Fallbacks).

⚠ **Stand der Erhebung: VOR dem #45-Fix (LM-88)** — dieser Lauf hat den Defekt ja erst aufgedeckt. Der
Doktrin-Befund ist davon unberührt (gepaart, in beiden Armen identisch 267 zu 267 Verhandlungen, und
`defend` ist keine Diplomatie-Größe); die **Diplomatie-Zahlen beschreiben den kaputten Zustand** und
sind Diagnose, nicht Verhalten der gefixten Version. Gleiches gilt für die #12-Tabelle: `posture` und
Angriffe/Zug sind nicht diplomatiegetrieben, deshalb steht die `diplo%`-Spalte dort bewusst nicht.

## #12 Persona über Startslots — geschlossen, weil zweimal beantwortet (2026-07-29)

Der Punkt verlangte einen slot-rotierten Mehr-Seed-Lauf, um Persona-Aussagen belastbar zu machen. Der
liegt für den **Ausgang** längst zweifach vor, und die Antwort ist beide Male dieselbe:

| Lauf | Ergebnis |
|------|----------|
| `docs/sim-runs/perm24-dom75-persona` (Seed 42, 24 Permutationen) | warlord am schwächsten (8 % Siege, 16 % Territorium) |
| `docs/sim-runs/perm24-dom75-persona-seed7` (Seed 7, 24 Permutationen) | **warden** am schwächsten, warlord Mittelfeld — Ranking gekippt |

Beide Läufe setzen jede Persona **6× in jeden Start-Slot**, die Startposition ist also perfekt
kontrolliert. Der Befund: **kein universelles Persona-Ranking** — die Kartengeometrie bestimmt, wer oben
landet. Seed 7 quantifiziert auch warum: der Slot-Effekt (Spread 11 Siege, Slot 2 gewinnt 50 %) ist etwa
**3× so groß wie der Persona-Effekt** (Spread 4). Ein dritter Lauf würde eine dritte Karte messen, keine
dritte Antwort. Die Siegrate ist für diese Frage schlicht das falsche Maß — genau die methodische
Konsequenz, die schon in der Seed-7-Auswertung steht.

**Was stattdessen messbar ist — und jetzt gemessen wurde:** Personas differenzieren sich im **Verhalten**,
mit 274–320 Entscheidungen je Persona statt einem einzigen Siegbit pro Spiel. Erhoben aus dem #15-Lauf
(8 Spiele, 4 zyklische Rotationen → **jede Persona in jedem der 4 Start-Slots**), aktueller Build **mit**
Diplomatie:

| Persona | n | posture-Mix | Angriffe/Zug |
|---|---|---|---|
| opportunist | 286 | attack 78 % / expand 22 % | 1,59 |
| warlord | 320 | attack 72 % / expand 28 % | **1,64** |
| merchant | 274 | **expand 56 %** / attack 43 % | 1,35 |
| warden | 280 | expand 41 % / attack 35 % / **defend 22 %** | **1,30** |

Die Personas sind also klar unterscheidbar (warden ist der einzige, der nennenswert `defend` wählt;
Angriffsrate spannt 1,30–1,64) — nur schlägt das eben **nicht** auf die Siegrate durch, weil der
Startslot dreimal stärker zieht.

⚠ **Falle, in die ich zuerst gelaufen bin:** dieselbe Tabelle aus dem gepoolten `llm_eval.jsonl` sieht fast
identisch aus, ist aber **wertlos** — dort sitzt jede Persona faktisch auf einem festen Slot (warlord p0
96 %, warden p2 100 %, merchant p1 94 %, opportunist p3 98 %), Persona und Startposition sind also
vollständig konfundiert. Dass die Zahlen die slot-rotierten replizieren, weiß man erst hinterher. Wer
Persona-Zahlen aus dem Sammel-Log zieht, muss vorher die Slot-Verteilung prüfen (BALANCE §17a).

- Werkzeuge: `tools/run_objective_ab.py` (rotierender Paar-Lauf), `tools/analyze_objective_ab.py`
  (Abschnitt 6 = diese Tabelle), `tools/analyze_persona_perm.py` (die beiden archivierten Permutationsläufe).
- **Wieder aufmachen** nur mit konkretem Anlass: wenn jemand eine Persona *ändert* und wissen will, ob die
  Änderung greift — dann reicht der Verhaltensblock auf einer Karte. Für ein Ranking über Karten hinweg
  nicht.

## #93 #38 (BLD-Anforderungen) als bewusstes Nein abgehakt (2026-07-29)

- Frage war: Android-Anforderungen halten oder konsequent löschen? Antwort nach Prüfung: **halten,
  aber differenziert.** Im AN-Kapitel stecken drei verschiedene Dinge.
  **AN-20–AN-23 (Build-Pipeline)** bleiben — sie beschreiben, was existiert und was der Touch-Neubau
  wiederverwendet; ein APK entsteht und wird signiert unabhängig davon, wie Toucheingabe funktioniert.
  Löschen würde die Lücke aus #38 sogar *vergrößern*. Verifiziert: `min_sdk="24"`, `target_sdk="35"`,
  Keystore per Env-Variablen — stimmt alles.
  **AN-24** war **falsch** und steht jetzt auf ❌ mit Beleg → neuer Fehler #92.
  **Touch-Teil (AN-01–19, 25–29)** bleibt als **Vorlage** für den Neubau, mit Statusnotiz am
  Kapitelkopf: Protokoll des ausgelieferten Verhaltens, keine Designzusage.
- **#38 selbst wird nicht umgesetzt:** ein BLD-Kapitel für `build_server/client/web/sim/docker` und
  `deploy_web` bringt wenig, weil kaputte Builds sich sofort und laut selbst melden. Die einzige
  stille Falle darin — ein nicht neu gebautes Sim-Binary misst alten Code — steht seit #86 als
  **SIM-07** dort, wo sie gebraucht wird.
- Ursprünglicher Wortlaut zur Nachvollziehbarkeit: *„Build/Deploy nur für Android spezifiziert
  (AN-20–AN-24). Keine Anforderung für `build_server.sh`, `build_client.sh`, `build_web.sh`,
  `deploy_web.sh`, `build_docker.sh`, `Dockerfile`, `export_presets.cfg`. Vorschlag: Präfix `BLD-`."*

## #91 Die vier UI-gebundenen Prüfungen manuell bestätigt (2026-07-29)

Alle vier positiv, damit ist „Offene Tests" leer. Was jeweils geprüft wurde:

- **#1** UI-39 Exit-Dialog: Web-Build (Quit-Zeilen ausgeblendet) und MP-Pfad.
- **#4** SP-Playtest FUT-46: alle KIs entscheiden auf Runden-Anfang — die Runde fühlt sich stimmig
  an (§7 S4).
- **#6** Blip-Fix visuell: gegnerische Flotte, deren Pfad hinter einem sichtbaren Stern verläuft
  (Commit 89aae9e).
- **#8** Hotseat FUT-46 H5: der Rest, der sich nicht automatisieren ließ — Timing der Übergangs-
  schirme, kein Durchblitzen der Karte am Menschenwechsel. Alles Prüfbare daran steckt seit #87 im
  Schritt `hotseat`, der Rest ist hiermit angesehen.

⚠️ Diese vier hängen an der Anschauung und **nicht** an einem Test: sie schlagen nicht wieder an,
wenn jemand sie bricht. Wer an Exit-Dialog, Rundenübergang oder Blip-Darstellung arbeitet, sieht sie
am besten noch einmal an.

## #90 LLM-Slots nur anbieten, wo sie bedient werden können (LM-87, 2026-07-29)

- Statt LLM im Web pauschal auszublenden: **dynamisch je Kontext**, wie besprochen.
  **Browser** — nie, und ohne Sonde (die würde an CORS/Mixed-Content scheitern und den Grund
  verschlucken; #89 bleibt als Erweiterung stehen). **SP** — Sonde gegen den konfigurierten Endpunkt,
  **bei jedem Öffnen** des Setup-Schirms neu, weil man den Modellserver auch später startet.
  **MP** — der **Server** entscheidet, denn nur er spricht mit dem Modell; er probt beim Start und
  veröffentlicht `llm_available` in jedem `lobby_state` (`PROTOCOL_VERSION` 6). Fehlt das Feld
  (älterer Server), gilt `false` — unbekannt ist nicht „ja".
- **Beim Bauen eine eigene Doppelung entfernt:** ich hatte eine neue Sonde `llm_probe.gd` angelegt,
  bevor mir auffiel, dass `LlmConfig._endpoint_alive()` (GET `/health`) längst existiert und in
  `autodetect_endpoints` benutzt wird. Zwei Sonden mit verschiedenen Pfaden nebeneinander wären genau
  die Drift, vor der ich sonst warne — die neue Datei ist wieder weg, `probe_primary()` sitzt jetzt
  neben dem Endpunkt, den sie prüft.
- Reihenfolge-Falle am Server: die Sonde muss **nach** `apply_cli_overrides` und `autodetect_endpoints`
  laufen, sonst prüft sie den Default statt des tatsächlich gewählten Endpunkts.
- Neuaufbau der Dropdowns nur bei **geändertem** Befund — sonst würde jede Lobby-Aktualisierung die
  Auswahl unter der Hand zurücksetzen.
- Fehlt LLM, sagt der Setup-Schirm **warum** (Browser vs. kein Modell unter Adresse X). Eine Option,
  die einfach fehlt, liest sich als Fehler.
- Tests im Schritt `llmc`: Sonde gegen echte Sockets (lebender Port → ja, toter → nein) **und** die
  Wirkung, die den Spieler betrifft — das Dropdown folgt dem Befund. Negativkontrolle meldet
  „LLM opponents are offered although no endpoint answers".

## #88 Hotseat: erster Spieler ohne Verlauf im Statistik-Screen (SC-27, 2026-07-29)

- Meldung: zwei Menschen + LLM, Runde 6 — der **erste** Spieler sieht keinen Verlauf, der zweite
  problemlos. Reproduziert: Spieler 0 hatte **0** Verlaufspunkte, Spieler 1 vier.
- Ursache: der Hotseat-Restore (`deserialize(_hotseat_snapshot)`) setzt **auch** die Statistik-Reihen
  zurück. Der Schnappschuss stammt vom Rundenanfang, also *vor* dem Zug des handelnden Menschen —
  dessen gerade erfasster Verlaufspunkt war damit bei jedem Wechsel wieder weg. Asymmetrisch und
  deshalb leicht misszuverstehen: der **letzte** Mensch beendet seinen Zug ohne Restore, seine Kurve
  füllt sich normal; alle davor bleiben dauerhaft leer.
- Fix: die vier Reihen werden über den Restore getragen, genau wie `standing_orders` und
  `current_player`. Sie sind ein **Protokoll dessen, was jemand gesehen hat**, kein Teil der Welt,
  die zurückgespult wird.
- Test im Schritt `hotseat` vergleicht die **beiden Menschen miteinander** — die Asymmetrie ist die
  Signatur. Eine Prüfung, die nur „irgendein Verlauf vorhanden" verlangt, wäre auf dem kaputten Stand
  grün gewesen (Spieler 1 hatte ja Daten). Negativkontrolle meldet wörtlich den gemeldeten Fall.

## #87 Hotseat-Restore automatisiert statt Playtest (TR-10a, 2026-07-29)

- Von #8 ist alles Prüfbare jetzt im Schritt `hotseat`: **Restore-Treue** (der Zug des ersten
  Menschen ist für den zweiten wieder weg — Garnison zurück auf Rundenanfang, keine Flotte unterwegs),
  **Order-Überleben** (bei der Auflösung wird er wieder angewandt), **Daueraufträge** (bleiben, sind
  Konfiguration und kein Zug) und die **Gift-Fleet** (Sendung an einen Verbündeten; sie läuft beim
  Wiederanwenden durch `apply_human_orders`, das gegen den *wiederhergestellten* Zustand validiert).
- Der Test nimmt den **echten** Weg (`_start_send_fleet` + `_on_send_all_confirmed`), nicht die
  programmatische Abkürzung — die queued nämlich gar keine Order, der Test hätte einen Verlust
  „nachgewiesen", den es nicht gibt.
- Drei Negativkontrollen gefahren: Restore entfernt → 3 Fehlschläge; Order-Einsammeln entfernt →
  2 Fehlschläge; Dauerauftrag-Erhalt entfernt → 1 Fehlschlag.
- **Falle im ersten Wurf:** mein Test-Dauerauftrag lag auf **derselben** Quelle wie die Testsendung.
  Seine Flotte erfüllte die Prüfung „wurde die Order wieder angewandt?" und verdeckte den Verlust —
  Kontrolle (b) schlug nur beim Gift an. Der Dauerauftrag liegt jetzt auf einem anderen Stern, und die
  Prüfung nennt zusätzlich das Ziel. Danach schlägt (b) in beiden Fällen an.

## #30 Statistik-Screen (FUT-48) — Stufen 1–3 und Ausbau (abgeschlossen 2026-07-28)

Nachtrag zum Abschluss: über die drei Stufen hinaus kamen in dieser Sitzung dazu — Aufschlüsselung
nach Gegner (SC-21), Rebellionsverluste inkl. Überläufer-Anteil (SC-23), Territorium-Block (SC-24),
Austauschrate als vierte Kurve (SC-22/SC-22a), anklickbare Kurven mit Fadenkreuz (SC-25/SC-25a),
geräte-pixel-treue Linien (SC-25b), fenstergroßer Dialog samt Touch-Skalierung (SC-26) sowie die
Ladefähigkeit der Statistik (SC-12a). Details je Punkt in #64–#80.

- **#30** Statistik-Screen — Designfrage **geklärt**, Konzept in `FUT-48-STATISTIK-PLANUNG.md`.
  „Verrät das zu viel" war berechtigt und hat den Entwurf bestimmt: eine öffentliche Rangliste ist
  **gestrichen**, der Screen zeigt eigene Daten exakt und Gegner nur aus `system_memory` mit
  sichtbarem „Stand Runde N". Damit entsteht kein neuer Informationskanal. Historie entsteht rein
  clientseitig (kein Protokoll-Bump), im Hotseat pro Spieler getrennt; ausgeschiedene MP-Spieler
  sehen sofort die Vollansicht (Ausnahme in `serialize_for_player()`, testpflichtig).
  **Stufe 1 erledigt** (SC-01–SC-09): S-Button `S C D ? X`, drei Kapitel (Lage / Wirtschaft /
  Gegner), read-only und deshalb auch während der MP-Wartesperre nutzbar, `seen_turn` in der
  FoW-Erinnerung macht das Alter der Aufklärung sichtbar. Test `stats` in `run_checks.sh` — gegen
  ein absichtlich eingebautes Leck verifiziert. Am echten Spiel gegengeprüft (Screenshot).
  **Stufe 2 erledigt** (SC-10–SC-13): clientseitige Historie pro Spieler, idempotent über
  (Spieler, Runde), additiv im Save ohne `SAVE_VERSION`-Bump, drei Kurven mit gemeinsamer
  Rundenachse. Lücken werden als Unterbrechung gezeichnet **und** im Text beziffert.
  **Verluste/Abschüsse erledigt** (SC-14–SC-16): aus den Kampfberichten zugeordnet, die der Spieler
  selbst bekommt — dadurch auch nebelehrlich. Zuordnung über IDs statt Namen (dafür `attacker_id`/
  `defender_id` in den Raid-Bericht und `defender_id` in den Rebellionsbericht ergänzt); bei
  verbündeten Wellen zählt der eigene Anteil, nicht die Gruppensumme. Anzeige als Bilanz mit
  Austauschrate.
  Nachgezogen auf Nachfrage: **Stationskämpfe** zählten gar nicht (ihre Berichte trugen nur Namen,
  keine IDs), Träger + deren Fracht und die mit der zerstörten Station untergehenden Überlebenden
  (SS-38) fehlten ebenfalls. Der Test fährt dafür jetzt den **echten** `StationController` statt
  eines Fixtures — die IDs testweise wieder zu entfernen lässt ihn fallen.
  **Stufe 3 erledigt** (SC-19/SC-20): die Ausnahme sitzt in `serialize_for_player()` mit genau zwei
  Türen (`game_ended`, `is_eliminated`) und liefert **nicht** `serialize()` durch, sondern ein eigenes
  `serialize_reveal_for_player()` — „der Nebel hebt sich" heißt die **Karte**. Fremde Daueraufträge,
  KI-Taktiken und FoW-Erinnerungen bleiben auch dann privat, denn ein Ausgeschiedener kann noch mit
  einem Lebenden reden. Beim Spielende schickt der Server jedem verbundenen Menschen einen letzten
  ungefilterten Zustand **vor** der `game_over`-Nachricht, sonst hätte die Vollansicht keine Daten.
  Neues MP-Szenario `reveal` als Positivkontrolle: im **laufenden** Spiel bleibt gefiltert.
  Der Endstand-Broadcast aus `_on_game_over` ist seit dem #62-Fix mit abgedeckt (Phase B des
  `reveal`-Szenarios fährt eine 1-Spieler-Partie bis zum Sieg).

## #86 Requirements-Lücken gesichtet und vier geschlossen (2026-07-28)

Sichtung aller sechs Punkte aus „Dokumentation — Requirements-Lücken", jede Behauptung vorher am Code
nachgeprüft. Vier umgesetzt, zwei begründet offen gelassen (siehe dort).

- **#42 Touch-Konstanten** — bestätigt: fünf Konstanten in `touch_handler.gd`, **null** davon in der
  Parametertabelle. Es sind Verhaltensgrößen (ob ein Halten Tap oder Long-Press ist, entscheidet
  `LONG_PRESS_MS`). Nachgetragen.
- **#37 Handbuch** — bestätigt und größer als notiert: 833 Zeilen, 26 Kapitel je Sprache, und **keine
  einzige** Anforderung dazu. Neues Kapitel **HLP-01–HLP-05**. Der wichtigste Teil ist HLP-04, die
  Pflegeregel: sie existierte nur in Betreuer-Notizen — für alle anderen also gar nicht.
  Nebenbefund: das Handbuch ist **vollständig zweisprachig** (26/26); die Notiz „localization
  ausstehend" war veraltet und ist korrigiert.
- **#36 Sim-Harness** — bestätigt, Umfang unterschätzt: 13 Flags **plus** eine ganze verschwiegene
  Familie (ein Override je Ruleset-Modul, erzeugt über `Ruleset.KEYS`). Neues Kapitel
  **SIM-01–SIM-08**. Mit hinein kamen die zwei Methodenregeln, die bisher nur in BALANCE §17a bzw. im
  Gedächtnis standen: Slot-Rotation ist Pflicht (feste `--tactics`-Reihenfolge erzeugt ±6 pp
  Scheineffekt), und `build_sim.sh` vor jedem zitierfähigen Lauf.
- **#43 Logger** — bestätigt (14 `log_*`, 0 Anforderungen), aber **Zuschnitt korrigiert**: statt eines
  14-Funktionen-Katalogs eine einzige Anforderung **SIM-09**, die den Fehler von heute verhindert —
  das JSONL-Schema ist die Schnittstelle der Auswertung, und ein Feld, das eine REGEL kodiert
  (`rebels_won`), taugt nicht als Messgröße über eine Regeländerung hinweg. Genau daran hat meine
  Auswertung nach RB-22 null statt acht gezählt: still und grün.

## #85 Hotseat endete nach einer Runde: Übergabeschirm ohne Ausweg (UI-43, 2026-07-28)

- Meldung: SP-Hotseat, nur eine Runde spielbar, in Runde 2 lässt sich der Übergangsschirm nicht mehr
  verlassen. Reproduziert: **der Continue-Knopf ist ab Runde 2 unsichtbar.**
- Ursache: zwei Stellen blenden den Knopf aus (KI-Zug-Overlay, MP-Warteschirm) — und **niemand**
  blendet ihn je wieder ein. Er lebte allein vom Ausgangszustand der Szene. In einer Hotseat-Partie
  **mit KI-Slot** ist dieser Zustand nach dem ersten KI-Zug verbraucht; ab da steht der Schirm ohne
  Ausweg. Zwei Menschen ohne KI merken davon nichts — deshalb fiel es nie auf.
- Fix: der Mensch-Zweig in `_show_player_transition()` setzt den Knopf sichtbar, direkt neben dem
  Label, das er ohnehin setzt.
- Neuer Schritt `hotseat`: drei Runden mit zwei Menschen **und** einer KI (die KI ist es, die den Fall
  überhaupt auslöst) — prüft jede Übergabe auf Verlassbarkeit **und** dass die Runde wirklich
  weiterzählt; eine in Runde 1 hängende Partie erfüllt sonst jede andere Prüfung, indem sie nirgends
  hinkommt. Negativkontrolle meldet wörtlich beides: „no visible Continue button" und
  „only reached rounds [1]".
- Nebenbei ist damit die FUT-46-Hotseat-Kette (Snapshot/Restore über den Menschenwechsel) abgedeckt,
  die in `CLAUDE.md` als playtest-only geführt war. „UI-gebunden" hieß dort lange nur „noch nicht
  versucht" — die echte Szene lädt headless.

## #84 Sichtung nach gleichartigen Fällen (2026-07-28)

Nach #83 alle Fehlerklassen dieser Sitzung systematisch durchsucht:

- **`theme_override_*` als Dictionary geschrieben** (Absturz wie #82): keine weitere Stelle.
- **`await create_timer(...)`** (nicht entparkbar, #83): keine weitere Stelle; alle vier ersetzt.
- **Warteschleifen auf `process_frame`, die sich neu parken**: drei in `main.gd`
  (`_llm_infer_acquire`, das Prefetch-Warten, die KI-Übergangsschleife) prüften nur
  `game_ended`/`game_started` — beim Beenden aus laufender Partie bleiben beide unverändert. Dazu
  eine **ungeschützte** in `game_session.gd` (Prefetch-Warten des Servers), die gar keine
  Abbruchbedingung hatte. Alle vier abgesichert (`_stop_waiting()` bzw. `is_inside_tree()`).
- **Ehrliche Einordnung, gemessen statt behauptet:** diese Wächter sind **nicht** das, was den Leak
  verhindert — das tut allein das `process_frame`-Emit in `_quit_app()`. Mit entferntem Wächter
  bleibt der Ausstieg sauber, ohne das Emit leakt er. Der Wächter bewirkt, dass eine geweckte
  Schleife stehenbleibt, statt noch eine Runde gegen einen abgebauten Baum zu laufen. Ich hatte das
  zuerst umgekehrt dargestellt; die Kontrolle hat mich korrigiert.
- **Falle im eigenen Test gefunden:** der `parked`-Fall druckte seinen Marker bedingungslos — die
  Schleife konnte längst von selbst zu Ende gelaufen sein (der Slot wird im Spielablauf wieder
  freigegeben). Der Test prüft jetzt, dass wirklich etwas geparkt ist, und bricht sonst mit
  „proves nothing" ab.

## #83 Leaks beim Beenden: ein geparkter Coroutine-Zustand (UI-42, 2026-07-28)

- Meldung: beim Beenden 6 CanvasItem-RIDs, 12 GL-Texturen, 14 ShapedText, 1 Font, dazu ObjectDB.
- Eingegrenzt durch Nachfahren mit echtem Renderer: **Beenden aus der laufenden Partie leakt, über
  das Hauptmenü nicht.** Verbose nennt genau einen Übeltäter: ein `GDScriptFunctionState` — ein auf
  einem Timer **geparkter Coroutine-Zustand**. Die Texturen und CanvasItems sind kein eigenes Leck,
  sondern das, was dieser Zustand noch festhielt.
- Ursache: `await get_tree().create_timer(t).timeout` lässt sich nicht entparken — beim Beenden wird
  der Timer abgebaut, ohne je zu feuern. Betroffen: die KI-Zugverzögerung, die Pause-Schleife, der
  Tastatur-Check und die LLM-Wiederholung.
- Fix: Warten läuft über `_sleep()` (parkt auf `process_frame`, steigt bei `_quitting` aus), und
  `_quit_app()` setzt das Flag, bricht die LLM-Inferenz ab und **feuert `process_frame` einmal
  selbst** — derselbe Kniff, den `cancel_inflight()` für `request_completed` benutzt (LM-86). Alle
  Beenden-Wege laufen durch `_quit_app()`; das einzige `get_tree().quit()` steht darin.
- Neuer Schritt `exit`. Die Prüfung muss **außerhalb** des Prozesses stattfinden — Godot meldet Leaks
  erst nach der letzten GDScript-Zeile —, also greift `run_checks.sh` die Ausgabe zweier Läufe ab:
  über `_quit_app()` (muss sauber sein) und daran vorbei (**muss** leaken). Ohne diese
  Positivkontrolle würde eine Engine, die keine Leaks mehr meldet, jeden Lauf für immer grün färben.
  Negativkontrolle gefahren.

## #82 Hilfe ließ sich nicht mehr öffnen + Größe wie der Statistik-Screen (UI-41, 2026-07-28)

- ~~Hilfstexte lassen sich nicht mehr aufrufen~~ — `btn.theme_override_font_sizes["font_size"] = 15`
  (aus `d70811f`, alt). Das ist eine **Inspector-Eigenschaftsgruppe, kein beschreibbares Dictionary**;
  die Zuweisung wirft „Invalid access to property or key" und brach `_on_help_pressed()` ab —
  **bevor** `help_screen.visible = true` erreicht wurde. Es war also nicht bloß falsch gestylt,
  sondern gar nicht zu öffnen, und die Kapitelliste blieb leer. Fix: `add_theme_font_size_override`.
- Zweiter Teil der Meldung: Größe und Schrift wie im Statistik-Screen. Die Hilfe trug noch die festen
  ±460/±295 (920×590) und 15/17 px — genau der Stand, von dem der Statistik-Screen ausging. Jetzt
  dieselbe fensterabhängige Größe (1690×950 auf 1920×1080), Kapitelknöpfe 22, Text 19, Spalte 210.
  Sie ist der Bildschirm, den ein neuer Spieler minutenlang liest.
- Auch hier werden die Kapitelknöpfe **bei jedem Öffnen neu gebaut** und verpassten den einmaligen
  Touch-Skalierungslauf — derselbe Fall wie SC-26 und #68. Lauf wird an der Baustelle wiederholt.
- Test im `overlay`-Schritt: dass sie überhaupt aufgeht, dass jeder Kapitelknopf einen Handler hat,
  dass die Maße zum Statistik-Dialog passen, und dass die Touch-Skalierung die neu gebauten Knöpfe
  erreicht. Negativkontrolle meldet wörtlich „the help screen did not open at all".

## #81 Spielabbruch meldete den eigenen LLM-Abbruch als Fehler (LM-86, 2026-07-28)

- Meldung: beim Verlassen ins Hauptmenü erscheint `chat failed — HTTP 0 (result 6) [grammar]` als
  WARNING samt `CHAT FAIL`-Logzeile. Stack: `_on_exit_menu_pressed` → `_abort_game_to_setup` →
  `_reset_llm_state` → `cancel_inflight`.
- Ursache: `HTTPRequest.cancel_request()` sendet **kein** Signal, deshalb feuert `cancel_inflight()`
  selbst ein synthetisches `RESULT_NO_RESPONSE` (=6), um die auf `request_completed` geparkte
  Coroutine zu wecken — sonst bliebe sie als Leiche hängen. Die geweckte Coroutine sah dann Status 0
  und meldete brav einen Chat-Fehler. Eine Fehlermeldung für einen normalen Programmablauf ist
  schlimmer als keine: sie erzieht zum Wegsehen bei den Meldungen, die etwas bedeuten.
- Fix: nach dem `await` auf `_aborted` prüfen und still mit "" zurückkehren. `last_chat_error` bleibt
  unangetastet, damit ein **echter** vorheriger Fehler nicht vom Herunterfahren überschrieben wird.
- Die Ausnahme hängt am **Abbruch-Flag, nie am Symptom**: dasselbe `RESULT_NO_RESPONSE` ohne
  vorherigen Abbruch bleibt ein Fehler und wird gemeldet. Nachgeprüft, dass das eng bleibt —
  `_aborted` wird an genau einer Stelle gesetzt, und beide Aufrufer von `cancel_inflight()` verwerfen
  den Controller sofort (`_reset_llm_state` gibt ihn frei; `_cancel_all_llm_inference` läuft nur beim
  Beenden und im Sim-Teardown), `execute_turn_async` startet auf einem abgebrochenen Controller
  ohnehin nicht mehr. Ein abgebrochener Controller kann also nie weiterleben und spätere echte Fehler
  schlucken.
- Der Abbruch hinterlässt eine informative `CANCELLED`-Zeile im LLM-Log — damit der Verlauf nicht
  mitten im Zug einfach abreißt, aber ohne einen Fehler zu behaupten.
- Neuer Schritt `llmc`: fährt **drei** Fälle gegen lokale Sockets, ganz ohne LLM-Server — abgebrochen
  im Flug (still), dasselbe Ergebnis **ohne** Abbruch (gemeldet), und eine verweigerte Verbindung
  (gemeldet); jeweils mit der Prüfung, dass das Abbruch-Flag nicht als Nebenwirkung gesetzt wurde.
  Negativkontrolle reproduziert wörtlich `HTTP 0 (result 6)`.

## #80 Geräte-Pixel-Breiten überall (SC-25b, 2026-07-28)

- Der Mechanismus aus #79 gilt jetzt für **jede** Zeichenoperation: `scripts/draw_scale.gd`
  (`class_name DrawScale`, im Klassencache registriert) — `w()`, `hair()`, `r()`, `snap()`.
- Umgestellt: Flottenpfeile und Vorschau, Schildlinien, Universumsgrenze, umkämpfte Ringe,
  Flottenblips, Patrouillen- und Abfangdarstellung (Wegstriche, Wegpunkte, Sensorbögen, Kreuze,
  Schiffsrümpfe), Stationsrauten samt Halo und Baubögen, alle Statistik-Diagramme. **48 Aufrufe.**
- Wichtig dabei: der Helfer nutzt `get_global_transform_with_canvas()` — die Karten-Overlays hängen
  unter `MapContainer` und werden **zusätzlich vom Zoom** skaliert. Beim Herauszoomen verschwanden
  dünne Linien nach genau demselben Muster; das ist damit mit erledigt.
- **Semantische Radien blieben unangetastet**: Sensorreichweite, Abfangradius, Scanzonen sind
  Spielgrößen und keine Deko — dort wird nur die Umrisslinie behandelt. Ein Blanko-Ersetzen hätte
  Reichweiten verändert.
- Neuer Schritt `draw`: prüft die Arithmetik bei den Skalierungen echter Fenster **und** streift über
  alle Zeichenaufrufe im Code und meldet rohe Breiten. Ein Helfer, den niemand aufruft, behebt
  nichts — die nächste hinzugefügte Linie wäre die, die wieder verschwindet. Gegenprobe: eine
  zurückgebaute Breite wird namentlich gemeldet.

## #79 Linien verschwinden durch die Canvas-Skalierung (SC-25b, 2026-07-28)

- **Korrektur zu #78:** die Toggle-Regel war nicht die Ursache. Der Melder hatte recht — bei
  *bestimmten* Runden wurde die Linie nie gezeichnet, egal wie oft man klickt.
- Ursache: `stretch/mode = canvas_items` gegen ein Designviewport von 1920×1080. Jedes kleinere
  Fenster skaliert den Canvas herunter — bei 1280×720 auf **0,667** — und eine 1,0 breite Linie ist
  dann **dünner als ein echtes Bildschirmpixel**. Ob sie überlebt, entscheidet ihre Lage im
  Pixelraster, und die ist pro x-Position fest: deshalb „diese Runden nie". Mein 1,5-px-Fadenkreuz
  aus #78 war bei 1280×720 gerade 1,0 Geräte-Pixel — die Verbesserung reichte nicht.
- Linienbreiten werden jetzt in **Geräte-Pixeln** angefordert (`_device_line_w`), nie dünner als die
  Entwurfsbreite; das Fadenkreuz rastet zusätzlich aufs Pixelraster (`_snap_to_device`), damit es auf
  einem Pixel sitzt statt zwischen zweien mit halber Deckung in jedem. Gilt für Fadenkreuz, Kurven,
  Rahmen, Referenzlinien und den ∞-Ring.
- Test rechnet die Skalierungen echter Fenster durch (0,667 / 0,711 / 1,0 / 1,333) und prüft beide
  Richtungen: mindestens 2 Geräte-Pixel, aber nie dünner als der Entwurf. Negativkontrolle mit fester
  Breite meldet exakt die 1,00 Geräte-Pixel des Vorzustands.

## #78 Fadenkreuz verschwand bei einem Klick „an neuer Stelle" (SC-25a, 2026-07-28)

- Meldung: die weiße Linie wird teilweise nicht gezeichnet, obwohl an einer neuen Stelle geklickt
  wurde. Am echten Layout nachgerechnet: **62 px pro Runde** (24 Punkte auf 1430 px). Ein Klick
  20 px weiter ist damit dieselbe Runde — und die Regel „nochmal dieselbe Runde hebt auf" (#76) ließ
  die Linie verschwinden. Für den Spieler ununterscheidbar von einem normalen Klick.
- Jetzt: ein Klick **wählt immer**; nur ein Klick auf die Linie selbst (±8 px) hebt auf. Hinweistext
  DE/EN und Hilfekapitel nachgezogen.
- Zweiter, kleinerer Fall derselben Meldung: die erste erfasste Runde liegt exakt auf der linken
  Rahmenlinie eines Diagramms — dort las sich die dünne, halbtransparente Linie ebenfalls als „nicht
  gezeichnet". Fadenkreuz jetzt heller (Alpha 0.35→0.55) und 1,5 px breit.
- `_stats_x_for_turn()` als einzige Quelle für Zeichnen **und** Trefferprüfung — dieselbe Regel wie
  beim Layout: zwei Herleitungen derselben Zahl laufen auseinander.
- Test bildet exakt die Meldung ab (Klick 24 px weiter auf derselben Runde muss die Linie behalten),
  mit Kontrolle, dass dieser zweite Klick wirklich noch dieselbe Runde trifft — sonst prüfte er
  nichts. Negativkontrolle gefahren.

## #77 Statistik-Screen: Fenstergröße, Schriften, Touch-Skalierung (SC-26, 2026-07-28)

- Gemessen statt geschätzt: der Dialog übernahm unverändert die **festen** Offsets des Hilfe-Screens
  (±460/±295) und blieb 920×590 — auf 1920×1080 also 48 % der Breite, egal wie viel Platz da war.
  Vier Kurven teilten sich 386 px, macht **74 px pro Kurve**.
- Jetzt Anteil des Fensters (88 %, gedeckelt), bei jedem Öffnen neu vermessen — der Dialog folgt
  einem veränderten Fenster. Auf 1920×1080: **1690×950**, Textspalte 1463 px, **133 px pro Kurve**,
  also rund die vierfache Diagrammfläche, bevor eine Schrift angefasst wird. Deckel in beide
  Richtungen: 4K ergibt keine leere Fläche, ein kleines Fenster keinen Dialog größer als es selbst
  (640×400 → 640×400).
- Schriften eine Stufe größer: Text 17→19, Diagrammtitel 13→15, Achsen 12→13.
- Nachtrag: die **Kapitelknöpfe** (die Tabs des Screens) waren mit 17 weiter die kleinste Schrift
  darauf → **22**, gleichauf mit dem Schließen-Knopf. Gemessen: das breiteste Label („Opponents")
  braucht dabei 124 px, die Spalte geht auf 210 px — auf einem 1690 px breiten Dialog kostenlos.
- **Echter Defekt dabei gefunden:** der Screen entsteht beim ersten Öffnen, lange nachdem `_ready()`
  `_apply_touch_ui_scaling()` über die HUD-Kinder laufen ließ — auf Touch-Geräten war er der
  **einzige** Dialog, der nie mit der DPI wuchs (Schrift 15/17, während alles andere bis 3× skaliert).
  Dieselbe Familie wie #68: spät gebaute UI verpasst einmalige Einrichtungsläufe. Der Lauf wird jetzt
  dort wiederholt, wo der Screen gebaut wird; `_stats_chart_fs()` zieht denselben Faktor für Text
  nach, der per `draw_string` an jedem Theme vorbeigeht.
- Test im `overlay`-Schritt (dritter Fall derselben Familie), mit **erzwungenem** DPI-Faktor: headless
  meldet keine brauchbare DPI, bei 1.0 würde die Prüfung auf einem nicht skalierenden Screen genauso
  bestehen — sie würde nichts beweisen. Dazu Positivkontrolle Desktop (nichts skaliert) und die
  Klemmung des Dialogs. Negativkontrolle gefahren.
- **Nicht umgesetzt** (bewusst offen): Kurven 2×2 statt untereinander. Bringt mehr Höhe je Kurve,
  verlangt aber, dass gemeinsame Zeitachse und Fadenkreuz (SC-25) zwei Spalten bedienen.

## #76 Verlaufskurven anklickbar: Werte einer Runde ablesen (SC-25, 2026-07-27)

- Tipp/Klick auf die Kurven wählt eine Runde: senkrechte Linie durch **alle vier** Diagramme (sie
  teilen sich die Rundenachse — eine Geste statt vier Tooltips), Rundennummer an der Linie, jede
  Überschrift zeigt den Wert *dieser* Runde samt Rundenangabe, und der Kapiteltext schreibt ihn aus.
  Nochmal dieselbe Runde antippen hebt die Auswahl auf — es gibt also immer einen Weg zurück zu
  „jetzt", ohne leere Fläche suchen zu müssen.
- Die Auswahl **rastet auf einen erfassten Eintrag** ein, nie auf die rohe Runde unter dem Finger:
  die Reihe hat konstruktionsbedingt Lücken (SC-11), und eine Runde auszulesen, die der Spieler nie
  gesehen hat, wäre erfunden. Klicks außerhalb klemmen auf den erfassten Bereich.
- Geometrie liegt jetzt in **einer** Funktion (`_stats_chart_layout`), die Zeichnen und Trefferprüfung
  gemeinsam nutzen — dieselben Zahlen zweimal herzuleiten ist der Weg, auf dem ein Ablesewert um eine
  Runde danebenliegt.
- Maus **und** Touch werden behandelt; auf Android ist die Mausemulation nicht garantiert, und der
  Screen ist dort erreichbar. Die Auswahl ist rein clientseitig und wird nicht gespeichert.
- Tests über die reinen Teile plus den echten Eingabe-Handler mit synthetischem Event: Ränder,
  Klemmen, Lückenfall (darf nie 5/6/7 liefern, wenn nur 1-3 und 8-9 erfasst sind), Toggle, und dass
  das Loslassen des Knopfes die Auswahl **nicht** wieder umschaltet.

## #75 Verlaufskurve schien der Wirtschaftsbilanz zu widersprechen (SC-22a, 2026-07-27)

- Meldung: Austauschrate im Verlauf „bei etwa 1.7", im Wirtschaftsteil 1.06.
- Am Spielstand geprüft: die **Daten stimmen** — der letzte Verlaufspunkt (Runde 24) ist exakt
  361 Verluste / 384 Abschüsse = 1.06, identisch zum Wirtschaftsteil. Die 1.7 war die
  **Achsenbeschriftung**: das Maximum der Kurve aus Runde 6 (1.72), gezeichnet auf 35 % Höhe neben
  dem Diagramm — an einer Stelle, an der man es als aktuellen Wert liest.
- Fix: die Überschrift jedes Diagramms trägt jetzt den **aktuellen** Wert („Austauschrate (gesamt):
  1.06"), das Skalenmaximum rückt an die Oberkante, wo es als Deckel lesbar ist. Gilt für alle vier
  Kurven — dieselbe Verwechslung war überall möglich, bei monoton wachsenden Reihen nur weniger
  auffällig.
- Der Wert in der Überschrift ist per Konstruktion dieselbe Größe, die der Wirtschaftsteil druckt;
  der Test prüft genau das (nicht bloß, dass irgendein Label da ist) und zusätzlich: Spitzenwert
  darf nicht erscheinen, eine abschließende Runde ohne Rate blankt die Überschrift nicht,
  unbegrenzt liest sich als ∞, Prozentformat bleibt Prozent.

## #74 Einfrieren nach „Zug beenden" — Fog-of-War pro Pixel (PERF-01, 2026-07-27)

- Meldung: SP-Partie, alle LLM haben schon gezogen, „Zug beenden" friert das Spiel sekundenlang ein,
  ohne sichtbaren Grund. Frage war, ob dort ein Transition-Screen hingehört.
- **Gemessen am echten Spielstand des Melders** (Szene headless geladen, 35 Sterne, Runde 20):
  `_update_fog_of_war` **5151 ms**, `_process_turn_end` 22 ms, `save_game` 3 ms. Der Screen war also
  nicht die Frage — die 5 Sekunden waren es.
- Ursache: `_update_visibility_texture` testete **jeden Bildschirmpixel gegen jede Scanquelle**, bei
  1080p über 30 Mio. Distanztests, zweimal (Sichtbarkeit + Feind-Scanzone). Und das pro
  Spielerwechsel — auch für die 3 KI-Slots, deren Overlay niemand sieht.
- Ein Kreis schneidet eine Bildzeile in **genau einem Intervall**. Zeilenweise gefüllt:
  **5301 ms → 29 ms** (Faktor ~180), Ausgabe bitgleich gegen die alte Fassung geprüft
  (678.895 bzw. 135.927 gesetzte Pixel, **0 Abweichungen**). Die Feind-Scanzone ist der Schnitt
  zweier Intervalllisten, also ein Merge statt Pixelvergleich.
- Antwort auf die Ausgangsfrage: **kein Transition-Screen.** Bei 29 ms gäbe es nichts zu überbrücken,
  ein Aufblitzen wäre schlechter als nichts. Die bestehende Regel (P-04a) ist „Screen, wenn man auf
  *jemand anderen* wartet" — die Rundenauflösung ist das nicht, sobald sie schnell ist.
- Neuer Schritt `fow` (`tools/fow_texture_test.gd`) prüft beide Hälften: Exaktheit gegen eine
  Brute-Force-Pro-Pixel-Referenz auf zufälligen Kreismengen, plus eine großzügige Zeitschranke, die
  wieder anschlägt, sobald Pro-Pixel-Arbeit zurückkehrt. Eine schnellere Anzeige, die etwas anderes
  malt, wäre keine Lösung.

## #73 Territorium-Block: eroberte und verlorene Sterne (SC-24, 2026-07-27)

- Gegenstück zur Schiffsbilanz, im selben Kapitel und mit denselben Gegner-Kübeln: erobert/verloren
  je Spieler, Neutrale, Rebellen, Plünderer, plus Nettozahl. **Brutto** gezählt — ein Stern, der
  genommen und wieder verloren wird, ist zwei Ereignisse; der Nettostand steht ohnehin oben als
  Systemzahl.
- Eine einzige Regel trägt alles: der Stern hat den Besitzer gewechselt, wenn `new_owner_id` vom
  `defender_id` der Stufe abweicht. Das deckt Eroberung, Mehrstufenkampf (mehrere Angreifer in einer
  Runde, jede Stufe mit eigenem Vorher/Nachher), Plünderer-Raid (Id -2) und Aufstand ab. Reports
  ohne das Feld — Stationskampf, Schildüberquerung, Meldungen — betreffen keinen Stern und fallen
  per Konstruktion heraus, nicht über eine Ausnahmeliste, die gepflegt werden müsste.
- Warum ein **eigenes Feld** und nicht `winner_id`: beim kombinierten Angriff (AL-57) geht der Stern
  an den größten Beiträger, nicht an den Gruppenvertreter — und nur die letzte Stufe endet beim
  echten Besitzer. Geprüft, dass `system.owner_id` beim Reportbau bereits final ist (Zeile 7568/7580
  vor 7654). `PROTOCOL_VERSION` 4→5.
- Ein an Rebellen verlorener Stern wird gegen die **Rebellen** gebucht, nicht gegen „Neutral" — sie
  halten ihn, er ist nicht besitzlos.
- Tests über den echten `_process_turn_end()`: Neutralen-Eroberung, Spiegelbild beim Verteidiger,
  abgewehrter Angriff bewegt nichts (mit Positivkontrolle, dass der Kampf stattfand),
  Rebellenverlust, DE+EN-Rendering, Schweigen des Blocks ohne Ereignis, JSON-Round-Trip.

## #72 Gegenseitige Auslöschung: Verteidiger behält den Stern (RB-22, 2026-07-27)

- Untersuchung wie gewünscht — und sie hat die Sim **abgewählt**, statt sie zu fahren: der Fall tritt
  in 0,07 % aller Kämpfe und 0,2 % aller Aufstände auf (96 Spiele, 38.984 Kämpfe), also ~0,3 mal pro
  Spiel. Das liegt weit unter den ±6 pp Slot-Rauschen aus §17a; ein A/B hätte nur Rauschen geliefert.
  Details in BALANCE-ANALYSE §19.
- Entschieden wurde deshalb auf **Konsistenz**: nirgends sonst im Spiel hängt Besitz an Schiffen —
  ein entblößter Stern bleibt deiner und produziert weiter. Nur dieser Zweig ließ Besitz verdampfen,
  *weil* die Schiffe weg waren, und schenkte der nächsten Angriffswelle einen Stern ohne
  Eroberungsstrafe.
- Eine Regel für beide Fälle, an der Wurzel (`resolve_combat` gibt beim Unentschieden die
  **Verteidiger-Id** zurück). Alles andere fällt korrekt heraus: neutraler Verteidiger ist `-1`, der
  Stern bleibt also unbesessen; im Aufstand ist es der Garnisonsbesitzer, der Aufstand gilt als
  niedergeschlagen samt RB-20-Schutzfenster.
- Drei Fremdaufrufer vorher geprüft: der Raid liest nur Verlustzahlen, die Station bleibt konsistent
  leer beim Besitzer, der Abfang-Zweig ist durch sein `surviving > 0` abgesichert.
- Kontrolllauf über dieselben 96 Seeds: Siegverteilung **identisch** (25/33/8/27). Wie vorhergesagt.
- Berichtstexte sagen jetzt den Ausgang statt einen Sieger mit nichts: `cr_battle_draw_holds`,
  `cr_battle_draw_neutral`, `cr_rebellion_draw`. Bedingung ist ausdrücklich „**beide** Seiten hatten
  Schiffe" — ein von Batterien über einem leeren Neutralstern vernichteter Angreifer ist keine
  gegenseitige Auslöschung.

## #71 „Neutral gewinnt mit -" im normalen Kampfbericht (RB-21b, 2026-07-27)

- Nachfrage zu #70: passiert dasselbe beim Angriff auf einen echten Gegner? Am echten Kampfloop
  nachgestellt (Seed 503, 9 gegen 6): **ja, der Stern wird neutral** — Verteidiger verliert ihn,
  Angreifer bekommt ihn nicht. Das ist hier die *beabsichtigte* Regel und bleibt: niemand hat
  erobert, also wird auch keine Eroberungsstrafe fällig (Produktionsrate nachweislich unverändert).
- Falsch war nur die Berichtszeile: das generische „%s gewinnt mit %s" machte daraus
  **„Neutral gewinnt mit -"** — ein Sieg für eine Partei, die nie gekämpft hat. Jetzt derselbe
  Satz wie bei der Rebellion; der Textschlüssel heißt entsprechend `cr_battle_draw` statt
  `cr_rebels_draw`, weil er für jeden Kampf gilt.
- `_build_battle_outcome_text()` als reine Funktion herausgezogen (Muster #58). Positivkontrollen:
  ein gewonnener Kampf nennt weiter Sieger und Überlebende, und eine **neutrale Garnison, die
  übersteht**, ist ein Sieg und kein Unentschieden — sonst hätte die Prüfung „winner_id == -1"
  genau den falschen Fall miterwischt.

## #70 Aufstand mit beidseitiger Auslöschung galt als Rebellensieg (RB-21, 2026-07-27)

- Aus dem Playtest: Kampfbericht meldet „Rebellen: 6 F, Garnison: 9 F — Verluste Rebellen 6,
  Garnison 9" und dann **„Rebellen übernehmen die Kontrolle mit -"**. Eine Übernahme durch eine
  Streitmacht, die es nicht mehr gibt.
- Ursache: `resolve_combat` meldet das Unentschieden als `winner = -1` mit dem Kommentar „system
  becomes neutral" — und im Aufstand ist der **Angreifer ebenfalls -1**. Beide Fälle sind an der
  Siegerkennung nicht unterscheidbar, also lief das Unentschieden in den Rebellen-Zweig.
- Folgen waren nicht nur kosmetisch: der Stern wurde `is_rebel` — abklingende Rebellenproduktion,
  und bei der Rückeroberung die RB-14-Strafe **zusätzlich** zur normalen. Für einen Aufstand, den
  niemand überlebt hat. Jetzt bleibt er schlicht **neutral**, Rückeroberung ist eine gewöhnliche
  Neutralen-Eroberung ohne Strafe (PR-11).
- Ergebnistext als reine Funktion herausgezogen (`_build_rebellion_outcome_text`, Muster #58) —
  drei Ausgänge statt zwei, headless prüfbar.
- Test deterministisch über den echten `_process_rebellions()`: **Seed 28** erzeugt die beidseitige
  Auslöschung (6 gegen 6), **Seed 60** den echten Rebellensieg als Positivkontrolle — ohne den
  wäre nicht bewiesen, dass es Rebellensterne überhaupt noch gibt. Unentschieden sind selten:
  auf einem ungleichen Brett kam in 521 Aufständen keines vor, deshalb der feste Seed.
  Negativkontrolle liefert wörtlich den gemeldeten Satz.

## #69 Rebellionsverluste: eigene Überläufer zählten als Abschuss (SC-23, 2026-07-27)

- Einwand aus dem Playtest, und er stimmte: die Rebellenflotte ist im Code selbst eine **Summe aus
  zwei Teilen** — `production_rate × REBELLION_STRENGTH_FACTOR` Einheimische plus die
  übergelaufenen Garnisonsjäger. Gebucht wurden bisher **alle** gefallenen Rebellen als Abschuss.
- Zweiter, schwererer Teil: der **Übertritt selbst** tauchte nirgends auf. `defender_fighters` im
  Report ist bereits die Zahl *nach* dem Abzug, die Deserteure erschienen nur noch auf der
  Gegenseite — sie verschwanden lautlos aus der Bilanz.
- Beispiel (40 Garnison, 16 laufen über, Garnison gewinnt mit 8): vorher **16 Verluste / 31
  Abschüsse**, Rate 1.94 — ein Aufstand las sich wie ein Sieg. Jetzt **32 / 15**, Rate 0.47.
- Regel: jeder Überläufer ist ein eigener Verlust (er ist weg, ob er später fällt oder den Stern
  hält); von den gefallenen Rebellen zählt nur der einheimische Anteil
  (`1 − defectors / attacker_fighters`) als Abschuss. Exakt im **Erwartungswert**, nicht pro Schiff
  — der Kampf hält nicht fest, aus welcher Hälfte einer gemischten Streitmacht ein Verlust stammt.
- Braucht `rebellion_defectors` im Report → `PROTOCOL_VERSION` 3→4 (NET-14). Ein Report ohne das
  Feld ergibt Anteil 1.0, also exakt das alte Verhalten.
- Test über den **echten** `_process_rebellions()` (die beiden Zahlen entstehen nur dort), inklusive
  Randfall „Aufstand ohne Überläufer bleibt voller Abschuss". Falle beim Bauen: bei nur einem
  aktiven Spieler ist die Durchschnittsmacht die eigene → Verhältnis exakt 1.0, es kann nie ein
  Aufstand feuern; der Test braucht einen lebenden Gegenspieler. Negativkontrolle gefahren.

## #68 Statistik-Screen lag über dem Speicherfenster (UI-40, 2026-07-27)

- ~~**#68** „Beenden und Speichern" bei offenem Statistik-Screen: der Screen bleibt vorn~~ — der
  Beenden-Dialog selbst war nie betroffen (er liegt auf `TransitionLayer`, eine CanvasLayer über dem
  HUD). Das **Speicherfenster** liegt dagegen im HUD und wird in `_ready()` gebaut, der
  Statistik-Screen dagegen **beim ersten Öffnen** — als späteres HUD-Kind stand er damit immer
  darüber (gemessen: Index 18 gegen 16). Schichtung nach Bauzeitpunkt kann für ein spät gebautes
  Overlay nicht gelten: der Modal holt sich die oberste Position jetzt beim **Anzeigen**
  (`move_to_front()`).
- Zweite Hälfte desselben Fehlers: `_show_setup_screen()` blendet die In-Game-Overlays einzeln aus,
  Statistik-Screen und Diplomatie-Panel fehlten in der Liste — wer mit einem davon offen ins Menü
  ging, hatte es über dem Hauptmenü stehen.
- Neuer Testschritt `overlay` (`tools/overlay_layer_test.gd`): fährt die **echte Szene** headless,
  weil Schichtung eine Eigenschaft des Knotenbaums ist und ein selbstgebautes Ersatzkonstrukt
  darüber nichts beweisen würde. Prüft zusätzlich die Vorbedingung (Statistik startet oben) und die
  CanvasLayer-Ausnahme des Beenden-Dialogs — beides trägt still, beides bricht sonst unbemerkt.
  Gegen den Vorzustand verifiziert: 3 Fehlschläge, wörtlich „the save dialog is BEHIND the
  statistics screen (save 16, stats 18)".

## #67 Austauschrate als vierte Kurve im Verlauf (SC-22, 2026-07-27)

- Vierte Kurve im Kapitel Verlauf: **kumulative** Austauschrate mit Referenzlinie bei 1.0.
  Bewusst nicht die Rundenrate — die ist in jeder kampflosen Runde undefiniert, und diese Lücken
  hätten einer unterbrochenen Linie eine **zweite** Bedeutung gegeben, während sie in den übrigen
  Diagrammen ausschließlich „diese Runde nicht gesehen" heißt (SC-11). Der Kapiteltext benennt die
  Bedeutung im Ratendiagramm jetzt ausdrücklich.
- Vorbedingung, die dabei auffiel: `_accumulate_combat_stats` patcht den Verlaufseintrag nur, wenn
  es überhaupt Berichte gab — in Runden ohne Gefecht fehlten die Zähler also ganz. Im Spielstand des
  Melders **3 von 10 Runden**; das Diagramm liest die Felder direkt. `_record_stats_history()` legt
  sie jetzt beim Anlegen mit an, der Patch korrigiert nur noch die eigene Runde.
- Altstände werden beim Laden repariert (`_fill_history_counters`): Zähler der Vorrunde übernehmen.
  Das ist **exakt**, keine Schätzung — ein Eintrag hat die Felder genau dann nicht, wenn kein Bericht
  ankam, also genau dann, wenn sich der Zähler nicht bewegt hat. Verifiziert am echten Spielstand:
  Kurve läuft danach über alle 10 Runden durch.
- Vor dem ersten Gefecht gibt es keine Rate, dort beginnt die Kurve später.
- **Nachtrag (Deckel wieder entfernt):** der erste Wurf deckelte bei 3.0. Der Einwand war richtig —
  unbegrenzt ist die kumulierte Rate **nur bis zum ersten eigenen Verlust**, danach nie wieder. Der
  Deckel saß aber nicht nur im Sonderfall, sondern im `minf()` über *alle* Werte: eine echte 5:1
  wäre als 3:1 gezeichnet worden, also genau die stille Falschaussage, die dieser Screen sonst
  vermeidet. Jetzt wird die Rate gezeigt, wie sie ist; nur der wirklich unbegrenzte Fall (Abschüsse
  ohne einen einzigen eigenen Verlust) steht als **offener Kreis am oberen Rand**, ohne Linie und
  **außerhalb** des Achsenmaximums — sonst drückte eine verlustfreie Anfangsrunde die ganze Kurve
  platt. Der gefüllte Punkt wäre dort gleichbedeutend mit „exakt Achsenmaximum" gewesen.
- Tests (Schritt `stats`): Zähler in **jedem** Eintrag, Rate für „noch nichts", Deckel, Träger,
  Altstand-Reparatur mit Positivkontrolle, DE+EN-Kapiteltext. Negativkontrolle gefahren: ohne das
  Seeding meldet der Test die fehlenden Felder Runde für Runde.

## #66 Fremdes Bündnis wurde als eigenes angezeigt (AL-71, 2026-07-27)

- ~~**#66** Diplomatie-Panel zeigt ein Bündnis, das der Spieler nie geschlossen hat~~ —
  `alliances` und `alliance_negotiations` sind **globale** Listen: bei drei KI-Gegnern steht dort
  auch der Pakt zweier KIs miteinander. `_personalized_alliances()`/`_personalized_negotiations()`
  prüften die Mitgliedschaft nicht, sondern leiteten aus `player_a == current_player` einfach
  „dann ist der andere mein Partner" ab — bei einem fremden Paar kam so der falsche Partner heraus
  und wurde als **eigenes** Bündnis samt „Kündigen"-Knopf präsentiert. Im Spielstand des Melders:
  Bündnis Warlord(3)↔Opportunist(2), angezeigt beim Menschen (1) als „Warlord — aktiv".
- Schaden blieb bei der Anzeige: `_hotseat_alliance_terminate` und `_hotseat_alliance_approve`
  prüfen die Mitgliedschaft sehr wohl, der Knopf tat also nichts. Entschieden wird trotzdem auf der
  Anzeige. MP war nie betroffen — dort personalisiert der Server pro Client (#56).
- Regressionstest in `tools/alliance_notice_test.gd` (Schritt `notice`), mit Positivkontrolle: das
  **eigene** Bündnis in derselben Liste muss weiter durchkommen. Gegen den Vorzustand verifiziert —
  dort meldet der Test wörtlich „an uninvolved player is shown an alliance … partner_id: 3".

## #65 Bilanz nach Gegner aufgeschlüsselt (SC-21, 2026-07-27)

- Rebellionskämpfe **waren** schon erfasst (`is_rebellion`-Zweig, der Report trägt seit §4.4
  `defender_id`) — sie verschwanden nur im Gesamttopf. Jetzt zusätzlich `_stats_combat_foes`:
  je Spieler eine Zeile, dazu **Rebellen, Plünderer, Neutrale** und „Nicht zuzuordnen", sortiert
  nach Größe der Auseinandersetzung, unter den Summen, auf die sie sich addieren.
- Zwei Fallen, die es ohne echten Erzeuger nicht gegeben hätte: (a) **Rebellen haben keine
  Owner-Id** — ein Rebellenstern ist neutral, die Niederschlagung wäre also unter „Neutral"
  gelandet; deshalb trägt der Kampfreport jetzt `defender_is_rebel`. (b) Die Schild-Reports nannten
  den Gegner nur **im Namen**, nicht als Id → `shield_owner_ids`/`crosser_id` ergänzt (deshalb
  `PROTOCOL_VERSION` 2→3, NET-14). Bei mehreren Linienbesitzern in einem Leg (SL-16) bleibt es
  bewusst unzugeordnet statt geraten.
- Der Gegner wird **in `_combat_stats_from_report` selbst** bestimmt — die einzige Funktion, die
  Reporttyp und eigene Seite ohnehin kennt; eine zweite Funktion über dieselben Zweige wäre
  auseinandergelaufen.
- Altstände: Summen ohne Aufschlüsselung wandern beim Laden **geschlossen** in „Nicht zuzuordnen",
  sonst gingen die Zeilen sichtbar nicht auf die Summe auf.
- Tests (Schritt `stats`): alle Buckets, Summenprobe, kein Leerzeile-Bucket, DE+EN-Rendering,
  JSON-Round-Trip mit int-Keys auf **beiden** Ebenen — und `defender_is_rebel` + Plünderer-Raid
  durch den **echten** `_process_turn_end()`. Negativkontrolle gefahren: ohne das Flag bucht der
  niedergeschlagene Aufstand nachweislich auf `-1` (Neutral).

## #64 Statistik-Screen: Absturz beim zweiten Öffnen + Bilanz nach dem Laden leer (2026-07-27)

- ~~**#64a** `Out of bounds get index '4' (on base: 'Array')` in `_on_stats_chapter_pressed`~~ —
  `_on_stats_pressed()` baut die Kapitelliste bei jedem Öffnen neu und gibt die alten Buttons per
  `queue_free()` frei. Das ist **aufgeschoben** bis zum Frame-Ende, die alten Knoten bleiben also
  Kinder, während die neuen vier dazukommen: ab dem **zweiten** Öffnen lief die Highlight-Schleife
  über 8 Kinder und indizierte damit in `STATS_CHAPTERS.keys()` (4) hinein. Fix: `remove_child()`
  vor `queue_free()` (nebenbei verschwindet die kurz doppelte Liste), und das Highlight matcht den
  auf dem Button hinterlegten `chapter_key` statt der Kindposition. **Der Hilfe-Screen hatte
  denselben Defekt** (gleiches Muster, `_on_help_chapter_pressed`) und ist mitgefixt.
- ~~**#64b** BILANZ meldet „Noch keine Gefechte", obwohl Sterne erobert wurden~~ — nicht die
  Verbuchung: `save_game` schrieb im Autosave des Melders 70 Abschüsse / 44 Verluste für den
  Menschen. Verloren ging es beim **Laden**. `_start_game_from_state()` leert `_stats_combat`/
  `_stats_history` wie jede andere Partie-Sammlung und stellt danach über `_apply_network_state()`
  wieder her — das ist der **MP**-Zustand, der beide Reihen per Konstruktion nicht trägt
  (`serialize_for_player` streicht sie, SC-19). Geschrieben, aber nie zurückgelesen: `deserialize()`,
  das genau das täte, benutzt nur der Hotseat-Snapshot. Fix `_restore_stats_from_state()` (SC-12a),
  aufgerufen **vor** `_apply_network_state`, damit dessen abschließender `_record_stats_history()`
  auf der wiederhergestellten Kurve landet statt eine neue zu beginnen.
- Regressionstest in `tools/stats_snapshot_test.gd` (Schritt `stats`): echter Serializer + JSON-Hop,
  danach Restore und Rendern. Gegen den Vorzustand verifiziert — mit ausgehängtem Restore meldet der
  Wirtschaft-Text wörtlich „No battles yet." und die Kurve 0 von 1 Punkten.

## #63 Server-Start zog LLM-Züge für unbesetzte Partien (2026-07-26)

- ~~**#63** Beim Serverstart geladene Partien sollen erst „ziehen", wenn sich ein Mensch anmeldet~~ —
  `server_main._restore_sessions()` stellt beim Start **jede** gespeicherte Partie wieder her, und
  `resume_from_save()` endete mit `_start_ai_gathering()`. Zu diesem Zeitpunkt ist per Konstruktion
  **niemand** verbunden (beide Aufrufer stellen zuerst wieder her und lassen den Client danach
  reconnecten) — jede wiederhergestellte Partie hat also sofort eine volle Runde KI-Entscheidungen
  geholt, bei einem LLM-Slot heißt das ein Modellaufruf pro Spieler, für Partien, die niemand spielt,
  und womöglich bevor der Modellserver überhaupt läuft.
- Fix (MP-77a): `_start_ai_gathering()` prüft `_any_human_connected()` (das Prädikat aus
  `_check_abandon`, jetzt geteilt) und **merkt sich** die ausgelassene Sammlung in
  `_gathering_deferred`; `reconnect_player()` startet sie beim ersten Verbinden nach. Unbedenklich:
  ohne Menschen löst ohnehin keine Runde auf, `_resolve_turn()` sammelt notfalls inline nach, und der
  Weltzustand steht bis zur Auflösung still — die spätere Sammlung liest exakt denselben Rundenanfang.
- Regressionstest `tools/deferred_gather_test.gd` (Schritt `defer` in `run_checks.sh`): echte Kette
  (echte Session startet + speichert, zweite stellt wieder her), nur der WebSocket-Transport ist tot.
  Gegen den Vorzustand verifiziert — dort sammelte die unbesetzte Partie 2 Entscheidungen in 30 Frames
  (KI-Slot **und** der abwesende Mensch, für den die KI einspringt), jetzt 0.

## #62 1-Spieler-Partie endete nie (2026-07-26)

- ~~**#62** `max_players: 1` + „conquest": der Sieg feuert nicht~~ — nicht der Siegcheck war schuld.
  `UniverseGenerator._select_player_starts()` baute im Zweig `player_count <= 1` per Ternär ein
  **untypisiertes** `Array` und wollte es als `Array[int]` zurückgeben. Das schlägt zur Laufzeit fehl,
  der Aufrufer bekam nichts — die einzige Partei startete **ohne System**, wurde in Runde 1 als
  ausgeschieden markiert, und der Eroberungszweig (der genau EINEN Überlebenden braucht) konnte
  danach nie mehr greifen: die Session löste Runde um Runde auf, in meinem Testlauf 896 Stück.
  Nur bei genau einem Spieler erreichbar, deshalb bis jetzt unentdeckt. `U-13` ergänzt.
- Praktischer Nebeneffekt: eine 1-Spieler-Eroberungspartie endet jetzt sofort — und ist damit genau
  das billige Spielende, das dem `reveal`-Szenario vorher fehlte. Die dort dokumentierte Lücke
  („Endstand-Broadcast nicht automatisiert") ist damit geschlossen: Phase B des Tests fährt eine
  Solopartie bis `game_over` und prüft den ungefilterten Zustand. Gegen den alten Zustand
  verifiziert — der Test meldet dann namentlich `#62`.

## #61 Schildverluste sichtbar und zählbar (2026-07-26)

- ~~**#61** Schild-Attrition vernichtet Flotten ohne jede Meldung~~ — `_apply_shield_attrition()`
  reduzierte die Flotte, und war sie leer, verschwand sie kommentarlos aus `fleets_in_transit`. Kein
  Bericht, kein Hinweis: die Flotte kam einfach nie an. `SL-17` hat dieses Schweigen sogar als
  gewolltes Verhalten festgeschrieben — jetzt durch **SL-17a** ersetzt.
- Neuer Berichtstyp `is_shield_loss`, erzeugt **innerhalb** von `_apply_shield_attrition()` — damit
  sind alle sechs Aufrufstellen auf einen Schlag abgedeckt. Ein Bericht pro Flotte und Etappe, auch
  wenn mehrere Linien gekreuzt werden (SL-16); nennt Besitzer der Linie, Verluste, und entweder
  „vollständig vernichtet" oder was durchkam und wohin es weiterfliegt. Ein mitfliegender Träger wird
  mitgenannt: jede Aufrufstelle verwirft die Flotte, sobald Jäger und Bomber weg sind, der Träger geht
  also mit unter.
- Position als skalare `report_pos_x`/`report_pos_y` statt `Vector2` — letzteres überlebt den
  JSON-Sprung im MP nicht. Der gemeinsame Berichtsschluss versteht die Skalarform jetzt und
  projiziert sie korrekt durch die Kartentransformation (FUT-23).
- Zählt in der FUT-48-Bilanz als reiner Verlust (SC-18 aktualisiert). Textaufbau als
  `_build_shield_loss_text()` herausgezogen, damit er headless prüfbar ist (#58-Muster); Test fährt
  das echte `_apply_shield_attrition()`, nicht ein Fixture.
- Auf Nachfrage geprüft: **Abfangflotten**. Der Weg dorthin (Schildlinie), das Gefecht selbst und
  der Fall „nichts gefunden" waren abgedeckt — aber **nicht**, dass EF-20 die Abfangflotte
  *unabhängig vom Ausgang* auflöst. `attacker_*_losses` deckt nur das Gefecht; wer mit Überlebenden
  gewann, verlor sie trotzdem, und sie tauchten weder im Bericht noch in der Bilanz auf. Jetzt über
  `survivors_lost_*` (wie SS-38) mit eigener Formulierung statt „mit Station verloren" (SC-17a).
- **Symmetrisch nachgezogen (SL-17b):** der Besitzer der Linie bekommt eine eigene Meldung
  (`is_shield_crossing`) und die Abschüsse in seiner Bilanz. Werden Linien **zweier** Spieler auf
  einer Etappe gekreuzt, wird pro Linienbesitzer getrennt gezählt — sonst bekämen beide die volle
  Summe gutgeschrieben. Bewusst **ohne das Ziel** des Durchfliegenden: eine Linie registriert einen
  Durchflug, keinen Flugplan. Und **beide** Seiten hören auch von einem Durchflug **ohne Verluste** —
  „ungeschoren durch" sagt dem einen, dass die Linie zu schwach ist, und dem anderen dasselbe.

## #60 Kündigungsfrist bindet wieder — Sicht asymmetrisch (2026-07-26)

- ~~**#60** Wie ist die Bündnis-Sichtbarkeit nach Kündigung bis zum Auslaufen? Asymmetrisch sinnvoll?~~
  Ausgangsbefund: **die Frist band gar nichts.** Jeder Konsument verlangte `status == "active"`, also
  endeten mit der Kündigung schlagartig Kampfschutz, geteilte Sicht, kombinierte Wellen, Garnison und
  Geschenke — die beiden konnten sich in der Folgerunde sofort beschießen. `notice_rounds` war nur noch
  eine Sperrfrist für ein neues Bündnis plus die Panel-Anzeige. Neu geregelt in zwei Hälften, die
  bewusst gegeneinander laufen:
  - **AL-23a — die Frist bindet wieder, symmetrisch:** kein Kampf gegeneinander, Garnison,
    kombinierter Angriff/Verteidigung, Geschenke. Über `_alliance_binds()` (`active` **oder**
    `terminating`) in `_are_allied()`, `_get_ally_ids()`, `_are_allied_gs()`. **Ausnahme gemeinsamer
    Sieg:** der verlangt weiter `active` — sonst könnte ein Paar kündigen, alle Schlachtfeldvorteile
    behalten und trotzdem zusammen gewinnen. Gilt für **beide** Siegformen über das eigene Prädikat
    `_alliance_intact()`; die Eroberungs-Variante (letzte zwei Überlebende) hing zunächst noch an
    `_are_allied()` und hätte damit während der Frist ausgelöst — also genau das Gegenteil des
    Dominanz-Zweigs zwei Bildschirme darunter. Auf Nachfrage gefunden, der Test deckt jetzt beide ab.
  - **AL-23b — die Sicht endet asymmetrisch und sofort:** wer kündigt, verliert sie im selben Moment;
    der Gekündigte behält sie bis zur Auflösung. Begründung: der Kündigende bestimmt den Zeitpunkt —
    symmetrisches Behalten wäre ein freies Aufklärungsfenster für den, der aussteigt; symmetrischer
    Verlust (der alte Zustand) macht die Frist leer. Über neues `_get_vision_ally_ids()` (FoW,
    System-Memory, Blips, Flottenpfeile, Flotten-Zusammenfassung) und dieselbe Regel in
    `serialize_for_player()` — das ist der autoritative Filter, der Client-Teil allein wäre Deko.
- KI-Inkonsistenz mit erledigt: `AiController._get_ally_ids()` zählte seit jeher alles, was **nicht**
  `dissolved` ist — die KI plante also während der ganzen Frist als Verbündete, während die Engine die
  beiden schon als Fremde behandelte (die KI griff einen Partner nicht an, den ein Mensch längst
  angreifen durfte). AL-23a entscheidet den Widerspruch zugunsten der KI-Seite; die Funktion schreibt
  die Regel jetzt explizit hin statt sie als „nicht dissolved" zu implizieren.
- MP-Detail: die personalisierte Bündnisform trägt kein `player_a`/`player_b` (#56), der Client kann
  also gar nicht wissen, wer gekündigt hat. `_alliances_for()` liefert dafür ein per-Empfänger
  abgeleitetes `i_terminated` mit (AL-30 ergänzt).
- Neuer Test `tools/alliance_notice_test.gd` + Schritt `notice` in `run_checks.sh`: beide Bündnisformen
  und der Serializer, mit Positivkontrolle (aktives Bündnis unverändert) und Negativkontrolle
  (aufgelöstes zählt nicht). Ohne den Fix schlägt er mit 4 Checks fehl. Hilfetexte DE+EN und AL-23a/b,
  AL-30, AL-59 in REQUIREMENTS.md ergänzt.
- ⚠ **Balance ungemessen.** Die Heuristik-Diplomatie läuft in der Sim-Harness nicht (nur der
  LLM-Zweig wendet `diplomacy_actions` an), der grüne `sim`-Schritt sagt darüber also nichts. Ob die
  Kündigung dadurch zu teuer wird, müsste über die MP-Harness oder einen LLM-Lauf gemessen werden.

## #59 Spieler heißt plötzlich „Player 2 2" (2026-07-25)

- ~~**#59** Zweiter Spieler heißt jetzt „Player 2 2", hieß am Anfang „WebUser" — ist das so gewollt?~~
  Nein, zwei Fehler, die sich gegenseitig hochschaukeln:
  1. **Selbstkollision beim Reclaim.** `join_player()` hat auf dem IN_PROGRESS-Pfad
     `_unique_player_name()` gegen eine Liste geprüft, die den zu übernehmenden Slot **selbst** noch
     enthielt. Wer sich unter seinem eigenen Namen zurückholt, kollidiert also mit sich selbst und
     bekommt einen Suffix — „Player 2" → „Player 2 2". Bei jeder weiteren Übernahme/Reclaim-Runde
     kann eine weitere Stufe dazukommen. Fix: `_unique_player_name(name, target_slot)` schließt den
     Slot aus, dessen Name gerade ersetzt wird.
  2. **Name überlebt keinen Neustart.** Der Spielername war das einzige Verbindungsfeld, das nicht in
     `user://settings.cfg` gespeichert wurde (die Serveradresse schon, GS-20). Nach jedem Neustart kam
     der Client deshalb mit dem generischen Default „Player 2" statt „WebUser" zurück — und benannte
     den Slot damit still um. Genau das ist der Weg von „WebUser" zu „Player 2", bevor (1) daraus
     „Player 2 2" machte. Wird nur in ein **leeres** Feld zurückgeschrieben, überschreibt also nie
     etwas Frischgetipptes.
- `tools/host_ai_takeover_test.gd` erweitert: B reklamiert jetzt unter **A's eigenem Namen** und der
  Test liest den Namen aus dem `game_started`-State. Ohne den Fix schlägt er mit `name 'HostA 2'` fehl.
  MP-70 und GS-20 in REQUIREMENTS.md präzisiert.

## #58 Raid-Dialog überarbeitet (2026-07-25)

- ~~**#58** Raid-Dialog: Texte nicht lokalisiert, Stern nicht markiert, ankommende Flotte fehlt,
  „0 B" überflüssig, bei null Überlebenden lieber „Flotte vollständig zerstört"~~ — alle fünf
  behoben. Der Raid-Zweig in `_show_combat_report()` war in jeder Hinsicht der Ausreißer: fest
  verdrahtetes Englisch neben einem lokalisierten „Schließen"-Button, rohes `%d F, %d B` statt
  `_format_fb()` (das die Null überall sonst weglässt), und eine **eigene Kopie** der
  Panel-Verankerung — die genau deshalb das `set_selected(true)` vergaß (und das
  `set_selected(false)` des vorherigen Berichts, also blieb eine alte Markierung stehen). Der Zweig
  baut jetzt nur noch den Text und fällt in den gemeinsamen Schluss durch; damit ist die
  Sternmarkierung automatisch korrekt und kann nicht wieder auseinanderlaufen.
- Zusätzlich gefunden, ohne dass es gemeldet war:
  - **Beide Streitkräfte fehlten.** Der Bericht zeigte nur Verluste, ohne Bezugsgröße — jetzt
    Garnison-vorher und Raid-Flotte mit Stärke (inkl. Moral-Anzeige wie im Standardbericht).
  - **Verbleibende Garnison** als Ergebnis: ein Raid ändert nie den Besitzer, das *ist* das Ergebnis
    für den Verteidiger.
  - **Gestrandete Überlebende.** Existiert die Heimatbasis nicht mehr, entsteht **keine**
    Rückflug-Flotte — der alte Text versprach trotzdem „Survivors returning to base". Eigene Zeile.
  - **Träger im Verband** wurde nie erwähnt, obwohl er mit zurückfliegt.
- Gleiche Krankheit, gleich mitbehandelt: die drei **FUT-35-Contested-Berichte** (Rotationsankündigung,
  Rotation erfolgt, Prämie) und die Sofort-Prämie im Standardbericht waren ebenfalls hart auf Englisch
  verdrahtet — jetzt über `ui_strings.gd`.
- Neuer Test `tools/raid_report_test.gd` + Schritt `raid` in `run_checks.sh`: prüft DE und EN, dass
  keine Null-Komponente gedruckt wird, dass beide Streitkräfte benannt sind, und die beiden leicht
  wieder kaputtgehenden Fälle (vollständig zerstört / gestrandet). Dafür wurde der Textaufbau als
  `_build_raid_report_text()` herausgezogen — vorher steckte er in einer Funktion, die das ganze HUD
  braucht. RD-07 in REQUIREMENTS.md präzisiert.

## #57 Sperre nach „End Turn" greift nicht (2026-07-25)

- ~~**#57** Obwohl ich gewartet habe, konnte ich Flotten losschicken. Diese Flotten sieht mein
  Bündnispartner dann nicht~~ — die #54-Sperre gatete nur die **Einstiegspunkte** (Doppelklick,
  Rechtsklick-Send, Modus-Buttons). Zwei Wege blieben offen: ein Panel, das **vor** „End Turn"
  geöffnet war, bleibt stehen und behält klickbare Buttons (Send-Bestätigen, Produktion,
  Stationsbau); und Tap-to-Send auf Touch braucht gar keinen Modus, nur eine ausgewählte Quelle —
  und Auswahl ist unter der Sperre absichtlich weiter erlaubt. Der Schaden war größer als „passiert
  nichts": main.gd mutiert das lokale Brett **optimistisch vor** dem Backend-Aufruf, der Server
  weist den Befehl ab → eine Flotte, die nur auf dem eigenen Schirm existiert, für niemanden sonst
  sichtbar (daher „der Bündnispartner sieht sie nicht"), bis der nächste Snapshot sie stillschweigend
  wieder wegräumt. Fix: (a) neuer `_orders_locked()`-Check in **jedem** Order-Handler (23 Stellen),
  (b) `_cancel_all_action_modes()` schließt jetzt auch alle Order-Panels, nicht nur die Modi,
  (c) Touch-Tap-to-Send fällt unter Sperre auf reine Auswahl durch. SM-25 in REQUIREMENTS.md
  präzisiert.
- Zweite Hälfte serverseitig: `_queue_order()` hat einen Befehl nach der Abgabe **kommentarlos**
  verworfen — deshalb gab es überhaupt keine Rückmeldung. Jetzt antwortet der Server mit
  `order_rejected` (`reason: "turn already submitted"`). Passend dazu: **`order_rejected` wurde
  clientseitig nie behandelt**, auch Validierungsfehler verschwanden also spurlos — jetzt Signal
  durch `network_client` → `game_backend` → `main.gd` mit Meldung im Info-Label. Kein
  PROTOCOL_VERSION-Bump nötig: die Nachricht existierte im Katalog bereits (NET-08), sie wurde nur
  nie gesendet bzw. gelesen. NET-08 präzisiert.
- Neuer Test `tools/post_submit_test.gd` + Szenario `postsubmit` in `run_mp_test.sh`: zwei
  Menschen, A gibt ab, B lässt sich Zeit (dadurch deterministisch), A schickt trotzdem eine Flotte →
  muss `order_rejected` bekommen **und** die Flotte darf im aufgelösten Zustand nicht existieren.
  Ohne den Fix schlägt er mit „swallowed WITHOUT an order_rejected reply" fehl.
- Nicht automatisiert (UI-gebunden, bleibt Playtest): dass die Panels beim Abgeben wirklich
  zugehen, und der Touch-Pfad.

## Nachtrag zu #56: dim-Spur auch für geteilte Bündnis-Blips (2026-07-25)

- ~~Bündnis-Blips ohne Richtung~~ — die Phase-4-Zweige („Kontakte teilen, die nur der Partner
  erfasst", AL-49a) schrieben nur den hellen Aktuell-Blip, nicht den gedimmten Vorrunden-Blip. Erst
  das Paar macht Kurs und Geschwindigkeit lesbar und ist Voraussetzung fürs Abfangen (EF-20) — ein
  geliehener Kontakt war also ein Punkt ohne Richtung. Ursache war schlicht Copy-Paste: der
  Spur-Block stand viermal im Code, die Phase-4-Zweige hatten ihn nie mitbekommen. Jetzt ein einziger
  Helfer `_write_blip_trail()` mit sechs Aufrufstellen (SP FoW-Off, SP eigene Sensoren, SP Phase 4,
  MP eigene Sensoren, MP Phase 4, MP-Client FoW-Off).
- Nebenbefund dabei behoben: die FoW-Off-Stelle im MP-Client trug eine handgeschriebene Kopie der
  Leg-Geometrie, die älter als `_fleet_leg()` ist und die reload-/parked-/Marodeur-Fälle nie bekam —
  ein Marodeur (`source_system_id = -1`) bekam seine Spur vom Kartenursprung (0,0) gezeichnet.
- Neuer Test `tools/ally_blip_test.gd` + Schritt `blip` in `run_checks.sh`: Kontakt, den nur der
  Partner erfassen kann, muss beide Blips liefern (mit Negativkontrolle ohne Bündnis). Ohne den Fix
  schlägt er mit „shared blip has no dim trail" fehl. AL-49(a) in REQUIREMENTS.md präzisiert.

## #56 Bündnisflotten im MP unsichtbar — zwei Bündnis-Datenformen (2026-07-25)

- ~~**#56** Überall neueste Versionen, Flotten des Bündnispartners trotzdem überhaupt nicht sichtbar~~
  — der Float/Int-Fix von #55 (Commit 95c4478) war nötig, aber nicht hinreichend: er hat die *falsche*
  Datenform abgesichert. `alliances` kann auf dem Client **zwei** Formen enthalten. Die Engine-Form
  (`player_a`/`player_b`) gilt in SP, Hotseat, Spielständen und in der Server-eigenen Spielkopie; ein
  **MP-Client bekommt dagegen die personalisierte Form** aus `game_session._alliances_for(pid)`, die pro
  Empfänger umgeschrieben wird und nur noch `partner_id` trägt — `player_a`/`player_b` fehlen komplett.
  `_get_ally_ids()`/`_are_allied()` lasen ausschließlich `player_a`/`player_b` und lieferten im MP
  deshalb **immer** eine leere Bündnisliste: keine Bündnisflotten-Pfeile (#55/AL-48b), keine
  client-seitige geteilte Sicht, `_are_allied()` überall falsch. Unauffällig blieb das, weil das
  Diplomatie-Panel über `_personalized_alliances()` direkt `partner_id` liest und das Bündnis brav als
  „aktiv" anzeigt. Fix in `main.gd`: beide Helfer verstehen jetzt beide Formen (die personalisierte
  Liste kann naturgemäß nur für `current_player` antworten), `_normalize_alliances()` castet
  `partner_id` mit. `tools/alliance_json_hazard_test.gd` um einen zweiten Teil erweitert, der die
  **echte** `_alliances_for()` fährt statt einer handgeschriebenen Kopie ihrer Ausgabe — schlägt ohne
  den Fix exakt mit `_get_ally_ids(1)=[]` fehl. AL-48(b) in REQUIREMENTS.md präzisiert.
- Nebenbefund: `run_mp_test.sh` brach die gesamte Suite mit „port 7778 already in use" ab, sobald ein
  eigener Client am öffentlichen Server hing — `lsof -i :PORT` matcht auch *ausgehende* Verbindungen mit
  dieser Portnummer am Gegenende. Jetzt `lsof -iTCP:PORT -sTCP:LISTEN` an allen drei Stellen.

## Nachtrag: Host nach AI-Übernahme dauerhaft ausgesperrt (2026-07-24)

- ~~"No open slots" trotz freiem Slot — Server-Log zeigt AI-Übernahme für Spieler 0~~ — Live-Log auf
  dem Produktivserver hat den Bug endlich eindeutig belegt: Heartbeat hat korrekt erkannt, dass Peer 3
  (Spieler 0 = "Spieler 1" in der UI) tot ist ("no pong for 45s — dropping"), danach lief das
  Reconnect-Fenster ab: `GameSession DPEF: reconnect timeout for player 0 — AI permanent takeover`.
  Ab da kam niemand mehr rein: `reconnect_player()` weist einen `ai_permanent`-Slot für JEDEN Spieler
  pauschal ab (Token ist tot), und `join_player()`s Slot-Suche für laufende Spiele startet bewusst bei
  Slot 1 (damit kein Fremder dem Host die Identität klaut, solange der noch regulär reconnecten
  könnte) — das machte aber auch den Ai_permanent-Reclaim-Zweig für Slot 0 unerreichbar, den Slot 1+
  längst hatten. Der Host war bis zum manuellen Server-Neustart ausgesperrt (der Neustart „behebt" es
  nur, weil `ai_permanent` nicht Teil des Resume-Rebuilds ist und damit stillschweigend verschwindet).
  Fix in `join_player()` (`game_session.gd`): derselbe Ai_permanent-Reclaim-Check, den Slot 1+ schon
  hatte, jetzt auch für Slot 0. Neuer permanenter Test `tools/host_ai_takeover_test.gd` +
  `host_takeover`-Szenario in `run_mp_test.sh` (eigener dedizierter Server mit schnellem
  `--reconnect-timeout`, drei Verbindungen: Host A, Zweitspieler C hält das Spiel „lebendig" fürs
  Reconnect-Fenster, B reklamiert danach Slot 0 frisch) — gegen und mit Fix verifiziert (schlägt exakt
  mit „no open slots" fehl ohne den Fix). `MP-70` in REQUIREMENTS.md präzisiert.

## Nachtrag: Heartbeat-Defaults verschärft + Protokoll-Fehlermeldung (2026-07-24)

- ~~"No open Slots" trotz Server-Neustart mit Heartbeat-Fix~~ — Live-Fall auf dem produktiven Server:
  nach dem Update auf `PROTOCOL_VERSION` 2 (Linux-Client verbindet sich problemlos) blieb Spieler 1
  über die Web-Version trotzdem ausgesperrt; erst ein zweiter, manueller Server-Neustart half. Ursache
  nicht im Reconnect-Code selbst — `_restore_sessions()` setzt beim Start ausnahmslos jeden Spieler
  auf `disconnected` — sondern Timing: der Heartbeat braucht bis zu `interval + timeout` (bisher
  15s+45s ≈ 60s), um eine neu verwaiste Verbindung zu erkennen und den Slot freizugeben; ein manueller
  Neustart ist sofort, das ist schneller als abzuwarten, sieht dadurch aber wie ein Heartbeat-Fehlschlag
  aus. Defaults verschärft: `HEARTBEAT_INTERVAL_SEC_DEFAULT` 15s→**5s**, `HEARTBEAT_TIMEOUT_SEC_DEFAULT`
  45s→**15s** (Erkennungsfenster jetzt ≤20s), Verhältnis 3:1 wie vorher beibehalten. `ship_types.gd` +
  Parameter-Kapitel in REQUIREMENTS.md aktualisiert; `multiclient`/`protocol`/`standing`-Szenarien
  manuell gegen die neuen Defaults nachgefahren (kein `run_mp_test.sh`-Schritt dafür geändert, da der
  `heartbeat`-Test ohnehin eigene, noch schnellere Werte per CLI-Flag setzt).
- ~~Protokoll-Fehlermeldung mischte Sprachen und beschuldigte immer den Client~~ — Web-UI (Deutsch)
  zeigte "Fehler: protocol version mismatch: server 1, client 2 — update the client", obwohl in dem
  Fall der SERVER veraltet war (server 1 < client 2). Server meldet jetzt nur noch die nackten
  Versionsnummern ohne Verdikt; `_localize_server_error()` (`multiplayer_lobby.gd`) entscheidet
  client- und sprachseitig korrekt, wer wirklich veraltet ist (`mp_err_protocol_client_outdated`/
  `mp_err_protocol_server_outdated`, DE+EN). NET-13 in REQUIREMENTS.md entsprechend angepasst.

## Nachtrag: Bündnis-Flotten-Pfeile & Send-Dialog-Klick (2026-07-24)

- ~~Verbündete Flotten werden doch nicht dargestellt~~ — #55 war korrekt implementiert, griff im MP
  aber nie: `state.get("alliances", [])` kommt nach dem WebSocket-JSON-Roundtrip mit `player_a`/
  `player_b` als **float** an (gleiche Falle wie beim serverseitigen `resume_from_save()`-Fix aus dem
  Findings-Batch), `_get_ally_ids()` reichte diese Floats unverändert durch, und
  `fleet.owner_id in ally_ids` (`owner_id` ist `int`) lieferte deshalb still `false` — Pfeile wurden
  nie gezeichnet, obwohl der Server längst die vollen Flottendaten schickte (das galt vermutlich
  schon für die alte Blip-Variante vor #55, nur fiel ein fehlender Blip kaum auf). Fix:
  `_normalize_alliances()`/`_normalize_negotiations()` (main.gd) casten die ID-Felder beim Empfang
  auf `int` — an beiden Client-Einstiegspunkten (MP-State-Apply UND `load_game()`, wo derselbe
  Roundtrip-Fehler beim Speicherstand-Laden auftrat). Neuer permanenter Test
  `tools/alliance_json_hazard_test.gd` (+ `alhaz`-Schritt in `run_checks.sh`) reproduziert den
  Roundtrip und hätte den Bug gefangen.
- ~~Abbruch Senden-Menü durch Klick links/rechts: Aktion auf dem Ziel unter dem Zeiger fehlt~~ — der
  Klick brach das Menü korrekt ab, aber die eigentlich vorgesehene Folgeaktion (links = Ziel
  auswählen, rechts = neu anvisieren, UI-01c/UI-01d) lief nie: `_unhandled_input()`s Abbruch-Zweig
  feuert vor der Area2D-Physik-Picking-Signalkette und verschluckt den Klick per
  `set_input_as_handled()`, bevor `_on_system_clicked`/`_on_system_right_clicked` je aufgerufen
  werden — der Stern-Fallthrough dort war totes Codeziel. Fix: `_unhandled_input()` macht jetzt selbst
  den Stern-Hittest (`_system_at_world()`, dieselbe Funktion wie beim Rechts-Doppelklick in
  `_input()`) und ruft bei Treffer direkt `_on_system_clicked`/`_on_system_right_clicked` auf, sonst
  nur `_on_send_cancelled()`.

## MP-Heartbeat: verwaiste Verbindungen erkennen (2026-07-24)

- ~~Web-Client konnte DPEF nicht mehr betreten: "No open Slots" trotz freiem Slot~~ — Ursache
  gefunden und behoben: die einzige Möglichkeit, wie der Server einen getrennten Peer bisher
  erkannte, war `WebSocketPeer.STATE_CLOSED` — ein sauberer Close oder TCP-Reset. Ein Socket, der
  still stirbt (Browser-Tab im Hintergrund/gekillt, Netzwerk ohne sauberen Close), bleibt für den
  Server für immer „verbunden" — keiner der Reconnect-/KI-Übernahme-/Abandon-Timer startet je,
  weil `on_player_disconnected()` nie aufgerufen wird; der Slot bleibt belegt. Fix: Anwendungsebene-
  Heartbeat — Server sendet periodisch `{"type":"ping"}`, Client antwortet sofort mit
  `{"type":"pong"}`; bleibt die Antwort `--heartbeat-timeout` (Default 45s) lang aus, schließt der
  Server den Peer aktiv und behandelt es exakt wie einen normalen Disconnect — die komplette
  bestehende Reconnect-/KI-Übernahme-Logik greift dadurch unverändert. `PROTOCOL_VERSION` 1→2
  (neue Nachrichtentypen). Server: `--heartbeat-interval=`/`--heartbeat-timeout=` CLI-Flags,
  Default 15s/45s (`ship_types.gd`). Neuer permanenter Test `tools/heartbeat_test.gd` +
  `heartbeat`-Szenario in `run_mp_test.sh` (eigener dedizierter Server mit schnellem Timeout,
  1s/3s) — End-to-End gegen einen echten headless Server verifiziert (Peer antwortet bewusst nie
  auf Pings, Server schließt ihn exakt nach dem konfigurierten Timeout, `on_player_disconnected`
  feuert korrekt). `NET-15` + Parameter-Kapitel in REQUIREMENTS.md ergänzt.

## #55 Fleetdisplay im Bündnisfall (2026-07-24)

- ~~**#55** Fleetdisplay im Bündnisfall nicht nachvollziehbar, wie soll es denn sein?~~ — geklärt und
  behoben: verbündete Flotten bekamen bislang Gegner-Behandlung (unscharfer Blip, keine exakten
  Zahlen, kein Ziel/ETA, nicht mal in der Flottenzusammenfassung) — obwohl das Bündnis für Sterne
  bereits volle Sensordaten gewährt (AL-48a). Jetzt volle Parität mit eigenen Flotten: echter Pfeil
  mit exakten Jäger/Bomber/Träger-Zahlen und ETA-Position, aber in der Farbe des Verbündeten statt
  der ETA-Dringlichkeits-Farbskala eigener Flotten — so bleibt „meine Flotte vs. die des
  Verbündeten" auf einen Blick unterscheidbar. Server (`game_state_serializer.gd`) sendet
  Flottendaten für verbündete Besitzer jetzt bedingungslos voll (wie eigene), Client
  (`_draw_fleet_arrows()`) rendert beide; die Blip-Erzeugung für verbündete Flotten entfällt
  komplett (`_update_fog_of_war()`, `update_blip_memory_for_player()`). Flottenleiste unten zeigt
  jetzt zusätzlich eine eigene Zeile für verbündete Flotten. `AL-48(b)` entsprechend umformuliert.

## Follow-up nach dem Findings-Batch (2026-07-24)

- ~~Desktop App: Fenster schließen soll auch App schließen~~ — behoben: `_show_exit_dialog()` bekommt
  einen `for_quit`-Kontext. Fensterschließen (`_on_quit_requested`) zeigt nur noch die
  beenden-gebundenen Zeilen (*Speichern & Beenden*/*Beenden*) — landet nie mehr stillschweigend nur
  im Hauptmenü mit weiterhin laufender App.
- ~~beenden und rotes Kreuz: Dialoge sauber trennen, hilft auch bei web Anwendung~~ — behoben: HUD-„X"
  / Transition-„X" / ESC zeigen jetzt nur noch die menü-gebundenen Zeilen (*Speichern & Hauptmenü*/
  *Hauptmenü*) — auf JEDER Plattform, nicht mehr nur im Web (Desktop bot vorher zusätzlich die
  Beenden-Zeilen an). Trennung ist jetzt kontextbasiert statt plattformbasiert (`UI-39`/`UI-39a`
  aktualisiert). Dabei auch: der „Beenden"-Knopf sagte im MP „(ohne Speichern)", obwohl MP serverseitig
  automatisch speichert — bekommt jetzt einen eigenen MP-Text (`exit_leave_quit`) ohne die
  irreführende Klammer.
- ~~Gestrichelter Kasten auch bei allen, auch Desktop App~~ — behoben: `_draw_universe_border()` lief
  vorher nur unter Touch-Modus/Web, jetzt auf jeder Plattform (`AN-31` aktualisiert).
- ~~Server im MP verloren, wenn ich vor und zurück wechsel~~ — behoben: Serveradresse wird jetzt in
  `user://settings.cfg [mp]` persistiert (neues `GS-20`) und bei jeder Änderung sofort gespeichert
  (Tippen, Secure-Toggle, „Use Public Server"). Zwei Nachfolgefehler beim Verifizieren gefunden und
  behoben: (1) `LineEdit.text`-Zuweisung per Skript feuert in Godot KEIN `text_changed` — „Use Public
  Server" landete dadurch nie im Speicherpfad, per Empirie bestätigt und explizit nachgezogen.
  (2) Dieselbe Adressänderung aktualisierte auch die „Verfügbare Spiele"-Liste (Browse) nicht, nur die
  Saved-Games-Liste — neuer gemeinsamer `_refresh_server_dependent_lists()`-Helfer für beide.

## Findings aktuelle Testrunde behoben (2026-07-24)

- ~~**#46** MP: LLM-Spieler starten erst nach allen Menschen~~ — behoben: `game_session.gd` gathert
  KI-/LLM-Entscheidungen (inkl. dem langsamen LLM-HTTP-Call) jetzt bereits bei Rundenbeginn
  (`_start_ai_gathering`/`_run_ai_gathering`, ausgelöst bei Spielstart, `resume_from_save` und am Ende
  von `_resolve_turn` für die Folgerunde) statt erst wenn `_try_resolve_turn` alle Menschen abgehakt hat.
  `_resolve_turn` wartet nur noch auf das (oft schon fertige) Ergebnis. Unter den KIs bewusst weiter
  sequentiell (Single-Slot-LLM-Server, siehe `reference_llm_single_slot` — Parallelität würde nur
  GPU-Kontention erzeugen, keine Zeit sparen). Spielzustand ist zwischen Rundenbeginn und
  Vollständigkeits-Check unverändert (menschliche Orders landen nur in `_pending_orders`), daher
  funktional identisches Ergebnis, nur früherer Start. Verifiziert: `run_checks.sh` + `run_mp_test.sh`
  (je 5× `modules_on`/`standing` wiederholt) durchgehend grün. Der tatsächliche Latenzgewinn bei echter
  LLM-Inferenz wurde nicht separat gemessen (bräuchte einen laufenden Modellserver).
- ~~**#47** Web: Überschriften-Trenner falsch dargestellt (Font)~~ — behoben: die Unicode-Box-Zeichen
  „── X ──" in `ui_strings.gd` (DE+EN, `sect_match`/`sect_world`/`sect_diplomacy`/`sect_tactical`) durch
  ASCII „-- X --" ersetzt; vermeidet fehlende Glyphen in der Web-Export-Schriftart ohne Font-Bundling.
- ~~**#48** Web: gestrichelte Box nur um sichtbare statt ums ganze Universum~~ — behoben:
  `_draw_universe_border()` nutzt jetzt `UniverseGenerator.generation_bounds()` (deterministisch aus
  ProjectSettings-Viewportgröße + `MAP_EDGE_MARGIN`, identisch zur tatsächlichen Kartengenerierung in
  `_generate_universe()`) statt der AABB des `systems`-Arrays. Unter MP+FoW enthält `systems` nur
  sichtbare/erinnerte Systeme (siehe `game_state_serializer`: „Completely unknown systems are not sent
  at all") — der Rahmen schrumpfte dadurch auf den gescouteten Bereich statt das ganze Universum zur
  Orientierung zu zeigen. Kein Netzwerk-Overhead nötig, da beide Seiten dieselben ProjectSettings lesen.
- ~~**#49** MP: Options-Layout anders als im SP-Screen~~ — behoben: `multiplayer_lobby.tscn`s
  `MPGameOptions` (vorher eine flache Liste von Rows) in dieselbe Struktur wie der SP-Setup-Screen
  überführt — Überschriften „Match/World/Diplomacy/Tactical" + `GridContainer` (2-spaltig, gleiche
  `h_separation`/`v_separation`) um World-/Diplomacy-/Tactical-Optionen. Bestehende Buttons/Labels nur
  umgehängt (keine Werte/Tooltips geändert), `get_node`-Pfade in `multiplayer_lobby.gd` entsprechend
  angepasst. Visuell vom Nutzer im laufenden Client geprüft.
- ~~**#50** Linux-Export: „Attempt to disconnect a nonexistent connection ... tree_exited"~~ — geklärt,
  **kein WRS-Codefehler**: bekannte Klasse von Godot-Engine-Regressionen, die NUR in exportierten
  Release-Builds auftritt (nie im Editor/Debug) — siehe godotengine/godot#89657 (OptionButton,
  `focus_entered`/`tree_exited`), #87626 (PopupMenu), #95512 (Release-Build-only, Compiler-Optimierung).
  Reproduktion durch bloßes Mausbewegen ohne Klick passt zu Godots eingebautem Tooltip-Popup (WRS hat
  ~20 Buttons mit `tooltip_text` im HUD) — dieselbe Popup/Window-Lebenszyklus-Klasse wie die verlinkten
  Issues. Nicht von unserer Seite patchbar; Workaround (Tooltips opfern) gegen harmlose Log-Zeile
  abgewogen und verworfen. Nutzerentscheidung: als bekanntes Engine-Problem akzeptieren, kein Codefix.
- ~~**#51** Flottenmenü: Klick-Verhalten während es offen ist~~ — behoben (`_on_system_clicked`,
  `_on_system_right_clicked`, `_unhandled_input`): Linksklick auf leere Fläche schließt den Sendedialog
  (vorher ein No-op); Linksklick auf einen Stern schließt ihn und selektiert danach normal weiter (vorher
  brach die Funktion komplett ab); Rechtsklick auf einen ANDEREN Stern verschiebt das Sendefenster
  dorthin statt es abzubrechen (nur Rechtsklick auf denselben Stern oder leere Fläche bricht noch ab;
  Park-/Reload-Sends behalten ihr festes Ziel, da sie andere Zielsemantik haben).
- ~~**#52** Doppelte Sternnamen (2× Altair, 2× Sirius)~~ — behoben: `UniverseGenerator.generate_star_name`
  lehnt jetzt Duplikate innerhalb eines Universums ab (Rejection-Sampling gegen ein `used`-Dictionary,
  Fallback auf durchnummerierten Namen bei erschöpftem ~108-Kombinationen-Pool). Vorher rein zufällig —
  bei ~20 Systemen und nur 12 bloßen Präfixen (50 % Chance auf keinen Suffix) kollidierte das leicht.
- ~~**#53** Bündnis-Sichtbarkeit unvollständig (nur des Verbündeten Sterne, nicht dessen Scan-Reichweite)~~
  — behoben an allen DREI Stellen, die dieselbe Sichtbarkeitslogik unabhängig implementieren:
  `game_state_serializer.serialize_for_player` (MP-Netzwerkzustand), `main.update_system_memory_for_player`
  (MP-Gedächtnis-Refresh für Menschen+KI), `main._update_fog_of_war` (SP/Hotseat). Bisher zählten für
  `scan_sources`/Patrouillenkorridore nur die EIGENEN Sterne/Stationen/Patrouillen — der Verbündete war
  zwar selbst immer sichtbar (Phase 3), aber was DER zusätzlich aufgedeckt hat (eigene Scan-Reichweite
  über seinen Besitz hinaus) floss nirgends ein. Jetzt fließen die Scan-Quellen aller aktiven Verbündeten
  mit ein.
- ~~**#54** Im Bündnis: Runde Beenden zeigt nur „Warten" statt Transition Screen~~ — kein Bug (Nutzer
  bestätigt: die Runde ging nach kurzem „Warten" normal weiter), warf aber die Designfrage auf, ob der
  Vollbild-Transition-Screen beim normalen MP-Warten überhaupt nötig ist — sein eigentlicher Zweck (den
  Zug vor Hotseat-Mitspielern verstecken) entfällt im MP komplett. Umgesetzt: neue `_mp_waiting_lock`
  ersetzt den Blockschirm für den Normalfall (Board bleibt sichtbar, Status läuft über `turn_label` statt
  Vollbild-Overlay — der `TransitionLayer` liegt auf CanvasLayer 10 über Chat-/Diplomatie-Panel und hatte
  sie bisher mitblockiert). Lesend weiterhin erlaubt: Einzelklick-Auswahl/Info auf Sternen/Stationen,
  Hover, Pan/Zoom, Chat, Diplomatie, Abort-Button. Blockiert: Doppelklick-Aktionspanels, Rechtsklick-Senden,
  Bau-Station-/Daueraufträge-Umschalter, Patrouille-/Auftragspfeil-Doppelklick, Carrier-Panel-Aktionen
  (das Panel selbst bleibt lesbar). Offene Modi werden beim Einloggen in den Wartezustand zwangsweise
  geschlossen. Ein echter Reconnect-Fall (Verbindungsabbruch) behält bewusst den alten Vollbild-Overlay.
  SP-Hotseat unverändert. Automatisiert nicht abdeckbar (kein GUI-Client in `run_mp_test.sh`) — Playtest
  empfohlen.

## Requirements-Nachdokumentation (2026-07-22)

- ~~**#5** MP + LLM Ende-zu-Ende, Langlauf (2026-07-23)~~ — durchgeführt: 1 Mensch + 3 LLM-Personas
  (Warlord/Merchant/Opportunist), 18 Runden unter echter Inferenz (`tools/mp_llm_observe.gd`). **Befund:
  MP+LLM ist gesund** — serverseitig **0 Fallbacks über 60 LLM-Züge** (jede Runde echte Inferenz), 20
  Diplomatie-Aktionen, echte charaktervolle Chat-Prosa (Warlord: „I'll spare your systems S9 and S23 for
  now, p2, if you grant me the neutrals…"). **⚠ Testdesign-Lektion (wieder):** ein menschlicher
  Nicht-Teilnehmer-Client sieht KI↔KI-Privatchat und -Bündnisse NICHT (CH-21/AL-28) — die erste
  Harness-Version meldete fälschlich „0 Chat/0 Allianzen, Wiring prüfen". Behoben: das Tool liest jetzt
  serverseitig (Save + `llm_eval.jsonl`). Offener Nebenbefund als **#45** (Bündnisse konvergieren nicht).

- ~~**#7** AL-69 automatisiert (2026-07-23)~~ — nach Erledigt verschoben. Zwei Teile: (a) *Pfad läuft* —
  `diplomacy`-Szenario in `run_mp_test.sh` (Heuristik-FORTRESS nimmt ein Menschen-Angebot auf dem Server
  an, `_evaluate_incoming_offer`; mutations-verifiziert). (b) *Entscheidung stimmt* — `tools/al69_test.gd`,
  reiner Unit-Test von `_evaluate_terminate_alliance` (FORTRESS loyal genau dort, wo BALANCED verrät;
  ECONOMY erst 1,6×; ≤3-Gate; Deadlock ≤2 für alle; mutations-verifiziert). **Lektion:** die
  opportunistisch-vs-loyal-Unterscheidung ist NICHT im Live-Spiel isolierbar (passiver Mensch → Terminal-1v1,
  wo jede Persona legitim bricht) — sie gehört an die reine Funktion.

- ~~Die zwei skriptbaren Tests automatisiert (2026-07-23)~~: **#7** (AL-69) und der Zwei-Client-Teil von
  **#5**. Neu: `tools/al69_test.gd` (Unit-Test der Verrats-Persona-Logik, 9 Fälle, mutations-verifiziert),
  `tools/mp_multiclient_test.gd` (2 Menschen + KI über die Leitung) und die Szenarien `diplomacy` +
  `multiclient` in `run_mp_test.sh`; AL-69 als `al69`-Schritt in `run_checks.sh`. Ganze Suite grün in 22 s.
  **Zwei Testdesign-Befunde unterwegs:** (1) die Heuristik-Bündnisbildung ist seed-abhängig — ein erster
  „warte auf ein Bündnis"-Ansatz war nicht-deterministisch (ein Seed bildete in 35 Runden keins); Fix =
  fester Seed + Mensch-bietet-KI-an statt auf Zufall warten. (2) `alliance_negotiate` will `target_id`
  (nicht `partner_id`) und `notice_rounds` INNERHALB von `terms` — mit dem falschen Feld wurde das Angebot
  stumm verworfen; der Diplomatie-Test „bestand" zunächst nur, weil die KI von sich aus anbot. Der
  Multiclient-Test hat das falsche Feld korrekt als FAIL gefangen.

- ~~ToDo-Prüfung 2026-07-22~~: Datei gegen den Code durchgesehen. Zwei Defekte gefunden und behoben —
  (1) **#14 verwies auf `scratchpad/aggregate_notes.py`**, das nicht im Projekt lag, sondern nur in einem
  Session-Scratchpad unter `/tmp`; ohne dieses Skript sind die in FUT-47 B / LM-64 zitierten
  Notizqualitäts-Zahlen nicht reproduzierbar → als `tools/analyze_notes.py` gesichert.
  (2) **#7 hatte eine zu starke Prämisse** („Heuristik-Diplomatie nur per Playtest prüfbar"): sie läuft
  nicht im Sim-Harness, wohl aber im MP-Server → über die MP-Harness automatisierbar. AI-80 und das
  Memory entsprechend korrigiert, Abschnitts-Überschrift „brauchen Deine Hand" auf UI-gebunden vs.
  skriptbar-aber-nicht-gebaut aufgeteilt. Der Rest der offenen Punkte wurde stichprobenartig gegen Code
  geprüft (#6-Commit, #41 VK-Wiring, #42 Touch-Konstanten, #43 Logger) und ist aktuell.

- ~~Werkzeug sichern statt wegwerfen~~ 2026-07-22: die beiden heute entstandenen Wegwerf-Tests sind jetzt
  dauerhaft — Protokoll-Handshake als viertes Szenario in `run_mp_test.sh` (Wächter für NET-14: vergessener
  Versions-Bump fällt sonst erst beim ausgesperrten Client auf), Save/Load-Round-Trip als
  `tools/save_load_test.gd` (RS-18). Darüber ein Dach: **`./run_checks.sh`** = parse (33 Skripte) + Sim-Smoke
  (2 Spiele) + Save/Load + MP-Test, ~20 s, ein Exit-Code. Beide Tests sind auf **Diskriminierung** geprüft
  (gegen den Stand vor dem jeweiligen Fix schlagen sie fehl), und der Suite-Exit ist in beide Richtungen
  verifiziert. `tools/save_load_test.gd` gibt den Game-Node vor `quit()` explizit frei — sonst bricht Godot
  beim Teardown mit SIGABRT ab und der Exit-Code wäre für einen Runner wertlos (134 trotz PASS).

- ~~**#2** MP-Smoke-Test FUT-45 + **#3** MP-Smoke-Test FUT-46~~ 2026-07-22: beide **automatisiert** statt
  von Hand — `./run_mp_test.sh` startet einen headless Server und fährt ihn mit einem skriptgesteuerten
  Client über die Leitung (`tools/mp_integration_test.gd`), drei Szenarien:
  `modules_on` (Positivkontrolle: Station + Patrouille wirken), `modules_off` (dieselben Orders werden
  verworfen UND der Zustand meldet die Module aus), `standing` (Daueraufträge laufen NACH den manuellen
  Orders, TR-06). Alle drei grün; Sitzungen werden am Ende wieder aufgeräumt.
  **Dabei gefunden und behoben — echter Bug:** der **FoW-gefilterte** Zustand trug kein `ruleset`
  (nur das ungefilterte `serialize()`). Da FoW der Default ist, bekam praktisch jeder Client `{}` →
  `Ruleset.from_dict` defaultet auf FULL → die Client-UI hätte Buttons für abgeschaltete Module gezeigt
  (der Server verwarf die Orders zwar, aber stumm). RS-15 entsprechend geschärft.
  **Der `standing`-Test ist auf Diskriminierung geprüft:** mit vertauschter Reihenfolge fällt er durch.

- ~~LM-81: MP-Lobby bietet keinen LLM-Slot an~~ 2026-07-22 geschlossen: Dropdown-Einträge `LLM: Auto` +
  je Persona (Metadaten wie im SP-Setup), Persona wandert Lobby → `create_game`-Settings → `_slot_configs`
  → `player_configs` → `Player.llm_persona`, wird in `lobby_state` mitgesendet und übersteht einen
  Server-Neustart (SV-13a). End-to-End gegen echten Server verifiziert. **Nebenbefund als LM-82
  dokumentiert:** `ai_tactic` wird für fremde Spieler maskiert, `llm_persona` nicht — das ist korrekt,
  weil der LLM-Spieler ohnehin nach seiner Persona benannt ist.

- ~~**#44** Save/Load stellt die Modul-Toggles nicht wieder her (RS-18)~~ 2026-07-22 behoben: alle 12
  Toggles wandern jetzt ins `game_settings`-Envelope und werden in `load_game` VOR dem Neuaufbau
  zurückgelesen; Fallback-Kette `game_settings` → `state.ruleset` → Engine-Default. Wichtig: der
  Engine-Default ist NICHT „alles an" — Contested und Allied-Victory sind ab Werk AUS, die
  `from_dict`-Regel „fehlt → true" (RS-06) hätte hier zwei nie gespielte Regeln angeschaltet.
  A/B verifiziert (Reduced speichern → Setup auf FULL → laden): ohne Fix 9 von 12 Togglen falsch.
- ~~U-08/U-12 aus der Kartengenerierung~~ 2026-07-22: `PLAYER_START_MIN_DISTANCE` gelöscht (war tot,
  U-12 entfällt damit als Requirement); das stille Überspringen bei fehlgeschlagener Platzierung bleibt
  Verhalten, wird aber jetzt **gewarnt** (erreichte vs. angeforderte Systemzahl) — sonst verschiebt sich
  die Kartengröße in einem Balance-Lauf unbemerkt.
- ~~NET-13 Protokoll-Handshake~~ 2026-07-22: `ShipTypes.PROTOCOL_VERSION` + Prüfung in
  `server_main._dispatch` über die 5 Session-Nachrichten; Client sendet `protocol` mit. Keine
  Rückwärtskompatibilität (NET-14) — **bei jeder Katalog-Änderung hochzählen**, siehe Memory
  `feedback_protocol_version_bump`. Gegen laufenden Server verifiziert (999 → Fehler, 1 → game_list).

- ~~**#40** Kartengenerierung nur ergebnisseitig beschrieben~~ → **U-07–U-12**. Der Audit-Befund war zu
  weit gefasst: Startpositions-Dispersion (S-03b) und die Fighter-Verteilung inkl. 2-Hop-Scoring (S-04b)
  waren bereits spezifiziert. Echte Lücke war der Platzierungs-Algorithmus: Rejection-Sampling mit
  `MAX_PLACEMENT_ATTEMPTS` Wiederholungen und — **das eigentlich Wichtige** — dem stillen Überspringen
  bei Fehlschlag, d.h. eine dichte Karte hat u.U. WENIGER Systeme als angefordert. Dazu Seed-Determinismus
  (Grundlage der gepaarten Sims), Namensgenerierung, Produktionsrate 1–5. **U-12 = tote Konstante:**
  `PLAYER_START_MIN_DISTANCE` wird nirgends gelesen. Parameter um `MAX_PLACEMENT_ATTEMPTS` ergänzt.

- ~~**#39** Netzwerk-Wire-Format nicht als Kontrakt dokumentiert~~ → **NET-01–NET-13** als Unterkapitel
  „Wire Protocol — Message Catalogue" im MP-Kapitel (dort, wo die Semantik schon steht — MP-/CH-/AL-/GB-/
  SM-IDs werden referenziert, nicht dupliziert): Framing + Routing (Session-Ebene vs. GameSession),
  Client→Server in drei Gruppen (Session, 12 Per-Turn-Orders, Turn-/Chat-/Diplomatie-Steuerung),
  Server→Client in vier Gruppen (Session, Rundenzyklus, Presence, Chat/Diplomatie), Personalisierung
  jeder State-Nachricht, typisierte Client-Signale. **NET-13 = Lücke:** es gibt keinen Protokoll-
  Versions-Handshake (`game_version` steht nur im MP-Save-Envelope), ein Client mit abweichender
  Revision scheitert pro Nachricht statt beim Connect.

- ~~**#35** Heuristische KI ohne eigenes Kapitel~~ → **AI-01–AI-81** („Heuristic AI Opponent"): Kontrakt +
  FoW-Ehrlichkeit, die feste Zug-Pipeline, `ai_state`-Gedächtnis (FoW-Delta/Buildup/Nemesis/TTL-Dicts/
  Stalemate-Skala/Dominanz/Rebellions-Druck), Phasen + Modus-Overrides, koordinierter Angriff (Scoring,
  Ratio-Anpassung, Buildup, gestaffelte Abflüge), Verteidigungs-/Logistik-Gemeinsamkeiten, die 6 Taktiken
  je eine ID, Werkzeuge (Scouting, Bomber-Strike, Raids, Stationen, Schilde, Geschenke), Diplomatie-
  Querverweis auf AL-59–AL-70. Parameter um BOMBER_STRIKE_*/GIFT_* ergänzt. AI-80 hält die Sim-Lücke
  fest (Heuristik-Diplomatie läuft nicht im Harness), AI-81 den Playtest-only-Bereich.

## Fehler

- ~~Ein markierter nicht eigener Stern zeigt die Produktionsrate nicht an~~
- ~~Position und Größe der Sende Und Bericht Fenster passt nicht mehr (verdecken involvierte Sterne, close Button außerhalb des Sichtbereichs)~~
- ~~Beim Kampfbericht werden Verstärkungen (der Verteidigung) scheinbar nicht mit einbezogen~~
- ~~Im reinen AI Simulations-mode werde unterschiedliche Player unterschiedlich lange gezeigt~~
- ~~Wenn ein Spieler gewonnen hat, wird scheinbar das Fog of War Memory des letzten besiegten Spielers mit herangezogen~~
- ~~Statt [(0)] nichts anzeigen (Nur im AI Display Mode)~~
- ~~Ballanced AI baut in Anfangsphase zu viele Batterien~~
- ~~In Anfangsphase sollten alle AIs bei neutralen Planeten so schnell wie möglich expandieren, Unterscheidung erst hinterher, wenn Kontakt zu Gegnern besteht~~
- ~~Anfangsphase abhängig von Feindkontakt und Runden?~~
- ~~Battery Maintenance komplett entfernt (UI, Decay, Toggle, AI-Logik)~~
- ~~Attacker losses soll reine Anzahl Schiffe sein, ohne Moralmalus, inclusive Abschüsse von Batterien. Bei mehrstufigen Angriffen Einzelne Berichte zeigen.~~
- ~~Letzter Kampfbericht vor Gewinn fehlt~~
- ~~Screenshot mit falscher Berechnung?~~
- ~~Siegbedingungen verbessern: Letzter Stern aller Feinde erobert alle feindlichen Flotten zerstört (auch unterwegs oder später auf Stationen)~~
- ~~Bei der Bewertung der Fighter Verteilung am Anfang des Spiels muss die Produktionsrate der Sterne mehr berücksichtigt werden, außerdem scheint mir die Range insgesamt zu groß~~
- ~~Produktionsmenü sofort schließen, wenn Auswahl getroffen wurde, verbessert den Flow~~
- ~~In einer Ecke kann das Sende Menü immer noch die Route und den Zielplaneten überdecken (rechts oben), Abstand dynamisch an die aktuelle Größe des Menüs anpassen~~
- ~~Update Produktion macht weiter bis Planet mindestens 3, Update Batterie bis mindestens 2~~
- ~~mit ESC Auswahl aufheben~~
- ~~Build Station: Kreisumfänge nicht zeigen, Flächen reichen. Knopf erneut drücken oder ESC um Verlassen des Modus.~~
- ~~Sichtbarkeit durch feindliche Sterne visualisieren~~
- ~~Nicht jeder Punkt in Range wird akzeptiert: Wie klein kann der Abstand zum Rand sein?~~
- ~~Überlegung: Scan Range von Stern von 100 einführen, kleiner als Sichtbarkeit, nur in dem Bereich bleiben Station vor Stationierung von Fightern unentdeckt, für Stationen eventuell erweiterter Scanrange oder so lassen, was den Effekt hat, dass Fighter, die von einer Station gestartet wurden, mindestens zwei Rundem zu Eintreffen brauchen.~~
- ~~Konzept: Verbundene Sterne bekommen von ihren Verbundpartners Batterie Unterstützung, da der Durchflug praktisch nicht möglich ist, weil die innere Sterne zu weit weg sind um sichtbar zu sein~~
- ~~Shieldline im Bau sehr schlecht sichtbar~~
- ~~Rebellionen: Wahrscheinlichkeit einer Rebellion steigt mit dem Grad der Dominanz~~
- ~~Nach Rebellion bekannte Garnisonsstärke bei neutralem Stern in Klammern anzeigen.~~
- ~~Kampfberichte bei Kampf um gleichzeitigem Angriff auf neutralen Stern werden nicht stimmig angezeigt~~
- ~~Selektion bei Stationen im Bau fehlt~~
- ~~Station: Build Battery nicht möglich, obwohl Fighter stationiert: Zuerst vorhandene Fighter verwenden, dann auf Nachschub warten~~
- ~~Beschriftung Station analog zu Stern~~
- ~~Station im Bau scant schon vor Fertigstellung, eventuell erst bei Stufe 2 mit 50% Reichweite und 100% wenn vollständig gebaut~~
- ~~Konzept: Was passiert mit Fighter, die erfolgreich eine Station zerstört haben? Vorschlag, werden auch zerstört, macht Stationen wieder ein bisschen mächtiger~~
- ~~Klarstellung: Fighter, die auf dem Weg zu zerstörter Station sind, gehen verloren~~
- ~~Kampfdialog bei Angriff auf in Bau befindliche Station: Produktionsminderung fälschlicherweise angezeigt~~
- ~~Activate Shield auf Station immer ausgegraut~~
- ~~Activate Shield von Stern auf Station: Activate Shield requires two star systems~~
- ~~Feindliche Stationen: Anzahl der Batterien ohne ? angezeigt~~
- ~~Kein Kampfdialog angezeigt beim Kampf von Station zu Station, Kampf findet statt~~
- ~~Visualisierung Baufortschritt von Stationen: Einziges Element, das dies visualisiert, nur behalten wenn verallgemeinert werden kann~~
- ~~Stationskampf um leere Station: Angreifer 2 F, 6 durch Batterien zerstört, - gesamt zerstört bei Verteidiger und Angreifer, Resultat, Station zerstört~~
- ~~Kampfbericht sagt nur Station, Namen vergeben oder zumindest durch nummerieren~~
- ~~Konzept: Sichtbarkeit Stationen nicht direkt, sondern abhängig davon, wie viele Schiffe dort gelagert/stationiert sind, dann ist es sinnvoll, Fighter immer erst zu schicken, wann sie gebraucht werden. Dann gibt es für Stationen im Bau einen Scanner Malus statt es gar nicht zu erlauben. Wenn nicht, muss man die Anzahl von Schiffen, die man zu einer nicht fertigen Station schicken kann, auf die nötige Anzahl begrenzen, der Rest geht verloren.~~
- ~~FUT Requirements überarbeiten, alle gleich abhaken/durchstreichen, keine Details in der Beschreibung, nur grobes Feature, Details in den ausformulierten Requirements~~
- ~~Kurze README.md für github~~
- ~~Spielanleitung auf Deutsch und Englisch, Help Knopf rechts oben, im Titelmenü Auswahl Deutsch/Englisch~~
- ~~Rebellion: Rate von Planet wird schlechter (neue Konstante, 2 z.B.), Überlegung: System produziert im Gegensatz zu anderen neutralen System Fighter.~~
- ~~Beschriftung von Flotten Pfeilen neben dem Pfeil, nicht auf den Pfeil.~~
- ~~Wenn der Server wss bietet, das auch einfordern~~
- ~~Fenster schließen wird im Hotseat Screen ignoriert~~
- ~~Touch: Doppelklick durch Longpress ersetzen~~
- ~~Alle Knöpfe und Labels an Sprachauswahl anpassen: Produktionsmenü passt noch nicht, secure Knopf~~
- ~~Fenster schießen: Nur leave & disconnect => ersetzt durch rotes X~~
- ~~Was soll passieren, wenn Flotten/Patrouillen/Intercepts Sterne mit oder ohne Batterien oder Schildlinien passieren? Sichtbarmachen, dezimieren, vernichten~~
- ~~Ist es möglich mit Patrouillien genaue Zahlen bei Sternen/Stationen und Flotten ermitteln zu können? Das wäre sehr sinnvoll, quasi zwei Sensorbereiche, ein innerer für alle Details und ein äußerer, dann nur grobe Infos~~
- ~~Bomber AI entfernen, in Balanced mit einbauen, im späteren Spielverlauf~~
- ~~Webversion: Drehen am Mausrad ändert Zoom~~
- ~~rote X fehlen in Hotseat Transition screen. Sonst noch irgendwo?~~
- ~~Hover über rotes X: Soll cyan statt hell markiert werden~~
- ~~Funktion rotes X nicht quit, sondern zurück zum Startscreen, ist dann auch sinnvoll für Web Version~~
- ~~Hover über all Spielelemente wie bei rotem X~~
- ~~Spielanleitungen um neue Feature erweitern~~
- ~~Fighter/Bomber Differenzierung Neubewertung~~
- ~~Logging: Werden Patrouillen und Abfangflotten geloggt? Fehlt sonst etwas?~~
- ~~Fehlende Lokalisierungen: Game Options auf Start Screen; auf Start Screen wird der Default Spieler Name als Spieler N angezeigt, gesetzt wird aber Player N, was dann auch im Karten Screen erscheint (inkonsistent); Load und Save Menüs sind nur teilweise lokalisiert(cancel und turn); Tooltips im Produktionsmenü; Hover und Selektion eines Sterns (Producing fighters); Kampfreports~~
- ~~Fehlende Lokalisierungen: Quit Menü (Cancel, Quit Game?); Spieleoptionen kann ein String sein für Start und Lobby Screen; End Turn in Kommandozeile; Kampfmenü zeigt Close; Alle Knöpfe überprüfen~~
- ~~Layout Improvements: Kriegsnebel ist größer als Fog of War, passt nicht mehr; Spieleranzahl Auswahl in selbe Zeile wie Label, gleiches Layout auf Start und Lobby Screen~~
- ~~Player ist bei Deutsch MP Default Name, sollte Spieler sein (Konsistenz); Bei Servergame ohne dass einer von beiden den Namen eingibt: Spieler 1 heißt Player 1, Spieler 2 mit join wird zu Player, erwartet Player 2 (Slotnummer)~~
- ~~Fehler im MP Spiel: FoW aktiv, man kann dennoch alles sehen~~
- ~~Letzte gewählten Spieleoption getrennt zwischen SP und MP in settings persistieren und beim nächsten Start wieder herstellen~~
- ~~Darstellung Intercept Flotten bei längerem Weg: Bug gefunden — Blip-Trails behandelten nur is_patrol, nicht is_intercept → trail_tgt = world_pos(-1) = (0,0), Trail driftete zum Kartenursprung (nur bei >1-Runden-Weg sichtbar). Fix via shared _fleet_leg()-Helper, Commit 1b083c1. NOCH VISUELL GEGENPRÜFEN (Intercept weit schicken, Dim-Trail muss dem Pfad folgen).~~
- ~~Chat in Log~~
- ~~Alliance AI Erweiterung~~
- ~~Alliance Events in Log~~
- ~~Chat für eliminierte Spieler~~
- ~~Multiplayer Game: Gegnerische Flotten (anscheinend keine aktuellen sondern eine Runde alt) werden unabhängig vom Nebel des Krieges angezeigt~~
- ~~Position D Panel gleich wie Chat es sei denn, Chat ist auch sichtbar~~
- ~~Spielanleitungen ergänzen für Chat und Diplomacy~~
- ~~Fehlen Requirements für Chat?~~
- ~~Werden neue eigene Flotten nach Angebot jetzt angezeigt?~~
- ~~Logistik festgelegt nach erfüllbarem Angebot nicht mehr hervorgehoben~~
- ~~Funktionieren Chat und Alliances auch im Slow Mode?~~
- ~~Angreifende Alliance Flotten sollen zur Kampfberechnung als eine Flotte angesehen werden.~~
- ~~Rebels, Raiders und Conquests komplett als Optionen~~
- ~~Die 2 Conquets Systeme nicht starr bei betser Plazierung festlegen, sondern dort soll die Wahscheinlichkeit am höchten sein, dass sie ausgewählt werden~~
- ~~Lange FUT Beschreibungen durch kurze knappe Version ersetzen~~
- ~~Träger: UI Darstellung in Garnison und unterwegs überprüft (2026-07-08). Garnison ✓ (System-Label `C%d` star_system.gd:185 + Info-Panel `[N Träger]`); unterwegs per-Flotte ✓ (Pfeil-Label `%dC` main.gd:7513, alle eigenen Flotten). Einzige Lücke: Bottom-Bar-Gesamtsumme ließ Träger weg → gefixt (Commit 0788d5f, `fleet_info_carriers` DE+EN).~~
- ~~SP und MP UI: Seed Eingabe + Anzeige. Beide komplett & verdrahtet (per Code-Inspektion 2026-07-08): SP `_seed_input`/`_seed_label`; MP Host-Lobby `_mp_seed_input` → Server `game_session._seed` → Map-Gen → in serialize()/serialize_for_player() (`"seed"`) → Client `deserialize()` setzt `_seed_label`. Auch random-Seed wird angezeigt (Wiederholbarkeit).~~
- ~~FUT-44 auch dokumentieren (eine Zeile)~~ (FUT-Registry-Zeile REQUIREMENTS.md, Commit b698949)
- ~~Um zu gewinnen, muss die AI natürlich auch Bündnisse häufiger kündigen (nachprüfen)~~ (Lücke bestätigt: Heuristik kündigte nie zum SIEGEN → AL-69 „betray-to-win", persona-abhängig. Commit b698949)
- ~~Man muss der KI natürlich die Siegbedingung mitteilen, auch ob alleine oder gemeinsam~~ (Bug: LLM-Prompt war fest auf dom60 verdrahtet → echte OBJECTIVE-Zeile + Bündnis-Sieg-Flag, AL-70. Commit b698949)
- ~~Bei der Bewertung von Bündnissen ist die Lage zueinander wichtig, wird da der AI genug Information gegeben?~~ (Nein → „OTHER PLAYERS"-Standings/Nähe-Sektion ergänzt, AL-70. Commit b698949)
- ~~FUT-44 Requirements und Spieler Dokumentation~~ (V-05/06, GS-19, AL-69/70, Hilfetexte DE+EN. Commits c530932 + b698949)
- ~~neue Spieloptionen werden nicht bei Schießen des Fensters gespeichert: auf classic gestellt, beendet und neugestartet: Steht auf Custom, alle Taktikmodule aktiviert~~
- ~~Setauswahl muss sich dynamisch mit den Settings anpassen~~
- ~~brauchen wir die noch eine Unterscheidung zwischen mit Grammatik und ohne? Insgesamt sollten sollten 2 Slots für LLMs reichen~~
- ~~Bitte warten bleibt verzögert stehen oder wenn die LLMs schon fertig waren wird einfach die nächste Runde verzögert, während man sieht dass die LLMs schon mit dem nächsten Zug beginnen~~
- ~~Kampf gegen Rebellen: Angezeigt wird Neutral als Verteidiger im Bericht, ist das so gewollt?~~
- ~~Flotten scheinen beim Angriff nicht zuerst kombiniert zu werden, am Anfang greifen 2 an, dann 40.~~ (Gegengeprüft 2026-07-20: `Combat.merge_fleets_by_owner(fleets_here)` main.gd:7018 fasst alle in derselben Runde am selben Ziel ankommenden Flotten pro Besitzer zusammen, Verbündete danach via merged_for_combat. Das „2, dann 40" stammt von unterschiedlichen ANKUNFTSRUNDEN (Jäger schneller als Bomber), nicht vom Merge.)
- ~~Teilweise werden Flotten Blobs direkt auf Sternen angezeigt~~ (Ursache: `best_blip_pos = closest` statt `seg["end"]` an 4 Stellen → der Blip sprang auf den nächstgelegenen Stern statt ans Segmentende. Commit 89aae9e. Visuelle Gegenprüfung offen, siehe oben.)
- ~~Deutsche Übersetzungen bei den neuen Optionen und Seed Lückenhaft~~
- ~~Mensch Spieler 2: Nach dem Starten sieht man kurz vor der Eigenen Welt kurz die Welt von AI Spieler 1 aufblitzen, auch bei der Zeiten Runde wird kurz der Screen vom letzten AI Spieler gezeigt, Opportunist Warlord entscheidet wird auch gezeigt, wenn die ihre Züge schon erledigt haben.~~
- ~~Inhalt von Chatfenster fasst nicht rein~~
- ~~Gruppenchat nicht vorhanden~~
- ~~"Runde wird aufgelöst" flackert nur kurz auf, wann soll die kommen, ist das sinnvoll?~~
- ~~Deutsche Version einiger Begriffe wie Intercept: Abfangen, Conquest: Wettbewerb, Marauder: Plünderer~~
- ~~Seed gehört nicht nach ganz unten sondern zur Galaxy, Karte? bzw. Map auf Englisch oder einen besseren Vorschlag von Dir.~~
- ~~Seed (Karte oder Map oder Vorschlag?) Anzeige ausblenden wenn Chat und/oder Diplomatie Fenster geöffnet ist~~
- ~~H2: Diplomatie direkt ist nicht gut, das ist wieder Reihenfolge abhängig. Alles mit einschließen.~~
- ~~Transitionscreen zu durchsichtig.~~
- ~~Nicht mit linker sondern mit rechter Taste Schiffe losschicken. Ziel: Es soll möglich sein durch einen Linksklick auf einen anderen Stern diesen zu selektieren.~~
- ~~Hintergrund der Box beim Spielladen aus Menü: Sollte entweder solid sein oder alpha so ändern, dass deutlich weniger darunter sichtbar ist.~~

## Erweiterungen

- ~~Nach einem erfolglosen Angriff die Schiffszahlen in Klammern zeigen (Wird bei Neutralen Planeten der Wert gemerkt für den nächsten Angriff?) Auch letzte Batteriezahlen mit Fragezeichen zeigen~~
- ~~Produktionsfenster erst mit Doppelklick starten~~
- ~~ESC kann alle Fenster mit close Button schließen~~
- ~~In Berichtsfenster fehlt der Status der Batterien nach dem Angriff~~
- ~~Maximale Reichweite von Schiffen definieren.~~
- ~~Random AI Mode~~
- ~~Space: Pause, kleine Anzeige Paused~~
- ~~Kampberichte: kein 0 F oder 0 B anzeigen~~
- ~~Alle Angaben in der Statuszeile, die jetzt in Prozent sind und die Produktion betreffen, umstellen auf erledigte Runden/Gesamtrunden~~
- ~~Wenn ein neues Spiel gestartet wird, das Start Menu mit den alten Werten vorbelegen.~~
- ~~Konzept: Batterien zu schwach um wirklich nützlich zu sein. Design führt im Moment dazu, dass Spieler nur mit großer Flotte durch die Gegend springen und sonst nichts verteidigt wird.~~
- ~~Startspieler starten eventuell nicht mit fester Fighter Anzahl sondern davon abhängig, wie gut ihre Heimatwelt mit neutralen Welten vernetzt ist. (Feste Gesamtzahl, Verteilung abhängig von Vernetzung)~~
- ~~Vereinfachtes Flotten senden: Wenn bei markiertem Ausgansstern ein anderer Stern doppelt geklickt wird, wird automatische eine komplette Flotte ohne weitere Benutzer Interaktion verschickt.~~
- ~~Vernetzen von Planten: Flotten können die Verbindung entweder gar nicht oder nur mit Verlusten überschreiten. Produktions Bonus für gute Verbund zu Gesamtplaneten Ratio (ist für Spieler mit wenig Sternen einfacher zu erreichen)~~
- ~~Möglichkeit Raumstationen frei im Raum zu bauen, für Feinde erst sichtbar, wenn die ersten Schiffe eintreffen, um sonst nicht erreichbare Sterne im Verbund angreifen zu können~~
- ~~Daueraufträge, zusammen mit sichtbaren Flotten: Eigener Bildschirm wie auch Build Station.~~
- ~~Client Server Architektur: Wo findet Spielmechanik statt?~~
- ~~Auswahl bei Daueraufträgen, ob Fighter/Bomber getrennt geschickt werden sollen~~
- ~~Umbau Dauerauftrag Screen: ohne Liste, man kann einfach Daueraufträge zwischen Sternen machen wie sonst Flotten verschicken, mit Doppelklick Shortcut, einfach alles wegschicken. Bei neuem Dauerauftrag oder Doppelklick, Fenster für Limits anzeigen (angelehnt an Flotten senden)~~
- ~~Man kann bestehende Pfeile anklicken (Status Anzeige, Hover, Markierung mit gleichem Effekt wie bei Sternen), mit Doppelklick ändern~~
- ~~Konzept für die Entdeckung feindlicher Flotten, Stationen als Scanner für Früherkennung~~
- ~~Problem: Mit Fighter Rush Strategie kann man alle Verteidigungen überrennen noch bevor diese Aufgebaut sind~~
- ~~Batterie bauen usw. unabhängig von Produktionsfähigkeit, das muss geändert werden.~~ (PR-08d: Baufortschritt = effective_rate/(BATTERY_BUILD_REFERENCE_RATE*(k+1)), REF=3 → entgangene Schiffe konstant über alle Raten. Gepaartes A/B 160 Spiele: Balanced +8.1pp (p=0.029), Fortress −6.2pp auf 17.5%. NACHGEMESSEN slot-rotiert (BALANCE §17a): Effekte waren SLOT-ARTEFAKTE — real Balanced +2.5pp (p=0.60), Fortress −2.5pp auf 20.0% (p=0.52) → PR-08d ist BALANCE-NEUTRAL, behebt die Unlogik ohne Preis. Fortress-Nachjustierung gegenstandslos. NICHT umgesetzt: Schild-Aktivierung (paarweise über 2 Endpunkte + Stationen ohne Produktionsrate → eigene Design-Frage); UPGRADE bleibt bewusst invers.)
- ~~Rotes Kreuz während des Spiels: Abbrechoption konsistent machen mit Speichern ja/nein und Abbrechen oder ganze App beenden.~~ (UI-39: ein Exit-Dialog für HUD-X/Transition-X/ESC/Fenster-X, Zeilen kontextgefiltert (kein Speichern im MP, kein Beenden im Web); Hauptmenü-Quit + ESC-Einstieg ergänzt; Game-Over „Play Again" räumt jetzt via _abort_game_to_setup auf. Commit d2bfcbe.)
- ~~Gummiband Mechanismus: zurückliegende Spieler bekommen alle n Runden Fighter als Verstärkung~~ (als Söldner/Freiwillige im Hinterkopf behalten)
- ~~Maximale Anzahl von Schiffen in einer Flotte limitieren (MAX_FLEET_SIZE=40, Wellen-Splitting), max. Angreifende / Verteidigende Schiffe limitieren, max Anzahl aller Schiffe eines Spielers limitieren~~

## Karten-Balance

- ~~Startpositions-Schieflage: fixen oder akzeptabel?~~ ABGEHAKT 2026-07-10 (BALANCE §15): AKZEPTABEL. ec03dd7 löste die reale (gemischte) Schieflage schon (Spread 28→5pp, Timeout 33→4%); All-BALANCED-Zahlen sind Symmetrie-Artefakt; fair in Erwartung (Shuffle); Reject-Sampling(Neutrale) + max-Summe-Abstand beide getestet → kein Effekt. Design-Ventil für schwachen Spawn = Diplomatie (Bündnis gegen Auslöschung).

## LLM-Chat: großes Modell für den Text (llama 3.3) — committet 9f734d0 (2026-07-12)

- ~~Chat-TEXT von llama-3.3-70B schreiben lassen, Orders weiter qwen; nur bei speak=true.~~ UMGESETZT: `WRS_LLM_CHAT_ENDPOINT` gesetzt → `_author_chat_text` ruft llama grammatik-frei; leer = qwen-Fallback (3106a22). Non-fatal.
- ~~Kontext-Frage: hat llama die volle Info?~~ Entschieden „Geerdet": Brief bekommt `world_state`+Doktrin (nicht die statischen Regeln), gebunden an die Doktrin (keine Über-Versprechen). Latenz ~21s Median.
- ~~Rückkopplung: qwen muss auf das reagieren, was llama verhandelt.~~ Verifiziert: gespeichert wird llamas `text` → `chat_digest` speist qwen nächste Runde llamas Zeile, für Empfänger UND Sprecher.
- ~~Bündnis-Eröffnungs-Gate~~ (9f734d0): kein blindes Runde-1-Bündnis; `ALLIANCE_OPENING_MIN_TURN=3` + ≥1 gescoutetes Gegner-System, symmetrisch, in `diplomacy_options`+`_parse_diplomacy`. Validiert e2e.
- ~~Small-Model-Chat-Tuning als Fallback~~ (3106a22: purposeful/sparse/non-repetitive, ~6-8/Spiel, Dedup, read_sim.py).
- ~~Fallback ohne großes Modell~~ (055a8c6): dedizierter grammatik-freier :8001-Call (temp 0.85) statt inline — `CHAT_AUTHORING`; hebt Prosa auch beim kleinen Modell klar, ~2.9s. Nahduplikat-Dedup verschärft (`CHAT_DUP_MIN_RUN=6`, LCS-Teilsatz).
- ~~llama in SP/MP per Parameter (nicht env)~~ (055a8c6): `--llm-endpoint`/`--llm-grammar-endpoint`/`--llm-chat-endpoint` via `LlmConfig.apply_cli_overrides` in SP/MP/Sim.

## LLM-Chat: Namen statt IDs — committet bcc810e (2026-07-12, CH-34)

- ~~IDs → Namen an der Menschen-Grenze~~ (Ansatz b, boundary-Übersetzung, KANONISCH = IDs). Anzeige: `_chat_ids_to_names`; Senden: `_chat_names_to_ids` (longest-match). Auch Mensch→AI und Gruppenchat. KI-Prompt unberührt (denkt in IDs). Unbekannte IDs bleiben roh (kein FoW-Leak).
- ~~LLM-Spielernamen persona-benennen~~ (1511bca): `Player.apply_persona_name()` → „Warlord"/„Merchant"/…, in `main._init_game` (SP+MP) und `simulation_runner`; Duplikate nummeriert; propagiert via to_dict/from_dict + sender_name.

## Marauder-Fraktion (FUT-34)

- ~~**#33** Fraktionsname „Marauders" final bestätigen~~ 2026-07-22 **bestätigt** — bleibt „Marauders",
  „Pirates" ist vom Tisch. Damit ist der Name fix und der Rename (FUT-45 P1) endgültig.
- ~~**#29** Marauders-Text passt nicht in die Box, der betroffene Stern wird zusätzlich überdeckt~~
  2026-07-22: Ursache war ein wirkungsloser Aufruf — die Marauder-Vorwarnung (`is_marauder_news`) setzt
  bewusst `combat_report_position = Vector2.ZERO` (der Zielstern soll nicht markiert werden, die Flotte
  ist noch unterwegs), und `_position_combat_report_panel()` stieg bei genau diesem Wert sofort aus. Also
  weder Resize noch Neupositionierung: der Text stand in der Box des VORIGEN Reports und lief über, und die
  Box blieb liegen, wo sie war — auch über dem betroffenen Stern. Eingeschleppt in e1561d3 (FUT-34), der
  Aufruf war von Anfang an ein No-op. Fix: Resize läuft jetzt für JEDEN Report, nur die Verankerung am Stern
  ist optional; ohne Anker wird zentriert. Headless verifiziert: Box wächst von 450×300 (stale) auf 846×300
  und sitzt exakt mittig im Viewport, vorher blieb sie auf der Altposition stehen.
- ~~Restliche `raid`-Bezeichner der Marauder-Fraktion auf `marauder` umbenannt~~ 2026-07-22:
  `_next_raid_turn`→`_next_marauder_turn` (inkl. Save-Key `next_raid_turn`→`next_marauder_turn` **mit
  Kompat-Fallback**), `is_raid_news`→`is_marauder_news`, `raid_news_*`→`marauder_news_*` (DE+EN),
  `log_raid_spawned/abandoned`→`log_marauder_*` samt Event-Namen im Log. **Bewusst NICHT angefasst:** der
  FUT-42-Flottenmodus `raid` (`is_raid`, `raid_mode`, `raid_check`, `resolve_raid`, `log_raid_attack`, …) —
  das ist eine eigene Mechanik, die zufällig dasselbe Wort nutzt; ebenso die Kompat-Keys `raiders`,
  `raiders_enabled`, `raider_held_systems`, die alte Spielstände lesen. Verifiziert: Sim über Runde 50
  hinaus liefert 12 `marauder_spawned` + 3 `marauder_abandoned`, und der Autosave mit altem
  `next_raid_turn` wird weiter korrekt gelesen (neuer Key gewinnt, wenn beide da sind).

## FUT-45: Modulares Ruleset

- ~~Requirements-Kapitel fehlt komplett~~ 2026-07-22: **RS-01–RS-20** („Ruleset — Optional Modules") +
  FUT-45-Registry-Zeile + Parameter-Unterkapitel (Modul-Defaults, `KEYS`, die drei Preset-Zusammensetzungen,
  Abhängigkeiten). Gleichzeitig **TR-01–TR-21** für FUT-46 (siehe dort). Dabei gefunden: **RS-18 = Bug**,
  Save/Load stellt die Modul-Toggles nicht wieder her → als #44 aufgenommen.

- ~~P0 Fundament~~ (96bf1b9): `Ruleset`-Klasse (Presets/Deps/Migration) + `main.game_ruleset` via `_finalize_ruleset()` an allen Start/Load-Pfaden, verhaltensneutral.
- ~~P1 Rename Marauders~~ (91d9040): Konstanten+Var+Ruleset-Feld+alle user/AI-Texte; Compat-Keys behalten; 14 Raid-Events/0 Fehler.
- ~~P2 bedingter LLM-Prompt~~ (0532800): Prompt+Schema+Grammatik+Apply bedingt, −64% Prompt, verifiziert.
- ~~P3-SP~~ (f87e172): SP-Setup-Toggles Diplomatie/Stationen/Schilde/Raid + Human-UI-Gating + Diplomatie-Apply-Gate.
- ~~P3b MP~~ (bd836ea Settings-Plumbing, 8c4a086 Ruleset-Sync an Clients + serverseitige Gates, 2c01b7d Lobby-Toggles, fa06658 Preset-Dropdown).
- ~~P4/P5-SP~~ (a06e1b5, b930a6e).

## FUT-25: Game Browser (Multiplayer)

- ~~Offene MP-Spiele auf dem Server durchsuchen und ohne Game-Code beitreten~~ (bbec123 + 6345957,
  2026-03-15): GB-01…GB-09 vollständig — `list_games`/`game_list` unauthentifiziert, nur `_public == true`
  in LOBBY, 2-s-IP-Cooldown, `GameSession.get_public_info()` (inkl. `_public` im Save-Envelope),
  `NetworkClient.send_list_games()`/`game_list_received`, Lobby-Klappsection „Browse Open Games" mit
  Zeilen-Vollanzeige (`[pw]`/`[slow]`, Spielernamen, alle Settings), 1-s-Refresh-Debounce, kurzlebiger
  Browse-Client, „Public game"-Row im CreatePanel, Lobby-Timeout 30 min / 7 d (slow). Protokoll
  gegen einen laufenden Server nachverifiziert 2026-07-22 (öffentlich gelistet, privat nicht,
  Rate-Limit-Fehler, Timeout-Start im Log). ToDo-Eintrag stand bis dahin fälschlich als „komplett offen".

## FUT-46: Simultane Rundenauflösung + Hotseat

- ~~Requirements-Kapitel fehlt komplett~~ 2026-07-22: **TR-01–TR-21** („Simultaneous Turn Resolution"):
  Auflösungsmodell + mechanische Neutralität, Gather/Apply-Helfer, Sim-Zwei-Phasen, MP-Reihenfolge,
  Daueraufträge nach den manuellen Zügen, SP-Prefetch, Hotseat H1–H4, Diplomatie als Echtzeit-Ausnahme,
  die 640-Spiele-Re-Validierung (max 1,4 pp) und die drei offenen Tests (#3/#4/#8).

- ~~Alle entscheiden auf den Runden-Anfang (SP/MP/Sim einheitlich)~~ (2e8692e, Fix 21cf3e7): gather↔apply-
  Split (`compute_ai_decisions` + `apply_decisions`), Sim zweiphasig, MP `_resolve_turn` umsortiert
  (Daueraufträge→gather→Mensch→apply), SP-Heuristik auf Runden-Anfang vorgezogen; Daueraufträge laufen
  immer nach den manuellen Orders.
- ~~Hotseat-Multi-Mensch echte Simultanität~~ (H1 06ae576, H2 53cae5e, H3+H4 2916662) — war als
  „zurückgestellt, größere UX-Änderung" geführt, ist aber umgesetzt: `apply_human_orders` statisch
  (MP+Hotseat teilen das Apply), Order-Sammlung `_hotseat_orders` an allen militärisch/ökonomischen
  Chokepoints, Snapshot des Runden-Anfangs + Restore nach jedem Menschenzug, Auflösung beim letzten
  Menschen. Diplomatie bleibt bewusst Echtzeit (Option 2, konsistent zu MP). Offen bleiben nur
  H5-Playtest (→ Offene Tests). Die im Commit notierte **Gift-Fleet-Lücke existiert nicht** — 2026-07-22
  per Code-Trace widerlegt (Gift nutzt `_start_send_fleet`/`_on_send_confirmed` und wird damit als ganz
  normale `send_fleet`-Order gequeued; `_apply_send_fleet` prüft nur die Quelle). Siehe FUT-46 §9.

## FUT-47: LLM-Langzeitgedächtnis

- ~~Option A (engine-getracktes Beziehungs-Ledger)~~ 2026-07-21 (dbc7b3e/33efc34/dad793c/4acee3a): Angriffe/Eroberungen/Verrat/Geschenke → RELATIONS-Sektion, Perspektivierung = FoW-Filter. Verifiziert (47 Blöcke, Verrat aus T19 noch in T45), gegen `game_logger` abgeglichen. ⚠ Falle: `execute_turn_async` hat VIER Aufrufstellen; MP hat ein eigenes `_handle_alliance_terminate`.
- ~~Option B (LLM-subjektive Notizen)~~ (c92289e/8d8a69d/3799083/691a0a4): `notes`-Feld in Stage 1, Replace-Semantik, `_NOTES_MAX`-Kappung. Iterationen: freier Text → Social-Contact-Gate (nur Spieler mit echter sozialer Historie) → Trust-Achse per GBNF-Enum → `betrayer` gestrichen (das Ledger führt den Fakt bereits, das Label fraß die ganze Achse auf). Taktische Reste dabei von ~33% auf ~8% gefallen, `reliable` wird seither überhaupt benutzt.
- ~~Einschätzungen in den Verhandlungen nutzen~~ (6b83707): Read + Ledger-Konto AN jeder Diplomatie-Option (`_standing_tag`) und im Prompt der Prosa-Stufe (`_standing_block`, `WHERE YOU STAND WITH pN`, Broadcast-Variante mit den Reads über den ganzen Tisch); Notiz-Merge auf direkt nach Stage 1 vorgezogen; Chat-Autorenstufe wird endlich geloggt (war die einzige unprotokollierte). Notizqualität in drei Iterationen: Ledger-Zahlen in `why` verboten → Ereignis-Gate (nur SOZIALE Ereignisse öffnen das Feld, Angriffe bewusst nicht — sie hatten den Dauerfeind jede Runde zur Neubewertung freigegeben, „attacked 8x"→„9x") → gehörter Broadcast macht keinen Kontakt mehr. Ledger bekam `last_gift_turn` (sonst wären warme Akte mit den Angriffen aus dem Gate geflogen). Gemessen über Seeds 42-45: Konduktanteil 41%→67%, Ledger-Echo 41%→6%, Schreibvorgänge 88→~37/Spiel, reine Zähler-Fortschreibung 25→12, Paare mit nur einer Notiz 1→7.

## LLM-KI (FUT-37)

- ~~LLM-Verhalten fehlt komplett in den Requirements~~ 2026-07-22: neues Kapitel **„LLM AI Player
  (FUT-37 / FUT-40 D / FUT-47)"** mit 63 IDs **LM-01–LM-84** in 9 Abschnitten (Persona/Setup,
  Rundenauflösung, Prompt-Bau, Grammatik+Validierung+Fallback, Diplomatie, Chat, Beziehungs-Ledger +
  subjektive Reads, Betrieb/Logging, Integration+Grenzen), strikt aus dem Code abgeleitet.
  Parameter-Kapitel um Endpoints/Sampling/Slots/Logging/Personas und die Prompt-Builder-Konstanten
  ergänzt; FUT-37 von „📝 Konzept" auf „✅ Done" gezogen; FUT-40/FUT-47 verweisen jetzt auf die LM-IDs.
  Dabei gefunden: **LM-81 = echte Lücke** — die MP-Lobby bietet keinen LLM-Slot an (Taktik-Dropdown
  listet nur die Heuristiken), obwohl der Serverpfad (`game_session._gather_ai_orders`) LLM kann.
  Querschnitts-IDs (V-06, AL-69/70, SV-13a/b, P-04a, CH-34, UI-39d) wurden referenziert statt dupliziert.
- ~~Chat zu häufig (~74% der Züge)~~ 2026-07-22 — **Prämisse widerlegt, Drossel trotzdem eingebaut.**
  Nachgemessen über zwei Läufe (Seed 42, 128 bzw. 184 Spieler-Züge): das Modell WILL nur in 12-15% der Züge
  sprechen (`speak=true`), nicht 74%. Die 74% stammen aus p1-test seed7 und sind auf diesem Build nicht
  reproduzierbar — vermutlich von den FUT-47-B-Gates und dem Chat-Dedup überholt. Die engine-seitige Drossel
  (`LLM_CHAT_MIN_TURN_GAP=4`, Ausnahme: direkte 1:1-Ansprache seit dem letzten eigenen Beitrag) ist umgesetzt
  und verifiziert, griff aber nur 3× in 184 Zügen. Bleibt als Deckel für den pathologischen Fall;
  **falls Gespräche je unnatürlich abreißen, ist sie der erste Verdächtige.**
- ~~Ausschuss bei `negotiate` (ID-Art strukturell erzwingen)~~ 2026-07-22: `diplomacy_id_sets()` ist jetzt
  die EINE Quelle für Prompt-Optionen, Grammatik und Parse-Filter; `_diplo_rules()` baut daraus
  typspezifische GBNF-Regeln mit den **tatsächlich gültigen IDs als Literale** (`dneg` nimmt nur eine
  Spieler-ID, `dappr`/`dcanc` nur eine offene Offer-ID, `dterm` nur eine eigene Allianz-ID). Damit ist auch
  eine halluzinierte ID unerreichbar, nicht nur nachträglich gefiltert. Gemessen (Seed 42, gleiche Maschine,
  gleicher Messcode): **54% Ausschuss → 0%** (vorher 70 emittiert/32 angewandt bei 128 Zügen, nachher
  103/103 bei 184 Zügen — die Aktivität sinkt nicht, sie kommt nur an). Alle 38 verworfenen Aktionen des
  Vorher-Laufs waren `negotiate` mit Objekt-ID (`al_N`, `neg_N`, `p2`, einmal Müll `p_3_ne`).
  Zusatz: Duplikate (dieselbe Aktion mehrfach in einer Liste) werden im Parser dedupliziert — Set-Semantik
  kann eine Grammatik nicht erzwingen. ⚠ Fallstrick dabei: die Leerform `diplo ::= "[" ws "]"` ließ das
  Modell in unbegrenztes Whitespace laufen (Antwort nur aus Tabs, `finish_reason: length`) → jetzt
  literal `"[]"`. Der Runaway existiert auch in der Altgrammatik (Kontrolllauf: 2/4 gegen 0/4 neu).

- ~~Stage-2-Latenz analysieren~~ Ursache war Cache-Thrashing durch gleichzeitiges Prefetch (alle s1 vor allen s2 → jede s2 re-prefillt). Gefixt durch Serialisierung auf einen Slot (5748fd4): Ratio 2.0×→1.33×, s2-Median 23-28s→8.7s.
- ~~Connection-close-Revert (6126332) gegenprüfen~~ Lauf 2026-07-05: 602 Calls, 0 Fehler, kein `result 2` → validiert.
- ~~Stage 1 (Doktrin) ebenfalls GBNF-grammatik-gebunden~~ (`stage1_grammar()`, Retry-Leiter 3→1, validiert 244/244). Danach Probe/Fallback komplett entfernt, GBNF ist einziger Pfad (§21).
- ~~Doktrin-Vielfalt~~ `defend`/`consolidate` waren tot (0/1), Warden zu aggressiv. Trigger-konditionierte „CHOOSING YOUR DOCTRINE"-Legende im gecachten Prompt → defend 0→10, consolidate 1→25, batteries 4→34, Warden 43% defensiv (§22).
- ~~`upgrade` tot~~ (real 0.7% Stage-2-Modi): per-System-Tag `upgrade-worth` auf sicheren Low-Rate-Systemen (§23). Validiert 0.7%→15.6%, Militär intakt.
- ~~Schild-Erreichbarkeit fürs LLM (FUT-40 D)~~ (8634954): `_shield_progress_block` listet ALLE erreichbaren Paare mit Fortschritt + Per-Paar-Kosten. 69 Angebote, 2 Aktivierungen (selektiv), 0 Fallbacks. **A/B-Kernbefund: Kosten müssen AM PAAR stehen, nicht nur im Regelwerk** — 0 vs 5 reasons zitieren die Kosten. Später ergänzt (d3d900b): Support-Bonus + Ketten-Markierung.
- ~~Werkzeugnutzung P0 (Bomber-Trigger + Raid-Führung), P1 (Stationen dual-rollig + Stations-Batterie), P2 (Schild-Aktivierung)~~ (3106a22). Nebenbei latenten `current_player`-Bug in `apply_decisions` behoben (traf auch Heuristik-FORTRESS). Heuristik-Sim-A/B 48v48 → keine Regression.
- ~~P4 Patrouille/Daueraufträge für die KI~~ VERWORFEN (§27): beziehen Wert aus persistentem Raumplan, den die reaktive Pro-Runde-KI ohne Layout-Modell nicht bilden kann; Daueraufträge von Pro-Runde-Logistik dominiert, Patrouille redundant + ohne Intercept nutzlos. Bleiben Mensch-Werkzeuge.
- ~~Bomber-Taktik dünn~~ → P0 Bomber-Trigger + Raid-Führung im Prompt.
- ~~LLM-Diplomatie/Chat (war komplett zurückgestellt)~~ Phase 1/1.5/2 umgesetzt: Hauptpfad erzeugt `diplomacy_actions` + `chat_message`; angewandt in SP/Sim UND MP-Server. `_fallback` hält `diplomacy_actions=[]` bewusst. Run B validierte SP/Sim (0 Fallbacks/885 Züge). Commits 5ce53d7/03ecc62/55b73e8 + Persona-Verrat b698949.
- ~~MP-Server: `Engine.max_fps = 60`~~ (6b2cb5e) — behebt 100%-CPU-Spinnen + repariert den frame-basierten TLS-Timeout.
- ~~MP-Server: LLM-Endpoint konfigurierbar~~ (6b2cb5e): `WRS_LLM_ENDPOINT`/`WRS_LLM_GRAMMAR_ENDPOINT`, Default localhost. Laufzeit-verifiziert.
