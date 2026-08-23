class_name ShipTypes
extends RefCounted

## Ship type constants for Weltraumschlacht

enum Type { FIGHTER, BOMBER, CARRIER }

# Movement speeds (pixels per turn)
const FIGHTER_SPEED: float = 150.0
const BOMBER_SPEED: float = 100.0  # 2/3 of fighter speed

# Combat multipliers
const FIGHTER_ATTACK: float = 1.0
const BOMBER_ATTACK: float = 1.5  # 3/2 attack power
const FIGHTER_DEFENSE: float = 1.0
const BOMBER_DEFENSE: float = 0.8  # raised from 0.67 (FUT balance test E)

# Production rates
const BOMBER_PRODUCTION_MULTIPLIER: float = 0.5  # Bombers produce at half rate (FUT-07)

# Battery constants
const MAX_BATTERIES: int = 5
# PR-08d: production rate at which battery build time matches the old fixed schedule (battery k in
# k+1 turns). Build effort now scales with output, so the SHIP cost of a battery is constant across
# production rates — previously a rate-8 world forfeited 8x the ships of a rate-1 world for the
# same battery, which is why strong systems never defended themselves.
const BATTERY_BUILD_REFERENCE_RATE: int = 3
const BATTERY_VS_FIGHTER: float = 1.0  # Full effectiveness vs fighters
const BATTERY_VS_BOMBER: float = 0.5  # Reduced effectiveness vs bombers
const BATTERY_DAMAGE_PER_ROUND: float = 3.0  # Damage dealt per battery per round
# Note: Battery build time now scales with level (1 turn for 1st, 2 for 2nd, etc.)
const BOMBER_BATTERY_KILL_THRESHOLD: int = 4   # Bombers needed to destroy 1 battery (precision strike)
# Battery saturation (FUT balance test B): batteries lose effectiveness against each
# successive attack wave in the same turn (compounding), floored at BATTERY_WAVE_MIN.
# Rewards massed multi-wave assaults as a turtle-breaker without requiring bombers.
# 0.12 (was 0.2) — chosen by the C-20a battery-resilience A/B (BALANCE §Wellen-Splitting, 2026-07-16):
# with C-20a's bombers-first waves, 0.12 restores Fortress 15.5→19.1% and tightens the tactic spread to
# ~10pp while dropping timeouts 2.5→0.8%.
const BATTERY_WAVE_DECAY: float = 0.12   # Effectiveness multiplier loss per wave after the first
const BATTERY_WAVE_MIN: float = 0.4     # Minimum battery effectiveness floor

# Production rate limits
const MIN_PRODUCTION_RATE: int = 1
const MAX_PRODUCTION_RATE: int = 8

# Alliance constants (FUT-29)
# FUT-49 Stufe 5 (§7.6) — Telemetrie als EINE geordnete, EINSEITIGE Stufe. Zwei Zahlen je Pakt: was ich
# dir gewaehre, und was du mir gewaehrst. Monoton in Wert und Preis, damit ein Modell "Stufe 3 kostet mehr
# als Stufe 2" bewerten kann statt einer Flag-Kombination.
#   0 keine (Basis-Bündnis: nur Nichtangriff)   1 Schnappschuss grob   2 Schnappschuss exakt
#   3 live exakt (laufende Einsicht)            4 live + mein Gedaechtnis ueber Dritte
# ⚠ VORGABE 3, und das ist Absicht: Stufe 3 ist genau das, was ein Pakt HEUTE automatisch gibt (AL-53).
# Der Term wird damit zunaechst verhaltenserhaltend eingefuehrt; die Vorgabe auf 0 zu senken ist der
# Balance-Eingriff (§8 Stufe 5a) und gehoert in einen eigenen, eigens gemessenen Schritt.
const TELEMETRY_MIN: int = 0
const TELEMETRY_MAX: int = 4
const TELEMETRY_SNAP_COARSE: int = 1     # Schnappschuss, grob: Besitzer ja, Staerken nein (FUT-49 §7.6)
const TELEMETRY_SNAP_EXACT: int = 2      # Schnappschuss, exakt: plus genaue Werte
const TELEMETRY_LIVE: int = 3            # ab hier laufende Einsicht statt Schnappschuss
const TELEMETRY_MEMORY: int = 4          # live PLUS das Gedaechtnis des Partners ueber DRITTE
const TELEMETRY_DEFAULT: int = 0         # FUT-49 Stufe 5a: ein Pakt OHNE genannte Stufe gibt keine Sicht
## ⚠ NICHT dasselbe wie TELEMETRY_DEFAULT, seit 5a: das hier ist, was ein Datensatz OHNE das Feld
## bedeutet — ein Spielstand oder ein Bündnis von vor Stufe 5. Der bekam volle Sicht aus dem blossen
## Bestehen des Pakts (AL-48/49), und die darf ihm ein Update nicht nachträglich wegnehmen.
const TELEMETRY_LEGACY: int = 3
# ⚠ Platzhalter fuer "nicht angegeben" in `make_terms`. Muss AUSSERHALB des gueltigen Bereichs liegen
# und darf sich nicht mit einer ungueltigen Eingabe ueberschneiden, die geklemmt werden soll: -1 tat
# genau das und liess den Klemmtest (-7) in den Vorgabezweig laufen.
## FUT-49 §7.6 — Schwellen der UNKENNTNIS ueber einen Partner (Anteil seiner geschaetzten Masse, den
## ich nie gesehen habe). Sie steuern, wie viel Sicht ich FORDERE: Telemetrie ist ihrem Wesen nach die
## Information, die mir fehlt — fuer Sicht auf einen ohnehin ausgeleuchteten Partner zu zahlen ist
## sinnlos. Gemessen streut die Unkenntnis INNERHALB jedes Groessenzweigs ueber den vollen Bereich
## (Quartile 0,00-0,67 / 0,00-0,50 / 0,00-0,33), ist also eine echte zweite Achse.
const TELEMETRY_BLIND_BAR: float = 0.5   # ab hier bin ich weitgehend blind: Hoechststufe fordern
const TELEMETRY_PARTIAL_BAR: float = 0.15  # darunter sehe ich ihn gut genug, Sicht ist wenig wert
const TELEMETRY_UNSET: int = -999
const ALLIANCE_NEGOTIATION_TURNS: int = 10  # Turns until an open negotiation expires
# FUT-37: opening gate on NEW alliances (LLM players). A round-1 alliance is blind — no scouting intel and
# no identified shared threat. Proposing/approving a NEW alliance is allowed only from this turn on AND once
# the player has scouted at least one rival system (see LlmPromptBuilder.alliance_proposals_allowed).
# FUT-49 §2 / §8 Stufe 2 — POINTS. What an outcome is worth, football-style. The trick is not that a draw
# is worth less: it is that the SAME outcome is worth different amounts to different players. For the leader
# playing for 3, a shared win is a loss of two points; for someone who would otherwise score nothing it is a
# gain of one. That asymmetry makes an alliance attractive to the weak and expensive to the strong without a
# single special rule — the very correction BALANCE §15 asks diplomacy to provide.
# Today these values steer the LLM's objective (AL-70 line). A real table across games needs accounts and
# authentication (ToDo #97); the tiebreaker "eliminated less often" is meaningless within one game.
const SCORE_SOLO_WIN: int = 3
const SCORE_SHARED_WIN: int = 1
const SCORE_NO_WIN: int = 0

