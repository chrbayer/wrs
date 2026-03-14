extends Node2D

## Main game controller

signal turn_ended
signal game_over(winner_id: int)

# Game configuration
var player_count: int = 2
var system_count: int = 20
var current_turn: int = 1
var current_player: int = 0

# Game settings (FUT-06)
var game_galaxy_size: String = "medium"
var game_defender_bonus: float = Combat.DEFENDER_BONUS
var game_fow_enabled: bool = true
var game_victory_condition: String = "conquest"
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

# Game state
var players: Array[Player] = []
var systems: Array[StarSystem] = []
var fleets_in_transit: Array[Fleet] = []
var selected_system: StarSystem = null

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
@onready var action_close_btn: Button = $HUD/ActionPanel/VBox/CloseBtn

# Patrol overlay (drawn above stars, z_index=5)
@onready var _patrol_overlay: Node2D = $MapContainer/PatrolOverlay
# Blip overlay (drawn above patrol elements, z_index=10)
@onready var _blip_overlay: Node2D = $MapContainer/BlipOverlay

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
@onready var station_close_btn: Button = $HUD/StationActionPanel/VBox/CloseBtn
@onready var station_title_label: Label = $HUD/StationActionPanel/VBox/TitleLabel

# Player transition screen (in separate CanvasLayer to avoid rendering issues)
@onready var transition_screen: Control = $TransitionLayer/TransitionScreen
@onready var transition_label: Label = $TransitionLayer/TransitionScreen/TransitionLabel
@onready var continue_button: Button = $TransitionLayer/TransitionScreen/ContinueButton

# Setup screen
@onready var setup_screen: Panel = $HUD/SetupScreen
@onready var player_count_option: OptionButton = $HUD/SetupScreen/Scroll/VBox/PlayerCountOption
@onready var player_config_container: VBoxContainer = $HUD/SetupScreen/Scroll/VBox/PlayerConfigContainer
@onready var start_game_button: Button = $HUD/SetupScreen/Scroll/VBox/StartGameButton

# Game Options buttons (FUT-06)
@onready var galaxy_s_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/GalaxyRow/GalaxySBtn
@onready var galaxy_m_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/GalaxyRow/GalaxyMBtn
@onready var galaxy_l_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/GalaxyRow/GalaxyLBtn
@onready var combat_a_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/CombatRow/CombatABtn
@onready var combat_s_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/CombatRow/CombatSBtn
@onready var combat_d_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/CombatRow/CombatDBtn
@onready var fow_on_btn:   Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/FowRow/FowOnBtn
@onready var fow_off_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/FowRow/FowOffBtn
@onready var victory_conq_btn: Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/VictoryRow/VictoryConqBtn
@onready var victory_d75_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/VictoryRow/VictoryD75Btn
@onready var victory_d60_btn:  Button = $HUD/SetupScreen/Scroll/VBox/GameOptions/VictoryRow/VictoryD60Btn
@onready var multiplayer_button: Button = $HUD/SetupScreen/Scroll/VBox/MultiplayerButton
@onready var load_game_button: Button = $HUD/SetupScreen/Scroll/VBox/LoadGameButton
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
@onready var help_screen: Panel = $HUD/HelpScreen
@onready var help_title_label: Label = $HUD/HelpScreen/VBox/TitleLabel
@onready var help_chapter_list: VBoxContainer = $HUD/HelpScreen/VBox/ContentHBox/ChapterScroll/ChapterList
@onready var help_text_label: Label = $HUD/HelpScreen/VBox/ContentHBox/ContentScroll/HelpTextLabel
@onready var close_help_button: Button = $HUD/HelpScreen/VBox/CloseHelpButton
@onready var help_button: Button = $HUD/TopBar/HelpButton
@onready var quit_game_button: Button = $HUD/TopBar/QuitGameButton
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

# Send fleet state
var send_source_system: StarSystem = null
var send_target_system: StarSystem = null
var show_fleet_arrow: bool = false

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
# Intercept markers that persist until their associated combat report is dismissed
var _pending_intercept_markers: Array = []  # [{pos, owner_id}]

# Destroyed station tombstones for loss reports (station_id -> {name, position})
var destroyed_stations: Dictionary = {}

# Fog of war memory (player_id -> {system_id -> {owner_id, fighter_count, bomber_count, battery_count, has_batteries}})
var system_memory: Dictionary = {}

# Remember last setup for restart
var last_setup_player_count: int = 0
var last_setup_configs: Array = []  # [{is_ai, tactic}, ...]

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
var shield_line_memory: Dictionary = {} # player_id -> Array of {system_a, system_b, owner_id}

# Space stations (FUT-20)
const STATION_ID_OFFSET: int = 1000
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

# Radar blip memory (FUT-05): fleet_key -> {pos: Vector2, turn: int, size_hint: String, owner_id: int}
var _fleet_blip_memory: Dictionary = {}
# Server-side multi-player blip memory (FUT-05 Phase 3): player_id -> {fleet_key -> entry}
var _mp_blip_memory: Dictionary = {}
var _blip_tooltip_active: bool = false
var _blip_draw_happened: bool = true  # True until first apply; reset after each apply, set by _draw()


# Save / Load system (FUT-01)
const SAVE_SLOTS: Array[String] = ["autosave", "slot_1", "slot_2", "slot_3", "slot_4", "slot_5"]
const SAVE_SLOT_NAMES: Array[String] = ["Auto-Save", "Slot 1", "Slot 2", "Slot 3", "Slot 4", "Slot 5"]
var _save_load_panel: Panel = null
var _save_load_title: Label = null
var _save_slot_buttons: Array[Button] = []
var _save_load_mode: String = ""  # "save" or "load"
var _quit_pending: bool = false   # true when save panel was opened from quit dialog
var _quit_abort_mode: bool = false # true = abort to setup, false = quit application
var _quit_confirm_panel: Panel = null
var _quit_save_btn: Button = null
var _quit_nosave_btn: Button = null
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
var order_pending_source_id: int = -1
var selected_order_idx: int = -1       # Selected order arrow on map (-1=none)
var hovered_order_idx: int = -1        # Hovered order arrow on map (-1=none)
var order_editing_idx: int = -1        # Index of order being edited in config panel (-1=new)
var order_split_send: bool = true      # Split send toggle state (default: on)

# ── Touch input (FUT-23) ────────────────────────────────────────────────────
var _touch_mode: bool = false          # True when touchscreen detected
var _touch_ui_scaled: bool = false     # True after _apply_touch_ui_scaling() ran once
var _name_dialog_target: LineEdit = null  # Target LineEdit for touch name-entry overlay
var _touch_handler: TouchHandler = null  # Gesture state machine (Phase 2+)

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
var help_language: String = "de"
var _help_selected_chapter: String = ""

const HELP_CHAPTERS_DE: Dictionary = {
	"Ziel & Sieg": """Erobere Sternsysteme und vernichte alle feindlichen Flotten. Der letzte Spieler mit Systemen gewinnt.

Siegbedingungen (wählbar im Setup):
• Conquest — letzter Spieler mit mindestens einem System gewinnt
• 75% Dominanz — wer 75 % aller Systeme kontrolliert, gewinnt sofort
• 60% Dominanz — wer 60 % aller Systeme kontrolliert, gewinnt sofort""",

	"Spieler & KI": """Im Setup-Bildschirm kannst du pro Spielerslot zwischen Mensch und KI wählen.

KI-Taktiken:
• Aggressive — greift früh und aggressiv an
• Balanced — ausgewogene Strategie (Standard)
• Fortress — baut viele Batterien und Schildlinien, defensiv
• Economy — priorisiert Produktionsupgrades
• Expander — expandiert zuerst zu neutralen Systemen

Mehrere menschliche Spieler am selben Gerät: Hotseat-Modus (s.u.).""",

	"Hotseat": """Wenn mehrere Slots auf "Human" gestellt sind und kein Netzwerkspiel läuft, spielen alle Spieler nacheinander am selben Gerät.

• Nach jedem Zug erscheint der Übergabe-Bildschirm ("Player X's Turn")
• Der nächste Spieler drückt "Continue" — der vorherige sieht nichts mehr
• Das rote X im Übergabe-Bildschirm bricht das Spiel ab und kehrt zum Hauptmenü zurück""",

	"Speichern & Laden": """• "Save"-Button (Topzeile): Spielstand in einen von mehreren Slots speichern
• "Load Game" im Hauptmenü: gespeichertes Spiel auswählen und laden
• Beim Spielabbruch (rotes X) wird gefragt, ob vorher gespeichert werden soll
• Im Browser (Webversion): Speichern und Laden funktioniert (Daten werden im IndexedDB des Browsers abgelegt). Die Stände sind browserspezifisch und gehen verloren, wenn der Browser-Cache geleert wird.""",

	"Sternsysteme": """Jedes Sternsystem produziert pro Runde Schiffe. Die Produktionsrate (1–8) kann mit "Upgrade Production" erhöht werden — das dauert so viele Runden wie die aktuelle Rate.

Produktionsmodi (Doppelklick auf eigenes System):
• Produce Fighters — Standard-Jäger produzieren
• Produce Bombers — Bomber produzieren (halbe Rate)
• Upgrade Production — Produktionsrate erhöhen
• Build Battery — Verteidigungsbatterie bauen (max 5)

Eroberte Systeme verlieren 1 Produktionsstufe.

Neutrale Systeme: Fahre mit der Maus über ein neutrales System (oder tippe es an), um seine potenzielle Produktionskapazität zu sehen.""",

	"Schiffstypen": """Fighter (Jäger):
• Schnell (150 Pixel/Runde)
• Standard-Angriff und Verteidigung
• Moral sinkt nach 2 Runden Reisezeit (-0.2/Runde, min 0.5x)

Bomber:
• Langsam (75 Pixel/Runde, halb so schnell)
• Starker Angriff (1.5x), schwache Verteidigung (0.67x)
• Zerstören feindliche Produktionskapazität bei Eroberung (1–3 Stufen)
• Halbe Batteriewirkung gegen Bomber""",

	"Flotten & Kampf": """Flotte senden: Klicke ein eigenes System, dann ein Zielsystem. Stelle Fighter und Bomber ein und sende.

Kampfmechaniken:
• Verteidiger haben 1.5x Bonus
• Batterien verursachen 3 Schaden pro Runde (halbe Wirkung gegen Bomber)
• Flotten über 40 Schiffe kämpfen in Wellen
• Pfeilfarben zeigen Reisezeit: Cyan=1, Grün=2, Gelb=3, Orange=4, Rot=5+ Runden
• Eigene Flotten in Transit werden als Pfeile auf der Karte angezeigt""",

	"Daueraufträge": """Der "Orders"-Button aktiviert den Dauerauftrag-Modus.

• Klicke Quelle (eigenes System/Station), dann Ziel — Config-Panel öffnet sich
• Doppelklick auf Ziel = Sofort-Auftrag (alles senden, Garnison 0)
• Stelle eine Garnison-Schwelle (Fighter/Bomber) für die Quelle ein
• Jede Runde werden automatisch alle Schiffe über der Schwelle gesendet
• Fighter/Bomber werden standardmäßig getrennt gesendet (schnellere Fighter zuerst)
• Jedes System/Station kann nur Quelle eines einzigen Dauerauftrags sein
• Klicke bestehende Auftragspfeile auf der Karte zum Auswählen/Bearbeiten
• Doppelklick auf Pfeil = Auftrag bearbeiten
• Aufträge werden entfernt wenn das Quellsystem verloren geht
• Pfeile auf der Karte zeigen aktive Daueraufträge (nur im Auftragsmodus sichtbar)""",

	"Radar & Blips": """Eigene Systeme und Stationen haben einen Sensorbereich (250 Pixel). Feindliche Flotten, die diesen Bereich durchqueren, werden als Blips erkannt — auch wenn sie nur den Bereich streifen.

Blips (rote/graue Punkte auf der Karte):
• Roter Blip = aktueller Detektionspunkt dieser Runde
• Grauer Blip = Detektionspunkt aus der Vorrunde (für Richtungsbestimmung)
• Zwei Blips -> Geschwindigkeit und Kurs der Flotte ablesbar -> Abfang möglich
• Blips verschwinden nach 2 Runden ohne erneute Detektion
• Kleine Flotten (< Schwellenwert) erzeugen keinen Blip (zu schwaches Signal)
• Auch Patrouillenflotten erzeugen Blips, wenn sie feindlichen Sensorbereich durchqueren""",

	"Patrouillen": """Über den "Patrol"-Button (im Produktionspanel eines eigenen Systems) kannst du eine Patrouille entsenden.

• Klicke Patrol -> wähle ein Zielsystem -> Patrouille pendelt zwischen Quelle und Ziel
• Fighter: geringer Sensorradius, schnell
• Bomber: größerer Sensorradius, langsamer — besser für Aufklärung
• "Continuous Patrol" aktiv: Patrouille pendelt dauerhaft hin und her
• "Continuous Patrol" deaktiviert: Patrouille fliegt einmal zum Ziel und kehrt zurück
• Patrouillen detektieren feindliche Flotten im freien Raum (außerhalb von Systemsensoren)
• "Order Return" schickt die laufende Patrouille sofort zurück""",

	"Abfangflotten": """Wenn ein Blip eine feindliche Flotte anzeigt, kannst du eine Abfangflotte entsenden.

• Klicke Intercept -> wähle den Blip als Ziel -> Flotte fliegt zum extrapolierten Treffpunkt
• Mit zwei Blips (aktuelle + letzte Runde) ist der Kurs bekannt -> treffsichererer Abfang
• Die Abfangflotte trifft die feindliche Flotte im freien Raum und kämpft dort
• Bleibt kein Gegner übrig, kehrt die Abfangflotte zur Quelle zurück""",

	"Schildlinien": """Zwei Systeme (oder Stationen) mit jeweils mind. 2 Batterien können eine Schildlinie aktivieren (2 Runden Bauzeit). Max 2 Linien pro System/Station.

Schildlinien:
• Verursachen Attritionsschaden an durchfliegenden feindlichen Schiffen
• Können Passage komplett blockieren (abhängig von Batteriestärke und Linienabstand)
• Bomber haben doppelte Blockade-Schwelle (schwerer zu stoppen; halber Attritionsschaden)
• Benachbarte Systeme der Linie tragen ihre Batterien anteilig zum Schild bei

Schildringe:
• Bilden drei oder mehr eigene Systeme einen geschlossenen Ring aus Schildlinien, erhalten alle Systeme auf dem Ring einen Produktionsbonus (+12 %)
• Systeme, die vollständig vom Ring eingeschlossen sind, erhalten einen noch höheren Bonus (+25 %)""",

	"Raumstationen": """"Build Station"-Button (Topzeile) aktiviert den Platzierungsmodus. Klicke auf eine freie Stelle der Karte, um den Bau zu starten. Im Platzierungsmodus werden feindliche Scanradien als rote Kreise eingeblendet.

Materiallieferung: Sende Schiffe an die Station in Bau — sie werden als Baumaterial verbraucht (Gesamtkosten: 24 Schiffs-Äquivalente, 8 pro Runde, 3 Runden). Der Bau kann auch von einer anderen voll ausgebauten Station aus gekettet werden.

Fertige Stationen können:
• Als Flottenrelais dienen (Flotten senden und empfangen)
• Bis zu 2 Batterien bauen (ebenfalls per Materiallieferung)
• Schildlinien mit Systemen oder anderen Stationen bilden
• Schiffe garnisonieren

Sichtbarkeit — Stationen sind standardmäßig unsichtbar, erkennbar durch:
• Passiver Scan: eigene Systeme (200 px) und Stationen (250 px)
• Flottenscan: Flottengröße > 5 Schiffe -> Scanradius = (Größe - 5) x 3 px
• Waffensignatur: jedes garnisionierte Schiff + 10 px; im Bau ab Fortschritt 1: 30 px Bausignatur
• Eigene Stationen zeigen im Info-Panel ihren aktuellen Signaturradius""",

	"Rebellion": """Wenn ein Spieler zu dominant wird (Systeme, Produktion, Kampfstärke), können neutrale Rebellen in seinen Systemen aufstehen.

Je höher die Dominanz, desto gefährlicher die Rebellion:
• Ein Teil der Garnisons-Fighter läuft zu den Rebellen über (bis zu 50 %, proportional zur Dominanz). Bomber bleiben loyal.
• Rebellen haben keinen Heimvorteil des Verteidigers — sie sind die Einheimischen.
• Rebellensysteme produzieren jede Runde Fighter (anders als normale neutrale Systeme).
• Die Produktionsrate sinkt um 2 pro Runde (Untergrenze: 1) — handle schnell!
• Rückeroberung kostet -2 Produktionspunkte (normal -1, plus -1 Kriegsschaden).
• Batterien schützen vor Rebellion (voll ausgebaute Systeme sind immun).""",

	"Fog of War": """Du siehst nur Systeme und Flotten in Sichtweite deiner eigenen Systeme und Stationen (250 Pixel).

Gedächtnis: Systeme, die du einmal gesehen hast, verschwinden nicht einfach — sie zeigen den letzten bekannten Zustand (Schiffszahl, Produktionsrate, Besitzer). Diese Information kann veraltet sein.

Im Mehrspieler sind feindliche Truppenzahlen immer verborgen (?). Batterien werden als [?] angezeigt, wenn bekannt ist, dass das System welche hat.""",

	"Mehrspieler": """Verbinde dich mit einem WRS-Server (Adresse und Port eingeben; "Secure" für verschlüsseltes wss:// aktivieren).

Spiel erstellen: Spielernamen und Konfiguration (Slots, optionales Passwort) eingeben -> "Create Game". Auf weitere Spieler warten oder allein gegen KI starten.
• "Public game" aktivieren, damit das Spiel im Browser sichtbar ist (nur in der Lobby-Phase).

Spiel beitreten: 4-stelligen Code und Namen eingeben -> "Join Game".
• Wenn du diesen Code bereits gespielt hast, erkennt der Button das gespeicherte Token und verbindet sich automatisch wieder.
• Gespeicherte Spiele: Die Liste zeigt frühere Sitzungen auf diesem Server — Klick startet die Wiederverbindung direkt.

Spiele browsen: "Browse Open Games" aufklappen, um alle öffentlichen Spiele auf diesem Server zu sehen, die sich noch in der Lobby befinden.
• Jede Zeile zeigt Code, Passwort- und Slow-Mode-Indikator, Spieler-Namen, Spielerzahl sowie alle Einstellungen (Galaxie-Groesse, Balance, FoW, Siegbedingung).
• "Join" tritt dem Spiel bei; bei Passwortschutz wird das Passwort-Feld fokussiert.
• "Refresh" laedt die Liste neu (1 s Sperre zwischen Anfragen).

Trennung & Wiederverbindung:
• Bei Verbindungsverlust einfach erneut "Join Game" mit demselben Code — das Token wird lokal gespeichert.
• Kampfberichte, die während der Trennung eingetreten sind, werden beim Wiederverbinden automatisch nachgeliefert.
• Wenn alle Spieler gleichzeitig trennen, friert das Spiel ein (keine KI-Übernahme). Der Server wartet auf Wiederverbindung (Standard: 5 Minuten), dann wird das Spiel gespeichert und beendet.""",

	"Slow Mode": """Beim Spiel erstellen kann unter "Turn Mode" zwischen Echtzeit und Slow Mode gewählt werden.

Konfiguration (nur für den Host sichtbar):
• Resolve at (UTC): Uhrzeit, zu der jede Runde täglich aufgelöst wird (z.B. 23:00 UTC = Mitternacht CET im Winter).
• AI after: Zeit ohne Login/Einreichen, nach der die KI einen Spieler dauerhaft übernimmt (Standard: 48h).

Slow Mode -- Ablauf:
• Jede Runde wird täglich zu der konfigurierten Uhrzeit aufgelöst -- auch wenn alle Spieler bereits eingereicht haben.
• Die Schaltfläche heisst "Submit Orders" statt "End Turn".
• Nach dem Einreichen: Knopf wechselt zu "Retract Orders". Klick darauf macht die Einreichung rückgängig und erlaubt weitere Änderungen.
• Zur Deadline: nicht eingereichte Spieler erhalten KI-Befehle für diese Runde.
• Obere Leiste zeigt "Turn: N | Xh YYm left" — sichtbar ab Rundenstart, auch vor dem Einreichen.
• Wenn alle Spieler getrennt sind, läuft das Spiel weiter (kein Abbruch).
• Nach konfigurierbarer Inaktivität übernimmt die KI den Platz dauerhaft.

Slow Mode eignet sich für Partien, bei denen Spieler nicht gleichzeitig online sein können (Play-by-Mail-Stil).""",

	"Steuerung": """Desktop:
• Klick auf System — Auswählen / Info anzeigen
• Klick auf zweites System — Flotten-Sendedialog öffnen
• Doppelklick auf eigenes System — Produktionspanel öffnen
• "Orders"-Button — Dauerauftrag-Modus ein/aus
• ESC — Aktuelle Aktion abbrechen / Panel schließen
• Leertaste — KI-Spiel pausieren/fortsetzen
• Rotes X (oben rechts) — Spiel abbrechen und zum Startmenü zurückkehren

Touch / Android:
• Tippen auf System — Auswählen / Info anzeigen
• Tippen auf zweites System — Flotten-Sendedialog öffnen
• Doppeltippen / Langes Drücken auf eigenes System — Produktionspanel öffnen
• Zwei-Finger-Ziehen — Karte verschieben
• Zwei-Finger-Pinch — Zoom
• Doppeltippen auf leere Fläche — Karte auf alle Systeme einpassen""",

	"Webversion": """Das Spiel ist auch im Browser spielbar (wrs.criby.de). Speichern und Laden funktioniert im Browser — Spielstände werden im IndexedDB des Browsers abgelegt. Hinweis: Die Stände sind browserspezifisch und gehen verloren, wenn der Browser-Cache geleert wird.""",
}


