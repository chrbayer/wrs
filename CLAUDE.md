# CLAUDE.md — Weltraumschlacht (WRS)

Zuerst `MEMORY.md` im Hauptordner lesen und dort weiterpflegen; Hilfsskripte und Protokolle nach `build/agent/`.

Rundenbasiertes 2D-Weltraumstrategie-Spiel in Godot 4.6 / GDScript.

## Projektstruktur

```
scripts/
  main.gd                  — Spiellogik, UI, Rendering (~6300 Zeilen); touch_mode, map pan/zoom
  help_texts.gd            — Hilfetext-Konstanten DE/EN (HelpTexts-Klasse)
  patrol_controller.gd     — Patrouille/Abfang-Logik (PatrolController, static)
  station_controller.gd    — Raumstation-Logik (StationController, static)
  star_system.gd           — Sternsystem-Node (Produktion, Visuals, to_dict/apply_dict)
  fleet.gd                 — Flotten-Datenklasse (to_dict/from_dict)
  ship_types.gd            — Alle Konstanten (ShipTypes)
  combat.gd                — Kampfauflösung (static)
  player.gd                — Spielerdaten, KI-Taktiken (to_dict/from_dict)
  ai_controller.gd         — KI-Logik
  universe_generator.gd    — Kartengenerierung
  touch_handler.gd         — Touchgesten-State-Machine: tap/double_tap/long_press/drag/pinch (FUT-23)
  draw_scale.gd            — Linien-/Punktgrößen in GERÄTE-Pixeln (SC-25b): überlebt Canvas-Stretch + Map-Zoom
  save_migrator.gd         — Spielstand-Migration zwischen Versionen
  game_state_serializer.gd — JSON-Serialisierung + FoW-Filter (FUT-22)
  server_main.gd           — WebSocket-Server, Lobby, Peer-Routing (FUT-22)
  game_session.gd          — Spielsitzung: Rundenauflösung, Orders, AI (FUT-22)
  network_client.gd        — Client WebSocket-Wrapper + Signals (FUT-22)
  game_backend.gd          — IGameBackend Interface (FUT-22)
  local_backend.gd         — LocalGameBackend: Single-Player (FUT-22)
  network_game_backend.gd  — NetworkGameBackend: Multiplayer-Proxy (FUT-22)
  multiplayer_lobby.gd     — Lobby-UI Script; Touch-Scaling, Virtuelle Tastatur (FUT-22/23)
  server_config.gd         — Öffentlicher Server-Konstanten (Host, Port, TLS) (FUT-22 Phase 3)
scenes/
  main.tscn                — Hauptszene; MapContainer Node2D für Pan/Zoom (FUT-23)
  star_system.tscn         — Sternsystem-Szene
  multiplayer_lobby.tscn   — Lobby-Szene: Join/Create/Warteraum (FUT-22)
build_android.sh           — Android-APK-Export (Release/Debug, Keystore via Env-Vars) (FUT-23)
run_checks.sh              — Sanity-Pass: parse + sim + save/load + MP (~20 s, ein Kommando)
run_mp_test.sh             — MP-Integrationstest gegen echten headless Server (Toggles, Reihenfolge, Protokoll)
tools/mp_integration_test.gd — skriptgesteuerter WebSocket-Client dafür (Szenarien via --scenario=)
tools/save_load_test.gd    — Save/Load-Regression: Modul-Toggles überleben den Round-Trip (RS-18)
tools/deferred_gather_test.gd — beim Serverstart wiederhergestellte Partie sammelt KI-Züge erst beim Reconnect (MP-77a)
tools/snapshot_ab.py       — Schnappschuss-Durchgang je Modell (#182 Schicht B): dieselben 12 Bretter,
                             slot-rotiert, Persona als lateinisches Quadrat. Merkt den Heuristik-
                             RUECKFALL mit — ohne ihn saehe ein langsames Modell besser aus
tools/snapshot_raw.py      — dessen eigentliche Kennzahl: was das Modell VORSCHLUG gegen das, was der
                             Parser durchliess. ⚠ Auf dem geparsten Zugsatz waere sie immer 100 %
tools/fixtures/            — Schnappschuss-Fixture fuer `run_checks.sh snap` (ToDo #182): Zustand,
                             EINGEFRORENER Zugsatz und Goldwert. Die Zuege sind Daten, keine KI —
                             eine KI-/Persona-Aenderung darf den Goldwert NICHT bewegen
tools/analyze_notes.py     — FUT-47-B-Notizqualität über mehrere Seeds (Konduktanteil, Trust-Verteilung)
tools/analyze_terminate_reasons.py — welcher Kündigungsgrund trägt die Fluktuation, aufgeschlüsselt nach
                             Paktalter (#159; braucht den Grund-Token im `terminate_initiated`-Ereignis)
tools/analyze_pact_cycles.py — schliesst dasselbe Paar den Pakt wieder, den es gerade verlassen hat
                             (#166; Luecke zwischen dissolved und dem naechsten formed, je Spiel)
tools/run_mixed_table.py — gemischter Tisch: 2 LLM + 2 Heuristik, zyklische Slot-Rotation (#171)
tools/run_pact_term_ab.py — Stufe 4: vier Arme aus EINER Binary über `WRS_ABLATE` (#174)
tools/analyze_pact_term.py — dessen Auswertung; Fragen stehen im Runner-Docstring, VOR dem Lauf
tools/check_llm_determinism.py — prüft zuerst die ARITHMETIK (gierig + Logprobs), dann den Replay
                             (#173). Befund: der Vorwärtspass ist nichtdeterministisch, LLM-Messungen
                             bleiben ungepaart. ⚠ braucht llama-server, daher NICHT in run_checks.sh
tools/analyze_pact_term_llm.py — Stufe 4 im LLM-Zweig: setzt und BEGRÜNDET das Modell die beiden
                             Vertragszahlen (#174)? ⚠ liest den ROHTEXT, nicht die geparste Aktion
tools/run_objective_ab.py  — gepaarter LLM-Lauf: gleicher Seed + gleiche Persona→Slot-Belegung je Paar,
                             nur --victory unterscheidet sich; 4 zyklische Rotationen (ToDo #15)
tools/analyze_objective_ab.py — dessen Auswertung, alles PRO ENTSCHEIDUNG statt Siegrate; Abschnitt 6 ist
                             die slot-rotierte Persona-Verhaltenstabelle (ToDo #12)
tools/analyze_persona_perm.py — die beiden archivierten 24-Permutations-Persona-Läufe (docs/sim-runs/)
tools/al69_test.gd         — Unit-Test: persona-gesteuerter Bündnisverrat (AL-69), reine Funktion
tools/overlay_layer_test.gd — Overlay-Schichtung + Teardown (UI-40): fährt die ECHTE Szene headless
tools/fow_texture_test.gd  — FoW-Overlay: Span-Füllung pixelgleich zur Pro-Pixel-Referenz, ohne deren 5,3 s (PERF-01)
tools/draw_scale_test.gd   — Linienbreiten in Geräte-Pixeln + Streifzug über ALLE Zeichenaufrufe (SC-25b)
  tools/pact_term_test.gd    — Pakt endet an seinem eigenen Datum, ohne Frist/Kündiger/Cooldown (AL-94)
tools/llm_cancel_test.gd   — Abbruch eines laufenden LLM-Requests bleibt still, echte Fehler nicht (LM-86)
tools/exit_clean_test.gd   — Beenden aus laufender Partie lässt nichts geparkt zurück (UI-42, Prüfung auf der Prozessausgabe)
tools/hotseat_flow_test.gd — Hotseat: zwei Menschen + KI über drei Runden, Übergabeschirm bleibt verlassbar (UI-43)
tools/mp_multiclient_test.gd — zwei menschliche Clients + KI über die Leitung (Chat, Allianz, FUT-46)
tools/mp_llm_observe.gd    — MP-Langlauf-Beobachtung: 1 Mensch + 3 LLM-Personas, Chat/Diplomatie live (kein Pass/Fail)
export_presets.cfg         — Godot-Exportpresets: Linux Server, Linux Client, Android (FUT-23)
```

