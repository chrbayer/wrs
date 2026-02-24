# CLAUDE.md — Weltraumschlacht (WRS)

Rundenbasiertes 2D-Weltraumstrategie-Spiel in Godot 4.6 / GDScript.

## Projektstruktur

```
scripts/
  main.gd            — Spiellogik, UI, Rendering (~5000 Zeilen)
  star_system.gd     — Sternsystem-Node (Produktion, Visuals)
  fleet.gd           — Flotten-Datenklasse
  ship_types.gd      — Alle Konstanten (ShipTypes)
  combat.gd          — Kampfauflösung (static)
  player.gd          — Spielerdaten, KI-Taktiken
  ai_controller.gd   — KI-Logik
  universe_generator.gd — Kartengenerierung
scenes/
  main.tscn          — Hauptszene
  star_system.tscn   — Sternsystem-Szene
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
| `REQUIREMENTS.md` | Vollständige Requirements (primäre Quelle) |
| `BALANCE-ANALYSE.md` | Balance-Analyse aller Mechaniken |
| `FUT-07-14-BEWERTUNG.md` | Detailbewertung FUT-07 bis FUT-14 |
| `FUT-19-20-PLANUNG.md` | Planungsdokument Schildlinien + Stationen |
| `Spezifikation.md` | Original-Spezifikation (historisch) |
| `ToDo.md` | Aufgabenliste (nicht committen) |

**Nach Codeänderungen immer** `REQUIREMENTS.md` und ggf. weitere Docs anpassen.

## Workflow

- Branch: `feature/fut-07-14-bombers-batteries-production`
- `ToDo.md` **nie committen** — immer aus `git add` ausschließen
- Commit-Stil: kurze imperative Zeile, dann Aufzählung der Änderungen (siehe `git log`)
- Sprache der Commits: Englisch
- Nach größeren Features: alle betroffenen Dokumente aktualisieren (Requirements, Balance, FUT-Bewertung)