const HELP_CHAPTERS_EN: Dictionary = {
	"Objective & Victory": """Conquer star systems and destroy all enemy fleets. The last player with systems wins.

Victory conditions (selectable in setup):
- Conquest -- last player with at least one system wins
- 75% Dominance -- first player to control 75% of all systems wins immediately
- 60% Dominance -- first player to control 60% of all systems wins immediately""",

	"Players & AI": """In the setup screen you can assign each player slot to a human or an AI.

AI tactics:
- Aggressive -- attacks early and relentlessly
- Balanced -- well-rounded strategy (default)
- Fortress -- builds many batteries and shield lines, plays defensively
- Economy -- prioritises production upgrades
- Expander -- expands to neutral systems first

Multiple human players on one device: use Hotseat mode (see below).""",

	"Hotseat": """If multiple slots are set to "Human" and no network game is running, all players take turns on the same device.

- After each turn, the handover screen appears ("Player X's Turn")
- The next player presses "Continue" -- the previous player sees nothing
- The red X on the handover screen aborts the game and returns to the main menu""",

	"Save & Load": """- "Save" button (top bar): save the game to one of several slots
- "Load Game" in the main menu: select and load a saved game
- When aborting (red X), you are asked whether to save first
- Browser (web version): saving and loading works -- data is stored in the browser's IndexedDB. Note: saves are browser-specific and are lost if you clear the browser cache.""",

	"Star Systems": """Each star system produces ships per turn. The production rate (1-8) can be increased with "Upgrade Production" -- this takes as many turns as the current rate.

Production modes (double-click your own system):
- Produce Fighters -- Produce standard fighters
- Produce Bombers -- Produce bombers (half rate)
- Upgrade Production -- Increase production rate
- Build Battery -- Build defense battery (max 5)

Conquered systems lose 1 production level.

Neutral systems: hover over (or tap) a neutral system to see its potential production capacity.""",

	"Ship Types": """Fighter:
- Fast (150 pixels/turn)
- Standard attack and defense
- Morale drops after 2 turns of travel (-0.2/turn, min 0.5x)

Bomber:
- Slow (75 pixels/turn, half fighter speed)
- Strong attack (1.5x), weak defense (0.67x)
- Destroy enemy production capacity on conquest (1-3 levels)
- Batteries are half as effective against bombers""",

	"Fleets & Combat": """Send fleet: Click your own system, then a target system. Set fighters and bombers and send.

Combat mechanics:
- Defenders get 1.5x bonus
- Batteries deal 3 damage per round (half effect vs bombers)
- Fleets over 40 ships fight in waves
- Arrow colors show travel time: Cyan=1, Green=2, Yellow=3, Orange=4, Red=5+ turns
- Your fleets in transit are shown as arrows on the map""",

	"Standing Orders": """The "Orders" button activates order mode.

- Click source (own system/station), then target -- config panel opens
- Double-click target = instant order (send all, garrison 0)
- Set a garrison threshold (fighters/bombers) for the source
- Each turn, all ships above the threshold are automatically sent
- Fighters/bombers are sent separately by default (faster fighters arrive first)
- Each system/station can only be the source of one standing order
- Click existing order arrows on the map to select/edit
- Double-click an arrow = edit order
- Orders are removed if the source system is lost
- Arrows on the map show active standing orders (only visible in order mode)""",

	"Radar & Blips": """Your systems and stations have a sensor range (250 pixels). Enemy fleets that pass through this range are detected as blips -- even if they only graze the edge without flying directly past.

Blips (red/grey dots on the map):
- Red blip = detection point this turn
- Grey blip = detection point from the previous turn (for direction tracking)
- Two blips -> speed and heading of the fleet readable -> interception possible
- Blips disappear after 2 turns without a fresh detection
- Small fleets (below threshold) produce no blip (signal too weak)
- Patrol fleets also produce blips if they enter enemy sensor range""",

	"Patrols": """Use the "Patrol" button (in a system's production panel) to send out a patrol fleet.

- Click Patrol -> select a target system -> patrol shuttles between source and target
- Fighters: small sensor radius, fast
- Bombers: larger sensor radius, slower -- better for scouting
- "Continuous Patrol" on: patrol shuttles back and forth indefinitely
- "Continuous Patrol" off: patrol flies to the target once and returns
- Patrols detect enemy fleets in open space (beyond system sensor range)
- "Order Return" sends the active patrol back to base immediately""",

	"Intercept Fleets": """When a blip reveals an enemy fleet, you can dispatch an intercept fleet.

- Click Intercept -> select the blip as target -> fleet flies to the projected intercept point
- With two blips (this turn + last turn) the heading is known -> more accurate interception
- The intercept fleet engages the enemy fleet in open space
- If the enemy is destroyed, the intercept fleet returns to its source""",

	"Shield Lines": """Two systems (or stations) with at least 2 batteries each can activate a shield line (2 turns build time). Max 2 lines per system/station.

Shield lines:
- Deal attrition damage to enemy ships flying through
- Can completely block passage (depends on battery strength and line length)
- Bombers have double blockade threshold (harder to stop; half attrition damage)
- Neighbouring systems on the line contribute their batteries to the shield's strength

Shield rings:
- If three or more of your systems form a closed ring of shield lines, all systems on the ring receive a production bonus (+12%)
- Systems fully enclosed by the ring receive an even higher bonus (+25%)""",

	"Space Stations": """"Build Station" button (top bar) enters placement mode. Click anywhere on the map to start construction. In placement mode, enemy scan radii are shown as red circles.

Material delivery: send ships to the station under construction -- they are consumed as building material (total cost: 24 ship-equivalents, 8 per turn over 3 turns). Construction can also be chained from another fully built station.

Finished stations can:
- Serve as fleet relays (send and receive fleets)
- Build up to 2 defense batteries (also via material delivery)
- Form shield lines with systems or other stations
- Garrison ships

Visibility -- stations are invisible by default, detected via:
- Passive scan: your systems (200 px) and stations (250 px)
- Fleet scan: fleets larger than 5 ships -- range = (size - 5) x 3 px
- Weapon signature: each garrisoned ship +10 px; under construction from progress 1: 30 px build signature
- Your own stations show their current signature range in the info panel""",

	"Rebellion": """When a player becomes too dominant (systems, production, combat strength), neutral rebels may rise in their systems.

The higher the dominance, the more dangerous the rebellion:
- Some garrison fighters defect to the rebels (up to 50%, proportional to dominance). Bombers remain loyal.
- Rebels have no defender bonus -- they are the locals.
- Rebel systems produce fighters every turn (unlike normal neutral systems).
- Their production rate drops by 2 per turn (floor: 1) -- act fast!
- Reconquering costs -2 production (normal -1, plus -1 war damage).
- Batteries protect against rebellion (fully upgraded systems are immune).""",

	"Fog of War": """You can only see systems and fleets within range of your own systems and stations (250 pixels).

Memory: systems you have seen before do not disappear -- they show the last known state (ship count, production rate, owner). This information may be out of date.

In multiplayer, enemy ship counts are always hidden (?). Batteries are shown as [?] when it is known that a system has them.""",

	"Multiplayer": """Connect to a WRS server (enter address and port; enable "Secure" for encrypted wss://).

Create game: Enter your player name and configuration (slots, optional password) -> "Create Game". Wait for more players or start alone against AI.
- Check "Public game" to make the lobby visible in the game browser.

Join game: Enter the 4-letter code and your name -> "Join Game".
- If you have previously played this code, the button detects your stored token and reconnects automatically.
- Saved games: The list shows previous sessions on this server -- clicking one reconnects immediately.

Browse games: Open "Browse Open Games" to see all public lobbies on this server waiting for players.
- Each row shows the game code, password/slow-mode indicators, player names, player count, and all settings (galaxy size, balance, FoW, victory condition).
- Click "Join" to join; for password-protected games the password field is focused automatically.
- "Refresh" reloads the list (1 s cooldown between requests).

Disconnect & reconnect:
- If you lose your connection, simply click "Join Game" again with the same code -- your token is saved locally.
- Combat reports that occurred while you were disconnected are delivered automatically on reconnect.
- If all players disconnect simultaneously, the game freezes (no AI takeover). The server waits for reconnect (default: 5 minutes), then saves and ends the session.""",

	"Slow Mode": """When creating a game, choose "Turn Mode": Real-time or Slow Mode.

Configuration (host only):
- Resolve at (UTC): the UTC time at which each turn resolves daily (e.g. 23:00 UTC = midnight CET winter).
- AI after: time without login/submission before AI permanently takes over a player's slot (default: 48 h).

Slow Mode -- how it works:
- Each turn resolves daily at the configured UTC time -- even if all players have already submitted.
- The button is called "Submit Orders" instead of "End Turn".
- After submitting: button changes to "Retract Orders". Click it to take back your submission and adjust orders.
- At the deadline: any player who has not submitted receives AI orders for that turn.
- Top bar shows "Turn: N | Xh YYm left" from the start of the turn -- visible before and after submitting.
- If all players disconnect, the game continues (no session abandon).
- After the configured inactivity period, AI permanently takes over the slot.

Slow Mode is ideal for games where players cannot be online at the same time (play-by-mail style).""",

	"Controls": """Desktop:
- Click on system -- Select / show info
- Click on second system -- Open fleet send dialog
- Double-click own system -- Open production panel
- "Orders" button -- Toggle order mode
- ESC -- Cancel current action / close panel
- Space -- Pause/resume AI game
- Red X (top right) -- Abort game and return to main menu

Touch / Android:
- Tap system -- Select / show info
- Tap second system -- Open fleet send dialog
- Double-tap / long press own system -- Open production panel
- Two-finger drag -- Pan map
- Two-finger pinch -- Zoom
- Double-tap empty area -- Fit map to all systems""",

	"Web Version": """The game is also playable in the browser (wrs.criby.de). Saving and loading works in the browser -- game data is stored in the browser's IndexedDB. Note: saves are browser-specific and are lost if you clear the browser cache.""",
}




func _ready() -> void:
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
	_show_setup_screen()
	if _touch_mode:
		_apply_touch_ui_scaling()
		# Re-fit after two frames so layout engine has processed scaled min-sizes
		_resize_setup_screen_after_scale.call_deferred()


func _draw() -> void:
	_blip_draw_happened = true  # At least one draw occurred since last apply
	# Draw cached visibility overlay texture, reprojected for current pan/zoom.
	if visibility_texture and not transition_screen.visible and not setup_screen.visible and not game_over_screen.visible:
		var tex_zoom := _map_zoom / _fow_gen_zoom
		var tex_offset := _map_offset - _fow_gen_offset * tex_zoom
		draw_texture_rect(visibility_texture,
			Rect2(tex_offset, visibility_texture.get_size() * tex_zoom), false)

	# Draw shield lines after visibility overlay, before fleet arrow
	if game_started and not setup_screen.visible:
		_draw_shield_lines()
		_draw_stations()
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
					if tgt_id < STATION_ID_OFFSET and tgt_id < systems.size():
						tr = systems[tgt_id]._get_radius() + 10
					var aend = tgt_pos - dir * tr
					draw_line(src_pos, aend, preview_color, FLEET_ARROW_WIDTH)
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
		var start_pos = _get_send_source_pos()
		var end_pos = _get_send_target_pos()

		# Calculate travel time for color based on current slider values
		var distance = start_pos.distance_to(end_pos)
		var fighters = int(fighter_slider.value) if fighter_slider else 0
		var bombers = int(bomber_slider.value) if bomber_slider else 0
		var travel_turns = Fleet.calculate_travel_time(distance, fighters, bombers)

		# Determine arrow color based on travel time
		# 1=cyan, 2=green, 3=yellow, 4=orange, 5+=red
		var color_index = min(travel_turns - 1, ARROW_COLORS.size() - 1)
		var arrow_color = ARROW_COLORS[color_index]

		# Calculate direction and shorten arrow to not overlap with stars/stations
		var direction = (end_pos - start_pos).normalized()
		var source_radius: float = STATION_DIAMOND_SIZE + 5
		if send_source_system:
			source_radius = send_source_system._get_radius() + 10
		var target_radius: float = STATION_DIAMOND_SIZE + 5
		if send_target_system:
			target_radius = send_target_system._get_radius() + 10

		var arrow_start = start_pos + direction * source_radius
		var arrow_end = end_pos - direction * target_radius

		# Draw line
		draw_line(arrow_start, arrow_end, arrow_color, ARROW_WIDTH)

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
	_select_galaxy("medium")
	_select_combat("standard")
	_select_fow(true)
	_select_victory("conquest")
	save_button.pressed.connect(_on_save_game_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	quit_button.pressed.connect(func(): get_tree().quit())
	close_report_button.pressed.connect(_on_close_report_pressed)

	# Action panel connections
	produce_fighters_btn.pressed.connect(_on_produce_fighters_pressed)
	produce_bombers_btn.pressed.connect(_on_produce_bombers_pressed)
	upgrade_btn.pressed.connect(_on_upgrade_pressed)
	build_battery_btn.pressed.connect(_on_build_battery_pressed)
	activate_shield_btn.pressed.connect(_on_activate_shield_pressed)
	patrol_btn.pressed.connect(_on_patrol_pressed)
	cancel_patrol_btn.pressed.connect(_on_cancel_patrol_pressed)
	intercept_btn.pressed.connect(_on_intercept_pressed)
	action_close_btn.pressed.connect(_on_action_close_pressed)

	# Patrol panel connections
	patrol_fighter_slider.value_changed.connect(_on_patrol_slider_changed)
	patrol_bomber_slider.value_changed.connect(_on_patrol_slider_changed)
	patrol_confirm_btn.pressed.connect(_on_patrol_confirm_pressed)
	patrol_cancel_btn.pressed.connect(_on_patrol_cancel_pressed)

	# Intercept panel connections
	intercept_fighter_slider.value_changed.connect(_on_intercept_slider_changed)
	intercept_bomber_slider.value_changed.connect(_on_intercept_slider_changed)
	intercept_confirm_btn.pressed.connect(_on_intercept_confirm_pressed)
	intercept_cancel_btn.pressed.connect(_on_intercept_cancel_pressed)

	# Station UI connections
	build_station_btn.pressed.connect(_on_build_station_pressed)
	station_battery_btn.pressed.connect(_on_station_battery_pressed)
	station_shield_btn.pressed.connect(_on_station_shield_pressed)
	station_close_btn.pressed.connect(_on_station_close_pressed)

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

	# Create AI delay timer
	ai_delay_timer = Timer.new()
	ai_delay_timer.one_shot = true
	ai_delay_timer.wait_time = AI_TURN_DELAY
	add_child(ai_delay_timer)


func _show_setup_screen() -> void:
	save_button.visible = true
	setup_screen.visible = true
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
	if _save_load_panel:
		_save_load_panel.visible = false
	# Hide game UI during setup
	$HUD/TopBar.visible = false
	$HUD/BottomBar.visible = false

	# Setup player count options
	player_count_option.clear()
	for i in range(2, 5):
		player_count_option.add_item("%d Players" % i, i)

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


func _on_player_count_changed(_index: int) -> void:
	var count = player_count_option.get_selected_id()
	_rebuild_player_config(count)
	if _touch_mode and _touch_ui_scaled:
		_resize_setup_screen_after_scale.call_deferred()
	else:
		call_deferred("_resize_setup_screen")


func _resize_setup_screen() -> void:
	var vbox = setup_screen.get_node("Scroll/VBox")
	var padding = Vector2(60, 60)  # 30px on each side
	var needed = vbox.get_combined_minimum_size() + padding
	needed.x = max(needed.x, 560.0)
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
		label.text = "Player %d:" % (i + 1)
		label.add_theme_font_size_override("font_size", 20)
		label.custom_minimum_size = Vector2(100, 0)
		row.add_child(label)

		# Name input (Human only)
		var name_input = LineEdit.new()
		name_input.name = "NameInput_%d" % i
		name_input.placeholder_text = "Player %d" % (i + 1)
		name_input.custom_minimum_size = Vector2(130, 0)
		name_input.add_theme_font_size_override("font_size", 20)
		name_input.virtual_keyboard_enabled = true
		name_input.visible = true
		row.add_child(name_input)

		# Human/AI option
		var type_option = OptionButton.new()
		type_option.add_theme_font_size_override("font_size", 20)
		type_option.add_item("Human", 0)
		type_option.add_item("AI", 1)
		type_option.name = "TypeOption_%d" % i
		type_option.custom_minimum_size = Vector2(100, 0)
		row.add_child(type_option)

		# Tactic option (only visible when AI is selected)
		var tactic_option = OptionButton.new()
		tactic_option.add_theme_font_size_override("font_size", 20)
		tactic_option.add_item("Random", Player.AiTactic.RANDOM)
		tactic_option.add_item("Rush", Player.AiTactic.RUSH)
		tactic_option.add_item("Fortress", Player.AiTactic.FORTRESS)
		tactic_option.add_item("Economy", Player.AiTactic.ECONOMY)
		tactic_option.add_item("Bomber", Player.AiTactic.BOMBER)
		tactic_option.add_item("Balanced", Player.AiTactic.BALANCED)
		tactic_option.name = "TacticOption_%d" % i
		tactic_option.custom_minimum_size = Vector2(120, 0)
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
				# Find tactic index by id
				for idx in range(tactic_option.item_count):
					if tactic_option.get_item_id(idx) == cfg["tactic"]:
						tactic_option.select(idx)
						break

		# Connect type change to show/hide tactic
		type_option.item_selected.connect(_on_player_type_changed.bind(i))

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


func _on_start_game_pressed() -> void:
	player_count = player_count_option.get_selected_id()
	var _size_bases = {"small": 8, "medium": 15, "large": 22}
	var _size_per_player = {"small": 3, "medium": 5, "large": 7}
	system_count = _size_bases.get(game_galaxy_size, 15) + player_count * _size_per_player.get(game_galaxy_size, 5)

	# Read player configs from UI
	var player_configs = []
	for i in range(player_count):
		var row = player_config_container.get_child(i)
		var type_option = row.get_node("TypeOption_%d" % i) as OptionButton
		var tactic_option = row.get_node("TacticOption_%d" % i) as OptionButton
		var name_input = row.get_node("NameInput_%d" % i) as LineEdit
		var is_ai = type_option.get_selected_id() == 1
		var tactic = tactic_option.get_selected_id() if is_ai else Player.AiTactic.NONE
		var player_name = ""
		if name_input and not is_ai:
			player_name = name_input.text.strip_edges()
		player_configs.append({"is_ai": is_ai, "tactic": tactic, "name": player_name})

	# Remember setup for restart
	last_setup_player_count = player_count
	last_setup_configs = player_configs.duplicate()

	setup_screen.visible = false
	# Show game UI
	$HUD/TopBar.visible = true
	$HUD/BottomBar.visible = true
	_start_game(player_configs)


func _start_game(player_configs: Array = []) -> void:
	# Clear previous game
	for system in systems:
		system.queue_free()
	systems.clear()
	fleets_in_transit.clear()
	players.clear()
	system_memory.clear()
	pending_combat_reports.clear()
	_pending_intercept_markers.clear()
	destroyed_stations.clear()
	shield_lines.clear()
	shield_activations.clear()
	shield_select_source = null
	shield_line_memory.clear()
	_fleet_blip_memory.clear()
	_mp_blip_memory.clear()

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
			players.append(Player.new(i, cfg.get("name", ""), cfg["is_ai"], cfg["tactic"]))
		else:
			players.append(Player.new(i))

	# Generate universe
	_generate_universe()

	# Start game
	current_turn = 1
	current_player = 0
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
	var viewport_size = Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")
	)
	var edge = UniverseGenerator.MAP_EDGE_MARGIN
	var bottom_hud = 100  # Extra margin for bottom HUD bar
	var bounds = Rect2(edge, edge, viewport_size.x - edge * 2, viewport_size.y - edge * 2 - bottom_hud)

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
	for i in range(positions.size()):
		var system = star_system_scene.instantiate() as StarSystem
		system.system_id = i
		system.system_name = UniverseGenerator.generate_star_name()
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
		system.system_hover_started.connect(_on_system_hover_started)
		system.system_hover_ended.connect(_on_system_hover_ended)
		# In touch mode: disable Area2D input pickup to prevent double-handling
		# (touch taps are handled manually in _handle_touch_tap)
		if _touch_mode:
			system.get_node("Area2D").input_pickable = false

		systems_container.add_child(system)
		systems.append(system)

	_update_fog_of_war()


func _update_fog_of_war() -> void:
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
			}
		# FoW-Off: blips for all enemy fleets with size hint
		for fleet in fleets_in_transit:
			if fleet.owner_id == current_player:
				continue
			if fleet.arrival_turn == current_turn:
				continue  # Arriving this turn: let previous-turn entry age to dim naturally
			var seg = _get_fleet_segment(fleet)
			if not seg.is_empty():
				var sig := fleet.fighter_count + fleet.bomber_count * 1.5
				var key := _fleet_key(fleet)
				_fleet_blip_memory[key] = {
					"pos": seg["end"], "turn": current_turn,
					"size_hint": _fleet_size_hint(sig), "owner_id": fleet.owner_id,
				}
				# Trail: dim blip at previous turn's position
				var total := fleet.arrival_turn - fleet.departure_turn
				if total > 1 and current_turn - 1 > fleet.departure_turn:
					var trail_src: Vector2
					var trail_tgt: Vector2
					if fleet.is_patrol:
						if fleet.outbound:
							trail_src = _get_entity_position(fleet.source_system_id)
							trail_tgt = fleet.waypoint
						else:
							trail_src = fleet.waypoint
							trail_tgt = _get_entity_position(fleet.target_system_id)
					else:
						trail_src = _get_entity_position(fleet.source_system_id)
						trail_tgt = _get_entity_position(fleet.target_system_id)
					var p_prev := clampf(float(current_turn - 1 - fleet.departure_turn) / float(total), 0.0, 1.0)
					_fleet_blip_memory["dim_" + key] = {
						"pos": trail_src.lerp(trail_tgt, p_prev), "turn": current_turn - 1,
						"size_hint": _fleet_size_hint(sig), "owner_id": fleet.owner_id,
					}
		_purge_blip_memory()
		return

	# Initialize memory for current player if needed
	if not system_memory.has(current_player):
		system_memory[current_player] = {}

	# First, determine which systems are visible to current player
	var owned_systems: Array[StarSystem] = []
	for system in systems:
		if system.owner_id == current_player:
			owned_systems.append(system)

	# Collect scan sources: {pos, radius} — owned systems/stations use MAX_SYSTEM_DISTANCE,
	# patrol fleets use their actual sensor radius (SENSOR_BASE_PATROL + ships * PER_SHIP).
	var scan_sources: Array = []
	for sys in owned_systems:
		scan_sources.append({"pos": sys.global_position, "radius": UniverseGenerator.MAX_SYSTEM_DISTANCE})
	for station in stations:
		if station["owner_id"] == current_player and station["operative"]:
			scan_sources.append({"pos": station["position"], "radius": UniverseGenerator.MAX_SYSTEM_DISTANCE})
	# Patrol fleets scan the already-traveled portion of their path this turn.
	# Scan only the delta segment flown this turn: prev_pos -> current_pos.
	var patrol_corridors: Array = []  # {start, end, radius}
	for fleet in fleets_in_transit:
		if fleet.is_patrol and fleet.owner_id == current_player:
			var home_id := fleet.source_system_id if fleet.outbound else fleet.target_system_id
			var home_pos := _get_entity_position(home_id)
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

		# Check if system is owned by current player
		if system.owner_id == current_player:
			system_visible = true
		else:
			# Check point scan sources (owned stars + stations)
			for src in scan_sources:
				if system.global_position.distance_to(src["pos"]) <= src["radius"]:
					system_visible = true
					break
			# Check patrol corridors (full path sweep)
			if not system_visible:
				for corridor in patrol_corridors:
					if _point_to_segment_distance(system.global_position, corridor["start"], corridor["end"]) <= corridor["radius"]:
						system_visible = true
						break

		if system_visible:
			system.show_system()
			system.update_visuals()
			if system.owner_id == current_player:
				system.show_fighter_count()
				system_memory[current_player][system.system_id] = {
					"owner_id": system.owner_id,
					"fighter_count": system.fighter_count,
					"bomber_count": system.bomber_count,
					"battery_count": system.battery_count,
					"has_batteries": system.battery_count > 0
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
					"has_batteries": (false if owner_changed else existing.get("has_batteries", system.battery_count > 0))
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

	# Update shield line memory for fog of war
	_update_shield_line_memory(owned_systems)

	# Update visibility overlay texture
	_update_visibility_texture(owned_systems)

	# Radar-Blips: scan for enemy fleets within sensor range of own systems/stations
	var sources = _get_sensor_sources()
	for fleet in fleets_in_transit:
		if fleet.owner_id == current_player:
			continue
		var seg = _get_fleet_segment(fleet)
		if seg.is_empty():
			continue
		var signature := fleet.fighter_count + fleet.bomber_count * 1.5
		var best_blip_pos := Vector2.ZERO
		var best_hint := ""
		for src in sources:
			var r_detect := minf(src["base"] + src["per_ship"] * signature, ShipTypes.SENSOR_MAX_RADIUS)
			var closest := _closest_point_on_segment(src["pos"], seg["start"], seg["end"])
			var dist: float = (src["pos"] as Vector2).distance_to(closest)
			if dist > r_detect:
				continue
			if best_blip_pos == Vector2.ZERO:
				best_blip_pos = closest
			if best_hint == "" and dist <= r_detect * src["size_ratio"]:
				best_hint = _fleet_size_hint(signature)
		if best_blip_pos != Vector2.ZERO:
			_fleet_blip_memory[_fleet_key(fleet)] = {
				"pos": best_blip_pos, "turn": current_turn, "size_hint": best_hint, "owner_id": fleet.owner_id
			}
			# Trail: dim blip at previous turn's position (mirrors FoW-Off path)
			var total_tt := fleet.arrival_turn - fleet.departure_turn
			if total_tt > 1 and current_turn - 1 > fleet.departure_turn:
				var trail_src: Vector2
				var trail_tgt: Vector2
				if fleet.is_patrol:
					if fleet.outbound:
						trail_src = _get_entity_position(fleet.source_system_id)
						trail_tgt = fleet.waypoint
					else:
						trail_src = fleet.waypoint
						trail_tgt = _get_entity_position(fleet.target_system_id)
				else:
					trail_src = _get_entity_position(fleet.source_system_id)
					trail_tgt = _get_entity_position(fleet.target_system_id)
				var p_prev := clampf(float(current_turn - 1 - fleet.departure_turn) / float(total_tt), 0.0, 1.0)
				_fleet_blip_memory["dim_" + _fleet_key(fleet)] = {
					"pos": trail_src.lerp(trail_tgt, p_prev), "turn": current_turn - 1,
					"size_hint": best_hint, "owner_id": fleet.owner_id,
				}
	_purge_blip_memory()


## Data-only equivalent of _update_fog_of_war() for server-side use (no UI/visual calls).
## Called from game_session.gd before AiController.execute_turn() so AI has system_memory populated.
func update_system_memory_for_player(player_id: int) -> void:
	if not system_memory.has(player_id):
		system_memory[player_id] = {}

	var scan_sources: Array = []
	for sys in systems:
		if sys.owner_id == player_id:
			scan_sources.append({"pos": sys.global_position, "radius": UniverseGenerator.MAX_SYSTEM_DISTANCE})
	for station in stations:
		if station["owner_id"] == player_id and station["operative"]:
			scan_sources.append({"pos": station["position"], "radius": UniverseGenerator.MAX_SYSTEM_DISTANCE})
	var patrol_corridors_m: Array = []
	for fleet in fleets_in_transit:
		if fleet.is_patrol and fleet.owner_id == player_id:
			var home_id := fleet.source_system_id if fleet.outbound else fleet.target_system_id
			var home_pos := _get_entity_position(home_id)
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
		var visible = system.owner_id == player_id
		if not visible:
			for src in scan_sources:
				if system.global_position.distance_to(src["pos"]) <= src["radius"]:
					visible = true
					break
			if not visible:
				for corridor in patrol_corridors_m:
					if _point_to_segment_distance(system.global_position, corridor["start"], corridor["end"]) <= corridor["radius"]:
						visible = true
						break
		if visible:
			if system.owner_id == player_id:
				system_memory[player_id][system.system_id] = {
					"owner_id": system.owner_id,
					"fighter_count": system.fighter_count,
					"bomber_count": system.bomber_count,
					"battery_count": system.battery_count,
					"has_batteries": system.battery_count > 0,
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
				}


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
				"pos": sys.global_position,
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

	# Scan all enemy transit fleets
	for fleet in fleets_in_transit:
		if fleet.owner_id == player_id:
			continue
		var seg = _get_fleet_segment(fleet)
		if seg.is_empty():
			continue
		var signature := fleet.fighter_count + fleet.bomber_count * 1.5
		var best_blip_pos := Vector2.ZERO
		var best_hint := ""
		for src in sources:
			var r_detect := minf(src["base"] + src["per_ship"] * signature, ShipTypes.SENSOR_MAX_RADIUS)
			var closest := _closest_point_on_segment(src["pos"], seg["start"], seg["end"])
			var dist: float = (src["pos"] as Vector2).distance_to(closest)
			if dist > r_detect:
				continue
			if best_blip_pos == Vector2.ZERO:
				best_blip_pos = closest
			if best_hint == "" and dist <= r_detect * src["size_ratio"]:
				best_hint = _fleet_size_hint(signature)
		if best_blip_pos != Vector2.ZERO:
			_mp_blip_memory[player_id][_fleet_key(fleet)] = {
				"pos": best_blip_pos, "turn": current_turn, "size_hint": best_hint, "owner_id": fleet.owner_id
			}
			# Trail: dim blip at previous turn's position (mirrors SP fix)
			var total_tt := fleet.arrival_turn - fleet.departure_turn
			if total_tt > 1 and current_turn - 1 > fleet.departure_turn:
				var trail_src: Vector2
				var trail_tgt: Vector2
				if fleet.is_patrol:
					if fleet.outbound:
						trail_src = _get_entity_position(fleet.source_system_id)
						trail_tgt = fleet.waypoint
					else:
						trail_src = fleet.waypoint
						trail_tgt = _get_entity_position(fleet.target_system_id)
				else:
					trail_src = _get_entity_position(fleet.source_system_id)
					trail_tgt = _get_entity_position(fleet.target_system_id)
				var p_prev := clampf(float(current_turn - 1 - fleet.departure_turn) / float(total_tt), 0.0, 1.0)
				_mp_blip_memory[player_id]["dim_" + _fleet_key(fleet)] = {
					"pos": trail_src.lerp(trail_tgt, p_prev), "turn": current_turn - 1,
					"size_hint": best_hint, "owner_id": fleet.owner_id,
				}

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

	# For each pixel, check if it's within range of any scan center
	for x in range(img.get_width()):
		for y in range(img.get_height()):
			var pos = Vector2(x, y)
			var in_range = false
			for source in scan_sources:
				if pos.distance_squared_to(source["pos"]) <= source["radius_sq"]:
					in_range = true
					break
			if in_range:
				img.set_pixel(x, y, VISIBILITY_COLOR)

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

	if enemy_scans.size() > 0:
		for x in range(scan_img.get_width()):
			for y in range(scan_img.get_height()):
				var pos = Vector2(x, y)
				# Must be in own FoW visible area
				var in_fow = false
				for source in scan_sources:
					if pos.distance_squared_to(source["pos"]) <= source["radius_sq"]:
						in_fow = true
						break
				if not in_fow:
					continue
				# Check if in any enemy scan range
				for enemy in enemy_scans:
					if pos.distance_squared_to(enemy["pos"]) <= enemy["radius_sq"]:
						scan_img.set_pixel(x, y, ENEMY_SCAN_COLOR)
						break

	enemy_scan_texture = ImageTexture.create_from_image(scan_img)
	queue_redraw()


func _update_shield_line_memory(owned_systems: Array[StarSystem]) -> void:
	if not shield_line_memory.has(current_player):
		shield_line_memory[current_player] = []

	# Build set of currently visible shield lines
	var visible_lines: Array = []
	for line in shield_lines:
		var pos_a = _get_entity_position(line["system_a"])
		var pos_b = _get_entity_position(line["system_b"])
		# Visible if at least one endpoint is visible to current player
		var a_visible = _get_entity_owner(line["system_a"]) == current_player
		var b_visible = _get_entity_owner(line["system_b"]) == current_player
		if not a_visible:
			for owned in owned_systems:
				if pos_a.distance_to(owned.global_position) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
					a_visible = true
					break
		if not b_visible:
			for owned in owned_systems:
				if pos_b.distance_to(owned.global_position) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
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
	_set_button_highlighted(orders_button, false)
	_set_button_highlighted(build_station_btn, false)

	# AI players: execute turn automatically (no transition screen)
	if players[current_player].is_ai:
		# Spectator mode: update display and wait before AI acts
		if _is_all_ai():
			_update_fog_of_war()
			transition_screen.visible = false
			_update_ui()
			if ai_paused:
				turn_label.text = "Turn: %d  PAUSED" % current_turn
			queue_redraw()
			await get_tree().create_timer(AI_TURN_DELAY).timeout
			while ai_paused:
				await get_tree().create_timer(0.1).timeout
			if game_ended:
				return
		_execute_ai_turn()
		return

	# Human player: show transition screen
	transition_screen.visible = true
	transition_label.text = "Player %d's Turn\n\n%s\n\nClick Continue when ready" % [
		current_player + 1,
		players[current_player].player_name
	]


func _on_continue_pressed() -> void:
	transition_screen.visible = false
	_update_fog_of_war()
	_execute_standing_orders(current_player)
	_update_ui()
	queue_redraw()  # Redraw visibility range circles

	# Show combat reports if this player was involved in battles
	current_report_index = 0
	if pending_combat_reports.has(current_player) and pending_combat_reports[current_player].size() > 0:
		_show_combat_report()
	else:
		# No reports — check victory now
		_check_victory()


func _update_ui() -> void:
	turn_label.text = "Turn: %d" % current_turn
	player_label.text = players[current_player].player_name
	player_label.add_theme_color_override("font_color", players[current_player].color)

	# Update star, ship, and production count
	var owned_systems = systems.filter(func(s): return s.owner_id == current_player)
	var total_stars = owned_systems.size()
	var total_ships = _get_player_total_ships(current_player)
	var total_production = 0
	for system in owned_systems:
		total_production += system.production_rate
	star_count_label.text = "Stars: %d" % total_stars
	ship_count_label.text = "Ships: %d" % total_ships
	production_label.text = "Production: +%d" % total_production

	# Dominance relative to the average active player (100 % = average, ≥130 % = rebellion risk)
	# In multiplayer the server computes dominance over the full (non-FoW) game state; use that.
	var dom: float = _server_dominance if (_network_backend != null and _server_dominance > -2.0) else _get_player_dominance(current_player)
	if dom < 0.0:
		dominance_label.text = "Dominance: -"
		dominance_label.remove_theme_color_override("font_color")
	else:
		var pct = int(round(dom * 100.0))
		dominance_label.text = "Dominance: %d%%" % pct
		if dom >= ShipTypes.REBELLION_DOMINANCE_FACTOR:
			dominance_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25))
		elif dom >= 1.0:
			dominance_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.2))
		else:
			dominance_label.remove_theme_color_override("font_color")

	# Update build station button
	var station_count = _count_player_stations(current_player)
	build_station_btn.text = "Build Station (%d/%d)" % [station_count, ShipTypes.MAX_STATIONS_PER_PLAYER]
	build_station_btn.disabled = station_count >= ShipTypes.MAX_STATIONS_PER_PLAYER

	# Update fleet info
	var my_fleets = fleets_in_transit.filter(func(f): return f.owner_id == current_player)
	if my_fleets.size() > 0:
		var total_fighters = 0
		var total_bombers = 0
		for fleet in my_fleets:
			total_fighters += fleet.fighter_count
			total_bombers += fleet.bomber_count
		var fleet_text = "Fleets: %d (%d fighters" % [my_fleets.size(), total_fighters]
		if total_bombers > 0:
			fleet_text += ", %d bombers" % total_bombers
		fleet_text += ")"
		fleet_info_label.text = fleet_text
	else:
		fleet_info_label.text = "No fleets in transit"

	system_info_label.text = ""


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