Alle Konstanten leben in `ship_types.gd` (ShipTypes-Klasse). Neue Spielparameter immer dort eintragen.

## Godot-4-Gotcha — class_name

Neue `.gd`-Dateien mit `class_name`, die **außerhalb des Editors** erstellt werden, werden **nicht automatisch registriert**. Manuell in `.godot/global_script_class_cache.cfg` eintragen:

```
{"base": &"RefCounted", "class": &"KlassenName", "icon": "", "is_abstract": false, "is_tool": false, "language": &"GDScript", "path": "res://scripts/datei.gd"}
```

## GDScript-Konventionen

- `match` mit klassenübergreifenden Enums (`Player.AiTactic.RUSH`) kann Probleme machen → `if/elif` bevorzugen
- Statische Funktionen können `filter`/`sort_custom` mit Lambdas nutzen
- Inner classes in statischen Funktionskontexten funktionieren schlecht → stattdessen `Dictionary` nutzen
- Neue Konstanten in `ship_types.gd`, nicht inline

## Spielmechanik-Überblick

- **Produktion:** Owned Systems produzieren Fighter/Bomber/Upgrades/Batterien. Neutrale nicht. Rebel-Systeme produzieren Fighter mit abklingender Rate (`-REBELLION_PRODUCTION_DECAY`/Runde, Untergrenze `MIN_PRODUCTION_RATE`).
- **Kampf:** `Combat.resolve_combat()` — optionaler `defender_bonus`-Parameter (Standard: `DEFENDER_BONUS=1.5`, bei Rebellion: `1.0`).
- **Rebellion:** Dominante Spieler riskieren Aufstände. Fighter desertieren anteilig (Bomber loyal). Rückeroberung kostet -2 Produktion.
- **Schildlinien:** Zwischen Systemen mit ≥2 Batterien. Ring-Bonus, Batterie-Support, Attrition/Blockade.
- **Raumstationen:** Materialbasierter Bau (FÄ). Unsichtbar bis Waffensignatur/Scan. Zerstört bei Eroberung.
- **Daueraufträge:** Konfigurierbare Flottentransfers mit Garnisonsschwellen.