# #95: how many turns back an ally's hostile act keeps the pact 'up for reconsideration' in the LLM's
# diplomacy options. The alliance actions (terminate/affirm) are EVENT-GATED — see
# LlmPromptBuilder.alliance_action_reason — because with them permanently on offer the model filled
# the slot every turn instead of writing []: first breaking 8 of 8 pacts, then affirming on 66% of
# all turns. Too small a window and a real grievance is forgotten before the AI can act on it; too
# large and the gate stops gating.
const ALLY_GRIEVANCE_WINDOW: int = 5
const ALLIANCE_OPENING_MIN_TURN: int = 3
# FUT-37: minimum number of turns between two chat messages from the SAME LLM player. A prompt cannot hold
# a rate, so the floor is enforced engine-side in LlmAiController; a direct 1:1 message addressed to the
# player since it last spoke lifts the gap (answering a question is what the feature is for). Tuning knob
# for how talkative the table is: higher = quieter. On the current build the model only wants to speak on
# 12-15% of turns, so this is a cap on the pathological case rather than an active constraint.
const LLM_CHAT_MIN_TURN_GAP: int = 4

# Fighter morale (long travel penalty)
const FIGHTER_MORALE_THRESHOLD: int = 2  # Travel turns without penalty
const FIGHTER_MORALE_PENALTY: float = 0.2  # Attack reduction per turn beyond threshold
const FIGHTER_MORALE_MIN: float = 0.5  # Minimum morale (attack power floor)

# Conquest penalty
const CONQUEST_PRODUCTION_LOSS: int = 1

# Fleet size limit — fleets exceeding this are split into waves for combat
const MAX_FLEET_SIZE: int = 40

# UI-01b: max interval (ms) between two right-clicks on the same star to count as a
# right double-click (Send Max). Detected manually so it is independent of physics-picking.
# Matches the typical OS double-click interval (~500 ms); a tighter window makes a normal-speed
# double-click register as two single clicks (open + cancel).
const RIGHT_DOUBLE_CLICK_MS: int = 500

# Raid mode (FUT-42): a raiding fleet fights this many ship-to-ship rounds, then survivors
# retreat to the source system. A raid never occupies/conquers the target.
const RAID_COMBAT_ROUNDS: int = 1

# Carrier (FUT-38): a capital transport built at a station. One carrier ferries a whole fleet at
# fighter speed with cargo at full morale; it never fights. Hard-countered by intercept unless
# escort fighters defend it. Built like a station structure (material delivered over rounds).
const CARRIER_BUILD_COST: int = 20       # Total FÄ to build a carrier at a station
const CARRIER_BUILD_PER_ROUND: int = 5   # FÄ consumed per build round
const CARRIER_CAPACITY: int = 30         # Cargo (bombers + carried fighters) liftable per carrier;
                                         # fleet cargo must fit carrier_count × this. Escort uncapped.

# Marauder faction (FUT-34)
const MARAUDER_OWNER_ID: int = -2              # Distinguishes marauders from neutral (-1)