func _on_system_clicked(system: StarSystem) -> void:
	if game_ended or transition_screen.visible or combat_report_screen.visible:
		return
	if order_config_panel.visible:
		return
	if send_panel.visible:
		return

	# Order mode: source/target selection
	if order_mode:
		if order_mode_phase == 0:
			if system.owner_id != current_player:
				system_info_label.text = "Only owned systems can be selected as source!"
				return
			order_pending_source_id = system.system_id
			# Mark source system as selected
			if selected_system and selected_system != system:
				selected_system.set_selected(false)
			selected_system = system
			system.set_selected(true)
			order_mode_phase = 1
			system_info_label.text = "Click target system/station (double-click = instant order, ESC to cancel)"
			return
		elif order_mode_phase == 1:
			_open_order_config(order_pending_source_id, system.system_id)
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

	# If a station is selected as source and we click a system, send fleet from station
	if selected_station_idx >= 0:
		var src = stations[selected_station_idx]
		if src["owner_id"] == current_player and (src["fighter_count"] + src["bomber_count"]) > 0:
			_start_send_fleet_from_station(selected_station_idx, system)
			return

	# If we have an owned source selected and click a different system, send fleet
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


func _on_system_double_clicked(system: StarSystem) -> void:
	if game_ended or transition_screen.visible or combat_report_screen.visible:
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
		if system.owner_id < 0:
			if system.is_rebel:
				var eff_rate: int = max(ShipTypes.MIN_PRODUCTION_RATE, system.production_rate - system.rebel_production_decay)
				select_info = "%s - Rebel (+%d/turn, -%d/turn)" % [system.system_name, eff_rate, ShipTypes.REBELLION_PRODUCTION_DECAY]
			else:
				select_info = "%s - Neutral (potential: +%d/turn)" % [system.system_name, system.production_rate]
		else:
			select_info = "%s - %s (+%d/turn)" % [system.system_name, players[system.owner_id].player_name, system.production_rate]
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
	var info = "%s - F:%d B:%d (+%d/turn)" % [
		system.system_name, system.fighter_count, system.bomber_count, system.production_rate
	]
	if system.battery_count > 0:
		info += " [%d batteries]" % system.battery_count
	info += "\n%s" % system.get_production_mode_string()
	system_info_label.text = info


func _show_action_panel(system: StarSystem) -> void:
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
	produce_fighters_btn.text = "Produce Fighters"
	produce_bombers_btn.text = "Produce Bombers"
	upgrade_btn.text = "Upgrade Production (%d/%d)" % [system.production_rate, ShipTypes.MAX_PRODUCTION_RATE]
	build_battery_btn.text = "Build Battery (%d/%d)" % [system.battery_count, ShipTypes.MAX_BATTERIES]
	activate_shield_btn.text = "Activate Shield (%d/%d)" % [shield_line_count, ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM]

	# Patrol button: disabled when FoW is off (no sensor purpose without FoW)
	if not game_fow_enabled:
		patrol_btn.disabled = true
		patrol_btn.modulate = BTN_DIM
	else:
		patrol_btn.disabled = false
		patrol_btn.modulate = BTN_AVAILABLE
	cancel_patrol_btn.visible = false

	# Intercept button: FoW required; system must have ships
	var has_ships := (system.fighter_count > 0 or system.bomber_count > 0)
	if not game_fow_enabled or not has_ships:
		intercept_btn.disabled = true
		intercept_btn.modulate = BTN_DIM
	else:
		intercept_btn.disabled = false
		intercept_btn.modulate = BTN_AVAILABLE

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
	if selected_system and selected_system.owner_id == current_player:
		selected_system.set_production_mode(StarSystem.ProductionMode.FIGHTERS)
		if _network_backend != null:
			_network_backend.set_production(selected_system.system_id, StarSystem.ProductionMode.FIGHTERS)
		_show_owned_system_info(selected_system)
		action_panel.visible = false


func _on_produce_bombers_pressed() -> void:
	if selected_system and selected_system.owner_id == current_player:
		selected_system.set_production_mode(StarSystem.ProductionMode.BOMBERS)
		if _network_backend != null:
			_network_backend.set_production(selected_system.system_id, StarSystem.ProductionMode.BOMBERS)
		_show_owned_system_info(selected_system)
		action_panel.visible = false


func _on_upgrade_pressed() -> void:
	if selected_system and selected_system.owner_id == current_player:
		selected_system.set_production_mode(StarSystem.ProductionMode.UPGRADE)
		if _network_backend != null:
			_network_backend.set_production(selected_system.system_id, StarSystem.ProductionMode.UPGRADE)
		_show_owned_system_info(selected_system)
		action_panel.visible = false


func _on_build_battery_pressed() -> void:
	if selected_system and selected_system.owner_id == current_player:
		selected_system.set_production_mode(StarSystem.ProductionMode.BATTERY_BUILD)
		if _network_backend != null:
			_network_backend.set_production(selected_system.system_id, StarSystem.ProductionMode.BATTERY_BUILD)
		_show_owned_system_info(selected_system)
		action_panel.visible = false



func _on_activate_shield_pressed() -> void:
	if selected_system and selected_system.owner_id == current_player:
		shield_select_source = selected_system
		action_panel.visible = false
		system_info_label.text = "Select partner system for shield line (ESC to cancel)"


func _try_activate_shield(source: StarSystem, target: StarSystem) -> void:
	# Validation
	if source.system_id == target.system_id:
		system_info_label.text = "Cannot create shield line to same system"
		shield_select_source = null
		return

	if source.owner_id != current_player:
		system_info_label.text = "Source must be owned by you"
		shield_select_source = null
		return

	if target.owner_id != current_player:
		system_info_label.text = "Target must be owned by you"
		shield_select_source = null
		return

	if target.battery_count < ShipTypes.SHIELD_MIN_BATTERIES:
		system_info_label.text = "Target needs at least %d batteries" % ShipTypes.SHIELD_MIN_BATTERIES
		shield_select_source = null
		return

	if source.battery_count < ShipTypes.SHIELD_MIN_BATTERIES:
		system_info_label.text = "Source needs at least %d batteries" % ShipTypes.SHIELD_MIN_BATTERIES
		shield_select_source = null
		return

	var distance = source.get_distance_to(target)
	if distance > UniverseGenerator.MAX_SYSTEM_DISTANCE:
		system_info_label.text = "Systems too far apart"
		shield_select_source = null
		return

	if _count_shield_lines_for_system(source.system_id) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		system_info_label.text = "Source already has max shield lines"
		shield_select_source = null
		return

	if _count_shield_lines_for_system(target.system_id) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		system_info_label.text = "Target already has max shield lines"
		shield_select_source = null
		return

	# Check for duplicate line
	if _shield_line_matches(source.system_id, target.system_id):
		system_info_label.text = "Shield line already exists between these systems"
		shield_select_source = null
		return

	# Check if either system is already activating
	if source.production_mode == StarSystem.ProductionMode.SHIELD_ACTIVATE:
		system_info_label.text = "Source is already activating a shield"
		shield_select_source = null
		return
	if target.production_mode == StarSystem.ProductionMode.SHIELD_ACTIVATE:
		system_info_label.text = "Target is already activating a shield"
		shield_select_source = null
		return

	# Check structure limit
	if not _can_add_shield_structure(source.system_id, target.system_id, current_player):
		system_info_label.text = "Max %d independent shield structures reached" % ShipTypes.MAX_SHIELD_STRUCTURES
		shield_select_source = null
		return

	# All checks passed - activate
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

	shield_select_source = null
	system_info_label.text = "Shield activation started between %s and %s" % [source.system_name, target.system_name]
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
				turn_label.text = "Turn: %d  PAUSED" % current_turn
			else:
				turn_label.text = "Turn: %d" % current_turn
			get_viewport().set_input_as_handled()
			return

	# Station placement mode: click to place
	if station_placement_mode and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mouse_pos = _map_to_world(get_viewport().get_mouse_position())
			if _is_valid_station_placement(mouse_pos):
				_place_station(mouse_pos)
			else:
				system_info_label.text = "Invalid placement! Must be within range of own system/station, away from others."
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

	# Intercept mode: update preview line + status bar on mouse move
	if intercept_mode and event is InputEventMouseMotion:
		intercept_point_preview = _map_to_world(get_viewport().get_mouse_position())
		if intercept_source_system:
			var dist := intercept_source_system.global_position.distance_to(intercept_point_preview)
			var f := intercept_source_system.fighter_count
			var b := intercept_source_system.bomber_count if f == 0 else 0
			if f == 0 and b == 0:
				f = 1
			var turns := Fleet.calculate_travel_time(dist, f, b)
			system_info_label.text = "Click to set intercept point — arrives in %d turns — Right-click or Escape to cancel" % turns
		queue_redraw()

	# Patrol mode: update preview line + status bar distance on mouse move
	if patrol_mode and event is InputEventMouseMotion:
		patrol_waypoint_preview = _map_to_world(get_viewport().get_mouse_position())
		if patrol_source_system:
			var dist := patrol_source_system.global_position.distance_to(patrol_waypoint_preview)
			var sys := patrol_source_system
			var f := sys.fighter_count
			var b := sys.bomber_count if f == 0 else 0
			if f == 0 and b == 0:
				f = 1  # fallback so calculate_travel_time doesn't divide by zero
			var turns := Fleet.calculate_travel_time(dist, f, b)
			system_info_label.text = "Click to set patrol waypoint — %d turns away — Right-click or Escape to cancel" % turns
		queue_redraw()

	# Patrol waypoint hover detection
	if not patrol_mode and event is InputEventMouseMotion and game_started and not game_ended and not transition_screen.visible:
		var mouse_pos := _map_to_world(get_viewport().get_mouse_position())
		var hit := _get_patrol_at_waypoint(mouse_pos)
		if hit != hovered_patrol_fleet:
			hovered_patrol_fleet = hit
			if hit != null:
				var home_id := hit.source_system_id if hit.outbound else hit.target_system_id
				var leg := "outbound" if hit.outbound else "returning home"
				var ships := "%d F" % hit.fighter_count
				if hit.bomber_count > 0:
					ships += " + %d B" % hit.bomber_count
				var mode := "continuous" if hit.cyclic else "finishing route"
				var hint := " — double-click to order return" if hit.cyclic else ""
				var home_pos_h := _get_entity_position(hit.source_system_id if hit.outbound else hit.target_system_id)
				var turns_home_h := hit.get_turns_remaining(current_turn)
				if hit.outbound and home_pos_h != Vector2.ZERO:
					var dist_wp_home_h := hit.waypoint.distance_to(home_pos_h)
					turns_home_h += Fleet.calculate_travel_time(dist_wp_home_h, hit.fighter_count, hit.bomber_count)
				system_info_label.text = "Patrol [%s] — %s — %s — home in %d%s" % [ships, leg, mode, turns_home_h, hint]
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
						"klein":  blip_text = "Small squadron detected"
						"mittel": blip_text = "Medium fleet detected"
						"groß":   blip_text = "Large fleet detected"
						"massiv": blip_text = "Massive fleet detected"
						_:        blip_text = "Unknown fleet detected"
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
					system_info_label.text = "ORDER MODE: Click an owned system/station as source..."
				queue_redraw()

	# Patrol waypoint click / double-click detection
	if not patrol_mode and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if game_started and not game_ended and not transition_screen.visible:
			var mouse_pos := _map_to_world(get_viewport().get_mouse_position())
			var hit := _get_patrol_at_waypoint(mouse_pos)
			if hit != null:
				if event.double_click:
					if hit.cyclic:
						hit.cyclic = false
						system_info_label.text = "Patrol ordered to return home."
					else:
						system_info_label.text = "Patrol already returning home."
					queue_redraw()
				else:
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

	# Order arrow click/double-click detection
	# Skip when in target-selection phase (phase 1): the click targets a system, not an arrow.
	# Source-side detection (phase 0) is fine because each source uniquely identifies one order.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if game_started and not game_ended and not transition_screen.visible and not order_config_panel.visible and not send_panel.visible and not (order_mode and order_mode_phase == 1):
			var mouse_pos = _map_to_world(get_viewport().get_mouse_position())
			var order_idx = _get_order_at_position(mouse_pos)
			if order_idx >= 0:
				if event.double_click:
					# Double-click on order arrow = edit
					var order = standing_orders[current_player][order_idx]
					selected_order_idx = order_idx
					_open_order_config(order["source_id"], order["target_id"], order_idx)
				else:
					# Single click = select/deselect
					if selected_order_idx == order_idx:
						selected_order_idx = -1
					else:
						selected_order_idx = order_idx
				queue_redraw()
				get_viewport().set_input_as_handled()
				return

	if event.is_action_pressed("ui_cancel"):
		if _quit_confirm_panel and _quit_confirm_panel.visible:
			_on_quit_cancel_pressed()
		elif _save_load_panel and _save_load_panel.visible:
			_save_load_panel.visible = false
			_quit_pending = false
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
		elif help_screen.visible:
			_on_close_help_pressed()
		elif _station_shield_source_idx >= 0:
			_station_shield_source_idx = -1
			system_info_label.text = ""
		elif shield_select_source:
			shield_select_source = null
			system_info_label.text = ""
		elif selected_patrol_fleet != null:
			selected_patrol_fleet = null
			system_info_label.text = ""
			queue_redraw()
		elif patrol_panel.visible:
			_on_patrol_cancel_pressed()
		elif patrol_mode:
			patrol_mode = false
			patrol_source_system = null
			queue_redraw()
		elif intercept_panel.visible:
			_on_intercept_cancel_pressed()
		elif intercept_mode:
			intercept_mode = false
			intercept_source_system = null
			queue_redraw()
		elif send_panel.visible:
			_on_send_cancelled()
		elif station_action_panel.visible:
			_on_station_close_pressed()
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
		get_viewport().set_input_as_handled()


## ── Map pan / zoom helpers (FUT-23 Phase 3) ────────────────────────────────

## Convert a screen-space position to world (map) coordinates.
func _map_to_world(screen_pos: Vector2) -> Vector2:
	return (screen_pos - _map_offset) / _map_zoom

## Convert a world position to screen-space coordinates.
func _world_to_screen(world_pos: Vector2) -> Vector2:
	return world_pos * _map_zoom + _map_offset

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

## Clamp _map_offset so at least `margin` px of the systems AABB is always visible.
func _clamp_map_offset(margin: float = 80.0) -> void:
	if systems.is_empty():
		return
	var vp   := get_viewport().get_visible_rect().size
	var aabb := _systems_aabb()
	# Screen-space edges of the world AABB
	var sx0 := aabb.position.x * _map_zoom + _map_offset.x
	var sx1 := aabb.end.x      * _map_zoom + _map_offset.x
	var sy0 := aabb.position.y * _map_zoom + _map_offset.y
	var sy1 := aabb.end.y      * _map_zoom + _map_offset.y
	if sx1 < margin:        _map_offset.x += margin - sx1
	elif sx0 > vp.x - margin: _map_offset.x -= sx0 - (vp.x - margin)
	if sy1 < margin:        _map_offset.y += margin - sy1
	elif sy0 > vp.y - margin: _map_offset.y -= sy0 - (vp.y - margin)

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
		var dist := patrol_source_system.global_position.distance_to(patrol_waypoint_preview)
		var sys := patrol_source_system
		var f := maxi(sys.fighter_count, 1)
		var turns := Fleet.calculate_travel_time(dist, f, sys.bomber_count if f == sys.fighter_count else 0)
		system_info_label.text = "Click to set patrol waypoint — %d turns — Right-click or Escape to cancel" % turns
		queue_redraw()
		return
	if intercept_mode and intercept_source_system:
		intercept_point_preview += delta / _map_zoom
		var dist := intercept_source_system.global_position.distance_to(intercept_point_preview)
		var f := maxi(intercept_source_system.fighter_count, 1)
		var turns := Fleet.calculate_travel_time(dist, f, 0)
		system_info_label.text = "Click to set intercept point — arrives in %d turns — Right-click or Escape to cancel" % turns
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

## Compute UI scale factor from screen DPI.
## 160 dpi = 1.0x (mdpi baseline). Clamped to [1.0, 3.0].
func _compute_ui_scale() -> float:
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
	title.text = "Enter Player Name"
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
	space_btn.text = "SPACE"
	space_btn.custom_minimum_size = Vector2(180, 60)
	space_btn.add_theme_font_size_override("font_size", 22)
	action_row.add_child(space_btn)
	space_btn.pressed.connect(func(): _name_overlay_text += " "; _name_overlay_label.text = _name_overlay_text + "|")

	var ok_btn := Button.new()
	ok_btn.text = "OK"
	ok_btn.custom_minimum_size = Vector2(110, 60)
	ok_btn.add_theme_font_size_override("font_size", 24)
	action_row.add_child(ok_btn)
	ok_btn.pressed.connect(func():
		if is_instance_valid(_name_dialog_target):
			_name_dialog_target.text = _name_overlay_text
		_name_dialog_target = null
		_name_overlay.visible = false)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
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
			system_info_label.text = "Invalid placement! Must be within range of own system/station, away from others."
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
				system_info_label.text = "Patrol ordered to finish route."
			else:
				system_info_label.text = "Patrol already finishing route."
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


func _on_action_close_pressed() -> void:
	action_panel.visible = false
	patrol_panel.visible = false
	patrol_mode = false
	patrol_source_system = null
	intercept_panel.visible = false
	intercept_mode = false
	intercept_source_system = null


## Returns all patrol fleets (in transit) whose home system is `system_id`.
## A patrol's home is: source_system_id when outbound, target_system_id when inbound.
func _get_patrols_from_system(system_id: int) -> Array:
	var result: Array = []
	for fleet in fleets_in_transit:
		if not fleet.is_patrol or fleet.owner_id != current_player:
			continue
		var home_id := fleet.source_system_id if fleet.outbound else fleet.target_system_id
		if home_id == system_id:
			result.append(fleet)
	return result


## Returns the patrol fleet (owned by current_player) whose waypoint marker
## contains `pos`, or null if none.
func _get_patrol_at_waypoint(pos: Vector2) -> Fleet:
	for fleet in fleets_in_transit:
		if not fleet.is_patrol or fleet.owner_id != current_player:
			continue
		if pos.distance_to(fleet.waypoint) <= PATROL_WP_RADIUS + 4.0:
			return fleet
	return null


## Show patrol fleet info in status bar for the currently selected patrol.
func _show_patrol_selection_info() -> void:
	if selected_patrol_fleet == null:
		return
	var fleet := selected_patrol_fleet
	var leg := "outbound" if fleet.outbound else "returning home"
	var ships := "%d fighters" % fleet.fighter_count
	if fleet.bomber_count > 0:
		ships += ", %d bombers" % fleet.bomber_count
	var turns := fleet.get_turns_remaining(current_turn)
	var mode := "continuous" if fleet.cyclic else "finishing route"
	var hint := "  (double-click to order return)" if fleet.cyclic else ""
	var home_pos_s := _get_entity_position(fleet.source_system_id if fleet.outbound else fleet.target_system_id)
	var turns_home_s := turns
	if fleet.outbound and home_pos_s != Vector2.ZERO:
		var dist_wp_home_s := fleet.waypoint.distance_to(home_pos_s)
		turns_home_s += Fleet.calculate_travel_time(dist_wp_home_s, fleet.fighter_count, fleet.bomber_count)
	system_info_label.text = "Patrol selected [%s] — %s — %d turns remaining — %s — home in %d%s" % [ships, leg, turns, mode, turns_home_s, hint]


## Called when the "Patrol" button in the action panel is pressed.
## Enters patrol placement mode: player clicks a waypoint on the map.
func _on_patrol_pressed() -> void:
	if not selected_system or selected_system.owner_id != current_player:
		return
	patrol_source_system = selected_system
	patrol_mode = true
	action_panel.visible = false
	patrol_waypoint_preview = patrol_source_system.global_position
	system_info_label.text = "Click to set patrol waypoint — Right-click or Escape to cancel"
	queue_redraw()


## Called when the "Order Return" button in the action panel is pressed.
## Sets cyclic=false on all patrols from the selected system so they fly home and land.
func _on_cancel_patrol_pressed() -> void:
	if not selected_system:
		return
	var patrols = _get_patrols_from_system(selected_system.system_id)
	for fleet in patrols:
		fleet.cyclic = false
	# Refresh action panel to reflect new state
	_show_action_panel(selected_system)


## Opens the patrol configuration panel at the given world-space waypoint.
func _open_patrol_panel(waypoint: Vector2) -> void:
	if not patrol_source_system:
		return
	var sys := patrol_source_system
	# Show/hide fighter row
	var has_fighters := sys.fighter_count > 0
	patrol_fighter_label.visible = has_fighters
	patrol_fighter_slider.visible = has_fighters
	if has_fighters:
		patrol_fighter_slider.max_value = sys.fighter_count
		patrol_fighter_slider.value = sys.fighter_count
	else:
		patrol_fighter_slider.max_value = 0
		patrol_fighter_slider.value = 0
	# Show/hide bomber row
	var has_bombers := sys.bomber_count > 0
	patrol_bomber_label.visible = has_bombers
	patrol_bomber_slider.visible = has_bombers
	patrol_bomber_info_label.visible = has_bombers
	if has_bombers:
		patrol_bomber_slider.max_value = sys.bomber_count
		patrol_bomber_slider.value = 0
	else:
		patrol_bomber_slider.max_value = 0
		patrol_bomber_slider.value = 0
	patrol_cyclic_check.button_pressed = true
	_update_patrol_count_label()

	# Position panel outside the maximum possible sensor radius
	var vp_size = get_viewport().get_visible_rect().size
	var panel_size = patrol_panel.size
	if panel_size == Vector2.ZERO:
		panel_size = patrol_panel.custom_minimum_size
	var max_total: int = mini(sys.fighter_count + sys.bomber_count, ShipTypes.MAX_FLEET_SIZE)
	var max_sensor_r := minf(ShipTypes.SENSOR_MAX_RADIUS,
							 ShipTypes.SENSOR_BASE_PATROL + max_total * ShipTypes.SENSOR_PER_SHIP_PATROL)
	var margin := 20.0
	var offset := max_sensor_r + 20.0
	# Prefer right side; if that clips, try left, then just clamp
	var panel_pos := waypoint + Vector2(offset, -panel_size.y / 2.0)
	if panel_pos.x + panel_size.x + margin > vp_size.x:
		panel_pos.x = waypoint.x - offset - panel_size.x
	panel_pos.x = clamp(panel_pos.x, margin, vp_size.x - panel_size.x - margin)
	panel_pos.y = clamp(panel_pos.y, margin, vp_size.y - panel_size.y - margin)
	patrol_panel.position = panel_pos

	patrol_panel.visible = true
	patrol_mode = false  # Waypoint locked; no more preview movement


