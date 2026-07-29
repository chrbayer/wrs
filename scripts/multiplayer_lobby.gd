extends CanvasLayer

## FUT-22 – Multiplayer Lobby UI
##
## Handles: connect to server, create/join game, waiting room, start game.
## After a successful game start the lobby hides itself and signals the parent
## so main.gd (or a scene manager) can switch to the game view.

signal game_ready(backend: NetworkGameBackend, player_id: int)
signal back_pressed()

func _t(key: String) -> String:
	return UiStrings.t(key)

enum LobbyState { CONNECT, WAITING, CONNECTING }

var _state: LobbyState = LobbyState.CONNECT
var _client: NetworkClient = null
var _player_id: int = -1
var _game_code: String = ""
var _is_host: bool = false
var _slots: Array = []   # [{slot, type, tactic, claimed, player_name?}]
## LM-87: does the SERVER reach an inference endpoint? Comes with every lobby_state; false until one
## arrives, and false on an older server that does not send the field — unknown is not "yes".
var _server_llm_available: bool = false

# Game settings (FUT-06)
var _mp_seed_input: LineEdit = null  # FUT: optional host seed for the map/game
var _mp_galaxy_size: String = "medium"
var _mp_combat_balance: String = "standard"
var _mp_fow_enabled: bool = true
var _mp_victory_condition: String = "conquest"
var _mp_rebels_enabled: bool = true
var _mp_marauders_enabled: bool = true
var _mp_contested_enabled: bool = false
var _mp_allied_victory: bool = false  # FUT-44
# FUT-45 MP: optional-module toggles (default on = FULL)
var _mp_diplomacy_enabled: bool = true
var _mp_stations_enabled: bool = true
var _mp_shields_enabled: bool = true
var _mp_raid_enabled: bool = true
var _mp_patrols_enabled: bool = true
var _mp_intercept_enabled: bool = true
var _mp_carriers_enabled: bool = true
# FUT-28: slow mode — daily wall-clock deadline
var _mp_slow_mode: bool = false
var _mp_slow_turn_hour: int = 23        # UTC hour (default 23:00 = midnight CET winter)
var _mp_slow_ai_takeover_hours: int = 48
# FUT-25: game browser
var _mp_public: bool = false
var _browse_client: NetworkClient = null  # short-lived, only for list_games
var _browse_last_request: float = 0.0    # Unix timestamp of last list_games request (1 s debounce)

# Used during the rejoin flow (join → reconnect → load fallback)
var _rejoin_code: String = ""
# Ordered list of {player_id, token} to try during reconnect
var _rejoin_token_queue: Array = []
# Game code of the most recent join attempt — for "game already started" fallback
var _pending_join_code: String = ""
# Game code of the most recent load_game request (for stale-token cleanup)
var _pending_load_code: String = ""
# True once a WebSocket connection to the server was established in the current flow
var _server_reachable: bool = false
# Guards the load_game fallback in _try_next_rejoin_token against infinite loops:
# set to true the first time we fall back to send_load_game; if all tokens still
# fail after that, fall through to a fresh join_game attempt.
var _has_tried_load_game_fallback: bool = false

# FUT-27 Phase 4: Lobby chat
var _lobby_chat_lines: Array[String] = []


# ── Node references (set in _ready) ───────────────────────────────────────────

@onready var connect_panel: VBoxContainer = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel
@onready var waiting_panel: VBoxContainer = $Background/Center/Panel/Scroll/MarginContainer/VBox/WaitingPanel
@onready var connecting_panel: VBoxContainer = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectingPanel

@onready var server_ip_input: LineEdit = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/ServerIPRow/ServerIPInput
@onready var secure_checkbox: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/ServerIPRow/SecureCheckBox
@onready var player_name_input: LineEdit = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/PlayerNameInput
@onready var password_input: LineEdit = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/PasswordInput
@onready var game_code_input: LineEdit = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/JoinRow/GameCodeInput
@onready var saved_games_section: VBoxContainer = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/SavedGamesSection
@onready var saved_games_list: VBoxContainer = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/SavedGamesSection/SavedGamesScroll/SavedGamesList
@onready var player_count_option: OptionButton = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/PlayerCountRow/PlayerCountOption
@onready var player_config_container: VBoxContainer = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/PlayerConfigContainer
@onready var create_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/CreateGameBtn

# Game Options buttons (FUT-06)
@onready var mp_galaxy_s_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/GalaxyRow/GalaxySBtn
@onready var mp_galaxy_m_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/GalaxyRow/GalaxyMBtn
@onready var mp_galaxy_l_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/GalaxyRow/GalaxyLBtn
@onready var mp_combat_a_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/CombatRow/CombatABtn
@onready var mp_combat_s_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/CombatRow/CombatSBtn
@onready var mp_combat_d_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/CombatRow/CombatDBtn
@onready var mp_fow_on_btn:   Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/WorldGrid/FowRow/FowOnBtn
@onready var mp_fow_off_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/WorldGrid/FowRow/FowOffBtn
@onready var mp_rebels_on_btn:    Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/WorldGrid/RebelsRow/RebelsOnBtn
@onready var mp_rebels_off_btn:   Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/WorldGrid/RebelsRow/RebelsOffBtn
@onready var mp_marauders_on_btn:   Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/WorldGrid/MaraudersRow/MaraudersOnBtn
@onready var mp_marauders_off_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/WorldGrid/MaraudersRow/MaraudersOffBtn
@onready var mp_contested_on_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/WorldGrid/ContestedRow/ContestedOnBtn
@onready var mp_contested_off_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/WorldGrid/ContestedRow/ContestedOffBtn
@onready var mp_allied_victory_on_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/DiploGrid/AlliedVictoryRow/AlliedVictoryOnBtn
@onready var mp_allied_victory_off_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/DiploGrid/AlliedVictoryRow/AlliedVictoryOffBtn
@onready var mp_diplomacy_on_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/DiploGrid/DiplomacyRow/DiplomacyOnBtn
@onready var mp_diplomacy_off_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/DiploGrid/DiplomacyRow/DiplomacyOffBtn
@onready var mp_stations_on_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/TacticalGrid/StationsRow/StationsOnBtn
@onready var mp_stations_off_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/TacticalGrid/StationsRow/StationsOffBtn
@onready var mp_shields_on_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/TacticalGrid/ShieldsRow/ShieldsOnBtn
@onready var mp_shields_off_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/TacticalGrid/ShieldsRow/ShieldsOffBtn
@onready var mp_raid_on_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/TacticalGrid/RaidRow/RaidOnBtn
@onready var mp_raid_off_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/TacticalGrid/RaidRow/RaidOffBtn
@onready var mp_patrols_on_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/TacticalGrid/PatrolsRow/PatrolsOnBtn
@onready var mp_patrols_off_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/TacticalGrid/PatrolsRow/PatrolsOffBtn
@onready var mp_intercept_on_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/TacticalGrid/InterceptRow/InterceptOnBtn
@onready var mp_intercept_off_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/TacticalGrid/InterceptRow/InterceptOffBtn
@onready var mp_carriers_on_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/TacticalGrid/CarriersRow/CarriersOnBtn
@onready var mp_carriers_off_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/TacticalGrid/CarriersRow/CarriersOffBtn
@onready var mp_preset_option: OptionButton = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/PresetRow/PresetOption
@onready var mp_victory_conq_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/VictoryRow/VictoryConqBtn
@onready var mp_victory_d75_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/VictoryRow/VictoryD75Btn
@onready var mp_victory_d60_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/VictoryRow/VictoryD60Btn
@onready var mp_slow_on_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/SlowModeRow/SlowOnBtn
@onready var mp_slow_off_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/SlowModeRow/SlowOffBtn
@onready var mp_slow_options: VBoxContainer = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/SlowOptions
@onready var mp_slow_hour_opt: OptionButton = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/SlowOptions/TurnTimeRow/SlowHourOpt
@onready var mp_slow_takeover_opt: OptionButton = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/SlowOptions/AiTakeoverRow/SlowTakeoverOpt
@onready var mp_public_on_btn:  Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/PublicRow/PublicOnBtn
@onready var mp_public_off_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions/PublicRow/PublicOffBtn
@onready var join_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/JoinRow/JoinGameBtn
@onready var back_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/BackBtn
@onready var connect_status_label: Label = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/StatusLabel
# FUT-25: game browser nodes
@onready var browse_toggle_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/BrowseSection/BrowseToggleBtn
@onready var browse_content: VBoxContainer = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/BrowseSection/BrowseContent
@onready var browse_status_label: Label = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/BrowseSection/BrowseContent/BrowseTopRow/BrowseStatusLabel
@onready var browse_refresh_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/BrowseSection/BrowseContent/BrowseTopRow/BrowseRefreshBtn
@onready var browse_games_list: VBoxContainer = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/BrowseSection/BrowseContent/BrowseGamesScroll/BrowseGamesList

@onready var waiting_code_label: Label = $Background/Center/Panel/Scroll/MarginContainer/VBox/WaitingPanel/GameCodeLabel
@onready var player_list_label: Label = $Background/Center/Panel/Scroll/MarginContainer/VBox/WaitingPanel/PlayerListLabel
@onready var lobby_chat_label: Label = $Background/Center/Panel/Scroll/MarginContainer/VBox/WaitingPanel/LobbyChatSection/LobbyChatLabel
@onready var lobby_chat_scroll: ScrollContainer = $Background/Center/Panel/Scroll/MarginContainer/VBox/WaitingPanel/LobbyChatSection/LobbyChatScroll
@onready var lobby_chat_log: Label = $Background/Center/Panel/Scroll/MarginContainer/VBox/WaitingPanel/LobbyChatSection/LobbyChatScroll/LobbyChatLog
@onready var lobby_chat_input: LineEdit = $Background/Center/Panel/Scroll/MarginContainer/VBox/WaitingPanel/LobbyChatSection/LobbyChatInputRow/LobbyChatInput
@onready var lobby_chat_send_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/WaitingPanel/LobbyChatSection/LobbyChatInputRow/LobbyChatSendBtn
@onready var start_game_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/WaitingPanel/StartGameBtn
@onready var waiting_back_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/WaitingPanel/BackBtn
@onready var waiting_status_label: Label = $Background/Center/Panel/Scroll/MarginContainer/VBox/WaitingPanel/StatusLabel

