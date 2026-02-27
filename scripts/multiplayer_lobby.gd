extends CanvasLayer

## FUT-22 – Multiplayer Lobby UI
##
## Handles: connect to server, create/join game, waiting room, start game.
## After a successful game start the lobby hides itself and signals the parent
## so main.gd (or a scene manager) can switch to the game view.

signal game_ready(backend: NetworkGameBackend, player_id: int)
signal back_pressed()

enum LobbyState { CONNECT, WAITING, CONNECTING }

var _state: LobbyState = LobbyState.CONNECT
var _client: NetworkClient = null
var _player_id: int = -1
var _game_code: String = ""
var _is_host: bool = false
var _players: Array = []   # [{player_id, player_name, is_ai}]


# ── Node references (set in _ready) ───────────────────────────────────────────

@onready var connect_panel: VBoxContainer = $Background/Center/Panel/MarginContainer/VBox/ConnectPanel
@onready var waiting_panel: VBoxContainer = $Background/Center/Panel/MarginContainer/VBox/WaitingPanel
@onready var connecting_panel: VBoxContainer = $Background/Center/Panel/MarginContainer/VBox/ConnectingPanel

@onready var server_ip_input: LineEdit = $Background/Center/Panel/MarginContainer/VBox/ConnectPanel/ServerIPInput
@onready var player_name_input: LineEdit = $Background/Center/Panel/MarginContainer/VBox/ConnectPanel/PlayerNameInput
@onready var game_code_input: LineEdit = $Background/Center/Panel/MarginContainer/VBox/ConnectPanel/JoinRow/GameCodeInput
@onready var create_btn: Button = $Background/Center/Panel/MarginContainer/VBox/ConnectPanel/CreateGameBtn
@onready var join_btn: Button = $Background/Center/Panel/MarginContainer/VBox/ConnectPanel/JoinRow/JoinGameBtn
@onready var back_btn: Button = $Background/Center/Panel/MarginContainer/VBox/ConnectPanel/BackBtn
@onready var connect_status_label: Label = $Background/Center/Panel/MarginContainer/VBox/ConnectPanel/StatusLabel

@onready var waiting_code_label: Label = $Background/Center/Panel/MarginContainer/VBox/WaitingPanel/GameCodeLabel
@onready var player_list_label: Label = $Background/Center/Panel/MarginContainer/VBox/WaitingPanel/PlayerListLabel
@onready var start_game_btn: Button = $Background/Center/Panel/MarginContainer/VBox/WaitingPanel/StartGameBtn
@onready var waiting_back_btn: Button = $Background/Center/Panel/MarginContainer/VBox/WaitingPanel/BackBtn
@onready var waiting_status_label: Label = $Background/Center/Panel/MarginContainer/VBox/WaitingPanel/StatusLabel

@onready var connecting_label: Label = $Background/Center/Panel/MarginContainer/VBox/ConnectingPanel/ConnectingLabel


func _ready() -> void:
	_show_panel(LobbyState.CONNECT)
	server_ip_input.text = "127.0.0.1:%d" % 7777
	create_btn.pressed.connect(_on_create_pressed)
	join_btn.pressed.connect(_on_join_pressed)
	back_btn.pressed.connect(_on_back_pressed)
	start_game_btn.pressed.connect(_on_start_game_pressed)
	waiting_back_btn.pressed.connect(_on_waiting_back_pressed)


# ── Panel switching ────────────────────────────────────────────────────────────

func _show_panel(new_state: LobbyState) -> void:
	_state = new_state
	connect_panel.visible = (new_state == LobbyState.CONNECT)
	waiting_panel.visible = (new_state == LobbyState.WAITING)
	connecting_panel.visible = (new_state == LobbyState.CONNECTING)


# ── Button handlers ────────────────────────────────────────────────────────────

func _on_create_pressed() -> void:
	var player_name = player_name_input.text.strip_edges()
	if player_name.is_empty():
		player_name = "Player 1"
	_connect_and_send(player_name, true, "")


func _on_join_pressed() -> void:
	var player_name = player_name_input.text.strip_edges()
	if player_name.is_empty():
		player_name = "Player"
	var code = game_code_input.text.strip_edges().to_upper()
	if code.length() != 4:
		connect_status_label.text = "Game code must be 4 letters."
		return
	_connect_and_send(player_name, false, code)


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

func _connect_and_send(player_name: String, is_host: bool, code: String) -> void:
	_is_host = is_host
	connecting_label.text = "Connecting to server…"
	_show_panel(LobbyState.CONNECTING)

	_client = NetworkClient.new()
	add_child(_client)
	_client.connected_to_server.connect(_on_connected.bind(player_name, is_host, code))
	_client.connection_failed.connect(_on_connection_failed)
	_client.disconnected_from_server.connect(_on_disconnected)
	_client.game_joined.connect(_on_game_joined)
	_client.lobby_state_updated.connect(_on_lobby_state_updated)
	_client.game_started.connect(_on_game_started)
	_client.server_error.connect(_on_server_error)

	var raw = server_ip_input.text.strip_edges()
	var url = raw if raw.begins_with("ws") else "ws://%s" % raw
	_client.connect_to_server(url)


func _on_connected(player_name: String, is_host: bool, code: String) -> void:
	connecting_label.text = "Connected — joining…"
	if is_host:
		_client.send_create_game(player_name, {"max_players": 4})
	else:
		_client.send_join_game(code, player_name)


func _on_connection_failed() -> void:
	_show_panel(LobbyState.CONNECT)
	connect_status_label.text = "Connection failed. Check server address."
	_cleanup_client()


func _on_disconnected() -> void:
	if _state == LobbyState.WAITING:
		_show_panel(LobbyState.CONNECT)
		connect_status_label.text = "Disconnected from server."
	_cleanup_client()


func _on_game_joined(player_id: int, _token: String, game_code: String) -> void:
	_player_id = player_id
	_game_code = game_code
	waiting_code_label.text = "Game Code: %s" % game_code
	start_game_btn.visible = (_player_id == 0)  # Only host sees Start button
	waiting_status_label.text = ""
	_show_panel(LobbyState.WAITING)


func _on_lobby_state_updated(players: Array, _game_code: String) -> void:
	_players = players
	_refresh_player_list()


func _on_game_started() -> void:
	# Hand off to the game — emit signal so parent can switch scenes
	var backend = NetworkGameBackend.new(_client, _player_id)
	visible = false
	game_ready.emit(backend, _player_id)


func _on_server_error(message: String) -> void:
	if _state == LobbyState.CONNECTING:
		_show_panel(LobbyState.CONNECT)
		connect_status_label.text = "Error: %s" % message
		_cleanup_client()
	else:
		waiting_status_label.text = "Server: %s" % message


# ── UI helpers ─────────────────────────────────────────────────────────────────

func _refresh_player_list() -> void:
	var lines: Array[String] = []
	for p in _players:
		var suffix = " (host)" if p["player_id"] == 0 else ""
		var ai_tag = " [AI]" if p.get("is_ai", false) else ""
		lines.append("• %s%s%s" % [p["player_name"], suffix, ai_tag])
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
	_players.clear()