func _update_patrol_count_label() -> void:
	var f := int(patrol_fighter_slider.value)
	var b := int(patrol_bomber_slider.value)
	if f + b == 0:
		patrol_count_label.text = "No ships selected"
	elif b > 0:
		patrol_count_label.text = "%d fighters + %d bombers" % [f, b]
	else:
		patrol_count_label.text = "%d fighters" % f

	# Distance label: turns from home to waypoint
	if patrol_source_system:
		var dist := patrol_source_system.global_position.distance_to(patrol_waypoint_preview)
		var turns := Fleet.calculate_travel_time(dist, f, b)
		patrol_dist_label.text = "Waypoint: %d turns away" % turns
	else:
		patrol_dist_label.text = ""


func _on_patrol_slider_changed(_value: float) -> void:
	_update_patrol_count_label()
	queue_redraw()


## Called when the "Confirm" button in the patrol panel is pressed.
## Dispatches the patrol fleet.
func _on_patrol_confirm_pressed() -> void:
	if not patrol_source_system:
		patrol_panel.visible = false
		return
	var sys := patrol_source_system
	var fighters := int(patrol_fighter_slider.value)
	var bombers := int(patrol_bomber_slider.value)
	if fighters + bombers <= 0:
		patrol_panel.visible = false
		return
	# Clamp to available ships
	fighters = min(fighters, sys.fighter_count)
	bombers = min(bombers, sys.bomber_count)
	if fighters + bombers <= 0:
		patrol_panel.visible = false
		return

	# Deduct from system
	sys.fighter_count -= fighters
	sys.bomber_count -= bombers

	# Create patrol fleet
	var home_pos := sys.global_position
	var dist := home_pos.distance_to(patrol_waypoint_preview)
	var fleet := Fleet.new(current_player, fighters, sys.system_id, -1,
						   current_turn, dist, bombers)
	fleet.is_patrol = true
	fleet.waypoint = patrol_waypoint_preview
	fleet.outbound = true
	fleet.cyclic = patrol_cyclic_check.button_pressed
	fleets_in_transit.append(fleet)

	patrol_panel.visible = false
	patrol_source_system = null

	# Refresh UI
	_show_owned_system_info(sys)
	_update_fog_of_war()
	queue_redraw()


## Called when the "Cancel" button in the patrol panel is pressed.
func _on_patrol_cancel_pressed() -> void:
	patrol_panel.visible = false
	patrol_source_system = null
	patrol_mode = false
	queue_redraw()


## Called when the "Intercept" button in the action panel is pressed.
func _on_intercept_pressed() -> void:
	if not selected_system or selected_system.owner_id != current_player:
		return
	intercept_source_system = selected_system
	intercept_mode = true
	action_panel.visible = false
	intercept_point_preview = intercept_source_system.global_position
	system_info_label.text = "Click to set intercept point — Right-click or Escape to cancel"
	queue_redraw()


## Opens the intercept configuration panel at the locked intercept point.
func _open_intercept_panel(point: Vector2) -> void:
	if not intercept_source_system:
		return
	var sys := intercept_source_system
	var has_fighters := sys.fighter_count > 0
	intercept_fighter_label.visible = has_fighters
	intercept_fighter_slider.visible = has_fighters
	if has_fighters:
		intercept_fighter_slider.max_value = sys.fighter_count
		intercept_fighter_slider.value = sys.fighter_count
	else:
		intercept_fighter_slider.max_value = 0
		intercept_fighter_slider.value = 0
	var has_bombers := sys.bomber_count > 0
	intercept_bomber_label.visible = has_bombers
	intercept_bomber_slider.visible = has_bombers
	if has_bombers:
		intercept_bomber_slider.max_value = sys.bomber_count
		intercept_bomber_slider.value = 0
	else:
		intercept_bomber_slider.max_value = 0
		intercept_bomber_slider.value = 0
	_update_intercept_count_label()

	var vp_size := get_viewport().get_visible_rect().size
	var panel_size := intercept_panel.size
	if panel_size == Vector2.ZERO:
		panel_size = intercept_panel.custom_minimum_size
	var margin := 20.0
	var offset := ShipTypes.INTERCEPT_RADIUS + 60.0
	var panel_pos := point + Vector2(offset, -panel_size.y / 2.0)
	if panel_pos.x + panel_size.x + margin > vp_size.x:
		panel_pos.x = point.x - offset - panel_size.x
	panel_pos.x = clamp(panel_pos.x, margin, vp_size.x - panel_size.x - margin)
	panel_pos.y = clamp(panel_pos.y, margin, vp_size.y - panel_size.y - margin)
	intercept_panel.position = panel_pos

	intercept_panel.visible = true
	intercept_mode = false  # Point locked; no more preview movement


func _update_intercept_count_label() -> void:
	var f := int(intercept_fighter_slider.value)
	var b := int(intercept_bomber_slider.value)
	if f + b == 0:
		intercept_count_label.text = "No ships selected"
	elif b > 0:
		intercept_count_label.text = "%d fighters + %d bombers" % [f, b]
	else:
		intercept_count_label.text = "%d fighters" % f
	if intercept_source_system:
		var dist := intercept_source_system.global_position.distance_to(intercept_point_preview)
		var turns := Fleet.calculate_travel_time(dist, f if f > 0 else 1, b)
		intercept_dist_label.text = "Intercept point: %d turns away (turn %d)" % [turns, current_turn + turns]
	else:
		intercept_dist_label.text = ""


func _on_intercept_slider_changed(_value: float) -> void:
	_update_intercept_count_label()
	queue_redraw()


## Dispatches the intercept fleet.
func _on_intercept_confirm_pressed() -> void:
	if not intercept_source_system:
		intercept_panel.visible = false
		return
	var sys := intercept_source_system
	var fighters := int(intercept_fighter_slider.value)
	var bombers  := int(intercept_bomber_slider.value)
	fighters = min(fighters, sys.fighter_count)
	bombers  = min(bombers,  sys.bomber_count)
	if fighters + bombers <= 0:
		intercept_panel.visible = false
		return

	sys.fighter_count -= fighters
	sys.bomber_count  -= bombers

	var dist := sys.global_position.distance_to(intercept_point_preview)
	var fleet := Fleet.new(current_player, fighters, sys.system_id, -1,
						   current_turn, dist, bombers)
	fleet.is_intercept    = true
	fleet.intercept_point = intercept_point_preview
	fleets_in_transit.append(fleet)

	intercept_panel.visible = false
	intercept_source_system = null

	_show_owned_system_info(sys)
	_update_fog_of_war()
	queue_redraw()


func _on_intercept_cancel_pressed() -> void:
	intercept_panel.visible = false
	intercept_source_system = null
	intercept_mode = false
	queue_redraw()


const PATROL_WP_RADIUS := 12.0   # Waypoint marker click/draw radius
const PATROL_SHIP_SIZE := 9.0    # Fleet position triangle size

## Draw patrol route dashed lines, waypoint markers, fleet positions, and preview line.
## Called from PatrolOverlay._draw() — draws on canvas node `c` (z_index=5, above stars).
func _draw_patrol_routes_on(c: Node2D) -> void:
	if server_mode or not game_started:
		return
	const DASH_LEN := 10.0
	const GAP_LEN := 6.0
	const LINE_W := 2.0

	# Draw existing patrol routes visible to current player
	for fleet in fleets_in_transit:
		if not fleet.is_patrol:
			continue
		if fleet.owner_id != current_player:
			continue
		var home_id := fleet.source_system_id if fleet.outbound else fleet.target_system_id
		var home_sys := _find_system_node(home_id)
		if home_sys == null:
			continue
		var home_pos := home_sys.global_position
		var wp := fleet.waypoint
		var pcolor := players[fleet.owner_id].color
		var is_hovered := (hovered_patrol_fleet == fleet)
		var route_alpha := 0.7 if fleet.cyclic else 0.4
		var line_color := Color(pcolor.r, pcolor.g, pcolor.b, route_alpha)

		_draw_dashed_line_on(c, home_pos, wp, line_color, DASH_LEN, GAP_LEN, LINE_W)

		# ── Waypoint marker ────────────────────────────────────────────────
		# Cyclic = filled circle (●), one-shot = ring (◎, outer + inner cutout)
		var wp_fill_alpha := 0.85 if fleet.cyclic else 0.5
		if is_hovered:
			wp_fill_alpha = 1.0
		var wp_fill  := Color(pcolor.r, pcolor.g, pcolor.b, wp_fill_alpha)
		var wp_rim   := Color(1.0, 1.0, 1.0, 0.9 if is_hovered else 0.6)
		c.draw_circle(wp, PATROL_WP_RADIUS + 2.0, wp_rim)
		c.draw_circle(wp, PATROL_WP_RADIUS, wp_fill)
		if not fleet.cyclic:
			# Hollow centre for one-shot: cut out with background color approximation
			c.draw_circle(wp, PATROL_WP_RADIUS * 0.5, Color(0.08, 0.08, 0.12, 1.0))

		# ── Current fleet position marker ──────────────────────────────────
		var seg := _get_fleet_segment(fleet)
		if not seg.is_empty():
			var fleet_pos: Vector2 = seg["end"]
			var travel_dir: Vector2
			if fleet.outbound:
				travel_dir = (wp - home_pos).normalized()
			else:
				travel_dir = (home_pos - wp).normalized()
			if travel_dir == Vector2.ZERO:
				travel_dir = Vector2.RIGHT
			var perp := Vector2(-travel_dir.y, travel_dir.x)
			var tip  := fleet_pos + travel_dir * PATROL_SHIP_SIZE
			var bl   := fleet_pos - travel_dir * (PATROL_SHIP_SIZE * 0.4) + perp * (PATROL_SHIP_SIZE * 0.55)
			var br   := fleet_pos - travel_dir * (PATROL_SHIP_SIZE * 0.4) - perp * (PATROL_SHIP_SIZE * 0.55)
			c.draw_colored_polygon(PackedVector2Array([tip, bl, br]), Color(pcolor.r, pcolor.g, pcolor.b, 0.85))
			c.draw_polyline(PackedVector2Array([tip, bl, br, tip]), Color(1, 1, 1, 0.5), 1.0)

			# Sensor range circle — only when this patrol is selected
			if selected_patrol_fleet == fleet:
				var total_ships := fleet.fighter_count + fleet.bomber_count
				var sensor_r := minf(ShipTypes.SENSOR_MAX_RADIUS,
									  ShipTypes.SENSOR_BASE_PATROL + total_ships * ShipTypes.SENSOR_PER_SHIP_PATROL)
				c.draw_circle(fleet_pos, sensor_r, Color(pcolor.r, pcolor.g, pcolor.b, 0.07))
				c.draw_arc(fleet_pos, sensor_r, 0.0, TAU, 48,
						   Color(pcolor.r, pcolor.g, pcolor.b, 0.25), 1.5)

	# Draw persistent intercept markers (remain until combat report is dismissed)
	for m in _pending_intercept_markers:
		var ip: Vector2 = m["pos"]
		var pid: int = m["owner_id"]
		var pcolor := players[pid].color if pid >= 0 and pid < players.size() else Color(1, 1, 1)
		c.draw_circle(ip, ShipTypes.INTERCEPT_RADIUS, Color(pcolor.r, pcolor.g, pcolor.b, 0.08))
		c.draw_arc(ip, ShipTypes.INTERCEPT_RADIUS, 0.0, TAU, 32, Color(pcolor.r, pcolor.g, pcolor.b, 0.6), 2.0)
		var r2m := ShipTypes.INTERCEPT_RADIUS * 0.45
		c.draw_line(ip + Vector2(-r2m, -r2m), ip + Vector2(r2m, r2m), Color(pcolor.r, pcolor.g, pcolor.b, 0.8), 2.5)
		c.draw_line(ip + Vector2(r2m, -r2m), ip + Vector2(-r2m, r2m), Color(pcolor.r, pcolor.g, pcolor.b, 0.8), 2.5)

	# Draw dispatched intercept fleet routes
	for fleet in fleets_in_transit:
		if not fleet.is_intercept or fleet.owner_id != current_player:
			continue
		var home_pos := _get_entity_position(fleet.source_system_id)
		if home_pos == Vector2.ZERO:
			continue
		var ip := fleet.intercept_point
		var pcolor := players[fleet.owner_id].color
		_draw_dashed_line_on(c, home_pos, ip, Color(pcolor.r, pcolor.g, pcolor.b, 0.5), DASH_LEN, GAP_LEN, LINE_W)
		# Intercept radius circle + X marker
		c.draw_circle(ip, ShipTypes.INTERCEPT_RADIUS, Color(pcolor.r, pcolor.g, pcolor.b, 0.06))
		c.draw_arc(ip, ShipTypes.INTERCEPT_RADIUS, 0.0, TAU, 32, Color(pcolor.r, pcolor.g, pcolor.b, 0.4), 1.5)
		var r2 := ShipTypes.INTERCEPT_RADIUS * 0.45
		c.draw_line(ip + Vector2(-r2, -r2), ip + Vector2(r2, r2), Color(pcolor.r, pcolor.g, pcolor.b, 0.75), 2.0)
		c.draw_line(ip + Vector2(r2, -r2), ip + Vector2(-r2, r2), Color(pcolor.r, pcolor.g, pcolor.b, 0.75), 2.0)
		# Arrival turn label
		var font := ThemeDB.fallback_font
		var font_size := 13
		var label_txt := "T%d" % fleet.arrival_turn
		var text_size := font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		c.draw_string(font, ip + Vector2(ShipTypes.INTERCEPT_RADIUS + 4.0, text_size.y * 0.4),
					  label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(pcolor.r, pcolor.g, pcolor.b, 0.9))
		# Current fleet position triangle
		var seg := _get_fleet_segment(fleet)
		if not seg.is_empty():
			var fleet_pos: Vector2 = seg["end"]
			var travel_dir := (ip - home_pos).normalized()
			if travel_dir == Vector2.ZERO:
				travel_dir = Vector2.RIGHT
			var perp := Vector2(-travel_dir.y, travel_dir.x)
			var tip := fleet_pos + travel_dir * PATROL_SHIP_SIZE
			var bl  := fleet_pos - travel_dir * (PATROL_SHIP_SIZE * 0.4) + perp * (PATROL_SHIP_SIZE * 0.55)
			var br  := fleet_pos - travel_dir * (PATROL_SHIP_SIZE * 0.4) - perp * (PATROL_SHIP_SIZE * 0.55)
			c.draw_colored_polygon(PackedVector2Array([tip, bl, br]), Color(pcolor.r, pcolor.g, pcolor.b, 0.85))
			c.draw_polyline(PackedVector2Array([tip, bl, br, tip]), Color(1, 1, 1, 0.5), 1.0)

	# Draw intercept placement preview
	if (intercept_mode or intercept_panel.visible) and intercept_source_system:
		var src := intercept_source_system.global_position
		var dst := intercept_point_preview
		var pcolor := players[current_player].color
		_draw_dashed_line_on(c, src, dst, Color(pcolor.r, pcolor.g, pcolor.b, 0.5), DASH_LEN, GAP_LEN, LINE_W)
		c.draw_circle(dst, ShipTypes.INTERCEPT_RADIUS, Color(pcolor.r, pcolor.g, pcolor.b, 0.06))
		c.draw_arc(dst, ShipTypes.INTERCEPT_RADIUS, 0.0, TAU, 32, Color(pcolor.r, pcolor.g, pcolor.b, 0.55), 2.0)
		if intercept_mode:
			c.draw_circle(dst, 4.0, Color(pcolor.r, pcolor.g, pcolor.b, 0.8))

	# Draw placement preview line + scan circle
	if (patrol_mode or patrol_panel.visible) and patrol_source_system:
		var src := patrol_source_system.global_position
		var dst := patrol_waypoint_preview
		var pcolor := players[current_player].color
		_draw_dashed_line_on(c, src, dst, Color(pcolor.r, pcolor.g, pcolor.b, 0.5), DASH_LEN, GAP_LEN, LINE_W)
		if patrol_mode:
			c.draw_arc(dst, PATROL_WP_RADIUS, 0, TAU, 24, Color(pcolor.r, pcolor.g, pcolor.b, 0.6), 2.0)
		var total_prev: int
		if patrol_mode:
			total_prev = mini(patrol_source_system.fighter_count + patrol_source_system.bomber_count, ShipTypes.MAX_FLEET_SIZE)
		else:
			total_prev = mini(int(patrol_fighter_slider.value) + int(patrol_bomber_slider.value), ShipTypes.MAX_FLEET_SIZE)
		if total_prev == 0:
			total_prev = 1
		var scan_r := minf(ShipTypes.SENSOR_MAX_RADIUS,
						   ShipTypes.SENSOR_BASE_PATROL + total_prev * ShipTypes.SENSOR_PER_SHIP_PATROL)
		c.draw_circle(dst, scan_r, Color(pcolor.r, pcolor.g, pcolor.b, 0.07))
		c.draw_arc(dst, scan_r, 0.0, TAU, 48, Color(pcolor.r, pcolor.g, pcolor.b, 0.3), 1.5)


## Draw a dashed line on canvas node `c`.
func _draw_dashed_line_on(c: Node2D, from: Vector2, to: Vector2, color: Color,
						  dash_len: float, gap_len: float, width: float) -> void:
	var dir := (to - from)
	var total := dir.length()
	if total < 1.0:
		return
	dir = dir / total
	var step := dash_len + gap_len
	var pos := 0.0
	while pos < total:
		var dash_end: float = min(pos + dash_len, total)
		c.draw_line(from + dir * pos, from + dir * dash_end, color, width)
		pos += step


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
			if memory["owner_id"] < 0:
				owner_name = "Neutral"
			else:
				owner_name = players[int(memory["owner_id"])].player_name
		info_text = "%s - %s (last seen)" % [system.system_name, owner_name]
	elif system.owner_id < 0:
		if system.is_rebel:
			var eff_rate: int = max(ShipTypes.MIN_PRODUCTION_RATE, system.production_rate - system.rebel_production_decay)
			info_text = "%s - Rebel (+%d/turn, -%d/turn | reconquer costs -2 prod)" % [
				system.system_name, eff_rate, ShipTypes.REBELLION_PRODUCTION_DECAY
			]
		else:
			info_text = "%s - Neutral (potential: +%d/turn)" % [system.system_name, system.production_rate]
	else:
		info_text = "%s - %s (+%d/turn)" % [
			system.system_name, players[system.owner_id].player_name, system.production_rate
		]

	# Show known combat intel
	info_text += _format_intel_text(memory, system)

	# Show travel time if another system is selected
	if selected_system and selected_system != system:
		var distance = selected_system.get_distance_to(system)
		# Show both fighter-only and mixed fleet travel times
		var fighter_time = Fleet.calculate_travel_time(distance, 1, 0)
		var bomber_time = Fleet.calculate_travel_time(distance, 1, 1)
		if fighter_time != bomber_time:
			info_text += " [F:%d B:%d turns]" % [fighter_time, bomber_time]
		else:
			info_text += " [%d turns]" % fighter_time

	system_info_label.text = info_text


func _on_system_hover_ended(_system: StarSystem) -> void:
	if combat_report_screen.visible:
		return
	if selected_system and selected_system.owner_id == current_player:
		_show_owned_system_info(selected_system)
	else:
		system_info_label.text = ""


func _start_send_fleet(source: StarSystem, target: StarSystem) -> void:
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
	queue_redraw()

	# Position panel to not obscure stars or arrow
	_position_send_panel()

	_update_send_count_label()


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

	var text = "Send %d fighters" % fighters
	if morale < 1.0 and fighters > 0:
		text += " (%d%% morale)" % int(morale * 100)
	if bombers > 0:
		text += ", %d bombers" % bombers
	text += " (arrives in %d turns)" % max(1, travel_time)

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
			text += "\nSHIELD: BLOCKED"
		elif any_f_blocked:
			text += "\nSHIELD: Fighters BLOCKED"
			if total_b_loss > 0:
				text += ", -%d B" % total_b_loss
		else:
			var loss_parts: Array = []
			if total_f_loss > 0:
				loss_parts.append("-%d F" % total_f_loss)
			if total_b_loss > 0:
				loss_parts.append("-%d B" % total_b_loss)
			if any_b_blocked:
				loss_parts.append("B BLOCKED")
			if loss_parts.size() > 0:
				text += "\nSHIELD: " + ", ".join(loss_parts)

	send_count_label.text = text


## Get all enemy shield line crossings for a fleet path.
## Returns Array of shield effect Dictionaries from calculate_shield_effect.
func _get_shield_crossings(source_pos: Vector2, target_pos: Vector2,
						   fleet_owner: int, fighters: int, bombers: int) -> Array:
	var crossings: Array = []
	for line in shield_lines:
		if line["owner_id"] == fleet_owner:
			continue  # Own shield lines don't affect own fleets
		var pos_a = _get_entity_position(line["system_a"])
		var pos_b = _get_entity_position(line["system_b"])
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
			system_info_label.text = "Fleet blocked by enemy shield line!"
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
			system_info_label.text = "Fleet blocked by enemy shield line!"
			return

	var distance: float = source_pos.distance_to(target_pos)
	var remaining_f: int = available_f
	var remaining_b: int = available_b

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

	# Multiplayer: send as a single order (server creates one fleet)
	if _network_backend != null:
		_network_backend.send_fleet(_get_send_source_id(), _get_send_target_id(), available_f, available_b)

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
	var fighters = int(fighter_slider.value)
	var bombers = int(bomber_slider.value) if bomber_slider.visible else 0

	if fighters <= 0 and bombers <= 0:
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
		system_info_label.text = "Fleet blocked by enemy shield line!"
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
		bombers
	)

	# Remove ships from source
	if send_source_system:
		send_source_system.remove_fighters(fighters)
		send_source_system.remove_bombers(bombers)
	elif send_source_station_idx >= 0:
		var src = stations[send_source_station_idx]
		src["fighter_count"] = max(0, src["fighter_count"] - fighters)
		src["bomber_count"] = max(0, src["bomber_count"] - bombers)
	fleets_in_transit.append(fleet)

	# Multiplayer: notify server. Local state is optimistic and will be
	# reconciled when the server sends back the post-turn state.
	if _network_backend != null:
		_network_backend.send_fleet(source_id, target_id, fighters, bombers)

	# Update UI
	send_panel.visible = false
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
	show_fleet_arrow = false
	queue_redraw()
	send_source_system = null
	send_target_system = null
	send_source_station_idx = -1
	send_target_station_idx = -1


func _on_end_turn_pressed() -> void:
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
			end_turn_button.text = "Submit Orders"
			end_turn_button.tooltip_text = "Submit your orders for this turn (24-hour deadline starts on first submission)"
			return
		# Multiplayer: submit turn to server and wait
		_network_backend.end_turn()
		_mp_orders_submitted = true
		if _mp_slow_mode:
			end_turn_button.text = "Retract Orders"
			end_turn_button.disabled = false
		else:
			end_turn_button.disabled = true
			end_turn_button.text = "Waiting..."
		return

	_advance_to_next_player()


func _advance_to_next_player() -> void:
	current_player += 1

	if current_player >= player_count:
		# All players have taken their turn, process end of round
		_process_turn_end()
		current_player = 0
		current_turn += 1
		# Auto-save after each full round (single-player only)
		if not server_mode and _network_backend == null:
			save_game("autosave")

	# Check for game over (only early-check for all-AI games; humans see reports first)
	if _is_all_ai():
		if _check_victory():
			return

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


func _execute_ai_turn() -> void:
	var player = players[current_player]

	# Update fog of war for AI decisions (already done for display in spectator mode)
	if not _is_all_ai():
		_update_fog_of_war()

	# Get AI decisions
	var decisions = AiController.execute_turn(
		current_player,
		player.ai_tactic,
		systems,
		fleets_in_transit,
		system_memory,
		shield_lines,
		shield_activations,
		stations
	)

	# Apply production changes
	for change in decisions["production_changes"]:
		var sys = systems[change["system_id"]]
		if sys.owner_id != current_player:
			continue
		if change.has("shield_partner"):
			# AI wants to activate a shield line
			var partner = systems[change["shield_partner"]]
			_try_activate_shield(sys, partner)
		elif change.has("mode"):
			sys.set_production_mode(change["mode"])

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
		var target_pos = _get_entity_position(target_id)
		var distance = source.global_position.distance_to(target_pos)
		var fleet = Fleet.new(
			current_player,
			fighters,
			source.system_id,
			target_id,
			current_turn,
			distance,
			bombers
		)

		source.remove_fighters(fighters)
		source.remove_bombers(bombers)
		fleets_in_transit.append(fleet)

	# Advance to next player
	_advance_to_next_player()


