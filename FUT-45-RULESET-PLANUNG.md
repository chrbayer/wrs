# FUT-45 — Modulares Ruleset (konfigurierbare Zusatzmechaniken)

**Status:** Planung (2026-07-13). Größerer Cross-Cutting-Umbau, phasenweise umzusetzen.

## 1. Motivation

Viele Mechaniken sind aktuell *immer an* und teils **human-only** und/oder von **unbewiesenem
strategischem Nutzen** (Carrier, Intercept, Patrouillen; und die LLM-Verifikation 2026-07-13 / FUT-37 §29
zeigte: Stationen/Schilde sind für die KI „verhaltensinert"). Ziel: pro Spiel **auswählbar**, welche
Zusatzmodule über dem Basis-Spiel aktiv sind — analog den bestehenden Haken Rebellion/Marauders/Contested.

**Zwei gekoppelte Gewinne:**
1. Spieler schneidern die Komplexität zu.
2. **Die KI wird ehrlich:** Der LLM-Prompt und die Heuristik berücksichtigen die Toggles *derzeit nicht*
   (`rules_digest` beschreibt alles unbedingt; verifiziert 2026-07-13). Ein Ruleset, das den KI-Prompt
   bedingt, entfernt inaktive/​unbeherrschte Module aus der Betrachtung → sauberere KI-Entscheidungen. Ein
   **KI-freundliches Default-Preset** ist damit die pragmatische Antwort auf „Nutzen nicht erwiesen".

## 2. Basis vs. Module

**Basis (nie abschaltbar — sonst kein Spiel):** Sternsysteme & Produktion, Fighter/Bomber, Kampf,
Bewegung, **Batterien** (Basis-Verteidigung), **Produktions-Upgrades**, Eroberungs-/Dominanz-Sieg,
**Daueraufträge** (reine Komfort-/Automatikebene, kein KI-Einfluss — bleibt immer an).

**Optionale Module (Toggle):**

| Modul | Status im Code | KI nutzt es? | Default (Voll / KI-freundl.) |
|-------|----------------|--------------|------------------------------|
| Fog of War | ✅ Toggle | — (Info-Filter) | an / an |
| Rebellion | ✅ Toggle | Heuristik+LLM (Anti-Snowball) | an / an |
| Marauders (ex-Raider-Fraktion) | ✅ Toggle | passiv (Bedrohung) | an / an |
| Contested-Systeme | ✅ Toggle | Heuristik+LLM (Zielwahl) | an / an |
| **Diplomatie** (Bündnisse/Chat/Verhandlung) | ✅ FUT-29 + LLM | LLM ✅, Heuristik nur playtest | an / **an** |
| ↳ Allied-Victory (Unter-Toggle) | ✅ FUT-44 | LLM ✅ | an / an |
| **Stationen** | ✅ FUT-20 | LLM inert (§29), Heuristik ~nie | an / **aus** |
| **Schilde** | ✅ FUT-19 | LLM unerreichbar (§29) | an / **aus** |
| **Raid-Modus** (Hit-and-Run-Flotte) | ✅ FUT-42 | LLM ✅ (Führung im Prompt) | an / an |
| **Patrouillen** | ✅ | human-only (P4 verworfen §27) | an / **aus** |
| **Intercept** | ✅ EF-20 | human-only, wirkungslos verworfen | an / **aus** |
| **Carrier** | ✅ FUT-38 (fleet.gd) | human-only | an / **aus** |

„KI-freundlich" schaltet die für die KI inerten/​unbeherrschten Module ab (Stationen/Schilde erst wieder an,
wenn der Salienz-Nudge aus FUT-37 §29 greift).

## 3. Abhängigkeitsgraph (Config-Validierung nötig)

Die Toggles sind **nicht unabhängig**. Regeln (Ausgrauen / Auto-Aktivieren / Warnen):

- **Allied-Victory ⇒ braucht Diplomatie** (ohne Diplomatie keine Bündnisse → kein geteilter Sieg).
- **Schilde ⇒ brauchen Batterien** (Basis, immer da) + optional **Stationen** als zusätzliche Endpunkte.
- **Carrier ⇒ brauchen Stationen** (Bau/Staging) **und sollten Intercept mit-aktivieren**: Carrier ohne
  Intercept = unkonterbarer Tiefschlag (RPS Carrier→Intercept→Escort, s. Memory carrier_intercept). Daher:
  Carrier-an ⇒ Intercept erzwingen (oder harte Warnung).