# FUT-48 SC-21: bucket ids for the per-opponent balance. Player ids (>= 0), NEUTRAL (-1) and
# MARAUDER_OWNER_ID (-2) are real owner ids and are reused as-is; these two are not owners and
# therefore need ids of their own, chosen to continue the same negative sequence.
const STATS_FOE_REBELS: int = -3               # Rebels have no owner id — a rebel star is neutral
const STATS_FOE_UNKNOWN: int = -4              # No opponent identifiable (destroyed station, no-contact)
const MARAUDER_FIRST_ATTACK_TURN: int = 50     # Earliest possible raid
const MARAUDER_INTERVAL_BASE: int = 20         # Turns between raids (base, before variance)
const MARAUDER_INTERVAL_MIN: int = 6           # Hard minimum interval
const MARAUDER_INTERVAL_SCALE: float = 0.04    # Interval shrinks by this per turn beyond T50
const MARAUDER_INTERVAL_VARIANCE: float = 0.35 # ±35% random jitter on interval
const MARAUDER_MIN_FIGHTERS: int = 10          # Minimum fighter count per raid
const MARAUDER_UNIVERSE_FRACTION: float = 0.025 # Raid size = 2.5% of total universe fighters
const MARAUDER_HOLD_TURNS: int = 5             # Turns marauders hold a system before abandoning
const MARAUDER_SPAWN_DISTANCE: float = 200.0   # Spawn offset from target system (world units)

# AI coordinated-attack tuning
const RUSH_AVOID_BATTERY_THRESHOLD: int = 3      # Rush discounts targets with this many batteries or more
const RUSH_BATTERY_SCORE_PENALTY: float = 0.25   # Score multiplier applied by Rush to heavily-fortified targets
# Required force ratios by tactic (multiplied against estimated defender strength)
const AI_RATIO_RUSH: float = 1.5      # Rush: unchanged — target selection handles avoidance
const AI_RATIO_ECONOMY: float = 1.5   # Economy: restored to 1.5 — needs aggression to convert production into wins
const AI_RATIO_BALANCED: float = 1.6  # Balanced: moderate increase over original 1.5
const AI_RATIO_FORTRESS: float = 2.0  # Fortress: high confidence required — must not bleed its wall
const AI_RATIO_BOMBER: float = 1.6    # Bomber: aligned with Balanced — its edge is the bomber toolkit (production damage, bypass), not a lower ratio (FUT-40 C)
const RUSH_BATTERY_UNKNOWN_PENALTY: float = 0.5  # Rush score penalty when target has batteries but exact count unknown
const AI_CONTESTED_HOLD_GARRISON: int = 15      # Minimum fighters kept in an owned contested system
const AI_CONTESTED_ROTATION_BOOST: float = 4.0  # Score multiplier on contested targets within advance-notice window

# Contested systems (FUT-35)
const CONTESTED_SYSTEM_COUNT: int = 2                    # Fixed number of contested systems
const CONTESTED_ROTATION_INTERVAL: int = 50             # Turns between rotations
const CONTESTED_ADVANCE_NOTICE_TURNS: int = 5           # Advance notice turns before rotation
const CONTESTED_BOUNTY_FIGHTER_FRACTION: float = 0.05   # Full bounty: fighters = universe_fighters × this
const CONTESTED_BOUNTY_BOMBER_FRACTION: float = 0.025   # Full bounty: bombers = universe_fighters × this
const CONTESTED_BOUNTY_FIGHTER_MIN: int = 10            # Minimum fighters in bounty
const CONTESTED_BOUNTY_BOMBER_MIN: int = 5              # Minimum bombers in bounty
const CONTESTED_BOUNTY_BATTERY: int = 1                 # Battery bounty (fixed)
const CONTESTED_BOUNTY_DOUBLE_PROD_TURNS: int = 3       # Double-production bounty (fixed turns)
const CONTESTED_CONQUEST_BOUNTY_FRACTION: float = 0.25  # Immediate conquest bounty = 25% of full

# Rebellion mechanic
const REBELLION_DOMINANCE_FACTOR: float = 1.3
const REBELLION_DOMINANCE_WEIGHT_SYSTEMS: float = 4.0
const REBELLION_DOMINANCE_WEIGHT_COMBAT: float = 0.1
const REBELLION_DOMINANCE_WEIGHT_PRODUCTION: float = 0.5
const REBELLION_CHANCE_PER_DOMINANCE: float = 0.3
const REBELLION_STRENGTH_FACTOR: int = 3
const REBELLION_PRODUCTION_DECAY: int = 1      # Rate reduction per turn for rebel systems
const REBELLION_DEFECTION_FACTOR: float = 0.5  # Fraction of garrison that defects per dominance excess point
const REBELLION_DEFECTION_MAX: float = 0.5     # Maximum fraction of garrison that can defect (50%)
# After a revolt is put down (garrison repels it, or the rebel system is reconquered), that system is
# immune to rebellion for this many turns — so the same star can't revolt again and again, letting a
# disciplined dominant player eventually win and giving the field time to recover.
const REBELLION_PROTECTION_TURNS: int = 100