@onready var connecting_label: Label = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectingPanel/ConnectingLabel
@onready var public_server_btn: Button = $Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/PublicServerBtn
@onready var _root_panel: PanelContainer = $Background/Center/Panel

# Tactic key lookup for display — values are UiStrings keys
const TACTIC_NAMES: Dictionary = {
	Player.AiTactic.NONE: "ai",
	Player.AiTactic.RANDOM: "random",
	Player.AiTactic.RUSH: "rush",
	Player.AiTactic.FORTRESS: "fortress",
	Player.AiTactic.ECONOMY: "economy",
	Player.AiTactic.BALANCED: "balanced",
	Player.AiTactic.BOMBER: "bomber",
	Player.AiTactic.LLM: "llm",
}

# Fallback host:port when the address field is empty — used at first-run init and as the
# one-off refill when the Secure toggle is pressed on an emptied field.
const _DEFAULT_SERVER_ADDR := "127.0.0.1:7778"


func _ready() -> void:
	var has_cert := false
	for a in OS.get_cmdline_args():
		if a.begins_with("--tls-cert"):
			has_cert = true
			break
	_opt_btn(secure_checkbox, has_cert)
	server_ip_input.text = ("wss://" if has_cert else "ws://") + _DEFAULT_SERVER_ADDR
	server_ip_input.placeholder_text = ("wss://" if has_cert else "ws://") + _DEFAULT_SERVER_ADDR
	secure_checkbox.toggled.connect(_on_secure_toggled)
	server_ip_input.text_changed.connect(_on_server_ip_changed)
	public_server_btn.visible = ServerConfig.PUBLIC_SERVER_HOST != ""
	public_server_btn.pressed.connect(_on_use_public_server_pressed)
	_show_panel(LobbyState.CONNECT)
	create_btn.pressed.connect(_on_create_pressed)
	# FUT: optional seed entry in the host's game options (programmatic — no scene edit).
	var mp_opts := get_node_or_null("Background/Center/Panel/Scroll/MarginContainer/VBox/ConnectPanel/MPGameOptions")
	if mp_opts:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)  # match the other MPGameOptions rows
		var lbl := Label.new()
		lbl.text = "Seed:"
		lbl.add_theme_font_size_override("font_size", 20)
		lbl.custom_minimum_size = Vector2(150, 0)  # same label column width as the other rows
		row.add_child(lbl)
		_mp_seed_input = LineEdit.new()
		_mp_seed_input.add_theme_font_size_override("font_size", 20)
		_mp_seed_input.placeholder_text = "(random)"
		_mp_seed_input.custom_minimum_size = Vector2(160, 0)
		_mp_seed_input.tooltip_text = "Optional: enter a number to reproduce a specific map/game. Empty = random."
		row.add_child(_mp_seed_input)
		mp_opts.add_child(row)
	join_btn.pressed.connect(_on_join_pressed)
	back_btn.pressed.connect(_on_back_pressed)
	start_game_btn.pressed.connect(_on_start_game_pressed)
	waiting_back_btn.pressed.connect(_on_waiting_back_pressed)
	lobby_chat_send_btn.pressed.connect(_on_lobby_chat_send)
	lobby_chat_input.text_submitted.connect(func(_t): _on_lobby_chat_send())
	mp_galaxy_s_btn.pressed.connect(func(): _mp_select_galaxy("small"))
	mp_galaxy_m_btn.pressed.connect(func(): _mp_select_galaxy("medium"))
	mp_galaxy_l_btn.pressed.connect(func(): _mp_select_galaxy("large"))
	mp_combat_a_btn.pressed.connect(func(): _mp_select_combat("aggressive"))
	mp_combat_s_btn.pressed.connect(func(): _mp_select_combat("standard"))
	mp_combat_d_btn.pressed.connect(func(): _mp_select_combat("defensive"))
	mp_fow_on_btn.pressed.connect(func():  _mp_select_fow(true))
	mp_fow_off_btn.pressed.connect(func(): _mp_select_fow(false))
	mp_rebels_on_btn.pressed.connect(func():    _mp_select_rebels(true))
	mp_rebels_off_btn.pressed.connect(func():   _mp_select_rebels(false))
	mp_marauders_on_btn.pressed.connect(func():   _mp_select_marauders(true))
	mp_marauders_off_btn.pressed.connect(func():  _mp_select_marauders(false))
	mp_contested_on_btn.pressed.connect(func():  _mp_select_contested(true))
	mp_contested_off_btn.pressed.connect(func(): _mp_select_contested(false))
	mp_allied_victory_on_btn.pressed.connect(func():  _mp_select_allied_victory(true))
	mp_allied_victory_off_btn.pressed.connect(func(): _mp_select_allied_victory(false))
	mp_diplomacy_on_btn.pressed.connect(func():  _mp_select_diplomacy(true))
	mp_diplomacy_off_btn.pressed.connect(func(): _mp_select_diplomacy(false))
	mp_stations_on_btn.pressed.connect(func():  _mp_select_stations(true))
	mp_stations_off_btn.pressed.connect(func(): _mp_select_stations(false))
	mp_shields_on_btn.pressed.connect(func():  _mp_select_shields(true))
	mp_shields_off_btn.pressed.connect(func(): _mp_select_shields(false))
	mp_raid_on_btn.pressed.connect(func():  _mp_select_raid(true))
	mp_raid_off_btn.pressed.connect(func(): _mp_select_raid(false))
	mp_patrols_on_btn.pressed.connect(func():  _mp_select_patrols(true))
	mp_patrols_off_btn.pressed.connect(func(): _mp_select_patrols(false))
	mp_intercept_on_btn.pressed.connect(func():  _mp_select_intercept(true))
	mp_intercept_off_btn.pressed.connect(func(): _mp_select_intercept(false))
	mp_carriers_on_btn.pressed.connect(func():  _mp_select_carriers(true))
	mp_carriers_off_btn.pressed.connect(func(): _mp_select_carriers(false))
	mp_preset_option.clear()
	mp_preset_option.add_item(_t("preset_full")); mp_preset_option.set_item_metadata(0, "full")
	mp_preset_option.add_item(_t("preset_ai_friendly")); mp_preset_option.set_item_metadata(1, "ai_friendly")
	mp_preset_option.add_item(_t("preset_classic")); mp_preset_option.set_item_metadata(2, "classic")
	mp_preset_option.add_item(_t("preset_custom")); mp_preset_option.set_item_metadata(3, "custom")
	mp_preset_option.item_selected.connect(func(idx: int): _mp_apply_preset(str(mp_preset_option.get_item_metadata(idx))))
	mp_victory_conq_btn.pressed.connect(func(): _mp_select_victory("conquest"))
	mp_victory_d75_btn.pressed.connect(func():  _mp_select_victory("dom75"))
	mp_victory_d60_btn.pressed.connect(func():  _mp_select_victory("dom60"))
	mp_slow_on_btn.pressed.connect(func():   _mp_select_slow(true))
	mp_slow_off_btn.pressed.connect(func():  _mp_select_slow(false))
	mp_public_on_btn.pressed.connect(func():  _mp_select_public(true))
	mp_public_off_btn.pressed.connect(func(): _mp_select_public(false))
	# Populate slow-mode sub-options
	for h in [0, 3, 6, 9, 12, 15, 18, 20, 21, 22, 23]:
		mp_slow_hour_opt.add_item("%02d:00 UTC" % h, h)
	mp_slow_hour_opt.selected = mp_slow_hour_opt.get_item_index(23)  # default 23:00
	mp_slow_hour_opt.item_selected.connect(func(idx): _mp_slow_turn_hour = mp_slow_hour_opt.get_item_id(idx))
	for entry in [[24, "24 h"], [48, "48 h"], [72, "72 h"], [168, "7 days"]]:
		mp_slow_takeover_opt.add_item(entry[1], entry[0])
	mp_slow_takeover_opt.selected = mp_slow_takeover_opt.get_item_index(48)  # default 48 h
	mp_slow_takeover_opt.item_selected.connect(func(idx): _mp_slow_ai_takeover_hours = mp_slow_takeover_opt.get_item_id(idx))
	browse_toggle_btn.pressed.connect(_on_browse_toggled)
	browse_refresh_btn.pressed.connect(_on_browse_refresh_pressed)
	_mp_select_galaxy("medium")
	_mp_select_combat("standard")
	_mp_select_fow(true)
	_mp_select_rebels(true)
	_mp_select_marauders(true)
	_mp_select_contested(false)
	_mp_select_allied_victory(false)
	_mp_select_victory("conquest")
	_mp_select_slow(false)
	_mp_select_public(false)
	_load_mp_settings()  # override defaults with persisted values
	player_count_option.clear()
	for n in [2, 3, 4]:
		player_count_option.add_item(_t("players_count") % n, n)
	player_count_option.select(0)
	player_count_option.item_selected.connect(func(_i): _rebuild_slot_config_rows(_get_selected_player_count()))
	_rebuild_slot_config_rows(2)

	if DisplayServer.is_touchscreen_available():
		_apply_touch_ui_scaling()
	else:
		# On non-touch platforms the Scroll node has no minimum height set
		# (touch builds get it from _resize_lobby_after_scale). Cap it to the
		# viewport so the Panel is never zero-height on desktop/web.
		_resize_lobby_after_scale.call_deferred()
	_refresh_texts()