func _show_combat_report() -> void:
	if not pending_combat_reports.has(current_player):
		return
	var player_reports = pending_combat_reports[current_player]
	if current_report_index >= player_reports.size():
		return

	var report_data = player_reports[current_report_index]

	# Set title to system name with decorative lines
	combat_report_title.text = "=== %s ===" % report_data["system_name"]

	# Build structured report text
	var report_text = ""

	if report_data.get("is_no_contact", false):
		report_text += "INTERCEPT FLEET LOST\n"
		report_text += "%s  •  %s\n\n" % [
			report_data["attacker_name"],
			_format_fb(report_data["attacker_fighters"], report_data["attacker_bombers"])
		]
		report_text += "No enemy fleet in intercept radius.\nAll ships lost."

	elif report_data.get("is_station_loss", false):
		# Station loss report (SS-39): fleet arrived at destroyed station
		report_text += "FLEET LOST\n"
		report_text += "%s  •  %s\n\n" % [
			report_data["fleet_owner_name"],
			_format_fb(report_data["lost_fighters"], report_data["lost_bombers"])
		]
		report_text += "Target station destroyed.\nAll ships lost."

	elif report_data.get("is_rebellion", false):
		# Rebellion-specific format
		report_text += "REBELLION!\n"
		report_text += "Rebels: %s\n\n" % _format_fb(report_data["attacker_fighters"], 0)

		report_text += "GARRISON\n"
		report_text += "%s  •  %s\n\n" % [
			report_data["defender_name"],
			_format_fb(report_data["defender_fighters"], report_data["defender_bombers"])
		]

		report_text += "LOSSES\n"
		report_text += "Rebels: %s\n" % _format_fb(
			report_data["attacker_fighter_losses"], 0
		)
		report_text += "Garrison: %s\n\n" % _format_fb(
			report_data["defender_fighter_losses"],
			report_data["defender_bomber_losses"]
		)

		report_text += "OUTCOME\n"
		if report_data["winner_name"] == "Rebels":
			report_text += "Rebels seize control with %s" % _format_fb(
				report_data["remaining_fighters"], 0
			)
		else:
			report_text += "%s holds with %s" % [
				report_data["winner_name"],
				_format_fb(report_data["remaining_fighters"], report_data["remaining_bombers"])
			]
	else:
		# Standard combat report format
		report_text += "DEFENDER\n"
		report_text += "%s  •  %s\n\n" % [
			report_data["defender_name"],
			_format_fb(report_data["defender_fighters"], report_data["defender_bombers"])
		]
		report_text += "ATTACKER\n"
		var attacker_morale = report_data.get("attacker_fighter_morale", 1.0)
		var att_f = report_data["attacker_fighters"]
		var att_b = report_data["attacker_bombers"]
		if attacker_morale < 1.0 and att_f > 0:
			var parts: Array[String] = []
			parts.append("%d F (%d%% morale)" % [att_f, int(attacker_morale * 100)])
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
			report_text += "BATTERIES\n"
			report_text += "Destroyed %s\n\n" % _format_fb(bat_f_kills, bat_b_kills)

		report_text += "LOSSES\n"
		report_text += "Attacker: %s\n" % _format_fb(
			report_data["attacker_fighter_losses"],
			report_data["attacker_bomber_losses"]
		)
		report_text += "Defender: %s\n\n" % _format_fb(
			report_data["defender_fighter_losses"],
			report_data["defender_bomber_losses"]
		)

		if report_data["production_damage"] > 0:
			report_text += "BOMBER DAMAGE\n"
			report_text += "Production reduced by %d\n\n" % report_data["production_damage"]

		if report_data.get("conquest_production_loss", 0) > 0 and report_data["system_id"] >= 0:
			report_text += "CONQUEST\n"
			report_text += "Production reduced by %d\n\n" % report_data["conquest_production_loss"]

		report_text += "OUTCOME\n"
		report_text += "%s wins with %s" % [
			report_data["winner_name"],
			_format_fb(report_data["remaining_fighters"], report_data["remaining_bombers"])
		]

		# SS-38: Survivors lost with destroyed station
		var surv_f = report_data.get("survivors_lost_fighters", 0)
		var surv_b = report_data.get("survivors_lost_bombers", 0)
		if surv_f > 0 or surv_b > 0:
			report_text += "\n\nSURVIVORS LOST\n"
			report_text += "%s lost with station" % _format_fb(surv_f, surv_b)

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
	elif report_data.has("report_position"):
		combat_report_position = report_data["report_position"]

	# Position the panel near the system/station
	_position_combat_report_panel()

	combat_report_screen.visible = true
	end_turn_button.disabled = true


func _position_combat_report_panel() -> void:
	if combat_report_position == Vector2.ZERO:
		return

	# Resize panel to fit content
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

	# In multiplayer the server determines victory and sends game_over.
	# Also check if the local player was eliminated (had combat reports but no winner yet).
	if _network_backend != null:
		_network_backend.reports_acked()  # acknowledge delivery of any reconnect reports
		if players[current_player].is_eliminated:
			_show_eliminated()
		return
	_check_victory()


func _on_help_pressed() -> void:
	var chapters: Dictionary = HELP_CHAPTERS_DE if help_language == "de" else HELP_CHAPTERS_EN
	help_title_label.text = "Spielanleitung" if help_language == "de" else "Game Manual"
	# Rebuild chapter buttons
	for child in help_chapter_list.get_children():
		child.queue_free()
	var first_key := ""
	for key: String in chapters:
		if first_key == "":
			first_key = key
		var btn := Button.new()
		btn.text = key
		btn.theme_override_font_sizes["font_size"] = 15
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.size_flags_horizontal = Control.SIZE_FILL
		btn.pressed.connect(_on_help_chapter_pressed.bind(key))
		help_chapter_list.add_child(btn)
	# Preserve previously selected chapter across language switches
	var select_key: String = _help_selected_chapter if chapters.has(_help_selected_chapter) else first_key
	_on_help_chapter_pressed(select_key)
	help_screen.visible = true


func _on_help_chapter_pressed(chapter_key: String) -> void:
	_help_selected_chapter = chapter_key
	var chapters: Dictionary = HELP_CHAPTERS_DE if help_language == "de" else HELP_CHAPTERS_EN
	help_text_label.text = chapters.get(chapter_key, "")
	var keys := chapters.keys()
	for i in help_chapter_list.get_child_count():
		var btn := help_chapter_list.get_child(i) as Button
		if btn == null:
			continue
		btn.modulate = BTN_ACTIVE if keys[i] == chapter_key else BTN_AVAILABLE


func _on_close_help_pressed() -> void:
	help_screen.visible = false


func _on_language_de_pressed() -> void:
	help_language = "de"
	_update_language_buttons()
	if help_screen.visible:
		_on_help_pressed()


func _on_language_en_pressed() -> void:
	help_language = "en"
	_update_language_buttons()
	if help_screen.visible:
		_on_help_pressed()


func _update_language_buttons() -> void:
	var de_btn: Button = $HUD/SetupScreen/Scroll/VBox/LanguageBox/DeutschButton
	var en_btn: Button = $HUD/SetupScreen/Scroll/VBox/LanguageBox/EnglishButton
	_opt_btn(de_btn, help_language == "de")
	_opt_btn(en_btn, help_language == "en")


## Standing orders — Order mode toggle
func _on_orders_pressed() -> void:
	if game_ended or transition_screen.visible:
		return
	if order_mode:
		_exit_order_mode()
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
	system_info_label.text = "ORDER MODE: Click an owned system/station as source..."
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
	if source_id == target_id:
		system_info_label.text = "Source and target must be different!"
		return

	# Check unique source constraint (skip if editing the same order)
	if edit_idx < 0 and _source_has_order(source_id):
		system_info_label.text = "This source already has an order! Edit the existing one."
		return

	order_editing_idx = edit_idx
	var src_name = _get_entity_display_name(source_id)
	var tgt_name = _get_entity_display_name(target_id)

	order_title_label.text = "Order: %s -> %s" % [src_name, tgt_name]
	fighter_garrison_label.text = "Fighter Garrison:"
	bomber_garrison_label.text = "Bomber Garrison:"
	split_send_button.text = "Send Fighter/Bomber separately"
	save_order_button.text = "Save"
	delete_order_button.text = "Delete"
	cancel_order_button.text = "Cancel"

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
		order_info_label.text = "Sends: all ships each turn"
	else:
		order_info_label.text = "Sends: all above %dF %dB each turn" % [fg, bg]


func _on_split_send_toggled() -> void:
	order_split_send = not order_split_send
	_set_button_highlighted(split_send_button, order_split_send)


func _on_order_slider_changed(_value: float) -> void:
	_update_order_info_label()


func _on_save_order_pressed() -> void:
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

	order_config_panel.visible = false
	order_editing_idx = -1
	_deselect_order_source()
	# Stay in order mode for easy chaining
	order_mode_phase = 0
	order_pending_source_id = -1
	system_info_label.text = "ORDER MODE: Click an owned system/station as source..."
	queue_redraw()


func _on_delete_order_pressed() -> void:
	if order_editing_idx >= 0 and standing_orders.has(current_player):
		if order_editing_idx < standing_orders[current_player].size():
			standing_orders[current_player].remove_at(order_editing_idx)
	order_config_panel.visible = false
	order_editing_idx = -1
	selected_order_idx = -1
	_deselect_order_source()
	order_mode_phase = 0
	order_pending_source_id = -1
	system_info_label.text = "ORDER MODE: Click an owned system/station as source..."
	queue_redraw()


func _on_cancel_order_pressed() -> void:
	order_config_panel.visible = false
	order_editing_idx = -1
	_deselect_order_source()
	# Stay in order mode
	order_mode_phase = 0
	order_pending_source_id = -1
	system_info_label.text = "ORDER MODE: Click an owned system/station as source..."


## Create an instant order (double-click shortcut, garrison 0/0, split_send=true)
func _create_instant_order(source_id: int, target_id: int) -> void:
	if source_id == target_id:
		system_info_label.text = "Source and target must be different!"
		return
	if _source_has_order(source_id):
		system_info_label.text = "This source already has an order! Edit the existing one."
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
	_deselect_order_source()
	# Stay in order mode, reset phase
	order_mode_phase = 0
	order_pending_source_id = -1
	system_info_label.text = "ORDER MODE: Order created! Click next source..."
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
			system.process_production(bonus)
		elif system.is_rebel:
			system.process_production()

	# 2. Rebellions (after production, before fleet arrival)
	_process_rebellions()

	# 2a. Fleet scan (discover stations while in transit)
	_perform_fleet_scan()

	# 3. Process arriving fleets (renumbered from 2)
	var arriving_fleets: Dictionary = {}  # system_id -> Array[Fleet]
	var arriving_at_stations: Dictionary = {}  # station_idx -> Array[Fleet]
	var remaining_fleets: Array[Fleet] = []

	for fleet in fleets_in_transit:
		if fleet.has_arrived(current_turn + 1):  # +1 because turn increments after this
			# Intercept fleets resolve combat in free space then are always destroyed
			if fleet.is_intercept:
				_resolve_intercept_combat(fleet, fleets_in_transit)
				continue  # never appended -> fleet destroyed
			# Patrol fleets loop back immediately — no combat or attrition at waypoint
			if fleet.is_patrol:
				# Non-cyclic inbound fleet arriving home: land normally
				if not fleet.outbound and not fleet.cyclic:
					fleet.is_patrol = false
					# source_system_id was -1 (waypoint sentinel); set to target so
					# shield attrition gets a degenerate (zero-length) segment -> no damage.
					fleet.source_system_id = fleet.target_system_id
					# Fall through to normal arrival processing below
				else:
					_requeue_patrol_fleet(fleet)
					remaining_fleets.append(fleet)
					continue
			# Apply shield attrition before arrival
			_apply_shield_attrition(fleet)
			# Drop fleets reduced to 0 ships by shields
			if fleet.fighter_count <= 0 and fleet.bomber_count <= 0:
				continue
			var target_id = fleet.target_system_id
			if _is_station_id(target_id):
				# Fleet targeting a station
				var station_id = target_id - STATION_ID_OFFSET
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
		var src_pos := _get_entity_position(fleet.source_system_id)
		var tgt_pos := _get_entity_position(fleet.target_system_id)
		if src_pos == Vector2.ZERO or tgt_pos == Vector2.ZERO:
			continue
		var key := _fleet_key(fleet)
		var sig := fleet.fighter_count + fleet.bomber_count * 1.5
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
	# Remove any fleets destroyed by intercept combat
	fleets_in_transit = fleets_in_transit.filter(
		func(f: Fleet) -> bool: return f.fighter_count > 0 or f.bomber_count > 0)

	# 3a. Process fleet arrivals at stations
	_process_station_fleet_arrivals(arriving_at_stations)

	# 4. Resolve combats
	for system_id in arriving_fleets:
		var system = systems[system_id]
		var fleets_here = arriving_fleets[system_id]
		var old_owner = system.owner_id
		var old_fighters = system.fighter_count
		var old_bombers = system.bomber_count
		var old_batteries = system.battery_count

		var merged = Combat.merge_fleets_by_owner(fleets_here)

		# Save original forces before combat modifies the dict
		var reinforcement_fighters = 0
		var reinforcement_bombers = 0
		if merged.has(old_owner):
			reinforcement_fighters = merged[old_owner]["fighters"]
			reinforcement_bombers = merged[old_owner]["bombers"]

		var original_attacker_forces = {}
		for aid in merged.keys():
			if aid != old_owner:
				original_attacker_forces[aid] = {
					"fighters": merged[aid]["fighters"],
					"bombers": merged[aid]["bombers"],
				}

		var eff_batteries = _get_effective_battery_count(system)
		var result = Combat.resolve_system_combat(system, merged, eff_batteries)

		# Track rebel state before modifying (used for extra reconquest penalty)
		var was_rebel: bool = system.is_rebel

		# Apply results to system
		system.owner_id = result["winner"]
		system.fighter_count = result["remaining_fighters"]
		system.bomber_count = result["remaining_bombers"]

		# Apply conquest penalty (FUT-08) — only for player-owned systems (PR-11)
		var conquest_production_loss: int = 0
		if result["conquest_occurred"] and result["winner"] >= 0:
			system.apply_conquest_penalty()
			conquest_production_loss += ShipTypes.CONQUEST_PRODUCTION_LOSS
			# Batteries take 50% damage on conquest
			if system.battery_count > 0:
				system.battery_count = system.battery_count / 2  # Integer division rounds down
			system.set_production_mode(StarSystem.ProductionMode.FIGHTERS)

		# Extra penalty for reconquering a rebel system (RB-14)
		# Rebel systems are neutral so conquest_occurred is false (PR-11),
		# but reconquest should cost the full -2 (base + war damage).
		if was_rebel and result["winner"] >= 0:
			system.apply_conquest_penalty()
			system.apply_rebel_reconquest_penalty()
			conquest_production_loss += ShipTypes.CONQUEST_PRODUCTION_LOSS + 1
			system.set_production_mode(StarSystem.ProductionMode.FIGHTERS)

		# Apply production damage from bombers (FUT-12)
		if result["production_damage"] > 0:
			system.apply_production_damage(result["production_damage"])

		system.update_visuals()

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
				"defender_name": _get_owner_name(stage["defender_id"]),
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
				"winner_name": _get_owner_name(stage["stage_winner"]),
				"remaining_fighters": stage["remaining_fighters"],
				"remaining_bombers": stage["remaining_bombers"],
				"batteries_before": stage["batteries_before"],
				"batteries_after": system.battery_count if is_last_stage else stage["batteries_after"],
				"production_damage": result["production_damage"] if is_last_stage else 0,
				"conquest_occurred": result["conquest_occurred"] if is_last_stage else false,
				"conquest_production_loss": conquest_production_loss if is_last_stage else 0
			}

			# Add this stage's attacker and defender to cumulative tracking
			if stage["attacker_id"] >= 0 and stage["attacker_id"] not in cumulative_involved:
				cumulative_involved.append(stage["attacker_id"])
			if stage["defender_id"] >= 0 and stage["defender_id"] not in cumulative_involved:
				cumulative_involved.append(stage["defender_id"])

			# All players involved so far receive the report (information continuity)
			for player_id in cumulative_involved:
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

		for player_id in all_involved:
			if not system_memory.has(player_id):
				system_memory[player_id] = {}
			system_memory[player_id][system_id] = {
				"owner_id": system.owner_id,
				"fighter_count": system.fighter_count,
				"bomber_count": system.bomber_count,
				"battery_count": system.battery_count,
				"has_batteries": system.battery_count > 0
			}

	# 5. Check shield breaks after combat
	_check_shield_breaks()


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
		var idx = _find_station_by_id(entity_id - STATION_ID_OFFSET)
		if idx >= 0:
			stations[idx]["shield_activate_progress"] = progress
	else:
		if entity_id >= 0 and entity_id < systems.size():
			systems[entity_id].shield_activate_progress = progress


## Reset a shield activation endpoint (system -> FIGHTERS mode, station -> clear flag)
func _reset_shield_activate_endpoint(entity_id: int) -> void:
	if _is_station_id(entity_id):
		var idx = _find_station_by_id(entity_id - STATION_ID_OFFSET)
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
		home_pos = _get_entity_position(home_id)
		dist = fleet.waypoint.distance_to(home_pos) if home_pos != Vector2.ZERO else 1.0
		fleet.source_system_id = -1
		fleet.target_system_id = home_id
		fleet.outbound = false
	else:
		# Arriving at home -> start outbound leg
		var home_id := fleet.target_system_id
		home_pos = _get_entity_position(home_id)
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
			src_pos = _get_entity_position(fleet.source_system_id)
			tgt_pos = fleet.waypoint
		else:
			src_pos = fleet.waypoint
			tgt_pos = _get_entity_position(fleet.target_system_id)
	elif fleet.is_intercept:
		src_pos = _get_entity_position(fleet.source_system_id)
		tgt_pos = fleet.intercept_point
	else:
		src_pos = _get_entity_position(fleet.source_system_id)
		tgt_pos = _get_entity_position(fleet.target_system_id)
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

		# Engage — no defender bonus in free space, no batteries
		var result = Combat.resolve_combat(
			intercept.fighter_count, intercept.bomber_count, intercept.owner_id,
			target.fighter_count, target.bomber_count, target.owner_id,
			0, intercept.get_fighter_morale(), 1.0)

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
	var source_pos = _get_entity_position(fleet.source_system_id)
	var target_pos = _get_entity_position(fleet.target_system_id)

	for line in shield_lines:
		if line["owner_id"] == fleet.owner_id:
			continue  # Own shields don't affect own fleets

		var pos_a = _get_entity_position(line["system_a"])
		var pos_b = _get_entity_position(line["system_b"])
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

			# Apply blockade: blocked ships are lost
			if effect["fighter_blocked"]:
				fleet.fighter_count = 0
			else:
				fleet.fighter_count = max(0, fleet.fighter_count - effect["fighter_losses"])

			if effect["bomber_blocked"]:
				fleet.bomber_count = 0
			else:
				fleet.bomber_count = max(0, fleet.bomber_count - effect["bomber_losses"])

			# Fleet destroyed - will be dropped when checking total ships
			if fleet.fighter_count <= 0 and fleet.bomber_count <= 0:
				break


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
		var power: float = power_scores[player_id]
		if avg_power <= 0.0 or power <= avg_power * ShipTypes.REBELLION_DOMINANCE_FACTOR:
			continue

		var power_ratio: float = power / avg_power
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

				if combat_result.winner_id != player_id:
					# Rebels won — system becomes neutral and starts producing fighters
					system.is_rebel = true
					system.rebel_production_decay = 0
					system.set_production_mode(StarSystem.ProductionMode.FIGHTERS)

				system.update_visuals()

				# Update FoW memory so player sees known garrison after rebellion
				if not system_memory.has(player_id):
					system_memory[player_id] = {}
				system_memory[player_id][system.system_id] = {
					"owner_id": system.owner_id,
					"fighter_count": combat_result.remaining_fighters,
					"bomber_count": combat_result.remaining_bombers,
					"battery_count": system.battery_count,
					"has_batteries": system.battery_count > 0
				}

				# Build rebellion report (garrison_f/b already reflect post-defection numbers)
				var report_data = {
					"system_name": system.system_name,
					"system_id": system.system_id,
					"is_rebellion": true,
					"defender_name": players[player_id].player_name,
					"defender_fighters": garrison_f,
					"defender_bombers": garrison_b,
					"defender_fighter_losses": garrison_f - (combat_result.remaining_fighters if combat_result.winner_id == player_id else 0),
					"defender_bomber_losses": garrison_b - (combat_result.remaining_bombers if combat_result.winner_id == player_id else 0),
					"attacker_name": "Rebels",
					"attacker_fighters": rebel_fighters,  # includes defectors
					"attacker_bombers": 0,
					"attacker_fighter_losses": rebel_fighters - (combat_result.remaining_fighters if combat_result.winner_id == -1 else 0),
					"attacker_bomber_losses": 0,
					"attacker_fighter_morale": 1.0,
					"battery_fighter_kills": 0,
					"battery_bomber_kills": 0,
					"winner_name": "Rebels" if combat_result.winner_id != player_id else players[player_id].player_name,
					"remaining_fighters": combat_result.remaining_fighters,
					"remaining_bombers": combat_result.remaining_bombers,
					"batteries_before": 0,
					"batteries_after": 0,
					"production_damage": 0,
					"conquest_occurred": false
				}

				if not pending_combat_reports.has(player_id):
					pending_combat_reports[player_id] = []
				pending_combat_reports[player_id].append(report_data)

	# Check shield breaks after rebellions
	_check_shield_breaks()


func _get_owner_name(owner_id: int) -> String:
	if owner_id < 0:
		return "Neutral"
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


func _check_victory() -> bool:
	if game_victory_condition == "conquest":
		var system_counts: Dictionary = {}
		for i in range(player_count):
			system_counts[i] = 0
		for system in systems:
			if system.owner_id >= 0:
				system_counts[system.owner_id] += 1
		var players_with_systems: Array[int] = []
		for player_id in system_counts:
			if system_counts[player_id] > 0:
				players_with_systems.append(player_id)
		# Fleets keep a player alive — stations do NOT (can't produce without a home system)
		for fleet in fleets_in_transit:
			if fleet.owner_id not in players_with_systems:
				players_with_systems.append(fleet.owner_id)
		if players_with_systems.size() == 1:
			_show_game_over(players_with_systems[0])
			return true
		return false

	# Dominance victory: basis = ALL map systems (incl. neutral + rebel)
	var threshold := 0.75 if game_victory_condition == "dom75" else 0.60
	var total_prod := 0.0
	for system in systems:
		total_prod += system.production_rate
	if total_prod <= 0.0:
		return false
	var prod_per_player: Dictionary = {}
	for i in range(player_count):
		prod_per_player[i] = 0.0
	for system in systems:
		if system.owner_id >= 0:
			prod_per_player[system.owner_id] += system.production_rate
	for pid in prod_per_player:
		if prod_per_player[pid] / total_prod >= threshold:
			_show_game_over(pid)
			return true
	return false


func _show_game_over(winner_id: int) -> void:
	game_ended = true
	if server_mode:
		game_over.emit(winner_id)
		return
	# Show map from winner's perspective
	current_player = winner_id
	_update_fog_of_war()
	_update_ui()
	queue_redraw()
	transition_screen.visible = false
	game_over_blocker.visible = true
	game_over_screen.visible = true
	winner_label.text = "%s Wins!" % players[winner_id].player_name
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
					draw_line(start_pos, end_pos, Color(0.5, 0.5, 0.5, 0.3), 1.5)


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

	draw_line(start_pos, end_pos, base_color, width)


## Check if a shield endpoint (system or station) is visible
func _is_shield_endpoint_visible(entity_id: int) -> bool:
	if _is_station_id(entity_id):
		var idx = _find_station_by_id(entity_id - STATION_ID_OFFSET)
		if idx >= 0:
			return _is_station_visible_to(stations[idx], current_player)
		return false
	if entity_id >= 0 and entity_id < systems.size():
		return systems[entity_id].visible
	return false


## Check if a shield endpoint is currently directly visible (not just remembered)
func _is_shield_endpoint_currently_visible(entity_id: int) -> bool:
	if _is_station_id(entity_id):
		var idx = _find_station_by_id(entity_id - STATION_ID_OFFSET)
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
			var neighbor_pos = _get_entity_position(neighbor_id)
			var dist = system.global_position.distance_to(neighbor_pos)
			var density = Combat.calculate_shield_density(dist)
			support += _get_entity_battery_count(neighbor_id) * density * ShipTypes.SHIELD_BATTERY_SUPPORT_FACTOR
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

## Find a StarSystem node by system_id (safe for FoW-filtered arrays).
## Uses linear search so it works even when systems[] is not indexed by system_id.
func _find_system_node(sid: int) -> StarSystem:
	for sys in systems:
		if sys.system_id == sid:
			return sys
	return null


## Get position for any entity (system or station) by ID
func _get_entity_position(entity_id: int) -> Vector2:
	if entity_id >= STATION_ID_OFFSET:
		var idx = _find_station_by_id(entity_id - STATION_ID_OFFSET)
		if idx >= 0:
			return stations[idx]["position"]
		return Vector2.ZERO
	var sys = _find_system_node(entity_id)
	return sys.global_position if sys else Vector2.ZERO


## Get owner for any entity by ID
func _get_entity_owner(entity_id: int) -> int:
	if entity_id >= STATION_ID_OFFSET:
		var idx = _find_station_by_id(entity_id - STATION_ID_OFFSET)
		if idx >= 0:
			return stations[idx]["owner_id"]
		return -1
	var sys = _find_system_node(entity_id)
	return sys.owner_id if sys else -1


## Check if an entity ID refers to a station
func _is_station_id(entity_id: int) -> bool:
	return entity_id >= STATION_ID_OFFSET


## Get battery count for any entity by ID
func _get_entity_battery_count(entity_id: int) -> int:
	if entity_id >= STATION_ID_OFFSET:
		var idx = _find_station_by_id(entity_id - STATION_ID_OFFSET)
		if idx >= 0:
			return stations[idx]["battery_count"]
		return 0
	var sys = _find_system_node(entity_id)
	return sys.battery_count if sys else 0


## Convert ships to fighter-equivalents (FÄ): 1 bomber = 2 FÄ
func _ships_to_fae(fighters: int, bombers: int) -> int:
	return fighters + bombers * 2


## Count stations owned by a player (including under construction)
func _count_player_stations(player_id: int) -> int:
	var count = 0
	for station in stations:
		if station["owner_id"] == player_id:
			count += 1
	return count


## Find station at a position (for click detection)
func _find_station_at(pos: Vector2) -> int:
	for i in range(stations.size()):
		if pos.distance_to(stations[i]["position"]) <= STATION_CLICK_RADIUS:
			return i
	return -1


## Check if a station is visible to a player
func _is_station_visible_to(station: Dictionary, player_id: int) -> bool:
	# Own stations always visible
	if station["owner_id"] == player_id:
		return true
	# Discovered stations are permanently visible
	if player_id in station["discovered_by"]:
		return true
	# Graduated visibility: scan_range + signature_range (SS-09a, SS-10b)
	var signature = _get_station_signature_range(station)
	if signature > 0:
		for sys in systems:
			if sys.owner_id == player_id:
				var detect_range = ShipTypes.STATION_PASSIVE_SCAN_RANGE + signature
				if station["position"].distance_to(sys.global_position) <= detect_range:
					return true
		for other in stations:
			if other["owner_id"] == player_id and other["id"] != station["id"]:
				if other["operative"]:
					var detect_range = UniverseGenerator.MAX_SYSTEM_DISTANCE + signature
					if station["position"].distance_to(other["position"]) <= detect_range:
						return true
				elif other["build_progress"] >= ShipTypes.STATION_PARTIAL_SCAN_MIN_PROGRESS:
					var partial_range = UniverseGenerator.MAX_SYSTEM_DISTANCE * ShipTypes.STATION_PARTIAL_SCAN_MULTIPLIER + signature
					if station["position"].distance_to(other["position"]) <= partial_range:
						return true
	return false