# Shield line constants (FUT-19)
const SHIELD_MIN_BATTERIES: int = 2
const SHIELD_DAMAGE_FACTOR: float = 0.04
const SHIELD_BLOCKADE_THRESHOLD: float = 3.0  # raised from 2.5 — fighters harder to fully wall out
const SHIELD_BOMBER_RESISTANCE: float = 0.5
const SHIELD_ACTIVATE_TIME: int = 2
const MAX_SHIELD_LINES_PER_SYSTEM: int = 2
const MAX_SHIELD_STRUCTURES: int = 2
const SHIELD_RING_BONUS_INNER: float = 0.25
const SHIELD_RING_BONUS_RING: float = 0.12
const SHIELD_BATTERY_SUPPORT_FACTOR: float = 0.3  # Neighbor battery contribution scaled by density (lowered from 0.5; capped at 2 neighbors via MAX_SHIELD_LINES_PER_SYSTEM)

# Space station constants (FUT-20)
const STATION_BUILD_COST: int = 24       # Total FÄ to build station
const STATION_BUILD_PER_ROUND: int = 8   # FÄ consumed per build round
const STATION_BUILD_ROUNDS: int = 3      # Rounds at full supply
const MAX_STATIONS_PER_PLAYER: int = 3   # Max stations (including under construction)
const STATION_MAX_BATTERIES: int = 2     # Max batteries per station
const STATION_BATTERY_PER_ROUND: int = 4 # FÄ consumed per battery build round
const STATION_PASSIVE_SCAN_RANGE: float = 200.0   # Star passive scan range for detecting stations (px)
const STATION_FLEET_SCAN_MAX: float = 60.0       # Max fleet scan range (px)
const STATION_FLEET_SCAN_THRESHOLD: int = 5      # Fleets <= this have no scan
const STATION_FLEET_SCAN_PER_SHIP: float = 3.0   # Scan range per ship above threshold
const STATION_PARTIAL_SCAN_MULTIPLIER: float = 0.5  # Under-construction scan range factor
const STATION_PARTIAL_SCAN_MIN_PROGRESS: int = 2    # Min build progress for partial scanning
const STATION_SIGNATURE_PER_SHIP: float = 10.0      # Weapon signature range per garrisoned ship (px)
const STATION_BUILD_SIGNATURE: float = 30.0         # Detection range for stations under construction (px)

# Radar sensor constants (FUT-05 Konzept B)
const SENSOR_BASE_STAR:          float = 50.0
const SENSOR_PER_SHIP_STAR:      float = 1.5
const SENSOR_BASE_STATION:       float = 90.0
const SENSOR_PER_SHIP_STATION:   float = 2.5
const SENSOR_BASE_PATROL:        float = 40.0
const SENSOR_PER_SHIP_PATROL:    float = 1.2
# FUT-38: a carrier's large hull adds this to a fleet's sensor signature, independent of its cargo, so
# carrier fleets (even empty/returning ones) are scouted from further — reinforcing the intercept counter.
const CARRIER_SIGNATURE_WEIGHT:  float = 15.0
# FUT-38: when a PARKED carrier is attacked, its cargo fighters scramble to defend at this multiplier
# (a "soft" free-space position: no defender bonus, and bomber cargo does not defend). Tunable —
# human-only, playtest not sim. Lower = the carrier is easier to kill.
const CARRIER_SCRAMBLE_DEFENSE:  float = 0.65
const SENSOR_MAX_RADIUS:         float = 220.0
const SENSOR_SIZE_RATIO_STAR:    float = 0.50
const SENSOR_SIZE_RATIO_STATION: float = 0.65
const SENSOR_SIZE_RATIO_PATROL:  float = 0.45
const PATROL_DETAIL_RATIO:       float = 0.4  # Inner zone: patrol provides exact recon within this fraction of sensor radius
const FLEET_BLIP_RADIUS:         float = 5.0
const INTERCEPT_RADIUS:          float = 25.0
# EF-20a: intercept fleets rush in "hot pursuit" — faster than a normal fleet but they arrive less
# battle-ready. The speed cut travel time; the explicit morale malus is the cost (applied on top of
# the normal travel-morale, floored at FIGHTER_MORALE_MIN). Tunable — human-only, playtest not sim.
const INTERCEPT_SPEED_MULT:      float = 1.25  # Travel speed vs a normal fighter fleet
const INTERCEPT_MORALE_MALUS:    float = 0.15  # Extra attack-morale penalty for intercept fleets

# Entity ID namespacing
const STATION_ID_OFFSET: int = 1000  # Station entity IDs = station["id"] + STATION_ID_OFFSET

# Server / slow-mode defaults (used by server_main.gd and game_session.gd)
const SLOW_TURN_HOUR_DEFAULT: int = 23          # UTC hour for daily turn resolution (0–23)
const SLOW_AI_TAKEOVER_HOURS_DEFAULT: int = 48  # Inactivity hours before AI permanently takes over
const SLOW_MIN_DEADLINE_LEAD_SEC: float = 3600.0 # Minimum lead time before deadline (1 h)
const ABANDON_TIMEOUT_SEC_DEFAULT: float = 300.0  # Session keep-alive after all players disconnect
const LOBBY_TIMEOUT_PUBLIC_SEC: float = 1800.0    # Max lobby age for public games (30 min)
const LOBBY_TIMEOUT_PUBLIC_SLOW_SEC: float = 604800.0  # Max lobby age for slow-mode public games (7 days)
# Heartbeat: a peer whose socket never reaches STATE_CLOSED (browser tab backgrounded/killed, network
# black-holed without a clean close/RST) would otherwise sit in _peers as "open" forever — none of the
# reconnect/abandon timers above ever start, since on_player_disconnected() is never called for it.
const HEARTBEAT_INTERVAL_SEC_DEFAULT: float = 5.0   # How often the server pings each connected peer
const HEARTBEAT_TIMEOUT_SEC_DEFAULT: float = 15.0   # No pong for this long — treat the peer as dead