- **Raid-Modus / Rebellion / Marauders / Contested / FoW** unabhängig.

Empfehlung: ungültige Kombinationen im UI **verhindern** (Checkbox ausgrauen mit Tooltip), statt sie später
zu reparieren.

## 4. Config-Schema

Zentrales **`Ruleset`** (löst die verstreuten `game_*_enabled`-Bools ab — *eine* Wahrheit). Als Dictionary
oder kleine RefCounted-Klasse mit `to_dict`/`from_dict` (Save/MP). Felder = ein Bool je Modul aus §2.

- **Presets:** `FULL` (alles an, heutiges Verhalten), `AI_FRIENDLY` (§2-Spalte), `CLASSIC` (nur Basis +
  Diplomatie + Rebellion), `CUSTOM` (freie Haken).
- **Default für neue Spiele:** `FULL` beibehalten (keine Verhaltensänderung bestehender Spiele); die Presets
  sind Vorlagen, die die Haken setzen.
- **Migration:** fehlt das Ruleset in einem alten Save/Setup → alle Module an (= heutiges Verhalten).

## 5. Der Kern: bedingter KI-„Regelwerk"

Heute **unbedingt** (verifiziert 2026-07-13): `LlmPromptBuilder.rules_digest()` ist eine Konstante, die ALLE
Mechaniken beschreibt; Heuristik ist engine-gegated, aber uninformiert.

**LLM-Prompt (`llm_prompt_builder.gd`):**
- `rules_digest()` → **Basis-Block (immer)** + **per-Modul-Blöcke, nur bei aktivem Modul angehängt**. Bleibt
  *innerhalb eines Spiels* byte-identisch (Ruleset ist bei Spielstart fix) → KV-Cache-Prefix intakt; nur
  *zwischen* Spielen mit anderem Ruleset variiert er (unkritisch). `system_prompt` bekommt das Ruleset.
- `action_options()` / `tool_options()` / `diplomacy_options()` → Sektionen nur bei aktivem Modul
  (keine STATION/SHIELD OPTIONS wenn aus, keine DIPLOMACY OPTIONS wenn Diplomatie aus, kein Raid-Flag-
  Hinweis wenn Raid aus).
- **GBNF-Grammatik:** zwei Optionen — (a) **Prompt-Gating reicht für Korrektheit** (Apply verwirft ohnehin
  ungültige Orders, Modell bietet ohne Prompt-Sektion nichts an); (b) **sauberer:** Grammatik-Keys
  konditional entfernen (`raid`-Bool, `stations`/`shields`-Keys, `diplomacy`-Liste). Start mit (a),
  (b) als Härtung.

**Heuristik (`ai_controller.gd`):** an den Stellen gaten, wo sie ein optionales Modul *aktiv* nutzt
(Diplomatie-Vorschläge, etwaige Stations-/Schild-Nutzung). Engine-getriebene Module (Rebellion/Marauders/
Contested) bleiben rein engine-gegated.

## 6. Engine-Gating je Modul

Ein Eintrittspunkt je Modul prüft das Ruleset-Flag:
- **Stationen:** Bau-Order/Verfügbarkeit (`station_placement_mode`, Build-Panel, `tool_options`).
- **Schilde:** Aktivierungs-Order + Shield-Line-Bildung.
- **Diplomatie:** Verhandlungs-/Chat-/Bündnis-Pfad (UI-Panel + `_apply_diplomacy_actions`).
- **Raid-Modus:** `raid`-Flag in Flotten-Order (UI raid_check + Apply + LLM).
- **Patrouillen / Intercept / Carrier:** Order-Typen + UI-Panels.
- **Marauders/Contested/Rebellion/FoW:** bereits gegated (Flag-Umbenennung Marauders, s. §8).

## 7. UI

- **SP-Setup** (`main.gd` Setup-Panel): Modul-Checkboxen (Preset-Dropdown + Custom), Abhängigkeits-Validierung
  (§3) live (ausgrauen + Tooltip).
- **MP-Lobby** (`multiplayer_lobby.gd` / `game_session`): Host konfiguriert Ruleset, Sync an Clients; im
  `create_game`-Settings-Dict mitgeführt.

## 8. Namens-Cleanup Raid/Raiders