## Get the weapon signature range of a station (graduated visibility SS-09a)
func _get_station_signature_range(station: Dictionary) -> float:
	if station["operative"]:
		var garrison = station["fighter_count"] + station["bomber_count"]
		return garrison * ShipTypes.STATION_SIGNATURE_PER_SHIP
	elif station["build_progress"] >= 1:
		return ShipTypes.STATION_BUILD_SIGNATURE
	return 0.0


## Check if a station is in scan range of a player (passive scan)
func _is_station_in_scan_range(station: Dictionary, player_id: int) -> bool:
	var station_pos = station["position"]
	# Check distance to any owned system (reduced scan range)
	for system in systems:
		if system.owner_id == player_id:
			if station_pos.distance_to(system.global_position) <= ShipTypes.STATION_PASSIVE_SCAN_RANGE:
				return true
	# Check distance to any owned station (operative = full range, partial build = half range)
	for other in stations:
		if other["owner_id"] == player_id and other["id"] != station["id"]:
			if other["operative"]:
				if station_pos.distance_to(other["position"]) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
					return true
			elif other["build_progress"] >= ShipTypes.STATION_PARTIAL_SCAN_MIN_PROGRESS:
				var partial_range = UniverseGenerator.MAX_SYSTEM_DISTANCE * ShipTypes.STATION_PARTIAL_SCAN_MULTIPLIER
				if station_pos.distance_to(other["position"]) <= partial_range:
					return true
	return false


## Validate station placement position
func _is_valid_station_placement(pos: Vector2) -> bool:
	# Check minimum distance to all systems
	for system in systems:
		if pos.distance_to(system.global_position) < UniverseGenerator.MIN_SYSTEM_DISTANCE:
			return false
	# Check minimum distance to all stations
	for station in stations:
		if pos.distance_to(station["position"]) < UniverseGenerator.MIN_SYSTEM_DISTANCE:
			return false
	# Must be within FoW visible area (own star or operative station within MAX_SYSTEM_DISTANCE)
	var in_visible = false
	for system in systems:
		if system.owner_id == current_player:
			if pos.distance_to(system.global_position) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
				in_visible = true
				break
	if not in_visible:
		for station in stations:
			if station["owner_id"] == current_player and station["operative"]:
				if pos.distance_to(station["position"]) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
					in_visible = true
					break
	if not in_visible:
		return false
	# Check within map bounds (half the star edge margin)
	var viewport_size = get_viewport().get_visible_rect().size
	var edge = UniverseGenerator.MIN_SYSTEM_DISTANCE / 2.0
	if pos.x < edge or pos.x > viewport_size.x - edge:
		return false
	if pos.y < edge or pos.y > viewport_size.y - edge:
		return false
	return true


## Create a new station (build marker)
func _place_station(pos: Vector2) -> void:
	var station = {
		"id": next_station_id,
		"name": "S-%d" % (next_station_id + 1),
		"position": pos,
		"owner_id": current_player,
		"operative": false,
		"build_progress": 0,
		"material": 0,
		"fighter_count": 0,
		"bomber_count": 0,
		"battery_count": 0,
		"building_battery": false,
		"battery_build_progress": 0,
		"battery_material": 0,
		"discovered_by": [current_player],
		"node": null,
	}
	next_station_id += 1
	stations.append(station)

	# Create Area2D for click detection
	_create_station_area(stations.size() - 1)

	station_placement_mode = false
	system_info_label.text = "%s build site placed! Send fleets to deliver material." % station["name"]
	queue_redraw()


## Place a station for a specific player (used by AI)
func _place_station_for_player(pos: Vector2, player_id: int) -> void:
	var station = {
		"id": next_station_id,
		"name": "S-%d" % (next_station_id + 1),
		"position": pos,
		"owner_id": player_id,
		"operative": false,
		"build_progress": 0,
		"material": 0,
		"fighter_count": 0,
		"bomber_count": 0,
		"battery_count": 0,
		"building_battery": false,
		"battery_build_progress": 0,
		"battery_material": 0,
		"discovered_by": [player_id],
		"node": null,
	}
	next_station_id += 1
	stations.append(station)
	_create_station_area(stations.size() - 1)
	queue_redraw()


## Create an Area2D node for station click detection
func _create_station_area(station_idx: int) -> void:
	var station = stations[station_idx]
	var area = Area2D.new()
	area.position = station["position"]
	area.name = "Station_%d" % station["id"]

	var shape = CollisionShape2D.new()
	var circle = CircleShape2D.new()
	circle.radius = STATION_CLICK_RADIUS
	shape.shape = circle
	area.add_child(shape)

	area.input_event.connect(_on_station_input_event.bind(station["id"]))
	area.mouse_entered.connect(_on_station_hover_started.bind(station["id"]))
	area.mouse_exited.connect(_on_station_hover_ended.bind(station["id"]))
	area.input_pickable = true

	systems_container.add_child(area)
	station["node"] = area


## Handle station input events (bound to station ID, not array index)
func _on_station_input_event(_viewport: Node, event: InputEvent, _shape_idx: int, station_id: int) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var station_idx = _find_station_by_id(station_id)
			if station_idx < 0:
				return
			if not _is_station_visible_to(stations[station_idx], current_player):
				return
			if event.double_click:
				_on_station_double_clicked(station_idx)
			else:
				_on_station_clicked(station_idx)


func _on_station_hover_started(station_id: int) -> void:
	var station_idx = _find_station_by_id(station_id)
	if station_idx < 0:
		return
	if combat_report_screen.visible:
		return
	if not _is_station_visible_to(stations[station_idx], current_player):
		return
	var station = stations[station_idx]
	var info = _get_station_info_text(station)

	# Show travel time if a source is selected
	if selected_system or selected_station_idx >= 0:
		var source_pos: Vector2
		if selected_system:
			source_pos = selected_system.global_position
		else:
			source_pos = stations[selected_station_idx]["position"]
		var distance = source_pos.distance_to(station["position"])
		var fighter_time = Fleet.calculate_travel_time(distance, 1, 0)
		var bomber_time = Fleet.calculate_travel_time(distance, 1, 1)
		if fighter_time != bomber_time:
			info += " [F:%d B:%d turns]" % [fighter_time, bomber_time]
		else:
			info += " [%d turns]" % fighter_time

	system_info_label.text = info


func _on_station_hover_ended(_station_id: int) -> void:
	if combat_report_screen.visible:
		return
	if selected_system and selected_system.owner_id == current_player:
		_show_owned_system_info(selected_system)
	elif selected_station_idx >= 0 and stations[selected_station_idx]["owner_id"] == current_player:
		system_info_label.text = _get_station_info_text(stations[selected_station_idx])
	else:
		system_info_label.text = ""


## Get info text for a station
func _get_station_info_text(station: Dictionary) -> String:
	var sname = station.get("name", "Station")
	var text = ""
	if station["owner_id"] == current_player:
		if not station["operative"]:
			text = "%s (Building %d/%d)" % [sname, station["build_progress"], ShipTypes.STATION_BUILD_ROUNDS]
			text += "  Material: %d/%d FÄ" % [station["material"], ShipTypes.STATION_BUILD_PER_ROUND]
			var sig_range = _get_station_signature_range(station)
			if sig_range > 0:
				text += "  Sig: %dpx" % int(sig_range)
		else:
			text = sname
			var ship_parts: Array[String] = []
			if station["fighter_count"] > 0:
				ship_parts.append("%d F" % station["fighter_count"])
			if station["bomber_count"] > 0:
				ship_parts.append("%d B" % station["bomber_count"])
			if ship_parts.size() > 0:
				text += "  " + " / ".join(ship_parts)
			if station["battery_count"] > 0:
				var bat_label = "battery" if station["battery_count"] == 1 else "batteries"
				text += "  [%d %s]" % [station["battery_count"], bat_label]
			var sig_range = _get_station_signature_range(station)
			if sig_range > 0:
				text += "  Sig: %dpx" % int(sig_range)
			if station["building_battery"]:
				var target_rounds = station["battery_count"] + 1
				text += "\nBuilding Battery (%d/%d)  Material: %d/%d FÄ" % [
					station["battery_build_progress"], target_rounds,
					station["battery_material"], ShipTypes.STATION_BATTERY_PER_ROUND
				]
			elif station.get("shield_activating", false):
				text += "\nActivating Shield"
	else:
		var owner_name = "Unknown"
		if station["owner_id"] >= 0:
			owner_name = players[int(station["owner_id"])].player_name
		text = "%s - %s" % [sname, owner_name]
	return text


## Handle station click
func _on_station_clicked(station_idx: int) -> void:
	if game_ended or transition_screen.visible or combat_report_screen.visible:
		return
	if order_config_panel.visible or send_panel.visible:
		return

	var station = stations[station_idx]

	# Order mode: source/target selection (stations)
	if order_mode:
		if order_mode_phase == 0:
			if station["owner_id"] != current_player:
				system_info_label.text = "Only owned stations can be selected as source!"
				return
			order_pending_source_id = station["id"] + STATION_ID_OFFSET
			# Mark source station as selected
			if selected_system:
				selected_system.set_selected(false)
				selected_system = null
			selected_station_idx = station_idx
			order_mode_phase = 1
			system_info_label.text = "Click target system/station (double-click = instant order, ESC to cancel)"
			return
		elif order_mode_phase == 1:
			_open_order_config(order_pending_source_id, station["id"] + STATION_ID_OFFSET)
			return

	# Shield partner selection mode (source is a star system, target is a station)
	if shield_select_source:
		_try_activate_shield_mixed_system_to_station(shield_select_source, station_idx)
		shield_select_source = null
		return

	# Shield partner selection mode (source is a station, target is a station)
	if _station_shield_source_idx >= 0:
		_try_activate_shield_mixed_station_to_station(_station_shield_source_idx, station_idx)
		_station_shield_source_idx = -1
		return

	# If we have a selected source (system or station) with ships, start send fleet
	if selected_system and selected_system != null:
		if selected_system.owner_id == current_player and selected_system.get_total_ships() > 0:
			_start_send_fleet_to_station(selected_system, station_idx)
			return
	if selected_station_idx >= 0 and selected_station_idx != station_idx:
		var src = stations[selected_station_idx]
		if src["owner_id"] == current_player and (src["fighter_count"] + src["bomber_count"]) > 0:
			_start_send_fleet_station_to_station(selected_station_idx, station_idx)
			return

	# Toggle selection on same station
	if selected_station_idx == station_idx:
		selected_station_idx = -1
		send_panel.visible = false
		station_action_panel.visible = false
		show_fleet_arrow = false
		queue_redraw()
		system_info_label.text = ""
		return

	# Select station (deselect system if any)
	if selected_system:
		selected_system.set_selected(false)
		selected_system = null
	selected_station_idx = station_idx
	send_panel.visible = false
	action_panel.visible = false
	station_action_panel.visible = false
	show_fleet_arrow = false
	queue_redraw()
	system_info_label.text = _get_station_info_text(station)


## Handle station double-click
func _on_station_double_clicked(station_idx: int) -> void:
	if game_ended or transition_screen.visible or combat_report_screen.visible:
		return
	if send_panel.visible:
		if send_target_station_idx == station_idx:
			_on_send_max_confirmed()
		return

	# Order mode double-click on target station = instant order
	if order_mode and order_mode_phase == 1:
		_create_instant_order(order_pending_source_id, stations[station_idx]["id"] + STATION_ID_OFFSET)
		return

	var station = stations[station_idx]
	if station["owner_id"] != current_player:
		return
	if not station["operative"]:
		return

	# Select station
	if selected_system:
		selected_system.set_selected(false)
		selected_system = null
	selected_station_idx = station_idx
	action_panel.visible = false
	system_info_label.text = _get_station_info_text(station)
	_show_station_action_panel(station_idx)


## Show action panel for a station
func _show_station_action_panel(station_idx: int) -> void:
	var station = stations[station_idx]

	station_title_label.text = station.get("name", "Station")

	var _station_building = station["building_battery"]
	var _station_batt_max = station["battery_count"] >= ShipTypes.STATION_MAX_BATTERIES
	station_battery_btn.disabled = _station_batt_max
	station_battery_btn.modulate = BTN_ACTIVE if _station_building else (BTN_DIM if _station_batt_max else BTN_AVAILABLE)
	station_battery_btn.text = "Build Battery (%d/%d)" % [station["battery_count"], ShipTypes.STATION_MAX_BATTERIES]

	var _station_activating = station.get("shield_activating", false)
	var _station_shield_unavailable = not station["operative"] \
		or station["battery_count"] < ShipTypes.SHIELD_MIN_BATTERIES \
		or _count_shield_lines_for_station(station_idx) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM
	station_shield_btn.disabled = _station_shield_unavailable
	station_shield_btn.modulate = BTN_ACTIVE if _station_activating else (BTN_DIM if _station_shield_unavailable else BTN_AVAILABLE)
	station_shield_btn.text = "Activate Shield (%d/%d)" % [
		_count_shield_lines_for_station(station_idx), ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM]

	# Position panel
	var viewport_size = get_viewport().get_visible_rect().size
	var panel_size = station_action_panel.size
	var margin = 20.0
	var panel_pos = Vector2(
		station["position"].x + 60,
		station["position"].y - panel_size.y / 2.0
	)
	panel_pos.x = clamp(panel_pos.x, margin, viewport_size.x - panel_size.x - margin)
	panel_pos.y = clamp(panel_pos.y, margin + 50, viewport_size.y - panel_size.y - margin)
	station_action_panel.position = panel_pos
	station_action_panel.visible = true


func _on_station_battery_pressed() -> void:
	if selected_station_idx < 0:
		return
	var station = stations[selected_station_idx]
	if station["owner_id"] != current_player or not station["operative"]:
		return
	station["building_battery"] = true
	station["battery_build_progress"] = 0
	station["battery_material"] = 0
	# Immediately consume garrison fighters/bombers as build material
	var garrison_fae = _ships_to_fae(station["fighter_count"], station["bomber_count"])
	station["battery_material"] += garrison_fae
	station["fighter_count"] = 0
	station["bomber_count"] = 0
	system_info_label.text = _get_station_info_text(station)
	_show_station_action_panel(selected_station_idx)


func _on_station_shield_pressed() -> void:
	if selected_station_idx < 0:
		return
	var station = stations[selected_station_idx]
	if station["owner_id"] != current_player or not station["operative"]:
		return
	if station["battery_count"] < ShipTypes.SHIELD_MIN_BATTERIES:
		return
	_station_shield_source_idx = selected_station_idx
	station_action_panel.visible = false
	system_info_label.text = "Select partner system or station for shield line (ESC to cancel)"


var _station_shield_source_idx: int = -1


func _on_station_close_pressed() -> void:
	station_action_panel.visible = false


## Build Station button handler
func _on_build_station_pressed() -> void:
	if game_ended or transition_screen.visible:
		return
	# Toggle off if already in placement mode
	if station_placement_mode:
		station_placement_mode = false
		_set_button_highlighted(build_station_btn, false)
		system_info_label.text = ""
		queue_redraw()
		return
	if _count_player_stations(current_player) >= ShipTypes.MAX_STATIONS_PER_PLAYER:
		system_info_label.text = "Maximum stations reached (%d/%d)" % [
			_count_player_stations(current_player), ShipTypes.MAX_STATIONS_PER_PLAYER]
		return
	station_placement_mode = true
	_set_button_highlighted(build_station_btn, true)
	# Deselect current
	if selected_system:
		selected_system.set_selected(false)
		selected_system = null
	selected_station_idx = -1
	send_panel.visible = false
	action_panel.visible = false
	station_action_panel.visible = false
	system_info_label.text = "Click to place station (ESC to cancel)"
	queue_redraw()


## Count shield lines connected to a station
func _count_shield_lines_for_station(station_idx: int) -> int:
	var station_id = stations[station_idx]["id"] + STATION_ID_OFFSET
	var count = 0
	for line in shield_lines:
		if line["system_a"] == station_id or line["system_b"] == station_id:
			count += 1
	for act in shield_activations:
		if act["system_a"] == station_id or act["system_b"] == station_id:
			count += 1
	return count


## Activate shield: star system source -> station target
func _try_activate_shield_mixed_system_to_station(source: StarSystem, target_station_idx: int) -> void:
	var station = stations[target_station_idx]
	var station_id = station["id"] + STATION_ID_OFFSET

	if source.owner_id != current_player:
		system_info_label.text = "Source must be owned by you"
		return
	if station["owner_id"] != current_player:
		system_info_label.text = "Target must be owned by you"
		return
	if not station["operative"]:
		system_info_label.text = "Target station must be operative"
		return
	if source.battery_count < ShipTypes.SHIELD_MIN_BATTERIES:
		system_info_label.text = "Source needs at least %d batteries" % ShipTypes.SHIELD_MIN_BATTERIES
		return
	if station["battery_count"] < ShipTypes.SHIELD_MIN_BATTERIES:
		system_info_label.text = "Target needs at least %d batteries" % ShipTypes.SHIELD_MIN_BATTERIES
		return
	var distance = source.global_position.distance_to(station["position"])
	if distance > UniverseGenerator.MAX_SYSTEM_DISTANCE:
		system_info_label.text = "Too far apart"
		return
	if _count_shield_lines_for_system(source.system_id) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		system_info_label.text = "Source already has max shield lines"
		return
	if _count_shield_lines_for_station(target_station_idx) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		system_info_label.text = "Target already has max shield lines"
		return
	if _shield_line_matches(source.system_id, station_id):
		system_info_label.text = "Shield line already exists"
		return
	if source.production_mode == StarSystem.ProductionMode.SHIELD_ACTIVATE:
		system_info_label.text = "Source is already activating a shield"
		return
	if station.get("shield_activating", false):
		system_info_label.text = "Target is already activating a shield"
		return
	if not _can_add_shield_structure(source.system_id, station_id, current_player):
		system_info_label.text = "Max %d independent shield structures reached" % ShipTypes.MAX_SHIELD_STRUCTURES
		return

	# Activate
	source.set_production_mode(StarSystem.ProductionMode.SHIELD_ACTIVATE)
	source.shield_activate_partner_id = station_id
	station["shield_activating"] = true
	station["shield_activate_progress"] = 0

	shield_activations.append({
		"system_a": source.system_id,
		"system_b": station_id,
		"owner_id": current_player,
		"progress": 0
	})
	system_info_label.text = "Shield activation started between %s and %s" % [source.system_name, station.get("name", "Station")]
	queue_redraw()


## Activate shield: station source -> star system target
func _try_activate_shield_mixed_station_to_system(source_station_idx: int, target: StarSystem) -> void:
	var station = stations[source_station_idx]
	var station_id = station["id"] + STATION_ID_OFFSET

	if station["owner_id"] != current_player:
		system_info_label.text = "Source must be owned by you"
		return
	if target.owner_id != current_player:
		system_info_label.text = "Target must be owned by you"
		return
	if not station["operative"]:
		system_info_label.text = "Source station must be operative"
		return
	if station["battery_count"] < ShipTypes.SHIELD_MIN_BATTERIES:
		system_info_label.text = "Source needs at least %d batteries" % ShipTypes.SHIELD_MIN_BATTERIES
		return
	if target.battery_count < ShipTypes.SHIELD_MIN_BATTERIES:
		system_info_label.text = "Target needs at least %d batteries" % ShipTypes.SHIELD_MIN_BATTERIES
		return
	var distance = station["position"].distance_to(target.global_position)
	if distance > UniverseGenerator.MAX_SYSTEM_DISTANCE:
		system_info_label.text = "Too far apart"
		return
	if _count_shield_lines_for_station(source_station_idx) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		system_info_label.text = "Source already has max shield lines"
		return
	if _count_shield_lines_for_system(target.system_id) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		system_info_label.text = "Target already has max shield lines"
		return
	if _shield_line_matches(station_id, target.system_id):
		system_info_label.text = "Shield line already exists"
		return
	if station.get("shield_activating", false):
		system_info_label.text = "Source is already activating a shield"
		return
	if target.production_mode == StarSystem.ProductionMode.SHIELD_ACTIVATE:
		system_info_label.text = "Target is already activating a shield"
		return
	if not _can_add_shield_structure(station_id, target.system_id, current_player):
		system_info_label.text = "Max %d independent shield structures reached" % ShipTypes.MAX_SHIELD_STRUCTURES
		return

	# Activate
	station["shield_activating"] = true
	station["shield_activate_progress"] = 0
	target.set_production_mode(StarSystem.ProductionMode.SHIELD_ACTIVATE)
	target.shield_activate_partner_id = station_id

	shield_activations.append({
		"system_a": station_id,
		"system_b": target.system_id,
		"owner_id": current_player,
		"progress": 0
	})
	system_info_label.text = "Shield activation started between %s and %s" % [station.get("name", "Station"), target.system_name]
	queue_redraw()


## Activate shield: station source -> station target
func _try_activate_shield_mixed_station_to_station(source_station_idx: int, target_station_idx: int) -> void:
	if source_station_idx == target_station_idx:
		system_info_label.text = "Cannot create shield line to same station"
		return
	var src = stations[source_station_idx]
	var tgt = stations[target_station_idx]
	var src_id = src["id"] + STATION_ID_OFFSET
	var tgt_id = tgt["id"] + STATION_ID_OFFSET

	if src["owner_id"] != current_player:
		system_info_label.text = "Source must be owned by you"
		return
	if tgt["owner_id"] != current_player:
		system_info_label.text = "Target must be owned by you"
		return
	if not src["operative"] or not tgt["operative"]:
		system_info_label.text = "Both stations must be operative"
		return
	if src["battery_count"] < ShipTypes.SHIELD_MIN_BATTERIES:
		system_info_label.text = "Source needs at least %d batteries" % ShipTypes.SHIELD_MIN_BATTERIES
		return
	if tgt["battery_count"] < ShipTypes.SHIELD_MIN_BATTERIES:
		system_info_label.text = "Target needs at least %d batteries" % ShipTypes.SHIELD_MIN_BATTERIES
		return
	var distance = src["position"].distance_to(tgt["position"])
	if distance > UniverseGenerator.MAX_SYSTEM_DISTANCE:
		system_info_label.text = "Too far apart"
		return
	if _count_shield_lines_for_station(source_station_idx) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		system_info_label.text = "Source already has max shield lines"
		return
	if _count_shield_lines_for_station(target_station_idx) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		system_info_label.text = "Target already has max shield lines"
		return
	if _shield_line_matches(src_id, tgt_id):
		system_info_label.text = "Shield line already exists"
		return
	if src.get("shield_activating", false):
		system_info_label.text = "Source is already activating a shield"
		return
	if tgt.get("shield_activating", false):
		system_info_label.text = "Target is already activating a shield"
		return
	if not _can_add_shield_structure(src_id, tgt_id, current_player):
		system_info_label.text = "Max %d independent shield structures reached" % ShipTypes.MAX_SHIELD_STRUCTURES
		return

	# Activate
	src["shield_activating"] = true
	src["shield_activate_progress"] = 0
	tgt["shield_activating"] = true
	tgt["shield_activate_progress"] = 0

	shield_activations.append({
		"system_a": src_id,
		"system_b": tgt_id,
		"owner_id": current_player,
		"progress": 0
	})
	system_info_label.text = "Shield activation started between %s and %s" % [src.get("name", "Station"), tgt.get("name", "Station")]
	queue_redraw()


## Start send fleet from system to station
func _start_send_fleet_to_station(source: StarSystem, target_station_idx: int) -> void:
	var station = stations[target_station_idx]
	send_source_system = source
	send_target_system = null
	send_source_station_idx = -1
	send_target_station_idx = target_station_idx

	# Setup sliders
	fighter_slider.max_value = source.fighter_count
	fighter_slider.value = ceili(source.fighter_count / 2.0)
	bomber_slider.max_value = source.bomber_count
	bomber_slider.value = ceili(source.bomber_count / 2.0) if source.bomber_count > 0 else 0
	bomber_slider.visible = source.bomber_count > 0

	var bomber_label = $HUD/SendPanel/VBox/BomberLabel
	if bomber_label:
		bomber_label.visible = source.bomber_count > 0

	send_panel.visible = true
	action_panel.visible = false
	station_action_panel.visible = false
	show_fleet_arrow = true
	queue_redraw()
	_position_send_panel_generic()
	_update_send_count_label()


## Start send fleet from station to station
func _start_send_fleet_station_to_station(src_idx: int, tgt_idx: int) -> void:
	var src = stations[src_idx]
	send_source_system = null
	send_target_system = null
	send_source_station_idx = src_idx
	send_target_station_idx = tgt_idx

	fighter_slider.max_value = src["fighter_count"]
	fighter_slider.value = ceili(src["fighter_count"] / 2.0)
	bomber_slider.max_value = src["bomber_count"]
	bomber_slider.value = ceili(src["bomber_count"] / 2.0) if src["bomber_count"] > 0 else 0
	bomber_slider.visible = src["bomber_count"] > 0

	var bomber_label = $HUD/SendPanel/VBox/BomberLabel
	if bomber_label:
		bomber_label.visible = src["bomber_count"] > 0

	send_panel.visible = true
	action_panel.visible = false
	station_action_panel.visible = false
	show_fleet_arrow = true
	queue_redraw()
	_position_send_panel_generic()
	_update_send_count_label()


## Start send fleet from station to system
func _start_send_fleet_from_station(src_idx: int, target: StarSystem) -> void:
	var src = stations[src_idx]
	send_source_system = null
	send_target_system = target
	send_source_station_idx = src_idx
	send_target_station_idx = -1

	fighter_slider.max_value = src["fighter_count"]
	fighter_slider.value = ceili(src["fighter_count"] / 2.0)
	bomber_slider.max_value = src["bomber_count"]
	bomber_slider.value = ceili(src["bomber_count"] / 2.0) if src["bomber_count"] > 0 else 0
	bomber_slider.visible = src["bomber_count"] > 0

	var bomber_label = $HUD/SendPanel/VBox/BomberLabel
	if bomber_label:
		bomber_label.visible = src["bomber_count"] > 0

	send_panel.visible = true
	action_panel.visible = false
	station_action_panel.visible = false
	show_fleet_arrow = true
	queue_redraw()
	_position_send_panel_generic()
	_update_send_count_label()