func _refresh_texts() -> void:
	var base := "Background/Center/Panel/Scroll/MarginContainer/VBox"
	var cp := base + "/ConnectPanel"
	var opts := cp + "/MPGameOptions"
	get_node(base + "/TitleLabel").text = _t("mp_title")
	get_node(cp + "/ServerIPLabel").text = _t("mp_server_addr")
	get_node(cp + "/ServerIPRow/SecureCheckBox").text = _t("mp_secure")
	get_node(cp + "/ServerIPRow/SecureCheckBox").tooltip_text = _t("mp_tt_secure")
	get_node(cp + "/PublicServerBtn").text = _t("mp_public_server")
	get_node(cp + "/PublicServerBtn").tooltip_text = _t("mp_tt_public_server")
	get_node(cp + "/PlayerNameLabel").text = _t("mp_your_name")
	player_name_input.placeholder_text = _t("enter_name")
	get_node(cp + "/PasswordLabel").text = _t("mp_password")
	get_node(cp + "/PlayerCountRow/PlayerCountLabel").text = _t("mp_players_count")
	get_node(opts + "/GalaxyRow/GalaxyLbl").text = _t("galaxy_label")
	mp_galaxy_s_btn.text = _t("small")
	mp_galaxy_s_btn.tooltip_text = _t("tt_small")
	mp_galaxy_m_btn.text = _t("medium")
	mp_galaxy_m_btn.tooltip_text = _t("tt_medium")
	mp_galaxy_l_btn.text = _t("large")
	mp_galaxy_l_btn.tooltip_text = _t("tt_large")
	get_node(opts + "/CombatRow/CombatLbl").text = _t("combat_label")
	mp_combat_a_btn.text = _t("aggressive")
	mp_combat_a_btn.tooltip_text = _t("tt_aggressive")
	mp_combat_s_btn.text = _t("standard")
	mp_combat_s_btn.tooltip_text = _t("tt_standard")
	mp_combat_d_btn.text = _t("defensive")
	mp_combat_d_btn.tooltip_text = _t("tt_defensive")
	get_node(opts + "/WorldGrid/FowRow/FowLbl").text = _t("fow_label")
	mp_fow_on_btn.text = _t("fow_on")
	mp_fow_on_btn.tooltip_text = _t("mp_tt_fow_on")
	mp_fow_off_btn.text = _t("fow_off")
	mp_fow_off_btn.tooltip_text = _t("mp_tt_fow_off")
	get_node(opts + "/WorldGrid/RebelsRow/RebelsLbl").text = _t("rebels_label")
	mp_rebels_on_btn.text = _t("on")
	mp_rebels_on_btn.tooltip_text = _t("tt_rebels_on")
	mp_rebels_off_btn.text = _t("off")
	mp_rebels_off_btn.tooltip_text = _t("tt_rebels_off")
	get_node(opts + "/WorldGrid/MaraudersRow/MaraudersLbl").text = _t("marauders_label")
	mp_marauders_on_btn.text = _t("on")
	mp_marauders_on_btn.tooltip_text = _t("tt_marauders_on")
	mp_marauders_off_btn.text = _t("off")
	mp_marauders_off_btn.tooltip_text = _t("tt_marauders_off")
	get_node(opts + "/WorldGrid/ContestedRow/ContestedLbl").text = _t("contested_label")
	get_node(opts + "/DiploGrid/DiplomacyRow/DiplomacyLbl").text = _t("diplomacy_label")
	get_node(opts + "/TacticalGrid/StationsRow/StationsLbl").text = _t("stations_label")
	get_node(opts + "/TacticalGrid/ShieldsRow/ShieldsLbl").text = _t("shields_label")
	get_node(opts + "/TacticalGrid/RaidRow/RaidLbl").text = _t("raid_mode_label")
	get_node(opts + "/TacticalGrid/PatrolsRow/PatrolsLbl").text = _t("patrols_label")
	get_node(opts + "/TacticalGrid/InterceptRow/InterceptLbl").text = _t("intercept_label")
	get_node(opts + "/TacticalGrid/CarriersRow/CarriersLbl").text = _t("carriers_label")
	get_node(opts + "/PresetRow/PresetLbl").text = _t("preset_label")
	_mp_refresh_preset_labels()
	get_node(opts + "/MatchHeading").text = _t("sect_match")  # #49: mirrors the SP setup screen headings
	get_node(opts + "/WorldHeading").text = _t("sect_world")
	get_node(opts + "/DiploHeading").text = _t("sect_diplomacy")
	get_node(opts + "/TacticalHeading").text = _t("sect_tactical")
	mp_contested_on_btn.text = _t("on")
	mp_contested_on_btn.tooltip_text = _t("tt_contested_on")
	mp_contested_off_btn.text = _t("off")
	mp_contested_off_btn.tooltip_text = _t("tt_contested_off")
	mp_allied_victory_on_btn.text = _t("on")
	mp_allied_victory_on_btn.tooltip_text = _t("tt_allied_victory_on")
	mp_allied_victory_off_btn.text = _t("off")
	mp_allied_victory_off_btn.tooltip_text = _t("tt_allied_victory_off")
	get_node(opts + "/VictoryRow/VictoryLbl").text = _t("victory_label")
	mp_victory_conq_btn.text = _t("conquest")
	mp_victory_conq_btn.tooltip_text = _t("tt_conquest")
	mp_victory_d75_btn.text = _t("dom75")
	mp_victory_d75_btn.tooltip_text = _t("tt_dom75")
	mp_victory_d60_btn.text = _t("dom60")
	mp_victory_d60_btn.tooltip_text = _t("tt_dom60")
	get_node(opts + "/GameOptionsLabel").text = _t("mp_game_options")
	get_node(opts + "/SlowModeRow/SlowModeLbl").text = _t("mp_turn_mode")
	mp_slow_on_btn.text = _t("mp_slow")
	mp_slow_on_btn.tooltip_text = _t("mp_tt_slow")
	mp_slow_off_btn.text = _t("mp_realtime")
	mp_slow_off_btn.tooltip_text = _t("mp_tt_realtime")
	get_node(opts + "/SlowOptions/TurnTimeRow/TurnTimeLbl").text = _t("mp_resolve_at")
	get_node(opts + "/SlowOptions/TurnTimeRow/TurnTimeLbl").tooltip_text = _t("mp_tt_resolve_at_lbl")
	get_node(opts + "/SlowOptions/TurnTimeRow/SlowHourOpt").tooltip_text = _t("mp_tt_resolve_at_opt")
	get_node(opts + "/SlowOptions/AiTakeoverRow/AiTakeoverLbl").text = _t("mp_ai_after")
	get_node(opts + "/SlowOptions/AiTakeoverRow/AiTakeoverLbl").tooltip_text = _t("mp_tt_ai_after_lbl")
	get_node(opts + "/SlowOptions/AiTakeoverRow/SlowTakeoverOpt").tooltip_text = _t("mp_tt_ai_after_opt")
	get_node(cp + "/OrLabel").text = _t("mp_or_join")
	get_node(opts + "/PublicRow/PublicLbl").text = _t("mp_public")
	mp_public_on_btn.text = _t("fow_on")
	mp_public_on_btn.tooltip_text = _t("mp_tt_public_on")
	mp_public_off_btn.text = _t("fow_off")
	mp_public_off_btn.tooltip_text = _t("mp_tt_public_off")
	create_btn.text = _t("mp_create")
	create_btn.tooltip_text = _t("mp_tt_create")
	join_btn.text = _t("mp_join")
	join_btn.tooltip_text = _t("mp_tt_join")
	get_node(cp + "/SavedGamesSection/SavedGamesLabel").text = _t("mp_saved_sessions")
	browse_toggle_btn.text = _t("mp_browse")
	browse_toggle_btn.tooltip_text = _t("mp_tt_browse")
	browse_refresh_btn.text = _t("mp_refresh")
	browse_refresh_btn.tooltip_text = _t("mp_tt_refresh")
	back_btn.text = _t("mp_back")
	back_btn.tooltip_text = _t("mp_tt_back")
	get_node(base + "/WaitingPanel/ShareHint").text = _t("mp_share_code")
	get_node(base + "/WaitingPanel/PlayerListHeader").text = _t("mp_players_lobby")
	lobby_chat_label.text = _t("chat_title")
	lobby_chat_input.placeholder_text = _t("chat_placeholder")
	lobby_chat_send_btn.text = _t("chat_send_btn")
	start_game_btn.text = _t("mp_start")
	start_game_btn.tooltip_text = _t("mp_tt_start")
	waiting_back_btn.text = _t("mp_leave")
	waiting_back_btn.tooltip_text = _t("mp_tt_leave")
	connecting_label.text = _t("mp_connecting")


func _input(event: InputEvent) -> void:
	if not DisplayServer.is_touchscreen_available():
		return
	if not (event is InputEventScreenTouch and event.pressed):
		return
	var fields: Array[LineEdit] = [server_ip_input, player_name_input,
			password_input, game_code_input]
	for le in fields:
		if le.is_visible_in_tree() and le.get_global_rect().has_point(event.position):
			le.grab_focus()
			get_viewport().set_input_as_handled()
			return


# ── Panel switching ────────────────────────────────────────────────────────────

func _show_panel(new_state: LobbyState) -> void:
	_state = new_state
	connect_panel.visible = (new_state == LobbyState.CONNECT)
	waiting_panel.visible = (new_state == LobbyState.WAITING)
	connecting_panel.visible = (new_state == LobbyState.CONNECTING)
	if new_state == LobbyState.CONNECT:
		_populate_saved_games_list()


# ── Slot config UI ─────────────────────────────────────────────────────────────

func _get_selected_player_count() -> int:
	return player_count_option.get_item_id(player_count_option.selected)