Kollision: **`RAIDER_*`** (Piraten-Fraktion, FUT-34) vs. **„Raid mode"** (FUT-42 Hit-and-Run-Flottenmodus).
Entscheidung: **„Raid" (Flottenmodus) behalten** (fachlich korrekt, tief im Order-Flag/GBNF/Prompt), die
**Fraktion umbenennen `RAIDER_*` → `MARAUDER_*` / „Marauders"** (Alternative: „Pirates"). Betrifft:
`ship_types.gd`-Konstanten, `RAIDER_OWNER_ID`, UI-Farbe/Labels, `help_texts.gd`, `REQUIREMENTS.md`,
LLM-`rules_digest`. Rein mechanischer, gut testbarer Rename.

## 9. Save/Load + MP-Protokoll

- `game_state_serializer` / `save_migrator`: Ruleset serialisieren; alte Saves → alle Module an (Migration).
- MP: Ruleset Teil der Lobby-/Game-Settings (`server_main`/`game_session` create/join), an Clients gesynct.

## 10. Phasenplan (inkrementell, je Phase committbar + testbar)

- **P0 — Fundament:** ✅ ERLEDIGT (96bf1b9). `scripts/ruleset.gd` (`class_name Ruleset`): Felder je Modul,
  `to_dict`/`from_dict` mit Migration (fehlend→true), `normalize()` (Abhängigkeitsgraph §3), Presets
  full/ai_friendly/classic. `main.game_ruleset` wird von `_finalize_ruleset()` an allen Start-/Load-Pfaden
  (`_start_game` = SP+MP-Server+Sim, `_start_game_from_state` = Load) aus den bestehenden `game_*_enabled`
  gebaut+normalisiert. Verhaltensneutral (FULL-Default, 1:1). Die Legacy-Bools bleiben vorerst der
  Lese-Pfad; Read-Site-Migration + kanonische Ruleset-Serialisierung erfolgen inkrementell in P2/P3.
- **P1 — Rename** `RAIDER_*` → `MARAUDER_*`: ✅ ERLEDIGT (91d9040). Fraktion → „Marauders" (genehmigt);
  „Raid" bleibt der Flottenmodus. Konstanten + `game_marauders_enabled` + Ruleset-Feld `marauders` + alle
  user-/AI-facing Texte (ui_strings-Werte, Help-Kapitel, „Marauders incoming!", Owner-Labels, LLM
  `rules_digest`). BEHALTEN (Compat): Save-Keys `raiders_enabled`/`raider_held_systems`, Sim-Flag
  `--raiders`, MP-Key `raiders`, Szenen-Node-Pfade. Verifiziert: parse-clean + 14 Raid-Events/0 Fehler.
  **P1b — volle Konsistenz (auf Wunsch):** ALLES umbenannt, auch die zuvor behaltenen Interna —
  Variablen (`_marauder_held_systems`, `mp_marauders_on_btn`, …), Funktionen (`_process_marauders`,
  `_select_marauders`), Szenen-Node-Namen (`MaraudersRow/MaraudersOnBtn/…` in beiden `.tscn`), Save-Keys
  (`marauder_held_systems`, `marauders_enabled`), MP-/Sim-Config-Keys (`marauders`), und das Sim-Flag
  (`--marauders`). **Migrations-Fallbacks** an allen Lese-Stellen: alte Keys/Flags werden weiter gelesen
  (`get(neu, get(alt, default))`) — alte Saves/Configs/MP-Snapshots + `--raiders` laufen unverändert.
  Verifiziert: Sim mit `--raiders=1` → Node-Pfade lösen auf, 13 Raid-Events/0 Fehler.
- **P2 — Bedingter LLM-Prompt:** ✅ ERLEDIGT (0532800). `game_ruleset` → Prompt-Builder
  (`LlmAiController.ruleset`, `state["ruleset"]`). `rules_digest`/`answer_protocol`/`output_schema`/
  `diplomacy_options`/`tool_options` beschreiben/bieten nur aktive Module (reduziertes Ruleset −64 %
  Prompt). **Auch die GBNF-Grammatik** ist bedingt (`stage1/2_grammar` entfernen diplomacy/speak bzw.
  stations/shields/raid per exaktem `.replace()`) → Schema und Grammatik stimmen überein, das Modell kann
  einen deaktivierten Order gar nicht erzeugen. Controller + `_map_orders` gaten zusätzlich (Belt-and-
  Suspenders). Sim-Hook `--<modul>=0`. Verifiziert: reduziertes-Ruleset-LLM-Spiel, 0 Fallbacks/HTTP/
  Grammatik-Fehler/73 Züge, 0 deaktivierte Module in Prompt/Output/Apply. `null`-Ruleset = FULL (unverändert).