## Dokumentation

| Datei | Inhalt |
|-------|--------|
| `REQUIREMENTS.md` | Vollständige Requirements (primäre Quelle), inkl. MP-01–MP-46 (FUT-22), AN-01–AN-29 (FUT-23) |
| `BALANCE-ANALYSE.md` | Balance-Analyse aller Mechaniken |
| `FUT-07-14-BEWERTUNG.md` | Detailbewertung FUT-07 bis FUT-14 |
| `FUT-19-20-PLANUNG.md` | Planungsdokument Schildlinien + Stationen |
| `FUT-22-KONZEPT.md` | Multiplayer-Architektur, Protokoll, Implementierungsstatus |
| `FUT-37-LLM-KI-PLANUNG.md` | Konzept: LLM-gestützter KI-Spieler (zurückgestellt) |
| `FUT-38-TRANSPORTER-PLANUNG.md` | Stub: Transporter-Einheit (Moral-Anker + Bomber-Träger) |
| `FUT-40-KI-WERKZEUGNUTZUNG-PLANUNG.md` | KI nutzt Werkzeuge: Stationen (A/A2), Schilde (B verworfen), Bomber-Taktik (C) |
| `FUT-42-RAID-PLANUNG.md` | Flottenmodus Raid (eine Runde, dann Rückkehr; erobert nie) |
| `FUT-45-RULESET-PLANUNG.md` | Modulares Ruleset: Zusatzmechaniken pro Spiel an/aus, bedingt auch KI-Regeln; Fraktion „Raider"→„Marauders" umbenannt |
| `FUT-46-SIMULTAN-PLANUNG.md` | Simultane Rundenauflösung (alle entscheiden auf Runden-Anfang, Ergebnis nach Runde); SP/MP/Sim einheitlich |
| `FUT-48-STATISTIK-PLANUNG.md` | Statistik-Screen: FoW-treue Kennzahlen, clientseitige Historie, Endstand-Vollansicht |
| `FUT-49-BUENDNISOEKONOMIE-PLANUNG.md` | Bündnisse als Entscheidung: Punktewertung 3/1/0, Laufzeit als Verhandlungsachse, Telemetrie als Währung, dünneres Basis-Bündnis (Entwurf) |
| `Spezifikation.md` | Original-Spezifikation (historisch) |
| `ToDo.md` | Aufgabenliste — **lebendes Dokument, wird mitcommittet** (zentral für die Weiterentwicklung) |