func _rebuild_slot_config_rows(count: int) -> void:
	# Remove old rows
	for child in player_config_container.get_children():
		child.queue_free()

	# One row per non-host slot (slots 1..count-1)
	for i in range(1, count):
		var row = HBoxContainer.new()
		row.name = "SlotRow%d" % i
		row.add_theme_constant_override("separation", 8)

		var label = Label.new()
		label.text = "Slot %d:" % (i + 1)
		label.custom_minimum_size = Vector2(60, 0)
		label.add_theme_font_size_override("font_size", 20)
		row.add_child(label)

		var type_opt = OptionButton.new()
		type_opt.name = "TypeOpt"
		type_opt.add_item(_t("human"), 0)
		type_opt.add_item(_t("ai"), 1)
		type_opt.custom_minimum_size = Vector2(100, 36)
		type_opt.add_theme_font_size_override("font_size", 20)
		row.add_child(type_opt)

		var tactic_opt = OptionButton.new()
		tactic_opt.name = "TacticOpt"
		tactic_opt.add_item(_t("random"), Player.AiTactic.RANDOM)
		tactic_opt.add_item(_t("rush"), Player.AiTactic.RUSH)
		tactic_opt.add_item(_t("fortress"), Player.AiTactic.FORTRESS)
		tactic_opt.add_item(_t("economy"), Player.AiTactic.ECONOMY)
		tactic_opt.add_item(_t("balanced"), Player.AiTactic.BALANCED)
		tactic_opt.add_item(_t("bomber"), Player.AiTactic.BOMBER)
		# LM-81 / FUT-37: local-model AI players. One entry per persona, all sharing the LLM id (the
		# persona travels as item metadata) — same layout as the single-player setup screen. Needs a
		# reachable inference endpoint on the SERVER; without one every LLM turn falls back to the
		# heuristic (LM-35), so the game stays playable either way.
		for _i in range(tactic_opt.item_count):
			tactic_opt.set_item_metadata(_i, "")
		# LM-87: offered only when the SERVER reports a reachable endpoint. Without it every LLM turn
		# falls back to the heuristic (LM-35) and the lobby would promise an opponent it cannot field.
		if _server_llm_available:
			tactic_opt.add_item("LLM: Auto", Player.AiTactic.LLM)
			tactic_opt.set_item_metadata(tactic_opt.item_count - 1, "")
			for _pk in LlmConfig.PERSONAS.keys():
				tactic_opt.add_item("LLM: %s" % str(_pk).capitalize(), Player.AiTactic.LLM)
				tactic_opt.set_item_metadata(tactic_opt.item_count - 1, str(_pk))
		tactic_opt.select(tactic_opt.get_item_index(Player.AiTactic.BALANCED))
		tactic_opt.custom_minimum_size = Vector2(120, 36)
		tactic_opt.add_theme_font_size_override("font_size", 20)
		tactic_opt.visible = false  # Hidden for Human slots
		row.add_child(tactic_opt)

		# Show/hide tactic selector based on type selection
		type_opt.item_selected.connect(func(idx): tactic_opt.visible = (idx == 1))

		player_config_container.add_child(row)


# ── Button handlers ────────────────────────────────────────────────────────────

func _on_create_pressed() -> void:
	var player_name = player_name_input.text.strip_edges()
	if player_name.is_empty():
		player_name = _t("player_default_name") % 1
	var count = _get_selected_player_count()
	var slots: Array = [{"type": "human"}]  # Slot 0 = host
	for row in player_config_container.get_children():
		var type_opt: OptionButton = row.get_node("TypeOpt")
		var tactic_opt: OptionButton = row.get_node("TacticOpt")
		var is_ai = type_opt.get_selected_id() == 1
		var tactic = tactic_opt.get_selected_id() if is_ai else Player.AiTactic.NONE
		# LM-81: an LLM slot carries its persona ("" = Auto → the server round-robins one).
		var persona: String = ""
		if is_ai and tactic == Player.AiTactic.LLM:
			persona = str(tactic_opt.get_selected_metadata() if tactic_opt.get_selected_metadata() != null else "")
		slots.append({"type": "ai" if is_ai else "human", "tactic": tactic, "persona": persona})
	var settings = {
		"max_players":    count,
		"slots":          slots,
		"password":       password_input.text.strip_edges(),
		"galaxy_size":    _mp_galaxy_size,
		"combat_balance": _mp_combat_balance,
		"fow":              _mp_fow_enabled,
		"victory":          _mp_victory_condition,
		"rebels":           _mp_rebels_enabled,
		"marauders":          _mp_marauders_enabled,
		"contested": _mp_contested_enabled,
		"allied_victory": _mp_allied_victory,
		"diplomacy": _mp_diplomacy_enabled,  # FUT-45 MP optional modules
		"stations": _mp_stations_enabled,
		"shields": _mp_shields_enabled,
		"raid": _mp_raid_enabled,
		"patrols": _mp_patrols_enabled,
		"intercept": _mp_intercept_enabled,
		"carriers": _mp_carriers_enabled,
		"seed": (int(_mp_seed_input.text.strip_edges()) if _mp_seed_input and _mp_seed_input.text.strip_edges().is_valid_int() else 0),
		"public":         _mp_public,
		"slow_mode":              _mp_slow_mode,
		"slow_turn_hour":         _mp_slow_turn_hour,
		"slow_ai_takeover_hours": _mp_slow_ai_takeover_hours,
	}
	_save_mp_settings()
	_connect_and_send(player_name, true, "", settings)


func _on_join_pressed() -> void:
	var player_name = player_name_input.text.strip_edges()
	if player_name.is_empty():
		player_name = _t("player_default_name") % 2
	var code = game_code_input.text.strip_edges().to_upper()
	if code.length() != 4:
		connect_status_label.text = _t("mp_code_length")
		return
	# Typing a code and clicking Join always means a fresh join — no token check.
	# Reconnecting to a saved session is done via the saved-games list below.
	_pending_join_code = code
	_connect_and_send(player_name, false, code, {"password": password_input.text.strip_edges()})


func _on_use_public_server_pressed() -> void:
	var scheme = "wss://" if ServerConfig.PUBLIC_SERVER_TLS else "ws://"
	server_ip_input.text = "%s%s:%d" % [scheme, ServerConfig.PUBLIC_SERVER_HOST,
			ServerConfig.PUBLIC_SERVER_PORT]
	_opt_btn(secure_checkbox, ServerConfig.PUBLIC_SERVER_TLS)
	_refresh_server_dependent_lists()
	# Setting .text via property assignment does NOT emit text_changed in Godot (only real user
	# keystrokes do), so _on_server_ip_changed never runs here — persist explicitly, same fix as
	# _on_secure_toggled.
	_save_mp_settings()


func _on_back_pressed() -> void:
	_disconnect_client()
	back_pressed.emit()


func _on_start_game_pressed() -> void:
	if _client and _is_host:
		_client.send_start_game()


func _on_waiting_back_pressed() -> void:
	_disconnect_client()
	_show_panel(LobbyState.CONNECT)
	connect_status_label.text = ""


# ── Connection flow ────────────────────────────────────────────────────────────

func _connect_and_send(player_name: String, is_host: bool, code: String, settings: Dictionary) -> void:
	_is_host = is_host
	connecting_label.text = _t("mp_connecting_server")
	_show_panel(LobbyState.CONNECTING)

	_client = NetworkClient.new()
	add_child(_client)
	_client.connected_to_server.connect(_on_connected.bind(player_name, is_host, code, settings))
	_client.connection_failed.connect(_on_connection_failed)
	_client.disconnected_from_server.connect(_on_disconnected)
	_client.game_joined.connect(_on_game_joined)
	_client.lobby_state_updated.connect(_on_lobby_state_updated)
	_client.game_started.connect(_on_game_started)
	_client.game_state_updated.connect(_on_game_state_updated_for_reconnect)
	_client.server_error.connect(_on_server_error)
	_client.lobby_closed.connect(_on_lobby_closed)
	_client.chat_message_received.connect(_on_lobby_chat_message)

	var url = _build_server_url()
	_client.connect_to_server(url)


func _on_connected(player_name: String, is_host: bool, code: String, settings: Dictionary) -> void:
	_server_reachable = true
	connecting_label.text = _t("mp_connected_joining")
	if is_host:
		_client.send_create_game(player_name, settings)
	else:
		_client.send_join_game(code, player_name, settings.get("password", ""))


func _on_connection_failed() -> void:
	_show_panel(LobbyState.CONNECT)
	connect_status_label.text = _t("mp_conn_failed")
	_cleanup_client()


func _on_disconnected() -> void:
	if _state == LobbyState.WAITING:
		_show_panel(LobbyState.CONNECT)
		connect_status_label.text = _t("mp_disconnected")
	_cleanup_client()


func _on_game_joined(player_id: int, token: String, game_code: String) -> void:
	_player_id = player_id
	_game_code = game_code
	_persist_mp_token(game_code, player_id, token)
	waiting_code_label.text = _t("mp_game_code") % game_code
	start_game_btn.visible = (_player_id == 0)  # Only host sees Start button
	waiting_status_label.text = ""
	_show_panel(LobbyState.WAITING)


func _on_lobby_state_updated(slots: Array, _game_code: String, llm_available: bool = false) -> void:
	# LM-87: the server answered whether it can reach a model. Rebuild the slot rows only when that
	# changed, or every lobby broadcast would reset a dropdown under the host's hands.
	if llm_available != _server_llm_available:
		_server_llm_available = llm_available
		# Only the host has the slot rows; a joiner has no dropdowns to rebuild.
		if _is_host and player_count_option != null:
			_rebuild_slot_config_rows(_get_selected_player_count())
	_slots = slots
	_refresh_player_list()