- **P3 — Neue Engine-Toggles:** Diplomatie / Stationen / Schilde / Raid-Modus.
  - ✅ **P3-SP ERLEDIGT (f87e172):** `game_{diplomacy,stations,shields,raid}_enabled`-Bools → `game_ruleset`
    (`_finalize_ruleset`), persistiert; 4 On/Off-Zeilen im SP-Setup (main.tscn) verdrahtet + lokalisiert;
    Diplomatie→Allied-Victory-Abhängigkeit im UI. Human-UI-Gating: Chat-/Build-Station-Button versteckt
    (`_apply_ruleset_ui`), Shield-Activate/Station-Shield/Station-Build-Handler + Raid-Checkbox/-Send gegated.
    AI-Apply: `_apply_diplomacy_actions` (SP) + `_apply_mp_diplomacy` (MP) droppen bei Diplomatie aus.
  - ⏭️ **P3b OFFEN:** MP-Lobby-Checkboxen für die 4 Module (multiplayer_lobby.tscn/.gd + Settings-Sync);
    Stationen/Schilde/Raid AI-Apply-Belt-and-Suspenders (P2 verhindert LLM-Emission bereits); Heuristik-
    interne Gates (nutzt die Module ohnehin kaum).
- **P4 — Human-only-Module:** Patrouillen / Intercept / Carrier gaten (inkl. Carrier→Intercept-Kopplung).
- **P5 — UI-Feinschliff:** ✅ P5-SP (Preset-Dropdown Full/AI-friendly/Classic im SP-Setup; Abhängigkeiten schon in _select_* erzwungen → kein Ausgrauen nötig). ⏭️ MP-Lobby-Sync = P5b.
- **P6 — Requirements/Balance/Help** nachziehen; `AI_FRIENDLY`-Preset als Default für KI-lastige Spiele
  evaluieren (LLM-Sim: bessere Entscheidungen bei reduziertem Ruleset?).

## 11. Offene Fragen / Risiken

- **Grammatik-Konditionalität (P2, Option b):** lohnt der Aufwand, oder reicht Prompt-Gating? (Erst messen.)
- **KV-Cache:** Prefix variiert pro Ruleset — bei häufigem Ruleset-Wechsel mehr Prefill; in der Praxis fix
  pro Spiel, also unkritisch.
- **Balance je Ruleset:** jede Kombination hat eigene Balance — nicht alle validierbar. Fokus auf `FULL`
  (heute) + `AI_FRIENDLY` (KI-Sims). Andere Custom-Kombis „auf eigene Gefahr".
- **Default:** `FULL` als Default hält bestehendes Verhalten; `AI_FRIENDLY` nur als Vorlage anbieten.

## MP-Batch (P3b/P4b/P5b) — Done (nach FUT-46)

Die 7 optionalen Module (Diplomatie/Stationen/Schilde/Raid/Patrouillen/Abfang/Träger) sind jetzt auch in
MP konfigurierbar — einheitlich mit SP:
- **MP-1** (`bd836ea`): Plumbing — Lobby-`settings` → `game_session` (`_*_enabled`) → `game.game_*_enabled`
  → `_finalize_ruleset` baut `game_ruleset` (Neu- und Lade-Pfad). Default AN (verhaltensneutral).
- **MP-2b** (`8c4a086`): `GameStateSerializer.serialize` trägt `game_ruleset.to_dict()`; der Client übernimmt
  es (`_init_universe_from_state`/`_apply_network_state`) → seine UI-Gates (Chat/Diplomatie-Buttons,
  Build-Station, Raid-Checkbox, Patrouille/Abfang/Träger) passen zum Host. `deserialize` ignoriert den Key →
  SP-Save/Load unberührt.
- **MP-2c** (`8c4a086`): `GameSession.apply_human_orders` verwirft Orders für deaktivierte Module + gatet das
  Raid-Flag (Defense-in-Depth, geteilt mit Hotseat).
- **MP-2a** (`2c01b7d`): 7 On/Off-Toggle-Rows in der Lobby (`multiplayer_lobby.tscn/.gd`) — @onready, connects,
  `_mp_select_*`, Lokalisierung, `[mp]`-Persistenz; fließen in die create-game-Settings.
- **Offen:** optionaler Preset-Dropdown in der Lobby (wie SP); **MP-Smoke-Test** (Server+Clients).