# UI layout
const CHAT_PANEL_WIDTH: float = 330.0  # Width of the collapsible chat/diplomacy side panel
const MAP_PAN_MARGIN: float = 40.0     # Screen-edge margin when universe fits in viewport
const MAP_PAN_OVERLAP: float = 120.0   # Minimum visible px of universe border when universe larger than viewport

# Save / Load system
const SAVE_VERSION: int = 3          # Increment when save format changes incompatibly
const MIN_SUPPORTED_SAVE_VERSION: int = 1  # Saves older than this cannot be migrated
const GAME_VERSION: String = "0.9.4"  # Major.Feature.Bugfix — shown in start screen and save files

# Multiplayer wire protocol (NET-13). Client and server MUST agree exactly: the handshake rejects any
# mismatch at connect time instead of letting it fail per message (unknown type, missing field defaults).
# MUST be incremented whenever the message catalogue changes in ANY way — a new message type, a renamed
# or removed one, a new required field, or a changed field meaning. There is deliberately NO backward
# compatibility: an old client talking to a new server is rejected, which is the honest outcome, since
# nothing in the protocol is negotiated per-feature.
# FUT-49 §7.12 / Stufe 3′e — a third chat recipient beside global (-1) and a player id (>=0): the
# sender's own BLOC. Sender-relative, so one value serves every bloc.
#
# ⚠ Bloc messages carry a `recipients` snapshot of who was in the bloc when they were sent, and that
# single field implements both decisions from §7.12 without any extra state: a player admitted later is
# not in the list, so it sees no history; a player that leaves stays in the lists of what it already
# saw but appears in no new one, so it is out at once.
# AL-63 / ToDo #105 — nach einer Kündigung ist derselbe Partner so viele Runden gesperrt.
#
# ⚠ Die Begründung ist nicht "Abkühlung" im luftleeren Raum: ein Bündnis gewährt geteilte Sicht
# (AL-48/49), das erste Bündnis mit jemandem ist also ein INFORMATIONSKAUF — man sieht danach, wie groß
# er wirklich ist. Ein sofort erneuerter Pakt kauft dieselbe Information ein zweites Mal und ist damit
# sinnlos; die Sperre verhindert genau das. Ohne sie oszillierten dieselben zwei Spieler in einer
# gemessenen Partie SECHSMAL durch schließen/kündigen/auflösen, Periode ~7 Runden.
const ALLIANCE_COOLDOWN_TURNS: int = 10

# FUT-49 §3 / Stufe 4 — DIE LAUFZEIT eines Paktes, in Runden ab dem Abschluss (AL-94).
#
# ⚠ Warum überhaupt eine Laufzeit: bis hierher war die KÜNDIGUNG der einzige Ausgang eines Bündnisses,
# und damit der NORMALE — deshalb trug sie kein Stigma und kostete nichts. Mit einem Ablaufdatum wird der
# Ablauf der normale Ausgang und die Kündigung per Definition der Bruch; erst dadurch verdient die
# bereits gebaute Frist (`notice_rounds`, AL-23a) ihre Bedeutung als BRUCHPREIS.
#
# ⚠ Die Spanne ist an einem Befund kalibriert, nicht geraten: die gemessenen Lebensdauern sind
# ZWEIGIPFELIG (#95-Lauf: gebrochen nach 2/2/2/5/5/9 Runden — oder gar nicht, zwei Pakte über 36 und 50).
# Mittlere Laufzeiten sind darum vermutlich unnatürlich, und der interessante Verhandlungsbereich liegt
# kurz. `SHORT`/`MID`/`LONG` sind die drei Werte, die beide KI-Zweige anbieten (AL-95/AL-96): eine Enum
# statt eines freien Feldes, weil ein Modell "20 kostet mehr als 8" leichter bewertet als eine Zahl aus
# dem Nichts — und weil ein freies Feld keine strukturell erreichbare Ruhestellung hat (§7.9).
const ALLIANCE_TERM_MIN: int = 3
const ALLIANCE_TERM_MAX: int = 50
const ALLIANCE_TERM_DEFAULT: int = 20   # was ein Angebot OHNE Laufzeitfeld bedeutet = `MID`
const ALLIANCE_TERM_SHORT: int = 8
const ALLIANCE_TERM_MID: int = 20
const ALLIANCE_TERM_LONG: int = 40
# Dieselben drei Stufen für die Frist. Der Starke will beide kurz, der Schwache beide lang (§3) — es sind
# gegenläufig bepreiste Zahlen, und genau das macht sie zu einer Verhandlung statt zu einer Vorgabe.
const ALLIANCE_NOTICE_SHORT: int = 2
const ALLIANCE_NOTICE_MID: int = 5       # der bisherige Festwert beider KI-Zweige
const ALLIANCE_NOTICE_LONG: int = 12