func _on_game_started() -> void:
	# Move client out of lobby BEFORE lobby.queue_free() is called by the receiver.
	# If _client stays a child of the lobby, it gets freed along with the lobby and
	# can no longer poll WebSocket messages (causing an empty screen).
	# Disconnect the mid-game-reconnect handler so it doesn't fire on future updates.
	if _client.game_state_updated.is_connected(_on_game_state_updated_for_reconnect):
		_client.game_state_updated.disconnect(_on_game_state_updated_for_reconnect)
	remove_child(_client)
	get_parent().add_child(_client)
	var backend = NetworkGameBackend.new(_client, _player_id)
	backend.game_code = _game_code
	_client = null  # Lobby no longer owns the client; backend + main.gd do
	visible = false
	game_ready.emit(backend, _player_id)


func _on_server_error(message: String) -> void:
	if message == "already connected":
		_show_panel(LobbyState.CONNECT)
		connect_status_label.text = _t("mp_session_active")
		_disconnect_client()
		return
	if message in ["wrong password", "password required"]:
		_show_panel(LobbyState.CONNECT)
		connect_status_label.text = _t("mp_err_wrong_password")
		password_input.grab_focus()
		_disconnect_client()
		return
	# If joining failed because the game is already in progress, attempt reconnect —
	# but ONLY if this client already received a game_joined in the current session
	# (_player_id >= 0).  Without that guard, clients running from the same directory
	# share user://mp_tokens.json and a fresh joiner would accidentally reconnect
	# using another client's token (always ending up as the same player).
	# Only try OUR token (keyed by _player_id), not every token in the file.
	if message == "game already started" and not _pending_join_code.is_empty():
		if _player_id >= 0:
			var token_map = _load_mp_token(_pending_join_code)
			var my_token: String = token_map.get(str(_player_id), "")
			if not my_token.is_empty():
				_rejoin_token_queue.clear()
				_rejoin_token_queue.append({"player_id": _player_id, "token": my_token})
				_rejoin_code = _pending_join_code
				_client.server_error.disconnect(_on_server_error)
				_client.server_error.connect(_on_rejoin_server_error)
				_try_next_rejoin_token()
				return
		# No prior player assignment in this session → the game has ended.
		_show_panel(LobbyState.CONNECT)
		connect_status_label.text = _t("mp_game_ended") % _pending_join_code
		_disconnect_client()
		return
	# If the server is reachable and confirms the game no longer exists, remove the
	# stale token so it disappears from the saved-games list.
	# Only act when the server proved the game is truly gone (not just "wrong token").
	if _server_reachable and "no saved game" in message:
		var stale = _rejoin_code if not _rejoin_code.is_empty() else _pending_load_code
		if not stale.is_empty():
			_remove_mp_token(stale)

	if _state == LobbyState.WAITING:
		waiting_status_label.text = _t("mp_server_status") % message
	else:
		_show_panel(LobbyState.CONNECT)
		connect_status_label.text = _localize_server_error(message)
		_disconnect_client()


func _on_lobby_closed(_reason: String) -> void:
	_show_panel(LobbyState.CONNECT)
	connect_status_label.text = _t("mp_lobby_closed")
	_disconnect_client()


# ── FUT-27 Phase 4: Lobby chat ─────────────────────────────────────────────────

func _on_lobby_chat_message(msg: Dictionary) -> void:
	if _state != LobbyState.WAITING:
		return
	var sender: String = msg.get("sender_name", "?")
	var text: String = msg.get("text", "")
	_lobby_chat_lines.append("%s: %s" % [sender, text])
	_refresh_lobby_chat()


func _on_lobby_chat_send() -> void:
	var text := lobby_chat_input.text.strip_edges()
	if text.is_empty() or _client == null:
		return
	_client.send_chat(text)
	lobby_chat_input.text = ""


func _refresh_lobby_chat() -> void:
	lobby_chat_log.text = "\n".join(_lobby_chat_lines)
	lobby_chat_scroll.call_deferred("set_v_scroll",
			lobby_chat_scroll.get_v_scroll_bar().max_value)


func _localize_server_error(message: String) -> String:
	const ERROR_KEYS := {
		"no open slots": "mp_err_no_slots",
		"game not found": "mp_err_game_not_found",
		"token expired": "mp_err_token_expired",
		"already in a game": "mp_err_already_in_game",
	}
	# NET-13: the server reports the raw numbers only (which side is outdated depends on which is
	# smaller — the server can't know that for a version it has never seen), so the direction-aware
	# verdict is decided here, fully localized instead of wrapping the server's raw English text.
	if "protocol version mismatch" in message:
		var re := RegEx.new()
		re.compile("server (\\d+), client (\\d+)")
		var m := re.search(message)
		if m:
			var server_v := int(m.get_string(1))
			var client_v := int(m.get_string(2))
			if client_v < server_v:
				return _t("mp_err_protocol_client_outdated") % [client_v, server_v]
			else:
				return _t("mp_err_protocol_server_outdated") % [server_v, client_v]
	for raw in ERROR_KEYS:
		if raw in message:
			return _t(ERROR_KEYS[raw])
	return _t("mp_error") % message


## Pop the next token from the queue and send a reconnect request.
func _try_next_rejoin_token() -> void:
	if _rejoin_token_queue.is_empty():
		if _has_tried_load_game_fallback:
			# All reconnect tokens exhausted after load_game fallback.
			# Attempt a fresh join — the server will either accept it (free slot
			# available for mid-game join) or return a specific error directly
			# (e.g. "no more free slots").  This avoids the misleading
			# "Reconnect failed" detour when the real answer is "no slots left".
			if _client.server_error.is_connected(_on_rejoin_server_error):
				_client.server_error.disconnect(_on_rejoin_server_error)
			_client.server_error.connect(_on_server_error)
			_pending_join_code = _rejoin_code
			var pname = player_name_input.text.strip_edges()
			if pname.is_empty():
				pname = _t("player_default_name") % 2
			_client.send_join_game(_rejoin_code, pname, password_input.text.strip_edges())
			return
		# All tokens exhausted — fall back to load_game (may need to load from disk)
		_has_tried_load_game_fallback = true
		connecting_label.text = _t("mp_loading_save")
		if _client.server_error.is_connected(_on_rejoin_server_error):
			_client.server_error.disconnect(_on_rejoin_server_error)
		_client.server_error.connect(_on_server_error)
		_client.send_load_game(_rejoin_code)
		return
	var entry = _rejoin_token_queue.pop_front()
	_player_id = entry["player_id"]
	_game_code = _rejoin_code
	connecting_label.text = _t("mp_reconnecting")
	_show_panel(LobbyState.CONNECTING)
	_client.send_reconnect(entry["token"])


# ── UI helpers ─────────────────────────────────────────────────────────────

## Build the WebSocket URL from the server field and the Secure checkbox.
## Any scheme prefix typed manually is stripped; the checkbox is authoritative.
## Checkbox toggled by the user → rewrite the URL field with the matching scheme.
func _on_secure_toggled(pressed: bool) -> void:
	_opt_btn(secure_checkbox, pressed)
	server_ip_input.placeholder_text = ("wss://" if pressed else "ws://") + _DEFAULT_SERVER_ADDR
	var raw = server_ip_input.text.strip_edges()
	if raw.begins_with("wss://"):
		raw = raw.substr(6)
	elif raw.begins_with("ws://"):
		raw = raw.substr(5)
	if raw.is_empty():
		raw = _DEFAULT_SERVER_ADDR  # one-off refill — toggling a blank field shouldn't leave a bare scheme
	# Temporarily disconnect to avoid re-triggering _on_server_ip_changed → toggled loop
	server_ip_input.text_changed.disconnect(_on_server_ip_changed)
	server_ip_input.text = ("wss://" if pressed else "ws://") + raw
	server_ip_input.text_changed.connect(_on_server_ip_changed)
	_refresh_server_dependent_lists()
	_save_mp_settings()  # remember the address (with its new scheme) across screen switches


## URL field edited by the user → sync button color and refresh saved games list.
func _on_server_ip_changed(text: String) -> void:
	var t = text.strip_edges()
	if t.begins_with("wss://"):
		_opt_btn(secure_checkbox, true)
	elif t.begins_with("ws://"):
		_opt_btn(secure_checkbox, false)
	_refresh_server_dependent_lists()
	_save_mp_settings()  # remember the address across screen switches (#lost-server-address)


func _build_server_url() -> String:
	var raw = server_ip_input.text.strip_edges()
	if raw.begins_with("wss://"):
		raw = raw.substr(6)
	elif raw.begins_with("ws://"):
		raw = raw.substr(5)
	return ("wss://" if secure_checkbox.button_pressed else "ws://") + raw

func _refresh_player_list() -> void:
	var lines: Array[String] = []
	for slot in _slots:
		var idx: int = slot["slot"]
		var slot_type: String = slot.get("type", "human")
		if slot_type == "ai":
			var tactic_id: int = slot.get("tactic", Player.AiTactic.BALANCED)
			var tactic_name: String = _t(TACTIC_NAMES.get(tactic_id, "ai"))
			var persona: String = str(slot.get("persona", ""))
			if tactic_id == Player.AiTactic.LLM:
				tactic_name += ": %s" % (persona.capitalize() if not persona.is_empty() else "Auto")
			lines.append("• Slot %d: %s – %s" % [idx + 1, _t("ai"), tactic_name])
		elif slot.get("claimed", false):
			var name_str: String = slot.get("player_name", "?")
			var suffix = " (host)" if idx == 0 else ""
			lines.append("• %s%s" % [name_str, suffix])
		else:
			lines.append("• " + _t("mp_slot_waiting") % (idx + 1))
	player_list_label.text = "\n".join(lines)


func _disconnect_client() -> void:
	if _client:
		_client.disconnect_from_server()
	_cleanup_client()


func _cleanup_client() -> void:
	if _client:
		_client.queue_free()
		_client = null
	_player_id = -1
	_game_code = ""
	_pending_join_code = ""
	_pending_load_code = ""
	_rejoin_code = ""
	_rejoin_token_queue.clear()
	_server_reachable = false
	_has_tried_load_game_fallback = false
	_slots.clear()
	_lobby_chat_lines.clear()
	lobby_chat_log.text = ""