## Get the current send source position (system or station)
func _get_send_source_pos() -> Vector2:
	if send_source_system:
		return send_source_system.global_position
	if send_source_station_idx >= 0:
		return stations[send_source_station_idx]["position"]
	return Vector2.ZERO


## Get the current send target position (system or station)
func _get_send_target_pos() -> Vector2:
	if send_target_system:
		return send_target_system.global_position
	if send_target_station_idx >= 0:
		return stations[send_target_station_idx]["position"]
	return Vector2.ZERO


## Get the current send source entity ID (for Fleet)
func _get_send_source_id() -> int:
	if send_source_system:
		return send_source_system.system_id
	if send_source_station_idx >= 0:
		return stations[send_source_station_idx]["id"] + STATION_ID_OFFSET
	return -1


## Get the current send target entity ID (for Fleet)
func _get_send_target_id() -> int:
	if send_target_system:
		return send_target_system.system_id
	if send_target_station_idx >= 0:
		return stations[send_target_station_idx]["id"] + STATION_ID_OFFSET
	return -1


## Position send panel generically (for both system and station sources/targets)
func _position_send_panel_generic() -> void:
	_position_panel_near_route(send_panel, _get_send_source_pos(), _get_send_target_pos())


## Process station building each turn
func _process_station_building() -> void:
	for station in stations:
		if station["owner_id"] < 0:
			continue
		# Station construction
		if not station["operative"]:
			if station["material"] >= ShipTypes.STATION_BUILD_PER_ROUND:
				station["material"] -= ShipTypes.STATION_BUILD_PER_ROUND
				station["build_progress"] += 1
				if station["build_progress"] >= ShipTypes.STATION_BUILD_ROUNDS:
					station["operative"] = true
					station["material"] = 0  # Leftover material is lost
		# Battery construction
		elif station["building_battery"]:
			if station["battery_material"] >= ShipTypes.STATION_BATTERY_PER_ROUND:
				station["battery_material"] -= ShipTypes.STATION_BATTERY_PER_ROUND
				station["battery_build_progress"] += 1
				var target_rounds = station["battery_count"] + 1  # Scales with level
				if station["battery_build_progress"] >= target_rounds:
					station["battery_count"] += 1
					station["building_battery"] = false
					station["battery_build_progress"] = 0
					station["battery_material"] = 0


## Process fleet arrival at a station
func _process_fleet_arrival_at_station(fleet: Fleet, station: Dictionary) -> void:
	# Under construction: ships become material
	if not station["operative"]:
		var fae = _ships_to_fae(fleet.fighter_count, fleet.bomber_count)
		station["material"] += fae
		return
	# Operative, building battery: ships become battery material
	if station["building_battery"]:
		var fae = _ships_to_fae(fleet.fighter_count, fleet.bomber_count)
		station["battery_material"] += fae
		return
	# Operative, idle: ships join garrison
	station["fighter_count"] += fleet.fighter_count
	station["bomber_count"] += fleet.bomber_count


## Resolve combat at a station (enemy fleet arrival)
func _resolve_station_combat(station: Dictionary, arriving_fleets: Dictionary) -> Dictionary:
	var station_owner = station["owner_id"]
	var station_fighters = station["fighter_count"]
	var station_bombers = station["bomber_count"]

	var result = {
		"winner": station_owner,
		"remaining_fighters": station_fighters,
		"remaining_bombers": station_bombers,
		"log": [],
		"conquest_occurred": false,
		"production_damage": 0,
		"battery_kills": 0,
		"battery_fighter_kills": 0,
		"battery_bomber_kills": 0,
		"attacker_fighter_losses": 0,
		"attacker_bomber_losses": 0,
		"defender_fighter_losses": 0,
		"defender_bomber_losses": 0,
		"attacker_fighter_morale": 1.0,
		"stages": []
	}

	# Add friendly reinforcements
	if arriving_fleets.has(station_owner):
		result["remaining_fighters"] += arriving_fleets[station_owner]["fighters"]
		result["remaining_bombers"] += arriving_fleets[station_owner]["bombers"]
		arriving_fleets.erase(station_owner)

	# Split waves
	var waves: Array = []
	for attacker_id in arriving_fleets:
		var force = arriving_fleets[attacker_id]
		var owner_waves = Combat.split_into_waves(attacker_id, force["fighters"], force["bombers"], force["fighter_morale"])
		waves.append_array(owner_waves)

	# Track total pre-battery attacker forces
	var total_pre_fighters = 0
	var total_pre_bombers = 0

	for wave in waves:
		wave["pre_fighters"] = wave["fighters"]
		wave["pre_bombers"] = wave["bombers"]
		wave["bat_fighter_kills"] = 0
		wave["bat_bomber_kills"] = 0
		total_pre_fighters += wave["fighters"]
		total_pre_bombers += wave["bombers"]

	result["total_attacker_fighters"] = total_pre_fighters
	result["total_attacker_bombers"] = total_pre_bombers

	# Battery pre-combat
	if station["battery_count"] > 0 and waves.size() > 0:
		waves.sort_custom(func(a, b):
			return Combat.calculate_attack_power(a["fighters"], a["bombers"], a["fighter_morale"]) > Combat.calculate_attack_power(b["fighters"], b["bombers"], b["fighter_morale"])
		)
		for wave in waves:
			var battery_result = Combat.resolve_battery_combat(station["battery_count"], wave["fighters"], wave["bombers"])
			wave["fighters"] = max(0, wave["fighters"] - battery_result["fighter_kills"])
			wave["bombers"] = max(0, wave["bombers"] - battery_result["bomber_kills"])
			wave["bat_fighter_kills"] = battery_result["fighter_kills"]
			wave["bat_bomber_kills"] = battery_result["bomber_kills"]
			result["battery_kills"] += battery_result["fighter_kills"] + battery_result["bomber_kills"]
			result["battery_fighter_kills"] += battery_result["fighter_kills"]
			result["battery_bomber_kills"] += battery_result["bomber_kills"]
			# Battery kills count as attacker losses (C-18)
			result["attacker_fighter_losses"] += battery_result["fighter_kills"]
			result["attacker_bomber_losses"] += battery_result["bomber_kills"]

		var surviving_waves: Array = []
		for wave in waves:
			if wave["fighters"] + wave["bombers"] > 0:
				surviving_waves.append(wave)
		waves = surviving_waves

	waves.sort_custom(func(a, b):
		return Combat.calculate_attack_power(a["fighters"], a["bombers"], a["fighter_morale"]) > Combat.calculate_attack_power(b["fighters"], b["bombers"], b["fighter_morale"])
	)

	# Process each wave
	for wave in waves:
		var attacker_id = wave["id"]

		if attacker_id == result["winner"]:
			result["remaining_fighters"] += wave["fighters"]
			result["remaining_bombers"] += wave["bombers"]
			continue

		if result["remaining_fighters"] == 0 and result["remaining_bombers"] == 0 and result["winner"] == -1:
			result["winner"] = attacker_id
			result["remaining_fighters"] = wave["fighters"]
			result["remaining_bombers"] = wave["bombers"]
			result["conquest_occurred"] = true
		else:
			var combat_result = Combat.resolve_combat(
				wave["fighters"], wave["bombers"], attacker_id,
				result["remaining_fighters"], result["remaining_bombers"], result["winner"],
				0, wave["fighter_morale"], game_defender_bonus
			)
			result["attacker_fighter_losses"] += combat_result.attacker_fighter_losses
			result["attacker_bomber_losses"] += combat_result.attacker_bomber_losses
			result["defender_fighter_losses"] += combat_result.defender_fighter_losses
			result["defender_bomber_losses"] += combat_result.defender_bomber_losses

			if combat_result.winner_id != result["winner"] and combat_result.winner_id != -1:
				if result["winner"] != -1:
					result["conquest_occurred"] = true

			result["winner"] = combat_result.winner_id
			result["remaining_fighters"] = combat_result.remaining_fighters
			result["remaining_bombers"] = combat_result.remaining_bombers

	return result


## Destroy a station (removes from array, frees node)
func _destroy_station(station_idx: int) -> void:
	var station = stations[station_idx]
	# Save tombstone for loss reports (fleets arriving next turn)
	destroyed_stations[station["id"]] = {
		"name": station.get("name", "Station"),
		"position": station["position"]
	}
	if station.has("node") and station["node"]:
		station["node"].queue_free()
	# Remove shield lines connected to this station
	var station_id = station["id"] + STATION_ID_OFFSET
	shield_lines = shield_lines.filter(func(l): return l["system_a"] != station_id and l["system_b"] != station_id)
	shield_activations = shield_activations.filter(func(a): return a["system_a"] != station_id and a["system_b"] != station_id)
	stations.remove_at(station_idx)
	# Update all station index references after removal
	if selected_station_idx == station_idx:
		selected_station_idx = -1
	elif selected_station_idx > station_idx:
		selected_station_idx -= 1
	if send_source_station_idx == station_idx:
		send_source_station_idx = -1
	elif send_source_station_idx > station_idx:
		send_source_station_idx -= 1
	if send_target_station_idx == station_idx:
		send_target_station_idx = -1
	elif send_target_station_idx > station_idx:
		send_target_station_idx -= 1
	if _station_shield_source_idx == station_idx:
		_station_shield_source_idx = -1
	elif _station_shield_source_idx > station_idx:
		_station_shield_source_idx -= 1


## Destroy all stations belonging to a player (on elimination)
func _destroy_player_stations(player_id: int) -> void:
	var i = stations.size() - 1
	while i >= 0:
		if stations[i]["owner_id"] == player_id:
			_destroy_station(i)
		i -= 1


## Create a loss report for a fleet arriving at a destroyed station (SS-39)
func _create_station_loss_report(fleet: Fleet, station_name: String, station_pos: Vector2) -> void:
	var report_data = {
		"system_name": station_name,
		"system_id": -1,
		"report_position": station_pos,
		"is_station_loss": true,
		"fleet_owner_name": _get_owner_name(fleet.owner_id),
		"lost_fighters": fleet.fighter_count,
		"lost_bombers": fleet.bomber_count,
	}
	if fleet.owner_id >= 0:
		if not pending_combat_reports.has(fleet.owner_id):
			pending_combat_reports[fleet.owner_id] = []
		pending_combat_reports[fleet.owner_id].append(report_data)


## Perform fleet scan for station discovery
func _perform_fleet_scan() -> void:
	for fleet in fleets_in_transit:
		var fleet_size = fleet.fighter_count + fleet.bomber_count
		if fleet_size <= ShipTypes.STATION_FLEET_SCAN_THRESHOLD:
			continue
		var scan_range = min(ShipTypes.STATION_FLEET_SCAN_MAX,
							max(0, (fleet_size - ShipTypes.STATION_FLEET_SCAN_THRESHOLD) * ShipTypes.STATION_FLEET_SCAN_PER_SHIP))
		if scan_range <= 0:
			continue

		var source_pos = _get_entity_position(fleet.source_system_id)
		var target_pos = _get_entity_position(fleet.target_system_id)

		for station in stations:
			if station["owner_id"] == fleet.owner_id:
				continue
			if fleet.owner_id in station["discovered_by"]:
				continue
			# Check minimum distance from fleet path to station
			var dist = _point_to_segment_distance(station["position"], source_pos, target_pos)
			if dist <= scan_range:
				station["discovered_by"].append(fleet.owner_id)


## Calculate minimum distance from point to line segment
func _point_to_segment_distance(point: Vector2, seg_start: Vector2, seg_end: Vector2) -> float:
	var seg = seg_end - seg_start
	var seg_len_sq = seg.length_squared()
	if seg_len_sq < 0.001:
		return point.distance_to(seg_start)
	var t = clampf((point - seg_start).dot(seg) / seg_len_sq, 0.0, 1.0)
	var closest = seg_start + seg * t
	return point.distance_to(closest)


## Draw all stations on the map
func _draw_stations() -> void:
	for station in stations:
		_draw_single_station(station)


## Draw arrows for own fleets in transit at their interpolated positions
func _draw_fleet_arrows() -> void:
	for fleet in fleets_in_transit:
		if fleet.owner_id != current_player:
			continue
		var source_pos = _get_entity_position(fleet.source_system_id)
		var target_pos = _get_entity_position(fleet.target_system_id)
		if source_pos == Vector2.ZERO or target_pos == Vector2.ZERO:
			continue

		# Interpolate current position based on travel progress
		var total_turns = float(fleet.arrival_turn - fleet.departure_turn)
		var progress = clampf(float(current_turn - fleet.departure_turn) / total_turns, 0.0, 1.0) if total_turns > 0 else 1.0
		var current_pos = source_pos.lerp(target_pos, progress)

		# Shorten arrow end to not overlap with target
		var target_radius: float = STATION_DIAMOND_SIZE + 5
		if fleet.target_system_id < STATION_ID_OFFSET:
			var tgt_sys = _find_system_node(fleet.target_system_id)
			if tgt_sys:
				target_radius = tgt_sys._get_radius() + 10
		var direction = (target_pos - current_pos).normalized()
		var arrow_end = target_pos - direction * target_radius

		# Skip if fleet is very close to target
		if current_pos.distance_to(arrow_end) < FLEET_ARROW_HEAD_SIZE * 2:
			continue

		# Color by remaining turns
		var turns_remaining = fleet.get_turns_remaining(current_turn)
		var color_index = clampi(turns_remaining - 1, 0, ARROW_COLORS.size() - 1)
		var arrow_color = Color(ARROW_COLORS[color_index], ARROW_COLORS[color_index].a * FLEET_ARROW_ALPHA)

		# Draw line
		draw_line(current_pos, arrow_end, arrow_color, FLEET_ARROW_WIDTH)

		# Draw arrow head
		var arrow_dir = (arrow_end - current_pos).normalized()
		var perpendicular = Vector2(-arrow_dir.y, arrow_dir.x)
		var head_base = arrow_end - arrow_dir * FLEET_ARROW_HEAD_SIZE
		var head_left = head_base + perpendicular * FLEET_ARROW_HEAD_SIZE * 0.5
		var head_right = head_base - perpendicular * FLEET_ARROW_HEAD_SIZE * 0.5
		draw_colored_polygon(PackedVector2Array([arrow_end, head_left, head_right]), arrow_color)

		# Draw ship count label at arrow midpoint, offset perpendicular
		var label_parts: Array[String] = []
		if fleet.fighter_count > 0:
			label_parts.append("%dF" % fleet.fighter_count)
		if fleet.bomber_count > 0:
			label_parts.append("%dB" % fleet.bomber_count)
		if label_parts.size() > 0:
			var label_text = " ".join(label_parts)
			var label_color = Color(arrow_color.r, arrow_color.g, arrow_color.b, 0.95)
			var mid = current_pos.lerp(arrow_end, 0.5)
			var label_pos = _find_label_position(mid, perpendicular, 16.0)
			# Align text so it extends away from the arrow, not onto it.
			# draw_string always renders left->right, so adjust x-anchor by arrow angle.
			var text_w = ThemeDB.fallback_font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var dx = label_pos.x - mid.x
			if dx < -2.0:
				label_pos.x -= text_w        # label left of arrow: right-align
			elif absf(dx) <= 2.0:
				label_pos.x -= text_w * 0.5  # arrow nearly horizontal: center
			draw_string(ThemeDB.fallback_font, label_pos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, label_color)


## Find a label position near a point, offset perpendicular to the arrow.
# Note: _draw_fleet_blips_on() is called from BlipOverlay (z_index=10), above stars and patrol elements.


func _draw_fleet_blips_on(c: Node2D) -> void:
	if server_mode or not game_started:
		return
	var pulse: float = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
	# Two-pass draw: dim (previous-turn) first, active (current-turn) on top.
	# This ensures an active blip always wins over a dim blip at the same position.
	for pass_turn in [current_turn - 1, current_turn]:
		for key in _fleet_blip_memory:
			var entry = _fleet_blip_memory[key]
			if entry["turn"] != pass_turn:
				continue
			var owner_id: int = entry.get("owner_id", -1)
			if owner_id == current_player:
				continue  # Never show blips for own fleets (stale hotseat entries)
			var base_color: Color = players[owner_id].color if owner_id >= 0 and owner_id < players.size() else Color(1, 1, 1)
			if pass_turn == current_turn:
				c.draw_circle(entry["pos"], ShipTypes.FLEET_BLIP_RADIUS,
							Color(base_color.r, base_color.g, base_color.b, pulse))
			else:
				c.draw_circle(entry["pos"], ShipTypes.FLEET_BLIP_RADIUS * 0.8,
							Color(base_color.r, base_color.g, base_color.b, 0.45))


## Find a label position near a point, offset perpendicular to the arrow.
## Tries both sides and further offsets to avoid overlapping systems/stations.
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


## Check if a position is too close to any system or station
func _overlaps_entity(pos: Vector2) -> bool:
	for system in systems:
		if pos.distance_to(system.global_position) < system._get_radius() + 12:
			return true
	for station in stations:
		if pos.distance_to(station["position"]) < STATION_DIAMOND_SIZE + 12:
			return true
	return false


## Get display name for a system or station by entity ID
func _get_entity_display_name(entity_id: int) -> String:
	if entity_id >= STATION_ID_OFFSET:
		var idx = _find_station_by_id(entity_id - STATION_ID_OFFSET)
		if idx >= 0:
			return stations[idx].get("name", "Station")
		return "???"
	if entity_id >= 0 and entity_id < systems.size():
		return systems[entity_id].system_name
	return "???"


## Execute standing orders for a player at the start of their turn
func _execute_standing_orders(player_id: int) -> void:
	if not standing_orders.has(player_id):
		return
	var orders_to_remove: Array[int] = []
	for i in range(standing_orders[player_id].size()):
		var order = standing_orders[player_id][i]
		var source_id: int = order["source_id"]
		var target_id: int = order["target_id"]

		# Check source ownership
		var source_owner = _get_entity_owner(source_id)
		if source_owner != player_id:
			orders_to_remove.append(i)
			continue

		# Get available ships above garrison threshold
		var source_fighters: int = 0
		var source_bombers: int = 0
		if source_id >= STATION_ID_OFFSET:
			var idx = _find_station_by_id(source_id - STATION_ID_OFFSET)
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

		# Check shield blockade
		var source_pos = _get_entity_position(source_id)
		var target_pos = _get_entity_position(target_id)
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
			# Split send: separate fighter-only and bomber-only fleets
			_create_order_fleet_waves(player_id, send_f, 0, source_id, target_id, distance)
			_create_order_fleet_waves(player_id, 0, send_b, source_id, target_id, distance)
		else:
			# Combined fleet
			_create_order_fleet_waves(player_id, send_f, send_b, source_id, target_id, distance)

		# Remove ships from source
		if source_id >= STATION_ID_OFFSET:
			var idx = _find_station_by_id(source_id - STATION_ID_OFFSET)
			if idx >= 0:
				stations[idx]["fighter_count"] = maxi(0, stations[idx]["fighter_count"] - send_f)
				stations[idx]["bomber_count"] = maxi(0, stations[idx]["bomber_count"] - send_b)
		elif source_id >= 0 and source_id < systems.size():
			systems[source_id].remove_fighters(send_f)
			systems[source_id].remove_bombers(send_b)

	# Remove invalid orders (reverse to preserve indices)
	for i in range(orders_to_remove.size() - 1, -1, -1):
		standing_orders[player_id].remove_at(orders_to_remove[i])


## Create fleet waves for standing order execution
func _create_order_fleet_waves(player_id: int, send_f: int, send_b: int, source_id: int, target_id: int, distance: float) -> void:
	var remaining_f: int = send_f
	var remaining_b: int = send_b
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
		fleets_in_transit.append(Fleet.new(
			player_id, wave_f, source_id, target_id,
			current_turn, distance, wave_b
		))
		remaining_f -= wave_f
		remaining_b -= wave_b


## Draw standing order arrows (shown only in order mode, styled like fleet arrows)
func _draw_standing_order_arrows() -> void:
	if not standing_orders.has(current_player):
		return

	for i in range(standing_orders[current_player].size()):
		var order = standing_orders[current_player][i]
		var source_pos = _get_entity_position(order["source_id"])
		var target_pos = _get_entity_position(order["target_id"])
		if source_pos == Vector2.ZERO or target_pos == Vector2.ZERO:
			continue
		var total_dist = source_pos.distance_to(target_pos)
		if total_dist < 1.0:
			continue
		var direction = (target_pos - source_pos).normalized()
		var perpendicular = Vector2(-direction.y, direction.x)

		var is_sel: bool = (i == selected_order_idx)
		var is_hov: bool = (i == hovered_order_idx)

		# Color by travel distance (same as normal send-fleet arrows)
		var travel_turns = Fleet.calculate_travel_time(total_dist, 1, 0)
		var color_index = clampi(travel_turns - 1, 0, ARROW_COLORS.size() - 1)
		var base_color = ARROW_COLORS[color_index]

		# Width and alpha by selection state (same base as normal arrows)
		var alpha: float = 0.7
		var width: float = ARROW_WIDTH
		if is_sel:
			alpha = 0.95
			width = ARROW_WIDTH + 1.0
		elif is_hov:
			alpha = 0.85
		var arrow_color = Color(base_color.r, base_color.g, base_color.b, alpha)

		# Shorten arrow end to not overlap with target
		var target_radius: float = STATION_DIAMOND_SIZE + 5
		if order["target_id"] < STATION_ID_OFFSET and order["target_id"] < systems.size():
			target_radius = systems[order["target_id"]]._get_radius() + 10
		var arrow_end = target_pos - direction * target_radius

		# Draw line
		draw_line(source_pos, arrow_end, arrow_color, width)

		# Draw arrow head (same size as normal send-fleet arrows)
		var head_base = arrow_end - direction * ARROW_HEAD_SIZE
		var head_left = head_base + perpendicular * ARROW_HEAD_SIZE * 0.5
		var head_right = head_base - perpendicular * ARROW_HEAD_SIZE * 0.5
		draw_colored_polygon(PackedVector2Array([arrow_end, head_left, head_right]), arrow_color)

		# Glow effect for selected order
		if is_sel:
			var glow_color = Color(0.0, 0.9, 1.0)
			for g in range(4):
				var gw = width + 2.0 + g * 2.0
				var ga = 0.15 * (1.0 - float(g) / 4.0)
				var gc = Color(glow_color.r, glow_color.g, glow_color.b, ga)
				draw_line(source_pos, arrow_end, gc, gw)
			# Glow on arrow head
			var glow_head_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.2)
			var glow_head_base = arrow_end - direction * (ARROW_HEAD_SIZE + 3)
			var glow_head_left = glow_head_base + perpendicular * (ARROW_HEAD_SIZE * 0.5 + 3)
			var glow_head_right = glow_head_base - perpendicular * (ARROW_HEAD_SIZE * 0.5 + 3)
			draw_colored_polygon(PackedVector2Array([arrow_end, glow_head_left, glow_head_right]), glow_head_color)

		# Label beside the arrow: only show garrison types that are set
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

		# Update info label for hovered/selected
		if is_hov or is_sel:
			var src_name = _get_entity_display_name(order["source_id"])
			var tgt_name = _get_entity_display_name(order["target_id"])
			system_info_label.text = "Order: %s -> %s | F-Garrison: %d, B-Garrison: %d" % [src_name, tgt_name, fg, bg]