# FUT-49 / ToDo #132 — how long a bloc must have STOOD before a shared win counts, measured on its
# youngest pact. A bloc that just admitted someone starts over: you cannot bolt on a member and cash in.
#
# ⚠ This is what replaces the AL-01b cap. That rule forbade a bloc holding every active player, because
# such a bloc has 100 % of production and therefore meets any threshold the instant it is signed — an
# alliance that ends the game as it forms is not an alliance but a scoring shortcut in alliance clothing.
# The hold turns the same move into a real dilemma instead: for these turns every member may still break
# it, and whoever can win alone trades 1 point for 3.
#
# 5 was chosen against the measured distribution, not by feel: across 16 shared wins the winning bloc had
# stood a MEDIAN of 25 turns, and only 3 were under 5 (one of them at 0 — the merge that #131 has since
# removed). So it costs ordinary play almost nothing and bites exactly the group hug.
const SHARED_WIN_MIN_HOLD_TURNS: int = 5

# FUT-49 / ToDo #132 — once a bloc holds EVERY surviving player, the shared win must still survive one
# full decision round before it pays. Nobody chose that moment: it arrives because somebody else was
# eliminated, and the pact silently changes character — while others live it is a tool, once they are gone
# it is the ending. The round gives every member the keep-or-break decision they already make each turn
# (#117), now under the pressure line that names the situation, and one `terminate` vetoes the win.
const TOTAL_BLOC_CONFIRM_TURNS: int = 1

# FUT-49 / ToDo #151 — THE PERSONA LADDER FOR ALLIANCE PATIENCE, in one place.
#
# Both sides of an alliance decision ask these: the entry (may I sign this?) and the exit (do I stay?)
# run through the same functions, `AiController._lead_bar` / `_room_bar`. They lived as literals inside
# those functions, and the literals drifted — the exit graded the room threshold per persona while the
# entry hard-coded 0, and the fleet/systems split of #150 came about the same way. Named together, a
# change to one persona's appetite cannot silently leave the others behind.
#
# LEAD_BAR: how far an ally may outgrow me, in SYSTEMS (production, hence the path to the threshold —
# a fleet is spent the turn it attacks and swings every round; see ToDo #150).
const ALLY_LEAD_BAR_BALANCED: float = 1.25   # most willing to act
const ALLY_LEAD_BAR_FORTRESS: float = 1.5    # AL-62 self-protection: loyal, but not blind
const ALLY_LEAD_BAR_ECONOMY: float = 1.6     # pragmatic — only the clearest case
# GRUDGE: the factor applied when this partner has attacked me BEFORE the pact (AL-21 means it can only
# be pre-alliance history). It lowers patience; it never triggers a walk-out on its own.
const ALLY_GRUDGE_BALANCED: float = 0.8      # holds a grudge
const ALLY_GRUDGE_FORTRESS: float = 0.88     # slower to act, but it does not forget
const ALLY_GRUDGE_ECONOMY: float = 0.92      # counts ledgers, not slights
const ALLY_LEAD_BAR_FLOOR: float = 1.1       # a discount may not turn "bigger at all" into a reason
# ROOM_BAR: how many free stars within reach a persona insists on before the pact counts as a wall.
const ALLY_ROOM_BAR_ECONOMY: int = 1         # growth is its purpose; one star left is already too few
const ALLY_ROOM_BAR_DEFAULT: int = 0

# FUT-49 / ToDo #152 — how long an attack bars an alliance with its author.
#
# `attacker_history` only ever counted up and was never forgiven, and the ENTRY read it as an absolute
# veto while the EXIT read it as a discount (`ALLY_GRUDGE_*`). Measured over 120 games, the share of
# candidate checks refused for "this player attacked me once" runs 5.6 % in turns 1-10 and 95.2 % in turns
# 71-80: the door closes monotonically and never reopens. A bloc needs an existing pact PLUS a third
# applicant, so it can only arise late — exactly when nobody is eligible any more (ToDo #152).
#
# The split this restores is the one the heuristic's own test already spells out: a partner who attacked
# before the pact LOWERS THE BAR, it does not bar the pact, "and a former enemy is exactly who a pact is
# most worth having with". So RECENCY vetoes and MEMORY discounts. Counted down as a TTL like
# `damaged_systems`, which is why no turn number is needed.
const ALLY_ATTACK_VETO_TURNS: int = 10

# FUT-49 / ToDo #139 — how long a REFUSAL bars the refused party from asking again (AL-91).
#
# ⚠ Deliberately shorter than `ALLIANCE_COOLDOWN_TURNS`: walking out of a standing pact is a breach of
# something that existed, declining an offer is not. It only has to be long enough that "ask again next
# turn, and every turn after that" stops being free — measured, a rejection is the COMMONEST outcome in
# the diplomacy path (4276 cancellations against 3093 expiries), so this is not a corner case.
const ALLIANCE_REJECT_COOLDOWN_TURNS: int = 5
# ...and how long the refusal stays SAYABLE at the option afterwards (ToDo #139, AL-91).
#
# ⚠ Two bounds, and both matter. It must be LONGER than the cooldown above, or the mark would never be
# seen at all — the option is hidden for those turns. And it must LAPSE: `refused_by` accumulates and
# never forgets, so an unbounded mark would sit on every candidate by the late game, which is precisely
# the wallpaper #120/#123 measured as inert (pressure standing on 80 % of pact-turns moved the
# termination rate by nothing). Ten turns of visibility after the door reopens.
const ALLY_REFUSAL_MEMORY_TURNS: int = 15

