# FUT-47 — LLM-Langzeitgedächtnis (Beziehungs-Ledger)

Status: **Planung** (2026-07-21). Voraussetzung für belastbares Persona-Verhalten über lange Partien.

## 1. Problem

Die KI **vergisst**, was ihr angetan wurde. Der Prompt fordert Groll und Reputation ausdrücklich ein
(`llm_prompt_builder.gd:118`, „REPUTATION & GRUDGES: remember how each player has TREATED you across the
whole conversation"), aber die einzige Datenquelle dafür ist `chat_digest` — ein **12-Nachrichten-
Gleitfenster** (`llm_prompt_builder.gd:324`, `limit=12`). Folgen:

- Ein **Verrat in Runde 15** (Bündnis gekündigt, dann angegriffen) ist in **Runde 40** aus dem Fenster
  gefallen und damit für die KI nicht mehr existent.
- Wiederholte Angriffe auf dieselben Systeme hinterlassen keine Spur, sobald der Chat weitergezogen ist.
- Die Groll-Führung läuft damit **leer**: sie bittet um Erinnerung an Daten, die nicht mehr da sind.

Die **objektiven Fakten sind längst vorhanden**, werden aber nur in die Analyse-Logs geschrieben
(`game_logger`), nie in den Prompt zurückgespielt:

| Ereignis | Logger-Quelle |
|----------|---------------|
| Bündnis geformt / gekündigt (Verrat) | `log_alliance_event(turn, event, player_a, player_b, …)` |
| Angriff / Eroberung | `log_combat_stage(report, turn)` (Angreifer/Verteidiger im Report) |
| Raid | `log_raid_attack(turn, attacker_id, target_system, target_owner, …)` |
| Eliminierung durch wen | `log_eliminated(turn, player_id, by_player)` |
| Flotte geschenkt (Tribut/Hilfe) | `log_fleet_sent(…)` bzw. Gift-Fleet-Pfad |

`ai_state` (`player.gd:15`) persistiert bereits über Runden (via `to_dict`/`from_dict`, Zeile 104/114) und
trägt heute `llm_doctrine`, `llm_prev_dominance`, `llm_shield_pair` — der Speicher-Mechanismus für ein
persistentes Gedächtnis ist also vorhanden.

## 2. Feature: persistentes Beziehungs-Ledger je Spielerpaar

Eine kompakte, dauerhafte **RELATIONS**-Sektion, die je Runde in den Prompt eingehängt wird und der
bestehenden Groll-Führung (`:118`) endlich objektive, nicht vergessende Daten gibt.

### Option A — engine-getrackt (faktisch, EMPFOHLEN zuerst)

Ein In-Memory-Ledger im `game_state`, das bei genau den Ereignissen inkrementiert wird, die der Logger
schon kennt — kein LLM-Output, kein Vergessen, objektiv.

**Datenstruktur** (neben `alliances`/`chat_messages` in `main.gd`, serialisiert via
`game_state_serializer`):

```gdscript
# _relations[aggressor_id][victim_id] = {
#     attacks: int,              # Anzahl Angriffe/Eroberungen auf victims Systeme
#     systems_taken: int,        # davon erfolgreiche Eroberungen
#     betrayals: Array[int],     # Runden, in denen aggressor ein Bündnis mit victim kündigte
#     last_turn: int,            # jüngste feindliche Handlung
#     gifts: int,                # geschenkte Flotten aggressor -> victim (Vertrauen)
# }
```

Symmetrisch pro geordnetem Paar gepflegt; die Perspektivierung passiert erst beim Prompt-Bau.

**Aktualisierung** an den bestehenden Auflösungspunkten (dort, wo heute schon geloggt wird):
- Kampfauflösung: `attacks++`, bei Eroberung `systems_taken++`, `last_turn = turn`.
- `terminate`-Alliance-Event: `betrayals.append(turn)` (Kündigung = Verrat, wenn danach ein Angriff folgt;
  reine Kündigung ohne Angriff optional schwächer werten).
- Gift-Fleet: `gifts++`.

**Prompt-Format** (je aktuellem Spieler perspektiviert, nur Einträge mit Historie, kompakt):

```
== RELATIONS (what others have DONE to you — persists the whole game) ==
- p2 [HOSTILE]: attacked you 6x, took 2 systems (last turn 33); BETRAYED you turn 18. A grudge.
- p1 [WARM]: gifted you fighters 2x, no attacks. Has kept faith.
- p3 [NEUTRAL]: one border skirmish turn 12, nothing since.
```

Die Zeilen sind Fakten; die Persona (bestehende `:118`-Führung) entscheidet, was daraus folgt. Deckt
„Verräter merken" direkt und ohne Drift.

### Option B — LLM-subjektiv (später, optional)

Eine kurze Notiz je Spieler in `ai_state` (Ton/Vertrauen/Verhöhnung), vom Modell selbst geschrieben und
rückgespielt — fängt Soziales, das die Engine nicht sieht (eine als Lüge empfundene Chat-Zeile, ein
gebrochenes *Versprechen* ohne mechanische Spur). Kosten: zusätzliches Output-Feld + Grammatik +
Drift-Risiko (das Modell „erinnert" sich an Dinge, die nie passierten).

### Hybrid (Zielbild)

A als objektives Rückgrat, optional B für sozialen Farbton. **Mit A beginnen** — es löst den harten Kern
(Verrat/Angriffe vergessen) allein und ist verifizierbar (die Fakten stimmen per Konstruktion).

## 3. Persistenz & MP

- **SP/Hotseat:** Ledger lebt im `game_state`, serialisiert wie `alliances`/`chat_messages` (additive
  optionale Felder → kein `SAVE_VERSION`-Bump, vgl. SL-03). Bei Load wiederherstellen.
- **MP:** Der Server hält den maßgeblichen `game_state` und pflegt das Ledger zentral bei der
  Rundenauflösung (wie Combat/Alliance heute). Es fließt in `serialize_for_player` — **FoW-gefiltert**:
  ein Spieler sieht nur Fakten über Ereignisse, an denen er beteiligt war (Angriffe auf SEINE Systeme,
  Verrat an IHM). Fremde Paar-Beziehungen bleiben verborgen (kein Aufklärungs-Leak).
- **Heuristik-KI:** ignoriert das Ledger (nutzt es nicht im Prompt — sie hat keinen). Kein Effekt dort,
  konsistent mit [[reference_heuristic_diplomacy_not_in_sim]].

## 4. Phasenplan

- **P0** Datenstruktur `_relations` + Serialisierung (SP + MP), verhaltensneutral (noch nicht im Prompt).
- **P1** Update-Hooks an Kampf-/Alliance-/Gift-Auflösung; per Sim-Log verifizieren, dass die Zahlen mit
  den `game_logger`-Events übereinstimmen.
- **P2** RELATIONS-Sektion in `LlmPromptBuilder` (perspektiviert, kompakt, gekappt auf die N stärksten
  Beziehungen für Prompt-Größe). In `world_state` einhängen, NICHT in den gecachten Regel-Prefix (ändert
  sich je Runde).
- **P3** LLM-Sim (persona-über-Slots rotiert, mehrere Seeds — Startposition kontrollieren, vgl.
  [[project_llm_reasoning_budget]]): Verändert das Ledger Zielwahl/Verrat messbar und persona-stimmig?
  Erwartung: Verräter werden über die 12-Nachrichten-Grenze hinaus bestraft; Warlord zahlt Groll früher
  heim als Merchant.
- **P4** (optional) Option B als sozialer Farbton, nur falls P3 eine Lücke zeigt, die reine Fakten nicht
  füllen.

## 5. Offene Fragen / Risiken

- **Verrats-Definition:** zählt reine Kündigung schon als Verrat, oder erst Kündigung + Folge-Angriff?
  Vorschlag: Kündigung = „broke a pact", Kündigung + Angriff im selben/nächsten Zug = „BETRAYED" (härter).
- **Prompt-Budget:** bei vielen Spielern wächst RELATIONS. Kappen auf die stärksten N (nach |attacks| +
  Verrat), Rest weglassen — analog zur Kappung bei den Schild-/Stations-Optionen.
- **Skalierung der Zahlen:** absolute Angriffszahlen vs. „relativ zu allen erlittenen Angriffen" — der
  Groll sollte den *auffälligsten* Aggressor markieren, nicht jeden Grenzscharmützel.
- **Verifizierbarkeit (Stärke von A):** die Ledger-Zahlen sind per Konstruktion = die geloggten Events;
  ein Sim-Abgleich Ledger↔`game_logger`-JSONL ist ein harter Korrektheitstest ohne LLM.

## Verweise

- Bestehende Groll-Führung: `scripts/llm_prompt_builder.gd:118` (REPUTATION & GRUDGES).
- Vergessens-Fenster: `chat_digest`, `scripts/llm_prompt_builder.gd:324` (`limit=12`).
- Faktenquellen: `scripts/game_logger.gd` (`log_alliance_event`, `log_combat_stage`, `log_raid_attack`,
  `log_eliminated`, `log_fleet_sent`).
- Persistenz-Vorbild: `ai_state` / `llm_doctrine` (`scripts/player.gd:15`, `:104`, `:114`).
- FUT-37 (LLM-KI-Basis), FUT-29 (Diplomatie), FUT-44 (Persona-Verrat AL-69/70).