# ── FUT-01 Phase 2: Resume saved multiplayer game ─────────────────────────────

## Called when a reconnect to a running game succeeds and the server sends
## game_state_update (not game_started).  Transitions the lobby to the game
## view exactly like _on_game_started, but pre-loads the received state into
## the backend so main.gd can read it via get_game_state() immediately.
func _on_game_state_updated_for_reconnect(state: Dictionary) -> void:
	if _client == null:
		return  # Already transitioned via _on_game_started; ignore
	_client.game_state_updated.disconnect(_on_game_state_updated_for_reconnect)
	remove_child(_client)
	get_parent().add_child(_client)
	# Use the authoritative player_id embedded in the state by the server.
	# This is the ground truth even if the locally cached _player_id was wrong
	# (e.g. a wrong token was tried first and the token queue corrected it).
	var actual_player_id: int = state.get("for_player", _player_id)
	var backend = NetworkGameBackend.new(_client, actual_player_id)
	backend.game_code = _game_code
	backend.load_initial_state(state)
	_client = null
	visible = false
	game_ready.emit(backend, actual_player_id)


## Server error during rejoin: try next queued token, or fall back to load_game.
func _on_rejoin_server_error(message: String) -> void:
	if message in ["token not found", "already connected"]:
		# "token not found": this token is invalid — try the next one.
		# "already connected": this player slot is occupied by another window on the same
		# machine (shared token file); try the next token which may belong to a free slot.
		_try_next_rejoin_token()
	else:
		_on_server_error(message)



## Connect to the server and send a load_game request for the given game code.
func _connect_and_load(game_code: String) -> void:
	_pending_load_code = game_code
	connecting_label.text = _t("mp_connecting_server")
	_show_panel(LobbyState.CONNECTING)

	_client = NetworkClient.new()
	add_child(_client)
	_client.connected_to_server.connect(_on_connected_for_load.bind(game_code))
	_client.connection_failed.connect(_on_connection_failed)
	_client.disconnected_from_server.connect(_on_disconnected)
	_client.game_loaded.connect(_on_game_loaded)
	_client.game_started.connect(_on_game_started)
	_client.game_state_updated.connect(_on_game_state_updated_for_reconnect)
	_client.server_error.connect(_on_server_error)
	_client.chat_message_received.connect(_on_lobby_chat_message)

	var url = _build_server_url()
	_client.connect_to_server(url)


func _on_connected_for_load(game_code: String) -> void:
	_server_reachable = true
	connecting_label.text = _t("connected_loading")
	_client.send_load_game(game_code)


## Called when the server confirms the game was loaded from save.
## Build the token queue and start trying tokens (same flow as join→reconnect fallback).
func _on_game_loaded(game_code: String) -> void:
	var token_map = _load_mp_token(game_code)
	if token_map.is_empty():
		_show_panel(LobbyState.CONNECT)
		connect_status_label.text = _t("mp_no_credentials") % game_code
		_disconnect_client()
		return
	_rejoin_token_queue.clear()
	for pid_str in token_map:
		_rejoin_token_queue.append({"player_id": int(pid_str), "token": token_map[pid_str]})
	_rejoin_token_queue.sort_custom(func(a, b): return a["player_id"] < b["player_id"])
	_rejoin_code = game_code
	_client.server_error.disconnect(_on_server_error)
	_client.server_error.connect(_on_rejoin_server_error)
	_try_next_rejoin_token()
	# Server will respond with game_started (first reconnect to resumed session)


## Both server-dependent lists need refreshing on any address/scheme change (typing, the Secure
## toggle, or "Use Public Server") — the saved-games list is filtered by the current server, and an
## already-open Browse panel would otherwise keep showing results from the address it was opened
## against instead of the new one.
func _refresh_server_dependent_lists() -> void:
	if _state == LobbyState.CONNECT:
		_populate_saved_games_list()
	if browse_content.visible:
		_request_game_list()


# ── Saved games list ───────────────────────────────────────────────────────────

## Populate the saved-games section from the local token cache.
## Only shows entries whose stored server URL matches the current server field.
## Each entry is a button that immediately starts the resume flow.
func _populate_saved_games_list() -> void:
	for child in saved_games_list.get_children():
		child.queue_free()

	var current_server = _build_server_url()
	var all_tokens = _read_token_file()
	var valid: Array = []  # [{code, token_map}]
	for code in all_tokens:
		var entry = all_tokens[code]
		if not (entry is Dictionary) or entry.has("token"):
			continue  # skip invalid / very old format
		var token_map: Dictionary
		var entry_server: String
		if entry.has("tokens"):
			token_map = entry["tokens"]
			entry_server = entry.get("server", "")
		else:
			token_map = entry          # old flat format, no server stored
			entry_server = ""
		if token_map.is_empty():
			continue
		# Filter: only show entries for the current server.
		# Old entries without a stored server are always shown (no server to compare).
		if not entry_server.is_empty() and entry_server != current_server:
			continue
		valid.append({"code": code, "token_map": token_map})

	saved_games_section.visible = not valid.is_empty()
	for item in valid:
		var code: String = item["code"]
		var token_map: Dictionary = item["token_map"]
		var player_ids: Array = []
		for pid_str in token_map:
			player_ids.append(int(pid_str) + 1)  # display as 1-based
		player_ids.sort()
		var player_str = ", ".join(player_ids.map(func(n): return "P%d" % n))

		var btn = Button.new()
		btn.text = "%s  (%s)" % [code, player_str]
		btn.custom_minimum_size = Vector2(0, 36)
		btn.add_theme_font_size_override("font_size", 20)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(func():
			_connect_and_load(code)
		)
		saved_games_list.add_child(btn)


# ── FUT-06: Game Options helpers ───────────────────────────────────────────────

func _opt_btn(btn: Button, selected: bool) -> void:
	btn.button_pressed = selected
	btn.modulate = Color(0, 1, 1) if selected else Color(1, 1, 1)


func _mp_select_galaxy(size: String) -> void:
	_mp_galaxy_size = size
	_opt_btn(mp_galaxy_s_btn, size == "small")
	_opt_btn(mp_galaxy_m_btn, size == "medium")
	_opt_btn(mp_galaxy_l_btn, size == "large")


func _mp_select_combat(mode: String) -> void:
	_mp_combat_balance = mode
	_opt_btn(mp_combat_a_btn, mode == "aggressive")
	_opt_btn(mp_combat_s_btn, mode == "standard")
	_opt_btn(mp_combat_d_btn, mode == "defensive")


func _mp_select_fow(enabled: bool) -> void:
	_mp_fow_enabled = enabled
	_opt_btn(mp_fow_on_btn,  enabled)
	_opt_btn(mp_fow_off_btn, not enabled)
	_mp_sync_preset_selector()


func _mp_select_rebels(enabled: bool) -> void:
	_mp_rebels_enabled = enabled
	_opt_btn(mp_rebels_on_btn,  enabled)
	_opt_btn(mp_rebels_off_btn, not enabled)
	_mp_sync_preset_selector()


func _mp_select_marauders(enabled: bool) -> void:
	_mp_marauders_enabled = enabled
	_opt_btn(mp_marauders_on_btn,  enabled)
	_opt_btn(mp_marauders_off_btn, not enabled)
	_mp_sync_preset_selector()


func _mp_select_contested(enabled: bool) -> void:
	_mp_contested_enabled = enabled
	_opt_btn(mp_contested_on_btn,  enabled)
	_opt_btn(mp_contested_off_btn, not enabled)
	_mp_sync_preset_selector()


func _mp_select_allied_victory(enabled: bool) -> void:
	_mp_allied_victory = enabled
	_opt_btn(mp_allied_victory_on_btn,  enabled)
	_opt_btn(mp_allied_victory_off_btn, not enabled)
	_mp_sync_preset_selector()


func _mp_select_diplomacy(enabled: bool) -> void:
	_mp_diplomacy_enabled = enabled
	_opt_btn(mp_diplomacy_on_btn,  enabled)
	_opt_btn(mp_diplomacy_off_btn, not enabled)
	_mp_sync_preset_selector()


func _mp_select_stations(enabled: bool) -> void:
	_mp_stations_enabled = enabled
	_opt_btn(mp_stations_on_btn,  enabled)
	_opt_btn(mp_stations_off_btn, not enabled)
	_mp_sync_preset_selector()


func _mp_select_shields(enabled: bool) -> void:
	_mp_shields_enabled = enabled
	_opt_btn(mp_shields_on_btn,  enabled)
	_opt_btn(mp_shields_off_btn, not enabled)
	_mp_sync_preset_selector()


func _mp_select_raid(enabled: bool) -> void:
	_mp_raid_enabled = enabled
	_opt_btn(mp_raid_on_btn,  enabled)
	_opt_btn(mp_raid_off_btn, not enabled)
	_mp_sync_preset_selector()


func _mp_select_patrols(enabled: bool) -> void:
	_mp_patrols_enabled = enabled
	_opt_btn(mp_patrols_on_btn,  enabled)
	_opt_btn(mp_patrols_off_btn, not enabled)
	_mp_sync_preset_selector()


func _mp_select_intercept(enabled: bool) -> void:
	_mp_intercept_enabled = enabled
	_opt_btn(mp_intercept_on_btn,  enabled)
	_opt_btn(mp_intercept_off_btn, not enabled)
	_mp_sync_preset_selector()


func _mp_select_carriers(enabled: bool) -> void:
	_mp_carriers_enabled = enabled
	_opt_btn(mp_carriers_on_btn,  enabled)
	_opt_btn(mp_carriers_off_btn, not enabled)
	_mp_sync_preset_selector()