# FUT-49 §7.7 Weg 1 / ToDo #172 — wie viel der eigenen Streitmacht die Heuristik für einen Pakt HERGIBT.
#
# ⚠ AI-70 lehnte bisher JEDE Zahlung ab, in beide Richtungen, mit der Begründung, die KI beherrsche die
# Lieferlogistik nicht. Das stimmt seit langem nicht mehr: `_auto_alliance_logistics()` gibt es in beiden
# Maschinen, läuft VOR dem Zustimmen und **klemmt** die Zahlung auf das, was das reichste eigene System
# hergibt (`min(out_f, best.fighter_count)`) — sie kann gar nicht scheitern. Gemessen am gemischten Tisch
# (`docs/sim-runs/mixed-table-171`) verwarf die Regel damit **51,9 %** aller LLM-Angebote ohne Abwägung.
#
# Der Anteil bezieht sich auf die eigenen Schiffe. Bomber zählen wie in `_compute_known_strength` das
# 1,5-fache, damit ein Bomber nicht als ein Jäger durchgeht.
const ALLY_MAX_PAYMENT_SHARE: float = 0.2

# FUT-49 §7.8 / ToDo #169 — DER BLOCKDECKEL: ein Block gilt als übermächtig ab 1,3 × seiner eigenen
# Parität ODER ab diesem Anteil der Gesamtmacht, was zuerst kommt.
#
# ⚠ Warum überhaupt ein Deckel. V-08 misst einen Block gegen `1,3 × Blockgröße / Spielerzahl`. Bei vier
# Spielern liegt die Linie damit bei 32,5 % / 65 % / 97,5 % für 1/2/3 Mitglieder — ein Trio kann sie nicht
# erreichen, solange der Vierte lebt. Gemessen: der Blockterm ist in 50,2 % der Prüfungen der bindende,
# hebt ein Mitglied aber nur in 2,5 % über die Linie, bei Blockgröße 3 in **1 von 444**. Die Regel
# existierte und feuerte nie.
#
# ⚠ Warum ABSOLUT und nicht an der Siegschwelle. Der erste Entwurf koppelte ihn an sie („Sieg und
# Rebellion müssen dieselbe Antwort geben", §7.1). Bei 50 % gegen dom60 ist die Kopplung ohnehin gelöst —
# der Block wird gefährdet, BEVOR er gewinnen könnte. Und die übrige Aufstandsmechanik kennt die
# Siegbedingung nicht: `REBELLION_DOMINANCE_FACTOR` ist absolut, die Linie eines Einzelspielers ist unter
# dom60, dom75 und Conquest dieselbe. Ein Deckel, der die Siegbedingung kennt, wäre der Fremdkörper.
#
# 0,50 gewählt aus der gemessenen Kurve (`docs/sim-runs/bloc-revolt-169`, sechs Arme à 800 Spiele): bei
# 0,45 erreichen die Zeitabläufe den Kontrollarm ohne Diplomatie, ab da trägt Diplomatie nichts mehr bei.
# 0,50 ist zugleich exakt der faire Anteil eines PAARES bei vier Spielern — ein Paar mit fairem Anteil
# steht damit genau AUF der Linie, ein Trio mit fairem Anteil (75 %) deutlich darüber.
const REBELLION_BLOC_CAP_SHARE: float = 0.50

# FUT-49 §7.8 / ToDo #169 — a bloc is over-mighty at 1.3x ITS OWN parity **or** at the winning share,
# whichever comes first.
#
# ⚠ V-08 had only the first half, and with few players the second was missing where it matters most.
# "1.3x parity" is a share of `size / player_count`, so the line sits at 32.5 % of all power for a lone
# player, 65 % for a pair and **97.5 % for a trio in a four-player game** — above which no trio can
# reach. Measured over 100 games: the bloc term binds in 50.2 % of checks but crosses the revolt line by
# itself in 2.5 %, and at bloc size 3 in **1 of 444**. So allying could no longer RELIEVE pressure (the
# `maxf`), but a large bloc was never what a galaxy revolts against.
#
# ⚠ The naive repair — lowering parity below `size / player_count` — is worse: at half-linear scaling a
# PAIR would cross at 48.75 % of the map while its fair share is 50 %, so every alliance would stand
# under revolt pressure from the day it is signed.
#
# The cap ties the two rules that FUT-49 §7.1 says must agree: if a bloc's combined production above the
# victory share WINS the game, a bloc at that share is exactly the one the rest of the table should be
# able to push back against. Without a share-based victory condition (conquest) there is no such number
# and the rule falls back to 1.3x parity alone.

# FUT-49 / ToDo #158 — THE WINNING SHARE, as a number instead of a conditional expression repeated in
# five places. `AllianceRules.victory_share()` is the only thing that should read these.
#
# ⚠ The share is of PRODUCTION over ALL map systems, neutral and rebel included — that is what
# `main._victory_result()` divides by, and any other basis quotes the threshold in the wrong unit.
const VICTORY_SHARE_DOM60: float = 0.60
const VICTORY_SHARE_DOM75: float = 0.75