## Draw a single station (diamond shape)
func _draw_single_station(station: Dictionary) -> void:
	var visible_to_player = _is_station_visible_to(station, current_player)
	if not visible_to_player:
		return

	var pos = station["position"]
	var size = STATION_DIAMOND_SIZE
	var color: Color
	var owned = station["owner_id"] == current_player

	if station["owner_id"] >= 0 and station["owner_id"] < players.size():
		color = players[int(station["owner_id"])].color
	else:
		color = Player.get_neutral_color()

	# Under construction: transparent
	if not station["operative"]:
		color.a = 0.5

	# Determine visibility level: in_scan (full intel), signature-only (partial), or remembered (gray)
	var in_scan = _is_station_in_scan_range(station, current_player)
	var signature_only = false
	if not in_scan and not owned:
		# Check if visible via signature (not in scan range, but signature extends detection)
		if not (current_player in station.get("discovered_by", [])):
			signature_only = true  # Only visible due to weapon signature
		color = Color(0.5, 0.5, 0.5, 0.5)

	# Draw diamond shape
	var diamond = PackedVector2Array([
		pos + Vector2(0, -size),   # Top
		pos + Vector2(size, 0),    # Right
		pos + Vector2(0, size),    # Bottom
		pos + Vector2(-size, 0),   # Left
	])
	draw_colored_polygon(diamond, color)

	# Outline
	var outline_color = color.lightened(0.3)
	outline_color.a = color.a
	for i in range(4):
		draw_line(diamond[i], diamond[(i + 1) % 4], outline_color, 1.5)

	# Selection halo (pulsing cyan, same style as star selection)
	var station_idx = stations.find(station)
	if station_idx == selected_station_idx and selected_station_idx >= 0:
		var pulse_time = fmod(Time.get_ticks_msec() / 1000.0 * 2.0, 1.0)  # 2 cycles/sec
		var pulse = (sin(pulse_time * TAU) + 1.0) / 2.0
		var sel_color = Color(0.0, 0.9, 1.0, 0.8 + pulse * 0.2)
		var halo_base_alpha = 0.3 + pulse * 0.2

		# Solid cyan outline (4px) around diamond
		var halo_offset = 4.0
		var halo_diamond = PackedVector2Array([
			pos + Vector2(0, -(size + halo_offset)),
			pos + Vector2(size + halo_offset, 0),
			pos + Vector2(0, size + halo_offset),
			pos + Vector2(-(size + halo_offset), 0),
		])
		for i in range(4):
			draw_line(halo_diamond[i], halo_diamond[(i + 1) % 4], sel_color, 4.0)

		# Soft glow beyond outline
		var glow_size = 10.0
		for g in range(5):
			var glow_offset = halo_offset + 4.0 + g * (glow_size / 5.0)
			var glow_alpha = (1.0 - float(g) / 5.0) * halo_base_alpha
			var glow_color = Color(0.0, 0.9, 1.0, glow_alpha)
			var glow_diamond = PackedVector2Array([
				pos + Vector2(0, -(size + glow_offset)),
				pos + Vector2(size + glow_offset, 0),
				pos + Vector2(0, size + glow_offset),
				pos + Vector2(-(size + glow_offset), 0),
			])
			for i in range(4):
				draw_line(glow_diamond[i], glow_diamond[(i + 1) % 4], glow_color, 1.5)
		queue_redraw()  # Keep animating while selected

	# Build progress indicator (ring around diamond)
	if not station["operative"] and owned:
		var progress = float(station["build_progress"]) / float(ShipTypes.STATION_BUILD_ROUNDS)
		if progress > 0:
			var arc_radius = size + 4
			var arc_points = PackedVector2Array()
			var arc_steps = int(progress * 32)
			for i_step in range(arc_steps + 1):
				var angle = -PI / 2.0 + (float(i_step) / 32.0) * TAU
				arc_points.append(pos + Vector2(cos(angle), sin(angle)) * arc_radius)
			if arc_points.size() > 1:
				draw_polyline(arc_points, Color(0, 1, 1, 0.7), 2.0)

	# Battery build progress indicator (orange arc around operative station)
	if station["operative"] and owned and station.get("building_battery", false):
		var target_rounds = station["battery_count"] + 1
		var bat_progress = float(station["battery_build_progress"]) / float(target_rounds)
		if bat_progress > 0:
			var arc_radius = size + 4
			var arc_points = PackedVector2Array()
			var arc_steps = int(bat_progress * 32)
			for i_step in range(arc_steps + 1):
				var angle = -PI / 2.0 + (float(i_step) / 32.0) * TAU
				arc_points.append(pos + Vector2(cos(angle), sin(angle)) * arc_radius)
			if arc_points.size() > 1:
				draw_polyline(arc_points, Color(1.0, 0.7, 0.0, 0.7), 2.0)

	# Ship count label (above diamond, font size 20, like star Label)
	if owned:
		if station["operative"]:
			var count_text = ""
			if station["fighter_count"] > 0 or station["bomber_count"] > 0:
				if station["bomber_count"] > 0:
					count_text = "%d/%d" % [station["fighter_count"], station["bomber_count"]]
				else:
					count_text = str(station["fighter_count"])
			# Append battery indicator like stars: "10 [2]"
			if station["battery_count"] > 0:
				if count_text != "":
					count_text += " [%d]" % station["battery_count"]
				else:
					count_text = "[%d]" % station["battery_count"]
			if count_text != "":
				draw_string(ThemeDB.fallback_font, pos + Vector2(-40, -size - 22), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	elif in_scan:
		# Enemy station in scan: show "?" for garrison, battery count visible
		var count_text = "?"
		if station["battery_count"] > 0:
			count_text += " [%d]" % station["battery_count"]
		draw_string(ThemeDB.fallback_font, pos + Vector2(-40, -size - 22), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	elif signature_only:
		# Detected via weapon signature only: show "?" without battery info (SS-17b)
		draw_string(ThemeDB.fallback_font, pos + Vector2(-40, -size - 22), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	elif current_player in station.get("discovered_by", []):
		# Discovered but not in scan: show "?" with "[?]" for batteries
		var count_text = "? [?]"
		draw_string(ThemeDB.fallback_font, pos + Vector2(-40, -size - 22), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.5, 0.5, 0.5))

	# Name label (below diamond, font size 14, like star NameLabel)
	var sname = station.get("name", "")
	if sname != "":
		draw_string(ThemeDB.fallback_font, pos + Vector2(-60, size + 20), sname, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


## Perform passive scan from own systems and stations to discover enemy stations
func _perform_passive_scan(player_id: int) -> void:
	for station in stations:
		if station["owner_id"] == player_id:
			continue
		if player_id in station["discovered_by"]:
			continue
		# Check passive scan (scan_range) + weapon signature (signature_range)
		# Detection occurs when distance <= scan_range + signature_range (SS-10b)
		if _is_station_in_scan_range(station, player_id):
			station["discovered_by"].append(player_id)
			continue
		# If not detected by pure scan, check with additive signature
		var signature = _get_station_signature_range(station)
		if signature > 0:
			var discovered = false
			for sys in systems:
				if sys.owner_id == player_id:
					var detect_range = ShipTypes.STATION_PASSIVE_SCAN_RANGE + signature
					if station["position"].distance_to(sys.global_position) <= detect_range:
						discovered = true
						break
			if not discovered:
				for other in stations:
					if other["owner_id"] == player_id and other["id"] != station["id"]:
						if other["operative"]:
							var detect_range = UniverseGenerator.MAX_SYSTEM_DISTANCE + signature
							if station["position"].distance_to(other["position"]) <= detect_range:
								discovered = true
								break
						elif other["build_progress"] >= ShipTypes.STATION_PARTIAL_SCAN_MIN_PROGRESS:
							var partial_range = UniverseGenerator.MAX_SYSTEM_DISTANCE * ShipTypes.STATION_PARTIAL_SCAN_MULTIPLIER + signature
							if station["position"].distance_to(other["position"]) <= partial_range:
								discovered = true
								break
			if discovered:
				station["discovered_by"].append(player_id)


## Check if player has any stations (for elimination check)
func _player_has_stations(player_id: int) -> bool:
	for station in stations:
		if station["owner_id"] == player_id:
			return true
	return false


## Find station index by station ID (not array index)
func _find_station_by_id(station_id: int) -> int:
	for i in range(stations.size()):
		if stations[i]["id"] == station_id:
			return i
	return -1


## Process fleet arrivals at stations
func _process_station_fleet_arrivals(arriving_at_stations: Dictionary) -> void:
	# Sort station indices in descending order for safe removal during destruction
	var station_indices = arriving_at_stations.keys()
	station_indices.sort()
	station_indices.reverse()

	for station_idx in station_indices:
		var station = stations[station_idx]
		var fleets_here: Array = arriving_at_stations[station_idx]
		var old_owner = station["owner_id"]

		var merged = Combat.merge_fleets_by_owner(fleets_here)

		# Friendly fleets: deliver material or reinforce garrison
		if merged.has(old_owner):
			var friendly = merged[old_owner]
			for fleet in fleets_here:
				if fleet.owner_id == old_owner:
					_process_fleet_arrival_at_station(fleet, station)
			merged.erase(old_owner)

		# Enemy fleets: combat
		if merged.size() > 0:
			var result = _resolve_station_combat(station, merged)

			# Apply results
			if result["conquest_occurred"] or (result["winner"] != old_owner and result["winner"] >= 0):
				# Station conquered = destroyed
				# Create combat report
				var attacker_id = result["winner"]
				var report_data = {
					"system_name": station.get("name", "Station"),
					"system_id": -1,
					"report_position": station["position"],
					"defender_name": _get_owner_name(old_owner),
					"defender_fighters": station["fighter_count"],
					"defender_bombers": station["bomber_count"],
					"defender_fighter_losses": result["defender_fighter_losses"],
					"defender_bomber_losses": result["defender_bomber_losses"],
					"attacker_name": _get_owner_name(attacker_id),
					"attacker_fighters": result["total_attacker_fighters"],
					"attacker_bombers": result["total_attacker_bombers"],
					"attacker_fighter_losses": result["attacker_fighter_losses"],
					"attacker_bomber_losses": result["attacker_bomber_losses"],
					"attacker_fighter_morale": result["attacker_fighter_morale"],
					"battery_fighter_kills": result["battery_fighter_kills"],
					"battery_bomber_kills": result["battery_bomber_kills"],
					"winner_name": _get_owner_name(attacker_id) + " (Station destroyed)",
					"remaining_fighters": result["remaining_fighters"],
					"remaining_bombers": result["remaining_bombers"],
					"batteries_before": station["battery_count"],
					"batteries_after": 0,
					"production_damage": 0,
					"conquest_occurred": true,
					"survivors_lost_fighters": result["remaining_fighters"],
					"survivors_lost_bombers": result["remaining_bombers"],
				}

				# Report for involved players
				if old_owner >= 0:
					if not pending_combat_reports.has(old_owner):
						pending_combat_reports[old_owner] = []
					pending_combat_reports[old_owner].append(report_data)
				if attacker_id >= 0 and attacker_id != old_owner:
					if not pending_combat_reports.has(attacker_id):
						pending_combat_reports[attacker_id] = []
					pending_combat_reports[attacker_id].append(report_data)

				_destroy_station(station_idx)
			else:
				# Defender held — create combat report
				station["fighter_count"] = result["remaining_fighters"]
				station["bomber_count"] = result["remaining_bombers"]

				# Determine attacker for report (first enemy in merged)
				var attacker_id = -1
				for aid in merged.keys():
					if aid != old_owner:
						attacker_id = aid
						break

				var report_data = {
					"system_name": station.get("name", "Station"),
					"system_id": -1,
					"report_position": station["position"],
					"defender_name": _get_owner_name(old_owner),
					"defender_fighters": station["fighter_count"] + result["defender_fighter_losses"],
					"defender_bombers": station["bomber_count"] + result["defender_bomber_losses"],
					"defender_fighter_losses": result["defender_fighter_losses"],
					"defender_bomber_losses": result["defender_bomber_losses"],
					"attacker_name": _get_owner_name(attacker_id),
					"attacker_fighters": result["total_attacker_fighters"],
					"attacker_bombers": result["total_attacker_bombers"],
					"attacker_fighter_losses": result["attacker_fighter_losses"],
					"attacker_bomber_losses": result["attacker_bomber_losses"],
					"attacker_fighter_morale": result["attacker_fighter_morale"],
					"battery_fighter_kills": result["battery_fighter_kills"],
					"battery_bomber_kills": result["battery_bomber_kills"],
					"winner_name": _get_owner_name(old_owner),
					"remaining_fighters": result["remaining_fighters"],
					"remaining_bombers": result["remaining_bombers"],
					"batteries_before": station["battery_count"],
					"batteries_after": station["battery_count"],
					"production_damage": 0,
					"conquest_occurred": false
				}

				if old_owner >= 0:
					if not pending_combat_reports.has(old_owner):
						pending_combat_reports[old_owner] = []
					pending_combat_reports[old_owner].append(report_data)
				if attacker_id >= 0 and attacker_id != old_owner:
					if not pending_combat_reports.has(attacker_id):
						pending_combat_reports[attacker_id] = []
					pending_combat_reports[attacker_id].append(report_data)




func _on_restart_pressed() -> void:
	game_over_screen.visible = false
	_show_setup_screen()


# ── FUT-05: Radar-Blip helpers ──────────────────────────────────────────────────

func _fleet_key(fleet: Fleet) -> String:
	if fleet.is_patrol:
		return "%d_patrol_%d_%d_%d" % [fleet.owner_id,
				int(fleet.waypoint.x), int(fleet.waypoint.y), fleet.departure_turn]
	if fleet.is_intercept:
		return "%d_intercept_%d_%d_%d" % [fleet.owner_id,
				int(fleet.intercept_point.x), int(fleet.intercept_point.y), fleet.departure_turn]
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
func _get_fleet_segment(fleet: Fleet) -> Dictionary:
	var src_pos: Vector2
	var tgt_pos: Vector2
	if fleet.is_patrol:
		if fleet.outbound:
			src_pos = _get_entity_position(fleet.source_system_id)
			tgt_pos = fleet.waypoint
		else:
			src_pos = fleet.waypoint
			tgt_pos = _get_entity_position(fleet.target_system_id)
		if src_pos == Vector2.ZERO or tgt_pos == Vector2.ZERO:
			return {}
	elif fleet.is_intercept:
		src_pos = _get_entity_position(fleet.source_system_id)
		tgt_pos = fleet.intercept_point
		if src_pos == Vector2.ZERO:
			return {}
	else:
		src_pos = _get_entity_position(fleet.source_system_id)
		tgt_pos = _get_entity_position(fleet.target_system_id)
		if src_pos == Vector2.ZERO or tgt_pos == Vector2.ZERO:
			return {}
	var total := float(fleet.arrival_turn - fleet.departure_turn)
	var p_end   := clampf(float(current_turn     - fleet.departure_turn) / total, 0.0, 1.0) if total > 0 else 1.0
	var p_start := clampf(float(current_turn - 1 - fleet.departure_turn) / total, 0.0, 1.0) if total > 0 else 0.0
	return {"start": src_pos.lerp(tgt_pos, p_start), "end": src_pos.lerp(tgt_pos, p_end)}


## Returns list of sensor source dicts for current player (stars + operative stations + own patrol fleets).
func _get_sensor_sources() -> Array:
	var sources: Array = []
	for sys in systems:
		if sys.owner_id == current_player:
			sources.append({
				"pos": sys.global_position,
				"base": ShipTypes.SENSOR_BASE_STAR,
				"per_ship": ShipTypes.SENSOR_PER_SHIP_STAR,
				"size_ratio": ShipTypes.SENSOR_SIZE_RATIO_STAR,
			})
	for station in stations:
		if station["owner_id"] == current_player and station["operative"]:
			sources.append({
				"pos": station["position"],
				"base": ShipTypes.SENSOR_BASE_STATION,
				"per_ship": ShipTypes.SENSOR_PER_SHIP_STATION,
				"size_ratio": ShipTypes.SENSOR_SIZE_RATIO_STATION,
			})
	for fleet in fleets_in_transit:
		if fleet.is_patrol and fleet.owner_id == current_player:
			var seg = _get_fleet_segment(fleet)
			if not seg.is_empty():
				sources.append({
					"pos": seg["start"].lerp(seg["end"], 0.5),
					"base": ShipTypes.SENSOR_BASE_PATROL,
					"per_ship": ShipTypes.SENSOR_PER_SHIP_PATROL,
					"size_ratio": ShipTypes.SENSOR_SIZE_RATIO_PATROL,
				})
	return sources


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


func _select_combat(mode: String) -> void:
	var bonus_map = {"aggressive": 1.0, "standard": Combat.DEFENDER_BONUS, "defensive": 2.0}
	game_defender_bonus = bonus_map.get(mode, Combat.DEFENDER_BONUS)
	_opt_btn(combat_a_btn, mode == "aggressive")
	_opt_btn(combat_s_btn, mode == "standard")
	_opt_btn(combat_d_btn, mode == "defensive")


func _select_fow(enabled: bool) -> void:
	game_fow_enabled = enabled
	_opt_btn(fow_on_btn,  enabled)
	_opt_btn(fow_off_btn, not enabled)


func _select_victory(mode: String) -> void:
	game_victory_condition = mode
	_opt_btn(victory_conq_btn, mode == "conquest")
	_opt_btn(victory_d75_btn,  mode == "dom75")
	_opt_btn(victory_d60_btn,  mode == "dom60")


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
	pending_combat_reports.clear()
	_pending_intercept_markers.clear()
	destroyed_stations.clear()
	shield_lines.clear()
	shield_activations.clear()
	for station in stations:
		if station.has("node") and station["node"]:
			station["node"].queue_free()
	stations.clear()
	next_station_id = 0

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
	end_turn_button.text = "End Turn"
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

	# Rebuild fleet list
	fleets_in_transit.clear()
	for fd in state["fleets"]:
		fleets_in_transit.append(Fleet.from_dict(fd))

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
				var sig := fleet.fighter_count + fleet.bomber_count * 1.5
				var key := _fleet_key(fleet)
				_fleet_blip_memory[key] = {
					"pos": seg["end"], "turn": current_turn,
					"size_hint": _fleet_size_hint(sig), "owner_id": fleet.owner_id,
				}
				# Trail: dim blip at previous turn's position (if fleet was already in transit last turn)
				var total := fleet.arrival_turn - fleet.departure_turn
				if total > 1 and current_turn - 1 > fleet.departure_turn:
					var trail_src: Vector2
					var trail_tgt: Vector2
					if fleet.is_patrol:
						if fleet.outbound:
							trail_src = _get_entity_position(fleet.source_system_id)
							trail_tgt = fleet.waypoint
						else:
							trail_src = fleet.waypoint
							trail_tgt = _get_entity_position(fleet.target_system_id)
					elif fleet.is_intercept:
						trail_src = _get_entity_position(fleet.source_system_id)
						trail_tgt = fleet.intercept_point
					else:
						trail_src = _get_entity_position(fleet.source_system_id)
						trail_tgt = _get_entity_position(fleet.target_system_id)
					var p_prev := clampf(float(current_turn - 1 - fleet.departure_turn) / float(total), 0.0, 1.0)
					var dim_pos := trail_src.lerp(trail_tgt, p_prev)
					_fleet_blip_memory["dim_" + key] = {
						"pos": dim_pos, "turn": current_turn - 1,
						"size_hint": _fleet_size_hint(sig), "owner_id": fleet.owner_id,
					}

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
	_update_ui()
	queue_redraw()


## Called when the server sends a new game state (initial or after turn resolution).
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
		end_turn_button.text = "Submit Orders"
		end_turn_button.tooltip_text = "Submit your orders for this turn (24-hour deadline starts on first submission)"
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
		end_turn_button.text = "End Turn"
	transition_screen.visible = false
	_waiting_missing_ids.clear()

	_apply_network_state(state)


## Called when the server sends combat reports after turn resolution.
func _on_network_combat_reports(reports: Array) -> void:
	if reports.is_empty():
		return
	pending_combat_reports[current_player] = reports
	# Populate persistent intercept markers from JSON-safe fields in the received reports
	_pending_intercept_markers.clear()
	for rpt in reports:
		if rpt.get("is_intercept_report", false):
			var ipos := Vector2(rpt.get("intercept_pos_x", 0.0), rpt.get("intercept_pos_y", 0.0))
			var iowner: int = int(rpt.get("intercept_owner_id", -1))
			_pending_intercept_markers.append({"pos": ipos, "owner_id": iowner})
	current_report_index = 0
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
		# FUT-28: update button label when server confirms retract or new turn starts
		if _mp_slow_mode:
			_mp_orders_submitted = false
			end_turn_button.text = "Submit Orders"
			end_turn_button.disabled = false
			end_turn_button.tooltip_text = "Submit your orders for this turn (24-hour deadline starts on first submission)"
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
	# Normal mode: show waiting overlay
	_waiting_missing_ids = missing_ids
	transition_screen.visible = true
	# Hide the Continue button — only the server advances the turn
	if continue_button:
		continue_button.visible = false
	_update_waiting_label()


## FUT-28: Update the turn_label with remaining deadline time (slow mode).
## Shown to all connected players regardless of submission state.
func _update_slow_mode_deadline_label() -> void:
	if not _mp_slow_mode or _mp_deadline_unix <= 0.0:
		return
	var secs_left := int(_mp_deadline_unix - Time.get_unix_time_from_system())
	secs_left = max(0, secs_left)
	var hours := secs_left / 3600
	var mins  := (secs_left % 3600) / 60
	turn_label.text = "Turn: %d  |  %dh %02dm left" % [current_turn, hours, mins]
	if _mp_orders_submitted:
		end_turn_button.tooltip_text = "Retract your submission — deadline: %dh %02dm remaining" % [hours, mins]


## Called when the server signals the game is over.
func _on_network_game_over(winner_id: int) -> void:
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
	_show_game_over(winner_id)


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
	game_over_screen.visible = true
	winner_label.text = "You have been eliminated!"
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


## Build the waiting-screen label text from missing players + reconnect countdowns.
func _update_waiting_label() -> void:
	if not transition_screen.visible:
		return
	var lines: Array[String] = []
	if _waiting_missing_ids.is_empty() and _reconnect_countdowns.is_empty():
		transition_label.text = "Processing turn…"
		return
	if not _waiting_missing_ids.is_empty():
		var names: Array[String] = []
		for pid in _waiting_missing_ids:
			if pid < players.size():
				names.append(players[pid].player_name)
			else:
				names.append("Player %d" % (pid + 1))
		lines.append("Waiting for:\n%s" % "\n".join(names))
	for pid in _reconnect_countdowns:
		var secs: int = int(ceil(_reconnect_countdowns[pid]))
		var pname: String = "Player %d" % (pid + 1)
		if pid < players.size():
			pname = players[pid].player_name
		lines.append("%s: reconnect window %ds" % [pname, secs])
	transition_label.text = "\n\n".join(lines)


func _process(delta: float) -> void:
	# Keep overlays in sync with main redraws
	if not server_mode and game_started:
		_patrol_overlay.queue_redraw()
		_blip_overlay.queue_redraw()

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


# ── FUT-01: Save / Load ────────────────────────────────────────────────────────

## Write the current game state to user://saves/<slot_name>.json.
func save_game(slot_name: String) -> void:
	if server_mode:
		return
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
		},
		"state": state,
	}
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
func _sync_web_fs() -> void:
	if OS.get_name() == "Web":
		JavaScriptBridge.eval("Module['FS'].syncfs(false, function(err){ if(err) console.error('FS sync failed:',err); });")


## Load and restore a game from user://saves/<slot_name>.json.
## Returns true on success.
func load_game(slot_name: String) -> bool:
	var path = "user://saves/%s.json" % slot_name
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
	_start_game_from_state(migrated["state"])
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
	pending_combat_reports.clear()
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
		node.system_hover_started.connect(_on_system_hover_started)
		node.system_hover_ended.connect(_on_system_hover_ended)
		systems.append(node)

	current_player = int(state["current_player"])
	current_turn = int(state["turn"])
	next_station_id = int(state.get("next_station_id", 0))
	game_started = true
	game_ended = false

	if _touch_mode:
		_zoom_to_fit()

	# Restore fleets, shields, stations, system memory, standing orders
	_apply_network_state(state)

	# Show game UI
	setup_screen.visible = false
	if _save_load_panel:
		_save_load_panel.visible = false
	$HUD/TopBar.visible = true
	$HUD/BottomBar.visible = true
	end_turn_button.disabled = false
	end_turn_button.text = "End Turn"
	transition_screen.visible = false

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
	return "Turn %d  %04d-%02d-%02d %02d:%02d" % [
		turn, dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"]]


## Build the save/load overlay panel and slot buttons (called once from _ready).
func _create_save_load_ui() -> void:
	_save_load_panel = Panel.new()
	_save_load_panel.visible = false
	_save_load_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	$HUD.add_child(_save_load_panel)

	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_save_load_panel.add_child(center)

	var inner = Panel.new()
	inner.custom_minimum_size = Vector2(460, 0)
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
	_save_load_title.text = "Save Game"
	_save_load_title.add_theme_font_size_override("font_size", 28)
	_save_load_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_save_load_title)

	_save_slot_buttons.clear()
	for i in range(SAVE_SLOTS.size()):
		var btn = Button.new()
		btn.text = SAVE_SLOT_NAMES[i]
		btn.add_theme_font_size_override("font_size", 20)
		btn.pressed.connect(_on_save_slot_pressed.bind(i))
		box.add_child(btn)
		_save_slot_buttons.append(btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.add_theme_font_size_override("font_size", 20)
	cancel_btn.pressed.connect(_on_save_load_cancel)
	box.add_child(cancel_btn)


## Show the save/load panel in the given mode ("save" or "load").
func _show_save_load_panel(mode: String) -> void:
	_save_load_mode = mode
	_save_load_title.text = "Save Game" if mode == "save" else "Load Game"
	for i in range(SAVE_SLOTS.size()):
		var info = _get_slot_info(SAVE_SLOTS[i])
		if info.is_empty():
			_save_slot_buttons[i].text = SAVE_SLOT_NAMES[i] + "   [empty]"
			_save_slot_buttons[i].disabled = (mode == "load")
		else:
			_save_slot_buttons[i].text = SAVE_SLOT_NAMES[i] + "   " + info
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
			if _quit_abort_mode:
				_abort_game_to_setup()
			else:
				get_tree().quit()
	else:
		if not load_game(slot_name):
			push_error("load_game: failed to load slot %s" % slot_name)


func _on_save_load_cancel() -> void:
	_save_load_panel.visible = false
	_quit_pending = false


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


## Intercept window close — quit the application.
func _on_quit_requested() -> void:
	if server_mode:
		get_tree().quit()
		return
	if _quit_confirm_panel and _quit_confirm_panel.visible:
		return
	if not game_started or game_ended:
		get_tree().quit()
		return
	_quit_abort_mode = false
	if _network_backend != null:
		_quit_save_btn.visible = false
		_quit_nosave_btn.text = "Leave & quit"
	else:
		_quit_save_btn.visible = true
		_quit_save_btn.text = "Save & Quit"
		_quit_nosave_btn.text = "Quit without saving"
	_quit_confirm_panel.visible = true


## X button — abort current game and return to setup screen.
func _on_abort_game_pressed() -> void:
	if _quit_confirm_panel and _quit_confirm_panel.visible:
		return
	if not game_started or game_ended:
		_abort_game_to_setup()
		return
	_quit_abort_mode = true
	if _network_backend != null:
		_quit_save_btn.visible = false
		_quit_nosave_btn.text = "Leave & go to menu"
	else:
		_quit_save_btn.visible = true
		_quit_save_btn.text = "Save & go to menu"
		_quit_nosave_btn.text = "Abort without saving"
	_quit_confirm_panel.visible = true


func _abort_game_to_setup() -> void:
	if _network_backend != null:
		_network_backend.stop()
		_network_backend = null
	_mp_slow_mode = false
	_mp_orders_submitted = false
	_mp_deadline_unix = 0.0
	game_started = false
	game_ended = false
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


func _on_quit_save_pressed() -> void:
	_quit_confirm_panel.visible = false
	_quit_pending = true
	_show_save_load_panel("save")


func _on_quit_nosave_pressed() -> void:
	_quit_confirm_panel.visible = false
	if _quit_abort_mode:
		_abort_game_to_setup()
	else:
		if _network_backend != null:
			_network_backend.stop()
			_network_backend = null
		get_tree().quit()


func _on_quit_cancel_pressed() -> void:
	_quit_confirm_panel.visible = false


## Build the quit-confirmation overlay panel (called once from _ready).
func _create_quit_confirm_ui() -> void:
	_quit_confirm_panel = Panel.new()
	_quit_confirm_panel.visible = false
	_quit_confirm_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Add to TransitionLayer (layer 10) so it renders above the hotseat
	# transition screen (also in TransitionLayer) and above HUD (layer 1).
	$TransitionLayer.add_child(_quit_confirm_panel)

	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_quit_confirm_panel.add_child(center)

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

	var title = Label.new()
	title.text = "Quit game?"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_quit_save_btn = Button.new()
	_quit_save_btn.text = "Save & Quit"
	_quit_save_btn.add_theme_font_size_override("font_size", 22)
	_quit_save_btn.pressed.connect(_on_quit_save_pressed)
	box.add_child(_quit_save_btn)

	_quit_nosave_btn = Button.new()
	_quit_nosave_btn.text = "Quit without saving"
	_quit_nosave_btn.add_theme_font_size_override("font_size", 22)
	_quit_nosave_btn.pressed.connect(_on_quit_nosave_pressed)
	box.add_child(_quit_nosave_btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.add_theme_font_size_override("font_size", 22)
	cancel_btn.pressed.connect(_on_quit_cancel_pressed)
	box.add_child(cancel_btn)
