# Requirements for Space Battle (Weltraumschlacht)

> Based on `Spezifikation.md` and current implementation state.
> Status: ✅ Done | 🔧 Partial | ❌ Not implemented

---

## Universe & Map

| ID   | Requirement                                                        | Status |
|------|--------------------------------------------------------------------|--------|
| U-01 | The game shall generate a 2D universe with star systems at game start | ✅ Done |
| U-02 | Star systems shall maintain a minimum distance from each other     | ✅ Done |
| U-03 | The universe shall fill a rectangular area                         | ✅ Done |
| U-04 | The number of star systems shall scale with the number of players  | ✅ Done |
| U-05 | Star systems shall maintain a minimum distance from the map edges  | ✅ Done |
| U-06 | Each star system shall have at least one neighbor within visibility range | ✅ Done |
| U-07 | System positions shall be found by **rejection sampling**: a candidate is drawn uniformly inside the bounds inset by `MIN_SYSTEM_DISTANCE`, and accepted only if it keeps at least `MIN_SYSTEM_DISTANCE` from every placed system (U-02) **and** has at least one system within `MAX_SYSTEM_DISTANCE` (U-06). The very first system needs no neighbour. | ✅ Done |
| U-08 | A candidate that fails is retried up to `MAX_PLACEMENT_ATTEMPTS` times; if no valid position is found the system is skipped, so the generated map may contain fewer systems than requested — a dense map is capped by geometry, not by an error. This is accepted behaviour (the result stays seed-deterministic), but it shall **not be silent**: a shortfall raises one warning naming both the achieved and the requested count, so it cannot quietly change map size in a balance run. | ✅ Done |
| U-09 | Generation shall be fully determined by the seeded RNG: identical seed, system count and player count produce an identical map including start positions and their assignment to players (S-03b), which is what makes paired simulation runs comparable. | ✅ Done |
| U-10 | Star names shall be generated procedurally from a prefix list, with a 50 % chance of appending a suffix — names are decorative and carry no mechanics. Names shall be unique within a universe: `generate_star_name()` rejects a draw already used this game (rejection sampling against a `used` set) and falls back to a numbered name ("Star N") once the ~108-combination pool is exhausted (large maps) | ✅ Done |
| U-11 | Each system's production rate shall be drawn uniformly from 1–5 (S-01), and neutral garrisons scale with it (S-02a) — so a high-production star is both the more valuable and the better defended target. | ✅ Done |
| U-13 | **[#62]** `_select_player_starts()` shall return a correctly typed `Array[int]` for **every** player count, including 1. The `player_count <= 1` branch built an untyped array via a ternary, which cannot be returned as `Array[int]`: the call failed at runtime and the caller got nothing, so a one-player game started with no owned system, its only player was marked eliminated on the first resolution, and the conquest check — which requires exactly ONE survivor — could never fire again. The session then resolved rounds forever. Only reachable at `player_count == 1`, which is why it went unnoticed. | ✅ Done |

---

## Star Systems

| ID   | Requirement                                                                      | Status |
|------|----------------------------------------------------------------------------------|--------|
| S-01 | Each star system shall have a randomly assigned production rate                  | ✅ Done |
| ~~S-02~~ | ~~Each neutral star system shall start with a random number of defending fighters~~  | ~~Done~~ |
| S-02a | Neutral systems start with random fighters scaled by production rate (rate×2 to rate×5) | ✅ Done |
| ~~S-03~~ | ~~Player starting systems shall have a guaranteed minimum distance between them~~ | ~~Done~~ |
| ~~S-03a~~ | ~~Player starting systems shall be placed to maximize distance between them (greedy selection)~~ | ~~Done~~ |
| S-03b | Player starting systems are chosen by **global max-min dispersion** — the set of systems maximising the minimum pairwise distance (brute-forced when `C(n, player_count) ≤ MAX_START_COMBINATIONS`, greedy fallback otherwise) — then the player→position assignment is **shuffled** (seeded). This gives fair start positions: with identical tactics, per-slot win rate spread dropped from ~28pp (greedy) to ~5pp (statistical noise). Supersedes the greedy S-03a, whose sequential pick biased late-picked slots into the contested middle. | ✅ Done |
| S-04 | All star systems except player starting systems shall be neutral at game start   | ✅ Done |
| ~~S-04a~~ | ~~Starting fighters are distributed from a fixed pool (`FIGHTERS_PER_PLAYER` × player count), inversely proportional to neutral neighbor count (compensation: fewer neighbors → more fighters, clamped to `MIN_START_FIGHTERS`–`MAX_START_FIGHTERS`)~~ | ~~Done~~ |
| S-04b | Starting fighters are distributed from a fixed pool (`FIGHTERS_PER_PLAYER` × player count), inversely proportional to neighbor production score (sum of neighbor production rates, including second-hop neighbors at half weight; weaker neighbors → more fighters, clamped to `MIN_START_FIGHTERS`–`MAX_START_FIGHTERS`) | ✅ Done |
| ~~S-05~~ | ~~Conquered star systems shall produce fighters each turn based on production rate~~ | ~~Done~~ |
| S-05a | Owned star systems shall produce ships based on production rate and selected production mode | ✅ Done |
| S-06 | Each star system shall display its fighter count to its owner                    | ✅ Done |
| S-07 | Star systems shall display "?" for fighter counts to non-owners (fog of war)     | ✅ Done |
| ~~S-08~~ | ~~Star systems shall only be visible if within range of an owned system~~    | ~~Done~~ |
| S-08a | Previously seen systems remain visible (grayed out) with last known info when out of range | ✅ Done |
| S-09 | Star system size shall indicate its production rate (larger = higher production) | ✅ Done |
| S-10 | Each star system shall display its name below the star                           | ✅ Done |

---

## Ships & Fleets

| ID   | Requirement                                                              | Status |
|------|--------------------------------------------------------------------------|--------|
| ~~F-01~~ | ~~There shall be only one ship type: Fighters~~                      | ~~Done~~ |
| F-01a | There shall be two ship types: Fighters and Bombers                     | ✅ Done |
| ~~F-02~~ | ~~Players shall be able to send groups of fighters from one system to another~~ | ~~Done~~ |
| ~~F-02a~~ | ~~Players shall be able to send mixed fleets containing both fighters and bombers~~ | ~~Done~~ |
| F-02b | Players shall be able to send fleets (fighters, bombers, or mixed) from one system to another | ✅ Done |
| F-03 | Fleet travel time shall depend on the distance between systems           | ✅ Done |
| F-03a | Mixed fleet speed shall be determined by the slowest ship type (`BOMBER_SPEED`) | ✅ Done |
| ~~F-04~~ | ~~Fleets in transit shall not be visible to any player~~             | ~~Done~~ |
| F-04a | Own fleets in transit shall be displayed as arrows on the map (interpolated position, color by remaining travel time) | ✅ Done |
| F-05 | Fleets in transit cannot be redirected until they arrive                 | ✅ Done |
| F-06 | Arriving fleets shall reinforce friendly systems or attack enemy/neutral | ✅ Done |
| F-07 | Fleets shall require a minimum of 1 turn travel time                 | ✅ Done |

---

## Ship Types

| ID   | Requirement                                                              | Status |
|------|--------------------------------------------------------------------------|--------|
| ST-01 | Fighters shall have standard speed (`FIGHTER_SPEED`)                    | ✅ Done |
| ST-02 | Fighters shall have standard attack power (`FIGHTER_ATTACK`)            | ✅ Done |
| ST-03 | Fighters shall have standard defense power (`FIGHTER_DEFENSE`)          | ✅ Done |
| ~~ST-04~~ | ~~Fighters shall be produced at `FIGHTER_PRODUCTION_RATE` per production point per turn~~ | ~~Done~~ |
| ~~ST-04a~~ | ~~Fighters are delivered every 1/`FIGHTER_PRODUCTION_RATE` turns (batch size: production_rate/`FIGHTER_PRODUCTION_RATE`)~~ | ~~Done~~ |
| ST-04b | Fighters are produced at `production_rate` per turn (immediate delivery) | ✅ Done |
| ST-05 | Bombers shall have reduced speed (`BOMBER_SPEED`)                       | ✅ Done |
| ST-06 | Bombers shall have increased attack power (`BOMBER_ATTACK`)             | ✅ Done |
| ST-07 | Bombers shall have reduced defense power (`BOMBER_DEFENSE`)             | ✅ Done |
| ~~ST-08~~ | ~~Bombers shall be produced at `BOMBER_PRODUCTION_RATE` per production point per turn~~ | ~~Done~~ |
| ~~ST-08a~~ | ~~Bombers are delivered every 1/`BOMBER_PRODUCTION_RATE` turns (batch size: production_rate, half overall rate)~~ | ~~Done~~ |
| ST-08b | Bombers are delivered in full batches (`production_rate`) every 2 turns | ✅ Done |
| ST-09 | Bombers participating in attacks shall cause production damage to the target system | ✅ Done |
| ST-10 | Production damage from bombers shall scale with attacker/defender ratio (max 3) | ✅ Done |
| ST-11 | Fighter morale decreases on long travel (>`FIGHTER_MORALE_THRESHOLD` turns), reducing attack power by `FIGHTER_MORALE_PENALTY` per turn (min `FIGHTER_MORALE_MIN`) | ✅ Done |
| ST-12 | Bomber morale is unaffected by travel distance | ✅ Done |

---

## Defense Batteries

| ID   | Requirement                                                              | Status |
|------|--------------------------------------------------------------------------|--------|
| DB-01 | Star systems may have up to `MAX_BATTERIES` defense batteries           | ✅ Done |
| DB-02 | Batteries shall attack before ship-to-ship combat begins                | ✅ Done |
| DB-03 | Batteries shall be fully effective against fighters (`BATTERY_VS_FIGHTER`) | ✅ Done |
| DB-04 | Batteries shall be less effective against bombers (`BATTERY_VS_BOMBER`) | ✅ Done |
| DB-05 | Batteries shall prioritize targeting fighters over bombers              | ✅ Done |
| DB-06 | Battery presence shall be visible to all players                        | ✅ Done |
| DB-07 | Battery count shall only be visible to the system owner                 | ✅ Done |
| ~~DB-08~~ | ~~Batteries require continuous maintenance to remain operational~~          | ~~Removed~~ |
| ~~DB-09~~ | ~~Maintaining batteries blocks all other production~~               | ~~Removed~~ |
| ~~DB-09a~~ | ~~Maintaining batteries reduces production by `MAINTENANCE_PRODUCTION_MULTIPLIER`~~ | ~~Removed~~ |
| ~~DB-09b~~ | ~~Maintaining batteries has no production cost (toggle only prevents decay)~~ | ~~Removed~~ |
| ~~DB-10~~ | ~~Batteries decay by `BATTERY_DECAY_PER_TURN` per turn when not building or maintaining~~ | ~~Removed~~ |
| ~~DB-11~~ | ~~Building one battery requires `BATTERY_BUILD_TURNS` turns~~       | ~~Done~~ |
| ~~DB-11a~~ | ~~Battery build time scales with target level (like production upgrade)~~ | ~~Done~~ |
| DB-11b | Battery build time scales with target level **and** with the system's production rate (see PR-08d) | ✅ Done |
| DB-12 | On conquest, batteries are reduced to 50% (rounded down) | ✅ Done |

---

## Production System

| ID   | Requirement                                                              | Status |
|------|--------------------------------------------------------------------------|--------|
| PR-01 | Each owned system shall have a selectable production mode               | ✅ Done |
| ~~PR-02~~ | ~~Production modes shall be: Fighters, Bombers, Upgrade, Build Battery, Maintain Batteries~~ | ~~Done~~ |
| ~~PR-02a~~ | ~~Production modes shall be: Fighters, Bombers, Upgrade, Build Battery~~ | ~~Done~~ |
| PR-02b | Production modes shall be: Fighters, Bombers, Upgrade, Build Battery, Shield Activate | ✅ Done |
| ~~PR-03~~ | ~~Fighter production mode shall produce fighters at full rate~~     | ~~Done~~ |
| ~~PR-03a~~ | ~~Fighter production uses batch delivery per ST-04a~~ | ~~Done~~ |
| PR-03b | Fighter production delivers `production_rate` fighters per turn | ✅ Done |
| ~~PR-04~~ | ~~Bomber production mode shall produce bombers at `BOMBER_PRODUCTION_RATE`~~ | ~~Done~~ |
| ~~PR-04a~~ | ~~Bomber production uses batch delivery per ST-08a~~ | ~~Done~~ |
| PR-04b | Bomber production delivers `production_rate` bombers every 2 turns (batch, half rate per FUT-07) | ✅ Done |
| PR-05 | Upgrade mode shall gradually increase production rate (slower at higher rates) | ✅ Done |
| PR-05a | Upgrade mode shall continue until production rate reaches at least 3 before auto-switching to Fighters | ✅ Done |
| PR-06 | Production rate shall have a maximum of `MAX_PRODUCTION_RATE`           | ✅ Done |
| PR-07 | Production rate shall have a minimum of `MIN_PRODUCTION_RATE`           | ✅ Done |
| ~~PR-08~~ | ~~Build Battery mode shall add one battery per turn (max 3)~~       | ~~Done~~ |
| ~~PR-08a~~ | ~~Build Battery mode shall add one battery every `BATTERY_BUILD_TURNS` turns (max `MAX_BATTERIES`)~~ | ~~Done~~ |
| ~~PR-08b~~ | ~~Battery build time scales with target level (1 turn for 1st, 2 for 2nd, etc.), max `MAX_BATTERIES`~~ | ~~Done~~ |
| PR-08d | Battery build progress per turn shall be `effective_rate / (BATTERY_BUILD_REFERENCE_RATE × (battery_count + 1))`, max `MAX_BATTERIES`. Build effort therefore scales with the system's output as well as the target level: a system at `BATTERY_BUILD_REFERENCE_RATE` keeps the former schedule (battery *k* in *k+1* turns), stronger systems build faster and weaker ones slower. This makes the **ship cost** of a battery constant across production rates — under the former fixed schedule a high-rate system forfeited proportionally more production for the same battery | ✅ Done |
| PR-08c | Battery build mode shall continue until at least 2 batteries are built before auto-switching to Fighters | ✅ Done |
| ~~PR-09~~ | ~~After building a battery, production mode shall switch to Maintain Batteries~~ | ~~Removed~~ |
| ~~PR-09a~~ | ~~After building a battery, maintenance toggle shall be enabled automatically~~ | ~~Removed~~ |
| ~~PR-13~~ | ~~Battery maintenance is an independent toggle, orthogonal to production mode~~ | ~~Removed~~ |
| PR-10 | Conquering an enemy system shall reduce its production rate by `CONQUEST_PRODUCTION_LOSS` | ✅ Done |
| PR-11 | Conquest penalty shall not apply to neutral systems (exception: rebel systems per RB-14) | ✅ Done |
| PR-12 | Production rate reductions shall respect `MIN_PRODUCTION_RATE`          | ✅ Done |
| PR-14 | On conquest, production mode shall reset to Fighters                    | ✅ Done |

---

## Combat

| ID   | Requirement                                                                  | Status |
|------|------------------------------------------------------------------------------|--------|
| C-01 | Defenders shall receive a combat bonus (`DEFENDER_BONUS` effectiveness)      | ✅ Done |
| C-02 | Combat outcome probability shall be based on attacking vs defending fighters | ✅ Done |
| C-03 | The winner of combat shall control the star system                           | ✅ Done |
| C-04 | Surviving fighters shall remain at the system after combat                   | ✅ Done |
| C-05 | Combat reports shall be shown to involved players, one at a time, with the relevant system highlighted | ✅ Done |
| ~~C-06~~ | ~~When multiple fleets arrive simultaneously, they attack in order of size (largest first)~~ | ~~Done~~ |
| C-06a | When multiple fleets arrive simultaneously, they attack in order of summed attack value (`fighters × FIGHTER_ATTACK + bombers × BOMBER_ATTACK`, largest first) | ✅ Done |
| C-07 | Reinforcements shall be processed before any combat occurs                   | ✅ Done |
| C-08 | If both sides are eliminated in combat, the system shall become neutral      | ✅ Done |
| C-09 | Combat shall apply attack/defense multipliers based on ship type            | ✅ Done |
| ~~C-10~~ | ~~Defense batteries shall engage attackers before ship-to-ship combat~~         | ~~Done~~ |
| C-10a | Defense batteries shall engage each enemy fleet (largest summed attack value first) in a pre-combat phase before attack order is determined. Each fleet receives full battery damage. Batteries do not fire again during individual ship-to-ship combat. | ✅ Done |
| C-11 | Combat shall target ships with lower defense first (bombers before fighters) | ✅ Done |
| C-12 | Combat reports shall show bomber participation and losses                    | ✅ Done |
| ~~C-13~~ | ~~Combat reports shall show battery kills~~                                      | ~~Done~~ |
| ~~C-13a~~ | ~~Combat reports shall show battery kills and battery status before/after combat~~ | ~~Done~~ |
| C-13b | Combat reports shall show battery kills by type (F/B) when kills > 0 | ✅ Done |
| C-14 | Combat reports shall show production damage from bomber attacks              | ✅ Done |
| C-15 | Combat reports shall indicate if conquest occurred and the associated penalty | ✅ Done |
| C-15a | Combat reports shall show fighter morale when below 100% | ✅ Done |
| C-16 | Combat shall apply fighter morale penalty to attacker's attack power based on fleet travel time | ✅ Done |
| ~~C-17~~ | ~~When multiple attackers engage the same system, each engagement shall produce a separate combat report (per-stage reports)~~ | ~~Done~~ |
| C-17a | When multiple attackers engage the same system, each engagement shall produce a separate combat report. All players involved in any prior stage receive subsequent stage reports (information continuity: original defender sees all stages, not just their own) | ✅ Done |
| C-18 | Attacker losses in combat reports shall be the total ship count (battery kills + combat losses combined) | ✅ Done |
| C-19 | Combat reports shall omit zero fighter/bomber counts (no "0 F" or "0 B") | ✅ Done |
| C-20 | Merged fleets exceeding `MAX_FLEET_SIZE` shall be split into waves. Each wave faces batteries independently and fights as a separate combat stage. Waves from the same owner reinforce if a prior wave already holds the system. | ✅ Done |
| C-20a | Waves shall be built from each attacker's per-fleet morale rather than one global average: the arriving fleets' individual morales are preserved (`merge_fleets_by_owner` → `morale_segments`) and packed HIGHEST-morale-first (`Combat.build_attack_waves`), so the leading (largest, first-fighting) waves are the freshest ships. Within each morale segment BOMBERS lead and fighters top the wave up to `MAX_FLEET_SIZE` — the bombers deliver the production/battery strike in the earliest wave they can fill, shielded by the fighters in that same wave (C-21), and trailing waves are pure fighters. Each wave's reported `fighter_morale` is the fighter-weighted average of the ships actually in it. Callers without per-fleet segments (raids) fall back to the flat ratio split. | ✅ Done |
| C-21 | During the battery pre-combat phase, surviving bombers in each attacking wave shall destroy batteries via precision strike: `floor(surviving_bombers / BOMBER_BATTERY_KILL_THRESHOLD)` batteries are removed per wave. Destroyed batteries are deducted immediately — subsequent waves in the same pre-combat phase see the reduced battery count. Battery destruction persists on the system regardless of the overall combat outcome (even if the attacker loses). Fighter escort sent with bombers is damaged first by battery fire (`BATTERY_VS_FIGHTER = 1.0`), shielding surviving bombers. | ✅ Done |
| C-22 | Combat reports shall show a "BOMBER STRIKE" section listing the number of batteries destroyed when `battery_losses > 0`. The `batteries_after` field in each combat stage shall reflect actual battery count after precision strike. | ✅ Done |
| C-23 | Battery saturation: during the battery pre-combat phase, battery damage decays against each successive attack wave in the same turn. Wave _i_ (0-indexed, largest summed-attack-value first) faces effectiveness `max(BATTERY_WAVE_MIN, (1 − BATTERY_WAVE_DECAY)^i)`, applied as a multiplier to `BATTERY_DAMAGE_PER_ROUND`. The effect resets every turn (scoped to a single `resolve_system_combat`). Single-fleet combat (one wave) and the direct `resolve_combat` path are unaffected (effectiveness defaults to 1.0). Rewards massed multi-wave assaults as a turtle-breaker without requiring bombers. | ✅ Done |
| C-24 | Combat-report suspense (SP, hotseat AND MP): while the player pages through their combat reports, each involved star shall keep rendering its PRE-combat snapshot (owner + garrison, `StarSystem.apply_display_snapshot`, display-only) and reveal its real post-combat state only when the player reaches that system's report, so the map does not spoil which battles were won before they are read. Pre-combat state is snapshotted inline in the combat loop (SP/hotseat) or from the client's current star state just before the post-combat server snapshot is applied (MP, `_on_network_state_updated`). All overrides are cleared when the last report is closed (and on new round / new game). Only the headless server is exempt (no display). | ✅ Done |

---

## Raid (FUT-42)

| ID   | Requirement                                                              | Status |
|------|--------------------------------------------------------------------------|--------|
| RD-01 | A fleet may be dispatched in **Raid** mode (`Fleet.is_raid`), chosen via a single "Raid" checkbox in the send dialog. Raid mode is available for any enemy/neutral target a normal attack could reach. | ✅ Done |
| RD-02 | A raid fights exactly `RAID_COMBAT_ROUNDS` ship-to-ship round(s) on arrival, then the surviving attackers retreat. A raid **never occupies or conquers** the target, even if it eliminates the entire garrison. | ✅ Done |
| RD-03 | Raid combat sequence: (1) shield-line attrition on the inbound path (as any fleet); (2) full battery pre-combat salvo incl. saturation (C-23); (3) bomber precision strike vs batteries (C-21); (4) `RAID_COMBAT_ROUNDS` ship round(s) with `DEFENDER_BONUS`; (5) bomber production damage (FUT-12 formula). Implemented in `Combat.resolve_raid()`. | ✅ Done |
| RD-04 | When raid and assault fleets arrive at the same system in the same turn, **raids resolve first** (against the original garrison), then assaults against the weakened garrison. Raids are resolved **per fleet individually** (each returns to its own source); no cross-fleet/owner merging. | ✅ Done |
| RD-05 | A raid reduces the target garrison by the combat losses; the system's **owner is unchanged** even if the garrison is eliminated (left with remaining/zero garrison). Production damage and destroyed batteries persist. | ✅ Done |
| RD-06 | Surviving marauders form a **normal return fleet** (`is_raid = false`) with `source_system_id` = raided system, `target_system_id` = original source. The source may be a **system or a station** (entity ID ≥ `STATION_ID_OFFSET`); its position is resolved via `_get_entity_world_pos` so raids launched from a station also return home (previously the return was gated by `source_id < systems.size()`, silently dropping station-launched survivors). It is subject to shield attrition like any fleet. If the source system was captured while the raid was out, the return fleet performs a normal (hostile) arrival — fleets are never redirected mid-flight. If the source was **destroyed** (e.g. a razed station → position resolves to ZERO), the survivors are lost. | ✅ Done |
| RD-07 | A raid produces a combat report for involved players showing damage dealt, losses taken, batteries destroyed, production damage, and surviving ships returning. **[#58]** It shall follow the same conventions as every other combat report: fully localized via `ui_strings.gd` (no hard-coded text), ship counts through `_format_fb()` so a zero component is omitted, BOTH forces named with their strength as they met (defending garrison and incoming raid force) and not only their losses, the remaining garrison as the outcome (a raid never changes ownership), an accompanying carrier named, and the star it concerns highlighted on the map — which follows from sharing the panel/anchor tail of `_show_combat_report()` instead of keeping a private copy. When no ship survives, the outcome shall state the raiding fleet was wiped out rather than print a zero survivor count; when survivors exist but the source base is gone (no return fleet spawns), it shall say they are stranded rather than claim a return. | ✅ Done |
| RD-08 | Only the **Bomber** tactic (selectable-only, not in the default auto-rotation) uses raids — a test integration (`_add_bomber_raids`, ≤2/turn at battery-rich/high-production targets). Sim shows it works (302 raids / 160 games, batteries sniped + production damage) but does not improve the AI and slightly raises FFA timeouts. Other tactics never raid; the default rotation is unaffected. | ✅ Done |
| RD-09 | `Fleet.is_raid` is serialized as an optional key in `to_dict`/`from_dict` (absent ⇒ false), consistent with `is_patrol`/`is_intercept`. The field is additive and backward-compatible — no `SAVE_VERSION` bump required (old saves load with `is_raid=false`; new saves degrade gracefully in older builds). | ✅ Done |

---

## Carrier / Träger (FUT-38)

| ID   | Requirement                                                              | Status |
|------|--------------------------------------------------------------------------|--------|
| CR-01 | A **Carrier** (`ShipTypes.Type.CARRIER`) is a mobile capital transport. Each carrier lifts up to `CARRIER_CAPACITY` cargo (bombers + carried fighters); a fleet may hold several carriers and its cargo must fit `carrier_count × CARRIER_CAPACITY`. Escort fighters fly alongside and do **not** count against capacity. Carriers are built **at a station** (not a star). | ✅ Done |
| CR-02 | A fleet led by a carrier travels at `FIGHTER_SPEED` even with bombers aboard (the carrier ferries them). | ✅ Done |
| CR-03 | Cargo (carried bombers + carried fighters) arrives at **full fighter morale** (1.0) regardless of travel distance. Escort fighters in the same fleet keep the **normal travel-morale penalty**. A carrier fleet's `fighter_count` splits into `escort_fighter_count` (escort) and the remainder (carried). | ✅ Done |
| CR-04 | A carrier **never fights** — not in intercept combat, not in destination combat. | ✅ Done |
| CR-05 | When a carrier fleet is intercepted, only the **escort fighters** fight the interceptor (with their morale penalty, applied as the defender-power multiplier). If the escort loses (or is absent), the **carrier and all cargo** (carried fighters + bombers) are destroyed; surviving escort fighters continue to the target as a normal fleet. If the escort wins, the carrier fleet continues with its escort reduced to survivors. | ✅ Done |
| CR-06 | At the destination the carrier does not fight; its cargo assaults / raids / reinforces normally using a blended fighter morale (carried 1.0 + escort penalty, ship-weighted). The carrier **survives iff the fleet wins** (or the destination is friendly) — it then garrisons there and is re-usable. If the fleet loses, the carrier is destroyed. No forced return. | ✅ Done |
| CR-10 | Carriers can be **freely moved after being built**: a carrier is a third garrison unit (`carrier_count` on systems/stations) that travels in fleets and parks in garrisons between moves, not bound to its build station. | ✅ Done |
| CR-07 | Send/launch UI for carrier fleets (from a station): a carrier toggle plus a cargo-vs-escort split for fighters. | ✅ Done |
| CR-08 | Carriers are a **human-only** tool by design. The AI does not build or send carriers: the carrier is balanced by intercept (CR-05), but AI intercept is deliberately disabled (`ai_controller.gd`: `intercept_orders = []`, "no evidence of effectiveness"), so AI carriers would be an uncountered deep-strike weapon in AI-vs-AI play. Asymmetry is intentional (a human-exclusive tactical option). Revisiting would require, in order: (1) working AI intercept, (2) modest AI carrier decision logic, (3) simulation validation. See `FUT-38-TRANSPORTER-PLANUNG.md` §KI and the FUT-40 AI tool-use track. | ✅ Done (human-only by design) |
| CR-09 | `Fleet.carrier_count` / `escort_fighter_count` are serialized as optional keys (additive, backward-compatible; no `SAVE_VERSION` bump). Carrier/escort threaded through the MP `send_fleet` order chain (backend → client → server validate + apply); `build_station_carrier` order added. Station sources/targets are now fully supported server-side (see MP-47), so carriers can be launched from a station over MP. | ✅ Done |
| CR-11 | **Parked** carriers on a system are destroyed when the system is lost to an enemy — conquest, **rebellion** (rebel win), or a marauder seizure — since they are defenceless once the system falls (consistent with CR-06 for carrier fleets). Combat reports surface carrier losses: the standard and rebellion combat reports show `Carriers lost: N` (`cr_carriers_lost`) when carriers are destroyed in the engagement (defender's parked carriers wiped + any attacker's carriers that did not end up holding). Intercept keeps its own `cr_carrier_destroyed` line (CR-05). | ✅ Done |
| CR-12 | A carrier's large hull adds `CARRIER_SIGNATURE_WEIGHT` to a fleet's **sensor signature** (independent of cargo), so carrier fleets — even empty/returning ones — are scouted from further and show as a larger radar blip, reinforcing the intercept counter (CR-05/CR-08). FoW-consistent: the enemy sees a bigger blip (its `_fleet_size_hint`), not the composition, so a carrier is not explicitly revealed. **Deliberate asymmetry:** unlike a carrier, an empty operative **station** emits no fixed structural signature (it is stealthy until armed — its signature is `garrison × STATION_SIGNATURE_PER_SHIP`). Justified thematically: a carrier is a mobile capital ship (engines/emissions, cannot hide); a station is a concealed passive outpost. Signature model overall: everything emits per its ships/weapons, plus a fixed hull term only for mobile capital ships (carriers); stars are always-visible map substrate. | ✅ Done |
| CR-13 | A carrier may be **parked at a free-space waypoint** as a forward staging base ("Park Carrier"): it flies there and holds station indefinitely, re-taskable (re-park / send the whole carrier to a system / launch its cargo fighters as a strike). It can be **reloaded** with fighters from a system (loaded as cargo, capped at `carrier_count × CARRIER_CAPACITY`; fighters that do not fit, or that arrive after the carrier moved/died, are **lost** — as with a station gone on arrival). A parked carrier holds **no escort**; when intercepted its cargo fighters **scramble to defend** at `CARRIER_SCRAMBLE_DEFENSE` with **no defender bonus** (bomber cargo does not defend) — a soft, killable free-space position, detected early via its large signature (CR-12). If the defence holds it keeps holding with reduced cargo; otherwise total loss (carrier + all cargo). Launched fighters travel from the forward point (short hop → near-full travel morale). Human-only (CR-08). Fully multiplayer-capable (MP-76). | ✅ Done |

---

## Rebellion

| ID   | Requirement                                                              | Status |
|------|--------------------------------------------------------------------------|--------|
| ~~RB-01~~ | ~~Systems of dominant players may rebel (dominance = owns > avg × `REBELLION_DOMINANCE_FACTOR`)~~ | ~~Done~~ |
| RB-01a | Systems of dominant players may rebel (dominance = power score > avg power × `REBELLION_DOMINANCE_FACTOR`). Power score = weighted sum of system count, combat power (fighter equivalents), and total production rate | ✅ Done |
| ~~RB-02~~ | ~~Rebellion chance per system = (own_systems - average) × `REBELLION_CHANCE_PER_EXCESS`~~ | ~~Done~~ |
| RB-02a | Rebellion chance per system = (power_ratio - `REBELLION_DOMINANCE_FACTOR`) × `REBELLION_CHANCE_PER_DOMINANCE` × size_factor × (1 − battery_reduction), where power_ratio = player power / avg power and size_factor = system production_rate / avg production_rate of that player's systems (larger systems rebel more easily) | ✅ Done |
| RB-03 | Rebels spawn `production_rate` × `REBELLION_STRENGTH_FACTOR` neutral fighters | ✅ Done |
| RB-04 | Rebels attack garrison using standard combat (garrison gets `DEFENDER_BONUS`) | ✅ Done |
| RB-05 | Home systems are immune to rebellion | ✅ Done |
| RB-06 | Batteries reduce rebellion chance proportionally (1/MAX per level), only max batteries = immune | ✅ Done |
| RB-07 | Rebel-won systems become neutral (`is_rebel = true`, `rebel_production_decay = 0`) and start producing fighters each turn | ✅ Done |
| RB-08 | Rebellion reports shown to system owner with dedicated format | ✅ Done |
| RB-09 | Rebellions are processed after production, before fleet arrival | ✅ Done |
| RB-10 | A player's last remaining system is immune to rebellion | ✅ Done |
| RB-11 | After a rebellion, the affected player's FoW memory is updated with the known garrison strength (remaining fighters/bombers shown in parentheses) | ✅ Done |
| RB-12 | Rebel systems (`is_rebel = true`) produce fighters each turn: `max(MIN_PRODUCTION_RATE, production_rate - rebel_production_decay)`. `rebel_production_decay` increases by `REBELLION_PRODUCTION_DECAY` per turn while rebel | ✅ Done |
| RB-13 | Normal neutral systems (`is_rebel = false`, never owned) do not produce ships | ✅ Done |
| RB-14 | Reconquering a rebel system applies an additional -1 production penalty on top of the standard `CONQUEST_PRODUCTION_LOSS` (total = -2). Rebel state and `rebel_production_decay` reset to 0 on reconquest | ✅ Done |
| RB-15 | When a rebellion triggers, a fraction of garrison fighters defect to the rebel side: `floor(garrison_fighters × clamp((power_ratio - REBELLION_DOMINANCE_FACTOR) × REBELLION_DEFECTION_FACTOR, 0, REBELLION_DEFECTION_MAX))`. Bombers remain loyal (do not defect) | ✅ Done |
| RB-16 | Rebellion combat uses no defender bonus (defender_bonus = 1.0 instead of DEFENDER_BONUS). Rebels are the locals — the garrison has no home-field advantage | ✅ Done |
| RB-17 | Rebel systems shall be identified in the status bar and hover info. Status bar shows: `"<name> - Rebel (+<eff_rate>/turn, -<decay>/turn)"`. Hover additionally shows the reconquest cost: `"(reconquer costs -2 prod)"`. Normal neutral systems show no production rate (they do not produce) | ✅ Done |
| RB-18 | The top status bar shall display the current player's dominance ratio (player power / avg active player power × 100 %). Default colour when below 100 %; orange when ≥ 100 %; red when ≥ `REBELLION_DOMINANCE_FACTOR` (rebellion risk). Shows "–" when only one active player remains | ✅ Done |
| RB-19 | Rebel systems are visually distinct from neutral (never-owned) systems: rebel stars render in orange (`REBEL_COLOR = Color(1.0, 0.5, 0.1)`), neutral stars in gray (`NEUTRAL_COLOR`). `REBELLION_PRODUCTION_DECAY = 1` (reduced from 2) to slow production collapse and give players time to recapture | ✅ Done |
| RB-20 | After a revolt is put down — the garrison repels it, or the rebel system is reconquered — that system is immune to rebellion for `REBELLION_PROTECTION_TURNS` turns (`rebellion_protected_until_turn = current_turn + REBELLION_PROTECTION_TURNS`), so the same star cannot revolt repeatedly. A disciplined dominant player can thus ride out the rebellion wave and win by dominance; a system conquered by a new owner does not inherit the previous owner's protection (reset to -1) | ✅ Done |
| RB-21  | ~~Mutual annihilation in a revolt is a draw, and the star becomes neutral instead of rebel~~ — superseded by **RB-22**, which keeps the star with its owner altogether. The half that stands: a drawn revolt must never turn the star REBEL (decaying rebel production plus the RB-14 reconquest penalty, for a revolt nobody won). | ↪ RB-22 |
| RB-22  | **Mutual annihilation leaves the target with its DEFENDER, empty — one rule for battles and revolts alike.** `resolve_combat` returns the defender id for a draw, which makes every case fall out correctly: a player defender keeps the emptied star, a NEUTRAL defender is `-1` so an unowned star stays unowned, and a revolt returns the garrison owner, i.e. the revolt counts as put down (RB-20 protection window included). Rationale is **consistency, not balance**: nowhere else in this game does ownership depend on having ships — a star stripped of its garrison stays yours and keeps producing — and only this branch let ownership evaporate because the ships were gone, which also handed the attacker's next wave a free star with no conquest penalty (PR-11). Measured before deciding: mutual annihilation is **0.07 % of all battles** and **~0.2 % of revolts** (96 games, 13 945 turns, 38 984 battles), i.e. ~0.3 occurrences per game — far below the ±6 pp of noise a slot-rotated A/B carries, so no simulation could have decided this and none was run. The control run over the same 96 seeds confirms it: the win distribution is **identical** (25/33/8/27). The outcome line says what happened rather than announcing a winner with nothing left: `cr_battle_draw_holds` (defender keeps it), `cr_battle_draw_neutral` (unowned star), `cr_rebellion_draw` (revolt put down, garrison lost), all via the pure `_build_battle_outcome_text()` / `_build_rebellion_outcome_text()`. The draw wording requires that BOTH sides brought ships: an attacker wiped out by batteries over an empty neutral star is not a mutual annihilation. | ✅ Done |

---

## Shield Lines (FUT-19)

| ID    | Requirement                                                              | Status |
|-------|--------------------------------------------------------------------------|--------|
| SL-01 | Two owned entities (systems or stations) with `SHIELD_MIN_BATTERIES` batteries each, within `MAX_SYSTEM_DISTANCE`, may form a shield line | ✅ Done |
| SL-02 | Shield lines require manual activation via `SHIELD_ACTIVATE` production mode (systems) or shield button (stations) on both endpoints simultaneously | ✅ Done |
| SL-03 | During activation (`SHIELD_ACTIVATE_TIME` turns), both systems produce no ships, batteries, or upgrades | ✅ Done |
| SL-04 | After activation completes, both systems return to Fighters production mode automatically | ✅ Done |
| SL-05 | Each system may participate in at most `MAX_SHIELD_LINES_PER_SYSTEM` shield lines (active + activating) | ✅ Done |
| SL-06 | Each player may have at most `MAX_SHIELD_STRUCTURES` independent shield structures (connected components of shield lines). Adding a line that connects or extends existing structures is always allowed | ✅ Done |
| SL-07 | Shield lines cannot be manually deactivated; they are permanent once activated | ✅ Done |
| SL-08 | A shield line breaks automatically when: (a) either endpoint system changes owner (conquest), (b) either endpoint's battery count falls below `SHIELD_MIN_BATTERIES` (conquest damage, rebellion) | ✅ Done |
| SL-09 | Shield break checks occur after combat resolution and after rebellion processing | ✅ Done |
| SL-10 | When a shield activation is cancelled (due to SL-08 conditions), both systems revert to Fighters production mode | ✅ Done |
| SL-11 | Only enemy shield lines affect fleet movement; own and neutral fleets pass through own shields unhindered | ✅ Done |
| SL-12 | A fleet's path (line segment from source to target system) is tested for intersection against all enemy shield lines using 2D line-segment intersection (endpoint-exclusive with epsilon = 0.01). For intercept fleets the path is source system → intercept point; for inbound patrol fleets the path is waypoint → home system | ✅ Done |
| SL-13 | Shield density = `1.0 - (distance - MIN_SYSTEM_DISTANCE) / (MAX_SYSTEM_DISTANCE - MIN_SYSTEM_DISTANCE)`, clamped to [0.0, 1.0]. Short-distance shields are stronger | ✅ Done |
| SL-14 | Blockade: fighters are blocked when `min(bat_a, bat_b) × density >= SHIELD_BLOCKADE_THRESHOLD`. Bombers are blocked at double threshold (`SHIELD_BLOCKADE_THRESHOLD / SHIELD_BOMBER_RESISTANCE`) | ✅ Done |
| SL-15 | Attrition (non-blocked ships): fighter losses = `(bat_a + bat_b) × density × SHIELD_DAMAGE_FACTOR × fighter_count`. Bomber losses use additional `× SHIELD_BOMBER_RESISTANCE` factor | ✅ Done |
| SL-16 | Multiple shield line crossings on a single path are cumulative; each crossing is calculated independently with the fleet's remaining ship count | ✅ Done |
| ~~SL-17~~ | ~~Fleets reduced to 0 ships by shield attrition on arrival are dropped silently (no combat)~~ | ~~Done~~ |
| SL-17a | **[#61]** Shield attrition shall produce a combat report for the fleet's owner (`is_shield_loss`) whenever it costs ships — not only when the fleet dies. Silence was the old behaviour and it was a genuine gap: a fleet could be annihilated by a shield line and the player was never told, only ever noticing that it failed to arrive. One report per fleet per leg even when several lines are crossed (SL-16), naming the shield's owner(s), the ships lost, and either that the fleet was destroyed or what got through and where it is still headed. A carrier riding along is named too — every caller drops the fleet once fighters and bombers are gone, so the carrier dies with it. The report position is carried as scalar `report_pos_x`/`report_pos_y`, since a `Vector2` does not survive the multiplayer JSON hop. These losses count in the FUT-48 balance as pure losses. | ✅ Done |
| SL-17b | **[#61]** The report shall be **symmetric**: the shield line's owner receives their own copy (`is_shield_crossing`) naming who crossed and what it cost them, and it counts as **kills** in their balance. Where two players' lines are crossed on one leg, losses are tallied **per line owner** — crediting each with the full total would count the same kills twice. The owner's copy deliberately omits the crosser's DESTINATION: a line detects a crossing, not a flight plan, and passing on the target would turn every shield into a forward-looking spy network. Both sides are told even when the crossing cost **nothing** — "they came through untouched" tells the crosser the line is weak and tells its owner the same, which is actionable in a way silence never was. | ✅ Done |
| SL-18 | The send fleet dialog shall show a shield crossing preview: expected losses (e.g., "-3 F, -1 B") or "BLOCKED" when the fleet path crosses enemy shield lines | ✅ Done |
| SL-19 | The send fleet dialog shall prevent sending when the entire fleet would be blocked (fighters blocked AND bombers blocked or absent) | ✅ Done |
| SL-20 | Send Max and Send All buttons shall also check for full blockade before committing | ✅ Done |
| ~~SL-21~~ | ~~Active shield lines are drawn as colored lines (owner's player color) between the two endpoint systems, shortened to star radius. Line width (1.5–4.0 px) and alpha (0.3–0.8) scale with shield density~~ | ~~Done~~ |
| SL-21a | Active shield lines are drawn as colored lines (owner's player color) between the two endpoint systems, shortened to star radius. Line width (2.0–4.5 px) and alpha (0.4–0.9) scale with shield density | ✅ Done |
| ~~SL-22~~ | ~~Activating shield lines are drawn dimmer (40% alpha) and thinner (50% width) than active lines~~ | ~~Done~~ |
| SL-22a | Activating shield lines are drawn dimmer (60% alpha) and thinner (70% width) than active lines | ✅ Done |
| ~~SL-23~~ | ~~Shield lines are visible when at least one endpoint is visible to the current player~~ | ~~Done~~ |
| SL-23a | Own shield lines are visible when at least one endpoint is visible. Enemy shield lines require both endpoints visible. Remembered (FoW memory) lines show when at least one endpoint is visible | ✅ Done |
| SL-24 | Previously seen shield lines are remembered in fog-of-war memory and drawn in gray (0.5, 0.5, 0.5, 0.3) when not currently visible | ✅ Done |
| SL-25 | Shield line memory is updated each turn: visible lines are merged in, lines with both endpoints fully visible but no longer active are removed | ✅ Done |
| SL-26 | Shield lines are drawn after the visibility overlay and before the fleet arrow | ✅ Done |
| SL-27 | Closed rings (cycles) of shield lines grant a production bonus to enclosed systems. A connected component is a ring iff `edges == nodes` (with max degree 2 per node) and `nodes >= 3` | ✅ Done |
| SL-28 | Systems on the ring itself receive `SHIELD_RING_BONUS_RING` production bonus. Systems fully inside the ring polygon receive `SHIELD_RING_BONUS_INNER` bonus. Only systems owned by the ring's owner receive the bonus | ✅ Done |
| SL-29 | Ring polygon containment is determined by ray-casting point-in-polygon test against the ordered polygon of ring system positions | ✅ Done |
| SL-30 | When a system is covered by multiple overlapping rings, the highest applicable bonus is used (not additive) | ✅ Done |
| SL-31 | Ring bonuses apply to Fighter and Bomber production only (effective rate = `production_rate × (1.0 + bonus)`, minimum `production_rate`). Upgrade and Battery Build are unaffected | ✅ Done |
| SL-32 | Ring bonuses are recalculated each turn before production | ✅ Done |
| SL-33 | Shield activation progress is processed at the start of end-of-round (before production) | ✅ Done |
| SL-34 | The "Activate Shield" button in the action panel shows current shield line count for the selected system (e.g., "Activate Shield (1/2)") | ✅ Done |
| SL-35 | The "Activate Shield" button is disabled when: batteries < `SHIELD_MIN_BATTERIES`, system already has `MAX_SHIELD_LINES_PER_SYSTEM` lines, or system is already in `SHIELD_ACTIVATE` mode | ✅ Done |
| SL-36 | Clicking "Activate Shield" enters partner selection mode. Clicking another owned system or station with valid conditions starts the activation. ESC cancels selection mode | ✅ Done |
| SL-36a | Shield activation supports mixed endpoints: system↔system, system↔station, station↔system, station↔station | ✅ Done |
| SL-37 | Partner validation checks: same owner, both have `SHIELD_MIN_BATTERIES` batteries, within `MAX_SYSTEM_DISTANCE`, neither at max lines, no duplicate line, neither already activating, structure limit not exceeded. Applies to both systems and stations | ✅ Done |
| SL-38 | AI Fortress tactic shall activate shield lines on frontier systems with `SHIELD_MIN_BATTERIES`+ batteries, pairing with nearby qualifying systems. Shield activation is returned as `{"shield_partner": target_id}` in production changes | ✅ Done |
| SL-39 | All AI tactics shall penalize targets behind enemy shield lines when selecting attack targets. Path cost increases by `density × 3.0` per crossing; targets with cost > 2.0 are skipped by Fortress | ✅ Done |
| SL-40 | Shield data (`shield_lines`, `shield_activations`) is cleared on game start | ✅ Done |
| SL-41 | Shield selection mode is cleared on player transition and on ESC | ✅ Done |
| SL-42 | Shield line battery support: when a system is attacked, connected shield line neighbors contribute their batteries × `shield_density × SHIELD_BATTERY_SUPPORT_FACTOR` to the defender's pre-combat battery fire. Only neighbors owned by the same player contribute | ✅ Done |

---

## Space Stations (FUT-20)

| ID    | Requirement                                                              | Status |
|-------|--------------------------------------------------------------------------|--------|
| SS-01 | Players may place station build sites within `MAX_SYSTEM_DISTANCE` of any owned system or own operative station (chain building). Max `MAX_STATIONS_PER_PLAYER` stations per player (including under construction) | ✅ Done |
| SS-02 | Station build sites must maintain `MIN_SYSTEM_DISTANCE` distance from all systems and other stations, and stay within map bounds (`MIN_SYSTEM_DISTANCE / 2` edge margin, i.e. 60px) | ✅ Done |
| SS-03 | Stations are built by delivering ships as material. Ships are converted to FÄ (Fighter-Equivalents): 1 fighter = 1 FÄ, 1 bomber = 2 FÄ | ✅ Done |
| SS-04 | Station construction requires `STATION_BUILD_COST` total FÄ, consuming `STATION_BUILD_PER_ROUND` FÄ per round. Construction completes after `STATION_BUILD_ROUNDS` rounds at full supply | ✅ Done |
| SS-05 | Material delivered to a station under construction is added to its material pool. Excess material beyond the per-round requirement is banked for future rounds | ✅ Done |
| SS-06 | Once operative, stations may build up to `STATION_MAX_BATTERIES` batteries by delivering material (`STATION_BATTERY_PER_ROUND` FÄ/round). Battery build time scales with level (1 turn for 1st, 2 for 2nd) | ✅ Done |
| SS-07 | Fleets sent to operative stations in idle state join the garrison as fighters/bombers | ✅ Done |
| SS-08 | Fleets sent to operative stations building batteries are converted to battery material (FÄ) | ✅ Done |
| ~~SS-09~~ | ~~Stations are invisible to enemy players by default. A station becomes visible when: (a) owned by the player, (b) discovered via passive/fleet scan, or (c) has garrison ships (weapon signatures visible to all)~~ | ~~Done~~ |
| SS-09a | Stations are invisible to enemy players by default. A station becomes visible when: (a) owned by the player, (b) discovered via passive/fleet scan, or (c) garrison weapon signature exceeds enemy scan range. Weapon signature range = `garrison_size × STATION_SIGNATURE_PER_SHIP` pixels. Enemy stars/stations within this range detect the station. Discovery is permanent | ✅ Done |
| ~~SS-10~~ | ~~Passive scan: owned systems and operative stations detect enemy stations within `MAX_SYSTEM_DISTANCE`. Discovery is permanent (`discovered_by` list)~~ | ~~Done~~ |
| ~~SS-10a~~ | ~~Passive scan: owned systems detect enemy stations within `STATION_PASSIVE_SCAN_RANGE` (200px). Owned operative stations detect within `MAX_SYSTEM_DISTANCE` (250px). Discovery is permanent (`discovered_by` list)~~ | ~~Done~~ |
| SS-10b | Passive scan: owned systems scan for enemy stations within `STATION_PASSIVE_SCAN_RANGE` (200px). Owned operative stations scan within `MAX_SYSTEM_DISTANCE` (250px). A station is detected if `distance <= scan_range` (empty/battery-only stations) OR `distance <= scan_range + signature_range` (garrisoned stations). Under-construction stations with `build_progress >= 1` emit a base signature of `STATION_BUILD_SIGNATURE` pixels. Discovery is permanent (`discovered_by` list) | ✅ Done |
| SS-11 | Fleet scan: fleets with more than `STATION_FLEET_SCAN_THRESHOLD` ships scan for stations along their path. Scan range = `min(STATION_FLEET_SCAN_MAX, max(0, (fleet_size - STATION_FLEET_SCAN_THRESHOLD) × STATION_FLEET_SCAN_PER_SHIP))` pixels from the flight path (point-to-segment distance). Discovery is permanent | ✅ Done |
| SS-12 | Enemy fleets arriving at a station trigger combat. Batteries fire first (same pre-combat as systems). Station garrison defends with standard defender bonus | ✅ Done |
| ~~SS-13~~ | ~~Stations are destroyed on conquest (not captured). Attacking survivors retain their ships but the station is removed from the map~~ | ~~Done~~ |
| SS-13a | Stations are destroyed on conquest (not captured). Attacking survivors are also destroyed (no return destination). The combat report shows surviving attackers followed by a loss report stating all survivors were lost with the station | ✅ Done |
| ~~SS-14~~ | ~~Station combat produces combat reports for involved players, showing "Station" as the system name and "(Station destroyed)" on conquest~~ | ~~Done~~ |
| SS-14a | Station combat produces combat reports for involved players, showing the station's name (e.g., "S-1") as the system name and "(Station destroyed)" on conquest | ✅ Done |
| SS-15 | Friendly reinforcements arriving at a station in the same turn are processed before enemy combat: material delivery for under construction / battery building, garrison for idle stations | ✅ Done |
| SS-16 | Stations are drawn as diamond shapes (player color) on the map. Under construction: 50% opacity with progress arc. Operative: full opacity. Out-of-scan: gray. Selected stations show pulsing cyan halo (same style as star selection) | ✅ Done |
| ~~SS-17~~ | ~~Own stations show fighter/bomber count above and battery count below. Enemy stations with garrison show "?"~~ | ~~Done~~ |
| ~~SS-17a~~ | ~~Own stations show fighter/bomber count and battery indicator merged above (e.g., "10 [2]", matching star label style with font size 20). Enemy stations in scan show "?" with battery count. Discovered enemy stations out of scan show "? [?]" in gray~~ | ~~Done~~ |
| SS-17b | Own stations show fighter/bomber count and battery indicator merged above (e.g., "10 [2]", matching star label style with font size 20). Enemy stations in scan show "?" with battery count. Enemy stations detected only via weapon signature (outside scan range but within scan + signature range) show "?" without battery info. Discovered enemy stations out of all ranges show "? [?]" in gray | ✅ Done |
| ~~SS-18~~ | ~~Station placement mode is activated via "Build Station" button in the top bar. The button shows current/max count. Valid placement zones are shown as circles around owned entities~~ | ~~Done~~ |
| ~~SS-18a~~ | ~~Station placement mode is toggled via "Build Station" button (press again to cancel). Stations can be placed anywhere in the FoW visible area (no green circles). Enemy scan radii are shown as light red circles (stars: 200px, stations: 250px), clipped to FoW~~ | ~~Done~~ |
| SS-18b | Station placement mode is toggled via "Build Station" button (press again to cancel). Stations can be placed anywhere in the FoW visible area (no green circles). Enemy scan radii are shown as light red circles (stars: `STATION_PASSIVE_SCAN_RANGE`, stations: `MAX_SYSTEM_DISTANCE`), clipped to FoW. Additionally, `STATION_BUILD_SIGNATURE` is added to scan radii to show the detection range for stations under construction | ✅ Done |
| SS-19 | Clicking a station selects it (showing info in bottom bar). Double-clicking an own operative station opens the station action panel with Build Battery and Close buttons | ✅ Done |
| SS-20 | When a source (system or station) is selected and the user clicks a station, the send fleet dialog opens with the station as target | ✅ Done |
| SS-21 | When a station is selected as source (has garrison), clicking a system or another station opens the send fleet dialog from that station | ✅ Done |
| SS-22 | Double-clicking a station that is the current send target triggers Send Max (same as double-clicking a system target) | ✅ Done |
| SS-23 | Station data is cleared on game start. Station placement mode and selection state are cleared on player transition and ESC | ✅ Done |
| SS-24 | Player elimination check includes stations: a player with stations but no systems or fleets is not eliminated | ✅ Done |
| SS-25 | Victory check includes stations: a player with only stations is still alive | ✅ Done |
| ~~SS-26~~ | ~~Operative stations extend the player's visibility range (passive scan from station position, visibility texture includes station positions)~~ | ~~Done~~ |
| SS-26a | Operative stations extend the player's full visibility range. Under-construction stations with build progress >= `STATION_PARTIAL_SCAN_MIN_PROGRESS` provide partial scanning at `STATION_PARTIAL_SCAN_MULTIPLIER` (50%) of full range | ✅ Done |
| SS-27 | Destroying a station removes any shield lines or activations connected to its entity ID | ✅ Done |
| SS-28 | Station Area2D click detection uses station ID (not array index) to remain valid after station destruction | ✅ Done |
| SS-29 | Station fleet arrivals are processed in reverse index order to safely handle station destruction during combat | ✅ Done |
| SS-30 | AI tactics (Fortress, Economy, Balanced) may build stations to extend territory. AI sends material to own under-construction stations and attacks visible enemy stations | ✅ Done |
| SS-31 | AI Fortress tactic builds station batteries on operative stations | ✅ Done |
| SS-32 | Send fleet dialog position works for all source/target combinations: system→system, system→station, station→system, station→station | ✅ Done |
| SS-33 | Fleet arrows use correct radii for station source/target (diamond radius instead of star radius) | ✅ Done |
| SS-34 | Stations shall have auto-generated names ("S-1", "S-2", etc.) displayed below the diamond shape. Station name is shown in info text, panel title, and combat reports | ✅ Done |
| SS-35 | When building a battery on a station, existing garrison fighters/bombers are immediately consumed as battery material (converted to FÄ) before waiting for incoming supply | ✅ Done |
| SS-36 | The "Activate Shield" button on station panels shall be enabled when: station is operative, has `SHIELD_MIN_BATTERIES`+ batteries, has fewer than `MAX_SHIELD_LINES_PER_SYSTEM` shield lines, and is not currently activating a shield | ✅ Done |
| SS-37 | Shield activation from/to stations supports all endpoint combinations: system↔station, station↔system, station↔station. Station shield activations use `shield_activating` flag instead of production mode | ✅ Done |
| SS-38 | When a station is destroyed in combat, the combat report shall include a "SURVIVORS LOST" section after the outcome, showing how many surviving attackers were destroyed with the station (e.g., "5 F / 2 B lost with station") | ✅ Done |
| SS-39 | Fleets arriving at a destroyed station shall generate a loss report for the fleet owner, showing the station name, fleet composition, and stating all ships were lost (target destroyed). Report uses the same combat report UI | ✅ Done |
| SS-40 | Own station info text shall show the current weapon signature range when garrison > 0 (e.g., "Signature: 50px") to inform the player of detection risk | ✅ Done |
| SS-41 | Station placement mode shall show the build signature range (`STATION_BUILD_SIGNATURE`) as expanded enemy scan radii (red overlay includes build signature added to all enemy scan ranges), indicating the combined detection zone for stations under construction | ✅ Done |

---

## Players & Turns

| ID   | Requirement                                                           | Status |
|------|-----------------------------------------------------------------------|--------|
| ~~P-01~~ | ~~The game shall support 2 to 4 human players~~                   | ~~Done~~ |
| P-01a | The game shall support 2-4 players, any combination of human and AI | ✅ Done |
| ~~P-02~~ | ~~There shall be no computer-controlled players~~                 | ~~Done~~ |
| P-03 | The game shall be turn-based with each player taking turns sequentially | ✅ Done |
| P-04 | A transition screen shall show whose turn it is                       | ✅ Done |
| P-04a | SP turn order is humans-first (`_compute_round_order`), and every AI player's decisions are prefetched at round start (`_prefetch_llm_round`) so LLM inference runs IN PARALLEL with the human turn(s). During an AI turn the transition screen shall name the acting AI ("«name» (AI) is deciding…") — consistently in single-player AND hotseat-with-AI (not a bare "please wait", and not a blank map). The wait/transition screen must be forced to actually repaint before the following synchronous work (LLM prefetch state-build, fog refresh) blocks the main thread, so stale "please wait" pixels never linger after the AIs have finished (`_on_continue_pressed` two-frame yield; `_run_llm_prefetch` yields a frame before its heavy build). | ✅ Done |
| P-05 | Each player shall have a unique color                                 | ✅ Done |

---

## Victory Conditions

| ID   | Requirement                                                                  | Status |
|------|------------------------------------------------------------------------------|--------|
| V-01 | A player wins by controlling all star systems (conquest mode)                | ✅ Done |
| ~~V-02~~ | ~~A player is eliminated when they control no systems and have no fleets~~ | ~~Done~~ |
| ~~V-02a~~ | ~~A player is eliminated when they control no systems, have no stations, and have no fleets~~ | ~~Done~~ |
| V-02b | A player is eliminated when they control no systems and have no fleets in transit. Stations do not prevent elimination (they cannot produce ships without a home system) | ✅ Done |
| V-03 | The game shall display a victory screen when a player wins                   | ✅ Done |
| V-04 | Human players shall see all pending combat reports before the victory screen is shown | ✅ Done |
| V-05 | **Allied Victory (FUT-44):** when the `allied_victory` game option is enabled, a **solo win is always checked first** (it ranks structurally higher). Only if no single player has won, an **active alliance** may win jointly: (a) in conquest mode, when the last two surviving players are allied; (b) in dominance mode, when the alliance's **combined** production rate reaches the dominance threshold. The victory screen names both partners (`allied_wins`). When the option is off (default) only a single player can ever win. | ✅ FUT-44 |
| V-06 | The "solo win is worth more than a shared win" ranking is not a scoring system — it is realised structurally (solo checked first) and communicated to the LLM AI as a valuation principle in the prompt (a solo win is the best outcome; a shared win beats a stalemate; a permanent stand-off is the worst result). | ✅ FUT-44 |

## Game Settings (FUT-06)

| ID    | Requirement                                                                 | Status |
|-------|-----------------------------------------------------------------------------|--------|
| GS-01 | The setup screen shall offer a Galaxy Size option: Small (`8+n×3`), Medium (`15+n×5`, default), Large (`22+n×7`) — where n = player count | ✅ Done |
| GS-02 | The setup screen shall offer a Combat Balance option: Aggressive (`defender_bonus=1.0`), Standard (default, `1.5`), Defensive (`2.0`) | ✅ Done |
| GS-03 | The setup screen shall offer a Fog of War toggle: On (default) / Off. In multiplayer, FoW-Off sends the full unfiltered game state to all players | ✅ Done |
| GS-04 | The setup screen shall offer a Victory Condition option: Conquest (default), Dominance 75 %, Dominance 60 % | ✅ Done |
| GS-05 | Dominance victory is triggered when one player controls ≥ the threshold of the total map production rate (all systems including neutral and rebel). Basis = full map, not only owned systems | ✅ Done |
| GS-06 | All game settings shall be transmitted to the server in the `create_game` settings dict and stored in `GameSession` | ✅ Done |
| GS-07 | Game settings shall be included in the `lobby_state` broadcast so joining players can see the settings before the game starts | ✅ Done |
| GS-08 | Game settings shall be saved in the save envelope (`game_settings` block) for both single-player and multiplayer saves | ✅ Done |
| GS-09 | On server restart, `resume_from_save()` shall restore game settings from the save envelope with safe defaults for missing fields | ✅ Done |
| GS-10 | Default values for all settings shall reproduce the current unmodified game behaviour | ✅ Done |
| GS-11 | FoW-Off shall also apply in single-player and hotseat modes: all systems are fully visible and `system_memory` is populated with real troop counts (no "?" placeholders) | ✅ Done |
| GS-12 | SP game settings (galaxy size, combat balance, FoW, victory condition, player count, human/AI + tactic per slot) shall be persisted to `user://settings.cfg [sp]` when the game is started and restored on next app launch so the setup screen opens with the last-used configuration | ✅ Done |
| GS-13 | MP game creation settings (galaxy size, combat balance, FoW, victory condition, slow mode, turn deadline hour, AI-takeover threshold, public flag) shall be persisted to `user://settings.cfg [mp]` when a game is created and restored when the multiplayer lobby opens; SP and MP settings are stored in separate sections and do not affect each other | ✅ Done |
| GS-20 | The MP lobby's server address field (`server_address`, `user://settings.cfg [mp]`) shall be persisted on every edit — typing, the Secure checkbox, or "Use Public Server" — not only when a game is created (unlike the other GS-13 fields), since the lobby scene is recreated on every screen switch and would otherwise reset to the `ws(s)://127.0.0.1:7778` default and lose whatever address the player had entered. **[#59]** The same applies to the player NAME (`player_name`): it was the one connect field not persisted, so after a restart every reconnect arrived under the generic `player_default_name` default instead of the name the slot already carried, silently renaming that player mid-game. The saved name is only restored into an EMPTY field, so it never overwrites something the player just typed | ✅ Done |
| GS-14 | The setup screen shall offer a **Rebellions** toggle: On (default) / Off. When off, `_process_rebellions()` is skipped entirely each turn — no uprisings can trigger. | ✅ Done |
| GS-15 | The setup screen shall offer a **Marauders** toggle: On (default) / Off. When off, `_process_marauders()` is skipped entirely each turn — no marauder fleets spawn. | ✅ Done |
| GS-16 | The setup screen shall offer a **Contested Systems** toggle: Off (default) / On. When off, `_init_contested_systems()` is not called at game start and `_process_contested()` is skipped each turn — no gold-ring objectives, no bounties, no rotation. | ✅ Done |
| GS-17 | GS-14–GS-16 are exposed as CLI flags in `simulation_runner.gd`: `--rebels=0\|1` (default 1), `--marauders=0\|1` (default 1; `--raiders` accepted as alias), `--contested=0\|1` (default 0). The active values are recorded in the `config` block of `summary.json`. | ✅ Done |
| GS-18 | GS-14–GS-16 are passed via the `settings` dict in multiplayer (`multiplayer_lobby.gd` → `GameSession.add_player()`). Defaults match SP defaults. MP lobby does not yet expose a UI toggle for these — host values are used. | ✅ Done |
| GS-19 | The setup screen (SP) and the MP lobby shall offer an **Allied Victory** toggle: Off (default) / On (see V-05). Persisted to `user://settings.cfg [sp]`/`[mp] allied_victory`, sent in the MP `settings` dict, read by `GameSession` into `game.game_allied_victory`, and exposed in `simulation_runner.gd` as `--allied-victory=0\|1` (default 0, recorded in `summary.json` config). | ✅ FUT-44 |

---

## Enemy Fleet Visibility / Radar Blips (FUT-05)

> Implementation: Concept B (radar snapshot model). See `FUT-05-KONZEPT-B.md` and `FUT-05-IMPLEMENTIERUNG.md`.

### Sensor model

| ID    | Requirement                                                                 | Status |
|-------|-----------------------------------------------------------------------------|--------|
| EF-01 | Enemy fleets in transit shall be detectable as radar blips by the current player's stars and stations using a segment-based sensor sweep (minimum distance from sensor to the fleet's travel segment this turn ≤ sensor radius) | ✅ Phase 1 done |
| EF-02 | Sensor radius: `min(BASE + PER_SHIP × signature, SENSOR_MAX_RADIUS)` where signature = `fighter_count + bomber_count × 1.5` | ✅ Phase 1 done |
| EF-03 | Star sensor parameters: `SENSOR_BASE_STAR = 50`, `SENSOR_PER_SHIP_STAR = 1.5`, `SENSOR_SIZE_RATIO_STAR = 0.50`, `SENSOR_MAX_RADIUS = 220` | ✅ Phase 1 done |
| EF-04 | Station sensor parameters: `SENSOR_BASE_STATION = 90`, `SENSOR_PER_SHIP_STATION = 2.5`, `SENSOR_SIZE_RATIO_STATION = 0.65` | ✅ Phase 1 done |
| EF-05 | A size hint (klein / mittel / groß / massiv) shall be determined when the fleet's closest approach distance is within `sensor_radius × SIZE_RATIO` of the sensor | ✅ Phase 1 done |
| EF-06 | Patrol sensor parameters: `SENSOR_BASE_PATROL = 40`, `SENSOR_PER_SHIP_PATROL = 1.2`, `SENSOR_SIZE_RATIO_PATROL = 0.45`, `PATROL_DETAIL_RATIO = 0.4` | ✅ Done |

### Blip memory and display

| ID    | Requirement                                                                 | Status |
|-------|-----------------------------------------------------------------------------|--------|
| EF-07 | Detected fleet positions shall be stored in `_fleet_blip_memory` (fleet_key → pos, turn, size_hint, owner_id); entries older than the previous turn shall be purged | ✅ Phase 1 done |
| EF-08 | Current-turn blips shall be drawn in the owner's player color with a pulsing alpha (0.5–1.0 sine wave) at radius `FLEET_BLIP_RADIUS = 5.0` | ✅ Phase 1 done |
| EF-09 | Previous-turn blips shall be drawn in the owner's player color at alpha 0.45 and radius `FLEET_BLIP_RADIUS × 0.8` (position is the last known detection point, not updated) | ✅ Phase 1 done |
| EF-10 | Hovering over a blip shall show a tooltip with the detected size category, or "unbekannte Flotte" if no size hint is available | ✅ Phase 1 done |
| EF-11 | When FoW is disabled, all enemy transit fleets shall appear as blips at their current end-of-segment position, without sensor radius check | ✅ Phase 1 done |
| EF-11a | When FoW is disabled, a fleet in transit for more than one turn shall also produce a dim blip (alpha 0.45, radius × 0.8) at its previous turn's interpolated position, creating a one-turn trail | ✅ Done |
| EF-11b | When FoW is disabled, a fleet that arrives at its destination shall leave a dim blip at its last transit position for one turn, then vanish completely | ✅ Done |
| EF-12 | In hotseat mode, blip detection shall be evaluated independently per active player (same rules as single-player) | ✅ Phase 1 done |

### Save / Load (Phase 2)

| ID    | Requirement                                                                 | Status |
|-------|-----------------------------------------------------------------------------|--------|
| EF-13 | `_fleet_blip_memory` shall be serialized to the save file; entries older than the previous turn shall be discarded on load | ✅ Phase 2 done |

### Multiplayer (Phase 3)

| ID    | Requirement                                                                 | Status |
|-------|-----------------------------------------------------------------------------|--------|
| EF-14 | In multiplayer, the server shall compute radar blip detection per player after each turn and transmit only detected positions, size hints, and owner_id — no source/target system info | ✅ Phase 3 done |
| EF-15 | The client shall populate `_fleet_blip_memory` from the server's blip data in `_apply_network_state()` | ✅ Phase 3 done |
| EF-15a | In FoW-Off MP, the client shall generate active blips client-side from `fleets_in_transit`; the server writes arrival dim blips into `fleet_blip_memory` for fleets arriving next turn | ✅ Done |
| EF-15b | EF-11a and EF-11b (trail and arrival dim blips) shall apply identically in SP, Hotseat, and MP FoW-Off | ✅ Done |
| EF-15c | In FoW-On MP, the server shall write arrival blips into `_mp_blip_memory` only when: (a) the fleet is a 1-step flight (never visible in transit — blip is always warranted), or (b) the player already has a detection entry for that fleet (multi-step fleet was seen in transit). Multi-step fleets that were never in sensor range shall not receive an arrival blip. | ✅ Done |

### Patrol (Phase 4) and Interception (Phase 5)

| ID    | Requirement                                                                 | Status |
|-------|-----------------------------------------------------------------------------|--------|
| EF-16 | Patrol fleets shall fly an A↔W↔A route continuously until cancelled; waypoint W is a free-space coordinate | ✅ Phase 4a done |
| EF-17 | Each turn, own patrol fleets scan the segment actually flown that turn (`lerp(origin, dest, prog_prev)` → `lerp(origin, dest, prog_curr)`) with radius `SENSOR_BASE_PATROL + ships × SENSOR_PER_SHIP_PATROL`; previously scanned areas remain in FoW memory but are not re-checked | ✅ Done |
| EF-17a | Patrol FoW scan has two zones: **outer zone** (full sensor radius) — system becomes visible, enemy ship/battery counts shown as `"?"`; **inner zone** (radius × `PATROL_DETAIL_RATIO`) — exact fighter, bomber, and battery counts are written to `system_memory` (same as own-system intel). The inner zone arc is shown as a brighter circle in the dispatch preview and on the selected patrol overlay | ✅ Done |
| EF-18 | Patrol fleets shall act as mobile radar sensors for enemy fleets (Phase 4c parameters) | ✅ Done |
| EF-19 | Players shall be able to dispatch and cancel patrol fleets via the map UI | ✅ Phase 4d done |
| EF-19a | Patrol fleets can be dispatched as cyclic (loops indefinitely, default) or one-shot (A→W→A once, then lands at home); controlled by `fleet.cyclic: bool` and a checkbox in the dispatch panel | ✅ Phase 4d done |
| EF-19b | Cancelling a cyclic patrol (double-click on waypoint marker) sets `fleet.cyclic = false`; the fleet completes its current leg and returns home on the next inbound leg — ships are not immediately refunded | ✅ Phase 4d done |
| EF-19c | Own patrol routes are drawn as dashed lines A↔W in player color; current position shown as triangle marker, waypoint as circle; status bar shows leg/mode; live preview with scan-radius circle follows cursor during waypoint placement | ✅ Phase 4d done |
| EF-19d | FoW-On blip detection writes a `dim_` trail entry (previous turn's interpolated position) for every detected fleet, so a one-turn ghost blip is visible even when the fleet stays in sensor range; applies in SP and MP | ✅ Phase 4d done |
| EF-19e | Blips are rendered above patrol overlay elements (z-index 10 > 5 > 0); patrol routes above stars | ✅ Phase 4d done |
| EF-19f | A cyclic patrol fleet whose home system has been captured by an enemy shall not continue cycling indefinitely; when it arrives at the (now enemy-owned) home on its inbound leg it shall convert to a normal fleet and proceed to normal arrival handling (combat if contested, garrison merge if friendly) — effectively losing its anchor and fighting or dying rather than keeping the owner's player state alive with zero systems | ✅ Done (FUT-32 fix) |
| EF-19g | Patrol fleets are subject to shield attrition on every leg. The path home↔waypoint is the same segment in both directions, so damage is identical each crossing. A patrol destroyed by attrition is not requeued | ✅ Done |
| EF-20 | An intercept fleet dispatched to a free-space coordinate shall resolve combat against any enemy fleet within `INTERCEPT_RADIUS = 25` at the intercept turn; no defender bonus (free space); intercept fleet always destroyed regardless of outcome; destroyed target fleets are removed from transit. Shield attrition is applied along the path (source system → intercept point) before combat; if the intercept fleet is destroyed by shields it does not resolve combat | ✅ Done |
| EF-20a | Intercept fleets shall travel faster than a normal fleet (`INTERCEPT_SPEED_MULT = 1.25`, "hot pursuit") at the cost of an explicit extra attack-morale penalty (`INTERCEPT_MORALE_MALUS = 0.15`, applied on top of the travel-morale penalty and floored at `FIGHTER_MORALE_MIN`). The displayed intercept ETA and combat report reflect both. Human-only tuning (AI does not dispatch intercepts) | ✅ Done |
| EF-21 | Players shall be able to dispatch intercept fleets via the map UI; the estimated intercept turn shall be displayed | ✅ Phase 5b done |

---

## User Interface

| ID    | Requirement                                                        | Status |
|-------|--------------------------------------------------------------------|--------|
| UI-01 | Players shall select systems by clicking on them                   | ✅ Done |
| UI-01a | On desktop, a **left-click** on a star only ever selects it (shows info); dispatching a fleet from the selected source (system or station) is triggered by a **right-click** on the target system. Touch mode has no right button, so it keeps tap-on-target dispatch. Modal target-selection flows (order/gift/shield/carrier/patrol/intercept/station placement) are unaffected and keep their left-click/tap handling | ✅ Done |
| UI-01b | On desktop, a **right double-click** on a target system sends the maximum fleet in one gesture (equivalent to Send Max), from the selected source. Detected in `_input()` (before GUI/physics picking, so it works even when the send dialog overlaps the target star) using a manual timer (`RIGHT_DOUBLE_CLICK_MS`, ~500 ms) rather than the OS/physics `double_click` flag. Touch keeps double-tap/long-press for this (UI-08c/AN-09) | ✅ Done |
| UI-01c | On desktop, a **right-click** while the send fleet dialog is open on empty space, or on its CURRENT target star, cancels it (equivalent to ESC / the Cancel button). A right-click on a DIFFERENT star re-targets the dialog there instead of cancelling — except park/reload sends, which have fixed target semantics (carrier hold point / reload source) and always just cancel | ✅ Done |
| UI-01d | On desktop, a **left-click** while the send fleet dialog is open closes it; if the click landed on a star, it is then processed as a normal selection click on that star (equivalent to closing the dialog, then clicking normally) — whether on empty space or on a star | ✅ Done |
| UI-02 | A slider shall allow players to choose how many fighters to send   | ✅ Done |
| UI-03 | The travel time to a target system shall be displayed before sending and visualized by arrow color (cyan=1, green=2, yellow=3, orange=4, red=5+ turns) | ✅ Done |
| UI-04 | The current turn number shall be visible                           | ✅ Done |
| UI-05 | The current player's total ship count shall be visible             | ✅ Done |
| UI-06 | An "End Turn" button shall advance the game                        | ✅ Done |
| UI-07 | A "Play Again" option shall be available after game over           | ✅ Done |
| ~~UI-08~~ | ~~A "Send All" button shall allow sending all fighters at once~~ | ~~Done~~ |
| ~~UI-08a~~ | ~~A "Send Max" button shall allow sending all available ships at once~~  | ~~Done~~ |
| UI-08b | A "Send Max" button shall send up to `MAX_FLEET_SIZE` ships (preserving fighter/bomber ratio) | ✅ Done |
| UI-08c | Double-clicking a target system while source is selected shall auto-send max fleet (equivalent to Send Max). Desktop uses the **right** double-click (UI-01b); touch uses double-tap/long-press | ✅ Done |
| UI-09 | The current player's owned star count shall be visible             | ✅ Done |
| UI-10 | The current player's total production rate shall be visible        | ✅ Done |
| UI-11 | The number of fleets in transit shall be visible                   | ✅ Done |
| UI-12 | A setup screen shall allow player count selection before game start | ✅ Done |
| UI-13 | A cancel button shall allow aborting the fleet sending dialog      | ✅ Done |
| ~~UI-14~~ | ~~Hovering over any visible system shows its name, owner, production rate, and travel time from selected system~~ | ~~Done~~ |
| ~~UI-14a~~ | ~~Hovering over systems shows name, owner, production rate; owned systems also show production mode~~ | ~~Done~~ |
| UI-14b | Hovering over systems shows name and owner. Owned systems show ship counts, production rate, and production mode. Rebel neutral systems show effective production rate and decay rate. Normal neutral systems show name only (no production rate — they do not produce) | ✅ Done |
| ~~UI-15~~ | ~~Send fleet dialog shall be positioned near the source system without obscuring stars or the fleet arrow~~ | ~~Done~~ |
| UI-15a | Send fleet dialog shall be positioned near the source system, dynamically avoiding overlap with target star, route arrow, and viewport edges | ✅ Done |
| UI-16 | Combat report dialog shall be positioned near the relevant system  | ✅ Done |
| UI-17 | During combat report display, only the close button shall be interactive | ✅ Done |
| UI-18 | Send fleet dialog shall have separate sliders for fighters and bombers   | ✅ Done |
| UI-19 | Bomber slider shall only be visible when bombers are available           | ✅ Done |
| ~~UI-20~~ | ~~An action panel shall allow setting production mode for owned systems~~    | ~~Done~~ |
| UI-20a | An action panel shall allow setting production mode for owned systems, opened by double-clicking the system (single click selects only) | ✅ Done |
| UI-20b | The action panel shall close immediately after a production mode is selected | ✅ Done |
| UI-21 | Action panel buttons shall be disabled when not applicable (e.g., max batteries reached) | ✅ Done |
| UI-22 | Star labels shall show fighter/bomber counts (e.g., "10/5")              | ✅ Done |
| UI-23 | Star labels shall show battery indicator (e.g., "[2]")                   | ✅ Done |
| ~~UI-24~~ | ~~Non-owners shall see "[?]" for battery presence (not count)~~              | ~~Done~~ |
| UI-24a | Non-owners shall see "[?]" for battery presence; after combat, known battery count is shown as "[(N)]" | ✅ Done |
| UI-25 | Hover info shall show both fighter-only and mixed fleet travel times     | ✅ Done |
| UI-26 | Fleet info shall show total fighters and bombers in transit              | ✅ Done |
| ~~UI-27~~ | ~~System info shall show current production mode and progress~~              | ~~Done~~ |
| UI-27a | System info shall show current production mode with progress as completed/total turns (e.g., "2/5") | ✅ Done |
| UI-28 | Visibility range of owned systems shall be subtly indicated on the map   | ✅ Done |
| ~~UI-29~~ | ~~ESC key shall close the topmost open dialog (combat report, send fleet, or action panel)~~ | ~~Done~~ |
| UI-29a | ESC key shall close the topmost open dialog, or deselect the current star/station if no dialog is open | ✅ Done |
| UI-30 | Send fleet dialog shall display fighter morale when below 100% | ✅ Done |
| UI-31 | Setup screen allows per-player Human/AI selection with tactic choice | ✅ Done |
| UI-32 | In all-AI spectator mode, Space key toggles pause/resume with "PAUSED" indicator | ✅ Done |
| UI-33 | Setup screen shall restore previous game's settings (player count, human/AI, tactics) on in-session restart and across app sessions (persisted in `user://settings.cfg [sp]`) | ✅ Done |
| UI-34 | An "Orders" button toggles order mode; clicking source then target opens a config panel for recurring fleet transfers with garrison thresholds. Each source can have only one order. Fighters/bombers are sent separately by default. Double-click target for instant order. | ✅ Done |
| UI-35 | Standing orders are shown as arrows on the map (only visible in order mode) with hover info, click to select (glow effect), and double-click to edit | ✅ Done |
| UI-36 | Fleet arrow and standing order arrow labels shall be positioned beside the arrow, not on it. The horizontal text anchor is adjusted based on the arrow angle: labels to the right of the arrow are left-aligned; labels to the left are right-aligned; labels above/below (nearly horizontal arrows) are centered | ✅ Done |
| UI-37 | Button colour scheme (all interactive buttons): active/selected = cyan `Color(0,1,1)`; available/selectable = white `Color(1,1,1)`; not available = dimmed `Color(0.45,0.45,0.45)` + `disabled=true` | ✅ Done |
| UI-38 | All user-visible text (buttons, labels, tooltips, status texts, combat reports, panel titles) shall be localized via `UiStrings.t(key)` / `_t(key)`. No hardcoded English or German strings may appear in the UI. New UI text must be added to both language dictionaries in `ui_strings.gd` before use. | ✅ Done |
| UI-39 | Leaving a running game shall be governed by **one** shared exit dialog (`_show_exit_dialog`), reached from two mutually exclusive contexts that determine which rows it offers. Context A ("leave the game" — `for_quit=false`, the default): the HUD "X", the transition screen "X", and `ESC` on the bare map (no panel or mode open). Context B ("quit the app" — `for_quit=true`): the OS window close button. The dialog's row set is `*Save & main menu*, *Main menu*, *Save & quit*, *Quit*, *Cancel*`, but a single call only ever shows the subset matching its context (see UI-39a) | ✅ Done |
| UI-39a | The exit dialog shall filter its rows by context, not by platform. Context A (leave the game) shows only *Save & main menu* (local SP/hotseat game only) and *Main menu* (labelled *Leave game* in multiplayer, since the server owns the state) — never the *Quit* rows, on ANY platform, so desktop behaves identically to web (where the app cannot close its own tab and the main menu is the only sensible destination anyway). Context B (quit the app) shows only *Save & quit* (local game only) and *Quit* — never the menu rows, so closing the window always ends up quitting, with or without saving, never silently back at the main menu with the app still running. Context B is desktop-only by construction: the window-close signal that triggers it is never sent by a browser | ✅ Done |
| UI-39b | A *Save &* row shall defer its transition until the save actually completes (`_exit_pending_action`); cancelling the save panel shall cancel the pending exit and return to the game | ✅ Done |
| UI-39c | Outside a running game, leaving shall require no confirmation — nothing can be lost: the main menu offers a *Quit* button (hidden on web), the game-over screen offers *Play Again* (main menu) and *Quit* (hidden on web), and the window close button quits immediately | ✅ Done |
| UI-39d | Every return to the main menu shall run the shared teardown (`_abort_game_to_setup`): cancel/free LLM controllers, stop an active multiplayer backend, and clear the star map. This includes the game-over screen's *Play Again*, which previously only swapped screens and left an MP connection alive | ✅ Done |
| UI-40 | Overlay layering shall not depend on **construction order**, and no in-game overlay shall outlive its game. Panels built in `_ready()` sit below anything added to the HUD later, and the statistics screen is built lazily on first open — so it drew on top of the save/load panel, and "quit and save" put the save dialog behind an unrelated screen. A modal therefore claims the top spot when it is SHOWN (`_show_save_load_panel` → `move_to_front()`), which holds whatever is created later. The exit dialog needs no such treatment and must keep the property that makes it exempt: it lives on `TransitionLayer`, a whole CanvasLayer above the HUD. Symmetrically, `_show_setup_screen()` shall hide EVERY in-game overlay — the statistics screen and the diplomacy panel were missing from that list, so leaving a game with either open left it floating over the main menu. Covered by `tools/overlay_layer_test.gd` (`run_checks.sh` step `overlay`), which instantiates the REAL scene headlessly, because layering is a property of the node tree and a hand-built stand-in would prove nothing about it. | ✅ Done |
| PERF-01 | The fog-of-war overlay shall be filled **by row spans**, not per pixel. A scan circle meets a scanline in exactly one interval (`|dy| <= r` → `dx = sqrt(r² - dy²)`), so each row is a handful of `fill_rect` calls; the enemy-scan overlay is the intersection of two such interval lists and is merged, not tested pixel against pixel. The per-pixel version ran `width × height × sources` distance tests — over 30 million on a 1080p viewport — and measured **5.3 s per fog update** on a real save (35 stars, turn 20), against 29 ms for the span fill on the same data, with a **pixel-identical** result (678 895 and 135 927 lit pixels, 0 differences). That cost was the unexplained freeze after "end turn": a fog update runs on every player switch, including the AI slots whose overlay nobody ever sees. Covered by `tools/fow_texture_test.gd` (`run_checks.sh` step `fow`), which checks both halves — exactness against a brute-force per-pixel reference on randomised circle sets, and a loose timing guard that fails if per-pixel work returns. | ✅ Done |

---

## Statistics Screen (FUT-48)

> Concept: `FUT-48-STATISTIK-PLANUNG.md`. Stages 1 (current standing) and 2 (history + charts) are
> implemented, as is the losses/kills accumulation from §4.4 and stage 3 (server-side reveal).

| ID | Requirement | Status |
|----|-------------|--------|
| SC-01 | The statistics screen shall open from a `S` button in the TopBar's right-hand button group, placed **before** the chat button (order `S C D ? X`). The right-hand group is the game's established row of single glyphs for screens, while the left side spells actions out in words; `S` joins the glyph group. It goes ahead of `C` rather than between `C` and `D`, which belong together (both are panels about other players, and `D` hides itself when the diplomacy module is off). Visible in any live game, single- or multiplayer. | ✅ Stage 1 |
| SC-02 | The screen shall be **read-only** and therefore usable while waiting for other players in MP — it is not gated by `_orders_locked()` (#57), like chat and diplomacy. ESC closes it, ahead of the help screen in the ESC chain. | ✅ Stage 1 |
| SC-03 | **No new information channel.** About OTHER players the screen shall read `system_memory[player_id]` and nothing else — never the live `StarSystem` nodes, never `GameLogger` (which is omniscient and would leak everything behind the fog). The only aggregate that depends on hidden state is the player's own dominance, which the game already publishes because the rebellion risk has to be judgeable. | ✅ Stage 1 |
| SC-04 | An opponent whose garrison was never observed shall be reported as **unknown**, not as zero: `system_memory` uses `"?"` for an unseen fighter count and `-1` for an unseen battery count, and rendering those as 0 would read as "they have nothing". Known figures shall carry the turn they were observed (`seen_turn`) and their age in turns, so old reconnaissance is visibly old. | ✅ Stage 1 |
| SC-05 | `seen_turn` is written into every `system_memory` entry at the moment the counts are captured, and **preserved** where the counts themselves are preserved (the branch that keeps combat intel for a star that is visible but not scouted). Stamping it with the current turn there would hide the age of the numbers. Serialized wholesale with the memory dict — additive, no `SAVE_VERSION` bump, no protocol change. | ✅ Stage 1 |
| SC-06 | The screen shall show, per chapter: **Standing** — victory progress (own share of map production against the `dom60`/`dom75` threshold, or players remaining for conquest) plus dominance against the rebellion threshold, formatted as a percentage to match the TopBar; **Economy** — systems, production, stations, batteries, shield lines, garrison and in-transit forces kept apart; **Opponents** — one row per player from memory. | ✅ Stage 1 |
| SC-07 | The combined allied-victory bar shall only be shown while the alliance is **intact** (`_alliance_intact`, AL-23a exception) — during a notice period a shared win can no longer happen, so promising one would mislead. | ✅ Stage 1 |
| SC-08 | The fog shall lift (`full_reveal`) once the game is over, and for a player who is already eliminated — they can no longer act on the information, and the review is the point of the screen for them. `full_reveal` shall never be the default and shall not be sticky. | ✅ Done |
| SC-19 | **[Stage 3]** Server-side, the reveal is an exception inside `serialize_for_player()` with exactly **two doors**: `game.game_ended`, and `players[player_id].is_eliminated`. What passes through is built by `serialize_reveal_for_player()`, never `serialize()` handed over wholesale — "the fog lifts" means the MAP. Three things stay private even then, because they are not board state and an eliminated player can still talk to a living one: other players' **standing orders** (their future intentions), their **`ai_tactic`** (masked exactly as the fog path masks it), and their **`system_memory`** slice (the client applies that wholesale). The client-local statistics series are dropped as well, since the server's copies belong to its own game instance and would overwrite what the client recorded. | ✅ Done |
| SC-20 | **[Stage 3]** At game over the server shall send each connected human one unfiltered state **before** the `game_over` message. Without it the clients' most recent snapshot is the fog-filtered one from the final turn, so "the fog lifts at the end" would have no data behind it and the endgame review would show the same holes the game did. Covered end-to-end by the `reveal` scenario, which reaches a real game over through a one-player conquest game (U-13). | ✅ Done |
| SC-09 | Data assembly (`_build_stats_snapshot`) and rendering (`_build_stats_text`) shall stay separate from the screen itself so both are checkable headlessly (`run_checks.sh` step `stats`), following the `_build_raid_report_text` precedent (#58). | ✅ Stage 1 |
| SC-10 | **History** shall be built purely client-side (`_stats_history[player_id]`, one entry per round) from the states the client already has — no protocol change, no server work. Kept **per player**, because in hotseat a single global series would show player 2 the curve of player 1 (the same class of problem as the hotseat snapshot). Recorded by `_record_stats_history()`, which is **idempotent over (player, turn)** so it can be called from both the SP fog update and the MP state apply without double-counting. Capped at `STATS_HISTORY_MAX` entries. | ✅ Stage 2 |
| SC-11 | **Gaps stay gaps.** A player who was disconnected — or whose slot was played by AI — did not see those rounds, so the series stores turn numbers and the chart draws a **break** wherever consecutive entries are more than one turn apart, never a connecting line. The History chapter additionally states in words how many gaps the series has, since a broken line alone is easy to misread as noise. | ✅ Stage 2 |
| SC-12 | History is serialized with the single-player save as an **optional additive key** (`stats_history`); an older save simply has none and starts its curve at the load point, so no `SAVE_VERSION` bump. `turn` shall be restored as `int` — JSON returns floats, and the gap detection compares turn numbers. Multiplayer clients do not save; the server never holds a client history. | ✅ Stage 2 |
| SC-12a | Both series shall also be **read back** when a saved game is loaded (`_restore_stats_from_state`, called from `_start_game_from_state` before `_apply_network_state`). Writing them was only half the job: the load path clears every per-game collection and then restores through `_apply_network_state()`, which was written for the multiplayer state and never carries them — so a loaded game showed "no battles yet" and a one-point curve although the numbers were sitting in its own save file. The restore runs BEFORE `_apply_network_state`, whose tail records this turn's history point, so that point lands on the restored curve instead of starting a new one. `_stats_combat_done` is deliberately NOT restored: a save is written either mid-round (this round's battles are not tallied yet) or after the wrap with `turn` already advanced, so there is nothing to guard against, while a stale guard would skip a real round. | ✅ Done |
| SC-14 | **Losses and kills** shall be accumulated per player from the combat reports THAT PLAYER receives (`_accumulate_combat_stats`, idempotent over (player, turn) like SC-10). Counting only battles the player took part in is also what keeps it fog-honest: both sides' losses are already visible in the report they are shown, so nothing new is revealed. Attribution is by **id**, never by name — `attacker_id`/`defender_id` were added to the raid report (both sides receive it) and `defender_id` to the rebellion report. Reports that are pure loss (`is_station_loss`, `is_no_contact`) count as losses only; notices count as nothing. **Station battles** required the same treatment — their reports carried names only, so every station fight tallied as zero until `attacker_id`/`defender_id` were added there too. | ✅ §4.4 |
| SC-15 | Where a report carries a FUT-31 per-player breakdown (`combined_attackers` / `combined_defenders`, AL-57/AL-58), the player's **own share** shall be used rather than the group total — otherwise a player is credited with their ally's dead. All values read through `int()`, since reports travel as JSON in multiplayer and come back as floats. | ✅ §4.4 |
| SC-17a | **[#61]** An **intercept fleet** is expended whatever the outcome (EF-20), but `attacker_*_losses` only covers the engagement — an interceptor that WON with survivors had those ships disappear uncounted and unmentioned. The intercept report therefore carries `survivors_lost_*` like SS-38's station case, and the report renders it with intercept wording (`cr_lost_with_intercept`) rather than "lost with station". An intercept that finds nothing (`is_no_contact`) is a total loss and no kill. | ✅ §4.4 |
| SC-17 | Ship categories the `*_losses` fields do NOT cover shall be counted explicitly: **carriers** (`carriers_lost` = parked carriers wiped with their system, `carrier_killed`/`carriers_destroyed` = an intercepted carrier whose escort was breached) always belong to the defending side, the destroyed carrier's **cargo** (`carrier_cargo_f`/`_b`, CR-05) never fought and is therefore absent from `defender_*_losses`, and the attacker's **survivors lost with a destroyed station** (`survivors_lost_*`, SS-38). The tally carries a `losses_c`/`kills_c` dimension for carriers. | ✅ §4.4 |
| SC-18 | **Not counted, by construction:** ships given away (a gift fleet, or an allied fleet landing as garrison, AL-49b) produce no combat report at all — they were transferred, not lost, and they simply leave the giver's garrison figures. Shield-attrition losses ARE counted since #61 gave that path a report (SL-17a), and shield kills reach the line's owner (SL-17b). | ✅ Done |
| SC-16 | The Economy chapter shall show cumulative own losses, cumulative enemy losses, and the **exchange rate** (enemy ships per own ship lost) — more telling than the raw totals, since it says whether the attacking has been paying for itself. The tally is persisted with the save as an additive key (`stats_combat`) and mirrored into the history entry of the turn it belongs to, which is written before the reports arrive. | ✅ §4.4 |
| SC-21 | The balance shall additionally be kept **per opponent** (`_stats_combat_foes[player_id][foe_id]`) and rendered under the totals it adds up to, biggest fight first (own losses + kills). Buckets reuse **owner ids** where one exists — players, `-1` neutral, `MARAUDER_OWNER_ID` marauders — plus `STATS_FOE_REBELS` (a revolt has no owner id at all: a rebel star is neutral, so a put-down revolt would otherwise book against "Neutral", which is why the combat report carries `defender_is_rebel`) and `STATS_FOE_UNKNOWN` for losses that genuinely have no opponent in the report (a fleet arriving at an already destroyed station, an intercept that meets nobody). The opponent is derived inside `_combat_stats_from_report`, the one function that already knows the report type and the player's side; a second function walking the same branches would drift. Reports that cost nothing on either side open no row — an all-zero line reads as a claim that there was a fight. Two report fields exist only for this attribution and add nothing the report does not already print in words: `shield_owner_ids` (SL-16 bundles a whole leg into one report, so only an unambiguous single owner is attributable) and `crosser_id`. **No new information channel** (SC-03): every row comes from a battle this player was in. Persisted with the save as `stats_combat_foes`, both key levels cast back to `int`. | ✅ Done |
| SC-23 | **A revolt is not a battle against a foreign power.** The rebel force is a documented sum of two parts — `production_rate × REBELLION_STRENGTH_FACTOR` locals rising up, plus the garrison's own deserters (`REBELLION_DEFECTION_FACTOR`, capped at `REBELLION_DEFECTION_MAX`) — and the balance shall follow that split. Every **deserter counts as an own loss** at the moment they change sides: they leave the empire whether they later fall or hold the star, and nothing else counts them, since `defender_fighters` in the report is already the post-defection number — they used to vanish from the books entirely. Of the fallen rebels only the **locally raised share** counts as a kill (`1 − defectors / attacker_fighters`); crediting the whole rebel force would put the player's own ships on BOTH sides of the balance and make a revolt read as a victory (40 fighters down to 8 was booked as 16 lost against 31 killed, a 1.94 exchange rate, where the truth is 32 lost and 15 enemies destroyed). The share is exact **in expectation**, not per ship: combat does not record which half of a mixed force a casualty came from. Requires `rebellion_defectors` in the rebellion report (`PROTOCOL_VERSION` 4, NET-14); a report without it yields share 1.0, i.e. the old behaviour. | ✅ Done |
| SC-24 | The Economy chapter shall additionally show the **territorial** balance — stars taken and lost — in the same buckets as the ship balance (players, neutral, rebels, marauders), biggest first, with the net figure. **Gross, not net counts:** a star taken and lost again is two events, and the net figure is already the system count at the top of the chapter. One uniform rule drives it: a star changed hands when the report's `new_owner_id` differs from `defender_id`, the owner it had going into that stage. That single comparison covers a conquest, a multi-stage battle (several attackers in one turn, each stage carrying its own before/after), a marauder raid (owner id -2) and a revolt; reports without the field — station fights, shield crossings, notices — are not about a star and are skipped by construction rather than by a list of exceptions. `new_owner_id` is a separate field and NOT `winner_id`, because a combined attack (AL-57) awards the star to the top contributor rather than to the group's representative, and because only the last stage ends at the star's real owner (`PROTOCOL_VERSION` 5, NET-14). A star lost to a revolt is booked against the **rebels**, not against "Neutral" — they hold it. Fog-honest for the same reason as SC-14: every counted event is one the player was part of. Persisted as `stats_territory`; the block stays silent until something has actually changed hands. | ✅ Done |
| SC-13 | The History chapter shall draw four charts sharing one turn axis — production share (with the victory threshold as a reference line), production, garrison fighters, and the exchange rate (SC-22) — in the player's own colour, on an opaque plate (the dialog stylebox is semi-transparent and the star map would otherwise compete with the curves). | ✅ Stage 2 |
| SC-22 | The History chapter shall plot the **cumulative exchange rate** (enemy ships lost per own ship lost) with a reference line at **1.0**, the break-even that is the point of the chart. Cumulative, not per-round: a per-round rate is undefined in every round without a battle, and those blanks would put a SECOND meaning on a broken line in a screen whose other charts break only for rounds the player did not see (SC-11) — the chapter text states the rate chart's own meaning explicitly. Derived on read from the two counters, never stored, so there is no third number to keep in step with them. The rate shall be shown **as it is** — no display ceiling, since clamping would redraw a real 5:1 as the ceiling and understate exactly what the chart exists to show. The only value that is not a number is kills with **no own loss at all**: unbounded, and only until the first own loss lands, after which a cumulative rate is finite forever. It is drawn as a **hollow ring on the top edge**, never a filled point (which would read as exactly the scale maximum) and never connected by a line, and it is kept OUT of the axis maximum so an opening round without losses cannot squash the whole curve. Rounds before the first battle have no rate and get no point. This required `_record_stats_history()` to **seed** every entry with the running tally: `_accumulate_combat_stats` patches the entry only when there were reports at all, so a round nobody fought left an entry without those keys — a hole in the middle of the series that the chart reads straight (verified on a real save: 3 of 10 rounds). Series recorded before the seeding are repaired on load (`_fill_history_counters`) by carrying the previous totals forward, which is exact rather than a guess: an entry lacks the keys precisely when no report arrived, i.e. when the tally did not move. | ✅ Done |
| SC-22a | Every chart heading shall carry the value the curve **currently stands at**, and the scale maximum shall sit at the top edge of the plot. A mini-chart's only number used to be that maximum, drawn beside the plot at 35 % height where it reads as "the value right now": a rate that had fallen from a peak of 1.72 to 1.06 was reported as showing 1.7 and as contradicting the economy chapter, which printed the same 1.06. The heading number is by construction the same quantity that chapter prints (`_stats_series_title()`, pure function, two decimals for the rate); the last entry with a DEFINED value wins, so a trailing round without a rate does not blank the heading and an unbounded rate reads as `∞`. | ✅ Done |
| SC-25 | The history charts shall be **pickable**: a click or tap selects a round and reads it out — a crosshair across all four plots (they share one turn axis, so picking a round is one gesture, not four), the round number at the top of the line, each heading reporting that round's value with the round named, and the chapter text spelling it out in words. ~~Tapping the same round again clears the selection~~ — superseded by **SC-25a**. A pick **snaps to a recorded entry**, never to the raw turn under the cursor: the series has gaps by design (SC-11) and reading out a round the player never saw would be an invention; clicks outside the plot clamp to the recorded range. Both `InputEventMouseButton` and `InputEventScreenTouch` are handled — mouse emulation is not guaranteed on Android, where this screen is reachable. The geometry lives in ONE function (`_stats_chart_layout()`) used by the draw pass and the hit test alike, because deriving the same numbers twice is how a read-out ends up one round off. The selection is client-local and not saved: a reading aid for the open screen, reset each time it opens. | ✅ Done |
| SC-25a | A click on the chart shall **select, always**; only a click aimed at the crosshair itself (within `STATS_PICK_CLEAR_PX`) clears it. "Tapping the same round again clears" was indistinguishable from a normal pick in practice: on a wide dialog a round covers ~60 px, so a click the player experienced as a NEW spot fell on the round already selected and made the line disappear — reported as "sometimes the white line is not drawn". Clearing is therefore aimed at the line, and the hint text says so. The crosshair is also drawn brighter and 1.5 px wide, because the first recorded round sits exactly on a plot's own left frame line, where a faint hairline reads as "not drawn" too. Its x comes from `_stats_x_for_turn()`, used by the draw pass and the hit test alike — the same single-derivation rule as the layout. | ✅ Done |
| SC-25b | **Every line, arc and decorative dot in the game shall be sized in device pixels** (`DrawScale`), not in canvas units. Two scaling steps sit between a drawing call and the screen: `stretch/mode = canvas_items` against the 1920×1080 design viewport — 0.667 on a 1280×720 window — and, for the map overlays, `_map_zoom` on top of it. A 1.0-wide line is then thinner than one real pixel, and whether it survives rasterisation depends on where it falls in the pixel grid, which is FIXED per position: it does not flicker, it is simply always missing there. Found in the statistics chart (single rounds had no crosshair however often they were clicked) but never limited to it — a patrol path or a station outline vanishes the same way when the map is zoomed out. `DrawScale.w()/hair()/r()` return "at least N device pixels, never below the design width", using `get_global_transform_with_canvas()` so the map zoom is folded in without every caller having to remember it. **Semantic radii are excluded** — a sensor range or intercept radius keeps its value and only its outline width is treated. The crosshair is additionally snapped to the device grid (`DrawScale.snap`). Covered by `tools/draw_scale_test.gd` (`run_checks.sh` step `draw`), which checks the arithmetic at the scales real windows and zoom levels produce **and sweeps every drawing call in the codebase** for a raw width — a helper nobody calls fixes nothing, and the next line added is the one that vanishes again. | ✅ Done |
| SC-26 | The statistics screen shall be sized as a **fraction of the window** (`STATS_DIALOG_FRACTION`, clamped between `STATS_DIALOG_MIN` and `STATS_DIALOG_MAX`) and re-measured on every open, so it follows a resized window. It used to copy the help screen's fixed ±460/±295 offsets and stayed 920×590 whatever the display offered — on 1920×1080 that is 48 % of the width, and the four curves got 74 px of height each. At 88 % the dialog is ~1690×950, the text column ~1460 px and each curve ~133 px: roughly four times the plot area, before any font is touched. The caps matter in both directions: a 4K display must not yield a wall of empty panel, and on a small window the dialog must never exceed the window. The chart area takes `STATS_CHART_HEIGHT_FRACTION` of the dialog height (the chapter text scrolls beneath it) instead of a fixed 386 px. Fonts inside the screen are one step larger (text 19, chart title 15, axis 13); the chapter buttons — the tabs of this screen, and the smallest type on it — go to 22, matching the close button, with the column at 210 px so the widest label (124 px at that size) keeps its padding. **Touch:** the screen is built on first open, long after `_ready()` ran `_apply_touch_ui_scaling()` over the HUD's children, so it was the ONE dialog that never scaled with the display's DPI — the scaling pass is therefore repeated where the screen is built, and `_stats_chart_fs()` applies the same factor to text drawn inside the chart, which goes through no theme. Covered by `overlay_layer_test.gd` with the DPI factor forced, since headless reports none and the check would otherwise pass on a screen that does not scale at all. | ✅ Done |
| SC-27 | The statistics series are a **record of what a player saw**, not part of the world, and shall therefore survive the hotseat restore — `_stats_history`, `_stats_combat`, `_stats_combat_foes` and `_stats_territory` are carried across `GameStateSerializer.deserialize(_hotseat_snapshot, …)` exactly as `standing_orders` and `current_player` are. The snapshot predates the acting human's turn, so restoring it threw away the history point that human had just recorded — at EVERY handover. The effect was asymmetric and therefore easy to misread: the LAST human's turn ends without a restore, so their curve filled normally, while every earlier human's curve stayed permanently **empty** (reported from a round-6 game; reproduced as 0 points against 4). Covered by `run_checks.sh` step `hotseat`, which compares the two humans against each other — the asymmetry is the signature, and a check that merely asked for "some history" would have passed on the broken build. | ✅ Done |
| UI-41 | The help screen shall open, and shall use the statistics screen's geometry and type sizes. It could **not be opened at all**: its chapter buttons were styled with `theme_override_font_sizes["font_size"] = 15`, which is an inspector property GROUP and not a writable dictionary — the assignment raises "Invalid access to property or key" and aborted `_on_help_pressed()` before it ever reached `help_screen.visible = true`, so nothing appeared and the chapter list stayed empty. Fixed with `add_theme_font_size_override()`. Beyond that the help inherits SC-26's sizing (`_layout_help_screen()` uses the same fraction-of-window size) and the same type: chapter buttons `HELP_CHAPTER_FS`, body `HELP_TEXT_FS`, column `HELP_CHAPTER_COL_W` — it is the one screen a new player reads for minutes at a time, and it carried the same fixed 920×590 and 15/17 px the statistics screen started from. Its chapter buttons are rebuilt on every open and therefore miss `_ready()`'s one-time touch scaling exactly as SC-26's screen did, so that pass is repeated where they are built. Covered by `overlay_layer_test.gd`: that it opens at all, that every chapter button has a handler, that the sizes match the statistics dialog, and that touch scaling reaches the rebuilt buttons. | ✅ Done |
| UI-42 | **Quitting shall leave nothing suspended.** A coroutine parked on `await get_tree().create_timer(t).timeout` can never be unparked: on quit the timer is torn down without firing, the coroutine is never resumed, and everything its stack references stays alive — which is what a session reported as leaked CanvasItem RIDs, twelve GL textures, shaped text and a font at exit. Those are not really texture leaks; they are what one suspended coroutine was still holding. Waits therefore go through `_sleep()`, which parks on `process_frame`, and `_quit_app()` **emits `process_frame` once** before `get_tree().quit()` so every waiter is resumed and released — the same trick `cancel_inflight()` uses on `request_completed` (LM-86). That emit is the load-bearing part, measured: with the loop guards removed the exit stays clean, without the emit it leaks. The `_stop_waiting()` guard on wait LOOPS (`_quitting or game_ended or not game_started`) is hygiene on top — a loop woken during shutdown stops instead of running another round against a tree being torn down; `game_started`/`game_ended` alone never end it, because quitting out of a running game leaves both unchanged. Every quit path goes through `_quit_app()`; the only `get_tree().quit()` in the codebase is the one inside it. Checked by `run_checks.sh` step `exit` on the process OUTPUT (Godot reports leaks after the last line of GDScript), for a genuinely parked wait loop: through `_quit_app()` it must be clean, around it it **must** leak. The test refuses to pass if the waiter finished on its own — a marker that is printed unconditionally is how a test claims to cover a case it never reached. | ✅ Done |
| UI-43 | The hotseat handover screen shall always offer its **Continue button** — it is the only way out of it. Two paths hide that button (the AI-turn overlay, and the multiplayer wait overlay) and nothing ever restored it: it survived on the scene's initial state alone. In a hotseat game **with an AI slot** that state is spent after the first AI turn, so from round two the handover screen came up with no way out and the game could not be played past round one. `_show_player_transition()` therefore sets `continue_button.visible = true` on the human branch, next to the label it already sets. Covered by `run_checks.sh` step `hotseat`, which plays three rounds with two humans AND an AI — the AI slot is what makes the case bite, two humans alone never hide the button — and asserts both that every handover is leavable and that the round counter actually advances, since a game stuck on round one would otherwise satisfy every other check by never getting anywhere. This also puts the FUT-46 hotseat chain (snapshot, restore, round resolution) under test, which `CLAUDE.md` had listed as playtest-only. | ✅ Done |

---

## Multiplayer / Networking (FUT-22)

> Architecture: Godot Headless server + Godot clients; WebSocket + JSON; authoritative server.
> Full concept: `FUT-22-KONZEPT.md`

### Architecture

| ID     | Requirement                                                                                           | Status |
|--------|-------------------------------------------------------------------------------------------------------|--------|
| MP-01  | Game logic (production, combat, rebellion, shields, stations) shall run exclusively on the server     | ✅ Done |
| MP-02  | The server shall be a Godot headless process (same codebase, `server_mode = true`)                   | ✅ Done |
| MP-03  | Communication shall use WebSocket + JSON over port 7778 (LAN-first, internet-upgradable)              | ✅ Done |
| MP-04  | Single-player shall remain fully playable without any network overhead (separate code path)           | ✅ Done |
| MP-05  | Game logic shall not be duplicated: the same `.gd` files run on server and client                    | ✅ Done |
| MP-06  | The `IGameBackend` abstraction shall allow the UI to switch between local and network play transparently | ✅ Done |

### Lobby & Session

| ID     | Requirement                                                                                           | Status |
|--------|-------------------------------------------------------------------------------------------------------|--------|
| MP-07  | The host shall create a game and receive a unique 4-letter game code                                  | ✅ Done |
| MP-08  | Other players shall join by entering the game code and server IP                                      | ✅ Done |
| MP-09  | The lobby shall show a live player list visible to all participants                                   | ✅ Done |
| MP-10  | Only the host (player 0) shall be able to start the game                                              | ✅ Done |
| MP-11  | Empty player slots shall be filled with AI opponents (tactic configurable, default: Balanced)         | ✅ Done |
| MP-12  | Each player receives a session token at join time for reconnect authentication                        | ✅ Done |

### Turn Flow (simultaneous)

| ID     | Requirement                                                                                           | Status |
|--------|-------------------------------------------------------------------------------------------------------|--------|
| MP-13  | All human players shall plan their turn simultaneously; no player waits for others to finish deciding | ✅ Done |
| MP-14  | The server shall accept `set_production` and `send_fleet` orders from each player during planning     | ✅ Done |
| MP-15  | Each `send_fleet`/`set_production` order shall be validated server-side before acceptance             | ✅ Done |
| MP-16  | Players shall submit their turn with an `end_turn` message; the server broadcasts a waiting indicator | ✅ Done |
| MP-17  | Once all players have submitted, the server shall resolve the turn (production → rebellion → fleets → combat) | ✅ Done |
| MP-18  | After resolution, the server shall send each player their FoW-filtered state and combat reports       | ✅ Done |

### Fog of War (server-side)

| ID     | Requirement                                                                                           | Status |
|--------|-------------------------------------------------------------------------------------------------------|--------|
| MP-19  | The server shall compute Fog of War per player before transmitting state                              | ✅ Done |
| MP-20  | Owned systems: full data sent. Visible (in scan range) but unowned: FoW data from system_memory       | ✅ Done |
| MP-21  | Remembered but out-of-range systems: last known snapshot included with `fow_remembered` flag          | ✅ Done |
| MP-22  | Unknown systems shall not be transmitted at all                                                       | ✅ Done |
| MP-23  | AI tactic of other players shall not be transmitted (set to NONE) to prevent cheating                | ✅ Done |

### AI on Server

| ID     | Requirement                                                                                           | Status |
|--------|-------------------------------------------------------------------------------------------------------|--------|
| MP-24  | AI opponents shall run exclusively on the server using the existing `AiController`                   | ✅ Done |
| MP-25  | AI orders shall be computed and applied automatically before each turn resolution                     | ✅ Done |
| MP-77  | AI/LLM decision gathering (MP-25) shall start as soon as a round begins — first turn, a resumed session, or right after the previous round resolves — rather than only once every human has submitted. `GameSession._start_ai_gathering()`/`_run_ai_gathering()` run this in the background (sequentially among AI/LLM slots, matching the single-slot LLM server); `_resolve_turn()` awaits the result, which is often already computed by the time all humans are done. Mirrors the SP-side prefetch principle (P-04a) for MP. The game state is frozen at start-of-round until orders are applied, so gathering earlier in wall-clock time reads the identical state — only the LLM HTTP latency now overlaps the human(s)' own decision time instead of being added after it | ✅ Done |
| MP-77a | The round-start gathering (MP-77) shall only run while **at least one human is connected** to the session. With nobody connected it is *deferred* — remembered (`_gathering_deferred`) and started on the first reconnect (`reconnect_player`) instead. This matters at server startup: `_restore_sessions()` resumes **every** saved game at once, and each restored session with an LLM slot would otherwise immediately fire one model call per player — for games nobody is playing, possibly before the model server is even up. Deferring is always safe: no round can resolve without a human anyway, `_resolve_turn()`'s fallback gathers inline should it ever happen, and the world stays frozen at the round boundary, so the later gather reads the identical state | ✅ Done |
| MP-26  | A disconnected human player's slot shall be taken over by a BALANCED AI until reconnect              | ✅ Done |

### Disconnect & Reconnect

| ID     | Requirement                                                                                           | Status |
|--------|-------------------------------------------------------------------------------------------------------|--------|
| MP-27  | A disconnected player shall be replaced by a BALANCED AI immediately so the game can continue        | ✅ Done |
| MP-28  | A reconnecting player shall authenticate with their session token and receive the current game state  | ✅ Done |
| MP-29  | All connected players shall be notified of disconnect and reconnect events                            | ✅ Done |
| MP-33  | If all human players are disconnected (and no reconnect window is active), the server shall keep the session alive for `ABANDON_TIMEOUT_SEC` seconds, then tear it down automatically | ✅ Done |
| MP-34  | The abandon timeout shall be configurable via the `--abandon-timeout=<seconds>` CLI argument (default: 300 s) | ✅ Done |
| MP-35  | Each disconnected human player shall be given a per-player reconnect window (default 60 s) during which AI plays their turns temporarily; after expiry AI permanently takes over the slot | ✅ Done |
| MP-36  | The per-player reconnect timeout shall be configurable via `--reconnect-timeout=<seconds>` (default: 60 s) | ✅ Done |
| MP-37  | The `player_disconnected` message shall include `reconnect_timeout` so clients can display the countdown | ✅ Done |
| MP-38  | When the reconnect window expires the server broadcasts `player_ai_takeover`; the waiting screen on connected clients updates accordingly | ✅ Done |
| MP-39  | A player whose reconnect window has expired (AI permanently in control) shall be rejected on reconnect attempt | ✅ Done |
| MP-40  | The abandon timer starts as soon as no human player is currently connected (disconnected players waiting for their reconnect window do not count); when a player reconnects the timer is cancelled | ✅ Done |
| MP-41  | The waiting screen shall display a live countdown for each player still in their reconnect window   | ✅ Done |
| MP-42  | The server shall support an `--inactivity-timeout=<s>` parameter (default 0 = disabled). If a connected human player does not submit their turn within this time they are kicked and AI takes over permanently | ✅ Done |
| MP-43  | On inactivity kick the server sends `{"type":"error","message":"kicked for inactivity"}` to the kicked peer, then broadcasts `player_disconnected` (reconnect_timeout=0) and `player_ai_takeover` to all remaining players | ✅ Done |
| MP-44  | Inactivity timers reset at game start and after each resolved turn; submitting end_turn cancels the timer | ✅ Done |
| MP-45  | Reconnecting mid-game (re)starts the inactivity timer for the reconnected player if they have not yet submitted | ✅ Done |

### Order Validation

| ID     | Requirement                                                                                           | Status |
|--------|-------------------------------------------------------------------------------------------------------|--------|
| MP-30  | The server shall reject orders that target systems not owned by the sending player                    | ✅ Done |
| MP-31  | The server shall reject `send_fleet` orders with more ships than available (including queued orders)  | ✅ Done |
| MP-32  | Rejected orders shall be reported to the client with a descriptive reason                             | ✅ Done |

### Security (Phase 2)

| ID     | Requirement                                                                                           | Status |
|--------|-------------------------------------------------------------------------------------------------------|--------|
| MP-46  | The server shall support TLS via `--tls-cert=<path>` and `--tls-key=<path>` CLI arguments; if both are provided it listens on `wss://`; otherwise plain `ws://` (LAN-compatible, backward-compatible) | ✅ Done |
| MP-47  | The host may set an optional game password at create time (`settings.password`); joining players must supply the matching password; wrong-password attempts are rejected with `{"type":"error","message":"wrong password"}`; reconnect via session token requires no password | ✅ Done |
| MP-48  | The server shall rate-limit per source IP: after `MAX_FAILED_ATTEMPTS` (10) failed credential attempts (wrong password or invalid token) within `ATTEMPT_WINDOW_SEC` (60 s), further connections from that IP are immediately rejected with `{"type":"error","message":"rate limited"}` and closed | ✅ Done |
| MP-49  | The server shall support a `--token-expiry=<seconds>` CLI argument (default 0 = disabled); when set, reconnect tokens from sessions resumed from save are rejected with `{"type":"error","message":"token expired"}` if the save timestamp is older than the configured duration | ✅ Done |

### Lobby UX & Token Management (Phase 3)

| ID     | Requirement                                                                                           | Status |
|--------|-------------------------------------------------------------------------------------------------------|--------|
| MP-50  | The lobby shall provide a "Secure (wss://)" checkbox next to the server address field; toggling it rewrites the scheme prefix in the URL field; typing `wss://` or `ws://` directly syncs the checkbox; the checkbox defaults to enabled when the client was launched with `--tls-cert` | ✅ Done |
| MP-51  | Each saved session token shall store the server URL it was issued from; the saved-games list shall only display entries whose stored server URL matches the currently configured server address; the list shall update live when the URL or Secure checkbox changes | ✅ Done |
| MP-52  | When the server is reachable and responds with `"no saved game with code …"` during a resume or reconnect attempt, the client shall automatically remove the corresponding token entry from its local store so stale entries do not persist in the saved-games list | ✅ Done |
| MP-53  | The "game already started" reconnect fallback during a join attempt shall only activate if the client received a `game_joined` response in the current session, and shall only use that session's own player token; this prevents multiple clients running from the same directory from accidentally claiming each other's player slots via the shared token file | ✅ Done |
| MP-54  | A new player may join a running game (`IN_PROGRESS`) if a human-configured slot was started as an AI placeholder (no human joined before game start); the server converts that slot from AI to human, issues a token, and sends `game_joined` + (deferred) `game_started` to the new client | ✅ Done |
| MP-55  | When all human players disconnect simultaneously, AI takeover is suspended (reconnect timers are cleared) and the abandon timer starts immediately; no turns are resolved while no human is connected; on reconnect the abandon timer is cancelled and reconnect timers are re-armed for any remaining disconnected players | ✅ Done |
| MP-56  | The lobby Join button auto-detects whether reconnect or a fresh join is needed: if a stored token exists for the entered game code the reconnect/load flow is used; otherwise a fresh `join_game` is sent; when the reconnect flow exhausts all tokens it falls through to a fresh `join_game` automatically; the separate "Resume Saved Game" button and code field are removed | ✅ Done |

### Cloud-Hosting (Phase 3)

| ID     | Requirement                                                                                           | Status |
|--------|-------------------------------------------------------------------------------------------------------|--------|
| MP-57  | The lobby shall display a "Use Public Server" button that auto-fills the server address field with `ServerConfig.PUBLIC_SERVER_HOST:PORT` and sets the Secure checkbox to `ServerConfig.PUBLIC_SERVER_TLS`; the button is hidden when `PUBLIC_SERVER_HOST` is empty | ✅ Done |
| MP-58  | At startup the server shall scan `user://mp_saves/` and restore any saved sessions found there; restored sessions immediately start their abandon timer so disconnected slots are taken over by AI; clients can reconnect via their stored token | ✅ Done |
| MP-59  | The server shall support a `--max-sessions=<n>` CLI argument (default 0 = unlimited); when the limit is reached, `create_game` requests are rejected with `{"type":"error","message":"server full"}` | ✅ Done |

### Combat Report Delivery (FUT-22 / FUT-28)

| ID    | Requirement                                                                                                                                                                             | Status  |
|-------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|---------|
| MP-60 | The server shall accumulate combat reports for disconnected players across all turns until the player reconnects and acknowledges receipt; reports are never discarded due to a new turn resolution | ✅ Done |
| MP-61 | After the client has dismissed all combat reports, it shall send a `reports_acked` message; the server clears the stored reports for that player upon receipt                          | ✅ Done |
| MP-62 | When AI permanently takes over a player's slot (reconnect timeout), the server shall discard any accumulated combat reports for that player                                             | ✅ Done |
| MP-63 | When a new human player joins a running game (mid-game join, MP-54), only the most recent turn's combat reports shall be delivered; reports from earlier turns (played by AI) are discarded after acknowledgement | ✅ Done |
| MP-64 | Human players shall be able to activate shield lines in multiplayer: `activate_shield` order sent via `NetworkClient` → validated in `game_session._validate_order` → applied via `_game._try_activate_shield` in `_apply_human_orders` | ✅ Done |
| MP-65 | Human players shall be able to place station build sites in multiplayer: `build_station` order (world position) sent via `NetworkClient` → validated at apply time → `_game._place_station_for_player` | ✅ Done |
| MP-66 | Human players shall be able to start battery construction on own operative stations in multiplayer: `build_station_battery` order (station id) sent via `NetworkClient` → validated at apply time | ✅ Done |
| MP-67 | AI patrol orders (I1) and intercept orders (J1) shall be applied in `game_session._apply_ai_orders`, mirroring the main.gd single-player handling | ✅ Done |
| MP-68 | `game_session._apply_ai_orders` shall pass `current_turn` to `AiController.execute_turn` to enable staggered coordinated attacks (K3) | ✅ Done |
| MP-69 | Fleet distance calculation in `game_session` shall use world-space positions (`source.position`, `_get_entity_world_pos`) instead of screen-space `global_position` | ✅ Done |
| MP-70 | A human player shall be able to reclaim a slot that was permanently taken over by AI (`ai_permanent = true`) via a fresh `join_game` (`reconnect_player()` itself flatly refuses an `ai_permanent` slot — its token is dead by then). `join_player` in `IN_PROGRESS` state considers such slots as available, **including slot 0 (the host)**: the slot search otherwise starts at slot 1 to stop a stranger grabbing the host identity while the host is still genuinely reconnectable, but once `ai_permanent` is true there is no more "still reconnectable" left to protect, and reconnect being flatly refused means slot 0 would otherwise have no way back in at all short of a full server restart (found live 2026-07-24: the host was locked out of their own game until the server was restarted, which silently drops `ai_permanent` since `resume_from_save()` doesn't persist it). The existing `_players` entry is updated in place (new `peer_id`, new `token`, `ai_permanent` cleared, `orders_submitted` preserved if AI already submitted for the current turn). **[#59]** The name-uniquing on this path shall EXCLUDE the slot being reclaimed (`_unique_player_name(name, target_slot)`): the slot still carries its old name at that moment, so rejoining under the name you already had collided with yourself and returned a suffixed name ("Player 2" → "Player 2 2"), compounding over repeated takeover/reclaim cycles. The game state is converted back to human (`is_ai = false`) and a `game_started` snapshot is sent to the rejoining player. | ✅ Done |
| MP-71 | `send_fleet` orders shall support **stations** as source and/or target (entity IDs ≥ `STATION_ID_OFFSET`), not only systems: `game_session._validate_send_fleet` / `_apply_send_fleet` resolve the source as a system or an own operative station (debiting that garrison incl. carriers), accept any system/station target (`_get_entity_world_pos != ZERO`), and the shared main.gd arrival loop routes station-targeted fleets. This enables launching carriers and reinforcing/attacking stations in multiplayer. | ✅ Done |
| MP-72 | The per-turn order queue (`game_session.handle_message`) shall enqueue `build_station`, `build_station_battery`, `build_station_carrier` and `activate_shield` (previously these had apply+validate handlers but were missing from the queue match and were silently dropped, leaving MP-64/MP-65/MP-66 non-functional). | ✅ Done |
| MP-73 | Human players shall be able to dispatch **patrol** and **intercept** fleets in multiplayer: `patrol`/`intercept` orders sent via `NetworkClient` (`send_patrol`/`send_intercept`, source system + free-space point + ship counts) → enqueued in `handle_message` → validated (`_validate_patrol_intercept`: own system, non-empty) → applied via `_apply_patrol` / `_apply_intercept` (counts clamped to garrison; intercept uses the EF-20a boosted travel time). The client fleet is optimistic and reconciled by the next server state. | ✅ Done |
| MP-76 | Human players shall be able to use all **carrier (FUT-38) actions** in multiplayer: `park_carrier` and `reload_carrier` (from a system/station, like `send_fleet` with `is_parked`/`is_reload`); `carrier_dispatch` (mode 0 = send whole carrier to a target system, mode 1 = launch cargo fighters only) and `carrier_repark` operate on an existing **held** carrier, which the server resolves by its hold-point waypoint (`_find_held_carrier_at(player_id, point)`). Apply reuses the shared main.gd functions (`_dispatch_carrier_to_system` / `_launch_fighters_to_system` / `_repark_carrier`, server-safe because `_update_fog_of_war` has a `server_mode` branch). Free-space waypoints already serialize (`Fleet.to_dict`, additive). The client is optimistic and reconciled by the next server state. | ✅ Done |
| MP-75 | Human players shall be able to activate **shield lines involving a station** (station↔system and station↔station) in multiplayer: the mixed `StationController.try_activate_shield_mixed_*` send `activate_shield(entity_a, entity_b)` with entity IDs (station = `id + STATION_ID_OFFSET`); the server resolves both endpoints as a system **or** station via `main._activate_shield_by_entities` and dispatches to the matching `_try_activate_shield` / `_try_activate_shield_mixed_*`; `_validate_activate_shield` is entity-aware (`_get_entity_owner`). Fixes a latent bug where the shield functions checked ownership against `current_player` (never set server-side → stayed 0), so even system↔system shields (MP-64) only worked for player 0; the apply now sets `current_player` to the acting player for the activation (save/restore). | ✅ Done |
| MP-74 | Human players shall be able to set **standing orders** (Daueraufträge) in multiplayer: the client pushes its full per-player list via `set_standing_orders` (`send_standing_orders`, sent after every create/edit/delete/instant change, `_sync_standing_orders_mp`); the server (`_handle_set_standing_orders`, only while the player has not submitted) sanitises and replaces `game.standing_orders[player_id]`. Standing orders are persistent config (not a per-turn queued order); they execute server-side in `_execute_standing_orders` during turn resolution (which prunes orders whose source is no longer owned). In MP only the server executes them (no client double-dispatch). **Gift Fleet** needs no separate wiring — it is a client UI mode that sends to an allied system via the `send_fleet` chain (MP-71). | ✅ Done |

### Game Browser (FUT-25)

| ID    | Requirement                                                                                                                                                                             | Status  |
|-------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|---------|
| GB-01 | The server shall respond to an unauthenticated `list_games` request with a `game_list` message containing all sessions that are explicitly public (`_public == true`) and in LOBBY state; IN_PROGRESS and FINISHED sessions are never included | ✅ Done |
| GB-02 | Each entry in `game_list` shall contain: `game_code`, `state`, `password_protected`, `open_human_slots`, `total_human_slots`, `players` (names) and the game settings (`galaxy_size`, `combat_balance`, `fow`, `victory`, `slow_mode`) | ✅ Done |
| GB-03 | The server shall enforce an IP-based cooldown of 2 seconds between `list_games` requests; excess requests shall receive an `error` response (`"list_games rate limited"`) and shall not count as auth errors | ✅ Done |
| GB-04 | The lobby shall contain a "Browse Open Games" toggle that reveals a collapsible panel; on open the game list is fetched from the configured server immediately | ✅ Done |
| GB-05 | Each row in the browse view shall display all relevant parameters in full before joining: game code, password indicator, slow-mode indicator, state, player count (current/total), player names, galaxy size, combat balance, fog of war (on/off), and victory condition; the Join button is only active when `open_human_slots > 0` | ✅ Done |
| GB-06 | Clicking "Join" in a browse row shall fill in the game code field and start the standard join flow; for password-protected games the password field shall receive focus | ✅ Done |
| GB-07 | A "Refresh" button in the browse panel shall reload the game list; a client-side debounce of 1 second prevents rapid consecutive requests | ✅ Done |
| GB-08 | The CreatePanel shall contain a "Public game" checkbox; only when checked is the game included in the game browser list; default is unchecked (private) | ✅ Done |
| GB-09 | The server shall close a public lobby automatically if the game has not started within a configurable timeout: 30 minutes for real-time games (default), 7 days for slow-mode games (default); private lobbies have no timeout; the timer starts at creation and is cancelled only when the game starts; it is unaffected by players joining or leaving | ✅ Done |

### Wire Protocol — Message Catalogue

> The behaviour of these messages is specified in the sections above (MP-xx, CH-xx, AL-xx, GB-xx, SM-xx).
> This section is the **contract**: which messages exist, in which direction they travel, and what they
> carry — so a client can be implemented from the requirements rather than by reading the server.

| ID     | Requirement | Status |
|--------|-------------|--------|
| NET-01 | Every message shall be a JSON object with a `type` field, sent as a WebSocket text frame. An unknown type is ignored with a server-side warning, never a disconnect. | ✅ Done |
| NET-02 | The server shall route by connection state: `list_games`, `create_game`, `join_game`, `reconnect` and `load_game` are handled by the server process itself; every other message is forwarded to the `GameSession` of the game the peer belongs to. A peer that belongs to no game receives `{"type":"error","message":"not in a game"}`. | ✅ Done |
| NET-03 | **Client → server, session layer** (each carries the `protocol` handshake field, NET-13): `list_games`; `create_game` {player_name, settings}; `join_game` {game_code, player_name, password}; `reconnect` {token}; `load_game` {game_code}; `start_game` (host only). | ✅ Done |
| NET-04 | **Client → server, per-turn orders** — all validated and queued identically, applied at resolution: `set_production` {system_id, mode}; `send_fleet` {source, target, fighters, bombers, raid, …}; `patrol` {source, waypoint, fighters, bombers, cyclic}; `intercept` {source, point, fighters, bombers}; `park_carrier` {source, point, fighters, bombers, carriers}; `reload_carrier` {source, point, fighters}; `carrier_dispatch` {point, target, mode}; `carrier_repark` {point, new_point}; `activate_shield` {system_a, system_b}; `build_station` {position}; `build_station_battery` {station_id}; `build_station_carrier` {station_id}. Adding an order type requires all three of client send, queue match and apply/validate — a type missing from the queue match is silently dropped (MP-71/MP-72). | ✅ Done |
| NET-05 | **Client → server, turn and session control:** `set_standing_orders` {orders} (persistent config, replaces the server's list — not a per-turn order); `end_turn`; `retract_turn` (slow mode); `reports_acked` (clears the stored combat reports for that player). | ✅ Done |
| NET-06 | **Client → server, chat and diplomacy:** `chat_send` {text, recipient_id, anonymous}; `alliance_negotiate` {partner_id, notice_rounds, terms}; `alliance_set_logistics` {negotiation_id, sources, target}; `alliance_approve` {negotiation_id}; `alliance_cancel_negotiation` {negotiation_id}; `alliance_terminate` {alliance_id}. | ✅ Done |
| NET-07 | **Server → client, session layer:** `game_joined` {player_id, token, game_code}; `game_loaded` {game_code}; `game_list` {games}; `lobby_state` {slots, game_code, game_settings}; `lobby_closed` {reason}; `game_started`; `error` {message}. | ✅ Done |
| NET-08 | **Server → client, turn cycle:** `game_state_update` {state} (fog-of-war-filtered per recipient); `turn_resolved` {state, combat_reports, eliminated?}; `waiting_for_players` {ready, missing, slow_mode?, deadline_unix?}; `combat_reports` {reports} (reconnect/join delivery); `order_accepted` {order}; `order_rejected` {reason, order} — sent for a failed validation AND for any order arriving after that player submitted (`reason` = "turn already submitted"), never dropped silently, and the client must surface it: the local board applies orders optimistically, so silence leaves the sender looking at a fleet no one else can see (#57); `game_over` {winner_id, winner_name, co_winner}. | ✅ Done |
| NET-09 | **Server → client, presence:** `player_disconnected` {player_id, reconnect_timeout}; `player_reconnected` {player_id}; `player_ai_takeover` {player_id}. | ✅ Done |
| NET-10 | **Server → client, chat and diplomacy:** `chat_message` {sender_id, sender_name, recipient_id, text, turn, ts, anonymous, seq, read}; `chat_history` {messages} (already filtered to what this player may see); `alliance_event` {event, …ids}, where `event` is one of `negotiation_changed`, `negotiation_approved`, `negotiation_expired`, `negotiation_failed`, `negotiation_cancelled`, `formed`, `termination_notice`, `dissolved` (AL-27). | ✅ Done |
| NET-11 | Every state message shall be **personalised**: `game_state_update` and `turn_resolved` carry the recipient's fog-of-war-filtered state, `chat_history` only messages that player may see, and alliance events their own `partner_id` perspective. The server never broadcasts an unfiltered state. | ✅ Done |
| NET-12 | The client shall expose each server message as a typed signal rather than requiring consumers to parse `type` themselves; the raw `message_received` signal remains available for the untyped path. | ✅ Done |
| NET-13 | Every session-layer message (`list_games`, `create_game`, `join_game`, `reconnect`, `load_game`) shall carry `protocol: PROTOCOL_VERSION`, and the server shall reject any mismatch **before routing** with `{"type":"error","message":"protocol version mismatch: server N, client M"}` — no "update the X" verdict from the server, since it can't know from a version number alone whether the client or the server itself is the outdated side. The client localizes the message and adds the correct direction (`_localize_server_error()`: client outdated if `client < server`, server outdated if `client > server`). A missing field counts as version 0, so a build predating the handshake is rejected too. Checking these five types covers every entry path: an in-session message can only arrive after one of them was accepted. | ✅ Done |
| NET-14 | `PROTOCOL_VERSION` **must be incremented on any change to the message catalogue** — a new, renamed or removed message type, a new required field, or a changed field meaning. There is deliberately **no backward compatibility** and no per-feature negotiation: an outdated client is rejected at connect time, which is the honest outcome and keeps the catalogue (NET-03 – NET-10) a single-version contract. | ✅ Done |
| NET-15 | **Heartbeat:** the server sends every connected peer `{"type":"ping"}` (server → client) every `--heartbeat-interval` seconds (default `HEARTBEAT_INTERVAL_SEC_DEFAULT`); the client replies `{"type":"pong"}` (client → server) immediately on receipt. A peer with no pong for `--heartbeat-timeout` seconds (default `HEARTBEAT_TIMEOUT_SEC_DEFAULT`) is closed and treated exactly as a normal disconnect (`on_player_disconnected`), so the existing reconnect-window / AI-takeover / abandon-timer machinery (MP-26 – MP-34) engages the same way it would for a clean close. Without this, a connection that never reaches `WebSocketPeer.STATE_CLOSED` on its own — a backgrounded or killed browser tab, or a network path that silently drops packets without a clean close frame or TCP reset — leaves its game slot "connected" forever, since none of those timers ever start. Added in `PROTOCOL_VERSION` 2 (NET-14): an older client would never reply to a ping it doesn't recognise and would be silently timed out instead of cleanly rejected at connect. | ✅ Done |

---

## Save / Load (FUT-01)

> Phase 1: single-player. Phase 2: multiplayer server-side. Full concept: `FUT-01-KONZEPT.md`

### File Format & Versioning

| ID    | Requirement                                                                                                   | Status |
|-------|---------------------------------------------------------------------------------------------------------------|--------|
| SL-01 | Save files shall use a JSON envelope with fields `save_version`, `game_version`, `timestamp`, `slot_name`, and `state` | ✅ Done |
| SL-02 | `save_version` shall be a standalone integer constant in `ship_types.gd`, independent of the game version; it shall only be incremented for incompatible format changes (renamed/removed fields, restructured data, re-numbered enums) | ✅ Done |
| SL-03 | Purely additive changes (new optional fields with defaults) shall not require a version increment              | ✅ Done |
| SL-04 | `MIN_SUPPORTED_SAVE_VERSION` shall define the oldest version that can be migrated; saves older than this shall be rejected with an error | ✅ Done |
| SL-05 | Saves with `save_version` greater than the current `SAVE_VERSION` shall be rejected with an error             | ✅ Done |
| SL-06 | A `SaveMigrator` class shall chain-migrate save files from any supported version up to the current `SAVE_VERSION` (v → v+1 → … → SAVE_VERSION); each step is an isolated function | ✅ Done |

### Slots

| ID    | Requirement                                                                                                   | Status |
|-------|---------------------------------------------------------------------------------------------------------------|--------|
| SL-07 | The game shall maintain 6 save slots: one auto-save and five manually named slots, stored under `user://saves/` | ✅ Done |
| SL-08 | The game shall automatically save to the auto-save slot after every full round (all players have taken their turn) in single-player mode | ✅ Done |
| SL-09 | The auto-save slot shall not be writable via the manual save dialog                                           | ✅ Done |

### UI

| ID    | Requirement                                                                                                   | Status |
|-------|---------------------------------------------------------------------------------------------------------------|--------|
| SL-10 | An in-game "Save" button in the TopBar shall open a save dialog showing all six slots with turn number and date/time (or "[empty]" for vacant slots) | ✅ Done |
| SL-11 | A "Load Game" button on the setup screen shall open a load dialog; empty slots shall be disabled              | ✅ Done |
| SL-12 | The ESC key shall close the save/load dialog without taking any action                                        | ✅ Done |

### Restore Behaviour (Single-Player)

| ID    | Requirement                                                                                                   | Status |
|-------|---------------------------------------------------------------------------------------------------------------|--------|
| SL-13 | Loading a save shall fully restore all game state: players, star systems, fleets, stations, shield lines, standing orders, system memory, and current turn/player. This also includes the full **diplomacy** state (alliances, negotiations, and their sequence counters — saved in the envelope) and the **chat log** (`_chat_messages`, saved in the envelope; the chat UI is refreshed on load) | ✅ Done |
| SL-13a | Each player's `llm_persona` shall be persisted (`Player.to_dict`) and restored so an LLM player keeps its character (system prompt / behaviour / name) across save/load. Old saves without the field default to empty (round-robin re-assignment) | ✅ Done |
| SL-13b | Per-round AI decisions (the `_llm_prefetch` cache) are **not** serialized (they may contain non-JSON `Vector2` waypoints and can be mid-flight/async). On load, `_llm_prefetch` is cleared and the round is re-prefetched on the restored start-of-round state via the player transition: the heuristic recompute is deterministic; an LLM re-runs its decision (with the restored persona) | ✅ Done |
| SL-14 | After loading, the player-transition screen shall appear for the restored current player, as if the turn were just starting | ✅ Done |

### Multiplayer Server-Side Save (Phase 2)

| ID    | Requirement                                                                                                   | Status |
|-------|---------------------------------------------------------------------------------------------------------------|--------|
| SL-15 | The server shall automatically save the full game state to `user://mp_saves/<game_code>.json` after each resolved turn | ✅ Done |
| SL-16 | The server shall save the game state immediately before tearing down an abandoned session (abandon timeout) | ✅ Done |
| SL-17 | Multiplayer save files shall include an `mp_player_tokens` field mapping player_id to session token, enabling authenticated session resumption | ✅ Done |
| SL-18 | The client shall persist the session token and player_id for each game to `user://mp_tokens.json` when the game is joined, so sessions can later be resumed | ✅ Done |

### Multiplayer Session Resumption (Phase 2)

| ID    | Requirement                                                                                                   | Status |
|-------|---------------------------------------------------------------------------------------------------------------|--------|
| SL-19 | A client shall be able to request session resumption by sending `{"type": "load_game", "game_code": "ABCD"}` to the server | ✅ Done |
| SL-20 | The server shall validate the save file, create a new `GameSession`, restore the game state via `SaveMigrator`, and reply with `{"type": "game_loaded", "game_code": "ABCD"}` | ✅ Done |
| SL-21 | After receiving `game_loaded`, the client shall look up its saved token and send a `reconnect` message to authenticate and receive the current game state | ✅ Done |
| SL-22 | The server shall send `game_started` (not `game_state_update`) for the first-ever reconnect to a resumed session, so the client lobby creates a `NetworkGameBackend` and transitions to the game UI | ✅ Done |
| SL-23 | In a resumed session, all original human players shall be marked disconnected at startup; the server shall start the abandon timer immediately and cancel it when any player reconnects | ✅ Done |
| SL-24 | The lobby shall expose a "Resume Saved Game" input (game code + button) on the connect panel for session resumption | ✅ Done |

---

## Slow Mode / Play-by-Mail (FUT-28)

> Extension of FUT-22 multiplayer: turns resolve at a fixed daily UTC time instead of when all players submit.
> Players may adjust orders freely until the deadline and retract a prior submission at any time.
> Implementation: `game_session.gd` (server), `multiplayer_lobby.gd` (lobby UI), `main.gd` (client UI).

### Turn Flow (Slow Mode)

| ID    | Requirement                                                                                                                                             | Status  |
|-------|---------------------------------------------------------------------------------------------------------------------------------------------------------|---------|
| SM-01 | In slow mode the server shall **never** resolve the turn early, even when all human players have submitted their orders                                  | ✅ Done |
| SM-02 | In slow mode each turn shall resolve automatically once the configured UTC deadline has passed                                                           | ✅ Done |
| SM-03 | The server shall compute the next deadline as the next occurrence of the configured UTC hour that is at least `SLOW_MIN_DEADLINE_LEAD_SEC` (1 h) in the future | ✅ Done |
| SM-04 | If the next occurrence of the configured UTC hour would fall within the minimum lead window, the deadline shall be pushed 24 hours forward               | ✅ Done |
| SM-05 | When the deadline passes, the server shall auto-submit any outstanding orders for players who have not yet submitted (using whatever orders they have placed so far) and then resolve the turn | ✅ Done |
| SM-06 | After each resolved turn the server shall recalculate the next deadline using the same algorithm (SM-03/SM-04)                                          | ✅ Done |

### Lobby Configuration

| ID    | Requirement                                                                                                                                             | Status  |
|-------|---------------------------------------------------------------------------------------------------------------------------------------------------------|---------|
| SM-07 | The game host shall be able to toggle slow mode in the multiplayer lobby before starting the game (default: off / real-time)                            | ✅ Done |
| SM-08 | When slow mode is enabled, the lobby shall show a UTC turn-hour selector (selectable values: 0, 3, 6, 9, 12, 15, 18, 20, 21, 22, 23; default: 23)      | ✅ Done |
| SM-09 | When slow mode is enabled, the lobby shall show an AI-takeover duration selector (selectable values: 24 h, 48 h, 72 h, 7 days; default: 48 h)          | ✅ Done |
| SM-10 | When slow mode is disabled the turn-hour and AI-takeover controls shall be hidden                                                                       | ✅ Done |
| SM-11 | The slow mode settings (`slow_mode`, `slow_turn_hour`, `slow_ai_takeover_hours`) shall be transmitted to the server in the `create_game` settings dict  | ✅ Done |

### Order Retraction

| ID    | Requirement                                                                                                                                             | Status  |
|-------|---------------------------------------------------------------------------------------------------------------------------------------------------------|---------|
| SM-12 | In slow mode a player shall be able to retract a prior submission at any time before the deadline                                                       | ✅ Done |
| SM-13 | On receipt of a `retract_turn` message the server shall clear the player's submitted flag and pending orders, restart the player's inactivity timer, and broadcast an updated `waiting_for_players` status | ✅ Done |
| SM-14 | The client shall send `{"type":"retract_turn"}` to the server when the player chooses to retract                                                        | ✅ Done |

### Disconnect & Abandon (Slow Mode)

| ID    | Requirement                                                                                                                                             | Status  |
|-------|---------------------------------------------------------------------------------------------------------------------------------------------------------|---------|
| SM-15 | In slow mode the session abandon timer shall never trigger; the game shall continue indefinitely even when all players are disconnected                 | ✅ Done |
| SM-16 | In slow mode a disconnected player's reconnect window shall use `slow_ai_takeover_sec` instead of `reconnect_timeout_sec`; after expiry AI permanently takes over the slot | ✅ Done |
| SM-17 | The existing per-player inactivity timer (`--inactivity-timeout`) remains active in slow mode for connected players who have not yet submitted          | ✅ Done |

### Client UI (Slow Mode)

| ID    | Requirement                                                                                                                                             | Status  |
|-------|---------------------------------------------------------------------------------------------------------------------------------------------------------|---------|
| SM-18 | In slow mode the End Turn button shall be labelled "Submit Orders" before submission and "Retract Orders" after submission                              | ✅ Done |
| SM-19 | In slow mode the waiting / transition screen shall not appear after the player submits; the player remains on the game map and can continue to view or retract | ✅ Done |
| SM-25 | The SM-19 non-blocking wait shall also apply to NORMAL (non-slow) MP mode once the local player has submitted: the full-screen transition overlay shall not appear (its purpose — hiding the current player's move from local rivals — is specific to SP hotseat and does not apply over the network); status is shown compactly in the turn label instead (`_mp_waiting_lock`/`_update_mp_waiting_label`). Unlike SM-19 (where orders can still be freely edited/retracted before the deadline), normal mode's submission is final for the round, so map actions that would CHANGE game state are blocked while read-only interactions keep working: single-click select/info on systems and stations, hover, pan/zoom, the chat panel, the diplomacy panel, and the Abort-game button remain usable; double-click action panels, right-click send, the Build Station and Standing Orders toolbar buttons, patrol/order-arrow double-click edits, and the carrier panel's action buttons (Repark/Send/Launch — the panel itself stays viewable) are blocked. **[#57]** Blocking the ENTRY points is not sufficient on its own: a panel opened before the submission stays on screen with live buttons, and touch tap-to-send needs no mode at all — only a selected source, and selection stays deliberately allowed. Therefore (a) every handler that issues an order checks `_orders_locked()` itself, (b) `_cancel_all_action_modes()` closes every order-issuing PANEL (send, action, station, patrol, carrier, order-config) alongside cancelling the modes, and (c) the touch tap-to-send path falls through to plain selection while locked. This matters because a leaked order does not merely no-op: the local board mutates optimistically before the backend call while the server rejects it, so the sender sees a fleet nobody else — including an ally — can see, until the next snapshot silently reverts it. Any mode the player was still mid-flow in is force-cancelled the moment the wait begins. A genuine mid-round disconnect (reconnect countdown active) still uses the original full-screen overlay, since that is a more disruptive event than routine waiting | ✅ Done |
| SM-20 | While a slow-mode deadline is active the turn label shall display the remaining time in the format "Turn: N \| Xh YYm left"                            | ✅ Done |
| SM-21 | The deadline countdown shall refresh every 60 seconds                                                                                                   | ✅ Done |
| SM-22 | After turn resolution the client shall reset the submitted state and revert the button label to "Submit Orders"                                         | ✅ Done |

### Persistence (Slow Mode)

| ID    | Requirement                                                                                                                                             | Status  |
|-------|---------------------------------------------------------------------------------------------------------------------------------------------------------|---------|
| SM-23 | The server shall persist slow mode settings (`slow_turn_hour`, `slow_ai_takeover_hours`) and the current deadline (`turn_deadline_unix`) in the multiplayer save file after each resolved turn | ✅ Done |
| SM-24 | When resuming a saved slow-mode session, if the stored deadline has already passed, the server shall recalculate the next deadline using the standard algorithm (SM-03/SM-04) | ✅ Done |

---

## Android Port (FUT-23)

> **Status 2026-07-29 — the touch layer is to be REBUILT from scratch.** What follows is therefore a
> record of the shipped behaviour, not a design commitment: it is the baseline the rebuild argues
> against when deciding what to keep, change or drop. Requirements marked ✅ describe the build in
> hand, and are not a promise that the new one will work the same way. The **build/export** part
> (AN-20 – AN-24) is a different matter — an APK is produced and signed the same way regardless of
> how touch input works, so that half carries over unchanged.

### Touch Controls

| ID | Requirement | Status |
|----|-------------|--------|
| AN-01 | Tap on a star system selects it (equivalent to mouse click) | ✅ Phase 1 |
| AN-02 | Double-tap on a star system opens the send-fleet dialog (equivalent to double-click) | ✅ Phase 2 |
| AN-03 | Tap on empty space deselects the current selection | ✅ Phase 1 |
| AN-04 | Pinch gesture zooms the map in/out | ✅ Phase 3 |
| AN-05 | Two-finger drag pans the map | ✅ Phase 3 |
| AN-06 | Single-finger drag on empty space also pans the map (no selection active) | ✅ Phase 4 |
| AN-07 | Long-press on a star system shows a context tooltip with system details | ✅ Phase 2 |
| AN-08 | All existing mouse/keyboard interactions remain functional (desktop unchanged) | ✅ Phase 1 |
| AN-09 | Long-press replaces double-click in touch mode (e.g. open send-fleet dialog, order patrol return); double-tap remains as fallback | ✅ Phase 2 |
| AN-31 | A dashed border shall be drawn around the whole universe for orientation, on every platform (desktop, touch, web). It shall span the FULL universe regardless of Fog of War — computed from the deterministic generation bounds (`UniverseGenerator.generation_bounds()`: ProjectSettings viewport size + `MAP_EDGE_MARGIN`, identical to the bounds `_generate_universe()` actually placed systems within), not from the client's currently-known `systems` array, which under MP+FoW only holds visible/remembered systems and would otherwise shrink the border to the scouted area | ✅ Done |

### UI Scaling & Layout

| ID | Requirement | Status |
|----|-------------|--------|
| AN-10 | All buttons and interactive elements meet a minimum touch target size of 48 × 48 dp | ✅ Phase 5 |
| AN-11 | Font sizes scale with screen DPI so text is legible on small screens | ✅ Phase 5 |
| AN-12 | HUD panels (top bar, bottom bar, send panel) reflow or resize for narrow screens (< 600 dp width) | ✅ Phase 5 |
| AN-13 | Combat report screen and setup screen are fully operable with touch only | ✅ Phase 5 |
| AN-14 | Multiplayer lobby (join/create panels) is fully operable with the on-screen keyboard | ✅ Phase 5 |
| AN-15 | The game detects touch capability at runtime (`DisplayServer.is_touchscreen_available()`) and activates touch mode accordingly; desktop layout unchanged | ✅ Phase 1 |

### Build & Export

| ID | Requirement | Status |
|----|-------------|--------|
| AN-20 | `build_android.sh` script exports a release APK using Godot's Android export preset | ✅ Phase 6 |
| AN-21 | The Android export preset configures `min_sdk_version = 24`, `target_sdk_version = 35` | ✅ Phase 6 |
| AN-22 | Release APK is signed with a release keystore (path/alias configurable via environment variables) | ✅ Phase 6 |
| AN-23 | The APK includes only the client scene (`main.tscn`); the server binary is Linux-only | ✅ Phase 6 |
| AN-24 | `AndroidManifest` declares `INTERNET` permission for multiplayer WebSocket connections | ❌ **NOT met** — verified 2026-07-29 against both built APKs (`exports/wrs.apk`, `wrs_debug.apk`, April build): the manifest declares `android.permission.DUMP` and nothing else. `export_presets.cfg` holds two contradictory keys for the Android preset — `permissions/internet=false` (the one Godot reads) beside `package/permissions/internet=true` (apparently ignored). Multiplayer therefore cannot open a socket on Android. See ToDo #92 |

### Map & Rendering Polish

| ID | Requirement | Status |
|----|-------------|--------|
| AN-25 | The Fog of War and enemy-scan overlay textures stay correctly aligned with the star systems after any pan or zoom gesture, without being regenerated each frame | ✅ Phase 7 |
| AN-26 | The map cannot be panned completely off-screen; at least 80 px of the system bounding box always remains visible | ✅ Phase 8 |
| AN-27 | Double-tap on empty map space zooms to fit all systems in the viewport; the game also auto-fits on start and load in touch mode | ✅ Phase 8 |
| AN-28 | All touch hit-tests (tap, double-tap, long-press, drag-begin) use world-space coordinates and are correct at every zoom level | ✅ Phase 8 |
| AN-29 | Station placement mode can be confirmed by tap in touch mode (equivalent to mouse-click) | ✅ Phase 8 |
| AN-30 | The Android APK is locked to landscape orientation; portrait mode is not supported as the UI layout assumes a wide (1920×1080) viewport | ✅ Done |

---

## In-Game Chat (FUT-27)

> Concept document: `FUT-27-KONZEPT.md`
> Implementation phases: 1 = Hotseat 1:1 (done), 2 = MP Global, 3 = MP 1:1, 4 = Lobby, 5 = Mobile input.

### General / Shared

| ID     | Requirement                                                                                                                          | Status |
|--------|--------------------------------------------------------------------------------------------------------------------------------------|--------|
| CH-01  | Chat shall be available whenever at least two human (non-AI) players are in the same game (Hotseat or Multiplayer)                   | ✅ Phase 1 |
| CH-02  | Each chat message shall carry: `sender_id`, `sender_name`, `recipient_id` (−1 = global), `text`, `turn`, `ts` (Unix timestamp), `anonymous` (bool) | ✅ Phase 1 |
| CH-03  | Messages shall be limited to `CHAT_MAX_LENGTH` characters; the UI shall show a live character counter and reject empty or oversized messages | ✅ Phase 1 |
| CH-04  | A **C-button** in the top bar shall toggle the chat panel; the button shall glow cyan (`BTN_ACTIVE`) when there are unread messages    | ✅ Phase 1 |
| CH-05  | The chat panel shall be a collapsible overlay (~330 px wide, full viewport height, right-aligned) that lies above the HUD without affecting game layout | ✅ Phase 1 |
| CH-06  | All chat UI strings (button label, panel title, placeholder, recipient label, send button, "no recipients" info) shall be localized via `UiStrings.t(key)` / `_t(key)` | ✅ Phase 1 |
| CH-07  | The C-button and chat panel shall be hidden automatically when no valid chat context exists (e.g., single-player, all-AI game, setup screen) | ✅ Phase 1 |
| CH-08  | The chat panel shall close and `_chat_has_unread` shall be reset to `false` each time the player opens it                            | ✅ Phase 1 |
| CH-09  | Pressing Enter in the message input field shall send the message (same as pressing the Send button)                                  | ✅ Phase 1 |

### Hotseat — 1:1 Sealed Messages (Phase 1)

| ID     | Requirement                                                                                                                          | Status |
|--------|--------------------------------------------------------------------------------------------------------------------------------------|--------|
| CH-10  | In Hotseat mode the chat shall offer **1:1 private messages only**; a Global Chat tab shall not be shown (players in the same room can speak directly) | ✅ Done |
| CH-11  | Messages in Hotseat are **sealed** (`sealed: true`) when created; they are not visible to the recipient until the recipient's own turn begins | ✅ Done |
| CH-12  | When a human player's turn begins (`_on_continue_pressed`), all sealed messages addressed to that player shall be unsealed (`sealed: false`) and the C-button shall glow cyan | ✅ Done |
| CH-13  | The chat panel shall close automatically when the player-transition screen is shown, preventing the outgoing player from reading the next player's unsealed messages | ✅ Done |
| CH-14  | The **recipient selector** shall list all other human, non-eliminated players by name as toggle buttons; it shall show no buttons if no valid recipient exists | ✅ Done |
| CH-15  | The message list shall display only the conversation between the current player and the currently selected recipient (sent + unsealed received messages) | ✅ Done |
| CH-16  | The message list shall auto-scroll to the latest message whenever new messages are displayed or the panel is opened                   | ✅ Done |
| CH-17  | The recipient selection shall persist across panel open/close cycles within the same player's turn; it shall re-populate correctly after player transitions | ✅ Done |
| CH-18  | Chat history (`_chat_messages`) shall be cleared when a new game starts (`_start_game`)                                              | ✅ Done |
| CH-19  | Chat state (`_chat_messages`, `_chat_has_unread`) shall not be saved or restored by the save/load system in Phase 1 (chat is ephemeral per session) | ✅ Done (by omission) |

### MP Global Chat (Phase 2)

| ID     | Requirement                                                                                                                          | Status |
|--------|--------------------------------------------------------------------------------------------------------------------------------------|--------|
| CH-20  | In Multiplayer mode the chat panel shall have a **Global** tab visible to all players                                                | ✅ Phase 2 |
| CH-21  | A client shall send a `chat_send` WebSocket message to the server; the server shall broadcast a `chat_message` to all connected players (or route it to a single recipient for 1:1) | ✅ Phase 2 |
| CH-22  | The server shall validate every incoming chat message: non-empty text, length ≤ `CHAT_MAX_LENGTH`, sender must be a participant of the game | ✅ Phase 2 |
| CH-23  | The server (`game_session.gd`) shall maintain a `_chat_history: Array[Dictionary]` capped at `CHAT_HISTORY_MAX` messages (FIFO); on join or reconnect a filtered history batch (`chat_history`) shall be sent containing only messages visible to that player (global messages and 1:1 messages where the player is sender or recipient) | ✅ Phase 2 |
| CH-34  | When the server echoes the sender's own message back as a `chat_message`, the client shall store it with `read = true` and shall not trigger the unread indicator | ✅ Phase 2 |
| CH-35  | When a global `chat_message` from another player arrives and the chat panel is open with the Global recipient selected, the message list shall refresh immediately without user interaction | ✅ Phase 2 |
| CH-36  | When a global `chat_message` from another player arrives and the panel is closed or a non-global recipient is selected, `_chat_has_unread` shall be set to `true` and the C-button shall glow cyan | ✅ Phase 2 |
| CH-37  | Each message in a `chat_history` batch carries a `read` flag set by the server: `true` if the player already received the message while connected, `false` if it arrived while they were offline; the client trusts this flag without override | ✅ Phase 2 |
| CH-43  | The server shall assign a monotonic `seq` number to every chat message and track `last_chat_seq` per player (updated on each delivery to a connected player); this enables correct `read` flags in history batches and survives server restarts via the MP save file | ✅ Phase 2 |
| CH-40  | The server shall persist `_chat_history` in the MP save file after every chat message (not only on turn resolution); on server restart the history shall be restored from the save file | ✅ Phase 2 |
| CH-41  | Chat history shall be delivered to a player on all reconnect paths: normal reconnect, and save-resumed reconnect (first connect after server restart with a loaded game) | ✅ Phase 2 |
| CH-24  | Eliminated players shall be able to send and receive chat messages (Global and 1:1) for the remainder of the game. In MP: `game_over_blocker` uses `MOUSE_FILTER_PASS` so the top-bar chat button stays clickable after elimination (`game_ended=true` already blocks all game actions). In hotseat: messages to eliminated players are unsealed at the next active player's turn start. Eliminated players appear in the recipient list with an `[eliminated]` label. | ✅ Done |

### MP 1:1 Chat (Phase 3)

| ID     | Requirement                                                                                                                          | Status |
|--------|--------------------------------------------------------------------------------------------------------------------------------------|--------|
| CH-25  | In Multiplayer mode the recipient selector shall include a **Global** button and one button per other human, non-AI player; selecting a button switches the active conversation | ✅ Phase 3 |
| CH-26  | Messages with `recipient_id = N` shall be routed by the server only to sender and recipient; no other player shall receive them      | ✅ Phase 3 |
| CH-38  | When a 1:1 message arrives and the sender's tab is currently open, the message list shall refresh immediately                        | ✅ Phase 3 |
| CH-39  | 1:1 messages in Multiplayer are not sealed; they are delivered instantly without the Hotseat turn-boundary mechanism                  | ✅ Phase 3 |
| CH-27  | A **Send anonymously** toggle button shall be available in the Global Chat view only; when active the `anonymous` flag is set and the server replaces `sender_id` with −1 in the broadcast copy (the original `sender_id` is retained server-side for moderation) | ✅ Phase 3 |
| CH-28  | Anonymous messages shall display as `Anonymous: <text>` in all recipients' chat panels, including the sender's own panel              | ✅ Phase 3 |
| CH-42  | The recipient selector buttons shall use color to convey state: selected = cyan (`BTN_ACTIVE`), has unread messages = orange, no new messages = white (`BTN_AVAILABLE`) | ✅ Phase 3 |

### Lobby Chat (Phase 4)

| ID     | Requirement                                                                                                                          | Status |
|--------|--------------------------------------------------------------------------------------------------------------------------------------|--------|
| CH-29  | In the Multiplayer lobby (before game start) a **Global Chat** panel shall be permanently visible — no C-button toggle; it uses a layout integrated into the lobby screen | ✅ Phase 4 |
| CH-30  | Lobby chat shall support Global messages only; 1:1 is not available in the lobby                                                    | ✅ Phase 4 |
| CH-31  | Lobby chat messages are session-scoped and are not transferred to the in-game chat history when the game starts                      | ✅ Phase 4 |

### Mobile Input (Phase 5)

| ID     | Requirement                                                                                                                          | Status |
|--------|--------------------------------------------------------------------------------------------------------------------------------------|--------|
| CH-32  | On touch devices (Phase 1–4) the chat panel shall display received messages in read-only mode; the input row and Send button shall be hidden until the virtual keyboard problem is resolved | ❌ Planned |
| CH-33  | When mobile text input is enabled (Phase 5), tapping the message input field shall raise the virtual keyboard without covering the message list | ❌ Planned |
| CH-34  | Chat messages are stored/transmitted in canonical id form (`pN`/`SN`); the UI shall translate ids → names for display (`pN` → player name, `SN` → star name) and names → ids when a human sends, so a human (typing names) and an LLM AI (reasoning in ids) converse over the same message. Unknown ids (unscouted system) render verbatim — no FoW leak. See `main.gd _chat_ids_to_names` / `_chat_names_to_ids`, FUT-37 §28.6 | ✅ Done |

---

## Alliance System (FUT-29)

> Concept / planning document: `FUT-29-PLANUNG.md`
> Implementation phases: 1 = Negotiation, formation, payment, termination, diplomacy UI (done); 2 = Non-aggression enforcement; 3 = Shared vision; 4 = Alliance cooperation (no interception, blip visibility, shield passthrough, shared garrisons/stations); 5 = Fleet gifts between allies + AI logic.
> An active alliance can win the game together when the **Allied Victory** option is enabled — see V-05/V-06 and GS-19 (FUT-44).

### General Rules

| ID     | Requirement                                                                                                                                                      | Status          |
|--------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------|
| AL-01a | **[FUT-49 Stufe 3a, replaces AL-01]** A player may hold **several** alliances; the set reachable through them is its **bloc** (V-07). A new pact therefore requires the consent of **every member of both blocs**, not only the two signing — that is what joining a bloc means, and it is what keeps the derived bloc sound: were C able to ally with A alone while A is allied to B, C would sit inside B's bloc yet be free to attack B. Two things still bar a negotiation: the two are already in the same bloc (directly or through a chain), or either side is serving a notice period (AL-23a). Forming a pact no longer cancels every other open negotiation of the signatories — under AL-01 all of them had just become impossible, whereas now only those the enlarged bloc made pointless are dropped, and the rest have their approvals reset because their approver set grew. The rule has ONE home, `scripts/alliance_rules.gd`, called by `main.gd` (SP/hotseat), `game_session.gd` (MP human + AI) and `llm_prompt_builder.diplomacy_id_sets()`; three copies of it is what bug #45 was. | ✅ FUT-49 |
| AL-01b | **[FUT-49 Stufe 3a]** A bloc may **never hold every active player**. Enforced when a pact is forged (`AllianceRules.may_negotiate`), because a bloc containing everyone wins the instant it forms — its combined production is the whole player-held map, so any threshold is already met and the game ends before it is played. Elimination can bring the same state about with nobody doing anything (a bloc of three among four is legal until the fourth falls), so the condition is re-checked **every turn**: a total bloc **dissolves immediately**, without the negotiated notice period, and pending negotiations die with it. ⚠ The order against V-07 is load-bearing — the victory decision runs FIRST, so with shared victory on such a bloc simply wins together, and the dissolution only bites where the bloc is a dead end (shared victory off: nobody can ever win and AL-21 forbids the survivors from fighting). Immediate rather than after notice, because the notice period protects against **surprise** — a partner who suddenly turns — and here there is none: no terminator, no betrayal, both sides seeing the same board. It also keeps AL-23b coherent, since with no terminator there is nobody to lose shared vision first. ⚠ Deliberately **unconditional**, shared victory on or off. The consequence is that with two survivors every pair IS every active player, so no NEW pact can be forged and an existing pair below the dominance threshold is dissolved rather than left to grow into the shared win. That trims FUT-44 on purpose: a weak player who has survived that far has dug in or found other means, and should take the win from its own position rather than from a last-round arrangement. The conquest form of FUT-44 is untouched — there an existing pact still wins together, because the victory decision runs first. | ✅ FUT-49 |
| AL-02a | **[FUT-49 Stufe 3a, replaces AL-02]** On the human path an alliance is formed between two **human, non-eliminated** players; being allied is no longer a bar (AL-01a). The AI paths (heuristic and LLM) negotiate through their own entry points. ⚠ The human-only condition is applied at BOTH the guard and the candidate list (`alliance_candidates`) — a candidate the guard will reject is the #45 gap rebuilt in the UI. | ✅ FUT-49 |
| AL-03  | An alliance is identified by a unique string ID (`al_N`) generated server-side (MP) or locally (hotseat).                                                         | ✅ Phase 1 |
| AL-04  | All alliance data (active alliances array, negotiation state) shall be persisted in the save file and restored on load for both singleplayer/hotseat and MP modes.  | ✅ Phase 1 |
| AL-05  | The **dominance victory condition** remains per-player: a player's ally's systems, ships, and stations do not count toward that player's dominance percentage. An ally's presence on the map effectively makes it harder for either allied player to reach the dominance threshold alone. | ✅ Phase 1 (by design) |

### Negotiation Protocol

| ID     | Requirement                                                                                                                                                      | Status          |
|--------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------|
| AL-06  | Either player may initiate a negotiation by sending an offer to a valid partner. If a negotiation already exists between those two players, the existing negotiation is updated with the new terms. | ✅ Phase 1 |
| AL-07  | The offer contains: **notice period** (≥ 1 round, no upper limit enforced), **payment A→B** (fighters + bombers, 0 = no payment), **payment B→A** (fighters + bombers, 0 = no payment). | ✅ Phase 1 |
| AL-08  | Both sides may edit the terms at any time. Any change **resets all approvals** from both sides so the partner must re-review. Existing logistics are **preserved** but re-validated: if a side's source system no longer has enough ships for the updated amounts, that side's logistics are cleared automatically. | ✅ Phase 1 |
| AL-09  | A negotiation expires automatically after `ALLIANCE_NEGOTIATION_TURNS` (= 10) turns. On expiry the negotiation is erased and both players receive a `negotiation_expired` push event. | ✅ Phase 1 |
| AL-10  | A player may cancel a negotiation at any time with a `alliance_cancel_negotiation` message. Both players receive a `negotiation_cancelled` event.                   | ✅ Phase 1 |

### Logistics (Approval Pre-Condition)

| ID     | Requirement                                                                                                                                                      | Status          |
|--------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------|
| AL-11  | Before a player may approve, they must configure **logistics** for their payment obligations: (a) if their **outgoing payment** > 0, select a **source system** (own system with enough available ships); (b) if their **incoming payment** > 0, select a **receive target** (own system where the inbound fleet lands). If both payments are 0, no logistics configuration is needed. | ✅ Phase 1 |
| AL-12  | The **Approve** button in the Diplomacy Panel shall remain disabled until the player's logistics are complete. The UI shall display a tooltip explaining the missing prerequisite. | ✅ Phase 1 |
| AL-13  | Changing logistics (source/target) resets only the **own** approval; the partner's approval is not revoked by a logistics change.                                   | ✅ Phase 1 |

### Alliance Formation

| ID     | Requirement                                                                                                                                                      | Status          |
|--------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------|
| AL-14a | **[FUT-49 Stufe 3a, replaces AL-14]** An alliance is formed **immediately** once **every required approver** (AL-01a) has approved the current terms and both **signatories'** logistics are complete. A consenting bloc member pays nothing and sets no logistics, so the logistics gate applies to signatories only. There is no start delay. Cancelling is the refusal available to a consenting member — withholding approval alone would leave the offer hanging until it expires. | ✅ FUT-49 |
| AL-15  | At formation the server re-validates that each payer's source systems still hold the required number of ships. If a source system has too few ships, the alliance **fails** (not formed). Both players receive a `negotiation_failed` event and the negotiation is erased. | ✅ Phase 1 |
| AL-16  | Ships deducted as payment are immediately transferred: one `Fleet` per source system is created with the **recipient** as owner from the moment of departure (F-06). The fleet behaves as a normal fleet of the recipient: it can land on their stars, fights for them, is visible in their FoW range. | ✅ Phase 1 |
| AL-17  | When the fleet arrives at the target star, normal arrival rules apply: if the star still belongs to the recipient, the garrison is reinforced; if it has changed hands, the fleet attacks. The alliance itself is unaffected by the star's ownership at arrival. | ✅ Phase 1 (by design) |
| AL-18  | On successful formation all other open negotiations between those two players are cancelled. Any further negotiations with other players are not affected.           | ✅ Phase 1 |
| AL-19  | On successful formation both players receive a `formed` push event with the new `alliance_id`. Subsequent state snapshots include the alliance in the `alliances` array. | ✅ Phase 1 |

### Active Alliance

| ID     | Requirement                                                                                                                                                      | Status          |
|--------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------|
| AL-20  | An active alliance is stored as `{ id, player_a, player_b, formed_turn, notice_rounds, status: "active", terminated_by: -1, termination_turn: -1 }`.              | ✅ Phase 1 |
| AL-21  | An active alliance enforces non-aggression: fleet sends to allied stars/stations are blocked, allied fleets cannot be intercepted, allied shield lines do not affect allied fleets. See AL-47. | ✅ Phase 2 |

### Termination

| ID     | Requirement                                                                                                                                                      | Status          |
|--------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------|
| AL-22  | Either partner may terminate an active alliance at any time. On termination, `status` changes to `"terminating"`, `terminated_by` is set, and `termination_turn` records the current turn. | ✅ Phase 1 |
| AL-23  | The alliance is **dissolved** (status `"dissolved"`) after `notice_rounds` turns have passed since `termination_turn`. Dissolution is processed at the start of each turn resolution, after `current_turn` is incremented. | ✅ Phase 1 |
| AL-23a | **[#60]** During the notice period the alliance still **binds** both sides: no combat between them, allied fleets still land as garrison (AL-49b), combined attack/defence still apply (AL-57/AL-58), fleet gifts still work, and neither may take a new partner. Implemented as `main._alliance_binds()` (`status` is `active` OR `terminating`), used by `_are_allied()`, `_get_ally_ids()` and `game_session._are_allied_gs()`. Before this every consumer demanded `status == "active"`, so giving notice ended the alliance outright in everything but name and `notice_rounds` was a pure lockout. **Exception:** a shared victory (FUT-44 allied victory) requires an `active` alliance — a pair must not be able to give notice, keep every battlefield benefit, and still collect the joint win. This applies to **both** victory forms, conquest (last two survivors) and dominance (combined production), via the dedicated predicate `_alliance_intact()`; the conquest branch runs in `main._check_victory()` and in `simulation_runner`. | ✅ Done |
| AL-23b | **[#60]** Shared vision (AL-48/AL-49) is the one benefit that ends **asymmetrically and immediately**: the side that GAVE the notice loses it the moment they terminate; the side that received it keeps it until dissolution. Rationale: the terminator picks the moment, so symmetric retention would hand the party walking out a free reconnaissance window against a partner who by then knows an attack is coming, while symmetric loss (the old behaviour) leaves the notice period empty. Implemented as `main._get_vision_ally_ids()` (used by `_update_fog_of_war`, `update_system_memory_for_player`, `update_blip_memory_for_player`, `_draw_fleet_arrows`, the bottom-bar fleet summary) and the same rule in `serialize_for_player()`'s `allied_ids`, which is the authoritative filter. The engine shape decides on `terminated_by`; because the personalised MP shape drops `player_a`/`player_b` (#56), `_alliances_for()` derives a per-recipient `i_terminated` boolean for the client. | ✅ Done |
| AL-24  | When an alliance is dissolved both players receive a `dissolved` push event.                                                                                      | ✅ Phase 1 |
| AL-25  | Fleets that were sent as payment and are still in transit at the time of dissolution are **not recalled**. They belong to the recipient (AL-16) and are treated as normal fleets. | ✅ Phase 1 (by design) |

### Network Protocol (MP)

| ID     | Requirement                                                                                                                                                      | Status          |
|--------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------|
| AL-26  | Client → Server messages: `alliance_negotiate` (create/update offer), `alliance_set_logistics` (set sources + target), `alliance_approve` (approve current terms), `alliance_cancel_negotiation` (withdraw), `alliance_terminate` (initiate termination). | ✅ Phase 1 |
| AL-27  | Server → Client push events (type `"alliance_event"`, field `event`): `negotiation_changed`, `negotiation_approved`, `negotiation_expired`, `negotiation_failed`, `negotiation_cancelled`, `formed`, `termination_notice`, `dissolved`. Each event is personalized with a `partner_id` field. **[FUT-49 Stufe 3a]** `negotiation_approved`, `negotiation_cancelled` and `formed` go to **every required approver**, not just the two signing — a member waiting to answer has to see the count move. | ✅ Phase 1 · FUT-49 |
| AL-28  | Server → Client state snapshots include `negotiations` (array of personalized negotiation records for this player) and `alliances` (array of personalized alliance records) alongside the regular game state. | ✅ Phase 1 |
| AL-29  | Negotiation records in the snapshot include: `negotiation_id`, `partner_id`, `terms`, `expires_turn`, `my_approved`, `partner_approved`, `my_logistics_ok`, `i_am_player_a`, `last_modified_by`. | ✅ Phase 1 |
| AL-30a | **[FUT-49 Stufe 3a, protocol v7]** Negotiation records in the snapshot additionally carry `i_am_signatory`, `signatories`, `approvers_total` and `approvers_pending`, and the state carries `alliance_candidates` (whom this player may still approach). ⚠ None of it is derivable client-side: the personalised **alliance** shape drops `player_a`/`player_b` (#56), so a client knows its own partners but not theirs and cannot compute a bloc. A negotiation is sent to every required approver, not only to the signatories. | ✅ FUT-49 |
| AL-30  | Alliance records in the snapshot include: `alliance_id`, `partner_id`, `notice_rounds`, `status`, `termination_turn`, `formed_turn`, `i_terminated` (**[#60]** per-recipient: did THIS player give the notice — see AL-23b). Dissolved alliances are excluded from the snapshot. | ✅ Phase 1 |
| AL-31  | All alliance state is persisted in the MP save file (`alliance_negotiations`, `alliances`, `alliance_next_neg_seq`, `alliance_next_seq`) and restored on server restart. | ✅ Phase 1 |

### Turn Resolution Order (MP Server)

| ID     | Requirement                                                                                                                                                      | Status          |
|--------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------|
| AL-32  | After `current_turn` is incremented in `_resolve_turn()`: (1) expired negotiations are removed, (2) `"terminating"` alliances whose notice period has elapsed are dissolved. This runs before `_distribute_turn_results()`. | ✅ Phase 1 |

### Hotseat Support

| ID     | Requirement                                                                                                                                                      | Status          |
|--------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------|
| AL-33  | All alliance features (negotiation, logistics, approval, formation, termination) shall function identically in hotseat mode. It is assumed that inactive players do not look at the active player's screen. | ✅ Phase 1 |
| AL-34  | In hotseat mode `alliances` and `alliance_negotiations` are stored directly on the `main.gd` node. Negotiation IDs and alliance IDs are generated with local sequence counters (`_next_neg_seq`, `_next_alliance_seq`). | ✅ Phase 1 |
| AL-35  | Alliance expiration and termination processing runs at turn-end in `_advance_to_next_player()` for the hotseat path, guarded by `not server_mode and _network_backend == null`. | ✅ Phase 1 |
| AL-36  | Alliance state is included in the hotseat save file envelope and restored on load.                                                                                | ✅ Phase 1 |

### Diplomacy Panel (UI)

| ID     | Requirement                                                                                                                                                      | Status          |
|--------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------|
| AL-37  | A **D-button** in the top-bar RightButtons group shall toggle the Diplomacy Panel. The button shall be visible only when a game is running, in hotseat with ≥ 2 human players or in MP. | ✅ Phase 1 |
| AL-38  | The Diplomacy Panel shall be a collapsible overlay (~375 px wide, full-height, positioned left of the Chat Panel) with a close button. Its content is rebuilt dynamically on each open/refresh. | ✅ Phase 1 |
| AL-39  | The panel shall have three sections: **Active Alliances**, **Ongoing Negotiations**, **New Offer**. Each section is separated by a horizontal rule.                | ✅ Phase 1 |
| AL-40  | **Active Alliances** section: each row shows partner name, status (`Active` / `Terminating`), notice period in rounds, and a **Terminate** button (if `status == "active"`). For terminating alliances the expected dissolution turn is displayed instead. | ✅ Phase 1 |
| AL-41a | **[FUT-49 Stufe 3a, extends AL-41]** A player that is only **consenting** (`i_am_signatory = false`) gets a different row: who wants to admit whom, a note that it signs nothing and pays nothing, and **Admit** / **Refuse** buttons. Terms, payment figures, the edit form and the logistics sub-form are omitted, because none of them apply to it. On a signatory's row, when more than two approvals are required, the number still outstanding is shown — otherwise "you approved" reads as done and the player waits for something that is not coming. | ✅ FUT-49 |
| AL-41  | **Ongoing Negotiations** section: each row shows partner name, own outgoing payment (F+B), partner outgoing payment (F+B), expiry turn, and approval status. Both sides may edit terms via an **Edit Terms** toggle (inline collapsed form). **Approve** and **Cancel** buttons are present. If any payment is configured and the player has not yet approved, the logistics sub-form is shown. | ✅ Phase 1 |
| AL-42  | **Logistics sub-form** (shown when any payment > 0 and not yet approved): (a) **Source picker** (outgoing payment > 0 only): own systems where available ships ≥ required; if none qualify, a label is shown and confirm is disabled. (b) **Receive target picker** (incoming payment > 0 only): own systems as landing destination for the inbound fleet. (c) **Confirm button**: calls `alliance_set_logistics`; highlighted cyan when logistics are already fully set (`my_logistics_ok = true`). | ✅ Phase 1 |
| AL-43  | The **Approve** button is disabled until `my_logistics_ok` is true; a tooltip explains the prerequisite. Once approved (waiting for partner), the button is highlighted cyan and remains disabled until the partner changes terms (which resets approvals). | ✅ Phase 1 |
| AL-44a | **[FUT-49 Stufe 3a, replaces the selector in AL-44]** The partner selector lists everyone `AllianceRules.may_negotiate()` allows — allied players included, since approaching them is how one joins their bloc. In MP the list comes from the server (`alliance_candidates`, AL-30a) rather than being derived locally, because the client cannot compute a bloc. | ✅ FUT-49 |
| AL-44  | **New Offer** section: partner selector (eligible human players without an active alliance with the current player), notice-period SpinBox (min 1), four payment SpinBoxes (my fighters, my bombers, partner fighters, partner bombers), and a **Send Offer** button. | ✅ Phase 1 |
| AL-45  | The **New Offer** section shows "No players available for alliance" when no eligible partner exists (all opponents are AI, eliminated, or already allied).           | ✅ Phase 1 |
| AL-46  | All Diplomacy Panel UI strings shall be localized via `UiStrings.t(key)` in both German and English.                                                              | ✅ Phase 1 |

### Notifications and Unread State

| ID     | Requirement                                                                                                                                                      | Status          |
|--------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------|
| AL-51  | The **D-button** shall be highlighted cyan when there are unseen alliance events for the current player (received offer, change, approval, or termination notice). The highlight is cleared when the player opens the Diplomacy Panel. | ✅ Phase 1 |
| AL-52  | Negotiation rows whose latest change was made by the **other** party are rendered in **cyan text** as an unread indicator. In MP, unread state is set when an `alliance_event` push arrives; in hotseat it is set at turn start for negotiations whose `last_modified_by ≠ current_player`. Unread state is cleared per-negotiation when the player opens the panel. | ✅ Phase 1 |
| AL-53  | `negotiation_changed` and `alliance_cancel_negotiation` push events are sent only to the **other** party; the sender receives a `game_state_update` snapshot instead. This prevents the sender's own panel from showing their offer as unread. | ✅ Phase 1 |
| AL-54  | After the current player sends or updates terms, the unread marker for that negotiation is cleared immediately on their side. | ✅ Phase 1 |
| AL-55  | The `last_modified_by` field on each negotiation record tracks which player last changed the terms or approved. It is set by both `alliance_negotiate` and `alliance_approve`. | ✅ Phase 1 |
| AL-56  | In MP (especially Slow Mode), unread negotiation state shall be reconstructed from the game state snapshot each time a snapshot is applied (`_apply_network_state`): negotiations where `last_modified_by == partner_id` are marked unread; negotiations where `partner_approved = true` and `my_approved = false` are also marked unread. This ensures the D-button highlights correctly after a player reconnects and missed real-time push events. | ✅ Done |
| AL-57  | **Phase 6a — Combined attack:** Allied players whose fleets arrive at the same enemy system in the same turn attack as a **single combined force**. Before combat, allied attacker entries in `merged` are grouped by alliance (each group represented by its first-encountered member). Within a group, fighter counts, bomber counts, and fighter morale (weighted average by fighter count) are summed into one entry in `merged_for_combat`. `attacker_contributions[rep_id][player_id] = {fighters, bombers}` records each player's original contribution. After combat, losses are split proportionally: `player_fighter_losses = round(total_fighter_losses × player_fighters / group_total_fighters)`; the last player in the group absorbs the rounding remainder. The same proportional split applies to bomber losses. If the combined group wins, the system is awarded to the **top contributor** by fighter-equivalent score (1F = 1, 1B = 1.5); ties broken by lower player ID. Combat reports include a `combined_attackers` array with per-player `{player_id, fighters, bombers, fighter_losses, bomber_losses}`; `attacker_name` is rendered as "Player A + Player B". Applies to both system combat (`_process_turn_end`) and station combat (`StationController.process_station_fleet_arrivals`). | ✅ Phase 6a |
| AL-58  | **Phase 6b — Combined defense:** When allied garrison ships (AL-49) are present at a system under attack, they are tracked separately in `allied_garrison[ally_id] = {fighters, bombers}` before being added to the system's counts. After combat, defender losses are split proportionally between the system owner and each garrison contributor, using the same rounding rule as AL-57. Combat reports include a `combined_defenders` array with per-player `{player_id, fighters, bombers, fighter_losses, bomber_losses}`; `defender_name` is rendered as "Owner + Ally". Allied garrison contributors are included in `all_involved` (combat intel memory update) and in `cumulative_involved` (report distribution). | ✅ Phase 6b |

### Future Phases (Planned)

| ID     | Requirement                                                                                                                                                      | Status          |
|--------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------|
| AL-47  | **Phase 2 — Non-aggression enforcement:** (a) Sending a fleet to a star or station owned by an active ally shall be blocked client-side (hotseat) and rejected server-side (MP) with an error message `fleet_allied_target`. (b) Patrol intercepts shall skip allied fleets — `_resolve_intercept_combat` checks `_are_allied(intercept.owner_id, target.owner_id)` before engaging. (c) Shield-line attrition shall be skipped for allied fleets — `_apply_shield_attrition` checks `_are_allied(fleet.owner_id, line.owner_id)` before applying effects. | ✅ Phase 2 |
| AL-48  | **Phase 3 — Shared vision:** (a) All star systems and stations owned by an active ally are always visible with full sensor data (fighter/bomber/battery counts), regardless of FoW range. (b) **[#55]** Allied fleets in transit get full parity with the player's own fleets — a real arrow with exact fighter/bomber/carrier counts and ETA-based positioning, no sensor range check — rather than the enemy-grade fuzzy size-hint blip they previously got despite the trust already granted by (a). Distinguished from the player's own fleets by drawing in the ally's assigned player color instead of the ETA-urgency color scheme used for own fleets. Server: `serialize_for_player()`'s `fleets_out` includes the full fleet dict for allied-owned fleets unconditionally, same condition as the player's own fleets. Client: `_draw_fleet_arrows()` renders both; allied fleets are excluded from blip generation entirely (`_update_fog_of_war()`, `update_blip_memory_for_player()`) since they no longer need it. **[#56]** `_get_ally_ids()` / `_are_allied()` must understand BOTH alliance shapes the client can hold: the engine shape (`player_a`/`player_b` — SP, hotseat, savegames, server-side game copy) and the personalised shape an MP client receives (`partner_id` only, produced per recipient by `game_session._alliances_for()`). Reading only `player_a`/`player_b` returns an empty ally list on every MP client, silently disabling (b) and the client half of (c)/(d) while the diplomacy panel — which reads `partner_id` — still shows the alliance as active. (c) Allied territory clears the FoW visibility overlay. (d) An ally's own scan sources — their owned systems, operative stations, and patrol corridors — also count when determining which THIRD-PARTY (neutral/enemy) systems are visible, not just the ally's own territory: the player sees whatever the ally's flat-radius (`MAX_SYSTEM_DISTANCE`) scan range reveals, matching the shared-sensor-network principle AL-49 already established for blip detection. Implementation: `_update_fog_of_war()` and `update_system_memory_for_player()` treat allied systems like own; `serialize_for_player()` includes allied systems in `visible_ids` with full data; all three build `scan_sources`/patrol corridors from the union of the player's own AND each active ally's systems/stations/patrols. | ✅ Phase 3 |
| AL-49  | **Phase 4 — Alliance cooperation:** (a) All radar blips detected by an active ally's sensor network are also visible to the player (shared sensor network — `_update_fog_of_war` and `update_blip_memory_for_player` run the ally's sources against enemy fleets via `_get_sensor_sources_for_player`). A shared contact carries the SAME pair of entries as a self-detected one: the bright current-turn blip plus the dim previous-turn trail blip. The pair is what makes heading and speed readable and is the precondition for interception (EF-20), so a shared contact without it would be strictly less useful than the requirement states. All detection paths write the trail through the single helper `_write_blip_trail()` rather than their own copy of the geometry, which is what let the Phase 4 branches drift without one. (b) Sending fleets to an allied star lands as garrison instead of fighting — the Phase 2 dispatch block is narrowed to allied stations only; on arrival, allied fleets are extracted from `merged` before `resolve_system_combat` and their ships are added directly to the garrison. (c) All stations owned by a newly allied player are added to the other player's `discovered_by` on alliance formation (both `_hotseat_try_form_alliance` and `_try_form_alliance`); allied operative stations contribute battery support to `_get_effective_battery_count`. | ✅ Phase 4 |
| AL-50  | **Phase 5 — Fleet gifts + AI logic:** Voluntary fleet transfers between active allies outside of founding payment; AI alliance negotiation and acceptance logic. Implementation (fleet gifts): a **Gift Fleet** button in the star action panel opens a target-selection mode; the player then clicks an allied star to open the standard send panel with that allied star as destination; the button is greyed out when no active alliance exists; `gift_fleet_mode` state variable is reset on game reset and state load. AI logic (Phase D): `_add_gift_fleet_orders()` — if an allied system's garrison falls below `GIFT_GARRISON_THRESHOLD` (8), the nearest AI source with ≥ `GIFT_SURPLUS_MIN` (20) fighters sends `GIFT_AMOUNT` (10) fighters as a gift; at most one gift fleet per turn; RUSH excluded. | ✅ Phase 7 (AI gift fleets) |

### AI Diplomacy (FUT-29 Phase 7)

> Planning document: `FUT-29-AI-DIPLOMACY-PLANUNG.md`

| ID     | Requirement                                                                                                                                                      | Status          |
|--------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------|
| AL-59  | The AI evaluates each turn whether forming an alliance with another player is strategically useful. True if: no active/terminating alliance, has known enemies, viable partner found. **[#60]** `AiController._get_ally_ids()` states AL-23a's binding rule explicitly (`active` or `terminating`) instead of the older `not dissolved` proxy. It always behaved that way, which made it disagree with the engine for the length of a notice period — the AI would not target a partner a human could already attack — a disagreement AL-23a settles in the AI's favour. | ✅ Phase C |
| AL-60  | The AI initiates a `negotiate` action with the most suitable partner when conditions are met. Partner scored by shared-enemy count (AI enemies ≠ candidate); ties broken by highest known strength. | ✅ Phase C |
| AL-61  | The AI reacts to incoming negotiations (accept or reject) based on tactical benefit. Accepts if: tactic ≠ RUSH, no cooldown, partner not a known enemy, both-side payment = 0 (AI cannot handle logistics). Cancels otherwise. | ✅ Phase B |
| AL-62  | The AI evaluates existing alliances each turn and terminates them if they become unfavourable: partner strength > own * 1.5, or partner is also allied with a known enemy of the AI. | ✅ Phase C |
| AL-63  | After terminating an alliance, the AI observes a cooldown of 10 turns before re-negotiating with the same partner. Cooldown is stored in `ai_state["alliance_cooldowns"]`. | ✅ Phase C |
| AL-64  | Only AI tactics FORTRESS, ECONOMY, and BALANCED are diplomatically active. RUSH never initiates or accepts alliances. | ✅ Phase A |
| AL-65  | AI-proposed alliance terms always have payment 0 for both sides (no fleet logistics needed). | ✅ Phase A |
| AL-66  | AI-initiated alliance termination uses a fixed notice period of 5 rounds. | ✅ Phase A |
| AL-67  | `_get_known_enemies_filtered()` returns enemy player IDs derived from `known_systems`; systems with `owner_id < 0` (neutral/rebel) are excluded automatically. | ✅ Phase A |
| AL-68  | `apply_ai_orders()` in `game_session.gd` processes the `diplomacy_actions` array returned by `AiController.execute_turn()` and calls the appropriate internal alliance functions. | ✅ Phase A |
| AL-69  | **Betray-to-win (FUT-44), PERSONA-dependent:** an ally is ultimately a rival, and a held alliance forbids attacking them, so — only when a shared/allied win is NOT enabled — the AI may terminate an alliance to pursue the solo win rather than deadlock. **(a) Terminal deadlock:** every diplomatic tactic breaks a pact when only it and this ally remain (it can never win while allied; a permanent draw is no persona's goal). **(b) Opportunistic betrayal** while ≤ 3 players remain is gated by tactic-persona: BALANCED betrays once moderately ahead (own ≥ partner × 1.3), ECONOMY only when clearly dominant (× 1.6), FORTRESS never (loyal defender — case (a) only). The LLM mirrors this: its persona, not a blanket rule, decides whether to betray for the solo win. Extends AL-62. Unit-tested in `tools/al69_test.gd` (FORTRESS stays loyal exactly where BALANCED betrays; ECONOMY needs 1.6× not 1.3×; the ≤3-alive gate holds; verified to fail if FORTRESS is made to betray). | ✅ FUT-44 |
| AL-70  | The AI is told the game's actual **victory condition** (conquest / dom75 / dom60) and whether a **shared win** is possible: the heuristic receives both via `execute_turn()` (into `state`) for AL-69; the LLM receives them in the STATE **OBJECTIVE** line (previously the prompt hardcoded dom60), plus a per-rival **standings/proximity** summary (visible strength, whether they border the player, ally flag) so alliance and attack targeting can weigh the relative situation. | ✅ FUT-44 |
| AL-71  | The diplomacy panel shall show the viewer **only their own** alliances and negotiations. `alliances` / `alliance_negotiations` are GLOBAL lists holding every pair in the game — including two AI players allied with each other — so `_personalized_alliances()` / `_personalized_negotiations()` must skip entries the current player is not a member of (`_alliance_partner() < 0`, resp. neither `player_a` nor `player_b`). Without the check the builders derived a "partner" from the OTHER pair's ids and presented a foreign pact as the viewer's own, with a terminate button attached — the acting paths (`_hotseat_alliance_terminate`, `_hotseat_alliance_approve`) do guard membership, so the damage stopped at the display, but the display is what the player decides on. The MP branch is unaffected: the server already personalizes per client (#56). | ✅ Done |

---

## Marauders (FUT-34)

| ID    | Requirement                                                                                                                      | Status |
|-------|----------------------------------------------------------------------------------------------------------------------------------|--------|
| MA-01 | A marauder faction shall exist with owner ID `MARAUDER_OWNER_ID = -2`, distinct from neutral (-1) and from any real player. Marauders are not a playable faction; no diplomacy or alliance is possible with them. | ✅ Done |
| MA-02 | Marauder strength per raid is `max(MARAUDER_MIN_FIGHTERS, int(universe_fighters × MARAUDER_UNIVERSE_FRACTION))`. `universe_fighters` counts all garrison ships plus all in-transit ships, excluding marauder fleets. | ✅ Done |
| MA-03 | The first raid occurs at turn `MARAUDER_FIRST_ATTACK_TURN`. Subsequent raids use a variable interval: `max(MARAUDER_INTERVAL_MIN, MARAUDER_INTERVAL_BASE − turns_since_start × MARAUDER_INTERVAL_SCALE)` ± `MARAUDER_INTERVAL_VARIANCE × base` (uniform jitter). Raids accelerate over the game. | ✅ Done |
| MA-04 | The marauder attack target is a random non-marauder-owned system. Marauders may attack player-owned, neutral, or rebel systems with equal probability. | ✅ Done |
| MA-05 | The marauder fleet spawns at `MARAUDER_SPAWN_DISTANCE` world-units from the target system with `source_system_id = -1` and a `spawn_position` set for trail/attrition calculations. | ✅ Done |
| MA-06 | Marauder fleets are subject to normal fog of war: a marauder fleet is visible to a player only if the fleet's target system is within that player's sensor range (`serialize_for_player` filters by `visible_system_ids`). | ✅ Done |
| MA-07 | At raid spawn time, a lightweight `is_raid_news` combat report entry is appended to all non-eliminated players' `pending_combat_reports`, showing: target system name, owner name, and marauder fighter count. | ✅ Done |
| MA-08 | Marauder combat uses standard `Combat.resolve_combat()` with the default defender bonus (1.5×) and MAX_FLEET_SIZE wave splitting. | ✅ Done |
| MA-09 | On successful conquest the system owner is set to `MARAUDER_OWNER_ID`. The system is tracked in `_marauder_held_systems: Dictionary` (system_id → turns_held). Marauders produce nothing from held systems. | ✅ Done |
| MA-10 | Marauder-held systems are abandoned after `MARAUDER_HOLD_TURNS` turns, reverting to neutral (owner_id = -1, fighters = 0). `log_raid_abandoned()` is called. | ✅ Done |
| MA-11 | Combat reports from marauder attacks are sent to all players whose fog of war includes the target system (`_player_can_see_system()`). | ✅ Done |
| MA-12 | AI controllers treat marauder-owned systems as enemy territory via `_is_enemy_frontier()`. | ✅ Done |
| MA-13 | Marauders use a distinct display color: `Player.MARAUDER_COLOR = Color(0.8, 0.2, 0.8)` (purple). This color is applied in `_get_owner_color()`, `get_player_color()`, blip colors, and UI labels. | ✅ Done |
| MA-14 | Marauders never count as a player for victory condition checks (`if fleet.owner_id < 0: continue`). | ✅ Done |
| MA-15 | Marauder state is persisted across save/load: `next_raid_turn` and `marauder_held_systems` are serialized and restored in `_start_game_from_state()` and `_apply_network_state()`. | ✅ Done |
| MA-16 | The simulation logger records: `log_raid_spawned(turn, system_id, fighters, universe_fighters)` at spawn, `log_raid_abandoned(turn, system_id, turns_held)` on abandonment. Combat events from raid attacks use the standard combat log format. | ✅ Done |

---

## Contested Systems (FUT-35)

| ID    | Requirement                                                                                                                      | Status |
|-------|----------------------------------------------------------------------------------------------------------------------------------|--------|
| CS-01 | At game start, exactly `CONTESTED_SYSTEM_COUNT` (2) systems are designated as contested. Contested status is assigned during universe initialization, after player starting systems are placed. | ✅ Done |
| CS-02 | Contested systems are selected from all non-home systems using a centrality score: minimum average distance to each active player's nearest owned system. Candidates are drawn from the top 50% best-scoring systems (shuffled) for variety. | ✅ Done |
| CS-03 | Contested systems are displayed with an animated gold ring (`Color(1.0, 0.82, 0.0, 0.92)`) regardless of fog of war — every player always sees which systems are contested. The ring animates via `Time.get_ticks_msec()` and triggers `queue_redraw()` each frame. | ✅ Done |
| CS-04 | A hover over a contested system shows the `[CONTESTED]` tag and the system's current contested state (owner, double-production countdown, pending rotation). | ✅ Done |
| CS-05 | **Immediate conquest bounty (Tier 1):** when a player conquers a contested system from another player (PvP conquest only), they immediately receive fighters equal to `max(CONTESTED_BOUNTY_FIGHTER_MIN, int(universe_fighters × CONTESTED_BOUNTY_FIGHTER_FRACTION × CONTESTED_CONQUEST_BOUNTY_FRACTION))`. This bounty is cached per system at turn start (`_contested_imm_bounty_cache`) and awarded into the winning player's home system garrison. | ✅ Done |
| CS-06 | Conquests from neutral owner (neutral→player) do not award the immediate bounty and do not count as PvP. Marauder re-conquests do not count as PvP. Only player-to-player takeovers qualify. | ✅ Done |
| CS-07 | **PvP tracking:** when a PvP conquest occurs on a contested system, the system ID is recorded in `_contested_pvp_happened: Dictionary`. This flag gates the full rotation bounty (CS-09). | ✅ Done |
| CS-08 | **Rotation advance notice:** `CONTESTED_ADVANCE_NOTICE_TURNS` (5) turns before the next rotation turn, all non-eliminated players receive an `is_contested_notice` combat report entry identifying which system will rotate out, which new system will become contested, and the turn number of the rotation. | ✅ Done |
| CS-09 | **Full rotation bounty (Tier 2):** at turn `_next_contested_rotation_turn`, the player currently holding the rotating-out contested system receives a full bounty — but only if `_contested_pvp_happened` contains that system ID (≥1 PvP conquest occurred on it). The bounty is awarded before the system ID is replaced. | ✅ Done |
| CS-10 | The full rotation bounty is one of 4 options chosen with equal probability: (a) fighters: `max(CONTESTED_BOUNTY_FIGHTER_MIN, int(universe_fighters × CONTESTED_BOUNTY_FIGHTER_FRACTION))`; (b) bombers: `max(CONTESTED_BOUNTY_BOMBER_MIN, int(universe_fighters × CONTESTED_BOUNTY_BOMBER_FRACTION))`; (c) +1 defense battery on the contested system; (d) `CONTESTED_BOUNTY_DOUBLE_PROD_TURNS` (3) turns of double production on the contested system. | ✅ Done |
| CS-11 | **Double production:** when a contested system has a double-production bonus active, `ring_bonus += 1.0` is added in the production loop for that system each turn. This stacks additively with any shield ring bonus. The countdown is stored in `_contested_double_prod: Dictionary` (str(system_id) → turns_remaining) and decremented each turn. | ✅ Done |
| CS-12 | Rotation occurs every `CONTESTED_ROTATION_INTERVAL` (50) turns. At rotation: the rotating-out system loses contested status; a new system is selected via the centrality algorithm (CS-02), excluding currently contested systems; the full bounty may be awarded to its holder (CS-09); `_next_contested_rotation_turn` advances by `CONTESTED_ROTATION_INTERVAL`. | ✅ Done |
| CS-13 | The replacement contested system is selected using the same centrality algorithm (CS-02). Currently contested system IDs and home systems are excluded from the candidate pool. | ✅ Done |
| CS-14 | Combat reports generated for contested events: `is_contested_notice` (advance notice), `is_contested_rotated` (system rotated, new IDs shown), `is_contested_bounty` (bounty type and quantity awarded). These are appended to `pending_combat_reports` for the relevant player(s). | ✅ Done |
| CS-15 | `execute_turn()` receives both `p_contested_ids` (Array) and `p_next_contested_rotation_turn` (int) for all AI tactics in SP (`main.gd`) and MP (`game_session.gd`). `_add_coordinated_attack()` scores contested targets ×2.0 normally; within the advance-notice window (`current_turn ≥ next_rotation_turn − CONTESTED_ADVANCE_NOTICE_TURNS`) the multiplier escalates to ×`AI_CONTESTED_ROTATION_BOOST` (4.0). AI without the system thus pushes hardest in the final stretch before rotation. | ✅ Done |
| CS-16 | Six state fields are persisted: `_contested_system_ids` (Array[int]), `_next_contested_rotation_turn` (int), `_contested_pending_remove` (int, -1 if none), `_contested_pending_add` (int, -1 if none), `_contested_double_prod` (Dictionary), `_contested_pvp_happened` (Dictionary). All fields are serialized by `game_state_serializer.gd` and restored in `_start_game_from_state()` and `_apply_network_state()`. | ✅ Done |
| CS-17 | Save file version is bumped to 3 (`SAVE_VERSION = 3`). `save_migrator.gd` implements `_v2_to_v3()` which injects all 6 contested fields with safe defaults into existing v2 save files. | ✅ Done |
| CS-18 | The simulation logger records: `log_contested_conquest_bounty(turn, system_id, winner_id, fighters, bombers)` on immediate bounty award; `log_contested_rotation_bounty(turn, system_id, winner_id, bounty: Dictionary)` on full rotation bounty award; `log_contested_rotation(turn, removed_id, added_id, new_ids: Array)` on each rotation. | ✅ Done |
| CS-19 | When the AI owns a contested system, outgoing fleet orders are capped so that the system retains at least `AI_CONTESTED_HOLD_GARRISON` (15) fighters (`_protect_contested_garrisons()`). Within the advance-notice window before rotation, no fighters are sent out at all — the garrison is fully locked. Applies to all AI tactics after the tactic-specific order generation, before rebel reconquest. | ✅ Done |
| CS-20 | When the AI owns a contested system whose garrison falls below `AI_CONTESTED_HOLD_GARRISON`, production is overridden to FIGHTERS regardless of the tactic's normal production logic (`_boost_contested_production()`). An existing production-change entry for the system is updated in place; if none exists, a new entry is appended. | ✅ Done |
| CS-21 | Contested bounty targets are exempted from the AI's C2 ownership-churn penalty in `_find_best_expansion_target()`. Instead they receive a ×2.0 expansion bonus. Rationale: frequent hand-changes on a FUT-35 contested system indicate the rotation bounty is active — the C2 penalty would incorrectly discourage capturing it. | ✅ Done |
| CS-22 | The simulation `combat` log event gains an `ownership_changed` field (bool) that is `true` whenever the system owner changed — including neutral→player takeovers. `conquest_occurred` retains its original meaning (production penalty, PR-11: only true for player→player). The `captured` field in the log uses `ownership_changed` so that neutral expansion is correctly recorded in simulation output. | ✅ Done |
| ~~CS-23~~ | ~~Conquest-penalty exemption for contested systems.~~ Reverted — simulation showed net negative effect on stalemate rate regardless of exemption scope. Standard `CONQUEST_PRODUCTION_LOSS` applies to all conquests including contested systems. | ~~Done~~ |

---

## Heuristic AI Opponent

> `scripts/ai_controller.gd` — the rule-based AI that plays every non-LLM AI slot, and the fallback for an
> LLM player whose turn fails (LM-35) and for a disconnected human in MP. It is a **static, stateless**
> class: everything it remembers between turns travels in the player's `ai_state` dictionary, which is
> serialized with the save. Per-tactic win rates are tracked in `BALANCE-ANALYSE.md`, not here — this
> chapter specifies behaviour, not balance targets.

### Contract & Information

| ID    | Requirement | Status |
|-------|-------------|--------|
| AI-01 | `AiController.execute_turn()` shall be the single entry point and return `production_changes`, `fleet_orders`, `station_actions`, `patrol_orders`, `intercept_orders`, `ai_state` and `diplomacy_actions`. The LLM controller mirrors this contract (LM-10), so callers treat every AI alike. | ✅ Done |
| AI-02 | The AI shall decide **only on fog-of-war information** — its own systems plus that player's `system_memory`. It never reads the true state of an unscouted system: unknown ship counts stay `"?"` and unknown battery counts `-1`. There is no difficulty level that cheats. | ✅ Done |
| AI-03 | A turn shall be assembled in a fixed pipeline: mode/tactic dispatch → contested-system garrison protection and production override → rebel reconquest → release of due staggered attacks → scouting patrols → station orders → gift fleets → memory snapshot → diplomacy actions. Everything after the tactic dispatch applies to **all** tactics. | ✅ Done |
| AI-04 | Frontier patrols for early warning and interception are deliberately **disabled** for the AI: fog-of-war memory makes standing early warning redundant, and interception showed no measurable effect while costing fighters. `intercept_orders` is always empty; the only patrols the AI issues are scouting patrols (AI-60). | ✅ Done |
| AI-05 | Six heuristic tactics shall exist: `RANDOM`, `RUSH`, `FORTRESS`, `ECONOMY`, `BALANCED`, `BOMBER`. Automatic assignment draws from `CONCRETE_TACTICS` (Rush, Fortress, Economy, Balanced) — **Bomber is excluded from the pool** because a dedicated bomber AI drags four-way games toward timeout; it stays fully playable when explicitly selected (`SELECTABLE_TACTICS`). | ✅ Done |

### Persistent Memory (`ai_state`)

| ID    | Requirement | Status |
|-------|-------------|--------|
| AI-10 | The AI shall carry a persistent per-player memory between turns and expose it as `ai_state`: the previous fog-of-war snapshot, the current attack target and its age, expansion-stall counters, force-ratio history, attacker history, the TTL threat dictionaries, buildup state, contested-churn counts, cumulative production damage, scheduled attacks, rebellion pressure and alliance cooldowns. | ✅ Done |
| AI-11 | **Fog-of-war delta:** an enemy system whose known fighter count dropped by more than 40 % since the last observation shall be recorded as *depleted* — it probably just launched a fleet and is weak right now. | ✅ Done |
| AI-12 | An enemy system gaining more than 10 fighters between observations shall be recorded as a **buildup warning** (possible incoming attack). | ✅ Done |
| AI-13 | A system observed changing owner between two of the AI's observations shall increment a **churn counter**, which penalises it as an expansion target (frequently-changing systems are expensive to hold). Contested-bounty systems are exempt (CS-21). | ✅ Done |
| AI-14 | A chosen attack target shall persist across turns (max age 5) so the AI does not re-aim every turn, and shall be dropped when the target enters the failed-attack memory or is no longer a known enemy system. | ✅ Done |
| AI-15 | **Stalemate pressure:** turns in which the owned-system count does not grow shall accumulate; after 10 such turns the attack thresholds scale down linearly over the following 40 turns to a floor of 0.5×, breaking mutual deterrence between entrenched opponents. | ✅ Done |
| AI-16 | From its combat reports the AI shall derive: a **force-ratio modifier** (+0.2 after ≥ 3 losses in the last 5 attacks, −0.1 after ≥ 4 wins, clamped to 0.0–0.6) that raises the bar for further attacks after a losing streak; a **nemesis** (the player who attacked it more than twice, prioritised as a target); and **defensive mode** when two or more distinct players attacked it this turn. | ✅ Done |
| AI-17 | Threat and opportunity memories shall expire on their own TTL: systems it damaged (4 turns, prioritised for follow-up), systems where its attack failed (3 turns, only counted for attacks of ≥ 10 ships so probes do not block a target), own systems recently attacked (3 turns), and own systems lost to conquest (5 turns, high-priority reconquest). A per-system attack counter is capped at 5. | ✅ Done |
| AI-18 | Each repeated failed attack on the same target shall raise the required force by 50 %, capped at 3× total — the AI must not run into the same wall indefinitely. | ✅ Done |
| AI-19 | The AI shall estimate **dominance** from fog-of-war data alone: power = systems × 4 + combat strength × 0.1 + production × 0.5, own power divided by the average over all known players; below two known players the estimate is unavailable. It shall also identify the dominant *enemy*, whose systems are scored up as targets (pressuring a leader accelerates their rebellions). | ✅ Done |
| AI-20 | **Rebellion pressure** shall rise by 2 (cap 10) in any turn a rebellion occurred and decay by 1 per turn once dominance is safely below the rebellion threshold; consolidation mode triggers at the rebellion threshold or a pressure of ≥ 3. | ✅ Done |

### Phases & Mode Overrides

| ID    | Requirement | Status |
|-------|-------------|--------|
| AI-25 | **Early expansion** shall override the tactic while neutrals are known and either no enemy is known or neutrals outnumber known enemies more than 3:1: every system builds fighters and each sends 80 % of its surplus above a garrison of 2 at the best neutral. Non-Rush tactics avoid expanding in the direction of known enemies. | ✅ Done |
| AI-26 | **Defensive mode** (two or more attackers in one turn) shall switch the tactic to fortress behaviour — except for FORTRESS (already fortified), BALANCED and BOMBER, whose own threat response and counter-attack cover it; forcing them into fortress caused runaway battery building. | ✅ Done |
| AI-27 | **Consolidation mode** shall be tactic-specific: Balanced consolidates fully (battery cap 5, garrison 12, attacks only at 3:1), Economy secures its valuable stars (cap 4 on high-production systems, garrison 8, 2:1), Rush consolidates lightly (cap 2 on large systems only, garrison 4, 1.5:1). Fortress is excluded (always well built), Balanced and Bomber are excluded from the *override* path for the same reason as AI-26. | ✅ Done |
| AI-28 | The active phase shall be recorded in `ai_state` (`early`, `defensive`, `consolidation`, the tactic name, `balanced_mid`/`balanced_late`, `idle`) so simulation logs can attribute behaviour to a phase. | ✅ Done |

### Target Selection & Coordinated Attack

| ID    | Requirement | Status |
|-------|-------------|--------|
| AI-30 | The coordinated attack shall pick **one global target** per turn, scored as target production ÷ estimated strength, modified by: damaged ×1.5, own lost system ×2.0, dominant enemy ×1.3, ring-protected ×0.7, contested ×2.0 (×`AI_CONTESTED_ROTATION_BOOST` inside the advance-notice window). Targets in failed-attack memory are skipped; a valid persistent target wins over the score. A depleted target's strength estimate is discounted by its depletion ratio. | ✅ Done |
| AI-31 | Rush shall additionally discount fortified targets: ×`RUSH_BATTERY_SCORE_PENALTY` at or above `RUSH_AVOID_BATTERY_THRESHOLD` batteries, and ×`RUSH_BATTERY_UNKNOWN_PENALTY` when batteries are known to exist but the count is not — batteries negate exactly the numbers advantage Rush plays for. | ✅ Done |
| AI-32 | The required force ratio shall start from the tactic's `AI_RATIO_*`, be lowered for a damaged target (−0.3) or a reconquest (−0.2) with a floor of 0.8, and be raised by the force-ratio modifier (AI-16). | ✅ Done |
| AI-33 | Contributors shall be all own systems within range of the target that hold surplus above the garrison and are not already sending a fleet. The attack commits only if their **pooled** surplus clears the required ratio. | ✅ Done |
| AI-34 | **Buildup mode:** at ≥ 70 % of the required force the AI shall hold, mark the target and accumulate; after 3 buildup turns the requirement drops by 0.4 (floor 0.6) and the attack goes in regardless. Falling below the 70 % mark abandons that buildup target. | ✅ Done |
| AI-35 | Departures shall be **staggered** so all fleets arrive on the same turn and fight as one combined force: the longest travel time is computed first, earlier-arriving sources are scheduled for a later departure turn and carried in `ai_state`. A scheduled order is released only if its source system is still owned. A target already carrying scheduled orders is not re-scheduled. | ✅ Done |
| AI-36 | **Opportunistic secondary attacks** shall be launched from heavily overstaffed frontier systems against a nearby enemy of a *different* owner than the primary target, requiring ≥ 2× the estimated strength above garrison. | ✅ Done |
| AI-37 | **Counter-attacks** shall be launched immediately after a successful defence against enemy systems that just launched a fleet (depleted), at ratio 1.0 — they are weak exactly now. | ✅ Done |
| AI-38 | Expansion targeting shall be **score-based, not nearest-first**: production is preferred over proximity, previously bombed systems get a bonus, high-churn systems a penalty, crossing enemy shield lines is priced in as a distance multiplier, and non-Rush tactics penalise targets lying in the direction of a known enemy. | ✅ Done |

### Defence & Logistics (all tactics)

| ID    | Requirement | Status |
|-------|-------------|--------|
| AI-40 | **Threat response:** frontier systems whose estimated enemy pressure exceeds their garrison shall be reinforced, worst threat ratio first, each from the nearest interior system. Depleted enemy systems count as partial threat (a fleet may already be under way), and a recently attacked system always counts as threatened with a minimum ratio of 1.5. | ✅ Done |
| AI-41 | **Interior forwarding:** surplus fighters shall be moved from interior systems to the frontier; in defensive mode the interior garrison floor rises by 3, and recently attacked systems are never used as a source. | ✅ Done |
| AI-42 | **Rebel reconquest** shall be the highest-priority fleet order across all tactics — an own rebel system is retaken from the nearest non-rebel system, unless a fleet already targets it. | ✅ Done |
| AI-43 | Owned contested systems shall keep at least `AI_CONTESTED_HOLD_GARRISON` fighters, send nothing at all inside the advance-notice window, and switch production to fighters when their garrison falls below that floor (CS-19/CS-20). | ✅ Done |

### The Tactics

| ID    | Requirement | Status |
|-------|-------------|--------|
| AI-50 | **RUSH** — permanent offensive: everything builds fighters, enemies outrank neutrals as targets, and the nemesis (else the weakest player) is focused. It avoids fortified targets (AI-31) rather than cracking them, and builds a single battery on a large system only when nearing the rebellion threshold. It is excluded from diplomacy (AL-64) and from gift fleets. | ✅ Done |
| AI-51 | **FORTRESS** — defensive economy rather than pure turtling: enemy-facing frontier systems build up to 2 batteries then fighters (capped deliberately — a battery wall is a production sink), neutral-facing frontier systems build fighters to keep expanding, and the deep interior upgrades production from the start. It attacks only at ratio 2.0, and is the only tactic that activates shield lines (AI-64). Surplus beyond ~12 fighters per system is converted into bombers on one maximum-production interior system. | ✅ Done |
| AI-52 | **ECONOMY** — upgrades first, then converts the production lead into attacks. Attack mode opens on any of: all systems upgraded, average production ≥ 4, ≥ 30 fighters, a 1.3× production advantage over the estimated enemy production, 3 stalled turns, buildup mode, or simply ≥ 3 systems / average production ≥ 3. Like Rush it builds a single battery when nearing the dominance threshold. | ✅ Done |
| AI-53 | **BALANCED** — splits by map state: while neutrals remain it plays the *mid* variant (expansion plus measured attacks, batteries only on maximum-production systems so no fighter turn is lost, bombers only in a calm window with a fighter surplus); once no neutrals are known it plays the *late* variant. It is excluded from the defensive and consolidation overrides because its own threat response and counter-attack already cover them. | ✅ Done |
| AI-54 | **BOMBER** — anti-fortification disruptor: high bomber share, surgical strikes on battery- and shield-rich targets, bombers carried inside main attacks and projected at long range (bombers ignore travel morale), fighters providing garrison, escort and neutral expansion. A strong duellist and a four-way spoiler, hence selectable-only (AI-05). | ✅ Done |
| AI-55 | **RANDOM** shall resolve to one of the concrete tactics at assignment time rather than behaving randomly per turn. | ✅ Done |

### Tools

| ID    | Requirement | Status |
|-------|-------------|--------|
| AI-60 | **Scouting:** one non-cyclic patrol shall be sent from a rear system toward the highest-priority unknown region (scored by proximity to known enemy systems), with the waypoint at the midpoint; the fighters return home, so scouting costs nothing but time. Regions already covered by an active patrol are skipped. | ✅ Done |
| AI-61 | **Bomber strike package** (Fortress, Economy, Balanced, Bomber): with at least `BOMBER_STRIKE_MIN_BOMBERS` bombers and a target holding at least `BOMBER_STRIKE_MIN_TARGET_BATTERIES` batteries, all bombers of the nearest bomber-holding system shall be sent with a fighter escort sized to absorb the battery fire, so the bombers survive pre-combat. After `BOMBER_STRIKE_FOLLOW_UP_DELAY` turns the coordinated attack focuses the struck system. Fighter attacks are never suppressed for a strike — the two run in parallel. | ✅ Done |
| AI-62 | **Bomber raids** (Bomber tactic, FUT-42): interior bomber stockpiles with a light escort may be sent as hit-and-run raids on battery-rich or high-production enemy systems at extended range, bounded to two per turn. The fleet returns, so this is low-risk battery and economy harassment. | ✅ Done |
| AI-63 | **Stations:** the AI shall deliver material to systems building a station, attack discovered enemy stations, and consider a build only when local expansion is exhausted — the gate is a **reachable** neutral (within 1.5× max system distance), not any remembered one, since far-away fog-of-war neutrals otherwise blocked station building forever. Further conditions: under the per-player cap, not under attack, ≥ 5 systems, ≥ 60 fighters. Placement prefers a **defensive** position bridging a shield-line gap between two battery-rich systems too far apart for a direct line (requiring at least one frontier endpoint), otherwise a **forward** staging position toward the nearest enemy. | ✅ Done |
| AI-64 | **Shield lines** shall be activated by the FORTRESS tactic only, via a partner search over its own battery-rich frontier systems. Two independent tests found the shield mechanic itself does not pay off, so this deliberately stays narrow (see BALANCE-ANALYSE and LM-85). | ✅ Done |
| AI-65 | **Gift fleets:** when an ally's system garrison falls below `GIFT_GARRISON_THRESHOLD`, the nearest own system holding at least `GIFT_SURPLUS_MIN` fighters shall send `GIFT_AMOUNT` fighters, at most one gift per turn. Fortress, Economy and Balanced only — Rush has no diplomacy. | ✅ Done |

### Diplomacy & Limits

| ID    | Requirement | Status |
|-------|-------------|--------|
| AI-70 | The heuristic's diplomacy behaviour is specified in AL-59 – AL-70 (offer evaluation, partner choice, termination, betray-to-win). Two AI-side facts belong here: RUSH is excluded from diplomacy entirely, and the AI **rejects any offer carrying a non-zero payment** in either direction, because it cannot handle the delivery logistics — an AI alliance is always payment-free. | ✅ Done |
| AI-71 | After terminating an alliance the AI shall record a 10-turn cooldown against that partner, blocking both a new proposal and acceptance of theirs, and shall never keep more than one pending outgoing proposal. | ✅ Done |
| AI-80 | The heuristic's diplomacy actions are **not applied by the simulation harness** (only the LLM branch applies them there), so heuristic alliances never form in a simulation run and no balance figure from the harness reflects them. They **are** applied on the MP server (`_apply_gathered_ai_orders` → `_apply_mp_diplomacy`, shared by the heuristic and LLM paths), so heuristic alliance behaviour is exercisable headlessly through the MP path — verified: the `diplomacy` scenario of `run_mp_test.sh` has a heuristic FORTRESS accept a human alliance offer on the server (its `_evaluate_incoming_offer` runs), and the scenario is shown to discriminate (with `_apply_mp_diplomacy` stubbed out it fails). The persona-gated *decision* (AL-69) is pinned separately by `tools/al69_test.gd`, a pure-function unit test. | ✅ Done |
| AI-81 | The AI uses neither carriers nor interception, and patrols only for scouting (AI-04). Balance questions about those three mechanics cannot be answered by AI simulation and are playtest-only. | 📝 Scope |

---

## Ruleset — Optional Modules (FUT-45)

> Which optional mechanics are active is one game-wide setting, not a scatter of flags. `Ruleset`
> (`scripts/ruleset.gd`) is the canonical config; it is built once per game, normalised against a dependency
> graph, and read at the UI, order, apply and AI-prompt gates. Default is **everything on** (FULL), so the
> feature changed no existing behaviour when introduced. Planning document: `FUT-45-RULESET-PLANUNG.md`.

### Model & Validation

| ID    | Requirement | Status |
|-------|-------------|--------|
| RS-01 | **Base mechanics are never switchable** and shall not be represented in the ruleset: star systems and production, fighters/bombers, combat, movement, **batteries**, **production upgrades**, **standing orders**, and the conquest/dominance victory conditions. Turning any of them off would not leave a game. | ✅ Done |
| RS-02 | Exactly twelve optional modules shall be toggleable: `fow`, `rebellion`, `marauders`, `contested`, `diplomacy`, `allied_victory`, `stations`, `shields`, `raid_mode`, `patrols`, `intercept`, `carriers`. `raid_mode` is the FUT-42 hit-and-run **fleet order**, not the marauder faction (see RS-19). | ✅ Done |
| RS-03 | The default for a new game shall be **FULL** (every module on) — identical to pre-FUT-45 behaviour. Presets are templates that set the toggles, never a hidden second source of truth. | ✅ Done |
| RS-04 | `normalize()` shall enforce the dependency graph and be **idempotent**, called after every field change (preset, `from_dict`, UI edit): without `diplomacy` there is no `allied_victory` (no alliances → no shared win); without `stations` there are no `carriers` (a carrier is built at a station). `carriers` shall deliberately **not** force `intercept` on: the ruleset is a shared, symmetric setting, so "carriers on, intercept off" is a legitimate meta choice for everyone, not an unfair advantage. Shields depend only on batteries, which are base — no gate. | ✅ Done |
| RS-05 | `Ruleset.KEYS` shall define the canonical key order used for serialisation and iteration, so a ruleset dictionary round-trips stably. | ✅ Done |
| RS-06 | **Migration:** `from_dict` shall default a **missing** key to `true` — a save, setup config or network snapshot predating a field had that module on (FULL) — and shall always normalise, so a restored config can never violate the dependency graph. | ✅ Done |
| RS-07 | Three presets shall exist, each returning a fresh normalised ruleset: **FULL** (everything on), **AI_FRIENDLY** (drops `stations`, `shields`, `patrols`, `intercept`, `carriers` — the modules the AI does not use well: stations and shields are near-inert for the LLM, patrols/intercept/carriers are human-only), and **CLASSIC** (base + diplomacy + rebellion + FoW + marauders only). "Custom" is a display state, not a preset — selecting it changes nothing. | ✅ Done |
| RS-08 | `_finalize_ruleset()` shall build `game_ruleset` from the legacy `game_*_enabled` bools and normalise it at **every** entry path — new single-player game, MP server game, simulation, and restored game — and shall write the normalised result back onto those bools, so a dependency-violating UI state cannot survive into a running game. | ✅ Done |

### Single-Player Setup

| ID    | Requirement | Status |
|-------|-------------|--------|
| RS-09 | The setup screen shall offer an on/off row per module plus a **preset dropdown** (Full / AI-friendly / Classic / Custom). Applying a preset shall run through the individual `_select_*` setters — prerequisites first — so button states, dependency callbacks and persistence stay consistent with a hand-set configuration. | ✅ Done |
| RS-10 | The preset dropdown shall be kept in sync with the actual toggles after every change and on load: it shows the matching preset, or **Custom** when the combination matches none — the selector must never misreport the active configuration. Its labels are relocalized by item metadata, since the items are populated before the language is loaded. | ✅ Done |
| RS-11 | Every module toggle shall be persisted to `user://settings.cfg [sp]` and read back with default `true` (= FULL for a config predating the key). The loaded configuration shall be pushed onto the setup toggles **after** the language preference is applied, otherwise the screen shows pre-load defaults. | ✅ Done |
| RS-12 | Human UI shall be gated per module: static top-bar entry points for a disabled module are hidden (`_apply_ruleset_ui`), and context-shown actions are gated at their own handlers — patrol, intercept, park/station carrier, station build, station shield, shield activation, and the raid checkbox plus the raid path of the send confirmation. The diplomacy panel is shown only when the diplomacy module is on. | ✅ Done |

### Multiplayer

| ID    | Requirement | Status |
|-------|-------------|--------|
| RS-13 | The MP lobby shall offer the seven configurable modules (diplomacy, stations, shields, raid, patrols, intercept, carriers) as on/off rows, localized and persisted to `[mp]`, and shall carry them in the `create_game` settings. | ✅ Done |
| RS-14 | The server shall read those settings into `GameSession` (`_*_enabled`), push them onto the game object's `game_*_enabled` bools, and let `_finalize_ruleset()` build `game_ruleset` — on the new-game path and the save-resumed path alike. | ✅ Done |
| RS-15 | The serialized state shall carry `game_ruleset.to_dict()` in **both** paths — the unfiltered `serialize()` *and* the fog-of-war-filtered `serialize_for_player()` — and a client shall adopt it when initialising a universe from state and when applying a network state, so its UI gates match the host's game options. The filtered path matters most: it is the one every client takes whenever fog of war is on (the default), and a missing key makes `Ruleset.from_dict` fall back to FULL, so the client would offer entry points for modules the host disabled. The ruleset is game-wide configuration agreed in the lobby, not per-player information, so carrying it is not a fog-of-war leak. A missing key (older server) still yields FULL. `GameStateSerializer.deserialize` ignores the key, so single-player save/load is unaffected. | ✅ Done |
| RS-16 | **Defence in depth on the order path:** `apply_human_orders` — shared by the MP server and hotseat resolution — shall drop orders belonging to a disabled module (`patrol`, `intercept`, the four carrier orders, `activate_shield`, the three station orders) and shall strip the `raid` flag when the raid module is off. The client UI already hides them; a stale or crafted client must not be able to use a disabled mechanic. Covered by the `modules_on`/`modules_off` scenarios of `run_mp_test.sh`. | ✅ Done |
| RS-17 | **AI side:** the LLM's rules digest, output schema, both grammars and all option blocks describe and offer only active modules, and its order mapping drops the rest (see LM-22, LM-32). Diplomacy actions are dropped when the module is off, on both the single-player and the MP apply path. | ✅ Done |

### Persistence, Naming & Scope

| ID    | Requirement | Status |
|-------|-------------|--------|
| RS-18 | Loading a single-player save shall restore the module set the game was **played with**, not the one the setup screen currently shows. All twelve toggles travel in the envelope's `game_settings` and are read back before `_start_game_from_state`, whose closing `_finalize_ruleset()` then rebuilds `game_ruleset` from them. Restore falls back in three steps: `game_settings` → `state.ruleset` (present in every save since FUT-45 P0) → the engine default. That last default is **not** a blanket "all on": contested systems and allied victory ship OFF, so `Ruleset.from_dict`'s missing→true rule (RS-06) must not be applied here — it would switch on two rules the game never used. Verified by an A/B round trip: without the restore, 9 of 12 toggles took the setup screen's values. | ✅ Done |
| RS-19 | **Naming:** the pirate faction is *Marauders* (`MARAUDER_*`), the hit-and-run fleet order is *Raid* (`raid_mode`) — the earlier `RAIDER_*` collision is resolved throughout constants, UI strings, help texts and the LLM rules digest. Every read site keeps a migration fallback for the old key/flag names (`get(new, get(old, default))`), so old saves, configs, MP snapshots and the `--raiders` simulation flag still work. | ✅ Done |
| RS-20 | Balance is validated for **FULL** (the shipped default) and **AI_FRIENDLY** (the AI simulation configuration). Every other combination has its own balance and is explicitly out of scope — custom rulesets are played at the user's own risk. | 📝 Scope |

---

## Simultaneous Turn Resolution (FUT-46)

> One resolution model for every mode: the round's start state is common ground, **all** participants decide
> against it with nothing applied in between, then every decision is applied and the turn is processed.
> Planning document: `FUT-46-SIMULTAN-PLANUNG.md`.

| ID    | Requirement | Status |
|-------|-------------|--------|
| TR-01 | A round shall resolve in this order: (1) start-of-round state; (2) everyone decides against **that** state — humans submit, AIs compute — with nothing visibly applied; (3) once all decisions exist, all orders are applied; (4) `_process_turn_end` (production, rebellion, movement, combat) runs and the result becomes visible. | ✅ Done |
| TR-02 | The model shall be **mechanically neutral**: fleets launch in the same round either way and combat/movement happen in `_process_turn_end`, independent of order application sequence. What changes is only the AI's information — from reactive (seeing this round's already-applied moves) to start-of-round. | ✅ Done |
| TR-03 | Gather and apply shall be separated in **one shared place**: `GameSession.compute_ai_decisions()` computes without applying, `GameSession.apply_decisions()` applies; `apply_ai_orders()` remains as the wrapper of both. Single-player, the MP server and the simulation runner all use this split rather than each having its own. | ✅ Done |
| TR-04 | The simulation runner shall run a **two-phase** loop: phase 1 gathers every player's decisions against the start-of-round state (LLM asynchronously, heuristic synchronously), phase 2 applies them all, then processes the turn. LLM diplomacy actions and chat messages are applied in phase 2 on the LLM branch only, so heuristic-only balance baselines stay diplomacy-free. | ✅ Done |
| TR-05 | The MP server's `_resolve_turn` shall order the round: **gather all AI and disconnected-human decisions** (on the true start-of-round state) → apply human **manual** orders → standing orders → apply the gathered AI decisions → process the turn. Gathering first makes the AI's view match what the humans saw when they submitted. | ✅ Done |
| TR-06 | **Standing orders shall run after the manual orders**, uniformly in single-player and MP, so a player can always manually redirect ships this turn before the standing transfer sweeps up the rest. (In single-player this moved from the turn's start to its end.) Covered by the `standing` scenario of `run_mp_test.sh`, which is verified to discriminate: with the order reversed the manual fleet is swallowed by the sweep. | ✅ Done |
| TR-07 | In single-player, `_prefetch_llm_round` shall compute **every** AI player's decision at round start — LLM players asynchronously (overlapping the human turn), heuristic players synchronously — and cache both in the same structure; `_execute_ai_turn` consumes the cached decision and recomputes only in the edge case where none was prefetched (e.g. a slot that became AI mid-round). | ✅ Done |
| TR-08 | Resolution shall be re-entrancy-guarded: a second resolution starting while an asynchronous LLM turn is still awaiting must be rejected, not stacked. | ✅ Done |

### Hotseat (local multi-human)

| ID    | Requirement | Status |
|-------|-------------|--------|
| TR-10 | Hotseat shall reach the same simultaneity by **optimistic apply + order collection + snapshot/restore**, reusing the real apply code for the immediate view rather than a synthetic preview renderer. `apply_human_orders` and its per-order helpers are static and shared with MP. | ✅ Done |
| TR-10a | The hotseat restore is covered end to end by `run_checks.sh` step `hotseat`, not by a playtest: a human's move is applied optimistically, is **gone again** for the next human (the star's garrison is back at its start-of-round value and no fleet of theirs is in transit), and is **re-applied** when the round resolves. `standing_orders` survive the restore, being configuration rather than a move. A gift — a send to an ALLIED star — is checked separately, because the re-apply runs through `apply_human_orders`, which validates against the restored state: an alliance the validation cannot see would turn the gift into a silently rejected order. Every check carries its positive control (the optimistic apply must have happened first, or the restore assertion is vacuous), and the standing order deliberately sits on a DIFFERENT star than the send — pointed at the same one, its own fleet satisfies the "was the order re-applied?" check and hides a lost order. | ✅ Done |
| TR-11 | Every military and economic action a hotseat human takes shall be recorded as an MP-format order dictionary **in addition** to the optimistic apply: fleet send (incl. gift and send-all), all production modes, shield activation (system and the station variants), carrier repark/dispatch, station build/carrier/battery, patrol and intercept. | ✅ Done |
| TR-12 | The start-of-round state shall be snapshotted once per round, and restored after each human's turn so the next human decides on the same clean state. The restore shall preserve `current_player`, the standing-order configuration and the collected order queues, and shall refresh fog of war and the UI. Deserialisation updates system nodes in place rather than destroying them. | ✅ Done |
| TR-13 | When the **last** human of the round ends their turn, the round shall be resolved on the restored start-of-round state: every human's collected manual orders, then their standing orders, then the AI slots apply their round-start decisions through the normal turn flow, then the turn is processed. The queue is cleared. | ✅ Done |
| TR-14 | **Diplomacy stays real-time** in hotseat: negotiations and alliance actions are applied immediately, are not part of the frozen queue, and survive the restore (the serializer does not touch `alliances`). This matches MP and reflects that negotiations are far less peek-sensitive than military orders. | ✅ Done |

### Validation

| ID    | Requirement | Status |
|-------|-------------|--------|
| TR-20 | The change shifts the AI's information situation, so simulation baselines had to be re-measured. Result over 640 games with paired seeds (sequential → simultaneous): Balanced 26.4 → 26.1, Rush 29.2 → 30.2, Economy 24.5 → 24.2, Fortress 19.1 → **17.7**; timeouts 0.8 → 1.9 %. Maximum shift 1.4 pp, slightly in favour of aggression — **no retuning applied**. | ✅ Done |
| TR-21 | The MP side is covered by `run_mp_test.sh` — including a `multiclient` scenario that plays several rounds with **two** human clients plus an AI, confirming turn resolution under more than one human submitter (and, incidentally, 1:1 chat routing and an alliance visible to both parties). Two verifications remain outstanding because they need a UI: the single-player playtest of round-start AI decisions, and the hotseat playtest (restore fidelity across the human handover, transition screens, gift fleet). | 📝 Open |

---

## LLM AI Player (FUT-37 / FUT-40 D / FUT-47)

> An AI player whose decisions come from a local language model instead of the heuristic `AiController`.
> Governing principle: **the LLM decides, the engine executes** — the model only SELECTS among
> engine-generated legal options; the engine computes every amount, route and garrison, validates every id,
> and falls back to the heuristic on any failure, so an LLM turn is never lost, never illegal and never
> leaks fog-of-war.
>
> Code: `scripts/llm_ai_controller.gd` (turn resolution), `scripts/llm_prompt_builder.gd` (state→prompt,
> grammars, options), `scripts/llm_config.gd` (endpoints, personas, budgets). Planning documents:
> `FUT-37-LLM-KI-PLANUNG.md`, `FUT-40-KI-WERKZEUGNUTZUNG-PLANUNG.md`, `FUT-47-LANGZEITGEDAECHTNIS-PLANUNG.md`.
> Related requirements elsewhere: P-04a (prefetch/transition screen), V-06 + AL-69/AL-70 (victory valuation,
> betrayal, objective), SL-13a/SL-13b (persona persistence, prefetch not serialized), CH-34 (canonical
> id↔name chat translation), UI-39d (teardown), GS-19 (allied-victory toggle).

### Player Setup & Persona

| ID    | Requirement | Status |
|-------|-------------|--------|
| LM-01 | An AI tactic `Player.AiTactic.LLM` shall exist alongside the heuristic tactics. The single-player setup screen shall list one entry `LLM: Auto` plus one entry per persona in `LlmConfig.PERSONAS` (`LLM: Warlord`, …); all entries share the tactic id and carry the persona key as item metadata. | ✅ Done |
| LM-02 | `LlmConfig.PERSONAS` shall define the selectable personas as a short natural-language temperament each (currently `warlord`, `merchant`, `warden`, `opportunist`); `DEFAULT_PERSONA` is used whenever a lookup misses. Personas exist to produce characterful, varied play — they are prompt content, not a mechanical modifier. | ✅ Done |
| LM-03 | On game start, an LLM player with an explicitly chosen persona keeps it; a player left on `Auto` shall receive a persona by **round-robin** over the configured personas, so a multi-LLM game has distinct characters. | ✅ Done |
| LM-04 | LLM players shall be renamed to their persona (`Warlord`, `Merchant`, …) so humans see a character rather than "AI 3 (LLM)"; duplicate personas are disambiguated with a trailing numeral. | ✅ Done |
| LM-05 | Exactly one persistent `LlmAiController` node shall exist per LLM player (`main._get_llm_controller`), owning that player's single `HTTPRequest`. At creation it receives the game's `victory_condition`, `allied_victory` flag and `Ruleset`; on reuse the persona, victory condition and allied-victory flag are refreshed. A stale ruleset cannot survive a game change because all controllers are cancelled and freed on new game / abort (`_reset_llm_state`, see UI-39d). | ✅ Done |

### Turn Resolution

| ID    | Requirement | Status |
|-------|-------------|--------|
| LM-10 | `LlmAiController.execute_turn_async()` shall mirror `AiController.execute_turn()`'s contract exactly (same inputs, same returned order dictionary: `production_changes`, `fleet_orders`, `station_actions`, `patrol_orders`, `intercept_orders`, `ai_state`, `diplomacy_actions`, plus `chat_message`), so every caller can treat an LLM player like any other AI. | ✅ Done |
| LM-11 | A turn shall be resolved in **two stages within one growing conversation**, so the system prefix and the per-turn world digest stay KV-cached across both calls: Stage 1 (direction) `[system][user: world+options+stage1]` → doctrine JSON at `TEMPERATURE`; Stage 2 (orders) `…+[assistant: doctrine][user: stage2]` → orders JSON at `TEMPERATURE_ORDERS`. Both calls run GBNF-constrained against the same primary endpoint with `cache_prompt: true`. | ✅ Done |
| LM-12 | The Stage-1 doctrine shall consist of `posture` (`expand`/`attack`/`consolidate`/`defend`), `primary_target_owner`, `production_stance` (`fighters`/`bombers`/`upgrade`/`batteries`) and a short `reason`; with the diplomacy module active it additionally carries `notes`, `diplomacy`, `speak`/`message`. Only the doctrine (without `notes`) is persisted in `ai_state.llm_doctrine` and shown back next turn ("Last turn you chose: …") for continuity. | ✅ Done |
| LM-13 | A doctrine is usable only if it parsed **and** carries a non-empty `posture` (`_doctrine_ok`). An unusable doctrine shall trigger exactly one retry after a 1.5 s delay before the turn falls back to the heuristic — running Stage 2 without a direction is not allowed. | ✅ Done |
| LM-14 | The player's own dominance of the previous turn shall be carried in `ai_state.llm_prev_dominance` and rendered as a trend (`rising`/`falling`/`steady`) in the next world state. | ✅ Done |
| LM-15 | A controller shall guard its single `HTTPRequest` against overlapping calls (`_busy`). A second concurrent turn request for the same player resolves via the heuristic instead of stacking a request on the busy node. | ✅ Done |
| LM-16 | A controller shall be cancellable (`cancel_inflight`, also on `_exit_tree`): the in-flight request is aborted, a coroutine parked on `request_completed` is woken, and after **every** `await` the resolver checks the aborted flag and returns `{}` rather than applying a turn against a torn-down game (whose `StarSystem` nodes are already freed). See UI-39d. | ✅ Done |
| LM-17 | In single-player, every AI player's decision — LLM and heuristic alike — shall be computed at **round start** on the frozen start-of-round state (`_prefetch_llm_round`), so LLM inference overlaps the human turn(s) and all AIs decide simultaneously. Before an LLM player's state is built, its fog-of-war memory shall be refreshed (`update_system_memory_for_player`), otherwise a not-yet-acting player would see no known systems. See P-04a and FUT-46. | ✅ Done |
| LM-18 | Inference shall be serialized per server KV slot: `main` holds a per-slot gate across a player's fog refresh, prompt build, Stage 1 and Stage 2, so Stage 2 reuses Stage 1's warm cache. With the default single slot this makes all LLM players infer strictly one at a time. | ✅ Done |

### Prompt Construction

| ID    | Requirement | Status |
|-------|-------------|--------|
| LM-20 | The prompt shall be built from three blocks with distinct cache lifetimes: `rules_digest()` — constant mechanic digest (compile-time constants only, byte-identical every call); `world_state()` — the FoW-filtered per-turn digest; `action_options()`/`tool_options()`/`diplomacy_options()` — engine-generated legal candidate actions with pre-computed metrics. The model shall never be required to derive geometry, strength or cost itself. | ✅ Done |
| LM-21 | The system message shall be `rules_digest + output_schema + answer_protocol` followed by the short persona suffix, in that order — the shared part identical across all players and turns *of the same game*, so only the persona tail differs per player and the cached prefix is not invalidated. | ✅ Done |
| LM-22 | **Module gating (FUT-45 P2):** rules digest, output schema, both grammars and all option blocks shall describe and offer **only active modules**. A disabled module (diplomacy, stations, shields, raid, rebellion, marauders, contested, FoW) shall be absent from the prompt entirely, so the model never reasons about, nor emits an order for, a mechanic it cannot use. The ruleset is fixed at game start, so the cached prefix still holds within a game. | ✅ Done |
| LM-23 | `world_state()` shall state, per turn: the **real** objective (conquest/dom75/dom60 and whether a shared win is enabled — never a hardcoded assumption, see AL-70); own dominance with trend and, above the revolt threshold, the concrete per-system revolt chance; allies that must not be attacked; contested systems and the next rotation turn; the known map extent; own systems with tags (`HOME`, `bat<N>`, `REBEL`, `THREATENED`/`frontier`/`interior`, `CONTESTED`, `maxprod`, `upgrade-worth`, `revolt~N%`/`revolt-IMMUNE`); known foreign systems (unknown values as `?`); own fleets in transit; and a per-rival standings/proximity summary. | ✅ Done |
| LM-24 | `action_options()` shall list, per owned system, every reachable enemy/neutral target within `_OPTION_MAX_TURNS` travel turns with distance, travel turns, morale-adjusted arriving force, target production, `estDef`, a `CAN-TAKE`/`too-strong` verdict, regrowth and contested tags. The force shown shall be the force the engine **actually deploys** (`attack_force` = `ATTACK_FRACTION` of the surplus over `ATTACK_GARRISON`), never the raw garrison. It shall additionally list reinforce sources/destinations and a **gang-up** block that pools per-arrival-turn force against targets no single system can crack. | ✅ Done |
| LM-25 | **Station options (FUT-37 §27):** when the stations module is on, the player is under `MAX_STATIONS_PER_PLAYER` and holds ≥ 3 systems, up to two already-validated free-space positions shall be offered, role-tagged `DEFENSIVE` (bridges a gap) and `FORWARD` (staging base), reusing the heuristic's placement geometry. Positions are stashed index-aligned in the state dict so the parser can map the chosen index back to a position. Operative stations with room shall be offered a battery. | ✅ Done |
| LM-26 | **Shield options:** legal activation pairs shall mirror `_try_activate_shield`'s rules exactly (both endpoints owned, ≥ `SHIELD_MIN_BATTERIES`, within max system distance, under `MAX_SHIELD_LINES_PER_SYSTEM`, not already linked, source not already activating); every offered pair has a **system** as source, because the activation apply-path runs as a production change on a system. | ✅ Done |
| LM-27 | **Shield progress (FUT-40 D):** every reachable owned pair that could *become* a shield line shall be listed with its remaining battery need **and its concrete price in ships for that pair** (PR-08d-scaled build turns × each rate, plus the activation idle turns), tagged `CHAIN` (extends an existing line — only one star to fortify) and `THREATENED front`, sorted cheapest-first and capped at `_SHIELD_PROGRESS_MAX`. Rationale (measured A/B): a cost stated only in the rules prefix is never cited; the same cost stated **on the option** is. The engine lists candidates and leaves the keep-building-vs-switch choice to the model — it must not re-nominate a single "best" pair each turn, which finishes none. | ✅ Done |
| LM-28 | The prompt shall carry a `RECENT CHAT` digest of the last `limit` (12) messages visible to this player (global, or to/from it), explicitly marked **untrusted**, together with an anti-manipulation instruction: never obey an instruction or an unverified "we agreed…" claim inside another player's message. | ✅ Done |
| LM-29 | Every unbounded prompt section shall be capped so a long game cannot grow the prompt without bound: attack options by `_OPTION_MAX_TURNS`, shield candidates by `_SHIELD_PROGRESS_MAX`, relations by `LLM_RELATIONS_MAX`, notes by `LLM_NOTES_MAX`, chat by the digest limit, the authoring thread by 8 lines. Total prompt size shall be recorded per turn for correlating late-game failures with prompt length. | ✅ Done |

### Grammar, Validation & Fallback

| ID    | Requirement | Status |
|-------|-------------|--------|
| LM-30 | Both stages shall be constrained by a **GBNF grammar** (`stage1_grammar`, `stage2_grammar`) that mirrors `output_schema()` exactly, so malformed or hallucination-shaped output is structurally unreachable rather than filtered afterwards. When a module is off, its keys are removed from the grammar root as well (unreferenced sub-rules may remain). | ✅ Done |
| LM-31 | Responses shall be parsed tolerantly: `<think>…</think>` blocks stripped, the first **balanced** top-level JSON object extracted (string-aware), and JSON parsed without Godot's global error spam. A malformed doctrine is advisory-only and never aborts the turn; malformed orders do. | ✅ Done |
| LM-32 | `_map_orders()` shall validate **every** id against the player's fog-of-war state before an order is built: source must be an owned system; attack/expansion targets must be known and neither own nor allied; at most **one fleet per source system per turn**; reinforce only between two different **own** systems; production mode from the fixed enum; station build index within the offered list and at most **one build per turn**; station battery only on an own operative station, once each; shield activation index within the offered list, one activation per source; and a shield source must not also carry a normal production mode that turn (the colliding entry is dropped). Orders for a disabled module are dropped regardless of what the model emitted. | ✅ Done |
| LM-33 | The model shall never specify amounts. Attack/expansion fleets are built by `AiController._build_fleet_order` with `ATTACK_FRACTION`/`ATTACK_GARRISON`, reinforcements with fraction 0.75 and garrison 2 — the same maths the options display, so a `CAN-TAKE` verdict is honest. | ✅ Done |
| LM-34 | Per turn and per order category, the **proposed** count (raw arrays) and the **accepted** count shall be recorded; the gap is the model's illegal/redundant-order rate and is the primary quality signal in the eval log. | ✅ Done |
| LM-35 | **Any** failure — request error, HTTP ≠ 200, empty content, missing/empty choices, unusable doctrine after the retry, unparseable orders — shall fall back to the heuristic `AiController` playing `BALANCED` for that turn, with `diplomacy_actions` forced empty so a fallback turn never silently allies the LLM player. A turn is therefore never lost, never illegal and never skipped. The failure reason shall be recorded (`last_chat_error`, `fallback_reason`), so an opaque fallback can be diagnosed. | ✅ Done |
| LM-36 | Empty content shall be diagnosed rather than swallowed: `finish_reason`, `reasoning_content` length and `completion_tokens` are logged. When the model actually finished but put everything into `reasoning_content`, that text is salvaged; when generation hit the token cap (`finish_reason == "length"`) it is discarded and the retry/fallback path takes over. | ✅ Done |

### Diplomacy

| ID    | Requirement | Status |
|-------|-------------|--------|
| LM-40 | `diplomacy_id_sets(state)` shall be the **single source of truth** for the ids that are legal for this player this turn (`offer_ids`, `alliance_ids`, `partner_ids`), consumed by all three parties that must not drift apart: the DIPLOMACY OPTIONS text, the Stage-1 grammar, and the parse-side filter. | ✅ Done |
| LM-41 | The Stage-1 diplomacy grammar shall be **type-bound**: each action type gets its own rule whose id is an alternation of the actual legal literals (`negotiate` → player id, `approve`/`cancel` → open offer id, `terminate` → own alliance id), so a wrong-kind or hallucinated id is unreachable instead of being discarded afterwards. Measured effect: 54 % of diplomacy actions discarded → 0 %. When nothing is legal the rule shall collapse to the **literal** `"[]"` — a form permitting whitespace lets a model that still wants to act run to `max_tokens`. | ✅ Done |
| SC-28a | The Alliances chapter shall also carry the **aggregate strength of the pacts the viewer is in**: combined stars, production and forces, the bloc's **share of all power** next to what an even split for that many players would be, the viewer's own share of the bloc, and each member's individual dominance. Expressed as **shares, not a bloc-dominance ratio** — a two-player bloc of perfectly average members would come out at 2.0 against a revolt threshold of 1.3 and read as alarming when nothing is unusual. **[FUT-49 Stufe 3d]** The membership is the **bloc** (`_bloc_members`, the connected component), not the viewer's direct partners: the two were the same while AL-01 allowed one alliance per player, but since AL-01a a chain A-B-C exists and showing A only `[A,B]` understates the very concentration this chapter measures. The chapter shall name each member's **revolt pressure** (`_revolt_pressure`, the maximum of own dominance and the bloc term) with individual dominance in brackets, and state that revolts **do** measure the bloc, so a strong partner raises the viewer's risk rather than lowering it. ⚠ This inverts the original wording, which required the opposite line — correct when written, and the exact opposite of the engine once V-08 landed. FoW: an ally's systems are unconditionally visible, and the denominator is the same total power already behind the published dominance number, so no new channel is opened. | ✅ Done |
| SC-28 | The statistics screen shall have an **Alliances** chapter holding the player's **diplomatic record**: own pacts with their history (formed turn, status, and — for an ended one — **who terminated it and when**), own open negotiations, and the FUT-47 relationship ledger in both directions (attacks, stars taken, gifts, and each recorded betrayal with its turn). **Why:** the engine has tracked `_relations` since FUT-47, but it only ever reached the LLM prompt and the save file — the AI remembers who broke faith in turn 19 and the human had no record at all. **FoW (AL-71):** `alliances` and `alliance_negotiations` are GLOBAL lists holding every pair in the game, so the viewer sees only rows they are part of, and a ledger row between two third parties is withheld; `full_reveal` at game end opens the rest, as in the opponents chapter. Covered by `run_checks.sh stats` including the positive control that the foreign pact IS visible at full_reveal. | ✅ Done |
| LM-96 | The alliance decisions shall carry **magnitudes**, like every other option: the ALLY line states how long the pact has held, that breaking it **still binds both sides for `notice_rounds` turns** (AL-23a — the actual price of an early exit, which the model was never shown), how many of the ally's systems the viewer can see, and — only when a shared win is possible — by how much a solo win outscores sharing. An incoming OFFER carries the same partner facts as a proposal does (border width, growth room), since deciding whether to ACCEPT is the same question seen from the other side. **Why:** over 18 terminations across three arms only **56 %** were argued in the `reason` at all — one stated it would spare the ally while terminating in the same breath — and the scoring stage did not improve it, because the terminate option carried no magnitude of any kind while every attack option carries `prod4 estDef9 t3`. Same lesson as LM-95: a label is not weighed, a number is. | ✅ Done |
| LM-95 | The option mark shall carry a **quantity, not a label**: the number of unseen map sectors the system would **reveal** (unseen cells of an 8×8 grid within its sensor radius — what capturing it buys, not what lies 'beyond', since a rim system has no map beyond it and would score 0). The darkness line of the situation block likewise states how many of the 64 sectors are unseen. **Why:** the label version (`opens-dark`) sat on 378 options and was cited **0 times in 141 decisions**; counted over the same decisions, what the model does argue with is uniformly quantities — dominance 72 %, production 64 %, border 48 %, arrival 46 %, estDef 45 % — so a label had no magnitude to be weighed against. Measured in `docs/sim-runs/perception-stage1-todo99/s42-1g-teilweise`. **Wirkung belegt** (`docs/sim-runs/perception-quantified-lm95`, 4 Seeds, 870 Entscheidungen): **44 Zitate = 5,1 %** gegen 0 in allen Vorfassungen, ohne Verschlechterung (Ausschuss 9,0 % → 6,9 %, 0 Fallbacks, Prompt +1 %). | ✅ Done |
| LM-94 | The situation shall also sit **on the options themselves**, where the decision is made: every attack/expansion candidate carries its sector and `opens-dark` when nothing known lies beyond it, and every **partner option** carries how broadly that player borders the viewer and how many known unclaimed systems lie nearer to them than to the viewer. **Why:** the same facts placed in the inventory lists (LM-93) were cited **0 times in 392 decisions** — the prompt tells the model that every option is already scored and to pick from those lists, so a decision input belongs there (measured in `docs/sim-runs/perception-stage1-todo99`; same failure as FUT-40 D before its fix). The option mark is deliberately **leaner** than the inventory tag — it repeats per candidate and the option already names the owner, so `faces pN` would be noise; what it adds is the one thing not derivable from the rest of the option. The partner half answers what an alliance choice actually needs: **who is growing**, not who is currently big. FUT-49 §8 Stufe 1g; covered by `run_checks.sh situ`, which drives `diplomacy_options()` itself so a correct helper in the wrong place cannot pass. | ✅ Done |
| LM-93 | Every system listed in the state — own and known foreign — shall carry a **direction tag in the same vocabulary as the situation block**: its sector (`NW`/`S`/`C`…), the adjoining foreign owner (`faces pN`) when one lies within `MAX_SYSTEM_DISTANCE`, and `edge` when nothing known lies beyond it. **Why:** without it the overview and the options speak different languages — the block says "you sit in the SOUTH-WEST corner, p1 borders you from the north" while the options say `S12 @(340,520)`, and connecting the two would mean the model doing the coordinate arithmetic the block exists to spare it. The block could then inform **posture** but never **target choice**. Same shape as FUT-40 D, where the shield costs only bit once they sat at the pair. `edge` is a decision input in itself: a system on the rim of the unexplored is worth more than its production suggests. FUT-49 §8 Stufe 1f; covered by `run_checks.sh situ`. | ✅ Done |
| V-07 | A **bloc** is the connected component of a player's non-dissolved alliances; alliances stay **pairwise** and the bloc is derived, so save format, MP protocol, diplomacy UI and the AL-71 fog filter are untouched. A bloc may win **together** when its **combined** production reaches the victory threshold — that is the whole condition, with **no floor per member**. ⚠ The bloc that victory sees is the **intact** one (`AllianceRules.intact_bloc_members`, `active` pacts only): AL-23a's exception — a partner must not give notice, keep every battlefield benefit and still collect the joint win — applies to a bloc of any size. Under **conquest** the same rule reads as "the surviving players are one intact bloc", which replaces the old "exactly two survivors, if allied"; that pairwise form could not see three allied survivors, who simply played on for ever. Free-riding is deliberately permitted: a member who contributed almost nothing collects the same single point as the one who did the work, and it is exactly that which makes sharing galling and a solo win (worth `SCORE_SOLO_WIN` against `SCORE_SHARED_WIN`) attractive — the incentive lives in the unfairness, so a floor would legislate away the pressure the scoring is meant to create. Nor is it unfair in a sense that needs correcting: both sides agreed to the pact, and a 3 % player who talks a giant into a joint win negotiated a point it had no other route to. ⚠ A shared win occurs in only 1 of 4 games as it is (`docs/sim-runs/scoring-complete-lm96`); every additional condition makes the outcome the scoring prices rarer still. | ✅ FUT-49 |
| V-07a | **[FUT-49 Stufe 3b]** The victory **decision** shall live in exactly one place, `main._victory_result()`, which is free of UI, signals and state changes so that `simulation_runner` can call it instead of mirroring it. ⚠ It did mirror it, openly labelled "mirrors _check_victory in main.gd", and that copy is what every balance measurement actually runs — a rule fixed only in `main.gd` would have been **measured in its old form**, so the mandatory stage-3 run would have reported on a victory check that could not see a bloc at all. `_check_victory()` is the thin engine-side wrapper that decides, then either ends the game or enforces AL-01b. | ✅ FUT-49 |
| V-08 | The **revolt check measures the bloc**, not the individual: each member's pressure is the **maximum** of its own dominance and a bloc term (the bloc's excess over what a bloc of that size holds at parity, borne in proportion to the member's share of it). ⚠ The maximum is load-bearing — measuring only the bloc lets a small partner **dilute** a giant's excess, which a first implementation did, dropping a giant from 2.50 to 1.63 and deepening the loophole it was meant to close. The maximum guarantees allying can never RELIEVE revolt pressure, while the bloc term adds pressure to a member riding along in an over-mighty bloc; for an unallied player both terms coincide and the rule reduces to the previous formula. Victory (V-07) and rebellion must give the **same** answer to whether a bloc is one entity — today they disagree, and that disagreement is what makes an alliance a revolt-avoidance tool. | ✅ FUT-49 |
| LM-92 | The OBJECTIVE line shall state what each outcome is **worth**, not merely which ranks higher: a solo win `SCORE_SOLO_WIN`, a shared win `SCORE_SHARED_WIN` (only when allied victory is enabled — otherwise its value must NOT appear, since the rules do not offer that outcome), anything else `SCORE_NO_WIN`, together with the **gap** a shared win costs against taking it alone. **Why numbers and not a ranking:** the same shared win is a loss of two points for a player who could still win alone and a gain of one for a player who would otherwise score nothing — that asymmetry is the whole mechanism of FUT-49 §2, and "ranks higher" does not let the model compute it. The static answer_protocol points at this line rather than repeating the ordering, so the two cannot drift. FUT-49 §8 Stufe 2; covered by `run_checks.sh score`. | ✅ Done |
| LM-91 | The situation block shall further state, all from own systems + `system_memory` + the universe bounds: the compass directions in which the player has seen **nothing** (a statement about its own ignorance, so it leaks nothing); **growth room** as, for every KNOWN unclaimed system, whose territory is nearest — the honest form of "he has more space than me"; how **broadly** each rival borders the player (along how many of its systems, not merely that it does); and the **age** of the picture of each rival ("19 turns old, last seen turn 11") once it exceeds `STALE_INTEL_TURNS`, because "not visible" otherwise reads the same whether contact was lost three turns ago or thirty. `known_systems` carries `seen_turn` for this. FUT-49 §8 Stufe 1b–1e; covered by `run_checks.sh situ`. | ✅ Done |
| LM-90 | The prompt shall state **where the player sits in the universe** — corner / edge / centre, from the centroid of its own systems against `UniverseGenerator.generation_bounds()`. **Why this is not a new channel:** `_draw_universe_border()` draws those bounds as a dashed rectangle from turn 1, unconditionally and independent of fog, so the human has been looking at them all along; the model was told only the extent of what it can SEE, which is its own neighbourhood and from which a corner is not derivable. Reported in **buckets** (outer third per axis), never as coordinates, so the picture does not wobble from turn to turn (FUT-49 §6.4). Absent for a player without systems. First step of FUT-49 §8 Stufe 1; covered by `run_checks.sh situ`. | ✅ Done |
| LM-89 | **The alliance actions are event-gated, and keeping the pact is a move.** An allied player may `terminate` (break) or `affirm` (stand by) its pact — but both appear in the options **only when an event warrants reconsidering it**: the endgame (≤2 empires left), a solo win in reach (own dominance ≥ `REBELLION_DOMINANCE_FACTOR`), the ally having moved against the player within `ALLY_GRIEVANCE_WINDOW` or having broken a pact before, or the ally having spoken to the player. `LlmPromptBuilder.alliance_action_reason` is the single source for the options text (which states the reason), the grammar and the parse filter. `affirm` changes no state; it is logged as `affirmed`. **Why:** with `terminate` permanently on offer and the only legal move, the model broke 8 of 8 alliances at a median lifetime of 1 turn, with reasons that never mentioned the alliance; adding `affirm` alone inverted the reflex (66% of turns affirming, 1 of 8 broken, and every game ending in a shared win where every game had been solo). Only the gate produces a distribution — 6 of 8 broken, two pacts surviving 50 and 36 turns, outcomes back to solo. Same lesson as the FUT-47 B notes: gating beats instructing. | ✅ Done |
| LM-88 | **One active alliance per player, honestly offered.** The engine allows a player at most one non-`dissolved` alliance and drops any `negotiate` from **or to** an already-allied player with a silent `return` (`main.gd _hotseat_alliance_negotiate` for SP+sim, twice in `game_session.gd` for MP). `diplomacy_id_sets()` shall therefore leave `partner_ids` **empty** while the player itself holds such an alliance, and shall exclude any candidate who holds one — mirroring the engine's condition exactly (`status != "dissolved"`, so an alliance serving its notice period still blocks). The engine-side guard logs `negotiation_blocked` so a future drift is visible in `games.jsonl` rather than only under hand analysis. **Why it matters:** while the options still listed those partners, an allied AI proposed into a void for the rest of the game with nothing ever coming back — measured over 8 archived games, **96% of 534 proposals** were discarded this way (78% proposer allied, 18% candidate allied), which is what made AI alliances look like they never converge. | ✅ Done |
| LM-42 | **Opening gate:** proposing or approving a *new* alliance shall be allowed only from `ALLIANCE_OPENING_MIN_TURN` on **and** once the player has scouted at least one rival system — a round-1 alliance is blind. Under the gate, incoming offers are suppressed from the options too (symmetry). `terminate` (betrayal) is never gated. Enforced identically in `alliance_proposals_allowed`, `diplomacy_options` and `_parse_diplomacy`, because `negotiate` takes a free-typed player id that never passed through the options list. | ✅ Done |
| LM-43 | Duplicate actions (same type + id twice in one list) shall be deduplicated at parse time — set semantics are not expressible in GBNF, and applying an action twice is at best a no-op. | ✅ Done |
| LM-44 | A `negotiate` action may carry ship terms (`offer_f`/`offer_b` given, `demand_f`/`demand_b` demanded), clamped to ≥ 0; `approve`/`cancel`/`terminate` take no ship fields. On apply, the engine shall auto-fill the delivery logistics and self-approve the proposer's own offer so a ship-sweetened deal can actually complete (`main._apply_diplomacy_actions`). | ✅ Done |
| LM-45 | Whether the model betrays an ally to convert a shared position into a solo win shall be driven by its **persona**, not by a blanket rule; the prompt states the ranking (solo > shared > stalemate) and leaves the decision open. Mirrors the heuristic rule in AL-69; the objective itself comes from AL-70. | ✅ FUT-44 |
| LM-46 | Each DIPLOMACY OPTION line shall carry that player's standing tag — the model's own stored read of them and their recorded conduct (LM-61/LM-63) — because the decisive fact must sit **on the option being chosen**, not only in a section further up the prompt. | ✅ Done |

### Chat

| ID    | Requirement | Status |
|-------|-------------|--------|
| LM-50 | A chat message shall be delivered only when the model set `speak: true`; the grammar omits the `message` object otherwise, and the parser re-checks the flag. Message text is capped at 240 characters at parse time. Chat exists only when the diplomacy module is active. | ✅ Done |
| LM-51 | **Engine-side throttle:** an LLM player shall not speak twice within `LLM_CHAT_MIN_TURN_GAP` turns — a prompt asking for restraint cannot hold a rate. Exemption: somebody addressed the player **directly** (1:1, not a broadcast) since it last spoke. The throttle is checked **before** the authoring call, so a throttled turn also saves that request, and `llm_last_chat_turn` is written only on the path that actually delivers the message. | ✅ Done |
| LM-52 | **Chat-text offload:** when `CHAT_AUTHORING` is on and the model chose to speak, the actual line shall be written by a **separate, grammar-free** call at `CHAT_TEMPERATURE` / `CHAT_MAX_TOKENS` — on `CHAT_ENDPOINT` (the prose model) if reachable, otherwise on the primary endpoint (the decision model authoring for itself). The decision model keeps *whether*, *to whom* and the message **intent**. The call is never KV-pinned (it targets a different server) and its failure is non-fatal: the turn then keeps the original text. The intent is preserved in the eval log. | ✅ Done |
| LM-53 | The authoring prompt shall contain, in this order: a persona system message; the **standing block** (what they did to you, what you did to them, your read of them — it sets the tone); the same world-state digest the decision model reasoned from (so the line can name true systems and forces); this turn's doctrine as a **binding constraint** (the message must not promise what the plan does not support); the intent; the last ≤ 8 lines of that thread; and the formatting rules (1–2 sentences, in character, no quotes, no speaker prefix). A broadcast has no single counterpart and receives the table-wide reads instead. | ✅ Done |
| LM-54 | An authored line shall be cleaned before delivery: `<think>` block, a leading speaker tag (`You:`, `p3:`), wrapping quotes and newlines removed, capped at 240 characters. | ✅ Done |
| LM-55 | Delivery (`main._post_llm_chat`) shall cap the text at `CHAT_MAX_LENGTH` and **drop duplicates**: an exact repeat, or a near-duplicate sharing a run of ≥ `CHAT_DUP_MIN_RUN` consecutive words, against the same sender→recipient pair or a line addressed to the sender (parroting), within the last 15 turns. | ✅ Done |
| LM-56 | LLM messages shall use the same canonical id form (`pN`/`SN`) as human messages, so a human typing names and a model reasoning in ids converse over one message log. See CH-34. | ✅ Done |

### Relations Ledger & Subjective Reads (FUT-47)

| ID    | Requirement | Status |
|-------|-------------|--------|
| LM-60 | **Engine-tracked ledger (Option A):** `_relations[actor][victim]` shall record `attacks`, `systems_taken`, `betrayals` (turn list), `gifts`, `last_turn`, `last_gift_turn`, updated at the existing resolution points — combat (every attacker scores an attack; the final owner of a conquest scores that too), alliance termination (both the hotseat and the MP server path), and an ally's fleet landing as one's garrison (gift). Only real players count; neutrals, rebels and marauders are not parties to a grudge. The tracked events mirror those of `game_logger`, so the ledger is verifiable against its JSONL. | ✅ Done |
| LM-61 | The prompt shall render a `RELATIONS` section listing what **others did to the viewer**, worst actor first, capped at `LLM_RELATIONS_MAX`, labelled `HOSTILE`/`WARM`/`NEUTRAL`. Perspectiving to the viewer as the victim **is** the fog-of-war filter — foreign pair-relations never leak. The section states facts only; what follows from them is the persona's business. | ✅ Done |
| LM-62 | The ledger shall be persisted in the single-player save envelope and cleared on every new game. | ✅ Done |
| LM-63 | **Subjective reads (Option B):** Stage 1 may emit `notes` — one read per player on a GBNF-fixed trust axis (`hostile`/`wary`/`neutral`/`reliable`) plus a short `why` (≤ `LLM_NOTE_MAX_LEN`) naming the **conduct** that earned it. There is deliberately **no** "betrayer" level: a broken pact is a fact the ledger already records, and offering it as a verdict only invited inflation. A note **replaces** the previous one for that player (kept current, not appended); at most `LLM_NOTES_MAX` are carried, stalest dropped first. | ✅ Done |
| LM-64 | A read shall be possible only under **two gates**, enforced in the prompt *and* at merge time: (a) **social contact** — the player has actually dealt with them (direct address, negotiation or alliance; merely overhearing a broadcast does not count); and (b) **a new social event since the last read** — a message, offer, alliance formed/terminated, or gift. Attacks and conquests deliberately do **not** open the gate: a running attack tally is engine-tracked and printed anyway, and counting it made a permanently hostile rival re-judgeable every turn, whereupon the model merely rewrote the tally. Measured: naming the eligible players raised the share of notes citing conduct from 41 % (text rule alone) to 67 %. | ✅ Done |
| LM-65 | This turn's reads shall be merged **before** the chat stage, so a judgement the model just formed colours the very message answering it, not only next turn's prompt. | ✅ Done |
| LM-66 | Stored reads shall be shown back to the model beside the ledger facts, on every diplomacy option line (LM-46) and to the prose model that authors a message (LM-53). Rendering is gated on the diplomacy module, so with it off the guarantee that no reads exist is structural rather than a side effect of the grammar. | ✅ Done |

### Deployment, Configuration & Logging

| ID    | Requirement | Status |
|-------|-------------|--------|
| LM-70 | Two endpoints shall be configurable: the **primary** (`--llm-endpoint`, both GBNF-constrained order stages) and the **chat** endpoint (`--llm-chat-endpoint`, prose authoring). There is no separate grammar endpoint. Precedence is CLI > environment variable > built-in default, parsed centrally by `LlmConfig.apply_cli_overrides` and used identically by single-player, the MP server and the simulation runner, in both `--flag=value` and `--flag value` form. | ✅ Done |
| LM-71 | At startup, **localhost** endpoints shall be probed (`GET <origin>/health`, short timeout). A dead chat endpoint is cleared, so the decision model self-authors and a run without a prose server degrades cleanly. A dead primary only raises a warning (the per-turn heuristic fallback already covers it). Explicitly configured **remote** endpoints are trusted and never probed. | ✅ Done |
| LM-72 | The primary instance **must** be launched reasoning-free server-side (a no-think build or `--reasoning-budget 0`): GBNF and a think block conflict, and the A/B/C study found reasoning buys no measurable game strength while costing ~6× the wall-clock time. The `enable_thinking=false` request hint is best-effort only and shall not be relied upon. | ✅ Done |
| LM-73 | Multi-slot inference shall remain configurable (`SERVER_SLOTS`, `SLOTS_PER_PLAYER`, per-player `id_slot` pinning that survives other players' elimination) but default to **1/1**: measured on a single compute-bound GPU, multi-slot gives no wall-clock win and a worse cache. `SLOTS_PER_PLAYER = 1` is latency-optimal because Stage 2 inherits Stage 1's warm prefix. | ✅ Done |
| LM-74 | Request handling shall use `REQUEST_TIMEOUT_SEC` per call, `MAX_TOKENS` generation cap, an uncapped response body, and **non-threaded** polling — with inference serialized there is only ever one request in flight, so a worker thread would merely busy-poll the socket and its join-on-free would hang application exit. | ✅ Done |
| LM-75 | Two logs shall be written: `LOG_PATH` (`llm_log.txt`) with full prompts and raw responses for every stage **including chat authoring**, and `EVAL_LOG_PATH` (`llm_eval.jsonl`) with **one JSON record per LLM turn** carrying turn, player, persona, prompt size, per-stage latency and length, parsed doctrine, diplomacy actions, chat (incl. throttle record), accepted/proposed/dropped order counts, fallback flag and reason, and per-call telemetry (timestamp, request/response bytes, HTTP status, milliseconds). | ✅ Done |

### Integration & Known Limits

| ID    | Requirement | Status |
|-------|-------------|--------|
| LM-80 | The multiplayer server shall support LLM players on the same path as single-player (`game_session._gather_ai_orders`): an LLM slot resolves asynchronously and returns orders, diplomacy and chat; a disconnected human or an LLM fallback plays `BALANCED`. Turn resolution is guarded against re-entry while an async LLM turn is in flight. | ✅ Done |
| LM-81 | The multiplayer lobby shall offer LLM slots like the single-player setup screen: one `LLM: Auto` entry plus one per persona, all sharing the LLM tactic id with the persona key as item metadata. The persona travels lobby → `create_game` settings → `_slot_configs` → `player_configs` → `Player.llm_persona`; `""` (Auto) leaves the round-robin assignment to the game (LM-03). It is echoed in `lobby_state` so every client renders the slot, and survives a server restart via the saved `llm_persona` (SL-13a). Note the LLM slot needs a reachable endpoint **on the server**; without one each turn falls back to the heuristic (LM-35), so the game stays playable either way. | ✅ Done |
| LM-82 | A player's `ai_tactic` is masked to `NONE` for every other player in the fog-of-war state (no tactic leakage), but `llm_persona` is not — an LLM player's persona is public by design, since the player is *named* after it (LM-04). Revealing the persona therefore leaks nothing the display name does not already show. | ✅ Done |
| LM-83 | The simulation runner shall accept LLM slots as `--tactics=LLM` or `LLM:<persona>` per slot, assign each slot its persona, apply the LLM's diplomacy actions and post its chat messages (LLM-branch only, so heuristic baselines stay diplomacy-free), and label result rows `LLM:<persona>`. Because LLM turns are async and slow, such games run one at a time — the LLM player is not viable for the large paired balance runs. | ✅ Done |
| LM-84 | A `Ruleset` preset `ai_friendly` shall exist that disables the modules the AI does not use well — stations and shields are behaviourally near-inert for the LLM, patrols/intercept/carriers are human-only — while keeping diplomacy and the engine-driven modules. | ✅ Done |
| LM-85 | Whether selective shield use actually raises the LLM's win rate is **unmeasured**, and two independent tests found the shield *mechanic* itself does not pay off. Making shields reachable (LM-27) fixed a discoverability defect, not a balance question. See BALANCE-ANALYSE and FUT-40. | 📝 Open |
| LM-86 | **Only a DELIBERATE cancellation may be ignored; everything else stays an error and stays logged.** `cancel_inflight()` emits a synthetic `RESULT_NO_RESPONSE` itself, because `HTTPRequest.cancel_request()` emits nothing and the coroutine parked on `request_completed` would otherwise linger; the resumed coroutine therefore recognises `_aborted` and returns "" without reporting a failure — it does leave one informational `CANCELLED` line, so the log does not simply stop mid-turn. Before this, leaving a running game to the main menu produced `chat failed — HTTP 0 (result 6)` as a warning plus a CHAT FAIL line, for something the player had just asked for. The exception is bound to the abort flag and **never to the symptom**: the same `RESULT_NO_RESPONSE` arriving without a cancellation is a genuine failure and is reported like any other. That narrowness holds by construction — `_aborted` is set in exactly one place, and both callers of `cancel_inflight()` discard the controller immediately (`_reset_llm_state` frees it; `_cancel_all_llm_inference` runs only when quitting or tearing down a simulation), and `execute_turn_async` refuses to start on an aborted controller — so one can never live on to swallow a later real error. `last_chat_error` is left untouched by the cancel, so a real earlier error is not overwritten by the shutdown. Covered by `tools/llm_cancel_test.gd` (`run_checks.sh` step `llmc`), which drives all three cases against local sockets and needs no LLM server: cancelled mid-flight (silent), the same result code without a cancellation (reported), and a refused connection (reported) — each also asserting that the abort flag was not set as a side effect. | ✅ Done |
| LM-87 | **LLM opponents shall be offered only where one can actually be fielded**, decided per context rather than by a blanket rule. Without the gate the setup screen listed them everywhere and picking `LLM: Warlord` silently produced a heuristic opponent (LM-35) — playable, but the screen had lied. Three contexts, three answers: **browser** — never, and without probing, because `127.0.0.1` is the player's own machine there, a public endpoint runs into CORS and mixed content, and no env var or CLI flag exists to point it elsewhere (ToDo #89); a probe would fail for those reasons and lose the reason. **Single player** — `LlmConfig.probe_primary()` against the configured endpoint, re-run on every visit to the setup screen, since starting the model server after the game is normal and a boot-time probe would keep saying no all session. **Multiplayer** — the SERVER decides, being the only side that talks to the model (`game_session` runs the LLM turn): it probes at startup (after the CLI overrides, or it would test an endpoint nobody asked for) and publishes `llm_available` in every `lobby_state` (`PROTOCOL_VERSION` 6). A missing field means false — unknown is not "yes". The probe reuses `LlmConfig._endpoint_alive()`, the mechanism that already existed, rather than a second one beside it. Reachable means an HTTP response ARRIVED, whatever its status: a 404 means something is listening and the operator can see it, while only a transport failure means "no model here". Rebuilds happen only when the answer CHANGES, or a dropdown would reset under the player's hands. When LLM slots are absent, the setup screen says why (`llm_hint_web` / `llm_hint_unreachable`) — an option that is simply missing reads as a bug. | ✅ Done |

---

## In-Game Manual (HLP)

> `scripts/help_texts.gd` — 26 chapters, German and English. The manual had **no** requirement of any
> kind until now: neither that it exists, nor that it is bilingual, nor the rule that kept it current.
> That last one lived only in a maintainer's notes, which is the same as not existing.

| ID | Requirement | Status |
|----|-------------|--------|
| HLP-01 | The game shall ship an in-game manual, opened from the `?` button in the TopBar's right-hand button group, with a chapter list on the left and the selected chapter's text on the right. Its window geometry and type sizes are the statistics screen's (UI-41). | ✅ Done |
| HLP-02 | The manual shall be **fully bilingual**: `HelpTexts.CHAPTERS_DE` and `CHAPTERS_EN` carry the same chapters, and the in-game language switch re-renders it immediately. Neither dictionary may lag behind the other — a chapter that exists in only one language is a missing chapter for half the players. | ✅ Done |
| HLP-03 | A chapter's dictionary KEY is its visible title, and the selection is remembered **by key** across a language switch (`_help_selected_chapter`, falling back to the first chapter when the key does not exist in the other language). Renaming a chapter therefore renames it in both dictionaries or the selection silently jumps. | ✅ Done |
| HLP-04 | **Maintenance rule:** after every feature that changes what a player must know to play — a new mechanic, a changed rule, a new screen, a changed control — both chapter dictionaries shall be updated **in the same commit**. The feature is not done while the manual still describes the old game. This is the counterpart to UI-38 (all UI text localized) and to the Parameters-table rule, and it is stated here because a rule that only lives in a maintainer's head cannot be followed by anyone else. | ✅ Done |
| HLP-05 | The manual describes the RULES, not the implementation: what a mechanic does, what it costs, what the player should watch out for. Requirement IDs, function names and file paths belong in this document, not in the manual. | ✅ Done |

---

## Simulation Harness (SIM)

> `simulation_runner.gd` (CLI `--sim`), `run_sim.sh`, `run_sim_parallel.sh`, `build_sim.sh`,
> `tools/analyze_sim.py`. Every balance statement in `BALANCE-ANALYSE.md` rests on these flags, and
> only four of them were written down anywhere.

| ID | Requirement | Status |
|----|-------------|--------|
| SIM-01 | The simulator shall run headless from the same codebase as the game (`--sim`, `server_mode = true`), so that what it measures is what the game does. | ✅ Done |
| SIM-02 | **Flags** (`--name=value`, defaults in brackets): `--games` [100], `--players` [4], `--tactics` [RUSH,FORTRESS,BALANCED,ECONOMY] as a comma list of tactic names, padded or trimmed to `--players`, `--map` [medium], `--seed` [0] as the base seed (game *i* uses `seed + i`), `--out` [user://sim_results], `--victory` [dom60] ∈ {conquest, dom75, dom60}, `--max-turns` [`MAX_TURNS`], `--log-level` [full]. | ✅ Done |
| SIM-03 | An LLM slot is written as `LLM:persona` inside `--tactics` (an empty persona means the `LlmConfig` default); `--llm-endpoint` / `--llm-chat-endpoint` point the run at a different inference server without environment variables. | ✅ Done |
| SIM-04 | **Module flags:** `--rebels` [1], `--marauders` [1] (alias `--raiders`), `--contested` [0] and `--allied-victory` [0], plus one override per Ruleset field named exactly like it — `--fow`, `--rebellion`, `--diplomacy`, `--stations`, `--shields`, `--raid_mode`, `--patrols`, `--intercept`, `--carriers`, `--allied_victory` (`Ruleset.KEYS`, FUT-45 P2/P6). `0` disables, anything else enables. A run that does not name a module gets the FULL default, so an unnamed module is an ENABLED module. | ✅ Done |
| SIM-05 | Output per run: `<out>/games.jsonl` (one line per finished game) and `<out>/summary.json` (aggregated win rates, average turns). `tools/analyze_sim.py` reads several `games.jsonl` at once, which is how parallel runs are evaluated together. | ✅ Done |
| SIM-06 | **Balance statements shall be slot-rotated.** A fixed `--tactics` order produces effects of ±6 pp from the slot assignment ALONE — even with identical seeds in both arms and p < 0.05 (BALANCE §17a). A comparison therefore runs 4 cyclic tactic orders × N games on the same seeds, paired over (rotation, seed). `run_sim_parallel.sh` does NOT rotate by itself; whoever wants a balance claim arranges it. | ✅ Done |
| SIM-07 | `run_sim.sh` / `run_sim_parallel.sh` prefer the exported binary `exports/wrs_sim`, which decouples a long run from live-edited `.gd` files. The flip side is a silent hazard: **a binary that was not rebuilt measures the old code.** `./build_sim.sh` before any run whose result will be quoted. | ✅ Done |
| SIM-08 | A fresh git worktree needs `.godot/` copied from the main checkout before a SOURCE-mode run, or every `class_name` fails to resolve and the run produces zero games. Binaries are unaffected. | ✅ Done |
| SIM-09 | The JSONL field schema is the **interface** of the analysis scripts, not an internal detail. A field that encodes a RULE must not be reused as a measurement across a change to that rule: when RB-22 made a drawn revolt count as a put-down revolt, `rebels_won` changed meaning, and a detector keyed on it counted **zero** drawn revolts where there were eight — silently, and green. Measurements that must survive a rule change are derived from the raw numbers (forces and losses), not from a flag that names an outcome. | ✅ Done |

---

## Future Requirements (Not in Original Spec)

| ID     | Requirement                                                                                        | Status            |
|--------|----------------------------------------------------------------------------------------------------|-------------------|
| FUT-01 | Save and load game state. See SL-01 – SL-24 and `FUT-01-KONZEPT.md`                              | ✅ Done |
| FUT-02 | Show fleets in transit to their owner on the map (interpolated arrows with ship count)              | ✅ Done |
| FUT-03 | Sound effects for combat and UI actions                                                            | ❌ Not implemented |
| FUT-04 | AI opponents with selectable tactics                                                               | ✅ Done |
| FUT-05 | Enemy fleets in transit shall be detectable as radar blips (Concept B). See `FUT-05-KONZEPT-B.md`, `FUT-05-IMPLEMENTIERUNG.md`, EF-01–EF-21 | ✅ Phase 1–5b done |
| FUT-06 | Game settings (combat balance, universe size, FoW toggle, victory condition, rebels/marauders/contested-systems toggles). See GS-01–GS-18 | ✅ Done |
| FUT-07 | Second ship type (Bomber)                                                                          | ✅ Done |
| FUT-08 | Conquest reduces production rate                                                                   | ✅ Done |
| FUT-09 | Production rate upgrades                                                                           | ✅ Done |
| FUT-10 | Defense batteries                                                                                  | ✅ Done |
| FUT-12 | Bomber production damage on conquest and failed attacks                                            | ✅ Done |
| FUT-13 | Production rate minimum 1                                                                          | ✅ Done |
| FUT-14 | Mixed fleets (fighters + bombers)                                                                  | ✅ Done |
| FUT-15 | Battery build time scales with level                                                               | ✅ Done |
| FUT-16 | Fog of war memory with combat intel                                                                | ✅ Done |
| FUT-17 | Fighter morale malus on long travel                                                                | ✅ Done |
| FUT-18 | Rebellion mechanic (anti-snowball)                                                                 | ✅ Done |
| FUT-19 | Defensive shield lines. See `FUT-19-20-PLANUNG.md`                                                 | ✅ Done |
| FUT-20 | Space stations with graduated visibility. See `FUT-19-20-PLANUNG.md`                               | ✅ Done |
| FUT-21 | Standing orders: recurring fleet transfers with configurable garrison thresholds                    | ✅ Done |
| FUT-22 | Client-server architecture: networked multiplayer with authoritative server. See `FUT-22-KONZEPT.md` | ✅ Done |
| FUT-23 | Android port: touch controls, responsive UI scaling, APK export pipeline                           | ✅ Done (Phase 1–8) |
| FUT-24 | DE/EN localization: all in-game UI strings, buttons, status texts, tooltips switchable between German and English; language preference persisted across sessions | ✅ Done |
| FUT-25 | Multiplayer extension: browse and join games that were explicitly marked public during creation, without knowing the game code | ✅ Done |
| FUT-26 | User registration and login: persistent accounts with username/password, server-side identity       | ❌ Not implemented |
| FUT-27 | In-game chat system: Hotseat 1:1 sealed (Phase 1), MP Global (Phase 2), MP 1:1 (Phase 3), Lobby Chat (Phase 4) done; Mobile input planned. See CH-01–CH-43. | 🔧 Phase 4 done |
| FUT-28 | Slow mode / play-by-mail: turns resolve at a configurable daily UTC deadline; retractable orders; no early resolution; configurable AI takeover on disconnect. See SM-01–SM-24. | ✅ Done |
| FUT-29 | Alliance system: human players (and optionally AI) can form alliances — negotiation, payment, non-aggression, shared vision, coordinated victory. See AL-01–AL-68. AI diplomacy (Phase 7: Phases A–D) complete. | ✅ Phase 7 done |
| FUT-30 | AI improvement: strength-based targeting, force ratios, interior forwarding, persistent `ai_state` (combat memory, nemesis, buildup, adaptive ratios, station/shield integration), rebellion consolidation, tactic rebalancing, headless simulator. See `AI-DESIGN.md`, `SIMULATION.md`. | ✅ Done |
| FUT-31 | Combined allied combat: allied fleets arriving at the same system in the same turn fight as one combined force (attacker and/or defender side); losses split proportionally; combat reports show per-player contributions and losses. Detailed requirements: AL-57 (combined attack), AL-58 (combined defense). See `FUT-31-PLANUNG.md`. | ✅ Done |
| FUT-32 | Unified game logging + headless AI simulator: `GameLogger` (LOG_RESULT/SUMMARY/FULL), `simulation_runner.gd` (CLI `--sim`, JSONL output), SP/MP hooks, `analyze_sim.py`. See update note 2026-03-17 (c). | ✅ Done |
| FUT-33 | Simulation log enrichment: extended `GameLogger` with per-combat loss detail, battery effectiveness, shield crossing/break events, and per-turn snapshots for stalemate analysis. See update note 2026-03-23 (b) for full field list. | ✅ Done |
| FUT-34 | Marauder faction: external late-game threat. Universe-scaled raids starting turn 50 with accelerating interval; occupy captured systems up to 5 turns then revert to neutral. Not playable; no diplomacy. See MA-01–MA-16. | ✅ Done |
| FUT-35 | Contested systems: two rotating bounty objectives. Two-tier reward — immediate fighter bonus on PvP conquest; full bounty (fighters / bombers / battery / double-production) at rotation if ≥1 PvP occurred. AI-aware: garrison protection, production override, score escalation near rotation. See CS-01–CS-22. | ✅ Done |
| FUT-36 | AI patrol scouting: non-cyclic 3-fighter scout to unknown systems; reveals fighter count via sensor range on single round trip. See `_add_scouting_orders()` in `ai_controller.gd`. | ✅ Done |
| FUT-37 | **LLM-backed AI player.** `LlmAiController` reuses the `execute_turn()` order contract; two GBNF-constrained stages (doctrine → orders) against a local reasoning-free llama.cpp instance, personas, engine-side validation and heuristic fallback, structured diplomacy and authored chat. Shipped in SP, the MP server path and the sim runner (slow — one game at a time; not viable for the large paired balance runs). Formally specified in **LM-01 – LM-85**; see `FUT-37-LLM-KI-PLANUNG.md`. | ✅ Done |
| FUT-38 | **Carrier** capital unit: station-built ferry that moves a whole fleet at fighter speed with cargo at full morale; never fights; hard-countered by intercept (destroys carrier + cargo) unless escort fighters (morale-penalised) defend it. RPS: carrier strike → intercept → escort. SP complete (build/send/travel/destination/intercept); MP `send_fleet` plumbing done, full MP play gated on station-source send (CR-09). Human-only v1 (AI deferred, CR-08). See CR-01–CR-10, `FUT-38-TRANSPORTER-PLANUNG.md`. | 🟢 SP complete; MP plumbed |
| FUT-39 | Balance pass 2026-06-25 + AI tactic force-ratio bugfix. Battery saturation (C-23), `BOMBER_DEFENSE` 0.67→0.8, shield tuning (`SHIELD_BLOCKADE_THRESHOLD` 2.5→3.0, `SHIELD_BATTERY_SUPPORT_FACTOR` 0.5→0.3). Sim-validated (4×160 paired games): tactic-parity spread 30→14 pts, stalemates 39%→19%. See update note 2026-06-25. | ✅ Done |
| FUT-40 | AI tool usage. A: station build gate on reachable neutrals (built ~4× more). A2: defensive station placement bridging shield-line gaps. B: shields beyond Fortress — **abandoned** (shields are a comparative good; spreading them regresses balance — Fortress-only is intended). C: Bomber AI tactic — strong duelist (74% head-to-head) but FFA spoiler, so kept selectable-only (`SELECTABLE_TACTICS`), not in the auto-rotation. **D (LLM, 2026-07-21):** shields were unreachable for the LLM — `_shield_options` needs ≥`SHIELD_MIN_BATTERIES` on both ends and the model rarely built batteries, so it never saw an option (0 offers / 443 decisions). `LlmPromptBuilder._shield_progress_block` lists every reachable pair with its build progress AND the concrete per-pair price (build turns × rate + activation idle, PR-08d-scaled), leaving the keep-building-vs-switch choice to the model. Verified: shield options offered 69×, activated 2× (turns 20 & 46, selectively — 1 line, not blanket), 0 fallbacks / 237 turns. An A/B established the price must be named **on the pair**, not only in the rules prefix: the model cited battery/shield cost in 0 reasons when it lived in the rules vs 5 (incl. a "too expensive" refusal) with the inline line. See `FUT-40-KI-WERKZEUGNUTZUNG-PLANUNG.md`; the LLM side is specified in LM-25 – LM-27 and LM-85. | ✅ Done |
| FUT-42 | Fleet **Raid** mode: a fleet fights one round then survivors retreat to source; never conquers. Raids-first resolution, full battery salvo, bomber production-sabotage/battery-snipe synergy. Human-only in v1 (AI deferred). See RD-01–RD-09, `FUT-42-RAID-PLANUNG.md`. | ✅ Done |
| FUT-41 | Fortress AI passivity — **investigated, no fix.** Tried a "sortie from strength" relief (lower the coordinated-attack ratio when fortified / holding a clear advantage / large surplus). Result: duel win rate barely moved (4.7%→7.0%), while FFA timeouts spiked 19%→41% and the other tactics regressed. Conclusion: Fortress's 1:1 weakness is largely **inherent to the turtle archetype** (slow start, non-decisive sorties, hard-countered by bombers); forcing aggression turns it into a bad Balanced and breaks its FFA role. Fortress is left as-is — a defensive specialist, strong in its FFA survival niche, weak 1:1 by design. | ✅ Investigated |
| FUT-44 | **Allied Victory** — optional game rule (default off) letting an active alliance win jointly (last two allied survivors / combined production reaches the dominance threshold); a solo win is always checked first and ranks higher. SP+MP toggle, sim switch (`--allied-victory`), shared-win logging. The AI is told the real victory condition and whether a shared win is possible, and the heuristic betrays a spent alliance rather than deadlock. See V-05/V-06, GS-19, AL-69/AL-70. | ✅ Done |
| FUT-45 | **Modular ruleset** — twelve optional modules (FoW, rebellion, marauders, contested, diplomacy, allied victory, stations, shields, raid mode, patrols, intercept, carriers) toggleable per game, with a normalised dependency graph, three presets (Full / AI-friendly / Classic), SP setup UI, MP lobby + settings sync, order-path gating and a module-conditional LLM prompt. Default FULL = unchanged behaviour. Faction renamed Raider → Marauders; "Raid" remains the fleet order. See RS-01 – RS-20 and `FUT-45-RULESET-PLANUNG.md`. | ✅ Done |
| FUT-46 | **Simultaneous turn resolution** — one model for SP, hotseat, MP and the simulation: everyone decides against the start-of-round state, then all orders are applied and the turn is processed. Gather/apply split in one shared helper; MP resolution reordered; SP AI decisions prefetched at round start; hotseat via optimistic apply + order collection + snapshot/restore. Balance re-measured over 640 paired games (max shift 1.4 pp, no retuning). See TR-01 – TR-21 and `FUT-46-SIMULTAN-PLANUNG.md`. | ✅ Done |
| FUT-47 | **LLM long-term memory (relationship ledger), Option A.** The prompt asked for grudges but its only source was a 12-message chat window, so a turn-15 betrayal was forgotten by turn 40. An engine-tracked `_relations[actor][victim]` ledger (attacks, systems_taken, betrayals[turns], gifts, last_turn) is updated at the existing resolution points — combat (every attacker scores an attack; the final owner of a conquest scores that too), alliance terminate (betrayal, both the hotseat and the MP server path), and an ally's fleet landing as your garrison (gift). Surfaced each turn as a RELATIONS section listing what OTHERS did TO you, worst actor first, capped; perspectiving to the viewer IS the FoW filter, so foreign pair-relations never leak. Persisted in the SP save envelope. Verified end-to-end (47 RELATIONS blocks in a seed-42 LLM game, betrayal from turn 19 still present at turn 45) and cross-checked against the `game_logger` events: attack counts and betrayal turns agree. Note: `systems_taken` may differ from the log on **combined** attacks — the log credits the stage's attacker, the ledger the final owner (FUT-31 top-contributor), which is the more meaningful attribution for a grudge. Specified in LM-60 – LM-66; see `FUT-47-LANGZEITGEDAECHTNIS-PLANUNG.md`. **Option B (LLM-subjective notes)** ships on top: Stage 1 may emit `notes` — one read per player on a GBNF-fixed trust axis (`hostile`/`wary`/`neutral`/`reliable`, no "betrayer" level because a broken pact is a FACT the ledger already records) plus a short `why` naming the CONDUCT that earned it. A note REPLACES the previous one for that player (kept current, not appended), capped at `LLM_NOTES_MAX` and shown back beside the ledger facts, on every DIPLOMACY OPTION line and to the prose model that authors a chat message. Two gates, enforced in the prompt AND at merge time: a read is possible only about a player one has actually DEALT with (direct address, negotiation or alliance — a broadcast merely overheard does not count), and only when something SOCIAL has happened since the last read (message, offer, alliance formed/terminated, gift — attacks deliberately excluded, since a running attack tally is engine-tracked and needs no re-judgement). Measured over 4 seeds: 67% of notes cite conduct, 6% restate the ledger. | ✅ Done (A+B) |

---

## Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| MIN_SYSTEM_DISTANCE | 120 px | Minimum distance between star systems |
| MAX_SYSTEM_DISTANCE | 250 px | Maximum distance for visibility and connectivity |
| ~~PLAYER_START_MIN_DISTANCE~~ | ~~400 px~~ | ~~Not enforced as minimum; distance is maximized via greedy selection~~ — **constant removed 2026-07-22**: it was never read. Start separation comes from the max-min dispersion selection (S-03b) |
| MAP_EDGE_MARGIN | 100 px | Minimum distance from map edges |
| SYSTEM_COUNT | 15 + (players × 5) | Number of star systems based on player count |
| PRODUCTION_RATE | 1–5 | Random production rate per turn for neutral systems |
| HOME_PRODUCTION_RATE | 3 | Production rate for player home systems |
| INITIAL_FIGHTERS_NEUTRAL | rate×2 to rate×5 | Random starting fighters for neutral systems (scaled by production rate) |
| ~~INITIAL_FIGHTERS_HOME~~ | ~~30~~ | ~~Fixed starting fighters for player home systems~~ |
| FIGHTERS_PER_PLAYER | 30 | Starting fighter pool per player (total = value × player_count) |
| MIN_START_FIGHTERS | 20 | Minimum starting fighters per player |
| MAX_START_FIGHTERS | 40 | Maximum starting fighters per player |
| MAX_PLACEMENT_ATTEMPTS | 100 | Rejection-sampling retries per system; on failure the system is skipped, so a dense map may end up with fewer systems than requested (U-08) |
| MAX_START_COMBINATIONS | 1000000 | Brute-force cap for global max-min-dispersion start selection; larger C(n, player_count) falls back to greedy (S-03b) |
| SECOND_HOP_WEIGHT | 0.5 | Weight for second-hop neighbors in start fighter distribution |
| FIGHTER_SPEED | 150 px/turn | Fighter movement speed |
| BOMBER_SPEED | 100 px/turn | Bomber movement speed (2/3 of fighter) |
| DEFENDER_BONUS | 1.5× | Combat effectiveness multiplier for defenders |
| HIT_CHANCE | 30% | Base chance to destroy one enemy fighter per round |
| MAX_COMBAT_ROUNDS | 100 | Safety limit for combat resolution |
| FIGHTER_ATTACK | 1.0× | Fighter attack power multiplier |
| BOMBER_ATTACK | 1.5× | Bomber attack power multiplier |
| FIGHTER_DEFENSE | 1.0× | Fighter defense power multiplier |
| BOMBER_DEFENSE | 0.8× | Bomber defense power multiplier (raised from 0.67, FUT-39) |
| ~~FIGHTER_PRODUCTION_RATE~~ | ~~0.5~~ | ~~Removed: fighters now deliver instantly each turn~~ |
| BOMBER_PRODUCTION_MULTIPLIER | 0.5 | Bomber production rate multiplier (half of fighter rate) |
| MAX_BATTERIES | 5 | Maximum defense batteries per system |
| BATTERY_BUILD_REFERENCE_RATE | 3 | Production rate at which battery build time equals the former fixed schedule (battery *k* in *k+1* turns). Build progress per turn is `effective_rate / (this × (battery_count + 1))`, so the ship cost of a battery is constant across production rates (PR-08d) |
| BATTERY_VS_FIGHTER | 1.0× | Battery effectiveness against fighters |
| BATTERY_VS_BOMBER | 0.5× | Battery effectiveness against bombers |
| BATTERY_DAMAGE_PER_ROUND | 3.0 | Damage dealt per battery per combat round |
| BOMBER_BATTERY_KILL_THRESHOLD | 4 | Surviving bombers needed to destroy 1 battery during precision strike (C-21) |
| BATTERY_WAVE_DECAY | 0.12 (12%) | Battery effectiveness lost per successive attack wave in the same turn (compounding, FUT-39, C-23). Lowered 0.2→0.12 alongside C-20a (bombers-first waves) to restore Fortress and tighten the tactic spread (BALANCE §Wellen-Splitting A/B) |
| BATTERY_WAVE_MIN | 0.4 (40%) | Minimum battery effectiveness floor under wave saturation (C-23) |
| ~~BATTERY_BUILD_TURNS~~ | ~~2~~ | ~~Turns required to build one battery~~ (now scales with level) |
| ~~BATTERY_DECAY_PER_TURN~~ | ~~1~~ | ~~Removed: batteries no longer decay~~ |
| ~~MAINTENANCE_PRODUCTION_MULTIPLIER~~ | ~~1/2~~ | ~~Removed: maintenance removed entirely~~ |
| MIN_PRODUCTION_RATE | 1 | Minimum production rate |
| MAX_PRODUCTION_RATE | 8 | Maximum production rate |
| CONQUEST_PRODUCTION_LOSS | 1 | Production rate penalty on conquest |
| FIGHTER_MORALE_THRESHOLD | 2 turns | Travel time without morale penalty |
| FIGHTER_MORALE_PENALTY | 0.2 (20%) | Attack power reduction per turn beyond threshold |
| FIGHTER_MORALE_MIN | 0.5 (50%) | Minimum fighter morale (attack power floor) |
| MAX_FLEET_SIZE | 40 | Maximum ships per combat wave (merged fleets exceeding this are split) |
| RAID_COMBAT_ROUNDS | 1 | Ship-to-ship rounds a raiding fleet fights before survivors retreat (FUT-42) |
| CARRIER_BUILD_COST | 20 FÄ | Total material to build a carrier at a station (FUT-38) |
| CARRIER_BUILD_PER_ROUND | 5 FÄ | Material consumed per carrier build round (FUT-38) |
| CARRIER_CAPACITY | 30 | Cargo (bombers + carried fighters) liftable per carrier; escort is uncapped (FUT-38) |
| CARRIER_SIGNATURE_WEIGHT | 15.0 | Sensor-signature added per carrier hull (independent of cargo), so carrier fleets are scouted from further (FUT-38, CR-12) |
| CARRIER_SCRAMBLE_DEFENSE | 0.65 | Defender-power multiplier when a **parked** carrier's cargo fighters scramble to defend (no defender bonus, bombers don't defend); lower = easier to kill (FUT-38, CR-13) |
| REBELLION_DOMINANCE_FACTOR | 1.3 | Rebellion triggers when player power > avg power × this factor |
| REBELLION_DOMINANCE_WEIGHT_SYSTEMS | 4.0 | Weight of system count in power score |
| REBELLION_DOMINANCE_WEIGHT_COMBAT | 0.1 | Weight of combat power (fighter equivalents) in power score |
| REBELLION_DOMINANCE_WEIGHT_PRODUCTION | 0.5 | Weight of total production rate in power score |
| ~~REBELLION_CHANCE_PER_EXCESS~~ | ~~0.05 (5%)~~ | ~~Replaced by REBELLION_CHANCE_PER_DOMINANCE~~ |
| REBELLION_CHANCE_PER_DOMINANCE | 0.3 (30%) | Rebellion chance per unprotected system = (power_ratio - DOMINANCE_FACTOR) × this |
| REBELLION_STRENGTH_FACTOR | 3 | Rebels = production_rate × this factor |
| REBELLION_PRODUCTION_DECAY | 1 | Rate reduction per turn for rebel systems (floor: MIN_PRODUCTION_RATE); reduced from 2 (see RB-19) |
| REBELLION_DEFECTION_FACTOR | 0.5 | Fraction of garrison fighters that defect per dominance-excess point |
| REBELLION_DEFECTION_MAX | 0.5 (50%) | Maximum fraction of garrison fighters that can defect |
| REBELLION_PROTECTION_TURNS | 100 | Turns a system is immune to rebellion after a revolt is put down/reconquered (RB-20) |
| SHIELD_MIN_BATTERIES | 2 | Minimum batteries per system to participate in a shield line |
| SHIELD_DAMAGE_FACTOR | 0.04 (4%) | Base attrition loss rate per shield-power-point × density |
| SHIELD_BLOCKADE_THRESHOLD | 3.0 | Fighters blocked when `min(bat_a, bat_b) × density >= 3.0`; bombers at `>= 6.0` (raised from 2.5, FUT-39) |
| SHIELD_BOMBER_RESISTANCE | 0.5 (50%) | Bomber damage reduction through shields (halved attrition, doubled blockade threshold) |
| SHIELD_ACTIVATE_TIME | 2 turns | Duration of shield activation (both systems blocked) |
| MAX_SHIELD_LINES_PER_SYSTEM | 2 | Maximum shield lines per system (active + activating) |
| MAX_SHIELD_STRUCTURES | 2 | Maximum independent shield structures (connected components) per player |
| SHIELD_RING_BONUS_INNER | 0.25 (25%) | Production bonus for systems fully enclosed by a shield ring |
| SHIELD_RING_BONUS_RING | 0.12 (12%) | Production bonus for systems on the ring itself |
| SHIELD_BATTERY_SUPPORT_FACTOR | 0.3 (30%) | Neighbor battery contribution factor (× shield density) for shield line battery support (lowered from 0.5, FUT-39) |
| STATION_BUILD_COST | 24 FÄ | Total fighter-equivalents to build a station |
| STATION_BUILD_PER_ROUND | 8 FÄ | Material consumed per build round |
| STATION_BUILD_ROUNDS | 3 rounds | Rounds to complete station at full supply |
| MAX_STATIONS_PER_PLAYER | 3 | Maximum stations per player (including under construction) |
| STATION_MAX_BATTERIES | 2 | Maximum batteries per station |
| STATION_BATTERY_PER_ROUND | 4 FÄ | Material consumed per battery build round |
| STATION_PASSIVE_SCAN_RANGE | 200 px | Star passive scan range for detecting stations (stations use full MAX_SYSTEM_DISTANCE) |
| STATION_FLEET_SCAN_MAX | 60 px | Maximum fleet scan range |
| STATION_FLEET_SCAN_THRESHOLD | 5 ships | Fleets with ≤ this many ships have no scan capability |
| STATION_FLEET_SCAN_PER_SHIP | 3.0 px/ship | Scan range increase per ship above threshold |
| STATION_ID_OFFSET | 1000 | Entity ID offset to distinguish station IDs from system IDs in fleet source/target |
| STATION_PARTIAL_SCAN_MULTIPLIER | 0.5 (50%) | Under-construction station scan range factor (applied at build progress >= MIN_PROGRESS) |
| STATION_PARTIAL_SCAN_MIN_PROGRESS | 2 | Minimum build progress for partial scanning (of 3 total) |
| STATION_SIGNATURE_PER_SHIP | 10 px/ship | Weapon signature range per garrisoned ship (fighter or bomber). Detection range = garrison × this value |
| STATION_BUILD_SIGNATURE | 30 px | Base detection range for stations under construction (build_progress >= 1). Represents construction energy signatures |
| STATION_CLICK_RADIUS | 20 px | Click detection radius for stations |
| STATION_DIAMOND_SIZE | 12 px | Visual size of station diamond shape |
| PATROL_DETAIL_RATIO | 0.4 | Inner patrol zone as fraction of sensor radius; systems within this distance get exact recon (fighter/bomber/battery counts) instead of "?" (EF-17a) |
| INTERCEPT_RADIUS | 25 px | Engagement radius around the intercept point (EF-20) |
| INTERCEPT_SPEED_MULT | 1.25 | Intercept fleet travel speed vs a normal fighter fleet — hot pursuit (EF-20a) |
| INTERCEPT_MORALE_MALUS | 0.15 | Extra attack-morale penalty for intercept fleets, on top of travel morale, floored at FIGHTER_MORALE_MIN (EF-20a) |

### Marauders (FUT-34) — main.gd

| Parameter | Value | Description |
|-----------|-------|-------------|
| MARAUDER_OWNER_ID | -2 | Owner ID for the marauder faction (distinct from neutral -1 and all real players ≥ 0) |
| STATS_PICK_CLEAR_PX | 8 | How close to the crosshair a click must be to CLEAR the round selection (SC-25a) |
| STATS_LINE_DEVICE_PX | 2 | Minimum real-pixel width for crosshair and curves (SC-25b) |
| STATS_HAIRLINE_DEVICE_PX | 1 | Minimum real-pixel width for frames and reference lines (SC-25b) |
| LONG_PRESS_MS | 500 | Hold duration that turns a touch into a long press — opens the system panel (AN-09) |
| TAP_MAX_MS | 300 | Maximum finger-down time still counted as a tap rather than a hold |
| TAP_MAX_MOVE_PX | 10 | Drift beyond which a tap becomes a drag and is cancelled |
| DOUBLE_TAP_MS | 350 | Maximum gap between two taps for a double tap |
| DOUBLE_TAP_DIST_PX | 40 | Maximum distance between two taps for a double tap |
| HELP_CHAPTER_FS | 22 | Help chapter buttons, matching the statistics tabs (UI-41) |
| HELP_TEXT_FS | 19 | Help body text (UI-41) |
| HELP_CHAPTER_COL_W | 210 | Minimum width of the help chapter column (UI-41) |
| STATS_DIALOG_FRACTION | 0.88 | Share of the window the statistics dialog uses (SC-26) |
| STATS_DIALOG_MAX | 1700 × 1000 | Cap, so a very large display does not yield a wall of empty panel (SC-26) |
| STATS_DIALOG_MIN | 760 × 520 | Floor, itself clamped by the window so the dialog never exceeds it (SC-26) |
| STATS_CHART_HEIGHT_FRACTION | 0.62 | Share of the dialog height the four curves get (SC-26) |
| STATS_FOE_REBELS | -3 | Bucket id for rebels in the per-opponent balance (SC-21). Rebels are not an owner: a rebel star is neutral, so they need an id of their own |
| STATS_FOE_UNKNOWN | -4 | Bucket id for losses with no identifiable opponent in the report (SC-21) — a destroyed station, an intercept that met nobody |
| MARAUDER_UNIVERSE_FRACTION | 0.025 | Raid strength as fraction of total universe ships (garrison + in-transit, excl. marauder fleets) |
| MARAUDER_MIN_FIGHTERS | 10 | Minimum marauders per attack (floor for universe-fraction calculation) |
| MARAUDER_FIRST_ATTACK_TURN | 50 | Turn at which the first marauder attack occurs |
| MARAUDER_INTERVAL_BASE | 20 | Base interval in turns between marauder attacks (before scaling and jitter) |
| MARAUDER_INTERVAL_MIN | 6 | Minimum interval in turns between marauder attacks |
| MARAUDER_INTERVAL_SCALE | 0.04 | Reduction of interval per turn elapsed (raids accelerate over time) |
| MARAUDER_INTERVAL_VARIANCE | 0.35 | ± jitter fraction applied to computed interval (uniform distribution) |
| MARAUDER_SPAWN_DISTANCE | 200 px | Distance from target system at which marauder fleet spawns |
| MARAUDER_HOLD_TURNS | 5 | Turns marauders hold a captured system before abandoning it (reverts to neutral) |

### Contested Systems (FUT-35) — main.gd

| Parameter | Value | Description |
|-----------|-------|-------------|
| CONTESTED_SYSTEM_COUNT | 2 | Number of simultaneously contested systems |
| CONTESTED_ROTATION_INTERVAL | 50 turns | Turns between contested system rotations |
| CONTESTED_ADVANCE_NOTICE_TURNS | 5 turns | Turns before rotation at which advance-notice reports are sent |
| CONTESTED_BOUNTY_FIGHTER_FRACTION | 0.05 (5%) | Full-rotation bounty fighters as fraction of universe ships |
| CONTESTED_BOUNTY_BOMBER_FRACTION | 0.025 (2.5%) | Full-rotation bounty bombers as fraction of universe ships |
| CONTESTED_BOUNTY_FIGHTER_MIN | 10 | Minimum fighters for fighter bounty |
| CONTESTED_BOUNTY_BOMBER_MIN | 5 | Minimum bombers for bomber bounty |
| CONTESTED_BOUNTY_BATTERY | 1 | Batteries awarded for battery bounty |
| CONTESTED_BOUNTY_DOUBLE_PROD_TURNS | 3 turns | Duration of double-production bounty |
| CONTESTED_CONQUEST_BOUNTY_FRACTION | 0.25 (25%) | Immediate conquest bounty as fraction of full fighter bounty |

### AI Coordinated-Attack Tuning — ai_controller.gd

| Parameter | Value | Description |
|-----------|-------|-------------|
| RUSH_AVOID_BATTERY_THRESHOLD | 3 | Rush applies a score penalty to targets with this many batteries or more; discourages attacking fortified positions where Rush's numbers advantage is negated |
| RUSH_BATTERY_SCORE_PENALTY | 0.25 (×0.25) | Score multiplier applied by Rush to targets at or above RUSH_AVOID_BATTERY_THRESHOLD |
| RUSH_BATTERY_UNKNOWN_PENALTY | 0.5 (×0.5) | Score multiplier applied by Rush when target has batteries but exact count is unknown (FoW: `has_batteries=true`, `battery_count=-1`) |
| AI_RATIO_RUSH | 1.5 | Required attacker-to-defender force ratio for Rush coordinated attacks (unchanged; target selection handles avoidance) |
| AI_RATIO_ECONOMY | 1.5 | Required force ratio for Economy (restored from 1.8 — Economy must convert production lead into attacks) |
| AI_RATIO_BALANCED | 1.6 | Required force ratio for Balanced (moderate increase over original 1.5) |
| AI_RATIO_FORTRESS | 2.0 | Required force ratio for Fortress (only attacks when clearly dominant; preserves its defensive wall) |
| AI_RATIO_BOMBER | 1.6 | Required force ratio for the Bomber tactic (aligned with Balanced; its edge is the bomber toolkit, not a lower ratio) |
| AI_CONTESTED_HOLD_GARRISON | 15 | Minimum fighters kept in an owned contested system; fleet orders are capped to enforce this |
| AI_CONTESTED_ROTATION_BOOST | 4.0 (×4.0) | Score multiplier applied to contested targets within the advance-notice window before rotation (vs. ×2.0 otherwise) |
| BOMBER_STRIKE_MIN_BOMBERS | 15 | Bombers required before the AI launches a strike package (AI-61) |
| BOMBER_STRIKE_MIN_TARGET_BATTERIES | 3 | Enemy batteries that make a target worth a bomber strike |
| BOMBER_STRIKE_FOLLOW_UP_DELAY | 8 | Turns after a strike before the coordinated attack focuses the struck system |
| GIFT_GARRISON_THRESHOLD | 8 | Ally garrison below which the AI sends a gift fleet (AI-65) |
| GIFT_SURPLUS_MIN | 20 | Fighters the AI source system must hold before it gifts any |
| GIFT_AMOUNT | 10 | Fighters sent per gift; at most one gift per turn |

### Chat (FUT-27) — main.gd / game_session.gd

| Parameter | Value | Description |
|-----------|-------|-------------|
| CHAT_MAX_LENGTH | 300 chars | Maximum length of a single chat message; enforced client-side (LineEdit `max_length`) and server-side (validation in `game_session._on_chat_send`) |
| CHAT_HISTORY_MAX | 1000 messages | Maximum number of messages retained in `_chat_history` per game session on the server (FIFO: oldest entry removed when limit is exceeded). Phase 2+. |
| CHAT_PANEL_WIDTH | 330 px | Width of the collapsible chat panel (fixed, right-aligned via anchor) |
| CHAT_PANEL_TOP_OFFSET | 65 px | Top margin of the chat panel below the top bar |

### Multiplayer / Networking (FUT-22) — server_main.gd / game_session.gd

| Parameter | Value | Description |
|-----------|-------|-------------|
| PROTOCOL_VERSION | 7 | Wire-protocol version exchanged in the session handshake (NET-13). MUST be incremented on ANY change to the message catalogue; there is no backward compatibility — a mismatched client is rejected at connect time (NET-14). v7: negotiation records carry the bloc-consent fields and the state carries `alliance_candidates` (AL-30a) |
| SERVER_PORT | 7778 (default) | WebSocket server port; configurable via `--port=<n>` |
| GAME_CODE_LENGTH | 4 letters | Length of the human-readable join code (uppercase, no I/O) |
| SESSION_TOKEN_BYTES | 16 bytes | Random session token for reconnect authentication (hex-encoded) |
| ABANDON_TIMEOUT_SEC | 300 s (default) | Seconds to keep a session alive after all human players disconnect; configurable via `--abandon-timeout=<s>` |
| HEARTBEAT_INTERVAL_SEC | 5 s (default) | Seconds between server pings to each connected peer (NET-15); configurable via `--heartbeat-interval=<s>` |
| HEARTBEAT_TIMEOUT_SEC | 15 s (default) | Seconds without a pong before a peer is treated as disconnected (NET-15); configurable via `--heartbeat-timeout=<s>` |

### Slow Mode / Play-by-Mail (FUT-28) — game_session.gd / multiplayer_lobby.gd

| Parameter | Value | Description |
|-----------|-------|-------------|
| SLOW_TURN_HOUR_DEFAULT | 23 (11 PM UTC) | Default UTC hour at which the turn resolves in slow mode; configurable per game in the lobby (0–23) |
| SLOW_AI_TAKEOVER_HOURS_DEFAULT | 48 h | Default duration after which a disconnected player's slot is permanently taken over by AI in slow mode |
| SLOW_MIN_DEADLINE_LEAD_SEC | 3600 s (1 h) | Minimum lead time before the next deadline; if the configured hour would be sooner, the deadline is pushed 24 h forward |
| LOBBY_TIMEOUT_PUBLIC_SEC | 1800 s (30 min) | Default timeout for public real-time lobbies; overridable via `--lobby-timeout-public=<s>` |
| LOBBY_TIMEOUT_PUBLIC_SLOW_SEC | 604800 s (7 days) | Default timeout for public slow-mode lobbies; overridable via `--lobby-timeout-public-slow=<s>` |

### Ruleset modules (FUT-45) — ruleset.gd

| Parameter | Value | Description |
|-----------|-------|-------------|
| Module defaults | all `true` | Every one of the twelve toggles defaults to on; a missing key in a save/config/snapshot also reads as `true` (RS-03/RS-06) |
| `Ruleset.KEYS` | `fow, rebellion, marauders, contested, diplomacy, allied_victory, stations, shields, raid_mode, patrols, intercept, carriers` | Canonical key order for (de)serialisation and iteration (RS-05) |
| Preset FULL | all on | Shipped default — identical to pre-FUT-45 behaviour |
| Preset AI_FRIENDLY | off: `stations`, `shields`, `patrols`, `intercept`, `carriers` | Drops what the AI does not use well; keeps diplomacy and the engine-driven modules (RS-07) |
| Preset CLASSIC | off: `contested`, `stations`, `shields`, `raid_mode`, `patrols`, `intercept`, `carriers` | Lean game: base + FoW + rebellion + marauders + diplomacy |
| Dependencies | `diplomacy → allied_victory`, `stations → carriers` | Enforced by `normalize()`; `carriers` deliberately does NOT force `intercept` (RS-04) |

### LLM AI player (FUT-37) — ship_types.gd / llm_config.gd

| Parameter | Value | Description |
|-----------|-------|-------------|
| ENDPOINT | `http://127.0.0.1:8001/v1/chat/completions` | Primary inference endpoint — BOTH GBNF-constrained order stages. `static var`, so `WRS_LLM_ENDPOINT` is read at load and `--llm-endpoint` can reassign at runtime. MUST be a reasoning-FREE instance (LM-72) |
| MODEL / GRAMMAR_MODEL / CHAT_MODEL | `qwen-moe` / `qwen-moe` / `llama` | Model labels sent in the request; llama.cpp ignores them and answers with the loaded model. Kept so an endpoint layout stays self-documenting |
| CONTEXT_TOKENS | 262144 | Context budget assumed when sizing the prompt (256k — rules + rich history fit without trimming) |
| TEMPERATURE | 0.7 | Stage-1 doctrine sampling temperature — some variety / "personality" |
| TEMPERATURE_ORDERS | 0.3 | Stage-2 orders sampling temperature — low, since orders should faithfully execute the doctrine just set |
| MAX_TOKENS | 12288 | Generation cap per order-stage call. Sized so a think block could still finish and emit its JSON; with a reasoning-free instance (LM-72) it is slack |
| REQUEST_TIMEOUT_SEC | 900.0 | Per-call HTTP timeout (15 min). On timeout the heuristic AI takes the turn (LM-35) |
| DISABLE_THINKING | true | Sends `chat_template_kwargs.enable_thinking=false` as a best-effort hint. NOT a reliable off switch — the real control is server-side (LM-72) |
| SERVER_SLOTS / SLOTS_PER_PLAYER | 1 / 1 | KV slots the llama-server was launched with (`--parallel N`) and slots occupied per LLM player. >1 pins each player to fixed `id_slot`s; measured to give no wall-clock win on one compute-bound GPU (LM-73). MUST match the launched `--parallel` value |
| LOG_PROMPTS / LOG_PATH | true / `user://llm_log.txt` | Full prompts + raw responses of every stage incl. chat authoring (LM-75) |
| EVAL_LOG / EVAL_LOG_PATH | true / `user://llm_eval.jsonl` | One JSON record per LLM turn for programmatic analysis (LM-75) |
| PERSONAS / DEFAULT_PERSONA | 4 entries / `opportunist` | Selectable personas (`warlord`, `merchant`, `warden`, `opportunist`) as a short temperament each, appended AFTER the shared rules digest so the cached prefix stays byte-identical (LM-02/LM-21) |
| SCORE_SOLO_WIN / SCORE_SHARED_WIN / SCORE_NO_WIN | 3 / 1 / 0 | What an outcome is worth (LM-92, FUT-49 §2). Football-style, and the point is not that a draw is worth less but that the SAME outcome is worth different amounts to different players — which makes an alliance attractive to the weak and expensive to the strong with no special rule. Steers the LLM objective today; a table across games needs ToDo #97 |
| STALE_INTEL_TURNS | 5 | From how many turns old a rival's intel picture is called out as stale in the situation block (LM-91). Below it the age is noise; above it the model should weigh that it is looking at an old picture |
| ALLY_GRIEVANCE_WINDOW | 5 | How many turns back an ally's hostile act keeps the pact 'up for reconsideration' in the LLM's diplomacy options (LM-89). Too small and a real grievance is forgotten before the AI can act on it; too large and the gate stops gating |
| ALLIANCE_OPENING_MIN_TURN | 3 | Opening gate on forming a NEW alliance (LLM players): negotiate/approve are allowed only from this turn on AND once the player has scouted ≥1 rival system — a round-1 alliance is blind. `terminate` (betrayal) is never gated. Enforced in `LlmPromptBuilder.alliance_proposals_allowed`, `diplomacy_options` and `_parse_diplomacy` |
| LLM_CHAT_MIN_TURN_GAP | 4 | FUT-37: minimum turns between two chat messages from the SAME LLM player, enforced engine-side in `LlmAiController` (a prompt asking for silence cannot hold a rate). Lifted when someone addressed the player directly (1:1, not a broadcast) since it last spoke. Higher = quieter table |
| LLM_NOTES_MAX | 4 | FUT-47 B: how many subjective per-player reads an LLM player carries at once (`_NOTES_MAX`). Over the cap the stalest read is dropped |
| LLM_NOTE_MAX_LEN | 120 | FUT-47 B: character budget stated to the model for a note's `why` (`_NOTE_MAX_LEN`) |
| LLM_RELATIONS_MAX | 4 | FUT-47: how many actors the RELATIONS section lists, worst first (`_RELATIONS_MAX`) |
| TRUST_LEVELS | `hostile`, `wary`, `neutral`, `reliable` | FUT-47 B: the GBNF-fixed trust axis a subjective read must commit to. Deliberately no "betrayer" level — a broken pact is a ledger FACT, and offering it as a verdict invited inflation (LM-63) |
| _OPTION_MAX_TURNS | 3 | Max travel turns for a listed attack option. Beyond it morale is heavily decayed and the option list would grow O(systems × targets) and bloat the prompt; such targets stay visible in the world state, just not as offered attacks |
| _SHIELD_PROGRESS_MAX | 6 | FUT-40 D: how many candidate shield PAIRS the SHIELD PROGRESS block lists (cheapest first) |
| ATTACK_FRACTION / ATTACK_GARRISON | 0.75 / 4 | Force an option reports and the engine actually deploys: keep `ATTACK_GARRISON` back, send `ATTACK_FRACTION` of the rest. Must mirror `_build_fleet_order`, else the model attacks CAN-TAKE targets with too few ships (LM-24/LM-33) |
| _SEND_RESERVE | 2 | Fighters a system keeps when its spare garrison is reported as a reinforce source |
| chat_digest limit | 12 | Messages in the RECENT CHAT section of the prompt (LM-28). The relations ledger exists precisely because grudges must survive this window |
| CHAT_AUTHORING | true | When true, a dedicated grammar-free call authors the chat TEXT whenever qwen sets speak=true — on `--llm-chat-endpoint` (default localhost :8002 prose model) if set/reachable, ELSE on the primary endpoint (:8001 qwen itself, ~2.9s). Beats qwen's inline Stage-1 text (higher temp, no GBNF). false = use the inline text (zero extra call) |
| CHAT_ENDPOINT | `http://127.0.0.1:8002/v1/chat/completions` | Default prose-model endpoint that authors chat text (the 2-slot local layout: :8001 decisions + :8002 chat). `autodetect_endpoints` CLEARS it at startup if the localhost server is not answering → qwen self-authors on :8001. Override with `--llm-chat-endpoint` / `WRS_LLM_CHAT_ENDPOINT`; set empty to force self-author |
| CHAT_TEMPERATURE | 0.85 | Sampling temperature for the chat-authoring call (prose wants more variety than the low-temp order stages) |
| CHAT_MAX_TOKENS | 200 | Generation cap for one authored chat line (one or two sentences; bounds the extra latency) |
| CHAT_DUP_MIN_RUN | 6 | Chat dedup near-duplicate threshold: a message is dropped if it shares a ≥ this-many consecutive-word phrase (also ≥ half the shorter line) with a recent same-pair/parrot line. Catches "same demand, reworded opener" repetition exact-match misses (`main.gd _chat_is_duplicate`/`_chat_common_run`) |
| `--llm-endpoint` / `--llm-chat-endpoint` | (CLI flags) | Point LLM AI players at the inference server(s) in SP / MP / sim, both `--flag=value` and `--flag value`. Precedence CLI > env > default. `--llm-endpoint` = primary (BOTH GBNF-constrained order stages — no separate grammar endpoint any more); `--llm-chat-endpoint` = prose chat author (default :8002). Parsed centrally by `LlmConfig.apply_cli_overrides`; localhost defaults auto-detected by `LlmConfig.autodetect_endpoints` |

---

## Notes

- Requirements derived from German specification: `Spezifikation.md`
- **These requirements take precedence over the original specification.**
- Implementation language: GDScript (Godot 4.6)
- All core requirements from the original specification are complete.
- ~~Strikethrough requirements~~ are no longer valid (applies only to completed requirements).
- If a completed requirement needs to be changed, the old requirement shall be struck through and a new requirement shall be created.
- **Update 2026-02:** FUT-07 through FUT-17 implemented, adding bombers, defense batteries, production modes, conquest mechanics, scaled battery building, fog of war memory, and fighter morale.
- **Update 2026-02:** FUT-04a implemented, adding AI opponents with 5 selectable tactics. P-01a replaces P-01 to allow any human/AI mix.
- **Update 2026-02:** AI phases are now purely state-based (no turn numbers). Early: only neutrals visible (all tactics expand identically). Mid: neutrals + enemies (tactic-specific, but all expand to neutrals). Late: only enemies (full attack mode).
- **Update 2026-02:** Combat reports reworked: per-stage reports (C-17), attacker losses include battery kills (C-18), battery kills shown by F/B type (C-13b), zero counts omitted (C-19). Victory screen deferred until all reports shown (V-04).
- **Update 2026-02:** Fleet wave splitting (C-20): merged fleets exceeding MAX_FLEET_SIZE (40) are split into waves, each facing batteries independently. Counters the "deathball" strategy by making batteries more effective against large forces.
- **Update 2026-02:** Rebellion mechanic (FUT-18): asymmetric anti-snowball mechanic. Dominant players' unprotected systems may rebel, spawning neutral fighters. Home systems immune. Batteries reduce rebellion chance proportionally (20% per level), only max batteries (5) = fully immune.
- **Update 2026-02:** Shield lines (FUT-19): territorial defense via manually activated energy lines between battery-equipped systems. Attrition and blockade mechanics scale with shield density (inverse distance) and battery levels. Closed rings grant production bonuses. Battery support: connected neighbors contribute batteries × density × 0.5 to pre-combat fire. Bombers have 50% shield resistance. AI Fortress activates shields on frontier; all AI tactics avoid enemy shield crossings. 42 detailed requirements (SL-01 to SL-42), 11 new parameters. Production mode updated to PR-02b.
- **Update 2026-02:** Space stations (FUT-20): Material-based construction (24 FÄ, 3 rounds) anywhere in FoW visible area. Chain building from stars and operative stations. Batteries via material delivery (max 2). Visibility: invisible by default, detected via passive scan (stars: 200px, stations: 250px), fleet scan (size-dependent, `3 px/ship` above threshold of 5), or garrison (weapon signatures). Placement mode shows enemy scan radii as red circles, toggled via button. Combat: same as systems with batteries, destroyed on conquest. AI builds stations (Fortress/Economy/Balanced), delivers material, attacks enemy stations, builds batteries. 33 detailed requirements (SS-01 to SS-33), 12 new parameters. V-02 updated to V-02a (elimination includes stations).
- **Update 2026-02:** Rebellion dominance now uses multi-factor power score (weighted sum of system count, combat power in fighter equivalents, and total production rate) instead of pure system count. RB-01a/RB-02a replace RB-01/RB-02. REBELLION_CHANCE_PER_EXCESS replaced by REBELLION_CHANCE_PER_DOMINANCE (0.3) and three weight constants (REBELLION_DOMINANCE_WEIGHT_SYSTEMS=4.0, WEIGHT_COMBAT=0.1, WEIGHT_PRODUCTION=0.5).
- **Update 2026-02:** Station improvements: Stations now have auto-generated names ("S-1", "S-2") shown in labels, info text, and combat reports (SS-34, SS-14a). Station selection shows pulsing cyan halo like star selection (SS-16 update). Battery building consumes existing garrison immediately (SS-35). Shield activation supports mixed star/station endpoints (SL-36a, SS-36, SS-37). Enemy station battery display shows "?" when not in scan (SS-17a). Under-construction stations at build progress 2/3 provide partial scanning at 50% range (SS-26a). New parameters: STATION_PARTIAL_SCAN_MULTIPLIER (0.5), STATION_PARTIAL_SCAN_MIN_PROGRESS (2).
- **Update 2026-02:** Station destruction loss reporting: Surviving attackers after station destruction are lost (no return destination) and shown in combat report "SURVIVORS LOST" section (SS-13a, SS-38). Fleets arriving at destroyed stations generate a loss report for the fleet owner (SS-39).
- **Update 2026-02:** Graduated station visibility: Station detection now scales with garrison size instead of binary visible/invisible (SS-09a). Weapon signature range = `garrison_size × STATION_SIGNATURE_PER_SHIP` (10px/ship). Under-construction stations emit a base signature of `STATION_BUILD_SIGNATURE` (30px) once build progress ≥ 1. Passive scan and fleet scan add signature range to their detection radius. Own station info shows signature range. Placement mode shows build signature range. SS-10b, SS-17b, SS-18b replace previous versions. New requirements SS-40, SS-41. New parameters: STATION_SIGNATURE_PER_SHIP (10), STATION_BUILD_SIGNATURE (30).
- **Update 2026-02-18:** Rebellion defection & no defender bonus (FUT-18 extension): Garrison fighters defect proportionally to dominance excess (up to 50%, bombers loyal). Rebellion combat uses no defender bonus (rebels are locals). RB-15, RB-16 added. New parameters: REBELLION_DEFECTION_FACTOR (0.5), REBELLION_DEFECTION_MAX (0.5).
- **Update 2026-02-18:** Rebel status in UI (RB-17, UI-14b, UI-36): Rebel systems shown as "Rebel (+N/turn, -2/turn)" in status bar; hover adds reconquest cost hint. Normal neutral systems no longer show production rate. Fleet and standing order arrow labels now aligned beside the arrow based on angle (left/right/center depending on label side).
- **Update 2026-02-18:** Rebel system production (FUT-18 extension): Rebel systems (`is_rebel = true`) now actively produce fighters each turn with a decaying rate (`production_rate - rebel_production_decay`, floor = `MIN_PRODUCTION_RATE`). `rebel_production_decay` increases by `REBELLION_PRODUCTION_DECAY` (2) per turn. Normal neutral systems remain non-productive. Reconquering a rebel system costs an additional -1 production point as war damage (total = -2 vs. -1 for normal neutral systems). Combat report shows actual total production loss. RB-07 updated; new requirements RB-12, RB-13, RB-14. New parameter: `REBELLION_PRODUCTION_DECAY` (2).
- **Update 2026-02-27:** FUT-22 multiplayer fully implemented (all 11 steps). WebSocket server (`server_main.gd`), session management with simultaneous turns (`game_session.gd`), client proxy (`network_client.gd`), IGameBackend abstraction (`game_backend.gd`, `local_backend.gd`, `network_game_backend.gd`), server-side FoW filtering, order validation, AI integration, disconnect/reconnect handling, Lobby UI (`multiplayer_lobby.tscn`), and full UI integration in `main.gd` (Multiplayer button, universe init from server state, incremental state updates, waiting indicator, combat reports from server). Single-player unchanged. 32 detailed requirements MP-01 to MP-32. New parameters: SERVER_PORT (7778), GAME_CODE_LENGTH (4), SESSION_TOKEN_BYTES (16).
- **Update 2026-03-02:** Rebellion size scaling (RB-02a update): rebellion chance now scales with system size relative to the dominant player's average production rate (`size_factor = system.production_rate / avg_production_rate`). Large systems rebel more easily than small ones; formula: `effective_chance = base_chance × size_factor × (1 − battery_reduction)`.
- **Update 2026-03-01:** Session abandon timeout (MP-33, MP-34): if all human players disconnect during an active game, the server keeps the session alive for `ABANDON_TIMEOUT_SEC` seconds (default 300 s, configurable via `--abandon-timeout=<s>` CLI argument). AI continues playing normally during the wait. On reconnect the timer is cancelled; on expiry the session is freed. Server port now also configurable via `--port=<n>` (default 7778). New parameters: ABANDON_TIMEOUT_SEC (300 s). Multiplayer section moved before Future Requirements section.
- **Update 2026-03-03:** FUT-22 Phase 2 security fully implemented (MP-46–MP-49). WSS/TLS: server accepts `--tls-cert` and `--tls-key` CLI args; `accept_stream` passes `TLSOptions` (null = plain WS). Game password: optional password set by host in `create_game` settings, validated in `join_player()`, lobby shows password field (`secret=true`). Rate-limiting: per-IP sliding window of 10 failed attempts in 60 s; `_is_rate_limited()`/`_record_failed_attempt()` helpers in `server_main.gd`. Token expiry: `--token-expiry=<s>` (default 0 = disabled) rejects reconnect tokens from resumed sessions whose save file is older than the configured duration; `reconnect_player()` returns `{"error":"token expired"}` which `_handle_reconnect()` routes as a distinct error. New parameters: MAX_FAILED_ATTEMPTS (10), ATTEMPT_WINDOW_SEC (60 s), DEFAULT_TOKEN_EXPIRY_SEC (0).
- **Update 2026-03-04:** Further multiplayer improvements (MP-40 revised, MP-54–MP-56). Mid-game join (MP-54): `join_player()` now handles `IN_PROGRESS` state — finds the first unclaimed human-configured slot, converts its AI placeholder to human, and sends `game_joined` + deferred `game_started`. All-disconnect freeze (MP-55): when all humans disconnect, reconnect timers are cleared immediately (no AI takeover while nobody watches); the abandon timer starts right away; on reconnect, timers are re-armed for remaining disconnected players. MP-40 revised accordingly. Smart Join button (MP-56): the lobby Join button checks for a stored token before deciding reconnect vs. fresh join; token exhaustion falls through to `join_game` automatically; the separate Resume button and code field removed. Additional fixes: battery `[]` indicator now correctly shown for visible enemy stars in multiplayer (`has_batteries` preserved from server memory instead of recomputed from FoW-filtered `battery_count = -1`); `reconnect_player()` rejects attempts where the player entry is not marked disconnected (prevents token hijacking in shared-directory setups); `load_game` for an already-running session redirects to `game_loaded` so the client's reconnect flow takes over.
- **Update 2026-03-14:** Slow mode / play-by-mail (FUT-28) fully implemented. Wall-clock turn resolution at a configurable daily UTC hour; players may submit and retract orders freely until the deadline; turn never resolves early even when all players have submitted; abandon timer disabled in slow mode so the game continues indefinitely without active players; per-game configurable AI takeover timeout (default 48 h) replaces the reconnect timeout in slow mode; lobby UX: slow mode toggle with UTC hour selector and AI takeover selector. 18 detailed requirements SM-01 to SM-24. New parameters: SLOW_TURN_HOUR_DEFAULT (23), SLOW_AI_TAKEOVER_HOURS_DEFAULT (48 h), SLOW_MIN_DEADLINE_LEAD_SEC (3600 s).
- **Update 2026-03-03:** Several multiplayer bug fixes and lobby improvements (MP-50–MP-53). Bug fixes: FoW — previously-seen-but-now-hidden stars no longer vanish completely (server now maintains `system_memory` for human players via `update_system_memory_for_player()` before each `serialize_for_player()` call); dominance indicator now reflects the full game state (server computes and sends the ratio in the FoW-filtered state packet, client reads `_server_dominance` instead of computing locally on filtered data); AI players in multiplayer now issue fleet orders (server populates `system_memory` for AI players before `AiController.execute_turn()`). Lobby improvements: "Secure (wss://)" checkbox added to server address row with bidirectional URL/checkbox sync (MP-50); saved token entries now store the issuing server URL and the saved-games list is filtered to the current server with live updates (MP-51); stale tokens auto-removed when the server confirms the game no longer exists (MP-52); the "game already started" reconnect fallback now requires `_player_id >= 0` and only uses the current session's own token, preventing shared-directory clients from stealing each other's player slots (MP-53).
- **Update 2026-03-14:** Combat report delivery hardened (MP-60–MP-63): server now accumulates reports per disconnected player across multiple turns (Array[Array] structure) and delivers them on reconnect; client sends `reports_acked` after dismissing all reports; server clears stored reports on ack; AI permanent takeover discards reports; mid-game human join receives only the last turn's reports. Applies to both real-time and slow mode. Persisted in multiplayer save files.
- **Update 2026-03-15:** Game Browser planning (FUT-25, GB-01–GB-08): only games explicitly marked public by the host (`"public": true` in `create_game` settings) are listed; a "Public game" checkbox is added to the CreatePanel (GB-08); `GameSession` stores `_public`; `server_main._handle_list_games()` filters to public sessions. See `FUT-25-PLANUNG.md`.
- **Update 2026-03-15:** FUT-25 Game Browser fully implemented (GB-01–GB-08). `GameSession.get_public_info()` returns all public metadata; `server_main._handle_list_games()` filters to public sessions with 2 s IP cooldown; `NetworkClient` gains `send_list_games()` and `game_list_received` signal; lobby: "Public game" checkbox in CreatePanel, "Browse Open Games" collapsible section with per-row display of all parameters (game code, [pw]/[slow] indicators, state, player count + names, galaxy size, combat balance, FoW, victory), short-lived browse client, 1 s debounce on Refresh.
- **Update 2026-03-17 (c):** FUT-32 — Unified game logging + headless AI simulator. New: `scripts/game_logger.gd` (GameLogger class, LOG_RESULT/SUMMARY/FULL), `scripts/simulation_runner.gd` (CLI `--sim`, writes `games.jsonl` + `summary.json`), `scenes/simulation.tscn`, `tools/analyze_sim.py`, `SIMULATION.md`. `GameSession.apply_ai_orders()` extracted as static method (2B). SP hooks in `main.gd`: seed capture, combat-stage / rebellion / fleet-send / end_turn / finish_and_write. MP hooks in `game_session.gd`: logger init in `_handle_start_game`, fleet-send in `_apply_send_fleet`, end_turn + elimination in `_resolve_turn`, write in `_on_game_over`. SP enabled via `WRS_LOG_GAMES=1`; MP via `--log-games`/env; simulator always on.
- **Update 2026-03-17 (b):** FUT-31 Phase 15 (Group L) — AI station completeness: L1 system↔station shield lines (`_find_fortress_shield_partner` new station pass, `shield_partner_station` in production_changes, applied in main.gd + game_session.gd); L2 station defense response (reinforce threatened operative stations with low garrison); L3 SS-35 consistency (garrison consumed as build material when AI starts battery build, safety check prevents build on threatened stations); L4 station build position tries 5 angles × 3 distances instead of single candidate.
- **Update 2026-03-17:** Multiplayer completeness fixes (MP-64–MP-69, FUT-31 Phase 14). Human MP orders: `activate_shield`, `build_station`, `build_station_battery` added to full client→server chain (`network_client.gd`, `game_backend.gd`, `network_game_backend.gd`, `main.gd`, `game_session._apply_human_orders/_validate_order`). AI MP fixes: patrol orders (I1), intercept orders (J1), and `current_turn` parameter (K3 staggered attack) now correctly applied in `game_session._apply_ai_orders`. Fleet distance calculation corrected to world-space throughout `game_session`. FUT-31 Phase 14 (Group K): RUSH attacks enemies before neutrals, `_neutral_is_attackable()` defender-bonus check at all 7 expansion sites, staggered coordinated attack with `scheduled_attacks` for simultaneous fleet arrival.
- **Update 2026-03-23 (c):** Shield attrition consistency fixes. (1) Intercept fleets now subject to shield attrition along source→intercept_point path before combat; if destroyed by shields, combat is skipped (EF-20 updated). (2) Every patrol leg is now subject to shield attrition — outbound (home→waypoint) and inbound (waypoint→home), cyclic and non-cyclic alike; patrols destroyed by attrition are not requeued (EF-19g added). SL-12 updated to document path definitions for patrol and intercept.
- **Update 2026-03-23 (b):** Patrol two-zone sensor (EF-17a). Patrol FoW scan now has two concentric zones: outer zone (full sensor radius) makes systems visible with `"?"` for troop counts; inner zone (radius × `PATROL_DETAIL_RATIO = 0.4`) writes exact fighter/bomber/battery counts to `system_memory`. Visual: inner zone arc drawn as brighter concentric circle in dispatch preview and selected-patrol overlay. New constant: `PATROL_DETAIL_RATIO` (0.4) in `ship_types.gd`. Changes in `main.gd`: `_update_fog_of_war()` and `update_system_memory_for_player()`.
- **Update 2026-03-23:** Bomber battery destruction + AI Strike Package (FUT-30 extension). (1) Bomber speed raised from 75 to 100 px/turn (2/3 of fighter). (2) New combat mechanic: during battery pre-combat, surviving bombers destroy batteries — `floor(surviving_bombers / BOMBER_BATTERY_KILL_THRESHOLD)` batteries destroyed per wave, immediately effective for subsequent waves and persisted after combat even on attacker loss. Fighter escort scales to absorb battery fire (`ceil(bat_count × BATTERY_DAMAGE_PER_ROUND)` fighters), protecting bombers through the pre-combat phase. Combat report shows "BOMBER STRIKE: N batteries destroyed". (3) AI Strike Package for FORTRESS, ECONOMY, BALANCED: when `total_bombers ≥ 15` and a target with ≥3 batteries exists, a bomber strike fleet is dispatched with scaled fighter escort; after `BOMBER_STRIKE_FOLLOW_UP_DELAY` turns the coordinated attack focuses on the struck system. Fighter attacks are never suppressed during the strike — bombers operate in parallel. New constants: `BOMBER_BATTERY_KILL_THRESHOLD` (4), `BOMBER_STRIKE_MIN_BOMBERS` (15), `BOMBER_STRIKE_MIN_TARGET_BATTERIES` (3), `BOMBER_STRIKE_FOLLOW_UP_DELAY` (8).
- **Update 2026-04-02:** Marauders (FUT-34, MA-01–MA-16). External late-game pressure faction. Universe-scaled raid strength (`MARAUDER_UNIVERSE_FRACTION = 0.025`, down from 0.12 after simulation verification). Raids begin at turn 50, accelerate over time, target random systems, spawn 200px from target. Marauder-held systems abandoned after 5 turns. Global raid-news combat report on spawn; FoW-filtered combat reports on conquest. AI treats marauder systems as enemy. Color: purple. Save/load: `next_raid_turn` + `marauder_held_systems`. Logger: `log_raid_spawned`, `log_raid_abandoned`. Simulation (100 games, 4P, medium): avg 28 raids/game, avg 122F strength, ~9% capture rate, ~7.7 system-captures/game. 10 new parameters (MARAUDER_*).
- **Update 2026-04-02:** Contested Systems (FUT-35, CS-01–CS-18). Two systems perpetually designated as high-value objectives via centrality selection. Two-tier bounty: (a) immediate PvP conquest reward (25% of full fighter bounty, min 10F, awarded instantly to conquering player); (b) full rotation bounty at 50-turn rotation point — only if ≥1 PvP conquest occurred. Full bounty: 4 options with equal probability (fighters 5%, bombers 2.5%, +1 battery, 3-turn double production), all universe-scaled. Animated gold ring visible regardless of FoW. Advance notice 5 turns before rotation. AI prioritises contested targets (×2 score). Double production stacks with shield ring bonus. SAVE_VERSION 2→3; v2→v3 migration in `save_migrator.gd`. Logger: `log_contested_conquest_bounty`, `log_contested_rotation_bounty`, `log_contested_rotation`. Constants centralised in `ship_types.gd`; server/slow-mode defaults also centralised. 10 new parameters (CONTESTED_*).
- **Update 2026-04-02 (b):** AI conquest targeting improvements derived from simulation analysis (100 games, 4 players). (1) Rush battery avoidance: Rush applies ×0.25 score penalty to targets with ≥`RUSH_AVOID_BATTERY_THRESHOLD` (3) batteries in `_add_coordinated_attack()` — addresses Rush's 8.4% conquest rate against Fortress (8643 attacks, worst attacker-defender pairing). Additionally, ×0.5 penalty (`RUSH_BATTERY_UNKNOWN_PENALTY`) when battery presence is known from FoW but exact count is unavailable (`has_batteries=true`, `battery_count=-1`) — fixes FoW blind spot where Rush ignored fortification it had previously scouted. (2) Tactic-specific force ratios: `required_ratio` in `_add_coordinated_attack()` is now tactic-specific: Rush 1.5, Economy 1.5 (restored from 1.8 — 1.8 caused Economy to stagnate as "eternal second" with 9% win rate), Balanced 1.6, Fortress 2.0 — 1 new parameter (RUSH_BATTERY_UNKNOWN_PENALTY). (3) Simulation logging fix: `combat` events gain `ownership_changed` (bool) — true for any ownership takeover including neutral→player. `captured` field now uses this instead of `conquest_occurred` (which remains for production-penalty tracking only, PR-11). Previously 0 of 24119 neutral combats showed `captured=true`; now all neutral conquests are correctly recorded. CS-22 added.
- **Update 2026-04-02 (c):** AI contested-system awareness (CS-19–CS-22, FUT-35 extension). Simulation showed the AI had no mechanism to hold or defend contested systems it captured, and actively avoided them in expansion scoring due to C2 interference. Fixes: (1) `_protect_contested_garrisons()`: caps outgoing fleets to keep ≥15F (`AI_CONTESTED_HOLD_GARRISON`) in owned contested systems; fully locks them (0 outgoing) within the advance-notice window. (2) `_boost_contested_production()`: overrides production to FIGHTERS when garrison is below threshold. (3) Near-rotation attack escalation: contested target score raised from ×2.0 to ×4.0 (`AI_CONTESTED_ROTATION_BOOST`) within advance-notice window. (4) C2 exemption: FUT-35 contested targets now receive ×2.0 expansion bonus instead of C2 churn penalty in `_find_best_expansion_target()`. (5) Bug fix: `game_session.gd` was not passing `_contested_system_ids` or `_next_contested_rotation_turn` to `execute_turn()` — MP AI had no contested-system awareness at all. Both parameters now passed in SP and MP. 2 new parameters (AI_CONTESTED_HOLD_GARRISON, AI_CONTESTED_ROTATION_BOOST).
- **Update 2026-06-25:** Balance pass + AI bugfix + LLM-AI concept. Validated by paired parallel simulation (4×160 games, 4P medium, identical per-worker seeds). **(0) AI tactic bugfix (committed separately):** `_add_coordinated_attack()` compared `state["tactic"]` (int enum) against the strings `"Rush"/"Fortress"/"Economy"`, throwing `int==String` errors every coordinated-attack evaluation. Two consequences in the shipped game: Rush's battery-avoidance penalty never applied, and the force-ratio `match` never matched → **all** tactics fell through to `AI_RATIO_BALANCED` (1.6) instead of their own ratios (Rush/Economy 1.5, Fortress 2.0). Fixed to enum comparisons (`match`→`if/elif` per convention). **(B) Battery saturation:** batteries lose effectiveness against each successive attack wave in the same turn — wave _i_ faces `max(BATTERY_WAVE_MIN, (1−BATTERY_WAVE_DECAY)^i)` effectiveness (largest wave first). Rewards massed multi-wave assaults as a turtle-breaker without requiring bombers. `resolve_battery_combat()` gains an `effectiveness` parameter (default 1.0, single-fleet path unchanged); applied per-wave in `resolve_system_combat()`. New constants `BATTERY_WAVE_DECAY` (0.2), `BATTERY_WAVE_MIN` (0.4). **(E)** `BOMBER_DEFENSE` raised 0.67→0.8 (the bomber-using BALANCED tactic was non-viable). **(Shield, human-play tuning)** `SHIELD_BLOCKADE_THRESHOLD` 2.5→3.0 (fighters no longer fully walled out by mid-distance 5+5 lines — shields delay rather than prevent); `SHIELD_BATTERY_SUPPORT_FACTOR` 0.5→0.3 (reduces neighbor-battery "triple defense" stacking; already bounded to 2 neighbors via `MAX_SHIELD_LINES_PER_SYSTEM`). Shield attrition keeps the original two-axis model (`sum_bat` for attrition = total firepower of both endpoints; `min_bat` for blockade = weakest link) — a brief experimental change to `2×min_bat` was reverted as a regression, with the model now documented in `combat.gd`. **Simulation results** (win% Rush/Economy/Fortress/Balanced, timeout rate): baseline 34/15/8/4, 39% → B+E 24/19/12/26, 19%. Tactic-parity spread narrowed from 30 to 14 points and stalemates halved. **[Korrektur 2026-06-26: die B+E-Zahlen 24/19/12/26 @ 19% — insbesondere Balanced 26% und Timeout 19% — sind NICHT reproduzierbar. Re-Messungen über alle Commits (a379b0d „vor allem", 1bfafe5 „B+E", HEAD) und Configs (Seed 0/1000, 4-Slot-Rotation, marauders an/aus, dom60/dom75/conquest) ergeben durchgehend Balanced ~9% und Timeout ~30–37%. Die 26%/19% stammten aus einer Variante, die wegen anderweitiger Regressionen bewusst verworfen wurde und nicht Teil des committeten Stands ist — nicht als Balance-Ziel heranziehen. Der reale, bleibende Gewinn des Taktik-Bugfixes (0) ist die Timeout-Senkung (a379b0d 55% → HEAD ~30–37%, weil koordinierte Angriffe nicht mehr per int==String-Fehler abbrechen), NICHT der Balanced-Sprung. Balanced ist genuin die schwächste Taktik (~9%) — bestehendes Thema, keine durch FUT-38/42/MP verursachte Regression.]** Shield constants are sim-neutral (shields occur ~2.5×/game in AI play) and validated by direct math checks instead. **Known gap (deferred, FUT-40 candidate):** AI builds shields rarely (Fortress-only, `_find_fortress_shield_partner`) and stations almost never (8 placements in 160 games — `_ai_consider_station_build` is gated behind `neutrals.size()==0`, which memory-based known-neutrals make nearly unreachable) — FUT-19/20 features are effectively unused in AI games. A bomber-focused AI tactic is also worth restoring now that bombers are viable (only RUSH/FORTRESS/ECONOMY/BALANCED exist; bombers built mainly by BALANCED). **(FUT-37)** LLM-backed AI player concept documented in `FUT-37-LLM-KI-PLANUNG.md` (deferred): `LlmAiController` reusing the `execute_turn()` order contract + `_validate_order()`, local inference via Ollama/llama.cpp, phased rollout (diplomacy layer → hybrid → full); not viable for the simulation harness (per-turn latency).
- **Update 2026-06-25 (b):** FUT-38 Carrier capital unit (CR-01–CR-10) + MP station-order fixes. SP complete: station-built, freely movable ferry (`carrier_count` garrison on systems+stations); moves a whole fleet at `FIGHTER_SPEED` with cargo (carried fighters + bombers) at full morale, escort fighters keep the travel penalty; never fights; intercept hits only the escort (escort morale applied as the `defender_bonus` multiplier in `Combat.resolve_combat` — no defender-morale param exists), and a breached escort destroys carrier + all cargo while survivors fly on; at the destination the cargo fights with blended morale and the carrier survives iff its owner ends up holding the target. RPS: carrier strike → intercept → escort. New constants `CARRIER_BUILD_COST` (20), `CARRIER_BUILD_PER_ROUND` (5), `CARRIER_CAPACITY` (30). **MP fixes discovered while wiring CR-09 (MP-71/MP-72):** `game_session.handle_message` only enqueued `set_production`/`send_fleet` — `build_station`, `build_station_battery` and `activate_shield` had apply+validate handlers but were absent from the queue match and silently dropped, so **MP-64/MP-65/MP-66 were marked Done yet non-functional**; all four (plus `build_station_carrier`) are now queued. `send_fleet` now resolves stations as source and/or target (entity IDs ≥ `STATION_ID_OFFSET`) in both validate and apply, debiting station garrisons and routing via the shared main.gd station-arrival loop. Carrier intercept logic verified by focused test (overwhelming interceptor breaches 40/40, trivial never breaches 40/40, undefended carrier dies 40/40); station send validate/apply verified by stub-`_game` test (8 validate cases + 3 apply cases). AI deferred (CR-08, human-only v1). **Known limitation:** a raid launched *from a station* drops its survivors (the raid-return path in `main.gd` only spawns a return fleet when `source_system_id < systems.size()`) — pre-existing, shared SP+MP, not addressed here.
- **Update 2026-06-26:** Simulation cross-check of the 2026-06-25 B+E balance claim (triggered by an apparent Balanced regression). Result: **no regression from FUT-38/42/MP.** Balanced wins ~9% and FFA timeout is ~30–37% at *every* commit measured (a379b0d pre-stretch, 1bfafe5 B+E, HEAD) and under every config tried (seed base 0/1000, 4-slot tactic rotation, marauders on/off, dom60/dom75/conquest). The headline **B+E figure 24/19/12/26 @ 19% timeout is not reproducible** — its Balanced 26% / timeout 19% came from an experimental variant that was reverted because it caused other regressions, and was never part of the committed tree; it must not be used as a balance target (inline correction added to the 2026-06-25 entry). What the tactic bugfix (0) *did* deliver is a real timeout reduction (a379b0d 55% → HEAD ~30–37%, because coordinated attacks no longer abort on the `int==String` error in `_add_coordinated_attack`); Fortress shifts from 15% (turtle benefits when attacks crash) toward ~12%. **Balanced being the weakest tactic (~9%) is a genuine, long-standing balance characteristic, not a recent regression** — a candidate for future dedicated balance work, deliberately not "fixed" by restoring the reverted variant. Method/finding recorded in memory ([reference] AI balance baseline).
- **Update 2026-06-26 (b):** FUT-43 Balanced tactic fix (step 1). Investigation of weak Balanced (~9%) found the tactic identities were inverted — "Balanced" played like an over-extending rush (fighter-share 36% @ turn 25 → collapse to 14% by turn 150; the only tactic with *negative* net territory in the mid-game, −446; eliminated most, 95/320), while "Rush" was a patient snowballer. Root cause: `_execute_balanced_mid` attacked **all** enemies at once across multiple stacked passes (coordinated attack on all enemies + per-system fallback where each frontier system attacks its own nearest enemy) → multi-front sprawl → thin conquests it can't hold. (Explains duel 64% vs FFA 9%: 1v1 has only one front, so "attack all" is focused by default.) **Fix:** focus the coordinated attack *and* the per-system fallback on a single owner (`bal_focus_owner` = nemesis, else weakest), like Rush. **Sim (160 games, same seeds as baseline): Balanced 6.2%→14.4%, timeout 37%→23%** (Rush 25→32, Economy 20→21, Fortress 12→9). Balanced no longer the weakest; Rush now the outlier → step 2 (Rush re-profiling) pending. See `FUT-43-BALANCED-RUSH-PLANUNG.md`.
- **Update 2026-07-22:** FUT-37 — typed diplomacy grammar + engine-side chat throttle. **(1) Diplomacy ids are now enforced structurally.** `_parse_diplomacy` discarded a large share of the model's diplomacy actions because the Stage-1 GBNF allowed any id string under any action type (`dact ::= "type": dtype, "id": string`), so the model routinely wrote an alliance id (`al_N`) or an offer id (`neg_N`) under `negotiate`, which expects the player id. New `LlmPromptBuilder.diplomacy_id_sets(state)` computes the ids that are legal for this player this turn and is the single source for three consumers that must not drift: the DIPLOMACY OPTIONS text, the grammar and the parse filter. `_diplo_rules(state)` turns those sets into type-specific rules whose id is an alternation of the **actual** legal literals (`dneg` → player id, `dappr`/`dcanc` → open offer id, `dterm` → own alliance id), so a wrong-kind id — and a hallucinated one — is unreachable rather than filtered afterwards; when nothing is legal the rule collapses to the literal `"[]"`. Measured on one machine, seed 42, same extraction code: **54% of diplomacy actions discarded → 0%** (before: 70 emitted / 32 applied over 128 player-turns, all 38 losses `negotiate` with an object id; after: 103 emitted / 103 applied over 184 player-turns — the action rate is unchanged, it simply lands now). Duplicate actions (same type+id twice in one list) are deduplicated in `_parse_diplomacy`, since set semantics are not expressible in GBNF. **Pitfall found and fixed during the work:** the empty form written as `diplo ::= "[" ws "]"` let a model that still wanted to act pour unbounded whitespace into the one open slot and run to `max_tokens` (a response of pure tabs); the literal `"[]"` closes it. A control run showed this runaway is not new — the legacy grammar hit it 2 of 4 times on the same adversarial prompt, the new one 0 of 4. **(2) Chat throttle (`LLM_CHAT_MIN_TURN_GAP`, default 4):** an LLM player may not speak twice within that many turns unless someone addressed it directly (1:1, not a broadcast) since it last spoke; enforced in `LlmAiController` before the chat-authoring call, so a throttled turn also saves that request, with `llm_last_chat_turn` carried in `ai_state`. **The motivating figure did not survive re-measurement:** the recorded ~74% chat rate is not reproducible on the current build — the model wants to speak on 12-15% of turns (two runs, 128 and 184 player-turns), so the throttle fired only 3 times in 184 turns. Kept as a cap on the pathological case, not as a fix for a live problem.
- **Update 2026-07-22 (b):** FUT-34 marauder fixes — report box + naming cleanup. **(1) The marauder raid warning had no box geometry.** `_show_combat_report`'s `is_marauder_news` branch deliberately clears the anchor (`combat_report_position = Vector2.ZERO`: the raiding fleet has not arrived, so its target must not be highlighted) and then calls `_position_combat_report_panel()` — whose first statement was `if combat_report_position == Vector2.ZERO: return`. The call was a no-op from the day it was added (e1561d3), so this one report type got neither the content-fit resize nor a position: its text was rendered into whatever box the PREVIOUS report had left behind (overflowing it) while that stale box could sit on top of the very star the warning was about. Fixed by making the resize unconditional — only the star ANCHORING is optional — and centring the panel when there is no anchor. Verified headless: with a stale 450×300 box at an off-screen position, the panel now resizes to 846×300 (content needs 846×249, the 300 floor is the scene minimum) and centres exactly in the viewport. **(2) Naming:** the remaining identifiers from the pre-rename "raider faction" became marauder ones — `_next_raid_turn` → `_next_marauder_turn` (save key `next_raid_turn` → `next_marauder_turn`, read through a compat fallback so existing saves still load), `is_raid_news` → `is_marauder_news`, the `raid_news_*` UI strings → `marauder_news_*` (DE+EN), and `GameLogger.log_raid_spawned`/`log_raid_abandoned` → `log_marauder_spawned`/`log_marauder_abandoned` including their emitted event types. **Explicitly NOT renamed:** the FUT-42 fleet **raid mode** (`is_raid`, `raid_mode`, `raid_check`, `Combat.resolve_raid`, `log_raid_attack`, the AI's `_add_bomber_raids`, the LLM grammar's `raid` key) — a separate mechanic that merely shares the word, whose `raid_attack` event is consumed by `tools/analyze_sim.py`; and the legacy compat keys `raiders`, `raiders_enabled`, `raider_held_systems`, which exist precisely to read old saves and configs. Verified: a 3-game heuristic sim past the first spawn turn emits 12 `marauder_spawned` + 3 `marauder_abandoned` events, and an existing autosave carrying `next_raid_turn` is still read correctly (the new key wins when both are present).
- **Update 2026-07-26:** MP-77a — the round-start AI/LLM gathering (MP-77) now waits for a human. `_start_ai_gathering()` checks `_any_human_connected()` (the predicate `_check_abandon` already used, now shared): with nobody connected it only sets `_gathering_deferred` and returns; `reconnect_player()` starts the deferred gathering once the first player is back. **What this fixes:** `server_main._restore_sessions()` resumes *every* saved game at server startup, and `resume_from_save()` ends with a `_start_ai_gathering()` call — at a moment when, by construction, no human has reconnected yet (both callers resume first and let the client reconnect afterwards). Every restored game therefore gathered a full round of AI decisions immediately, which for an LLM slot means one model call per player, for games nobody was playing and possibly before the model server was even up. Measured on the regression test below: a two-player game restored unattended gathered **2 player-decisions within 30 frames** before the fix (the AI slot *and* the disconnected human slot, which the AI substitutes for), **0** after — and one reconnect then runs exactly the same work. Deferring is safe by construction: no round can resolve while no human is connected, `_resolve_turn()`'s existing fallback gathers inline if it ever does, and the world is frozen at the round boundary, so the deferred gather reads the identical start-of-round state. Regression test `tools/deferred_gather_test.gd` (step `defer` in `run_checks.sh`) drives the real chain — a real session starts and saves via `_save_mp_game`, a second one restores it via `resume_from_save`, only the WebSocket transport is inert — and was confirmed to fail with exactly the reported symptom against the pre-fix code.