# FUT-49 / ToDo #158 — the ENDGAME betrayal bars of AL-62, in STRENGTH (fighters), and the last two
# persona thresholds of the alliance logic that #151 left as literals inside `_terminate_grievance_reasons`.
# Deliberately NOT the same symbols as `ALLY_LEAD_BAR_*`: those ask "has my ally outgrown me, in systems",
# these ask "am I far enough ahead of my ally to beat them". ECONOMY's 1.6 matching its lead bar is a
# coincidence of value, and a shared symbol would freeze that coincidence into a rule.
const ALLY_BETRAY_LEAD_BALANCED: float = 1.3   # readily, once moderately ahead
const ALLY_BETRAY_LEAD_ECONOMY: float = 1.6    # pragmatic — only when clearly dominant
# FORTRESS has none: it breaks only the terminal 1v1 deadlock, never opportunistically (AL-69).

# FUT-49 / ToDo #158 — the two magnitudes the LLM break-pressure block uses to decide that something is
# WORTH SAYING. They are prompt-side saliency thresholds, not game rules, but they were literals sitting
# next to a persona ladder that #151 had already named, which is precisely how the 1.25 in the prompt and
# `ALLY_LEAD_BAR_BALANCED` became two numbers that merely happened to agree.
const ALLY_LEAD_GAP_STEP: float = 0.25         # a widening of the gap this large is news on its own

# FUT-49 / ToDo #159 — the two guards that turn "bigger than me" into "OUTGROWING me" (AL-84).
# See AiController._lead_is_real for the measurements behind both numbers.
const ALLY_LEAD_MIN_GAP: int = 2               # ...and it must be a real lead, not a ratio at denominator 2
# ⚠ Same value as ALLY_LEAD_GAP_STEP and deliberately NOT the same symbol: that one is a widening within
# ONE turn, told to the LLM as news; this one is growth since the pact was signed. Two windows, and a
# shared symbol would freeze their agreement into a rule nobody chose.
const ALLY_LEAD_GROWTH_STEP: float = 0.25      # how far the lead must widen SINCE signature to count
const ALLY_PACT_AGE_MENTION_TURNS: int = 8     # below this the pact's age sets no scale worth stating

const CHAT_RECIPIENT_BLOC: int = -3

const PROTOCOL_VERSION: int = 14  # v14: pacts carry two TELEMETRY LEVELS (FUT-49 Stufe 5, AL-101/104)
                                 #      — `telemetry_a`/`telemetry_b` ride in the negotiation terms and
                                 #      decide allied VISION. A mismatch is silent in the worst way: an
                                 #      old client sends no levels and signs the default without knowing
                                 #      it granted full sight; an old server drops the levels a new
                                 #      client set, and the resulting pact looks completely normal.
                                 # v13: pacts have a TERM (FUT-49 Stufe 4, AL-94) — `term_rounds` rides
                                 #      in the negotiation terms and `expires_turn` in the personalised
                                 #      alliance shape. An old client would send no term (silently
                                 #      getting the default) and, worse, would never show that a pact it
                                 #      holds is about to end by itself.
                                 # v12: `alliance_candidate_blocs` (ToDo #164) — the offer form now
                                 #      states how many players a candidate would bind, which only the
                                 #      server can know (the personalised alliance shape drops
                                 #      player_a/player_b, AL-30/#56). An old client would show a bare
                                 #      name list and commit to a three-way pact unwarned.
                                 # v11: only UNALLIED players may be admitted (ToDo #131) — the
                                 #      wire shape is unchanged, but an old client would offer a
                                 #      bloc-to-bloc merge the server now refuses
                                 # v10: ruleset key `blocs` (ToDo #126) — the serialised ruleset
                                 #     grew a key, and an old client would silently play a different
                                 #     rule (pairwise vs blocs) rather than fail
                                 # v9: the bloc's collective acts (FUT-49 Stufe 3′f/3′g) —
                                 #     `bloc_motion` / `bloc_motion_vote` client messages and a
                                 #     `bloc_motions` array in the state, filtered to the motions this
                                 #     player may vote on. Also the bloc chat recipient -3 (CH-30)
                                 # v8: an admission is a GROUP of bilateral negotiations forming
                                 #     together (FUT-49 §7.10). A negotiation record carries
                                 #     `group_total` and `group_settled` instead of v7's consent
                                 #     fields; the server still supplies them, because the
                                 #     personalised alliance shape drops player_a/player_b (#56) and a
                                 #     client cannot see the admission's other pairs
                                 # v7: consent fields for the (superseded) bloc-consent model
                                 # v6: lobby_state carries `llm_available` — the server says whether
                                 #     it can reach a model, so the lobby only offers LLM slots that
                                 #     will really be LLM slots (LM-87)
                                 # v5: combat and rebellion reports carry `new_owner_id`, the star's
                                 #     owner AFTER the stage, for the territorial tally (SC-24)
                                 # v4: the rebellion report carries `rebellion_defectors`, without
                                 #     which a revolt's own deserters cannot be told from the
                                 #     locals who rose up (SC-23)
                                 # v3: combat reports carry the opponent's id (shield_owner_ids,
                                 #     crosser_id) for the per-opponent balance (SC-21)
                                 # v2: added ping/pong heartbeat messages


## Get the travel speed for a fleet based on composition.
## FUT-38: a carrier ferries bombers at fighter speed (no bomber speed penalty).
static func get_fleet_speed(fighter_count: int, bomber_count: int, carrier_count: int = 0) -> float:
	if carrier_count > 0:
		return FIGHTER_SPEED
	if bomber_count > 0:
		return BOMBER_SPEED
	return FIGHTER_SPEED