func _mp_apply_preset(preset: String) -> void:
	var r: Ruleset
	match preset:
		"full": r = Ruleset.preset_full()
		"ai_friendly": r = Ruleset.preset_ai_friendly()
		"classic": r = Ruleset.preset_classic()
		_: return  # "custom" is display-only
	_mp_select_fow(r.fow)
	_mp_select_rebels(r.rebellion)
	_mp_select_marauders(r.marauders)
	_mp_select_contested(r.contested)
	_mp_select_diplomacy(r.diplomacy)
	_mp_select_allied_victory(r.allied_victory)
	_mp_select_stations(r.stations)
	_mp_select_intercept(r.intercept)
	_mp_select_carriers(r.carriers)
	_mp_select_shields(r.shields)
	_mp_select_raid(r.raid_mode)
	_mp_select_patrols(r.patrols)
	_mp_sync_preset_selector()


func _mp_current_ruleset() -> Ruleset:
	var r := Ruleset.new()
	r.fow = _mp_fow_enabled
	r.rebellion = _mp_rebels_enabled
	r.marauders = _mp_marauders_enabled
	r.contested = _mp_contested_enabled
	r.allied_victory = _mp_allied_victory
	r.diplomacy = _mp_diplomacy_enabled
	r.stations = _mp_stations_enabled
	r.shields = _mp_shields_enabled
	r.raid_mode = _mp_raid_enabled
	r.patrols = _mp_patrols_enabled
	r.intercept = _mp_intercept_enabled
	r.carriers = _mp_carriers_enabled
	r.normalize()
	return r


func _mp_sync_preset_selector() -> void:
	if mp_preset_option == null or mp_preset_option.item_count == 0:
		return
	var cur: Dictionary = _mp_current_ruleset().to_dict()
	var match_meta := "custom"
	if cur == Ruleset.preset_full().to_dict():
		match_meta = "full"
	elif cur == Ruleset.preset_ai_friendly().to_dict():
		match_meta = "ai_friendly"
	elif cur == Ruleset.preset_classic().to_dict():
		match_meta = "classic"
	for i in range(mp_preset_option.item_count):
		if str(mp_preset_option.get_item_metadata(i)) == match_meta:
			mp_preset_option.selected = i
			return


func _mp_refresh_preset_labels() -> void:
	if mp_preset_option == null:
		return
	var label_for := {"full": "preset_full", "ai_friendly": "preset_ai_friendly", "classic": "preset_classic", "custom": "preset_custom"}
	for i in range(mp_preset_option.item_count):
		var meta := str(mp_preset_option.get_item_metadata(i))
		if label_for.has(meta):
			mp_preset_option.set_item_text(i, _t(label_for[meta]))


func _mp_select_victory(mode: String) -> void:
	_mp_victory_condition = mode
	_opt_btn(mp_victory_conq_btn, mode == "conquest")
	_opt_btn(mp_victory_d75_btn,  mode == "dom75")
	_opt_btn(mp_victory_d60_btn,  mode == "dom60")


func _mp_select_slow(enabled: bool) -> void:
	_mp_slow_mode = enabled
	_opt_btn(mp_slow_on_btn,  enabled)
	_opt_btn(mp_slow_off_btn, not enabled)
	mp_slow_options.visible = enabled


func _mp_select_public(enabled: bool) -> void:
	_mp_public = enabled
	_opt_btn(mp_public_on_btn,  enabled)
	_opt_btn(mp_public_off_btn, not enabled)


# ── Settings persistence ───────────────────────────────────────────────────────

const _SETTINGS_FILE := "user://settings.cfg"

func _save_mp_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(_SETTINGS_FILE)
	cfg.set_value("mp", "galaxy_size",          _mp_galaxy_size)
	cfg.set_value("mp", "combat_balance",        _mp_combat_balance)
	cfg.set_value("mp", "fow_enabled",           _mp_fow_enabled)
	cfg.set_value("mp", "rebels_enabled",        _mp_rebels_enabled)
	cfg.set_value("mp", "marauders_enabled",       _mp_marauders_enabled)
	cfg.set_value("mp", "contested_enabled",     _mp_contested_enabled)
	cfg.set_value("mp", "allied_victory",        _mp_allied_victory)
	cfg.set_value("mp", "diplomacy_enabled", _mp_diplomacy_enabled)
	cfg.set_value("mp", "stations_enabled", _mp_stations_enabled)
	cfg.set_value("mp", "shields_enabled", _mp_shields_enabled)
	cfg.set_value("mp", "raid_enabled", _mp_raid_enabled)
	cfg.set_value("mp", "patrols_enabled", _mp_patrols_enabled)
	cfg.set_value("mp", "intercept_enabled", _mp_intercept_enabled)
	cfg.set_value("mp", "carriers_enabled", _mp_carriers_enabled)
	cfg.set_value("mp", "victory",               _mp_victory_condition)
	cfg.set_value("mp", "slow_mode",             _mp_slow_mode)
	cfg.set_value("mp", "slow_turn_hour",        _mp_slow_turn_hour)
	cfg.set_value("mp", "slow_ai_takeover_hours", _mp_slow_ai_takeover_hours)
	cfg.set_value("mp", "public",                _mp_public)
	cfg.set_value("mp", "seed", _mp_seed_input.text.strip_edges() if _mp_seed_input else "")
	cfg.set_value("mp", "server_address", server_ip_input.text.strip_edges())
	# #59: the player name was the one connect field that did NOT survive a restart, so every
	# reconnect came back under the generic default ("Player 2") instead of the name the slot
	# already had, silently renaming that player mid-game.
	cfg.set_value("mp", "player_name", player_name_input.text.strip_edges())
	cfg.save(_SETTINGS_FILE)


func _load_mp_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_SETTINGS_FILE) != OK:
		return
	_mp_select_galaxy(cfg.get_value("mp", "galaxy_size", _mp_galaxy_size))
	_mp_select_combat(cfg.get_value("mp", "combat_balance", _mp_combat_balance))
	_mp_select_fow(cfg.get_value("mp", "fow_enabled", _mp_fow_enabled))
	_mp_select_rebels(cfg.get_value("mp", "rebels_enabled", _mp_rebels_enabled))
	_mp_select_marauders(cfg.get_value("mp", "marauders_enabled", cfg.get_value("mp", "raiders_enabled", _mp_marauders_enabled)))
	_mp_select_contested(cfg.get_value("mp", "contested_enabled", _mp_contested_enabled))
	_mp_select_allied_victory(cfg.get_value("mp", "allied_victory", _mp_allied_victory))
	_mp_select_diplomacy(cfg.get_value("mp", "diplomacy_enabled", _mp_diplomacy_enabled))
	_mp_select_stations(cfg.get_value("mp", "stations_enabled", _mp_stations_enabled))
	_mp_select_shields(cfg.get_value("mp", "shields_enabled", _mp_shields_enabled))
	_mp_select_raid(cfg.get_value("mp", "raid_enabled", _mp_raid_enabled))
	_mp_select_patrols(cfg.get_value("mp", "patrols_enabled", _mp_patrols_enabled))
	_mp_select_intercept(cfg.get_value("mp", "intercept_enabled", _mp_intercept_enabled))
	_mp_select_carriers(cfg.get_value("mp", "carriers_enabled", _mp_carriers_enabled))
	_mp_sync_preset_selector()
	_mp_select_victory(cfg.get_value("mp", "victory", _mp_victory_condition))
	_mp_select_slow(cfg.get_value("mp", "slow_mode", _mp_slow_mode))
	_mp_select_public(cfg.get_value("mp", "public", _mp_public))
	var hour: int = cfg.get_value("mp", "slow_turn_hour", _mp_slow_turn_hour)
	_mp_slow_turn_hour = hour
	var idx_h := mp_slow_hour_opt.get_item_index(hour)
	if idx_h >= 0:
		mp_slow_hour_opt.selected = idx_h
	var takeover: int = cfg.get_value("mp", "slow_ai_takeover_hours", _mp_slow_ai_takeover_hours)
	_mp_slow_ai_takeover_hours = takeover
	var idx_t := mp_slow_takeover_opt.get_item_index(takeover)
	if idx_t >= 0:
		mp_slow_takeover_opt.selected = idx_t
	if _mp_seed_input:
		_mp_seed_input.text = str(cfg.get_value("mp", "seed", ""))
	# Remember the last-used server address across screen switches / restarts (falls back to the
	# _ready() default of ws(s)://127.0.0.1:7778 the first time, when nothing is saved yet).
	var saved_addr: String = str(cfg.get_value("mp", "server_address", ""))
	if not saved_addr.is_empty():
		server_ip_input.text = saved_addr
		_on_server_ip_changed(saved_addr)  # sync the secure checkbox to the restored scheme
	var saved_name: String = str(cfg.get_value("mp", "player_name", ""))
	if not saved_name.is_empty() and player_name_input.text.strip_edges().is_empty():
		player_name_input.text = saved_name


# ── FUT-25: Game browser ───────────────────────────────────────────────────────

func _on_browse_toggled() -> void:
	browse_content.visible = not browse_content.visible
	if browse_content.visible:
		_request_game_list()


func _on_browse_refresh_pressed() -> void:
	var now := Time.get_unix_time_from_system()
	if now - _browse_last_request < 1.0:
		return
	_request_game_list()


func _request_game_list() -> void:
	_browse_last_request = Time.get_unix_time_from_system()
	browse_status_label.text = _t("mp_fetching")
	for child in browse_games_list.get_children():
		child.queue_free()
	if _browse_client:
		_browse_client.queue_free()
		_browse_client = null
	_browse_client = NetworkClient.new()
	add_child(_browse_client)
	_browse_client.connected_to_server.connect(func(): _browse_client.send_list_games())
	_browse_client.game_list_received.connect(_on_game_list_received)
	_browse_client.connection_failed.connect(func():
		browse_status_label.text = _t("mp_server_unreachable")
		_cleanup_browse_client())
	_browse_client.server_error.connect(func(_msg):
		browse_status_label.text = _t("mp_server_error")
		_cleanup_browse_client())
	_browse_client.game_list_received.connect(func(_g): _cleanup_browse_client(), CONNECT_ONE_SHOT)
	_browse_client.connect_to_server(_build_server_url())


