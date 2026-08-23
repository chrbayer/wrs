extends Node2D

## Main game controller

signal turn_ended
signal game_over(winner_id: int, ally_id: int)  # FUT-44: ally_id = shared-victory partner or -1

# Game configuration
var player_count: int = 2
var system_count: int = 20
var current_turn: int = 1
var current_player: int = 0
# FUT-45: SP hotseat turn order for a round — HUMAN players first, then AI players. So a human never waits
# on a slow (LLM) AI ahead of them in slot order; the AI turns are prefetched in parallel during the humans'
# turns and apply quickly once the humans are done. All-AI (sim) → order == slot order (no change). MP/sim
# drive their own loops and don't use this.
var _round_order: Array[int] = []
var _round_pos: int = 0

# Game settings (FUT-06)
var game_galaxy_size: String = "medium"
var game_defender_bonus: float = Combat.DEFENDER_BONUS
var _sp_combat_mode: String = "standard"  # mirrors game_defender_bonus as a string for persistence
var game_fow_enabled: bool = true
var game_victory_condition: String = "conquest"
var game_rebels_enabled: bool = true
var game_marauders_enabled: bool = true
var game_contested_enabled: bool = false
# FUT-45 P3: optional-module toggles (default on = FULL). Fed into game_ruleset by _finalize_ruleset and
# read (as game_ruleset.<module>) at the UI / order / apply gating points so a disabled module vanishes
# from the human UI, the AI prompt (P2), the heuristic and the engine alike.
var game_diplomacy_enabled: bool = true
var game_stations_enabled: bool = true
var game_shields_enabled: bool = true
var game_raid_enabled: bool = true
# FUT-45 P4: human-only modules (patrols/intercept/carrier). Carrier ⇒ Intercept (RPS balance) enforced by
# Ruleset.normalize and mirrored in _select_carriers.
var game_patrols_enabled: bool = true
var game_intercept_enabled: bool = true
var game_carriers_enabled: bool = true
# FUT-44: allied victory — when true, an alliance whose COMBINED production reaches the dom threshold
# (or the last two survivors under conquest, if allied) win TOGETHER. A solo win is still checked first
# and ranks higher. Default false = classic solo-only victory.
var game_allied_victory: bool = false
# FUT-45 P0: canonical module-toggle config for the running game. Built at game start/load from the settings
# above (see _finalize_ruleset); the legacy game_*_enabled bools stay the engine read-path for now, later
# phases migrate reads to this and gate the not-yet-toggled modules. Default = FULL (no behaviour change).
var game_ruleset: Ruleset = Ruleset.new()
# FUT-44: set by _show_game_over to the shared-victory partner (or -1). Read server-side by
# GameSession._on_game_over for MP logging, since the game_over signal only carries winner_id.
var game_over_ally_id: int = -1
var game_over_ally_ids: Array = []   # FUT-49 Stufe 3b: every co-winner, not just the first
var game_started: bool = false
var game_ended: bool = false
var ai_paused: bool = false
## FUT-22: when true, suppress all UI rendering and auto-AI turns (server headless mode)
var server_mode: bool = false
## FUT-22: active network backend; nil = single-player / hot-seat
var _network_backend: NetworkGameBackend = null
## FUT-22: per-player reconnect countdown for waiting screen display (player_id -> seconds remaining)
var _reconnect_countdowns: Dictionary = {}
## FUT-22: dominance ratio received from server (server has full state; -2.0 = not yet received)
var _server_dominance: float = -2.0
## FUT-22: ids of players still missing from current turn (for label refresh)
var _waiting_missing_ids: Array[int] = []
## FUT-22: game code of the active multiplayer session (for token cleanup on game_over)
var _mp_game_code: String = ""
## FUT-28: slow mode state for the active multiplayer game
var _mp_slow_mode: bool = false
var _mp_orders_submitted: bool = false  # true after local player submitted in slow mode
var _mp_deadline_unix: float = 0.0      # Unix timestamp of turn deadline (0 = not set)
var _mp_deadline_tick: float = 0.0      # countdown timer for turn_label deadline display
## #54: true from the moment the local player submits in NORMAL (non-slow) MP mode until the new
## round's state arrives. Unlike the old full-screen transition_screen wait, the board stays visible
## and read-only interactions (select/info, chat, diplomacy) keep working — see _map_actions_blocked().
var _mp_waiting_lock: bool = false

## FUT-32: game logging (SP only; default off; enabled via settings)
var _game_seed: int = 0
var _seed_input: LineEdit = null   # optional seed entry on the setup screen
var _seed_label: Label = null      # in-game seed display (TopBar)
var _game_logger: GameLogger = GameLogger.new()

# Game state
var players: Array[Player] = []
var systems: Array[StarSystem] = []
var fleets_in_transit: Array[Fleet] = []
var selected_system: StarSystem = null

# UI-01b: timing-based right double-click detection (Send Max). Track the last right-clicked
# target and time; a second right-click on the same star within RIGHT_DOUBLE_CLICK_MS is a double.
var _last_rmb_ms: int = 0
var _last_rmb_target_id: int = -1

# Scenes
var star_system_scene: PackedScene = preload("res://scenes/star_system.tscn")

# UI references
@onready var hud: CanvasLayer = $HUD
@onready var top_bar: HBoxContainer = $HUD/TopBar
@onready var bottom_bar: HBoxContainer = $HUD/BottomBar
@onready var map_container: Node2D = $MapContainer
@onready var systems_container: Node2D = $MapContainer/SystemsContainer
@onready var turn_label: Label = $HUD/TopBar/TurnLabel
@onready var player_label: Label = $HUD/TopBar/PlayerLabel
@onready var star_count_label: Label = $HUD/TopBar/StarCountLabel
@onready var ship_count_label: Label = $HUD/TopBar/ShipCountLabel
@onready var production_label: Label = $HUD/TopBar/ProductionLabel
@onready var dominance_label: Label = $HUD/TopBar/DominanceLabel
@onready var end_turn_button: Button = $HUD/TopBar/EndTurnButton
@onready var fleet_info_label: Label = $HUD/BottomBar/FleetInfoLabel
@onready var system_info_label: Label = $HUD/BottomBar/SystemInfoLabel
@onready var send_panel: Panel = $HUD/SendPanel
@onready var fighter_slider: HSlider = $HUD/SendPanel/VBox/FighterSlider
@onready var bomber_slider: HSlider = $HUD/SendPanel/VBox/BomberSlider
var raid_check: CheckBox = null  # FUT-42: "Raid" toggle, created programmatically in _ready
# FUT-38: carrier send controls (created programmatically in _ready)
var carrier_label: Label = null
var carrier_slider: HSlider = null
var escort_label: Label = null
var escort_slider: HSlider = null
@onready var send_count_label: Label = $HUD/SendPanel/VBox/CountLabel
@onready var send_button: Button = $HUD/SendPanel/VBox/SendButtonContainer/SendButton
@onready var send_max_button: Button = $HUD/SendPanel/VBox/SendButtonContainer/SendMaxButton
@onready var send_all_button: Button = $HUD/SendPanel/VBox/SendButtonContainer/SendAllButton
@onready var cancel_button: Button = $HUD/SendPanel/VBox/CancelButton

# Production action panel
@onready var action_panel: Panel = $HUD/ActionPanel
@onready var produce_fighters_btn: Button = $HUD/ActionPanel/VBox/ProduceFightersBtn
@onready var produce_bombers_btn: Button = $HUD/ActionPanel/VBox/ProduceBombersBtn
@onready var upgrade_btn: Button = $HUD/ActionPanel/VBox/UpgradeBtn
@onready var build_battery_btn: Button = $HUD/ActionPanel/VBox/BuildBatteryBtn
@onready var activate_shield_btn: Button = $HUD/ActionPanel/VBox/ActivateShieldBtn
@onready var patrol_btn: Button = $HUD/ActionPanel/VBox/PatrolBtn
@onready var cancel_patrol_btn: Button = $HUD/ActionPanel/VBox/CancelPatrolBtn
@onready var intercept_btn: Button = $HUD/ActionPanel/VBox/InterceptBtn
@onready var park_carrier_btn: Button = $HUD/ActionPanel/VBox/ParkCarrierBtn
@onready var gift_fleet_btn: Button = $HUD/ActionPanel/VBox/GiftFleetBtn
@onready var action_close_btn: Button = $HUD/ActionPanel/VBox/CloseBtn

# Patrol overlay (drawn above stars, z_index=5)
@onready var _patrol_overlay: Node2D = $MapContainer/PatrolOverlay
# Blip overlay (drawn above patrol elements, z_index=10)
@onready var _blip_overlay: Node2D = $MapContainer/BlipOverlay
# Per-frame overlay redraw latches: true while the overlay had animated/dynamic content last frame,
# so we can issue one final clear-redraw when it goes empty, then stop redrawing (CPU idle). See _process.
var _blip_overlay_active: bool = false
var _patrol_overlay_active: bool = false

# Patrol panel
@onready var patrol_panel: Panel = $HUD/PatrolPanel
@onready var patrol_fighter_slider: HSlider = $HUD/PatrolPanel/VBox/PatrolFighterSlider
@onready var patrol_bomber_slider: HSlider = $HUD/PatrolPanel/VBox/PatrolBomberSlider
@onready var patrol_count_label: Label = $HUD/PatrolPanel/VBox/PatrolCountLabel
@onready var patrol_bomber_info_label: Label = $HUD/PatrolPanel/VBox/PatrolBomberInfoLabel
@onready var patrol_fighter_label: Label = $HUD/PatrolPanel/VBox/PatrolFighterLabel
@onready var patrol_bomber_label: Label = $HUD/PatrolPanel/VBox/PatrolBomberLabel
@onready var patrol_dist_label: Label = $HUD/PatrolPanel/VBox/PatrolDistLabel
@onready var patrol_cyclic_check: CheckBox = $HUD/PatrolPanel/VBox/PatrolCyclicCheck
@onready var patrol_confirm_btn: Button = $HUD/PatrolPanel/VBox/PatrolButtonContainer/PatrolConfirmBtn
@onready var patrol_cancel_btn: Button = $HUD/PatrolPanel/VBox/PatrolButtonContainer/PatrolCancelBtn

# Intercept panel
@onready var intercept_panel: Panel = $HUD/InterceptPanel
@onready var intercept_fighter_label: Label = $HUD/InterceptPanel/VBox/InterceptFighterLabel
@onready var intercept_fighter_slider: HSlider = $HUD/InterceptPanel/VBox/InterceptFighterSlider
@onready var intercept_bomber_label: Label = $HUD/InterceptPanel/VBox/InterceptBomberLabel
@onready var intercept_bomber_slider: HSlider = $HUD/InterceptPanel/VBox/InterceptBomberSlider
@onready var intercept_count_label: Label = $HUD/InterceptPanel/VBox/InterceptCountLabel
@onready var intercept_dist_label: Label = $HUD/InterceptPanel/VBox/InterceptDistLabel
@onready var intercept_confirm_btn: Button = $HUD/InterceptPanel/VBox/InterceptButtonContainer/InterceptConfirmBtn
@onready var intercept_cancel_btn: Button = $HUD/InterceptPanel/VBox/InterceptButtonContainer/InterceptCancelBtn

# Station UI
@onready var build_station_btn: Button = $HUD/TopBar/BuildStationButton
@onready var station_action_panel: Panel = $HUD/StationActionPanel
@onready var station_battery_btn: Button = $HUD/StationActionPanel/VBox/BuildBatteryBtn
@onready var station_shield_btn: Button = $HUD/StationActionPanel/VBox/ActivateShieldBtn
var station_carrier_btn: Button = null  # FUT-38: "Build Carrier" button, created in _ready
@onready var station_close_btn: Button = $HUD/StationActionPanel/VBox/CloseBtn
@onready var station_title_label: Label = $HUD/StationActionPanel/VBox/TitleLabel

# Player transition screen (in separate CanvasLayer to avoid rendering issues)
@onready var transition_screen: Control = $TransitionLayer/TransitionScreen
@onready var transition_label: Label = $TransitionLayer/TransitionScreen/TransitionLabel
@onready var continue_button: Button = $TransitionLayer/TransitionScreen/ContinueButton

# Setup screen
@onready var setup_screen: Panel = $HUD/SetupScreen
@onready var player_count_option: OptionButton = $HUD/SetupScreen/Scroll/VBox/PlayerCountRow/PlayerCountOption
@onready var player_config_container: VBoxContainer = $HUD/SetupScreen/Scroll/VBox/PlayerConfigContainer
@onready var start_game_button: Button = $HUD/SetupScreen/Scroll/VBox/StartGameButton

# Game Options buttons (FUT-06)
@onready var galaxy_s_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/GalaxyRow/GalaxySBtn
@onready var galaxy_m_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/GalaxyRow/GalaxyMBtn
@onready var galaxy_l_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/GalaxyRow/GalaxyLBtn
@onready var combat_a_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/CombatRow/CombatABtn
@onready var combat_s_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/CombatRow/CombatSBtn
@onready var combat_d_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/CombatRow/CombatDBtn
@onready var fow_on_btn:   Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/WorldGrid/FowRow/FowOnBtn
@onready var fow_off_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/WorldGrid/FowRow/FowOffBtn
@onready var victory_conq_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/VictoryRow/VictoryConqBtn
@onready var victory_d75_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/VictoryRow/VictoryD75Btn
@onready var victory_d60_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/VictoryRow/VictoryD60Btn
@onready var rebels_on_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/WorldGrid/RebelsRow/RebelsOnBtn
@onready var rebels_off_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/WorldGrid/RebelsRow/RebelsOffBtn
@onready var marauders_on_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/WorldGrid/MaraudersRow/MaraudersOnBtn
@onready var marauders_off_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/WorldGrid/MaraudersRow/MaraudersOffBtn
@onready var contested_on_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/WorldGrid/ConquestRow/ConquestOnBtn
@onready var contested_off_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/WorldGrid/ConquestRow/ConquestOffBtn
# FUT-45 P3: optional-module toggles
@onready var diplomacy_on_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/DiploGrid/DiplomacyRow/DiplomacyOnBtn
@onready var diplomacy_off_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/DiploGrid/DiplomacyRow/DiplomacyOffBtn
@onready var stations_on_btn:   Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/TacticalGrid/StationsRow/StationsOnBtn
@onready var stations_off_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/TacticalGrid/StationsRow/StationsOffBtn
@onready var shields_on_btn:    Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/TacticalGrid/ShieldsRow/ShieldsOnBtn
@onready var shields_off_btn:   Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/TacticalGrid/ShieldsRow/ShieldsOffBtn
@onready var raid_on_btn:       Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/TacticalGrid/RaidRow/RaidOnBtn
@onready var raid_off_btn:      Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/TacticalGrid/RaidRow/RaidOffBtn
@onready var patrols_on_btn:    Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/TacticalGrid/PatrolsRow/PatrolsOnBtn
@onready var patrols_off_btn:   Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/TacticalGrid/PatrolsRow/PatrolsOffBtn
@onready var intercept_on_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/TacticalGrid/InterceptRow/InterceptOnBtn
@onready var intercept_off_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/TacticalGrid/InterceptRow/InterceptOffBtn
@onready var carriers_on_btn:   Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/TacticalGrid/CarriersRow/CarriersOnBtn
@onready var carriers_off_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/TacticalGrid/CarriersRow/CarriersOffBtn
@onready var preset_option:     OptionButton = $HUD/SetupScreen/Scroll/VBox/GameOptions/PresetRow/PresetOption
@onready var allied_victory_on_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/DiploGrid/AlliedVictoryRow/AlliedVictoryOnBtn
@onready var allied_victory_off_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/DiploGrid/AlliedVictoryRow/AlliedVictoryOffBtn
@onready var multiplayer_button: Button = $HUD/SetupScreen/Scroll/VBox/MultiplayerButton
@onready var load_game_button: Button = $HUD/SetupScreen/Scroll/VBox/LoadGameButton
@onready var version_label: Label = $HUD/SetupScreen/Scroll/VBox/VersionLabel
@onready var save_button: Button = $HUD/TopBar/SaveButton

# Combat report screen
@onready var combat_report_screen: Panel = $HUD/CombatReportScreen
@onready var combat_report_title: Label = $HUD/CombatReportScreen/VBox/TitleLabel
@onready var report_label: Label = $HUD/CombatReportScreen/VBox/ContentBox/ReportLabel
@onready var close_report_button: Button = $HUD/CombatReportScreen/VBox/ContentBox/CloseReportButton

# Game over screen
@onready var game_over_blocker: ColorRect = $HUD/GameOverBlocker
@onready var game_over_screen: Panel = $HUD/GameOverScreen
@onready var winner_label: Label = $HUD/GameOverScreen/VBox/WinnerLabel
@onready var restart_button: Button = $HUD/GameOverScreen/VBox/RestartButton
@onready var quit_button: Button = $HUD/GameOverScreen/VBox/QuitButton

# Help screen
# FUT-48: statistics screen, built in code on first use (see _ensure_stats_screen)
## FUT-48 stage 2: per-player series of what THIS player knew, one entry per round.
## Client-local by design — never sent, so reconnect gaps stay gaps (see _record_stats_history).
var _stats_history: Dictionary = {}
const STATS_HISTORY_MAX := 500
## SC-26: the statistics dialog is sized as a FRACTION of the window, not in fixed pixels — it used
## to inherit the help screen's ±460/±295 offsets and stayed 920×590 however much room there was,
## which left each of the four curves 74 px tall. The caps keep it from becoming a wall of empty
## panel on a very large display.
const STATS_DIALOG_FRACTION := 0.88
const STATS_DIALOG_MAX := Vector2(1700.0, 1000.0)
const STATS_DIALOG_MIN := Vector2(760.0, 520.0)
## UI-41: the help screen uses the statistics screen's type sizes — same kind of screen, same needs.
const HELP_CHAPTER_FS := 22
const HELP_TEXT_FS := 19
const HELP_CHAPTER_COL_W := 210
## Share of the dialog height the curves get; the chapter text scrolls underneath them.
const STATS_CHART_HEIGHT_FRACTION := 0.62
## Font sizes drawn inside the chart (the surrounding Controls carry theme overrides instead).
const STATS_CHART_TITLE_FS := 15
const STATS_CHART_AXIS_FS := 13
## SC-25a: how close to the drawn crosshair a click has to be to CLEAR it. A round covers ~60 px on a
## wide dialog, so "tap the same round again" cleared the selection on a click the player experienced
## as a new spot. Clearing is now aimed at the line itself; everything else simply selects.
const STATS_PICK_CLEAR_PX := 8.0
## PERF-02 / SC-25b: the canvas is scaled (`stretch/mode = canvas_items`, design 1920×1080), so on
## any smaller window a 1.0-wide line is THINNER THAN A DEVICE PIXEL — 0.67 of one at 1280×720 —
## and whether it survives rasterisation depends on where it falls in the pixel grid. That is fixed
## per x position, which is why single rounds appeared to have no crosshair at all, however often
## they were clicked. Line widths are therefore requested in DEVICE pixels.
## Widths and dot sizes go through `DrawScale`, which turns them into real pixels (SC-25b).
## FUT-48 §4.4: cumulative losses/kills per player, attributed from the reports they receive.
var _stats_combat: Dictionary = {}
## SC-21: the same tally split by opponent — {player_id: {foe_id: {losses_f, ...}}}. Foe ids are
## owner ids where one exists (players, -1 neutral, -2 marauders) plus STATS_FOE_REBELS/_UNKNOWN.
var _stats_combat_foes: Dictionary = {}
## SC-24: the TERRITORIAL counterpart — {player_id: {"taken": {foe_id: n}, "lost": {foe_id: n}}},
## counting stars, not ships, in the same buckets. Gross, not net: a star taken and lost again shows
## in both rows, which is the point — the net figure is the system count in the economy chapter.
var _stats_territory: Dictionary = {}
## SC-25: the round picked in the history chart, as a TURN number (-1 = none). Client-local and not
## saved: it is a reading aid for the open screen, not game state.
var _stats_selected_turn: int = -1
var _stats_combat_done: Dictionary = {}   # player_id -> last turn already counted
var _stats_button: Button = null
var _stats_screen: Panel = null
var _stats_title_label: Label = null
var _stats_chapter_list: VBoxContainer = null
var _stats_text_label: Label = null
var _stats_chart: Control = null
var _stats_close_btn: Button = null
var _stats_selected_chapter: String = "victory"
@onready var help_screen: Panel = $HUD/HelpScreen
@onready var help_title_label: Label = $HUD/HelpScreen/VBox/TitleLabel
@onready var help_chapter_list: VBoxContainer = $HUD/HelpScreen/VBox/ContentHBox/ChapterScroll/ChapterList
@onready var help_text_label: Label = $HUD/HelpScreen/VBox/ContentHBox/ContentScroll/HelpTextLabel
@onready var close_help_button: Button = $HUD/HelpScreen/VBox/CloseHelpButton
@onready var help_button: Button = $HUD/TopBar/RightButtons/HelpButton
@onready var quit_game_button: Button = $HUD/TopBar/RightButtons/QuitGameButton
@onready var quit_app_button: Button = $HUD/SetupScreen/Scroll/VBox/QuitAppButton
@onready var transition_quit_btn: Button = $TransitionLayer/TransitionScreen/QuitGameButton

# Order config panel
@onready var order_config_panel: Panel = $HUD/OrderConfigPanel
@onready var order_title_label: Label = $HUD/OrderConfigPanel/VBox/TitleLabel
@onready var fighter_garrison_label: Label = $HUD/OrderConfigPanel/VBox/FighterGarrisonLabel
@onready var fighter_garrison_slider: HSlider = $HUD/OrderConfigPanel/VBox/FighterGarrisonSlider
@onready var bomber_garrison_label: Label = $HUD/OrderConfigPanel/VBox/BomberGarrisonLabel
@onready var bomber_garrison_slider: HSlider = $HUD/OrderConfigPanel/VBox/BomberGarrisonSlider
@onready var order_info_label: Label = $HUD/OrderConfigPanel/VBox/OrderInfoLabel
@onready var split_send_button: Button = $HUD/OrderConfigPanel/VBox/SplitSendButton
@onready var save_order_button: Button = $HUD/OrderConfigPanel/VBox/ButtonContainer/SaveOrderButton
@onready var delete_order_button: Button = $HUD/OrderConfigPanel/VBox/ButtonContainer/DeleteOrderButton
@onready var cancel_order_button: Button = $HUD/OrderConfigPanel/VBox/ButtonContainer/CancelOrderButton
@onready var orders_button: Button = $HUD/TopBar/OrdersButton

# Chat panel (FUT-27 Phase 1)
@onready var chat_button: Button = $HUD/TopBar/RightButtons/ChatButton
@onready var chat_panel: Panel = $HUD/ChatPanel
@onready var chat_title_label: Label = $HUD/ChatPanel/VBox/TitleRow/TitleLabel
@onready var close_chat_button: Button = $HUD/ChatPanel/VBox/TitleRow/CloseChatButton
@onready var chat_recipient_label: Label = $HUD/ChatPanel/VBox/RecipientRow/RecipientLabel
@onready var chat_recipient_buttons: HFlowContainer = $HUD/ChatPanel/VBox/RecipientRow/RecipientButtons
@onready var chat_message_scroll: ScrollContainer = $HUD/ChatPanel/VBox/MessageScroll
@onready var chat_message_list: VBoxContainer = $HUD/ChatPanel/VBox/MessageScroll/MessageList
@onready var chat_anon_row: HBoxContainer = $HUD/ChatPanel/VBox/AnonRow
@onready var chat_anon_check: Button = $HUD/ChatPanel/VBox/AnonRow/AnonCheckBox
@onready var chat_input: LineEdit = $HUD/ChatPanel/VBox/InputRow/MessageInput
@onready var chat_char_count_label: Label = $HUD/ChatPanel/VBox/InputRow/CharCountLabel
@onready var chat_send_btn: Button = $HUD/ChatPanel/VBox/InputRow/SendMsgButton

# Diplomacy panel (FUT-29)
@onready var diplomacy_button: Button = $HUD/TopBar/RightButtons/DiplomacyButton
@onready var diplomacy_panel: Panel = $HUD/DiplomacyPanel
@onready var diplomacy_content: VBoxContainer = $HUD/DiplomacyPanel/Scroll/VBox

# Send fleet state
var send_source_system: StarSystem = null
var send_target_system: StarSystem = null
# FUT-38: park-carrier send — reuses the send panel with a free-space hold point instead of a target.
var send_is_park: bool = false
var send_park_point: Vector2 = Vector2.ZERO
# FUT-38: reload send — fighters from a system to a held carrier (loads as cargo on arrival).
var send_is_reload: bool = false
var send_reload_carrier: Fleet = null
var show_fleet_arrow: bool = false

# Chat state (FUT-27)
var _chat_messages: Array[Dictionary] = []
var _chat_has_unread: bool = false
var _chat_selected_recipient: int = -2  # -2 = Global, >=0 = player_id
const CHAT_MAX_LENGTH: int = 300
# FUT-37 chat dedup: minimum shared consecutive-word run for a near-duplicate drop (see _chat_is_duplicate).
const CHAT_DUP_MIN_RUN: int = 6

# FUT-47: relationship ledger — persistent, engine-tracked hard facts of how players have treated each
# other, so the LLM's grudge/reputation prompting (llm_prompt_builder REPUTATION & GRUDGES) survives past
# the 12-message chat window. _relations[aggressor_id][victim_id] = {attacks, systems_taken, betrayals
# (Array of turns), gifts, last_turn}. Global (all pairs); perspectived per player only at prompt build.
var _relations: Dictionary = {}

# Alliance / Diplomacy state (FUT-29)
var alliances: Array = []             # Array of alliance dicts (shared game state)
# ToDo #132 — the turn on which a bloc first held EVERY surviving player, or -1. Not derivable after the
# fact: it can arrive either by a pact forming (then the hold covers it) or by an elimination (then
# nothing about the bloc changed at all), and the second case has no other trace. Serialised with the
# game so it survives save/load and the wire; -1 means "not total".
var _total_bloc_since: int = -1
var _total_bloc_notified: bool = false   # ToDo #132: the human dialog is shown once, not every turn
var alliance_negotiations: Array = [] # Array of negotiation dicts (hotseat or server snapshot)
## FUT-49 Stufe 3′f/3′g — collective acts of a bloc: {motion_id, kind, target, value, proposer,
## approved_by, expires_turn}. Deliberately ONE list for both kinds, because expulsion and the notice
## amendment have the same shape (one proposal, N approvals) and differ only in who votes and what
## carrying it does.
var bloc_motions: Array = []
var _next_motion_seq: int = 0
# MP only (protocol v7): whom the server says this player may still approach for a pact. Derived
# server-side because the personalised alliance shape has no player_a/player_b (#56), so a client cannot
# compute a bloc — see _state_for() in game_session.gd.
var _mp_alliance_candidates: Array = []
var _mp_candidate_blocs: Dictionary = {}   # ToDo #164: candidate id -> how many players a pact would bind
## MP only (protocol v9): the bloc motions this player may vote on, already filtered by the server —
## the client cannot derive the voters, since the personalised alliance shape has no player_a/player_b.
var _mp_bloc_motions: Array = []
var _next_neg_seq: int = 0            # Hotseat only: negotiation ID counter
var _next_alliance_seq: int = 0       # Hotseat only: alliance ID counter

# Marauder state (FUT-34)
var _next_marauder_turn: int = ShipTypes.MARAUDER_FIRST_ATTACK_TURN
var _marauder_held_systems: Dictionary = {}  # system_id (str key) -> turns_held (int)

# Contested systems (FUT-35)
var _contested_system_ids: Array[int] = []
var _next_contested_rotation_turn: int = 0
var _contested_pending_remove: int = -1
var _contested_pending_add: int = -1
var _contested_double_prod: Dictionary = {}   # str(system_id) -> turns_remaining (int)
var _contested_pvp_happened: Dictionary = {}  # str(system_id) -> true (had >= 1 PvP conquest)
var _diplomacy_panel_open: bool = false
var _diplomacy_notify: bool = false    # Highlight D-button on new events
var _unseen_neg_ids: Dictionary = {}   # neg_id/alliance_id -> true (unread)
var _diplo_offer_partner_id: int = -1  # Selected partner in new-offer form

# Arrow drawing constants
const ARROW_WIDTH: float = 3.0
const ARROW_HEAD_SIZE: float = 15.0
# Distinct colors for each travel time
const ARROW_COLORS: Array[Color] = [
	Color(0.0, 1.0, 1.0, 0.9),   # 1 turn: Cyan
	Color(0.0, 1.0, 0.3, 0.9),   # 2 turns: Green
	Color(1.0, 1.0, 0.0, 0.9),   # 3 turns: Yellow
	Color(1.0, 0.6, 0.0, 0.9),   # 4 turns: Orange
	Color(1.0, 0.2, 0.0, 0.9),   # 5+ turns: Red
]

# Fleet in-transit arrow constants
const FLEET_ARROW_WIDTH: float = 2.0
const FLEET_ARROW_HEAD_SIZE: float = 10.0
const FLEET_ARROW_ALPHA: float = 0.6


# Combat reports (player_id -> Array of {report: String, system_id: int})
var pending_combat_reports: Dictionary = {}
var current_report_index: int = 0
var combat_report_system: StarSystem = null
var combat_report_position: Vector2 = Vector2.ZERO
# Combat-report suspense (SP/hotseat): pre-combat star snapshots (system_id → {owner, fighters, bombers,
# is_rebel}) so a battle's outcome stays hidden on the map until the player pages to its report.
var _report_pre_snapshots: Dictionary = {}
var _report_suspense_active: bool = false
# Intercept markers that persist until their associated combat report is dismissed
var _pending_intercept_markers: Array = []  # [{pos, owner_id}]

# Destroyed station tombstones for loss reports (station_id -> {name, position})
var destroyed_stations: Dictionary = {}

# Fog of war memory (player_id -> {system_id -> {owner_id, fighter_count, bomber_count, battery_count, has_batteries}})
var system_memory: Dictionary = {}

# Remember last setup for restart
var last_setup_player_count: int = 0
var last_setup_configs: Array = []  # [{is_ai, tactic}, ...]
# True once the setup screen is fully built and interactive — gates _persist_setup so the programmatic
# _select_*/_rebuild during init/load don't save incomplete (or default) rows over the loaded config.
var _setup_persist_ready: bool = false

# Cached visibility overlay texture
var visibility_texture: ImageTexture = null
const VISIBILITY_COLOR = Color(0.3, 0.6, 1.0, 0.08)
# Map transform at the time the FoW/scan textures were generated —
# used to re-project them correctly after pan/zoom without regenerating.
var _fow_gen_zoom:   float   = 1.0
var _fow_gen_offset: Vector2 = Vector2.ZERO

# Cached enemy scan zone texture (for station placement mode)
var enemy_scan_texture: ImageTexture = null
const ENEMY_SCAN_COLOR = Color(1.0, 0.2, 0.2, 0.10)

# Shield lines (FUT-19)
var shield_lines: Array = []           # [{system_a: int, system_b: int, owner_id: int}]
var shield_activations: Array = []     # [{system_a: int, system_b: int, owner_id: int, progress: int}]
var shield_select_source: StarSystem = null  # Partner selection mode
var gift_fleet_mode: bool = false            # Phase 5: waiting for allied target selection
var shield_line_memory: Dictionary = {} # player_id -> Array of {system_a, system_b, owner_id}

# Space stations (FUT-20)
const STATION_CLICK_RADIUS: float = 20.0
const STATION_DIAMOND_SIZE: float = 12.0
var stations: Array = []               # Array of station Dictionaries
var station_placement_mode: bool = false
var next_station_id: int = 0
var selected_station_idx: int = -1     # Index into stations, -1 = none
var send_source_station_idx: int = -1  # Station as fleet source
var send_target_station_idx: int = -1  # Station as fleet target

# Standing orders (player_id -> Array of {source_id, target_id, fighter_garrison, bomber_garrison, split_send})
var standing_orders: Dictionary = {}

# FUT-46 hotseat simultaneity (H2): in a local multi-human game each human's per-turn actions are RECORDED
# here as MP-format order dicts (player_id -> Array of orders) in addition to being applied optimistically.
# At round resolution the start-of-round state is restored and all humans' queues are applied together via
# GameSession.apply_human_orders, so no human sees another's this-round moves. Empty/unused in SP-single & MP.
var _hotseat_orders: Dictionary = {}
# FUT-46 H3: serialized start-of-round snapshot (taken once per round) that is restored after each human's
# turn, so the next human sees the frozen start-of-round instead of the previous human's optimistic moves.
var _hotseat_snapshot: Dictionary = {}
var _hotseat_snapshot_turn: int = -1

# Radar blip memory (FUT-05): fleet_key -> {pos: Vector2, turn: int, size_hint: String, owner_id: int}
var _fleet_blip_memory: Dictionary = {}
# Server-side multi-player blip memory (FUT-05 Phase 3): player_id -> {fleet_key -> entry}
var _mp_blip_memory: Dictionary = {}
var _blip_tooltip_active: bool = false
var _blip_draw_happened: bool = true  # True until first apply; reset after each apply, set by _draw()


# Save / Load system (FUT-01)
const SAVE_SLOTS: Array[String] = ["autosave", "slot_1", "slot_2", "slot_3", "slot_4", "slot_5"]
const SAVE_SLOT_NAMES: Array[String] = ["autosave", "Slot 1", "Slot 2", "Slot 3", "Slot 4", "Slot 5"]
var _save_load_panel: Panel = null
var _save_load_title: Label = null
var _save_load_cancel_btn: Button = null
var _save_slot_buttons: Array[Button] = []
var _save_load_mode: String = ""  # "save" or "load"
var _quit_pending: bool = false   # true when save panel was opened from the exit dialog
# UI-39: what to do once the pending save finishes — "menu" or "quit". Empty when no exit is pending.
var _exit_pending_action: String = ""
var _exit_panel: Panel = null
var _bloc_total_panel: Panel = null   # ToDo #134
var _bloc_total_body_lbl: Label = null
var _exit_title_lbl: Label = null
var _exit_save_menu_btn: Button = null
var _exit_menu_btn: Button = null
var _exit_save_quit_btn: Button = null
var _exit_quit_btn: Button = null
var _exit_cancel_btn: Button = null
var order_mode: bool = false           # Order creation mode active
var order_mode_phase: int = 0          # 0=select source, 1=select target

# Patrol mode state (Phase 4d)
var patrol_mode: bool = false          # True while player is placing patrol waypoint
var patrol_source_system: StarSystem = null  # System from which patrol is dispatched
var patrol_waypoint_preview: Vector2 = Vector2.ZERO  # Mouse position preview
var hovered_patrol_fleet: Fleet = null   # Patrol fleet whose waypoint is under the mouse
var selected_patrol_fleet: Fleet = null  # Patrol fleet selected by single click (shows sensor circle)
var intercept_mode: bool = false
var intercept_source_system: StarSystem = null
var intercept_point_preview: Vector2 = Vector2.ZERO

# Park-carrier placement state (FUT-38)
var park_mode: bool = false                     # True while player is placing a carrier park point
var park_source_system: StarSystem = null       # System from which the carrier is parked
var park_point_preview: Vector2 = Vector2.ZERO  # Mouse position preview

# Parked-carrier interaction (FUT-38 slice 4): select a held carrier and re-task it.
var selected_parked_carrier: Fleet = null       # Held carrier selected by click (shows the carrier panel)
var park_retask_fleet: Fleet = null             # non-null while re-parking an existing held carrier
var carrier_dispatch_mode: int = 0              # 0 none, 1 send whole carrier→system, 2 launch fighters→system
var carrier_panel: Panel = null                 # Programmatic action panel for a selected parked carrier
var carrier_info_label: Label = null
var carrier_repark_btn: Button = null
var carrier_send_btn: Button = null
var carrier_launch_btn: Button = null
var carrier_close_btn: Button = null
var order_pending_source_id: int = -1
var selected_order_idx: int = -1       # Selected order arrow on map (-1=none)
var hovered_order_idx: int = -1        # Hovered order arrow on map (-1=none)
var order_editing_idx: int = -1        # Index of order being edited in config panel (-1=new)
var order_split_send: bool = true      # Split send toggle state (default: on)

# ── Touch input (FUT-23) ────────────────────────────────────────────────────
var _touch_mode: bool = false          # True when touchscreen detected
var _touch_ui_scaled: bool = false     # True after _apply_touch_ui_scaling() ran once
var _ui_scale_forced: float = -1.0     # test hook only, see _compute_ui_scale()
## UI-42: set the moment quitting starts, so every parked wait can unwind instead of leaking.
var _quitting: bool = false
## LM-87: is an inference endpoint reachable from HERE? -1 = not probed yet, 0 = no, 1 = yes. Drives
## whether the setup screen offers LLM opponents at all; in the browser it stays 0 (ToDo #89).
var _llm_available: int = -1
var _llm_setup_hint: Label = null       # LM-87: says why LLM slots are missing
var _name_dialog_target: LineEdit = null  # Target LineEdit for touch name-entry overlay
var _touch_handler: TouchHandler = null  # Gesture state machine (Phase 2+)
var _has_hw_keyboard: bool = false       # True after any real key event received

# ── Map pan / zoom (FUT-23 Phase 3) ─────────────────────────────────────────
const MAP_ZOOM_MIN: float = 0.25
const MAP_ZOOM_MAX: float = 4.0
const MAP_ZOOM_STEP: float = 0.1     # Mouse-wheel zoom step per tick
var _map_zoom: float   = 1.0
var _map_offset: Vector2 = Vector2.ZERO
var _pinch_prev_distance: float = 0.0  # reset by pinch_begin, updated by pinch_update
var _single_finger_pan: bool = false   # True while a 1-finger drag is panning the map

# AI turn delay timer
var ai_delay_timer: Timer = null
const AI_TURN_DELAY: float = 0.3

# Help screen
var help_language: String = "en"
var ui_language: String = "en"
var _help_selected_chapter: String = ""


func _t(key: String) -> String:
	return UiStrings.t(key)
## Help chapter texts are in HelpTexts.CHAPTERS_DE / HelpTexts.CHAPTERS_EN (scripts/help_texts.gd).





func _ready() -> void:
	# Redirect to the appropriate scene when started from source via --path.
	# Guard: only redirect when this node is the root scene (not when instantiated
	# as a child by simulation_runner.gd or a test harness).
	if get_parent() == get_tree().root:
		if "--sim" in OS.get_cmdline_user_args():
			get_tree().change_scene_to_file.call_deferred("res://scenes/simulation.tscn")
			return
		if "--server" in OS.get_cmdline_user_args():
			get_tree().change_scene_to_file.call_deferred("res://scenes/server.tscn")
			return
	# FUT-37: single-player may point LLM AI players at the inference server(s) via the SAME CLI flags the
	# MP server uses — --llm-endpoint / --llm-chat-endpoint (CLI > env > default). Local defaults are the
	# 2-slot layout :8001 (decisions) + :8002 (chat), so a purely local run needs NO flags, e.g. a remote
	# host is `wrs_linux -- --llm-endpoint=http://HOST:8001/v1/chat/completions`.
	LlmConfig.apply_cli_overrides(OS.get_cmdline_args() + OS.get_cmdline_user_args())
	# Auto-detect the localhost endpoints (fire-and-forget; done long before the first AI turn). Only the
	# real SP window probes — a sim/harness instantiates main as a child and must not spawn probes.
	if get_parent() == get_tree().root:
		LlmConfig.autodetect_endpoints(self)

	# Turn-based game: let the engine idle (redraw only on demand) so a static map costs almost no CPU.
	# Interactive client only — the headless MP server and the simulation runner (main instantiated as a
	# child, or launched --headless) must keep their normal loop cadence and are excluded here.
	if get_parent() == get_tree().root and DisplayServer.get_name() != "headless":
		OS.low_processor_usage_mode = true

	version_label.text = "v" + ShipTypes.GAME_VERSION
	get_tree().set_auto_accept_quit(false)
	_touch_mode = DisplayServer.is_touchscreen_available()
	if _touch_mode:
		_touch_handler = TouchHandler.new()
		add_child(_touch_handler)
		_touch_handler.tap.connect(_handle_touch_tap)
		_touch_handler.double_tap.connect(_handle_touch_double_tap)
		_touch_handler.long_press.connect(_handle_touch_long_press)
		_touch_handler.drag_begin.connect(_on_touch_drag_begin)
		_touch_handler.drag_delta.connect(_on_touch_drag_delta)
		_touch_handler.drag_end.connect(_on_touch_drag_end)
		_touch_handler.pinch_begin.connect(func(_c, d): _pinch_prev_distance = d)
		_touch_handler.pinch_update.connect(_on_pinch_update)
		_touch_handler.pinch_end.connect(func(): _pinch_prev_distance = 0.0)
		_touch_handler.two_finger_pan_delta.connect(_on_two_finger_pan)
	_setup_ui_connections()
	_create_save_load_ui()
	_create_quit_confirm_ui()
	_create_total_bloc_ui()
	_ensure_seed_ui()
	_load_language_pref()
	_apply_loaded_setup_to_ui()  # apply the just-loaded config to the toggles (MUST be after the load)
	_show_setup_screen()
	_refresh_ingame_texts()
	# Remove ScrollContainer's default gray background so it doesn't show through
	# the DiplomacyPanel's styled background.
	var _diplo_scroll := get_node_or_null("HUD/DiplomacyPanel/Scroll")
	if _diplo_scroll:
		_diplo_scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	if _touch_mode:
		_apply_touch_ui_scaling()
		# Re-fit after two frames so layout engine has processed scaled min-sizes
		_resize_setup_screen_after_scale.call_deferred()
		# CH-32: hide chat input row until virtual keyboard is confirmed (or HW keyboard detected).
		var _chat_ir := get_node_or_null("HUD/ChatPanel/VBox/InputRow")
		if _chat_ir:
			_chat_ir.visible = false
		# Wire up native virtual keyboard show/hide on chat input focus.
		chat_input.focus_entered.connect(func():
			if not _has_hw_keyboard:
				DisplayServer.virtual_keyboard_show(chat_input.text)
		)
		chat_input.focus_exited.connect(func():
			if not _has_hw_keyboard:
				DisplayServer.virtual_keyboard_hide()
		)


func _draw() -> void:
	_blip_draw_happened = true  # At least one draw occurred since last apply
	# Draw cached visibility overlay texture, reprojected for current pan/zoom.
	if visibility_texture and not transition_screen.visible and not setup_screen.visible and not game_over_screen.visible:
		var tex_zoom := _map_zoom / _fow_gen_zoom
		var tex_offset := _map_offset - _fow_gen_offset * tex_zoom
		draw_texture_rect(visibility_texture,
			Rect2(tex_offset, visibility_texture.get_size() * tex_zoom), false)

	# Universe boundary marker — orientation aid, shown on every platform
	if game_started and not setup_screen.visible:
		_draw_universe_border()

	# Draw shield lines after visibility overlay, before fleet arrow
	if game_started and not setup_screen.visible:
		_draw_shield_lines()
		StationController.draw_stations(self)
		_draw_contested_markers()
		if order_mode:
			_draw_standing_order_arrows()
			# Draw static preview arrow from source to target while config panel is open
			if order_config_panel.visible and order_pending_source_id >= 0:
				var src_pos = _get_entity_position(order_pending_source_id)
				var tgt_id: int = order_config_panel.get_meta("target_id", -1)
				var tgt_pos = _get_entity_position(tgt_id) if tgt_id >= 0 else Vector2.ZERO
				if src_pos != Vector2.ZERO and tgt_pos != Vector2.ZERO:
					var pcolor = players[current_player].color
					var preview_color = Color(pcolor.r, pcolor.g, pcolor.b, 0.6)
					var dir = (tgt_pos - src_pos).normalized()
					var perp = Vector2(-dir.y, dir.x)
					# Shorten at target
					var tr: float = STATION_DIAMOND_SIZE + 5
					if tgt_id < ShipTypes.STATION_ID_OFFSET and tgt_id < systems.size():
						tr = systems[tgt_id]._get_radius() + 10
					var aend = tgt_pos - dir * tr
					draw_line(src_pos, aend, preview_color, DrawScale.w(self, FLEET_ARROW_WIDTH))
					var hb = aend - dir * FLEET_ARROW_HEAD_SIZE
					draw_colored_polygon(PackedVector2Array([aend, hb + perp * FLEET_ARROW_HEAD_SIZE * 0.5, hb - perp * FLEET_ARROW_HEAD_SIZE * 0.5]), preview_color)
		else:
			_draw_fleet_arrows()

	# Draw enemy scan zone overlay when in station placement mode
	if station_placement_mode and enemy_scan_texture:
		var tex_zoom := _map_zoom / _fow_gen_zoom
		var tex_offset := _map_offset - _fow_gen_offset * tex_zoom
		draw_texture_rect(enemy_scan_texture,
			Rect2(tex_offset, enemy_scan_texture.get_size() * tex_zoom), false)

	if show_fleet_arrow and (_get_send_source_pos() != Vector2.ZERO) and (_get_send_target_pos() != Vector2.ZERO):
		var start_pos = _world_to_screen(_get_send_source_pos())
		var end_pos   = _world_to_screen(_get_send_target_pos())

		# Calculate travel time using world-space distance (not screen-space)
		var distance = _get_send_source_pos().distance_to(_get_send_target_pos())
		var fighters = int(fighter_slider.value) if fighter_slider else 0
		var bombers = int(bomber_slider.value) if bomber_slider else 0
		var travel_turns = Fleet.calculate_travel_time(distance, fighters, bombers)

		# Determine arrow color based on travel time
		# 1=cyan, 2=green, 3=yellow, 4=orange, 5+=red
		var color_index = min(travel_turns - 1, ARROW_COLORS.size() - 1)
		var arrow_color = ARROW_COLORS[color_index]

		# Calculate direction and shorten arrow to not overlap with stars/stations
		var direction = (end_pos - start_pos).normalized()
		var source_radius: float = (STATION_DIAMOND_SIZE + 5) * _map_zoom
		if send_source_system:
			source_radius = (send_source_system._get_radius() + 10) * _map_zoom
		var target_radius: float = (STATION_DIAMOND_SIZE + 5) * _map_zoom
		if send_target_system:
			target_radius = (send_target_system._get_radius() + 10) * _map_zoom

		var arrow_start = start_pos + direction * source_radius
		var arrow_end = end_pos - direction * target_radius

		# Draw line
		draw_line(arrow_start, arrow_end, arrow_color, DrawScale.w(self, ARROW_WIDTH))

		# Draw arrow head
		var arrow_dir = (arrow_end - arrow_start).normalized()
		var perpendicular = Vector2(-arrow_dir.y, arrow_dir.x)
		var head_base = arrow_end - arrow_dir * ARROW_HEAD_SIZE
		var head_left = head_base + perpendicular * ARROW_HEAD_SIZE * 0.5
		var head_right = head_base - perpendicular * ARROW_HEAD_SIZE * 0.5

		var head_points = PackedVector2Array([arrow_end, head_left, head_right])
		draw_colored_polygon(head_points, arrow_color)


## Highlight/unhighlight a button — active=cyan, inactive=white
func _set_button_highlighted(btn: Button, active: bool) -> void:
	btn.modulate = BTN_ACTIVE if active else BTN_AVAILABLE


func _setup_ui_connections() -> void:
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	send_button.pressed.connect(_on_send_confirmed)
	send_max_button.pressed.connect(_on_send_max_confirmed)
	send_all_button.pressed.connect(_on_send_all_confirmed)
	cancel_button.pressed.connect(_on_send_cancelled)
	fighter_slider.value_changed.connect(_on_fighter_slider_changed)
	bomber_slider.value_changed.connect(_on_bomber_slider_changed)
	# FUT-42: programmatic "Raid" checkbox in the send panel (avoids editing main.tscn)
	raid_check = CheckBox.new()
	raid_check.text = _t("raid")
	raid_check.name = "RaidCheck"
	raid_check.tooltip_text = _t("raid")
	bomber_slider.get_parent().add_child(raid_check)
	bomber_slider.get_parent().move_child(raid_check, bomber_slider.get_index() + 1)
	# FUT-38: carrier + escort send controls (hidden unless the source has carriers)
	var _send_vbox := bomber_slider.get_parent()
	carrier_label = Label.new()
	carrier_label.name = "CarrierLabel"
	carrier_slider = HSlider.new()
	carrier_slider.name = "CarrierSlider"
	carrier_slider.step = 1
	carrier_slider.value_changed.connect(func(_v): _update_carrier_send_labels())
	escort_label = Label.new()
	escort_label.name = "EscortLabel"
	escort_slider = HSlider.new()
	escort_slider.name = "EscortSlider"
	escort_slider.step = 1
	escort_slider.value_changed.connect(func(_v): _update_carrier_send_labels())
	for n in [carrier_label, carrier_slider, escort_label, escort_slider]:
		_send_vbox.add_child(n)
		n.visible = false
	_create_carrier_panel()
	continue_button.pressed.connect(_on_continue_pressed)
	player_count_option.item_selected.connect(_on_player_count_changed)
	start_game_button.pressed.connect(_on_start_game_pressed)
	multiplayer_button.pressed.connect(_on_multiplayer_pressed)
	load_game_button.pressed.connect(_on_load_game_from_setup_pressed)
	# Game Options (FUT-06)
	galaxy_s_btn.pressed.connect(func(): _select_galaxy("small"))
	galaxy_m_btn.pressed.connect(func(): _select_galaxy("medium"))
	galaxy_l_btn.pressed.connect(func(): _select_galaxy("large"))
	combat_a_btn.pressed.connect(func(): _select_combat("aggressive"))
	combat_s_btn.pressed.connect(func(): _select_combat("standard"))
	combat_d_btn.pressed.connect(func(): _select_combat("defensive"))
	fow_on_btn.pressed.connect(func():  _select_fow(true))
	fow_off_btn.pressed.connect(func(): _select_fow(false))
	victory_conq_btn.pressed.connect(func(): _select_victory("conquest"))
	victory_d75_btn.pressed.connect(func():  _select_victory("dom75"))
	victory_d60_btn.pressed.connect(func():  _select_victory("dom60"))
	rebels_on_btn.pressed.connect(func():  _select_rebels(true))
	rebels_off_btn.pressed.connect(func(): _select_rebels(false))
	marauders_on_btn.pressed.connect(func():  _select_marauders(true))
	marauders_off_btn.pressed.connect(func(): _select_marauders(false))
	contested_on_btn.pressed.connect(func():  _select_contested(true))
	contested_off_btn.pressed.connect(func(): _select_contested(false))
	allied_victory_on_btn.pressed.connect(func():  _select_allied_victory(true))
	allied_victory_off_btn.pressed.connect(func(): _select_allied_victory(false))
	diplomacy_on_btn.pressed.connect(func():  _select_diplomacy(true))
	diplomacy_off_btn.pressed.connect(func(): _select_diplomacy(false))
	stations_on_btn.pressed.connect(func():  _select_stations(true))
	stations_off_btn.pressed.connect(func(): _select_stations(false))
	shields_on_btn.pressed.connect(func():  _select_shields(true))
	shields_off_btn.pressed.connect(func(): _select_shields(false))
	raid_on_btn.pressed.connect(func():  _select_raid(true))
	raid_off_btn.pressed.connect(func(): _select_raid(false))
	patrols_on_btn.pressed.connect(func():  _select_patrols(true))
	patrols_off_btn.pressed.connect(func(): _select_patrols(false))
	intercept_on_btn.pressed.connect(func():  _select_intercept(true))
	intercept_off_btn.pressed.connect(func(): _select_intercept(false))
	carriers_on_btn.pressed.connect(func():  _select_carriers(true))
	carriers_off_btn.pressed.connect(func(): _select_carriers(false))
	# FUT-45 P5: module preset dropdown — quick-applies a Ruleset preset to all module toggles.
	preset_option.clear()
	preset_option.add_item(_t("preset_full")); preset_option.set_item_metadata(0, "full")
	preset_option.add_item(_t("preset_ai_friendly")); preset_option.set_item_metadata(1, "ai_friendly")
	preset_option.add_item(_t("preset_classic")); preset_option.set_item_metadata(2, "classic")
	preset_option.add_item(_t("preset_custom")); preset_option.set_item_metadata(3, "custom")
	preset_option.item_selected.connect(func(idx: int): _apply_preset(str(preset_option.get_item_metadata(idx))))
	# NOTE: the setup toggles are applied from the LOADED config in _apply_loaded_setup_to_ui(), which _ready
	# calls AFTER _load_language_pref(). Doing it here would apply pre-load DEFAULTS — the "restart shows
	# Custom / all tactical modules on despite saving classic" bug (the config is fine; the UI ignored it).
	save_button.pressed.connect(_on_save_game_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	quit_button.pressed.connect(func(): _quit_app())
	# UI-39: quitting from the main menu needs no confirmation — no game is running, nothing is lost.
	# Hidden on web, where the app cannot close its own tab (see _show_exit_dialog).
	quit_app_button.pressed.connect(func(): _quit_app())
	quit_app_button.visible = not OS.has_feature("web")
	quit_button.visible = not OS.has_feature("web")
	close_report_button.pressed.connect(_on_close_report_pressed)

	# Action panel connections
	produce_fighters_btn.pressed.connect(_on_produce_fighters_pressed)
	produce_bombers_btn.pressed.connect(_on_produce_bombers_pressed)
	upgrade_btn.pressed.connect(_on_upgrade_pressed)
	build_battery_btn.pressed.connect(_on_build_battery_pressed)
	activate_shield_btn.pressed.connect(_on_activate_shield_pressed)
	patrol_btn.pressed.connect(func(): if game_ruleset.patrols: PatrolController.on_patrol_pressed(self))  # FUT-45 P4
	cancel_patrol_btn.pressed.connect(func(): PatrolController.on_cancel_patrol_pressed(self))
	intercept_btn.pressed.connect(func(): if game_ruleset.intercept: PatrolController.on_intercept_pressed(self))  # FUT-45 P4
	park_carrier_btn.pressed.connect(func(): if game_ruleset.carriers: _on_park_carrier_pressed())  # FUT-45 P4
	gift_fleet_btn.pressed.connect(_on_gift_fleet_pressed)
	action_close_btn.pressed.connect(_on_action_close_pressed)

	# Patrol panel connections
	patrol_fighter_slider.value_changed.connect(func(v): PatrolController.on_patrol_slider_changed(self, v))
	patrol_bomber_slider.value_changed.connect(func(v): PatrolController.on_patrol_slider_changed(self, v))
	patrol_confirm_btn.pressed.connect(func(): PatrolController.on_patrol_confirm_pressed(self))
	patrol_cancel_btn.pressed.connect(func(): PatrolController.on_patrol_cancel_pressed(self))

	# Intercept panel connections
	intercept_fighter_slider.value_changed.connect(func(v): PatrolController.on_intercept_slider_changed(self, v))
	intercept_bomber_slider.value_changed.connect(func(v): PatrolController.on_intercept_slider_changed(self, v))
	intercept_confirm_btn.pressed.connect(func(): PatrolController.on_intercept_confirm_pressed(self))
	intercept_cancel_btn.pressed.connect(func(): PatrolController.on_intercept_cancel_pressed(self))

	# Station UI connections
	build_station_btn.pressed.connect(func(): if game_ruleset.stations: StationController.on_build_station_pressed(self))  # FUT-45 P3
	station_battery_btn.pressed.connect(_on_station_battery_pressed)
	# FUT-38: programmatic "Build Carrier" button in the station action panel
	station_carrier_btn = Button.new()
	station_carrier_btn.name = "BuildCarrierBtn"
	station_carrier_btn.pressed.connect(func(): if game_ruleset.carriers: _on_station_carrier_pressed())  # FUT-45 P4
	station_battery_btn.get_parent().add_child(station_carrier_btn)
	station_battery_btn.get_parent().move_child(station_carrier_btn, station_battery_btn.get_index() + 1)
	station_shield_btn.pressed.connect(func(): if game_ruleset.shields: StationController.on_station_shield_pressed(self))  # FUT-45 P3
	station_close_btn.pressed.connect(func(): StationController.on_station_close_pressed(self))

	# Help screen connections
	help_button.pressed.connect(_on_help_pressed)
	quit_game_button.pressed.connect(_on_abort_game_pressed)
	transition_quit_btn.pressed.connect(_on_abort_game_pressed)
	close_help_button.pressed.connect(_on_close_help_pressed)
	$HUD/SetupScreen/Scroll/VBox/LanguageBox/DeutschButton.pressed.connect(_on_language_de_pressed)
	$HUD/SetupScreen/Scroll/VBox/LanguageBox/EnglishButton.pressed.connect(_on_language_en_pressed)

	# Standing orders connections
	orders_button.pressed.connect(_on_orders_pressed)
	save_order_button.pressed.connect(_on_save_order_pressed)
	delete_order_button.pressed.connect(_on_delete_order_pressed)
	cancel_order_button.pressed.connect(_on_cancel_order_pressed)
	fighter_garrison_slider.value_changed.connect(_on_order_slider_changed)
	bomber_garrison_slider.value_changed.connect(_on_order_slider_changed)
	split_send_button.pressed.connect(_on_split_send_toggled)

	# FUT-48: statistics button, created in code and placed BEFORE the chat button. The right-hand
	# TopBar group is a row of single glyphs for screens (C, D, ?, X) while the left side spells out
	# actions in words; "S" joins the glyph group. It goes ahead of C rather than between C and D,
	# which belong together (both are panels about the other players, and D hides itself when the
	# diplomacy module is off).
	_stats_button = Button.new()
	_stats_button.name = "StatsButton"
	_stats_button.text = _t("stats_btn")
	_stats_button.tooltip_text = _t("stats_tt")
	_stats_button.add_theme_font_size_override("font_size", 24)
	_stats_button.pressed.connect(_on_stats_pressed)
	var _rb := chat_button.get_parent()
	_rb.add_child(_stats_button)
	_rb.move_child(_stats_button, 0)

	# Chat connections (FUT-27)
	chat_button.pressed.connect(_toggle_chat_panel)
	close_chat_button.pressed.connect(_toggle_chat_panel)
	chat_send_btn.pressed.connect(_send_chat_message)
	chat_input.text_submitted.connect(func(_s: String): _send_chat_message())
	chat_input.text_changed.connect(_on_chat_input_changed)
	chat_anon_check.toggled.connect(_on_chat_anon_toggled)

	# Diplomacy connections (FUT-29)
	diplomacy_button.pressed.connect(_toggle_diplomacy_panel)

	# Create AI delay timer
	ai_delay_timer = Timer.new()
	ai_delay_timer.one_shot = true
	ai_delay_timer.wait_time = AI_TURN_DELAY
	add_child(ai_delay_timer)


## Optional seed entry on the setup screen + the in-game seed display (created once, programmatic).
func _ensure_seed_ui() -> void:
	if _seed_input == null:
		var opts := $HUD/SetupScreen/Scroll/VBox/GameOptions
		if opts:
			var row := HBoxContainer.new()
			row.name = "SeedRow"
			row.add_theme_constant_override("separation", 8)  # match the other GameOptions rows
			var lbl := Label.new()
			lbl.name = "SeedLbl"  # so _refresh_setup_texts can localize it (created before language load)
			lbl.text = _t("seed_label")
			lbl.add_theme_font_size_override("font_size", 20)
			lbl.custom_minimum_size = Vector2(150, 0)  # same label column width as the other rows
			row.add_child(lbl)
			_seed_input = LineEdit.new()
			_seed_input.add_theme_font_size_override("font_size", 20)
			_seed_input.placeholder_text = _t("seed_placeholder")
			_seed_input.custom_minimum_size = Vector2(160, 0)
			_seed_input.tooltip_text = _t("tt_seed")
			_seed_input.text_changed.connect(func(_txt): _persist_setup())
			row.add_child(_seed_input)
			opts.add_child(row)
			# Seed defines the specific map, so place it right under the Galaxy (size) row in the Match
			# section instead of dangling at the very bottom of the options list.
			var galaxy_row := opts.get_node_or_null("GalaxyRow")
			if galaxy_row:
				opts.move_child(row, galaxy_row.get_index() + 1)
	if _seed_label == null:
		var hud := get_node_or_null("HUD")
		if hud:
			_seed_label = Label.new()
			_seed_label.name = "SeedLabel"
			# Pin to the bottom-right corner of the viewport (grows left/up from there).
			_seed_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			_seed_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			_seed_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
			_seed_label.offset_right = -20  # match the 20px horizontal margin of the other corners
			_seed_label.offset_bottom = -10  # match the 10px vertical margin of TopBar/BottomBar
			_seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_seed_label.mouse_filter = Control.MOUSE_FILTER_IGNORE  # don't block clicks
			_seed_label.modulate = Color(1, 1, 1, 0.6)  # subtle
			hud.add_child(_seed_label)


## SP: use the entered seed if it is a valid integer, otherwise a fresh random one.
func _resolve_sp_seed() -> int:
	if _seed_input != null and _seed_input.text.strip_edges().is_valid_int():
		return int(_seed_input.text.strip_edges())
	return randi()


func _show_setup_screen() -> void:
	save_button.visible = true
	setup_screen.visible = true
	if _seed_label:
		_seed_label.visible = false  # in-game seed display stays hidden on the setup screen
	transition_screen.visible = false
	game_over_blocker.visible = false
	game_over_screen.visible = false
	combat_report_screen.visible = false
	send_panel.visible = false
	action_panel.visible = false
	patrol_panel.visible = false
	station_action_panel.visible = false
	help_screen.visible = false
	order_config_panel.visible = false
	# UI-40: every in-game overlay has to go with the game. The statistics screen and the diplomacy
	# panel were missing here — leaving a running game with either one open left it floating over the
	# main menu, since neither is a child of the map or of a screen that gets hidden.
	if _stats_screen:
		_stats_screen.visible = false
	diplomacy_panel.visible = false
	_diplomacy_panel_open = false
	if _save_load_panel:
		_save_load_panel.visible = false
	# Hide game UI during setup
	$HUD/TopBar.visible = false
	$HUD/BottomBar.visible = false

	# Setup player count options
	player_count_option.clear()
	for i in range(2, 5):
		player_count_option.add_item(_t("players_count") % i, i)

	# Restore previous settings or use defaults
	var count = last_setup_player_count if last_setup_player_count > 0 else 2
	# Select the right player count in the dropdown (index = count - 2)
	player_count_option.select(count - 2)
	_rebuild_player_config(count)
	# Defer resize; when touch scaling already applied, wait extra frames for
	# layout engine to process the freshly set custom_minimum_size values.
	if _touch_mode and _touch_ui_scaled:
		_resize_setup_screen_after_scale.call_deferred()
	else:
		call_deferred("_resize_setup_screen")

	# Set language button initial state
	_update_language_buttons()
	_refresh_setup_texts()
	_probe_llm_availability()   # LM-87: re-checked on every visit to the setup screen


func _refresh_setup_texts() -> void:
	var opts := $HUD/SetupScreen/Scroll/VBox/GameOptions
	opts.get_node("GameOptionsLabel").text = _t("mp_game_options")
	opts.get_node("GalaxyRow/GalaxyLbl").text = _t("galaxy_label")
	galaxy_s_btn.text = _t("small")
	galaxy_s_btn.tooltip_text = _t("tt_small")
	galaxy_m_btn.text = _t("medium")
	galaxy_m_btn.tooltip_text = _t("tt_medium")
	galaxy_l_btn.text = _t("large")
	galaxy_l_btn.tooltip_text = _t("tt_large")
	opts.get_node("CombatRow/CombatLbl").text = _t("combat_label")
	combat_a_btn.text = _t("aggressive")
	combat_a_btn.tooltip_text = _t("tt_aggressive")
	combat_s_btn.text = _t("standard")
	combat_s_btn.tooltip_text = _t("tt_standard")
	combat_d_btn.text = _t("defensive")
	combat_d_btn.tooltip_text = _t("tt_defensive")
	opts.get_node("WorldGrid/FowRow/FowLbl").text = _t("fow_label")
	fow_on_btn.text = _t("fow_on")
	fow_on_btn.tooltip_text = _t("tt_fow_on")
	fow_off_btn.text = _t("fow_off")
	fow_off_btn.tooltip_text = _t("tt_fow_off")
	opts.get_node("VictoryRow/VictoryLbl").text = _t("victory_label")
	victory_conq_btn.text = _t("conquest")
	victory_conq_btn.tooltip_text = _t("tt_conquest")
	victory_d75_btn.text = _t("dom75")
	victory_d75_btn.tooltip_text = _t("tt_dom75")
	victory_d60_btn.text = _t("dom60")
	victory_d60_btn.tooltip_text = _t("tt_dom60")
	opts.get_node("WorldGrid/RebelsRow/RebelsLbl").text = _t("rebels_label")
	rebels_on_btn.text = _t("on")
	rebels_on_btn.tooltip_text = _t("tt_rebels_on")
	rebels_off_btn.text = _t("off")
	rebels_off_btn.tooltip_text = _t("tt_rebels_off")
	opts.get_node("WorldGrid/MaraudersRow/MaraudersLbl").text = _t("marauders_label")
	marauders_on_btn.text = _t("on")
	marauders_on_btn.tooltip_text = _t("tt_marauders_on")
	marauders_off_btn.text = _t("off")
	marauders_off_btn.tooltip_text = _t("tt_marauders_off")
	opts.get_node("WorldGrid/ConquestRow/ConquestLbl").text = _t("contested_label")
	contested_on_btn.text = _t("on")
	contested_on_btn.tooltip_text = _t("tt_contested_on")
	contested_off_btn.text = _t("off")
	contested_off_btn.tooltip_text = _t("tt_contested_off")
	opts.get_node("DiploGrid/AlliedVictoryRow/AlliedVictoryLbl").text = _t("allied_victory_label")
	allied_victory_on_btn.text = _t("on")
	allied_victory_on_btn.tooltip_text = _t("tt_allied_victory_on")
	allied_victory_off_btn.text = _t("off")
	allied_victory_off_btn.tooltip_text = _t("tt_allied_victory_off")
	opts.get_node("PresetRow/PresetLbl").text = _t("preset_label")  # FUT-45 P5
	# Preset dropdown items were populated in _setup_ui_connections BEFORE the language loaded — relabel now.
	_refresh_preset_labels()
	# Seed row (created programmatically in _ensure_seed_ui, also before the language loaded).
	var _seed_row := opts.get_node_or_null("SeedRow")
	if _seed_row:
		_seed_row.get_node("SeedLbl").text = _t("seed_label")
	if _seed_input:
		_seed_input.placeholder_text = _t("seed_placeholder")
		_seed_input.tooltip_text = _t("tt_seed")
	opts.get_node("MatchHeading").text = _t("sect_match")  # FUT-45 P5b section headings
	opts.get_node("WorldHeading").text = _t("sect_world")
	opts.get_node("DiploHeading").text = _t("sect_diplomacy")
	opts.get_node("TacticalHeading").text = _t("sect_tactical")
	# FUT-45 P3 optional-module toggles
	opts.get_node("DiploGrid/DiplomacyRow/DiplomacyLbl").text = _t("diplomacy_label")
	diplomacy_on_btn.text = _t("on");  diplomacy_on_btn.tooltip_text = _t("tt_diplomacy_on")
	diplomacy_off_btn.text = _t("off"); diplomacy_off_btn.tooltip_text = _t("tt_diplomacy_off")
	opts.get_node("TacticalGrid/StationsRow/StationsLbl").text = _t("stations_label")
	stations_on_btn.text = _t("on");  stations_on_btn.tooltip_text = _t("tt_stations_on")
	stations_off_btn.text = _t("off"); stations_off_btn.tooltip_text = _t("tt_stations_off")
	opts.get_node("TacticalGrid/ShieldsRow/ShieldsLbl").text = _t("shields_label")
	shields_on_btn.text = _t("on");  shields_on_btn.tooltip_text = _t("tt_shields_on")
	shields_off_btn.text = _t("off"); shields_off_btn.tooltip_text = _t("tt_shields_off")
	opts.get_node("TacticalGrid/RaidRow/RaidLbl").text = _t("raid_mode_label")
	raid_on_btn.text = _t("on");  raid_on_btn.tooltip_text = _t("tt_raid_on")
	raid_off_btn.text = _t("off"); raid_off_btn.tooltip_text = _t("tt_raid_off")
	opts.get_node("TacticalGrid/PatrolsRow/PatrolsLbl").text = _t("patrols_label")
	patrols_on_btn.text = _t("on");  patrols_on_btn.tooltip_text = _t("tt_patrols_on")
	patrols_off_btn.text = _t("off"); patrols_off_btn.tooltip_text = _t("tt_patrols_off")
	opts.get_node("TacticalGrid/InterceptRow/InterceptLbl").text = _t("intercept_label")
	intercept_on_btn.text = _t("on");  intercept_on_btn.tooltip_text = _t("tt_intercept_on")
	intercept_off_btn.text = _t("off"); intercept_off_btn.tooltip_text = _t("tt_intercept_off")
	opts.get_node("TacticalGrid/CarriersRow/CarriersLbl").text = _t("carriers_label")
	carriers_on_btn.text = _t("on");  carriers_on_btn.tooltip_text = _t("tt_carriers_on")
	carriers_off_btn.text = _t("off"); carriers_off_btn.tooltip_text = _t("tt_carriers_off")
	start_game_button.text = _t("start_game")
	start_game_button.tooltip_text = _t("tt_start_game")
	multiplayer_button.text = _t("multiplayer_btn")
	multiplayer_button.tooltip_text = _t("tt_multiplayer")
	load_game_button.text = _t("load_game_btn")
	load_game_button.tooltip_text = _t("tt_load_game")
	$HUD/SetupScreen/Scroll/VBox/PlayerCountRow/PlayerCountLabel.text = _t("player_count_label")


func _refresh_ingame_texts() -> void:
	# TopBar
	orders_button.text = _t("orders_btn")
	orders_button.tooltip_text = _t("tt_orders")
	save_button.text = _t("save_btn")
	save_button.tooltip_text = _t("tt_save")
	build_station_btn.tooltip_text = _t("tt_build_station")
	end_turn_button.text = _t("end_turn")
	end_turn_button.tooltip_text = _t("tt_end_turn")
	help_button.tooltip_text = _t("tt_help")
	if _stats_button:
		_stats_button.text = _t("stats_btn")
		_stats_button.tooltip_text = _t("stats_tt")
	quit_game_button.tooltip_text = _t("tt_exit_game")
	# SendPanel
	$HUD/SendPanel/VBox/TitleLabel.text = _t("send_fleet_title")
	$HUD/SendPanel/VBox/FighterLabel.text = _t("fighters_label")
	$HUD/SendPanel/VBox/BomberLabel.text = _t("bombers_label")
	send_button.text = _t("send_btn")
	send_button.tooltip_text = _t("tt_send")
	send_max_button.text = _t("send_max")
	send_max_button.tooltip_text = _t("tt_send_max")
	send_all_button.text = _t("send_all")
	send_all_button.tooltip_text = _t("tt_send_all")
	cancel_button.text = _t("cancel")
	cancel_button.tooltip_text = _t("tt_cancel")
	# ActionPanel
	$HUD/ActionPanel/VBox/TitleLabel.text = _t("prod_mode")
	patrol_btn.text = _t("patrol_btn")
	patrol_btn.tooltip_text = _t("tt_patrol")
	cancel_patrol_btn.text = _t("order_return")
	cancel_patrol_btn.tooltip_text = _t("tt_order_return")
	intercept_btn.text = _t("intercept_btn")
	intercept_btn.tooltip_text = _t("tt_intercept")
	park_carrier_btn.text = _t("park_carrier_btn")
	park_carrier_btn.tooltip_text = _t("tt_park_carrier")
	gift_fleet_btn.text = _t("gift_fleet_btn")
	gift_fleet_btn.tooltip_text = _t("tt_gift_fleet")
	action_close_btn.text = _t("close")
	action_close_btn.tooltip_text = _t("tt_close")
	# PatrolPanel
	$HUD/PatrolPanel/VBox/TitleLabel.text = _t("send_patrol_title")
	$HUD/PatrolPanel/VBox/PatrolFighterLabel.text = _t("fighters_label")
	$HUD/PatrolPanel/VBox/PatrolBomberLabel.text = _t("bombers_label")
	$HUD/PatrolPanel/VBox/PatrolBomberInfoLabel.text = _t("bomber_info")
	$HUD/PatrolPanel/VBox/PatrolCyclicCheck.text = _t("continuous_patrol")
	patrol_confirm_btn.text = _t("confirm")
	patrol_confirm_btn.tooltip_text = _t("tt_confirm_patrol")
	patrol_cancel_btn.text = _t("cancel")
	patrol_cancel_btn.tooltip_text = _t("tt_cancel_patrol")
	# InterceptPanel
	$HUD/InterceptPanel/VBox/TitleLabel.text = _t("intercept_title")
	$HUD/InterceptPanel/VBox/InterceptFighterLabel.text = _t("fighters_label")
	$HUD/InterceptPanel/VBox/InterceptBomberLabel.text = _t("bombers_label")
	intercept_confirm_btn.text = _t("confirm")
	intercept_confirm_btn.tooltip_text = _t("tt_confirm_intercept")
	intercept_cancel_btn.text = _t("cancel")
	intercept_cancel_btn.tooltip_text = _t("tt_cancel_intercept")
	# StationActionPanel
	station_close_btn.text = _t("close")
	station_close_btn.tooltip_text = _t("tt_close")
	station_battery_btn.tooltip_text = _t("tt_station_battery")
	station_shield_btn.tooltip_text = _t("tt_station_shield")
	# GameOverScreen
	$HUD/GameOverScreen/VBox/GameOverLabel.text = _t("game_over")
	restart_button.text = _t("play_again")
	restart_button.tooltip_text = _t("tt_play_again")
	quit_button.text = _t("quit")
	quit_button.tooltip_text = _t("tt_quit")
	quit_app_button.text = _t("quit")
	quit_app_button.tooltip_text = _t("tt_quit")
	# HelpScreen
	close_help_button.text = _t("close")
	close_help_button.tooltip_text = _t("tt_close_help")
	# OrderConfigPanel
	fighter_garrison_label.text = _t("fighter_garrison")
	bomber_garrison_label.text = _t("bomber_garrison")
	split_send_button.tooltip_text = _t("tt_send_separate")
	save_order_button.text = _t("save_btn")
	save_order_button.tooltip_text = _t("tt_save_order")
	delete_order_button.text = _t("delete_btn")
	delete_order_button.tooltip_text = _t("tt_delete_order")
	cancel_order_button.text = _t("cancel")
	cancel_order_button.tooltip_text = _t("tt_cancel_order")
	# TransitionScreen
	continue_button.text = _t("continue_btn")
	transition_quit_btn.tooltip_text = _t("tt_exit_game")
	# ActionPanel — production button tooltips
	produce_fighters_btn.tooltip_text = _t("tt_prod_fighters")
	produce_bombers_btn.tooltip_text = _t("tt_prod_bombers")
	upgrade_btn.tooltip_text = _t("tt_upgrade")
	build_battery_btn.tooltip_text = _t("tt_battery")
	activate_shield_btn.tooltip_text = _t("tt_shield")
	# CombatReportScreen
	close_report_button.text = _t("close")
	# Quit confirm dialog (dynamically created)
	# Exit dialog (UI-39, dynamically created). The menu row's label depends on SP vs MP and is
	# set per call in _show_exit_dialog(); the neutral label is fine as a fallback here.
	if _exit_title_lbl:
		_exit_title_lbl.text = _t("exit_title")
		_exit_save_menu_btn.text = _t("exit_save_menu")
		_exit_menu_btn.text = _t("exit_menu")
		_exit_save_quit_btn.text = _t("exit_save_quit")
		_exit_quit_btn.text = _t("exit_quit")
		_exit_cancel_btn.text = _t("cancel")
	# Save/Load panel (dynamically created)
	if _save_load_cancel_btn:
		_save_load_cancel_btn.text = _t("cancel")
	# ChatPanel (FUT-27)
	chat_button.text = _t("chat_btn")
	chat_button.tooltip_text = _t("tt_chat")
	diplomacy_button.tooltip_text = _t("tt_diplomacy")
	chat_title_label.text = _t("chat_title")
	chat_recipient_label.text = _t("chat_to")
	chat_anon_check.text = _t("chat_anon_check")
	chat_send_btn.text = _t("chat_send_btn")
	chat_input.placeholder_text = _t("chat_placeholder")


func _on_player_count_changed(_index: int) -> void:
	var count = player_count_option.get_selected_id()
	_rebuild_player_config(count)
	if _touch_mode and _touch_ui_scaled:
		_resize_setup_screen_after_scale.call_deferred()
	else:
		call_deferred("_resize_setup_screen")
	_persist_setup()


func _resize_setup_screen() -> void:
	var vbox = setup_screen.get_node("Scroll/VBox")
	var padding = Vector2(60, 60)  # 30px on each side
	var needed = vbox.get_combined_minimum_size() + padding
	needed.x = max(needed.x, 720.0)
	# Cap to viewport so the panel never exceeds the screen
	var vp := get_viewport().get_visible_rect().size
	needed.x = minf(needed.x, vp.x - 20.0)
	needed.y = minf(needed.y, vp.y - 20.0)
	setup_screen.offset_left = -needed.x / 2.0
	setup_screen.offset_right = needed.x / 2.0
	setup_screen.offset_top = -needed.y / 2.0
	setup_screen.offset_bottom = needed.y / 2.0


## Async resize: wait two frames so the layout engine processes scaled min-sizes.
func _resize_setup_screen_after_scale() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_resize_setup_screen()


func _rebuild_player_config(count: int) -> void:
	# Clear existing config rows (free immediately to avoid stale children)
	if _llm_setup_hint == null:
		# LM-87: created once, next to the rows it explains.
		_llm_setup_hint = Label.new()
		_llm_setup_hint.add_theme_font_size_override("font_size", 15)
		_llm_setup_hint.add_theme_color_override("font_color", Color(0.75, 0.72, 0.55))
		_llm_setup_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_llm_setup_hint.visible = false
		player_config_container.get_parent().add_child(_llm_setup_hint)
		player_config_container.get_parent().move_child(_llm_setup_hint,
			player_config_container.get_index() + 1)
	for child in player_config_container.get_children():
		player_config_container.remove_child(child)
		child.queue_free()

	for i in range(count):
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)

		# Color indicator
		var color_rect = ColorRect.new()
		color_rect.custom_minimum_size = Vector2(24, 24)
		color_rect.color = Player.PLAYER_COLORS[i]
		row.add_child(color_rect)

		# Player label
		var label = Label.new()
		label.text = _t("player_setup_label") % (i + 1)
		label.add_theme_font_size_override("font_size", 20)
		label.custom_minimum_size = Vector2(100, 0)
		row.add_child(label)

		# Name input (Human only)
		var name_input = LineEdit.new()
		name_input.name = "NameInput_%d" % i
		name_input.placeholder_text = _t("player_name_placeholder") % (i + 1)
		name_input.custom_minimum_size = Vector2(130, 0)
		name_input.add_theme_font_size_override("font_size", 20)
		name_input.virtual_keyboard_enabled = true
		name_input.visible = true
		row.add_child(name_input)

		# Human/AI option
		var type_option = OptionButton.new()
		type_option.add_theme_font_size_override("font_size", 20)
		type_option.add_item(_t("human"), 0)
		type_option.add_item(_t("ai"), 1)
		type_option.name = "TypeOption_%d" % i
		type_option.custom_minimum_size = Vector2(100, 0)
		row.add_child(type_option)

		# Tactic option (only visible when AI is selected)
		var tactic_option = OptionButton.new()
		tactic_option.add_theme_font_size_override("font_size", 20)
		tactic_option.add_item(_t("random"), Player.AiTactic.RANDOM)
		tactic_option.add_item(_t("rush"), Player.AiTactic.RUSH)
		tactic_option.add_item(_t("fortress"), Player.AiTactic.FORTRESS)
		tactic_option.add_item(_t("economy"), Player.AiTactic.ECONOMY)
		tactic_option.add_item(_t("balanced"), Player.AiTactic.BALANCED)
		tactic_option.add_item(_t("bomber"), Player.AiTactic.BOMBER)
		# FUT-37: local-model AI players. One entry per persona in this single list (the id stays LLM; the
		# persona key rides along as item metadata). "Auto" leaves the persona empty → round-robin at start.
		# LM-87: offered only while an endpoint actually answers — otherwise picking "LLM: Warlord"
		# silently yields a heuristic opponent (LM-35) and the screen has lied to the player.
		if _llm_available == 1:
			tactic_option.add_item("LLM: Auto", Player.AiTactic.LLM)
			tactic_option.set_item_metadata(tactic_option.item_count - 1, "")
			for _pk in LlmConfig.PERSONAS.keys():
				tactic_option.add_item("LLM: %s" % str(_pk).capitalize(), Player.AiTactic.LLM)
				tactic_option.set_item_metadata(tactic_option.item_count - 1, _pk)
		tactic_option.name = "TacticOption_%d" % i
		tactic_option.custom_minimum_size = Vector2(130, 0)
		tactic_option.visible = false
		row.add_child(tactic_option)

		# Restore previous settings if available
		if i < last_setup_configs.size():
			var cfg = last_setup_configs[i]
			if cfg.get("name", "") != "":
				name_input.text = cfg["name"]
			if cfg["is_ai"]:
				name_input.visible = false
				type_option.select(1)  # AI
				tactic_option.visible = true
				# Find tactic index by id; for LLM also match the persona (all LLM items share the id).
				for idx in range(tactic_option.item_count):
					if tactic_option.get_item_id(idx) != cfg["tactic"]:
						continue
					if cfg["tactic"] == Player.AiTactic.LLM and str(tactic_option.get_item_metadata(idx)) != cfg.get("persona", ""):
						continue
					tactic_option.select(idx)
					break

		# Connect type change to show/hide tactic; persist every edit immediately (tactic/persona + name).
		type_option.item_selected.connect(_on_player_type_changed.bind(i))
		tactic_option.item_selected.connect(func(_idx): _persist_setup())
		name_input.text_changed.connect(func(_txt): _persist_setup())

		player_config_container.add_child(row)

	# Re-apply touch scaling to freshly created rows when already in touch mode.
	if _touch_mode and _touch_ui_scaled:
		var s := _compute_ui_scale()
		_scale_node_tree(player_config_container, s, 48.0 * s)


func _on_player_type_changed(_index: int, player_idx: int) -> void:
	var row = player_config_container.get_child(player_idx)
	if not row:
		return
	var type_option = row.get_node("TypeOption_%d" % player_idx) as OptionButton
	var tactic_option = row.get_node("TacticOption_%d" % player_idx) as OptionButton
	var name_input = row.get_node("NameInput_%d" % player_idx) as LineEdit
	if type_option and tactic_option:
		var is_human = type_option.get_selected_id() == 0
		tactic_option.visible = not is_human
		if name_input:
			name_input.visible = is_human
	_persist_setup()


func _on_start_game_pressed() -> void:
	_read_setup_from_ui()  # → last_setup_configs / last_setup_player_count (shared with the persist path)
	player_count = last_setup_player_count
	var _size_bases = {"small": 8, "medium": 15, "large": 22}
	var _size_per_player = {"small": 3, "medium": 5, "large": 7}
	system_count = _size_bases.get(game_galaxy_size, 15) + player_count * _size_per_player.get(game_galaxy_size, 5)
	_save_sp_settings()

	setup_screen.visible = false
	# Show game UI
	$HUD/TopBar.visible = true
	$HUD/BottomBar.visible = true
	_start_game(last_setup_configs)


## FUT-45 P0: (re)build game_ruleset from the current settings so a canonical, dependency-normalised module
## config exists whenever a game runs. The legacy game_*_enabled bools remain the read-path for now; this
## maps them 1:1 (the not-yet-toggled modules stay at their default = on), then writes back any field the
## dependency graph changed. Behaviour-neutral in P0 (all mapped modules stay on, diplomacy is always on).
func _finalize_ruleset() -> void:
	game_ruleset.fow = game_fow_enabled
	game_ruleset.rebellion = game_rebels_enabled
	game_ruleset.marauders = game_marauders_enabled
	game_ruleset.contested = game_contested_enabled
	game_ruleset.allied_victory = game_allied_victory
	game_ruleset.diplomacy = game_diplomacy_enabled   # FUT-45 P3
	game_ruleset.stations = game_stations_enabled
	game_ruleset.shields = game_shields_enabled
	game_ruleset.raid_mode = game_raid_enabled
	game_ruleset.patrols = game_patrols_enabled       # FUT-45 P4
	game_ruleset.intercept = game_intercept_enabled
	game_ruleset.carriers = game_carriers_enabled
	game_ruleset.normalize()
	# Reflect the carrier→stations dependency back onto the toggle (carriers off if stations off).
	game_carriers_enabled = game_ruleset.carriers
	# Reflect any dependency-normalisation back onto the toggles (e.g. allied_victory forced off if diplomacy off).
	game_allied_victory = game_ruleset.allied_victory
	_apply_ruleset_ui()


## FUT-45 P3: hide the static TopBar entry points for disabled modules so a human cannot use a mechanic
## that is off (context-shown UI — shield activate, raid checkbox, station panel — is gated at its own
## handlers). The AI side is gated via the ruleset prompt/apply (P2).
func _apply_ruleset_ui() -> void:
	# Chat visibility is owned by _update_hud (always on in a live game, independent of diplomacy).
	if build_station_btn:
		build_station_btn.visible = game_ruleset.stations


## Push the loaded SP config (game_*_enabled, galaxy, combat, victory) onto the setup-screen toggles. MUST
## run AFTER _load_language_pref() — otherwise the toggles show pre-load defaults ("restart forgets classic /
## shows Custom with all modules on"). Enables persistence + syncs the preset dropdown only at the end, so
## these programmatic _select_* calls don't re-save the just-loaded config.
func _apply_loaded_setup_to_ui() -> void:
	_setup_persist_ready = false
	_select_galaxy(game_galaxy_size)
	_select_combat(_sp_combat_mode)
	_select_fow(game_fow_enabled)
	_select_victory(game_victory_condition)
	_select_rebels(game_rebels_enabled)
	_select_marauders(game_marauders_enabled)
	_select_contested(game_contested_enabled)
	_select_allied_victory(game_allied_victory)
	_select_diplomacy(game_diplomacy_enabled)
	_select_stations(game_stations_enabled)
	_select_shields(game_shields_enabled)
	_select_raid(game_raid_enabled)
	_select_patrols(game_patrols_enabled)
	_select_intercept(game_intercept_enabled)
	_select_carriers(game_carriers_enabled)
	_setup_persist_ready = true
	_sync_preset_selector()  # reflect the just-loaded toggle combination in the preset dropdown


func _start_game(player_configs: Array = []) -> void:
	_finalize_ruleset()  # FUT-45 P0: canonical module config for this game
	# Clear previous game
	for system in systems:
		system.queue_free()
	systems.clear()
	fleets_in_transit.clear()
	players.clear()
	system_memory.clear()
	_stats_history.clear()  # FUT-48
	_stats_combat.clear()
	_stats_combat_foes.clear()
	_stats_territory.clear()
	_stats_combat_done.clear()
	pending_combat_reports.clear()
	_report_pre_snapshots.clear()
	_report_suspense_active = false
	_hotseat_orders.clear()  # FUT-46 hotseat order queue
	_hotseat_snapshot.clear()
	_hotseat_snapshot_turn = -1
	_pending_intercept_markers.clear()
	destroyed_stations.clear()
	shield_lines.clear()
	shield_activations.clear()
	shield_select_source = null
	shield_line_memory.clear()
	_fleet_blip_memory.clear()
	_mp_blip_memory.clear()
	_chat_messages.clear()
	_relations.clear()  # FUT-47: fresh relationship ledger for a new game
	_chat_has_unread = false
	alliances.clear()
	alliance_negotiations.clear()
	bloc_motions.clear()
	_next_neg_seq = 0
	_next_alliance_seq = 0
	_next_marauder_turn = ShipTypes.MARAUDER_FIRST_ATTACK_TURN
	_marauder_held_systems = {}
	_contested_system_ids.clear()
	_next_contested_rotation_turn = 0
	_contested_pending_remove = -1
	_contested_pending_add = -1
	_contested_double_prod = {}
	_contested_pvp_happened = {}
	gift_fleet_mode = false

	_reset_llm_state()

	# Clear stations
	for station in stations:
		if station.has("node") and station["node"]:
			station["node"].queue_free()
	stations.clear()
	station_placement_mode = false
	next_station_id = 0
	selected_station_idx = -1
	send_source_station_idx = -1
	send_target_station_idx = -1
	_station_shield_source_idx = -1

	# Initialize players
	for i in range(player_count):
		if i < player_configs.size():
			var cfg = player_configs[i]
			var np := Player.new(i, cfg.get("name", ""), cfg["is_ai"], cfg["tactic"])
			np.llm_persona = cfg.get("persona", "")  # explicit pick; "" (Auto) → round-robin below
			players.append(np)
		else:
			players.append(Player.new(i))

	# FUT-37: give each LLM player a DISTINCT persona (no per-player UI yet) — round-robin over the
	# configured personas so a multi-LLM game has varied play. Honours a persona set in the config.
	var _persona_keys: Array = LlmConfig.PERSONAS.keys()
	var _llm_idx := 0
	for p in players:
		if p.is_ai and p.ai_tactic == Player.AiTactic.LLM and p.llm_persona.is_empty():
			p.llm_persona = _persona_keys[_llm_idx % _persona_keys.size()]
			_llm_idx += 1
	# FUT-37: name LLM players by their persona ("Warlord", "Merchant", …) now that personas are assigned,
	# so humans see a character instead of "AI 3 (LLM)". Disambiguate duplicate personas with a numeral.
	# Propagates to MP clients via to_dict/from_dict and to chat via the stored sender_name.
	var _persona_name_seen := {}
	for p in players:
		if p.ai_tactic == Player.AiTactic.LLM and not p.llm_persona.is_empty():
			p.apply_persona_name()
			var c := int(_persona_name_seen.get(p.player_name, 0)) + 1
			_persona_name_seen[p.player_name] = c
			if c > 1:
				p.player_name = "%s %d" % [p.player_name, c]

	# FUT-32: capture seed before generating so replay is possible (optional seed entry on setup).
	# In server_mode the caller (game_session / simulation_runner) sets _game_seed itself.
	if not server_mode:
		_game_seed = _resolve_sp_seed()
		seed(_game_seed)

	# Generate universe
	_generate_universe()

	# Show the seed in-game so a memorable game can be reproduced (both SP and MP).
	if _seed_label:
		_seed_label.text = _t("seed_display") % _game_seed

	# FUT-32: initialise logger for SP only (server_mode callers set up their own logger)
	if not server_mode:
		var _sp_log_level := GameLogger.parse_cli_log_level()  # -1 = off (default)
		_game_logger.enabled = _sp_log_level >= 0
		_game_logger.log_level = _sp_log_level if _sp_log_level >= 0 else GameLogger.LOG_FULL
		var player_infos: Array = []
		for p in players:
			player_infos.append({
				"id": p.id, "name": p.player_name, "is_ai": p.is_ai,
				"tactic": Player.TACTIC_NAMES.get(p.ai_tactic, ""),
			})
		_game_logger.start_game(_game_seed, "sp", player_infos, game_galaxy_size, system_count)

	# FUT-35: Designate contested systems (requires universe + players to be ready)
	if game_contested_enabled:
		_init_contested_systems()

	# Start game
	current_turn = 1
	_round_order = _compute_round_order()  # FUT-45: humans first, then AI
	_round_pos = 0
	current_player = _round_order[0]
	game_started = true
	game_ended = false

	if _touch_mode:
		_zoom_to_fit()

	# Show transition to first player
	_show_player_transition()


func _generate_universe() -> void:
	# Always use the project's design resolution as the world coordinate space.
	# get_viewport().get_visible_rect() differs between server (headless, may have
	# a larger display) and client (windowed), causing systems to be placed
	# outside the client's visible area. ProjectSettings is identical on both.
	var bounds = UniverseGenerator.generation_bounds()

	var gen_result = UniverseGenerator.generate_system_positions(
		system_count, bounds, player_count
	)

	var positions: Array = gen_result["positions"]
	var player_starts: Array = gen_result["player_starts"]

	# Pre-generate production rates so fighter distribution can weight by them
	var production_rates: Array[int] = []
	for i in range(positions.size()):
		var player_start_idx = player_starts.find(i)
		if player_start_idx >= 0:
			production_rates.append(3)  # Standard production for home systems
		else:
			production_rates.append(UniverseGenerator.generate_production_rate())

	# Distribute starting fighters based on home world connectivity + neighbor production
	var start_fighters: Array[int] = UniverseGenerator.generate_player_start_fighters(
		positions, player_starts, production_rates)

	# Create systems
	var _used_star_names: Dictionary = {}  # #52: reject duplicate names within this universe
	for i in range(positions.size()):
		var system = star_system_scene.instantiate() as StarSystem
		system.system_id = i
		system.system_name = UniverseGenerator.generate_star_name(_used_star_names)
		_used_star_names[system.system_name] = true
		system.position = positions[i]
		system.production_rate = production_rates[i]

		# Check if this is a player start
		var player_start_idx = player_starts.find(i)
		if player_start_idx >= 0:
			system.owner_id = player_start_idx
			players[player_start_idx].home_system_id = system.system_id
			system.fighter_count = start_fighters[player_start_idx]
		else:
			system.owner_id = -1  # Neutral
			system.fighter_count = UniverseGenerator.generate_initial_fighters(system.production_rate)

		# Connect signals
		system.system_clicked.connect(_on_system_clicked)
		system.system_double_clicked.connect(_on_system_double_clicked)
		system.system_right_clicked.connect(_on_system_right_clicked)
		system.system_hover_started.connect(_on_system_hover_started)
		system.system_hover_ended.connect(_on_system_hover_ended)
		# In touch mode: disable Area2D input pickup to prevent double-handling
		# (touch taps are handled manually in _handle_touch_tap)
		if _touch_mode:
			system.get_node("Area2D").input_pickable = false

		systems_container.add_child(system)
		systems.append(system)

	if not server_mode:
		_update_fog_of_war()


func _update_fog_of_war() -> void:
	if server_mode:
		# Headless/simulator: give all players full system knowledge, skip all rendering.
		for pid in range(players.size()):
			if not system_memory.has(pid):
				system_memory[pid] = {}
			for sys in systems:
				system_memory[pid][sys.system_id] = {
					"owner_id":      sys.owner_id,
					"fighter_count": sys.fighter_count,
					"bomber_count":  sys.bomber_count,
					"battery_count": sys.battery_count,
					"has_batteries": sys.battery_count > 0,
					"seen_turn": current_turn,
				}
		return
	# FoW disabled (FUT-06b): show all systems fully, populate memory with real data
	# so hover/status info displays actual troop counts instead of "?".
	if not game_fow_enabled:
		if not system_memory.has(current_player):
			system_memory[current_player] = {}
		for system in systems:
			system.show_system()
			system_memory[current_player][system.system_id] = {
				"owner_id":      system.owner_id,
				"fighter_count": system.fighter_count,
				"bomber_count":  system.bomber_count,
				"battery_count": system.battery_count,
				"has_batteries": system.battery_count > 0,
				"seen_turn": current_turn,
			}
		# FoW-Off: blips for all enemy fleets with size hint
		for fleet in fleets_in_transit:
			if fleet.owner_id == current_player:
				continue
			if fleet.arrival_turn == current_turn:
				continue  # Arriving this turn: let previous-turn entry age to dim naturally
			var seg = _get_fleet_segment(fleet)
			if not seg.is_empty():
				var sig := fleet.fighter_count + fleet.bomber_count * 1.5 + fleet.carrier_count * ShipTypes.CARRIER_SIGNATURE_WEIGHT
				var key := _fleet_key(fleet)
				_fleet_blip_memory[key] = {
					"pos": seg["end"], "turn": current_turn,
					"size_hint": _fleet_size_hint(sig), "owner_id": fleet.owner_id,
				}
				_write_blip_trail(_fleet_blip_memory, fleet, key, _fleet_size_hint(sig))
		_purge_blip_memory()
		return

	# Initialize memory for current player if needed
	if not system_memory.has(current_player):
		system_memory[current_player] = {}

	# Phase 3 — Shared vision: ally IDs for current player
	var ally_ids := _get_vision_ally_ids(current_player)

	# First, determine which systems are visible to current player
	var owned_systems: Array[StarSystem] = []
	var allied_systems: Array[StarSystem] = []
	for system in systems:
		if system.owner_id == current_player:
			owned_systems.append(system)
		elif system.owner_id in ally_ids:
			allied_systems.append(system)

	# Collect scan sources: {pos, radius} — owned systems/stations use MAX_SYSTEM_DISTANCE,
	# patrol fleets use their actual sensor radius (SENSOR_BASE_PATROL + ships * PER_SHIP).
	# #53: an ally's scan sources count too — shared vision extends to whatever the ally can see,
	# not just the ally's own systems (already unconditionally visible above via allied_systems).
	var scan_sources: Array = []
	for sys in owned_systems:
		scan_sources.append({"pos": sys.position, "radius": UniverseGenerator.MAX_SYSTEM_DISTANCE})
	for sys in allied_systems:
		scan_sources.append({"pos": sys.position, "radius": UniverseGenerator.MAX_SYSTEM_DISTANCE})
	for station in stations:
		if (station["owner_id"] == current_player or station["owner_id"] in ally_ids) and station["operative"]:
			scan_sources.append({"pos": station["position"], "radius": UniverseGenerator.MAX_SYSTEM_DISTANCE})
	# Patrol fleets scan the already-traveled portion of their path this turn.
	# Scan only the delta segment flown this turn: prev_pos -> current_pos.
	var patrol_corridors: Array = []  # {start, end, radius}
	for fleet in fleets_in_transit:
		if fleet.is_patrol and (fleet.owner_id == current_player or fleet.owner_id in ally_ids):
			var home_id := fleet.source_system_id if fleet.outbound else fleet.target_system_id
			var home_pos := _get_entity_world_pos(home_id)
			if home_pos == Vector2.ZERO:
				continue
			var total_p: int = fleet.fighter_count + fleet.bomber_count
			var r := minf(ShipTypes.SENSOR_MAX_RADIUS,
						  ShipTypes.SENSOR_BASE_PATROL + total_p * ShipTypes.SENSOR_PER_SHIP_PATROL)
			var tt := float(fleet.arrival_turn - fleet.departure_turn)
			var prog_prev := clampf(float(current_turn - 1 - fleet.departure_turn) / tt, 0.0, 1.0) if tt > 0.0 else 0.0
			var prog_curr := clampf(float(current_turn - fleet.departure_turn) / tt, 0.0, 1.0) if tt > 0.0 else 1.0
			var seg_start: Vector2
			var seg_end: Vector2
			if fleet.outbound:
				seg_start = home_pos.lerp(fleet.waypoint, prog_prev)
				seg_end = home_pos.lerp(fleet.waypoint, prog_curr)
			else:
				seg_start = fleet.waypoint.lerp(home_pos, prog_prev)
				seg_end = fleet.waypoint.lerp(home_pos, prog_curr)
			patrol_corridors.append({"start": seg_start, "end": seg_end, "radius": r})

	# Update visibility based on current player
	for system in systems:
		var system_visible = false
		var patrol_detail := false

		# Check if system is owned by current player or an active ally (Phase 3)
		if system.owner_id == current_player:
			system_visible = true
		elif system.owner_id in ally_ids:
			system_visible = true  # Phase 3 — always visible
		else:
			# Check point scan sources (owned stars + stations)
			for src in scan_sources:
				if system.position.distance_to(src["pos"]) <= src["radius"]:
					system_visible = true
					break
			# Check patrol corridors (full path sweep)
			if not system_visible:
				for corridor in patrol_corridors:
					var d := _point_to_segment_distance(system.position, corridor["start"], corridor["end"])
					if d <= corridor["radius"]:
						system_visible = true
						if d <= corridor["radius"] * ShipTypes.PATROL_DETAIL_RATIO:
							patrol_detail = true
							break

		if system_visible:
			system.show_system()
			system.update_visuals()
			if system.owner_id == current_player or system.owner_id in ally_ids:
				# Own and allied systems: full sensor data (Phase 3)
				system.show_fighter_count()
				system_memory[current_player][system.system_id] = {
					"owner_id": system.owner_id,
					"fighter_count": system.fighter_count,
					"bomber_count": system.bomber_count,
					"battery_count": system.battery_count,
					"has_batteries": system.battery_count > 0,
					"seen_turn": current_turn,
				}
			else:
				if patrol_detail:
					# Inner patrol zone: exact reconnaissance
					system_memory[current_player][system.system_id] = {
						"owner_id": system.owner_id,
						"fighter_count": system.fighter_count,
						"bomber_count": system.bomber_count,
						"battery_count": system.battery_count,
						"has_batteries": system.battery_count > 0,
						"seen_turn": current_turn,
					}
				else:
					# Preserve known ship/battery counts from combat intel
					var existing = system_memory[current_player].get(system.system_id, {})
					var owner_changed = existing.get("owner_id", -2) != system.owner_id
					system_memory[current_player][system.system_id] = {
						"owner_id": system.owner_id,
						"fighter_count": "?" if owner_changed else existing.get("fighter_count", "?"),
						"bomber_count": 0 if owner_changed else existing.get("bomber_count", 0),
						"battery_count": -1 if owner_changed else existing.get("battery_count", -1),
						# In multiplayer the node's battery_count is -1 (FoW-filtered by server).
						# Preserve has_batteries from existing memory (set by server) so the
						# [] indicator displays correctly even when the exact count is hidden.
						"has_batteries": (false if owner_changed else existing.get("has_batteries", system.battery_count > 0)),
						"seen_turn": current_turn if owner_changed else int(existing.get("seen_turn", -1)),
					}
				var mem = system_memory[current_player][system.system_id]
				system.show_hidden_info(mem)
		else:
			# Check if we have memory of this system
			var player_memory = system_memory[current_player]
			if player_memory.has(system.system_id):
				system.show_remembered_info(player_memory[system.system_id])
			else:
				system.hide_system()

	# Update shield line memory for fog of war (include allied systems for Phase 3)
	var combined_visible_systems: Array[StarSystem] = owned_systems + allied_systems
	_update_shield_line_memory(combined_visible_systems)

	# Update visibility overlay texture (allied territory also clears FoW — Phase 3)
	_update_visibility_texture(combined_visible_systems)

	# Radar-Blips: scan for enemy fleets within sensor range of own systems/stations
	# #55: own AND allied fleets are excluded here — they get full-parity arrows instead of blips.
	var sources = _get_sensor_sources()
	for fleet in fleets_in_transit:
		if fleet.owner_id == current_player or fleet.owner_id in ally_ids:
			continue
		var seg = _get_fleet_segment(fleet)
		if seg.is_empty():
			continue
		var signature := fleet.fighter_count + fleet.bomber_count * 1.5 + fleet.carrier_count * ShipTypes.CARRIER_SIGNATURE_WEIGHT
		var best_blip_pos := Vector2.ZERO
		var best_hint := ""
		for src in sources:
			var r_detect := minf(src["base"] + src["per_ship"] * signature, ShipTypes.SENSOR_MAX_RADIUS)
			var closest := _closest_point_on_segment(src["pos"], seg["start"], seg["end"])
			var dist: float = (src["pos"] as Vector2).distance_to(closest)
			if dist > r_detect:
				continue
			if best_blip_pos == Vector2.ZERO:
				best_blip_pos = seg["end"]
			if best_hint == "" and dist <= r_detect * src["size_ratio"]:
				best_hint = _fleet_size_hint(signature)
		if best_blip_pos != Vector2.ZERO:
			_fleet_blip_memory[_fleet_key(fleet)] = {
				"pos": best_blip_pos, "turn": current_turn, "size_hint": best_hint, "owner_id": fleet.owner_id
			}
			_write_blip_trail(_fleet_blip_memory, fleet, _fleet_key(fleet), best_hint)
	# #55: allied fleets no longer get a blip entry here — _draw_fleet_arrows() now renders them as
	# full-parity arrows instead (exact counts, ETA, in the ally's color), same as own fleets.
	# Phase 4 — Share ally's radar detections (enemy fleets detected by allied sensors)
	for ally_id in ally_ids:
		var ally_sources := _get_sensor_sources_for_player(ally_id)
		if ally_sources.is_empty():
			continue
		for fleet in fleets_in_transit:
			if fleet.owner_id == current_player or fleet.owner_id in ally_ids:
				continue  # Own and allied fleets already handled
			var fkey := _fleet_key(fleet)
			if _fleet_blip_memory.has(fkey):
				continue  # Already detected by own sensors
			var seg = _get_fleet_segment(fleet)
			if seg.is_empty():
				continue
			var sig := fleet.fighter_count + fleet.bomber_count * 1.5 + fleet.carrier_count * ShipTypes.CARRIER_SIGNATURE_WEIGHT
			var best_blip_pos := Vector2.ZERO
			var best_hint := ""
			for src in ally_sources:
				var r_detect := minf(src["base"] + src["per_ship"] * sig, ShipTypes.SENSOR_MAX_RADIUS)
				var closest := _closest_point_on_segment(src["pos"], seg["start"], seg["end"])
				var dist: float = (src["pos"] as Vector2).distance_to(closest)
				if dist > r_detect:
					continue
				if best_blip_pos == Vector2.ZERO:
					best_blip_pos = seg["end"]
				if best_hint == "" and dist <= r_detect * src["size_ratio"]:
					best_hint = _fleet_size_hint(sig)
			if best_blip_pos != Vector2.ZERO:
				_fleet_blip_memory[fkey] = {
					"pos": best_blip_pos, "turn": current_turn,
					"size_hint": best_hint, "owner_id": fleet.owner_id,
				}
				_write_blip_trail(_fleet_blip_memory, fleet, fkey, best_hint)
	_purge_blip_memory()
	_record_stats_history()  # FUT-48: idempotent per (player, turn)


## Data-only equivalent of _update_fog_of_war() for server-side use (no UI/visual calls).
## Called from game_session.gd before AiController.execute_turn() so AI has system_memory populated.
func update_system_memory_for_player(player_id: int) -> void:
	if not system_memory.has(player_id):
		system_memory[player_id] = {}

	# Phase 3 — Shared vision: allied player IDs (computed first so scan sources can use it, #53)
	var allied_ids_m := _get_vision_ally_ids(player_id)

	# #53: an ally's scan sources count too — shared vision extends to whatever the ally can see,
	# not just the ally's own systems (already unconditionally visible below via allied_ids_m).
	var scan_sources: Array = []
	for sys in systems:
		if sys.owner_id == player_id or sys.owner_id in allied_ids_m:
			scan_sources.append({"pos": sys.position, "radius": UniverseGenerator.MAX_SYSTEM_DISTANCE})
	for station in stations:
		if (station["owner_id"] == player_id or station["owner_id"] in allied_ids_m) and station["operative"]:
			scan_sources.append({"pos": station["position"], "radius": UniverseGenerator.MAX_SYSTEM_DISTANCE})
	var patrol_corridors_m: Array = []
	for fleet in fleets_in_transit:
		if fleet.is_patrol and (fleet.owner_id == player_id or fleet.owner_id in allied_ids_m):
			var home_id := fleet.source_system_id if fleet.outbound else fleet.target_system_id
			var home_pos := _get_entity_world_pos(home_id)
			if home_pos == Vector2.ZERO:
				continue
			var total_p: int = fleet.fighter_count + fleet.bomber_count
			var r := minf(ShipTypes.SENSOR_MAX_RADIUS,
						  ShipTypes.SENSOR_BASE_PATROL + total_p * ShipTypes.SENSOR_PER_SHIP_PATROL)
			var tt := float(fleet.arrival_turn - fleet.departure_turn)
			var pp := clampf(float(current_turn - 1 - fleet.departure_turn) / tt, 0.0, 1.0) if tt > 0.0 else 0.0
			var pc := clampf(float(current_turn - fleet.departure_turn) / tt, 0.0, 1.0) if tt > 0.0 else 1.0
			var seg_s: Vector2
			var seg_e: Vector2
			if fleet.outbound:
				seg_s = home_pos.lerp(fleet.waypoint, pp)
				seg_e = home_pos.lerp(fleet.waypoint, pc)
			else:
				seg_s = fleet.waypoint.lerp(home_pos, pp)
				seg_e = fleet.waypoint.lerp(home_pos, pc)
			patrol_corridors_m.append({"start": seg_s, "end": seg_e, "radius": r})

	for system in systems:
		var visible = system.owner_id == player_id or system.owner_id in allied_ids_m
		var patrol_detail_m := false
		if not visible:
			for src in scan_sources:
				if system.position.distance_to(src["pos"]) <= src["radius"]:
					visible = true
					break
			if not visible:
				for corridor in patrol_corridors_m:
					var d := _point_to_segment_distance(system.position, corridor["start"], corridor["end"])
					if d <= corridor["radius"]:
						visible = true
						if d <= corridor["radius"] * ShipTypes.PATROL_DETAIL_RATIO:
							patrol_detail_m = true
							break
		if visible:
			if system.owner_id == player_id or system.owner_id in allied_ids_m:
				# Own and allied systems: full sensor data (Phase 3)
				system_memory[player_id][system.system_id] = {
					"owner_id": system.owner_id,
					"fighter_count": system.fighter_count,
					"bomber_count": system.bomber_count,
					"battery_count": system.battery_count,
					"has_batteries": system.battery_count > 0,
					"seen_turn": current_turn,
				}
			elif patrol_detail_m:
				# Inner patrol zone: exact reconnaissance
				system_memory[player_id][system.system_id] = {
					"owner_id": system.owner_id,
					"fighter_count": system.fighter_count,
					"bomber_count": system.bomber_count,
					"battery_count": system.battery_count,
					"has_batteries": system.battery_count > 0,
					"seen_turn": current_turn,
				}
			else:
				var existing = system_memory[player_id].get(system.system_id, {})
				var owner_changed = existing.get("owner_id", -2) != system.owner_id
				system_memory[player_id][system.system_id] = {
					"owner_id": system.owner_id,
					"fighter_count": "?" if owner_changed else existing.get("fighter_count", "?"),
					"bomber_count": 0 if owner_changed else existing.get("bomber_count", 0),
					"battery_count": -1 if owner_changed else existing.get("battery_count", -1),
					"has_batteries": system.battery_count > 0,
					"seen_turn": current_turn if owner_changed else int(existing.get("seen_turn", -1)),
				}

	# FUT-49 Stufe 5 (AL-105) — Stufe 4 zum Schluss: erst die eigene Aufklaerung, dann das, was der
	# Partner ueber Dritte weiss.
	#
	# ⚠ Bewusst HIER und nicht als eigener Durchgang ueber alle Spieler. Diese Funktion hat sechs
	# Aufrufstellen, die je EINEN Spieler aktualisieren, kurz bevor er handelt; ein gemeinsamer
	# Durchgang muesste an allen sechs eingehaengt werden. Die Folge ist eine Asymmetrie von einer
	# Runde — ich bekomme, was mein Verbuendeter beim letzten Blick wusste, nicht was er jetzt weiss.
	# Das ist als Bedeutung vertretbar ("Aufklaerung reist mit Verzoegerung") und wird hier benannt
	# statt als Symmetrie ausgegeben, die es nicht gibt.
	_merge_ally_memory(player_id)


## Server-side radar scan for one player (FUT-05 Phase 3).
## Populates _mp_blip_memory[player_id] with detections for current_turn.
## Mirrors the FoW-On radar scan in _update_fog_of_war() but works for any player_id.
## Called from game_session.gd via _state_for() before serializing state for that player.
func update_blip_memory_for_player(player_id: int) -> void:
	if not _mp_blip_memory.has(player_id):
		_mp_blip_memory[player_id] = {}

	# Build sensor sources for this player (stars + operative stations + own patrol fleets)
	var sources: Array = []
	for sys in systems:
		if sys.owner_id == player_id:
			sources.append({
				"pos": sys.position,
				"base": ShipTypes.SENSOR_BASE_STAR,
				"per_ship": ShipTypes.SENSOR_PER_SHIP_STAR,
				"size_ratio": ShipTypes.SENSOR_SIZE_RATIO_STAR,
			})
	for station in stations:
		if station["owner_id"] == player_id and station["operative"]:
			sources.append({
				"pos": station["position"],
				"base": ShipTypes.SENSOR_BASE_STATION,
				"per_ship": ShipTypes.SENSOR_PER_SHIP_STATION,
				"size_ratio": ShipTypes.SENSOR_SIZE_RATIO_STATION,
			})
	for fleet in fleets_in_transit:
		if fleet.is_patrol and fleet.owner_id == player_id:
			var seg = _get_fleet_segment(fleet)
			if not seg.is_empty():
				sources.append({
					"pos": seg["start"].lerp(seg["end"], 0.5),
					"base": ShipTypes.SENSOR_BASE_PATROL,
					"per_ship": ShipTypes.SENSOR_PER_SHIP_PATROL,
					"size_ratio": ShipTypes.SENSOR_SIZE_RATIO_PATROL,
				})

	# Phase 3 — Shared vision: allied player IDs
	var allied_ids_b := _get_vision_ally_ids(player_id)

	# Scan all non-own non-allied transit fleets (sensor range check)
	for fleet in fleets_in_transit:
		if fleet.owner_id == player_id:
			continue
		if fleet.owner_id in allied_ids_b:
			continue  # Allied fleets handled separately below
		var seg = _get_fleet_segment(fleet)
		if seg.is_empty():
			continue
		var signature := fleet.fighter_count + fleet.bomber_count * 1.5 + fleet.carrier_count * ShipTypes.CARRIER_SIGNATURE_WEIGHT
		var best_blip_pos := Vector2.ZERO
		var best_hint := ""
		for src in sources:
			var r_detect := minf(src["base"] + src["per_ship"] * signature, ShipTypes.SENSOR_MAX_RADIUS)
			var closest := _closest_point_on_segment(src["pos"], seg["start"], seg["end"])
			var dist: float = (src["pos"] as Vector2).distance_to(closest)
			if dist > r_detect:
				continue
			if best_blip_pos == Vector2.ZERO:
				best_blip_pos = seg["end"]
			if best_hint == "" and dist <= r_detect * src["size_ratio"]:
				best_hint = _fleet_size_hint(signature)
		if best_blip_pos != Vector2.ZERO:
			_mp_blip_memory[player_id][_fleet_key(fleet)] = {
				"pos": best_blip_pos, "turn": current_turn, "size_hint": best_hint, "owner_id": fleet.owner_id
			}
			_write_blip_trail(_mp_blip_memory[player_id], fleet, _fleet_key(fleet), best_hint)

	# #55: allied fleets no longer get a blip entry here — the client renders them as full-parity
	# arrows instead (exact counts, ETA, in the ally's color), same as own fleets. The full Fleet
	# dict is already unconditionally included for allied owners in game_state_serializer.gd.

	# Phase 4 — Share ally's radar detections (enemy fleets detected by allied sensors)
	for ally_id in allied_ids_b:
		var ally_sources := _get_sensor_sources_for_player(ally_id)
		if ally_sources.is_empty():
			continue
		for fleet in fleets_in_transit:
			if fleet.owner_id == player_id or fleet.owner_id in allied_ids_b:
				continue  # Own and allied fleets already handled
			var fkey := _fleet_key(fleet)
			if _mp_blip_memory[player_id].has(fkey):
				continue  # Already detected by own sensors
			var seg = _get_fleet_segment(fleet)
			if seg.is_empty():
				continue
			var sig := fleet.fighter_count + fleet.bomber_count * 1.5 + fleet.carrier_count * ShipTypes.CARRIER_SIGNATURE_WEIGHT
			var best_blip_pos := Vector2.ZERO
			var best_hint := ""
			for src in ally_sources:
				var r_detect := minf(src["base"] + src["per_ship"] * sig, ShipTypes.SENSOR_MAX_RADIUS)
				var closest := _closest_point_on_segment(src["pos"], seg["start"], seg["end"])
				var dist: float = (src["pos"] as Vector2).distance_to(closest)
				if dist > r_detect:
					continue
				if best_blip_pos == Vector2.ZERO:
					best_blip_pos = seg["end"]
				if best_hint == "" and dist <= r_detect * src["size_ratio"]:
					best_hint = _fleet_size_hint(sig)
			if best_blip_pos != Vector2.ZERO:
				_mp_blip_memory[player_id][fkey] = {
					"pos": best_blip_pos, "turn": current_turn,
					"size_hint": best_hint, "owner_id": fleet.owner_id,
				}
				_write_blip_trail(_mp_blip_memory[player_id], fleet, fkey, best_hint)

	# Purge entries older than previous turn for this player
	var to_erase: Array = []
	for key in _mp_blip_memory[player_id]:
		if _mp_blip_memory[player_id][key]["turn"] < current_turn - 1:
			to_erase.append(key)
	for key in to_erase:
		_mp_blip_memory[player_id].erase(key)


func _update_visibility_texture(owned_systems: Array[StarSystem]) -> void:
	# Record the map transform so _draw() can reproject the texture after pan/zoom.
	_fow_gen_zoom   = _map_zoom
	_fow_gen_offset = _map_offset
	var viewport_size = get_viewport().get_visible_rect().size
	var img = Image.create(int(viewport_size.x), int(viewport_size.y), false, Image.FORMAT_RGBA8)

	var radius = UniverseGenerator.MAX_SYSTEM_DISTANCE
	var radius_sq = radius * radius
	var partial_radius = radius * ShipTypes.STATION_PARTIAL_SCAN_MULTIPLIER
	var partial_radius_sq = partial_radius * partial_radius

	# Collect scan centers with their radius_sq (systems + stations)
	var scan_sources: Array = []  # [{pos: Vector2, radius_sq: float}]
	for sys in owned_systems:
		scan_sources.append({"pos": sys.global_position, "radius_sq": radius_sq})
	for station in stations:
		if station["owner_id"] == current_player:
			if station["operative"]:
				scan_sources.append({"pos": station["position"], "radius_sq": radius_sq})
			elif station["build_progress"] >= ShipTypes.STATION_PARTIAL_SCAN_MIN_PROGRESS:
				scan_sources.append({"pos": station["position"], "radius_sq": partial_radius_sq})

	# PERF-01: fill by row spans, not per pixel. A circle meets a scanline in exactly ONE interval
	# (|dy| <= r -> dx = sqrt(r² - dy²)), so a row can be filled with a handful of fill_rect calls
	# instead of testing every pixel against every source. Same output, and it is what turned a
	# 5-second freeze on every fog update into milliseconds: the old loop ran width × height ×
	# sources distance tests — over 30 million on a 1080p viewport with a mid-game empire.
	for y in range(img.get_height()):
		for span in _scan_row_spans(scan_sources, y, img.get_width()):
			img.fill_rect(Rect2i(span.x, y, span.y - span.x + 1, 1), VISIBILITY_COLOR)

	visibility_texture = ImageTexture.create_from_image(img)

	# Generate enemy scan zone texture (pixels in both FoW AND enemy scan range)
	var scan_img = Image.create(int(viewport_size.x), int(viewport_size.y), false, Image.FORMAT_RGBA8)

	# Collect enemy scan centers with their scan radii
	# In placement mode, expand radii by build signature to show construction detection zone
	var enemy_scans: Array = []  # [{pos: Vector2, radius_sq: float}]
	var build_sig = ShipTypes.STATION_BUILD_SIGNATURE if station_placement_mode else 0.0
	var star_scan = ShipTypes.STATION_PASSIVE_SCAN_RANGE + build_sig
	var star_scan_sq = star_scan * star_scan
	var station_scan = UniverseGenerator.MAX_SYSTEM_DISTANCE + build_sig
	var station_scan_sq = station_scan * station_scan
	for sys in systems:
		if sys.owner_id != current_player and sys.owner_id >= 0:
			# Only include visible enemy stars (within own FoW)
			var sys_visible = false
			for source in scan_sources:
				if sys.global_position.distance_squared_to(source["pos"]) <= source["radius_sq"]:
					sys_visible = true
					break
			if sys_visible:
				enemy_scans.append({"pos": sys.global_position, "radius_sq": star_scan_sq})
	for station in stations:
		if station["owner_id"] != current_player and station["owner_id"] >= 0:
			if _is_station_visible_to(station, current_player):
				enemy_scans.append({"pos": station["position"], "radius_sq": station_scan_sq})

	# The enemy overlay is the INTERSECTION of two unions of circles. Per row both are interval
	# lists, so intersecting them is a merge — no per-pixel test of one against the other.
	if enemy_scans.size() > 0:
		for y in range(scan_img.get_height()):
			var own_spans := _scan_row_spans(scan_sources, y, scan_img.get_width())
			if own_spans.is_empty():
				continue
			for e_span in _scan_row_spans(enemy_scans, y, scan_img.get_width()):
				for o_span in own_spans:
					var x0: int = maxi(e_span.x, o_span.x)
					var x1: int = mini(e_span.y, o_span.y)
					if x0 <= x1:
						scan_img.fill_rect(Rect2i(x0, y, x1 - x0 + 1, 1), ENEMY_SCAN_COLOR)

	enemy_scan_texture = ImageTexture.create_from_image(scan_img)
	queue_redraw()


## PERF-01: the x-intervals a set of scan circles covers on one scanline, merged and clamped to the
## image. A circle covers `|dy| <= r` exactly where `dx = sqrt(r² - dy²)`, so this is the same
## inclusive test the per-pixel version did (`distance_squared <= radius_sq`), just solved for x.
func _scan_row_spans(sources: Array, y: int, width: int) -> Array[Vector2i]:
	var raw: Array[Vector2i] = []
	for source in sources:
		var pos: Vector2 = source["pos"]
		var r_sq: float = source["radius_sq"]
		var dy: float = float(y) - pos.y
		var rest: float = r_sq - dy * dy
		if rest < 0.0:
			continue                      # this row misses the circle entirely
		var dx: float = sqrt(rest)
		var x0: int = maxi(0, int(ceil(pos.x - dx)))
		var x1: int = mini(width - 1, int(floor(pos.x + dx)))
		if x0 <= x1:
			raw.append(Vector2i(x0, x1))
	if raw.size() < 2:
		return raw
	raw.sort_custom(func(a, b): return a.x < b.x)
	var merged: Array[Vector2i] = [raw[0]]
	for i in range(1, raw.size()):
		var cur: Vector2i = raw[i]
		# +1: [0,4] and [5,9] are adjacent, not disjoint — merging them saves a fill_rect call.
		if cur.x <= merged[-1].y + 1:
			merged[-1] = Vector2i(merged[-1].x, maxi(merged[-1].y, cur.y))
		else:
			merged.append(cur)
	return merged


func _update_shield_line_memory(owned_systems: Array[StarSystem]) -> void:
	if not shield_line_memory.has(current_player):
		shield_line_memory[current_player] = []

	# Build set of currently visible shield lines
	var visible_lines: Array = []
	for line in shield_lines:
		var pos_a = _get_entity_world_pos(line["system_a"])
		var pos_b = _get_entity_world_pos(line["system_b"])
		# Visible if at least one endpoint is visible to current player
		var a_visible = _get_entity_owner(line["system_a"]) == current_player
		var b_visible = _get_entity_owner(line["system_b"]) == current_player
		if not a_visible:
			for owned in owned_systems:
				if pos_a.distance_to(owned.position) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
					a_visible = true
					break
		if not b_visible:
			for owned in owned_systems:
				if pos_b.distance_to(owned.position) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
					b_visible = true
					break
		if a_visible or b_visible:
			visible_lines.append(line.duplicate())

	# Merge visible lines into memory (replace if already known, add if new)
	for vline in visible_lines:
		var found = false
		for i in range(shield_line_memory[current_player].size()):
			var mem = shield_line_memory[current_player][i]
			if _line_matches_dict(mem, vline):
				shield_line_memory[current_player][i] = vline.duplicate()
				found = true
				break
		if not found:
			shield_line_memory[current_player].append(vline.duplicate())

	# Remove from memory lines that are currently visible but no longer active
	var to_remove: Array = []
	for i in range(shield_line_memory[current_player].size()):
		var mem = shield_line_memory[current_player][i]
		# Check if both endpoints are visible - if so, we'd know if the line still exists
		var a_vis = _is_shield_endpoint_currently_visible(mem["system_a"])
		var b_vis = _is_shield_endpoint_currently_visible(mem["system_b"])
		if a_vis and b_vis:
			# Both visible - check if line still active
			var still_active = false
			for line in shield_lines:
				if _line_matches_dict(line, mem):
					still_active = true
					break
			if not still_active:
				to_remove.append(i)
	to_remove.reverse()
	for i in to_remove:
		shield_line_memory[current_player].remove_at(i)


func _show_player_transition() -> void:
	if server_mode:
		return  # GameSession drives the turn loop on the server
	# FUT-37: kick off LLM inference for all LLM players as soon as the round begins, so the model
	# thinks during other players' turns (the LLM's FoW view is stable within a round). Idempotent
	# per turn — only the first call each round actually starts the requests.
	_prefetch_llm_round()
	# Skip eliminated players
	if _is_player_eliminated(current_player):
		_advance_to_next_player()
		return

	# Deselect any selected system
	if selected_system:
		selected_system.set_selected(false)
		selected_system = null
	send_panel.visible = false
	show_fleet_arrow = false
	send_source_system = null
	send_target_system = null
	send_source_station_idx = -1
	send_target_station_idx = -1
	action_panel.visible = false
	patrol_panel.visible = false
	station_action_panel.visible = false
	order_config_panel.visible = false
	chat_panel.visible = false
	shield_select_source = null
	station_placement_mode = false
	selected_station_idx = -1
	_station_shield_source_idx = -1
	order_mode = false
	order_mode_phase = 0
	order_pending_source_id = -1
	selected_order_idx = -1
	hovered_order_idx = -1
	order_editing_idx = -1
	patrol_mode = false
	patrol_source_system = null
	hovered_patrol_fleet = null
	selected_patrol_fleet = null
	# FUT-38: reset parked-carrier interaction state at the turn boundary
	if carrier_panel:
		carrier_panel.visible = false
	selected_parked_carrier = null
	park_retask_fleet = null
	carrier_dispatch_mode = 0
	_set_button_highlighted(orders_button, false)
	_set_button_highlighted(build_station_btn, false)
	_fleet_blip_memory.clear()

	var _single_human: bool = _count_human_players() == 1

	# AI players: resolve the turn automatically. The decisions were prefetched at round start and run in
	# parallel with the human turn(s); we only wait here if they haven't finished yet.
	if players[current_player].is_ai:
		# Spectator mode: update display and wait before AI acts
		if _is_all_ai():
			# Spectator/simulation: no player actions — disable the always-visible action buttons too
			# (panel/send/order entry points are guarded by _is_all_ai() as well).
			end_turn_button.disabled = true  # auto-advancing; manual end-turn would re-enter the loop
			orders_button.disabled = true
			build_station_btn.disabled = true
			action_panel.visible = false
			send_panel.visible = false
			_update_fog_of_war()
			transition_screen.visible = false
			_update_ui()
			if ai_paused:
				turn_label.text = _t("turn_paused") % current_turn
			queue_redraw()
			await _sleep(AI_TURN_DELAY)
			while ai_paused:
				await _sleep(0.1)
			if game_ended or not game_started:
				return
		else:
			# Any game WITH a human (single-player OR hotseat): keep the transition overlay UP across the
			# whole AI/resolution phase so the previous player's map never flashes through. Name the AI
			# ("X is deciding") ONLY while genuinely waiting on an LLM that hasn't finished; a decision that
			# is already prefetched or heuristic applies instantly under the neutral "resolving" label — so
			# we never claim an AI "is deciding" after it already finished (hotseat-with-AI is no special case).
			var _pf: Dictionary = _llm_prefetch.get(current_player, {})
			var _waiting: bool = players[current_player].ai_tactic == Player.AiTactic.LLM \
				and int(_pf.get("turn", -1)) == current_turn and not bool(_pf.get("done", false))
			# HOTSEAT (multi-human): the overlay must cover the map on every AI turn to keep the next human
			# from glimpsing the current world — so keep it up and label it ("X is deciding" while waiting,
			# else the neutral "resolving"). SINGLE-player: there is no one to hide the map from, so only show
			# the overlay when we genuinely WAIT on an LLM; an instant heuristic/prefetched turn shows nothing
			# (no "resolving" flicker). Hide any leftover overlay in that instant case.
			if _single_human and not _waiting:
				transition_screen.visible = false
			else:
				transition_screen.visible = true
				continue_button.visible = false
				transition_label.text = (_t("ai_turn") % players[current_player].player_name) if _waiting else _t("resolving")
				await get_tree().process_frame
				if _stop_waiting():
					return
		await _execute_ai_turn()  # FUT-37: awaits the async LLM path; heuristic returns immediately
		# Deliberately DO NOT hide the overlay here — the next human's _on_continue_pressed hides it only
		# after that human's fog is refreshed, so the map is already correct when it is revealed (no flash).
		return

	# Human player
	if _single_human:
		# Single human: skip transition screen entirely, go straight to their turn
		_on_continue_pressed()
		return

	# Multiple humans: show transition screen
	transition_screen.visible = true
	# UI-43: and give them something to press. The AI branch above hides this button while a turn
	# resolves, and the MP wait overlay hides it too — nothing ever put it back, so it survived on the
	# scene's initial state alone. In a hotseat game WITH an AI slot that state is gone after the first
	# AI turn: from round two on, the transition screen came up with no way out of it at all.
	continue_button.visible = true
	transition_label.text = _t("player_turn") % [
		current_player + 1,
		players[current_player].player_name
	]


func _on_continue_pressed() -> void:
	# Refresh THIS player's fog + state while the transition overlay is STILL up (covering the map), then
	# hide it to reveal the already-correct map. Doing the fog update before the reveal is what prevents the
	# previous player's world from flashing through (the overlay also hid the several-second "please wait"
	# linger, since it stays up over the whole AI/resolution phase, not just this call).
	_unseal_messages_for(current_player)
	_update_fog_of_war()
	# FUT-46: standing orders run at the END of the human's turn (in _on_end_turn_pressed), AFTER their
	# manual orders — so manual redirection always wins (uniform with MP _resolve_turn).
	_update_ui()
	transition_screen.visible = false  # reveal the now-correct map
	queue_redraw()  # Redraw visibility range circles

	# Show combat reports if this player was involved in battles
	current_report_index = 0
	if pending_combat_reports.has(current_player) and pending_combat_reports[current_player].size() > 0:
		_apply_report_suspense()  # hide each battle's outcome until its report is reached
		_show_combat_report()
	else:
		# No reports — check victory now
		_check_victory()


func _update_ui() -> void:
	turn_label.text = _t("turn_num") % current_turn
	player_label.text = players[current_player].player_name
	player_label.add_theme_color_override("font_color", players[current_player].color)

	# Update star, ship, and production count
	var owned_systems = systems.filter(func(s): return s.owner_id == current_player)
	var total_stars = owned_systems.size()
	var total_ships = _get_player_total_ships(current_player)
	var total_production = 0
	for system in owned_systems:
		total_production += system.production_rate
	star_count_label.text = _t("stars") % total_stars
	ship_count_label.text = _t("ships") % total_ships
	production_label.text = _t("production") % total_production

	# Dominance relative to the average active player (100 % = average, ≥130 % = rebellion risk)
	# In multiplayer the server computes dominance over the full (non-FoW) game state; use that.
	var dom: float = _server_dominance if (_network_backend != null and _server_dominance > -2.0) else _get_player_dominance(current_player)
	if dom < 0.0:
		dominance_label.text = _t("dominance_none")
		dominance_label.remove_theme_color_override("font_color")
	else:
		var pct = int(round(dom * 100.0))
		dominance_label.text = _t("dominance") % pct
		if dom >= ShipTypes.REBELLION_DOMINANCE_FACTOR:
			dominance_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25))
		elif dom >= 1.0:
			dominance_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.2))
		else:
			dominance_label.remove_theme_color_override("font_color")

	# Update build station button
	var station_count = _count_player_stations(current_player)
	build_station_btn.text = _t("build_station_btn") % [station_count, ShipTypes.MAX_STATIONS_PER_PLAYER]
	build_station_btn.disabled = station_count >= ShipTypes.MAX_STATIONS_PER_PLAYER

	# Update fleet info
	var my_fleets = fleets_in_transit.filter(func(f): return f.owner_id == current_player)
	var fleet_text := ""
	if my_fleets.size() > 0:
		var total_fighters = 0
		var total_bombers = 0
		var total_carriers = 0
		for fleet in my_fleets:
			total_fighters += fleet.fighter_count
			total_bombers += fleet.bomber_count
			total_carriers += fleet.carrier_count
		fleet_text = _t("fleet_info_prefix") % [my_fleets.size(), total_fighters]
		if total_bombers > 0:
			fleet_text += _t("fleet_info_bombers") % total_bombers
		if total_carriers > 0:  # FUT-38: carriers in transit
			fleet_text += _t("fleet_info_carriers") % total_carriers
		fleet_text += ")"
	else:
		fleet_text = _t("no_fleets")
	# #55: allied fleets get full parity with own fleets — summarize them too, as a separate clause
	# (not merged into the own-fleet count) so it reads as "additional info", not "your fleet size".
	var ally_ids := _get_vision_ally_ids(current_player)
	var allied_fleets = fleets_in_transit.filter(func(f): return f.owner_id in ally_ids)
	if allied_fleets.size() > 0:
		var allied_fighters = 0
		var allied_bombers = 0
		var allied_carriers = 0
		for fleet in allied_fleets:
			allied_fighters += fleet.fighter_count
			allied_bombers += fleet.bomber_count
			allied_carriers += fleet.carrier_count
		fleet_text += _t("fleet_info_allied_prefix") % [allied_fleets.size(), allied_fighters]
		if allied_bombers > 0:
			fleet_text += _t("fleet_info_bombers") % allied_bombers
		if allied_carriers > 0:
			fleet_text += _t("fleet_info_carriers") % allied_carriers
		fleet_text += ")"
	fleet_info_label.text = fleet_text

	system_info_label.text = ""

	# Chat button — always available in a live game (talk to any player, human or AI incl. the LLM AI);
	# FUT-45: independent of the diplomacy module, and shown in SP too. Diplomacy (D) button — only when
	# the diplomacy module is enabled for this game.
	var in_live_game := game_started and not server_mode
	chat_button.visible = in_live_game
	if not in_live_game:
		chat_panel.visible = false
	# FUT-48: statistics button follows the same rule — a live game, any mode.
	if _stats_button:
		_stats_button.visible = in_live_game
		if not in_live_game and _stats_screen:
			_stats_screen.visible = false
	var show_diplo := in_live_game and game_ruleset != null and game_ruleset.diplomacy
	diplomacy_button.visible = show_diplo
	if not show_diplo:
		diplomacy_panel.visible = false
	diplomacy_button.modulate = BTN_ACTIVE if (_diplomacy_notify and not _diplomacy_panel_open) else BTN_AVAILABLE

	# Hide the bottom-right seed display while the chat or diplomacy panel is open — both sit on the right
	# edge and would otherwise overlap it.
	if _seed_label:
		_seed_label.visible = game_started and not chat_panel.visible and not diplomacy_panel.visible


func _get_player_total_ships(player_id: int) -> int:
	var total = 0
	# Ships in owned systems
	for system in systems:
		if system.owner_id == player_id:
			total += system.fighter_count + system.bomber_count
	# Ships in stations
	for station in stations:
		if station["owner_id"] == player_id:
			total += station["fighter_count"] + station["bomber_count"]
	# Ships in transit
	for fleet in fleets_in_transit:
		if fleet.owner_id == player_id:
			total += fleet.fighter_count + fleet.bomber_count
	return total


## Returns the dominance ratio for player_id (1.0 = average, ≥1.3 = rebellion risk).
## Returns -1.0 if fewer than 2 active players exist (dominance is undefined then).
## Uses the same weighted power formula as _process_rebellions().
func _get_player_dominance(player_id: int) -> float:
	var active: Array[int] = []
	for i in range(player_count):
		if not _is_player_eliminated(i):
			active.append(i)
	if active.size() < 2:
		return -1.0

	var power_scores: Dictionary = {}
	for pid in active:
		var sys_count: int = 0
		var combat: float = 0.0
		var prod: int = 0
		for sys in systems:
			if sys.owner_id == pid:
				sys_count += 1
				combat += sys.fighter_count + sys.bomber_count * (ShipTypes.BOMBER_ATTACK / ShipTypes.FIGHTER_ATTACK)
				prod += sys.production_rate
		for fleet in fleets_in_transit:
			if fleet.owner_id == pid:
				combat += fleet.fighter_count + fleet.bomber_count * (ShipTypes.BOMBER_ATTACK / ShipTypes.FIGHTER_ATTACK)
		for station in stations:
			if station["operative"] and station["owner_id"] == pid:
				combat += station["fighter_count"] + station["bomber_count"] * (ShipTypes.BOMBER_ATTACK / ShipTypes.FIGHTER_ATTACK)
		power_scores[pid] = (
			sys_count * ShipTypes.REBELLION_DOMINANCE_WEIGHT_SYSTEMS
			+ combat * ShipTypes.REBELLION_DOMINANCE_WEIGHT_COMBAT
			+ prod * ShipTypes.REBELLION_DOMINANCE_WEIGHT_PRODUCTION
		)

	var total_power: float = 0.0
	for pid in power_scores:
		total_power += power_scores[pid]
	var avg_power: float = total_power / float(active.size())

	if avg_power <= 0.0:
		return -1.0
	return power_scores.get(player_id, 0.0) / avg_power


## #54: true while state-changing map actions must be blocked — SP hotseat's other-player
## transition / the brief MP turn-resolution moment (transition_screen), or normal-mode MP's
## "my orders are in, waiting on others" period (_mp_waiting_lock, which deliberately does NOT
## raise transition_screen so chat/diplomacy and read-only selection stay usable). Gates only
## MUTATING entry points (double-click action panels, right-click send, mode-entry toolbar
## buttons) — plain single-click select/info is intentionally exempt, see _on_system_clicked.
func _map_actions_blocked() -> bool:
	return transition_screen.visible or _mp_waiting_lock


## #57: guard for every entry point that ISSUES an order, checked in the handler itself rather than
## only where a flow is entered.
##
## Gating entry points alone left two ways through. A panel opened BEFORE "End Turn" stays on
## screen afterwards, so its buttons (send confirm, production, station build) were still live; and
## touch tap-to-send needs no mode at all, only a selected source — and selection is read-only, so
## it is deliberately still allowed under the lock. Both mattered because an order does not simply
## no-op: main.gd mutates the local board optimistically BEFORE calling the backend, while the
## server rejects the order outright (orders_submitted). The result was a fleet that existed only on
## the sender's screen — invisible to everyone else, including an ally — until the next state
## snapshot silently reverted it.
##
## Returns true (and says so in the info label) when the order must not be issued. Safe on the
## server and in simulation: neither raises transition_screen nor the wait lock.
func _orders_locked() -> bool:
	if not _map_actions_blocked():
		return false
	if _mp_waiting_lock:
		system_info_label.text = _t("orders_locked_wait")
	return true


## #54: called right as the read-only MP wait period begins (local player just submitted in
## normal mode). Any mode the player was still mid-flow in gets force-cancelled so no half-open
## mutating flow (whose target clicks would otherwise silently no-op under the new lock) survives
## into the wait period.
func _cancel_all_action_modes() -> void:
	if order_mode:
		_exit_order_mode()
	if patrol_mode:
		patrol_mode = false
		patrol_source_system = null
	if intercept_mode:
		intercept_mode = false
		intercept_source_system = null
	gift_fleet_mode = false
	shield_select_source = null
	_station_shield_source_idx = -1
	if station_placement_mode:
		station_placement_mode = false
		_set_button_highlighted(build_station_btn, false)
	carrier_dispatch_mode = 0
	if park_mode:
		park_mode = false
		park_source_system = null
		park_retask_fleet = null
	# #57: a panel opened BEFORE the lock stays on screen and keeps its buttons clickable, so
	# cancelling the MODES was never enough — close every panel that can issue an order too. The
	# read-only ones (chat, diplomacy, combat reports, help) deliberately stay open, that is the
	# whole point of the non-blocking wait (#54).
	if send_panel.visible:
		_on_send_cancelled()
	action_panel.visible = false
	station_action_panel.visible = false
	patrol_panel.visible = false
	order_config_panel.visible = false
	if carrier_panel:
		carrier_panel.visible = false
	selected_parked_carrier = null
	show_fleet_arrow = false
	queue_redraw()


func _on_system_clicked(system: StarSystem) -> void:
	if game_ended or transition_screen.visible or combat_report_screen.visible:
		return
	if order_config_panel.visible:
		return
	if send_panel.visible:
		# #51: close the dialog and fall through — the click then selects this star normally,
		# same as if the dialog hadn't been open (source selection is untouched by the cancel).
		_on_send_cancelled()

	# FUT-38: dispatching a selected parked carrier to a target system
	if carrier_dispatch_mode > 0 and selected_parked_carrier != null:
		if carrier_dispatch_mode == 1:
			_dispatch_carrier_to_system(selected_parked_carrier, system)
		elif carrier_dispatch_mode == 2:
			_launch_fighters_to_system(selected_parked_carrier, system)
		carrier_dispatch_mode = 0
		return

	# A normal system click dismisses a lingering parked-carrier panel
	if carrier_panel and carrier_panel.visible:
		carrier_panel.visible = false
		selected_parked_carrier = null

	# Order mode: source/target selection
	if order_mode:
		if order_mode_phase == 0:
			if system.owner_id != current_player:
				system_info_label.text = _t("only_owned")
				return
			order_pending_source_id = system.system_id
			# Mark source system as selected
			if selected_system and selected_system != system:
				selected_system.set_selected(false)
			selected_system = system
			system.set_selected(true)
			order_mode_phase = 1
			system_info_label.text = _t("click_target")
			return
		elif order_mode_phase == 1:
			_open_order_config(order_pending_source_id, system.system_id)
			return

	# Phase 5 — Gift Fleet mode: pick an allied star as destination
	if gift_fleet_mode:
		gift_fleet_mode = false
		if selected_system and selected_system.owner_id == current_player \
				and selected_system.get_total_ships() > 0 \
				and _are_allied(current_player, system.owner_id):
			_start_send_fleet(selected_system, system)
		elif not _are_allied(current_player, system.owner_id):
			system_info_label.text = _t("gift_fleet_no_allied_star")
			if selected_system and selected_system.owner_id == current_player:
				_show_owned_system_info(selected_system)
				_show_action_panel(selected_system)
		return

	# Station shield source selection mode (station -> system)
	if _station_shield_source_idx >= 0:
		_try_activate_shield_mixed_station_to_system(_station_shield_source_idx, system)
		_station_shield_source_idx = -1
		return

	# Shield partner selection mode
	if shield_select_source:
		_try_activate_shield(shield_select_source, system)
		return

	# UI-01a: Tap-to-send is TOUCH-ONLY (no right button). On desktop, sending moved to the
	# RIGHT mouse button (_on_system_right_clicked) so a left-click always just selects a star.
	# #57: this is the one MUTATING path reachable from a plain single click — it needs no mode,
	# only a selected source, and selection stays allowed under the wait lock on purpose. Skip
	# straight to selection while locked instead of opening a send dialog the server would reject.
	if _touch_mode and not _map_actions_blocked():
		# If a station is selected as source and we tap a system, send fleet from station
		if selected_station_idx >= 0:
			var src = stations[selected_station_idx]
			if src["owner_id"] == current_player and (src["fighter_count"] + src["bomber_count"]) > 0:
				_start_send_fleet_from_station(selected_station_idx, system)
				return

		# If we have an owned source selected and tap a different system, send fleet
		if selected_system and selected_system != system:
			if selected_system.owner_id == current_player and selected_system.get_total_ships() > 0:
				_start_send_fleet(selected_system, system)
				return
			# Non-owned system selected: fall through to select new system

	# Toggle selection on same system
	if selected_system == system:
		system.set_selected(false)
		selected_system = null
		send_panel.visible = false
		action_panel.visible = false
		patrol_panel.visible = false
		patrol_mode = false
		patrol_source_system = null
		show_fleet_arrow = false
		queue_redraw()
		system_info_label.text = ""
		return

	# Select new system (single click: info only, no action panel)
	if selected_system:
		selected_system.set_selected(false)
	selected_system = system
	selected_station_idx = -1
	system.set_selected(true)
	send_panel.visible = false
	action_panel.visible = false
	patrol_panel.visible = false
	patrol_mode = false
	patrol_source_system = null
	station_action_panel.visible = false
	show_fleet_arrow = false
	queue_redraw()

	_show_system_info(system)


## UI-01a: Right-click on a target system dispatches a fleet from the currently selected
## source (owned system OR station). Desktop-only — left-click always just selects now.
## UI-01c: right-click on the dialog's current target cancels it; #51: right-click on a
## DIFFERENT star while the dialog is open re-targets it there instead. Modal target-selection
## flows (order/gift/shield/carrier/patrol/intercept/park) keep their own left-click handling, so
## we ignore right-click there and fall through WITHOUT consuming so _unhandled_input can cancel
## those modes.
## The right DOUBLE-click (Send Max, UI-01b) is detected earlier in _input() — see there.
func _on_system_right_clicked(system: StarSystem) -> void:
	if game_ended or _map_actions_blocked() or combat_report_screen.visible:
		return
	if order_config_panel.visible:
		return
	if order_mode or gift_fleet_mode or shield_select_source != null \
			or _station_shield_source_idx >= 0 or carrier_dispatch_mode > 0 \
			or patrol_mode or intercept_mode or park_mode or station_placement_mode:
		return

	# UI-01c: right-click on the dialog's current target cancels it. #51: right-click on a
	# DIFFERENT star re-targets the dialog there instead of cancelling. Park/reload sends have
	# fixed target semantics (carrier hold point / reload source), so those still just cancel.
	if send_panel.visible:
		if system == send_target_system or send_is_park or send_is_reload:
			_on_send_cancelled()
			get_viewport().set_input_as_handled()
			return
		# else: fall through to retarget via _right_dispatch_from_source below

	# Single right-click: open the send dialog from the selected source (or re-target it, #51)
	if _right_dispatch_from_source(system, false):
		get_viewport().set_input_as_handled()


## Opens the send dialog from the currently selected source (station or system) to `target`.
## When `send_max` is true, immediately confirms Send Max. Returns true if a dispatch started.
func _right_dispatch_from_source(target: StarSystem, send_max: bool) -> bool:
	if selected_station_idx >= 0:
		var src = stations[selected_station_idx]
		if src["owner_id"] == current_player and (src["fighter_count"] + src["bomber_count"]) > 0:
			_start_send_fleet_from_station(selected_station_idx, target)
			if send_max:
				_on_send_max_confirmed()
			return true
		return false
	if selected_system and selected_system != target \
			and selected_system.owner_id == current_player and selected_system.get_total_ships() > 0:
		_start_send_fleet(selected_system, target)
		if send_max:
			_on_send_max_confirmed()
		return true
	return false


func _on_system_double_clicked(system: StarSystem) -> void:
	if game_ended or _map_actions_blocked() or combat_report_screen.visible:
		return
	if send_panel.visible:
		if system == send_target_system:
			_on_send_max_confirmed()
		return

	# Order mode double-click on target = instant order (garrison 0/0)
	if order_mode and order_mode_phase == 1:
		_create_instant_order(order_pending_source_id, system.system_id)
		return

	if system.owner_id != current_player:
		return

	# Ensure system is selected (first click of double-click may have toggled)
	if selected_system and selected_system != system:
		selected_system.set_selected(false)
	selected_system = system
	system.set_selected(true)
	_show_owned_system_info(system)
	_show_action_panel(system)


func _show_system_info(system: StarSystem) -> void:
	if system.owner_id == current_player:
		_show_owned_system_info(system)
	else:
		var select_info: String
		if system.owner_id == ShipTypes.MARAUDER_OWNER_ID:
			select_info = _t("sys_owned") % [system.system_name, _t("marauders"), system.production_rate]
		elif system.owner_id < 0:
			if system.is_rebel:
				var eff_rate: int = max(ShipTypes.MIN_PRODUCTION_RATE, system.production_rate - system.rebel_production_decay)
				select_info = _t("sys_rebel") % [system.system_name, eff_rate, ShipTypes.REBELLION_PRODUCTION_DECAY]
			else:
				select_info = _t("sys_neutral") % [system.system_name, system.production_rate]
		else:
			select_info = _t("sys_owned") % [system.system_name, players[system.owner_id].player_name, system.production_rate]
		var memory = system_memory[current_player].get(system.system_id, {})
		select_info += _format_intel_text(memory, system)
		system_info_label.text = select_info


## Format combat intel for info text (hover and selection)
func _format_intel_text(memory: Dictionary, system: StarSystem) -> String:
	var text = ""
	var known_fighters = memory.get("fighter_count", "?")
	var known_bombers = memory.get("bomber_count", 0)
	var known_batteries = memory.get("battery_count", -1)

	if known_fighters is int:
		if known_bombers > 0:
			text += " (%d F / %d B)" % [known_fighters, known_bombers]
		else:
			text += " (%d F)" % known_fighters

	if known_batteries > 0:
		text += " [(%d) bat.]" % known_batteries
	elif system.battery_count > 0:
		text += " [batteries]"

	return text


func _show_owned_system_info(system: StarSystem) -> void:
	var info = _t("sys_ships") % [
		system.system_name, system.fighter_count, system.bomber_count, system.production_rate
	]
	if system.battery_count > 0:
		info += _t("sys_batteries_bracket") % system.battery_count
	if system.carrier_count > 0:
		info += _t("sys_carriers_bracket") % system.carrier_count
	info += "\n%s" % system.get_production_mode_string()
	system_info_label.text = info


func _show_action_panel(system: StarSystem) -> void:
	if _is_all_ai():
		return  # spectator/simulation: no player actions
	# Cyan = active mode, white = available, dim+disabled = unavailable.
	var mode := system.production_mode

	produce_fighters_btn.disabled = false
	produce_fighters_btn.modulate = BTN_ACTIVE if mode == StarSystem.ProductionMode.FIGHTERS else BTN_AVAILABLE
	produce_bombers_btn.disabled  = false
	produce_bombers_btn.modulate  = BTN_ACTIVE if mode == StarSystem.ProductionMode.BOMBERS  else BTN_AVAILABLE

	var _at_max_rate = system.production_rate >= ShipTypes.MAX_PRODUCTION_RATE
	upgrade_btn.disabled = _at_max_rate
	upgrade_btn.modulate = BTN_ACTIVE if mode == StarSystem.ProductionMode.UPGRADE else (BTN_DIM if _at_max_rate else BTN_AVAILABLE)

	var _at_max_batteries = system.battery_count >= ShipTypes.MAX_BATTERIES
	build_battery_btn.disabled = _at_max_batteries
	build_battery_btn.modulate = BTN_ACTIVE if mode == StarSystem.ProductionMode.BATTERY_BUILD else (BTN_DIM if _at_max_batteries else BTN_AVAILABLE)

	var shield_line_count = _count_shield_lines_for_system(system.system_id)
	var _shield_unavailable = (system.battery_count < ShipTypes.SHIELD_MIN_BATTERIES or
							   shield_line_count >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM)
	activate_shield_btn.disabled = _shield_unavailable
	activate_shield_btn.modulate = BTN_ACTIVE if mode == StarSystem.ProductionMode.SHIELD_ACTIVATE else (BTN_DIM if _shield_unavailable else BTN_AVAILABLE)

	# Update button text to show current state
	produce_fighters_btn.text = _t("prod_fighters")
	produce_bombers_btn.text = _t("prod_bombers")
	upgrade_btn.text = _t("upgrade_prod") % [system.production_rate, ShipTypes.MAX_PRODUCTION_RATE]
	build_battery_btn.text = _t("build_battery") % [system.battery_count, ShipTypes.MAX_BATTERIES]
	activate_shield_btn.text = _t("activate_shield") % [shield_line_count, ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM]

	# Patrol button: FUT-45 P4 hide when module off; else disabled when FoW is off (no sensor purpose)
	patrol_btn.visible = game_ruleset.patrols
	if not game_fow_enabled:
		patrol_btn.disabled = true
		patrol_btn.modulate = BTN_DIM
	else:
		patrol_btn.disabled = false
		patrol_btn.modulate = BTN_AVAILABLE
	cancel_patrol_btn.visible = false

	# Intercept button: FUT-45 P4 hide when module off; else FoW required + system must have ships
	intercept_btn.visible = game_ruleset.intercept
	var has_ships := (system.fighter_count > 0 or system.bomber_count > 0)
	if not game_fow_enabled or not has_ships:
		intercept_btn.disabled = true
		intercept_btn.modulate = BTN_DIM
	else:
		intercept_btn.disabled = false
		intercept_btn.modulate = BTN_AVAILABLE

	# Gift Fleet button (Phase 5): a DIPLOMACY action — FUT-45 P3 hide when diplomacy off; else needs an ally
	gift_fleet_btn.visible = game_ruleset.diplomacy
	var has_ally := not _get_ally_ids(current_player).is_empty()
	gift_fleet_btn.disabled = not has_ally
	gift_fleet_btn.modulate = BTN_AVAILABLE if has_ally else BTN_DIM

	# Park Carrier button (FUT-38): FUT-45 P4 gate on carriers module; shown when the system holds a carrier
	park_carrier_btn.visible = game_ruleset.carriers and system.carrier_count > 0
	park_carrier_btn.disabled = false
	park_carrier_btn.modulate = BTN_AVAILABLE

	# Position action panel
	_position_action_panel()
	action_panel.visible = true


func _position_action_panel() -> void:
	if not selected_system:
		return

	var viewport_size = get_viewport().get_visible_rect().size
	var panel_size = action_panel.size
	var margin = 20.0
	var star_margin = 60.0

	var system_pos = selected_system.global_position
	var system_radius = selected_system._get_radius()

	# Try to position to the right of the system
	var panel_pos = Vector2(
		system_pos.x + system_radius + star_margin,
		system_pos.y - panel_size.y / 2.0
	)

	# Clamp to viewport
	panel_pos.x = clamp(panel_pos.x, margin, viewport_size.x - panel_size.x - margin)
	panel_pos.y = clamp(panel_pos.y, margin + 50, viewport_size.y - panel_size.y - margin)

	action_panel.position = panel_pos


func _on_produce_fighters_pressed() -> void:
	if _orders_locked():  # #57
		return
	if selected_system and selected_system.owner_id == current_player:
		selected_system.set_production_mode(StarSystem.ProductionMode.FIGHTERS)
		_game_logger.log_production_change(current_turn, current_player, false,
			selected_system.system_id, StarSystem.ProductionMode.FIGHTERS)
		if _network_backend != null:
			_network_backend.set_production(selected_system.system_id, StarSystem.ProductionMode.FIGHTERS)
		elif _is_hotseat():  # FUT-46 H2
			_queue_hotseat_order({"type": "set_production", "system_id": selected_system.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})
		_show_owned_system_info(selected_system)
		action_panel.visible = false


func _on_produce_bombers_pressed() -> void:
	if _orders_locked():  # #57
		return
	if selected_system and selected_system.owner_id == current_player:
		selected_system.set_production_mode(StarSystem.ProductionMode.BOMBERS)
		_game_logger.log_production_change(current_turn, current_player, false,
			selected_system.system_id, StarSystem.ProductionMode.BOMBERS)
		if _network_backend != null:
			_network_backend.set_production(selected_system.system_id, StarSystem.ProductionMode.BOMBERS)
		elif _is_hotseat():  # FUT-46 H2
			_queue_hotseat_order({"type": "set_production", "system_id": selected_system.system_id, "mode": StarSystem.ProductionMode.BOMBERS})
		_show_owned_system_info(selected_system)
		action_panel.visible = false


func _on_upgrade_pressed() -> void:
	if _orders_locked():  # #57
		return
	if selected_system and selected_system.owner_id == current_player:
		selected_system.set_production_mode(StarSystem.ProductionMode.UPGRADE)
		_game_logger.log_production_change(current_turn, current_player, false,
			selected_system.system_id, StarSystem.ProductionMode.UPGRADE)
		if _network_backend != null:
			_network_backend.set_production(selected_system.system_id, StarSystem.ProductionMode.UPGRADE)
		elif _is_hotseat():  # FUT-46 H2
			_queue_hotseat_order({"type": "set_production", "system_id": selected_system.system_id, "mode": StarSystem.ProductionMode.UPGRADE})
		_show_owned_system_info(selected_system)
		action_panel.visible = false


func _on_build_battery_pressed() -> void:
	if _orders_locked():  # #57
		return
	if selected_system and selected_system.owner_id == current_player:
		selected_system.set_production_mode(StarSystem.ProductionMode.BATTERY_BUILD)
		_game_logger.log_production_change(current_turn, current_player, false,
			selected_system.system_id, StarSystem.ProductionMode.BATTERY_BUILD)
		if _network_backend != null:
			_network_backend.set_production(selected_system.system_id, StarSystem.ProductionMode.BATTERY_BUILD)
		elif _is_hotseat():  # FUT-46 H2
			_queue_hotseat_order({"type": "set_production", "system_id": selected_system.system_id, "mode": StarSystem.ProductionMode.BATTERY_BUILD})
		_show_owned_system_info(selected_system)
		action_panel.visible = false



func _on_activate_shield_pressed() -> void:
	if _orders_locked():  # #57
		return
	if not game_ruleset.shields:
		return  # FUT-45 P3: shields module off
	if selected_system and selected_system.owner_id == current_player:
		shield_select_source = selected_system
		action_panel.visible = false
		system_info_label.text = _t("select_shield_partner")


func _try_activate_shield(source: StarSystem, target: StarSystem, is_ai: bool = false) -> void:
	# Validation
	if source.system_id == target.system_id:
		system_info_label.text = _t("shield_same")
		shield_select_source = null
		return

	if source.owner_id != current_player:
		system_info_label.text = _t("shield_source_own")
		shield_select_source = null
		return

	if target.owner_id != current_player:
		system_info_label.text = _t("shield_target_own")
		shield_select_source = null
		return

	if target.battery_count < ShipTypes.SHIELD_MIN_BATTERIES:
		system_info_label.text = _t("shield_target_bat") % ShipTypes.SHIELD_MIN_BATTERIES
		shield_select_source = null
		return

	if source.battery_count < ShipTypes.SHIELD_MIN_BATTERIES:
		system_info_label.text = _t("shield_source_bat") % ShipTypes.SHIELD_MIN_BATTERIES
		shield_select_source = null
		return

	var distance = source.get_distance_to(target)
	if distance > UniverseGenerator.MAX_SYSTEM_DISTANCE:
		system_info_label.text = _t("shield_too_far")
		shield_select_source = null
		return

	if _count_shield_lines_for_system(source.system_id) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		system_info_label.text = _t("shield_source_max")
		shield_select_source = null
		return

	if _count_shield_lines_for_system(target.system_id) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		system_info_label.text = _t("shield_target_max")
		shield_select_source = null
		return

	# Check for duplicate line
	if _shield_line_matches(source.system_id, target.system_id):
		system_info_label.text = _t("shield_exists")
		shield_select_source = null
		return

	# Check if either system is already activating
	if source.production_mode == StarSystem.ProductionMode.SHIELD_ACTIVATE:
		system_info_label.text = _t("shield_source_activating")
		shield_select_source = null
		return
	if target.production_mode == StarSystem.ProductionMode.SHIELD_ACTIVATE:
		system_info_label.text = _t("shield_target_activating")
		shield_select_source = null
		return

	# Check structure limit
	if not _can_add_shield_structure(source.system_id, target.system_id, current_player):
		system_info_label.text = _t("shield_max_structures") % ShipTypes.MAX_SHIELD_STRUCTURES
		shield_select_source = null
		return

	# All checks passed - activate
	if _network_backend != null:
		_network_backend.activate_shield(source.system_id, target.system_id)
	elif _is_hotseat():  # FUT-46 H2
		_queue_hotseat_order({"type": "activate_shield", "system_a": source.system_id, "system_b": target.system_id})
	source.set_production_mode(StarSystem.ProductionMode.SHIELD_ACTIVATE)
	source.shield_activate_partner_id = target.system_id
	target.set_production_mode(StarSystem.ProductionMode.SHIELD_ACTIVATE)
	target.shield_activate_partner_id = source.system_id

	shield_activations.append({
		"system_a": source.system_id,
		"system_b": target.system_id,
		"owner_id": current_player,
		"progress": 0
	})
	_game_logger.log_production_change(current_turn, current_player, is_ai,
		source.system_id, StarSystem.ProductionMode.SHIELD_ACTIVATE)

	shield_select_source = null
	system_info_label.text = _t("shield_started") % [source.system_name, target.system_name]
	_show_owned_system_info(source)
	queue_redraw()


func _count_shield_lines_for_system(system_id: int) -> int:
	var count = 0
	for line in shield_lines:
		if line["system_a"] == system_id or line["system_b"] == system_id:
			count += 1
	for act in shield_activations:
		if act["system_a"] == system_id or act["system_b"] == system_id:
			count += 1
	return count


func _shield_line_matches(id_a: int, id_b: int) -> bool:
	for line in shield_lines:
		if (line["system_a"] == id_a and line["system_b"] == id_b) or \
		   (line["system_a"] == id_b and line["system_b"] == id_a):
			return true
	for act in shield_activations:
		if (act["system_a"] == id_a and act["system_b"] == id_b) or \
		   (act["system_a"] == id_b and act["system_b"] == id_a):
			return true
	return false


## Check if adding a shield line between two systems would exceed the MAX_SHIELD_STRUCTURES limit.
## Uses BFS to count connected components in the shield graph.
func _can_add_shield_structure(id_a: int, id_b: int, owner_id: int) -> bool:
	# Build adjacency from existing lines + activations for this owner
	var adj: Dictionary = {}
	for line in shield_lines:
		if line["owner_id"] != owner_id:
			continue
		var a = line["system_a"]
		var b = line["system_b"]
		if not adj.has(a):
			adj[a] = []
		if not adj.has(b):
			adj[b] = []
		adj[a].append(b)
		adj[b].append(a)
	for act in shield_activations:
		if act["owner_id"] != owner_id:
			continue
		var a = act["system_a"]
		var b = act["system_b"]
		if not adj.has(a):
			adj[a] = []
		if not adj.has(b):
			adj[b] = []
		adj[a].append(b)
		adj[b].append(a)

	# If both nodes are already in the same component, adding this edge doesn't create a new structure
	var a_in = adj.has(id_a)
	var b_in = adj.has(id_b)

	if a_in and b_in:
		# BFS from id_a to see if id_b is reachable
		var visited: Dictionary = {}
		var queue: Array = [id_a]
		visited[id_a] = true
		while queue.size() > 0:
			var current = queue.pop_front()
			if current == id_b:
				return true  # Same component, no new structure
			for neighbor in adj.get(current, []):
				if not visited.has(neighbor):
					visited[neighbor] = true
					queue.append(neighbor)
		# Different components - this would merge them, reducing structure count
		return true  # Merging is always fine

	if not a_in and not b_in:
		# Both new - creates a new structure. Count existing structures
		var structure_count = _count_shield_structures(adj)
		return structure_count < ShipTypes.MAX_SHIELD_STRUCTURES

	# One is in an existing structure, the other is new - extends existing structure
	return true


func _count_shield_structures(adj: Dictionary) -> int:
	if adj.is_empty():
		return 0
	var visited: Dictionary = {}
	var count = 0
	for node in adj:
		if visited.has(node):
			continue
		count += 1
		var queue: Array = [node]
		visited[node] = true
		while queue.size() > 0:
			var current = queue.pop_front()
			for neighbor in adj.get(current, []):
				if not visited.has(neighbor):
					visited[neighbor] = true
					queue.append(neighbor)
	return count


func _input(event: InputEvent) -> void:
	# Detect hardware keyboard: any real key press marks it as present.
	if _touch_mode and not _has_hw_keyboard \
			and event is InputEventKey and not event.echo \
			and event.physical_keycode != KEY_NONE:
		_has_hw_keyboard = true
		# Chat input row can now be used without the virtual keyboard.
		var ir := get_node_or_null("HUD/ChatPanel/VBox/InputRow")
		if ir:
			ir.visible = true

	# On touch devices: intercept screen-touch on setup screen to force
	# LineEdit focus + virtual keyboard.
	if _touch_mode and setup_screen.visible \
			and event is InputEventScreenTouch and event.pressed:
		for le in _get_all_ui_children(setup_screen):
			if le is LineEdit and le.is_visible_in_tree():
				var le_edit := le as LineEdit
				var r: Rect2 = le_edit.get_global_rect()
				if r.has_point(event.position):
					_show_name_dialog(le_edit)
					get_viewport().set_input_as_handled()
					return

	# UI-01b: right DOUBLE-click on a star = Send Max. Detected here in _input() — which runs
	# BEFORE GUI and physics picking — so it works even when the send dialog overlaps the target
	# star (the panel would otherwise eat the second click), and it uses our own timing rather
	# than the OS/physics double_click flag (which physics picking does not reliably propagate).
	# The FIRST right-click is not consumed here and falls through to the Area2D handler, which
	# opens the send dialog; the SECOND, if it lands on the same star within RIGHT_DOUBLE_CLICK_MS,
	# is the double → Send Max.
	if not _touch_mode and game_started and not game_ended \
			and not setup_screen.visible and not transition_screen.visible \
			and not combat_report_screen.visible and not order_config_panel.visible \
			and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT \
			and event.pressed:
		if not (order_mode or gift_fleet_mode or shield_select_source != null \
				or _station_shield_source_idx >= 0 or carrier_dispatch_mode > 0 \
				or patrol_mode or intercept_mode or park_mode or station_placement_mode):
			var sys := _system_at_world(_map_to_world(event.position))
			if sys != null:
				var now: int = Time.get_ticks_msec()
				var is_double: bool = _last_rmb_target_id == sys.system_id \
						and (now - _last_rmb_ms) <= ShipTypes.RIGHT_DOUBLE_CLICK_MS
				_last_rmb_ms = now
				_last_rmb_target_id = sys.system_id
				if is_double:
					_last_rmb_ms = 0  # break the chain so a third click isn't a fresh "first"
					if send_panel.visible and send_target_system == sys:
						_on_send_max_confirmed()
					else:
						_right_dispatch_from_source(sys, true)
					get_viewport().set_input_as_handled()
					return


## Returns the star system whose hit-circle contains world_pos, or null. Uses the same
## radius as the touch tap hit-test (Area2D CircleShape2D, fallback 20px).
func _system_at_world(world_pos: Vector2) -> StarSystem:
	for system in systems:
		var col: CollisionShape2D = system.get_node("Area2D/CollisionShape2D")
		var radius: float = (col.shape as CircleShape2D).radius if col.shape is CircleShape2D else 20.0
		if system.position.distance_to(world_pos) <= radius:
			return system
	return null


func _unhandled_input(event: InputEvent) -> void:
	# ── Touch input (Phase 2+: gesture state machine) ──────────────────────
	# Only consume touch when the game is running — during setup/lobby screens
	# the GUI (LineEdit, Buttons) must receive the events to gain focus.
	if _touch_mode and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		if game_started and not setup_screen.visible:
			_touch_handler.process_event(event)
			get_viewport().set_input_as_handled()
		return

	# ── Desktop map zoom (mouse wheel) + pan (middle-mouse drag) ───────────
	if event is InputEventMouseButton and false:  # wheel zoom disabled (no scroll fallback)
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom_around_point(get_viewport().get_mouse_position(), _map_zoom * (1.0 + MAP_ZOOM_STEP))
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom_around_point(get_viewport().get_mouse_position(), _map_zoom * (1.0 - MAP_ZOOM_STEP))
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		_map_offset += event.relative
		_apply_map_transform()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		if _is_all_ai() and game_started and not game_ended:
			ai_paused = !ai_paused
			if ai_paused:
				turn_label.text = _t("turn_paused") % current_turn
			else:
				turn_label.text = _t("turn_num") % current_turn
			get_viewport().set_input_as_handled()
			return

	# UI-01c/#51: left or right click while the send dialog is open cancels it. If the pointer is
	# over a star at that moment, the SAME click also acts on it immediately — left selects it,
	# right retargets the dialog there — via the same handlers Area2D physics picking would call.
	# Picking never gets a chance to fire here, though: this handler runs first and, being the one
	# that calls set_input_as_handled(), swallows the click before picking sees it — so without this
	# inline hit-test (same _system_at_world() used for right-double-click detection in _input()),
	# the star action was silently dropped and needed a second click. Empty space just cancels.
	if send_panel.visible and event is InputEventMouseButton and event.pressed \
			and (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT):
		var clicked_sys := _system_at_world(_map_to_world(event.position))
		if clicked_sys == null:
			_on_send_cancelled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_on_system_clicked(clicked_sys)
		else:
			_on_system_right_clicked(clicked_sys)
		get_viewport().set_input_as_handled()
		return

	# Station placement mode: click to place
	if station_placement_mode and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mouse_pos = _map_to_world(get_viewport().get_mouse_position())
			if _is_valid_station_placement(mouse_pos):
				_place_station(mouse_pos)
			else:
				system_info_label.text = _t("invalid_placement")
			get_viewport().set_input_as_handled()
			return

	# Patrol mode: click to set waypoint
	if patrol_mode and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			patrol_waypoint_preview = _map_to_world(get_viewport().get_mouse_position())
			_open_patrol_panel(patrol_waypoint_preview)
			get_viewport().set_input_as_handled()
			return
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			patrol_mode = false
			patrol_source_system = null
			queue_redraw()
			get_viewport().set_input_as_handled()
			return

	# Intercept mode: click to lock intercept point and open panel
	if intercept_mode and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			intercept_point_preview = _map_to_world(get_viewport().get_mouse_position())
			_open_intercept_panel(intercept_point_preview)
			get_viewport().set_input_as_handled()
			return
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			intercept_mode = false
			intercept_source_system = null
			queue_redraw()
			get_viewport().set_input_as_handled()
			return

	# Park mode (FUT-38): click sets the carrier hold point and opens the send panel in park mode
	if park_mode and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			park_point_preview = _map_to_world(get_viewport().get_mouse_position())
			if park_retask_fleet != null:
				_repark_carrier(park_retask_fleet, park_point_preview)
			else:
				_open_park_send(park_point_preview)
			get_viewport().set_input_as_handled()
			return
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			park_mode = false
			park_source_system = null
			park_retask_fleet = null
			queue_redraw()
			get_viewport().set_input_as_handled()
			return

	# Park mode: update preview line + status bar distance on mouse move
	if park_mode and event is InputEventMouseMotion:
		park_point_preview = _map_to_world(get_viewport().get_mouse_position())
		var park_src := park_source_system.position if park_source_system \
				else (park_retask_fleet.waypoint if park_retask_fleet else Vector2.ZERO)
		if park_src != Vector2.ZERO:
			var dist := park_src.distance_to(park_point_preview)
			var turns := Fleet.calculate_travel_time(dist, 1, 0, 1)  # carrier speed
			system_info_label.text = _t("park_hint") % turns
		queue_redraw()

	# Intercept mode: update preview line + status bar on mouse move
	if intercept_mode and event is InputEventMouseMotion:
		intercept_point_preview = _map_to_world(get_viewport().get_mouse_position())
		if intercept_source_system:
			var dist := intercept_source_system.position.distance_to(intercept_point_preview)
			var f := intercept_source_system.fighter_count
			var b := intercept_source_system.bomber_count if f == 0 else 0
			if f == 0 and b == 0:
				f = 1
			var turns := Fleet.calculate_intercept_travel_time(dist, f, b)
			system_info_label.text = _t("intercept_hint") % turns
		queue_redraw()

	# Patrol mode: update preview line + status bar distance on mouse move
	if patrol_mode and event is InputEventMouseMotion:
		patrol_waypoint_preview = _map_to_world(get_viewport().get_mouse_position())
		if patrol_source_system:
			var dist := patrol_source_system.position.distance_to(patrol_waypoint_preview)
			var sys := patrol_source_system
			var f := sys.fighter_count
			var b := sys.bomber_count if f == 0 else 0
			if f == 0 and b == 0:
				f = 1  # fallback so calculate_travel_time doesn't divide by zero
			var turns := Fleet.calculate_travel_time(dist, f, b)
			system_info_label.text = _t("patrol_hint") % turns
		queue_redraw()

	# Patrol waypoint hover detection
	if not patrol_mode and event is InputEventMouseMotion and game_started and not game_ended and not transition_screen.visible:
		var mouse_pos := _map_to_world(get_viewport().get_mouse_position())
		var hit := _get_patrol_at_waypoint(mouse_pos)
		if hit != hovered_patrol_fleet:
			hovered_patrol_fleet = hit
			if hit != null:
				var home_id := hit.source_system_id if hit.outbound else hit.target_system_id
				var leg := _t("patrol_outbound") if hit.outbound else _t("patrol_inbound")
				var ships := "%d F" % hit.fighter_count
				if hit.bomber_count > 0:
					ships += " + %d B" % hit.bomber_count
				var mode := _t("patrol_mode_continuous") if hit.cyclic else _t("patrol_mode_finishing")
				var hint := _t("patrol_cyclic_hint") if hit.cyclic else ""
				var home_pos_h := _get_entity_world_pos(hit.source_system_id if hit.outbound else hit.target_system_id)
				var turns_home_h := hit.get_turns_remaining(current_turn)
				if hit.outbound and home_pos_h != Vector2.ZERO:
					var dist_wp_home_h := hit.waypoint.distance_to(home_pos_h)
					turns_home_h += Fleet.calculate_travel_time(dist_wp_home_h, hit.fighter_count, hit.bomber_count)
				system_info_label.text = _t("patrol_status") % [ships, leg, mode, turns_home_h, hint]
			queue_redraw()

	# Order arrow hover detection + blip tooltip
	if event is InputEventMouseMotion and game_started and not game_ended and not transition_screen.visible:
		# Blip tooltip: show size hint when mouse is near a radar blip
		if not selected_system and not action_panel.visible and not send_panel.visible and not order_config_panel.visible:
			var mouse_pos := _map_to_world(get_viewport().get_mouse_position())
			var blip_text := ""
			for key in _fleet_blip_memory:
				var entry = _fleet_blip_memory[key]
				if entry.get("owner_id", -1) == current_player:
					continue  # Own-fleet blips are not drawn, so no tooltip either
				if mouse_pos.distance_to(entry["pos"]) <= ShipTypes.FLEET_BLIP_RADIUS + 8.0:
					match entry.get("size_hint", ""):
						"klein":  blip_text = _t("blip_small")
						"mittel": blip_text = _t("blip_medium")
						"groß":   blip_text = _t("blip_large")
						"massiv": blip_text = _t("blip_massive")
						_:        blip_text = _t("blip_unknown")
					break
			if blip_text != "":
				system_info_label.text = blip_text
				_blip_tooltip_active = true
			elif _blip_tooltip_active:
				system_info_label.text = ""
				_blip_tooltip_active = false
		elif _blip_tooltip_active:
			_blip_tooltip_active = false

		if order_mode and not order_config_panel.visible:
			var mouse_pos = _map_to_world(get_viewport().get_mouse_position())
			var new_hover = _get_order_at_position(mouse_pos)
			if new_hover != hovered_order_idx:
				hovered_order_idx = new_hover
				if hovered_order_idx < 0 and selected_order_idx < 0:
					system_info_label.text = _t("order_mode")
				queue_redraw()

	# Patrol waypoint click / double-click detection
	if not patrol_mode and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if game_started and not game_ended and not transition_screen.visible:
			var mouse_pos := _map_to_world(get_viewport().get_mouse_position())
			var hit := _get_patrol_at_waypoint(mouse_pos)
			if hit != null:
				if event.double_click and not _mp_waiting_lock:  # #54: toggling return is mutating
					if hit.cyclic:
						hit.cyclic = false
						system_info_label.text = _t("patrol_return")
					else:
						system_info_label.text = _t("patrol_returning")
					queue_redraw()
				elif not event.double_click:
					# Single click: select/deselect
					if selected_patrol_fleet == hit:
						selected_patrol_fleet = null
					else:
						selected_patrol_fleet = hit
					_show_patrol_selection_info()
					queue_redraw()
				get_viewport().set_input_as_handled()
				return
			else:
				# Clicked elsewhere — deselect patrol
				if selected_patrol_fleet != null:
					selected_patrol_fleet = null
					queue_redraw()

	# Parked-carrier click detection (FUT-38): select a held carrier -> show its action panel
	if not park_mode and carrier_dispatch_mode == 0 and event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if game_started and not game_ended and not transition_screen.visible and not send_panel.visible:
			var carrier_hit := _get_parked_carrier_at(_map_to_world(get_viewport().get_mouse_position()))
			if carrier_hit != null:
				# With a fighter-bearing owned system selected, a click reloads the carrier; else select it.
				# #54: reloading is mutating, so locked clicks always fall back to the read-only info panel.
				if not _mp_waiting_lock and selected_system != null and selected_system.owner_id == current_player \
						and selected_system.fighter_count > 0:
					_open_reload_send(selected_system, carrier_hit)
				else:
					_show_carrier_panel(carrier_hit)
				get_viewport().set_input_as_handled()
				return

	# Order arrow click/double-click detection
	# Skip when in target-selection phase (phase 1): the click targets a system, not an arrow.
	# Source-side detection (phase 0) is fine because each source uniquely identifies one order.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if game_started and not game_ended and not transition_screen.visible and not order_config_panel.visible and not send_panel.visible and not (order_mode and order_mode_phase == 1):
			var mouse_pos = _map_to_world(get_viewport().get_mouse_position())
			var order_idx = _get_order_at_position(mouse_pos)
			if order_idx >= 0:
				if event.double_click and not _mp_waiting_lock:  # #54: opening the editor is mutating
					# Double-click on order arrow = edit
					var order = standing_orders[current_player][order_idx]
					selected_order_idx = order_idx
					_open_order_config(order["source_id"], order["target_id"], order_idx)
				elif not event.double_click:
					# Single click = select/deselect
					if selected_order_idx == order_idx:
						selected_order_idx = -1
					else:
						selected_order_idx = order_idx
				queue_redraw()
				get_viewport().set_input_as_handled()
				return

	if event.is_action_pressed("ui_cancel"):
		if _exit_panel and _exit_panel.visible:
			_on_exit_cancel_pressed()
		elif _save_load_panel and _save_load_panel.visible:
			_save_load_panel.visible = false
			_quit_pending = false
			_exit_pending_action = ""
		elif order_config_panel.visible:
			_on_cancel_order_pressed()
		elif order_mode:
			_exit_order_mode()
		elif station_placement_mode:
			station_placement_mode = false
			_set_button_highlighted(build_station_btn, false)
			system_info_label.text = ""
			queue_redraw()
		elif combat_report_screen.visible:
			_on_close_report_pressed()
		elif _stats_screen and _stats_screen.visible:
			_on_close_stats_pressed()
		elif help_screen.visible:
			_on_close_help_pressed()
		elif _station_shield_source_idx >= 0:
			_station_shield_source_idx = -1
			system_info_label.text = ""
		elif gift_fleet_mode:
			gift_fleet_mode = false
			system_info_label.text = ""
			if selected_system and selected_system.owner_id == current_player:
				_show_owned_system_info(selected_system)
				_show_action_panel(selected_system)
		elif shield_select_source:
			shield_select_source = null
			system_info_label.text = ""
		elif selected_patrol_fleet != null:
			selected_patrol_fleet = null
			system_info_label.text = ""
			queue_redraw()
		elif patrol_panel.visible:
			PatrolController.on_patrol_cancel_pressed(self)
		elif patrol_mode:
			patrol_mode = false
			patrol_source_system = null
			queue_redraw()
		elif intercept_panel.visible:
			PatrolController.on_intercept_cancel_pressed(self)
		elif intercept_mode:
			intercept_mode = false
			intercept_source_system = null
			queue_redraw()
		elif park_mode:
			park_mode = false
			park_source_system = null
			park_retask_fleet = null
			queue_redraw()
		elif carrier_dispatch_mode > 0:
			carrier_dispatch_mode = 0
			if selected_parked_carrier != null:
				_show_carrier_panel(selected_parked_carrier)
		elif carrier_panel and carrier_panel.visible:
			_on_carrier_close_pressed()
		elif send_panel.visible:
			_on_send_cancelled()
		elif station_action_panel.visible:
			StationController.on_station_close_pressed(self)
		elif action_panel.visible:
			_on_action_close_pressed()
		elif selected_order_idx >= 0:
			selected_order_idx = -1
			system_info_label.text = ""
			queue_redraw()
		elif selected_system:
			selected_system.set_selected(false)
			selected_system = null
			system_info_label.text = ""
			queue_redraw()
		elif selected_station_idx >= 0:
			selected_station_idx = -1
			station_action_panel.visible = false
			system_info_label.text = ""
			queue_redraw()
		elif game_started and not game_ended and not setup_screen.visible:
			# UI-39: nothing left to close — ESC on the bare map is the keyboard entry to the
			# exit dialog (the same one the HUD "X" and the window close button open).
			_show_exit_dialog()
		get_viewport().set_input_as_handled()


## ── Map pan / zoom helpers (FUT-23 Phase 3) ────────────────────────────────

## Convert a screen-space position to world (map) coordinates.
func _map_to_world(screen_pos: Vector2) -> Vector2:
	return (screen_pos - _map_offset) / _map_zoom

## Convert a world position to screen-space coordinates.
func _world_to_screen(world_pos: Vector2) -> Vector2:
	return world_pos * _map_zoom + _map_offset

## Draw a dashed border around the whole universe — shown on every platform (desktop, touch, web) as
## an orientation aid. #48: uses the deterministic generation bounds rather than _systems_aabb() —
## under MP+FoW, `systems` only holds currently visible/remembered systems, so the AABB would shrink
## to whatever's been scouted so far instead of showing the true map extent needed for orientation.
func _draw_universe_border() -> void:
	if systems.is_empty():
		return
	var aabb := UniverseGenerator.generation_bounds()
	var bpos := aabb.position * _map_zoom + _map_offset
	var bsize := aabb.size * _map_zoom
	var col  := Color(0.5, 0.5, 0.8, 0.35)
	var w    := 1.5
	var d    := 12.0
	var bw := DrawScale.w(self, w)
	draw_dashed_line(bpos, bpos + Vector2(bsize.x, 0.0), col, bw, d)
	draw_dashed_line(bpos + Vector2(bsize.x, 0.0), bpos + bsize, col, bw, d)
	draw_dashed_line(bpos + bsize, bpos + Vector2(0.0, bsize.y), col, bw, d)
	draw_dashed_line(bpos + Vector2(0.0, bsize.y), bpos, col, bw, d)


## Axis-aligned bounding box of all system world positions.
func _systems_aabb() -> Rect2:
	if systems.is_empty():
		return Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for s in systems:
		min_p = min_p.min(s.position)
		max_p = max_p.max(s.position)
	return Rect2(min_p, max_p - min_p)

## Zoom and pan so all systems fit in the viewport with `padding` world-px margin.
func _zoom_to_fit(padding: float = 80.0) -> void:
	if systems.is_empty():
		return
	var aabb := _systems_aabb()
	var vp   := get_viewport().get_visible_rect().size
	var world_w := aabb.size.x + padding * 2.0
	var world_h := aabb.size.y + padding * 2.0
	_map_zoom   = clampf(minf(vp.x / world_w, vp.y / world_h), MAP_ZOOM_MIN, MAP_ZOOM_MAX)
	_map_offset = vp * 0.5 - aabb.get_center() * _map_zoom
	_apply_map_transform()

## Clamp _map_offset so the universe border stays visible.
## When the border fits in the viewport it is kept fully visible (MAP_PAN_MARGIN).
## When it is larger than the viewport, at least MAP_PAN_OVERLAP px remain on screen.
func _clamp_map_offset() -> void:
	if systems.is_empty():
		return
	var vp   := get_viewport().get_visible_rect().size
	var aabb := _systems_aabb()
	var pad  := UniverseGenerator.MAP_EDGE_MARGIN
	var border := aabb.grow(pad)
	# Border edges in screen space
	var bx0 := border.position.x * _map_zoom + _map_offset.x
	var bx1 := border.end.x      * _map_zoom + _map_offset.x
	var by0 := border.position.y * _map_zoom + _map_offset.y
	var by1 := border.end.y      * _map_zoom + _map_offset.y
	var bw  := bx1 - bx0
	var bh  := by1 - by0
	var m   := ShipTypes.MAP_PAN_MARGIN
	var ov  := ShipTypes.MAP_PAN_OVERLAP
	# X axis
	if bw <= vp.x:
		if bx0 < m:        _map_offset.x += m - bx0
		if bx1 > vp.x - m: _map_offset.x -= bx1 - (vp.x - m)
	else:
		if bx1 < ov:        _map_offset.x += ov - bx1
		elif bx0 > vp.x - ov: _map_offset.x -= bx0 - (vp.x - ov)
	# Y axis
	if bh <= vp.y:
		if by0 < m:        _map_offset.y += m - by0
		if by1 > vp.y - m: _map_offset.y -= by1 - (vp.y - m)
	else:
		if by1 < ov:        _map_offset.y += ov - by1
		elif by0 > vp.y - ov: _map_offset.y -= by0 - (vp.y - ov)

## Apply the current _map_zoom / _map_offset to MapContainer.
func _apply_map_transform() -> void:
	_clamp_map_offset()
	map_container.scale    = Vector2(_map_zoom, _map_zoom)
	map_container.position = _map_offset
	queue_redraw()

## Zoom around a screen-space pivot point, clamping to [MAP_ZOOM_MIN, MAP_ZOOM_MAX].
func _zoom_around_point(screen_pivot: Vector2, new_zoom: float) -> void:
	new_zoom = clampf(new_zoom, MAP_ZOOM_MIN, MAP_ZOOM_MAX)
	var world_pivot := _map_to_world(screen_pivot)
	_map_zoom   = new_zoom
	_map_offset = screen_pivot - world_pivot * _map_zoom
	_apply_map_transform()

## Two-finger pinch handler (connected to TouchHandler.pinch_update).
func _on_pinch_update(center: Vector2, distance: float) -> void:
	if _pinch_prev_distance <= 0.0:
		_pinch_prev_distance = distance
		return
	var scale_factor: float = distance / _pinch_prev_distance if _pinch_prev_distance > 0.0 else 1.0
	_pinch_prev_distance = distance
	_zoom_around_point(center, _map_zoom * scale_factor)

## Two-finger pan handler (connected to TouchHandler.two_finger_pan_delta).
func _on_two_finger_pan(delta: Vector2) -> void:
	_map_offset += delta
	_apply_map_transform()

## Single-finger drag begin (AN-06): pan map unless in a placement mode.
func _on_touch_drag_begin(screen_pos: Vector2) -> void:
	# In placement modes the drag updates the preview point, not the map.
	if patrol_mode or intercept_mode:
		return
	# Hit-test: if the drag started on an interactive element, don't pan.
	var world_pos := _map_to_world(screen_pos)
	for system in systems:
		var col: CollisionShape2D = system.get_node("Area2D/CollisionShape2D")
		var radius: float = (col.shape as CircleShape2D).radius if col.shape is CircleShape2D else 20.0
		if system.position.distance_to(world_pos) <= radius:
			return
	if _get_patrol_at_waypoint(world_pos) != null:
		return
	_single_finger_pan = true

## Single-finger drag delta: pan map or update placement preview.
func _on_touch_drag_delta(delta: Vector2) -> void:
	if patrol_mode and patrol_source_system:
		# Update waypoint preview by converting the delta to world-space movement
		patrol_waypoint_preview += delta / _map_zoom
		var dist := patrol_source_system.position.distance_to(patrol_waypoint_preview)
		var sys := patrol_source_system
		var f := maxi(sys.fighter_count, 1)
		var turns := Fleet.calculate_travel_time(dist, f, sys.bomber_count if f == sys.fighter_count else 0)
		system_info_label.text = _t("patrol_hint") % turns
		queue_redraw()
		return
	if intercept_mode and intercept_source_system:
		intercept_point_preview += delta / _map_zoom
		var dist := intercept_source_system.position.distance_to(intercept_point_preview)
		var f := maxi(intercept_source_system.fighter_count, 1)
		var turns := Fleet.calculate_intercept_travel_time(dist, f, 0)
		system_info_label.text = _t("intercept_hint") % turns
		queue_redraw()
		return
	if _single_finger_pan:
		_map_offset += delta
		_apply_map_transform()

## Single-finger drag end.
func _on_touch_drag_end() -> void:
	_single_finger_pan = false
	# In placement modes a drag-to-position then finger-up confirms placement.
	if patrol_mode and patrol_source_system:
		_open_patrol_panel(patrol_waypoint_preview)
		return
	if intercept_mode and intercept_source_system:
		_open_intercept_panel(intercept_point_preview)


## ── UI scaling for touch (FUT-23 Phase 5) ──────────────────────────────────

## UI-42: the bail condition for wait LOOPS. To be accurate about what this does and does not do —
## measured, not assumed: it is NOT what prevents the exit leak. The `process_frame` emit in
## `_quit_app()` is; with this guard removed the exit is still clean, because the resumed coroutine is
## released either way. What the guard buys is that a loop woken during shutdown stops there instead
## of running one more round against a tree that is being torn down. Quitting out of a RUNNING game
## leaves `game_started`/`game_ended` unchanged, so those two alone never end such a loop.
func _stop_waiting() -> bool:
	return _quitting or game_ended or not game_started


## LM-87: ask whether an inference endpoint answers, then rebuild the player rows so the tactic list
## matches the answer. Deliberately re-run on every visit to the setup screen rather than once at
## boot: starting the model server after the game is a normal thing to do, and a one-shot probe would
## keep saying no for the rest of the session.
##
## Non-blocking — the setup screen is usable while this runs; the rows are rebuilt when it returns.
func _probe_llm_availability() -> void:
	if OS.has_feature("web"):
		_llm_available = 0      # ToDo #89: not reachable from a browser at all today
		_update_llm_hint()
		return
	var ok: bool = await LlmConfig.probe_primary(self)
	var was := _llm_available
	_llm_available = 1 if ok else 0
	_update_llm_hint()
	# Only rebuild when the answer CHANGED — a rebuild resets the dropdowns, and doing that under the
	# player's hands every time they open the screen would throw away a selection they just made.
	if was != _llm_available and setup_screen.visible:
		_rebuild_player_config(last_setup_player_count if last_setup_player_count > 0 else player_count)


## LM-87: one line under the player rows saying WHY there are no LLM entries — an option that is
## simply absent, with no explanation, reads as a bug.
func _update_llm_hint() -> void:
	if _llm_setup_hint == null:
		return
	if _llm_available == 1:
		_llm_setup_hint.visible = false
		return
	_llm_setup_hint.visible = true
	_llm_setup_hint.text = _t("llm_hint_web") if OS.has_feature("web") else \
		(_t("llm_hint_unreachable") % LlmConfig.ENDPOINT)


## UI-42: wait `seconds`, but in a way that can be UNPARKED at quit.
##
## `await get_tree().create_timer(t).timeout` cannot: on quit the timer is torn down without firing,
## the coroutine parked on it is never resumed, and everything its stack references stays alive —
## which is why leaving the app from a running game reported leaked CanvasItems, font atlas pages and
## shaped text, not just an orphaned coroutine. Waiting on `process_frame` instead means `_quit_app()`
## can emit that signal once and let every waiter run to its end first (the same trick
## `cancel_inflight()` uses on `request_completed`).
func _sleep(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not _quitting:
		await get_tree().process_frame
		if _quitting:
			return
		left -= get_process_delta_time()


## Compute UI scale factor from screen DPI.
## 160 dpi = 1.0x (mdpi baseline). Clamped to [1.0, 3.0].
##
## `_ui_scale_forced` exists for the tests: headless reports no usable DPI, so the scale is always
## 1.0 there and a test could not tell a screen that scales from one that silently does not — which
## is exactly the defect SC-26 fixes. Never set outside a test.
func _compute_ui_scale() -> float:
	if _ui_scale_forced > 0.0:
		return _ui_scale_forced
	var dpi: float = DisplayServer.screen_get_dpi()
	return clampf(dpi / 160.0, 1.0, 3.0)

## Apply touch-friendly sizing to all UI panels and bars.
## Only called when _touch_mode is true.
func _apply_touch_ui_scaling() -> void:
	var s: float = _compute_ui_scale()
	# TopBar/BottomBar use a reduced scale so they fit horizontally.
	# Interactive panels (SetupScreen, dialogs) use the full scale.
	var s_bar: float = minf(s, 1.3)
	var min_target: float = 48.0 * s

	# Scale HUD bars with reduced factor so they stay compact
	_scale_node_tree(top_bar, s_bar, 0.0)
	_scale_node_tree(bottom_bar, s_bar, 0.0)

	# Scale all other HUD descendants (panels, dialogs) with full factor
	for child in hud.get_children():
		var n := child as Node
		if n == top_bar or n == bottom_bar:
			continue
		_scale_node_tree(n, s, min_target)

	# TopBar reflow: hide secondary labels when they would overflow.
	# Check against actual viewport width in canvas units.
	var vp_w: float = get_viewport().get_visible_rect().size.x
	# Each visible label/button in the TopBar is roughly font_size * 6 wide.
	# Hide secondary info labels to make room; always keep Turn/Player/EndTurn.
	var approx_bar_used: float = 0.0
	for child in top_bar.get_children():
		if child is Control and child.visible:
			approx_bar_used += child.get_combined_minimum_size().x + 30
	if approx_bar_used > vp_w * 0.95:
		star_count_label.visible   = false
		ship_count_label.visible   = false
		production_label.visible   = false
		dominance_label.visible    = false

	_touch_ui_scaled = true


## Recursively scale font sizes, minimum sizes, and touch targets for all
## relevant control nodes under `root`.
func _scale_node_tree(root: Node, s: float, min_target: float) -> void:
	for node in _get_all_ui_children(root):
		if node is OptionButton:
			var fs: int = node.get_theme_font_size("font_size")
			if fs > 0:
				node.add_theme_font_size_override("font_size", int(fs * s))
				node.get_popup().add_theme_font_size_override("font_size", int(fs * s))
			if min_target > 0.0:
				node.custom_minimum_size.y = maxf(node.custom_minimum_size.y, min_target)
		elif node is Button or node is CheckBox:
			var fs: int = node.get_theme_font_size("font_size")
			if fs > 0:
				node.add_theme_font_size_override("font_size", int(fs * s))
			if min_target > 0.0:
				node.custom_minimum_size = Vector2(
					maxf(node.custom_minimum_size.x, min_target),
					maxf(node.custom_minimum_size.y, min_target))
		elif node is LineEdit:
			var fs: int = node.get_theme_font_size("font_size")
			if fs > 0:
				node.add_theme_font_size_override("font_size", int(fs * s))
			if min_target > 0.0:
				node.custom_minimum_size.y = maxf(node.custom_minimum_size.y, min_target)
			node.virtual_keyboard_enabled = true
		elif node is Label:
			var fs: int = node.get_theme_font_size("font_size")
			if fs > 0:
				node.add_theme_font_size_override("font_size", int(fs * s))
		elif node is HSlider or node is VSlider:
			node.custom_minimum_size.y = maxf(node.custom_minimum_size.y, 44.0 * s)


## Touch name-entry overlay — on-screen keyboard (pure Godot buttons, no Android IME).
var _name_overlay: CanvasLayer = null
var _name_overlay_text: String = ""
var _name_overlay_label: Label = null   # shows current text + cursor

const _KB_ROWS: Array = [
	["Q","W","E","R","T","Y","U","I","O","P"],
	["A","S","D","F","G","H","J","K","L"],
	["Z","X","C","V","B","N","M","⌫"],
]

func _ensure_name_dialog() -> void:
	if _name_overlay != null:
		return

	_name_overlay = CanvasLayer.new()
	_name_overlay.layer = 200
	_name_overlay.visible = false

	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.7)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name_overlay.add_child(bg)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 0)
	root_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name_overlay.add_child(root_vbox)

	# Top spacer (pushes keyboard toward center/bottom)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(spacer)

	var panel := PanelContainer.new()
	root_vbox.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["margin_left","margin_right","margin_top","margin_bottom"]:
		margin.add_theme_constant_override(side, 20)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	# Title
	var title := Label.new()
	title.text = _t("enter_name")
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	# Text display
	var text_lbl := Label.new()
	text_lbl.add_theme_font_size_override("font_size", 32)
	text_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_lbl.custom_minimum_size = Vector2(0, 50)
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	vbox.add_child(text_lbl)
	_name_overlay_label = text_lbl

	# Keyboard rows
	for row_chars in _KB_ROWS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_child(row)
		for ch in row_chars:
			var btn := Button.new()
			btn.text = ch
			btn.custom_minimum_size = Vector2(72, 60)
			btn.add_theme_font_size_override("font_size", 24)
			row.add_child(btn)
			var ch_ref: String = ch
			btn.pressed.connect(func():
				if ch_ref == "⌫":
					if _name_overlay_text.length() > 0:
						_name_overlay_text = _name_overlay_text.left(_name_overlay_text.length() - 1)
				else:
					_name_overlay_text += ch_ref
				_name_overlay_label.text = _name_overlay_text + "|")

	# Space / OK / Cancel row
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(action_row)

	var space_btn := Button.new()
	space_btn.text = _t("space_key")
	space_btn.custom_minimum_size = Vector2(180, 60)
	space_btn.add_theme_font_size_override("font_size", 22)
	action_row.add_child(space_btn)
	space_btn.pressed.connect(func(): _name_overlay_text += " "; _name_overlay_label.text = _name_overlay_text + "|")

	var ok_btn := Button.new()
	ok_btn.text = _t("ok_btn")
	ok_btn.custom_minimum_size = Vector2(110, 60)
	ok_btn.add_theme_font_size_override("font_size", 24)
	action_row.add_child(ok_btn)
	ok_btn.pressed.connect(func():
		if is_instance_valid(_name_dialog_target):
			_name_dialog_target.text = _name_overlay_text
		_name_dialog_target = null
		_name_overlay.visible = false)

	var cancel_btn := Button.new()
	cancel_btn.text = _t("cancel")
	cancel_btn.custom_minimum_size = Vector2(110, 60)
	cancel_btn.add_theme_font_size_override("font_size", 24)
	action_row.add_child(cancel_btn)
	cancel_btn.pressed.connect(func():
		_name_dialog_target = null
		_name_overlay.visible = false)

	add_child(_name_overlay)


func _show_name_dialog(target: LineEdit) -> void:
	_ensure_name_dialog()
	_name_dialog_target = target
	_name_overlay_text = target.text
	_name_overlay_label.text = _name_overlay_text + "|"
	_name_overlay.visible = true


## Return all descendant nodes of `root` as a flat array.
func _get_all_ui_children(root: Node) -> Array:
	var result: Array = []
	for child in root.get_children():
		result.append(child)
		result.append_array(_get_all_ui_children(child))
	return result


## ── Touch input handlers (FUT-23 Phase 1 + 2) ──────────────────────────────


## Resolves a confirmed tap at screen position `screen_pos`.
## Checks systems -> stations -> patrol waypoints -> order arrows -> empty space.
func _handle_touch_tap(screen_pos: Vector2) -> void:
	if not game_started or game_ended or transition_screen.visible:
		return

	var world_pos := _map_to_world(screen_pos)

	# 0. Placement modes: tap confirms the placement point
	if station_placement_mode:
		if _is_valid_station_placement(world_pos):
			_place_station(world_pos)
		else:
			system_info_label.text = _t("invalid_placement")
		return
	if patrol_mode:
		patrol_waypoint_preview = world_pos
		_open_patrol_panel(patrol_waypoint_preview)
		return
	if intercept_mode:
		intercept_point_preview = world_pos
		_open_intercept_panel(intercept_point_preview)
		return

	# 1. Hit-test star systems
	for system in systems:
		var col: CollisionShape2D = system.get_node("Area2D/CollisionShape2D")
		var radius: float = (col.shape as CircleShape2D).radius if col.shape is CircleShape2D else 20.0
		if system.position.distance_to(world_pos) <= radius:
			_on_system_clicked(system)
			return

	# 2. Hit-test stations
	for i in range(stations.size()):
		var st = stations[i]
		if not _is_station_visible_to(st, current_player):
			continue
		if st["position"].distance_to(world_pos) <= 20.0:
			_on_station_clicked(i)
			return

	# 3. Hit-test patrol waypoints
	if not patrol_mode:
		var patrol_hit := _get_patrol_at_waypoint(world_pos)
		if patrol_hit != null:
			if selected_patrol_fleet == patrol_hit:
				selected_patrol_fleet = null
			else:
				selected_patrol_fleet = patrol_hit
			_show_patrol_selection_info()
			queue_redraw()
			return

	# 4. Hit-test order arrows
	if not order_config_panel.visible and not send_panel.visible and not (order_mode and order_mode_phase == 1):
		var order_idx := _get_order_at_position(world_pos)
		if order_idx >= 0:
			if selected_order_idx == order_idx:
				selected_order_idx = -1
			else:
				selected_order_idx = order_idx
			queue_redraw()
			return

	# 5. Empty space — deselect everything
	if selected_system != null:
		selected_system = null
		action_panel.visible = false
		send_panel.visible = false
		system_info_label.text = ""
		queue_redraw()
	if selected_patrol_fleet != null:
		selected_patrol_fleet = null
		queue_redraw()
	if selected_station_idx >= 0:
		selected_station_idx = -1
		station_action_panel.visible = false
		queue_redraw()


## Double-tap: same as double-click (AN-02 fallback, primary path via long-press).
## Checks systems -> stations -> order arrows.
func _handle_touch_double_tap(screen_pos: Vector2) -> void:
	if not game_started or game_ended or transition_screen.visible:
		return
	var world_pos := _map_to_world(screen_pos)

	# Systems
	for system in systems:
		var col: CollisionShape2D = system.get_node("Area2D/CollisionShape2D")
		var radius: float = (col.shape as CircleShape2D).radius if col.shape is CircleShape2D else 20.0
		if system.position.distance_to(world_pos) <= radius:
			_on_system_double_clicked(system)
			return

	# Stations
	for i in range(stations.size()):
		var st = stations[i]
		if not _is_station_visible_to(st, current_player):
			continue
		if st["position"].distance_to(world_pos) <= 20.0:
			_on_station_double_clicked(i)
			return

	# Order arrows
	if not order_config_panel.visible and not send_panel.visible and not (order_mode and order_mode_phase == 1):
		var order_idx := _get_order_at_position(world_pos)
		if order_idx >= 0:
			var order = standing_orders[current_player][order_idx]
			selected_order_idx = order_idx
			_open_order_config(order["source_id"], order["target_id"], order_idx)
			queue_redraw()
			return

	# Empty space — zoom to fit all systems
	_zoom_to_fit()


## Long-press: primary replacement for double-click in touch mode (AN-09).
## On star: open action panel (own) or send panel (enemy/neutral).
## On patrol waypoint: order return (finish route).
func _handle_touch_long_press(screen_pos: Vector2) -> void:
	if not game_started or game_ended or transition_screen.visible:
		return
	var world_pos := _map_to_world(screen_pos)

	# Patrol waypoint — order finishing route (= set cyclic=false)
	if not patrol_mode:
		var patrol_hit := _get_patrol_at_waypoint(world_pos)
		if patrol_hit != null:
			if patrol_hit.cyclic:
				patrol_hit.cyclic = false
				system_info_label.text = _t("patrol_finish")
			else:
				system_info_label.text = _t("patrol_finishing")
			queue_redraw()
			return

	# Star systems — same as double-click
	for system in systems:
		var col: CollisionShape2D = system.get_node("Area2D/CollisionShape2D")
		var radius: float = (col.shape as CircleShape2D).radius if col.shape is CircleShape2D else 20.0
		if system.position.distance_to(world_pos) <= radius:
			_on_system_double_clicked(system)
			return

	# Stations — same as double-click
	for i in range(stations.size()):
		var st = stations[i]
		if not _is_station_visible_to(st, current_player):
			continue
		if st["position"].distance_to(world_pos) <= 20.0:
			_on_station_double_clicked(i)
			return


## Phase 5 — Gift Fleet: enter mode where the next allied star click opens the send panel.
func _on_gift_fleet_pressed() -> void:
	if _orders_locked():  # #57
		return
	if _get_ally_ids(current_player).is_empty():
		system_info_label.text = _t("gift_fleet_no_ally")
		return
	gift_fleet_mode = true
	action_panel.visible = false
	system_info_label.text = _t("gift_fleet_select")
	queue_redraw()


func _on_action_close_pressed() -> void:
	gift_fleet_mode = false
	action_panel.visible = false
	patrol_panel.visible = false
	patrol_mode = false
	patrol_source_system = null
	intercept_panel.visible = false
	intercept_mode = false
	intercept_source_system = null


## Patrol section — all logic is in PatrolController (scripts/patrol_controller.gd).
## The functions below are kept as wrappers so existing call sites in main.gd work unchanged.


func _get_patrols_from_system(system_id: int) -> Array:
	return PatrolController.get_patrols_from_system(self, system_id)

func _get_patrol_at_waypoint(pos: Vector2) -> Fleet:
	return PatrolController.get_patrol_at_waypoint(self, pos)

func _show_patrol_selection_info() -> void:
	PatrolController.show_patrol_selection_info(self)

func _on_patrol_pressed() -> void:
	PatrolController.on_patrol_pressed(self)

func _on_cancel_patrol_pressed() -> void:
	PatrolController.on_cancel_patrol_pressed(self)

func _open_patrol_panel(waypoint: Vector2) -> void:
	PatrolController.open_patrol_panel(self, waypoint)

func _update_patrol_count_label() -> void:
	PatrolController.update_patrol_count_label(self)

func _on_patrol_slider_changed(_value: float) -> void:
	PatrolController.on_patrol_slider_changed(self, _value)

func _on_patrol_confirm_pressed() -> void:
	if _orders_locked():  # #57
		return
	PatrolController.on_patrol_confirm_pressed(self)

func _on_patrol_cancel_pressed() -> void:
	PatrolController.on_patrol_cancel_pressed(self)

func _on_intercept_pressed() -> void:
	PatrolController.on_intercept_pressed(self)

func _open_intercept_panel(point: Vector2) -> void:
	PatrolController.open_intercept_panel(self, point)

func _update_intercept_count_label() -> void:
	PatrolController.update_intercept_count_label(self)

func _on_intercept_slider_changed(_value: float) -> void:
	PatrolController.on_intercept_slider_changed(self, _value)

func _on_intercept_confirm_pressed() -> void:
	if _orders_locked():  # #57
		return
	PatrolController.on_intercept_confirm_pressed(self)

func _on_intercept_cancel_pressed() -> void:
	PatrolController.on_intercept_cancel_pressed(self)

func _draw_patrol_routes_on(c: Node2D) -> void:
	PatrolController.draw_patrol_routes(c, self)


## True when the patrol overlay has anything to draw/animate this frame: a mouse-following
## placement preview (patrol/intercept/park mode), pending intercept markers, or any patrol/
## intercept fleet in transit. Used to gate the per-frame overlay redraw (see _process).
func _patrol_overlay_has_content() -> bool:
	if patrol_mode or intercept_mode or park_mode:
		return true
	if not _pending_intercept_markers.is_empty():
		return true
	for f in fleets_in_transit:
		if f.is_patrol or f.is_intercept:
			return true
	return false

func _draw_dashed_line_on(c: Node2D, from: Vector2, to: Vector2, color: Color,
					  dash_len: float, gap_len: float, width: float) -> void:
	PatrolController._draw_dashed_line_on(c, from, to, color, dash_len, gap_len, width)


func _on_system_hover_started(system: StarSystem) -> void:
	if combat_report_screen.visible:
		return

	# For owned systems, always show detailed info with production mode
	if system.owner_id == current_player:
		_show_owned_system_info(system)
		return

	var info_text: String
	var memory = system_memory[current_player].get(system.system_id, {})

	if system.is_remembered:
		# Show remembered (outdated) info
		var owner_name = "Unknown"
		if memory.has("owner_id"):
			var mem_oid: int = int(memory["owner_id"])
			if mem_oid == ShipTypes.MARAUDER_OWNER_ID:
				owner_name = _t("marauders")
			elif mem_oid < 0:
				owner_name = "Neutral"
			else:
				owner_name = players[mem_oid].player_name
		info_text = "%s - %s (last seen)" % [system.system_name, owner_name]
	elif system.owner_id == ShipTypes.MARAUDER_OWNER_ID:
		info_text = _t("sys_owned") % [system.system_name, _t("marauders"), system.production_rate]
	elif system.owner_id < 0:
		if system.is_rebel:
			var eff_rate: int = max(ShipTypes.MIN_PRODUCTION_RATE, system.production_rate - system.rebel_production_decay)
			info_text = _t("sys_rebel_detail") % [
				system.system_name, eff_rate, ShipTypes.REBELLION_PRODUCTION_DECAY
			]
		else:
			info_text = _t("sys_neutral") % [system.system_name, system.production_rate]
	else:
		info_text = _t("sys_owned") % [
			system.system_name, players[system.owner_id].player_name, system.production_rate
		]

	# Show known combat intel
	info_text += _format_intel_text(memory, system)

	# FUT-35: contested system indicator
	if _contested_system_ids.has(system.system_id):
		info_text += "\n[CONTESTED]"
		if _contested_pending_remove == system.system_id:
			var turns_left := _next_contested_rotation_turn - current_turn
			info_text += " (losing status in %d turns)" % turns_left
		elif _contested_pvp_happened.get(str(system.system_id), false):
			info_text += " (bounty active at rotation)"
		else:
			info_text += " (bounty activates after first PvP conquest)"

	# Show travel time if another system is selected
	if selected_system and selected_system != system:
		var distance = selected_system.get_distance_to(system)
		# Show both fighter-only and mixed fleet travel times
		var fighter_time = Fleet.calculate_travel_time(distance, 1, 0)
		var bomber_time = Fleet.calculate_travel_time(distance, 1, 1)
		if fighter_time != bomber_time:
			info_text += _t("travel_time_two") % [fighter_time, bomber_time]
		else:
			info_text += _t("travel_time_one") % fighter_time

	system_info_label.text = info_text


func _on_system_hover_ended(_system: StarSystem) -> void:
	if combat_report_screen.visible:
		return
	if selected_system and selected_system.owner_id == current_player:
		_show_owned_system_info(selected_system)
	else:
		system_info_label.text = ""


## FUT-38: carriers available at the current send source (system or station)
func _send_source_carrier_count() -> int:
	if send_source_system:
		return send_source_system.carrier_count
	if send_source_station_idx >= 0:
		return stations[send_source_station_idx].get("carrier_count", 0)
	return 0


## FUT-38: show/configure the carrier + escort send controls based on the source's carriers.
func _configure_carrier_send_controls() -> void:
	var carriers := _send_source_carrier_count()
	var show_ctrl := carriers > 0
	for n in [carrier_label, carrier_slider, escort_label, escort_slider]:
		if n:
			n.visible = show_ctrl
	if not show_ctrl:
		if carrier_slider:
			carrier_slider.value = 0
		if escort_slider:
			escort_slider.value = 0
		return
	carrier_slider.min_value = 0
	carrier_slider.max_value = carriers
	carrier_slider.value = 0
	escort_slider.max_value = fighter_slider.max_value
	escort_slider.value = 0
	_update_carrier_send_labels()


## FUT-38: update the carrier/escort labels from the slider values.
func _update_carrier_send_labels() -> void:
	if carrier_label and carrier_slider:
		carrier_label.text = _t("carrier_send") % int(carrier_slider.value)
	if escort_label and escort_slider:
		escort_label.text = _t("escort_send") % int(escort_slider.value)


## FUT-38: "Park Carrier" pressed — enter park placement mode (player clicks a free-space point).
func _on_park_carrier_pressed() -> void:
	if _orders_locked():  # #57
		return
	if _is_all_ai():
		return
	if not selected_system or selected_system.owner_id != current_player:
		return
	if selected_system.carrier_count <= 0:
		return
	park_source_system = selected_system
	park_mode = true
	action_panel.visible = false
	park_point_preview = selected_system.position
	system_info_label.text = _t("park_hint_start")
	queue_redraw()


## FUT-38: open the send panel in park mode at the locked free-space point. Reuses the whole
## carrier-send machinery (cargo sliders, capacity check, MP) but the destination is a hold point
## and the fleet holds there. No escort — a parked carrier is defenceless (cargo scrambles instead).
func _open_park_send(point: Vector2) -> void:
	if not park_source_system:
		return
	var sys := park_source_system
	send_source_system = sys
	send_target_system = null
	send_source_station_idx = -1
	send_target_station_idx = -1
	send_is_park = true
	send_park_point = point

	# Cargo sliders: everything sent rides as cargo (escort hidden below)
	fighter_slider.max_value = sys.fighter_count
	fighter_slider.value = 0
	bomber_slider.max_value = sys.bomber_count
	bomber_slider.value = 0
	bomber_slider.visible = sys.bomber_count > 0
	var bomber_label = $HUD/SendPanel/VBox/BomberLabel
	if bomber_label:
		bomber_label.visible = sys.bomber_count > 0

	_configure_park_send_controls()

	# The Max/All shortcuts are target-oriented — hide them for a park send.
	send_max_button.visible = false
	send_all_button.visible = false
	if raid_check:
		raid_check.visible = false

	send_panel.visible = true
	action_panel.visible = false
	park_mode = false
	show_fleet_arrow = true
	var park_screen := point * _map_zoom + _map_offset
	_position_panel_near_route(send_panel, sys.global_position, park_screen)
	_update_send_count_label()
	queue_redraw()


## FUT-38: park variant of the carrier send controls — carrier slider forced ≥1, escort hidden
## (a parked carrier holds no escort; its cargo scrambles to defend at a malus instead).
func _configure_park_send_controls() -> void:
	var carriers := _send_source_carrier_count()
	if carrier_label:
		carrier_label.visible = true
	if carrier_slider:
		carrier_slider.visible = true
		carrier_slider.min_value = 1
		carrier_slider.max_value = max(1, carriers)
		carrier_slider.value = 1
	if escort_label:
		escort_label.visible = false
	if escort_slider:
		escort_slider.visible = false
		escort_slider.value = 0
	_update_carrier_send_labels()


## FUT-38 slice 4: build the (programmatic) action panel for a selected parked carrier.
func _create_carrier_panel() -> void:
	carrier_panel = Panel.new()
	carrier_panel.name = "CarrierPanel"
	carrier_panel.visible = false
	carrier_panel.custom_minimum_size = Vector2(210, 0)
	var vb := VBoxContainer.new()
	vb.name = "VBox"
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 12
	vb.offset_top = 10
	vb.offset_right = -12
	vb.offset_bottom = -10
	vb.add_theme_constant_override("separation", 6)
	carrier_panel.add_child(vb)
	carrier_info_label = Label.new()
	carrier_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(carrier_info_label)
	carrier_repark_btn = Button.new()
	carrier_repark_btn.pressed.connect(_on_carrier_repark_pressed)
	vb.add_child(carrier_repark_btn)
	carrier_send_btn = Button.new()
	carrier_send_btn.pressed.connect(_on_carrier_send_pressed)
	vb.add_child(carrier_send_btn)
	carrier_launch_btn = Button.new()
	carrier_launch_btn.pressed.connect(_on_carrier_launch_pressed)
	vb.add_child(carrier_launch_btn)
	carrier_close_btn = Button.new()
	carrier_close_btn.pressed.connect(_on_carrier_close_pressed)
	vb.add_child(carrier_close_btn)
	$HUD.add_child(carrier_panel)


## Returns the current player's held (stationary) parked carrier under `world_pos`, or null.
func _get_parked_carrier_at(world_pos: Vector2) -> Fleet:
	for fleet in fleets_in_transit:
		if not fleet.is_parked or fleet.owner_id != current_player:
			continue
		if not fleet.is_holding(current_turn):
			continue  # only a carrier that has arrived and is holding station is selectable
		if world_pos.distance_to(fleet.waypoint) <= 16.0:
			return fleet
	return null


## Returns a held carrier (owner_id, stationary) whose hold point is at `point`, or null.
func _find_held_carrier_at(owner_id: int, point: Vector2) -> Fleet:
	for fleet in fleets_in_transit:
		if fleet.is_parked and fleet.owner_id == owner_id and fleet.is_holding(current_turn) \
				and fleet.waypoint.distance_to(point) <= 16.0:
			return fleet
	return null


## Show the parked-carrier action panel for `carrier`.
func _show_carrier_panel(carrier: Fleet) -> void:
	selected_parked_carrier = carrier
	var cargo_f := carrier.fighter_count
	var cargo_b := carrier.bomber_count
	var cap := carrier.carrier_count * ShipTypes.CARRIER_CAPACITY
	carrier_info_label.text = _t("carrier_panel_info") % [cargo_f, cargo_b, cargo_f + cargo_b, cap]
	carrier_repark_btn.text = _t("carrier_repark")
	carrier_send_btn.text = _t("carrier_send_to")
	carrier_launch_btn.text = _t("carrier_launch_fighters")
	carrier_launch_btn.disabled = cargo_f <= 0
	carrier_launch_btn.modulate = BTN_DIM if cargo_f <= 0 else BTN_AVAILABLE
	carrier_close_btn.text = _t("close")
	var screen := carrier.waypoint * _map_zoom + _map_offset
	_position_panel_near_route(carrier_panel, screen, screen)
	carrier_panel.visible = true
	action_panel.visible = false
	system_info_label.text = ""
	queue_redraw()


func _on_carrier_close_pressed() -> void:
	carrier_panel.visible = false
	selected_parked_carrier = null
	carrier_dispatch_mode = 0
	queue_redraw()


## Re-park: move this held carrier to a new free-space point (reuses park placement mode).
func _on_carrier_repark_pressed() -> void:
	if _orders_locked():  # #57
		return
	if selected_parked_carrier == null or _mp_waiting_lock:  # #54: carrier_panel itself stays open (read-only) while locked, but its actions don't
		return
	park_retask_fleet = selected_parked_carrier
	park_source_system = null
	park_mode = true
	park_point_preview = selected_parked_carrier.waypoint
	carrier_panel.visible = false
	system_info_label.text = _t("park_hint_start")
	queue_redraw()


## Send the whole carrier (with its cargo) to a target system — pick the system next.
func _on_carrier_send_pressed() -> void:
	if _orders_locked():  # #57
		return
	if selected_parked_carrier == null or _mp_waiting_lock:  # #54
		return
	carrier_dispatch_mode = 1
	carrier_panel.visible = false
	system_info_label.text = _t("carrier_pick_target")
	queue_redraw()


## Launch only the cargo fighters at a target system (carrier stays) — pick the system next.
func _on_carrier_launch_pressed() -> void:
	if _orders_locked():  # #57
		return
	if selected_parked_carrier == null or selected_parked_carrier.fighter_count <= 0 or _mp_waiting_lock:  # #54
		return
	carrier_dispatch_mode = 2
	carrier_panel.visible = false
	system_info_label.text = _t("carrier_pick_target_launch")
	queue_redraw()


## Re-task a held carrier to a new hold point. The old waypoint becomes the leg source
## (spawn_position idiom); it stays is_parked and holds again on arrival.
func _repark_carrier(carrier: Fleet, new_point: Vector2) -> void:
	if _network_backend != null:  # MP: identify the held carrier by its current (old) waypoint
		_network_backend.carrier_repark(carrier.waypoint, new_point)
	elif _is_hotseat():  # FUT-46 H2 (identify by the pre-change hold point)
		_queue_hotseat_order({"type": "carrier_repark", "wx": carrier.waypoint.x, "wy": carrier.waypoint.y,
			"nwx": new_point.x, "nwy": new_point.y})
	carrier.spawn_position = carrier.waypoint
	carrier.source_system_id = -1
	carrier.waypoint = new_point
	carrier.departure_turn = current_turn
	var dist := carrier.spawn_position.distance_to(new_point)
	carrier.arrival_turn = current_turn + Fleet.calculate_travel_time(dist, 1, 0, 1)  # carrier speed
	park_retask_fleet = null
	selected_parked_carrier = null
	park_mode = false
	_update_fog_of_war()
	queue_redraw()


## Un-park the whole carrier and fly it to a target system (normal carrier arrival, full-morale cargo).
func _dispatch_carrier_to_system(carrier: Fleet, target: StarSystem) -> void:
	if _network_backend != null:  # MP: identify the held carrier by its waypoint (before it changes)
		_network_backend.carrier_dispatch(carrier.waypoint, target.system_id, 0)
	elif _is_hotseat():  # FUT-46 H2
		_queue_hotseat_order({"type": "carrier_dispatch", "wx": carrier.waypoint.x, "wy": carrier.waypoint.y,
			"target": target.system_id, "mode": 0})
	carrier.spawn_position = carrier.waypoint
	carrier.source_system_id = -1
	carrier.target_system_id = target.system_id
	carrier.is_parked = false
	carrier.departure_turn = current_turn
	var dist := carrier.waypoint.distance_to(target.position)
	carrier.arrival_turn = current_turn + carrier.get_travel_time(dist)
	carrier_dispatch_mode = 0
	selected_parked_carrier = null
	_update_fog_of_war()
	queue_redraw()


## Launch the cargo fighters as a plain strike fleet from the hold point; the carrier stays parked.
## The fighters travel from the forward point (short hop -> near-full travel morale, EF/CR design).
func _launch_fighters_to_system(carrier: Fleet, target: StarSystem) -> void:
	var launch_f := carrier.fighter_count
	if launch_f <= 0:
		carrier_dispatch_mode = 0
		return
	if _network_backend != null:  # MP: identify the held carrier by its waypoint
		_network_backend.carrier_dispatch(carrier.waypoint, target.system_id, 1)
	elif _is_hotseat():  # FUT-46 H2
		_queue_hotseat_order({"type": "carrier_dispatch", "wx": carrier.waypoint.x, "wy": carrier.waypoint.y,
			"target": target.system_id, "mode": 1})
	var dist := carrier.waypoint.distance_to(target.position)
	var strike := Fleet.new(carrier.owner_id, launch_f, -1, target.system_id, current_turn, dist, 0)
	strike.spawn_position = carrier.waypoint
	fleets_in_transit.append(strike)
	carrier.fighter_count -= launch_f
	carrier_dispatch_mode = 0
	selected_parked_carrier = null
	_update_fog_of_war()
	queue_redraw()


## Open the send panel to reload fighters from `sys` into a held `carrier` (fighters only, capped
## at the carrier's remaining capacity). Reuses the send panel like the park send.
func _open_reload_send(sys: StarSystem, carrier: Fleet) -> void:
	if _is_all_ai():
		return
	var cap_left: int = carrier.carrier_count * ShipTypes.CARRIER_CAPACITY - (carrier.fighter_count + carrier.bomber_count)
	if cap_left <= 0 or sys.fighter_count <= 0:
		system_info_label.text = _t("carrier_reload_full")
		return
	send_source_system = sys
	send_target_system = null
	send_source_station_idx = -1
	send_target_station_idx = -1
	send_is_park = false
	send_is_reload = true
	send_reload_carrier = carrier
	# Fighters only, capped at remaining capacity; hide bomber/carrier/escort/max/all/raid controls
	fighter_slider.max_value = min(sys.fighter_count, cap_left)
	fighter_slider.value = 0
	bomber_slider.value = 0
	bomber_slider.visible = false
	var bomber_label = $HUD/SendPanel/VBox/BomberLabel
	if bomber_label:
		bomber_label.visible = false
	if carrier_label:
		carrier_label.visible = false
	if carrier_slider:
		carrier_slider.visible = false
	if escort_label:
		escort_label.visible = false
	if escort_slider:
		escort_slider.visible = false
	send_max_button.visible = false
	send_all_button.visible = false
	if raid_check:
		raid_check.visible = false
	send_panel.visible = true
	action_panel.visible = false
	show_fleet_arrow = true
	var screen := carrier.waypoint * _map_zoom + _map_offset
	_position_panel_near_route(send_panel, sys.global_position, screen)
	_update_send_count_label()
	queue_redraw()


func _start_send_fleet(source: StarSystem, target: StarSystem) -> void:
	if _orders_locked():  # #57
		return
	if _is_all_ai():
		return  # spectator/simulation: no player actions
	send_source_system = source
	send_target_system = target

	# Setup fighter slider
	fighter_slider.max_value = source.fighter_count
	fighter_slider.value = ceili(source.fighter_count / 2.0)

	# Setup bomber slider
	bomber_slider.max_value = source.bomber_count
	bomber_slider.value = ceili(source.bomber_count / 2.0) if source.bomber_count > 0 else 0
	bomber_slider.visible = source.bomber_count > 0

	# Find and update bomber label visibility
	var bomber_label = $HUD/SendPanel/VBox/BomberLabel
	if bomber_label:
		bomber_label.visible = source.bomber_count > 0

	send_panel.visible = true
	action_panel.visible = false
	show_fleet_arrow = true
	# Restore the Max/All shortcuts + raid toggle hidden by a preceding park send
	send_max_button.visible = true
	send_all_button.visible = true
	if raid_check:
		raid_check.visible = game_ruleset.raid_mode  # FUT-45 P3: raid module gate
	queue_redraw()

	# Position panel to not obscure stars or arrow
	_position_send_panel()

	_update_send_count_label()
	_configure_carrier_send_controls()


## Utility: Position a panel near a source->target route without overlapping the arrow or stars.
## Resizes the panel to fit its VBox child, then tries 6 candidate positions around the source
## and picks the one with the best score (far from arrow line and target, not overlapping).
func _position_panel_near_route(panel: Panel, source_pos: Vector2, target_pos: Vector2) -> void:
	# Resize panel to fit content
	var vbox = panel.get_node("VBox")
	var padding = Vector2(40, 40)
	var needed_size = vbox.get_combined_minimum_size() + padding
	needed_size.x = max(needed_size.x, panel.custom_minimum_size.x)
	needed_size.y = max(needed_size.y, panel.custom_minimum_size.y)
	panel.size = needed_size

	var viewport_size = get_viewport().get_visible_rect().size
	var panel_size = panel.size
	var margin = 20.0
	var offset_dist = 60.0

	var to_target = (target_pos - source_pos).normalized()
	var perp = Vector2(-to_target.y, to_target.x)
	var mid_pos = source_pos.lerp(target_pos, 0.5)

	# Candidate anchors: source, midpoint, target — perpendicular and behind directions
	var anchors = [source_pos, mid_pos, target_pos]
	var positions: Array[Vector2] = []
	for anchor in anchors:
		for dir in [perp, -perp, -to_target, to_target]:
			var panel_center = anchor + dir * (offset_dist + panel_size.x / 2)
			var panel_pos = panel_center - panel_size / 2.0
			panel_pos.x = clamp(panel_pos.x, margin, viewport_size.x - panel_size.x - margin)
			panel_pos.y = clamp(panel_pos.y, margin + 50, viewport_size.y - panel_size.y - margin)
			positions.append(panel_pos)

	var best_pos = positions[0]
	var best_score = -INF
	var arrow_len = source_pos.distance_to(target_pos)

	for pos in positions:
		var check_points = [
			pos, pos + Vector2(panel_size.x, 0),
			pos + Vector2(0, panel_size.y), pos + panel_size,
			pos + panel_size / 2.0,
			pos + Vector2(panel_size.x / 2, 0), pos + Vector2(panel_size.x / 2, panel_size.y),
			pos + Vector2(0, panel_size.y / 2), pos + Vector2(panel_size.x, panel_size.y / 2),
		]

		# Minimum distance from panel to arrow line
		var min_dist_line = INF
		for pt in check_points:
			var to_pt = pt - source_pos
			var proj = to_pt.dot(to_target)
			var closest = source_pos + to_target * clampf(proj, 0, arrow_len)
			min_dist_line = min(min_dist_line, pt.distance_to(closest))

		# Penalty if panel overlaps the line segment (rect intersection check)
		var panel_rect = Rect2(pos, panel_size)
		var line_overlap_penalty: float = 0.0
		if min_dist_line < 5.0:
			line_overlap_penalty = 600.0
		elif min_dist_line < 20.0:
			line_overlap_penalty = 300.0

		# Penalty for overlapping source or target
		var source_penalty: float = 0.0
		var target_penalty: float = 0.0
		if panel_rect.has_point(source_pos):
			source_penalty = 400.0
		if panel_rect.has_point(target_pos):
			target_penalty = 500.0

		# Distance to target and source
		var min_dist_target = INF
		var min_dist_source = INF
		for pt in check_points:
			min_dist_target = min(min_dist_target, pt.distance_to(target_pos))
			min_dist_source = min(min_dist_source, pt.distance_to(source_pos))

		if min_dist_target < 30.0:
			target_penalty = max(target_penalty, 300.0)
		if min_dist_source < 30.0:
			source_penalty = max(source_penalty, 200.0)

		# Score: maximize distance from line, penalize overlaps
		var score = min_dist_line * 3.0 + min_dist_target * 1.5 + min_dist_source * 1.0 - line_overlap_penalty - target_penalty - source_penalty
		if score > best_score:
			best_score = score
			best_pos = pos

	panel.position = best_pos


func _position_send_panel() -> void:
	_position_panel_near_route(send_panel, send_source_system.global_position, send_target_system.global_position)


func _on_fighter_slider_changed(_value: float) -> void:
	_update_send_count_label()
	queue_redraw()  # Update arrow color based on fleet composition


func _on_bomber_slider_changed(_value: float) -> void:
	_update_send_count_label()
	queue_redraw()  # Update arrow color based on fleet composition


func _update_send_count_label() -> void:
	var fighters = int(fighter_slider.value)
	var bombers = int(bomber_slider.value) if bomber_slider.visible else 0
	var source_pos = _get_send_source_pos()
	var target_pos = _get_send_target_pos()
	var distance = source_pos.distance_to(target_pos)
	var travel_time = Fleet.calculate_travel_time(distance, fighters, bombers)
	var morale = Fleet.calculate_fighter_morale(travel_time)

	var text = _t("send_count") % fighters
	if morale < 1.0 and fighters > 0:
		text += _t("send_morale") % int(morale * 100)
	if bombers > 0:
		text += _t("send_bombers") % bombers
	text += _t("arrives_in") % max(1, travel_time)

	# Shield crossing preview
	var crossings = _get_shield_crossings(
		source_pos, target_pos,
		current_player, fighters, bombers
	)
	if crossings.size() > 0:
		var total_f_loss = 0
		var total_b_loss = 0
		var any_f_blocked = false
		var any_b_blocked = false
		for effect in crossings:
			if effect["fighter_blocked"]:
				any_f_blocked = true
			else:
				total_f_loss += effect["fighter_losses"]
			if effect["bomber_blocked"]:
				any_b_blocked = true
			else:
				total_b_loss += effect["bomber_losses"]

		if any_f_blocked and (any_b_blocked or bombers == 0):
			text += "\n" + _t("shield_send_label") + ": " + _t("shield_all_blocked")
		elif any_f_blocked:
			text += "\n" + _t("shield_send_label") + ": " + _t("shield_f_blocked")
			if total_b_loss > 0:
				text += ", -%d B" % total_b_loss
		else:
			var loss_parts: Array = []
			if total_f_loss > 0:
				loss_parts.append("-%d F" % total_f_loss)
			if total_b_loss > 0:
				loss_parts.append("-%d B" % total_b_loss)
			if any_b_blocked:
				loss_parts.append(_t("shield_b_blocked"))
			if loss_parts.size() > 0:
				text += "\n" + _t("shield_send_label") + ": " + ", ".join(loss_parts)

	send_count_label.text = text


## Get all enemy shield line crossings for a fleet path.
## Returns Array of shield effect Dictionaries from calculate_shield_effect.
func _get_shield_crossings(source_pos: Vector2, target_pos: Vector2,
						   fleet_owner: int, fighters: int, bombers: int) -> Array:
	var crossings: Array = []
	for line in shield_lines:
		if line["owner_id"] == fleet_owner:
			continue  # Own shield lines don't affect own fleets
		var pos_a = _get_entity_world_pos(line["system_a"])
		var pos_b = _get_entity_world_pos(line["system_b"])
		if pos_a == Vector2.ZERO or pos_b == Vector2.ZERO:
			continue
		if Combat.segments_intersect(source_pos, target_pos, pos_a, pos_b):
			var distance = pos_a.distance_to(pos_b)
			var effect = Combat.calculate_shield_effect(
				_get_entity_battery_count(line["system_a"]),
				_get_entity_battery_count(line["system_b"]),
				distance, fighters, bombers
			)
			crossings.append(effect)
	return crossings


func _on_send_max_confirmed() -> void:
	if _orders_locked():  # #57
		return
	var max_total: int = ShipTypes.MAX_FLEET_SIZE
	var available_f: int = int(fighter_slider.max_value)
	var available_b: int = int(bomber_slider.max_value) if bomber_slider.visible else 0
	var total: int = available_f + available_b

	# Check shield blockade before committing
	var crossings = _get_shield_crossings(
		_get_send_source_pos(), _get_send_target_pos(),
		current_player, available_f, available_b
	)
	for effect in crossings:
		if effect["fighter_blocked"] and (effect["bomber_blocked"] or available_b == 0):
			system_info_label.text = _t("fleet_blocked")
			return

	if total <= max_total:
		fighter_slider.value = available_f
		bomber_slider.value = available_b
	else:
		# Cap at MAX_FLEET_SIZE, preserving fighter/bomber ratio
		var f_ratio: float = float(available_f) / float(total)
		var send_f: int = int(round(f_ratio * max_total))
		send_f = mini(send_f, available_f)
		var send_b: int = mini(max_total - send_f, available_b)
		# Fill remainder if rounding left a gap
		if send_f + send_b < max_total:
			send_f = mini(send_f + (max_total - send_f - send_b), available_f)
		fighter_slider.value = send_f
		bomber_slider.value = send_b

	_on_send_confirmed()


func _on_send_all_confirmed() -> void:
	if _orders_locked():  # #57
		return
	var available_f: int = int(fighter_slider.max_value)
	var available_b: int = int(bomber_slider.max_value) if bomber_slider.visible else 0
	var total: int = available_f + available_b

	if total <= 0:
		send_panel.visible = false
		show_fleet_arrow = false
		queue_redraw()
		return

	# Check shield blockade before committing
	var source_pos = _get_send_source_pos()
	var target_pos = _get_send_target_pos()
	var crossings = _get_shield_crossings(source_pos, target_pos, current_player, available_f, available_b)
	for effect in crossings:
		if effect["fighter_blocked"] and (effect["bomber_blocked"] or available_b == 0):
			system_info_label.text = _t("fleet_blocked")
			return

	var distance: float = source_pos.distance_to(target_pos)
	var remaining_f: int = available_f
	var remaining_b: int = available_b

	# All waves belong to ONE dispatch and must arrive together — pin them to the WHOLE force's travel
	# time (slowest ship). Otherwise a ratio-split tail wave that ends up pure-fighter (fighter speed)
	# outruns the bomber-carrying main wave and the assault lands piecemeal ("2 attack, then 40").
	var shared_arrival: int = current_turn + Fleet.calculate_travel_time(distance, available_f, available_b)

	# Split into MAX_FLEET_SIZE waves, preserving fighter/bomber ratio
	while remaining_f + remaining_b > 0:
		var remaining_total: int = remaining_f + remaining_b
		var wave_size: int = mini(remaining_total, ShipTypes.MAX_FLEET_SIZE)
		var wave_f: int
		var wave_b: int

		if remaining_total <= ShipTypes.MAX_FLEET_SIZE:
			wave_f = remaining_f
			wave_b = remaining_b
		else:
			var f_ratio: float = float(remaining_f) / float(remaining_total)
			wave_f = int(round(f_ratio * wave_size))
			wave_f = mini(wave_f, remaining_f)
			wave_b = mini(wave_size - wave_f, remaining_b)
			if wave_f + wave_b < wave_size:
				wave_f = mini(wave_f + (wave_size - wave_f - wave_b), remaining_f)

		var fleet = Fleet.new(
			current_player, wave_f,
			_get_send_source_id(), _get_send_target_id(),
			current_turn, distance, wave_b
		)
		fleet.arrival_turn = shared_arrival  # keep every wave of this dispatch together
		fleets_in_transit.append(fleet)
		remaining_f -= wave_f
		remaining_b -= wave_b

	# Remove all ships from source
	if send_source_system:
		send_source_system.remove_fighters(available_f)
		send_source_system.remove_bombers(available_b)
	elif send_source_station_idx >= 0:
		var src = stations[send_source_station_idx]
		src["fighter_count"] = max(0, src["fighter_count"] - available_f)
		src["bomber_count"] = max(0, src["bomber_count"] - available_b)

	# FUT-32: log human fleet dispatch
	var _tgt_id := _get_send_target_id()
	var _tgt_owner := -1
	var _tgt_fighters := 0
	for _sys in systems:
		if _sys.system_id == _tgt_id:
			_tgt_owner = _sys.owner_id
			_tgt_fighters = _sys.fighter_count
			break
	_game_logger.log_fleet_sent(current_turn, current_player, false,
		_get_send_source_id(), _tgt_id, available_f, available_b, _tgt_owner, _tgt_fighters,
		"", Fleet.calculate_travel_time(distance, available_f, available_b))

	# Multiplayer: send as a single order (server creates one fleet)
	if _network_backend != null:
		_network_backend.send_fleet(_get_send_source_id(), _get_send_target_id(), available_f, available_b)
	elif _is_hotseat():
		# FUT-46 H2: record one send order for the whole force (waves are a display/cap detail of the apply).
		_queue_hotseat_order({"type": "send_fleet", "source": _get_send_source_id(),
			"target": _get_send_target_id(), "fighters": available_f, "bombers": available_b})

	send_panel.visible = false
	show_fleet_arrow = false
	queue_redraw()
	_update_ui()

	if selected_system and selected_system.get_total_ships() == 0:
		selected_system.set_selected(false)
		selected_system = null
		action_panel.visible = false
		system_info_label.text = ""
	elif selected_system:
		_show_owned_system_info(selected_system)


func _on_send_confirmed() -> void:
	if _orders_locked():  # #57
		return
	var fighters = int(fighter_slider.value)
	var bombers = int(bomber_slider.value) if bomber_slider.visible else 0
	# FUT-38: carrier + escort from the (optional) carrier controls
	var carriers = int(carrier_slider.value) if (carrier_slider and carrier_slider.visible) else 0
	var escort = clampi(int(escort_slider.value) if (escort_slider and escort_slider.visible) else 0, 0, fighters)
	if send_is_park:
		escort = 0  # a parked carrier holds no escort — its cargo scrambles to defend instead
		if carriers <= 0:
			send_panel.visible = false
			show_fleet_arrow = false
			send_is_park = false
			queue_redraw()
			return

	if fighters <= 0 and bombers <= 0 and carriers <= 0:
		send_panel.visible = false
		show_fleet_arrow = false
		queue_redraw()
		return

	var source_pos = _get_send_source_pos()
	var target_pos = _get_send_target_pos()

	# Check shield blockade before sending
	var crossings = _get_shield_crossings(source_pos, target_pos, current_player, fighters, bombers)
	var fully_blocked = false
	for effect in crossings:
		if effect["fighter_blocked"] and (effect["bomber_blocked"] or bombers == 0):
			fully_blocked = true
			break
	if fully_blocked:
		system_info_label.text = _t("fleet_blocked")
		return

	# Phase 2/4 — Allied stations still cannot be targeted (Phase 2 non-aggression);
	# allied star systems are allowed as garrison destinations (Phase 4).
	if send_target_station_idx >= 0:
		var tgt_station_owner: int = stations[send_target_station_idx].get("owner_id", -1)
		if tgt_station_owner >= 0 and tgt_station_owner != current_player \
				and _are_allied(current_player, tgt_station_owner):
			system_info_label.text = _t("fleet_allied_target")
			return

	# FUT-38: capacity check — cargo (bombers + carried fighters) must fit the carriers
	if carriers > 0:
		var cargo: int = bombers + (fighters - escort)
		if cargo > carriers * ShipTypes.CARRIER_CAPACITY:
			system_info_label.text = _t("carrier_over_capacity") % (carriers * ShipTypes.CARRIER_CAPACITY)
			return

	# Create fleet
	var distance = source_pos.distance_to(target_pos)
	var source_id = _get_send_source_id()
	var target_id = _get_send_target_id()
	var fleet = Fleet.new(
		current_player,
		fighters,
		source_id,
		target_id,
		current_turn,
		distance,
		bombers,
		carriers,
		escort
	)

	# FUT-38: park send — the carrier holds at the free-space point instead of landing.
	if send_is_park:
		fleet.is_parked = true
		fleet.waypoint = send_park_point
	# FUT-38: reload send — fighters fly to a held carrier and load as cargo on arrival.
	if send_is_reload and send_reload_carrier != null:
		fleet.is_reload = true
		fleet.waypoint = send_reload_carrier.waypoint

	# FUT-42: raid mode applies only to enemy/neutral SYSTEM targets (not own/allied, not stations)
	if raid_check and raid_check.button_pressed and game_ruleset.raid_mode and send_target_system != null \
			and send_target_station_idx < 0:
		var _tgt_owner: int = send_target_system.owner_id
		if _tgt_owner != current_player and not _are_allied(current_player, _tgt_owner):
			fleet.is_raid = true

	# Remove ships from source (incl. carriers — FUT-38)
	if send_source_system:
		send_source_system.remove_fighters(fighters)
		send_source_system.remove_bombers(bombers)
		send_source_system.carrier_count = max(0, send_source_system.carrier_count - carriers)
	elif send_source_station_idx >= 0:
		var src = stations[send_source_station_idx]
		src["fighter_count"] = max(0, src["fighter_count"] - fighters)
		src["bomber_count"] = max(0, src["bomber_count"] - bombers)
		src["carrier_count"] = max(0, src.get("carrier_count", 0) - carriers)
	fleets_in_transit.append(fleet)

	# Multiplayer: notify server. Local state is optimistic and will be
	# reconciled when the server sends back the post-turn state.
	if _network_backend != null:
		if send_is_park:
			_network_backend.park_carrier(source_id, send_park_point, fighters, bombers, carriers)
		elif send_is_reload and send_reload_carrier != null:
			_network_backend.reload_carrier(source_id, send_reload_carrier.waypoint, fighters)
		else:
			_network_backend.send_fleet(source_id, target_id, fighters, bombers, fleet.is_raid, carriers, escort)
	elif _is_hotseat():
		# FUT-46 H2: record the order for round-resolution replay (also applied optimistically above).
		if send_is_park:
			_queue_hotseat_order({"type": "park_carrier", "source": source_id,
				"wx": send_park_point.x, "wy": send_park_point.y,
				"fighters": fighters, "bombers": bombers, "carriers": carriers})
		elif send_is_reload and send_reload_carrier != null:
			_queue_hotseat_order({"type": "reload_carrier", "source": source_id,
				"wx": send_reload_carrier.waypoint.x, "wy": send_reload_carrier.waypoint.y, "fighters": fighters})
		else:
			_queue_hotseat_order({"type": "send_fleet", "source": source_id, "target": target_id,
				"fighters": fighters, "bombers": bombers, "carriers": carriers, "escort": escort,
				"raid": fleet.is_raid})

	# Update UI
	send_panel.visible = false
	send_is_park = false
	send_is_reload = false
	send_reload_carrier = null
	if raid_check:
		raid_check.button_pressed = false  # FUT-42: reset raid toggle after each send
	show_fleet_arrow = false
	queue_redraw()
	_update_ui()

	# Deselect system if all ships were sent, otherwise update info
	if selected_system and selected_system.get_total_ships() == 0:
		selected_system.set_selected(false)
		selected_system = null
		action_panel.visible = false
		system_info_label.text = ""
	elif selected_system:
		_show_owned_system_info(selected_system)


func _on_send_cancelled() -> void:
	send_panel.visible = false
	if raid_check:
		raid_check.button_pressed = false  # FUT-42: reset raid toggle on cancel
	show_fleet_arrow = false
	queue_redraw()
	send_source_system = null
	send_target_system = null
	send_source_station_idx = -1
	send_target_station_idx = -1
	send_is_park = false  # FUT-38
	send_is_reload = false
	send_reload_carrier = null
	park_source_system = null


func _on_end_turn_pressed() -> void:
	# All-AI / simulation runs advance automatically (auto-loop via _show_player_transition). A manual
	# end-turn here would start a SECOND concurrent turn loop → re-entrant AI execution and a racing
	# _llm_prefetch access. Ignore the button in that mode.
	if _is_all_ai():
		return
	# Deselect
	if selected_system:
		selected_system.set_selected(false)
		selected_system = null
	send_panel.visible = false
	action_panel.visible = false

	if _network_backend != null:
		# FUT-28: in slow mode, clicking while already submitted = retract
		if _mp_slow_mode and _mp_orders_submitted:
			_network_backend.retract_turn()
			_mp_orders_submitted = false
			end_turn_button.text = _t("submit_orders")
			end_turn_button.tooltip_text = _t("tt_submit_slow")
			return
		# Multiplayer: submit turn to server and wait
		_network_backend.end_turn()
		_mp_orders_submitted = true
		if _mp_slow_mode:
			end_turn_button.text = _t("retract_orders")
			end_turn_button.disabled = false
		else:
			end_turn_button.disabled = true
			end_turn_button.text = _t("waiting")
			# #54: read-only wait starts now (optimistic — _on_network_waiting confirms it once the
			# server's broadcast comes back). Force-cancel any mode so nothing mutating lingers.
			_mp_waiting_lock = true
			_cancel_all_action_modes()
		return

	# FUT-46 hotseat (H3/H4): this human's optimistic moves are already recorded (H2). Revert them to the
	# frozen start-of-round so the NEXT human decides on the same clean state; standing_orders (config) and
	# the collected queues survive the restore. The real orders are re-applied together at round resolution.
	if _is_hotseat():
		var _cp := current_player
		var _so: Dictionary = standing_orders.duplicate(true)  # keep this-turn standing-order edits
		# SC-27: the statistics series are a RECORD of what each player saw, not part of the world
		# being rewound — and `deserialize` restores them along with everything else. Since the
		# snapshot predates this human's turn, restoring it threw away the history point they had just
		# recorded, at EVERY handover: the first human's curve never accumulated anything at all while
		# the last human's (whose turn ends without a restore) filled up normally. Same reasoning as
		# standing_orders above.
		var _sh := _stats_history
		var _sc := _stats_combat
		var _sf := _stats_combat_foes
		var _sterr := _stats_territory
		GameStateSerializer.deserialize(_hotseat_snapshot, self)
		current_player = _cp
		standing_orders = _so
		_stats_history = _sh
		_stats_combat = _sc
		_stats_combat_foes = _sf
		_stats_territory = _sterr
		_update_fog_of_war()
		_update_ui()
		queue_redraw()
		if _hotseat_is_last_human():
			_hotseat_resolve_round()
		else:
			_advance_to_next_player()  # next human, on the frozen start-of-round
		return

	# FUT-46: run THIS human's standing orders now — at the END of their turn, AFTER their manual orders —
	# so a manual redirect this turn always wins over the standing transfer (uniform with MP _resolve_turn).
	_execute_standing_orders(current_player)
	_advance_to_next_player()


## FUT-46 H4: true iff no human plays after the current one this round (humans-first order → all remaining
## slots are AI). At that point the whole round is resolved at once.
func _hotseat_is_last_human() -> bool:
	for i in range(_round_pos + 1, _round_order.size()):
		if _round_order[i] < players.size() and not players[_round_order[i]].is_ai:
			return false
	return true


## FUT-46 H4: resolve a hotseat round on the (restored) frozen start-of-round state — apply every human's
## collected MANUAL orders, then their standing orders, then let the AIs apply their round-start decisions
## via the normal turn flow, then _process_turn_end at the round wrap. Diplomacy stays real-time (Option 2:
## it was applied immediately during the turns and is not part of the frozen queue).
func _hotseat_resolve_round() -> void:
	for pid in range(players.size()):
		if not players[pid].is_ai and _hotseat_orders.has(pid):
			GameSession.apply_human_orders(self, pid, _hotseat_orders[pid])
	for pid in range(players.size()):
		if not players[pid].is_ai:
			_execute_standing_orders(pid)
	_hotseat_orders.clear()
	_advance_to_next_player()  # step to the AI slots (they apply their prefetched decisions), then wrap → process


## FUT-45: this round's player order — all HUMAN slots first (in slot order), then all AI slots. All-AI
## games reduce to plain slot order, so sims/all-AI rounds are unchanged.
func _compute_round_order() -> Array[int]:
	var order: Array[int] = []
	# MP / server / sim drive their own resolution — keep plain slot order there. Humans-first is SP-only.
	if server_mode or _network_backend != null:
		for i in range(player_count):
			order.append(i)
		return order
	var humans: Array[int] = []
	var ais: Array[int] = []
	for i in range(player_count):
		if players[i].is_ai:
			ais.append(i)
		else:
			humans.append(i)
	return humans + ais


func _advance_to_next_player() -> void:
	if _round_order.is_empty():
		_round_order = _compute_round_order()
		_round_pos = _round_order.find(current_player)
	_round_pos += 1

	if _round_pos >= _round_order.size():
		# All players have taken their turn, process end of round
		# FUT-32: snapshot active players before resolution to detect eliminations
		var _active_before: Array[int] = []
		for _pp in players:
			if not _is_player_eliminated(_pp.id):
				_active_before.append(_pp.id)
		_process_turn_end()
		# FUT-32: log newly eliminated players
		for _pid in _active_before:
			if _is_player_eliminated(_pid):
				_game_logger.log_eliminated(current_turn, _pid, -1)
		# FUT-32: per-turn snapshot (uses current_turn before increment)
		_game_logger.end_turn(current_turn, self)
		_round_order = _compute_round_order()  # FUT-45: recompute (humans first) for the new round
		_round_pos = 0
		current_player = _round_order[0]
		current_turn += 1
		# FUT-29: process alliance expirations and terminations (hotseat only)
		if not server_mode and _network_backend == null:
			_hotseat_process_alliance_expirations()
			_hotseat_process_alliance_terminations()
		# Auto-save after each full round (single-player only)
		if not server_mode and _network_backend == null:
			save_game("autosave")
	else:
		current_player = _round_order[_round_pos]  # FUT-45: next player in the humans-first order

	# Check for game over (only early-check for all-AI games; humans see reports first)
	if _is_all_ai():
		if _check_victory():
			return

	# Hotseat: notify + mark unseen for new player's pending negotiations.
	# Distinguish partner-approved (D highlight only) from partner-changed-terms
	# (D highlight + cyan on info line). When partner approves, approved_by contains
	# their id; when they change terms, approved_by is reset (empty for their side).
	if _network_backend == null and not players[current_player].is_ai:
		var my_negs := alliance_negotiations.filter(func(n):
			return n.get("player_a") == current_player or n.get("player_b") == current_player)
		for n in my_negs:
			var partner_hs: int = n.get("player_b") if n.get("player_a") == current_player \
				else n.get("player_a")
			if n.get("last_modified_by", -1) != partner_hs:
				continue
			_diplomacy_notify = true
			# Only mark info line unseen when partner changed terms (not just approved).
			# A term change resets approved_by, so partner won't be in it.
			if not (partner_hs in n.get("approved_by", [])):
				_unseen_neg_ids[n.get("negotiation_id", "")] = true

	# Show transition to next player (combat report shown after transition)
	# Use call_deferred to avoid deep recursion with consecutive AI players
	call_deferred("_show_player_transition")


func _is_player_eliminated(player_id: int) -> bool:
	# Check if a player has no systems, no stations, and no fleets
	for system in systems:
		if system.owner_id == player_id:
			return false
	for station in stations:
		if station["owner_id"] == player_id:
			return false
	for fleet in fleets_in_transit:
		if fleet.owner_id == player_id:
			return false
	return true


func _is_all_ai() -> bool:
	for player in players:
		if not player.is_ai:
			return false
	return true


func _count_human_players() -> int:
	var count := 0
	for player in players:
		if not player.is_ai:
			count += 1
	return count


## FUT-46: true iff this is a LOCAL hotseat game with more than one human — the only mode that needs
## order-collection for simultaneity (SP-single reveals its own orders harmlessly; MP resolves server-side).
func _is_hotseat() -> bool:
	return _network_backend == null and not server_mode and _count_human_players() > 1


## FUT-46 H2: record a human's per-turn action as an MP-format order dict for the current player, so it can
## be re-applied at round resolution after the start-of-round state is restored. Call ALONGSIDE the existing
## optimistic apply (which gives the acting human immediate feedback). No-op outside hotseat.
func _queue_hotseat_order(order: Dictionary) -> void:
	if not _is_hotseat():
		return
	if not _hotseat_orders.has(current_player):
		_hotseat_orders[current_player] = []
	_hotseat_orders[current_player].append(order)


## FUT-37: one persistent LlmAiController node per LLM player (holds its HTTPRequest + persona).
var _llm_controllers: Dictionary = {}  # player_id -> LlmAiController
## FUT-37: prefetched LLM decisions. pid -> {"turn": int, "done": bool, "result": Dictionary}
var _llm_prefetch: Dictionary = {}

## FUT-37: one inference gate PER server KV slot. Each LLM player is pinned to a fixed slot
## (player_id % SERVER_SLOTS, see LlmConfig) and holds that slot's gate across its Stage-1 + Stage-2 so
## both stages reuse the same warm prompt cache instead of re-prefilling. Players on DIFFERENT slots run
## concurrently (the throughput win of a multi-slot server); only players that collide on the same slot
## (more players than slots) serialize against each other. With SERVER_SLOTS=1 all players share slot 0 —
## the old single-slot serialization (§17). Keyed by slot id; absent = free.
var _llm_slot_busy: Dictionary = {}  # slot_id -> bool

## Fixed KV slot for a player's stage (stage 0 = Stage-1, 1 = Stage-2). With SLOTS_PER_PLAYER=1 both
## stages map to the same slot; with 2 they differ. Stable across eliminations (player_id never changes).
func _player_slot(pid: int, stage: int) -> int:
	var spp := maxi(1, LlmConfig.SLOTS_PER_PLAYER)
	return (pid * spp + mini(stage, spp - 1)) % maxi(1, LlmConfig.SERVER_SLOTS)

## Home slot that gates a player's whole-turn inference (its Stage-1 slot). Stable across eliminations.
func _llm_slot_for(pid: int) -> int:
	return _player_slot(pid, 0)

## Acquire a slot's inference gate. Returns false if the game ended while waiting (caller aborts).
func _llm_infer_acquire(slot: int) -> bool:
	while _llm_slot_busy.get(slot, false):
		if _stop_waiting():
			return false
		await get_tree().process_frame
		if _stop_waiting():
			return false
	if _stop_waiting():
		return false
	_llm_slot_busy[slot] = true
	return true

func _llm_infer_release(slot: int) -> void:
	_llm_slot_busy[slot] = false

## Cancel any in-flight LLM request without freeing the controllers (used before quitting, so the app
## does not hang joining the threaded HTTPRequest workers mid-inference).
func _cancel_all_llm_inference() -> void:
	for c in _llm_controllers.values():
		if is_instance_valid(c):
			c.cancel_inflight()


## Tear down all per-player LLM state (new game / abort). Controllers are child nodes that otherwise
## persist across games in a session — reusing them silently keeps the prior game's personas (bit run 2
## on 2026-07-05) and leaks HTTPRequest nodes. Cancel first so freeing does not block on the request
## thread, then free and clear the prefetch/gate state.
func _reset_llm_state() -> void:
	for c in _llm_controllers.values():
		if is_instance_valid(c):
			c.cancel_inflight()
			c.queue_free()
	_llm_controllers.clear()
	_llm_prefetch.clear()
	_llm_slot_busy.clear()


func _get_llm_controller(pid: int, persona: String) -> LlmAiController:
	var want := persona if not persona.is_empty() else LlmConfig.DEFAULT_PERSONA
	if not _llm_controllers.has(pid):
		var c := LlmAiController.new()
		c.persona_key = want
		c.slot_stage1 = _player_slot(pid, 0) if LlmConfig.SERVER_SLOTS > 1 else -1
		c.slot_stage2 = _player_slot(pid, 1) if LlmConfig.SERVER_SLOTS > 1 else -1
		c.victory_condition = game_victory_condition  # TODO-93: tell the LLM the real objective
		c.allied_victory = game_allied_victory
		c.ruleset = game_ruleset  # FUT-45 P2: prompt describes only active modules
		c.game_seed = _game_seed   # ToDo #173: reproducible sampling
		add_child(c)
		_llm_controllers[pid] = c
	else:
		_llm_controllers[pid].persona_key = want  # honour a persona change (belt-and-suspenders vs stale reuse)
		_llm_controllers[pid].victory_condition = game_victory_condition
		_llm_controllers[pid].allied_victory = game_allied_victory
		# ⚠ ToDo #173 — on the REUSE path as well. A controller that outlives a game would otherwise keep
		# sampling from the previous game's seed, and it is the simulator (many games, one process) that
		# reuses hardest — i.e. the measurement path, which is the AL-79/#155 shape exactly.
		_llm_controllers[pid].game_seed = _game_seed
	return _llm_controllers[pid]


## Start (once per round, at the round's first transition) every AI player's decision on the START-OF-ROUND
## state, so they resolve SIMULTANEOUSLY (FUT-46 S4) — none sees another player's this-round orders. LLM
## players infer asynchronously (overlaps the human turn); heuristic players compute synchronously here and
## are marked done immediately. `_llm_prefetch` holds both. Applied later in _execute_ai_turn.
func _prefetch_llm_round() -> void:
	# FUT-46 H3: snapshot the frozen start-of-round ONCE per round (hotseat only), before the first human
	# acts — restored after each human's turn so no human sees another's this-round moves.
	if _is_hotseat() and _hotseat_snapshot_turn != current_turn:
		_hotseat_snapshot = GameStateSerializer.serialize(self)
		_hotseat_snapshot_turn = current_turn
	for p in players:
		if not p.is_ai or _is_player_eliminated(p.id):
			continue
		if _llm_prefetch.get(p.id, {}).get("turn", -1) == current_turn:
			continue  # already prefetched for this turn
		if p.ai_tactic == Player.AiTactic.LLM:
			_llm_prefetch[p.id] = {"turn": current_turn, "done": false, "result": {}}
			_run_llm_prefetch(p.id, current_turn)  # fire-and-forget coroutine
		else:
			# FUT-46 S4: heuristic decides on the start-of-round state too (computed now, before the human's
			# orders apply). Synchronous + fast; the shared gather helper keeps SP/MP/sim identical.
			_llm_prefetch[p.id] = {"turn": current_turn, "done": true,
				"result": GameSession.compute_ai_decisions(self, p.id, p.ai_tactic, p.ai_state,
					pending_combat_reports.get(p.id, []), current_turn, alliance_negotiations)}


func _run_llm_prefetch(pid: int, turn: int) -> void:
	# Yield one frame first so the caller (_prefetch_llm_round, fired at a turn transition) returns
	# immediately and the UI repaints BEFORE the synchronous, potentially heavy prompt build below runs —
	# otherwise the state-build blocks the very frame the human's turn is trying to draw (stale-screen freeze).
	await get_tree().process_frame
	if not game_started or game_ended or _llm_prefetch.get(pid, {}).get("turn", -1) != turn:
		return  # game ended or a newer round superseded this prefetch during the yield
	var player = players[pid]
	var llm := _get_llm_controller(pid, player.llm_persona)
	# Hold this player's slot gate across its fog refresh + prompt build + Stage-1 + Stage-2 so Stage-2
	# reuses the just-built Stage-1 KV cache instead of re-prefilling. Players on other slots run in parallel.
	var slot := _llm_slot_for(pid)
	if not await _llm_infer_acquire(slot):
		return
	# FoW memory for THIS player must be populated before building its state — at round start the
	# per-turn fog update for the current player hasn't run for the (not-yet-acting) LLM player, so
	# without this its known_systems would be empty ("no reachable targets" bug).
	update_system_memory_for_player(pid)
	# _build_state snapshots synchronously before the HTTP await, so passing live arrays is safe.
	var result: Dictionary = await llm.execute_turn_async(
		pid, player.ai_tactic, systems, fleets_in_transit, system_memory,
		shield_lines, shield_activations, stations, player.ai_state,
		pending_combat_reports.get(pid, []), turn, alliances, alliance_negotiations,
		players, _contested_system_ids, _next_contested_rotation_turn, _chat_messages,
		_relations_to_array())  # FUT-47
	_llm_infer_release(slot)
	if _llm_prefetch.get(pid, {}).get("turn", -1) == turn:  # still relevant
		_llm_prefetch[pid] = {"turn": turn, "done": true, "result": result}


func _execute_ai_turn() -> void:
	if current_player >= players.size():
		return
	var player = players[current_player]

	# Update fog of war for AI decisions (already done for display in spectator mode)
	if not _is_all_ai():
		_update_fog_of_war()

	# Get AI decisions. FUT-37: an LLM player resolves its turn asynchronously via a local model;
	# every other tactic uses the synchronous heuristic. The LLM path falls back to the heuristic
	# internally on any failure, so the turn is always resolved.
	var decisions: Dictionary
	if player.ai_tactic == Player.AiTactic.LLM:
		var pf: Dictionary = _llm_prefetch.get(current_player, {})
		if pf.get("turn", -1) == current_turn:
			# Prefetched at round start — wait for it to finish (usually already done). Use .get()
			# throughout: a re-entrant advance could erase the entry mid-await (don't index a missing key).
			while not _llm_prefetch.get(current_player, {}).get("done", false):
				await get_tree().process_frame
				if _stop_waiting() or not _llm_prefetch.has(current_player):
					return
			decisions = _llm_prefetch.get(current_player, {}).get("result", {})
		else:
			# Not prefetched (edge case) — run it now, through this player's slot gate.
			var llm := _get_llm_controller(current_player, player.llm_persona)
			var slot := _llm_slot_for(current_player)
			if await _llm_infer_acquire(slot):
				decisions = await llm.execute_turn_async(
					current_player, player.ai_tactic, systems, fleets_in_transit, system_memory,
					shield_lines, shield_activations, stations, player.ai_state,
					pending_combat_reports.get(current_player, []), current_turn,
					alliances, alliance_negotiations, players,
					_contested_system_ids, _next_contested_rotation_turn, _chat_messages,
					_relations_to_array())  # FUT-47
				_llm_infer_release(slot)
		# Keep the entry (turn == current_turn) so a later _show_player_transition() this round does
		# NOT re-fire a duplicate inference on this player's HTTPRequest. It refreshes next round when
		# current_turn changes (the guard in _prefetch_llm_round then starts a fresh request).
		if _llm_prefetch.has(current_player):
			_llm_prefetch[current_player]["consumed"] = true
	else:
		# FUT-46 S4: heuristic decision was gathered on the start-of-round state by _prefetch_llm_round.
		var hpf: Dictionary = _llm_prefetch.get(current_player, {})
		if hpf.get("turn", -1) == current_turn:
			decisions = hpf.get("result", {})
			_llm_prefetch[current_player]["consumed"] = true
		else:
			# Fallback (not prefetched — e.g. a player that became AI mid-round): compute now.
			decisions = GameSession.compute_ai_decisions(self, current_player, player.ai_tactic,
				player.ai_state, pending_combat_reports.get(current_player, []), current_turn,
				alliance_negotiations)
	player.ai_state = decisions.get("ai_state", {})

	# Apply production changes
	for change in decisions["production_changes"]:
		var sys = systems[change["system_id"]]
		if sys.owner_id != current_player:
			continue
		if change.has("shield_partner"):
			# AI wants to activate a shield line (system↔system)
			var partner = systems[change["shield_partner"]]
			_try_activate_shield(sys, partner, true)
		elif change.has("shield_partner_station"):
			# L1: AI wants to activate a shield line (system↔station)
			var stn_idx = _find_station_by_id(change["shield_partner_station"])
			if stn_idx >= 0:
				_try_activate_shield_mixed_system_to_station(sys, stn_idx)
		elif change.has("mode"):
			sys.set_production_mode(change["mode"])
			_game_logger.log_production_change(current_turn, current_player, true,
				sys.system_id, change["mode"])

	# Apply station actions
	for action in decisions.get("station_actions", []):
		if action["type"] == "build_station":
			var pos = action["position"]
			if _count_player_stations(current_player) < ShipTypes.MAX_STATIONS_PER_PLAYER:
				if _is_valid_station_placement(pos):
					_place_station_for_player(pos, current_player)
		elif action["type"] == "build_battery":
			var idx = _find_station_by_id(action["station_id"])
			if idx >= 0:
				var station = stations[idx]
				if station["owner_id"] == current_player and station["operative"]:
					if station["battery_count"] < ShipTypes.STATION_MAX_BATTERIES and not station["building_battery"]:
						station["building_battery"] = true
						station["battery_build_progress"] = 0
						station["battery_material"] = 0
						# L3/SS-35: consume existing garrison as initial build material
						var fae = _ships_to_fae(station["fighter_count"], station["bomber_count"])
						station["battery_material"] += fae
						station["fighter_count"] = 0
						station["bomber_count"] = 0

	# Apply fleet orders
	for order in decisions["fleet_orders"]:
		var source = systems[order["source_id"]]
		if source.owner_id != current_player:
			continue

		var fighters = min(order["fighters"], source.fighter_count)
		var bombers = min(order["bombers"], source.bomber_count)

		if fighters <= 0 and bombers <= 0:
			continue

		var target_id = order["target_id"]
		var target_pos = _get_entity_world_pos(target_id)
		var distance = source.position.distance_to(target_pos)
		var fleet = Fleet.new(
			current_player,
			fighters,
			source.system_id,
			target_id,
			current_turn,
			distance,
			bombers
		)
		if order.get("raid", false):  # FUT-42: AI raid (Bomber tactic)
			fleet.is_raid = true

		source.remove_fighters(fighters)
		source.remove_bombers(bombers)
		fleets_in_transit.append(fleet)

		# FUT-32: log AI fleet dispatch
		var _ai_tgt_owner := -1
		var _ai_tgt_fighters := 0
		for _ai_sys in systems:
			if _ai_sys.system_id == target_id:
				_ai_tgt_owner = _ai_sys.owner_id
				_ai_tgt_fighters = _ai_sys.fighter_count
				break
		_game_logger.log_fleet_sent(current_turn, current_player, true,
			source.system_id, target_id, fighters, bombers, _ai_tgt_owner, _ai_tgt_fighters,
			order.get("subtype", ""), Fleet.calculate_travel_time(distance, fighters, bombers))

	# Apply patrol orders (I1)
	for patrol in decisions.get("patrol_orders", []):
		var src: StarSystem = systems[patrol["source_id"]]
		if src.owner_id != current_player:
			continue
		var pf: int = min(patrol["fighters"], src.fighter_count)
		var pb: int = min(patrol.get("bombers", 0), src.bomber_count)
		if pf + pb <= 0:
			continue
		var wp: Vector2 = patrol["waypoint"]
		var dist: float = src.position.distance_to(wp)
		var fleet := Fleet.new(current_player, pf, src.system_id, -1, current_turn, dist, pb)
		fleet.is_patrol = true
		fleet.waypoint = wp
		fleet.outbound = true
		fleet.cyclic = patrol.get("cyclic", true)
		src.remove_fighters(pf)
		src.remove_bombers(pb)
		fleets_in_transit.append(fleet)
		_game_logger.log_fleet_sent(current_turn, current_player, true,
			src.system_id, -1, pf, pb, -1, 0, "patrol",
			Fleet.calculate_travel_time(dist, pf, pb))

	# Apply intercept orders (J1)
	for intercept in decisions.get("intercept_orders", []):
		var src: StarSystem = systems[intercept["source_id"]]
		if src.owner_id != current_player:
			continue
		var fi: int = min(intercept["fighters"], src.fighter_count)
		if fi <= 0:
			continue
		var ipt: Vector2 = intercept["intercept_point"]
		var dist: float = src.position.distance_to(ipt)
		var fleet := Fleet.new(current_player, fi, src.system_id, -1, current_turn, dist, 0)
		fleet.is_intercept = true
		fleet.intercept_point = ipt
		src.remove_fighters(fi)
		fleets_in_transit.append(fleet)
		_game_logger.log_fleet_sent(current_turn, current_player, true,
			src.system_id, -1, fi, 0, -1, 0, "intercept",
			Fleet.calculate_travel_time(dist, fi, 0))

	# AL-59–AL-68: Apply diplomacy actions (Phase B/C populates these; FUT-37 also the LLM in Stage 1)
	_apply_diplomacy_actions(current_player, decisions.get("diplomacy_actions", []))

	# FUT-37 Phase 2: post the LLM's chat message (if any)
	var _cm: Dictionary = decisions.get("chat_message", {})
	if not _cm.is_empty():
		_post_llm_chat(current_player, str(_cm.get("text", "")), int(_cm.get("recipient_id", -1)))

	# Advance to next player
	_advance_to_next_player()


## FUT-37/AL-59–68: apply a list of diplomacy actions AS player_id. The hotseat alliance methods act
## as current_player; the SP turn loop already has it set, but the headless LLM sim applies per-player,
## so set it here (save/restore). Invalid ids are ignored inside the hotseat methods.
## FUT-49 §8 Stufe 3c — the dominance ratio the revolt check acts on, for ONE player.
##
## Extracted so the rule has a single home: the check and its test call the same function. A test that
## re-implements the formula only confirms the assumption it was written with (feedback_test_real_producer).
##
## ⚠ The MAXIMUM of the individual and the bloc term, not the bloc term alone. Measuring only the bloc
## against `avg * size` lets a small partner DILUTE a giant's excess — the first attempt did exactly that
## and dropped a giant from 2.50 to 1.63, deepening the very loophole it was meant to close (caught by
## tools/bloc_rules_test.gd). The maximum guarantees allying can never RELIEVE revolt pressure, while the
## bloc term adds pressure to a member riding along in an over-mighty bloc. For an unallied player both
## terms are equal, so this reduces exactly to the pre-FUT-49 formula.
func _revolt_pressure(player_id: int, power_scores: Dictionary, avg_power: float) -> float:
	var power: float = float(power_scores.get(player_id, 0.0))
	if avg_power <= 0.0:
		return 0.0
	var bloc: Array = _bloc_members(player_id)
	var bloc_power: float = 0.0
	for m in bloc:
		bloc_power += float(power_scores.get(m, 0.0))
	# ToDo #169 — the share of ALL power at which this bloc counts as over-mighty: 1.3x its own parity,
	# capped at REBELLION_BLOC_CAP_SHARE. See ShipTypes for why the cap exists, why it is absolute rather
	# than tied to the victory share, and how 0.50 was chosen off the measured curve.
	# `WRS_ABLATE=bloc_revolt_uncapped` restores V-08 exactly, for reproducing the older runs.
	var danger_share: float = ShipTypes.REBELLION_DOMINANCE_FACTOR \
		* float(bloc.size()) / float(maxi(player_count, 1))
	# ⚠ `bloc.size() > 1` — the cap is about BLOCS and must not touch the individual rule. Without it a
	# TWO-player game would move the lone player's line, because 1.3 x 1/2 exceeds the cap. The control
	# that was supposed to catch this ran with four players, where the cap cannot bite on a single player
	# at all; the case only exists at exactly two.
	if bloc.size() > 1 and not AiController._ablated("bloc_revolt_uncapped"):
		var cap: float = ShipTypes.REBELLION_BLOC_CAP_SHARE
		# ⚠ MEASUREMENT ONLY — `WRS_BLOC_CAP` moves the cap so a sweep needs one binary instead of one
		# build per value (docs/sim-runs/bloc-revolt-169). Unset it is the constant above.
		var env_cap: String = OS.get_environment("WRS_BLOC_CAP")
		if env_cap != "" and env_cap.is_valid_float():
			cap = float(env_cap)
		danger_share = minf(danger_share, cap)
	# Turned back into the denominator the ratio below divides by: the bloc crosses
	# REBELLION_DOMINANCE_FACTOR exactly when it holds `danger_share` of all power.
	var bloc_avg: float = danger_share * avg_power * float(maxi(player_count, 1)) \
		/ ShipTypes.REBELLION_DOMINANCE_FACTOR
	var bloc_ratio: float = ShipTypes.REBELLION_DOMINANCE_FACTOR
	if bloc_avg > 0.0 and bloc_power > 0.0:
		bloc_ratio = ((bloc_power / bloc_avg) - ShipTypes.REBELLION_DOMINANCE_FACTOR) \
			* (power / bloc_power) * float(bloc.size()) + ShipTypes.REBELLION_DOMINANCE_FACTOR
	return maxf(power / avg_power, bloc_ratio)


## FUT-49 §8 Stufe 3b — may this bloc win TOGETHER? Combined production over the threshold, full stop.
##
## ⚠ There is deliberately NO per-member floor. An earlier version required every member to clear its own
## fair share so a giant could not carry a passenger over the line. That was backwards for this design: the
## passenger case is the INTERESTING one. A member who contributed almost nothing collects the same point
## as the one who did the work, and precisely that makes sharing galling and going alone attractive — the
## incentive lives in the unfairness, and a floor legislates it away.
##
## Nor is it unfair in a way that needs fixing: both sides agreed to the pact. A player holding 3 % who
## talks a 58 % giant into a joint win has negotiated well and would otherwise have scored nothing.
##
## Practical argument on top: a shared win occurs in only 1 of 4 games as it is (measured, see
## docs/sim-runs/scoring-complete-lm96). Every extra condition makes the very outcome the scoring is meant
## to price rarer still, and pricing an outcome that barely happens does nothing.
## ⚠ `bloc_age` and `total_since` are PARAMETERS, not reads of the game state. Making them reads was the
## first version of #132 and it broke every unit test of this function at once — which was the right
## complaint: the rule is worth testing on a table of numbers, and a function that reaches into `self`
## for half its inputs cannot be. `current_turn` is the only exception, and only because it is the clock.
func _bloc_may_win(members: Array, prod_by_pid: Dictionary, total_prod: float, threshold: float,
		active_players: int, bloc_age: int = 1 << 30, total_since: int = -1,
		is_clique: bool = true) -> bool:
	if members.size() < 2 or total_prod <= 0.0:
		return false
	var combined := 0.0
	for pid in members:
		combined += float(prod_by_pid.get(pid, 0.0))
	if combined / total_prod < threshold:
		return false
	# ToDo #132 — the bloc has to have STOOD. Measured on its youngest active pact, so admitting a member
	# restarts the clock; otherwise a long pair could absorb a third and cash in the same turn (which is
	# exactly what the one 0-turn shared win in the archive was).
	if bloc_age < ShipTypes.SHARED_WIN_MIN_HOLD_TURNS:
		return false
	# ToDo #132 — and every pair inside the bloc must still hold. Connectivity is not enough: in a bloc of
	# three, one terminating pact leaves the other two joining the same members, so membership does not
	# change and the win would pay on a bloc that is no longer a clique. A PARAMETER for the same reason as
	# bloc_age — this function stays testable on a table of numbers.
	if not is_clique:
		return false
	# ToDo #132 — and a bloc that holds EVERY survivor must survive one more decision round first. Nobody
	# chose this moment; it arrived because somebody else was eliminated. The round is where each member
	# makes the keep-or-break call they make every turn anyway (#117) — now with the pressure line that
	# names the situation — and a single `terminate` drops that pact out of intact_bloc_members and vetoes
	# the win. Doing nothing keeps the pact, which is the presumption the prompt and the dialog both state.
	if members.size() >= active_players and total_since >= 0:
		if current_turn - total_since < ShipTypes.TOTAL_BLOC_CONFIRM_TURNS:
			return false
	return true


## Ids of every player still in the game. The bloc cap (AL-01b) is relative to this, not to `player_count`:
## a bloc of three among four is legal, and becomes a total bloc the moment the fourth is eliminated.
func _active_player_ids() -> Array:
	var out: Array = []
	for pid in range(player_count):
		if not _is_player_eliminated(pid):
			out.append(pid)
	return out


## Thin wrapper over the shared rule so victory (V-07), revolts (V-08) and the join rule (3a) can never
## drift apart — the same closure decides all three. See scripts/alliance_rules.gd for why it is shared.
func _bloc_members(player_id: int) -> Array:
	return AllianceRules.bloc_members(player_id, alliances)


## The other side of an alliance id, or -1 if the id is unknown / the player is not in it.
func _alliance_partner_of(alliance_id: String, player_id: int) -> int:
	for al in alliances:
		if str(al.get("id", "")) != alliance_id:
			continue
		var pa: int = int(al.get("player_a", -1))
		var pb: int = int(al.get("player_b", -1))
		if pa == player_id:
			return pb
		if pb == player_id:
			return pa
	return -1


func _apply_diplomacy_actions(player_id: int, actions: Array) -> void:
	if actions.is_empty() or not game_ruleset.diplomacy:  # FUT-45 P3: diplomacy module gate
		return
	var _saved_cp: int = current_player
	current_player = player_id
	for _dip_action in actions:
		var _dip_type: String = _dip_action.get("type", "")
		if _dip_type == "negotiate":
			var partner: int = int(_dip_action.get("partner_id", -1))
			# FUT-37 Phase 1.5: ship terms (offer = ships we give, demand = ships we ask of the partner).
			# FUT-49 Stufe 4 (AL-95) — the two CONTRACT numbers come from the action now. They were
			# hard-coded `5` and `unlimited` here, for both AI branches: a term that one side never varies
			# is not a negotiable term at all, which is exactly why §3.1 called `notice_rounds` built but
			# unused. A missing field still means the default, so nothing that omits them changes.
			_hotseat_alliance_negotiate(partner, AllianceRules.make_terms(
				int(_dip_action.get("notice_rounds", ShipTypes.ALLIANCE_NOTICE_MID)),
				int(_dip_action.get("term_rounds", ShipTypes.ALLIANCE_TERM_DEFAULT)),
				int(_dip_action.get("offer_f", 0)), int(_dip_action.get("offer_b", 0)),
				int(_dip_action.get("demand_f", 0)), int(_dip_action.get("demand_b", 0)),
				# FUT-49 Stufe 5 — wir sind A: `grant` ist telemetry_a, `demand` ist telemetry_b.
				int(_dip_action.get("telemetry_grant", ShipTypes.TELEMETRY_UNSET)),
				int(_dip_action.get("telemetry_demand", ShipTypes.TELEMETRY_UNSET))))
			# Auto-fill delivery logistics + approve our own offer so a ship deal can complete.
			var _nid: String = _find_negotiation_id(player_id, partner)
			if _nid != "":
				_auto_alliance_logistics(_nid, player_id)
				_hotseat_alliance_approve(_nid)
		elif _dip_type == "approve":
			var _aid: String = str(_dip_action.get("negotiation_id", ""))
			_auto_alliance_logistics(_aid, player_id)  # fulfil our side of the payment before approving
			_hotseat_alliance_approve(_aid)
		elif _dip_type == "cancel":
			_hotseat_alliance_cancel(str(_dip_action.get("negotiation_id", "")),
				str(_dip_action.get("reason", "")))
		elif _dip_type == "terminate":
			# ⚠ ToDo #167 — AL-63's cooldown is NOT written here any more, and its removal is deliberate.
			# #105 put it here because ai_controller's copy never ran for the LLM; AL-89 then found that
			# both copies recorded only the ONE partner named in the action while leaving is bloc-wide,
			# and moved the write into the cascade; #167 moved that to the moment the pact actually dies.
			# Three writers of one rule is how AL-63 came to have two holes — there is one now, in
			# `_hotseat_process_alliance_terminations`.
			# "" for the LLM branch: its prose reason is in the decision log, not a token from this rule set.
			_hotseat_alliance_terminate(str(_dip_action.get("alliance_id", "")),
				str(_dip_action.get("reason", "")))
		elif _dip_type == "affirm":
			# #95: no state change by design — logged so that "stood by the pact" is visible in
			# games.jsonl next to `terminate`, which is what makes the choice measurable at all.
			_game_logger.log_alliance_event(current_turn, "affirmed", player_id,
				_alliance_partner_of(str(_dip_action.get("alliance_id", "")), player_id),
				str(_dip_action.get("alliance_id", "")))
	current_player = _saved_cp


## FUT-37 Phase 2: post a chat message from an AI/LLM player (SP + sim). Stored like a locally-sent
## message (sealed for hotseat privacy); the human sees it when their turn unseals + they open chat.
## recipient_id -1 = global (matches the stored-data convention), >=0 = a specific player.
## FUT-37 chat dedup: normalise a message so repetition and id-swapped parroting collapse to the same
## string — lowercase, replace every id/number token (p0, S12, 5, 17…) with "#", strip punctuation.
func _chat_norm(t: String) -> String:
	var s := t.to_lower()
	var re := RegEx.new(); re.compile("[a-z]?[0-9]+")   # ids + numbers -> #
	s = re.sub(s, "#", true)
	var re2 := RegEx.new(); re2.compile("[^a-z#]+")      # collapse punctuation/space
	s = re2.sub(s, " ", true)
	return s.strip_edges()

## Longest run of CONSECUTIVE shared words between two normalized strings (word-level longest common
## substring). Catches near-duplicates that repeat a long identical PHRASE (e.g. an identical tribute-demand
## tail) while varying only the opening clause — which exact-match normalization misses and word-set overlap
## (Jaccard) scores too low on (differing openers drag it down).
func _chat_common_run(a: String, b: String) -> int:
	var wa := a.split(" ", false)
	var wb := b.split(" ", false)
	if wa.is_empty() or wb.is_empty():
		return 0
	var best := 0
	var prev := PackedInt32Array(); prev.resize(wb.size()); prev.fill(0)
	for i in range(wa.size()):
		var cur := PackedInt32Array(); cur.resize(wb.size()); cur.fill(0)
		for j in range(wb.size()):
			if wa[i] == wb[j]:
				cur[j] = (prev[j - 1] if j > 0 else 0) + 1
				best = maxi(best, cur[j])
		prev = cur
	return best

## True if this candidate is a near-duplicate of a recent message — either the SAME sender repeating
## itself to the SAME recipient, or the sender PARROTING a message it recently received. Two tests, both
## restricted to same-pair / parrot pairings: (1) exact normalized match (id/number-blind); (2) a shared
## identical PHRASE of ≥ CHAT_DUP_MIN_RUN words that is also ≥ half the shorter line (the "same demand,
## reworded opener" case the small authoring model produces). Content-blind: never judges quality, only
## refuses to deliver the same line twice. (§FUT-37 tuning.)
func _chat_is_duplicate(sender_id: int, recipient_id: int, text: String) -> bool:
	var norm := _chat_norm(text)
	if norm.length() < 4:
		return false
	var wcount := norm.split(" ", false).size()
	var cutoff := current_turn - 15
	for i in range(_chat_messages.size() - 1, -1, -1):
		var m: Dictionary = _chat_messages[i]
		if int(m.get("turn", 0)) < cutoff:
			break
		# repetition (same sender→recipient) OR parrot (sender echoes a line addressed to it)
		var same_pair: bool = int(m.get("sender_id", -1)) == sender_id and int(m.get("recipient_id", -2)) == recipient_id
		var parrot: bool = int(m.get("recipient_id", -2)) == sender_id
		if not (same_pair or parrot):
			continue
		var mnorm := _chat_norm(str(m.get("text", "")))
		if mnorm == norm:
			return true
		# Near-duplicate: a long identical phrase shared with this recent line.
		if wcount >= CHAT_DUP_MIN_RUN:
			var run := _chat_common_run(norm, mnorm)
			if run >= CHAT_DUP_MIN_RUN and run * 2 >= mini(wcount, mnorm.split(" ", false).size()):
				return true
	return false


## FUT-37 chat name/id translation. CANONICAL storage is ID form (pN / SN): the LLM reasons in ids and the
## dedup normalizes them, so nothing on the AI/storage side changes. Humans only ever SEE names (id→name at
## display) and TYPE names (name→id at send), so a human and an AI converse over the same message. Unknown
## ids/names are left verbatim (e.g. a system the viewer hasn't scouted keeps "S30").
## id→name: replace pN → player name, SN → star name (whole-token, case-insensitive). For human DISPLAY.
func _chat_ids_to_names(text: String) -> String:
	var re := RegEx.new()
	if re.compile("\\b([SsPp])([0-9]+)\\b") != OK:
		return text
	var out := ""
	var last := 0
	for m in re.search_all(text):
		out += text.substr(last, m.get_start() - last)
		var kind := m.get_string(1).to_lower()
		var id := int(m.get_string(2))
		var repl := m.get_string(0)  # default: leave as-is if id is unknown
		if kind == "s":
			var sys := _find_system_node(id)
			if sys != null and not str(sys.system_name).is_empty():
				repl = str(sys.system_name)
		elif id >= 0 and id < players.size() and not str(players[id].player_name).is_empty():
			repl = str(players[id].player_name)
		out += repl
		last = m.get_end()
	out += text.substr(last)
	return out

## name→id: replace known star / player NAMES with SN / pN (whole-word, case-insensitive, longest name first
## so multi-word names win). For text a human SENDS, so the AI (and storage) get canonical ids.
func _chat_names_to_ids(text: String) -> String:
	var pairs: Array = []  # [name, replacement], longest first
	for sys in systems_container.get_children():
		if sys is StarSystem and not str(sys.system_name).strip_edges().is_empty():
			pairs.append([str(sys.system_name), "S%d" % sys.system_id])
	for i in range(players.size()):
		var pn := str(players[i].player_name).strip_edges()
		if not pn.is_empty():
			pairs.append([pn, "p%d" % i])
	pairs.sort_custom(func(a, b): return a[0].length() > b[0].length())
	var out := text
	for pair in pairs:
		out = _replace_word_ci(out, pair[0], pair[1])
	return out

## Case-insensitive whole-word replace of `needle` with `repl` in `haystack` (regex-escaped needle).
func _replace_word_ci(haystack: String, needle: String, repl: String) -> String:
	if needle.strip_edges().is_empty():
		return haystack  # never build "\b\b" — it matches every position
	var esc := ""
	for ch in needle:
		esc += ("\\" + ch) if ch in "\\^$.|?*+()[]{}" else ch
	var re := RegEx.new()
	if re.compile("(?i)\\b" + esc + "\\b") != OK:
		return haystack
	return re.sub(haystack, repl, true)


func _post_llm_chat(player_id: int, text: String, recipient_id: int) -> void:
	text = text.strip_edges()
	if text.is_empty() or player_id < 0 or player_id >= players.size():
		return
	if text.length() > CHAT_MAX_LENGTH:
		text = text.substr(0, CHAT_MAX_LENGTH)
	if _chat_is_duplicate(player_id, recipient_id, text):
		return  # drop repetition / parroting rather than deliver the same line twice
	_chat_messages.append({
		"sender_id": player_id,
		"sender_name": players[player_id].player_name,
		"recipient_id": recipient_id,
		"text": text,
		"turn": current_turn,
		"ts": int(Time.get_unix_time_from_system()),
		"anonymous": false,
		"sealed": true,
	})


## FUT-37: negotiation id between two players (either order), or "" if none.
func _find_negotiation_id(a: int, b: int) -> String:
	for neg in alliance_negotiations:
		if (neg["player_a"] == a and neg["player_b"] == b) or (neg["player_a"] == b and neg["player_b"] == a):
			return str(neg["negotiation_id"])
	return ""


## FUT-37 Phase 1.5: auto-fill delivery logistics for player_id's side of a ship deal (the AI/LLM decides
## the deal terms; the engine handles the mechanical delivery). Single richest owned system as the source,
## the outgoing payment clamped to what it can spare; any owned system as the receive target.
func _auto_alliance_logistics(neg_id: String, player_id: int) -> void:
	for neg in alliance_negotiations:
		if str(neg["negotiation_id"]) != neg_id:
			continue
		var is_a: bool = neg["player_a"] == player_id
		var out_fk: String = "pay_a_fighters" if is_a else "pay_b_fighters"
		var out_bk: String = "pay_a_bombers"  if is_a else "pay_b_bombers"
		var in_fk: String  = "pay_b_fighters" if is_a else "pay_a_fighters"
		var in_bk: String  = "pay_b_bombers"  if is_a else "pay_a_bombers"
		var src_key: String = "pay_a_sources" if is_a else "pay_b_sources"
		var tgt_key: String = "pay_a_target"  if is_a else "pay_b_target"
		# Outgoing payment: our richest system, clamp to what it can spare.
		var out_f: int = int(neg["terms"].get(out_fk, 0))
		var out_b: int = int(neg["terms"].get(out_bk, 0))
		if out_f > 0 or out_b > 0:
			var best: StarSystem = null
			for sys in systems:
				if sys.owner_id == player_id and (best == null or sys.fighter_count > best.fighter_count):
					best = sys
			if best == null:
				neg["terms"][out_fk] = 0
				neg["terms"][out_bk] = 0
				neg[src_key] = []
			else:
				var pf: int = mini(out_f, best.fighter_count)
				var pb: int = mini(out_b, best.bomber_count)
				neg["terms"][out_fk] = pf
				neg["terms"][out_bk] = pb
				neg[src_key] = [{"system_id": best.system_id, "fighters": pf, "bombers": pb}] if (pf > 0 or pb > 0) else []
		# Incoming payment: any owned system receives it.
		var in_f: int = int(neg["terms"].get(in_fk, 0))
		var in_b: int = int(neg["terms"].get(in_bk, 0))
		if in_f > 0 or in_b > 0:
			for sys in systems:
				if sys.owner_id == player_id:
					neg[tgt_key] = sys.system_id
					break
		# Mirror _hotseat_alliance_set_logistics: changing our terms/logistics resets our approval.
		neg["approved_by"] = neg["approved_by"].filter(func(_pid): return _pid != player_id)
		break


## FUT-42: resolve each raid fleet against a system — one round, no occupation. Reduces garrison /
## batteries / production, spawns a normal return fleet for survivors, and emits a raid report.
func _resolve_raids_at_system(system: StarSystem, raid_fleets: Array) -> void:
	# Largest attack value first (consistent with assault wave ordering).
	raid_fleets.sort_custom(func(a, b):
		return Combat.calculate_attack_power(a.fighter_count, a.bomber_count, a.get_fighter_morale()) > \
			Combat.calculate_attack_power(b.fighter_count, b.bomber_count, b.get_fighter_morale()))
	for rf in raid_fleets:
		var owner_before: int = system.owner_id
		# #58: the garrison as it stood BEFORE this raid — the report used to show losses only, with
		# nothing to measure them against, and never named the incoming force at all.
		var def_f_before: int = system.fighter_count
		var def_b_before: int = system.bomber_count
		var raid_force := {"fighters": rf.fighter_count, "bombers": rf.bomber_count,
			"fighter_morale": rf.get_fighter_morale()}
		var eff_bat := _get_effective_battery_count(system)
		var rr := Combat.resolve_raid(system, raid_force, eff_bat)
		# Apply to the system — ownership never changes.
		system.fighter_count = max(0, system.fighter_count - rr["def_fighter_losses"])
		system.bomber_count = max(0, system.bomber_count - rr["def_bomber_losses"])
		if rr["battery_losses"] > 0:
			system.battery_count = max(0, system.battery_count - rr["battery_losses"])
		if rr["production_damage"] > 0:
			system.apply_production_damage(rr["production_damage"])
		system.update_visuals()
		# Spawn return fleet for survivors (normal fleet: raided system → original source).
		# Source may be a system OR a station (entity ID ≥ STATION_ID_OFFSET); resolve its position via
		# _get_entity_world_pos so raids launched from a station also return home (ZERO = source gone).
		var surv_f: int = rr["survivor_fighters"]
		var surv_b: int = rr["survivor_bombers"]
		var src_pos: Vector2 = _get_entity_world_pos(rf.source_system_id) if rf.source_system_id >= 0 else Vector2.ZERO
		var return_ok: bool = surv_f + surv_b > 0 and src_pos != Vector2.ZERO
		if return_ok:
			var dist: float = system.position.distance_to(src_pos)
			# FUT-38: a carrier accompanying a raid returns home with the surviving force.
			fleets_in_transit.append(Fleet.new(rf.owner_id, surv_f, system.system_id,
				rf.source_system_id, current_turn, dist, surv_b, rf.carrier_count))
		# FUT-42: log the raid (counts actual raids resolved — visible in the simulation)
		_game_logger.log_raid_attack(current_turn, rf.owner_id, system.system_id, owner_before,
			rr["def_fighter_losses"] + rr["def_bomber_losses"],
			(rf.fighter_count - surv_f) + (rf.bomber_count - surv_b),
			rr["battery_losses"], rr["production_damage"], surv_f + surv_b)

		# Raid combat report (name-based so it reads correctly for marauder and defender alike).
		var report := {
			"is_raid": true,
			"system_name": system.system_name,
			"system_id": system.system_id,
			"attacker_name": _get_owner_name(rf.owner_id),
			"defender_name": _get_owner_name(owner_before, system.is_rebel),
			# FUT-48 §4.4: both sides receive this report, so attributing losses needs ids, not names.
			"attacker_id": rf.owner_id,
			"defender_id": owner_before,
			"raid_def_f_losses": rr["def_fighter_losses"],
			"raid_def_b_losses": rr["def_bomber_losses"],
			"raid_att_f_losses": rf.fighter_count - surv_f,
			"raid_att_b_losses": rf.bomber_count - surv_b,
			"raid_batteries_destroyed": rr["battery_losses"],
			"raid_production_damage": rr["production_damage"],
			"raid_survivor_f": surv_f,
			"raid_survivor_b": surv_b,
			# #58: the two forces as they met, so the losses below have something to be measured
			# against — the standard report has always shown this, the raid report never did.
			"raid_att_f": rf.fighter_count,
			"raid_att_b": rf.bomber_count,
			"raid_att_morale": rf.get_fighter_morale(),
			"raid_att_carriers": rf.carrier_count,
			"raid_def_f": def_f_before,
			"raid_def_b": def_b_before,
			"raid_def_left_f": system.fighter_count,
			"raid_def_left_b": system.bomber_count,
			# Survivors with no home left to fly to are NOT returning — saying so would be a lie.
			"raid_return_ok": return_ok,
		}
		var recipients: Array = []
		if rf.owner_id >= 0:
			recipients.append(rf.owner_id)
		if owner_before >= 0 and owner_before != rf.owner_id:
			recipients.append(owner_before)
		for pid in recipients:
			if not pending_combat_reports.has(pid):
				pending_combat_reports[pid] = []
			pending_combat_reports[pid].append(report)


## #61: the shield owner's view of a crossing — the symmetric counterpart of
## _build_shield_loss_text(). Pure function for the same reason.
func _build_shield_crossing_text(report_data: Dictionary) -> String:
	var kf := int(report_data.get("killed_fighters", 0))
	var kb := int(report_data.get("killed_bombers", 0))
	var kc := int(report_data.get("killed_carriers", 0))
	var who: String = str(report_data.get("crosser_name", "?"))
	var out := _t("cr_shield_x_intro") % who + "\n\n"
	if kf + kb + kc <= 0:
		out += _t("cr_shield_x_none")
		return out
	out += _t("cr_shield_x_head") + "\n"
	out += _t("cr_shield_x_killed") % _format_fbc(kf, kb, kc) + "\n\n"
	out += _t("cr_outcome") + "\n"
	if report_data.get("crosser_destroyed", false):
		out += _t("cr_shield_x_wiped") % who
	else:
		out += _t("cr_shield_x_through") % _format_fb(
			int(report_data.get("survivor_fighters", 0)),
			int(report_data.get("survivor_bombers", 0)))
	return out


## #61: shield-attrition report body. Split out of _show_combat_report for the same reason as the
## raid text (#58) — the wording is checkable headlessly, while _show_combat_report needs the HUD.
func _build_shield_loss_text(report_data: Dictionary) -> String:
	var lost_f := int(report_data.get("lost_fighters", 0))
	var lost_b := int(report_data.get("lost_bombers", 0))
	var lost_c := int(report_data.get("lost_carriers", 0))
	var out := _t("cr_shield_line") % report_data.get("shield_owner_name", "?") + "\n\n"
	if lost_f + lost_b + lost_c <= 0:
		# Crossing a line and coming through untouched is worth knowing too — it tells you the line
		# is weak, which is actionable in a way that silence never was.
		out += _t("cr_shield_unscathed") % report_data.get("system_name", "?")
		return out
	out += _t("cr_losses") + "\n"
	out += _t("cr_shield_lost") % _format_fbc(lost_f, lost_b, lost_c) + "\n\n"
	out += _t("cr_outcome") + "\n"
	if report_data.get("fleet_destroyed", false):
		out += _t("cr_shield_destroyed")
	else:
		out += _t("cr_shield_through") % [_format_fb(
			int(report_data.get("survivor_fighters", 0)),
			int(report_data.get("survivor_bombers", 0))),
			report_data.get("system_name", "?")]
	return out


## #58: raid report body, split out of _show_combat_report so it can be exercised headlessly —
## the report is pure text assembly, but it used to sit inside a function that needs the whole HUD.
## The outcome line of a standard battle report. Pure function, same reason as the rebellion one
## below: this is where wording rots unnoticed.
##
## RB-22: mutual annihilation reaches this line as a winner with NOTHING left, which the generic
## "%s wins with %s" rendered as "X wins with -". It is a draw, and since RB-22 the defender keeps
## the emptied star, so the line says both — that nobody was left standing, and who still holds the
## place. A neutral defender gets its own wording: there is no one to "keep" it.
##
## The check is deliberately "both sides brought ships and nothing is left", not "the winner has
## nothing": an attacker wiped out by batteries over an EMPTY neutral star also ends with nothing on
## the board, and that is not a mutual annihilation — the defender never had a ship to lose.
func _build_battle_outcome_text(report_data: Dictionary) -> String:
	var left := int(report_data.get("remaining_fighters", 0)) + int(report_data.get("remaining_bombers", 0))
	var had_attackers := int(report_data.get("attacker_fighters", 0)) + int(report_data.get("attacker_bombers", 0)) > 0
	var had_defenders := int(report_data.get("defender_fighters", 0)) + int(report_data.get("defender_bombers", 0)) > 0
	if left <= 0 and had_attackers and had_defenders:
		if int(report_data.get("winner_id", -2)) < 0:
			return _t("cr_battle_draw_neutral")
		return _t("cr_battle_draw_holds") % report_data["winner_name"]
	return _t("cr_wins") % [
		report_data["winner_name"],
		_format_fb(report_data["remaining_fighters"], report_data["remaining_bombers"])
	]


## The outcome line of a rebellion report. Pure function over the report, so the wording is checkable
## headlessly — the #58 pattern (`_build_raid_report_text`): assembly that needs the whole HUD is a
## place where wording quietly rots.
##
## RB-21/RB-22: three outcomes, not two. A DRAW (both sides wiped out) used to fall into the rebel
## branch and announce a takeover by a force that no longer exists — "the rebels take control with -".
## Since RB-22 the star stays with its owner in that case, so the line says what actually happened:
## the revolt was put down, and it cost the whole garrison.
func _build_rebellion_outcome_text(report_data: Dictionary) -> String:
	if report_data.get("rebellion_draw", false):
		return _t("cr_rebellion_draw")
	if report_data["winner_name"] == "Rebels":
		return _t("cr_rebels_seize") % _format_fb(report_data["remaining_fighters"], 0)
	return _t("cr_holds") % [
		report_data["winner_name"],
		_format_fb(report_data["remaining_fighters"], report_data["remaining_bombers"])
	]


func _build_raid_report_text(report_data: Dictionary) -> String:
	var report_text := _t("cr_raid_intro") % [report_data["attacker_name"],
		report_data["system_name"], report_data["defender_name"]] + "\n\n"

	report_text += _t("cr_defender") + "\n"
	report_text += "%s  •  %s\n\n" % [report_data["defender_name"],
		_format_fb(int(report_data.get("raid_def_f", 0)), int(report_data.get("raid_def_b", 0)))]

	report_text += _t("cr_raid_force") + "\n"
	var raid_morale: float = float(report_data.get("raid_att_morale", 1.0))
	var raid_f: int = int(report_data.get("raid_att_f", 0))
	var raid_b: int = int(report_data.get("raid_att_b", 0))
	if raid_morale < 1.0 and raid_f > 0:
		var rparts: Array[String] = [_t("cr_morale_fighter") % [raid_f, int(raid_morale * 100)]]
		if raid_b > 0:
			rparts.append("%d B" % raid_b)
		report_text += "%s  •  %s\n\n" % [report_data["attacker_name"], " / ".join(rparts)]
	else:
		report_text += "%s  •  %s\n\n" % [report_data["attacker_name"], _format_fb(raid_f, raid_b)]

	report_text += _t("cr_losses") + "\n"
	report_text += _t("cr_raid_att_line") % _format_fb(
		int(report_data["raid_att_f_losses"]), int(report_data["raid_att_b_losses"])) + "\n"
	report_text += _t("cr_defender_line") % _format_fb(
		int(report_data["raid_def_f_losses"]), int(report_data["raid_def_b_losses"])) + "\n"
	if int(report_data["raid_batteries_destroyed"]) > 0:
		report_text += _t("cr_battery_n_destroyed") % int(report_data["raid_batteries_destroyed"]) + "\n"
	if int(report_data["raid_production_damage"]) > 0:
		report_text += _t("cr_prod_reduced") % int(report_data["raid_production_damage"]) + "\n"
	report_text += "\n"

	report_text += _t("cr_outcome") + "\n"
	var surv_f := int(report_data["raid_survivor_f"])
	var surv_b := int(report_data["raid_survivor_b"])
	var surv := _format_fb(surv_f, surv_b)
	if surv_f + surv_b <= 0:
		report_text += _t("cr_raid_wiped") + "\n"
	elif not report_data.get("raid_return_ok", true):
		# Survivors with no home base left to fly back to — the old text promised a return anyway.
		report_text += _t("cr_raid_stranded") % surv + "\n"
	else:
		report_text += _t("cr_raid_returning") % surv + "\n"
	report_text += _t("cr_raid_garrison_left") % _format_fb(
		int(report_data.get("raid_def_left_f", 0)), int(report_data.get("raid_def_left_b", 0)))
	if int(report_data.get("raid_att_carriers", 0)) > 0:
		report_text += "\n" + _t("cr_raid_carrier") % int(report_data["raid_att_carriers"])
	return report_text


func _show_combat_report() -> void:
	if not pending_combat_reports.has(current_player):
		return
	var player_reports = pending_combat_reports[current_player]
	if current_report_index >= player_reports.size():
		return

	var report_data = player_reports[current_report_index]

	# Report-suspense: reveal THIS report's star to its real (final) state now the player has reached it.
	_reveal_report_star(int(report_data.get("system_id", -1)))

	# Set title to system name with decorative lines
	combat_report_title.text = "=== %s ===" % report_data["system_name"]

	# Build structured report text
	var report_text = ""

	if report_data.get("is_raid", false):
		# FUT-42 raid report, rebuilt for #58. It used to be the odd one out in every respect: hard-coded
		# English next to a localized Close button, raw "%d F, %d B" where every other report omits a zero
		# via _format_fb(), no mention of either force that actually met, and its own copy of the panel
		# anchoring that forgot to highlight the star (and to clear the previous report's highlight).
		# It now reads like a standard combat report and falls through to the shared tail below.
		combat_report_title.text = _t("cr_raid_title") % report_data["system_name"]
		report_text = _build_raid_report_text(report_data)

	elif report_data.get("is_contested_notice", false):
		# FUT-35: advance notice of upcoming contested rotation
		combat_report_title.text = _t("cr_cont_rot_title")
		report_text = _t("cr_cont_rot_body") % report_data["turns_until"] + "\n\n"
		report_text += _t("cr_cont_rot_loses") % report_data["system_name"] + "\n"
		if report_data.get("new_system_name", "") != "":
			report_text += _t("cr_cont_rot_gains") % report_data["new_system_name"]
		report_label.text = report_text
		if combat_report_system:
			combat_report_system.set_selected(false)
			combat_report_system = null
		combat_report_position = Vector2.ZERO
		_position_combat_report_panel()
		combat_report_screen.visible = true
		end_turn_button.disabled = true
		return

	elif report_data.get("is_contested_rotated", false):
		# FUT-35: rotation completed
		combat_report_title.text = _t("cr_cont_done_title")
		report_text = _t("cr_cont_done_body") + "\n"
		for sid in report_data["system_ids"]:
			var s := _find_system_node(sid)
			report_text += "• %s\n" % (s.system_name if s else "?")
		report_label.text = report_text
		if combat_report_system:
			combat_report_system.set_selected(false)
			combat_report_system = null
		combat_report_position = Vector2.ZERO
		_position_combat_report_panel()
		combat_report_screen.visible = true
		end_turn_button.disabled = true
		return

	elif report_data.get("is_contested_bounty", false):
		# FUT-35: rotation bounty awarded
		combat_report_title.text = _t("cr_cont_bounty_title") % report_data["system_name"]
		report_text = _t("cr_cont_bounty_head") + "\n\n"
		report_text += _t("cr_cont_bounty_held") % [
			report_data["winner_name"], report_data["system_name"]] + "\n\n"
		report_text += _t("cr_cont_bounty_reward") + "\n"
		if report_data.get("fighters", 0) > 0:
			report_text += _t("cr_cont_bounty_f") % report_data["fighters"] + "\n"
		if report_data.get("bombers", 0) > 0:
			report_text += _t("cr_cont_bounty_b") % report_data["bombers"] + "\n"
		if report_data.get("batteries", 0) > 0:
			report_text += _t("cr_cont_bounty_bat") % report_data["batteries"] + "\n"
		if report_data.get("double_prod_turns", 0) > 0:
			report_text += _t("cr_cont_bounty_prod") % report_data["double_prod_turns"] + "\n"
		report_label.text = report_text
		var _bounty_sys := _find_system_node(report_data.get("system_id", -1))
		if _bounty_sys:
			combat_report_system = _bounty_sys
			combat_report_position = _bounty_sys.global_position  # screen space for the HUD panel (FUT-23)
		else:
			if combat_report_system:
				combat_report_system.set_selected(false)
				combat_report_system = null
			combat_report_position = Vector2.ZERO
		_position_combat_report_panel()
		combat_report_screen.visible = true
		end_turn_button.disabled = true
		return

	elif report_data.get("is_marauder_news", false):
		# FUT-34: lightweight global raid notification — no combat detail
		report_text = _t("marauder_news_title") + "\n\n"
		report_text += _t("marauder_news_body") % [
			report_data["fighters"],
			report_data["system_name"],
			report_data["target_owner_name"],
		]
		report_label.text = report_text
		# Clear any previously selected system; do not highlight target (fleet not arrived yet)
		if combat_report_system:
			combat_report_system.set_selected(false)
			combat_report_system = null
		combat_report_position = Vector2.ZERO
		_position_combat_report_panel()
		combat_report_screen.visible = true
		end_turn_button.disabled = true
		return

	elif report_data.get("is_no_contact", false):
		report_text += _t("cr_intercept_lost") + "\n"
		report_text += "%s  •  %s\n\n" % [
			report_data["attacker_name"],
			_format_fb(report_data["attacker_fighters"], report_data["attacker_bombers"])
		]
		report_text += _t("cr_no_contact")

	elif report_data.get("is_shield_loss", false):
		combat_report_title.text = _t("cr_shield_loss_title")
		report_text += _build_shield_loss_text(report_data)

	elif report_data.get("is_shield_crossing", false):
		combat_report_title.text = _t("cr_shield_x_title")
		report_text += _build_shield_crossing_text(report_data)

	elif report_data.get("is_station_loss", false):
		# Station loss report (SS-39): fleet arrived at destroyed station
		report_text += _t("cr_fleet_lost") + "\n"
		report_text += "%s  •  %s\n\n" % [
			report_data["fleet_owner_name"],
			_format_fb(report_data["lost_fighters"], report_data["lost_bombers"])
		]
		report_text += _t("cr_station_destroyed")

	elif report_data.get("is_rebellion", false):
		# Rebellion-specific format
		report_text += _t("cr_rebellion") + "\n"
		report_text += _t("cr_rebels") % _format_fb(report_data["attacker_fighters"], 0) + "\n\n"

		report_text += _t("cr_garrison") + "\n"
		report_text += "%s  •  %s\n\n" % [
			report_data["defender_name"],
			_format_fb(report_data["defender_fighters"], report_data["defender_bombers"])
		]

		report_text += _t("cr_losses") + "\n"
		report_text += _t("cr_rebels") % _format_fb(report_data["attacker_fighter_losses"], 0) + "\n"
		report_text += _t("cr_garrison_line") % _format_fb(
			report_data["defender_fighter_losses"],
			report_data["defender_bomber_losses"]
		) + "\n\n"

		report_text += _t("cr_outcome") + "\n"
		report_text += _build_rebellion_outcome_text(report_data)
		if report_data.get("carriers_lost", 0) > 0:
			report_text += "\n" + _t("cr_carriers_lost") % report_data["carriers_lost"]
	else:
		# Standard combat report format
		report_text += _t("cr_defender") + "\n"
		report_text += "%s  •  %s\n\n" % [
			report_data["defender_name"],
			_format_fb(report_data["defender_fighters"], report_data["defender_bombers"])
		]
		report_text += _t("cr_attacker") + "\n"
		var attacker_morale = report_data.get("attacker_fighter_morale", 1.0)
		var att_f = report_data["attacker_fighters"]
		var att_b = report_data["attacker_bombers"]
		if attacker_morale < 1.0 and att_f > 0:
			var parts: Array[String] = []
			parts.append(_t("cr_morale_fighter") % [att_f, int(attacker_morale * 100)])
			if att_b > 0:
				parts.append("%d B" % att_b)
			report_text += "%s  •  %s\n\n" % [report_data["attacker_name"], " / ".join(parts)]
		else:
			report_text += "%s  •  %s\n\n" % [
				report_data["attacker_name"],
				_format_fb(att_f, att_b)
			]

		var bat_f_kills = report_data.get("battery_fighter_kills", 0)
		var bat_b_kills = report_data.get("battery_bomber_kills", 0)
		if bat_f_kills > 0 or bat_b_kills > 0:
			report_text += _t("cr_batteries") + "\n"
			report_text += _t("cr_batteries_destroyed") % _format_fb(bat_f_kills, bat_b_kills) + "\n\n"

		report_text += _t("cr_losses") + "\n"
		report_text += _t("cr_attacker_line") % _format_fb(
			report_data["attacker_fighter_losses"],
			report_data["attacker_bomber_losses"]
		) + "\n"
		# FUT-31: per-player attacker breakdown
		if report_data.has("combined_attackers"):
			for _ca in report_data["combined_attackers"]:
				report_text += "  %s: -%s\n" % [
					_get_owner_name(_ca["player_id"]),
					_format_fb(_ca["fighter_losses"], _ca["bomber_losses"])
				]
		report_text += _t("cr_defender_line") % _format_fb(
			report_data["defender_fighter_losses"],
			report_data["defender_bomber_losses"]
		) + "\n"
		# FUT-31: per-player defender breakdown
		if report_data.has("combined_defenders"):
			for _cd in report_data["combined_defenders"]:
				report_text += "  %s: -%s\n" % [
					_get_owner_name(_cd["player_id"]),
					_format_fb(_cd["fighter_losses"], _cd["bomber_losses"])
				]
		report_text += "\n"

		if report_data.get("battery_losses", 0) > 0:
			report_text += _t("cr_bomber_strike") + "\n"
			report_text += _t("cr_battery_n_destroyed") % report_data["battery_losses"] + "\n\n"

		if report_data["production_damage"] > 0:
			report_text += _t("cr_bomber_damage") + "\n"
			report_text += _t("cr_prod_reduced") % report_data["production_damage"] + "\n\n"

		if report_data.get("conquest_production_loss", 0) > 0 and report_data["system_id"] >= 0:
			report_text += _t("cr_conquest") + "\n"
			report_text += _t("cr_prod_reduced") % report_data["conquest_production_loss"] + "\n\n"

		# FUT-35: immediate contested bounty
		var _imm_b: int = report_data.get("contested_imm_bounty_fighters", 0)
		if _imm_b > 0:
			report_text += _t("cr_cont_imm_head") + "\n"
			report_text += _t("cr_cont_imm_f") % _imm_b + "\n\n"

		report_text += _t("cr_outcome") + "\n"
		report_text += _build_battle_outcome_text(report_data)

		# FUT-38 CR-05: carrier + cargo destroyed when its escort was breached in an intercept.
		if report_data.get("carrier_killed", false):
			var _cargo := _format_fb(report_data.get("carrier_cargo_f", 0), report_data.get("carrier_cargo_b", 0))
			report_text += "\n\n" + _t("cr_carrier_destroyed") % _cargo
		if report_data.get("carriers_lost", 0) > 0:
			report_text += "\n" + _t("cr_carriers_lost") % report_data["carriers_lost"]

		# SS-38: Survivors lost with destroyed station
		var surv_f = report_data.get("survivors_lost_fighters", 0)
		var surv_b = report_data.get("survivors_lost_bombers", 0)
		if surv_f > 0 or surv_b > 0:
			report_text += "\n\n" + _t("cr_survivors_lost") + "\n"
			# Same field, two different reasons: a station takes its conquerors' survivors down with
			# it (SS-38), an intercept fleet is simply expended (EF-20).
			if report_data.get("is_intercept_report", false):
				report_text += _t("cr_lost_with_intercept") % _format_fb(surv_f, surv_b)
			else:
				report_text += _t("cr_lost_with_station") % _format_fb(surv_f, surv_b)

	report_label.text = report_text

	# Highlight the system/station this report is about
	if combat_report_system:
		combat_report_system.set_selected(false)
		combat_report_system = null
	combat_report_position = Vector2.ZERO
	var report_sid: int = int(report_data["system_id"])
	if report_sid >= 0:
		combat_report_system = _find_system_node(report_sid)
		if combat_report_system:
			combat_report_system.set_selected(true)
			combat_report_position = combat_report_system.global_position
	elif report_data.has("report_pos_x"):
		# #61: scalar coords survive the MP JSON hop, unlike a Vector2 — and the panel lives on the
		# HUD, so the world position has to be projected through the map transform (FUT-23).
		combat_report_position = _world_to_screen(Vector2(
			float(report_data["report_pos_x"]), float(report_data["report_pos_y"])))
	elif report_data.has("report_position"):
		combat_report_position = report_data["report_position"]

	# Position the panel near the system/station
	_position_combat_report_panel()

	combat_report_screen.visible = true
	end_turn_button.disabled = true


func _position_combat_report_panel() -> void:
	# Resize panel to fit content. This runs for EVERY report, including the anchorless ones —
	# it used to sit behind the `combat_report_position == ZERO` early return, so the marauder raid
	# warning (FUT-34, which deliberately has no anchor star: the fleet has not arrived yet) inherited
	# the previous report's box and let its text overflow, while the stale box could sit on top of the
	# threatened star. Only the ANCHORING is optional, never the sizing.
	var vbox = combat_report_screen.get_node("VBox")
	var padding = Vector2(50, 40)  # 25px left/right, 20px top/bottom
	var needed_size = vbox.get_combined_minimum_size() + padding
	needed_size.x = max(needed_size.x, combat_report_screen.custom_minimum_size.x)
	needed_size.y = max(needed_size.y, combat_report_screen.custom_minimum_size.y)
	combat_report_screen.size = needed_size

	var viewport_size = get_viewport().get_visible_rect().size
	var panel_size = combat_report_screen.size
	var margin = 20.0
	var star_margin = 60.0

	# No anchor system → centre it. Nothing on the map is "the" subject of this report, and the
	# centre is the one spot that never lands on the star the message is about.
	if combat_report_position == Vector2.ZERO:
		combat_report_screen.position = Vector2(
			maxf((viewport_size.x - panel_size.x) / 2.0, margin),
			maxf((viewport_size.y - panel_size.y) / 2.0, margin + 50.0))  # +50: clear of the top HUD bar
		return

	var system_pos = combat_report_position
	var system_radius = combat_report_system._get_radius() if combat_report_system else STATION_DIAMOND_SIZE

	# Try positions around the system (right, left, below, above)
	var offsets = [
		Vector2(system_radius + star_margin + panel_size.x / 2, 0),  # Right
		Vector2(-(system_radius + star_margin + panel_size.x / 2), 0),  # Left
		Vector2(0, system_radius + star_margin + panel_size.y / 2),  # Below
		Vector2(0, -(system_radius + star_margin + panel_size.y / 2)),  # Above
	]

	var best_pos = Vector2.ZERO
	var best_score = -INF

	for offset in offsets:
		var panel_center = system_pos + offset
		var panel_pos = panel_center - panel_size / 2.0

		# Clamp to viewport bounds
		panel_pos.x = clamp(panel_pos.x, margin, viewport_size.x - panel_size.x - margin)
		panel_pos.y = clamp(panel_pos.y, margin + 50, viewport_size.y - panel_size.y - margin)

		# Score: prefer positions that keep panel fully visible
		var clamped_center = panel_pos + panel_size / 2.0
		var dist_from_ideal = clamped_center.distance_to(panel_center)
		var score = -dist_from_ideal  # Less clamping = better

		if score > best_score:
			best_score = score
			best_pos = panel_pos

	combat_report_screen.position = best_pos


func _on_close_report_pressed() -> void:
	# Deselect the highlighted system
	if combat_report_system:
		combat_report_system.set_selected(false)
		combat_report_system = null
	combat_report_position = Vector2.ZERO

	# Remove persistent intercept marker associated with this report
	if pending_combat_reports.has(current_player):
		var rpt = pending_combat_reports[current_player][current_report_index]
		if rpt.get("is_intercept_report", false):
			var ipos := Vector2(rpt.get("intercept_pos_x", 0.0), rpt.get("intercept_pos_y", 0.0))
			var iowner: int = rpt.get("intercept_owner_id", -1)
			for i in range(_pending_intercept_markers.size() - 1, -1, -1):
				var m = _pending_intercept_markers[i]
				if m["owner_id"] == iowner and m["pos"].distance_to(ipos) < 1.0:
					_pending_intercept_markers.remove_at(i)
					break
			queue_redraw()

	# Move to next report
	current_report_index += 1

	# Check if there are more reports for this player
	if pending_combat_reports.has(current_player):
		var player_reports = pending_combat_reports[current_player]
		if current_report_index < player_reports.size():
			_show_combat_report()
			return

	# No more reports - close and re-enable UI
	combat_report_screen.visible = false
	end_turn_button.disabled = false
	current_report_index = 0

	_clear_report_suspense()  # all reports read → reveal the true final state everywhere

	# In multiplayer the server determines victory and sends game_over.
	# Also check if the local player was eliminated (had combat reports but no winner yet).
	if _network_backend != null:
		_network_backend.reports_acked()  # acknowledge delivery of any reconnect reports
		if players[current_player].is_eliminated:
			_show_eliminated()
		return
	_check_victory()


## Combat-report suspense — hide the outcome of every system the current player has a report about by
## rendering its pre-combat snapshot, until the player pages to that system's report. Works in SP, hotseat
## AND MP (the client captures the pre-update star state, see _on_network_state_updated). No-op on the
## headless server and when there are no snapshots (e.g. only raid/station reports).
func _apply_report_suspense() -> void:
	_report_suspense_active = false
	if server_mode:
		return
	if not pending_combat_reports.has(current_player):
		return
	for rpt in pending_combat_reports[current_player]:
		var sid: int = int(rpt.get("system_id", -1))
		if sid < 0 or not _report_pre_snapshots.has(sid):
			continue
		var node := _find_system_node(sid)
		if node == null:
			continue
		var snap: Dictionary = _report_pre_snapshots[sid]
		node.apply_display_snapshot(snap["owner"], snap["fighters"], snap["bombers"], snap["is_rebel"])
		_report_suspense_active = true


## Reveal one report's star to its real (final) state as the player reaches it; others stay hidden.
func _reveal_report_star(sid: int) -> void:
	if not _report_suspense_active or sid < 0:
		return
	var node := _find_system_node(sid)
	if node:
		node.clear_display_snapshot()


## Drop every remaining report-suspense override (reports finished / interrupted / new round).
func _clear_report_suspense() -> void:
	if not _report_suspense_active:
		return
	for s in systems:
		s.clear_display_snapshot()
	_report_suspense_active = false


## Snapshot every star's CURRENT real state as this round's pre-combat baseline (MP client path: called
## before the post-combat server state is applied; SP captures pre-combat values inline in the combat loop).
func _capture_star_snapshots_for_suspense() -> void:
	_report_pre_snapshots.clear()
	for s in systems:
		_report_pre_snapshots[s.system_id] = {
			"owner": s.owner_id, "fighters": s.fighter_count, "bombers": s.bomber_count, "is_rebel": s.is_rebel}


## Chapter keys of the statistics screen, in display order. The value is the ui_strings key for
## the tab label; the key itself is what _build_stats_text() switches on.
const STATS_CHAPTERS := {
	"victory": "stats_chapter_victory",
	"history": "stats_chapter_history",
	"economy": "stats_chapter_economy",
	"opponents": "stats_chapter_opponents",
	"diplomacy": "stats_chapter_diplomacy",
}


## Builds the statistics screen once, on first use — same visual shape as HelpScreen (title,
## chapter list left, scrolling content right, close button) but assembled in code rather than in
## main.tscn, like the diplomacy panel and the FUT-38 carrier controls. Keeps the scene file small.
func _ensure_stats_screen() -> void:
	if _stats_screen != null:
		return
	var src: Panel = help_screen
	_stats_screen = Panel.new()
	_stats_screen.name = "StatsScreen"
	_stats_screen.visible = false
	# Inherit the dialog look and geometry from the help screen instead of re-deriving it.
	var sb := src.get_theme_stylebox("panel")
	if sb:
		_stats_screen.add_theme_stylebox_override("panel", sb)
	_stats_screen.set_anchors_preset(Control.PRESET_CENTER)
	src.get_parent().add_child(_stats_screen)
	_layout_stats_screen()   # SC-26: sized from the window, not from the help screen's fixed offsets

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 20
	vbox.offset_top = 15
	vbox.offset_right = -20
	vbox.offset_bottom = -15
	vbox.add_theme_constant_override("separation", 10)
	_stats_screen.add_child(vbox)

	_stats_title_label = Label.new()
	_stats_title_label.add_theme_font_size_override("font_size", 28)
	_stats_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_stats_title_label)

	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	vbox.add_child(content)

	var chapter_scroll := ScrollContainer.new()
	# SC-26a: the chapter buttons ARE the tabs of this screen and were the smallest type on it. At
	# font 22 the widest label ("Opponents") measures 124 px, so 210 leaves room for the button's own
	# padding without crowding — and the column costs nothing on a dialog that is now 1690 px wide.
	chapter_scroll.custom_minimum_size = Vector2(210, 0)
	chapter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(chapter_scroll)
	_stats_chapter_list = VBoxContainer.new()
	_stats_chapter_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_chapter_list.add_theme_constant_override("separation", 3)
	chapter_scroll.add_child(_stats_chapter_list)

	var text_scroll := ScrollContainer.new()
	text_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(text_scroll)
	var right_box := VBoxContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_scroll.add_child(right_box)
	# FUT-48 stage 2: the curves. main.gd owns the drawing (same arrangement as the map overlays),
	# so the Control itself needs no script of its own.
	_stats_chart = Control.new()
	# SC-22/SC-26: four charts share this height, and it follows the dialog — the right-hand side is a
	# ScrollContainer, so a tall chart scrolls rather than pushing the dialog out of shape.
	_stats_chart.custom_minimum_size = Vector2(0, 386)   # replaced by _layout_stats_screen()
	_stats_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_chart.visible = false
	_stats_chart.draw.connect(_draw_stats_history.bind(_stats_chart))
	_stats_chart.gui_input.connect(_on_stats_chart_input.bind(_stats_chart))  # SC-25
	right_box.add_child(_stats_chart)
	_stats_text_label = Label.new()
	_stats_text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_text_label.add_theme_font_size_override("font_size", 19)
	_stats_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right_box.add_child(_stats_text_label)

	var close_btn := Button.new()
	close_btn.text = _t("close")
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.add_theme_font_size_override("font_size", 22)
	close_btn.pressed.connect(_on_close_stats_pressed)
	vbox.add_child(close_btn)
	_stats_close_btn = close_btn

	# SC-26: this screen is built on FIRST OPEN, long after _ready() ran _apply_touch_ui_scaling()
	# over the HUD's children — so on a touch device it was the one dialog that never scaled with the
	# display's DPI, while every other one grew by up to 3×. Same class as UI-40: lazily built UI
	# misses a one-time setup pass, and the pass has to be repeated where the UI is built.
	if _touch_mode and _touch_ui_scaled:
		var s_ui := _compute_ui_scale()
		_scale_node_tree(_stats_screen, s_ui, 48.0 * s_ui)


## SC-26: font size for text drawn INSIDE the chart. The surrounding Controls carry theme overrides
## and are scaled by _scale_node_tree on touch devices; a draw_string does not go through a theme, so
## the DPI factor has to be applied here or the curves stay tiny on a phone while their frame grows.
func _stats_chart_fs(base: int) -> int:
	if _touch_mode and _touch_ui_scaled:
		return int(round(float(base) * _compute_ui_scale()))
	return base


## UI-41: give the help the same geometry and type sizes as the statistics screen. It carried the
## fixed ±460/±295 offsets and 15/17 px type, which is where the statistics screen started too — and
## it is the one screen a new player reads for minutes at a stretch.
func _layout_help_screen() -> void:
	var size := _stats_dialog_size(get_viewport().get_visible_rect().size)
	help_screen.offset_left = -size.x * 0.5
	help_screen.offset_right = size.x * 0.5
	help_screen.offset_top = -size.y * 0.5
	help_screen.offset_bottom = size.y * 0.5
	help_text_label.add_theme_font_size_override("font_size", HELP_TEXT_FS)
	var scroll := help_chapter_list.get_parent() as Control
	if scroll:
		scroll.custom_minimum_size = Vector2(HELP_CHAPTER_COL_W, 0)


## SC-26: dialog size for a given window size — a fraction of it, clamped. Pure so the clamping is
## checkable: a 4K display must not produce a dialog of mostly empty panel, and a small window must
## not produce one larger than itself.
func _stats_dialog_size(viewport: Vector2) -> Vector2:
	return Vector2(
		clampf(viewport.x * STATS_DIALOG_FRACTION, minf(STATS_DIALOG_MIN.x, viewport.x), STATS_DIALOG_MAX.x),
		clampf(viewport.y * STATS_DIALOG_FRACTION, minf(STATS_DIALOG_MIN.y, viewport.y), STATS_DIALOG_MAX.y))


## SC-26: apply that size, and give the curves their share of it. Called on every open, so the
## dialog follows a resized window instead of keeping the size it happened to be built at.
func _layout_stats_screen() -> void:
	if _stats_screen == null:
		return
	var size := _stats_dialog_size(get_viewport().get_visible_rect().size)
	_stats_screen.offset_left = -size.x * 0.5
	_stats_screen.offset_right = size.x * 0.5
	_stats_screen.offset_top = -size.y * 0.5
	_stats_screen.offset_bottom = size.y * 0.5
	if _stats_chart:
		_stats_chart.custom_minimum_size = Vector2(0, roundf(size.y * STATS_CHART_HEIGHT_FRACTION))


## Opens the statistics screen. Read-only by construction, so it is deliberately NOT gated by
## _orders_locked() (#57) — like chat and diplomacy it stays usable while waiting for other players.
func _on_stats_pressed() -> void:
	if not game_started:
		return
	_stats_selected_turn = -1   # SC-25: a fresh look starts at "now", not at last session's pick
	_ensure_stats_screen()
	_layout_stats_screen()      # SC-26: follow the window, which may have been resized since
	_stats_title_label.text = _t("stats_title")
	_stats_close_btn.text = _t("close")
	# remove_child before queue_free: freeing is deferred to the end of the frame, so the old
	# buttons would otherwise still count as children while the new ones are added.
	for child in _stats_chapter_list.get_children():
		_stats_chapter_list.remove_child(child)
		child.queue_free()
	for key: String in STATS_CHAPTERS:
		var btn := Button.new()
		btn.text = _t(STATS_CHAPTERS[key])
		btn.add_theme_font_size_override("font_size", 22)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.size_flags_horizontal = Control.SIZE_FILL
		btn.set_meta("chapter_key", key)
		btn.pressed.connect(_on_stats_chapter_pressed.bind(key))
		_stats_chapter_list.add_child(btn)
	if not STATS_CHAPTERS.has(_stats_selected_chapter):
		_stats_selected_chapter = STATS_CHAPTERS.keys()[0]
	_on_stats_chapter_pressed(_stats_selected_chapter)
	_stats_screen.visible = true


func _on_stats_chapter_pressed(chapter_key: String) -> void:
	_stats_selected_chapter = chapter_key
	# FUT-48 §10.3: the fog lifts once the game is over, and for a player who is already out —
	# they can no longer act on it, and the review is the point of the screen for them.
	var reveal: bool = game_ended or _is_player_eliminated(current_player)
	var snapshot := _build_stats_snapshot(current_player, reveal)
	_stats_text_label.text = _build_stats_text(snapshot, chapter_key)
	if _stats_chart:
		_stats_chart.visible = chapter_key == "history"
		if _stats_chart.visible:
			_stats_chart.queue_redraw()
	# Match on the key stored on the button, not on the child index — the two only line up as long
	# as the list holds exactly the current chapter buttons.
	for child in _stats_chapter_list.get_children():
		var btn := child as Button
		if btn:
			btn.modulate = BTN_ACTIVE if btn.get_meta("chapter_key", "") == chapter_key else BTN_AVAILABLE


func _on_close_stats_pressed() -> void:
	if _stats_screen:
		_stats_screen.visible = false


func _on_help_pressed() -> void:
	var chapters: Dictionary = HelpTexts.CHAPTERS_DE if help_language == "de" else HelpTexts.CHAPTERS_EN
	help_title_label.text = _t("help_title")
	# Rebuild chapter buttons
	for child in help_chapter_list.get_children():
		help_chapter_list.remove_child(child)  # freeing is deferred; drop it from the list now
		child.queue_free()
	var first_key := ""
	for key: String in chapters:
		if first_key == "":
			first_key = key
		var btn := Button.new()
		btn.text = key
		# UI-41: `theme_override_font_sizes` is an inspector property GROUP, not a writable dictionary —
		# assigning into it raises "Invalid access to property or key", which aborted _on_help_pressed
		# before it ever set `help_screen.visible`. The help was not merely mis-styled, it could not be
		# opened at all. Same size as the statistics tabs; they are the same kind of control.
		btn.add_theme_font_size_override("font_size", HELP_CHAPTER_FS)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.size_flags_horizontal = Control.SIZE_FILL
		btn.pressed.connect(_on_help_chapter_pressed.bind(key))
		help_chapter_list.add_child(btn)
	# UI-41: the chapter buttons are rebuilt on every open, long after _ready() ran the touch scaling
	# over the HUD — the same trap as SC-26's statistics screen. Repeat the pass where they are built.
	if _touch_mode and _touch_ui_scaled:
		var s_help := _compute_ui_scale()
		_scale_node_tree(help_chapter_list, s_help, 48.0 * s_help)
	_layout_help_screen()
	# Preserve previously selected chapter across language switches
	var select_key: String = _help_selected_chapter if chapters.has(_help_selected_chapter) else first_key
	_on_help_chapter_pressed(select_key)
	help_screen.visible = true


func _on_help_chapter_pressed(chapter_key: String) -> void:
	_help_selected_chapter = chapter_key
	var chapters: Dictionary = HelpTexts.CHAPTERS_DE if help_language == "de" else HelpTexts.CHAPTERS_EN
	help_text_label.text = chapters.get(chapter_key, "")
	for child in help_chapter_list.get_children():
		var btn := child as Button
		if btn == null:
			continue
		btn.modulate = BTN_ACTIVE if btn.text == chapter_key else BTN_AVAILABLE


func _on_close_help_pressed() -> void:
	help_screen.visible = false


func _save_language_pref() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")  # preserve other sections ([sp], [mp])
	cfg.set_value("ui", "language", ui_language)
	cfg.save("user://settings.cfg")


func _save_sp_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("sp", "galaxy_size", game_galaxy_size)
	cfg.set_value("sp", "combat_mode", _sp_combat_mode)
	cfg.set_value("sp", "fow_enabled", game_fow_enabled)
	cfg.set_value("sp", "victory", game_victory_condition)
	cfg.set_value("sp", "rebels_enabled", game_rebels_enabled)
	cfg.set_value("sp", "marauders_enabled", game_marauders_enabled)
	cfg.set_value("sp", "contested_enabled", game_contested_enabled)
	cfg.set_value("sp", "allied_victory", game_allied_victory)
	cfg.set_value("sp", "diplomacy_enabled", game_diplomacy_enabled)  # FUT-45 P3
	cfg.set_value("sp", "stations_enabled", game_stations_enabled)
	cfg.set_value("sp", "shields_enabled", game_shields_enabled)
	cfg.set_value("sp", "raid_enabled", game_raid_enabled)
	cfg.set_value("sp", "patrols_enabled", game_patrols_enabled)  # FUT-45 P4
	cfg.set_value("sp", "intercept_enabled", game_intercept_enabled)
	cfg.set_value("sp", "carriers_enabled", game_carriers_enabled)
	cfg.set_value("sp", "player_count", last_setup_player_count)
	cfg.set_value("sp", "player_configs", last_setup_configs)
	cfg.set_value("sp", "seed", _seed_input.text.strip_edges() if _seed_input else "")
	cfg.save("user://settings.cfg")


## Read the current setup-screen player rows into last_setup_configs / last_setup_player_count — the
## single source of truth shared by both the persist path and starting a game.
func _read_setup_from_ui() -> void:
	var count: int = player_count_option.get_selected_id()
	var cfgs: Array = []
	for i in range(count):
		if i >= player_config_container.get_child_count():
			break
		var row = player_config_container.get_child(i)
		var type_option = row.get_node("TypeOption_%d" % i) as OptionButton
		var tactic_option = row.get_node("TacticOption_%d" % i) as OptionButton
		var name_input = row.get_node("NameInput_%d" % i) as LineEdit
		var is_ai = type_option.get_selected_id() == 1
		var tactic = tactic_option.get_selected_id() if is_ai else Player.AiTactic.NONE
		# For an LLM tactic the chosen persona rides along as the selected item's metadata ("" = Auto).
		var persona := ""
		if is_ai and tactic == Player.AiTactic.LLM:
			var md = tactic_option.get_item_metadata(tactic_option.selected)
			persona = str(md) if md != null else ""
		var player_name = ""
		if name_input and not is_ai:
			player_name = name_input.text.strip_edges()
		cfgs.append({"is_ai": is_ai, "tactic": tactic, "name": player_name, "persona": persona})
	last_setup_player_count = count
	last_setup_configs = cfgs


## Immediately persist the current setup selection so tweaks are not lost if the player never starts a
## game. No-op until the setup screen is interactive (see _setup_persist_ready).
func _persist_setup() -> void:
	if not _setup_persist_ready:
		return
	_sync_preset_selector()  # keep the preset dropdown honest after any toggle change
	_read_setup_from_ui()
	_save_sp_settings()


func _load_language_pref() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		var lang: String = cfg.get_value("ui", "language", "en")
		help_language = lang
		ui_language = lang
		UiStrings.lang = lang
		if server_mode:
			return  # Server's game settings are set by game_session.gd — don't override
		# SP game settings — set vars; _show_setup_screen will call _select_* with them
		game_galaxy_size   = cfg.get_value("sp", "galaxy_size", "medium")
		_sp_combat_mode    = cfg.get_value("sp", "combat_mode", "standard")
		var bonus_map := {"aggressive": 1.0, "standard": Combat.DEFENDER_BONUS, "defensive": 2.0}
		game_defender_bonus = bonus_map.get(_sp_combat_mode, Combat.DEFENDER_BONUS)
		game_fow_enabled       = cfg.get_value("sp", "fow_enabled", true)
		game_victory_condition = cfg.get_value("sp", "victory", "conquest")
		game_rebels_enabled           = cfg.get_value("sp", "rebels_enabled", true)
		game_marauders_enabled          = cfg.get_value("sp", "marauders_enabled", cfg.get_value("sp", "raiders_enabled", true))
		game_contested_enabled = cfg.get_value("sp", "contested_enabled", false)
		game_allied_victory = cfg.get_value("sp", "allied_victory", false)
		game_diplomacy_enabled = cfg.get_value("sp", "diplomacy_enabled", true)  # FUT-45 P3 (default on = FULL)
		game_stations_enabled = cfg.get_value("sp", "stations_enabled", true)
		game_shields_enabled = cfg.get_value("sp", "shields_enabled", true)
		game_raid_enabled = cfg.get_value("sp", "raid_enabled", true)
		game_patrols_enabled = cfg.get_value("sp", "patrols_enabled", true)  # FUT-45 P4
		game_intercept_enabled = cfg.get_value("sp", "intercept_enabled", true)
		game_carriers_enabled = cfg.get_value("sp", "carriers_enabled", true)
		var pcount: int = cfg.get_value("sp", "player_count", 0)
		if pcount > 0:
			last_setup_player_count = pcount
			var configs = cfg.get_value("sp", "player_configs", [])
			if configs is Array:
				last_setup_configs = configs
		# Seed entry persists like every other setup option (created in _ensure_seed_ui, above this call).
		if _seed_input:
			_seed_input.text = str(cfg.get_value("sp", "seed", ""))


func _on_language_de_pressed() -> void:
	help_language = "de"
	ui_language = "de"
	UiStrings.lang = "de"
	_save_language_pref()
	_update_language_buttons()
	_refresh_ui_language()
	if help_screen.visible:
		_on_help_pressed()


func _on_language_en_pressed() -> void:
	help_language = "en"
	ui_language = "en"
	UiStrings.lang = "en"
	_save_language_pref()
	_update_language_buttons()
	_refresh_ui_language()
	if help_screen.visible:
		_on_help_pressed()


func _update_language_buttons() -> void:
	var de_btn: Button = $HUD/SetupScreen/Scroll/VBox/LanguageBox/DeutschButton
	var en_btn: Button = $HUD/SetupScreen/Scroll/VBox/LanguageBox/EnglishButton
	_opt_btn(de_btn, ui_language == "de")
	_opt_btn(en_btn, ui_language == "en")


func _refresh_ui_language() -> void:
	UiStrings.lang = ui_language
	# Rebuild setup screen dropdowns with localized strings
	_show_setup_screen()
	_refresh_ingame_texts()
	# If help is open, refresh
	if help_screen.visible:
		_on_help_pressed()
	# Update static top bar labels if game is running
	if game_started and not setup_screen.visible:
		_update_ui()


## Standing orders — Order mode toggle
func _on_orders_pressed() -> void:
	if _is_all_ai():
		return  # spectator/simulation: no player actions
	if game_ended or transition_screen.visible:
		return
	if order_mode:
		_exit_order_mode()
		return
	if _mp_waiting_lock:  # #54: entering order mode is a mutating flow, closing it is not
		return
	# Close other panels
	send_panel.visible = false
	action_panel.visible = false
	station_action_panel.visible = false
	help_screen.visible = false
	order_config_panel.visible = false
	show_fleet_arrow = false
	# Enter order mode
	order_mode = true
	order_mode_phase = 0
	order_pending_source_id = -1
	selected_order_idx = -1
	_set_button_highlighted(orders_button, true)
	system_info_label.text = _t("order_mode")
	queue_redraw()


func _deselect_order_source() -> void:
	if selected_system:
		selected_system.set_selected(false)
		selected_system = null
	selected_station_idx = -1


func _exit_order_mode() -> void:
	order_mode = false
	order_mode_phase = 0
	order_pending_source_id = -1
	selected_order_idx = -1
	hovered_order_idx = -1
	order_editing_idx = -1
	order_config_panel.visible = false
	_deselect_order_source()
	_set_button_highlighted(orders_button, false)
	system_info_label.text = ""
	queue_redraw()


## Open the order config panel for creating or editing an order
func _open_order_config(source_id: int, target_id: int, edit_idx: int = -1) -> void:
	if _is_all_ai():
		return  # spectator/simulation: no player actions
	if source_id == target_id:
		system_info_label.text = _t("order_different")
		return

	# Check unique source constraint (skip if editing the same order)
	if edit_idx < 0 and _source_has_order(source_id):
		system_info_label.text = _t("order_exists")
		return

	order_editing_idx = edit_idx
	var src_name = _get_entity_display_name(source_id)
	var tgt_name = _get_entity_display_name(target_id)

	order_title_label.text = _t("order_display") % [src_name, tgt_name]
	fighter_garrison_label.text = _t("fighter_garrison")
	bomber_garrison_label.text = _t("bomber_garrison")
	split_send_button.text = _t("send_separate")
	save_order_button.text = _t("save_action")
	delete_order_button.text = _t("delete_btn")
	cancel_order_button.text = _t("cancel")

	if edit_idx >= 0 and standing_orders.has(current_player) and edit_idx < standing_orders[current_player].size():
		var order = standing_orders[current_player][edit_idx]
		fighter_garrison_slider.value = order["fighter_garrison"]
		bomber_garrison_slider.value = order["bomber_garrison"]
		order_split_send = order.get("split_send", true)
		_set_button_highlighted(split_send_button, order_split_send)
		delete_order_button.visible = true
	else:
		fighter_garrison_slider.value = 0
		bomber_garrison_slider.value = 0
		order_split_send = true
		_set_button_highlighted(split_send_button, true)
		delete_order_button.visible = false

	# Store source/target for save
	order_config_panel.set_meta("source_id", source_id)
	order_config_panel.set_meta("target_id", target_id)

	_update_order_info_label()
	_position_order_config_panel(source_id, target_id)
	order_config_panel.visible = true


func _position_order_config_panel(source_id: int, target_id: int) -> void:
	var source_pos = _get_entity_position(source_id)
	var target_pos = _get_entity_position(target_id)
	_position_panel_near_route(order_config_panel, source_pos, target_pos)


func _update_order_info_label() -> void:
	var fg = int(fighter_garrison_slider.value)
	var bg = int(bomber_garrison_slider.value)
	if fg == 0 and bg == 0:
		order_info_label.text = _t("sends_all")
	else:
		order_info_label.text = _t("sends_above") % [fg, bg]


func _on_split_send_toggled() -> void:
	order_split_send = not order_split_send
	_set_button_highlighted(split_send_button, order_split_send)


func _on_order_slider_changed(_value: float) -> void:
	_update_order_info_label()


func _on_save_order_pressed() -> void:
	if _orders_locked():  # #57
		return
	var source_id: int = order_config_panel.get_meta("source_id")
	var target_id: int = order_config_panel.get_meta("target_id")
	if not standing_orders.has(current_player):
		standing_orders[current_player] = []

	var order_data = {
		"source_id": source_id,
		"target_id": target_id,
		"fighter_garrison": int(fighter_garrison_slider.value),
		"bomber_garrison": int(bomber_garrison_slider.value),
		"split_send": order_split_send,
	}

	if order_editing_idx >= 0 and order_editing_idx < standing_orders[current_player].size():
		standing_orders[current_player][order_editing_idx] = order_data
	else:
		standing_orders[current_player].append(order_data)
	_sync_standing_orders_mp()

	order_config_panel.visible = false
	order_editing_idx = -1
	_deselect_order_source()
	# Stay in order mode for easy chaining
	order_mode_phase = 0
	order_pending_source_id = -1
	system_info_label.text = _t("order_mode")
	queue_redraw()


func _on_delete_order_pressed() -> void:
	if _orders_locked():  # #57
		return
	if order_editing_idx >= 0 and standing_orders.has(current_player):
		if order_editing_idx < standing_orders[current_player].size():
			standing_orders[current_player].remove_at(order_editing_idx)
			_sync_standing_orders_mp()
	order_config_panel.visible = false
	order_editing_idx = -1
	selected_order_idx = -1
	_deselect_order_source()
	order_mode_phase = 0
	order_pending_source_id = -1
	system_info_label.text = _t("order_mode")
	queue_redraw()


func _on_cancel_order_pressed() -> void:
	order_config_panel.visible = false
	order_editing_idx = -1
	_deselect_order_source()
	# Stay in order mode
	order_mode_phase = 0
	order_pending_source_id = -1
	system_info_label.text = _t("order_mode")


## FUT-22: push this player's standing orders to the server (MP). The server replaces its copy and
## executes them each turn (they run server-side only in MP; the client keeps the list for display).
func _sync_standing_orders_mp() -> void:
	if _network_backend != null:
		_network_backend.set_standing_orders(standing_orders.get(current_player, []))


## Create an instant order (double-click shortcut, garrison 0/0, split_send=true)
func _create_instant_order(source_id: int, target_id: int) -> void:
	if source_id == target_id:
		system_info_label.text = _t("order_different")
		return
	if _source_has_order(source_id):
		system_info_label.text = _t("order_exists")
		return
	if not standing_orders.has(current_player):
		standing_orders[current_player] = []
	standing_orders[current_player].append({
		"source_id": source_id,
		"target_id": target_id,
		"fighter_garrison": 0,
		"bomber_garrison": 0,
		"split_send": true,
	})
	_sync_standing_orders_mp()
	_deselect_order_source()
	# Stay in order mode, reset phase
	order_mode_phase = 0
	order_pending_source_id = -1
	system_info_label.text = _t("order_created")
	queue_redraw()


## Check if a source already has a standing order for the current player
func _source_has_order(source_id: int) -> bool:
	if not standing_orders.has(current_player):
		return false
	for order in standing_orders[current_player]:
		if order["source_id"] == source_id:
			return true
	return false


## Get order index at mouse position (hit-detection on order arrows)
func _get_order_at_position(mouse_pos: Vector2) -> int:
	if not standing_orders.has(current_player):
		return -1
	const CLICK_THRESHOLD: float = 12.0
	for i in range(standing_orders[current_player].size()):
		var order = standing_orders[current_player][i]
		var source_pos = _get_entity_position(order["source_id"])
		var target_pos = _get_entity_position(order["target_id"])
		if source_pos == Vector2.ZERO or target_pos == Vector2.ZERO:
			continue
		# Point-to-segment distance
		var seg = target_pos - source_pos
		var seg_len_sq = seg.length_squared()
		if seg_len_sq < 1.0:
			continue
		var t = clampf((mouse_pos - source_pos).dot(seg) / seg_len_sq, 0.0, 1.0)
		var closest = source_pos + seg * t
		if mouse_pos.distance_to(closest) < CLICK_THRESHOLD:
			return i
	return -1


func _process_turn_end() -> void:
	# Clear previous combat reports and destroyed station tombstones
	pending_combat_reports.clear()
	_pending_intercept_markers.clear()
	destroyed_stations.clear()
	# Drop any leftover report-suspense overrides and start fresh pre-combat snapshots for this round.
	_clear_report_suspense()
	_report_pre_snapshots.clear()

	# 0. Process shield activations
	_process_shield_activations()

	# 0a. Process station building/battery
	_process_station_building()

	# 0b. Passive scan (discover stations)
	for pid in range(player_count):
		_perform_passive_scan(pid)

	# 1. Calculate ring bonuses and production in owned + rebel systems
	var ring_bonuses = _calculate_ring_bonuses()
	for system in systems:
		if system.owner_id >= 0:
			var bonus = ring_bonuses.get(system.system_id, 0.0)
			# FUT-35: double-production bonus (stacks with ring bonus)
			var dp_key := str(system.system_id)
			if _contested_double_prod.has(dp_key):
				bonus += 1.0
			system.process_production(bonus)
		elif system.is_rebel:
			system.process_production()

	# 2. Rebellions (after production, before fleet arrival)
	if game_rebels_enabled:
		_process_rebellions()

	# 2b. Marauders (FUT-34): spawn raids and handle held system abandonment
	if game_marauders_enabled:
		_process_marauders()

	# 2c. Contested systems (FUT-35): rotation, double-prod tick, rotation bounty
	if game_contested_enabled:
		_process_contested()

	# 2a. Fleet scan (discover stations while in transit)
	_perform_fleet_scan()

	# 3. Process arriving fleets (renumbered from 2)
	var arriving_fleets: Dictionary = {}  # system_id -> Array[Fleet]
	var arriving_at_stations: Dictionary = {}  # station_idx -> Array[Fleet]
	var remaining_fleets: Array[Fleet] = []

	for fleet in fleets_in_transit:
		if fleet.has_arrived(current_turn + 1):  # +1 because turn increments after this
			# Parked carriers (FUT-38) hold station at their waypoint instead of landing.
			# They keep holding every subsequent turn; apply shield attrition only on the turn
			# the inbound transit leg actually completes (a stationary carrier crosses no line).
			if fleet.is_parked:
				if fleet.arrival_turn == current_turn + 1:
					_apply_shield_attrition(fleet)
				if fleet.fighter_count <= 0 and fleet.bomber_count <= 0 and fleet.carrier_count <= 0:
					continue  # destroyed by shield attrition on the way in
				remaining_fleets.append(fleet)
				continue
			# Reload fleet (FUT-38): merge fighters into the held carrier at the waypoint. Any fighters
			# that do not fit (carrier full) or arrive after the carrier moved/died are LOST — same as
			# fighters sent to a station that is gone on arrival.
			if fleet.is_reload:
				_apply_shield_attrition(fleet)
				if fleet.fighter_count <= 0:
					continue  # destroyed by shields on the way in
				var rc := _find_held_carrier_at(fleet.owner_id, fleet.waypoint)
				if rc != null:
					var cap_left: int = rc.carrier_count * ShipTypes.CARRIER_CAPACITY - (rc.fighter_count + rc.bomber_count)
					rc.fighter_count += clampi(fleet.fighter_count, 0, maxi(0, cap_left))
				continue  # reload fleet consumed; overflow / no-carrier fighters are lost
			# Intercept fleets resolve combat in free space then are always destroyed
			if fleet.is_intercept:
				_apply_shield_attrition(fleet)
				if fleet.fighter_count > 0 or fleet.bomber_count > 0:
					_resolve_intercept_combat(fleet, fleets_in_transit)
				continue  # never appended -> fleet destroyed
			# Patrol fleets loop back immediately — no combat or attrition at waypoint
			if fleet.is_patrol:
				# Inbound patrol arriving home: land if non-cyclic OR if home was captured.
				# A cyclic patrol whose home is captured has no anchor — let it land (and
				# fight if necessary) rather than cycling indefinitely between enemy lines.
				var home_captured := not fleet.outbound and \
						_get_entity_owner(fleet.target_system_id) != fleet.owner_id
				if not fleet.outbound and (not fleet.cyclic or home_captured):
					fleet.is_patrol = false
					# source_system_id is -1 (waypoint sentinel); leave it so
					# _apply_shield_attrition can use fleet.waypoint as source position.
					# Fall through to normal arrival processing below
				else:
					# Apply shield attrition on this leg before requeuing
					_apply_shield_attrition(fleet)
					if fleet.fighter_count <= 0 and fleet.bomber_count <= 0:
						continue  # destroyed by shields — not requeued
					_requeue_patrol_fleet(fleet)
					remaining_fleets.append(fleet)
					continue
			# Apply shield attrition before arrival
			_apply_shield_attrition(fleet)
			# Fix landed patrol: source_system_id was -1 (waypoint sentinel)
			if fleet.source_system_id < 0:
				fleet.source_system_id = fleet.target_system_id
			# Drop fleets reduced to 0 ships by shields
			if fleet.fighter_count <= 0 and fleet.bomber_count <= 0:
				continue
			var target_id = fleet.target_system_id
			if _is_station_id(target_id):
				# Fleet targeting a station
				var station_id = target_id - ShipTypes.STATION_ID_OFFSET
				var station_idx = _find_station_by_id(station_id)
				if station_idx < 0:
					# Station destroyed — generate loss report for fleet owner
					if destroyed_stations.has(station_id):
						var tombstone = destroyed_stations[station_id]
						_create_station_loss_report(fleet, tombstone["name"], tombstone["position"])
					continue
				if not arriving_at_stations.has(station_idx):
					arriving_at_stations[station_idx] = []
				arriving_at_stations[station_idx].append(fleet)
			else:
				if not arriving_fleets.has(target_id):
					arriving_fleets[target_id] = []
				arriving_fleets[target_id].append(fleet)
		else:
			remaining_fleets.append(fleet)

	# Arrival blips (EF-16): write a dim blip for every fleet that arrives this turn so
	# the opponent sees a trail even if the client joined/reconnected after the last transit turn.
	# For 1-step flights the fleet was never visible in transit -> use midpoint as position.
	# For multi-step flights use the last in-transit position (one step before arrival).
	# turn = current_turn (before increment) -> next turn it appears as dim, purged the turn after.
	# Server mode: write to _fleet_blip_memory (FoW-Off path) AND _mp_blip_memory (FoW-On path).
	for fleet in fleets_in_transit:
		# Write dim blip only for fleets arriving EXACTLY next turn (not for already-arrived
		# fleets still lingering in fleets_in_transit before the resolution loop runs).
		if fleet.arrival_turn != current_turn + 1:
			continue
		var src_pos := _get_entity_world_pos(fleet.source_system_id)
		# Marauder fleets have no source system — use spawn_position as source
		if src_pos == Vector2.ZERO and fleet.spawn_position != Vector2.ZERO:
			src_pos = fleet.spawn_position
		var tgt_pos := _get_entity_world_pos(fleet.target_system_id)
		if src_pos == Vector2.ZERO or tgt_pos == Vector2.ZERO:
			continue
		var key := _fleet_key(fleet)
		var sig := fleet.fighter_count + fleet.bomber_count * 1.5 + fleet.carrier_count * ShipTypes.CARRIER_SIGNATURE_WEIGHT
		# Position: last in-transit position — where the opponent last saw this fleet.
		# For 1-step flights (never visible in transit) use the midpoint.
		var total := fleet.arrival_turn - fleet.departure_turn
		var blip_pos: Vector2
		if total <= 1:
			blip_pos = src_pos.lerp(tgt_pos, 0.5)
		else:
			var p := clampf(float(current_turn - fleet.departure_turn) / float(total), 0.0, 1.0)
			blip_pos = src_pos.lerp(tgt_pos, p)
		if server_mode:
			# Server mode: game_fow_enabled may not match the session's _fow_enabled flag,
			# so write to both dicts — the serializer picks the right one per player.
			# _fleet_blip_memory  -> used by serialize() for the FoW-Off path
			# _mp_blip_memory[id] -> used by serialize_for_player() for the FoW-On path
			_fleet_blip_memory[key] = {
				"pos": blip_pos, "turn": current_turn,
				"size_hint": _fleet_size_hint(sig), "owner_id": fleet.owner_id,
			}
			for p in players:
				if p.id == fleet.owner_id or p.is_eliminated:
					continue
				if not _mp_blip_memory.has(p.id):
					_mp_blip_memory[p.id] = {}
				# FoW-On: only write arrival blip if fleet was previously detected OR
				# (1-step flights only) blip_pos is within sensor range of p's sensors.
				# Multi-step fleets never detected: skip entirely.
				# 1-step flights depart and arrive in the same turn, so they never appear
				# in update_blip_memory_for_player — sensor-check the midpoint instead.
				var _already_detected: bool = _mp_blip_memory[p.id].has(key)
				if not _already_detected:
					if total > 1:
						continue  # multi-step, never detected — don't reveal
					# 1-step: check sensor range at blip_pos
					var _in_range := false
					for _asrc in systems:
						if _asrc.owner_id != p.id:
							continue
						var _ar := minf(ShipTypes.SENSOR_BASE_STAR + ShipTypes.SENSOR_PER_SHIP_STAR * sig,
										ShipTypes.SENSOR_MAX_RADIUS)
						if _asrc.position.distance_to(blip_pos) <= _ar:
							_in_range = true
							break
					if not _in_range:
						for _ast in stations:
							if _ast["owner_id"] != p.id or not _ast["operative"]:
								continue
							var _ar := minf(ShipTypes.SENSOR_BASE_STATION + ShipTypes.SENSOR_PER_SHIP_STATION * sig,
											ShipTypes.SENSOR_MAX_RADIUS)
							if (_ast["position"] as Vector2).distance_to(blip_pos) <= _ar:
								_in_range = true
								break
					if not _in_range:
						continue
				_mp_blip_memory[p.id][key] = {
					"pos": blip_pos, "turn": current_turn,
					"size_hint": _fleet_size_hint(sig), "owner_id": fleet.owner_id,
				}
		elif not game_fow_enabled:
			# FoW-Off, SP/Hotseat: the active blip from the previous turn already stays in
			# _fleet_blip_memory as a dim blip (not purged until current_turn - 1 passes).
			# Only force-write for 1-step fleets that were never visible in transit.
			if total <= 1:
				_fleet_blip_memory[key] = {
					"pos": blip_pos, "turn": current_turn,
					"size_hint": _fleet_size_hint(sig), "owner_id": fleet.owner_id,
				}
		else:
			# FoW-On, SP/Hotseat: for 1-step flights always add a dim blip (never visible
			# in transit). For multi-step, only update if previously detected (don't reveal
			# fleets that were outside sensor range the whole time).
			if total <= 1:
				var hint: String = _fleet_blip_memory.get(key, {}).get("size_hint", "")
				_fleet_blip_memory[key] = {
					"pos": blip_pos, "turn": current_turn,
					"size_hint": hint, "owner_id": fleet.owner_id,
				}
			# multi-step FoW-On: existing detection entry in _fleet_blip_memory already
			# acts as dim blip (turn stays at last-detected-turn, survives purge for 1 turn)

	fleets_in_transit = remaining_fleets
	# Remove any fleets destroyed by intercept combat. Keep carriers even with empty cargo — an empty
	# parked carrier (all fighters launched) is still a live unit (FUT-38).
	fleets_in_transit = fleets_in_transit.filter(
		func(f: Fleet) -> bool: return f.fighter_count > 0 or f.bomber_count > 0 or f.carrier_count > 0)

	# 3a. Process fleet arrivals at stations
	_process_station_fleet_arrivals(arriving_at_stations)

	# 4. Resolve combats
	var _contested_imm_bounty_cache: Dictionary = {}  # str(sid) -> fighters awarded
	for system_id in arriving_fleets:
		var system = systems[system_id]
		var fleets_here = arriving_fleets[system_id]
		var old_owner = system.owner_id

		# FUT-42: raids resolve FIRST (against the original garrison), then assaults against the
		# weakened garrison. A raid fleet targeting an owned/allied system is treated as a normal
		# reinforcement (falls through to the assault/merge path).
		var raid_fleets: Array = []
		var assault_fleets: Array = []
		for _f in fleets_here:
			if _f.is_raid and _f.owner_id != old_owner and not _are_allied(_f.owner_id, old_owner):
				raid_fleets.append(_f)
			else:
				assault_fleets.append(_f)
		if not raid_fleets.is_empty():
			_resolve_raids_at_system(system, raid_fleets)
		if assault_fleets.is_empty():
			continue
		fleets_here = assault_fleets

		var old_fighters = system.fighter_count
		var old_bombers = system.bomber_count
		var old_batteries = system.battery_count

		# FUT-38 Phase 5: carriers arriving with assault/reinforcement fleets. Carriers are
		# non-combatants (their cargo has already been unpacked into fighters/bombers); they only
		# survive under the post-combat owner (or an ally of it), and a change of ownership wipes
		# the previous owner's parked carriers.
		var arriving_carriers: Dictionary = {}  # owner_id -> carrier_count
		for _cf in fleets_here:
			if _cf.carrier_count > 0:
				arriving_carriers[_cf.owner_id] = arriving_carriers.get(_cf.owner_id, 0) + _cf.carrier_count

		var merged = Combat.merge_fleets_by_owner(fleets_here)

		# Phase 4 — Allied garrison: fleets from allied players land without fighting.
		# FUT-31 Phase 2: track contributions before adding so losses can be attributed.
		var allied_garrison: Dictionary = {}  # ally_id -> {fighters, bombers}
		if old_owner >= 0:
			for ally_id in _get_ally_ids(old_owner):
				if merged.has(ally_id):
					allied_garrison[ally_id] = {
						"fighters": merged[ally_id]["fighters"],
						"bombers":  merged[ally_id]["bombers"]
					}
					system.fighter_count += merged[ally_id]["fighters"]
					system.bomber_count  += merged[ally_id]["bombers"]
					# FUT-47: an ally's fleet landing on your system becomes YOUR garrison — a gift of ships
					# (this is exactly the gift-fleet mechanism). Records trust from giver to recipient.
					_record_relation(ally_id, old_owner, "gift")
					merged.erase(ally_id)

		# Save reinforcement count for stage-0 defender display
		var reinforcement_fighters = 0
		var reinforcement_bombers  = 0
		if merged.has(old_owner):
			reinforcement_fighters = merged[old_owner]["fighters"]
			reinforcement_bombers  = merged[old_owner]["bombers"]

		# FUT-31 Phase 1: Merge allied attackers into combined groups before combat.
		# attacker_contributions[rep_id][pid] = {fighters, bombers} — for loss split + report.
		var attacker_contributions: Dictionary = {}
		var merged_for_combat: Dictionary = {}
		if merged.has(old_owner):
			merged_for_combat[old_owner] = merged[old_owner]
		for _atk_id in merged.keys():
			if _atk_id == old_owner:
				continue
			var _placed := false
			for _rep_id in attacker_contributions:
				if _are_allied(_atk_id, _rep_id):
					merged_for_combat[_rep_id]["fighters"] += merged[_atk_id]["fighters"]
					merged_for_combat[_rep_id]["bombers"]  += merged[_atk_id]["bombers"]
					# Update weighted morale in place
					var _wt: float = merged[_atk_id]["fighters"]
					var _n: float  = merged_for_combat[_rep_id].get("_morale_n", float(attacker_contributions[_rep_id].values()[0]["fighters"]))
					var _old_m: float = merged_for_combat[_rep_id]["fighter_morale"]
					merged_for_combat[_rep_id]["fighter_morale"] = (_old_m * _n + _wt * merged[_atk_id]["fighter_morale"]) / max(_n + _wt, 1.0)
					merged_for_combat[_rep_id]["_morale_n"] = _n + _wt
					# Combined group keeps every member's per-fleet segments → morale-ordered waves across allies
					merged_for_combat[_rep_id]["morale_segments"].append_array(merged[_atk_id].get("morale_segments", []))
					attacker_contributions[_rep_id][_atk_id] = {
						"fighters": merged[_atk_id]["fighters"], "bombers": merged[_atk_id]["bombers"] }
					_placed = true
					break
			if not _placed:
				merged_for_combat[_atk_id] = merged[_atk_id].duplicate()
				merged_for_combat[_atk_id]["morale_segments"] = merged[_atk_id].get("morale_segments", []).duplicate()  # own copy (we append allies onto it)
				merged_for_combat[_atk_id]["_morale_n"] = float(merged[_atk_id]["fighters"])
				attacker_contributions[_atk_id] = { _atk_id: {
					"fighters": merged[_atk_id]["fighters"], "bombers": merged[_atk_id]["bombers"] } }
		for _rep_id in merged_for_combat:
			merged_for_combat[_rep_id].erase("_morale_n")

		# Backward-compat flat list of all individual attackers
		var original_attacker_forces: Dictionary = {}
		for _rep_id in attacker_contributions:
			for _pid in attacker_contributions[_rep_id]:
				original_attacker_forces[_pid] = attacker_contributions[_rep_id][_pid]

		var eff_batteries = _get_effective_battery_count(system)
		var result = Combat.resolve_system_combat(system, merged_for_combat, eff_batteries)

		# Track rebel state before modifying (used for extra reconquest penalty)
		var was_rebel: bool = system.is_rebel

		# Combat-report suspense (SP/hotseat): snapshot the star's pre-combat look so the map does not spoil
		# this battle's outcome before the player reaches its report.
		if _network_backend == null and not server_mode:
			_report_pre_snapshots[system.system_id] = {
				"owner": old_owner, "fighters": old_fighters, "bombers": old_bombers, "is_rebel": was_rebel}

		# Apply results to system
		system.owner_id = result["winner"]
		# FUT-31: If the winner is a combined-attacker representative, award system to top contributor.
		if result["winner"] >= 0 and attacker_contributions.has(result["winner"]):
			var _grp: Dictionary = attacker_contributions[result["winner"]]
			if _grp.size() > 1:
				var _best_pid: int = result["winner"]
				var _best_score := -1.0
				for _pid in _grp:
					var _score: float = _grp[_pid]["fighters"] + _grp[_pid]["bombers"] * 1.5
					if _score > _best_score or (_score == _best_score and _pid < _best_pid):
						_best_score = _score
						_best_pid   = _pid
				system.owner_id = _best_pid
		system.fighter_count = result["remaining_fighters"]
		system.bomber_count = result["remaining_bombers"]

		# FUT-47: record hostile acts against a PLAYER defender (old_owner) in the relations ledger.
		# Every attacker scores an "attack"; the one who actually took the system (owner changed on a
		# conquest) scores a "conquest" instead — which counts the attack AND the system taken, so no
		# double-count. Neutral/rebel defenders (old_owner < 0) are filtered inside _record_relation.
		if old_owner >= 0:
			var _conqueror: int = system.owner_id if (result["conquest_occurred"] and system.owner_id != old_owner) else -1
			for _atk_pid in original_attacker_forces:
				_record_relation(_atk_pid, old_owner, "conquest" if _atk_pid == _conqueror else "attack")

		# FUT-38 Phase 5: resolve carrier survival now that the post-combat owner is final.
		# Ownership change destroys the previous owner's parked carriers (defenceless once the
		# system falls); surviving carriers belong to the new owner or its allies. Track losses for the report.
		var _carriers_lost := 0
		if old_owner != system.owner_id:
			_carriers_lost += system.carrier_count  # parked defender carriers wiped when the system falls
			system.carrier_count = 0
		for _cid in arriving_carriers:
			if _cid == system.owner_id or _are_allied(_cid, system.owner_id):
				system.carrier_count += arriving_carriers[_cid]
			else:
				_carriers_lost += arriving_carriers[_cid]  # arriving carriers of a non-holder are lost too

		# Apply conquest penalty (FUT-08) — only for player-owned systems (PR-11)
		var conquest_production_loss: int = 0
		if result["conquest_occurred"] and result["winner"] >= 0:
			system.apply_conquest_penalty()
			conquest_production_loss += ShipTypes.CONQUEST_PRODUCTION_LOSS
			# Batteries take 50% damage on conquest
			if system.battery_count > 0:
				system.battery_count = system.battery_count / 2  # Integer division rounds down
			system.set_production_mode(StarSystem.ProductionMode.FIGHTERS)
			system.rebellion_protected_until_turn = -1  # new owner doesn't inherit the old one's immunity

		# Extra penalty for reconquering a rebel system (RB-14)
		# Rebel systems are neutral so conquest_occurred is false (PR-11),
		# but reconquest should cost the full -2 (base + war damage).
		if was_rebel and result["winner"] >= 0:
			system.apply_conquest_penalty()
			system.apply_rebel_reconquest_penalty()
			conquest_production_loss += ShipTypes.CONQUEST_PRODUCTION_LOSS + 1
			system.set_production_mode(StarSystem.ProductionMode.FIGHTERS)
			# Putting the revolt down by force shields the system from another rebellion for a while
			system.rebellion_protected_until_turn = current_turn + ShipTypes.REBELLION_PROTECTION_TURNS

		# Apply production damage from bombers (FUT-12)
		if result["production_damage"] > 0:
			system.apply_production_damage(result["production_damage"])

		# Apply battery losses from bomber precision strikes
		if result.get("battery_losses", 0) > 0:
			system.battery_count = max(0, system.battery_count - result["battery_losses"])

		system.update_visuals()

		# FUT-35: Contested conquest — small immediate bounty (25%) on PvP takeover
		if result["conquest_occurred"] and result["winner"] >= 0 and old_owner >= 0 \
				and _contested_system_ids.has(system.system_id):
			var _sid_key := str(system.system_id)
			_contested_pvp_happened[_sid_key] = true
			var _univ_f := _count_universe_fighters()
			var _imm_f: int = maxi(ShipTypes.CONTESTED_BOUNTY_FIGHTER_MIN,
				int(float(_univ_f) * ShipTypes.CONTESTED_BOUNTY_FIGHTER_FRACTION
					* ShipTypes.CONTESTED_CONQUEST_BOUNTY_FRACTION))
			system.fighter_count += _imm_f
			system.update_visuals()
			_game_logger.log_contested_conquest_bounty(current_turn, system.system_id,
				result["winner"], _imm_f, 0)
			# Store for report display (consumed in _build_per_stage_report below)
			_contested_imm_bounty_cache[str(system.system_id)] = _imm_f

		# Build per-stage combat reports
		var stages = result["stages"]
		# Track all players involved across stages (for information continuity)
		var cumulative_involved: Array[int] = []
		if old_owner >= 0:
			cumulative_involved.append(old_owner)

		for stage_idx in range(stages.size()):
			var stage = stages[stage_idx]
			var is_last_stage = (stage_idx == stages.size() - 1)

			# Defender for first stage uses original system forces + reinforcements
			var def_fighters = stage["defender_fighters"]
			var def_bombers = stage["defender_bombers"]
			if stage_idx == 0:
				def_fighters = old_fighters + reinforcement_fighters
				def_bombers = old_bombers + reinforcement_bombers

			var report_data = {
				"system_name": system.system_name,
				"system_id": system_id,
				"attacker_id": stage["attacker_id"],
				"defender_id": stage["defender_id"],
				"winner_id": stage["stage_winner"],
				# SC-24: who holds the star AFTER this stage. Not the same as `winner_id` in two cases,
				# which is exactly why the territorial tally needs its own field: with a combined attack
				# (AL-57) the star goes to the top CONTRIBUTOR rather than to the group's representative,
				# and only the last stage ends at the star's real owner. Read here because ownership —
				# including that reassignment — is already final by this point.
				"new_owner_id": system.owner_id if is_last_stage else stage["stage_winner"],
				"defender_name": _get_owner_name(stage["defender_id"], was_rebel),
				# SC-21: a rebel garrison is neutral by owner id — the flag is what lets the balance
				# tell a put-down revolt from the conquest of an unowned star.
				"defender_is_rebel": was_rebel,
				"defender_fighters": def_fighters,
				"defender_bombers": def_bombers,
				"defender_fighter_losses": stage["defender_fighter_losses"],
				"defender_bomber_losses": stage["defender_bomber_losses"],
				"attacker_name": _get_owner_name(stage["attacker_id"]),
				"attacker_fighters": stage["attacker_fighters"],
				"attacker_bombers": stage["attacker_bombers"],
				"attacker_fighter_losses": stage["attacker_fighter_losses"],
				"attacker_bomber_losses": stage["attacker_bomber_losses"],
				"attacker_fighter_morale": stage["attacker_fighter_morale"],
				"battery_fighter_kills": stage["battery_fighter_kills"],
				"battery_bomber_kills": stage["battery_bomber_kills"],
				"winner_name": _get_owner_name(stage["stage_winner"], was_rebel),
				"remaining_fighters": stage["remaining_fighters"],
				"remaining_bombers": stage["remaining_bombers"],
				"carriers_lost": _carriers_lost if is_last_stage else 0,  # FUT-38: carriers destroyed in this battle
				"batteries_before": stage["batteries_before"],
				"batteries_after": system.battery_count if is_last_stage else stage["batteries_after"],
				"production_damage": result["production_damage"] if is_last_stage else 0,
				"battery_losses": result.get("battery_losses", 0) if is_last_stage else 0,
				"conquest_occurred": result["conquest_occurred"] if is_last_stage else false,
				"ownership_changed": result.get("ownership_changed", false) if is_last_stage else false,
				"conquest_production_loss": conquest_production_loss if is_last_stage else 0,
				"eff_batteries": eff_batteries,
				"combat_rounds": stage.get("combat_rounds", 0),
				"production_rate": system.production_rate,
				"contested_imm_bounty_fighters": _contested_imm_bounty_cache.get(str(system_id), 0) if is_last_stage else 0,
			}

			# FUT-31: combined_attackers — per-player losses for merged attacker groups
			var _stage_atk_id: int = stage["attacker_id"]
			if attacker_contributions.has(_stage_atk_id):
				var _grp_c: Dictionary = attacker_contributions[_stage_atk_id]
				if _grp_c.size() > 1:
					var _tot_f := 0
					var _tot_b := 0
					for _pid in _grp_c:
						_tot_f += _grp_c[_pid]["fighters"]
						_tot_b += _grp_c[_pid]["bombers"]
					var _atk_fl: int = stage["attacker_fighter_losses"]
					var _atk_bl: int = stage["attacker_bomber_losses"]
					var _combined_atk: Array = []
					var _rem_fl := _atk_fl
					var _rem_bl := _atk_bl
					var _pid_list: Array = _grp_c.keys()
					for _ci in range(_pid_list.size()):
						var _pid: int = _pid_list[_ci]
						if _ci == _pid_list.size() - 1:
							_combined_atk.append({"player_id": _pid,
								"fighters": _grp_c[_pid]["fighters"], "bombers": _grp_c[_pid]["bombers"],
								"fighter_losses": _rem_fl, "bomber_losses": _rem_bl})
						else:
							var _pfl := roundi(float(_atk_fl) * _grp_c[_pid]["fighters"] / max(_tot_f, 1))
							var _pbl := roundi(float(_atk_bl) * _grp_c[_pid]["bombers"]  / max(_tot_b, 1))
							_pfl = min(_pfl, _rem_fl)
							_pbl = min(_pbl, _rem_bl)
							_combined_atk.append({"player_id": _pid,
								"fighters": _grp_c[_pid]["fighters"], "bombers": _grp_c[_pid]["bombers"],
								"fighter_losses": _pfl, "bomber_losses": _pbl})
							_rem_fl -= _pfl
							_rem_bl -= _pbl
					report_data["combined_attackers"] = _combined_atk
					var _atk_name_parts: Array[String] = []
					for _pid in _pid_list:
						_atk_name_parts.append(_get_owner_name(_pid))
					report_data["attacker_name"] = " + ".join(_atk_name_parts)

			# FUT-31: combined_defenders — per-player losses split between owner and garrison
			if stage_idx == 0 and not allied_garrison.is_empty() and old_owner >= 0:
				var _def_tot_f: int = old_fighters
				var _def_tot_b: int = old_bombers
				for _gid in allied_garrison:
					_def_tot_f += allied_garrison[_gid]["fighters"]
					_def_tot_b += allied_garrison[_gid]["bombers"]
				var _def_fl: int = stage["defender_fighter_losses"]
				var _def_bl: int = stage["defender_bomber_losses"]
				var _combined_def: Array = []
				var _def_pids: Array[int] = [old_owner]
				for _gid in allied_garrison:
					_def_pids.append(_gid)
				var _rem_dfl := _def_fl
				var _rem_dbl := _def_bl
				for _ci in range(_def_pids.size()):
					var _pid: int = _def_pids[_ci]
					var _pid_f: int = old_fighters if _pid == old_owner else (allied_garrison[_pid]["fighters"] as int)
					var _pid_b: int = old_bombers  if _pid == old_owner else (allied_garrison[_pid]["bombers"]  as int)
					if _ci == _def_pids.size() - 1:
						_combined_def.append({"player_id": _pid,
							"fighters": _pid_f, "bombers": _pid_b,
							"fighter_losses": _rem_dfl, "bomber_losses": _rem_dbl})
					else:
						var _pfl := roundi(float(_def_fl) * _pid_f / max(_def_tot_f, 1))
						var _pbl := roundi(float(_def_bl) * _pid_b / max(_def_tot_b, 1))
						_pfl = min(_pfl, _rem_dfl)
						_pbl = min(_pbl, _rem_dbl)
						_combined_def.append({"player_id": _pid,
							"fighters": _pid_f, "bombers": _pid_b,
							"fighter_losses": _pfl, "bomber_losses": _pbl})
						_rem_dfl -= _pfl
						_rem_dbl -= _pbl
				report_data["combined_defenders"] = _combined_def
				var _def_name_parts: Array[String] = []
				for _pid in _def_pids:
					_def_name_parts.append(_get_owner_name(_pid, was_rebel))
				report_data["defender_name"] = " + ".join(_def_name_parts)

			# FUT-32: log this combat stage
			_game_logger.log_combat_stage(report_data, current_turn)

			# Add this stage's attacker and all combined-group members to cumulative tracking
			if _stage_atk_id >= 0:
				if attacker_contributions.has(_stage_atk_id):
					for _pid in attacker_contributions[_stage_atk_id]:
						if _pid not in cumulative_involved:
							cumulative_involved.append(_pid)
				elif _stage_atk_id not in cumulative_involved:
					cumulative_involved.append(_stage_atk_id)
			if stage["defender_id"] >= 0 and stage["defender_id"] not in cumulative_involved:
				cumulative_involved.append(stage["defender_id"])

			# All players involved so far receive the report (information continuity).
			# FUT-34: for marauder attacks, also include any other player whose scan range
			# covers the target system (they can observe the battle via FoW).
			var _report_recipients: Array[int] = cumulative_involved.duplicate()
			if _stage_atk_id == ShipTypes.MARAUDER_OWNER_ID:
				for _p in players:
					if _p.id in _report_recipients or _is_player_eliminated(_p.id):
						continue
					if _player_can_see_system(_p.id, system):
						_report_recipients.append(_p.id)
			for player_id in _report_recipients:
				if not pending_combat_reports.has(player_id):
					pending_combat_reports[player_id] = []
				pending_combat_reports[player_id].append(report_data)

		# Update combat intel in memory for all involved players
		var all_involved: Array[int] = []
		if old_owner >= 0:
			all_involved.append(old_owner)
		for involved_id in original_attacker_forces.keys():
			if involved_id not in all_involved:
				all_involved.append(involved_id)
		# FUT-31: allied garrison contributors also need combat intel update
		for _gid in allied_garrison:
			if _gid not in all_involved:
				all_involved.append(_gid)

		for player_id in all_involved:
			if not system_memory.has(player_id):
				system_memory[player_id] = {}
			system_memory[player_id][system_id] = {
				"owner_id": system.owner_id,
				"fighter_count": system.fighter_count,
				"bomber_count": system.bomber_count,
				"battery_count": system.battery_count,
				"has_batteries": system.battery_count > 0,
				"seen_turn": current_turn,
			}

	# 5. Check shield breaks after combat
	_check_shield_breaks()

	# FUT-48 §4.4: this round's reports are complete — tally losses/kills for every human whose
	# reports were just built (hotseat has more than one). Idempotent per (player, turn).
	if not server_mode:
		for _pid in pending_combat_reports:
			_accumulate_combat_stats(int(_pid), pending_combat_reports[_pid], current_turn)


## Process shield activation progress. Called at start of _process_turn_end.
func _process_shield_activations() -> void:
	var completed: Array = []
	var remaining: Array = []

	for act in shield_activations:
		act["progress"] += 1
		# Update progress on endpoints (system or station)
		_set_shield_activate_progress(act["system_a"], act["progress"])
		_set_shield_activate_progress(act["system_b"], act["progress"])

		if act["progress"] >= ShipTypes.SHIELD_ACTIVATE_TIME:
			completed.append(act)
		else:
			remaining.append(act)

	shield_activations = remaining

	for act in completed:
		# Add to active shield lines
		shield_lines.append({
			"system_a": act["system_a"],
			"system_b": act["system_b"],
			"owner_id": act["owner_id"]
		})
		# Reset endpoints
		_reset_shield_activate_endpoint(act["system_a"])
		_reset_shield_activate_endpoint(act["system_b"])


## Set shield activation progress on a system or station endpoint
func _set_shield_activate_progress(entity_id: int, progress: int) -> void:
	if _is_station_id(entity_id):
		var idx = _find_station_by_id(entity_id - ShipTypes.STATION_ID_OFFSET)
		if idx >= 0:
			stations[idx]["shield_activate_progress"] = progress
	else:
		if entity_id >= 0 and entity_id < systems.size():
			systems[entity_id].shield_activate_progress = progress


## Reset a shield activation endpoint (system -> FIGHTERS mode, station -> clear flag)
func _reset_shield_activate_endpoint(entity_id: int) -> void:
	if _is_station_id(entity_id):
		var idx = _find_station_by_id(entity_id - ShipTypes.STATION_ID_OFFSET)
		if idx >= 0:
			stations[idx]["shield_activating"] = false
			stations[idx]["shield_activate_progress"] = 0
	else:
		if entity_id >= 0 and entity_id < systems.size():
			systems[entity_id].set_production_mode(StarSystem.ProductionMode.FIGHTERS)


## Flip a patrol fleet to its next leg and recalculate arrival_turn.
## Outbound (A->W): on arrival at waypoint, switch to inbound (W->A).
## Inbound  (W->A): on arrival at home,    switch to outbound (A->W).
## departure_turn is set to current_turn so the fleet re-enters transit next turn.
func _requeue_patrol_fleet(fleet: Fleet) -> void:
	var home_pos: Vector2
	var dist: float
	if fleet.outbound:
		# Arriving at waypoint -> start inbound leg
		var home_id := fleet.source_system_id
		home_pos = _get_entity_world_pos(home_id)
		dist = fleet.waypoint.distance_to(home_pos) if home_pos != Vector2.ZERO else 1.0
		fleet.source_system_id = -1
		fleet.target_system_id = home_id
		fleet.outbound = false
	else:
		# Arriving at home -> start outbound leg
		var home_id := fleet.target_system_id
		home_pos = _get_entity_world_pos(home_id)
		dist = home_pos.distance_to(fleet.waypoint) if home_pos != Vector2.ZERO else 1.0
		fleet.source_system_id = home_id
		fleet.target_system_id = -1
		fleet.outbound = true
	if not fleet.outbound:
		# Just arrived at waypoint (flipped outbound->inbound): 1-turn layover
		fleet.departure_turn = current_turn + 1
	else:
		# Just arrived home (flipped inbound->outbound): depart immediately
		fleet.departure_turn = current_turn
	fleet.arrival_turn = fleet.departure_turn + fleet.get_travel_time(dist)


## Returns the interpolated world position of a fleet at a given turn.
func _get_fleet_pos_at_turn(fleet: Fleet, at_turn: int) -> Vector2:
	var src_pos: Vector2
	var tgt_pos: Vector2
	if fleet.is_patrol:
		if fleet.outbound:
			src_pos = _get_entity_world_pos(fleet.source_system_id)
			tgt_pos = fleet.waypoint
		else:
			src_pos = fleet.waypoint
			tgt_pos = _get_entity_world_pos(fleet.target_system_id)
	elif fleet.is_intercept:
		src_pos = _get_entity_world_pos(fleet.source_system_id)
		tgt_pos = fleet.intercept_point
	elif fleet.is_reload:
		src_pos = _get_entity_world_pos(fleet.source_system_id)
		tgt_pos = fleet.waypoint
	elif fleet.is_parked:
		# FUT-38: fly source -> waypoint; the clamp below pins it at the waypoint once holding.
		src_pos = _get_entity_world_pos(fleet.source_system_id)
		if src_pos == Vector2.ZERO and fleet.spawn_position != Vector2.ZERO:
			src_pos = fleet.spawn_position  # re-parked carrier flies from its old hold point
		tgt_pos = fleet.waypoint
	else:
		src_pos = _get_entity_world_pos(fleet.source_system_id)
		tgt_pos = _get_entity_world_pos(fleet.target_system_id)
	if src_pos == Vector2.ZERO:
		return Vector2.ZERO
	var total := float(fleet.arrival_turn - fleet.departure_turn)
	var p := clampf(float(at_turn - fleet.departure_turn) / total, 0.0, 1.0) if total > 0.0 else 1.0
	return src_pos.lerp(tgt_pos, p)


## Resolve free-space intercept combat (EF-20).
## The intercept fleet engages every enemy fleet within INTERCEPT_RADIUS of its
## intercept_point at the intercept turn.  The intercept fleet is always destroyed.
func _resolve_intercept_combat(intercept: Fleet, all_fleets: Array[Fleet]) -> void:
	var intercept_turn := current_turn + 1  # turn increments after _process_turn_end
	var loc := intercept.intercept_point
	var loc_label := "Deep Space (%.0f, %.0f)" % [loc.x, loc.y]

	# Register persistent marker — removed when its combat report is closed
	var marker := {"pos": loc, "owner_id": intercept.owner_id}
	_pending_intercept_markers.append(marker)

	var had_contact := false

	for target in all_fleets:
		if target.owner_id == intercept.owner_id:
			continue
		if _are_allied(intercept.owner_id, target.owner_id):
			continue  # Phase 2 — allied fleets cannot be intercepted
		if target.is_intercept and target.has_arrived(intercept_turn):
			continue  # other intercept fleet arriving same turn — skip
		# Segment-based detection: check if the path the target flies THIS turn
		# passes through the intercept circle (not just its endpoint position).
		var tgt_prev := _get_fleet_pos_at_turn(target, intercept_turn - 1)
		var tgt_curr := _get_fleet_pos_at_turn(target, intercept_turn)
		if tgt_curr == Vector2.ZERO:
			continue
		# If prev is unknown (just departed), use current position as point check
		var seg_dist: float
		if tgt_prev == Vector2.ZERO or tgt_prev == tgt_curr:
			seg_dist = loc.distance_to(tgt_curr)
		else:
			seg_dist = _point_to_segment_distance(loc, tgt_prev, tgt_curr)
		if seg_dist > ShipTypes.INTERCEPT_RADIUS:
			continue

		had_contact = true

		# FUT-38 CR-04/CR-05: a carrier never fights. When a carrier fleet is intercepted only its
		# escort fighters defend (with their travel-morale penalty); carried fighters, bombers and the
		# carrier itself stay out of the fight. If the escort loses, the carrier + all cargo are
		# destroyed and any surviving escort flies on as a normal fleet; if the escort wins, the
		# whole carrier fleet continues with its escort reduced to the survivors.
		var carrier_killed := false
		var killed_cargo_f := 0
		var killed_cargo_b := 0
		var killed_carriers := 0
		var def_fighters_engaged := target.fighter_count
		var def_bombers_engaged := target.bomber_count
		# defender_bonus is a linear multiplier on defender power (1.0 = neutral, as in normal
		# free-space intercepts). For a carrier the escort fights with its travel-morale penalty,
		# applied here as the defender-power multiplier.
		var def_bonus := 1.0
		if target.carrier_count > 0:
			if target.is_parked:
				# FUT-38 parked carrier: its cargo fighters scramble to defend at a malus, no defender
				# bonus, no escort concept. Bomber cargo does not defend (no air superiority).
				def_fighters_engaged = target.fighter_count
				def_bombers_engaged = 0
				def_bonus = ShipTypes.CARRIER_SCRAMBLE_DEFENSE
			else:
				var escort: int = clampi(target.escort_fighter_count, 0, target.fighter_count)
				def_fighters_engaged = escort
				def_bombers_engaged = 0
				def_bonus = target.get_escort_morale()

		# Engage — no defender bonus in free space, no batteries
		var result = Combat.resolve_combat(
			intercept.fighter_count, intercept.bomber_count, intercept.owner_id,
			def_fighters_engaged, def_bombers_engaged, target.owner_id,
			0, intercept.get_fighter_morale(), def_bonus)

		if target.carrier_count > 0:
			if target.is_parked:
				# FUT-38 parked carrier: its cargo IS the defence. If it holds (owner wins with
				# survivors) it keeps holding with reduced cargo; otherwise total loss (carrier + all
				# cargo — the "Totalverlust" design point, no survivors fly on).
				var surviving_cargo: int = result.remaining_fighters
				if result.winner_id == target.owner_id and surviving_cargo > 0:
					target.fighter_count = surviving_cargo
					# bombers survive (did not fight); carrier_count + is_parked unchanged -> keeps holding
				else:
					carrier_killed = true
					killed_cargo_f = target.fighter_count
					killed_cargo_b = target.bomber_count
					killed_carriers = target.carrier_count
					target.fighter_count = 0
					target.bomber_count = 0
					target.carrier_count = 0
					target.is_parked = false
			else:
				var escort: int = clampi(target.escort_fighter_count, 0, target.fighter_count)
				var carried_f: int = target.fighter_count - escort
				var surviving_escort: int = result.remaining_fighters
				if result.winner_id == target.owner_id and surviving_escort > 0:
					# Escort held — carrier + cargo continue, escort reduced to survivors.
					target.fighter_count = carried_f + surviving_escort
					target.escort_fighter_count = surviving_escort
					# bomber_count and carrier_count unchanged
				else:
					# Escort lost (or absent) — carrier + all cargo destroyed; surviving escort flies
					# on as a plain fleet (no carrier, no cargo).
					carrier_killed = true
					killed_cargo_f = carried_f
					killed_cargo_b = target.bomber_count
					killed_carriers = target.carrier_count
					target.fighter_count = surviving_escort
					target.bomber_count = 0
					target.carrier_count = 0
					target.escort_fighter_count = 0
		else:
			target.fighter_count = result.remaining_fighters
			target.bomber_count  = result.remaining_bombers

		var report_data := {
			"system_name": loc_label,
			"system_id": -1,
			"report_position": loc,
			"is_intercept_report": true,
			"intercept_pos_x": loc.x,
			"intercept_pos_y": loc.y,
			"intercept_owner_id": intercept.owner_id,
			"attacker_id": intercept.owner_id,
			"defender_id": target.owner_id,
			"winner_id": result.winner_id,
			"defender_name": _get_owner_name(target.owner_id),
			"defender_fighters": result.remaining_fighters + result.defender_fighter_losses,
			"defender_bombers": result.remaining_bombers + result.defender_bomber_losses,
			"defender_fighter_losses": result.defender_fighter_losses,
			"defender_bomber_losses": result.defender_bomber_losses,
			"attacker_name": _get_owner_name(intercept.owner_id),
			"attacker_fighters": intercept.fighter_count,
			"attacker_bombers": intercept.bomber_count,
			"attacker_fighter_losses": result.attacker_fighter_losses,
			"attacker_bomber_losses": result.attacker_bomber_losses,
			"attacker_fighter_morale": intercept.get_fighter_morale(),
			"battery_fighter_kills": 0,
			"battery_bomber_kills": 0,
			"winner_name": _get_owner_name(result.winner_id),
			"remaining_fighters": result.remaining_fighters,
			"remaining_bombers": result.remaining_bombers,
			"batteries_before": 0,
			"batteries_after": 0,
			"production_damage": 0,
			"conquest_occurred": false,
			"conquest_production_loss": 0,
			"carrier_killed": carrier_killed,
			"carrier_cargo_f": killed_cargo_f,
			"carrier_cargo_b": killed_cargo_b,
			"carriers_destroyed": killed_carriers,
			# EF-20: the intercept fleet is expended whatever the outcome. Whatever survived the
			# fight dies with it, and `attacker_*_losses` only covers the fight — so an interceptor
			# who WON with survivors had those ships disappear uncounted and unmentioned. Same shape
			# as SS-38's survivors lost with a destroyed station, so the balance already knows how to
			# read it (SC-17).
			"survivors_lost_fighters": maxi(0, intercept.fighter_count - result.attacker_fighter_losses),
			"survivors_lost_bombers": maxi(0, intercept.bomber_count - result.attacker_bomber_losses),
		}
		for pid in [intercept.owner_id, target.owner_id]:
			if pid < 0:
				continue
			if not pending_combat_reports.has(pid):
				pending_combat_reports[pid] = []
			pending_combat_reports[pid].append(report_data)

	# Always generate a report for the intercept fleet owner (even on no contact)
	if not had_contact:
		var no_contact_report := {
			"system_name": loc_label,
			"system_id": -1,
			"report_position": loc,
			"is_intercept_report": true,
			"intercept_pos_x": loc.x,
			"intercept_pos_y": loc.y,
			"intercept_owner_id": intercept.owner_id,
			"is_no_contact": true,
			"attacker_name": _get_owner_name(intercept.owner_id),
			"attacker_fighters": intercept.fighter_count,
			"attacker_bombers": intercept.bomber_count,
		}
		if not pending_combat_reports.has(intercept.owner_id):
			pending_combat_reports[intercept.owner_id] = []
		pending_combat_reports[intercept.owner_id].append(no_contact_report)


## Apply shield attrition to a fleet that is about to arrive.
## Checks all enemy shield lines the fleet's path crosses.
func _apply_shield_attrition(fleet: Fleet) -> void:
	var source_pos: Vector2
	var target_pos: Vector2
	if fleet.is_intercept:
		# Intercept: source system -> free-space intercept point
		source_pos = _get_entity_world_pos(fleet.source_system_id)
		target_pos = fleet.intercept_point
	elif fleet.spawn_position != Vector2.ZERO and fleet.source_system_id < 0:
		# Marauder fleet: spawn_position -> target system (no source system)
		source_pos = fleet.spawn_position
		target_pos = _get_entity_world_pos(fleet.target_system_id)
	elif fleet.source_system_id < 0:
		# Inbound patrol: waypoint -> home system
		source_pos = fleet.waypoint
		target_pos = _get_entity_world_pos(fleet.target_system_id)
	elif fleet.target_system_id < 0:
		# Outbound patrol: home system -> waypoint
		source_pos = _get_entity_world_pos(fleet.source_system_id)
		target_pos = fleet.waypoint
	else:
		source_pos = _get_entity_world_pos(fleet.source_system_id)
		target_pos = _get_entity_world_pos(fleet.target_system_id)

	# #61: a fleet can cross several lines in one leg — accumulate and emit ONE report per side at
	# the end, rather than one per line. Losses are tracked PER LINE OWNER as well: crediting every
	# owner with the whole total would count the same kills twice when two players' lines are crossed.
	var tot_lost_f := 0
	var tot_lost_b := 0
	var per_owner: Dictionary = {}   # owner_id -> {f, b, pos}
	var line_owners: Array[int] = []
	var cross_pos := Vector2.ZERO

	for line in shield_lines:
		if line["owner_id"] == fleet.owner_id:
			continue  # Own shields don't affect own fleets
		if _are_allied(fleet.owner_id, line["owner_id"]):
			continue  # Phase 2 — allied shield lines are passable

		var pos_a = _get_entity_world_pos(line["system_a"])
		var pos_b = _get_entity_world_pos(line["system_b"])
		if pos_a == Vector2.ZERO or pos_b == Vector2.ZERO:
			continue

		if Combat.segments_intersect(source_pos, target_pos, pos_a, pos_b):
			var distance = pos_a.distance_to(pos_b)
			var bat_a = _get_entity_battery_count(line["system_a"])
			var bat_b = _get_entity_battery_count(line["system_b"])
			var effect = Combat.calculate_shield_effect(
				bat_a, bat_b,
				distance, fleet.fighter_count, fleet.bomber_count
			)

			# Snapshot before applying losses (FUT-33 logging)
			var f_before := fleet.fighter_count
			var b_before := fleet.bomber_count

			# Apply blockade: blocked ships are lost
			if effect["fighter_blocked"]:
				fleet.fighter_count = 0
			else:
				fleet.fighter_count = max(0, fleet.fighter_count - effect["fighter_losses"])

			if effect["bomber_blocked"]:
				fleet.bomber_count = 0
			else:
				fleet.bomber_count = max(0, fleet.bomber_count - effect["bomber_losses"])

			# FUT-33: log shield crossing
			_game_logger.log_shield_crossing(
				current_turn, fleet.owner_id,
				line["system_a"], line["system_b"], line["owner_id"],
				bat_a, bat_b, effect,
				f_before, b_before,
				fleet.fighter_count, fleet.bomber_count,
				fleet.is_intercept
			)

			var line_lost_f := f_before - fleet.fighter_count
			var line_lost_b := b_before - fleet.bomber_count
			tot_lost_f += line_lost_f
			tot_lost_b += line_lost_b
			var lo: int = line["owner_id"]
			if not (lo in line_owners):
				line_owners.append(lo)
				per_owner[lo] = {"f": 0, "b": 0, "pos": (pos_a + pos_b) * 0.5}
			per_owner[lo]["f"] += line_lost_f
			per_owner[lo]["b"] += line_lost_b
			if cross_pos == Vector2.ZERO:
				cross_pos = (pos_a + pos_b) * 0.5

			# Fleet destroyed - will be dropped when checking total ships
			if fleet.fighter_count <= 0 and fleet.bomber_count <= 0:
				break

	# A crossing is worth reporting even when it cost nothing: "they came through untouched" is
	# exactly as informative as a kill, to both sides.
	if not line_owners.is_empty():
		_create_shield_loss_report(fleet, tot_lost_f, tot_lost_b, line_owners, cross_pos)
		for lo in line_owners:
			_create_shield_crossing_report(fleet, lo, per_owner[lo])


## #61: a fleet wiped out by a shield line used to vanish without a word — no report, no hint; the
## player only ever noticed that it never arrived. Every caller drops the fleet once fighters and
## bombers are both gone, so a carrier riding along is lost with it and has to be named too.
## Delivered to the fleet's owner (the shield's owner is deliberately NOT told — see SC-19).
func _create_shield_loss_report(fleet: Fleet, lost_f: int, lost_b: int,
		line_owners: Array[int], cross_pos: Vector2) -> void:
	if fleet.owner_id < 0:
		return  # marauders have no inbox
	var destroyed: bool = fleet.fighter_count <= 0 and fleet.bomber_count <= 0
	var owner_names: Array[String] = []
	for oid in line_owners:
		owner_names.append(_get_owner_name(oid))
	var report := {
		"is_shield_loss": true,
		"system_name": _get_entity_display_name(fleet.target_system_id),
		"system_id": -1,
		# Scalar coordinates, not a Vector2: reports travel as JSON in multiplayer, where a Vector2
		# survives only as a string.
		"report_pos_x": cross_pos.x,
		"report_pos_y": cross_pos.y,
		"fleet_owner_id": fleet.owner_id,
		"shield_owner_name": " + ".join(owner_names) if not owner_names.is_empty() else "?",
		# SC-21: the names alone cannot be attributed to an opponent. Adds nothing the report does
		# not already say — it names these owners in words.
		"shield_owner_ids": line_owners.duplicate(),
		"lost_fighters": lost_f,
		"lost_bombers": lost_b,
		"lost_carriers": fleet.carrier_count if destroyed else 0,
		"fleet_destroyed": destroyed,
		"survivor_fighters": fleet.fighter_count,
		"survivor_bombers": fleet.bomber_count,
	}
	if not pending_combat_reports.has(fleet.owner_id):
		pending_combat_reports[fleet.owner_id] = []
	pending_combat_reports[fleet.owner_id].append(report)


## #61: the shield owner's side of the same event. A line is a barrier AND a sensor, so its owner
## learns that something crossed and what it cost the crosser — that is what makes the report
## symmetric. Deliberately WITHOUT the crosser's destination: you detect a crossing, not a flight
## plan, and handing over the target would turn every shield into a forward-looking spy network.
func _create_shield_crossing_report(fleet: Fleet, owner_id: int, tally: Dictionary) -> void:
	if owner_id < 0:
		return
	var report := {
		"is_shield_crossing": true,
		"system_name": "",
		"system_id": -1,
		"report_pos_x": (tally["pos"] as Vector2).x,
		"report_pos_y": (tally["pos"] as Vector2).y,
		"shield_owner_id": owner_id,
		"crosser_name": _get_owner_name(fleet.owner_id),
		"crosser_id": fleet.owner_id,   # SC-21: same information as crosser_name, in attributable form
		"killed_fighters": int(tally["f"]),
		"killed_bombers": int(tally["b"]),
		# A carrier only dies with the fleet, so it is a kill for this line exactly when the fleet
		# did not survive the crossing at all.
		"killed_carriers": fleet.carrier_count if (fleet.fighter_count <= 0 and fleet.bomber_count <= 0) else 0,
		"crosser_destroyed": fleet.fighter_count <= 0 and fleet.bomber_count <= 0,
		"survivor_fighters": fleet.fighter_count,
		"survivor_bombers": fleet.bomber_count,
	}
	if not pending_combat_reports.has(owner_id):
		pending_combat_reports[owner_id] = []
	pending_combat_reports[owner_id].append(report)


func _process_rebellions() -> void:
	# Compute multi-factor power score per active (non-eliminated) player
	var active_players: int = 0
	var system_counts: Dictionary = {}  # player_id -> count
	var combat_power: Dictionary = {}   # player_id -> fighter equivalents
	var production_total: Dictionary = {}  # player_id -> sum of production_rate
	for i in range(player_count):
		if not _is_player_eliminated(i):
			active_players += 1
			system_counts[i] = 0
			combat_power[i] = 0.0
			production_total[i] = 0.0

	if active_players == 0:
		return

	# Sum systems, garrison combat power, and production per player
	for system in systems:
		if system.owner_id >= 0 and system_counts.has(system.owner_id):
			system_counts[system.owner_id] += 1
			combat_power[system.owner_id] += system.fighter_count + system.bomber_count * (ShipTypes.BOMBER_ATTACK / ShipTypes.FIGHTER_ATTACK)
			production_total[system.owner_id] += system.production_rate

	# Add fleet combat power
	for fleet in fleets_in_transit:
		if combat_power.has(fleet.owner_id):
			combat_power[fleet.owner_id] += fleet.fighter_count + fleet.bomber_count * (ShipTypes.BOMBER_ATTACK / ShipTypes.FIGHTER_ATTACK)

	# Add station garrison combat power
	for station in stations:
		if station["operative"] and combat_power.has(station["owner_id"]):
			combat_power[station["owner_id"]] += station["fighter_count"] + station["bomber_count"] * (ShipTypes.BOMBER_ATTACK / ShipTypes.FIGHTER_ATTACK)

	# Compute weighted power scores
	var power_scores: Dictionary = {}  # player_id -> power
	var total_power: float = 0.0
	for pid in system_counts:
		var power: float = (
			system_counts[pid] * ShipTypes.REBELLION_DOMINANCE_WEIGHT_SYSTEMS
			+ combat_power[pid] * ShipTypes.REBELLION_DOMINANCE_WEIGHT_COMBAT
			+ production_total[pid] * ShipTypes.REBELLION_DOMINANCE_WEIGHT_PRODUCTION
		)
		power_scores[pid] = power
		total_power += power

	var avg_power: float = total_power / float(active_players)

	for player_id in system_counts:
		# FUT-49 §7.8 / Stufe 3c: the BLOC is what is measured, not the individual. Two allies at 1.29 each
		# used to hold far more than any single player could without a star rising — an alliance was a
		# revolt-avoidance tool. Worse, the denominator made it active rather than merely blind: a large
		# partner raises the average and LOWERS your dominance, so joining a giant made you SAFER.
		# Now the threshold is checked against the bloc's combined power, while the RISK each member
		# carries is weighted by its share of that bloc — the giant bears the load, the minnow feels it
		# without being torn apart for someone else's size.
		if avg_power <= 0.0:
			continue
		var power_ratio: float = _revolt_pressure(player_id, power_scores, avg_power)
		if power_ratio <= ShipTypes.REBELLION_DOMINANCE_FACTOR:
			continue
		var dominance_excess: float = power_ratio - ShipTypes.REBELLION_DOMINANCE_FACTOR
		var rebellion_chance: float = dominance_excess * ShipTypes.REBELLION_CHANCE_PER_DOMINANCE
		var defection_fraction: float = clamp(dominance_excess * ShipTypes.REBELLION_DEFECTION_FACTOR, 0.0, ShipTypes.REBELLION_DEFECTION_MAX)
		var count: int = system_counts[player_id]

		for system in systems:
			if system.owner_id != player_id:
				continue
			# Home systems are immune
			if system.system_id == players[player_id].home_system_id:
				continue
			# Systems with max batteries are immune, lower levels reduce chance
			if system.battery_count >= ShipTypes.MAX_BATTERIES:
				continue
			# Last system is immune (prevent indirect elimination via rebellion)
			if count <= 1:
				continue
			# Recently suppressed/reconquered systems are immune for a while (no repeat revolts)
			if current_turn < system.rebellion_protected_until_turn:
				continue

			# Batteries below max reduce rebellion chance proportionally.
			# Larger systems (higher production_rate) rebel more easily than small ones.
			var avg_production: float = production_total[player_id] / float(count) if count > 0 else 1.0
			var size_factor: float = system.production_rate / avg_production if avg_production > 0.0 else 1.0
			var battery_reduction: float = float(system.battery_count) / float(ShipTypes.MAX_BATTERIES)
			var effective_chance: float = rebellion_chance * size_factor * (1.0 - battery_reduction)
			if randf() < effective_chance:
				# Garrison fighters defect proportional to dominance (bombers stay loyal)
				var defectors: int = int(floor(system.fighter_count * defection_fraction))
				var rebel_fighters: int = system.production_rate * ShipTypes.REBELLION_STRENGTH_FACTOR + defectors
				var garrison_f: int = system.fighter_count - defectors
				var garrison_b: int = system.bomber_count

				# No defender bonus: rebels are locals, no home-field disadvantage
				var combat_result = Combat.resolve_combat(
					rebel_fighters, 0, -1,
					garrison_f, garrison_b, player_id,
					0, 1.0, 1.0
				)

				system.fighter_count = combat_result.remaining_fighters
				system.bomber_count = combat_result.remaining_bombers
				system.owner_id = combat_result.winner_id

				# RB-22: mutual annihilation is a DRAW — the revolt was put down at the cost of the
				# entire garrison. `resolve_combat` now returns the DEFENDER for a draw, so the star
				# simply stays with its owner (empty) and falls into the "repelled" branch below,
				# including its rebellion-protection window. The flag is only for the report, which
				# must not call this a normal victory: nobody is left standing.
				var rebellion_draw: bool = combat_result.winner_id == player_id \
					and combat_result.remaining_fighters + combat_result.remaining_bombers == 0
				var reb_carriers_lost := 0  # FUT-38
				if combat_result.winner_id != player_id:
					# Rebels won — system becomes neutral; its parked carriers are lost (defenceless, FUT-38)
					reb_carriers_lost = system.carrier_count
					system.carrier_count = 0
					system.is_rebel = true
					system.rebel_production_decay = 0
					system.set_production_mode(StarSystem.ProductionMode.FIGHTERS)
				else:
					# Garrison repelled the revolt — shield it from another rebellion for a while
					system.rebellion_protected_until_turn = current_turn + ShipTypes.REBELLION_PROTECTION_TURNS

				system.update_visuals()

				# Update FoW memory so player sees known garrison after rebellion
				if not system_memory.has(player_id):
					system_memory[player_id] = {}
				system_memory[player_id][system.system_id] = {
					"owner_id": system.owner_id,
					"fighter_count": combat_result.remaining_fighters,
					"bomber_count": combat_result.remaining_bombers,
					"battery_count": system.battery_count,
					"has_batteries": system.battery_count > 0,
					"seen_turn": current_turn,
				}

				# Build rebellion report (garrison_f/b already reflect post-defection numbers)
				var report_data = {
					"system_name": system.system_name,
					"system_id": system.system_id,
					"is_rebellion": true,
					"defender_id": player_id,   # FUT-48 §4.4
					"defender_name": players[player_id].player_name,
					"defender_fighters": garrison_f,
					"defender_bombers": garrison_b,
					"defender_fighter_losses": garrison_f - (combat_result.remaining_fighters if combat_result.winner_id == player_id else 0),
					"defender_bomber_losses": garrison_b - (combat_result.remaining_bombers if combat_result.winner_id == player_id else 0),
					"attacker_name": "Rebels",
					"attacker_fighters": rebel_fighters,  # includes defectors
					# SC-23: how many of those were the garrison's OWN fighters an instant earlier.
					# Without it the balance cannot tell a revolt's two halves apart — the locals who
					# rose up (never yours) from the deserters (yours until this turn).
					"rebellion_defectors": defectors,
					"attacker_bombers": 0,
					"attacker_fighter_losses": rebel_fighters - (combat_result.remaining_fighters if combat_result.winner_id == -1 else 0),
					"attacker_bomber_losses": 0,
					"attacker_fighter_morale": 1.0,
					"battery_fighter_kills": 0,
					"battery_bomber_kills": 0,
					"winner_name": "Rebels" if combat_result.winner_id != player_id else players[player_id].player_name,
					"rebellion_draw": rebellion_draw,   # RB-22: nobody survived — the owner keeps it
					"new_owner_id": system.owner_id,     # SC-24: -1 once the rebels hold the star
					"remaining_fighters": combat_result.remaining_fighters,
					"remaining_bombers": combat_result.remaining_bombers,
					"carriers_lost": reb_carriers_lost,
					"batteries_before": 0,
					"batteries_after": 0,
					"production_damage": 0,
					"conquest_occurred": false
				}

				if not pending_combat_reports.has(player_id):
					pending_combat_reports[player_id] = []
				pending_combat_reports[player_id].append(report_data)

				# FUT-32: log rebellion event
				_game_logger.log_combat_stage(report_data, current_turn)

	# Check shield breaks after rebellions
	_check_shield_breaks()


## FUT-34: Spawn marauder attacks and manage held systems.
func _process_marauders() -> void:
	# Phase 1: track which systems marauders currently hold; increment hold counter.
	# Systems no longer owned by marauders (reconquered) are removed from tracking.
	var currently_held: Array[int] = []
	for sys in systems:
		if sys.owner_id == ShipTypes.MARAUDER_OWNER_ID:
			currently_held.append(sys.system_id)

	for sid_key in _marauder_held_systems.keys().duplicate():
		var sid: int = int(sid_key)
		if sid not in currently_held:
			_marauder_held_systems.erase(sid_key)  # reconquered
			continue
		_marauder_held_systems[sid_key] = int(_marauder_held_systems[sid_key]) + 1
		if int(_marauder_held_systems[sid_key]) >= ShipTypes.MARAUDER_HOLD_TURNS:
			# Marauders abandon the system — revert to neutral
			var sys = _find_system_node(sid)
			if sys:
				sys.owner_id = -1
				sys.fighter_count = 0
				sys.bomber_count = 0
				sys.is_rebel = false
				sys.update_visuals()
			_game_logger.log_marauder_abandoned(current_turn, sid, int(_marauder_held_systems[sid_key]))
			_marauder_held_systems.erase(sid_key)

	# Register any newly captured marauder systems
	for sys in systems:
		if sys.owner_id == ShipTypes.MARAUDER_OWNER_ID:
			var key := str(sys.system_id)
			if not _marauder_held_systems.has(key):
				_marauder_held_systems[key] = 0

	# Phase 2: spawn a new raid if it's time
	if current_turn < _next_marauder_turn:
		return

	# Find player-owned systems as raid targets
	var targets: Array[StarSystem] = []
	for sys in systems:
		if sys.owner_id >= 0 and not _is_player_eliminated(sys.owner_id):
			targets.append(sys)
	if targets.is_empty():
		return

	var target: StarSystem = targets.pick_random()

	# Marauder strength: fraction of total fighters currently in the universe.
	# Counts garrison + in-transit (own fleets only, excludes marauders themselves).
	var universe_fighters: int = 0
	for sys in systems:
		universe_fighters += sys.fighter_count + sys.bomber_count
	for fleet in fleets_in_transit:
		if fleet.owner_id == ShipTypes.MARAUDER_OWNER_ID:
			continue
		universe_fighters += fleet.fighter_count + fleet.bomber_count
	var marauder_fighters: int = max(ShipTypes.MARAUDER_MIN_FIGHTERS,
		int(float(universe_fighters) * ShipTypes.MARAUDER_UNIVERSE_FRACTION))

	# Spawn position: random direction from target, MARAUDER_SPAWN_DISTANCE away
	var angle: float = randf() * TAU
	var spawn_pos: Vector2 = target.position \
		+ Vector2(cos(angle), sin(angle)) * ShipTypes.MARAUDER_SPAWN_DISTANCE

	# Create the marauder fleet (source_system_id = -1: no home system)
	var dist: float = spawn_pos.distance_to(target.position)
	var raid_fleet := Fleet.new(ShipTypes.MARAUDER_OWNER_ID, marauder_fighters,
		-1, target.system_id, current_turn, dist)
	raid_fleet.spawn_position = spawn_pos
	fleets_in_transit.append(raid_fleet)

	# Schedule next raid: interval shrinks with turns, ±35% random jitter
	var turns_since_start: int = max(0, current_turn - ShipTypes.MARAUDER_FIRST_ATTACK_TURN)
	var base_interval: int = max(ShipTypes.MARAUDER_INTERVAL_MIN,
		ShipTypes.MARAUDER_INTERVAL_BASE - int(float(turns_since_start) * ShipTypes.MARAUDER_INTERVAL_SCALE))
	var jitter: int = int(float(base_interval) * ShipTypes.MARAUDER_INTERVAL_VARIANCE * randf_range(-1.0, 1.0))
	_next_marauder_turn = current_turn + max(ShipTypes.MARAUDER_INTERVAL_MIN, base_interval + jitter)

	_game_logger.log_marauder_spawned(current_turn, target.system_id, target.owner_id,
		marauder_fighters, universe_fighters, spawn_pos)

	# Global raid news: brief one-liner for all active players regardless of FoW.
	# Shown as a lightweight report entry (no combat detail, just the event notice).
	var _marauder_news := {
		"is_marauder_news": true,
		"system_name": target.system_name,
		"system_id":   target.system_id,
		"target_owner_name": _get_owner_name(target.owner_id),
		"fighters": marauder_fighters,
	}
	for _p in players:
		if _is_player_eliminated(_p.id):
			continue
		if not pending_combat_reports.has(_p.id):
			pending_combat_reports[_p.id] = []
		pending_combat_reports[_p.id].append(_marauder_news)


## Returns true if player_id's scan range currently reaches sys (FUT-34).
## Used to decide whether a player receives a marauder combat report.
func _player_can_see_system(player_id: int, sys: StarSystem) -> bool:
	for owned in systems:
		if owned.owner_id != player_id:
			continue
		if owned.position.distance_to(sys.position) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
			return true
	for station in stations:
		if station["owner_id"] != player_id or not station["operative"]:
			continue
		if (station["position"] as Vector2).distance_to(sys.position) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
			return true
	return false


## Returns total fighters + bombers across all garrison and in-transit fleets,
## excluding marauder fleets. Used for universe-fraction calculations.
func _count_universe_fighters() -> int:
	var total: int = 0
	for sys in systems:
		total += sys.fighter_count + sys.bomber_count
	for fleet in fleets_in_transit:
		if fleet.owner_id == ShipTypes.MARAUDER_OWNER_ID:
			continue
		total += fleet.fighter_count + fleet.bomber_count
	return total


## FUT-35: Designate CONTESTED_SYSTEM_COUNT neutral systems as contested at game start.
## Picks the most centrally reachable systems (minimum average distance to all players).
func _init_contested_systems() -> void:
	var player_home_ids: Array[int] = []
	for p in players:
		player_home_ids.append(p.home_system_id)

	# Score each non-home system by average distance to nearest system of each active player
	var scored: Array = []
	for sys in systems:
		if sys.system_id in player_home_ids:
			continue
		var total_dist: float = 0.0
		var reachable: int = 0
		for p in players:
			var min_d: float = INF
			for owned in systems:
				if owned.owner_id == p.id:
					min_d = minf(min_d, owned.position.distance_to(sys.position))
			if min_d < INF:
				total_dist += min_d
				reachable += 1
		if reachable >= 2:
			scored.append({"sid": sys.system_id, "avg": total_dist / reachable})

	# Pick from best 50% to add some variety, not always the exact same two
	scored.sort_custom(func(a, b): return a["avg"] < b["avg"])
	var pool_size: int = maxi(ShipTypes.CONTESTED_SYSTEM_COUNT, scored.size() / 2)
	var pool: Array = scored.slice(0, pool_size)
	pool.shuffle()

	for i in range(mini(ShipTypes.CONTESTED_SYSTEM_COUNT, pool.size())):
		_contested_system_ids.append(pool[i]["sid"])

	_next_contested_rotation_turn = current_turn + ShipTypes.CONTESTED_ROTATION_INTERVAL


## FUT-35: Tick double-prod counters, handle advance notice, and execute rotation + full bounty.
func _process_contested() -> void:
	# Tick double-production timers
	for sid_key in _contested_double_prod.keys().duplicate():
		_contested_double_prod[sid_key] = int(_contested_double_prod[sid_key]) - 1
		if int(_contested_double_prod[sid_key]) <= 0:
			_contested_double_prod.erase(sid_key)

	if _contested_system_ids.is_empty():
		return

	# Advance notice: 5 turns before rotation, announce which system loses and which gains
	var notice_turn := _next_contested_rotation_turn - ShipTypes.CONTESTED_ADVANCE_NOTICE_TURNS
	if current_turn == notice_turn and _contested_pending_remove < 0:
		# Pick which system to rotate out (random among current)
		_contested_pending_remove = _contested_system_ids[randi() % _contested_system_ids.size()]
		# Pick a central replacement (exclude current contested and home systems)
		_contested_pending_add = _pick_contested_replacement(_contested_system_ids)
		if _contested_pending_remove >= 0 or _contested_pending_add >= 0:
			var remove_sys := _find_system_node(_contested_pending_remove)
			var add_sys := _find_system_node(_contested_pending_add) if _contested_pending_add >= 0 else null
			var _notice := {
				"is_contested_notice": true,
				"system_name": remove_sys.system_name if remove_sys else "?",
				"system_id": _contested_pending_remove,
				"new_system_name": add_sys.system_name if add_sys else "?",
				"turns_until": ShipTypes.CONTESTED_ADVANCE_NOTICE_TURNS,
			}
			for _p in players:
				if _is_player_eliminated(_p.id): continue
				if not pending_combat_reports.has(_p.id): pending_combat_reports[_p.id] = []
				pending_combat_reports[_p.id].append(_notice)

	# Execute rotation
	if current_turn >= _next_contested_rotation_turn:
		var removed_id := _contested_pending_remove
		var added_id := _contested_pending_add

		# Award full bounty to holder of rotating-out system (if PvP happened)
		if removed_id >= 0:
			_try_award_rotation_bounty(removed_id)
			_contested_system_ids.erase(removed_id)
			_contested_pvp_happened.erase(str(removed_id))

		if added_id >= 0 and not _contested_system_ids.has(added_id):
			_contested_system_ids.append(added_id)

		_contested_pending_remove = -1
		_contested_pending_add = -1
		_next_contested_rotation_turn = current_turn + ShipTypes.CONTESTED_ROTATION_INTERVAL

		_game_logger.log_contested_rotation(current_turn, removed_id, added_id,
			_contested_system_ids.duplicate())

		# Announce rotation completion to all players
		var _rot_notice := {
			"is_contested_rotated": true,
			"system_ids": _contested_system_ids.duplicate(),
			"system_id": -1,
			"system_name": "",
		}
		for _p in players:
			if _is_player_eliminated(_p.id): continue
			if not pending_combat_reports.has(_p.id): pending_combat_reports[_p.id] = []
			pending_combat_reports[_p.id].append(_rot_notice)


## FUT-35: Award full rotation bounty to the holder of a contested system (if PvP happened).
func _try_award_rotation_bounty(system_id: int) -> void:
	var sys := _find_system_node(system_id)
	if sys == null or sys.owner_id < 0:
		return  # Neutral or marauder-held — no bounty
	if not _contested_pvp_happened.get(str(system_id), false):
		return  # No PvP conquest happened — no bounty

	var bounty := _roll_contested_full_bounty()
	sys.fighter_count += bounty["fighters"]
	sys.bomber_count  += bounty["bombers"]
	if bounty["batteries"] > 0:
		sys.battery_count = mini(sys.battery_count + bounty["batteries"], ShipTypes.MAX_BATTERIES)
	if bounty["double_prod_turns"] > 0:
		_contested_double_prod[str(system_id)] = bounty["double_prod_turns"]
	sys.update_visuals()

	_game_logger.log_contested_rotation_bounty(current_turn, system_id, sys.owner_id, bounty)

	# Notify all active players
	var sys_name := sys.system_name
	var winner_name := _get_owner_name(sys.owner_id)
	var _bounty_notice := {
		"is_contested_bounty": true,
		"system_name": sys_name,
		"system_id": system_id,
		"winner_name": winner_name,
		"fighters": bounty["fighters"],
		"bombers": bounty["bombers"],
		"batteries": bounty["batteries"],
		"double_prod_turns": bounty["double_prod_turns"],
	}
	for _p in players:
		if _is_player_eliminated(_p.id): continue
		if not pending_combat_reports.has(_p.id): pending_combat_reports[_p.id] = []
		pending_combat_reports[_p.id].append(_bounty_notice)


## FUT-35: Roll one of 4 bounty options with equal probability (universe-scaled).
func _roll_contested_full_bounty() -> Dictionary:
	var univ_f := _count_universe_fighters()
	var full_f: int = maxi(ShipTypes.CONTESTED_BOUNTY_FIGHTER_MIN,
		int(float(univ_f) * ShipTypes.CONTESTED_BOUNTY_FIGHTER_FRACTION))
	var full_b: int = maxi(ShipTypes.CONTESTED_BOUNTY_BOMBER_MIN,
		int(float(univ_f) * ShipTypes.CONTESTED_BOUNTY_BOMBER_FRACTION))
	var options := [
		{"fighters": full_f, "bombers": 0, "batteries": 0, "double_prod_turns": 0},
		{"fighters": 0, "bombers": full_b, "batteries": 0, "double_prod_turns": 0},
		{"fighters": 0, "bombers": 0, "batteries": ShipTypes.CONTESTED_BOUNTY_BATTERY, "double_prod_turns": 0},
		{"fighters": 0, "bombers": 0, "batteries": 0, "double_prod_turns": ShipTypes.CONTESTED_BOUNTY_DOUBLE_PROD_TURNS},
	]
	return options[randi() % options.size()].duplicate()


## FUT-35: Pick a replacement contested system — most centrally reachable, not already contested.
func _pick_contested_replacement(exclude_ids: Array[int]) -> int:
	var player_home_ids: Array[int] = []
	for p in players:
		player_home_ids.append(p.home_system_id)

	var scored: Array = []
	for sys in systems:
		if sys.system_id in exclude_ids or sys.system_id in player_home_ids:
			continue
		var total_dist: float = 0.0
		var reachable: int = 0
		for p in players:
			if _is_player_eliminated(p.id): continue
			var min_d: float = INF
			for owned in systems:
				if owned.owner_id == p.id:
					min_d = minf(min_d, owned.position.distance_to(sys.position))
			if min_d < INF:
				total_dist += min_d
				reachable += 1
		if reachable >= 2:
			scored.append({"sid": sys.system_id, "avg": total_dist / reachable})

	if scored.is_empty():
		return -1
	scored.sort_custom(func(a, b): return a["avg"] < b["avg"])
	var pool_size: int = maxi(1, scored.size() / 3)
	return scored[randi() % pool_size]["sid"]


# ── FUT-48: Statistik-Screen ───────────────────────────────────────────────────
#
# Stufe 1: aktueller Stand, keine Historie. Die Aufbereitung ist bewusst von der Darstellung
# getrennt (Muster _build_raid_report_text, #58) — _build_stats_snapshot() ist eine reine
# Funktion über den Spielzustand und deshalb headless prüfbar.
#
# ⚠️ Die einzige ernste Gefahr an diesem Screen ist ein FoW-Leck. Deshalb gilt hier eine harte
# Regel: über FREMDE Spieler wird ausschließlich `system_memory[player_id]` gelesen — nie die
# echten StarSystem-Knoten, nie der GameLogger. Alles, was der Screen über einen Gegner sagt,
# muss der Spieler selbst gesehen haben. `seen_turn` macht das Alter der Zahlen sichtbar,
# statt eine 20 Runden alte Aufklärung wie frische Information aussehen zu lassen.

## Baut die Kennzahlen für einen Spieler zusammen. Reine Datenfunktion, keine UI.
## `full_reveal` hebt den Nebel auf (Spielende / ausgeschiedener Spieler, FUT-48 §10.3) — dann
## dürfen die echten Werte fremder Spieler gelesen werden, vorher NIEMALS.
func _build_stats_snapshot(player_id: int, full_reveal: bool = false) -> Dictionary:
	var own := {"systems": 0, "production": 0, "fighters": 0, "bombers": 0, "carriers": 0,
		"batteries": 0, "stations": 0, "shield_lines": 0}
	var map_production := 0
	for sys in systems:
		map_production += sys.production_rate
		if sys.owner_id == player_id:
			own["systems"] += 1
			own["production"] += sys.production_rate
			own["fighters"] += sys.fighter_count
			own["bombers"] += sys.bomber_count
			own["carriers"] += sys.carrier_count
			own["batteries"] += sys.battery_count
	for st in stations:
		if st["owner_id"] == player_id and st["operative"]:
			own["stations"] += 1
			own["fighters"] += st["fighter_count"]
			own["bombers"] += st["bomber_count"]
	for line in shield_lines:
		if _get_entity_owner(line["system_a"]) == player_id:
			own["shield_lines"] += 1

	var transit := {"fleets": 0, "fighters": 0, "bombers": 0, "carriers": 0}
	for f in fleets_in_transit:
		if f.owner_id != player_id:
			continue
		transit["fleets"] += 1
		transit["fighters"] += f.fighter_count + f.escort_fighter_count
		transit["bombers"] += f.bomber_count
		transit["carriers"] += f.carrier_count

	return {
		"turn": current_turn,
		"player_id": player_id,
		"full_reveal": full_reveal,
		"own": own,
		"transit": transit,
		"map_production": map_production,
		"dominance": _server_dominance if (_network_backend != null and _server_dominance > -2.0) \
			else _get_player_dominance(player_id),
		"victory": _build_stats_victory(player_id, own["production"], map_production),
		"opponents": _build_stats_opponents(player_id, full_reveal),
		"combat": _stats_combat.get(player_id,
			{"losses_f": 0, "losses_b": 0, "losses_c": 0,
			"kills_f": 0, "kills_b": 0, "kills_c": 0}).duplicate(),
		"combat_foes": _stats_combat_foes.get(player_id, {}).duplicate(true),  # SC-21
		"territory": _stats_territory.get(player_id, {}).duplicate(true),      # SC-24
		"diplomacy": _build_stats_diplomacy(player_id, full_reveal),           # SC-28
		"players_left": _stats_players_left(),
	}


## SC-28: the diplomatic record. The engine has kept a relationship ledger since FUT-47 (attacks,
## systems taken, betrayals, gifts per player pair) — but it only ever went to the LLM prompt and into
## the save file. The human had no record at all: the AI remembers who broke faith in turn 19, the player
## has to remember it themselves. This chapter closes that asymmetry.
##
## FoW: AL-71 applies — `alliances` and `alliance_negotiations` are GLOBAL lists holding every pair in
## the game, so a viewer may only ever see rows they are part of. The same for the ledger: a row between
## two third parties would tell the player who fought whom out of sight. Only at `full_reveal` (game over)
## does the rest open up, exactly like the opponents chapter.
## Number of players still in the game — the denominator for "an even share would be …".
func _stats_players_left() -> int:
	var n := 0
	for pid in range(player_count):
		if not _is_player_eliminated(pid):
			n += 1
	return n


func _build_stats_diplomacy(player_id: int, full_reveal: bool) -> Dictionary:
	var pacts: Array = []
	for al in alliances:
		var pa: int = int(al.get("player_a", -1))
		var pb: int = int(al.get("player_b", -1))
		var mine: bool = (pa == player_id or pb == player_id)
		if not (mine or full_reveal):
			continue
		pacts.append({
			"mine": mine,
			"a": pa, "b": pb,
			"partner": (pb if pa == player_id else pa) if mine else -1,
			"formed_turn": int(al.get("formed_turn", -1)),
			"status": str(al.get("status", "")),
			"terminated_by": int(al.get("terminated_by", -1)),
			"termination_turn": int(al.get("termination_turn", -1)),
			"notice_rounds": int(al.get("notice_rounds", 0)),
			"expires_turn": int(al.get("expires_turn", -1)),
		})
	pacts.sort_custom(func(x, y): return int(x["formed_turn"]) < int(y["formed_turn"]))

	var offers: Array = []
	for neg in alliance_negotiations:
		var na: int = int(neg.get("player_a", -1))
		var nb: int = int(neg.get("player_b", -1))
		if not (na == player_id or nb == player_id or full_reveal):
			continue
		offers.append({
			"partner": (nb if na == player_id else na),
			"from_me": int(neg.get("last_modified_by", -1)) == player_id,
			"created_turn": int(neg.get("created_turn", -1)),
			"expires_turn": int(neg.get("expires_turn", -1)),
			"i_approved": player_id in neg.get("approved_by", []),
		})

	# The ledger, both directions, only for pairs the viewer is part of.
	var ledger: Dictionary = {}
	for row in _relations_to_array():
		var a: int = int(row.get("a", -1))
		var t: int = int(row.get("t", -1))
		var other := -1
		var key := ""
		if a == player_id:
			other = t; key = "by_me"
		elif t == player_id:
			other = a; key = "by_them"
		else:
			continue
		if other < 0:
			continue
		if not ledger.has(other):
			ledger[other] = {"by_me": {}, "by_them": {}}
		ledger[other][key] = {
			"attacks": int(row.get("attacks", 0)),
			"systems_taken": int(row.get("systems_taken", 0)),
			"betrayals": (row.get("betrayals", []) as Array).duplicate(),
			"gifts": int(row.get("gifts", 0)),
			"last_turn": int(row.get("last_turn", -1)),
		}
	return {"pacts": pacts, "offers": offers, "ledger": ledger,
		"bloc": _build_stats_bloc(player_id)}


## SC-28b: the aggregate strength of the pacts the viewer is IN. Deliberately expressed as SHARES, not as
## a "bloc dominance" ratio: a two-player bloc of perfectly average members would come out at 2.0 against a
## revolt threshold of 1.3 and read as alarming when nothing is unusual. A share needs no normalisation
## convention — "your bloc holds 58% of all power, an even split for 2 of 4 would be 50%" says it plainly.
##
## FoW: an ally's systems are unconditionally visible (see update_system_memory_for_player), so their exact
## strength is legitimately known. The denominator is the same total power that already backs the dominance
## number — the one omniscient value the game publishes (FUT-48 §2) — so this adds no new channel.
##
## ⚠ This used to end by saying rebellion counts INDIVIDUAL dominance only, and that a bloc share would
## imply a revolt risk that did not exist. FUT-49 stage 3c (V-08) closed that gap: revolts now measure the
## bloc, so the chapter shows the real pressure per member and the warning has been inverted rather than
## deleted — a big partner does not lower your risk any more, it raises it.
func _build_stats_bloc(player_id: int) -> Dictionary:
	# FUT-49 §8 Stufe 3d — the whole bloc, not just the direct partners. This collected only players with
	# a pact to the viewer, which was indistinguishable from the bloc while one alliance per player was
	# the rule; since 3a a chain (A-B, B-C) is reachable, and the old version would have shown A a
	# two-member bloc that leaves out C — understating exactly the concentration this chapter measures.
	var members: Array = _bloc_members(player_id)
	if members.size() < 2:
		return {}
	var power: Dictionary = {}
	var total_power: float = 0.0
	var active := 0
	for pid in range(player_count):
		if _is_player_eliminated(pid):
			continue
		active += 1
		var sys_count := 0
		var combat := 0.0
		var prod := 0
		for sys in systems:
			if sys.owner_id == pid:
				sys_count += 1
				combat += sys.fighter_count + sys.bomber_count * (ShipTypes.BOMBER_ATTACK / ShipTypes.FIGHTER_ATTACK)
				prod += sys.production_rate
		for fleet in fleets_in_transit:
			if fleet.owner_id == pid:
				combat += fleet.fighter_count + fleet.bomber_count * (ShipTypes.BOMBER_ATTACK / ShipTypes.FIGHTER_ATTACK)
		power[pid] = (sys_count * ShipTypes.REBELLION_DOMINANCE_WEIGHT_SYSTEMS
			+ combat * ShipTypes.REBELLION_DOMINANCE_WEIGHT_COMBAT
			+ prod * ShipTypes.REBELLION_DOMINANCE_WEIGHT_PRODUCTION)
		total_power += power[pid]

	var bloc_power: float = 0.0
	var sys_total := 0
	var prod_total := 0
	var f_total := 0
	var b_total := 0
	for pid in members:
		bloc_power += float(power.get(pid, 0.0))
		for sys in systems:
			if sys.owner_id == pid:
				sys_total += 1
				prod_total += sys.production_rate
				f_total += sys.fighter_count
				b_total += sys.bomber_count
	# V-08: the revolt check measures the BLOC (max of own dominance and the bloc term), so this shows the
	# pressure each member actually carries. Until stage 3c it showed individual dominance with a note
	# saying revolts ignore the bloc — true when it was written, and the exact opposite of the rule now.
	var avg_power: float = (total_power / float(active)) if active > 0 else 0.0
	var doms: Array = []
	for pid in members:
		doms.append({"pid": pid, "pressure": _revolt_pressure(pid, power, avg_power),
			"dominance": _get_player_dominance(pid)})
	return {
		"members": members,
		"systems": sys_total, "production": prod_total, "fighters": f_total, "bombers": b_total,
		"power_share": (bloc_power / total_power) if total_power > 0.0 else 0.0,
		"even_share": (float(members.size()) / float(active)) if active > 0 else 0.0,
		"players_left": active,   # same source as even_share — two sources drifted apart once
		"my_share_of_bloc": (float(power.get(player_id, 0.0)) / bloc_power) if bloc_power > 0.0 else 0.0,
		"dominances": doms,
	}


## Siegfortschritt. Bei dom60/dom75 ist der Sieg eine einzige Zahl — der eigene Produktionsanteil.
func _build_stats_victory(player_id: int, own_production: int, map_production: int) -> Dictionary:
	var out := {"mode": game_victory_condition, "threshold": 0.0, "share": 0.0,
		"allied_share": -1.0, "ally_id": -1, "players_left": 0}
	for pid in range(player_count):
		if not _is_player_eliminated(pid):
			out["players_left"] += 1
	if game_victory_condition == "conquest":
		return out
	out["threshold"] = AllianceRules.victory_share(game_victory_condition)  # ToDo #158 — one source
	if map_production > 0:
		out["share"] = float(own_production) / float(map_production)
	# FUT-44: the combined bar only counts while the alliance is INTACT (AL-23a exception) — showing
	# it during a notice period would promise a win that can no longer happen.
	if game_allied_victory:
		for pid in range(player_count):
			if pid != player_id and _alliance_intact(player_id, pid):
				var ally_prod := 0
				for sys in systems:
					if sys.owner_id == pid:
						ally_prod += sys.production_rate
				out["ally_id"] = pid
				if map_production > 0:
					out["allied_share"] = float(own_production + ally_prod) / float(map_production)
				break
	return out


## What this player legitimately knows about the others. Reads `system_memory` ONLY — see the
## header note. Entries whose counts were never observed stay `counts_known = false` instead of
## silently reporting 0, which would read as "they have nothing".
func _build_stats_opponents(player_id: int, full_reveal: bool) -> Array:
	var rows: Array = []
	var memory: Dictionary = system_memory.get(player_id, {})
	for pid in range(player_count):
		if pid == player_id:
			continue
		var row := {"player_id": pid, "name": _get_owner_name(pid), "eliminated": false,
			"systems": 0, "fighters": 0, "bombers": 0, "batteries": 0,
			"counts_known": false, "seen_turn": -1, "ally": _are_allied(player_id, pid)}
		if full_reveal:
			# Fog lifted (game over / eliminated viewer): the real values are legitimate now.
			row["eliminated"] = _is_player_eliminated(pid)
			row["counts_known"] = true
			row["seen_turn"] = current_turn
			for sys in systems:
				if sys.owner_id == pid:
					row["systems"] += 1
					row["fighters"] += sys.fighter_count
					row["bombers"] += sys.bomber_count
					row["batteries"] += sys.battery_count
			rows.append(row)
			continue
		for sid in memory:
			var mem: Dictionary = memory[sid]
			if int(mem.get("owner_id", -1)) != pid:
				continue
			row["systems"] += 1
			# fighter_count is the string "?" while a star's garrison has never been observed,
			# and battery_count is -1 for the same reason (FoW placeholders, not zero).
			var f = mem.get("fighter_count", "?")
			if typeof(f) != TYPE_STRING:
				row["counts_known"] = true
				row["fighters"] += int(f)
				row["bombers"] += int(mem.get("bomber_count", 0))
				var bat := int(mem.get("battery_count", -1))
				if bat > 0:
					row["batteries"] += bat
				row["seen_turn"] = maxi(row["seen_turn"], int(mem.get("seen_turn", -1)))
		rows.append(row)
	return rows


## FUT-48 Stufe 2 — Historie.
##
## Entsteht rein clientseitig aus den Zuständen, die der Client ohnehin hat: kein Protokoll-Bump,
## keine Serverarbeit. Pro Spieler getrennt (`_stats_history[player_id]`), weil im Hotseat sonst
## Spieler 2 die Kurve von Spieler 1 sähe — dieselbe Klasse Problem wie der Hotseat-Snapshot.
##
## Idempotent über (Spieler, Runde): die Funktion darf aus mehreren Pfaden aufgerufen werden
## (SP-FoW-Update, MP-State-Apply), ohne dass eine Runde doppelt in der Reihe landet.
##
## ⚠️ Lücken bleiben Lücken. Wer drei Runden nicht verbunden war — oder dessen Slot von der KI
## gespielt wurde — hat diese Runden nicht gesehen; die Reihe speichert deshalb Rundennummern und
## wird beim Zeichnen UNTERBROCHEN, nie interpoliert. Sonst behauptet der Screen Wissen, das der
## Spieler nie hatte.
func _record_stats_history() -> void:
	if server_mode or not game_started or game_ended:
		return
	if current_player < 0 or current_player >= player_count:
		return
	if not _stats_history.has(current_player):
		_stats_history[current_player] = []
	var series: Array = _stats_history[current_player]
	if not series.is_empty() and int(series[-1].get("turn", -1)) >= current_turn:
		return  # already recorded (or the turn went backwards on a restore) — never overwrite
	var snap := _build_stats_snapshot(current_player)
	var o: Dictionary = snap["own"]
	var t: Dictionary = snap["transit"]
	var entry := {
		"turn": current_turn,
		"systems": o["systems"],
		"production": o["production"],
		"map_production": snap["map_production"],
		"share": float(snap["victory"]["share"]),
		"garrison_f": o["fighters"], "garrison_b": o["bombers"], "garrison_c": o["carriers"],
		"transit_f": t["fighters"], "transit_b": t["bombers"], "transit_c": t["carriers"],
		"batteries": o["batteries"], "stations": o["stations"], "shield_lines": o["shield_lines"],
		"dominance": float(snap["dominance"]),
	}
	# SC-22: seed the running tally into every entry. _accumulate_combat_stats patches this turn's
	# entry afterwards, but ONLY when there were reports at all — so a round in which nobody fought
	# used to leave an entry without these keys, a hole in the middle of the series that any chart
	# reading them would fall into. Seeding makes them present by construction; the patch then just
	# corrects the round the reports belong to.
	var cb: Dictionary = snap["combat"]
	for k in cb:
		entry[k] = int(cb[k])
	series.append(entry)
	if series.size() > STATS_HISTORY_MAX:
		series.remove_at(0)


## FUT-48 — restore both statistics series from a SAVED state.
##
## They are client-local: `serialize()` writes them into the save, `serialize_for_player()` strips
## them so no server ever overwrites a client's numbers. _start_game_from_state() clears them along
## with every other per-game collection, and _apply_network_state() — written for the multiplayer
## state, which never carries them — cannot put them back. Without this, loading a game reset the
## whole balance to "no battles yet" and the history curve to a single point, although the numbers
## were sitting in the save file all along.
##
## Missing keys (a save older than FUT-48) yield empty series, which is the honest answer: those
## rounds were played before the statistics existed.
func _restore_stats_from_state(state: Dictionary) -> void:
	_stats_history = GameStateSerializer._deserialize_stats_history(state.get("stats_history", {}))
	_stats_combat = GameStateSerializer._deserialize_stats_combat(state.get("stats_combat", {}))
	_stats_combat_foes = GameStateSerializer._deserialize_stats_foes(state.get("stats_combat_foes", {}))
	_stats_territory = GameStateSerializer._deserialize_stats_territory(state.get("stats_territory", {}))
	_fill_history_counters()
	# _stats_combat_done stays empty on purpose: a save is written either mid-round (this round's
	# battles have not been tallied yet) or after the round wrap with `turn` already advanced, so
	# there is nothing to guard against — and a stale guard would SKIP a real round.
	#
	# SC-21: a save written before the per-opponent split existed carries totals but no breakdown.
	# Leaving it empty would print rows that visibly do not add up to the totals above them. Those
	# battles happened against SOMEONE the game no longer knows, which is exactly what the
	# unattributed bucket says — so the old total goes there in one piece.
	for pid in _stats_combat:
		var tot: Dictionary = _stats_combat[pid]
		var any := false
		for k in tot:
			any = any or int(tot[k]) != 0
		if any and (_stats_combat_foes.get(pid, {}) as Dictionary).is_empty():
			_stats_combat_foes[pid] = {ShipTypes.STATS_FOE_UNKNOWN: tot.duplicate()}


## SC-22: repair a history series recorded before the counters were seeded into every entry.
##
## Carrying the previous entry's totals forward is EXACT here, not a guess: an entry is missing them
## precisely when `_accumulate_combat_stats` never ran for that round, which happens precisely when
## the player received no combat report at all — i.e. when the tally did not move. A round the player
## missed entirely leaves no entry at all (an SC-11 turn gap), so it cannot be confused with this.
## Without the repair those rounds break the rate curve, which in that chart is reserved for "no
## battle fought yet" and would here be plain wrong.
func _fill_history_counters() -> void:
	var keys := ["losses_f", "losses_b", "losses_c", "kills_f", "kills_b", "kills_c"]
	for pid in _stats_history:
		var carried := {}
		for k in keys:
			carried[k] = 0
		for e in _stats_history[pid]:
			var entry: Dictionary = e
			for k in keys:
				if entry.has(k):
					carried[k] = int(entry[k])
				else:
					entry[k] = carried[k]


## FUT-48 §4.4 — cumulative losses and kills.
##
## The numbers exist in the combat reports but were never summed anywhere. They are attributed from
## the reports THIS player receives, which is also what keeps the tally honest under fog: you only
## ever count battles you were part of, and both sides' losses are already visible in the report you
## are shown. Nothing new is revealed.
##
## Idempotent over (player, turn), like _record_stats_history — SP builds reports inside
## _process_turn_end while MP receives them in a separate message, and neither path should have to
## know whether the other already ran.
func _accumulate_combat_stats(player_id: int, reports: Array, turn: int) -> void:
	if server_mode or player_id < 0:
		return
	if int(_stats_combat_done.get(player_id, -1)) >= turn:
		return
	_stats_combat_done[player_id] = turn
	if not _stats_combat.has(player_id):
		_stats_combat[player_id] = {"losses_f": 0, "losses_b": 0, "losses_c": 0,
			"kills_f": 0, "kills_b": 0, "kills_c": 0}
	if not _stats_combat_foes.has(player_id):
		_stats_combat_foes[player_id] = {}
	if not _stats_territory.has(player_id):
		_stats_territory[player_id] = {"taken": {}, "lost": {}}
	var tot: Dictionary = _stats_combat[player_id]
	var per_foe: Dictionary = _stats_combat_foes[player_id]
	for r in reports:
		var rep: Dictionary = r
		_accumulate_territory(rep, player_id)
		var d := _combat_stats_from_report(rep, player_id)
		var foe: int = int(d.get("foe", ShipTypes.STATS_FOE_UNKNOWN))
		d.erase("foe")   # SC-21: a bucket id, not a counter — never sum it
		var touched := false
		for k in d:
			tot[k] = int(tot.get(k, 0)) + int(d[k])
			touched = touched or int(d[k]) != 0
		# A report that cost nothing on either side (a crossing that missed, a notice) must not open
		# an opponent row — an all-zero line reads as a claim that there was a fight.
		if not touched:
			continue
		if not per_foe.has(foe):
			per_foe[foe] = {"losses_f": 0, "losses_b": 0, "losses_c": 0,
				"kills_f": 0, "kills_b": 0, "kills_c": 0}
		var row: Dictionary = per_foe[foe]
		for k in d:
			row[k] = int(row.get(k, 0)) + int(d[k])
	# The history entry for this turn was written when the state arrived, i.e. BEFORE the reports
	# were delivered. Patch it so the recorded totals match the turn they belong to.
	var series: Array = _stats_history.get(player_id, [])
	if not series.is_empty() and int(series[-1].get("turn", -1)) == turn:
		var e: Dictionary = series[-1]
		for k in tot:
			e[k] = tot[k]


## SC-24: the territorial side of one report — stars taken and stars lost, in the SC-21 buckets.
##
## One uniform rule: a star changed hands when `new_owner_id` differs from `defender_id`, the owner
## it had going into this stage. That single comparison covers every shape the reports come in — a
## conquest, a multi-stage battle where several attackers arrive in the same turn (each stage carries
## its own before/after), a marauder raid (owner id -2), and a revolt (owner -1 once the rebels hold
## it). Reports without the field — station fights, shield crossings, notices — are not about a star
## and are skipped by construction rather than by a list of exceptions that would need maintaining.
##
## Fog-honest for the same reason as the ship balance: you were in every battle you are counting.
func _accumulate_territory(rep: Dictionary, player_id: int) -> void:
	if not rep.has("new_owner_id"):
		return
	var before := int(rep.get("defender_id", -99))
	var after := int(rep["new_owner_id"])
	if before == after:
		return
	var terr: Dictionary = _stats_territory[player_id]
	if after == player_id:
		# Taken FROM whoever held it. A rebel garrison is neutral by owner id, so the star's own flag
		# decides whether this was a reconquest or the taking of an unowned star (SC-21's split).
		var from_bucket := ShipTypes.STATS_FOE_REBELS if rep.get("defender_is_rebel", false) \
			else before
		_bump(terr["taken"], from_bucket)
	elif before == player_id:
		# Lost TO whoever holds it now. A revolt hands the star to no owner id at all, so name the
		# rebels rather than "Neutral" — the star is in their hands, not simply unowned.
		var to_bucket := ShipTypes.STATS_FOE_REBELS if rep.get("is_rebellion", false) else after
		_bump(terr["lost"], to_bucket)


## +1 in a bucket, creating it on first use.
func _bump(counter: Dictionary, key: int) -> void:
	counter[key] = int(counter.get(key, 0)) + 1


## One report's contribution for `player_id`. Every number is cast through int(): reports travel as
## JSON in multiplayer, which turns them all into floats.
##
## SC-21: the returned dict also carries `foe` — the opponent this contribution is booked against.
## It is derived HERE, in the one function that already knows what kind of report this is and which
## side the player was on; a second function walking the same branches would drift from this one.
## The accumulator strips the key before summing the counters.
func _combat_stats_from_report(rep: Dictionary, player_id: int) -> Dictionary:
	var out := {"losses_f": 0, "losses_b": 0, "losses_c": 0,
		"kills_f": 0, "kills_b": 0, "kills_c": 0,
		"foe": ShipTypes.STATS_FOE_UNKNOWN}
	# Pure losses — these reports are only ever delivered to the player who lost the ships.
	if rep.get("is_station_loss", false):
		# Whoever destroyed that station is not in this report — the station was already gone when
		# the fleet arrived. Stays UNKNOWN rather than being guessed at.
		out["losses_f"] = int(rep.get("lost_fighters", 0))
		out["losses_b"] = int(rep.get("lost_bombers", 0))
		return out
	if rep.get("is_shield_crossing", false):
		if int(rep.get("shield_owner_id", -1)) == player_id:
			out["kills_f"] = int(rep.get("killed_fighters", 0))
			out["kills_b"] = int(rep.get("killed_bombers", 0))
			out["kills_c"] = int(rep.get("killed_carriers", 0))
			out["foe"] = int(rep.get("crosser_id", ShipTypes.STATS_FOE_UNKNOWN))
		return out
	if rep.get("is_shield_loss", false):
		if int(rep.get("fleet_owner_id", -1)) == player_id:
			out["losses_f"] = int(rep.get("lost_fighters", 0))
			out["losses_b"] = int(rep.get("lost_bombers", 0))
			out["losses_c"] = int(rep.get("lost_carriers", 0))
			# SL-16: one report covers the whole leg, so several lines of DIFFERENT owners can be
			# behind it. Only an unambiguous single owner is attributable.
			var _sids: Array = rep.get("shield_owner_ids", [])
			if _sids.size() == 1:
				out["foe"] = int(_sids[0])
		return out
	if rep.get("is_no_contact", false):
		# An intercept that met nobody has no opponent by definition.
		if int(rep.get("intercept_owner_id", -1)) == player_id:
			out["losses_f"] = int(rep.get("attacker_fighters", 0))
			out["losses_b"] = int(rep.get("attacker_bombers", 0))
		return out
	# Rebellion: the garrison owner is the defender, the rebels are the attacker — but a revolt is not
	# a battle against a foreign power. SC-23: the rebel force is a documented SUM of two parts,
	# `production_rate * REBELLION_STRENGTH_FACTOR` locals plus the garrison's own deserters, and the
	# books have to follow that split or a revolt reads as a victory.
	#   * every deserter is an own loss the moment they change sides. They leave the empire whether
	#     they later fall or hold the star, and nothing else counts them: `defender_fighters` in the
	#     report is already the number AFTER the defection, so without this they vanish silently.
	#   * of the fallen rebels only the locally raised share was ever an enemy. Shooting one's own
	#     deserters is not a kill — it would put the same ships on BOTH sides of the balance.
	# The share is exact in expectation, not per individual ship: combat does not record which half
	# of a mixed force a casualty came from. An old report without the field yields share 1.0, i.e.
	# exactly the previous behaviour.
	if rep.get("is_rebellion", false):
		if int(rep.get("defender_id", -1)) == player_id:
			var defectors := int(rep.get("rebellion_defectors", 0))
			var rebels := maxi(1, int(rep.get("attacker_fighters", 0)))
			var locals_share := clampf(1.0 - float(defectors) / float(rebels), 0.0, 1.0)
			out["losses_f"] = int(rep.get("defender_fighter_losses", 0)) + defectors
			out["losses_b"] = int(rep.get("defender_bomber_losses", 0))
			out["kills_f"] = roundi(float(rep.get("attacker_fighter_losses", 0)) * locals_share)
			out["kills_b"] = int(rep.get("attacker_bomber_losses", 0))
			out["foe"] = ShipTypes.STATS_FOE_REBELS
		return out
	if rep.get("is_raid", false):
		if int(rep.get("attacker_id", -1)) == player_id:
			out["losses_f"] = int(rep.get("raid_att_f_losses", 0))
			out["losses_b"] = int(rep.get("raid_att_b_losses", 0))
			out["kills_f"] = int(rep.get("raid_def_f_losses", 0))
			out["kills_b"] = int(rep.get("raid_def_b_losses", 0))
			out["foe"] = int(rep.get("defender_id", ShipTypes.STATS_FOE_UNKNOWN))
		elif int(rep.get("defender_id", -1)) == player_id:
			out["losses_f"] = int(rep.get("raid_def_f_losses", 0))
			out["losses_b"] = int(rep.get("raid_def_b_losses", 0))
			out["kills_f"] = int(rep.get("raid_att_f_losses", 0))
			out["kills_b"] = int(rep.get("raid_att_b_losses", 0))
			out["foe"] = int(rep.get("attacker_id", ShipTypes.STATS_FOE_UNKNOWN))
		return out
	# Notices carry no combat at all.
	if rep.get("is_marauder_news", false) or rep.get("is_contested_notice", false) \
			or rep.get("is_contested_rotated", false) or rep.get("is_contested_bounty", false):
		return out
	# Standard battle. With allied forces (AL-57/AL-58) the report carries a per-player breakdown —
	# using the group total there would credit one player with their ally's losses.
	var my_side := ""
	if int(rep.get("attacker_id", -2)) == player_id:
		my_side = "attacker"
	elif int(rep.get("defender_id", -2)) == player_id:
		my_side = "defender"
	var mine := _report_share(rep, "combined_attackers", player_id)
	var theirs := _report_share(rep, "combined_defenders", player_id)
	if my_side == "" and mine.is_empty() and theirs.is_empty():
		return out  # not a participant (e.g. an ally's copy of a battle it only watched)
	# Carrier casualties are reported SEPARATELY from the fighter/bomber losses and always belong to
	# the defending side: `carriers_lost` are parked carriers wiped when their system falls, and
	# `carrier_killed` is an intercepted carrier whose escort was breached — its cargo (CR-05) never
	# fought, so it is not part of defender_*_losses either and has to be added here.
	var def_c := int(rep.get("carriers_lost", 0))
	var def_cargo_f := 0
	var def_cargo_b := 0
	if rep.get("carrier_killed", false):
		def_c += maxi(1, int(rep.get("carriers_destroyed", 1)))
		def_cargo_f = int(rep.get("carrier_cargo_f", 0))
		def_cargo_b = int(rep.get("carrier_cargo_b", 0))
	# SC-21: whoever stood on the other side. A rebel garrison is neutral by owner id, so without the
	# report's own flag a put-down revolt would book against "Neutral" — the star's real defender was
	# the revolt (the report says "Rebels" in words for the same reason).
	if not mine.is_empty() or my_side == "attacker":
		out["foe"] = ShipTypes.STATS_FOE_REBELS if rep.get("defender_is_rebel", false) \
			else int(rep.get("defender_id", ShipTypes.STATS_FOE_UNKNOWN))
	else:
		# An allied attack books against the group's representative — the report attributes the
		# attacking group to one id, and that is the id the defender was shown.
		out["foe"] = int(rep.get("attacker_id", ShipTypes.STATS_FOE_UNKNOWN))
	if not mine.is_empty() or my_side == "attacker":
		out["losses_f"] = mine.get("f", int(rep.get("attacker_fighter_losses", 0)))
		out["losses_b"] = mine.get("b", int(rep.get("attacker_bomber_losses", 0)))
		# SS-38: taking a station destroys it, and the attacker's surviving ships go down with it.
		# Those are real losses that no *_losses field covers.
		out["losses_f"] += int(rep.get("survivors_lost_fighters", 0))
		out["losses_b"] += int(rep.get("survivors_lost_bombers", 0))
		out["kills_f"] = int(rep.get("defender_fighter_losses", 0)) + def_cargo_f
		out["kills_b"] = int(rep.get("defender_bomber_losses", 0)) + def_cargo_b
		out["kills_c"] = def_c
	else:
		out["losses_f"] = theirs.get("f", int(rep.get("defender_fighter_losses", 0))) + def_cargo_f
		out["losses_b"] = theirs.get("b", int(rep.get("defender_bomber_losses", 0))) + def_cargo_b
		out["losses_c"] = def_c
		out["kills_f"] = int(rep.get("attacker_fighter_losses", 0))
		out["kills_b"] = int(rep.get("attacker_bomber_losses", 0))
	return out


## This player's own row out of a FUT-31 per-player breakdown, or {} when there is none.
func _report_share(rep: Dictionary, key: String, player_id: int) -> Dictionary:
	if not rep.has(key):
		return {}
	for entry in rep[key]:
		if int((entry as Dictionary).get("player_id", -1)) == player_id:
			return {"f": int(entry.get("fighter_losses", 0)), "b": int(entry.get("bomber_losses", 0))}
	return {}


## Draws the history chapter: four stacked mini-charts sharing one turn axis.
## Connected to the chart Control's `draw` signal — main.gd owns the drawing, like the map overlays.
func _draw_stats_history(c: Control) -> void:
	var series: Array = _stats_history.get(current_player, [])
	var font := ThemeDB.fallback_font
	if series.size() < 2:
		c.draw_string(font, Vector2(4, 20), _t("stats_history_empty"),
			HORIZONTAL_ALIGNMENT_LEFT, -1, _stats_chart_fs(STATS_CHART_TITLE_FS), Color(0.7, 0.7, 0.7))
		return
	var lay := _stats_chart_layout(c, series)
	var plot_w: float = lay["plot_w"]
	var plot_h: float = lay["plot_h"]
	var pad_l: float = lay["pad_l"]
	var pad_t: float = lay["pad_t"]
	var gap: float = lay["gap"]
	var t_first: int = lay["t_first"]
	var t_last: int = lay["t_last"]
	var span: int = lay["span"]

	var col := players[current_player].color if current_player < players.size() else Color(0.6, 0.8, 1.0)
	_draw_stats_series(c, series, "share", Rect2(pad_l, pad_t, plot_w, plot_h),
		t_first, span, col, _t("stats_chart_share"), true,
		float(_stats_victory_threshold()), font)
	_draw_stats_series(c, series, "production", Rect2(pad_l, pad_t + plot_h + gap, plot_w, plot_h),
		t_first, span, col, _t("stats_chart_production"), false, -1.0, font)
	_draw_stats_series(c, series, "garrison_f", Rect2(pad_l, pad_t + 2.0 * (plot_h + gap), plot_w, plot_h),
		t_first, span, col, _t("stats_chart_forces"), false, -1.0, font)
	# SC-22: the exchange rate is DERIVED from the two cumulative counters, not stored — one number
	# that would have to be kept in step with them everywhere they are patched. The 1.0 marker is the
	# whole point of the chart: above it the fighting is paying for itself, below it it is not.
	var last_top: float = pad_t + 3.0 * (plot_h + gap)
	_draw_stats_series(c, series, "", Rect2(pad_l, last_top, plot_w, plot_h),
		t_first, span, col, _t("stats_chart_ratio"), false, 1.0, font,
		func(e: Dictionary) -> float: return _stats_entry_ratio(e))
	# Turn axis, once, under the bottom chart — all four share it.
	var axis_col := Color(0.6, 0.6, 0.65)
	c.draw_string(font, Vector2(pad_l, last_top + plot_h + 12.0), _t("stats_turn") % t_first,
		HORIZONTAL_ALIGNMENT_LEFT, -1, _stats_chart_fs(STATS_CHART_AXIS_FS), axis_col)
	var last_txt := _t("stats_turn") % t_last
	var last_w := font.get_string_size(last_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, _stats_chart_fs(STATS_CHART_AXIS_FS)).x
	c.draw_string(font, Vector2(pad_l + plot_w - last_w, last_top + plot_h + 12.0),
		last_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, _stats_chart_fs(STATS_CHART_AXIS_FS), axis_col)

	# SC-25: the read-out crosshair. Drawn LAST so it sits above the curves, and once for all four
	# charts because they share the turn axis — picking a round is one gesture, not four.
	var sel := _stats_chart_selection_index(series)
	if sel >= 0:
		# Bright enough to stand out where it lands ON a plot's own frame line — the first recorded
		# round sits exactly on the left edge — and wide enough to survive the canvas scaling (SC-25b).
		var sx := DrawScale.snap(c, _stats_x_for_turn(int(series[sel]["turn"]), lay))
		c.draw_line(Vector2(sx, pad_t), Vector2(sx, last_top + plot_h),
			Color(1.0, 1.0, 1.0, 0.55), DrawScale.w(c, 1.5))
		var tag := _t("stats_turn") % int(series[sel]["turn"])
		var tag_w := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, _stats_chart_fs(STATS_CHART_AXIS_FS)).x
		# Keep the label inside the plot when the pick sits at the right edge.
		var tx := minf(sx + 3.0, pad_l + plot_w - tag_w)
		c.draw_string(font, Vector2(tx, pad_t - 2.0), tag,
			HORIZONTAL_ALIGNMENT_LEFT, -1, _stats_chart_fs(STATS_CHART_AXIS_FS), Color(1.0, 1.0, 1.0, 0.75))


## SC-25: chart geometry, computed in ONE place. The draw pass and the hit test have to agree on it
## down to the pixel — deriving the same numbers twice is how a read-out ends up one round off.
func _stats_chart_layout(c: Control, series: Array) -> Dictionary:
	var pad_l := 4.0
	var pad_r := 44.0          # room for the right-hand max label
	var pad_t := 14.0          # the first chart's title sits ABOVE its frame and would be clipped
	var gap := 20.0            # vertical room for the next chart's title
	var t_first := int(series[0]["turn"]) if not series.is_empty() else 0
	var t_last := int(series[-1]["turn"]) if not series.is_empty() else 0
	return {
		"pad_l": pad_l, "pad_r": pad_r, "pad_t": pad_t, "gap": gap,
		"plot_w": maxf(10.0, c.size.x - pad_l - pad_r),
		"plot_h": maxf(10.0, (c.size.y - pad_t - 14.0 - 3.0 * gap) / 4.0),
		"t_first": t_first, "t_last": t_last, "span": maxi(1, t_last - t_first),
	}


## SC-25: index of the selected entry, or -1. Kept as a TURN rather than an index so it survives the
## series growing by a round while the screen is open, and so it means the same thing after a load.
func _stats_chart_selection_index(series: Array) -> int:
	if _stats_selected_turn < 0:
		return -1
	for i in range(series.size()):
		if int(series[i]["turn"]) == _stats_selected_turn:
			return i
	return -1


## SC-25: x position of a turn on the shared axis. Used by the draw pass AND the hit test, for the
## same reason the layout is: two derivations of one number drift apart.
func _stats_x_for_turn(turn: int, lay: Dictionary) -> float:
	return float(lay["pad_l"]) + float(lay["plot_w"]) \
		* (float(turn - int(lay["t_first"])) / float(int(lay["span"])))


## SC-25: the recorded entry nearest to a click at `x`, as a turn number, or -1 when the chart holds
## nothing to pick. Snaps to an ENTRY, never to the raw turn under the cursor: rounds the player did
## not see leave gaps (SC-11), and a read-out for a round with no data would be an invention.
func _stats_turn_at_x(series: Array, x: float, lay: Dictionary) -> int:
	if series.is_empty():
		return -1
	var span: int = int(lay["span"])
	var rel: float = (x - float(lay["pad_l"])) / float(lay["plot_w"])
	var want := float(lay["t_first"]) + clampf(rel, 0.0, 1.0) * float(span)
	var best := -1
	var best_d := INF
	for e in series:
		var d: float = absf(float(int(e["turn"])) - want)
		if d < best_d:
			best_d = d
			best = int(e["turn"])
	return best


## SC-25: tap/click on the chart picks a round; tapping the same round again clears it. Handles the
## touch event as well as the mouse one — on Android the mouse emulation is not guaranteed, and this
## screen is reachable there.
func _on_stats_chart_input(event: InputEvent, c: Control) -> void:
	var pos: Vector2
	if event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		pos = (event as InputEventScreenTouch).position
	else:
		return
	var series: Array = _stats_history.get(current_player, [])
	if series.size() < 2:
		return
	var lay := _stats_chart_layout(c, series)
	# SC-25a: a click SELECTS — always. Only a click aimed at the crosshair itself clears it. The old
	# rule ("the same round again clears") looked identical for a round that covers ~60 px: a click
	# the player experienced as a new spot fell on the same round and made the line disappear.
	var sel_idx := _stats_chart_selection_index(series)
	if sel_idx >= 0 and absf(pos.x - _stats_x_for_turn(int(series[sel_idx]["turn"]), lay)) \
			<= STATS_PICK_CLEAR_PX:
		_stats_selected_turn = -1
	else:
		_stats_selected_turn = _stats_turn_at_x(series, pos.x, lay)
	if _stats_text_label == null:
		c.queue_redraw()
		return
	_stats_text_label.text = _build_stats_text(
		_build_stats_snapshot(current_player, game_ended or _is_player_eliminated(current_player)),
		"history")
	c.queue_redraw()


## One mini-chart. `marker` >= 0 draws a horizontal reference line (victory / rebellion threshold,
## or the 1.0 break-even of the exchange rate).
##
## `value_fn` (SC-22) supplies a DERIVED value per entry instead of reading `key`, and may return two
## non-numbers: a NEGATIVE value for "no value in this round" (skipped, and the line breaks — which
## is why the chapter text has to say what a break means in that chart: there it is "no battles yet",
## not the SC-11 "you did not see this round"), and INF for "unbounded", drawn as a hollow ring on the
## top edge. The ring is what keeps the axis honest: a filled point there would read as exactly the
## scale maximum, and INF is deliberately kept OUT of that maximum so one opening round without
## losses cannot squash the whole curve.
func _draw_stats_series(c: Control, series: Array, key: String, rect: Rect2,
		t_first: int, span: int, col: Color, title: String, as_percent: bool,
		marker: float, font: Font, value_fn := Callable()) -> void:
	var vmax := 0.0
	for e in series:
		var ev := _stats_series_value(e, key, value_fn)
		if is_inf(ev):
			continue
		vmax = maxf(vmax, ev)
	if marker > 0.0:
		vmax = maxf(vmax, marker)
	if vmax <= 0.0:
		vmax = 1.0
	# The dialog stylebox is semi-transparent (same look as the help screen), so the star map shows
	# through and competes with the curves. A dark plate behind each plot keeps them readable.
	c.draw_rect(rect, Color(0.06, 0.07, 0.10, 0.85), true)
	var frame := Color(0.45, 0.45, 0.55, 0.5)
	var hair := DrawScale.hair(c, 1.0)   # SC-25b
	c.draw_line(rect.position + Vector2(0, rect.size.y), rect.position + rect.size, frame, hair)
	c.draw_line(rect.position, rect.position + Vector2(0, rect.size.y), frame, hair)
	# SC-22a: the title carries the CURRENT value, and the scale maximum sits at the top edge where it
	# reads as a ceiling. Before, the only number was the maximum, printed at 35% height next to the
	# plot — which is read as "the value right now": a curve ending at 1.06 was reported as showing
	# 1.7, the peak from twenty rounds earlier, and disagreeing with the economy chapter.
	c.draw_string(font, rect.position + Vector2(2, -3), _stats_series_title(series, key, value_fn, title, as_percent),
		HORIZONTAL_ALIGNMENT_LEFT, -1, _stats_chart_fs(STATS_CHART_TITLE_FS), Color(0.75, 0.75, 0.8))
	# A rate needs its decimal — "2" for 2.4:1 would be a different statement.
	var vmax_txt := ("%.0f%%" % (vmax * 100.0)) if as_percent else \
		(("%.1f" % vmax) if value_fn.is_valid() else ("%d" % int(vmax)))
	c.draw_string(font, rect.position + Vector2(rect.size.x + 4, 10.0),
		vmax_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, _stats_chart_fs(STATS_CHART_AXIS_FS), Color(0.6, 0.6, 0.65))
	if marker > 0.0:
		var my := rect.position.y + rect.size.y * (1.0 - marker / vmax)
		c.draw_line(Vector2(rect.position.x, my), Vector2(rect.position.x + rect.size.x, my),
			Color(1.0, 0.55, 0.2, 0.55), DrawScale.hair(c, 1.0))

	var prev_pt := Vector2.INF
	var prev_turn := -99
	for e in series:
		var turn := int(e["turn"])
		var v := _stats_series_value(e, key, value_fn)
		if v < 0.0:
			prev_pt = Vector2.INF   # undefined this round — no point, and the line must not bridge it
			prev_turn = -99
			continue
		var x := rect.position.x + rect.size.x * (float(turn - t_first) / float(span))
		if is_inf(v):
			# Off the scale upwards (no losses of one's own yet). Ring, never a line: a segment drawn
			# to it would put a definite value on the axis where there is none.
			c.draw_arc(Vector2(x, rect.position.y + 3.0), 3.0, 0.0, TAU, 12, col,
				DrawScale.w(c, 1.5))
			prev_pt = Vector2.INF
			prev_turn = -99
			continue
		var y := rect.position.y + rect.size.y * (1.0 - clampf(v / vmax, 0.0, 1.0))
		var pt := Vector2(x, y)
		# A gap in the recorded turns is drawn as a BREAK, never bridged — the player did not see
		# those rounds, and a connecting line would claim otherwise.
		if prev_pt != Vector2.INF and turn - prev_turn == 1:
			c.draw_line(prev_pt, pt, col, DrawScale.w(c, 2.0))
		else:
			c.draw_circle(pt, DrawScale.r(c, 2.0), col)
		prev_pt = pt
		prev_turn = turn


## SC-22a: a chart's heading, with the value the curve currently stands at appended. Pure function so
## the wording is checkable headlessly, and so the number is provably the SAME quantity the economy
## chapter prints — the two disagreeing is exactly what the missing label caused people to believe.
## The last entry with a defined value wins: for the rate the curve legitimately starts later, and a
## trailing round with no rate must not blank the heading.
func _stats_series_title(series: Array, key: String, value_fn: Callable, title: String,
		as_percent: bool) -> String:
	# SC-25: with a round picked, the heading reports THAT round — and says which, so the number can
	# never be mistaken for the current one.
	var sel := _stats_chart_selection_index(series)
	var head := title if sel < 0 else "%s %s" % [title, _t("stats_chart_turn_tag") % _stats_selected_turn]
	var start := series.size() - 1 if sel < 0 else sel
	for i in range(start, -1, -1):
		if sel >= 0 and i < sel:
			return head          # the picked round has no value here — say nothing rather than drift
		var v := _stats_series_value(series[i], key, value_fn)
		if v < 0.0:
			continue
		var txt: String
		if is_inf(v):
			txt = "∞"
		elif as_percent:
			txt = "%.0f%%" % (v * 100.0)
		elif value_fn.is_valid():
			txt = "%.2f" % v          # same two decimals as the economy chapter's exchange rate
		else:
			txt = "%d" % int(v)
		return "%s: %s" % [head, txt]
	return head


## One entry's plotted value: the derived one when a `value_fn` was supplied, otherwise the stored
## key. Missing keys read as 0 rather than throwing — a series recorded before a key existed (an old
## save) must not take the whole screen down with it.
func _stats_series_value(e: Dictionary, key: String, value_fn: Callable) -> float:
	if value_fn.is_valid():
		return float(value_fn.call(e))
	return float(e.get(key, 0))


## SC-22: cumulative exchange rate of one history entry — enemy ships lost per own ship lost.
## Two values that are not numbers, and are not pretended to be:
##   -1.0  nothing to divide yet — no battle fought by this turn
##   INF   kills but not a single loss of one's own. Unbounded ONLY until the first own loss lands;
##         from then on the cumulative rate is finite forever, so this is an opening transient, not a
##         case worth capping the whole scale for. The economy chapter states it in words for the
##         same reason ("no losses of your own" rather than a number).
## Everything in between is returned as it is. A cap would silently redraw a real 5:1 as 3:1 —
## understating exactly the achievement the chart exists to show.
## Derived on read, never stored: it would be a third number to keep in step with the two counters
## everywhere they are written.
func _stats_entry_ratio(e: Dictionary) -> float:
	var lost := int(e.get("losses_f", 0)) + int(e.get("losses_b", 0)) + int(e.get("losses_c", 0))
	var killed := int(e.get("kills_f", 0)) + int(e.get("kills_b", 0)) + int(e.get("kills_c", 0))
	if lost == 0 and killed == 0:
		return -1.0
	if lost == 0:
		return INF
	return float(killed) / float(lost)


## Victory threshold as a fraction, or -1 when the mode has none (conquest).
func _stats_victory_threshold() -> float:
	# ToDo #158 — one source. This one keeps -1.0 for "no threshold": the statistics screen distinguishes
	# "conquest has none" from "the bar is at zero", which `victory_share`'s 0.0 does not.
	var s: float = AllianceRules.victory_share(game_victory_condition)
	return s if s > 0.0 else -1.0


## Renders one chapter of the statistics screen as text. Pure function over a snapshot, so the
## wording is checkable headlessly (#58's lesson: keep assembly out of the function that needs the
## whole HUD). `chapter` is one of the STATS_CHAPTERS keys.
func _build_stats_text(snapshot: Dictionary, chapter: String) -> String:
	match chapter:
		"victory":
			return _stats_text_victory(snapshot)
		"economy":
			return _stats_text_economy(snapshot)
		"opponents":
			return _stats_text_opponents(snapshot)
		"history":
			return _stats_text_history()
		"diplomacy":
			return _stats_text_diplomacy(snapshot)
	return ""


## Legend for the curves, plus an explicit word about gaps — a broken line is easy to misread as
## noise, and the whole point is that those rounds were never seen.
func _stats_text_history() -> String:
	var series: Array = _stats_history.get(current_player, [])
	if series.size() < 2:
		return _t("stats_history_hint")
	var gaps := 0
	for i in range(1, series.size()):
		if int(series[i]["turn"]) - int(series[i - 1]["turn"]) != 1:
			gaps += 1
	var out := _t("stats_history_range") % [int(series[0]["turn"]), int(series[-1]["turn"]),
		series.size()] + "\n"
	if gaps > 0:
		out += _t("stats_history_gaps") % gaps + "\n"
	# SC-22: the rate chart carries a second kind of break — rounds before the first battle have no
	# rate at all. Saying so here is what keeps the SC-11 gap wording honest for the other charts.
	out += "\n" + _t("stats_history_ratio_note") + "\n"
	# SC-25: the pick is invisible until you try it, so the chapter says it is there — and, once a
	# round IS picked, spells that round out in words rather than leaving it to four headings.
	var sel := _stats_chart_selection_index(series)
	if sel < 0:
		out += "\n" + _t("stats_history_pick_hint") + "\n"
	else:
		var e: Dictionary = series[sel]
		var r := _stats_entry_ratio(e)
		var r_txt := "—" if r < 0.0 else ("∞" if is_inf(r) else "%.2f" % r)
		out += "\n" + _t("stats_history_picked") % [int(e["turn"]),
			float(e["share"]) * 100.0, int(e["production"]), int(e["garrison_f"]), r_txt] + "\n"
	return out


func _stats_text_victory(s: Dictionary) -> String:
	var v: Dictionary = s["victory"]
	var out := _t("stats_turn") % s["turn"] + "\n\n"
	if str(v["mode"]) == "conquest":
		out += _t("stats_vic_conquest") + "\n"
		out += _t("stats_players_left") % v["players_left"] + "\n"
	else:
		var thr := float(v["threshold"])
		var share := float(v["share"])
		out += _t("stats_vic_dominance") % int(thr * 100.0) + "\n"
		out += _stats_bar(share, thr) + "  " + _t("stats_share") % [share * 100.0, thr * 100.0] + "\n"
		if float(v["allied_share"]) >= 0.0:
			out += "\n" + _t("stats_vic_allied") % _get_owner_name(int(v["ally_id"])) + "\n"
			out += _stats_bar(float(v["allied_share"]), thr) + "  " \
				+ _t("stats_share") % [float(v["allied_share"]) * 100.0, thr * 100.0] + "\n"
	# Dominance is the one omniscient number the game already publishes (rebellion risk must be
	# judgeable), so showing it here opens nothing new.
	var dom := float(s["dominance"])
	out += "\n" + _t("stats_power") + "\n"
	if dom < 0.0:
		out += _t("stats_power_na") + "\n"
	else:
		out += _t("stats_power_value") % [dom * 100.0, ShipTypes.REBELLION_DOMINANCE_FACTOR * 100.0] + "\n"
		if dom >= ShipTypes.REBELLION_DOMINANCE_FACTOR:
			out += _t("stats_power_rebellion") + "\n"
	return out


func _stats_text_economy(s: Dictionary) -> String:
	var o: Dictionary = s["own"]
	var t: Dictionary = s["transit"]
	var out := _t("stats_economy_head") + "\n"
	out += _t("stats_systems") % [o["systems"], o["production"], s["map_production"]] + "\n"
	if o["stations"] > 0:
		out += _t("stats_stations") % o["stations"] + "\n"
	if o["batteries"] > 0:
		out += _t("stats_batteries") % o["batteries"] + "\n"
	if o["shield_lines"] > 0:
		out += _t("stats_shield_lines") % o["shield_lines"] + "\n"
	out += "\n" + _t("stats_forces_head") + "\n"
	out += _t("stats_garrison") % _format_fbc(o["fighters"], o["bombers"], o["carriers"]) + "\n"
	if t["fleets"] > 0:
		out += _t("stats_transit") % [t["fleets"],
			_format_fbc(t["fighters"], t["bombers"], t["carriers"])] + "\n"
	else:
		out += _t("stats_transit_none") + "\n"

	# FUT-48 §4.4: cumulative losses and kills, plus the exchange rate — more telling than the raw
	# totals, since it says whether the attacking has been paying for itself.
	var cb: Dictionary = s["combat"]
	var lost := int(cb["losses_f"]) + int(cb["losses_b"])
	var killed := int(cb["kills_f"]) + int(cb["kills_b"])
	out += "\n" + _t("stats_combat_head") + "\n"
	if lost == 0 and killed == 0:
		out += _t("stats_combat_none") + "\n"
	else:
		out += _t("stats_combat_lost") % _format_fbc(int(cb["losses_f"]), int(cb["losses_b"]),
			int(cb.get("losses_c", 0))) + "\n"
		out += _t("stats_combat_killed") % _format_fbc(int(cb["kills_f"]), int(cb["kills_b"]),
			int(cb.get("kills_c", 0))) + "\n"
		if lost > 0:
			out += _t("stats_combat_ratio") % (float(killed) / float(lost)) + "\n"
		elif killed > 0:
			out += _t("stats_combat_ratio_perfect") + "\n"
		out += _stats_text_foes(s)
	out += _stats_text_territory(s)
	return out


## SC-24: stars taken and lost, in the same buckets as the ship balance above. Printed only once
## something has actually changed hands — an empty block would state a war record that does not
## exist yet. Gross counts on purpose: the NET figure is the system count at the top of this chapter,
## and a star taken and lost again is two events, not zero.
func _stats_text_territory(s: Dictionary) -> String:
	var terr: Dictionary = s.get("territory", {})
	var taken: Dictionary = terr.get("taken", {})
	var lost: Dictionary = terr.get("lost", {})
	var n_taken := 0
	var n_lost := 0
	for k in taken:
		n_taken += int(taken[k])
	for k in lost:
		n_lost += int(lost[k])
	if n_taken == 0 and n_lost == 0:
		return ""
	var net := n_taken - n_lost
	var out := "\n" + _t("stats_territory_head") + "\n"
	out += _t("stats_territory_summary") % [n_taken, n_lost,
		("+%d" % net) if net > 0 else str(net)] + "\n"
	for row in [{"d": taken, "key": "stats_territory_from"}, {"d": lost, "key": "stats_territory_to"}]:
		var d: Dictionary = row["d"]
		var keys: Array = d.keys()
		# Biggest first, players (>= 0) ahead of the factions on a tie — same order as the balance.
		keys.sort_custom(func(a, b):
			if int(d[a]) == int(d[b]):
				return int(a) > int(b)
			return int(d[a]) > int(d[b]))
		for k in keys:
			out += _t(row["key"]) % [_stats_foe_name(int(k)), int(d[k])] + "\n"
	return out


## SC-21: the balance split by opponent, under the totals it adds up to. Every row comes from a
## battle this player was IN, so it reveals nothing the reports did not already say — including the
## names, which the reports print in words. Sorted by how much was at stake (own losses + kills),
## so the war that actually mattered stands at the top rather than the lowest player id.
func _stats_text_foes(s: Dictionary) -> String:
	var foes: Dictionary = s.get("combat_foes", {})
	if foes.is_empty():
		return ""
	var rows: Array = []
	for foe_key in foes:
		var row: Dictionary = foes[foe_key]
		var f_lost := int(row.get("losses_f", 0)) + int(row.get("losses_b", 0))
		var f_killed := int(row.get("kills_f", 0)) + int(row.get("kills_b", 0))
		rows.append({"foe": int(foe_key), "row": row, "weight": f_lost + f_killed})
	rows.sort_custom(func(a, b):
		if a["weight"] == b["weight"]:
			return a["foe"] > b["foe"]   # players (>= 0) before the factions (negative ids)
		return a["weight"] > b["weight"])
	var out := "\n" + _t("stats_combat_by_foe") + "\n"
	for e in rows:
		var row: Dictionary = e["row"]
		out += _t("stats_combat_foe_row") % [_stats_foe_name(int(e["foe"])),
			_format_fbc(int(row.get("losses_f", 0)), int(row.get("losses_b", 0)),
				int(row.get("losses_c", 0))),
			_format_fbc(int(row.get("kills_f", 0)), int(row.get("kills_b", 0)),
				int(row.get("kills_c", 0)))] + "\n"
	return out


## Display name for a balance bucket. Players and the two owner-id factions go through the normal
## naming function; rebels and the unattributable bucket have no owner and are named here.
func _stats_foe_name(foe: int) -> String:
	if foe == ShipTypes.STATS_FOE_REBELS:
		return _t("stats_foe_rebels")
	if foe == ShipTypes.STATS_FOE_UNKNOWN:
		return _t("stats_foe_unknown")
	if foe >= 0 and foe >= players.size():
		return _t("stats_foe_unknown")   # a slot that no longer exists (loaded save, changed setup)
	return _get_owner_name(foe)


## SC-28: renders the diplomatic record — own pacts with their history, open offers, and the ledger of
## who did what to whom. Written so the player can read a betrayal off it: "p2 — ended turn 19 by p2".
func _stats_text_diplomacy(s: Dictionary) -> String:
	var d: Dictionary = s.get("diplomacy", {})
	var pacts: Array = d.get("pacts", [])
	var offers: Array = d.get("offers", [])
	var ledger: Dictionary = d.get("ledger", {})
	var me: int = int(s["player_id"])
	var out := ""
	if not bool(s["full_reveal"]):
		out += _t("stats_diplo_own_only") + "\n\n"

	var bloc: Dictionary = d.get("bloc", {})
	if not bloc.is_empty():
		out += _t("stats_diplo_bloc") + "\n"
		out += "  " + _t("stats_diplo_bloc_totals") % [int(bloc["systems"]), int(bloc["production"]),
			_format_fb(int(bloc["fighters"]), int(bloc["bombers"]))] + "\n"
		out += "  " + _t("stats_diplo_bloc_share") % [float(bloc["power_share"]) * 100.0,
			int(bloc["members"].size()), int(bloc.get("players_left", bloc["members"].size())),
			float(bloc["even_share"]) * 100.0] + "\n"
		out += "  " + _t("stats_diplo_bloc_mine") % (float(bloc["my_share_of_bloc"]) * 100.0) + "\n"
		var dparts: Array[String] = []
		for entry in bloc["dominances"]:
			dparts.append("%s %.2f (%.2f)" % [_stats_player_name(int(entry["pid"])),
				float(entry.get("pressure", entry["dominance"])), float(entry["dominance"])])
		# V-08 closed the gap this text used to warn about: the figure shown first is what the revolt
		# check really takes, with individual dominance in brackets so a member can see how much of its
		# pressure it owes to the bloc rather than to its own size.
		out += "  " + _t("stats_diplo_bloc_revolt") % ", ".join(dparts) + "\n"
		out += "  " + _t("stats_diplo_bloc_revolt_note") + "\n\n"

	out += _t("stats_diplo_pacts") + "\n"
	if pacts.is_empty():
		out += "  " + _t("stats_diplo_no_pacts") + "\n"
	for p in pacts:
		var row: Dictionary = p
		var who: String = _stats_player_name(int(row["partner"])) if bool(row["mine"]) \
			else "%s / %s" % [_stats_player_name(int(row["a"])), _stats_player_name(int(row["b"]))]
		var st: String = str(row["status"])
		var line := "  %s — %s" % [who, _t("stats_diplo_since") % int(row["formed_turn"])]
		if st == "active":
			line += ", " + _t("stats_diplo_active")
		elif st == "terminating":
			line += ", " + _t("stats_diplo_notice") % [_stats_player_name(int(row["terminated_by"])),
				int(row["termination_turn"]) + int(row["notice_rounds"])]
		else:
			# The one line the whole chapter exists for: who ended it, and when.
			line += ", " + _t("stats_diplo_ended") % [int(row["termination_turn"]),
				_stats_player_name(int(row["terminated_by"]))]
		out += line + "\n"

	if not offers.is_empty():
		out += "\n" + _t("stats_diplo_offers") + "\n"
		for o in offers:
			var orow: Dictionary = o
			out += "  %s — %s%s\n" % [_stats_player_name(int(orow["partner"])),
				_t("stats_diplo_offer_from_me") if bool(orow["from_me"]) else _t("stats_diplo_offer_to_me"),
				(", " + _t("stats_diplo_offer_approved")) if bool(orow["i_approved"]) else ""]

	out += "\n" + _t("stats_diplo_ledger") + "\n"
	if ledger.is_empty():
		out += "  " + _t("stats_diplo_no_dealings") + "\n"
	for other in ledger:
		if int(other) == me:
			continue
		var e: Dictionary = ledger[other]
		var them: Dictionary = e.get("by_them", {})
		var mine_d: Dictionary = e.get("by_me", {})
		out += "  " + _stats_player_name(int(other)) + "\n"
		out += "    " + _t("stats_diplo_they") % [int(them.get("attacks", 0)),
			int(them.get("systems_taken", 0)), int(them.get("gifts", 0))] + "\n"
		out += "    " + _t("stats_diplo_you") % [int(mine_d.get("attacks", 0)),
			int(mine_d.get("systems_taken", 0)), int(mine_d.get("gifts", 0))] + "\n"
		for bt in them.get("betrayals", []):
			out += "    ⚠ " + _t("stats_diplo_betrayed_me") % int(bt) + "\n"
		for bt2 in mine_d.get("betrayals", []):
			out += "    " + _t("stats_diplo_i_betrayed") % int(bt2) + "\n"
	return out


## Display name for a player id in the statistics screen; falls back to "p<N>" for an unknown id
## (a dissolved pact can name a player who has since been eliminated).
func _stats_player_name(pid: int) -> String:
	if pid < 0 or pid >= players.size():
		return "p%d" % pid
	return players[pid].player_name


func _stats_text_opponents(s: Dictionary) -> String:
	var rows: Array = s["opponents"]
	if rows.is_empty():
		return _t("stats_no_opponents")
	var out := ""
	if not bool(s["full_reveal"]):
		out += _t("stats_intel_note") + "\n\n"
	for r in rows:
		var row: Dictionary = r
		out += "%s%s\n" % [row["name"], "  " + _t("stats_ally_tag") if row["ally"] else ""]
		if bool(row["eliminated"]):
			out += "  " + _t("stats_eliminated") + "\n\n"
			continue
		if not bool(row["counts_known"]):
			# Never observed. Saying "0" here would read as "they have nothing".
			out += "  " + _t("stats_unknown") + "\n\n"
			continue
		out += "  " + _t("stats_known_systems") % row["systems"] + "\n"
		out += "  " + _t("stats_known_forces") % _format_fb(row["fighters"], row["bombers"]) + "\n"
		if int(row["batteries"]) > 0:
			out += "  " + _t("stats_known_batteries") % row["batteries"] + "\n"
		if not bool(s["full_reveal"]):
			var age: int = int(s["turn"]) - int(row["seen_turn"])
			out += "  " + (_t("stats_as_of_now") if age <= 0 else _t("stats_as_of") % [row["seen_turn"], age]) + "\n"
		out += "\n"
	return out


## Text progress bar — no chart widget in stage 1, and it reads fine in a monospaced label.
func _stats_bar(value: float, threshold: float) -> String:
	var width := 20
	var filled := clampi(int(round(value * width)), 0, width)
	var mark := clampi(int(round(threshold * width)), 0, width - 1)
	# Full-cell block glyphs (U+2588/U+2591) share one advance width; "#" and "." do not, which made
	# the bar ragged in the proportional UI font. The threshold sits on top of the fill as a marker.
	var out := ""
	for i in range(width):
		if i == mark:
			out += "▓"
		else:
			out += "█" if i < filled else "░"
	return out


## Like _format_fb but with carriers — used where a carrier count is meaningful (FUT-38).
func _format_fbc(fighters: int, bombers: int, carriers: int) -> String:
	var base := _format_fb(fighters, bombers)
	if carriers <= 0:
		return base
	if base == "-":
		return "%d C" % carriers
	return base + " / %d C" % carriers


func _get_owner_name(owner_id: int, is_rebel: bool = false) -> String:
	if owner_id == ShipTypes.MARAUDER_OWNER_ID:
		return _t("marauders")
	if owner_id < 0:
		return "Rebels" if is_rebel else "Neutral"
	return players[owner_id].player_name


func _format_fb(fighters: int, bombers: int) -> String:
	var parts: Array[String] = []
	if fighters > 0:
		parts.append("%d F" % fighters)
	if bombers > 0:
		parts.append("%d B" % bombers)
	if parts.is_empty():
		return "-"
	return " / ".join(parts)


## Who has won, if anyone — a PURE decision: no UI, no signals, no state changes. Returns
## `{"winner": int, "allies": Array}` with winner -1 when nobody has won yet.
##
## ⚠ It is split out because `simulation_runner` used to carry its own copy, openly labelled "mirrors
## _check_victory in main.gd". That copy is what every balance measurement actually runs, so a rule fixed
## only here would have been measured in its old form — the stage-3 run would have reported on a victory
## check that could not see a bloc at all. Same lesson as #45, one layer down: a mirrored rule is a rule
## with two values.
func _victory_result(victory_cond: String, allied: bool) -> Dictionary:
	var none := {"winner": -1, "allies": [] as Array}
	if victory_cond == "conquest":
		var survivors: Array = []
		for system in systems:
			if system.owner_id >= 0 and not system.owner_id in survivors:
				survivors.append(system.owner_id)
		# Fleets keep a player alive — stations do NOT (can't produce without a home system).
		# Marauder fleets (owner_id < 0) don't count for victory purposes.
		for fleet in fleets_in_transit:
			if fleet.owner_id >= 0 and not fleet.owner_id in survivors:
				survivors.append(fleet.owner_id)
		survivors.sort()
		if survivors.size() == 1:
			return {"winner": survivors[0], "allies": [] as Array}
		# FUT-44 + FUT-49 Stufe 3b: the survivors win together when they are ONE INTACT bloc — not only
		# when there are exactly two of them. The pairwise version could not see a bloc of three, so three
		# allied survivors simply played on for ever.
		if allied and survivors.size() >= 2:
			var surv_bloc: Array = AllianceRules.intact_bloc_members(survivors[0], alliances)
			var all_in := true
			for pid in survivors:
				if not pid in surv_bloc:
					all_in = false
					break
			if all_in:
				return {"winner": survivors[0], "allies": survivors.slice(1)}
		return none

	# Dominance victory: basis = ALL map systems (incl. neutral + rebel)
	var threshold: float = AllianceRules.victory_share(victory_cond)  # ToDo #158 — one source
	# ⚠ ToDo #158 — and the guard that the old expression did not need. `0.75 if dom75 else 0.60` answered
	# 0.60 for anything it did not recognise; `victory_share` answers 0.0, and `share >= 0.0` is true for
	# every player at once. An unknown mode must decide nothing, not decide everything.
	if threshold <= 0.0:
		return none
	var total_prod := 0.0
	for system in systems:
		total_prod += system.production_rate
	if total_prod <= 0.0:
		return none
	var prod_per_player: Dictionary = {}
	for i in range(player_count):
		prod_per_player[i] = 0.0
	for system in systems:
		if system.owner_id >= 0:
			prod_per_player[system.owner_id] += system.production_rate
	# Solo is checked first, so a solo win always ranks higher than a shared one.
	for pid in prod_per_player:
		if prod_per_player[pid] / total_prod >= threshold:
			return {"winner": pid, "allies": [] as Array}
	# FUT-49 Stufe 3b (V-07): the BLOC's combined production, through the shared rule. This used to sum
	# exactly two players out of a pairwise alliance, which left _bloc_may_win — built and unit-tested —
	# without a single caller, so a bloc of three could not win however much it held.
	if allied:
		var seen: Array = []
		var active_count: int = _active_player_ids().size()
		for pid in range(player_count):
			if pid in seen or _is_player_eliminated(pid):
				continue
			var members: Array = AllianceRules.intact_bloc_members(pid, alliances)  # AL-23a: active only
			for m in members:
				seen.append(m)
			var age: int = AllianceRules.bloc_age(pid, alliances, current_turn)
			if _bloc_may_win(members, prod_per_player, total_prod, threshold, active_count,
					age, _total_bloc_since, AllianceRules.bloc_is_clique(members, alliances)):
				return {"winner": members[0], "allies": members.slice(1)}
	return none


## The engine-side wrapper: decide, then either end the game or enforce the bloc cap.
##
## ⚠ The order is load-bearing. A bloc holding every active player is a dead end when shared victory is
## OFF — nobody can ever win and AL-21 forbids the survivors from fighting — so it dissolves (#135). But
## when shared victory is ON that same bloc should simply WIN once it has stood long enough (#132), which
## is why the decision runs first.
func _check_victory() -> bool:
	# ToDo #132 — track "the bloc holds everyone" BEFORE deciding, so the confirmation round is counted
	# from the turn it became true rather than from the turn we first looked.
	_update_total_bloc_state()
	var r: Dictionary = _victory_result(game_victory_condition, game_allied_victory)
	if int(r["winner"]) >= 0:
		_show_game_over(int(r["winner"]), r["allies"])
		return true
	_dissolve_total_bloc()
	return false


## ToDo #135 — a bloc of every survivor dissolves at once, but ONLY with shared victory OFF.
##
## ⚠ This used to be deliberately UNCONDITIONAL (AL-01b), and #132 deleted it outright — which left a
## shared-victory-OFF game able to deadlock for ever: no shared win exists to take, and AL-21 forbids
## allies from fighting, so the clock simply ran out. Restored with the condition it now needs, because
## with shared victory ON the very same bloc is an OUTCOME and must be left alone to earn it.
##
## Dissolution is IMMEDIATE, without the negotiated notice period. The notice protects against surprise:
## a partner who suddenly turns. Here there is no surprise and no terminator — both sides see the same
## board, nobody gave notice, nobody is being crossed. Serving a period would only prolong the dead end it
## is meant to end. It also keeps AL-23b clean: with no terminator there is nobody to lose shared vision
## first, so it ends for everyone at the same moment.
func _dissolve_total_bloc() -> void:
	if game_allied_victory:
		return
	var active: Array = _active_player_ids()
	if active.size() < 2:
		return
	if not AllianceRules.bloc_is_total(active[0], alliances, active):
		return
	for al in alliances:
		if str(al.get("status", "")) == "dissolved":
			continue
		al["status"] = "dissolved"
		_game_logger.log_alliance_event(current_turn, "dissolved_total_bloc",
			int(al.get("player_a", -1)), int(al.get("player_b", -1)), "", str(al.get("id", "")))
	# Pending talks die with it: every pair left is now "all active players" and so barred anyway.
	alliance_negotiations.clear()
	bloc_motions.clear()


## ToDo #132 — maintain `_total_bloc_since`, and tell a human the one thing they need to know: the pact
## now decides the game, and it holds unless they act.
##
## ⚠ Replaces AL-01b's automatic dissolution. The cap forbade this state outright; the hold plus this
## confirmation round turn it into a decision instead. See ship_types.SHARED_WIN_MIN_HOLD_TURNS.
func _update_total_bloc_state() -> void:
	var active: Array = _active_player_ids()
	var total := false
	if active.size() >= 2:
		var bloc: Array = AllianceRules.intact_bloc_members(int(active[0]), alliances)
		total = true
		for pid in active:
			if not pid in bloc:
				total = false
				break
	if not total:
		_total_bloc_since = -1
		_total_bloc_notified = false
		return
	if _total_bloc_since < 0:
		_total_bloc_since = current_turn
		_game_logger.log_alliance_event(current_turn, "total_bloc", int(active[0]), -1, "")
	# ToDo #134 — tell the human ONCE, and only while there is still something to decide. A bloc already
	# serving notice has no shared win to opt out of, so the dialog would ask about nothing.
	if _total_bloc_notified or server_mode:
		return
	if current_player < 0 or current_player >= players.size() or players[current_player].is_ai:
		return
	for al in alliances:
		if str(al.get("status", "")) == "terminating" \
				and (int(al.get("player_a", -1)) == current_player or int(al.get("player_b", -1)) == current_player):
			return
	_total_bloc_notified = true
	_show_total_bloc_dialog()


func _show_game_over(winner_id: int, allies = []) -> void:
	game_ended = true
	# FUT-49 Stufe 3b: a shared win can now involve more than two. `allies` accepts a bare int so the
	# existing two-player callers keep working unchanged; `game_over_ally_id` stays the FIRST ally for the
	# consumers that only ever handled one (MP logging), with the full list beside it.
	var ally_list: Array = allies if typeof(allies) == TYPE_ARRAY else ([allies] if int(allies) >= 0 else [])
	game_over_ally_ids = ally_list
	game_over_ally_id = int(ally_list[0]) if not ally_list.is_empty() else -1
	# FUT-32: write game log (SP only; noop if logger disabled)
	if not server_mode and _game_logger.enabled:
		var _ts := Time.get_datetime_string_from_system(false, false).replace(" ", "T").replace(":", "-")
		var _log_dir := "user://logs"
		DirAccess.make_dir_recursive_absolute(_log_dir)
		var _log_path := "%s/game_%s_%d.jsonl" % [_log_dir, _ts, _game_seed & 0xFFFFFF]
		_game_logger.finish_and_write(winner_id, current_turn - 1, self, _log_path, game_over_ally_id)
	if server_mode:
		game_over.emit(winner_id, game_over_ally_id)
		return
	# Show map from winner's perspective
	current_player = winner_id
	_update_fog_of_war()
	_update_ui()
	queue_redraw()
	transition_screen.visible = false
	game_over_blocker.visible = true
	game_over_screen.visible = true
	if ally_list.size() == 1:
		# FUT-44: shared (allied) victory — both partners named.
		winner_label.text = _t("allied_wins") % [players[winner_id].player_name,
			players[int(ally_list[0])].player_name]
	elif ally_list.size() > 1:
		# FUT-49 Stufe 3b: a bloc of three or more. Naming every member, because "and 2 others" would hide
		# who exactly is collecting a point here.
		var names: Array[String] = [players[winner_id].player_name]
		for a in ally_list:
			names.append(players[int(a)].player_name)
		winner_label.text = _t("bloc_wins") % ", ".join(names)
	else:
		winner_label.text = _t("wins") % players[winner_id].player_name
	winner_label.add_theme_color_override("font_color", players[winner_id].color)


## Draw shield lines on the map
func _draw_shield_lines() -> void:
	# Draw active shield lines
	for line in shield_lines:
		_draw_single_shield_line(line, false)

	# Draw activating shield lines (dimmer)
	for act in shield_activations:
		_draw_single_shield_line(act, true)

	# Draw remembered shield lines (gray)
	if shield_line_memory.has(current_player):
		for mem_line in shield_line_memory[current_player]:
			var already_active = false
			for line in shield_lines:
				if _line_matches_dict(line, mem_line):
					already_active = true
					break
			if not already_active:
				var pos_a = _get_entity_position(mem_line["system_a"])
				var pos_b = _get_entity_position(mem_line["system_b"])
				if pos_a == Vector2.ZERO or pos_b == Vector2.ZERO:
					continue
				var vis_a = _is_shield_endpoint_visible(mem_line["system_a"])
				var vis_b = _is_shield_endpoint_visible(mem_line["system_b"])
				if vis_a or vis_b:
					var dir = (pos_b - pos_a).normalized()
					var sid_a: int = int(mem_line["system_a"])
					var sid_b: int = int(mem_line["system_b"])
					var sys_a = _find_system_node(sid_a)
					var sys_b = _find_system_node(sid_b)
					var r_a = STATION_DIAMOND_SIZE + 4 if _is_station_id(sid_a) else (sys_a._get_radius() if sys_a else 10.0)
					var r_b = STATION_DIAMOND_SIZE + 4 if _is_station_id(sid_b) else (sys_b._get_radius() if sys_b else 10.0)
					var start_pos = pos_a + dir * r_a
					var end_pos = pos_b - dir * r_b
					draw_line(start_pos, end_pos, Color(0.5, 0.5, 0.5, 0.3), DrawScale.w(self, 1.5))


func _draw_single_shield_line(line: Dictionary, is_activating: bool) -> void:
	var id_a = line["system_a"]
	var id_b = line["system_b"]
	var pos_a = _get_entity_position(id_a)
	var pos_b = _get_entity_position(id_b)
	if pos_a == Vector2.ZERO or pos_b == Vector2.ZERO:
		return

	var owner_id = line["owner_id"]
	# Visibility check: own lines need at least one endpoint visible, enemy need both
	var vis_a = _is_shield_endpoint_visible(id_a)
	var vis_b = _is_shield_endpoint_visible(id_b)
	if owner_id == current_player:
		if not vis_a and not vis_b:
			return
	else:
		if not vis_a or not vis_b:
			return

	var distance = pos_a.distance_to(pos_b)
	var density = Combat.calculate_shield_density(distance)

	var base_color: Color
	var owner_id_int: int = int(owner_id)
	if owner_id_int >= 0 and owner_id_int < players.size():
		base_color = players[owner_id_int].color
	else:
		base_color = Color.WHITE

	var alpha = 0.4 + density * 0.5
	var width = 2.0 + density * 2.5

	if is_activating:
		alpha *= 0.6
		width *= 0.7

	base_color.a = alpha

	# Shorten line to endpoint radius
	var dir = (pos_b - pos_a).normalized()
	var sys_a = _find_system_node(int(id_a))
	var sys_b = _find_system_node(int(id_b))
	var radius_a = STATION_DIAMOND_SIZE + 4 if _is_station_id(id_a) else (sys_a._get_radius() if sys_a else 10.0)
	var radius_b = STATION_DIAMOND_SIZE + 4 if _is_station_id(id_b) else (sys_b._get_radius() if sys_b else 10.0)
	var start_pos = pos_a + dir * radius_a
	var end_pos = pos_b - dir * radius_b

	draw_line(start_pos, end_pos, base_color, DrawScale.w(self, width))


## Check if a shield endpoint (system or station) is visible
func _is_shield_endpoint_visible(entity_id: int) -> bool:
	if _is_station_id(entity_id):
		var idx = _find_station_by_id(entity_id - ShipTypes.STATION_ID_OFFSET)
		if idx >= 0:
			return _is_station_visible_to(stations[idx], current_player)
		return false
	if entity_id >= 0 and entity_id < systems.size():
		return systems[entity_id].visible
	return false


## Check if a shield endpoint is currently directly visible (not just remembered)
func _is_shield_endpoint_currently_visible(entity_id: int) -> bool:
	if _is_station_id(entity_id):
		var idx = _find_station_by_id(entity_id - ShipTypes.STATION_ID_OFFSET)
		if idx >= 0:
			return _is_station_in_scan_range(stations[idx], current_player) or stations[idx]["owner_id"] == current_player
		return false
	if entity_id >= 0 and entity_id < systems.size():
		return systems[entity_id].visible and not systems[entity_id].is_remembered
	return false


func _line_matches_dict(a: Dictionary, b: Dictionary) -> bool:
	return (a["system_a"] == b["system_a"] and a["system_b"] == b["system_b"]) or \
		   (a["system_a"] == b["system_b"] and a["system_b"] == b["system_a"])


## Find closed rings (cycles) in the shield line graph for a given owner.
## With max degree 2 per node, a connected component is a cycle iff edges == nodes.
func _find_shield_rings(owner_id: int) -> Array:
	# Build adjacency for this owner's shield lines only
	var adj: Dictionary = {}  # node_id -> [neighbor_ids]
	var edge_count: int = 0
	for line in shield_lines:
		if line["owner_id"] != owner_id:
			continue
		var a = line["system_a"]
		var b = line["system_b"]
		if not adj.has(a):
			adj[a] = []
		if not adj.has(b):
			adj[b] = []
		adj[a].append(b)
		adj[b].append(a)
		edge_count += 1

	if adj.is_empty():
		return []

	# Find connected components via BFS
	var visited: Dictionary = {}
	var rings: Array = []

	for start_node in adj:
		if visited.has(start_node):
			continue
		var component_nodes: Array = []
		var component_edges: int = 0
		var queue: Array = [start_node]
		visited[start_node] = true

		while queue.size() > 0:
			var current = queue.pop_front()
			component_nodes.append(current)
			for neighbor in adj[current]:
				component_edges += 1
				if not visited.has(neighbor):
					visited[neighbor] = true
					queue.append(neighbor)

		component_edges /= 2  # Each edge counted twice

		# A cycle: edges == nodes (with max degree 2)
		if component_edges == component_nodes.size() and component_nodes.size() >= 3:
			var ordered = _order_cycle_nodes(component_nodes, adj)
			rings.append(ordered)

	return rings


## Order cycle nodes into a polygon traversal order.
func _order_cycle_nodes(nodes: Array, adj: Dictionary) -> Array:
	if nodes.size() < 3:
		return nodes

	var ordered: Array = [nodes[0]]
	var prev = -1
	var current = nodes[0]

	for i in range(nodes.size() - 1):
		var neighbors = adj[current]
		var next = -1
		for n in neighbors:
			if n != prev:
				next = n
				break
		if next == -1:
			break
		ordered.append(next)
		prev = current
		current = next

	return ordered


## Test if a point is inside a polygon defined by entity IDs using ray casting.
func _point_in_polygon(point: Vector2, polygon_ids: Array) -> bool:
	var polygon_size = polygon_ids.size()
	if polygon_size < 3:
		return false

	var inside = false
	var j = polygon_size - 1
	for i in range(polygon_size):
		var pi = _get_entity_position(polygon_ids[i])
		var pj = _get_entity_position(polygon_ids[j])
		if ((pi.y > point.y) != (pj.y > point.y)) and \
		   (point.x < (pj.x - pi.x) * (point.y - pi.y) / (pj.y - pi.y) + pi.x):
			inside = not inside
		j = i

	return inside


## Calculate ring bonuses for all systems. Returns Dictionary[system_id -> float bonus].
func _calculate_ring_bonuses() -> Dictionary:
	var bonuses: Dictionary = {}  # system_id -> float

	for pid in range(player_count):
		var rings = _find_shield_rings(pid)
		for ring in rings:
			# Ring systems get SHIELD_RING_BONUS_RING
			for node_id in ring:
				var current = bonuses.get(node_id, 0.0)
				bonuses[node_id] = max(current, ShipTypes.SHIELD_RING_BONUS_RING)

			# Check all systems for being inside this ring
			for system in systems:
				if system.system_id in ring:
					continue  # Already handled as ring node
				if system.owner_id != pid:
					continue  # Only bonus for own systems
				if _point_in_polygon(system.global_position, ring):
					var current = bonuses.get(system.system_id, 0.0)
					bonuses[system.system_id] = max(current, ShipTypes.SHIELD_RING_BONUS_INNER)

	return bonuses


## Calculate effective battery count including shield line neighbor support.
## Neighbors contribute their batteries x shield_density x 0.5.
## Phase 4: allied operative stations also contribute support.
func _get_effective_battery_count(system: StarSystem) -> int:
	var base = system.battery_count
	var support = 0.0
	for line in shield_lines:
		var neighbor_id: int = -1
		if line["system_a"] == system.system_id and line["owner_id"] == system.owner_id:
			neighbor_id = line["system_b"]
		elif line["system_b"] == system.system_id and line["owner_id"] == system.owner_id:
			neighbor_id = line["system_a"]
		if neighbor_id >= 0 and _get_entity_owner(neighbor_id) == system.owner_id:
			var neighbor_pos = _get_entity_world_pos(neighbor_id)
			var dist = system.position.distance_to(neighbor_pos)
			var density = Combat.calculate_shield_density(dist)
			support += _get_entity_battery_count(neighbor_id) * density * ShipTypes.SHIELD_BATTERY_SUPPORT_FACTOR
	# Phase 4 — Allied operative stations also contribute battery support
	var ally_ids_batt := _get_ally_ids(system.owner_id)
	for station in stations:
		if not (station["owner_id"] in ally_ids_batt):
			continue
		if not station["operative"] or station["battery_count"] <= 0:
			continue
		var dist := system.position.distance_to(station["position"])
		var density := Combat.calculate_shield_density(dist)
		support += station["battery_count"] * density * ShipTypes.SHIELD_BATTERY_SUPPORT_FACTOR
	return base + int(support)


## Check and remove broken shield lines (ownership changed, batteries < 2).
## Also cancel activations for broken conditions.
func _check_shield_breaks() -> void:
	# Check active shield lines
	var remaining_lines: Array = []
	for line in shield_lines:
		var owner_a = _get_entity_owner(line["system_a"])
		var owner_b = _get_entity_owner(line["system_b"])
		var bat_a = _get_entity_battery_count(line["system_a"])
		var bat_b = _get_entity_battery_count(line["system_b"])
		if owner_a == line["owner_id"] and owner_b == line["owner_id"] and \
		   bat_a >= ShipTypes.SHIELD_MIN_BATTERIES and \
		   bat_b >= ShipTypes.SHIELD_MIN_BATTERIES:
			remaining_lines.append(line)
		else:
			# FUT-33: log why the line broke
			var reason: String
			if owner_a != line["owner_id"] or owner_b != line["owner_id"]:
				reason = "ownership_changed"
			else:
				reason = "battery_loss"
			_game_logger.log_shield_break(current_turn, line["owner_id"],
				line["system_a"], line["system_b"], reason)
	shield_lines = remaining_lines

	# Check activations
	var remaining_acts: Array = []
	for act in shield_activations:
		var owner_a = _get_entity_owner(act["system_a"])
		var owner_b = _get_entity_owner(act["system_b"])
		var bat_a = _get_entity_battery_count(act["system_a"])
		var bat_b = _get_entity_battery_count(act["system_b"])
		if owner_a == act["owner_id"] and owner_b == act["owner_id"] and \
		   bat_a >= ShipTypes.SHIELD_MIN_BATTERIES and \
		   bat_b >= ShipTypes.SHIELD_MIN_BATTERIES:
			remaining_acts.append(act)
		else:
			# Reset endpoints
			_reset_shield_activate_endpoint(act["system_a"])
			_reset_shield_activate_endpoint(act["system_b"])
	shield_activations = remaining_acts


# ── Space Stations (FUT-20) ──────────────────────────────────────
## All station logic is in StationController (scripts/station_controller.gd).
## Entity utility functions below stay in main.gd (used from many non-station code paths).

## Find a StarSystem node by system_id (safe for FoW-filtered arrays).
## Uses linear search so it works even when systems[] is not indexed by system_id.
func _find_system_node(sid: int) -> StarSystem:
	for sys in systems:
		if sys.system_id == sid:
			return sys
	return null

## Get position for any entity (system or station) by ID
func _get_entity_position(entity_id: int) -> Vector2:
	if entity_id >= ShipTypes.STATION_ID_OFFSET:
		var idx = _find_station_by_id(entity_id - ShipTypes.STATION_ID_OFFSET)
		if idx >= 0:
			return stations[idx]["position"]
		return Vector2.ZERO
	var sys = _find_system_node(entity_id)
	return sys.global_position if sys else Vector2.ZERO

## World-space position of any entity (system or station).
## Use this for game-logic and MapContainer-child drawing (BlipOverlay etc.)
## rather than _get_entity_position(), which returns screen-space for systems.
func _get_entity_world_pos(entity_id: int) -> Vector2:
	if entity_id >= ShipTypes.STATION_ID_OFFSET:
		var idx = _find_station_by_id(entity_id - ShipTypes.STATION_ID_OFFSET)
		if idx >= 0:
			return stations[idx]["position"]
		return Vector2.ZERO
	var sys = _find_system_node(entity_id)
	return sys.position if sys else Vector2.ZERO

## Get owner for any entity by ID
func _get_entity_owner(entity_id: int) -> int:
	if entity_id >= ShipTypes.STATION_ID_OFFSET:
		var idx = _find_station_by_id(entity_id - ShipTypes.STATION_ID_OFFSET)
		if idx >= 0:
			return stations[idx]["owner_id"]
		return -1
	var sys = _find_system_node(entity_id)
	return sys.owner_id if sys else -1

## Check if an entity ID refers to a station
func _is_station_id(entity_id: int) -> bool:
	return entity_id >= ShipTypes.STATION_ID_OFFSET

## Get battery count for any entity by ID
func _get_entity_battery_count(entity_id: int) -> int:
	if entity_id >= ShipTypes.STATION_ID_OFFSET:
		var idx = _find_station_by_id(entity_id - ShipTypes.STATION_ID_OFFSET)
		if idx >= 0:
			return stations[idx]["battery_count"]
		return 0
	var sys = _find_system_node(entity_id)
	return sys.battery_count if sys else 0

## Find station index by station ID (not array index) — also used widely outside station section.
func _find_station_by_id(station_id: int) -> int:
	for i in range(stations.size()):
		if stations[i]["id"] == station_id:
			return i
	return -1

## Station-specific functions — thin wrappers delegating to StationController.

func _ships_to_fae(fighters: int, bombers: int) -> int:
	return StationController.ships_to_fae(fighters, bombers)

func _count_player_stations(player_id: int) -> int:
	return StationController.count_player_stations(self, player_id)

func _find_station_at(pos: Vector2) -> int:
	return StationController.find_station_at(self, pos)

func _is_station_visible_to(station: Dictionary, player_id: int) -> bool:
	return StationController.is_station_visible_to(self, station, player_id)

func _get_station_signature_range(station: Dictionary) -> float:
	return StationController.get_station_signature_range(self, station)

func _is_station_in_scan_range(station: Dictionary, player_id: int) -> bool:
	return StationController.is_station_in_scan_range(self, station, player_id)

func _is_valid_station_placement(pos: Vector2) -> bool:
	return StationController.is_valid_station_placement(self, pos)

func _place_station(pos: Vector2) -> void:
	StationController.place_station(self, pos)
	if _network_backend != null:
		_network_backend.build_station(pos)
	elif _is_hotseat():  # FUT-46 H2
		_queue_hotseat_order({"type": "build_station", "x": pos.x, "y": pos.y})

func _place_station_for_player(pos: Vector2, player_id: int) -> void:
	var new_station_id: int = next_station_id
	StationController.place_station_for_player(self, pos, player_id)
	_game_logger.log_station_event(current_turn, player_id, "placed", new_station_id)

func _create_station_area(station_idx: int) -> void:
	StationController.create_station_area(self, station_idx)

func _on_station_input_event(_viewport: Node, event: InputEvent, _shape_idx: int, station_id: int) -> void:
	StationController.on_station_input_event(self, _viewport, event, _shape_idx, station_id)

func _on_station_hover_started(station_id: int) -> void:
	StationController.on_station_hover_started(self, station_id)

func _on_station_hover_ended(_station_id: int) -> void:
	StationController.on_station_hover_ended(self, _station_id)

func _get_station_info_text(station: Dictionary) -> String:
	return StationController.get_station_info_text(self, station)

func _on_station_clicked(station_idx: int) -> void:
	StationController.on_station_clicked(self, station_idx)

func _on_station_double_clicked(station_idx: int) -> void:
	StationController.on_station_double_clicked(self, station_idx)

func _show_station_action_panel(station_idx: int) -> void:
	if _is_all_ai():
		return  # spectator/simulation: no player actions
	StationController.show_station_action_panel(self, station_idx)

func _on_station_carrier_pressed() -> void:
	if _orders_locked():  # #57
		return
	if selected_station_idx < 0:
		return
	StationController.on_station_carrier_pressed(self)
	if _network_backend != null:
		_network_backend.build_station_carrier(stations[selected_station_idx]["id"])
	elif _is_hotseat():  # FUT-46 H2
		_queue_hotseat_order({"type": "build_station_carrier", "station_id": stations[selected_station_idx]["id"]})


func _on_station_battery_pressed() -> void:
	if _orders_locked():  # #57
		return
	if selected_station_idx < 0:
		return
	StationController.on_station_battery_pressed(self)
	if _network_backend != null:
		_network_backend.build_station_battery(stations[selected_station_idx]["id"])
	elif _is_hotseat():  # FUT-46 H2
		_queue_hotseat_order({"type": "build_station_battery", "station_id": stations[selected_station_idx]["id"]})

func _on_station_shield_pressed() -> void:
	if _orders_locked():  # #57
		return
	StationController.on_station_shield_pressed(self)

var _station_shield_source_idx: int = -1

func _on_station_close_pressed() -> void:
	StationController.on_station_close_pressed(self)

func _on_build_station_pressed() -> void:
	if _orders_locked():  # #57
		return
	if _is_all_ai():
		return  # spectator/simulation: no player actions
	StationController.on_build_station_pressed(self)

func _count_shield_lines_for_station(station_idx: int) -> int:
	return StationController.count_shield_lines_for_station(self, station_idx)

func _try_activate_shield_mixed_system_to_station(source: StarSystem, target_station_idx: int) -> void:
	StationController.try_activate_shield_mixed_system_to_station(self, source, target_station_idx)

func _try_activate_shield_mixed_station_to_system(source_station_idx: int, target: StarSystem) -> void:
	StationController.try_activate_shield_mixed_station_to_system(self, source_station_idx, target)

func _try_activate_shield_mixed_station_to_station(source_station_idx: int, target_station_idx: int) -> void:
	StationController.try_activate_shield_mixed_station_to_station(self, source_station_idx, target_station_idx)

## FUT-22: activate a shield line between two entities given by entity ID (system, or station ≥
## STATION_ID_OFFSET), dispatching to the matching system/station activation. Used by the MP server
## apply so station-involved shield lines work over the network (client sends entity IDs; the server
## resolves + validates via the same shared functions). Ownership is checked against current_player,
## which the server sets to the acting player around this call.
func _activate_shield_by_entities(entity_a: int, entity_b: int, is_ai: bool = false) -> void:
	var a_station := entity_a >= ShipTypes.STATION_ID_OFFSET
	var b_station := entity_b >= ShipTypes.STATION_ID_OFFSET
	if not a_station and not b_station:
		var sa := _find_system_node(entity_a)
		var sb := _find_system_node(entity_b)
		if sa != null and sb != null:
			_try_activate_shield(sa, sb, is_ai)
	elif a_station and b_station:
		var ia := _find_station_by_id(entity_a - ShipTypes.STATION_ID_OFFSET)
		var ib := _find_station_by_id(entity_b - ShipTypes.STATION_ID_OFFSET)
		if ia >= 0 and ib >= 0:
			_try_activate_shield_mixed_station_to_station(ia, ib)
	elif a_station:
		var ia2 := _find_station_by_id(entity_a - ShipTypes.STATION_ID_OFFSET)
		var sb2 := _find_system_node(entity_b)
		if ia2 >= 0 and sb2 != null:
			_try_activate_shield_mixed_station_to_system(ia2, sb2)
	else:
		var sa2 := _find_system_node(entity_a)
		var ib2 := _find_station_by_id(entity_b - ShipTypes.STATION_ID_OFFSET)
		if sa2 != null and ib2 >= 0:
			_try_activate_shield_mixed_system_to_station(sa2, ib2)

func _start_send_fleet_to_station(source: StarSystem, target_station_idx: int) -> void:
	if _is_all_ai():
		return  # spectator/simulation: no player actions
	StationController.start_send_fleet_to_station(self, source, target_station_idx)

func _start_send_fleet_station_to_station(src_idx: int, tgt_idx: int) -> void:
	if _is_all_ai():
		return  # spectator/simulation: no player actions
	StationController.start_send_fleet_station_to_station(self, src_idx, tgt_idx)

func _start_send_fleet_from_station(src_idx: int, target: StarSystem) -> void:
	if _orders_locked():  # #57
		return
	if _is_all_ai():
		return  # spectator/simulation: no player actions
	StationController.start_send_fleet_from_station(self, src_idx, target)

func _get_send_source_pos() -> Vector2:
	return StationController.get_send_source_pos(self)

func _get_send_target_pos() -> Vector2:
	if send_is_reload and send_reload_carrier != null:
		return send_reload_carrier.waypoint
	if send_is_park:
		return send_park_point
	return StationController.get_send_target_pos(self)

func _get_send_source_id() -> int:
	return StationController.get_send_source_id(self)

func _get_send_target_id() -> int:
	if send_is_park or send_is_reload:
		return -1
	return StationController.get_send_target_id(self)

func _position_send_panel_generic() -> void:
	StationController.position_send_panel_generic(self)

func _process_station_building() -> void:
	StationController.process_station_building(self)

func _process_fleet_arrival_at_station(fleet: Fleet, station: Dictionary) -> void:
	StationController.process_fleet_arrival_at_station(self, fleet, station)

func _resolve_station_combat(station: Dictionary, arriving_fleets: Dictionary) -> Dictionary:
	return StationController.resolve_station_combat(self, station, arriving_fleets)

func _destroy_station(station_idx: int) -> void:
	var st: Dictionary = stations[station_idx]
	_game_logger.log_station_event(current_turn, st["owner_id"], "destroyed", st["id"])
	StationController.destroy_station(self, station_idx)

func _destroy_player_stations(player_id: int) -> void:
	StationController.destroy_player_stations(self, player_id)

func _create_station_loss_report(fleet: Fleet, station_name: String, station_pos: Vector2) -> void:
	StationController.create_station_loss_report(self, fleet, station_name, station_pos)

func _perform_fleet_scan() -> void:
	StationController.perform_fleet_scan(self)

func _point_to_segment_distance(point: Vector2, seg_start: Vector2, seg_end: Vector2) -> float:
	return StationController.point_to_segment_distance(point, seg_start, seg_end)

func _draw_stations() -> void:
	StationController.draw_stations(self)

func _draw_single_station(station: Dictionary) -> void:
	StationController.draw_single_station(self, station)

func _perform_passive_scan(player_id: int) -> void:
	StationController.perform_passive_scan(self, player_id)

func _player_has_stations(player_id: int) -> bool:
	return StationController.player_has_stations(self, player_id)

func _process_station_fleet_arrivals(arriving_at_stations: Dictionary) -> void:
	StationController.process_station_fleet_arrivals(self, arriving_at_stations)


# ── Fleet arrows, blips, order arrows, standing orders ──────────────────────

## Draw arrows for own AND allied fleets in transit at their interpolated positions (#55)
func _draw_fleet_arrows() -> void:
	# #55: allied fleets get full parity with own fleets — extends AL-48a's "full data, no range
	# check" trust already granted for allied systems to fleets in transit too.
	var ally_ids := _get_vision_ally_ids(current_player)
	for fleet in fleets_in_transit:
		var is_own := fleet.owner_id == current_player
		if not is_own and not (fleet.owner_id in ally_ids):
			continue
		var source_pos = _get_entity_position(fleet.source_system_id)
		if source_pos == Vector2.ZERO and fleet.spawn_position != Vector2.ZERO:
			# FUT-38: carrier/strike launched from a free-space hold point — spawn_position is world
			# space; this renderer works in screen space, so project it through the map transform.
			source_pos = fleet.spawn_position * _map_zoom + _map_offset
		var target_pos = _get_entity_position(fleet.target_system_id)
		if source_pos == Vector2.ZERO or target_pos == Vector2.ZERO:
			continue

		var total_turns = float(fleet.arrival_turn - fleet.departure_turn)
		var progress = clampf(float(current_turn - fleet.departure_turn) / total_turns, 0.0, 1.0) if total_turns > 0 else 1.0
		var current_pos = source_pos.lerp(target_pos, progress)

		var target_radius: float = STATION_DIAMOND_SIZE + 5
		if fleet.target_system_id < ShipTypes.STATION_ID_OFFSET:
			var tgt_sys = _find_system_node(fleet.target_system_id)
			if tgt_sys:
				target_radius = tgt_sys._get_radius() + 10
		var direction = (target_pos - current_pos).normalized()
		var arrow_end = target_pos - direction * target_radius

		if current_pos.distance_to(arrow_end) < FLEET_ARROW_HEAD_SIZE * 2:
			continue

		# #55: own fleets keep the ETA-urgency color scheme; an allied fleet uses the ally's own
		# assigned color instead, so "my color vs their color" is the primary "whose fleet" cue.
		var arrow_color: Color
		if is_own:
			var turns_remaining = fleet.get_turns_remaining(current_turn)
			var color_index = clampi(turns_remaining - 1, 0, ARROW_COLORS.size() - 1)
			arrow_color = Color(ARROW_COLORS[color_index], ARROW_COLORS[color_index].a * FLEET_ARROW_ALPHA)
		else:
			var ally_color: Color = players[fleet.owner_id].color
			arrow_color = Color(ally_color.r, ally_color.g, ally_color.b, FLEET_ARROW_ALPHA)

		draw_line(current_pos, arrow_end, arrow_color, DrawScale.w(self, FLEET_ARROW_WIDTH))
		var arrow_dir = (arrow_end - current_pos).normalized()
		var perpendicular = Vector2(-arrow_dir.y, arrow_dir.x)
		var head_base = arrow_end - arrow_dir * FLEET_ARROW_HEAD_SIZE
		var head_left = head_base + perpendicular * FLEET_ARROW_HEAD_SIZE * 0.5
		var head_right = head_base - perpendicular * FLEET_ARROW_HEAD_SIZE * 0.5
		draw_colored_polygon(PackedVector2Array([arrow_end, head_left, head_right]), arrow_color)

		# FUT-38: mark own carrier fleets in flight with the carrier glyph at their current position
		if fleet.carrier_count > 0:
			PatrolController._draw_carrier_glyph(self, current_pos, players[fleet.owner_id].color)

		var label_parts: Array[String] = []
		if fleet.fighter_count > 0:
			label_parts.append("%dF" % fleet.fighter_count)
		if fleet.bomber_count > 0:
			label_parts.append("%dB" % fleet.bomber_count)
		if fleet.carrier_count > 0:  # FUT-38: carrier in transit
			label_parts.append("%dC" % fleet.carrier_count)
		if label_parts.size() > 0:
			var label_text = " ".join(label_parts)
			var label_color = Color(arrow_color.r, arrow_color.g, arrow_color.b, 0.95)
			var mid = current_pos.lerp(arrow_end, 0.5)
			var label_pos = _find_label_position(mid, perpendicular, 16.0)
			var text_w = ThemeDB.fallback_font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var dx = label_pos.x - mid.x
			if dx < -2.0:
				label_pos.x -= text_w
			elif absf(dx) <= 2.0:
				label_pos.x -= text_w * 0.5
			draw_string(ThemeDB.fallback_font, label_pos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, label_color)


## Radar blip drawing — called from BlipOverlay._draw()
func _draw_fleet_blips_on(c: Node2D) -> void:
	if server_mode or not game_started:
		return
	var pulse: float = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
	for pass_turn in [current_turn - 1, current_turn]:
		for key in _fleet_blip_memory:
			var entry = _fleet_blip_memory[key]
			if entry["turn"] != pass_turn:
				continue
			var owner_id: int = entry.get("owner_id", -1)
			if owner_id == current_player:
				continue
			var base_color: Color = Player.get_player_color(owner_id) if owner_id >= 0 or owner_id == ShipTypes.MARAUDER_OWNER_ID else Color(1, 1, 1)
			if pass_turn == current_turn:
				c.draw_circle(entry["pos"], DrawScale.r(c, ShipTypes.FLEET_BLIP_RADIUS),
							Color(base_color.r, base_color.g, base_color.b, pulse))
			else:
				c.draw_circle(entry["pos"], DrawScale.r(c, ShipTypes.FLEET_BLIP_RADIUS * 0.8),
							Color(base_color.r, base_color.g, base_color.b, 0.45))


## Find a label position near a point, offset perpendicular, avoiding entities.
func _find_label_position(base_pos: Vector2, perp_dir: Vector2, base_offset: float) -> Vector2:
	var candidates = [
		base_pos + perp_dir * base_offset,
		base_pos - perp_dir * base_offset,
		base_pos + perp_dir * (base_offset + 20),
		base_pos - perp_dir * (base_offset + 20),
		base_pos + perp_dir * (base_offset + 40),
		base_pos - perp_dir * (base_offset + 40),
	]
	for candidate in candidates:
		if not _overlaps_entity(candidate):
			return candidate
	return candidates[0]


func _overlaps_entity(pos: Vector2) -> bool:
	for system in systems:
		if pos.distance_to(system.global_position) < system._get_radius() + 12:
			return true
	for station in stations:
		if pos.distance_to(station["position"]) < STATION_DIAMOND_SIZE + 12:
			return true
	return false


func _get_entity_display_name(entity_id: int) -> String:
	if entity_id >= ShipTypes.STATION_ID_OFFSET:
		var idx = _find_station_by_id(entity_id - ShipTypes.STATION_ID_OFFSET)
		if idx >= 0:
			return stations[idx].get("name", "Station")
		return "???"
	if entity_id >= 0 and entity_id < systems.size():
		return systems[entity_id].system_name
	return "???"


## FUT-47: record one act into the relationship ledger. kind: "attack" | "conquest" | "betray" | "gift".
## Only real players (>=0) count — neutrals, rebels and marauders are not persons to hold a grudge against.
## Mirrors exactly the events the game_logger already records, so the ledger is verifiable against its JSONL.
func _record_relation(actor: int, target: int, kind: String) -> void:
	if actor < 0 or target < 0 or actor == target:
		return
	if not _relations.has(actor):
		_relations[actor] = {}
	if not _relations[actor].has(target):
		_relations[actor][target] = {
			"attacks": 0, "systems_taken": 0, "betrayals": [], "gifts": 0, "last_turn": -1,
			"last_gift_turn": -1,
		}
	var rec: Dictionary = _relations[actor][target]
	if kind == "attack" or kind == "conquest":
		rec["attacks"] = int(rec["attacks"]) + 1
		if kind == "conquest":
			rec["systems_taken"] = int(rec["systems_taken"]) + 1
		rec["last_turn"] = current_turn
	elif kind == "betray":
		if not (current_turn in rec["betrayals"]):
			rec["betrayals"].append(current_turn)
		rec["last_turn"] = current_turn
	elif kind == "gift":
		rec["gifts"] = int(rec["gifts"]) + 1
		# Own timestamp (FUT-47 B): `last_turn` tracks hostility and is deliberately not touched by a gift,
		# but the notes gate needs to know when a WARM act last happened.
		rec["last_gift_turn"] = current_turn


## FUT-47: flatten the nested _relations dict to a JSON-safe array of records (int dict-keys don't
## survive JSON). Used by save (SP) and serialize_for_player (MP).
func _relations_to_array() -> Array:
	var out: Array = []
	for actor in _relations:
		for target in _relations[actor]:
			var rec: Dictionary = _relations[actor][target]
			out.append({
				"a": int(actor), "t": int(target),
				"attacks": int(rec["attacks"]), "systems_taken": int(rec["systems_taken"]),
				"betrayals": (rec["betrayals"] as Array).duplicate(),
				"gifts": int(rec["gifts"]), "last_turn": int(rec["last_turn"]),
				"last_gift_turn": int(rec.get("last_gift_turn", -1)),
			})
	return out


## FUT-47: rebuild _relations from the flat array (re-casting the float-decoded ints from JSON).
func _relations_from_array(arr: Array) -> void:
	_relations.clear()
	for r in arr:
		var d: Dictionary = r
		var a: int = int(d.get("a", -1))
		var t: int = int(d.get("t", -1))
		if a < 0 or t < 0:
			continue
		var betr: Array = []
		for b in d.get("betrayals", []):
			betr.append(int(b))
		if not _relations.has(a):
			_relations[a] = {}
		_relations[a][t] = {
			"attacks": int(d.get("attacks", 0)), "systems_taken": int(d.get("systems_taken", 0)),
			"betrayals": betr, "gifts": int(d.get("gifts", 0)), "last_turn": int(d.get("last_turn", -1)),
			"last_gift_turn": int(d.get("last_gift_turn", -1)),  # absent in pre-FUT-47-B saves → -1
		}


## Execute standing orders for a player at the start of their turn.
func _execute_standing_orders(player_id: int) -> void:
	if not standing_orders.has(player_id):
		return
	var orders_to_remove: Array[int] = []
	for i in range(standing_orders[player_id].size()):
		var order = standing_orders[player_id][i]
		var source_id: int = order["source_id"]
		var target_id: int = order["target_id"]

		var source_owner = _get_entity_owner(source_id)
		if source_owner != player_id:
			orders_to_remove.append(i)
			continue

		var source_fighters: int = 0
		var source_bombers: int = 0
		if source_id >= ShipTypes.STATION_ID_OFFSET:
			var idx = _find_station_by_id(source_id - ShipTypes.STATION_ID_OFFSET)
			if idx >= 0:
				source_fighters = stations[idx]["fighter_count"]
				source_bombers = stations[idx]["bomber_count"]
		elif source_id >= 0 and source_id < systems.size():
			source_fighters = systems[source_id].fighter_count
			source_bombers = systems[source_id].bomber_count

		var send_f: int = maxi(0, source_fighters - order["fighter_garrison"])
		var send_b: int = maxi(0, source_bombers - order["bomber_garrison"])
		if send_f + send_b <= 0:
			continue

		var source_pos: Vector2 = _get_entity_world_pos(source_id)
		var target_pos: Vector2 = _get_entity_world_pos(target_id)
		if source_pos == Vector2.ZERO or target_pos == Vector2.ZERO:
			continue
		var crossings = _get_shield_crossings(source_pos, target_pos, player_id, send_f, send_b)
		var blocked = false
		for effect in crossings:
			if effect["fighter_blocked"] and (effect["bomber_blocked"] or send_b == 0):
				blocked = true
				break
		if blocked:
			continue

		var distance: float = source_pos.distance_to(target_pos)
		if order.get("split_send", false) and send_f > 0 and send_b > 0:
			_create_order_fleet_waves(player_id, send_f, 0, source_id, target_id, distance)
			_create_order_fleet_waves(player_id, 0, send_b, source_id, target_id, distance)
		else:
			_create_order_fleet_waves(player_id, send_f, send_b, source_id, target_id, distance)

		if source_id >= ShipTypes.STATION_ID_OFFSET:
			var idx = _find_station_by_id(source_id - ShipTypes.STATION_ID_OFFSET)
			if idx >= 0:
				stations[idx]["fighter_count"] = maxi(0, stations[idx]["fighter_count"] - send_f)
				stations[idx]["bomber_count"] = maxi(0, stations[idx]["bomber_count"] - send_b)
		elif source_id >= 0 and source_id < systems.size():
			systems[source_id].remove_fighters(send_f)
			systems[source_id].remove_bombers(send_b)

	for i in range(orders_to_remove.size() - 1, -1, -1):
		standing_orders[player_id].remove_at(orders_to_remove[i])


func _create_order_fleet_waves(player_id: int, send_f: int, send_b: int, source_id: int, target_id: int, distance: float) -> void:
	var remaining_f: int = send_f
	var remaining_b: int = send_b
	# Pin every wave of this dispatch to the whole force's travel time so a pure-fighter tail wave does
	# not outrun the bomber-carrying main wave (piecemeal "2 then 40" assault). For a split_send order
	# each call is already single-composition, so this is a no-op there.
	var shared_arrival: int = current_turn + Fleet.calculate_travel_time(distance, send_f, send_b)
	while remaining_f + remaining_b > 0:
		var remaining_total: int = remaining_f + remaining_b
		var wave_size: int = mini(remaining_total, ShipTypes.MAX_FLEET_SIZE)
		var wave_f: int
		var wave_b: int
		if remaining_total <= ShipTypes.MAX_FLEET_SIZE:
			wave_f = remaining_f
			wave_b = remaining_b
		else:
			var f_ratio: float = float(remaining_f) / float(remaining_total)
			wave_f = int(round(f_ratio * wave_size))
			wave_f = mini(wave_f, remaining_f)
			wave_b = mini(wave_size - wave_f, remaining_b)
			if wave_f + wave_b < wave_size:
				wave_f = mini(wave_f + (wave_size - wave_f - wave_b), remaining_f)
		var _wave := Fleet.new(
			player_id, wave_f, source_id, target_id,
			current_turn, distance, wave_b
		)
		_wave.arrival_turn = shared_arrival  # keep every wave of this dispatch together
		fleets_in_transit.append(_wave)
		remaining_f -= wave_f
		remaining_b -= wave_b


## FUT-35: Draw golden contested-system rings (always visible, FoW-independent).
## Full ring for active contested systems; faded ring for pending-remove;
## pulsing ring for pending-add (preview). Animated ticks rotate over time.
const _CONTESTED_COLOR := Color(1.0, 0.82, 0.0, 0.92)
const _CONTESTED_RING_W := 3.0
const _CONTESTED_SEGMENTS := 28

func _draw_contested_markers() -> void:
	if _contested_system_ids.is_empty() and _contested_pending_remove < 0 and _contested_pending_add < 0:
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	for sid in _contested_system_ids:
		var sys := _find_system_node(sid)
		if sys == null: continue
		var sp := _world_to_screen(sys.position)
		var r := (sys._get_radius() + 9.0) * _map_zoom
		draw_arc(sp, r, 0.0, TAU, _CONTESTED_SEGMENTS, _CONTESTED_COLOR, DrawScale.w(self, _CONTESTED_RING_W))
		# 4 rotating tick marks
		for i in range(4):
			var angle := t * 0.6 + i * PI * 0.5
			var inner := sp + Vector2(cos(angle), sin(angle)) * (r + 1.0)
			var outer := sp + Vector2(cos(angle), sin(angle)) * (r + 6.0)
			draw_line(inner, outer, _CONTESTED_COLOR, DrawScale.w(self, 2.0))
	# Faded ring for system about to lose contested status
	if _contested_pending_remove >= 0:
		var sys := _find_system_node(_contested_pending_remove)
		if sys:
			var sp := _world_to_screen(sys.position)
			var r := (sys._get_radius() + 9.0) * _map_zoom
			draw_arc(sp, r, 0.0, TAU, _CONTESTED_SEGMENTS,
				Color(1.0, 0.82, 0.0, 0.3), DrawScale.w(self, _CONTESTED_RING_W))
	# Pulsing ring for incoming contested system
	if _contested_pending_add >= 0:
		var sys := _find_system_node(_contested_pending_add)
		if sys:
			var sp := _world_to_screen(sys.position)
			var r := (sys._get_radius() + 9.0) * _map_zoom
			var alpha := 0.35 + 0.35 * sin(t * 3.0)
			draw_arc(sp, r, 0.0, TAU, _CONTESTED_SEGMENTS,
				Color(1.0, 0.82, 0.0, alpha), DrawScale.w(self, _CONTESTED_RING_W))


## Draw standing order arrows in order mode.
func _draw_standing_order_arrows() -> void:
	if not standing_orders.has(current_player):
		return
	for i in range(standing_orders[current_player].size()):
		var order = standing_orders[current_player][i]
		var source_pos: Vector2 = _get_entity_world_pos(order["source_id"])
		var target_pos: Vector2 = _get_entity_world_pos(order["target_id"])
		if source_pos == Vector2.ZERO or target_pos == Vector2.ZERO:
			continue
		var total_dist = source_pos.distance_to(target_pos)
		if total_dist < 1.0:
			continue
		var direction = (target_pos - source_pos).normalized()
		var perpendicular = Vector2(-direction.y, direction.x)

		var is_sel: bool = (i == selected_order_idx)
		var is_hov: bool = (i == hovered_order_idx)

		var travel_turns = Fleet.calculate_travel_time(total_dist, 1, 0)
		var color_index = clampi(travel_turns - 1, 0, ARROW_COLORS.size() - 1)
		var base_color = ARROW_COLORS[color_index]

		var alpha: float = 0.7
		var width: float = ARROW_WIDTH
		if is_sel:
			alpha = 0.95
			width = ARROW_WIDTH + 1.0
		elif is_hov:
			alpha = 0.85
		var arrow_color = Color(base_color.r, base_color.g, base_color.b, alpha)

		var target_radius: float = STATION_DIAMOND_SIZE + 5
		if order["target_id"] < ShipTypes.STATION_ID_OFFSET and order["target_id"] < systems.size():
			target_radius = systems[order["target_id"]]._get_radius() + 10
		var arrow_end = target_pos - direction * target_radius

		draw_line(source_pos, arrow_end, arrow_color, DrawScale.w(self, width))
		var head_base = arrow_end - direction * ARROW_HEAD_SIZE
		var head_left = head_base + perpendicular * ARROW_HEAD_SIZE * 0.5
		var head_right = head_base - perpendicular * ARROW_HEAD_SIZE * 0.5
		draw_colored_polygon(PackedVector2Array([arrow_end, head_left, head_right]), arrow_color)

		if is_sel:
			var glow_color = Color(0.0, 0.9, 1.0)
			for g in range(4):
				var gw = width + 2.0 + g * 2.0
				var ga = 0.15 * (1.0 - float(g) / 4.0)
				var gc = Color(glow_color.r, glow_color.g, glow_color.b, ga)
				draw_line(source_pos, arrow_end, gc, DrawScale.w(self, gw))
			var glow_head_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.2)
			var glow_head_base = arrow_end - direction * (ARROW_HEAD_SIZE + 3)
			var glow_head_left = glow_head_base + perpendicular * (ARROW_HEAD_SIZE * 0.5 + 3)
			var glow_head_right = glow_head_base - perpendicular * (ARROW_HEAD_SIZE * 0.5 + 3)
			draw_colored_polygon(PackedVector2Array([arrow_end, glow_head_left, glow_head_right]), glow_head_color)

		var fg = order["fighter_garrison"]
		var bg = order["bomber_garrison"]
		var label_parts: Array[String] = []
		if fg > 0:
			label_parts.append("F:%d" % fg)
		if bg > 0:
			label_parts.append("B:%d" % bg)
		if label_parts.size() > 0:
			var label_text = " ".join(label_parts)
			var label_color = Color(base_color.r, base_color.g, base_color.b, 0.95)
			var mid_pos = source_pos.lerp(arrow_end, 0.5)
			var label_pos = _find_label_position(mid_pos, perpendicular, 16.0)
			var text_w = ThemeDB.fallback_font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var dx = label_pos.x - mid_pos.x
			if dx < -2.0:
				label_pos.x -= text_w
			elif absf(dx) <= 2.0:
				label_pos.x -= text_w * 0.5
			draw_string(ThemeDB.fallback_font, label_pos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, label_color)

		if is_hov or is_sel:
			var src_name = _get_entity_display_name(order["source_id"])
			var tgt_name = _get_entity_display_name(order["target_id"])
			system_info_label.text = _t("order_arrow_info") % [src_name, tgt_name, fg, bg]


## Game over → main menu. UI-39: routed through the shared teardown so it releases the same
## resources as every other menu return (LLM controllers, MP backend, star map nodes) — it used to
## only swap screens, leaving an MP connection alive after the game had ended.
func _on_restart_pressed() -> void:
	_abort_game_to_setup()


# ── FUT-05: Radar-Blip helpers ──────────────────────────────────────────────────

func _fleet_key(fleet: Fleet) -> String:
	if fleet.is_patrol:
		return "%d_patrol_%d_%d_%d" % [fleet.owner_id,
				int(fleet.waypoint.x), int(fleet.waypoint.y), fleet.departure_turn]
	if fleet.is_intercept:
		return "%d_intercept_%d_%d_%d" % [fleet.owner_id,
				int(fleet.intercept_point.x), int(fleet.intercept_point.y), fleet.departure_turn]
	if fleet.is_parked:
		return "%d_park_%d_%d_%d" % [fleet.owner_id,
				int(fleet.waypoint.x), int(fleet.waypoint.y), fleet.departure_turn]
	if fleet.is_reload:
		return "%d_reload_%d_%d_%d" % [fleet.owner_id,
				int(fleet.waypoint.x), int(fleet.waypoint.y), fleet.departure_turn]
	return "%d_%d_%d_%d" % [fleet.owner_id, fleet.source_system_id,
							fleet.target_system_id, fleet.departure_turn]


func _fleet_size_hint(signature: float) -> String:
	if signature < 10.0: return "klein"
	if signature < 30.0: return "mittel"
	if signature < 60.0: return "groß"
	return "massiv"


## Returns the point on segment (a->b) closest to p.
func _closest_point_on_segment(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	var len_sq := ab.dot(ab)
	if len_sq < 0.0001:
		return a
	return a + ab * clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)


## Returns {start, end} world positions for fleet's movement segment this turn.
## Returns empty dict if source or target position is unknown.
## World-space {src, tgt} of a fleet's current travel leg — the ONE place that resolves patrol legs,
## intercept free-space targets (target_system_id is -1, which would otherwise resolve to the world
## origin) and the marauder spawn fallback, so every fleet renderer (arrow, radar-blip trails) agrees.
## Callers keep their own ZERO/validity checks.
func _fleet_leg(fleet: Fleet) -> Dictionary:
	if fleet.is_patrol:
		if fleet.outbound:
			return {"src": _get_entity_world_pos(fleet.source_system_id), "tgt": fleet.waypoint}
		return {"src": fleet.waypoint, "tgt": _get_entity_world_pos(fleet.target_system_id)}
	if fleet.is_intercept:
		return {"src": _get_entity_world_pos(fleet.source_system_id), "tgt": fleet.intercept_point}
	if fleet.is_reload:
		return {"src": _get_entity_world_pos(fleet.source_system_id), "tgt": fleet.waypoint}
	if fleet.is_parked:
		# FUT-38: carrier flies source -> waypoint, then holds; the leg is always source->waypoint.
		# A re-parked carrier flies from its old hold point (spawn_position, source_system_id == -1).
		var psrc := _get_entity_world_pos(fleet.source_system_id)
		if psrc == Vector2.ZERO and fleet.spawn_position != Vector2.ZERO:
			psrc = fleet.spawn_position
		return {"src": psrc, "tgt": fleet.waypoint}
	var src_pos := _get_entity_world_pos(fleet.source_system_id)
	if src_pos == Vector2.ZERO and fleet.spawn_position != Vector2.ZERO:
		src_pos = fleet.spawn_position  # marauders have no source system
	return {"src": src_pos, "tgt": _get_entity_world_pos(fleet.target_system_id)}


func _get_fleet_segment(fleet: Fleet) -> Dictionary:
	var leg := _fleet_leg(fleet)
	var src_pos: Vector2 = leg["src"]
	var tgt_pos: Vector2 = leg["tgt"]
	# Intercept targets a free-space point (tgt), so only src must be valid; others need both endpoints.
	if src_pos == Vector2.ZERO or (not fleet.is_intercept and tgt_pos == Vector2.ZERO):
		return {}
	var total := float(fleet.arrival_turn - fleet.departure_turn)
	var p_end   := clampf(float(current_turn     - fleet.departure_turn) / total, 0.0, 1.0) if total > 0 else 1.0
	var p_start := clampf(float(current_turn - 1 - fleet.departure_turn) / total, 0.0, 1.0) if total > 0 else 0.0
	return {"start": src_pos.lerp(tgt_pos, p_start), "end": src_pos.lerp(tgt_pos, p_end)}


## Returns list of sensor source dicts for current player (stars + operative stations + own patrol fleets).
## Parameterized sensor-source builder used by Phase 4 shared-vision blip scan.
func _get_sensor_sources_for_player(pid: int) -> Array:
	var sources: Array = []
	for sys in systems:
		if sys.owner_id == pid:
			sources.append({
				"pos": sys.position,
				"base": ShipTypes.SENSOR_BASE_STAR,
				"per_ship": ShipTypes.SENSOR_PER_SHIP_STAR,
				"size_ratio": ShipTypes.SENSOR_SIZE_RATIO_STAR,
			})
	for station in stations:
		if station["owner_id"] == pid and station["operative"]:
			sources.append({
				"pos": station["position"],
				"base": ShipTypes.SENSOR_BASE_STATION,
				"per_ship": ShipTypes.SENSOR_PER_SHIP_STATION,
				"size_ratio": ShipTypes.SENSOR_SIZE_RATIO_STATION,
			})
	for fleet in fleets_in_transit:
		if fleet.is_patrol and fleet.owner_id == pid:
			var seg = _get_fleet_segment(fleet)
			if not seg.is_empty():
				sources.append({
					"pos": seg["start"].lerp(seg["end"], 0.5),
					"base": ShipTypes.SENSOR_BASE_PATROL,
					"per_ship": ShipTypes.SENSOR_PER_SHIP_PATROL,
					"size_ratio": ShipTypes.SENSOR_SIZE_RATIO_PATROL,
				})
	return sources


func _get_sensor_sources() -> Array:
	return _get_sensor_sources_for_player(current_player)


## Writes the dim previous-turn companion blip for a detection already recorded under `key`.
##
## Two blips one turn apart are what makes a contact's heading and speed readable at all — and
## therefore what makes interception (EF-20) possible — so every detection path has to produce one,
## own sensors and a partner's shared sensors alike (AL-49a). This used to be copy-pasted into the
## own-sensor branches only, which is exactly how the Phase 4 shared-detection branches ended up
## without it: an ally-provided contact showed a position but never a direction.
## `mem` is the blip dictionary to write into (`_fleet_blip_memory` locally, the per-player slice of
## `_mp_blip_memory` on the server) — Dictionary is a reference type, so this mutates the caller's.
func _write_blip_trail(mem: Dictionary, fleet: Fleet, key: String, hint: String) -> void:
	var total_tt: int = fleet.arrival_turn - fleet.departure_turn
	if total_tt <= 1 or current_turn - 1 <= fleet.departure_turn:
		return  # One-turn hop, or it only departed last turn: no earlier position to show
	var leg := _fleet_leg(fleet)
	var p_prev := clampf(float(current_turn - 1 - fleet.departure_turn) / float(total_tt), 0.0, 1.0)
	mem["dim_" + key] = {
		"pos": (leg["src"] as Vector2).lerp(leg["tgt"], p_prev), "turn": current_turn - 1,
		"size_hint": hint, "owner_id": fleet.owner_id,
	}


## Removes blip memory entries older than the previous turn.
func _purge_blip_memory() -> void:
	var to_erase: Array = []
	for key in _fleet_blip_memory:
		if _fleet_blip_memory[key]["turn"] < current_turn - 1:
			to_erase.append(key)
	for key in to_erase:
		_fleet_blip_memory.erase(key)


# ── FUT-06: Game Options helpers ───────────────────────────────────────────────

## Button colour scheme:
##   selected/active  -> cyan  Color(0, 1, 1)
##   available        -> white Color(1, 1, 1)
##   unavailable      -> dim   Color(0.45, 0.45, 0.45)
const BTN_ACTIVE    := Color(0.0, 1.0, 1.0)   # cyan  — currently selected
const BTN_AVAILABLE := Color(1.0, 1.0, 1.0)   # white — selectable
const BTN_DIM       := Color(0.45, 0.45, 0.45) # dim   — not available

func _opt_btn(btn: Button, selected: bool) -> void:
	btn.button_pressed = selected
	btn.modulate = BTN_ACTIVE if selected else BTN_AVAILABLE


func _select_galaxy(size: String) -> void:
	game_galaxy_size = size
	_opt_btn(galaxy_s_btn, size == "small")
	_opt_btn(galaxy_m_btn, size == "medium")
	_opt_btn(galaxy_l_btn, size == "large")
	_persist_setup()


func _select_combat(mode: String) -> void:
	_sp_combat_mode = mode
	var bonus_map = {"aggressive": 1.0, "standard": Combat.DEFENDER_BONUS, "defensive": 2.0}
	game_defender_bonus = bonus_map.get(mode, Combat.DEFENDER_BONUS)
	_opt_btn(combat_a_btn, mode == "aggressive")
	_opt_btn(combat_s_btn, mode == "standard")
	_opt_btn(combat_d_btn, mode == "defensive")
	_persist_setup()


func _select_fow(enabled: bool) -> void:
	game_fow_enabled = enabled
	_opt_btn(fow_on_btn,  enabled)
	_opt_btn(fow_off_btn, not enabled)
	_persist_setup()


func _select_victory(mode: String) -> void:
	game_victory_condition = mode
	_opt_btn(victory_conq_btn, mode == "conquest")
	_opt_btn(victory_d75_btn,  mode == "dom75")
	_opt_btn(victory_d60_btn,  mode == "dom60")
	_persist_setup()


func _select_rebels(enabled: bool) -> void:
	game_rebels_enabled = enabled
	_opt_btn(rebels_on_btn,  enabled)
	_opt_btn(rebels_off_btn, not enabled)
	_persist_setup()


func _select_marauders(enabled: bool) -> void:
	game_marauders_enabled = enabled
	_opt_btn(marauders_on_btn,  enabled)
	_opt_btn(marauders_off_btn, not enabled)
	_persist_setup()


func _select_contested(enabled: bool) -> void:
	game_contested_enabled = enabled
	_opt_btn(contested_on_btn,  enabled)
	_opt_btn(contested_off_btn, not enabled)
	_persist_setup()


func _select_allied_victory(enabled: bool) -> void:
	game_allied_victory = enabled
	_opt_btn(allied_victory_on_btn,  enabled)
	_opt_btn(allied_victory_off_btn, not enabled)
	_persist_setup()


# FUT-45 P3: optional-module toggles. _select_diplomacy enforces the dependency (allied-victory needs
# diplomacy) directly in the UI so the two stay consistent (mirrors Ruleset.normalize).
func _select_diplomacy(enabled: bool) -> void:
	game_diplomacy_enabled = enabled
	_opt_btn(diplomacy_on_btn,  enabled)
	_opt_btn(diplomacy_off_btn, not enabled)
	if not enabled and game_allied_victory:
		_select_allied_victory(false)  # no alliances → no shared win
	_persist_setup()


func _select_stations(enabled: bool) -> void:
	game_stations_enabled = enabled
	_opt_btn(stations_on_btn,  enabled)
	_opt_btn(stations_off_btn, not enabled)
	if not enabled and game_carriers_enabled:
		_select_carriers(false)  # carriers are built at a station
	_persist_setup()


func _select_shields(enabled: bool) -> void:
	game_shields_enabled = enabled
	_opt_btn(shields_on_btn,  enabled)
	_opt_btn(shields_off_btn, not enabled)
	_persist_setup()


func _select_raid(enabled: bool) -> void:
	game_raid_enabled = enabled
	_opt_btn(raid_on_btn,  enabled)
	_opt_btn(raid_off_btn, not enabled)
	_persist_setup()


func _select_patrols(enabled: bool) -> void:
	game_patrols_enabled = enabled
	_opt_btn(patrols_on_btn,  enabled)
	_opt_btn(patrols_off_btn, not enabled)
	_persist_setup()


func _select_intercept(enabled: bool) -> void:
	game_intercept_enabled = enabled
	_opt_btn(intercept_on_btn,  enabled)
	_opt_btn(intercept_off_btn, not enabled)
	_persist_setup()


# Carriers are BUILT at a station (FUT-38) — turning carriers ON forces stations ON; turning stations OFF
# forces carriers OFF (in _select_stations). Intercept is independent (the counter stays optional).
func _select_carriers(enabled: bool) -> void:
	game_carriers_enabled = enabled
	_opt_btn(carriers_on_btn,  enabled)
	_opt_btn(carriers_off_btn, not enabled)
	if enabled and not game_stations_enabled:
		_select_stations(true)
	_persist_setup()


## FUT-45 P5: apply a module preset to every toggle (via the _select_* setters so the buttons + persistence
## update). Prerequisites first (diplomacy before allied-victory; stations + intercept before carriers) so
## the dependency callbacks land consistently.
func _apply_preset(preset: String) -> void:
	var r: Ruleset
	match preset:
		"full": r = Ruleset.preset_full()
		"ai_friendly": r = Ruleset.preset_ai_friendly()
		"classic": r = Ruleset.preset_classic()
		_: return  # "custom" is a display-only state — selecting it keeps the current toggles unchanged
	_select_fow(r.fow)
	_select_rebels(r.rebellion)
	_select_marauders(r.marauders)
	_select_contested(r.contested)
	_select_diplomacy(r.diplomacy)
	_select_allied_victory(r.allied_victory)
	_select_stations(r.stations)
	_select_intercept(r.intercept)
	_select_carriers(r.carriers)
	_select_shields(r.shields)
	_select_raid(r.raid_mode)
	_select_patrols(r.patrols)
	_sync_preset_selector()


## Build a Ruleset that mirrors the current setup-screen toggles (no side effects on the toggles themselves).
func _current_ruleset_from_toggles() -> Ruleset:
	var r := Ruleset.new()
	r.fow = game_fow_enabled
	r.rebellion = game_rebels_enabled
	r.marauders = game_marauders_enabled
	r.contested = game_contested_enabled
	r.allied_victory = game_allied_victory
	r.diplomacy = game_diplomacy_enabled
	r.stations = game_stations_enabled
	r.shields = game_shields_enabled
	r.raid_mode = game_raid_enabled
	r.patrols = game_patrols_enabled
	r.intercept = game_intercept_enabled
	r.carriers = game_carriers_enabled
	r.normalize()
	return r


## FUT-45 P5: keep the preset dropdown in sync with the actual toggles — show the matching preset if the
## current combination equals one, otherwise "Custom". Called after every toggle change and on load, so the
## selector never lies about the active configuration. Setting .selected does not emit item_selected → no loop.
func _sync_preset_selector() -> void:
	if preset_option == null:
		return
	var cur: Dictionary = _current_ruleset_from_toggles().to_dict()
	var match_meta := "custom"
	if cur == Ruleset.preset_full().to_dict():
		match_meta = "full"
	elif cur == Ruleset.preset_ai_friendly().to_dict():
		match_meta = "ai_friendly"
	elif cur == Ruleset.preset_classic().to_dict():
		match_meta = "classic"
	for i in range(preset_option.item_count):
		if str(preset_option.get_item_metadata(i)) == match_meta:
			preset_option.selected = i
			return


## Relocalize the preset dropdown item labels by metadata (the items are populated once, before the
## language is loaded). set_item_text keeps selection + metadata intact.
func _refresh_preset_labels() -> void:
	if preset_option == null:
		return
	var label_for := {"full": "preset_full", "ai_friendly": "preset_ai_friendly",
		"classic": "preset_classic", "custom": "preset_custom"}
	for i in range(preset_option.item_count):
		var meta := str(preset_option.get_item_metadata(i))
		if label_for.has(meta):
			preset_option.set_item_text(i, _t(label_for[meta]))


# ── FUT-22: Multiplayer integration ───────────────────────────────────────────

func _on_multiplayer_pressed() -> void:
	var packed = load("res://scenes/multiplayer_lobby.tscn")
	if packed == null:
		push_error("WRS: failed to load multiplayer_lobby.tscn")
		return
	var lobby = packed.instantiate()
	if lobby == null:
		push_error("WRS: failed to instantiate multiplayer lobby")
		return
	add_child(lobby)
	setup_screen.visible = false
	lobby.game_ready.connect(_on_lobby_game_ready.bind(lobby))
	lobby.back_pressed.connect(_on_lobby_back.bind(lobby))


func _on_lobby_back(lobby: Node) -> void:
	lobby.queue_free()
	_show_setup_screen()


func _on_lobby_game_ready(backend: NetworkGameBackend, player_id: int, lobby: Node) -> void:
	lobby.queue_free()
	_start_multiplayer_game(backend, player_id)


## Initialize a multiplayer game from a network backend.
## Creates StarSystem nodes from the first server state snapshot.
func _start_multiplayer_game(backend: NetworkGameBackend, player_id: int) -> void:
	_reconnect_countdowns.clear()
	_waiting_missing_ids.clear()
	_network_backend = backend
	_mp_game_code = backend.game_code
	save_button.visible = false  # Server handles persistence; local save is meaningless in MP
	_network_backend.state_updated.connect(_on_network_state_updated)
	_network_backend.combat_reports_ready.connect(_on_network_combat_reports)
	_network_backend.waiting_for_players.connect(_on_network_waiting)
	_network_backend.game_over.connect(_on_network_game_over)
	_network_backend.player_disconnected.connect(_on_network_player_disconnected)
	_network_backend.player_reconnected.connect(_on_network_player_reconnected)
	_network_backend.player_ai_takeover.connect(_on_network_player_ai_takeover)
	_network_backend.player_self_eliminated.connect(_on_network_player_self_eliminated)
	_network_backend.chat_message_received.connect(_on_network_chat_message)
	_network_backend.chat_history_received.connect(_on_network_chat_history)
	_network_backend.alliance_event.connect(_on_network_alliance_event)
	_network_backend.order_rejected.connect(_on_network_order_rejected)  # #57

	var initial_state = _network_backend.get_game_state()
	if not initial_state.is_empty():
		_init_universe_from_state(initial_state, player_id)
	# If state not yet available, _on_network_state_updated will handle it


## Create a full game universe from a server-sent state snapshot.
## Called once at game start; subsequent updates use _apply_network_state().
func _init_universe_from_state(state: Dictionary, player_id: int) -> void:
	# Clear any previous game
	for system in systems:
		system.queue_free()
	systems.clear()
	fleets_in_transit.clear()
	players.clear()
	system_memory.clear()
	_stats_history.clear()  # FUT-48: a new game must not inherit the old curve
	_stats_combat.clear()
	_stats_combat_foes.clear()
	_stats_territory.clear()
	_stats_combat_done.clear()
	pending_combat_reports.clear()
	_report_pre_snapshots.clear()
	_report_suspense_active = false
	_hotseat_orders.clear()  # FUT-46 hotseat order queue
	_hotseat_snapshot.clear()
	_hotseat_snapshot_turn = -1
	_pending_intercept_markers.clear()
	destroyed_stations.clear()
	shield_lines.clear()
	shield_activations.clear()
	for station in stations:
		if station.has("node") and station["node"]:
			station["node"].queue_free()
	stations.clear()
	next_station_id = 0
	alliances.clear()
	alliance_negotiations.clear()
	bloc_motions.clear()
	gift_fleet_mode = false
	_llm_prefetch.clear()  # FUT-46: drop stale AI decisions on (re)init; the round is re-prefetched fresh
	                       # by the following player transition (SP load restores it on start-of-round state)

	# FUT-45 MP: adopt the server's active-module ruleset so this client's UI gates (chat/diplomacy buttons,
	# build-station, raid checkbox, patrol/intercept/carrier actions) match the host's game options. Missing
	# key (old server) → from_dict defaults everything on = FULL.
	game_ruleset = Ruleset.from_dict(state.get("ruleset", {}))
	_apply_ruleset_ui()

	# Rebuild players
	for pd in state["players"]:
		players.append(Player.from_dict(pd))
	player_count = players.size()

	# Rebuild StarSystem nodes sorted by system_id (systems[id] must equal id)
	var system_dicts: Array = state["systems"].duplicate()
	system_dicts.sort_custom(func(a, b): return a["system_id"] < b["system_id"])
	for sd in system_dicts:
		var node = star_system_scene.instantiate() as StarSystem
		node.system_id = sd["system_id"]
		node.system_name = sd["system_name"]
		node.production_rate = sd["production_rate"]  # needed before _ready() finishes sizing
		systems_container.add_child(node)
		node.global_position = Vector2(sd["position_x"], sd["position_y"])
		node.apply_dict(sd)
		node.system_clicked.connect(_on_system_clicked)
		node.system_double_clicked.connect(_on_system_double_clicked)
		node.system_right_clicked.connect(_on_system_right_clicked)
		node.system_hover_started.connect(_on_system_hover_started)
		node.system_hover_ended.connect(_on_system_hover_ended)
		systems.append(node)

	current_player = player_id
	current_turn = state["turn"]
	game_fow_enabled = state.get("fow_enabled", true)
	game_started = true
	game_ended = false

	if _touch_mode:
		_zoom_to_fit()

	# Apply remaining state (fleets, shields, memory, stations)
	_apply_network_state(state)

	# Show game UI
	setup_screen.visible = false
	$HUD/TopBar.visible = true
	$HUD/BottomBar.visible = true
	transition_screen.visible = false
	end_turn_button.disabled = false
	end_turn_button.text = _t("end_turn")
	_update_ui()
	queue_redraw()


## Update an already-initialized game with a new server state snapshot.
func _apply_network_state(state: Dictionary) -> void:
	# Restore system memory first — needed for show_remembered_info() below.
	system_memory = GameStateSerializer.restore_system_memory(state["system_memory"])
	standing_orders = GameStateSerializer.restore_standing_orders(state["standing_orders"])

	# Update system game-logic state; create nodes for newly-visible systems.
	# The server controls FoW completely: it sends only what this player may see.
	# Visual state is driven by server-sent flags (fow_visible / fow_remembered),
	# so no client-side FoW recomputation is needed.
	var systems_by_id: Dictionary = {}
	for sys in systems:
		systems_by_id[sys.system_id] = sys
	var player_memory: Dictionary = system_memory.get(current_player, {})
	for sd in state["systems"]:
		var sid: int = sd["system_id"]
		var sys: StarSystem
		if systems_by_id.has(sid):
			sys = systems_by_id[sid]
			sys.apply_dict(sd)
		else:
			# Newly visible system — create a StarSystem node for it
			var node = star_system_scene.instantiate() as StarSystem
			node.system_id = sid
			node.system_name = sd["system_name"]
			node.production_rate = sd["production_rate"]
			systems_container.add_child(node)
			node.global_position = Vector2(sd["position_x"], sd["position_y"])
			node.apply_dict(sd)
			node.system_clicked.connect(_on_system_clicked)
			node.system_double_clicked.connect(_on_system_double_clicked)
			node.system_right_clicked.connect(_on_system_right_clicked)
			node.system_hover_started.connect(_on_system_hover_started)
			node.system_hover_ended.connect(_on_system_hover_ended)
			systems.append(node)
			sys = node
		# Apply visual state based on server-sent FoW flags.
		# fow_remembered: seen before, now out of range — show grayed memory.
		# fow_visible: in range but not owned — show with hidden troop counts.
		# neither flag: own system or FoW disabled (full data) — show fully.
		var mem: Dictionary = player_memory.get(sid, {})
		if sd.get("fow_remembered", false):
			sys.show_remembered_info(mem)
		elif sd.get("fow_visible", false):
			sys.show_hidden_info(mem)
		else:
			sys.show_system()

	# Rebuild fleet list.
	# Preserve optimistic own fleets: mid-turn state_updates (e.g. alliance events) do not
	# include pending orders yet — keep local own fleets that the server hasn't confirmed.
	var _optimistic: Array[Fleet] = []
	for f in fleets_in_transit:
		if f.owner_id == current_player:
			_optimistic.append(f)
	fleets_in_transit.clear()
	for fd in state["fleets"]:
		fleets_in_transit.append(Fleet.from_dict(fd))
	# Re-add optimistic fleets not yet in server state
	for of in _optimistic:
		var already := false
		for sf in fleets_in_transit:
			if sf.owner_id == of.owner_id and sf.source_system_id == of.source_system_id \
					and sf.target_system_id == of.target_system_id \
					and sf.departure_turn == of.departure_turn:
				already = true
				break
		if not already:
			fleets_in_transit.append(of)

	# Shield lines and activations
	shield_lines = state["shield_lines"].duplicate(true)
	shield_activations = state["shield_activations"].duplicate(true)

	# Stations: update data, preserve existing scene nodes
	var existing_nodes: Dictionary = {}
	for st in stations:
		existing_nodes[st["id"]] = st.get("node", null)
	stations.clear()
	for sd in state["stations"]:
		var st = GameStateSerializer.station_from_dict(sd)
		if existing_nodes.has(st["id"]):
			st["node"] = existing_nodes[st["id"]]
		stations.append(st)

	# Cache server-computed dominance (server has full game state; client has FoW-filtered view)
	if state.has("dominance"):
		_server_dominance = float(state["dominance"])

	current_turn = state["turn"]
	if state.has("fow_enabled"):
		game_fow_enabled = state["fow_enabled"]

	# Fleet blip memory (FUT-05 Phase 2/3): restore from save or from server-computed blips.
	# If two server states arrive in the same Godot frame (before _draw() fires), rescue
	# any dim blips from the first state so they survive into the second state's render.
	var _rescued_dim_blips: Dictionary = {}
	if not server_mode and not _blip_draw_happened and not game_fow_enabled:
		for key in _fleet_blip_memory:
			var entry = _fleet_blip_memory[key]
			if entry["turn"] != current_turn - 1:
				continue  # Not a dim blip in the current (unrendered) state
			if entry.get("owner_id", -1) == current_player:
				continue
			_rescued_dim_blips[key] = entry
	if not server_mode:
		_blip_draw_happened = false

	# Save previous blip state first — used below to create dim trail for FoW-Off arrivals.
	var _prev_blip_memory: Dictionary = _fleet_blip_memory.duplicate()
	var _raw_server_blips: Dictionary = state.get("fleet_blip_memory", {})
	_fleet_blip_memory = GameStateSerializer.restore_fleet_blip_memory(
		_raw_server_blips, current_turn - 1)

	# FoW-Off in MP: add a current-turn active blip for every in-transit enemy fleet.
	# Skip fleets that arrive THIS turn: let their previous-turn active entry age to dim.
	if not game_fow_enabled:
		for fleet in fleets_in_transit:
			if fleet.owner_id == current_player:
				continue
			if fleet.arrival_turn == current_turn:
				continue
			var seg = _get_fleet_segment(fleet)
			if not seg.is_empty():
				var sig := fleet.fighter_count + fleet.bomber_count * 1.5 + fleet.carrier_count * ShipTypes.CARRIER_SIGNATURE_WEIGHT
				var key := _fleet_key(fleet)
				_fleet_blip_memory[key] = {
					"pos": seg["end"], "turn": current_turn,
					"size_hint": _fleet_size_hint(sig), "owner_id": fleet.owner_id,
				}
				# This used to carry its own hand-rolled copy of the leg geometry that predated
				# _fleet_leg() and never grew the reload/parked/marauder cases — a marauder
				# (source_system_id = -1) got its trail drawn from the map origin. The helper
				# handles all of them.
				_write_blip_trail(_fleet_blip_memory, fleet, key, _fleet_size_hint(sig))

	# FoW-Off in MP: promote previous-turn active blip to dim for any fleet that is no
	# longer in transit (arrived). Runs after the active loop so _fleet_blip_memory.has(key)
	# correctly skips in-transit fleets — their key was just written by the active loop.
	if not game_fow_enabled:
		for key in _prev_blip_memory:
			var entry = _prev_blip_memory[key]
			if entry["turn"] != current_turn - 1:
				continue  # Too old — don't promote
			if _fleet_blip_memory.has(key):
				continue  # Active loop or server already wrote an entry for this key
			if entry.get("owner_id", -1) == current_player:
				continue  # Never show own-fleet blips
			_fleet_blip_memory[key] = entry  # dim entry (turn = current_turn - 1)

	# Inject rescued dim blips (from a skipped frame) if nothing else provided them.
	if not game_fow_enabled:
		for key in _rescued_dim_blips:
			if _fleet_blip_memory.has(key):
				continue
			var rescued = _rescued_dim_blips[key].duplicate()
			rescued["turn"] = current_turn - 1
			_fleet_blip_memory[key] = rescued

	# FoW visual state is already applied per-system above from server flags.
	# _update_fog_of_war() is only for the local single-player path.

	# FUT-29: read alliance / negotiation data from server snapshot. Normalise — JSON.parse_string
	# turned every number into a float, which breaks `in`/`.has()` checks downstream (see the
	# _normalize_alliances/_normalize_negotiations doc comment).
	alliance_negotiations = _normalize_negotiations(state.get("negotiations", []))
	alliances = _normalize_alliances(state.get("alliances", []))
	_mp_alliance_candidates = []
	for c in state.get("alliance_candidates", []):
		_mp_alliance_candidates.append(int(c))   # same JSON float→int hazard as the two normalisers above
	# ToDo #164 (protocol v12) — keys arrive as strings over JSON, and the values as floats; both are
	# normalised here for the same reason as everything else on this path.
	_mp_candidate_blocs = {}
	for k in (state.get("alliance_candidate_blocs", {}) as Dictionary):
		_mp_candidate_blocs[int(str(k))] = int(state["alliance_candidate_blocs"][k])
	# Stufe 3′f/3′g — motions arrive already filtered to the ones this player votes on (protocol v9).
	_mp_bloc_motions = []
	for m in state.get("bloc_motions", []):
		var mm: Dictionary = (m as Dictionary).duplicate()
		for k in ["target", "value", "proposer", "agreed_count", "voters_total", "expires_turn"]:
			mm[k] = int(mm.get(k, 0))
		_mp_bloc_motions.append(mm)
	# FUT-34: restore marauder state from server snapshot
	_next_marauder_turn = int(state.get("next_marauder_turn", state.get("next_raid_turn", _next_marauder_turn)))
	_marauder_held_systems = state.get("marauder_held_systems", state.get("raider_held_systems", _marauder_held_systems))
	_contested_system_ids.clear()
	for v in state.get("contested_system_ids", []):
		_contested_system_ids.append(int(v))
	_next_contested_rotation_turn = int(state.get("next_contested_rotation_turn", 0))
	_contested_pending_remove = int(state.get("contested_pending_remove", -1))
	_contested_pending_add = int(state.get("contested_pending_add", -1))
	_contested_double_prod = state.get("contested_double_prod", {})
	_contested_pvp_happened = state.get("contested_pvp_happened", {})
	# Recompute D-button notify from snapshot so a player returning after being
	# offline doesn't miss that their partner changed or approved terms.
	_unseen_neg_ids.clear()
	for neg in alliance_negotiations:
		var partner_id: int = neg.get("partner_id", -1)
		var neg_id: String = neg.get("negotiation_id", "")
		# Partner last changed terms → mark as unread
		if neg.get("last_modified_by", -1) == partner_id:
			if neg_id != "":
				_unseen_neg_ids[neg_id] = true
		# Partner approved but we haven't yet → also worth highlighting
		elif neg.get("partner_approved", false) and not neg.get("my_approved", false):
			if neg_id != "":
				_unseen_neg_ids[neg_id] = true
	if not _unseen_neg_ids.is_empty():
		_diplomacy_notify = true
	if _diplomacy_panel_open:
		_refresh_diplomacy_panel()

	_record_stats_history()  # FUT-48: one entry per received round; missed rounds stay missing
	_update_ui()
	queue_redraw()


## Called when the server sends a new game state (initial or after turn resolution).
## #57: the server refused an order this client had already applied to its own board.
## With the wait lock in place (see _orders_locked) the "turn already submitted" case should no
## longer be reachable, so this is the safety net that makes a slip visible instead of leaving a
## fleet on screen that nobody else can see. Validation rejections land here too — those were
## equally silent before. The optimistic local change is NOT rolled back here (that would need a
## per-order inverse); it disappears with the next authoritative snapshot at turn resolution.
func _on_network_order_rejected(reason: String, _order: Dictionary) -> void:
	if reason == "turn already submitted":
		system_info_label.text = _t("orders_locked_wait")
	else:
		system_info_label.text = _t("order_rejected_reason") % reason
	print("[MP] order rejected by server: %s" % reason)


func _on_network_state_updated() -> void:
	var state = _network_backend.get_game_state()
	if state.is_empty():
		return

	if not game_started:
		# First state received after lobby — initialize universe
		_init_universe_from_state(state, _network_backend.get_local_player_id())
		return

	# Re-enable End Turn button after turn resolution
	end_turn_button.disabled = false
	_mp_orders_submitted = false
	_mp_deadline_unix = 0.0  # cleared until the server sends the new deadline via waiting_for_players
	if _mp_slow_mode:
		end_turn_button.text = _t("submit_orders")
		end_turn_button.tooltip_text = _t("tt_submit_slow")
		# Close any open panels — the turn resolved while the player was actively playing
		send_panel.visible = false
		action_panel.visible = false
		patrol_panel.visible = false
		intercept_panel.visible = false
		station_action_panel.visible = false
		order_config_panel.visible = false
		selected_system = null
		patrol_mode = false
		intercept_mode = false
		order_mode = false
		station_placement_mode = false
	else:
		end_turn_button.text = _t("end_turn")
	transition_screen.visible = false
	_mp_waiting_lock = false  # #54: new round's data is here, actions unblock again
	_waiting_missing_ids.clear()

	# Combat-report suspense (C-24, MP): the star state the client currently shows IS this round's
	# pre-combat state (last thing it knew). Snapshot it BEFORE applying the post-combat server state, so
	# _on_network_combat_reports can hide each battle's outcome until its report is read. Drop any stale
	# override first so the capture reads real values.
	_clear_report_suspense()
	_capture_star_snapshots_for_suspense()

	_apply_network_state(state)


## Called when the server sends combat reports after turn resolution.
func _on_network_combat_reports(reports: Array) -> void:
	if reports.is_empty():
		return
	pending_combat_reports[current_player] = reports
	_accumulate_combat_stats(current_player, reports, current_turn)  # FUT-48 §4.4
	# Populate persistent intercept markers from JSON-safe fields in the received reports
	_pending_intercept_markers.clear()
	for rpt in reports:
		if rpt.get("is_intercept_report", false):
			var ipos := Vector2(rpt.get("intercept_pos_x", 0.0), rpt.get("intercept_pos_y", 0.0))
			var iowner: int = int(rpt.get("intercept_owner_id", -1))
			_pending_intercept_markers.append({"pos": ipos, "owner_id": iowner})
	current_report_index = 0
	_apply_report_suspense()  # hide each battle's outcome until its report is reached (C-24)
	_show_combat_report()


## Called when the server notifies about submission status (FUT-22/FUT-28).
func _on_network_waiting(ready: Array, missing: Array, slow_mode: bool, deadline_unix: float) -> void:
	_mp_slow_mode = slow_mode
	_mp_deadline_unix = deadline_unix
	# JSON.parse_string converts all numbers to float — normalise to int for safe comparison
	var missing_ids: Array[int] = []
	for v in missing:
		missing_ids.append(int(v))
	var local_id = _network_backend.get_local_player_id()
	# If local player is still in the missing list, keep game UI active
	if local_id in missing_ids:
		_mp_waiting_lock = false  # #54: (re)confirm — covers a slow-mode retract landing here too
		# FUT-28: update button label when server confirms retract or new turn starts
		if _mp_slow_mode:
			_mp_orders_submitted = false
			end_turn_button.text = _t("submit_orders")
			end_turn_button.disabled = false
			end_turn_button.tooltip_text = _t("tt_submit_slow")
			_mp_deadline_tick = 0.0  # force immediate countdown display
			_update_slow_mode_deadline_label()
		return
	# Local player has submitted
	if _mp_slow_mode:
		# Slow mode: don't show blocking overlay — player can still view the board
		_mp_orders_submitted = true
		_mp_deadline_tick = 0.0  # force immediate label update
		_waiting_missing_ids = missing_ids
		_update_slow_mode_deadline_label()
		return
	_waiting_missing_ids = missing_ids
	if not _reconnect_countdowns.is_empty():
		# A genuine disconnect is in play — keep the more disruptive full-screen overlay for that;
		# #54 only lightens the common "still waiting on other humans" case.
		transition_screen.visible = true
		if continue_button:
			continue_button.visible = false
		_update_waiting_label()
		return
	# #54: normal-mode wait — board stays visible/interactive (chat/diplomacy/select-info keep
	# working); confirm the lock (already set optimistically in _on_end_turn_pressed) and show
	# status in turn_label instead of a blocking overlay.
	_mp_waiting_lock = true
	_cancel_all_action_modes()  # #57: the lock is only real once nothing mutating is still open
	_update_mp_waiting_label()


## FUT-28: Update the turn_label with remaining deadline time (slow mode).
## Shown to all connected players regardless of submission state.
func _update_slow_mode_deadline_label() -> void:
	if not _mp_slow_mode or _mp_deadline_unix <= 0.0:
		return
	var secs_left := int(_mp_deadline_unix - Time.get_unix_time_from_system())
	secs_left = max(0, secs_left)
	var hours := secs_left / 3600
	var mins  := (secs_left % 3600) / 60
	turn_label.text = _t("time_left") % [current_turn, hours, mins]
	if _mp_orders_submitted:
		end_turn_button.tooltip_text = _t("retract_deadline") % [hours, mins]


## Called when the server signals the game is over.
func _on_network_game_over(winner_id: int, ally_id: int = -1) -> void:
	game_ended = true
	_reconnect_countdowns.clear()
	_waiting_missing_ids.clear()
	# Remove local token — the game is finished, no reconnect possible anymore
	if not _mp_game_code.is_empty():
		_remove_mp_token(_mp_game_code)
		_mp_game_code = ""
	if _network_backend:
		_network_backend.stop()
		_network_backend = null
	_mp_slow_mode = false
	_mp_orders_submitted = false
	_mp_deadline_unix = 0.0
	_mp_waiting_lock = false
	_show_game_over(winner_id, ally_id)


## Called when the server tells this client it has been eliminated (game still ongoing).
func _on_network_player_self_eliminated() -> void:
	_show_eliminated()


## Show an "eliminated" screen for the local player in a multiplayer game.
## The game is not over yet (other players continue); this player has no more assets.
func _show_eliminated() -> void:
	if game_ended:
		return  # game_over already fired; don't double-show
	game_ended = true
	transition_screen.visible = false
	combat_report_screen.visible = false
	game_over_blocker.visible = true
	# CH-24: eliminated player can still chat — make blocker non-blocking for input.
	# game_ended = true already prevents all game actions.
	game_over_blocker.mouse_filter = Control.MOUSE_FILTER_PASS
	game_over_screen.visible = true
	winner_label.text = _t("eliminated")
	winner_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3, 1.0))


## Remove all saved tokens for a multiplayer game code from the local token cache.
func _remove_mp_token(code: String) -> void:
	const TOKEN_FILE = "user://mp_tokens.json"
	if not FileAccess.file_exists(TOKEN_FILE):
		return
	var f = FileAccess.open(TOKEN_FILE, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary and parsed.erase(code):
		var fw = FileAccess.open(TOKEN_FILE, FileAccess.WRITE)
		if fw:
			fw.store_string(JSON.stringify(parsed))


## Called when a remote player disconnects mid-game.
func _on_network_player_disconnected(player_id: int, reconnect_timeout: float) -> void:
	if reconnect_timeout > 0.0:
		_reconnect_countdowns[player_id] = reconnect_timeout
	_update_waiting_label()


## Called when a remote player successfully reconnects.
func _on_network_player_reconnected(player_id: int) -> void:
	_reconnect_countdowns.erase(player_id)
	_update_waiting_label()


## Called when the server permanently hands a disconnected player's slot to AI.
func _on_network_player_ai_takeover(player_id: int) -> void:
	_reconnect_countdowns.erase(player_id)
	_update_waiting_label()


func _on_network_chat_message(msg: Dictionary) -> void:
	var entry: Dictionary = msg.duplicate()
	entry["sealed"] = false
	var is_own: bool = entry["sender_id"] == _network_backend.get_local_player_id()
	entry["read"] = is_own
	_chat_messages.append(entry)
	if not is_own:
		if chat_panel.visible:
			var sel := _chat_selected_recipient
			var shows_this_msg: bool = (sel == -2 and entry.get("recipient_id", -99) == -1) \
				or (sel == ShipTypes.CHAT_RECIPIENT_BLOC
					and entry.get("recipient_id", -99) == ShipTypes.CHAT_RECIPIENT_BLOC) \
				or (sel == entry.get("sender_id", -99))
			if shows_this_msg:
				_refresh_chat_display()
				return
		_chat_has_unread = true
		_update_chat_button()
		if chat_panel.visible:
			_update_recipient_highlights()
	elif chat_panel.visible:
		_refresh_chat_display()


func _on_network_chat_history(messages: Array) -> void:
	_chat_messages.clear()
	for msg in messages:
		var entry: Dictionary = (msg as Dictionary).duplicate()
		entry["sealed"] = false
		# Server sets read=true for messages the player received while connected,
		# and read=false for messages that arrived while they were offline.
		# Trust the server's value; no client-side override needed.
		_chat_messages.append(entry)
	_chat_has_unread = _chat_messages.any(func(m): return not m.get("read", true))
	_update_chat_button()
	if chat_panel.visible:
		_refresh_chat_display()


# ── Diplomacy / Alliance (FUT-29) ───────────────────────────────────────────────

func _on_network_alliance_event(data: Dictionary) -> void:
	var event: String = data.get("event", "")
	var unseen_id: String = data.get("negotiation_id", data.get("alliance_id", ""))
	if event in ["negotiation_cancelled", "negotiation_expired"]:
		# Negotiation is gone — clear its unseen marker and recompute notify
		if unseen_id != "":
			_unseen_neg_ids.erase(unseen_id)
		_diplomacy_notify = not _unseen_neg_ids.is_empty()
	else:
		_diplomacy_notify = true
		# negotiation_approved: D-button lights up but terms unchanged → no cyan on info line
		if unseen_id != "" and event in ["negotiation_changed",
				"termination_notice", "formed"]:
			_unseen_neg_ids[unseen_id] = true
	_update_ui()
	if _diplomacy_panel_open:
		_refresh_diplomacy_panel()


func _reposition_diplomacy_panel() -> void:
	# D-Panel sits at the right edge (same as C-Panel) unless C-Panel is visible,
	# in which case it shifts left to sit beside it.
	if chat_panel.visible:
		diplomacy_panel.offset_left = -(380.0 + ShipTypes.CHAT_PANEL_WIDTH)
		diplomacy_panel.offset_right = -ShipTypes.CHAT_PANEL_WIDTH
	else:
		diplomacy_panel.offset_left = -380.0
		diplomacy_panel.offset_right = 0.0

func _toggle_diplomacy_panel() -> void:
	_diplomacy_panel_open = not _diplomacy_panel_open
	diplomacy_panel.visible = _diplomacy_panel_open
	if _diplomacy_panel_open:
		_reposition_diplomacy_panel()
		_diplomacy_notify = false
		_update_ui()
		_refresh_diplomacy_panel()
		_unseen_neg_ids.clear()


func _personalized_negotiations() -> Array:
	# In MP, alliance_negotiations is already personalized from the server snapshot.
	# In hotseat, we personalize here.
	if _network_backend != null:
		return alliance_negotiations
	var result: Array = []
	for neg in alliance_negotiations:
		# AL-71: same as _personalized_alliances — two AI players negotiating with each other are in
		# this list too, and without the filter their talks appeared as the viewer's own offer.
		# FUT-49 Stufe 3′a: back to the two parties only. Every pair negotiates for itself; what the bloc
		# adds is that the pacts form together, which the group counters below express.
		var pa_id: int = int(neg.get("player_a", -1))
		var pb_id: int = int(neg.get("player_b", -1))
		if pa_id != current_player and pb_id != current_player:
			continue
		var is_a: bool = pa_id == current_player
		var partner_id: int = pb_id if is_a else pa_id
		var out_f: int = neg["terms"]["pay_a_fighters"] if is_a else neg["terms"]["pay_b_fighters"]
		var out_b: int = neg["terms"]["pay_a_bombers"]  if is_a else neg["terms"]["pay_b_bombers"]
		var in_f: int  = neg["terms"]["pay_b_fighters"] if is_a else neg["terms"]["pay_a_fighters"]
		var in_b: int  = neg["terms"]["pay_b_bombers"]  if is_a else neg["terms"]["pay_a_bombers"]
		var sources: Array = neg["pay_a_sources"] if is_a else neg["pay_b_sources"]
		var target: int    = neg["pay_a_target"]  if is_a else neg["pay_b_target"]
		var logistics_ok: bool = true
		if out_f > 0 or out_b > 0:
			if sources.is_empty():
				logistics_ok = false
		if in_f > 0 or in_b > 0:
			if target < 0:
				logistics_ok = false
		# Hoisted out of the dictionary literal on purpose: a multi-line lambda inside one confuses the
		# GDScript parser about the closing indentation ("Unindent doesn't match").
		var grp: Array = _neg_group(str(neg.get("group_id", "")))
		var grp_settled := 0
		for gn in grp:
			if int(gn["player_a"]) in gn["approved_by"] and int(gn["player_b"]) in gn["approved_by"]:
				grp_settled += 1
		result.append({
			"negotiation_id": neg.get("negotiation_id"),
			"partner_id": partner_id,
			"terms": neg.get("terms"),
			"expires_turn": neg.get("expires_turn"),
			"my_approved": current_player in neg.get("approved_by", []),
			"partner_approved": partner_id in neg.get("approved_by", []),
			"my_logistics_ok": logistics_ok,
			"i_am_player_a": is_a,
			# Group counters: how many pairs this admission needs, and how many are already settled. With
			# a plain two-player pact both are 1 and the UI stays silent.
			"group_total": grp.size(),
			"group_settled": grp_settled,
			# Stufe 3′c: the bloc already has a notice period, so this row must not offer to change it.
			"notice_locked": AllianceRules.bloc_notice(current_player, alliances) > 0
				or AllianceRules.bloc_notice(partner_id, alliances) > 0,
			# Stufe 4 (AL-94): and neither must it offer to change the date the bloc runs to.
			"term_locked": AllianceRules.bloc_expiry(current_player, alliances) >= 0
				or AllianceRules.bloc_expiry(partner_id, alliances) >= 0,
		})
	return result


func _personalized_alliances() -> Array:
	# In MP, alliances is already personalized from server snapshot.
	# In hotseat, we personalize here.
	if _network_backend != null:
		return alliances
	var result: Array = []
	for al in alliances:
		if al.get("status", "") == "dissolved":
			continue
		# AL-71: MY alliances — `alliances` is the global list and holds every pair in the game,
		# including two AI players allied with each other. Without this filter the panel derived a
		# partner from the OTHER pair's ids and presented it as the viewer's own alliance, complete
		# with a "terminate" button for a pact they were never part of.
		var partner_id := _alliance_partner(al, current_player)
		if partner_id < 0:
			continue
		result.append({
			"alliance_id": al.get("id", ""),
			"partner_id": partner_id,
			"notice_rounds": al.get("notice_rounds", 0),
			"expires_turn": al.get("expires_turn", -1),   # Stufe 4 (AL-94); -1 = unlimited
			"status": al.get("status", "active"),
			"termination_turn": al.get("termination_turn", -1),
			"formed_turn": al.get("formed_turn", 0),
		})
	return result


func _refresh_diplomacy_panel() -> void:
	# Clear existing dynamic content — remove_child first so the VBox layout
	# is clean before new children are added (queue_free alone keeps nodes in
	# the tree until end of frame, causing incorrect width calculations).
	for child in diplomacy_content.get_children():
		diplomacy_content.remove_child(child)
		child.queue_free()

	# Title row
	var title_row := HBoxContainer.new()
	title_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_lbl := Label.new()
	title_lbl.text = _t("diplomacy_title")
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title_lbl)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(_toggle_diplomacy_panel)
	title_row.add_child(close_btn)
	diplomacy_content.add_child(title_row)

	# --- Active Alliances ---
	var al_hdr := Label.new()
	al_hdr.text = _t("diplomacy_alliances")
	diplomacy_content.add_child(al_hdr)

	var active_alliances := _personalized_alliances()
	if active_alliances.is_empty():
		var no_al := Label.new()
		no_al.text = _t("diplomacy_no_alliances")
		diplomacy_content.add_child(no_al)
	else:
		_alliance_leave_btn_placed = false   # Stufe 3′d: the leave action goes on exactly one row
		for al in active_alliances:
			_rebuild_alliance_row(al)

	_rebuild_bloc_motion_section()

	# Separator
	diplomacy_content.add_child(HSeparator.new())

	# --- Ongoing Negotiations ---
	var neg_hdr := Label.new()
	neg_hdr.text = _t("diplomacy_negotiations")
	diplomacy_content.add_child(neg_hdr)

	var my_negs := _personalized_negotiations()
	if my_negs.is_empty():
		var no_neg := Label.new()
		no_neg.text = _t("diplomacy_no_negotiations")
		diplomacy_content.add_child(no_neg)
	else:
		for neg in my_negs:
			_rebuild_negotiation_row(neg)

	# Separator
	diplomacy_content.add_child(HSeparator.new())

	# --- New Offer ---
	_rebuild_new_offer_section()


## Set false before the Active Alliances section is rebuilt: with a bloc of more than two, the "leave"
## action belongs on exactly ONE row, not on every pact (Stufe 3′d — leaving concerns the whole bloc).
var _alliance_leave_btn_placed: bool = false


## FUT-49 Stufe 3′f/3′g — the bloc's collective acts. Only shown while there IS a bloc: with a single
## partner there is nothing to vote on, since expelling your only partner is the same as leaving (AL-22a)
## and the notice period is then a plain two-party term.
func _rebuild_bloc_motion_section() -> void:
	var mp: bool = _network_backend != null
	var members: Array = AllianceRules.intact_bloc_members(
		_network_backend.get_local_player_id() if mp else current_player, alliances)
	var open_motions: Array = _mp_bloc_motions if mp else bloc_motions
	if members.size() < 3 and open_motions.is_empty():
		return
	var hdr := Label.new()
	hdr.text = _t("diplomacy_motions")
	diplomacy_content.add_child(hdr)

	for m in open_motions:
		# In MP the server already filtered to this player's motions and counted the votes; in hotseat we
		# derive both here. Same fields either way, so the row below does not care which mode it is in.
		var voters_total: int = int(m["voters_total"]) if mp else AllianceRules.motion_approvers(
			str(m["kind"]), int(m["target"]), int(m["proposer"]), alliances).size()
		var agreed: int = int(m["agreed_count"]) if mp else \
			AllianceRules.motion_approvers(str(m["kind"]), int(m["target"]), int(m["proposer"]),
				alliances).filter(func(v): return v in m["approved_by"]).size()
		var i_agreed: bool = bool(m["i_agreed"]) if mp else (current_player in m["approved_by"])
		if not mp and not current_player in AllianceRules.motion_approvers(
				str(m["kind"]), int(m["target"]), int(m["proposer"]), alliances):
			continue
		var row := VBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lbl := Label.new()
		lbl.autowrap_mode = 3
		if str(m["kind"]) == "expel":
			lbl.text = _t("diplomacy_motion_expel") % [_get_player_name(int(m["proposer"])),
				_get_player_name(int(m["target"]))]
		else:
			lbl.text = _t("diplomacy_motion_notice") % [_get_player_name(int(m["proposer"])),
				int(m["value"])]
		row.add_child(lbl)
		var cnt := Label.new()
		cnt.text = _t("diplomacy_motion_pending") % [agreed, voters_total]
		row.add_child(cnt)
		if i_agreed:
			var done := Label.new()
			done.text = _t("diplomacy_approved_waiting")
			row.add_child(done)
		else:
			var btns := HBoxContainer.new()
			btns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var mid: String = str(m["motion_id"])
			var yes := Button.new()
			yes.text = _t("diplomacy_motion_yes")
			yes.modulate = BTN_AVAILABLE
			yes.pressed.connect(func():
				if mp: _network_backend.bloc_motion_vote(mid, true)
				else: _hotseat_bloc_motion_approve(mid)
				_refresh_diplomacy_panel())
			btns.add_child(yes)
			var no := Button.new()
			no.text = _t("diplomacy_motion_no")
			no.pressed.connect(func():
				if mp: _network_backend.bloc_motion_vote(mid, false)
				else: _hotseat_bloc_motion_reject(mid)
				_refresh_diplomacy_panel())
			btns.add_child(no)
			row.add_child(btns)
		diplomacy_content.add_child(row)

	if members.size() < 3:
		return
	# Table a new motion: expel a member, or amend the common notice period.
	var expel_opt := OptionButton.new()
	for pid in members:
		if pid == current_player:
			continue
		expel_opt.add_item(_get_player_name(pid))
		expel_opt.set_item_metadata(expel_opt.item_count - 1, pid)
	_diplo_row(diplomacy_content, _t("diplomacy_motion_expel_lbl"), expel_opt)
	var expel_btn := Button.new()
	expel_btn.text = _t("diplomacy_motion_expel_btn")
	expel_btn.pressed.connect(func():
		if expel_opt.item_count > 0:
			var t: int = int(expel_opt.get_item_metadata(expel_opt.selected))
			if mp: _network_backend.bloc_motion("expel", t, 0)
			else: _hotseat_bloc_motion("expel", t, 0)
			_refresh_diplomacy_panel())
	diplomacy_content.add_child(expel_btn)

	var notice_spin := SpinBox.new(); notice_spin.min_value = 1; notice_spin.max_value = 50
	notice_spin.value = maxi(1, AllianceRules.bloc_notice(current_player, alliances))
	_diplo_row(diplomacy_content, _t("diplomacy_motion_notice_lbl"), notice_spin)
	var notice_btn := Button.new()
	notice_btn.text = _t("diplomacy_motion_notice_btn")
	notice_btn.pressed.connect(func():
		if mp: _network_backend.bloc_motion("notice", -1, int(notice_spin.value))
		else: _hotseat_bloc_motion("notice", -1, int(notice_spin.value))
		_refresh_diplomacy_panel())
	diplomacy_content.add_child(notice_btn)


func _rebuild_alliance_row(al: Dictionary) -> void:
	var row := VBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var partner_id: int = al.get("partner_id", -1)
	var partner_name := _get_player_name(partner_id)
	var status_key := "diplomacy_status_active" if al.get("status") == "active" else "diplomacy_status_terminating"
	var notice_str := _t("diplomacy_notice_rounds") % al.get("notice_rounds", 0)
	# Stufe 4 (AL-94) — when the pact ends by itself, and how long that still is. A player who cannot see
	# the date cannot plan against it, and the whole point of the stage is that the expiry, not the
	# termination, is the moment the pact is decided about.
	var expires_turn: int = int(al.get("expires_turn", -1))
	if expires_turn >= 0:
		notice_str += " | " + _t("diplomacy_pact_expires") % [expires_turn, maxi(0, expires_turn - current_turn)]
	var info := Label.new()
	info.text = "%s — %s | %s" % [partner_name, _t(status_key), notice_str]
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.autowrap_mode = 3 # TextServer.AUTOWRAP_WORD_ARBITRARY
	row.add_child(info)
	if al.get("status") == "terminating":
		var dissolve_turn: int = al.get("termination_turn", 0) + al.get("notice_rounds", 0)
		var dissolve_lbl := Label.new()
		dissolve_lbl.text = _t("diplomacy_dissolves") % dissolve_turn
		row.add_child(dissolve_lbl)
	elif al.get("status") == "active":
		# Stufe 3′d: terminating leaves the WHOLE bloc, so with more than one partner a per-pact button
		# would be a lie — two buttons doing the same thing. One row carries the action and says what it
		# does; the others say where to find it.
		var partner_count: int = _personalized_alliances().filter(
			func(a): return str(a.get("status", "")) == "active").size()
		if partner_count > 1 and not _alliance_leave_btn_placed:
			_alliance_leave_btn_placed = true
			var leave_btn := Button.new()
			leave_btn.text = _t("diplomacy_leave_bloc") % partner_count
			var al_id2: String = al.get("alliance_id", "")
			leave_btn.pressed.connect(func(): _do_alliance_terminate(al_id2))
			row.add_child(leave_btn)
		elif partner_count == 1:
			var terminate_btn := Button.new()
			terminate_btn.text = _t("diplomacy_terminate")
			var al_id: String = al.get("alliance_id", "")
			terminate_btn.pressed.connect(func(): _do_alliance_terminate(al_id))
			row.add_child(terminate_btn)
	diplomacy_content.add_child(row)


func _rebuild_negotiation_row(neg: Dictionary) -> void:
	var row := VBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var partner_id: int = neg.get("partner_id", -1)
	var partner_name := _get_player_name(partner_id)
	var terms = neg.get("terms", {})
	var i_am_a: bool = neg.get("i_am_player_a", true)
	var my_f: int    = terms.get("pay_a_fighters", 0) if i_am_a else terms.get("pay_b_fighters", 0)
	var my_b: int    = terms.get("pay_a_bombers",  0) if i_am_a else terms.get("pay_b_bombers",  0)
	var pt_f: int    = terms.get("pay_b_fighters", 0) if i_am_a else terms.get("pay_a_fighters", 0)
	var pt_b: int    = terms.get("pay_b_bombers",  0) if i_am_a else terms.get("pay_a_bombers",  0)
	var neg_id: String = neg.get("negotiation_id", "")

	var info := Label.new()
	info.text = "%s | %s | %s | %s" % [
		partner_name,
		_t("diplomacy_sends_fmt") % [my_f, my_b],
		_t("diplomacy_receives_fmt") % [pt_f, pt_b],
		_t("diplomacy_expires") % neg.get("expires_turn", 0)
	]
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.autowrap_mode = 3 # TextServer.AUTOWRAP_WORD_ARBITRARY
	if _unseen_neg_ids.has(neg_id):
		info.add_theme_color_override("font_color", Color(0, 1, 1))
	row.add_child(info)

	# Approval status
	if neg.get("my_approved", false):
		var status_lbl := Label.new()
		status_lbl.text = _t("diplomacy_approved_waiting")
		row.add_child(status_lbl)
	elif neg.get("partner_approved", false):
		var status_lbl := Label.new()
		status_lbl.text = _t("diplomacy_partner_approved")
		status_lbl.add_theme_color_override("font_color", Color(0, 1, 1))
		row.add_child(status_lbl)
	# Stufe 3′a: with a bloc involved, agreeing here does not finish it — say how many pairs of the
	# admission are settled, or "you approved" reads as done and the player waits for nothing.
	_add_group_label(row, neg)

	# Logistics section (only if not yet approved)
	var needs_logistics: bool = (my_f > 0 or my_b > 0 or pt_f > 0 or pt_b > 0) and not neg.get("my_approved", false)
	if needs_logistics:
		_rebuild_logistics_section(row, neg, my_f, my_b, pt_f, pt_b, partner_id)

	# Edit Terms toggle (both sides can modify)
	if not neg.get("my_approved", false):
		var edit_btn := Button.new()
		edit_btn.text = _t("diplomacy_edit_terms")
		var edit_form := VBoxContainer.new()
		edit_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		edit_form.visible = false
		edit_btn.pressed.connect(func():
			edit_form.visible = not edit_form.visible
			diplomacy_content.get_parent().queue_sort()
		)
		row.add_child(edit_btn)
		# ⚠ Richtung wie bei den Zahlungen: `telemetry_a` ist, was A dem B gewährt. Wer als B liest,
		# zeigt mit `telemetry_b` und sieht über `telemetry_a`.
		var my_tel: int = terms.get("telemetry_a", ShipTypes.TELEMETRY_LEGACY) if i_am_a \
			else terms.get("telemetry_b", ShipTypes.TELEMETRY_LEGACY)
		var pt_tel: int = terms.get("telemetry_b", ShipTypes.TELEMETRY_LEGACY) if i_am_a \
			else terms.get("telemetry_a", ShipTypes.TELEMETRY_LEGACY)
		_build_terms_edit_form(edit_form, neg_id, partner_id,
			terms.get("notice_rounds", ShipTypes.ALLIANCE_NOTICE_MID),
			terms.get("term_rounds", 0), my_f, my_b, pt_f, pt_b,
			bool(neg.get("notice_locked", false)), bool(neg.get("term_locked", false)),
			int(my_tel), int(pt_tel))
		row.add_child(edit_form)

	# Action buttons
	var btn_row := HBoxContainer.new()
	btn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var approve_btn := Button.new()
	approve_btn.text = _t("diplomacy_approve")
	var my_approved: bool = neg.get("my_approved", false)
	approve_btn.disabled = not neg.get("my_logistics_ok", false) or my_approved
	approve_btn.modulate = BTN_ACTIVE if my_approved else BTN_AVAILABLE
	approve_btn.tooltip_text = _t("diplomacy_need_logistics") if not neg.get("my_logistics_ok", false) else ""
	approve_btn.pressed.connect(func(): _do_alliance_approve(neg_id))
	btn_row.add_child(approve_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = _t("diplomacy_cancel_neg")
	cancel_btn.pressed.connect(func(): _do_alliance_cancel(neg_id))
	btn_row.add_child(cancel_btn)
	row.add_child(btn_row)

	diplomacy_content.add_child(row)


## FUT-49 Stufe 3′a — an admission is a GROUP of bilateral negotiations that stand or fall together, so a
## row has to say that agreeing here does not yet close anything. Silent for a plain two-player pact,
## where the group is one and the counter would only be noise.
func _add_group_label(parent: Control, neg: Dictionary) -> void:
	var total: int = int(neg.get("group_total", 1))
	if total <= 1:
		return
	var lbl := Label.new()
	lbl.text = _t("diplomacy_group_fmt") % [int(neg.get("group_settled", 0)), total]
	lbl.autowrap_mode = 3
	parent.add_child(lbl)


func _get_reserved_ships(system_id: int, exclude_neg_id: String) -> Dictionary:
	# Hotseat only: compute fighters/bombers already committed in other logistics entries.
	if _network_backend != null:
		return {}
	var reserved := {"fighters": 0, "bombers": 0}
	for neg in alliance_negotiations:
		if neg.get("negotiation_id", "") == exclude_neg_id:
			continue
		var sources: Array = []
		if neg.get("player_a") == current_player:
			sources = neg.get("pay_a_sources", [])
		elif neg.get("player_b") == current_player:
			sources = neg.get("pay_b_sources", [])
		for src in sources:
			if int(src.get("system_id", -1)) == system_id:
				reserved["fighters"] += int(src.get("fighters", 0))
				reserved["bombers"]  += int(src.get("bombers",  0))
	return reserved


## Compact label + input row for the diplomacy panel forms.
func _diplo_row(parent: VBoxContainer, lbl_text: String, input: Control) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lbl := Label.new()
	lbl.text = lbl_text
	lbl.custom_minimum_size.x = 110.0
	lbl.clip_text = true
	row.add_child(lbl)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if input is OptionButton:
		(input as OptionButton).fit_to_longest_item = false
	row.add_child(input)
	parent.add_child(row)


func _rebuild_logistics_section(parent: VBoxContainer, neg: Dictionary,
		out_f: int, out_b: int, in_f: int, in_b: int, partner_id: int) -> void:
	var neg_id: String = neg.get("negotiation_id", "")
	var src_opt: OptionButton = null
	var recv_opt: OptionButton = null

	# Source picker — only if I send ships
	if out_f > 0 or out_b > 0:
		src_opt = OptionButton.new()
		var own_systems := systems.filter(func(s): return s.owner_id == current_player)
		for sys in own_systems:
			var res := _get_reserved_ships(sys.system_id, neg_id)
			var avail_f: int = maxi(0, sys.fighter_count - res.get("fighters", 0))
			var avail_b: int = maxi(0, sys.bomber_count  - res.get("bombers",  0))
			if avail_f >= out_f and avail_b >= out_b:
				src_opt.add_item("%s (F:%d B:%d)" % [sys.system_name, avail_f, avail_b])
				src_opt.set_item_metadata(src_opt.item_count - 1, sys.system_id)
		if src_opt.item_count == 0:
			var no_src := Label.new()
			no_src.text = _t("diplomacy_no_source")
			parent.add_child(no_src)
			src_opt = null
		else:
			_diplo_row(parent, _t("diplomacy_logistics_src") + " (%dF %dB)" % [out_f, out_b], src_opt)

	# Receive target picker — only if I receive ships (pick from my own systems)
	if in_f > 0 or in_b > 0:
		recv_opt = OptionButton.new()
		var own_systems := systems.filter(func(s): return s.owner_id == current_player)
		for sys in own_systems:
			recv_opt.add_item(sys.system_name)
			recv_opt.set_item_metadata(recv_opt.item_count - 1, sys.system_id)
		_diplo_row(parent, _t("diplomacy_logistics_recv") + " (%dF %dB)" % [in_f, in_b], recv_opt)

	var confirm_btn := Button.new()
	confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_btn.text = _t("diplomacy_logistics_done")
	confirm_btn.modulate = BTN_ACTIVE if neg.get("my_logistics_ok", false) else BTN_AVAILABLE
	confirm_btn.disabled = (out_f > 0 or out_b > 0) and src_opt == null
	confirm_btn.pressed.connect(func():
		var sources: Array = []
		var recv_id: int = -1
		if src_opt != null and src_opt.item_count > 0:
			var src_id: int = src_opt.get_item_metadata(src_opt.selected)
			sources = [{"system_id": src_id, "fighters": out_f, "bombers": out_b}]
		if recv_opt != null and recv_opt.item_count > 0:
			recv_id = recv_opt.get_item_metadata(recv_opt.selected)
		_do_alliance_set_logistics(neg_id, sources, recv_id)
	)
	parent.add_child(confirm_btn)


## FUT-49 Stufe 5 (AL-104) — EIN Schieber je Richtung, nicht drei Häkchen (§7.6). Die Stufe ist eine
## GEORDNETE Größe: 0 nichts, `TELEMETRY_LIVE` und darüber laufende Einsicht, dazwischen ein alternder
## Schnappschuss. Häkchen würden diese Ordnung verstecken und die Achse wie drei unabhängige Rechte
## aussehen lassen — sie ist aber eine Skala, auf der man sich in der Mitte trifft.
##
## ⚠ Der Wert steht als Zahl DANEBEN. Ein Schieber ohne Anzeige ist im Spielstand nicht wiederfindbar:
## der Spieler sieht später `telemetry_a = 2` im Vertrag und hätte keine Möglichkeit, das mit dem
## Griffpunkt in Verbindung zu bringen, den er gezogen hat.
func _telemetry_slider(parent: VBoxContainer, lbl_text: String, value: int) -> HSlider:
	var sl := HSlider.new()
	sl.min_value = ShipTypes.TELEMETRY_MIN
	sl.max_value = ShipTypes.TELEMETRY_MAX
	sl.step = 1
	sl.value = clampi(value, ShipTypes.TELEMETRY_MIN, ShipTypes.TELEMETRY_MAX)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _touch_mode:
		sl.custom_minimum_size.y = 44.0   # AN-02: Griffpunkt fingergroß
	var val := Label.new()
	val.custom_minimum_size.x = 62.0
	val.clip_text = true
	val.text = _telemetry_label(int(sl.value))
	sl.value_changed.connect(func(v): val.text = _telemetry_label(int(v)))
	var box := HBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(sl)
	box.add_child(val)
	_diplo_row(parent, lbl_text, box)
	return sl


func _telemetry_label(v: int) -> String:
	if v <= ShipTypes.TELEMETRY_MIN:
		return "%d (%s)" % [v, _t("diplomacy_tel_0")]
	if v >= ShipTypes.TELEMETRY_LIVE:
		return "%d (%s)" % [v, _t("diplomacy_tel_live")]
	return str(v)


func _build_terms_edit_form(parent: VBoxContainer, neg_id: String, _partner_id: int,
		cur_notice: int, cur_term: int, cur_my_f: int, cur_my_b: int, cur_pt_f: int, cur_pt_b: int,
		notice_locked: bool = false, term_locked: bool = false,
		cur_tel_show: int = ShipTypes.TELEMETRY_DEFAULT,
		cur_tel_see: int = ShipTypes.TELEMETRY_DEFAULT) -> void:
	# Stufe 4 (AL-94) — the pact's TERM, same treatment as the notice: shown even when locked, so the
	# applicant sees what it is signing up to rather than finding out afterwards.
	var term_spin := SpinBox.new()
	term_spin.min_value = ShipTypes.ALLIANCE_TERM_MIN; term_spin.max_value = ShipTypes.ALLIANCE_TERM_MAX
	term_spin.value = cur_term if cur_term > 0 else ShipTypes.ALLIANCE_TERM_DEFAULT
	term_spin.editable = not term_locked
	term_spin.modulate = BTN_DIM if term_locked else BTN_AVAILABLE
	_diplo_row(parent, _t("diplomacy_term_locked") if term_locked else _t("diplomacy_term"), term_spin)

	var notice_spin := SpinBox.new(); notice_spin.min_value = 1; notice_spin.max_value = 50
	notice_spin.value = cur_notice
	# Stufe 3′c: the bloc's notice period is not up for negotiation at an admission — a newcomer must not
	# be able to shorten a protection the sitting members agreed among themselves. Shown, not hidden, so
	# the applicant sees what it is signing up to; changed later only by the plenum (3′g).
	notice_spin.editable = not notice_locked
	notice_spin.modulate = BTN_DIM if notice_locked else BTN_AVAILABLE
	_diplo_row(parent, _t("diplomacy_notice_locked") if notice_locked else _t("diplomacy_notice"),
		notice_spin)

	var my_f_spin := SpinBox.new(); my_f_spin.min_value = 0; my_f_spin.max_value = 9999
	my_f_spin.value = cur_my_f
	_diplo_row(parent, _t("diplomacy_my_fighters"), my_f_spin)

	var my_b_spin := SpinBox.new(); my_b_spin.min_value = 0; my_b_spin.max_value = 9999
	my_b_spin.value = cur_my_b
	_diplo_row(parent, _t("diplomacy_my_bombers"), my_b_spin)

	var pt_f_spin := SpinBox.new(); pt_f_spin.min_value = 0; pt_f_spin.max_value = 9999
	pt_f_spin.value = cur_pt_f
	_diplo_row(parent, _t("diplomacy_partner_fighters"), pt_f_spin)

	var pt_b_spin := SpinBox.new(); pt_b_spin.min_value = 0; pt_b_spin.max_value = 9999
	pt_b_spin.value = cur_pt_b
	_diplo_row(parent, _t("diplomacy_partner_bombers"), pt_b_spin)

	var tel_show := _telemetry_slider(parent, _t("diplomacy_tel_show"), cur_tel_show)
	var tel_see := _telemetry_slider(parent, _t("diplomacy_tel_see"), cur_tel_see)

	# Find partner player_id from the raw negotiation data
	var neg_data := alliance_negotiations.filter(func(n): return n.get("negotiation_id") == neg_id)
	var pid: int = -1
	if not neg_data.is_empty():
		var i_am_a_raw: bool = neg_data[0].get("player_a", -1) == current_player \
			if _network_backend == null else neg_data[0].get("i_am_player_a", true)
		pid = neg_data[0].get("partner_id", -1) if _network_backend != null \
			else (neg_data[0].get("player_b", -1) if i_am_a_raw else neg_data[0].get("player_a", -1))

	var send_btn := Button.new()
	send_btn.text = _t("diplomacy_send_offer")
	send_btn.pressed.connect(func():
		# ⚠ `make_terms` wird IMMER aus MEINER Sicht gestellt (ich bin A): was ich zeige, ist
		# telemetry_a. Vertauscht sähe der Vertrag völlig normal aus und gäbe Sicht falschherum.
		_do_alliance_negotiate(pid, AllianceRules.make_terms(
			int(notice_spin.value), int(term_spin.value),
			int(my_f_spin.value), int(my_b_spin.value),
			int(pt_f_spin.value), int(pt_b_spin.value),
			int(tel_show.value), int(tel_see.value)))
	)
	parent.add_child(send_btn)


func _rebuild_new_offer_section() -> void:
	var hdr := Label.new()
	hdr.text = _t("diplomacy_new_offer")
	diplomacy_content.add_child(hdr)

	# FUT-49 Stufe 3a — being allied no longer ends the matter: approaching someone is how you join their
	# bloc. Who is eligible comes from AllianceRules in hotseat, but in MP it has to come from the SERVER
	# (`alliance_candidates`, protocol v7) — the personalised alliance shape drops player_a/player_b
	# (AL-30, #56), so the client cannot compute a bloc and any local guess would drift from the engine.
	var eligible: Array = []
	if _network_backend != null:
		eligible = _mp_alliance_candidates.duplicate()
	else:
		for pid in range(players.size()):
			if pid == current_player or players[pid].is_ai or players[pid].is_eliminated:
				continue
			if AllianceRules.may_negotiate(current_player, pid, alliances, _active_player_ids(), game_ruleset.blocs, game_allied_victory) \
					and not AllianceRules.bloc_busy(current_player, pid, alliances, alliance_negotiations) \
					and not AllianceRules.bloc_busy(pid, current_player, alliances, alliance_negotiations):
				eligible.append(pid)

	if eligible.is_empty():
		var no_lbl := Label.new()
		no_lbl.text = _t("diplomacy_no_opponents")
		diplomacy_content.add_child(no_lbl)
		return

	# Partner selector — label + option on same line
	var partner_opt := OptionButton.new()
	for pid in eligible:
		# ToDo #164 — say what the pact would BIND, at the option rather than after opening it. The LLM
		# has had this since #128 (`bloc_join_tag`) and the human had a bare name, so a human could
		# commit to a three-way pact without being told there was a third party at all.
		var bnd: int = int(_mp_candidate_blocs.get(pid, 0)) if _network_backend != null \
			else AllianceRules.required_approvers(current_player, pid, alliances).size()
		if bnd > 2:
			partner_opt.add_item(_t("diplomacy_partner_bloc") % [_get_player_name(pid), bnd])
		else:
			partner_opt.add_item(_get_player_name(pid))
		partner_opt.set_item_metadata(partner_opt.item_count - 1, pid)
	_diplo_row(diplomacy_content, _t("diplomacy_partner"), partner_opt)

	# Term, notice period and payment fields — each label+input on one line
	# Stufe 4 (AL-94): the two CONTRACT numbers first and next to each other, because they are the pair
	# that is actually negotiated — how long the pact runs, and what it costs to end it early.
	var term_spin := SpinBox.new()
	term_spin.min_value = ShipTypes.ALLIANCE_TERM_MIN; term_spin.max_value = ShipTypes.ALLIANCE_TERM_MAX
	term_spin.value = ShipTypes.ALLIANCE_TERM_DEFAULT
	# Locked exactly like the notice when joining an existing bloc — the date belongs to the bloc.
	var term_locked: bool = AllianceRules.bloc_expiry(current_player, alliances) >= 0
	term_spin.editable = not term_locked
	term_spin.modulate = BTN_DIM if term_locked else BTN_AVAILABLE
	_diplo_row(diplomacy_content, _t("diplomacy_term_locked") if term_locked else _t("diplomacy_term"),
		term_spin)

	var notice_spin := SpinBox.new(); notice_spin.min_value = 1; notice_spin.max_value = 50
	notice_spin.value = ShipTypes.ALLIANCE_NOTICE_MID
	_diplo_row(diplomacy_content, _t("diplomacy_notice"), notice_spin)

	var my_f_spin := SpinBox.new(); my_f_spin.min_value = 0; my_f_spin.max_value = 9999
	_diplo_row(diplomacy_content, _t("diplomacy_my_fighters"), my_f_spin)

	var my_b_spin := SpinBox.new(); my_b_spin.min_value = 0; my_b_spin.max_value = 9999
	_diplo_row(diplomacy_content, _t("diplomacy_my_bombers"), my_b_spin)

	var pt_f_spin := SpinBox.new(); pt_f_spin.min_value = 0; pt_f_spin.max_value = 9999
	_diplo_row(diplomacy_content, _t("diplomacy_partner_fighters"), pt_f_spin)

	var pt_b_spin := SpinBox.new(); pt_b_spin.min_value = 0; pt_b_spin.max_value = 9999
	_diplo_row(diplomacy_content, _t("diplomacy_partner_bombers"), pt_b_spin)

	# FUT-49 Stufe 5 (AL-104) — die Sichtstufen, je Richtung ein Schieber. Vorbelegt mit der Vorgabe,
	# damit das Neuangebot ohne Zutun genau das unterschreibt, was der Pakt heute ohnehin gibt.
	var tel_show := _telemetry_slider(diplomacy_content, _t("diplomacy_tel_show"),
		ShipTypes.TELEMETRY_DEFAULT)
	var tel_see := _telemetry_slider(diplomacy_content, _t("diplomacy_tel_see"),
		ShipTypes.TELEMETRY_DEFAULT)

	var send_btn := Button.new()
	send_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	send_btn.text = _t("diplomacy_send_offer")
	send_btn.pressed.connect(func():
		var pid: int = partner_opt.get_item_metadata(partner_opt.selected)
		_do_alliance_negotiate(pid, AllianceRules.make_terms(
			int(notice_spin.value), int(term_spin.value),
			int(my_f_spin.value), int(my_b_spin.value),
			int(pt_f_spin.value), int(pt_b_spin.value),
			int(tel_show.value), int(tel_see.value)))
	)
	diplomacy_content.add_child(send_btn)


## Backend-agnostic action helpers

## FUT-49 Stufe 4 — the offer travels as ONE term set (`AllianceRules.make_terms`) instead of six
## positional ints. With `term_rounds` there would have been seven, four of them interchangeable at the
## call site, and the two contract numbers would have sat next to each other unnamed. The MP wire has
## carried a `terms` dictionary since AL-30; this is the local path catching up to it.
func _do_alliance_negotiate(partner_id: int, terms: Dictionary) -> void:
	if _network_backend != null:
		_network_backend.alliance_negotiate(partner_id, terms)
		# Clear unread for any existing negotiation with this partner (sender has seen it)
		for neg in alliance_negotiations:
			if neg.get("partner_id") == partner_id:
				_unseen_neg_ids.erase(neg.get("negotiation_id", ""))
				break
	else:
		_hotseat_alliance_negotiate(partner_id, terms)
		for neg in alliance_negotiations:
			if (neg.get("player_a") == current_player and neg.get("player_b") == partner_id) \
					or (neg.get("player_a") == partner_id and neg.get("player_b") == current_player):
				_unseen_neg_ids.erase(neg.get("negotiation_id", ""))
				break
	if _diplomacy_panel_open:
		_refresh_diplomacy_panel()


func _do_alliance_set_logistics(neg_id: String, sources: Array, target: int) -> void:
	if _network_backend != null:
		_network_backend.alliance_set_logistics(neg_id, sources, target)
	else:
		_hotseat_alliance_set_logistics(neg_id, sources, target)
	if _diplomacy_panel_open:
		_refresh_diplomacy_panel()


func _do_alliance_approve(neg_id: String) -> void:
	if _network_backend != null:
		_network_backend.alliance_approve(neg_id)
	else:
		_hotseat_alliance_approve(neg_id)
	if _diplomacy_panel_open:
		_refresh_diplomacy_panel()


func _do_alliance_cancel(neg_id: String) -> void:
	if _network_backend != null:
		_network_backend.alliance_cancel(neg_id)
	else:
		_hotseat_alliance_cancel(neg_id, "human")
	if _diplomacy_panel_open:
		_refresh_diplomacy_panel()


func _do_alliance_terminate(alliance_id: String) -> void:
	if _network_backend != null:
		_network_backend.alliance_terminate(alliance_id)
	else:
		_hotseat_alliance_terminate(alliance_id, "human")
	if _diplomacy_panel_open:
		_refresh_diplomacy_panel()


## Hotseat alliance methods — called by LocalGameBackend

func _hotseat_alliance_negotiate(partner_id: int, terms_in: Dictionary) -> void:
	# Initiator is current_player
	var pa: int = current_player
	# FUT-49 §8 Stufe 3a — an allied player may now take a FURTHER partner, which is how one joins a bloc
	# (AL-01a, replacing the old "at most one alliance"). What still blocks is narrower: already in the
	# same bloc, or someone is serving a notice period. See AllianceRules.may_negotiate.
	#
	# #45: this used to return SILENTLY, and that is how it hid — an AI whose options still listed an
	# allied partner proposed every single turn with nothing ever coming back (96% of 534 measured
	# proposals died here). The rule now has ONE home that diplomacy_id_sets() calls too, so the prompt and
	# the engine cannot drift; the log line stays so that if they ever do, it shows up in games.jsonl
	# instead of only in a hand-written analysis.
	# ToDo #138 — say WHY. A silent refusal is how #45 stayed invisible for 534 proposals.
	var _blk: String = AllianceRules.negotiate_block_reason(pa, partner_id, alliances,
		_active_player_ids(), game_ruleset.blocs, game_allied_victory)
	if not _blk.is_empty():
		_game_logger.log_alliance_event(current_turn, "negotiation_blocked", pa, partner_id, "", "", _blk)
		return
	# FUT-49 §7.10 / Stufe 3′a — a proposal opens a GROUP: one bilateral negotiation per cross pair, so
	# the resulting bloc is a clique. The pair the proposer actually addressed carries its terms; the
	# others open at zero payment and are negotiated by those two on their own.
	var pairs: Array = AllianceRules.pairs_to_negotiate(pa, partner_id, alliances)
	var mine: Array = [pa, partner_id]
	mine.sort()
	# Stufe 3′c — the notice period belongs to the BLOC. A newcomer takes it over and cannot make joining
	# conditional on shortening it; only between two unallied players does the proposer's figure apply.
	# Stufe 4 — the TERM belongs to the bloc the same way, but it travels as a duration and is only turned
	# into a date at formation (see `_hotseat_try_form_group`): a proposal that sits open for six turns
	# must not silently shorten the pact it eventually creates.
	var terms: Dictionary = AllianceRules.make_terms(
		AllianceRules.admission_notice(pa, partner_id, alliances,
			int(terms_in.get("notice_rounds", ShipTypes.ALLIANCE_NOTICE_MID))),
		int(terms_in.get("term_rounds", 0)),
		int(terms_in.get("pay_a_fighters", 0)), int(terms_in.get("pay_a_bombers", 0)),
		int(terms_in.get("pay_b_fighters", 0)), int(terms_in.get("pay_b_bombers", 0)),
		# FUT-49 Stufe 5 — auch hier durchreichen. Diese Funktion baut die Terme NEU und kopierte nur
		# Frist, Laufzeit und Zahlungen; die Telemetriestufen fielen still auf die Vorgabe zurueck. Das
		# ist dieselbe Bauform wie beim Buendnissatz, der die Terme herausflachte — ein Feld, das eine
		# Zwischenstation nicht kennt, existiert am Ziel nicht.
		int(terms_in.get("telemetry_a", ShipTypes.TELEMETRY_UNSET)),
		int(terms_in.get("telemetry_b", ShipTypes.TELEMETRY_UNSET)))
	# An existing group covering this pair is an UPDATE of that one negotiation, not a second group.
	for neg in alliance_negotiations:
		if (neg["player_a"] == pa and neg["player_b"] == partner_id) \
				or (neg["player_a"] == partner_id and neg["player_b"] == pa):
			# Terms are stated from the proposer's side; flip them if the record is the other way round.
			var _prev_terms: Dictionary = (neg["terms"] as Dictionary).duplicate()
			neg["terms"] = terms if neg["player_a"] == pa else AllianceRules.flip_terms(terms)
			# ⚠ ToDo #144 — only a CHANGED offer clears the approvals. Re-stating the same terms is not a
			# renegotiation, and treating it as one had two consequences:
			#
			#   1. Under simultaneous resolution (FUT-46) every AI decides on the START-of-round state, so
			#      several can propose the same pair in one turn. The first creates the negotiation, the
			#      rest "update" it and wipe whatever was approved. Measured on the first real run with
			#      --heuristic-diplomacy: 43 proposals, 290 approvals, 247 updates, and ZERO alliances.
			#   2. It is the harassment vector recorded as ToDo #139 — proposing every turn keeps a partner
			#      permanently in a negotiation that can never complete.
			#
			# Renegotiating still costs the approvals, which is right: different terms are a different offer.
			var _changed: bool = not AllianceRules.same_terms(_prev_terms, neg["terms"])
			neg["last_modified_by"] = pa
			if _changed:
				neg["approved_by"] = []
				_hotseat_revalidate_neg_logistics(neg["negotiation_id"])
				_game_logger.log_alliance_event(current_turn, "negotiation_updated", pa, partner_id,
					neg["negotiation_id"])
			return

	# Stufe 3′b — one admission per bloc at a time. Checked HERE and not in may_negotiate, because the
	# update path above must still work while this very group is open.
	if AllianceRules.bloc_busy(pa, partner_id, alliances, alliance_negotiations) \
			or AllianceRules.bloc_busy(partner_id, pa, alliances, alliance_negotiations):
		_game_logger.log_alliance_event(current_turn, "negotiation_blocked", pa, partner_id, "", "",
			"bloc_busy")
		return
	var group_id := "grp_%d" % _next_neg_seq
	var expires: int = current_turn + ShipTypes.ALLIANCE_NEGOTIATION_TURNS
	for pair in pairs:
		var x: int = int(pair[0])
		var y: int = int(pair[1])
		var neg_id := "neg_%d" % _next_neg_seq
		_next_neg_seq += 1
		var is_addressed: bool = [x, y] == mine
		# Only the addressed pair starts from the proposer's terms; every other pair starts blank, or the
		# proposer would be dictating what two OTHER players pay each other.
		var t: Dictionary = terms.duplicate() if (is_addressed and x == pa) else (
			AllianceRules.flip_terms(terms) if is_addressed
			else AllianceRules.blank_terms(int(terms["notice_rounds"]), int(terms["term_rounds"])))
		alliance_negotiations.append({
			"negotiation_id": neg_id,
			"group_id": group_id,
			"player_a": x, "player_b": y,
			"created_turn": current_turn,
			"expires_turn": expires,   # ONE expiry for the whole group — it stands or falls together
			"terms": t,
			"pay_a_sources": [], "pay_a_target": -1,
			"pay_b_sources": [], "pay_b_target": -1,
			"approved_by": [],
			"last_modified_by": pa if is_addressed else -1,
		})
		# ⚠ The APPLICANT first, not the sorted pair. Since 3′a the pairs come out of
		# pairs_to_negotiate() sorted, and logging them that way threw the direction away — an analysis
		# could no longer tell who proposed to whom, which silently produced false "cooldown violations"
		# when checking whether a player re-approached a partner it had itself just left.
		_game_logger.log_alliance_event(current_turn, "negotiation_started",
			pa if (x == pa or y == pa) else x, y if x == pa else x, neg_id)


## Every negotiation belonging to one admission. A plain two-player pact is a group of one.
func _neg_group(group_id: String) -> Array:
	if group_id.is_empty():
		return []
	return alliance_negotiations.filter(func(n): return str(n.get("group_id", "")) == group_id)


func _hotseat_revalidate_neg_logistics(neg_id: String) -> void:
	for neg in alliance_negotiations:
		if neg["negotiation_id"] != neg_id:
			continue
		for is_a in [true, false]:
			var pid: int = neg["player_a"] if is_a else neg["player_b"]
			var need_f: int = neg["terms"].get("pay_a_fighters" if is_a else "pay_b_fighters", 0)
			var need_b: int = neg["terms"].get("pay_a_bombers"  if is_a else "pay_b_bombers",  0)
			var src_key: String = "pay_a_sources" if is_a else "pay_b_sources"
			if need_f == 0 and need_b == 0:
				continue
			var sources: Array = neg.get(src_key, [])
			if sources.is_empty():
				continue
			var src_id: int = int(sources[0].get("system_id", -1))
			var valid := false
			for sys in systems:
				if sys.system_id == src_id and sys.owner_id == pid:
					valid = sys.fighter_count >= need_f and sys.bomber_count >= need_b
					break
			if not valid:
				neg[src_key] = []
		break


func _hotseat_alliance_set_logistics(neg_id: String, sources: Array, target: int) -> void:
	for neg in alliance_negotiations:
		if neg["negotiation_id"] != neg_id:
			continue
		if neg["player_a"] != current_player and neg["player_b"] != current_player:
			return
		if neg["player_a"] == current_player:
			neg["pay_a_sources"] = sources
			neg["pay_a_target"] = target
		else:
			neg["pay_b_sources"] = sources
			neg["pay_b_target"] = target
		neg["approved_by"] = neg["approved_by"].filter(func(pid): return pid != current_player)
		break


func _hotseat_alliance_approve(neg_id: String) -> void:
	var idx := -1
	for i in range(alliance_negotiations.size()):
		if alliance_negotiations[i]["negotiation_id"] == neg_id:
			idx = i
			break
	if idx < 0:
		return
	var neg = alliance_negotiations[idx]
	# FUT-49 §7.10 / Stufe 3′a — approval is bilateral again: only the two in THIS negotiation, each with
	# its own terms and its own logistics. What the bloc contributes is that the pacts form together —
	# nothing happens until every pair in the group is settled.
	var pa_id: int = neg["player_a"]
	var pb_id: int = neg["player_b"]
	if current_player != pa_id and current_player != pb_id:
		return
	if not _hotseat_logistics_complete(neg, current_player):
		return
	if current_player not in neg["approved_by"]:
		neg["approved_by"].append(current_player)
		neg["last_modified_by"] = current_player
	var _ap_partner: int = pb_id if pa_id == current_player else pa_id
	_game_logger.log_alliance_event(current_turn, "approved", current_player, _ap_partner, neg_id)
	var grp_id: String = str(neg.get("group_id", ""))
	if AllianceRules.group_settled(_neg_group(grp_id)):
		_hotseat_try_form_group(grp_id)


## FUT-49 §7.10 / Stufe 3′a — cancelling IS the refusal, and it kills the WHOLE GROUP. A member who does
## not want the newcomer says no in its own bilateral negotiation, and that ends the admission — the
## alternative (only its own pair dies) would leave a half-admission that can never complete but sits
## there until it expires.
## ToDo #139 / AL-91 — a NO costs the asker something. AL-63 covered only the walk-out from a standing
## pact; a refusal cost nothing at all, so the refused party could ask again next turn, and every turn
## after that. The only brake was `bloc_busy`. That was a corner case while offers merely expired — since
## #155 showed the heuristic incoming offers at all, refusal is the COMMONEST outcome in the whole
## diplomacy path (4276 cancellations against 3093 expiries).
##
## ⚠ Only the ASKER is cooled down, and only when the canceller is not the one who made the offer:
## withdrawing your own proposal is not a rejection of anybody, and penalising the other side for it
## would bar an offer they never made.
func _record_refusal_cooldown(neg: Dictionary, canceller: int, other: int) -> void:
	if int(neg.get("last_modified_by", -1)) != other:
		return
	if other < 0 or other >= players.size():
		return
	var cd: Dictionary = players[other].ai_state.get("alliance_cooldowns", {})
	cd[canceller] = current_turn + ShipTypes.ALLIANCE_REJECT_COOLDOWN_TURNS
	players[other].ai_state["alliance_cooldowns"] = cd
	# ToDo #139, zweite Hälfte — the cooldown hides the option for a few turns; this REMEMBERS why. Kept in
	# ai_state rather than in the relations ledger on purpose: the ledger is serialised into the save and
	# the MP snapshot, and "who said no to me" needs neither. Fog-honest — it is my own refusal to recall.
	var rf: Dictionary = players[other].ai_state.get("refused_by", {})
	rf[canceller] = current_turn
	players[other].ai_state["refused_by"] = rf


## ToDo #172 — `reason` ohne Vorgabewert, über fünf Aufrufstellen. Ein Vorgabewert hätte ausgerechnet die
## Stelle, die einen Token besitzt (die Heuristik), weiter nichts übergeben lassen — AL-79 zum wiederholten
## Mal. Menschen schreiben "human"; das ist im Log genauso wertvoll wie der Regel-Token.
func _hotseat_alliance_cancel(neg_id: String, reason: String) -> void:
	for _cn in alliance_negotiations:
		if _cn["negotiation_id"] != neg_id:
			continue
		if current_player != _cn["player_a"] and current_player != _cn["player_b"]:
			return
		var _cp: int = _cn["player_b"] if _cn["player_a"] == current_player else _cn["player_a"]
		_game_logger.log_alliance_event(current_turn, "cancelled", current_player, _cp, neg_id,
			"", reason)
		_record_refusal_cooldown(_cn, current_player, _cp)
		# The clicked pair is logged above; its siblings die with it and say so (#154).
		_hotseat_drop_group(str(_cn.get("group_id", "")), "sibling_cancelled", neg_id)
		return
	alliance_negotiations = alliance_negotiations.filter(
		func(n): return n["negotiation_id"] != neg_id)


## Same JSON float/int hazard as game_session.gd's _normalized_neg()/resume_from_save(): numbers
## round-tripped through JSON (MP state snapshots, save-file load) come back as float, which
## silently breaks `in`/`.has()` checks against them (e.g. fleet.owner_id in _get_ally_ids(...))
## even though `==` comparisons still work — masking the bug until something like #55's allied
## fleet arrows made the missing result visible. Normalise on ingestion, not at every use site.
func _normalize_alliances(arr: Array) -> Array:
	var out: Array = []
	for al in arr:
		if not (al is Dictionary):
			continue
		var a: Dictionary = (al as Dictionary).duplicate(true)
		# partner_id belongs to the PERSONALISED shape the MP server sends (see _get_ally_ids).
		for k in ["player_a", "player_b", "partner_id", "formed_turn", "notice_rounds", "expires_turn",
				"terminated_by", "termination_turn"]:
			if a.has(k):
				a[k] = int(a[k])
		# ⚠ FUT-49 Stufe 5 — auch die TERME zurueck auf int. Nach einem JSON-Round-Trip sind sie Floats;
		# heute liest jede Stelle sie durch `int()`, aber genau darauf zu bauen ist die Bauform von
		# SV-25/SV-27. An der GRENZE koerzieren kostet nichts und haelt auch die naechste Lesestelle.
		if a.get("terms") is Dictionary:
			var tt: Dictionary = a["terms"]
			for tk in ["notice_rounds", "term_rounds", "pay_a_fighters", "pay_a_bombers",
					"pay_b_fighters", "pay_b_bombers", "telemetry_a", "telemetry_b"]:
				if tt.has(tk):
					tt[tk] = int(tt[tk])
		out.append(a)
	return out


func _normalize_negotiations(arr: Array) -> Array:
	var out: Array = []
	for neg in arr:
		if not (neg is Dictionary):
			continue
		var n: Dictionary = (neg as Dictionary).duplicate(true)
		for k in ["player_a", "player_b", "created_turn", "expires_turn", "pay_a_target", "pay_b_target",
				"last_modified_by"]:
			if n.has(k):
				n[k] = int(n[k])
		if n.get("approved_by") is Array:
			n["approved_by"] = (n["approved_by"] as Array).map(func(x): return int(x))
		for src_key in ["pay_a_sources", "pay_b_sources"]:
			if n.get(src_key) is Array:
				var fixed: Array = []
				for src in n[src_key]:
					if src is Dictionary and src.has("system_id"):
						var s: Dictionary = (src as Dictionary).duplicate()
						s["system_id"] = int(s["system_id"])
						fixed.append(s)
					else:
						fixed.append(src)
				n[src_key] = fixed
		out.append(n)
	return out


## Returns the partner id in `al` for `player_id`, or -1 if the alliance does not involve them.
##
## #56: `alliances` can hold TWO different shapes, and the helpers below used to understand only one.
##   * engine shape      — {player_a, player_b, …}: SP, hotseat, savegames, and the server's own
##                         game copy (server_mode main.gd), where every player's alliances live
##                         in one list.
##   * personalised shape — {partner_id, …}: what an MP client receives, because
##                         game_session._alliances_for(pid) rewrites the list per recipient and
##                         drops player_a/player_b entirely (only alliances that pid is part of
##                         survive the filter, so the partner alone is enough to describe them).
## Reading only player_a/player_b returned [] on EVERY MP client — allied fleet arrows and
## client-side shared vision were dead in multiplayer while the diplomacy panel still showed the
## alliance as active, since that panel reads partner_id.
func _alliance_partner(al: Dictionary, player_id: int) -> int:
	if al.has("player_a") or al.has("player_b"):
		if al.get("player_a") == player_id:
			return int(al["player_b"])
		if al.get("player_b") == player_id:
			return int(al["player_a"])
		return -1
	if al.has("partner_id") and player_id == current_player:
		# Personalised list — it only ever describes the receiving client's own alliances, so it can
		# answer for current_player and for nobody else.
		return int(al["partner_id"])
	return -1


## AL-23a (#60): true while the alliance still BINDS the two players — which includes the notice
## period. Before this, every consumer demanded status == "active", so giving notice ended the
## alliance outright in every respect that mattered (combat protection, combined waves, allied
## garrison, gifts) and `notice_rounds` was left as a pure lockout on taking a new partner. A notice
## period that binds nothing is not a notice period.
func _alliance_binds(al: Dictionary) -> bool:
	var st := str(al.get("status", ""))
	return st == "active" or st == "terminating"


## AL-23b (#60): did `player_id` give the notice on this alliance? The terminator picks the moment,
## so letting them keep shared vision through the notice period would hand the side that walks out a
## free reconnaissance window against a partner who now knows an attack is coming. They lose sight at
## once; the other side keeps it until dissolution. `terminated_by` is the engine shape's field;
## `i_terminated` is the per-recipient boolean the MP server derives from it (_alliances_for).
func _alliance_terminated_by(al: Dictionary, player_id: int) -> bool:
	if str(al.get("status", "")) != "terminating":
		return false
	if al.has("terminated_by"):
		return int(al["terminated_by"]) == player_id
	return player_id == current_player and bool(al.get("i_terminated", false))


## Player IDs bound to player_id by an alliance — active OR under notice (AL-23a). This is the list
## for GAME MECHANICS: no combat between them, allied garrison, battery support, fleet gifts.
## For anything to do with what a player can SEE, use _get_vision_ally_ids() instead.
func _get_ally_ids(player_id: int) -> Array:
	var ids: Array = []
	for al in alliances:
		if not _alliance_binds(al):
			continue
		var partner := _alliance_partner(al, player_id)
		if partner >= 0:
			ids.append(partner)
	return ids


## Player IDs whose territory, fleets and sensor net player_id shares (AL-48/AL-49) — the same list
## as _get_ally_ids() except that the side which GAVE NOTICE is dropped immediately (AL-23b).
func _get_vision_ally_ids(player_id: int) -> Array:
	var ids: Array = []
	for al in alliances:
		if not _alliance_binds(al):
			continue
		if _alliance_terminated_by(al, player_id):
			continue
		var partner := _alliance_partner(al, player_id)
		if partner < 0:
			continue
		# FUT-49 Stufe 5 (§7.6) — Sicht kommt aus dem TERM, nicht mehr aus dem blossen Bestehen des
		# Pakts. Massgeblich ist, was der PARTNER MIR gewaehrt, nicht was ich ihm: die Stufe ist
		# einseitig (E2-i), und wer sie verwechselt, dreht die Richtung lautlos um.
		if _telemetry_granted_to(al, player_id) >= ShipTypes.TELEMETRY_LIVE:
			ids.append(partner)
	return ids


## FUT-49 Stufe 5 (AL-105, §7.6) — die SCHNAPPSCHUSS-Stufen 1 und 2, einmalig bei Vertragsschluss.
##
## Bis hierher wirkte nur die Schwelle bei 3: 0/1/2 gaben gleich viel (nichts), 3/4 gleich viel (alles).
## Der Schieber hatte damit fuenf Rastungen und zwei Wirkungen — eine Skala, auf der man sich nicht in
## der Mitte treffen kann, und genau das ist der Verhandlungsraum, den §7.6 will.
##
## Stufe 1 gibt den BESITZER, aber nicht die Staerken; Stufe 2 zusaetzlich die genauen Werte. Beide
## altern danach: `seen_turn` bleibt stehen, der Empfaenger sieht also, wie alt seine Information ist.
## Das ist derselbe Zustand, den E2-iii nach Paktende ohnehin vorsieht — der letzte Stand bleibt.
func _apply_telemetry_snapshot(pa: int, pb: int, terms: Dictionary) -> void:
	# ⚠ Richtung: `telemetry_a` ist, was A dem B GEWAEHRT — Empfaenger ist also pb.
	_snapshot_one_way(pb, pa, int(terms.get("telemetry_a", ShipTypes.TELEMETRY_LEGACY)))
	_snapshot_one_way(pa, pb, int(terms.get("telemetry_b", ShipTypes.TELEMETRY_LEGACY)))


## Ein Schnappschuss von `grantor`s Systemen in `recipient`s Gedaechtnis.
func _snapshot_one_way(recipient: int, grantor: int, level: int) -> void:
	if level < ShipTypes.TELEMETRY_SNAP_COARSE or level >= ShipTypes.TELEMETRY_LIVE:
		return   # 0 gibt nichts; ab 3 liefert die laufende Einsicht ohnehin mehr
	if not system_memory.has(recipient):
		system_memory[recipient] = {}
	var exact: bool = level >= ShipTypes.TELEMETRY_SNAP_EXACT
	for sys in systems:
		if sys.owner_id != grantor:
			continue
		system_memory[recipient][sys.system_id] = {
			"owner_id": sys.owner_id,
			"fighter_count": sys.fighter_count if exact else "?",
			"bomber_count": sys.bomber_count if exact else 0,
			"battery_count": sys.battery_count if exact else -1,
			"has_batteries": sys.battery_count > 0,
			"seen_turn": current_turn,
		}


## Stufe 4 — was der Partner ueber DRITTE weiss, laufend. Das ist der groesste Wertsprung der Skala
## (E2-ii): nicht mehr Sicht auf den Partner, sondern auf dessen Aufklaerung.
##
## ⚠ Nur NEUERE Eintraege ueberschreiben. Ohne den `seen_turn`-Vergleich wuerde ein alter Stand des
## Partners meine frische eigene Aufklaerung ueberschreiben — die Stufe wuerde mich schlechter
## informieren als gar keine, und das faellt beim Spielen fast nicht auf.
func _merge_ally_memory(player_id: int) -> void:
	if not system_memory.has(player_id):
		return
	for al in alliances:
		if not _alliance_binds(al) or _alliance_terminated_by(al, player_id):
			continue
		var partner := _alliance_partner(al, player_id)
		if partner < 0 or _telemetry_granted_to(al, player_id) < ShipTypes.TELEMETRY_MEMORY:
			continue
		var theirs: Dictionary = system_memory.get(partner, {})
		for sid in theirs:
			var their_e: Dictionary = theirs[sid]
			# Ueber den Partner selbst sagt das nichts Neues — Stufe 4 schliesst Stufe 3 ein.
			if int(their_e.get("owner_id", -1)) == partner:
				continue
			var mine: Dictionary = system_memory[player_id].get(sid, {})
			if int(their_e.get("seen_turn", -1)) > int(mine.get("seen_turn", -1)):
				system_memory[player_id][sid] = their_e.duplicate(true)


## Welche Telemetriestufe gewaehrt der Partner DIESEM Spieler? (Nicht umgekehrt.)
##
## ⚠ `telemetry_a` ist, was A dem B gewaehrt. Wer also als B fragt, liest `telemetry_a`.
func _telemetry_granted_to(al: Dictionary, player_id: int) -> int:
	var t: Dictionary = al.get("terms", {})
	var is_a: bool = int(al.get("player_a", -1)) == player_id
	# ⚠ LEGACY, nicht DEFAULT: hier wird ein VORHANDENER Pakt gelesen. Fehlt das Feld, stammt der
	# Datensatz von vor Stufe 5 und hatte volle Sicht aus dem blossen Bestehen (AL-48/49) — die darf ein
	# Update ihm nicht nachtraeglich wegnehmen. DEFAULT ist die andere Frage: was ein NEUES Angebot
	# bedeutet, in dem nichts steht. Seit 5a sind das zwei verschiedene Zahlen.
	return int(t.get("telemetry_a" if not is_a else "telemetry_b", ShipTypes.TELEMETRY_LEGACY))


## AL-23a exception: true only while the alliance is INTACT — `active`, never under notice.
## A shared victory (FUT-44, both forms) requires this rather than _are_allied(): the notice period
## keeps every battlefield benefit, so if a joint win survived it too, giving notice would cost
## nothing at all and the whole point of AL-23b would be undone.
func _alliance_intact(pid_a: int, pid_b: int) -> bool:
	for al in alliances:
		if str(al.get("status", "")) != "active":
			continue
		if al.has("player_a") or al.has("player_b"):
			var a: int = int(al.get("player_a", -1))
			var b: int = int(al.get("player_b", -1))
			if (a == pid_a and b == pid_b) or (a == pid_b and b == pid_a):
				return true
		elif al.has("partner_id"):
			var partner: int = int(al["partner_id"])
			if (pid_a == current_player and pid_b == partner) \
					or (pid_b == current_player and pid_a == partner):
				return true
	return false


## Returns true if pid_a and pid_b are bound by an alliance (active or under notice, AL-23a).
func _are_allied(pid_a: int, pid_b: int) -> bool:
	for al in alliances:
		if not _alliance_binds(al):
			continue
		if al.has("player_a") or al.has("player_b"):
			var a: int = int(al.get("player_a", -1))
			var b: int = int(al.get("player_b", -1))
			if (a == pid_a and b == pid_b) or (a == pid_b and b == pid_a):
				return true
		elif al.has("partner_id"):
			var partner: int = int(al["partner_id"])
			if (pid_a == current_player and pid_b == partner) \
					or (pid_b == current_player and pid_a == partner):
				return true
	return false


## FUT-49 §7.10 / Stufe 3′d — terminating always concerns the WHOLE BLOC (AL-22a). A member leaves every
## pact it holds at once, unilaterally and without anyone's consent; the remaining members stay allied
## among themselves. `alliance_id` only identifies who is leaving — which pact was clicked is immaterial.
##
## ⚠ This is what keeps the bloc a clique, and with it the agreement between non-aggression, victory and
## revolts. Were single pacts terminable, A could drop C while both stayed connected through B, and the
## two would be in one bloc for V-07 and V-08 while free to attack each other — precisely the hole
## AL-01a closes. Every rule that assumes "same bloc means allied" rests on this one.
## FUT-49 Stufe 3′f/3′g — table a bloc motion. `kind` is "expel" (target = the member to remove) or
## "notice" (value = the new common notice period). The proposer approves by tabling it.
func _hotseat_bloc_motion(kind: String, target: int, value: int) -> void:
	var members: Array = _bloc_members(current_player)
	if members.size() < 2:
		return
	if kind == "expel" and (not target in members or target == current_player):
		return   # you cannot expel a non-member, and leaving is AL-22a's unilateral act, not a motion
	if kind == "notice" and value < 1:
		return
	for m in bloc_motions:
		if m["kind"] == kind and int(m.get("target", -1)) == target \
				and current_player in _bloc_members(int(m["proposer"])):
			return   # this bloc is already voting on exactly this
	var motion := {
		"motion_id": "mot_%d" % _next_motion_seq,
		"kind": kind, "target": target, "value": value,
		"proposer": current_player,
		"approved_by": [current_player],
		"expires_turn": current_turn + ShipTypes.ALLIANCE_NEGOTIATION_TURNS,
	}
	_next_motion_seq += 1
	bloc_motions.append(motion)
	_game_logger.log_alliance_event(current_turn, "motion_" + kind, current_player, target, "")
	if AllianceRules.motion_carried(kind, target, current_player, alliances, motion["approved_by"]):
		_hotseat_apply_motion(motion)


func _hotseat_bloc_motion_approve(motion_id: String) -> void:
	for m in bloc_motions:
		if str(m["motion_id"]) != motion_id:
			continue
		if not current_player in AllianceRules.motion_approvers(
				str(m["kind"]), int(m["target"]), int(m["proposer"]), alliances):
			return
		if not current_player in m["approved_by"]:
			m["approved_by"].append(current_player)
		_game_logger.log_alliance_event(current_turn, "motion_approved",
			current_player, int(m["target"]), "")
		if AllianceRules.motion_carried(str(m["kind"]), int(m["target"]), int(m["proposer"]),
				alliances, m["approved_by"]):
			_hotseat_apply_motion(m)
		return


## A member that does not want the motion kills it outright, rather than letting it hang until it expires.
func _hotseat_bloc_motion_reject(motion_id: String) -> void:
	for m in bloc_motions:
		if str(m["motion_id"]) != motion_id:
			continue
		if not current_player in AllianceRules.motion_approvers(
				str(m["kind"]), int(m["target"]), int(m["proposer"]), alliances):
			return
		_game_logger.log_alliance_event(current_turn, "motion_rejected",
			current_player, int(m["target"]), "")
		break
	bloc_motions = bloc_motions.filter(func(x): return str(x["motion_id"]) != motion_id)


func _hotseat_apply_motion(motion: Dictionary) -> void:
	var kind: String = str(motion["kind"])
	var target: int = int(motion["target"])
	if kind == "expel":
		# ⚠ The notice period RUNS. Without it an expulsion would be a licence for a first strike:
		# unanimous vote and attack in the same turn. With it AL-23a keeps binding both sides, so the
		# expelled player is warned and can position itself — which is what a notice period is for.
		#
		# `terminated_by` is set to the EXPELLING member on each pact, and that one line gives AL-23b's
		# asymmetry for free: the bloc loses sight of the target at once, the target keeps sight of the
		# bloc. Whoever picks the moment pays — which is exactly what makes an expulsion expensive
		# enough not to be routine.
		for al in alliances:
			if str(al.get("status", "")) != "active":
				continue
			var pa: int = int(al["player_a"])
			var pb: int = int(al["player_b"])
			if pa != target and pb != target:
				continue
			var expeller: int = pb if pa == target else pa
			if not expeller in motion["approved_by"]:
				continue
			al["status"] = "terminating"
			al["terminated_by"] = expeller
			al["termination_turn"] = current_turn
			_game_logger.log_alliance_event(current_turn, "expelled", expeller, target, "",
				str(al["id"]))
	elif kind == "notice":
		# AL-01d: the period is replicated in every pact, so an amendment writes them all at once.
		var value: int = maxi(1, int(motion["value"]))
		for al in alliances:
			if str(al.get("status", "")) == "dissolved":
				continue
			if int(al["player_a"]) in motion["approved_by"] or int(al["player_b"]) in motion["approved_by"]:
				al["notice_rounds"] = value
		_game_logger.log_alliance_event(current_turn, "notice_amended",
			int(motion["proposer"]), value, "")
	bloc_motions = bloc_motions.filter(func(x): return x["motion_id"] != motion["motion_id"])


## ToDo #159 — `reason` carries WHY, into `games.jsonl`. Deliberately WITHOUT a default value: this
## function has five call sites and a default would have let the one that matters (the heuristic's, the
## only one that knows a token) keep passing nothing while everything still compiled. That is exactly how
## AL-79 happened. The human paths say "human", which is itself worth telling apart in the log.
func _hotseat_alliance_terminate(alliance_id: String, reason: String) -> void:
	var leaving := -1
	for al in alliances:
		if al["id"] == alliance_id:
			if al.get("player_a") == current_player or al.get("player_b") == current_player:
				leaving = current_player
			break
	if leaving < 0:
		return
	for al in alliances:
		if str(al.get("status", "")) != "active":
			continue
		if al["player_a"] != leaving and al["player_b"] != leaving:
			continue
		al["status"] = "terminating"
		al["terminated_by"] = leaving
		al["termination_turn"] = current_turn
		var _tp: int = al["player_b"] if al["player_a"] == leaving else al["player_a"]
		_game_logger.log_alliance_event(current_turn, "terminate_initiated",
			leaving, _tp, "", al["id"], reason)
		# ⚠ ToDo #166 — the cooldown belongs HERE, in the cascade, not at the call site. Leaving is
		# bloc-wide (AL-22a/Stufe 3'd): this loop puts EVERY pact of the leaver under notice, while both
		# writers of AL-63 recorded a cooldown for the single partner whose alliance_id was in the action.
		# In a bloc of three the second ex-partner therefore came back on offer at once. Measured over 800
		# games: of the 8 pacts re-formed within one turn of dissolving, **8 of 8** had a terminator that
		# held more than one pact. Writing it where the pact actually dies cannot miss one.
		# ⚠ ToDo #167 — the cooldown is NO LONGER written here. It starts when the pact actually dies
		# (see _hotseat_process_alliance_terminations): counted from the notice, the notice ran INSIDE it,
		# so with the default 5 and a cooldown of 10 only five turns were left once the pact ended, and a
		# negotiated notice >= 10 removed it altogether. `WRS_ABLATE=cooldown_from_notice` restores the
		# old timing so the measurement stays reproducible.
		if leaving >= 0 and leaving < players.size() \
				and AiController._ablated("cooldown_from_notice"):
			var _cdm: Dictionary = players[leaving].ai_state.get("alliance_cooldowns", {})
			_cdm[_tp] = current_turn + ShipTypes.ALLIANCE_COOLDOWN_TURNS
			players[leaving].ai_state["alliance_cooldowns"] = _cdm
		_record_relation(leaving, _tp, "betray")  # FUT-47: the leaver betrayed each partner it had


func _hotseat_logistics_complete(neg: Dictionary, pid: int) -> bool:
	var is_a: bool = neg["player_a"] == pid
	# Outgoing: ships I send to partner
	var out_f: int = neg["terms"]["pay_a_fighters"] if is_a else neg["terms"]["pay_b_fighters"]
	var out_b: int = neg["terms"]["pay_a_bombers"]  if is_a else neg["terms"]["pay_b_bombers"]
	# Incoming: ships partner sends to me (I must specify my receive target)
	var in_f: int  = neg["terms"]["pay_b_fighters"] if is_a else neg["terms"]["pay_a_fighters"]
	var in_b: int  = neg["terms"]["pay_b_bombers"]  if is_a else neg["terms"]["pay_a_bombers"]
	if out_f > 0 or out_b > 0:
		var sources: Array = neg["pay_a_sources"] if is_a else neg["pay_b_sources"]
		if sources.is_empty():
			return false
	if in_f > 0 or in_b > 0:
		var recv_target: int = neg["pay_a_target"] if is_a else neg["pay_b_target"]
		if recv_target < 0:
			return false
	return true


## FUT-49 §7.10 / Stufe 3′a — form EVERY pact of the group, or none of them.
##
## ⚠ Atomicity is the whole point and it constrains the order: all payments are validated FIRST, then
## deducted. Doing it pact by pact would leave the earlier transfers already gone when a later payer turns
## out to be short — the admission would half-happen, which is exactly what "all pacts form at once"
## must not mean. AL-15's re-validation therefore runs across the group, not per pair.
func _hotseat_try_form_group(group_id: String) -> void:
	var group: Array = _neg_group(group_id)
	if group.is_empty():
		return
	for neg in group:
		if not _hotseat_can_pay(neg["player_a"], neg["pay_a_sources"], neg["pay_b_target"]) \
				or not _hotseat_can_pay(neg["player_b"], neg["pay_b_sources"], neg["pay_a_target"]):
			_game_logger.log_alliance_event(current_turn, "formation_failed",
				neg["player_a"], neg["player_b"], neg["negotiation_id"])
			_hotseat_drop_group(group_id, "sibling_failed", str(neg["negotiation_id"]))
			return

	for neg in group:
		var terms: Dictionary = neg["terms"]
		var pa: int = neg["player_a"]
		var pb: int = neg["player_b"]
		if terms["pay_a_fighters"] > 0 or terms["pay_a_bombers"] > 0:
			_hotseat_deduct_and_send(pa, pb, neg["pay_a_sources"], neg["pay_b_target"],
				terms["pay_a_fighters"], terms["pay_a_bombers"])
		if terms["pay_b_fighters"] > 0 or terms["pay_b_bombers"] > 0:
			_hotseat_deduct_and_send(pb, pa, neg["pay_b_sources"], neg["pay_a_target"],
				terms["pay_b_fighters"], terms["pay_b_bombers"])
		var alliance_id := "al_%d" % _next_alliance_seq
		_next_alliance_seq += 1
		alliances.append({
			"id": alliance_id,
			"player_a": pa, "player_b": pb,
			"formed_turn": current_turn,
			"notice_rounds": terms["notice_rounds"],
			# FUT-49 Stufe 5 (AL-101) — die Telemetriestufen MUESSEN mit an den Pakt. Der Satz flacht
			# die Terme heraus; was hier fehlt, existiert fuer die Sicht nicht, und `_get_vision_ally_ids`
			# faellt still auf die Vorgabe zurueck. Genau daran war der erste Anlauf wirkungslos, und der
			# Test merkte es nicht, weil er den Bundessatz von Hand baute statt ihn erzeugen zu lassen.
			# ⚠ ZWEI Schreiber: hier und in der jeweils anderen Datei. Nur einen zu aendern tarnt die
			# Aenderung als wirkungslos (dieselbe Bauform wie #167).
			"terms": (terms as Dictionary).duplicate(true),
			# Stufe 4 (AL-94) — the negotiated DURATION becomes a DATE here, and only here. Asked before
			# this pact is appended, so a bloc admission reads the date the sitting members already hold
			# rather than the one the first pair of this very group just wrote.
			"expires_turn": AllianceRules.admission_expiry(pa, pb, alliances, current_turn,
				int(terms.get("term_rounds", 0))),
			"status": "active",
			"terminated_by": -1,
			"termination_turn": -1,
		})
		_game_logger.log_alliance_event(current_turn, "formed", pa, pb, "", alliance_id, "",
			{"telemetry_a": int(terms.get("telemetry_a", -1)),
			"telemetry_b": int(terms.get("telemetry_b", -1)),
			# ToDo #187 — auch die VERTRAGSZAHLEN ins Log. Ohne sie liess sich nicht unterscheiden, ob
			# ein Arm mehr Pakte KUENDIGT oder nur weniger regulaer ABLAUFEN laesst; genau daran ist die
			# Ursachensuche zu 5d haengengeblieben.
			"term_rounds": int(terms.get("term_rounds", -1)),
			"notice_rounds": int(terms.get("notice_rounds", -1))})
		# FUT-49 Stufe 5 (AL-105) — Stufen 1/2 sind ein EINMALIGER Schnappschuss und fallen genau hier
		# an. ⚠ Zweiter Schreiber in game_session.gd; nur einen zu aendern tarnt die Aenderung als
		# wirkungslos (dieselbe Bauform wie #167, in dieser Stufe zum fuenften Mal).
		_apply_telemetry_snapshot(pa, pb, terms)
		# Phase 4 — reveal all stations to both new allies
		for station in stations:
			if station["owner_id"] == pa and pb not in station["discovered_by"]:
				station["discovered_by"].append(pb)
			elif station["owner_id"] == pb and pa not in station["discovered_by"]:
				station["discovered_by"].append(pa)

	_hotseat_drop_group(group_id)
	# Any other talks the enlarged bloc has made pointless (the two are now in one bloc) are dropped; the
	# rest are re-opened for approval, because their bloc — and so what they are agreeing to — has changed.
	var new_bloc: Array = AllianceRules.bloc_members(int(group[0]["player_a"]), alliances)
	var still_open: Array = []
	for n in alliance_negotiations:
		if not AllianceRules.may_negotiate(n["player_a"], n["player_b"], alliances, _active_player_ids(), game_ruleset.blocs, game_allied_victory):
			_game_logger.log_alliance_event(current_turn, "negotiation_obsolete",
				n["player_a"], n["player_b"], n["negotiation_id"])
			continue
		if n["player_a"] in new_bloc or n["player_b"] in new_bloc:
			n["approved_by"] = []
		still_open.append(n)
	alliance_negotiations = still_open


## ToDo #154 — `reason` decides whether the siblings are REPORTED as dropped. A group that just became an
## alliance is consumed, not abandoned, and logging that as a drop would double-count against `formed`;
## every other caller ends talks that were still live, and those pairs each need their own terminal event
## or the ledger does not close. The pair the player actually clicked is logged by the caller.
func _hotseat_drop_group(group_id: String, reason: String = "", except_id: String = "") -> void:
	var _kept: Array = []
	for n in alliance_negotiations:
		if str(n.get("group_id", "")) != group_id:
			_kept.append(n)
			continue
		# ⚠ `except_id` is the pair the caller has ALREADY reported (as `cancelled` or `formation_failed`).
		# Without it that pair would carry two terminal events and the ledger would over-close — the
		# mirror image of the hole this whole change exists to fix.
		if reason != "" and str(n.get("negotiation_id", "")) != except_id:
			_game_logger.log_alliance_event(current_turn, "negotiation_dropped",
				int(n["player_a"]), int(n["player_b"]), str(n.get("negotiation_id", "")), "", reason)
	alliance_negotiations = _kept


## Validation half of _hotseat_deduct_and_send, split out so a group can be checked before ANY ship moves.
func _hotseat_can_pay(payer_id: int, sources: Array, target_id: int) -> bool:
	if sources.is_empty():
		return true   # nothing owed on this side
	if _get_entity_world_pos(target_id) == Vector2.ZERO:
		return false
	for src in sources:
		var sys = _find_system_node(int(src.get("system_id", -1)))
		if sys == null or sys.owner_id != payer_id:
			return false
		if sys.fighter_count < int(src.get("fighters", 0)):
			return false
		if sys.bomber_count < int(src.get("bombers", 0)):
			return false
	return true


func _hotseat_deduct_and_send(payer_id: int, recipient_id: int, sources: Array,
		target_id: int, need_f: int, need_b: int) -> bool:
	var target_pos := _get_entity_world_pos(target_id)
	if target_pos == Vector2.ZERO:
		return false
	for src in sources:
		var sys = _find_system_node(int(src.get("system_id", -1)))
		if sys == null or sys.owner_id != payer_id:
			return false
		if sys.fighter_count < int(src.get("fighters", 0)):
			return false
		if sys.bomber_count < int(src.get("bombers", 0)):
			return false
	# All valid — deduct and create fleets
	for src in sources:
		var sys = _find_system_node(int(src.get("system_id", -1)))
		var f: int = int(src.get("fighters", 0))
		var b: int = int(src.get("bombers", 0))
		if f == 0 and b == 0:
			continue
		sys.remove_fighters(f)
		sys.remove_bombers(b)
		var dist: float = sys.position.distance_to(target_pos)
		fleets_in_transit.append(Fleet.new(recipient_id, f, sys.system_id, target_id,
			current_turn, dist, b))
	return true


func _hotseat_process_alliance_expirations() -> void:
	# ⚠ ToDo #154 — this filtered silently, and it is the single biggest hole in the diplomacy record:
	# a negotiation nobody answers is the NORMAL outcome (87 % of them), and it left no trace at all.
	var _kept: Array = []
	for neg in alliance_negotiations:
		if current_turn < int(neg.get("expires_turn", 0)):
			_kept.append(neg)
			continue
		_game_logger.log_alliance_event(current_turn, "negotiation_expired",
			int(neg["player_a"]), int(neg["player_b"]), str(neg.get("negotiation_id", "")), "",
			"unanswered")
	alliance_negotiations = _kept
	# Stufe 3′f/3′g: motions expire the same way, and one whose bloc has changed under it is dropped —
	# the approvals it holds were given by a different set of members than the one that would now be
	# bound by it.
	bloc_motions = bloc_motions.filter(func(m):
		if current_turn >= int(m.get("expires_turn", 0)):
			return false
		return AllianceRules.motion_approvers(str(m["kind"]), int(m["target"]),
			int(m["proposer"]), alliances).size() >= 2
	)


func _hotseat_process_alliance_terminations() -> void:
	# FUT-49 §3 / Stufe 4 (AL-94) — a pact that has reached its own end dies FIRST, and differently.
	#
	# ⚠ Three things it deliberately does NOT do, each of them the point of the stage: no notice period
	# (there is nothing to give notice of — both sides agreed to this turn when they signed), no
	# `terminated_by` (so AL-23b's vision asymmetry never arises: the pact simply ends for both at once),
	# and no AL-63 cooldown (that is the price of walking OUT of a standing pact; letting one run its
	# course is not a breach, and the pair may renew at once). Expiry is the normal exit — which is what
	# turns `terminate` into the breach that `notice_rounds` was always meant to price.
	#
	# ⚠ In the same pass as the terminations on purpose: this is the "which pacts die this turn" step, and
	# a second pass would have needed its own two call sites (main + simulation_runner) to stay in step.
	# Every pact of a bloc carries the SAME date (AllianceRules.bloc_expiry), so a bloc ends whole.
	for al in alliances:
		if not AllianceRules.pact_expired(al, current_turn):
			continue
		al["status"] = "dissolved"
		_game_logger.log_alliance_event(current_turn, "expired",
			al["player_a"], al["player_b"], "", al["id"])
	for al in alliances:
		if al["status"] != "terminating":
			continue
		var dissolve_turn: int = al.get("termination_turn", 0) + al.get("notice_rounds", 0)
		if current_turn >= dissolve_turn:
			al["status"] = "dissolved"
			_game_logger.log_alliance_event(current_turn, "dissolved",
				al["player_a"], al["player_b"], "", al["id"])
			# ⚠ ToDo #167 — AL-63 starts HERE, at the dissolution. Measured over 1600 games
			# (docs/sim-runs/cooldown-timing-167): every re-formation before the full cooldown vanishes
			# (19 -> 0, all of them at a gap of exactly 5 = 10 minus the default notice) while the game
			# barely moves — pacts 1553 -> 1540, shared wins 340 -> 335, timeouts 378 -> 380, control 626
			# in both arms, no persona shifting by more than 0.003.
			if not AiController._ablated("cooldown_from_notice"):
				var _by: int = int(al.get("terminated_by", -1))
				var _other: int = int(al["player_b"]) if _by == int(al["player_a"]) else int(al["player_a"])
				if _by >= 0 and _by < players.size():
					var _cd2: Dictionary = players[_by].ai_state.get("alliance_cooldowns", {})
					_cd2[_other] = current_turn + ShipTypes.ALLIANCE_COOLDOWN_TURNS
					players[_by].ai_state["alliance_cooldowns"] = _cd2


## Returns the player name from the players array.
func _get_player_name(player_id: int) -> String:
	if player_id >= 0 and player_id < players.size():
		return players[player_id].player_name
	return _t("player_default_name") % (player_id + 1)


## Build the waiting-screen label text from missing players + reconnect countdowns.
## Shared line-builder for both waiting displays: transition_screen's full block (SP hotseat
## transitions, and the reconnect-countdown case, which stays on the more disruptive full-screen
## overlay) and #54's compact turn_label line for the normal-mode MP wait.
func _build_waiting_lines() -> Array[String]:
	var lines: Array[String] = []
	if not _waiting_missing_ids.is_empty():
		var names: Array[String] = []
		for pid in _waiting_missing_ids:
			if pid < players.size():
				names.append(players[pid].player_name)
			else:
				names.append(_t("player_default_name") % (pid + 1))
		lines.append(_t("waiting_for") % "\n".join(names))
	for pid in _reconnect_countdowns:
		var secs: int = int(ceil(_reconnect_countdowns[pid]))
		var pname: String = _t("player_default_name") % (pid + 1)
		if pid < players.size():
			pname = players[pid].player_name
		lines.append(_t("reconnect_window") % [pname, secs])
	return lines


func _update_waiting_label() -> void:
	if not transition_screen.visible:
		return
	var lines := _build_waiting_lines()
	transition_label.text = "\n\n".join(lines) if not lines.is_empty() else _t("processing_turn")


## #54: compact one-line status for the non-blocking MP wait — written to turn_label instead of
## the full-screen transition overlay, since the board stays visible/interactive during this wait.
func _update_mp_waiting_label() -> void:
	if not _mp_waiting_lock:
		return
	var lines := _build_waiting_lines()
	turn_label.text = " | ".join(lines) if not lines.is_empty() else _t("processing_turn")


func _process(delta: float) -> void:
	# Keep overlays in sync with main redraws. Rather than redraw both overlays every frame (constant
	# CPU even on a static map), only redraw while they have animated/dynamic content: blips pulse
	# (sin over time), and the patrol overlay carries a mouse-following preview while placing or
	# static routes/markers. The latch issues one final clear-redraw when content goes away, then we
	# stop redrawing so an idle turn costs (almost) nothing.
	if not server_mode and game_started:
		var blips_now: bool = not _fleet_blip_memory.is_empty()
		if blips_now or _blip_overlay_active:
			_blip_overlay.queue_redraw()
		_blip_overlay_active = blips_now

		var patrol_now: bool = _patrol_overlay_has_content()
		if patrol_now or _patrol_overlay_active:
			_patrol_overlay.queue_redraw()
		_patrol_overlay_active = patrol_now

		# FUT-35: animated contested markers need continuous redraw
		if not _contested_system_ids.is_empty():
			queue_redraw()

	# FUT-28: tick deadline countdown in slow mode (shown before and after submission)
	if _mp_slow_mode and _mp_deadline_unix > 0.0:
		_mp_deadline_tick -= delta
		if _mp_deadline_tick <= 0.0:
			_mp_deadline_tick = 60.0
			_update_slow_mode_deadline_label()

	if server_mode or _reconnect_countdowns.is_empty():
		return
	for pid in _reconnect_countdowns:
		_reconnect_countdowns[pid] -= delta
		if _reconnect_countdowns[pid] <= 0.0:
			_reconnect_countdowns[pid] = 0.0
	if transition_screen.visible:
		_update_waiting_label()
	elif _mp_waiting_lock:
		_update_mp_waiting_label()


# ── FUT-01: Save / Load ────────────────────────────────────────────────────────

## Write the current game state to user://saves/<slot_name>.json.
## ToDo #182 — der Speicherstand als DATEN, ohne Datei und ohne den server_mode-Riegel.
##
## ⚠ `save_game()` steigt in `server_mode` wortlos aus, und genau in diesem Modus laeuft der Simulator
## (`simulation_runner` setzt ihn in Zeile 134). Ein Schnappschuss von dort haette also **nichts
## geschrieben und nichts gemeldet** — die Sorte Fehler, die man erst drei Messungen spaeter bemerkt.
## Der Riegel ist trotzdem richtig: er verhindert, dass der MP-Server versehentlich einen SP-Spielstand
## anlegt, wo `_save_mp_game()` zustaendig ist. Er gehoert nur an den SLOT-Aufruf, nicht an das Bauen
## der Daten.
func build_save_envelope(slot_name: String) -> Dictionary:
	var state = GameStateSerializer.serialize(self)
	var envelope = {
		"save_version": ShipTypes.SAVE_VERSION,
		"game_version": ShipTypes.GAME_VERSION,
		"timestamp": int(Time.get_unix_time_from_system()),
		"slot_name": slot_name,
		"game_settings": {
			"galaxy_size":    game_galaxy_size,
			"defender_bonus": game_defender_bonus,
			"fow":            game_fow_enabled,
			"victory":        game_victory_condition,
			# RS-18: the remaining FUT-45 module toggles. They MUST travel in the envelope, because
			# _start_game_from_state ends with _finalize_ruleset(), which rebuilds game_ruleset from these
			# bools — without them a CLASSIC save resumed with whatever the setup screen happened to hold.
			"rebellion":      game_rebels_enabled,
			"marauders":      game_marauders_enabled,
			"contested":      game_contested_enabled,
			"diplomacy":      game_diplomacy_enabled,
			"allied_victory": game_allied_victory,
			"stations":       game_stations_enabled,
			"shields":        game_shields_enabled,
			"raid_mode":      game_raid_enabled,
			"patrols":        game_patrols_enabled,
			"intercept":      game_intercept_enabled,
			"carriers":       game_carriers_enabled,
		},
		"state": state,
		"alliances": alliances,
		"alliance_negotiations": alliance_negotiations,
		"bloc_motions": bloc_motions,                  # FUT-49 Stufe 3′f/3′g
		"alliance_next_motion_seq": _next_motion_seq,
		"alliance_next_neg_seq": _next_neg_seq,
		"alliance_next_seq": _next_alliance_seq,
		"chat_messages": _chat_messages.duplicate(true),  # FUT-37: persist the chat log across save/load
		"relations": _relations_to_array(),  # FUT-47: persist the relationship ledger
	}
	return envelope


## ToDo #182 — einen Schnappschuss an einen FREIEN Pfad schreiben. Nutzt denselben Umschlag wie der
## normale Speicherstand, damit `load_game()` ihn ohne Sonderweg wieder einliest.
func write_save_envelope(path: String, slot_name: String) -> bool:
	var dir := path.get_base_dir()
	if not dir.is_empty():
		DirAccess.make_dir_recursive_absolute(dir)
	var fh := FileAccess.open(path, FileAccess.WRITE)
	if fh == null:
		push_error("write_save_envelope: cannot open %s" % path)
		return false
	fh.store_string(JSON.stringify(build_save_envelope(slot_name), "\t"))
	fh.close()
	return true


func save_game(slot_name: String) -> void:
	if server_mode:
		return
	var envelope := build_save_envelope(slot_name)
	DirAccess.make_dir_recursive_absolute("user://saves")
	var path = "user://saves/%s.json" % slot_name
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("save_game: could not open %s for writing" % path)
		return
	f.store_string(JSON.stringify(envelope, "\t"))
	_sync_web_fs()


## Flush Emscripten's virtual FS to IndexedDB so saves survive a page reload.
## No-op on all non-Web platforms.
## Godot 4 web exports sync automatically; the manual call is a best-effort
## fallback and silently ignored if FS is not exported by the build.
func _sync_web_fs() -> void:
	if OS.get_name() == "Web":
		JavaScriptBridge.eval("(function(){ var d=Object.getOwnPropertyDescriptor(Module,'FS'); if(d&&d.get) return; var fs=Module['FS']; if(fs&&fs.syncfs) fs.syncfs(false,function(err){if(err)console.error('FS sync failed:',err);}); })();")


## Load and restore a game from user://saves/<slot_name>.json.
## Returns true on success.
## ToDo #182 — einen Spielstand von einem FREIEN Pfad laden. Spiegelbild zu `write_save_envelope()`:
## dasselbe Format, dieselbe Migration, nur ohne die Slot-Konvention. Das Snapshot-Werkzeug braucht das,
## und ein zweiter Lade-Pfad waere die Kopie, die frueher oder spaeter von der Migration abweicht.
func load_game_from(path: String) -> bool:
	return _load_envelope_at(path)


func load_game(slot_name: String) -> bool:
	return _load_envelope_at("user://saves/%s.json" % slot_name)


func _load_envelope_at(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var envelope = JSON.parse_string(f.get_as_text())
	if envelope == null:
		push_error("load_game: failed to parse %s" % path)
		return false
	var sv: int = int(envelope.get("save_version", 0))
	if sv > ShipTypes.SAVE_VERSION:
		push_error("load_game: save_version %d is newer than game (%d)" % [sv, ShipTypes.SAVE_VERSION])
		return false
	var migrated = SaveMigrator.migrate(envelope)
	if migrated.is_empty():
		push_error("load_game: migration failed for %s" % path)
		return false
	var gs = migrated.get("game_settings", {})
	game_galaxy_size       = gs.get("galaxy_size", "medium")
	game_defender_bonus    = gs.get("defender_bonus", Combat.DEFENDER_BONUS)
	game_fow_enabled       = gs.get("fow", true)
	game_victory_condition = gs.get("victory", "conquest")
	# RS-18 / FUT-45: restore the module toggles the game was actually played with — _start_game_from_state
	# ends with _finalize_ruleset(), which rebuilds game_ruleset from these bools, so without them a save
	# resumed with whatever the setup screen happened to hold. Three sources, most authoritative first:
	#   1. game_settings — written since this fix,
	#   2. state.ruleset — present in every save written since FUT-45 P0 (serialized for the MP clients),
	#   3. the engine default — for saves predating both. NOTE: that default is NOT "all on": contested
	#      and allied victory ship OFF, so the blanket missing→true of Ruleset.from_dict (RS-06) would
	#      silently switch on two rules the game was never played with.
	var rs_saved: Dictionary = migrated.get("state", {}).get("ruleset", {})
	var mod := func(key: String, fallback: bool) -> bool:
		return bool(gs.get(key, rs_saved.get(key, fallback)))
	game_rebels_enabled    = mod.call("rebellion", true)
	game_marauders_enabled = mod.call("marauders", true)
	game_contested_enabled = mod.call("contested", false)
	game_diplomacy_enabled = mod.call("diplomacy", true)
	game_allied_victory    = mod.call("allied_victory", false)
	game_stations_enabled  = mod.call("stations", true)
	game_shields_enabled   = mod.call("shields", true)
	game_raid_enabled      = mod.call("raid_mode", true)
	game_patrols_enabled   = mod.call("patrols", true)
	game_intercept_enabled = mod.call("intercept", true)
	game_carriers_enabled  = mod.call("carriers", true)
	_start_game_from_state(migrated["state"])
	# JSON numbers come back as floats (same hazard as the chat_messages re-cast below) — normalise.
	alliances = _normalize_alliances(migrated.get("alliances", []))
	alliance_negotiations = _normalize_negotiations(migrated.get("alliance_negotiations", []))
	# Stufe 3′f/3′g: same JSON float/int hazard as the two normalisers above — `approved_by` is checked
	# with `in`, which silently fails against floats (see reference: 1 vs 1.0 are different dictionary keys).
	bloc_motions = []
	for _m in migrated.get("bloc_motions", []):
		var mm: Dictionary = (_m as Dictionary).duplicate()
		mm["target"] = int(mm.get("target", -1))
		mm["value"] = int(mm.get("value", 0))
		mm["proposer"] = int(mm.get("proposer", -1))
		mm["expires_turn"] = int(mm.get("expires_turn", 0))
		var ab: Array = []
		for _v in mm.get("approved_by", []):
			ab.append(int(_v))
		mm["approved_by"] = ab
		bloc_motions.append(mm)
	_next_motion_seq = int(migrated.get("alliance_next_motion_seq", 0))
	_next_neg_seq = int(migrated.get("alliance_next_neg_seq", 0))
	_next_alliance_seq = int(migrated.get("alliance_next_seq", 0))

	# FUT-37: restore the chat log (JSON numbers come back as floats → re-cast the id/turn fields).
	_chat_messages.clear()
	for m in migrated.get("chat_messages", []):
		var e: Dictionary = (m as Dictionary).duplicate(true)
		e["sender_id"] = int(e.get("sender_id", -1))
		e["recipient_id"] = int(e.get("recipient_id", -1))
		e["turn"] = int(e.get("turn", 0))
		if e.has("ts"):
			e["ts"] = int(e["ts"])
		_chat_messages.append(e)
	_chat_has_unread = _chat_messages.any(func(mm): return not mm.get("read", true))
	_relations_from_array(migrated.get("relations", []))  # FUT-47: restore the ledger
	_update_chat_button()
	_refresh_chat_display()
	return true


## Restore a complete single-player game from a serialized state dictionary.
## Mirrors _init_universe_from_state() but restores current_player from state
## and calls _show_player_transition() instead of exposing the map directly.
func _start_game_from_state(state: Dictionary) -> void:
	# Clear previous game
	for system in systems:
		system.queue_free()
	systems.clear()
	fleets_in_transit.clear()
	players.clear()
	system_memory.clear()
	_stats_history.clear()  # FUT-48: a new game must not inherit the old curve
	_stats_combat.clear()
	_stats_combat_foes.clear()
	_stats_territory.clear()
	_stats_combat_done.clear()
	pending_combat_reports.clear()
	_report_pre_snapshots.clear()
	_report_suspense_active = false
	_hotseat_orders.clear()  # FUT-46 hotseat order queue
	_hotseat_snapshot.clear()
	_hotseat_snapshot_turn = -1
	_pending_intercept_markers.clear()
	destroyed_stations.clear()
	shield_lines.clear()
	shield_activations.clear()
	shield_select_source = null
	shield_line_memory.clear()
	for station in stations:
		if station.has("node") and station["node"]:
			station["node"].queue_free()
	stations.clear()
	station_placement_mode = false
	next_station_id = 0
	selected_station_idx = -1
	send_source_station_idx = -1
	send_target_station_idx = -1
	_station_shield_source_idx = -1
	alliances.clear()
	alliance_negotiations.clear()
	bloc_motions.clear()
	gift_fleet_mode = false
	_llm_prefetch.clear()  # FUT-46: drop stale AI decisions on (re)init; the round is re-prefetched fresh
	                       # by the following player transition (SP load restores it on start-of-round state)

	# FUT-45 MP: adopt the server's active-module ruleset so this client's UI gates (chat/diplomacy buttons,
	# build-station, raid checkbox, patrol/intercept/carrier actions) match the host's game options. Missing
	# key (old server) → from_dict defaults everything on = FULL.
	game_ruleset = Ruleset.from_dict(state.get("ruleset", {}))
	_apply_ruleset_ui()

	# Rebuild players
	for pd in state["players"]:
		players.append(Player.from_dict(pd))
	player_count = players.size()

	# Rebuild StarSystem nodes sorted by system_id
	var system_dicts: Array = state["systems"].duplicate()
	system_dicts.sort_custom(func(a, b): return a["system_id"] < b["system_id"])
	for sd in system_dicts:
		var node = star_system_scene.instantiate() as StarSystem
		node.system_id = sd["system_id"]
		node.system_name = sd["system_name"]
		node.production_rate = sd["production_rate"]
		systems_container.add_child(node)
		node.global_position = Vector2(sd["position_x"], sd["position_y"])
		node.apply_dict(sd)
		node.system_clicked.connect(_on_system_clicked)
		node.system_double_clicked.connect(_on_system_double_clicked)
		node.system_right_clicked.connect(_on_system_right_clicked)
		node.system_hover_started.connect(_on_system_hover_started)
		node.system_hover_ended.connect(_on_system_hover_ended)
		systems.append(node)

	current_player = int(state["current_player"])
	_round_order = _compute_round_order()  # FUT-45: resume the humans-first order at the saved player
	_round_pos = max(0, _round_order.find(current_player))
	current_turn = int(state["turn"])
	next_station_id = int(state.get("next_station_id", 0))
	_next_marauder_turn = int(state.get("next_marauder_turn",
		state.get("next_raid_turn", ShipTypes.MARAUDER_FIRST_ATTACK_TURN)))
	_marauder_held_systems = state.get("marauder_held_systems", state.get("raider_held_systems", {}))
	_contested_system_ids.clear()
	for v in state.get("contested_system_ids", []):
		_contested_system_ids.append(int(v))
	_next_contested_rotation_turn = int(state.get("next_contested_rotation_turn", 0))
	_contested_pending_remove = int(state.get("contested_pending_remove", -1))
	_contested_pending_add = int(state.get("contested_pending_add", -1))
	_contested_double_prod = state.get("contested_double_prod", {})
	_contested_pvp_happened = state.get("contested_pvp_happened", {})
	game_started = true
	game_ended = false

	if _touch_mode:
		_zoom_to_fit()

	# FUT-48: put the statistics series back BEFORE _apply_network_state — it ends with
	# _record_stats_history(), which must append this turn onto the restored curve rather than
	# start a new one.
	_restore_stats_from_state(state)

	# Restore fleets, shields, stations, system memory, standing orders
	_apply_network_state(state)

	# Show game UI
	setup_screen.visible = false
	if _save_load_panel:
		_save_load_panel.visible = false
	$HUD/TopBar.visible = true
	$HUD/BottomBar.visible = true
	end_turn_button.disabled = false
	end_turn_button.text = _t("end_turn")
	transition_screen.visible = false

	_finalize_ruleset()  # FUT-45 P0: rebuild the canonical module config after restoring a saved game

	# Resume at the saved player's turn
	_show_player_transition()


## Return a short info string for a save slot, or "" if the slot is empty.
func _get_slot_info(slot_name: String) -> String:
	var path = "user://saves/%s.json" % slot_name
	if not FileAccess.file_exists(path):
		return ""
	var f = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var envelope = JSON.parse_string(f.get_as_text())
	if envelope == null:
		return ""
	var turn = int(envelope.get("state", {}).get("turn", 0))
	var ts = int(envelope.get("timestamp", 0))
	var dt = Time.get_datetime_dict_from_unix_time(ts)
	return "%s  %04d-%02d-%02d %02d:%02d" % [
		_t("slot_turn") % turn, dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"]]


## Build the save/load overlay panel and slot buttons (called once from _ready).
func _create_save_load_ui() -> void:
	_save_load_panel = Panel.new()
	_save_load_panel.visible = false
	_save_load_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Full-screen dark scrim so the setup screen / game behind the modal is heavily dimmed and does
	# not bleed through around the box (the default theme panel is near-transparent).
	var scrim_style := StyleBoxFlat.new()
	scrim_style.bg_color = Color(0, 0, 0, 0.85)
	_save_load_panel.add_theme_stylebox_override("panel", scrim_style)
	$HUD.add_child(_save_load_panel)

	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_save_load_panel.add_child(center)

	var inner = Panel.new()
	inner.custom_minimum_size = Vector2(460, 0)
	# Solid background so the game/menu behind the modal is not visible through the box (the default
	# theme panel is too transparent). Matches the scene's StyleBoxFlat_dialog colour, but fully opaque.
	var inner_style := StyleBoxFlat.new()
	inner_style.bg_color = Color(0.12, 0.12, 0.15, 1.0)
	inner_style.set_corner_radius_all(8)
	inner_style.set_border_width_all(1)
	inner_style.border_color = Color(0.3, 0.3, 0.35, 1.0)
	inner.add_theme_stylebox_override("panel", inner_style)
	center.add_child(inner)

	var margin = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	inner.add_child(margin)

	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	_save_load_title = Label.new()
	_save_load_title.text = _t("save_game_title")
	_save_load_title.add_theme_font_size_override("font_size", 28)
	_save_load_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_save_load_title)

	_save_slot_buttons.clear()
	for i in range(SAVE_SLOTS.size()):
		var btn = Button.new()
		btn.text = _t(SAVE_SLOT_NAMES[i]) if i == 0 else SAVE_SLOT_NAMES[i]
		btn.add_theme_font_size_override("font_size", 20)
		btn.pressed.connect(_on_save_slot_pressed.bind(i))
		box.add_child(btn)
		_save_slot_buttons.append(btn)

	_save_load_cancel_btn = Button.new()
	_save_load_cancel_btn.text = _t("cancel")
	_save_load_cancel_btn.add_theme_font_size_override("font_size", 20)
	_save_load_cancel_btn.pressed.connect(_on_save_load_cancel)
	box.add_child(_save_load_cancel_btn)


## Show the save/load panel in the given mode ("save" or "load").
func _show_save_load_panel(mode: String) -> void:
	# UI-40: it is built in _ready() and therefore sits BELOW anything added to the HUD later — the
	# statistics screen is created lazily on first open and so always landed on top of it, hiding the
	# save dialog behind an unrelated screen. Ordering by construction time cannot hold for a lazily
	# built overlay, so the modal claims the top spot at the moment it is shown. (The exit dialog is
	# unaffected: it lives on TransitionLayer, a whole CanvasLayer above the HUD.)
	if _save_load_panel:
		_save_load_panel.move_to_front()
	_save_load_mode = mode
	_save_load_title.text = _t("save_game_title") if mode == "save" else _t("load_game_title")
	for i in range(SAVE_SLOTS.size()):
		var info = _get_slot_info(SAVE_SLOTS[i])
		var slot_name: String = _t(SAVE_SLOT_NAMES[i]) if i == 0 else SAVE_SLOT_NAMES[i]
		if info.is_empty():
			_save_slot_buttons[i].text = slot_name + "   " + _t("slot_empty")
			_save_slot_buttons[i].disabled = (mode == "load")
		else:
			_save_slot_buttons[i].text = slot_name + "   " + info
			_save_slot_buttons[i].disabled = false
		# Auto-Save slot (index 0) cannot be written manually
		if mode == "save" and i == 0:
			_save_slot_buttons[i].disabled = true
	_save_load_panel.visible = true


func _on_save_slot_pressed(idx: int) -> void:
	var slot_name = SAVE_SLOTS[idx]
	_save_load_panel.visible = false
	if _save_load_mode == "save":
		save_game(slot_name)
		if _quit_pending:
			_quit_pending = false
			# UI-39: carry out the transition the exit dialog deferred until after the save.
			if _exit_pending_action == "quit":
				_stop_network_backend()
				_quit_app()
			else:
				_abort_game_to_setup()
			_exit_pending_action = ""
	else:
		if not load_game(slot_name):
			push_error("load_game: failed to load slot %s" % slot_name)


func _on_save_load_cancel() -> void:
	_save_load_panel.visible = false
	_quit_pending = false
	_exit_pending_action = ""


## Open the save panel (in-game Save button).
func _on_save_game_pressed() -> void:
	_show_save_load_panel("save")


## Open the load panel from the setup screen.
func _on_load_game_from_setup_pressed() -> void:
	_show_save_load_panel("load")


# ── Quit confirmation ─────────────────────────────────────────────────────────

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_on_quit_requested()
	elif what == NOTIFICATION_WM_SIZE_CHANGED:
		# Invalidate FoW texture so _draw() skips reprojection with stale size.
		# It will be regenerated at the start of the next turn.
		visibility_texture = null
		queue_redraw()


## Quit the app, cancelling any in-flight LLM inference first so the process does not hang joining the
## threaded HTTPRequest workers (which block on the slow llama socket) — the cause of the long exit +
## leaked-resource warnings when closing mid-simulation.
func _quit_app() -> void:
	# UI-42: let every parked wait finish BEFORE the tree comes down. `_quitting` makes each waiter
	# return at its next resume, and emitting `process_frame` once provides that resume — otherwise
	# they stay suspended for ever and hold on to whatever their stack references (Controls, and with
	# them CanvasItem RIDs, shaped text and font atlas pages).
	_quitting = true
	_cancel_all_llm_inference()
	if is_inside_tree():
		get_tree().process_frame.emit()
	get_tree().quit()


## Intercept window close (desktop only — the browser never sends WM_CLOSE_REQUEST).
## Outside a running game there is nothing to lose, so this quits straight away; inside one it
## opens the shared exit dialog (UI-39) in its quit-only variant — closing the window must always
## end up quitting the app, with or without saving first, never just back at the main menu.
func _on_quit_requested() -> void:
	if server_mode:
		_quit_app()
		return
	if not game_started or game_ended:
		_stop_network_backend()
		_quit_app()
		return
	_show_exit_dialog(true)


## HUD "X" / transition "X" / ESC on the bare map — leave the running game (UI-39).
func _on_abort_game_pressed() -> void:
	if not game_started or game_ended:
		_abort_game_to_setup()
		return
	_show_exit_dialog()


## UI-39: the single exit dialog, shown in one of two contexts that never mix:
## for_quit=false — HUD "X" / transition "X" / ESC: LEAVING the running game. Only menu-bound rows
##   (Save & main menu / Main menu) are offered, on every platform — identical to web, where the app
##   can't close its own tab anyway, so the main menu was always the only sensible destination there.
## for_quit=true — OS window close (_on_quit_requested; the browser never sends this, so this branch
##   is desktop-only by construction): QUITTING the whole app. Only quit-bound rows (Save & quit /
##   Quit) are offered — closing the window must never silently leave you back at the main menu with
##   the app still running.
## Saving itself still needs a local (SP/hotseat) game — the server owns MP state.
func _show_exit_dialog(for_quit: bool = false) -> void:
	if _exit_panel == null or _exit_panel.visible:
		return
	var can_save: bool = _network_backend == null and game_started and not game_ended
	_exit_save_menu_btn.visible = can_save and not for_quit
	_exit_menu_btn.visible = not for_quit
	_exit_save_quit_btn.visible = can_save and for_quit
	_exit_quit_btn.visible = for_quit
	# In MP leaving also disconnects, so the label says so instead of implying a local abort.
	_exit_menu_btn.text = _t("exit_leave_menu") if _network_backend != null else _t("exit_menu")
	# In MP there is no local save to decline — the server persists automatically — so "(no save)"
	# on the sole quit option would be misleading; only SP/hotseat contrasts it against "Save & quit".
	# Also: in MP the game itself doesn't end here (it keeps running for the other players) — only
	# this client quits — so the label names the app closing, not "Spiel verlassen" (already used
	# for the menu-leave button) and not "end the game" (which it doesn't, for anyone but you).
	_exit_quit_btn.text = _t("exit_leave_quit") if _network_backend != null else _t("exit_quit")
	_exit_panel.visible = true


## Tear down an active MP connection (shared by every exit path so quitting never leaves the
## socket dangling — including the lobby, where no game has started yet).
func _stop_network_backend() -> void:
	if _network_backend != null:
		_network_backend.stop()
		_network_backend = null


func _abort_game_to_setup() -> void:
	_reset_llm_state()  # cancel + free LLM controllers so their request threads don't linger/leak
	_stop_network_backend()
	_mp_slow_mode = false
	_mp_orders_submitted = false
	_mp_deadline_unix = 0.0
	_mp_waiting_lock = false
	chat_panel.visible = false
	_chat_messages.clear()
	_relations.clear()  # FUT-47
	_chat_selected_recipient = -2
	game_started = false
	game_ended = false
	game_over_screen.visible = false  # UI-39d: every caller returns to the menu, so hide it here
	# Clear star map nodes so the old galaxy doesn't show behind the setup screen
	for child in systems_container.get_children():
		child.queue_free()
	systems.clear()
	players.clear()
	visibility_texture = null
	queue_redraw()
	_patrol_overlay.queue_redraw()
	_blip_overlay.queue_redraw()
	_show_setup_screen()


## UI-39: the four exit transitions. The "save &" variants defer the transition until the save
## panel reports back (see _on_save_slot_pressed).
func _on_exit_save_menu_pressed() -> void:
	_begin_save_then_exit("menu")


func _on_exit_save_quit_pressed() -> void:
	_begin_save_then_exit("quit")


func _on_exit_menu_pressed() -> void:
	_exit_panel.visible = false
	_abort_game_to_setup()


func _on_exit_quit_pressed() -> void:
	_exit_panel.visible = false
	_stop_network_backend()
	_quit_app()


func _on_exit_cancel_pressed() -> void:
	_exit_panel.visible = false


func _begin_save_then_exit(action: String) -> void:
	_exit_panel.visible = false
	_quit_pending = true
	_exit_pending_action = action
	_show_save_load_panel("save")


## ToDo #134 — the one thing a human has to be told when the bloc becomes total, and the one decision
## that is still theirs.
##
## ⚠ The question is "do you stay in?", NOT "shall this alliance be dissolved?". Nobody can dissolve it
## alone: leaving takes you out of the shared win and hands the rest a clear run at it. A dialog phrased
## as dissolution would promise a veto that does not exist — which is exactly the reading I had to correct
## in the rules themselves (#132/#133).
func _show_total_bloc_dialog() -> void:
	if _bloc_total_panel == null or _bloc_total_panel.visible:
		return
	_bloc_total_body_lbl.text = _t("bloc_total_body") % [
		ShipTypes.SHARED_WIN_MIN_HOLD_TURNS, ShipTypes.SCORE_SHARED_WIN, ShipTypes.SCORE_SOLO_WIN]
	_bloc_total_panel.visible = true


func _on_bloc_total_stay_pressed() -> void:
	_bloc_total_panel.visible = false   # doing nothing IS staying in (#117: the pact stands unless you act)


func _on_bloc_total_leave_pressed() -> void:
	_bloc_total_panel.visible = false
	# Leaving is bloc-wide (Stufe 3'd), so any of my pacts identifies the move.
	for al in alliances:
		if str(al.get("status", "")) != "active":
			continue
		if int(al.get("player_a", -1)) == current_player or int(al.get("player_b", -1)) == current_player:
			_hotseat_alliance_terminate(str(al["id"]), "human_total_bloc")
			return


func _create_total_bloc_ui() -> void:
	_bloc_total_panel = Panel.new()
	_bloc_total_panel.visible = false
	_bloc_total_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	$TransitionLayer.add_child(_bloc_total_panel)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bloc_total_panel.add_child(center)
	var inner := Panel.new()
	inner.custom_minimum_size = Vector2(520, 0)
	center.add_child(inner)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	inner.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)
	var title := Label.new()
	title.text = _t("bloc_total_title")
	title.add_theme_font_size_override("font_size", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_bloc_total_body_lbl = Label.new()
	_bloc_total_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bloc_total_body_lbl.custom_minimum_size = Vector2(460, 0)
	box.add_child(_bloc_total_body_lbl)
	# Staying is the presumption, so it leads and gets the active colour (UI colour scheme).
	_add_exit_button(box, "bloc_total_stay", _on_bloc_total_stay_pressed).add_theme_color_override(
		"font_color", Color(0.4, 0.9, 1.0))
	_add_exit_button(box, "bloc_total_leave", _on_bloc_total_leave_pressed)


## Build the quit-confirmation overlay panel (called once from _ready).
func _create_quit_confirm_ui() -> void:
	_exit_panel = Panel.new()
	_exit_panel.visible = false
	_exit_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Add to TransitionLayer (layer 10) so it renders above the hotseat
	# transition screen (also in TransitionLayer) and above HUD (layer 1).
	$TransitionLayer.add_child(_exit_panel)

	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_exit_panel.add_child(center)

	var inner = Panel.new()
	inner.custom_minimum_size = Vector2(420, 0)
	center.add_child(inner)

	var margin = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	inner.add_child(margin)

	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)

	_exit_title_lbl = Label.new()
	_exit_title_lbl.text = _t("exit_title")
	_exit_title_lbl.add_theme_font_size_override("font_size", 28)
	_exit_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_exit_title_lbl)

	# UI-39: one row per transition. Which rows are visible is decided per call in
	# _show_exit_dialog() (saving needs SP/hotseat, quitting is impossible on web).
	_exit_save_menu_btn = _add_exit_button(box, "exit_save_menu", _on_exit_save_menu_pressed)
	_exit_menu_btn = _add_exit_button(box, "exit_menu", _on_exit_menu_pressed)
	_exit_save_quit_btn = _add_exit_button(box, "exit_save_quit", _on_exit_save_quit_pressed)
	_exit_quit_btn = _add_exit_button(box, "exit_quit", _on_exit_quit_pressed)
	_exit_cancel_btn = _add_exit_button(box, "cancel", _on_exit_cancel_pressed)


## Build one row of the exit dialog (UI-39).
func _add_exit_button(box: VBoxContainer, key: String, handler: Callable) -> Button:
	var btn := Button.new()
	btn.text = _t(key)
	btn.add_theme_font_size_override("font_size", 22)
	btn.pressed.connect(handler)
	box.add_child(btn)
	return btn


# ── Chat (FUT-27 Phase 1 — Hotseat 1:1) ────────────────────────────────────

func _toggle_chat_panel() -> void:
	if not game_ruleset.diplomacy:
		return  # FUT-45 P3: diplomacy/chat module off
	chat_panel.visible = not chat_panel.visible
	if _diplomacy_panel_open:
		_reposition_diplomacy_panel()
	if chat_panel.visible:
		_chat_has_unread = false
		_update_chat_button()
		_populate_chat_recipients()
		# Auto-select the first sender who has unread messages
		var unread_sender := _first_unread_sender()
		if unread_sender >= 0 and unread_sender != _chat_selected_recipient:
			_chat_selected_recipient = unread_sender
		_refresh_chat_display()
		var _chat_ir := get_node_or_null("HUD/ChatPanel/VBox/InputRow")
		if _chat_ir and (_chat_ir.visible or not _touch_mode):
			chat_input.grab_focus()
		# Touch mode: show input row and trigger VK; check after delay if VK appeared.
		if _touch_mode and not _has_hw_keyboard and _chat_ir:
			_chat_ir.visible = true
			chat_input.grab_focus()
			_check_vk_appeared.call_deferred()


## Check if the native virtual keyboard appeared after a short delay (CH-33).
## If it did, the input row stays visible. If it didn't (VK height = 0),
## hide it again — a custom keyboard fallback can be added in a future phase.
func _check_vk_appeared() -> void:
	await _sleep(0.35)
	var ir := get_node_or_null("HUD/ChatPanel/VBox/InputRow")
	if ir == null or _has_hw_keyboard:
		return
	if DisplayServer.virtual_keyboard_get_height() > 0:
		# Native VK is working — keep the row visible.
		pass
	else:
		# Native VK did not appear — hide input row until custom KB is implemented.
		ir.visible = false


func _first_unread_sender() -> int:
	var local_id: int = _network_backend.get_local_player_id() if _network_backend != null else current_player
	for msg in _chat_messages:
		if msg["recipient_id"] == local_id and not msg.get("read", true):
			return msg["sender_id"]
	return -1


func _update_chat_button() -> void:
	chat_button.modulate = BTN_ACTIVE if _chat_has_unread else BTN_AVAILABLE


func _populate_chat_recipients() -> void:
	for child in chat_recipient_buttons.get_children():
		child.queue_free()
	var first_id: int = -99
	var local_pid: int = _network_backend.get_local_player_id() if _network_backend != null else current_player
	# Global/group chat (rid -2, broadcast): always in MP; in SP whenever there is more than one opponent to
	# address as a group (with a single opponent the "global" button would just duplicate that recipient).
	var _other_count: int = 0
	for i in range(players.size()):
		if i != local_pid:
			_other_count += 1
	if _network_backend != null or _other_count > 1:
		var btn := _make_recipient_btn(_t("chat_global"), -2)
		chat_recipient_buttons.add_child(btn)
		first_id = -2
	# Stufe 3′e: the bloc room, only while there is a bloc. It appears the moment a pact forms and is gone
	# again the moment the player leaves — a room without members would be a place to talk to nobody.
	var _bloc: Array = AllianceRules.intact_bloc_members(local_pid, alliances)
	if _bloc.size() > 1:
		var bloc_btn := _make_recipient_btn(_t("chat_bloc") % (_bloc.size() - 1),
			ShipTypes.CHAT_RECIPIENT_BLOC)
		chat_recipient_buttons.add_child(bloc_btn)
		if first_id == -99:
			first_id = ShipTypes.CHAT_RECIPIENT_BLOC
	# AI players ARE valid recipients (the LLM AI reads & answers chat, FUT-37; a heuristic AI simply
	# won't reply). This makes the chat panel usable in single-player, not just in multi-human/MP games.
	for i in range(players.size()):
		if i == local_pid:
			continue
		var label := players[i].player_name
		var _chat_elim: bool = players[i].is_eliminated
		if _network_backend == null:
			_chat_elim = _chat_elim or _is_player_eliminated(i)
		if _chat_elim:
			label += " [%s]" % _t("chat_eliminated")
		var btn := _make_recipient_btn(label, i)
		chat_recipient_buttons.add_child(btn)
		if first_id == -99:
			first_id = i
	# Keep previous selection if still valid, otherwise fall back to first
	var valid := false
	for btn in chat_recipient_buttons.get_children():
		if btn.get_meta("rid") == _chat_selected_recipient:
			valid = true
			break
	if not valid and first_id != -99:
		_chat_selected_recipient = first_id
	_update_recipient_highlights()


func _make_recipient_btn(label: String, recipient_id: int) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.set_meta("rid", recipient_id)
	btn.add_theme_font_size_override("font_size", 18)
	btn.pressed.connect(func():
		_chat_selected_recipient = recipient_id
		_update_recipient_highlights()
		_refresh_chat_display()
	)
	return btn


func _refresh_chat_display() -> void:
	for child in chat_message_list.get_children():
		child.queue_free()
	if chat_recipient_buttons.get_child_count() == 0:
		var info := Label.new()
		info.text = _t("chat_no_recipients")
		info.add_theme_font_size_override("font_size", 16)
		chat_message_list.add_child(info)
		return
	var recipient_id: int = _chat_selected_recipient
	var local_id: int = _network_backend.get_local_player_id() if _network_backend != null else current_player
	# Anonymous checkbox only for MP global chat
	chat_anon_row.visible = _network_backend != null and recipient_id == -2
	if not chat_anon_row.visible:
		chat_anon_check.button_pressed = false
		chat_anon_check.modulate = BTN_AVAILABLE
	for msg in _chat_messages:
		var is_from_me: bool
		var is_to_me: bool
		if recipient_id == -2:
			# Global chat (GLOBAL_ID=-2): show all global messages (data uses recipient_id=-1)
			if msg.get("recipient_id", -99) != -1:
				continue
			is_from_me = msg["sender_id"] == local_id
			is_to_me = not is_from_me
		elif recipient_id == ShipTypes.CHAT_RECIPIENT_BLOC:
			# Stufe 3′e: the bloc room. Membership is read off the message's own recipients snapshot, so
			# a later arrival sees no history and someone who has left receives nothing new — without
			# any separate bookkeeping about who was in the room when.
			if int(msg.get("recipient_id", -99)) != ShipTypes.CHAT_RECIPIENT_BLOC:
				continue
			if not local_id in msg.get("recipients", []):
				continue
			is_from_me = msg["sender_id"] == local_id
			is_to_me = not is_from_me
			if is_to_me and msg.get("sealed", false):
				continue
		else:
			# 1:1 Hotseat chat
			is_to_me = msg["recipient_id"] == local_id and msg["sender_id"] == recipient_id
			is_from_me = msg["sender_id"] == local_id and msg["recipient_id"] == recipient_id
			if not (is_to_me or is_from_me):
				continue
			if is_to_me and msg["sealed"]:
				continue  # Received messages hidden until unsealed at turn start
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_FILL
		var name_str: String
		if msg.get("anonymous", false):
			name_str = _t("chat_anonymous")
		elif is_from_me:
			name_str = _t("chat_you")
		else:
			name_str = msg["sender_name"]
		lbl.text = "%s: %s" % [name_str, _chat_ids_to_names(str(msg["text"]))]  # FUT-37: SN/pN → star/player names
		lbl.add_theme_font_size_override("font_size", 17)
		if is_to_me and not msg.get("read", true):
			lbl.add_theme_color_override("font_color", BTN_ACTIVE)  # Cyan = unread
			msg["read"] = true
		chat_message_list.add_child(lbl)
	await get_tree().process_frame
	chat_message_scroll.scroll_vertical = chat_message_scroll.get_v_scroll_bar().max_value
	_update_recipient_highlights()


func _update_recipient_highlights() -> void:
	var local_id: int = _network_backend.get_local_player_id() if _network_backend != null else current_player
	for btn in chat_recipient_buttons.get_children():
		var item_id: int = btn.get_meta("rid", -99)
		var is_selected: bool = (item_id == _chat_selected_recipient)
		var has_unread: bool = false
		for msg in _chat_messages:
			if not msg.get("read", true):
				if item_id == -2 and msg.get("recipient_id", -99) == -1:
					has_unread = true
					break
				elif item_id >= 0 and msg.get("sender_id", -99) == item_id \
						and msg.get("recipient_id", -99) == local_id:
					has_unread = true
					break
		if is_selected:
			btn.modulate = BTN_ACTIVE        # cyan — currently open
		elif has_unread:
			btn.modulate = Color(1.0, 0.65, 0.0)  # orange — unread, not open
		else:
			btn.modulate = BTN_AVAILABLE     # white — no new messages


func _on_chat_anon_toggled(pressed: bool) -> void:
	_set_button_highlighted(chat_anon_check, pressed)


func _on_chat_input_changed(new_text: String) -> void:
	chat_char_count_label.text = "%d/%d" % [new_text.length(), CHAT_MAX_LENGTH]


func _send_chat_message() -> void:
	var text: String = chat_input.text.strip_edges()
	if text.is_empty() or chat_recipient_buttons.get_child_count() == 0:
		return
	var recipient_id: int = _chat_selected_recipient
	# FUT-37: the human types NAMES; store/transmit canonical ids so AI players (and the dedup) get pN/SN.
	text = _chat_names_to_ids(text)
	# In MP mode all chat goes through the server; translate UI GLOBAL_ID (-2) → data -1
	if _network_backend != null:
		# -2 is the UI's id for global and maps to the stored -1; the bloc id (-3) travels unchanged.
		var net_recipient: int = -1 if recipient_id == -2 else recipient_id
		var anonymous: bool = net_recipient == -1 and chat_anon_check.button_pressed
		_network_backend.send_chat(text, net_recipient, anonymous)
		chat_input.text = ""
		chat_char_count_label.text = "0/%d" % CHAT_MAX_LENGTH
		return
	# Store the UI GLOBAL id (-2) as the canonical global recipient (-1), matching the display filter and MP.
	var store_recipient: int = -1 if recipient_id == -2 else recipient_id
	var is_global: bool = store_recipient == -1
	var entry := {
		"sender_id": current_player,
		"sender_name": players[current_player].player_name,
		"recipient_id": store_recipient,
		"text": text,
		"turn": current_turn,
		"ts": int(Time.get_unix_time_from_system()),
		"anonymous": is_global and chat_anon_check.button_pressed,
		"sealed": not is_global,  # global messages are visible to everyone immediately; 1:1 stays sealed
	}
	if store_recipient == ShipTypes.CHAT_RECIPIENT_BLOC:
		# ⚠ INTACT members only, not `_bloc_members`: §7.12 says whoever leaves or is expelled is out of
		# the room AT ONCE, and a terminating pact still counts as bloc membership everywhere else
		# (AL-23a). Using the wider set would have kept a departing member in the room for the whole
		# notice period, listening to the bloc plan around it.
		entry["recipients"] = AllianceRules.intact_bloc_members(current_player, alliances)
	_chat_messages.append(entry)
	chat_input.text = ""
	chat_char_count_label.text = "0/%d" % CHAT_MAX_LENGTH
	_refresh_chat_display()


func _unseal_messages_for(player_id: int) -> void:
	var had_new := false
	for msg in _chat_messages:
		if msg["sealed"] and msg["recipient_id"] == player_id:
			msg["sealed"] = false
			msg["read"] = false  # Mark as unread until player views the conversation
			had_new = true
	# CH-24: also unseal messages for eliminated players whose turn will never come
	for i in range(players.size()):
		if i == player_id or players[i].is_ai:
			continue
		if not (players[i].is_eliminated or _is_player_eliminated(i)):
			continue
		for msg in _chat_messages:
			if msg["sealed"] and msg["recipient_id"] == i:
				msg["sealed"] = false
				msg["read"] = false
	if had_new:
		_chat_has_unread = true
		_update_chat_button()