**Nach Codeänderungen immer** `REQUIREMENTS.md` und ggf. weitere Docs anpassen.

## Spielmechanik — Touch-Steuerung (FUT-23)

- **Touch-Modus:** `_touch_mode` wird in `_ready()` via `DisplayServer.is_touchscreen_available()` gesetzt; Desktop bleibt unverändert.
- **MapContainer:** Alle Karten-Nodes (`SystemsContainer`, `PatrolOverlay`, `BlipOverlay`) sind Kinder von `MapContainer` (Node2D). Pan/Zoom via `_map_zoom`/`_map_offset` → `_apply_map_transform()`. HUD liegt auf CanvasLayer, unberührt.
- **Koordinaten:** `_map_to_world(screen_pos)` = `(screen_pos - _map_offset) / _map_zoom`. Touch-Hit-Tests immer in Worldspace (`system.position`, nicht `system.global_position`).
- **FoW-Textur:** Wird in Screenspace erzeugt (mit `sys.global_position`). In `_draw()` wird sie via `draw_texture_rect` mit gespeichertem Erzeugungstransform (`_fow_gen_zoom`/`_fow_gen_offset`) korrekt reprojiziert, ohne Neuberechnung bei Pan/Zoom.
- **Gesten:** `TouchHandler`-Node: tap → select, double_tap → open panel, long_press → open panel (ersetzt Doppelklick AN-09), pinch → zoom, two_finger_pan/drag → pan.
- **Bounds:** `_clamp_map_offset()` verhindert Off-Screen-Pan. `_zoom_to_fit()` passt Zoom auf alle Systeme an (Spielstart, Doppeltap auf leere Fläche).

## Build & Export

```bash
# Android APK (Debug, mit Debug-Keystore signiert)
./build_android.sh --debug          # → exports/wrs_debug.apk

# Android APK (Release)
WRS_KEYSTORE_PATH=... WRS_KEYSTORE_ALIAS=... WRS_KEYSTORE_PASS=... ./build_android.sh

# Linux Client (headless)
godot --headless --export-release "Linux/X11" exports/wrs_linux.x86_64

# Projekt starten (Desktop)
godot scenes/main.tscn

# Sanity-Pass vor dem Commit (~20 s): parse + sim + save/load + MP
./run_checks.sh                     # alles; Exit != 0 bei Fehlschlag
./run_checks.sh parse mp            # einzelne Schritte (parse|sim|snap|save|al69|alhaz|blip|raid|notice|term|stats|defer|overlay|fow|draw|llmc|exit|hotseat|mp)

# MP-Integrationstest einzeln (startet eigenen headless Server, räumt auf)
./run_mp_test.sh                    # modules_on/off, standing, protocol, diplomacy, multiclient
./run_mp_test.sh standing           # einzelnes Szenario
```

**Hotseat** ist seit UI-43 abgedeckt (Schritt `hotseat`: zwei Menschen + KI über drei Runden, inkl.
Snapshot/Restore über den Menschenwechsel) — die echte Szene lädt headless, „UI-gebunden" hieß hier
lange nur „noch nicht versucht".

**Nicht abgedeckt** bleibt, was man tatsächlich SEHEN muss: Bildaufbau und Optik der Übergänge.

Export-Templates: `~/.local/share/godot/export_templates/4.6.2.stable/`
Android Build Template: `android/build/` (aus `android_source.zip` der Export-Templates)

## Workflow

- Branch: `feature/fut-23-touch-controls`
- `ToDo.md` **mitcommitten** — lebendes Dokument, zentral für die Weiterentwicklung; bei Änderungen am
  Code den betroffenen Eintrag im selben Commit nachziehen (erledigt → Abschnitt `# Erledigt`)
- Commit-Stil: kurze imperative Zeile, dann Aufzählung der Änderungen (siehe `git log`)
- Sprache der Commits: Englisch
- Nach größeren Features: alle betroffenen Dokumente aktualisieren (Requirements, Balance, FUT-Bewertung)
- Nach Änderungen an KI-Mechaniken oder Balance: Simulationslauf zur Verifikation anfordern, bevor committet wird