func _on_game_list_received(games: Array) -> void:
	for child in browse_games_list.get_children():
		child.queue_free()
	if games.is_empty():
		browse_status_label.text = _t("mp_no_games")
		return
	browse_status_label.text = _t("mp_games_found") % games.size()
	for game in games:
		browse_games_list.add_child(_build_browse_entry(game))


func _build_browse_entry(game: Dictionary) -> Control:
	var joinable: bool = game.get("open_human_slots", 0) > 0
	var panel := PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)

	# ── Header row ──────────────────────────────────────────────────────────────
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	var code_lbl := Label.new()
	code_lbl.text = game.get("game_code", "????")
	code_lbl.modulate = Color(0, 1, 1) if joinable else Color(1, 1, 1)
	code_lbl.add_theme_font_size_override("font_size", 22)
	header.add_child(code_lbl)

	if game.get("password_protected", false):
		var pw_lbl := Label.new()
		pw_lbl.text = "[pw]"
		pw_lbl.add_theme_color_override("font_color", Color(1, 0.8, 0.2))
		header.add_child(pw_lbl)

	if game.get("slow_mode", false):
		var slow_lbl := Label.new()
		slow_lbl.text = _t("mp_slow_tag")
		slow_lbl.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
		header.add_child(slow_lbl)

	var state_str: String = _t("mp_lobby_state") if game.get("state", "") == "lobby" else _t("mp_in_progress")
	var state_lbl := Label.new()
	state_lbl.text = state_str
	state_lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	header.add_child(state_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND
	header.add_child(spacer)

	var slots_lbl := Label.new()
	var total: int = game.get("total_human_slots", 0)
	var open: int  = game.get("open_human_slots", 0)
	slots_lbl.text = _t("mp_players_fmt") % [total - open, total]
	slots_lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	header.add_child(slots_lbl)

	var join_btn_e := Button.new()
	join_btn_e.text = _t("mp_join_btn")
	join_btn_e.custom_minimum_size = Vector2(80, 32)
	if joinable:
		join_btn_e.modulate = Color(1, 1, 1)
		join_btn_e.pressed.connect(func():
			game_code_input.text = game.get("game_code", "")
			if game.get("password_protected", false):
				password_input.grab_focus()
			else:
				_on_join_pressed())
	else:
		join_btn_e.modulate = Color(0.45, 0.45, 0.45)
		join_btn_e.disabled = true
	header.add_child(join_btn_e)

	# ── Player names row ─────────────────────────────────────────────────────────
	var players: Array = game.get("players", [])
	var players_lbl := Label.new()
	players_lbl.text = _t("mp_players_list") % (", ".join(players) if not players.is_empty() else "—")
	players_lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	players_lbl.add_theme_font_size_override("font_size", 18)
	vbox.add_child(players_lbl)

	# ── Settings row ─────────────────────────────────────────────────────────────
	var galaxy_map := {"small": _t("small"), "medium": _t("medium"), "large": _t("large")}
	var balance_map := {"aggressive": _t("aggressive"), "standard": _t("standard"), "defensive": _t("defensive")}
	var victory_map := {"conquest": _t("conquest"), "dom75": "Dom 75%", "dom60": "Dom 60%"}
	var galaxy_str: String  = galaxy_map.get(game.get("galaxy_size", ""), game.get("galaxy_size", "?"))
	var balance_str: String = balance_map.get(game.get("combat_balance", ""), game.get("combat_balance", "?"))
	var fow_str: String     = _t("fow_on") if game.get("fow", true) else _t("fow_off")
	var victory_str: String = victory_map.get(game.get("victory", ""), game.get("victory", "?"))
	var settings_lbl := Label.new()
	settings_lbl.text = _t("mp_galaxy_info") % [galaxy_str, balance_str, fow_str, victory_str]
	settings_lbl.add_theme_color_override("font_color", Color(0.55, 0.55, 0.55))
	settings_lbl.add_theme_font_size_override("font_size", 18)
	vbox.add_child(settings_lbl)

	return panel


func _cleanup_browse_client() -> void:
	if _browse_client:
		_browse_client.queue_free()
		_browse_client = null


# ── Token persistence helpers ──────────────────────────────────────────────────

const _TOKEN_FILE = "user://mp_tokens.json"


## Save {game_code → {server, tokens: {player_id_str → token}}} to the local token file.
## Migrates old flat {player_id_str: token} entries on write.
func _persist_mp_token(game_code: String, player_id: int, token: String) -> void:
	var all_tokens: Dictionary = _read_token_file()
	var entry = all_tokens.get(game_code, {})
	var new_entry: Dictionary
	if entry.has("tokens"):
		new_entry = entry.duplicate(true)
	elif entry.has("token"):
		new_entry = {}  # very old single-token format — discard
	else:
		# Old flat {pid_str: token} format — migrate
		new_entry = {"tokens": entry.duplicate()}
	new_entry["server"] = _build_server_url()
	if not new_entry.has("tokens"):
		new_entry["tokens"] = {}
	new_entry["tokens"][str(player_id)] = token
	all_tokens[game_code] = new_entry
	var f = FileAccess.open(_TOKEN_FILE, FileAccess.WRITE)
	if f == null:
		push_warning("MultiplayerLobby: could not write token file")
		return
	f.store_string(JSON.stringify(all_tokens))
	_sync_web_fs()


## Remove all token entries for a game code (game finished or save gone).
func _remove_mp_token(code: String) -> void:
	var all_tokens = _read_token_file()
	if all_tokens.erase(code):
		var f = FileAccess.open(_TOKEN_FILE, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(all_tokens))
			_sync_web_fs()


## Load token map for a game code. Returns {player_id_str: token} or {} if not found.
func _load_mp_token(game_code: String) -> Dictionary:
	var all_tokens = _read_token_file()
	var entry = all_tokens.get(game_code, {})
	if entry.has("token"):    # very old single-token format
		return {}
	if entry.has("tokens"):   # current format {server, tokens}
		return entry["tokens"]
	return entry              # old flat {pid_str: token} format


func _read_token_file() -> Dictionary:
	if not FileAccess.file_exists(_TOKEN_FILE):
		return {}
	var f = FileAccess.open(_TOKEN_FILE, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return parsed
	return {}


## Flush Emscripten's virtual FS to IndexedDB so tokens survive a page reload.
## No-op on all non-Web platforms.
## Godot 4 web exports sync automatically; the manual call is a best-effort
## fallback and silently ignored if FS is not exported by the build.
func _sync_web_fs() -> void:
	if OS.get_name() == "Web":
		JavaScriptBridge.eval("(function(){ var d=Object.getOwnPropertyDescriptor(Module,'FS'); if(d&&d.get) return; var fs=Module['FS']; if(fs&&fs.syncfs) fs.syncfs(false,function(err){if(err)console.error('FS sync failed:',err);}); })();")


## ── Touch UI scaling (FUT-23 Phase 5, AN-10, AN-14) ────────────────────────

func _apply_touch_ui_scaling() -> void:
	var dpi: float  = DisplayServer.screen_get_dpi()
	var s: float    = clampf(dpi / 160.0, 1.0, 3.0)
	var min_t: float = 48.0 * s
	_scale_lobby_tree(_root_panel, s, min_t)
	_resize_lobby_after_scale.call_deferred()

## Wait two frames so layout engine processes scaled min-sizes, then cap
## the inner ScrollContainer height so the Panel never exceeds the viewport.
func _resize_lobby_after_scale() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var scroll: ScrollContainer = $Background/Center/Panel/Scroll
	var vbox: VBoxContainer = $Background/Center/Panel/Scroll/MarginContainer/VBox
	var margins := 48.0  # 24px top + 24px bottom
	var content_h := vbox.get_combined_minimum_size().y + margins
	var vp_h := get_viewport().get_visible_rect().size.y
	scroll.custom_minimum_size.y = minf(content_h, vp_h - 40.0)

func _scale_lobby_tree(root: Node, s: float, min_t: float) -> void:
	for node in _lobby_all_children(root):
		if node is OptionButton:
			var fs: int = node.get_theme_font_size("font_size")
			if fs > 0:
				node.add_theme_font_size_override("font_size", int(fs * s))
				node.get_popup().add_theme_font_size_override("font_size", int(fs * s))
			node.custom_minimum_size = Vector2(
				maxf(node.custom_minimum_size.x, min_t),
				maxf(node.custom_minimum_size.y, min_t))
		elif node is Button or node is CheckBox:
			var fs: int = node.get_theme_font_size("font_size")
			if fs > 0:
				node.add_theme_font_size_override("font_size", int(fs * s))
			node.custom_minimum_size = Vector2(
				maxf(node.custom_minimum_size.x, min_t),
				maxf(node.custom_minimum_size.y, min_t))
		elif node is LineEdit:
			var fs: int = node.get_theme_font_size("font_size")
			if fs > 0:
				node.add_theme_font_size_override("font_size", int(fs * s))
			node.custom_minimum_size.y = maxf(node.custom_minimum_size.y, min_t)
			node.virtual_keyboard_enabled = true
		elif node is Label:
			var fs: int = node.get_theme_font_size("font_size")
			if fs > 0:
				node.add_theme_font_size_override("font_size", int(fs * s))
		elif node is HSlider or node is VSlider:
			node.custom_minimum_size.y = maxf(node.custom_minimum_size.y, 44.0 * s)

func _lobby_all_children(root: Node) -> Array:
	var result: Array = []
	for child in root.get_children():
		result.append(child)
		result.append_array(_lobby_all_children(child))
	return result
