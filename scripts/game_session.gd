extends Node
class_name GameSession

## FUT-22 – One active game session on the server.
##
## Manages the player list, turn state, order collection, and round resolution.
## The session is owned by ServerMain and lives as a child node.

const DEBUG_SESSION = false  # Set true for verbose multiplayer debug output
const CHAT_MAX_LENGTH := 300   # Must match main.gd CHAT_MAX_LENGTH
const CHAT_HISTORY_MAX := 1000 # FIFO cap for _chat_history

## Emitted when the abandon timer expires. ServerMain listens and frees the session.
signal session_abandoned()
signal lobby_timed_out()

enum SessionState { LOBBY, IN_PROGRESS, FINISHED }

var game_code: String = ""
var state: SessionState = SessionState.LOBBY

# Array of { peer_id, player_id, player_name, token, is_ai, disconnected, orders_submitted }
var _players: Array = []

# player_id -> { "orders": Array } for current turn
var _pending_orders: Dictionary = {}
var _resolving: bool = false  # FUT-37: guard against re-entrant resolution while an async LLM turn is in flight

# #46: AI/LLM decisions for the CURRENT round, gathered as soon as the round starts (in parallel with
# the human(s) still deciding) rather than only once all humans have submitted. See _start_ai_gathering.
var _prefetch_gathered: Dictionary = {}  # pid -> decisions, filled in as _run_ai_gathering progresses
var _prefetch_active: bool = false       # a prefetch was started for the round currently in progress
var _prefetch_done: bool = false         # the sequential gather loop below has finished
# A round-start gathering was SKIPPED because no human was connected (typically: sessions restored at
# server startup, which would otherwise fire an LLM call per restored game against an idle server).
# Set by _start_ai_gathering, consumed by reconnect_player once a human is actually there.
var _gathering_deferred: bool = false

# The instantiated main.gd game node (added as child when game starts)
var _game: Node = null

# Back-reference to ServerMain for sending messages
var _server: Node = null

# Maximum players (set from create_game settings)
var _max_players: int = 4

# Slot configuration: Array[{type: "human"|"ai", tactic: int}], index = player_id
var _slot_configs: Array = []

# Configurable timeout (seconds) until an all-disconnected session is torn down.
var _abandon_timeout_sec: float = 300.0
# Abandon timer: seconds remaining until session_abandoned fires. -1 = not running.
var _abandon_timer: float = -1.0

# Configurable timeout (seconds) before AI permanently takes over a disconnected player.
var _reconnect_timeout_sec: float = 60.0
# Per-player reconnect timers: player_id -> remaining seconds. Only active while > 0.
var _reconnect_timers: Dictionary = {}

# Configurable inactivity timeout (seconds) — 0 = disabled.
# If a connected player does not submit their turn within this time, they are kicked.
var _inactivity_timeout_sec: float = 0.0
# Per-player inactivity timers: player_id -> remaining seconds. Only active while > 0.
var _inactivity_timers: Dictionary = {}

# Set true when this session was restored from a save file.
# Used in reconnect_player() to send game_started instead of game_state_update
# for the player's very first connection to this session instance.
var _resumed_from_save: bool = false

var _password: String = ""
var _public: bool = false            # FUT-25: true = appears in game browser list
# FUT-25: Lobby timeout for public games. Chosen in add_player() based on slow_mode.
# 0 = disabled (private games). Timer fires session_abandoned if game hasn't started.
var _lobby_timeout_public_sec: float = 0.0       # real-time public games
var _lobby_timeout_public_slow_sec: float = 0.0  # slow-mode public games
var _lobby_timer: float = -1.0                   # countdown; -1 = not running
var _token_expiry_sec: float = 0.0  # 0 = disabled; applies only to resumed sessions
var _save_timestamp: float = 0.0    # Unix timestamp from the save envelope

# FUT-28: Slow mode — daily wall-clock deadline, players may adjust orders freely until then
var _slow_mode: bool = false
var _turn_deadline_unix: float = 0.0      # Unix timestamp of next deadline
var _slow_turn_hour: int = ShipTypes.SLOW_TURN_HOUR_DEFAULT
var _slow_ai_takeover_sec: float = ShipTypes.SLOW_AI_TAKEOVER_HOURS_DEFAULT * 3600.0

# In-game chat history — delivered to joining/reconnecting players (FUT-27)
var _chat_history: Array[Dictionary] = []
var _chat_msg_seq: int = 0  # Monotonic counter; stored in each message as "seq"

# Alliance negotiations (FUT-29): negotiation_id -> {player_a, player_b, created_turn,
#   expires_turn, terms, pay_a_sources, pay_a_target (A's recv sys), pay_b_sources, pay_b_target (B's recv sys), approved_by}
var _alliance_negotiations: Dictionary = {}
var _next_neg_seq: int = 0
var _next_alliance_seq: int = 0

# Combat reports for players who were disconnected during turn resolution.
# Structure: player_id (int) -> Array[Array] where each inner Array is one turn's reports.
# Delivered on reconnect; cleared on receipt of "reports_acked" from the client.
# When AI permanently takes over a slot, reports for that slot are discarded.
var _reconnect_combat_reports: Dictionary = {}

# Game settings (FUT-06)
var _galaxy_size: String = "medium"
var _combat_balance: String = "standard"
var _fow_enabled: bool = true
var _victory_condition: String = "conquest"
var _rebels_enabled: bool = true
var _marauders_enabled: bool = true
var _contested_enabled: bool = false
var _allied_victory: bool = false  # FUT-44
# FUT-45 MP: optional-module toggles (default on = FULL, i.e. today's MP behaviour until the host flips them)
var _diplomacy_enabled: bool = true
var _stations_enabled: bool = true
var _shields_enabled: bool = true
var _raid_enabled: bool = true
var _patrols_enabled: bool = true
var _intercept_enabled: bool = true
var _carriers_enabled: bool = true
var _seed: int = 0  # FUT: host-supplied seed for the map/game (0 = random)

## FUT-32: game logging level for MP server (-1 = off/default; set via --log-level=result|summary|full)
var _mp_log_level: int = -1


func init(code: String, server: Node, abandon_timeout_sec: float = 300.0, reconnect_timeout_sec: float = 60.0, inactivity_timeout_sec: float = 0.0, token_expiry_sec: float = 0.0, lobby_timeout_public_sec: float = 0.0, lobby_timeout_public_slow_sec: float = 0.0) -> void:
	game_code = code
	_server = server
	_abandon_timeout_sec = abandon_timeout_sec
	_reconnect_timeout_sec = reconnect_timeout_sec
	_inactivity_timeout_sec = inactivity_timeout_sec
	_token_expiry_sec = token_expiry_sec
	_lobby_timeout_public_sec = lobby_timeout_public_sec
	_lobby_timeout_public_slow_sec = lobby_timeout_public_slow_sec
	# FUT-32: parse --log-level CLI arg (-1 = off, which is the default)
	_mp_log_level = GameLogger.parse_cli_log_level()


## FUT-28: Calculate the next UTC wall-clock deadline for the slow-mode turn.
## Returns the Unix timestamp of the next occurrence of _slow_turn_hour:00 UTC
## that is at least 1 hour in the future (to avoid firing immediately on game start).
func _calculate_next_deadline() -> float:
	var now := Time.get_unix_time_from_system()
	var dt  := Time.get_datetime_dict_from_unix_time(int(now))
	var seconds_since_midnight: int = dt["hour"] * 3600 + dt["minute"] * 60 + dt["second"]
	var target_seconds_from_midnight: int = _slow_turn_hour * 3600
	var deadline: float
	if target_seconds_from_midnight > seconds_since_midnight:
		deadline = now + (target_seconds_from_midnight - seconds_since_midnight)
	else:
		deadline = now + (86400 - seconds_since_midnight + target_seconds_from_midnight)
	# Ensure at least 1 h in the future — avoid immediate fire when game starts near deadline
	if deadline - now < ShipTypes.SLOW_MIN_DEADLINE_LEAD_SEC:
		deadline += 86400.0
	return deadline


func _process(delta: float) -> void:
	# Tick per-player reconnect timers
	var expired: Array = []
	for pid in _reconnect_timers:
		_reconnect_timers[pid] -= delta
		if _reconnect_timers[pid] <= 0.0:
			expired.append(pid)
	for pid in expired:
		_reconnect_timers.erase(pid)
		_on_reconnect_timeout(pid)

	# Tick per-player inactivity timers
	var inactive: Array = []
	for pid in _inactivity_timers:
		_inactivity_timers[pid] -= delta
		if _inactivity_timers[pid] <= 0.0:
			inactive.append(pid)
	for pid in inactive:
		_inactivity_timers.erase(pid)
		_on_inactivity_timeout(pid)

	# FUT-28: Check slow-mode turn deadline
	if _slow_mode and _turn_deadline_unix > 0.0 and state == SessionState.IN_PROGRESS:
		if Time.get_unix_time_from_system() >= _turn_deadline_unix:
			# Auto-submit any player who has not yet submitted (AI decides their moves)
			for entry in _players:
				if not entry["is_ai"] and not entry.get("ai_permanent", false) and not entry["orders_submitted"]:
					_pending_orders[entry["player_id"]] = {"orders": []}
					entry["orders_submitted"] = true
			print("GameSession %s: slow-mode deadline expired, auto-resolving turn" % game_code)
			_resolve_turn()  # _resolve_turn() recalculates the next deadline

	# FUT-25: Tick lobby timeout (public games only, LOBBY state)
	if _lobby_timer >= 0.0 and state == SessionState.LOBBY:
		_lobby_timer -= delta
		if _lobby_timer <= 0.0:
			_lobby_timer = -1.0
			print("GameSession %s: public lobby timeout expired, closing" % game_code)
			lobby_timed_out.emit()
			session_abandoned.emit()
			return

	# Tick abandon timer
	if _abandon_timer < 0.0:
		return
	_abandon_timer -= delta
	if _abandon_timer <= 0.0:
		_abandon_timer = -1.0
		_save_mp_game()  # Persist state before tearing down
		print("GameSession %s: abandon timeout reached, shutting down" % game_code)
		session_abandoned.emit()


# ── Player management ──────────────────────────────────────────────────────────

## Add the host player (player_id = 0). Returns session token.
func add_player(peer_id: int, player_name: String, is_ai: bool, settings: Dictionary) -> String:
	_max_players = settings.get("max_players", 4)
	_password = settings.get("password", "").strip_edges()
	_public = settings.get("public", false)
	_galaxy_size      = settings.get("galaxy_size", "medium")
	_combat_balance   = settings.get("combat_balance", "standard")
	_fow_enabled      = settings.get("fow", true)
	_victory_condition = settings.get("victory", "conquest")
	_rebels_enabled          = settings.get("rebels", true)
	_marauders_enabled         = settings.get("marauders", settings.get("raiders", true))
	_contested_enabled = settings.get("contested", false)
	_allied_victory = settings.get("allied_victory", false)  # FUT-44
	# FUT-45 MP: optional modules (missing key defaults on = FULL, matching legacy MP games)
	_diplomacy_enabled = settings.get("diplomacy", true)
	_stations_enabled = settings.get("stations", true)
	_shields_enabled = settings.get("shields", true)
	_raid_enabled = settings.get("raid", true)
	_patrols_enabled = settings.get("patrols", true)
	_intercept_enabled = settings.get("intercept", true)
	_carriers_enabled = settings.get("carriers", true)
	_seed = int(settings.get("seed", 0))
	_slow_mode              = settings.get("slow_mode", false)
	_slow_turn_hour         = int(settings.get("slow_turn_hour", ShipTypes.SLOW_TURN_HOUR_DEFAULT))
	_slow_ai_takeover_sec   = float(settings.get("slow_ai_takeover_hours", ShipTypes.SLOW_AI_TAKEOVER_HOURS_DEFAULT)) * 3600.0
	var slots_raw = settings.get("slots", [])
	_slot_configs = []
	for i in range(_max_players):
		if i < slots_raw.size():
			_slot_configs.append(slots_raw[i])
		else:
			_slot_configs.append({"type": "human", "tactic": Player.AiTactic.BALANCED})
	# Slot 0 is always the host (human)
	_slot_configs[0] = {"type": "human", "tactic": Player.AiTactic.NONE}
	var token = _generate_token()
	_players.append({
		"peer_id": peer_id,
		"player_id": 0,
		"player_name": player_name,
		"token": token,
		"is_ai": is_ai,
		"disconnected": false,
		"orders_submitted": false,
	})
	# FUT-25: Start lobby timeout for public games. The timer is independent of how
	# many players join — it only stops when the game actually starts (IN_PROGRESS).
	if _public:
		var timeout := _lobby_timeout_public_slow_sec if _slow_mode else _lobby_timeout_public_sec
		if timeout > 0.0:
			_lobby_timer = timeout
			print("GameSession %s: public lobby timeout started (%.0fs)" % [game_code, timeout])
	_broadcast_lobby_state()
	return token


## FUT-25: Return a public summary of this session for the game browser.
## Only called for sessions with _public == true and state != FINISHED.
func get_public_info() -> Dictionary:
	var total_human_slots: int = 0
	for slot in _slot_configs:
		if slot.get("type", "") == "human":
			total_human_slots += 1
	var claimed: Array = []
	for entry in _players:
		if not entry.get("is_ai", false) and not entry.get("ai_permanent", false):
			claimed.append(entry)
	claimed.sort_custom(func(a, b): return a["player_id"] < b["player_id"])
	var player_names: Array = []
	for entry in claimed:
		player_names.append(entry["player_name"])
	return {
		"game_code":         game_code,
		"state":             "lobby" if state == SessionState.LOBBY else "in_progress",
		"password_protected": _password != "",
		"slow_mode":         _slow_mode,
		"galaxy_size":       _galaxy_size,
		"combat_balance":    _combat_balance,
		"fow":               _fow_enabled,
		"victory":           _victory_condition,
		"total_human_slots": total_human_slots,
		"open_human_slots":  total_human_slots - claimed.size(),
		"players":           player_names,
	}


## Add a joining player. Returns {"player_id", "token"} or {"error"}.
## Also handles mid-game join: if the game is already running and the requested slot
## was configured as human but started as an AI placeholder (no _players entry),
## the joining human takes over that slot immediately.
func join_player(peer_id: int, player_name: String, password: String = "") -> Dictionary:
	if _password != "" and password != _password:
		return {"error": "wrong password"}

	# Find the first unclaimed human-configured slot.
	# In LOBBY state slot 0 is also eligible — the original host may have left and
	# a rejoining player should be able to reclaim it.
	# In IN_PROGRESS state slot 0 is reserved for the host who created the game;
	# mid-game joiners fill AI-placeholder slots starting from slot 1.
	var claimed: Dictionary = {}
	for e in _players:
		claimed[e["player_id"]] = true
	var target_slot = -1
	var slot_search_start := 0 if state == SessionState.LOBBY else 1
	for i in range(slot_search_start, _slot_configs.size()):
		if _slot_configs[i]["type"] != "human":
			continue
		if not claimed.has(i):
			target_slot = i
			break
		# In IN_PROGRESS: allow a human to reclaim a permanently AI-taken slot.
		if state == SessionState.IN_PROGRESS:
			var ex: Dictionary = _find_player(i) as Dictionary
			if ex != null and ex.get("ai_permanent", false):
				target_slot = i
				break

	# The loop above starts at slot 1 for IN_PROGRESS on purpose (a stranger shouldn't be able to
	# grab the host identity out from under a genuinely-still-reconnectable host), but that also
	# means slot 0 was never reachable through the ai_permanent-reclaim branch either — and
	# reconnect_player() flatly refuses an ai_permanent slot for ANY player (its token is dead by
	# then), so the host had no way back in at all once AI took over permanently, short of a full
	# server restart (which silently drops ai_permanent since resume_from_save() doesn't persist
	# it). Once ai_permanent is true there's no more "protect the still-reconnectable host" reason
	# left to keep excluding slot 0, so extend the exact same reclaim check to it.
	if state == SessionState.IN_PROGRESS and target_slot == -1 and _slot_configs.size() > 0 \
			and _slot_configs[0]["type"] == "human":
		var host_entry: Dictionary = _find_player(0) as Dictionary
		if host_entry != null and host_entry.get("ai_permanent", false):
			target_slot = 0

	if state == SessionState.LOBBY:
		if target_slot == -1:
			return {"error": "no open slots"}
		var unique_name = _unique_player_name(player_name)
		var token = _generate_token()
		_players.append({
			"peer_id": peer_id,
			"player_id": target_slot,
			"player_name": unique_name,
			"token": token,
			"is_ai": false,
			"disconnected": false,
			"orders_submitted": false,
		})
		if DEBUG_SESSION:
			print("[Session %s] Player %d joined lobby as '%s'" % [game_code, target_slot, unique_name])
		_broadcast_lobby_state()
		return {"player_id": target_slot, "token": token}

	if state == SessionState.IN_PROGRESS:
		# Allow joining a running game when there is a human-configured slot that was
		# started as an AI placeholder because no human joined before game start.
		if target_slot == -1:
			# If there are disconnected slots, the game is in progress with missing players —
			# return "game already started" so the lobby triggers the reconnect flow.
			var has_disconnected := _players.any(func(e): return not e["is_ai"] \
				and not e.get("ai_permanent", false) and e["disconnected"])
			return {"error": "game already started" if has_disconnected else "no open slots"}
		var unique_name = _unique_player_name(player_name, target_slot)
		var token = _generate_token()
		var existing_entry: Dictionary = _find_player(target_slot) as Dictionary
		if existing_entry != null:
			# Reclaim from permanent AI — update the entry in place.
			existing_entry["peer_id"] = peer_id
			existing_entry["player_name"] = unique_name
			existing_entry["token"] = token
			existing_entry["is_ai"] = false
			existing_entry["disconnected"] = false
			existing_entry["orders_submitted"] = _pending_orders.has(target_slot)
			existing_entry.erase("ai_permanent")
		else:
			_players.append({
				"peer_id": peer_id,
				"player_id": target_slot,
				"player_name": unique_name,
				"token": token,
				"is_ai": false,
				"disconnected": false,
				"orders_submitted": false,
			})
		# Convert the AI placeholder in the game state to a human player
		if target_slot < _game.players.size():
			_game.players[target_slot].is_ai = false
			_game.players[target_slot].player_name = unique_name
		# Start inactivity timer for the new player
		if _inactivity_timeout_sec > 0.0:
			_inactivity_timers[target_slot] = _inactivity_timeout_sec
		# game_started must arrive AFTER game_joined (sent by server_main after we return).
		# Defer so server_main's send_to_peer(game_joined) buffers first.
		var state_data = _state_for(target_slot)
		call_deferred("_send_to_player", target_slot, {
			"type": "game_started",
			"game_code": game_code,
			"state": state_data,
		})
		# Deliver only the most recent turn's combat reports — earlier turns were played by AI.
		# Trim stored list to that last turn; fully cleared on ack.
		if _reconnect_combat_reports.has(target_slot):
			var turns: Array = _reconnect_combat_reports[target_slot]
			if not turns.is_empty():
				var last_turn: Array = turns[-1]
				_reconnect_combat_reports[target_slot] = [last_turn]
				call_deferred("_send_to_player", target_slot, {"type": "combat_reports", "reports": last_turn})
		# Deliver chat history (FUT-27)
		var _ch_join := _chat_history_for(target_slot)
		if not _ch_join.is_empty():
			call_deferred("_send_to_player", target_slot, {"type": "chat_history", "messages": _ch_join})
		# Notify the other players
		_broadcast({"type": "player_reconnected", "player_id": target_slot})
		print("GameSession %s: player %d joined running game as '%s'" % [game_code, target_slot, unique_name])
		return {"player_id": target_slot, "token": token}

	return {"error": "game already started"}


## Handle peer disconnect: free slot in lobby, AI takeover in-game.
func on_player_disconnected(player_id: int) -> void:
	if DEBUG_SESSION:
		print("[Session %s] Player %d disconnected (state=%s)" % [game_code, player_id, SessionState.keys()[state]])
	if state == SessionState.LOBBY:
		# In the lobby: free the slot so another player can join
		_players = _players.filter(func(e): return e["player_id"] != player_id)
		_broadcast_lobby_state()
		return
	var entry = _find_player(player_id)
	# Guard: already marked disconnected (e.g. kicked by inactivity timeout)
	if entry == null or entry["disconnected"]:
		return
	entry["disconnected"] = true
	# Cancel inactivity timer — no longer relevant once the player is gone
	if _inactivity_timers.has(player_id):
		_inactivity_timers.erase(player_id)
	if state == SessionState.IN_PROGRESS:
		# FUT-28: In slow mode use the longer AI-takeover timeout instead of reconnect timeout
		var timeout := _slow_ai_takeover_sec if _slow_mode else _reconnect_timeout_sec
		if not entry.get("ai_permanent", false) and timeout > 0.0:
			_reconnect_timers[player_id] = timeout
		_broadcast({
			"type": "player_disconnected",
			"player_id": player_id,
			"reconnect_timeout": _reconnect_timeout_sec,
		})
		# If ALL humans are now disconnected, clear all reconnect timers so no
		# AI takeover fires while nobody is watching. The abandon timer handles
		# cleanup; reconnect timers are re-armed when someone reconnects.
		var any_still_connected = _players.any(func(e):
			return not e["is_ai"] and not e.get("ai_permanent", false) and not e["disconnected"])
		if not any_still_connected:
			_reconnect_timers.clear()
			print("GameSession %s: all humans disconnected, reconnect timers cleared" % game_code)
		# Do NOT auto-submit here — the turn waits for the reconnect window.
		# If the player had already submitted before disconnecting, this call
		# may allow the turn to resolve immediately (all others ready).
		_try_resolve_turn()
		_check_abandon()
	else:
		_broadcast({
			"type": "player_disconnected",
			"player_id": player_id,
			"reconnect_timeout": 0.0,
		})


## Reconnect a player by token. Returns {"player_id"}, {"error": "..."}, or {}.
func reconnect_player(peer_id: int, token: String) -> Dictionary:
	for entry in _players:
		if entry["token"] == token:
			# Reject if AI has permanently taken over this slot
			if entry.get("ai_permanent", false):
				return {}
			# Reject if the player is still actively connected (not disconnected).
			# Prevents a shared-token-file client from hijacking another player's slot.
			if not entry["disconnected"]:
				return {"error": "already connected"}
			# Reject if the session was resumed from a save whose timestamp is too old
			if _resumed_from_save and _token_expiry_sec > 0.0 and _save_timestamp > 0.0:
				var age = Time.get_unix_time_from_system() - _save_timestamp
				if age > _token_expiry_sec:
					return {"error": "token expired"}
			entry["peer_id"] = peer_id
			entry["disconnected"] = false
			# Cancel per-player reconnect timer
			var pid: int = entry["player_id"]
			if _reconnect_timers.has(pid):
				_reconnect_timers.erase(pid)
				if DEBUG_SESSION:
					print("[Session %s] Player %d reconnected, reconnect timer cancelled" % [game_code, pid])
			# (Re)start inactivity timer if the player still needs to submit this turn
			if _inactivity_timeout_sec > 0.0 and state == SessionState.IN_PROGRESS and not entry["orders_submitted"]:
				_inactivity_timers[pid] = _inactivity_timeout_sec
			# Cancel abandon timer — at least one human is back
			if _abandon_timer >= 0.0:
				_abandon_timer = -1.0
				print("GameSession %s: player reconnected, abandon timer cancelled" % game_code)
			# Re-arm reconnect timers for other disconnected players whose timers were
			# cleared when everyone went offline (so their turn slot can eventually time out).
			if _reconnect_timeout_sec > 0.0:
				for other in _players:
					if other["player_id"] != pid and other["disconnected"] \
							and not other.get("ai_permanent", false) \
							and not _reconnect_timers.has(other["player_id"]):
						_reconnect_timers[other["player_id"]] = _reconnect_timeout_sec
						print("GameSession %s: re-armed reconnect timer for player %d" % [game_code, other["player_id"]])
			if _game != null:
				var state_data = _state_for(entry["player_id"])
				# First-ever connection to a resumed session → send game_started so the
				# lobby creates a NetworkGameBackend and transitions to the game UI.
				# Subsequent reconnects (mid-game disconnect) → send game_state_update.
				if _resumed_from_save and not entry.get("ever_connected", true):
					entry["ever_connected"] = true
					_send_to_player(entry["player_id"], {
						"type": "game_started",
						"game_code": game_code,
						"state": state_data,
					})
					var _ch_first := _chat_history_for(entry["player_id"])
					if not _ch_first.is_empty():
						_send_to_player(entry["player_id"], {"type": "chat_history", "messages": _ch_first})
				else:
					_broadcast({"type": "player_reconnected", "player_id": entry["player_id"]})
					_send_to_player(entry["player_id"], {"type": "game_state_update", "state": state_data})
					# Deliver chat history on reconnect (FUT-27)
					var _ch_recon := _chat_history_for(entry["player_id"])
					if not _ch_recon.is_empty():
						_send_to_player(entry["player_id"], {"type": "chat_history", "messages": _ch_recon})
				# Deliver all combat reports accumulated while the player was disconnected.
				# Reports are kept until the client sends "reports_acked".
				var pending_pid = entry["player_id"]
				if _reconnect_combat_reports.has(pending_pid):
					var all_reports: Array = []
					for turn_reports in _reconnect_combat_reports[pending_pid]:
						all_reports.append_array(turn_reports)
					if not all_reports.is_empty():
						_send_to_player(pending_pid, {"type": "combat_reports", "reports": all_reports})
			# MP-77a: a human is (back) at the table — run the round-start gathering that was skipped
			# while the session sat unattended (server-startup restore, or everyone offline). It reads
			# the same start-of-round state, so this is the identical work, just no longer wasted.
			if _gathering_deferred and state == SessionState.IN_PROGRESS:
				print("GameSession %s: player connected, starting deferred AI gathering" % game_code)
				_start_ai_gathering()
			return {"player_id": entry["player_id"]}
	return {}


# ── Message handling ───────────────────────────────────────────────────────────

func handle_message(peer_id: int, data: Dictionary) -> void:
	var player_id = _peer_id_to_player_id(peer_id)
	if player_id < 0:
		return
	var msg_type: String = data.get("type", "")
	if msg_type == "reports_acked":
		# Client has dismissed all combat reports — clear the stored reports for this player.
		_reconnect_combat_reports.erase(player_id)
		return
	match msg_type:
		"start_game":
			_handle_start_game(player_id, data)
		"set_production", "send_fleet", \
		"build_station", "build_station_battery", "build_station_carrier", \
		"activate_shield", "patrol", "intercept", \
		"park_carrier", "reload_carrier", "carrier_dispatch", "carrier_repark":
			# All per-turn orders are validated + queued here and applied in _apply_orders.
			# (build_station / build_station_battery / activate_shield previously had apply+validate
			# handlers but were missing from this match → dropped; now wired for MP station support.
			# patrol / intercept added for MP free-space fleet orders.)
			_queue_order(player_id, data)
		"set_standing_orders":
			# Persistent per-player config (not a per-turn order) — replaces the server's list.
			_handle_set_standing_orders(player_id, data)
		"end_turn":
			_handle_end_turn(player_id)
		"retract_turn":
			_handle_retract_turn(player_id)
		"chat_send":
			_handle_chat_send(player_id, data)
		"alliance_negotiate":
			_handle_alliance_negotiate(player_id, data)
		"alliance_set_logistics":
			_handle_alliance_set_logistics(player_id, data)
		"alliance_approve":
			_handle_alliance_approve(player_id, data)
		"alliance_cancel_negotiation":
			_handle_alliance_cancel(player_id, data, "human")
		"alliance_terminate":
			_handle_alliance_terminate(player_id, data, "human")
		"bloc_motion":
			_handle_bloc_motion(player_id, data)
		"bloc_motion_vote":
			_handle_bloc_motion_vote(player_id, data)
		_:
			push_warning("GameSession %s: unknown message type '%s'" % [game_code, msg_type])


func _handle_chat_send(player_id: int, data: Dictionary) -> void:
	var text: String = data.get("text", "").strip_edges()
	if text.is_empty() or text.length() > CHAT_MAX_LENGTH:
		return
	var entry = _find_player(player_id)
	if entry == null:
		return
	# Lobby chat: global-only broadcast, not stored in _chat_history (CH-31)
	if state == SessionState.LOBBY:
		var lobby_msg := {
			"type": "chat_message",
			"sender_id": player_id,
			"sender_name": entry["player_name"],
			"recipient_id": -1,
			"text": text,
			"turn": 0,
			"ts": int(Time.get_unix_time_from_system()),
			"anonymous": false,
		}
		for other in _players:
			if not other["is_ai"] and not other["disconnected"]:
				_send_to_player(other["player_id"], lobby_msg)
		return
	var recipient_id: int = int(data.get("recipient_id", -1))
	var anonymous: bool = data.get("anonymous", false) and recipient_id == -1
	var msg := {
		"type": "chat_message",
		"sender_id": player_id,
		"sender_name": entry["player_name"],
		"recipient_id": recipient_id,
		"text": text,
		"turn": _game.current_turn if _game != null else 0,
		"ts": int(Time.get_unix_time_from_system()),
		"anonymous": anonymous,
	}
	var seq: int = _chat_msg_seq
	_chat_msg_seq += 1
	msg["seq"] = seq
	if _chat_history.size() >= CHAT_HISTORY_MAX:
		_chat_history.pop_front()
	_chat_history.append(msg)  # History retains real sender_id for moderation
	if recipient_id == ShipTypes.CHAT_RECIPIENT_BLOC:
		# Stufe 3′e — the sender's bloc. The snapshot of members travels WITH the message, so a player
		# admitted later sees no history and one that has left receives nothing new, without the server
		# having to remember who was in the room when. AL-71 discipline: nobody outside the list.
		var room: Array = _game._bloc_members(player_id) if _game != null else [player_id]
		msg["recipients"] = room
		for member in room:
			var e = _find_player(member)
			if e != null and not e["is_ai"] and not e["disconnected"]:
				_deliver_chat(member, msg, seq)
	elif recipient_id == -1:
		if anonymous:
			# Send the real message to the sender so they see their own name
			_deliver_chat(player_id, msg, seq)
			# Send anonymized version to everyone else
			var anon_msg := msg.duplicate()
			anon_msg["sender_id"] = -1
			anon_msg["sender_name"] = ""
			for other in _players:
				if not other["is_ai"] and not other["disconnected"] and other["player_id"] != player_id:
					_deliver_chat(other["player_id"], anon_msg, seq)
		else:
			for other in _players:
				if not other["is_ai"] and not other["disconnected"]:
					_deliver_chat(other["player_id"], msg, seq)
	else:
		_deliver_chat(player_id, msg, seq)
		if recipient_id != player_id:
			_deliver_chat(recipient_id, msg, seq)
	_save_mp_game()


# Send a chat message to a player and record delivery so history read-status is correct.
# Only updates last_chat_seq when the player is currently connected.
func _deliver_chat(player_id: int, msg: Dictionary, seq: int) -> void:
	var entry = _find_player(player_id)
	if entry == null:
		return
	_send_to_player(player_id, msg)
	if not entry.get("disconnected", true):
		entry["last_chat_seq"] = max(entry.get("last_chat_seq", -1), seq)


# Return a filtered, read-annotated copy of _chat_history for one player.
# Includes: global messages + messages where the player is sender or recipient.
# Sets read=true for messages the player already received while connected.
func _chat_history_for(player_id: int) -> Array:
	var delivered_seq: int = -1
	var entry = _find_player(player_id)
	if entry != null:
		delivered_seq = entry.get("last_chat_seq", -1)
	var result: Array = []
	for msg in _chat_history:
		var rid: int = msg.get("recipient_id", -1)
		var sid: int = msg.get("sender_id", -1)
		if rid == -1 or sid == player_id or rid == player_id:
			var m: Dictionary = msg.duplicate()
			m["read"] = (msg.get("seq", -1) <= delivered_seq)
			result.append(m)
	return result


# ── Alliance / Diplomacy handlers (FUT-29) ─────────────────────────────────────

func _handle_alliance_negotiate(player_id: int, data: Dictionary) -> void:
	if _game == null:
		return
	var target_id: int = int(data.get("target_id", -1))
	if target_id < 0 or target_id >= _game.players.size() or target_id == player_id:
		return
	# ⚠ ToDo #140 — this used to read `if _game.players[target_id].is_ai or ...: return`, which dropped
	# EVERY proposal a human made to an AI, silently, before any rule ran.
	#
	# The engine supports that path: an AI answers incoming offers in _compute_diplomacy_actions Phase B
	# through _evaluate_incoming_offer, which is precisely what the MP diplomacy scenario says it tests.
	# It never did. The human`s message was discarded and the alliance formed only because the AI happened
	# to propose the other way round — which the test client cannot tell apart, because a negotiation looks
	# the same from both ends. The scenario has been green for the wrong reason.
	#
	# Found only because a change to the heuristic`s partner choice made the AI pick a different partner:
	# the scenario then collapsed with NO rule having refused anything, which is what sent me looking here.
	if _game.players[target_id].is_eliminated:
		return
	# FUT-49 §8 Stufe 3a (AL-01a) — an allied player may take a further partner; that is joining a bloc.
	# The rule is asked from AllianceRules so this copy cannot drift from main.gd's and the prompt's (#45).
	# ToDo #138 — the server refused these silently, which is why a heuristic AI that proposes into a wall
	# was indistinguishable from one that never proposes. `negotiations` is passed so the answer also
	# covers Stufe 3′b's one-admission-per-bloc queue, which is checked separately below.
	var _blk: String = AllianceRules.negotiate_block_reason(player_id, target_id, _game.alliances,
		_game._active_player_ids(), _game.game_ruleset.blocs, _game.game_allied_victory,
		_alliance_negotiations.values())
	if not _blk.is_empty():
		_game._game_logger.log_alliance_event(_game.current_turn, "negotiation_blocked",
			player_id, target_id, "", "", _blk)
		return
	var terms_in: Dictionary = data.get("terms", {})
	# Stufe 3′c — the notice period belongs to the bloc (see AllianceRules.admission_notice).
	# Stufe 4 (AL-94) — and so does the term, but it stays a DURATION until formation turns it into a
	# date; `make_terms` clamps whatever a client sent.
	# FUT-49 Stufe 5 (AL-104) — die Sichtstufen ueber die Leitung. Diese Funktion BAUT die Terme neu und
	# liess sie fallen: der Schieber des Clients waere im Mehrspieler wirkungslos gewesen, und zwar
	# lautlos, weil ein Vertrag mit der Vorgabestufe voellig normal aussieht. Dritte Stelle dieser
	# Bauform in dieser Stufe (Buendnissatz, _hotseat_alliance_negotiate, hier).
	var terms: Dictionary = AllianceRules.make_terms(
		AllianceRules.admission_notice(player_id, target_id, _game.alliances,
			int(terms_in.get("notice_rounds", ShipTypes.ALLIANCE_NOTICE_MID))),
		int(terms_in.get("term_rounds", 0)),
		int(terms_in.get("pay_a_fighters", 0)), int(terms_in.get("pay_a_bombers", 0)),
		int(terms_in.get("pay_b_fighters", 0)), int(terms_in.get("pay_b_bombers", 0)),
		int(terms_in.get("telemetry_a", ShipTypes.TELEMETRY_UNSET)),
		int(terms_in.get("telemetry_b", ShipTypes.TELEMETRY_UNSET)))
	var made: Array = _open_negotiation_group(player_id, target_id, terms)
	var neg_id: String = str(made[0]) if not made.is_empty() else ""
	if neg_id.is_empty():
		for nid in _alliance_negotiations:
			var ex2 = _alliance_negotiations[nid]
			if (ex2["player_a"] == player_id and ex2["player_b"] == target_id) \
					or (ex2["player_a"] == target_id and ex2["player_b"] == player_id):
				neg_id = nid
				break
	# Everyone drawn into the admission hears about it — each of them now has a negotiation of its own.
	var involved: Array = AllianceRules.required_approvers(player_id, target_id, _game.alliances)
	# Only notify the OTHER side — sender already knows about their own change
	_send_alliance_event(involved.filter(func(m): return m != player_id), {
		"type": "alliance_event", "event": "negotiation_changed", "negotiation_id": neg_id,
	})
	_push_state_to(involved)


## FUT-49 §7.10 / Stufe 3′a — open the GROUP for this proposal: one bilateral negotiation per cross pair,
## so the resulting bloc is a clique. Mirrors main._hotseat_alliance_negotiate; the rule itself comes from
## AllianceRules, which is why the two cannot drift.
##
## Returns the ids created (empty if the pair was only updated).
func _open_negotiation_group(player_id: int, target_id: int, terms: Dictionary) -> Array:
	# An existing negotiation for this pair is an UPDATE, not a second group.
	for nid in _alliance_negotiations:
		var ex = _alliance_negotiations[nid]
		if (ex["player_a"] == player_id and ex["player_b"] == target_id) \
				or (ex["player_a"] == target_id and ex["player_b"] == player_id):
			# ToDo #144 — see main.gd: only a CHANGED offer clears the approvals.
			var prev_terms: Dictionary = (ex["terms"] as Dictionary).duplicate()
			ex["terms"] = terms if ex["player_a"] == player_id else AllianceRules.flip_terms(terms)
			ex["last_modified_by"] = player_id
			if not AllianceRules.same_terms(prev_terms, ex["terms"]):
				ex["approved_by"] = []
				_revalidate_neg_logistics(ex)
				_game._game_logger.log_alliance_event(_game.current_turn, "negotiation_updated",
					player_id, target_id, nid)
			return []
	# Stufe 3′b — one admission per bloc at a time (see AllianceRules.bloc_busy).
	if AllianceRules.bloc_busy(player_id, target_id, _game.alliances, _alliance_negotiations.values()) \
			or AllianceRules.bloc_busy(target_id, player_id, _game.alliances, _alliance_negotiations.values()):
		_game._game_logger.log_alliance_event(_game.current_turn, "negotiation_blocked",
			player_id, target_id, "", "", "bloc_busy")
		return []
	var group_id := "grp_%d" % _next_neg_seq
	var expires: int = _game.current_turn + ShipTypes.ALLIANCE_NEGOTIATION_TURNS
	var mine: Array = [player_id, target_id]
	mine.sort()
	var made: Array = []
	for pair in AllianceRules.pairs_to_negotiate(player_id, target_id, _game.alliances):
		var x: int = int(pair[0])
		var y: int = int(pair[1])
		var neg_id := "neg_%d" % _next_neg_seq
		_next_neg_seq += 1
		var addressed: bool = [x, y] == mine
		# Only the pair actually addressed starts from the proposer's terms; the others start blank, or
		# the proposer would be dictating what two OTHER players pay each other.
		var t: Dictionary = AllianceRules.blank_terms(int(terms["notice_rounds"]),
			int(terms["term_rounds"]))
		if addressed:
			t = terms.duplicate() if x == player_id else AllianceRules.flip_terms(terms)
		_alliance_negotiations[neg_id] = {
			"group_id": group_id,
			"player_a": x, "player_b": y,
			"created_turn": _game.current_turn,
			"expires_turn": expires,   # ONE expiry: the group stands or falls together
			"terms": t,
			"pay_a_sources": [], "pay_a_target": -1,
			"pay_b_sources": [], "pay_b_target": -1,
			"approved_by": [],
			"last_modified_by": player_id if addressed else -1,
		}
		made.append(neg_id)
		_game._game_logger.log_alliance_event(_game.current_turn, "negotiation_started", x, y, neg_id)
	return made


## ⚠ `_flip_terms`/`_blank_terms` lived here AND in main.gd, each spelling out the term keys by hand.
## Stufe 4 would have had to add `term_rounds` to five such literals; they are one function each in
## AllianceRules now, for the reason stated at `TERM_KEYS`.


## Every negotiation of one admission, as an array of {id, neg} pairs.
func _neg_group_ids(group_id: String) -> Array:
	if group_id.is_empty():
		return []
	var out: Array = []
	for nid in _alliance_negotiations:
		if str(_alliance_negotiations[nid].get("group_id", "")) == group_id:
			out.append(nid)
	return out


func _handle_alliance_set_logistics(player_id: int, data: Dictionary) -> void:
	var neg_id: String = str(data.get("negotiation_id", ""))
	if not _alliance_negotiations.has(neg_id):
		return
	var neg = _alliance_negotiations[neg_id]
	if neg["player_a"] != player_id and neg["player_b"] != player_id:
		return
	var sources: Array = data.get("sources", [])
	var target: int = int(data.get("target", -1))
	if neg["player_a"] == player_id:
		neg["pay_a_sources"] = sources
		neg["pay_a_target"] = target
	else:
		neg["pay_b_sources"] = sources
		neg["pay_b_target"] = target
	# Changing logistics resets own approval
	neg["approved_by"] = neg["approved_by"].filter(func(pid): return pid != player_id)
	_push_state_to([neg["player_a"], neg["player_b"]])


func _handle_alliance_approve(player_id: int, data: Dictionary) -> void:
	var neg_id: String = str(data.get("negotiation_id", ""))
	if not _alliance_negotiations.has(neg_id):
		return
	var neg = _alliance_negotiations[neg_id]
	# FUT-49 §7.10 / Stufe 3′a — approval is bilateral again: only the two in THIS negotiation, each with
	# its own terms and logistics. What the bloc adds is that nothing forms until EVERY pair of the
	# admission is settled.
	var pa_id: int = neg["player_a"]
	var pb_id: int = neg["player_b"]
	if player_id != pa_id and player_id != pb_id:
		return
	if not _logistics_complete(neg, player_id):
		return
	if player_id not in neg["approved_by"]:
		neg["approved_by"].append(player_id)
	var other: int = pb_id if pa_id == player_id else pa_id
	_game._game_logger.log_alliance_event(_game.current_turn, "approved",
		player_id, other, neg_id)
	var grp_id: String = str(neg.get("group_id", ""))
	var group_ids: Array = _neg_group_ids(grp_id)
	# Everyone in the admission hears about it — a member still haggling has to see the group move.
	var involved: Array = []
	for gid in group_ids:
		for who in [_alliance_negotiations[gid]["player_a"], _alliance_negotiations[gid]["player_b"]]:
			if not who in involved:
				involved.append(who)
	_send_alliance_event(involved.filter(func(m): return m != player_id), {
		"type": "alliance_event", "event": "negotiation_approved", "negotiation_id": neg_id,
	})
	var group: Array = group_ids.map(func(gid): return _alliance_negotiations[gid])
	if AllianceRules.group_settled(group):
		_try_form_group(grp_id)
	else:
		_push_state_to(involved)


## ToDo #172 — `reason` ohne Vorgabewert, siehe main._hotseat_alliance_cancel.
func _handle_alliance_cancel(player_id: int, data: Dictionary, reason: String) -> void:
	var neg_id: String = str(data.get("negotiation_id", ""))
	if not _alliance_negotiations.has(neg_id):
		return
	var neg = _alliance_negotiations[neg_id]
	# Stufe 3′a: cancelling IS the refusal, and it kills the WHOLE GROUP — a half-admission that can never
	# complete would otherwise sit there until it expires.
	if player_id != neg["player_a"] and player_id != neg["player_b"]:
		return
	var other: int = neg["player_b"] if neg["player_a"] == player_id else neg["player_a"]
	_game._game_logger.log_alliance_event(_game.current_turn, "cancelled",
		player_id, other, neg_id, "", reason)
	# ToDo #139 / AL-91 — mirrored from main._record_refusal_cooldown; see there for why only the asker
	# is cooled down and only when the canceller is not the one who made the offer.
	if int(neg.get("last_modified_by", -1)) == other and other >= 0 and other < _game.players.size():
		var _rcd: Dictionary = _game.players[other].ai_state.get("alliance_cooldowns", {})
		_rcd[player_id] = _game.current_turn + ShipTypes.ALLIANCE_REJECT_COOLDOWN_TURNS
		_game.players[other].ai_state["alliance_cooldowns"] = _rcd
		var _rrf: Dictionary = _game.players[other].ai_state.get("refused_by", {})
		_rrf[player_id] = _game.current_turn
		_game.players[other].ai_state["refused_by"] = _rrf
	var c_group: Array = _neg_group_ids(str(neg.get("group_id", "")))
	var c_involved: Array = []
	for gid in c_group:
		for who in [_alliance_negotiations[gid]["player_a"], _alliance_negotiations[gid]["player_b"]]:
			if not who in c_involved:
				c_involved.append(who)
	if c_involved.is_empty():
		c_involved = [neg["player_a"], neg["player_b"]]
	for gid in c_group:
		if gid != neg_id and _alliance_negotiations.has(gid):
			var _ng = _alliance_negotiations[gid]
			_game._game_logger.log_alliance_event(_game.current_turn, "negotiation_dropped",
				int(_ng["player_a"]), int(_ng["player_b"]), str(gid), "", "sibling_cancelled")
		_alliance_negotiations.erase(gid)
	_alliance_negotiations.erase(neg_id)
	_send_alliance_event(c_involved.filter(func(m): return m != player_id), {
		"type": "alliance_event", "event": "negotiation_cancelled", "negotiation_id": neg_id,
	})
	_push_state_to(c_involved)


## FUT-49 Stufe 3′f/3′g — the bloc's collective acts over the wire. The rule and the effect live on the
## game object (`main.gd`), so this is routing plus the personalised push; a second implementation of
## "who votes and what carrying it does" is exactly the drift that made #45 possible.
func _handle_bloc_motion(player_id: int, data: Dictionary) -> void:
	if _game == null:
		return
	var prev: int = _game.current_player
	_game.current_player = player_id
	_game._hotseat_bloc_motion(str(data.get("kind", "")), int(data.get("target", -1)),
		int(data.get("value", 0)))
	_game.current_player = prev
	_push_state_to(_game._bloc_members(player_id))


func _handle_bloc_motion_vote(player_id: int, data: Dictionary) -> void:
	if _game == null:
		return
	var prev: int = _game.current_player
	_game.current_player = player_id
	if bool(data.get("agree", false)):
		_game._hotseat_bloc_motion_approve(str(data.get("motion_id", "")))
	else:
		_game._hotseat_bloc_motion_reject(str(data.get("motion_id", "")))
	_game.current_player = prev
	_push_state_to(_game._bloc_members(player_id))


## ToDo #159 — `reason` without a default, for the same reason as main._hotseat_alliance_terminate: the
## two call sites are a human over the wire and the heuristic's own token, and only a mandatory parameter
## makes the compiler name the one that forgets.
func _handle_alliance_terminate(player_id: int, data: Dictionary, reason: String) -> void:
	var alliance_id: String = str(data.get("alliance_id", ""))
	# FUT-49 §7.10 / Stufe 3′d — leaving concerns the WHOLE BLOC (AL-22a); mirrors
	# main._hotseat_alliance_terminate, see there for why the clique depends on it.
	var is_party := false
	for al in _game.alliances:
		if al["id"] == alliance_id and (al["player_a"] == player_id or al["player_b"] == player_id):
			is_party = true
			break
	if not is_party:
		push_warning("GameSession: alliance_terminate — alliance '%s' not found for p%d" % [
			alliance_id, player_id])
		return
	var touched: Array = [player_id]
	for al in _game.alliances:
		if str(al.get("status", "")) != "active":
			continue
		if al["player_a"] != player_id and al["player_b"] != player_id:
			continue
		al["status"] = "terminating"
		al["terminated_by"] = player_id
		al["termination_turn"] = _game.current_turn
		var other: int = al["player_b"] if al["player_a"] == player_id else al["player_a"]
		if not other in touched:
			touched.append(other)
		_game._game_logger.log_alliance_event(_game.current_turn, "terminate_initiated",
			player_id, other, "", str(al["id"]), reason)
		# ⚠ ToDo #166 — and on this path there was NO cooldown at all. #105 closed the hole in the SP
		# apply path and this branch was never touched, so an LLM player in a multiplayer game could
		# leave a pact and re-sign it the moment it dissolved — the very cycle #105 was about, still open
		# in the other half of the codebase. Same shape as #45/#114: a rule living in one path only.
		if player_id >= 0 and player_id < _game.players.size() \
				and AiController._ablated("cooldown_from_notice"):   # ToDo #167, see main.gd
			var _cdm: Dictionary = _game.players[player_id].ai_state.get("alliance_cooldowns", {})
			_cdm[other] = _game.current_turn + ShipTypes.ALLIANCE_COOLDOWN_TURNS
			_game.players[player_id].ai_state["alliance_cooldowns"] = _cdm
		_game._record_relation(player_id, other, "betray")  # FUT-47: MP betray path (human + AI)
		_send_alliance_event([other], {
			"type": "alliance_event", "event": "termination_notice", "alliance_id": str(al["id"]),
		})
	_push_state_to(touched)


## AL-60: AI-initiated alliance negotiation — like _handle_alliance_negotiate but
## skips the "target must not be AI" guard so AI-to-human and AI-to-AI both work.
## FUT-49 Stufe 4 (AL-95): the two contract numbers come from the AI's action, as in SP.
func _ai_alliance_negotiate(player_id: int, target_id: int,
		notice: int = ShipTypes.ALLIANCE_NOTICE_MID, term: int = ShipTypes.ALLIANCE_TERM_DEFAULT,
		my_f: int = 0, my_b: int = 0, pt_f: int = 0, pt_b: int = 0,
		tel_grant: int = ShipTypes.TELEMETRY_UNSET,
		tel_demand: int = ShipTypes.TELEMETRY_UNSET) -> void:
	if _game == null:
		return
	if target_id < 0 or target_id >= _game.players.size() or target_id == player_id:
		return
	if _game.players[target_id].is_eliminated:
		return
	# FUT-49 §8 Stufe 3a — same rule as the human path, from the same place (see _handle_alliance_negotiate).
	if not AllianceRules.may_negotiate(player_id, target_id, _game.alliances, _game._active_player_ids(), _game.game_ruleset.blocs, _game.game_allied_victory):
		return
	# FUT-37 Phase 1.5: player_id is player_a (initiator) → pay_a = what I give, pay_b = what I demand.
	# FUT-49 Stufe 5 — `player_id` ist A, also ist `telemetry_a` das, was ICH gewaehre, und
	# `telemetry_b` das, was ich verlange. Dieselbe Richtungsregel wie bei den Zahlungen eine Zeile
	# darueber; sie zu vertauschen faellt nicht auf, weil ein Pakt mit falscher Richtung normal aussieht.
	var terms: Dictionary = AllianceRules.make_terms(
		AllianceRules.admission_notice(player_id, target_id, _game.alliances, notice),
		term, my_f, my_b, pt_f, pt_b, tel_grant, tel_demand)
	# Stufe 3′a — the same group as the human path. The proposer approves ITS OWN pair right away
	# (FUT-37 Phase 1.5 behaviour); the other pairs are for those players to settle.
	var made: Array = _open_negotiation_group(player_id, target_id, terms)
	var _ai_neg_is_new: bool = not made.is_empty()
	var neg_id: String = ""
	for nid in (made if _ai_neg_is_new else _alliance_negotiations.keys()):
		var n = _alliance_negotiations[nid]
		if (n["player_a"] == player_id and n["player_b"] == target_id) \
				or (n["player_a"] == target_id and n["player_b"] == player_id):
			neg_id = nid
			if not player_id in n["approved_by"]:
				n["approved_by"].append(player_id)
			break
	if neg_id.is_empty():
		return
	# FUT-37 Phase 1.5: auto-fill our delivery logistics so a ship deal can form (proposer already approved).
	_auto_alliance_logistics(neg_id, player_id)
	_game._game_logger.log_alliance_event(_game.current_turn,
		"negotiation_started" if _ai_neg_is_new else "negotiation_updated",
		player_id, target_id, neg_id)
	# Notify human partner so they see the offer
	if not _game.players[target_id].is_ai:
		_send_alliance_event([target_id], {
			"type": "alliance_event", "event": "negotiation_started", "negotiation_id": neg_id,
		})
		_push_state_to([target_id])
	else:
		# AI-to-AI: check if both sides have now approved (target AI auto-approves later)
		_push_state_to([])


## FUT-37 Phase 1.5: auto-fill player_id's side of a ship deal (server mirror of main._auto_alliance_logistics).
## The AI/LLM decides the terms; the engine picks delivery: richest owned system as source (outgoing payment
## clamped to its garrison so it never fails at _deduct_payment), any owned system as the receive target.
func _auto_alliance_logistics(neg_id: String, player_id: int) -> void:
	if not _alliance_negotiations.has(neg_id):
		return
	var neg = _alliance_negotiations[neg_id]
	var is_a: bool = neg["player_a"] == player_id
	var out_fk: String = "pay_a_fighters" if is_a else "pay_b_fighters"
	var out_bk: String = "pay_a_bombers"  if is_a else "pay_b_bombers"
	var in_fk: String  = "pay_b_fighters" if is_a else "pay_a_fighters"
	var in_bk: String  = "pay_b_bombers"  if is_a else "pay_a_bombers"
	var src_key: String = "pay_a_sources" if is_a else "pay_b_sources"
	var tgt_key: String = "pay_a_target"  if is_a else "pay_b_target"
	var out_f: int = int(neg["terms"].get(out_fk, 0))
	var out_b: int = int(neg["terms"].get(out_bk, 0))
	if out_f > 0 or out_b > 0:
		var best = null
		for sys in _game.systems:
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
	var in_f: int = int(neg["terms"].get(in_fk, 0))
	var in_b: int = int(neg["terms"].get(in_bk, 0))
	if in_f > 0 or in_b > 0:
		for sys in _game.systems:
			if sys.owner_id == player_id:
				neg[tgt_key] = sys.system_id
				break


## FUT-49 §7.10 / Stufe 3′a — form EVERY pact of the admission, or none.
##
## ⚠ Atomicity constrains the order: all payments are validated FIRST, then deducted. Pact by pact would
## leave earlier transfers already gone when a later payer turns out short — a half-admission, which is
## exactly what "all pacts form at once" must not mean. Mirrors main._hotseat_try_form_group.
func _try_form_group(group_id: String) -> void:
	var ids: Array = _neg_group_ids(group_id)
	if ids.is_empty():
		return
	var involved: Array = []
	for nid in ids:
		var n = _alliance_negotiations[nid]
		for who in [n["player_a"], n["player_b"]]:
			if not who in involved:
				involved.append(who)
		if not _can_pay(n["player_a"], n["pay_a_sources"]) \
				or not _can_pay(n["player_b"], n["pay_b_sources"]):
			_game._game_logger.log_alliance_event(_game.current_turn, "formation_failed",
				n["player_a"], n["player_b"], nid)
			for drop in ids:
				# ToDo #154 — one `formation_failed` was logged for the group; every OTHER pair of it
				# vanished unreported, so the ledger could not close on a failed admission either.
				if drop != nid and _alliance_negotiations.has(drop):
					var _nd = _alliance_negotiations[drop]
					_game._game_logger.log_alliance_event(_game.current_turn, "negotiation_dropped",
						int(_nd["player_a"]), int(_nd["player_b"]), str(drop), "", "sibling_failed")
				_alliance_negotiations.erase(drop)
			_send_alliance_event(involved, {
				"type": "alliance_event", "event": "negotiation_failed", "negotiation_id": nid,
			})
			return

	var formed_ids: Array = []
	for nid in ids:
		var neg = _alliance_negotiations[nid]
		var pa: int = neg["player_a"]
		var pb: int = neg["player_b"]
		var terms = neg["terms"]
		if terms["pay_a_fighters"] > 0 or terms["pay_a_bombers"] > 0:
			_deduct_payment(pa, neg["pay_a_sources"], terms["pay_a_fighters"], terms["pay_a_bombers"])
			_send_alliance_payment_fleet(pa, pb, neg["pay_a_sources"], neg["pay_b_target"],
				terms["pay_a_fighters"], terms["pay_a_bombers"])
		if terms["pay_b_fighters"] > 0 or terms["pay_b_bombers"] > 0:
			_deduct_payment(pb, neg["pay_b_sources"], terms["pay_b_fighters"], terms["pay_b_bombers"])
			_send_alliance_payment_fleet(pb, pa, neg["pay_b_sources"], neg["pay_a_target"],
				terms["pay_b_fighters"], terms["pay_b_bombers"])
		var alliance_id := "al_%d" % _next_alliance_seq
		_next_alliance_seq += 1
		_game.alliances.append({
			"id": alliance_id,
			"player_a": pa, "player_b": pb,
			"formed_turn": _game.current_turn,
			"notice_rounds": terms["notice_rounds"],
			# FUT-49 Stufe 5 (AL-101) — die Telemetriestufen MUESSEN mit an den Pakt. Der Satz flacht
			# die Terme heraus; was hier fehlt, existiert fuer die Sicht nicht, und `_get_vision_ally_ids`
			# faellt still auf die Vorgabe zurueck. Genau daran war der erste Anlauf wirkungslos, und der
			# Test merkte es nicht, weil er den Bundessatz von Hand baute statt ihn erzeugen zu lassen.
			# ⚠ ZWEI Schreiber: hier und in der jeweils anderen Datei. Nur einen zu aendern tarnt die
			# Aenderung als wirkungslos (dieselbe Bauform wie #167).
			"terms": (terms as Dictionary).duplicate(true),
			# Stufe 4 (AL-94) — the duration becomes a date here, exactly as in main.gd.
			"expires_turn": AllianceRules.admission_expiry(pa, pb, _game.alliances,
				_game.current_turn, int(terms.get("term_rounds", 0))),
			"status": "active",
			"terminated_by": -1,
			"termination_turn": -1,
		})
		formed_ids.append(alliance_id)
		_game._game_logger.log_alliance_event(_game.current_turn, "formed", pa, pb, "", alliance_id, "",
			{"telemetry_a": int(terms.get("telemetry_a", -1)),
			"telemetry_b": int(terms.get("telemetry_b", -1)),
			# ToDo #187 — auch die VERTRAGSZAHLEN ins Log. Ohne sie liess sich nicht unterscheiden, ob
			# ein Arm mehr Pakte KUENDIGT oder nur weniger regulaer ABLAUFEN laesst; genau daran ist die
			# Ursachensuche zu 5d haengengeblieben.
			"term_rounds": int(terms.get("term_rounds", -1)),
			"notice_rounds": int(terms.get("notice_rounds", -1))})
		# FUT-49 Stufe 5 (AL-105) — der Schnappschuss, zweiter Schreiber. Siehe main.gd.
		_game._apply_telemetry_snapshot(pa, pb, terms)
		# Phase 4 — reveal all stations to both new allies
		for station in _game.stations:
			if station["owner_id"] == pa and pb not in station["discovered_by"]:
				station["discovered_by"].append(pb)
			elif station["owner_id"] == pb and pa not in station["discovered_by"]:
				station["discovered_by"].append(pa)
		_alliance_negotiations.erase(nid)

	# Stufe 3′a: talks the enlarged bloc made pointless are dropped; the rest are re-opened for approval,
	# because their bloc — and so what they would be agreeing to — has changed.
	var new_bloc: Array = AllianceRules.bloc_members(int(involved[0]), _game.alliances)
	var to_cancel: Array = []
	for nid2 in _alliance_negotiations:
		var n2 = _alliance_negotiations[nid2]
		if not AllianceRules.may_negotiate(n2["player_a"], n2["player_b"], _game.alliances,
				_game._active_player_ids(), _game.game_ruleset.blocs, _game.game_allied_victory):
			to_cancel.append(nid2)
		elif n2["player_a"] in new_bloc or n2["player_b"] in new_bloc:
			n2["approved_by"] = []
	for nid3 in to_cancel:
		# ToDo #154 — the SP branch has logged this since Stufe 3′a; the MP branch dropped it in silence.
		var _n3 = _alliance_negotiations[nid3]
		_game._game_logger.log_alliance_event(_game.current_turn, "negotiation_obsolete",
			int(_n3["player_a"]), int(_n3["player_b"]), str(nid3))
		_alliance_negotiations.erase(nid3)

	_send_alliance_event(new_bloc, {
		"type": "alliance_event", "event": "formed",
		"alliance_id": str(formed_ids[0]) if not formed_ids.is_empty() else "",
	})
	_push_state_to(new_bloc)


## Validation half of _deduct_payment, split out so a whole group can be checked before ANY ship moves.
func _can_pay(payer_id: int, sources: Array) -> bool:
	if sources.is_empty():
		return true
	for src in sources:
		var sid: int = int(src.get("system_id", -1))
		var found := false
		for sys in _game.systems:
			if sys.system_id != sid:
				continue
			found = true
			if sys.owner_id != payer_id:
				return false
			if sys.fighter_count < int(src.get("fighters", 0)):
				return false
			if sys.bomber_count < int(src.get("bombers", 0)):
				return false
		if not found:
			return false
	return true


## Validate that source systems have enough ships, then deduct them.
## Returns false if validation fails (no deduction in that case).
func _deduct_payment(payer_id: int, sources: Array, fighters: int, bombers: int) -> bool:
	var total_f := 0
	var total_b := 0
	var sys_list: Array = []
	for src in sources:
		var sys = _find_system(int(src.get("system_id", -1)))
		if sys == null or sys.owner_id != payer_id:
			return false
		total_f += int(src.get("fighters", 0))
		total_b += int(src.get("bombers", 0))
		if sys.fighter_count < int(src.get("fighters", 0)):
			return false
		if sys.bomber_count < int(src.get("bombers", 0)):
			return false
		sys_list.append({"sys": sys, "f": int(src.get("fighters", 0)), "b": int(src.get("bombers", 0))})
	if total_f < fighters or total_b < bombers:
		return false
	for item in sys_list:
		item["sys"].remove_fighters(item["f"])
		item["sys"].remove_bombers(item["b"])
	return true


## Send one payment fleet per source system (owner = recipient, F-06).
func _send_alliance_payment_fleet(payer_id: int, recipient_id: int, sources: Array,
		target_id: int, _total_f: int, _total_b: int) -> void:
	var target_pos: Vector2 = _game._get_entity_world_pos(target_id)
	if target_pos == Vector2.ZERO:
		return
	for src in sources:
		var f: int = int(src.get("fighters", 0))
		var b: int = int(src.get("bombers", 0))
		if f == 0 and b == 0:
			continue
		var sys = _find_system(int(src.get("system_id", -1)))
		if sys == null:
			continue
		var dist: float = sys.position.distance_to(target_pos)
		var fleet := Fleet.new(recipient_id, f, sys.system_id, target_id,
			_game.current_turn, dist, b)
		_game.fleets_in_transit.append(fleet)


func _process_alliance_expirations() -> void:
	var expired: Array = []
	for neg_id in _alliance_negotiations:
		var neg = _alliance_negotiations[neg_id]
		if _game.current_turn >= neg["expires_turn"]:
			expired.append(neg_id)
	for neg_id in expired:
		var neg = _alliance_negotiations[neg_id]
		# ⚠ ToDo #154 — the clients heard about this, the LOG never did. The record and the wire have to
		# agree, or a measurement over games.jsonl silently misses the most common outcome there is.
		_game._game_logger.log_alliance_event(_game.current_turn, "negotiation_expired",
			int(neg["player_a"]), int(neg["player_b"]), str(neg_id), "", "unanswered")
		_send_alliance_event([neg["player_a"], neg["player_b"]], {
			"type": "alliance_event", "event": "negotiation_expired", "negotiation_id": neg_id,
		})
		_alliance_negotiations.erase(neg_id)


func _process_alliance_terminations() -> void:
	# FUT-49 Stufe 4 (AL-94) — mirrors main._hotseat_process_alliance_terminations: a pact that has
	# reached its own date dies first, with no notice, no `terminated_by` and no cooldown. See there for
	# why each of those three absences is the point of the stage.
	for al in _game.alliances:
		if not AllianceRules.pact_expired(al, _game.current_turn):
			continue
		al["status"] = "dissolved"
		_game._game_logger.log_alliance_event(_game.current_turn, "expired",
			al["player_a"], al["player_b"], "", al["id"])
		_send_alliance_event([al["player_a"], al["player_b"]], {
			"type": "alliance_event", "event": "expired", "alliance_id": al["id"],
		})
	for al in _game.alliances:
		if al["status"] != "terminating":
			continue
		var dissolve_turn: int = al["termination_turn"] + al["notice_rounds"]
		if _game.current_turn >= dissolve_turn:
			al["status"] = "dissolved"
			_game._game_logger.log_alliance_event(_game.current_turn, "dissolved",
				al["player_a"], al["player_b"], "", al["id"])
			# ToDo #167 — mirrored from main.gd deliberately. The measurement runs through the simulator
			# and would never touch this branch, and a rule that exists in one path only is the defect
			# this session has now found three times (#45/#105/#114 — and AL-89's own hole B).
			if not AiController._ablated("cooldown_from_notice"):
				var _by: int = int(al.get("terminated_by", -1))
				var _oth: int = int(al["player_b"]) if _by == int(al["player_a"]) else int(al["player_a"])
				if _by >= 0 and _by < _game.players.size():
					var _cd2: Dictionary = _game.players[_by].ai_state.get("alliance_cooldowns", {})
					_cd2[_oth] = _game.current_turn + ShipTypes.ALLIANCE_COOLDOWN_TURNS
					_game.players[_by].ai_state["alliance_cooldowns"] = _cd2
			_send_alliance_event([al["player_a"], al["player_b"]], {
				"type": "alliance_event", "event": "dissolved", "alliance_id": al["id"],
			})


## Returns negotiations involving the given player, personalised (partner_id field).
func _negotiations_for(pid: int) -> Array:
	var result: Array = []
	for neg_id in _alliance_negotiations:
		var neg = _alliance_negotiations[neg_id]
		var pa_id: int = neg["player_a"]
		var pb_id: int = neg["player_b"]
		# Stufe 3′a: back to the two parties. Every member of a growing bloc has a negotiation of its own,
		# so it is a party in its own right rather than a bystander asked to consent.
		if pa_id != pid and pb_id != pid:
			continue
		var partner_id: int = pb_id if pa_id == pid else pa_id
		# ⚠ Group counters come from the SERVER: the personalised alliance shape drops player_a/player_b
		# (AL-30, #56), so a client cannot see the other pairs of the admission at all.
		var g_ids: Array = _neg_group_ids(str(neg.get("group_id", "")))
		var g_settled := 0
		for gid in g_ids:
			var gn = _alliance_negotiations[gid]
			if int(gn["player_a"]) in gn["approved_by"] and int(gn["player_b"]) in gn["approved_by"]:
				g_settled += 1
		result.append({
			"negotiation_id": neg_id,
			"partner_id": partner_id,
			"terms": neg["terms"],
			"expires_turn": neg["expires_turn"],
			"my_approved": pid in neg["approved_by"],
			"partner_approved": partner_id in neg["approved_by"],
			"my_logistics_ok": _logistics_complete(neg, pid),
			"i_am_player_a": pa_id == pid,
			"group_total": maxi(1, g_ids.size()),
			"group_settled": g_settled,
			"notice_locked": AllianceRules.bloc_notice(pid, _game.alliances) > 0
				or AllianceRules.bloc_notice(partner_id, _game.alliances) > 0,
			# Stufe 4 (AL-94): the date belongs to the bloc just as the notice does.
			"term_locked": AllianceRules.bloc_expiry(pid, _game.alliances) >= 0
				or AllianceRules.bloc_expiry(partner_id, _game.alliances) >= 0,
			"last_modified_by": neg.get("last_modified_by", -1),
		})
	return result


## Returns active/terminating alliances involving the given player, personalised.
func _alliances_for(pid: int) -> Array:
	var result: Array = []
	for al in _game.alliances:
		if al["player_a"] != pid and al["player_b"] != pid:
			continue
		if al["status"] == "dissolved":
			continue
		var partner_id: int = al["player_b"] if al["player_a"] == pid else al["player_a"]
		result.append({
			"alliance_id": al["id"],
			"partner_id": partner_id,
			"notice_rounds": al["notice_rounds"],
			"expires_turn": int(al.get("expires_turn", -1)),   # Stufe 4 (AL-94); -1 = unlimited
			"status": al["status"],
			"termination_turn": al["termination_turn"],
			"formed_turn": al["formed_turn"],
			# AL-23b (#60): personalised — "did I give the notice?". The raw terminated_by would be
			# meaningless here since this shape drops player_a/player_b (#56).
			"i_terminated": int(al.get("terminated_by", -1)) == pid,
		})
	return result


## Clears logistics source for each side whose committed ships no longer cover the terms.
func _revalidate_neg_logistics(neg: Dictionary) -> void:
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
		var sys = _find_system(src_id)
		if sys == null or sys.owner_id != pid \
				or sys.fighter_count < need_f or sys.bomber_count < need_b:
			neg[src_key] = []


## Returns true if the given player's logistics are complete for this negotiation.
## Logistics are "complete" if their required payment is 0 OR if sources + target are set.
func _logistics_complete(neg: Dictionary, pid: int) -> bool:
	var is_a: bool = neg["player_a"] == pid
	# Outgoing: ships I send to partner — need source
	var out_f: int = neg["terms"]["pay_a_fighters"] if is_a else neg["terms"]["pay_b_fighters"]
	var out_b: int = neg["terms"]["pay_a_bombers"]  if is_a else neg["terms"]["pay_b_bombers"]
	# Incoming: ships partner sends me — need my receive target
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


## Send an alliance_event to a list of player_ids, personalised with partner_id.
func _send_alliance_event(player_ids: Array, base: Dictionary) -> void:
	for pid in player_ids:
		var msg := base.duplicate(true)
		# Determine partner_id from context
		if base.has("negotiation_id") and _alliance_negotiations.has(base["negotiation_id"]):
			var neg = _alliance_negotiations[base["negotiation_id"]]
			msg["partner_id"] = neg["player_b"] if neg["player_a"] == pid else neg["player_a"]
		elif base.has("alliance_id"):
			for al in _game.alliances:
				if al["id"] == base["alliance_id"]:
					msg["partner_id"] = al["player_b"] if al["player_a"] == pid else al["player_a"]
					break
		_send_to_player(pid, msg)


func _push_state_to(player_ids: Array) -> void:
	for pid in player_ids:
		_send_to_player(pid, {"type": "game_state_update", "state": _state_for(pid)})


func _handle_start_game(player_id: int, data: Dictionary) -> void:
	if player_id != 0:
		return  # Only host can start
	if state != SessionState.LOBBY:
		return

	# Build player configs from slot configuration
	var player_configs: Array = []
	for i in range(_max_players):
		if i < _slot_configs.size() and _slot_configs[i]["type"] == "ai":
			# LM-81: pass the slot's LLM persona through; "" lets main._start_game round-robin one.
			player_configs.append({"is_ai": true, "tactic": _slot_configs[i].get("tactic", Player.AiTactic.BALANCED),
				"name": "", "persona": str(_slot_configs[i].get("persona", ""))})
		else:
			var entry = _find_player(i)
			if entry != null:
				player_configs.append({"is_ai": false, "tactic": Player.AiTactic.NONE, "name": entry["player_name"]})
			else:
				# Unoccupied human slot → balanced AI
				player_configs.append({"is_ai": true, "tactic": Player.AiTactic.BALANCED, "name": ""})

	# Instantiate main.tscn headlessly
	var scene = load("res://scenes/main.tscn")
	_game = scene.instantiate()
	_game.player_count = player_configs.size()
	var _sz_bases = {"small": 8, "medium": 15, "large": 22}
	var _sz_per = {"small": 3, "medium": 5, "large": 7}
	_game.system_count = _sz_bases.get(_galaxy_size, 15) + player_configs.size() * _sz_per.get(_galaxy_size, 5)
	var _bal_map = {"aggressive": 1.0, "standard": Combat.DEFENDER_BONUS, "defensive": 2.0}
	_game.game_defender_bonus           = _bal_map.get(_combat_balance, Combat.DEFENDER_BONUS)
	_game.game_fow_enabled              = _fow_enabled
	_game.game_victory_condition        = _victory_condition
	_game.game_rebels_enabled           = _rebels_enabled
	_game.game_marauders_enabled          = _marauders_enabled
	_game.game_contested_enabled = _contested_enabled
	_game.game_allied_victory = _allied_victory  # FUT-44
	# FUT-45 MP: optional modules → _finalize_ruleset (in _start_game) builds game_ruleset from these.
	_game.game_diplomacy_enabled = _diplomacy_enabled
	_game.game_stations_enabled = _stations_enabled
	_game.game_shields_enabled = _shields_enabled
	_game.game_raid_enabled = _raid_enabled
	_game.game_patrols_enabled = _patrols_enabled
	_game.game_intercept_enabled = _intercept_enabled
	_game.game_carriers_enabled = _carriers_enabled
	_game.server_mode = true
	add_child(_game)
	# Connect game_over signal to handle victory
	_game.game_over.connect(_on_game_over)
	# FUT: seed the map/game server-side (host-supplied or random) — server_mode skips the SP seed path.
	_game._game_seed = _seed if _seed != 0 else randi()
	seed(_game._game_seed)
	_game._start_game(player_configs)

	# FUT-32: initialise MP game logger (server-side; disabled in _start_game because server_mode=true)
	if _mp_log_level >= 0:
		_game._game_logger.enabled = true
		_game._game_logger.log_level = _mp_log_level
		var _mp_player_infos: Array = []
		for _pp in _game.players:
			_mp_player_infos.append({
				"id": _pp.id, "name": _pp.player_name, "is_ai": _pp.is_ai,
				"tactic": Player.TACTIC_NAMES.get(_pp.ai_tactic, ""),
			})
		_game._game_logger.start_game(
			_game._game_seed, "mp", _mp_player_infos,
			_game.game_galaxy_size, _game.system_count
		)

	state = SessionState.IN_PROGRESS
	_lobby_timer = -1.0  # Game started — lobby timeout no longer relevant

	# Send per-player game_started with embedded initial state (single message, no race condition)
	for entry in _players:
		if not entry["is_ai"] and not entry["disconnected"]:
			var state_data = _state_for(entry["player_id"])
			_send_to_player(entry["player_id"], {
				"type": "game_started",
				"game_code": game_code,
				"state": state_data,
			})

	# Start inactivity timers for the first turn
	_start_inactivity_timers()

	# FUT-28: set first-turn deadline and broadcast status so clients know the mode
	if _slow_mode:
		_turn_deadline_unix = _calculate_next_deadline()
	_broadcast_turn_status()

	# #46: turn 1 is the first round-start — kick off AI/LLM gathering right away instead of waiting
	# for the human(s) to submit.
	_start_ai_gathering()

	if DEBUG_SESSION:
		print("[Session %s] started with %d players, state sent per-player" % [game_code, player_configs.size()])
	print("GameSession %s: started with %d players" % [game_code, player_configs.size()])


## FUT-22: replace a player's standing orders (Daueraufträge) with the client's full list. Persistent
## config, executed server-side each turn in `_execute_standing_orders` (which itself skips/prunes orders
## whose source the player no longer owns). Only editable while still planning (not yet submitted).
func _handle_set_standing_orders(player_id: int, data: Dictionary) -> void:
	if state != SessionState.IN_PROGRESS:
		return
	var entry = _find_player(player_id)
	if entry == null or entry["orders_submitted"]:
		return
	var raw = data.get("orders", [])
	if typeof(raw) != TYPE_ARRAY:
		return
	var clean: Array = []
	for o in raw:
		if typeof(o) != TYPE_DICTIONARY:
			continue
		clean.append({
			"source_id": int(o.get("source_id", -1)),
			"target_id": int(o.get("target_id", -1)),
			"fighter_garrison": maxi(0, int(o.get("fighter_garrison", 0))),
			"bomber_garrison": maxi(0, int(o.get("bomber_garrison", 0))),
			"split_send": bool(o.get("split_send", true)),
		})
		if clean.size() >= 100:
			break  # sanity cap
	if _game != null:
		_game.standing_orders[player_id] = clean


func _queue_order(player_id: int, order: Dictionary) -> void:
	if state != SessionState.IN_PROGRESS:
		return
	var entry = _find_player(player_id)
	if entry == null:
		return
	# #57: an order arriving after this player submitted used to be dropped WITHOUT a word back.
	# The client has already mutated its own board optimistically by then, so silence left it
	# showing a fleet nobody else could see until the next snapshot quietly undid it. Say no.
	if entry["orders_submitted"]:
		_send_to_player(player_id, {"type": "order_rejected",
			"reason": "turn already submitted", "order": order})
		return

	var err = _validate_order(player_id, order)
	if err != "":
		_send_to_player(player_id, {"type": "order_rejected", "reason": err, "order": order})
		return

	if not _pending_orders.has(player_id):
		_pending_orders[player_id] = {"orders": []}
	_pending_orders[player_id]["orders"].append(order)
	_send_to_player(player_id, {"type": "order_accepted", "order": order})


func _handle_end_turn(player_id: int) -> void:
	if state != SessionState.IN_PROGRESS:
		return
	var entry = _find_player(player_id)
	if entry == null or entry["orders_submitted"]:
		return
	entry["orders_submitted"] = true
	if not _pending_orders.has(player_id):
		_pending_orders[player_id] = {"orders": []}
	# Player submitted on time — cancel their inactivity timer
	if _inactivity_timers.has(player_id):
		_inactivity_timers.erase(player_id)

	if DEBUG_SESSION:
		print("[Session %s] _handle_end_turn player=%d — ready=%s missing=%s" % [
			game_code, player_id, _get_submitted_player_ids(), _get_missing_player_ids()])

	# FUT-28 slow mode: never resolve early — just broadcast updated status and return
	if _slow_mode:
		_broadcast_turn_status()
		return

	_broadcast_turn_status()
	_try_resolve_turn()


## FUT-28: Allow a player to retract their submitted orders in slow mode.
func _handle_retract_turn(player_id: int) -> void:
	if not _slow_mode or state != SessionState.IN_PROGRESS:
		return
	var entry = _find_player(player_id)
	if entry == null or not entry["orders_submitted"]:
		return
	entry["orders_submitted"] = false
	_pending_orders.erase(player_id)
	# Restart inactivity timer if the player is still connected
	if _inactivity_timeout_sec > 0.0 and not entry["disconnected"]:
		_inactivity_timers[player_id] = _inactivity_timeout_sec
	if DEBUG_SESSION:
		print("[Session %s] _handle_retract_turn player=%d" % [game_code, player_id])
	_broadcast_turn_status()


## Broadcast current submission status to all connected players.
## Includes slow_mode flag and deadline so the client can update its UI.
func _broadcast_turn_status() -> void:
	var msg: Dictionary = {
		"type": "waiting_for_players",
		"ready": _get_submitted_player_ids(),
		"missing": _get_missing_player_ids(),
	}
	if _slow_mode:
		msg["slow_mode"] = true
		msg["deadline_unix"] = _turn_deadline_unix
	_broadcast(msg)


# ── Turn resolution ────────────────────────────────────────────────────────────

## #46: kick off this round's AI/LLM gathering AS SOON AS the round starts, instead of only once
## every human has submitted. The game state is frozen at start-of-round until _resolve_turn applies
## everything (human orders only ever accumulate in _pending_orders), so gathering here or later reads
## the exact same state — the only thing that changes is WHEN in wall-clock time the (potentially slow)
## LLM HTTP call happens, letting it overlap the human(s)' own decision time instead of only starting
## after they're done. Call at every round-start point: first turn (_start_game), a resumed session,
## and the end of each _resolve_turn (for the NEXT round).
## MP-77a: gathering also costs real work — an LLM slot fires an HTTP call per player against the local
## model server. With NOBODY connected there is nothing to overlap with and no round can resolve, so the
## whole prefetch is pure waste; a server restart that restores N saved games would fire N of them at once
## on startup. Defer instead: remember it and start on the first reconnect (reconnect_player). Skipping is
## always safe — _resolve_turn's safety net gathers inline if it ever resolves without a prefetch, and the
## state is frozen at the round boundary either way, so the later gather reads exactly the same world.
func _start_ai_gathering() -> void:
	if _game == null or _game.game_ended:
		return
	if not _any_human_connected():
		_gathering_deferred = true
		return
	_gathering_deferred = false
	_prefetch_gathered = {}
	_prefetch_done = false
	_prefetch_active = true
	_run_ai_gathering()  # not awaited — runs in the background; _resolve_turn polls _prefetch_done


## Sequential gather loop (mirrors the old inline loop in _resolve_turn). Kept sequential among AI/LLM
## slots on purpose — the local LLM server is single-slot/GPU-bound, so concurrent requests would add
## contention rather than save time (see memory reference_llm_single_slot). Only the START time moved
## earlier; per-slot latency and ordering are unchanged.
func _run_ai_gathering() -> void:
	for pid in range(_game.players.size()):
		if _game.players[pid].is_eliminated:
			continue
		var entry = _find_player(pid)
		var is_disconnected = entry != null and entry["disconnected"]
		if _game.players[pid].is_ai or is_disconnected:
			_prefetch_gathered[pid] = await _gather_ai_orders(pid, is_disconnected)
	_prefetch_done = true


func _try_resolve_turn() -> void:
	# FUT-28: In slow mode the turn only resolves at the wall-clock deadline.
	# Even if all players have submitted, we never resolve early.
	if _slow_mode:
		return
	# Skip AI slots and players whose reconnect window has expired (permanent AI).
	# Connected players AND disconnected players still inside their reconnect window
	# must submit before the turn resolves.
	for entry in _players:
		if entry["is_ai"] or entry.get("ai_permanent", false):
			continue
		if not entry["orders_submitted"]:
			return
	_resolve_turn()


func _resolve_turn() -> void:
	if _game == null:
		return
	# FUT-37: LLM slots resolve asynchronously (this becomes a coroutine). Guard against a second
	# resolution starting (e.g. another end_turn arriving) while an LLM turn is awaiting.
	if _resolving:
		return
	_resolving = true

	# FUT-46 S3: SIMULTANEOUS resolution — every AI decides on the START-OF-ROUND state (nothing applied yet,
	# so no AI sees this round's human orders or standing transfers). Order: GATHER all AI -> apply human
	# MANUAL orders -> standing orders -> APPLY all AI -> process. Gathering FIRST makes the AI's view match
	# what humans saw when they submitted. Standing orders run AFTER the manual orders (uniform with SP) so a
	# player can always manually redirect ships this turn before their standing orders sweep up the rest.
	# 1. Gather every AI / disconnected-human decision on the start-of-round state (nothing applied yet).
	# _players only holds connected/disconnected humans — AI slots have no entry, so iterate _game.players.
	# #46: normally this was already started at round-begin (_start_ai_gathering) and has been running in
	# the background while the human(s) decided — just wait for it to finish (often already done by now).
	var _gathered: Dictionary
	if _prefetch_active:
		# UI-42: an unguarded wait loop parks itself again on every resume, so it survives any attempt
		# to unwind it at shutdown. The session is torn down with its node, so leaving the tree is the
		# signal to stop waiting.
		while not _prefetch_done and is_inside_tree():
			await get_tree().process_frame
		_gathered = _prefetch_gathered
		_prefetch_active = false
	else:
		# Safety net — should not normally happen (every round-start path calls _start_ai_gathering).
		_gathered = {}
		for pid in range(_game.players.size()):
			if _game.players[pid].is_eliminated:
				continue
			var entry = _find_player(pid)
			var is_disconnected = entry != null and entry["disconnected"]
			if _game.players[pid].is_ai or is_disconnected:
				_gathered[pid] = await _gather_ai_orders(pid, is_disconnected)

	# 2. Apply human MANUAL orders (before standing, so manual redirection always wins).
	for entry in _players:
		if not entry["is_ai"]:
			var pid = entry["player_id"]
			GameSession.apply_human_orders(_game, pid, _pending_orders.get(pid, {}).get("orders", []))

	# 3. Standing orders — automatic transfers of whatever the manual orders left above the garrison
	# threshold (humans only; AI slots set none).
	for entry in _players:
		_game._execute_standing_orders(entry["player_id"])

	# 4. Apply the gathered AI decisions (order is mechanically neutral — combat/movement run in process).
	# #46 safety: a human counted as "disconnected" when their decision was gathered (possibly at
	# round-start, well before resolution) may have reconnected and submitted real orders since —
	# already applied in step 2. Re-check current connection status here so their stale fallback
	# decision (which can include diplomacy actions like an unwanted alliance termination) isn't
	# ALSO applied on top of their real one. True AI slots are never affected (they don't reconnect).
	for _apid in _gathered:
		if _apid < _game.players.size() and not _game.players[_apid].is_ai:
			var _apid_entry = _find_player(_apid)
			if _apid_entry != null and not _apid_entry["disconnected"]:
				continue  # reconnected since gather started — real orders already applied in step 2
		_apply_gathered_ai_orders(_apid, _gathered[_apid])

	# 5. Process the turn (production, rebellion, fleet movement, combat)
	_game._process_turn_end()
	_game.current_turn += 1
	# FUT-29: process alliance expirations and terminations
	_process_alliance_expirations()
	_process_alliance_terminations()
	# Purge stale blip entries now that current_turn advanced.
	# _fleet_blip_memory (FoW-Off) and _mp_blip_memory (FoW-On per-player) both
	# use turn < current_turn - 1 as the purge threshold, so entries written by
	# _process_turn_end() survive exactly one turn before being dropped.
	_game._purge_blip_memory()
	# Mark any newly eliminated players (no systems, fleets, or stations).
	# is_eliminated is included in the state snapshot sent to clients.
	for _pid in range(_game.players.size()):
		if not _game.players[_pid].is_eliminated and _game._is_player_eliminated(_pid):
			_game.players[_pid].is_eliminated = true
			print("GameSession %s: player %d has been eliminated" % [game_code, _pid])
			# FUT-32: log elimination
			_game._game_logger.log_eliminated(_game.current_turn - 1, _pid, -1)
	# FUT-32: per-turn snapshot (current_turn already incremented above)
	_game._game_logger.end_turn(_game.current_turn - 1, _game)
	# Check victory: emits game_over signal (→ _on_game_over) when a winner is found.
	# Must be called here because the client-side check inside main.gd is skipped in server_mode.
	_game._check_victory()

	# 5. Reset submission state
	for entry in _players:
		entry["orders_submitted"] = false
	_pending_orders.clear()
	# FUT-28: calculate next wall-clock deadline for the new turn
	_turn_deadline_unix = _calculate_next_deadline() if _slow_mode else 0.0

	# #46: the NEXT round now starts — kick off its AI/LLM gathering right away (no-ops if the game
	# just ended). Placed after the reset above so is_eliminated/current_turn/pending state all match
	# what the new round will actually look like when humans start submitting against it.
	_start_ai_gathering()

	# 6. Auto-save after each resolved turn
	_save_mp_game()

	# 7. Send results (game_over is handled via signal from _game.game_over)
	if not _game.game_ended:
		_distribute_turn_results()

	if DEBUG_SESSION:
		print("[Session %s] Turn %d resolved, distributing results to %d players" % [
			game_code, _game.current_turn - 1,
			_players.filter(func(e): return not e["disconnected"] and not e["is_ai"]).size()
		])
	print("GameSession %s: turn %d resolved" % [game_code, _game.current_turn - 1])
	_resolving = false


func _distribute_turn_results() -> void:
	for entry in _players:
		var pid = entry["player_id"]
		var reports = _game.pending_combat_reports.get(pid, [])
		if entry["disconnected"]:
			# Accumulate reports across turns — delivered in full on reconnect.
			# Skip players whose slot has been permanently taken over by AI.
			if not entry.get("ai_permanent", false) and not reports.is_empty():
				if not _reconnect_combat_reports.has(pid):
					_reconnect_combat_reports[pid] = []
				_reconnect_combat_reports[pid].append(reports)
			continue
		var state_data = _state_for(pid)
		var msg: Dictionary = {
			"type": "turn_resolved",
			"state": state_data,
			"combat_reports": reports,
		}
		if _game.players[pid].is_eliminated:
			msg["eliminated"] = true
		_send_to_player(pid, msg)
	# (Re)start inactivity timers for the next turn
	_start_inactivity_timers()
	# FUT-28: broadcast new-turn status (all players missing, deadline not yet set)
	_broadcast_turn_status()


func _on_game_over(winner_id: int, ally_id: int = -1) -> void:
	state = SessionState.FINISHED
	var winner_name = ""
	if winner_id >= 0 and winner_id < _game.players.size():
		winner_name = _game.players[winner_id].player_name
	# FUT-48 stage 3: send one last state BEFORE the game_over message. Until now the clients' most
	# recent snapshot was the fog-filtered one from the final turn, so "the fog lifts at the end" had
	# no data behind it — the endgame review showed the same holes the game did.
	for _e in _players:
		if not _e["disconnected"] and not _e["is_ai"]:
			_send_to_player(_e["player_id"], {"type": "game_state_update",
				"state": GameStateSerializer.serialize_reveal_for_player(_game, _e["player_id"])})
	# FUT-44: include the shared-victory partner (or -1) so clients can announce a shared win.
	var co_winner: int = _game.game_over_ally_id
	_broadcast({"type": "game_over", "winner_id": winner_id, "winner_name": winner_name, "co_winner": co_winner})
	print("GameSession %s: game over — winner %d (%s)" % [game_code, winner_id, winner_name])
	# FUT-32: write MP game log
	if _game._game_logger.enabled:
		var _ts := Time.get_datetime_string_from_system(false, false).replace(" ", "T").replace(":", "-")
		var _log_dir := "user://logs"
		DirAccess.make_dir_recursive_absolute(_log_dir)
		var _log_path := "%s/mp_%s_%s_%d.jsonl" % [_log_dir, game_code, _ts, _game._game_seed & 0xFFFFFF]
		_game._game_logger.finish_and_write(winner_id, _game.current_turn - 1, _game, _log_path, _game.game_over_ally_id)  # FUT-44
		print("GameSession %s: game log written to %s" % [game_code, _log_path])
	# Game is finished — delete the save file so clients know resume is no longer possible
	_delete_mp_save()


func _delete_mp_save() -> void:
	var path = "user://mp_saves/%s.json" % game_code
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
		print("GameSession %s: save file deleted (game over)" % game_code)


# ── Order application ──────────────────────────────────────────────────────────

static func apply_human_orders(game: Node, player_id: int, orders: Array) -> void:
	for order in orders:
		var type = order.get("type", "")
		# FUT-45 MP: reject orders for a module this game has disabled (defence-in-depth — the client UI
		# already hides them, but a stale/crafted client must not use a disabled mechanic).
		var rs: Ruleset = game.game_ruleset
		if rs != null and (
				(type == "patrol" and not rs.patrols)
				or (type == "intercept" and not rs.intercept)
				or (type in ["park_carrier", "reload_carrier", "carrier_dispatch", "carrier_repark"] and not rs.carriers)
				or (type == "activate_shield" and not rs.shields)
				or (type in ["build_station", "build_station_battery", "build_station_carrier"] and not rs.stations)):
			continue
		if type == "set_production":
			var sys = game._find_system_node(order.get("system_id", -1))
			if sys and sys.owner_id == player_id:
				var mode_int: int = order.get("mode", 0)
				sys.set_production_mode(mode_int as StarSystem.ProductionMode)
				game._game_logger.log_production_change(game.current_turn, player_id, false,
					sys.system_id, mode_int)
		elif type == "send_fleet":
			_apply_send_fleet(game, player_id, order)
		elif type == "patrol":
			_apply_patrol(game, player_id, order)
		elif type == "intercept":
			_apply_intercept(game, player_id, order)
		elif type == "park_carrier":
			_apply_park_carrier(game, player_id, order)
		elif type == "reload_carrier":
			_apply_reload_carrier(game, player_id, order)
		elif type == "carrier_dispatch":
			_apply_carrier_dispatch(game, player_id, order)
		elif type == "carrier_repark":
			_apply_carrier_repark(game, player_id, order)
		elif type == "activate_shield":
			# Endpoints may be systems or stations (entity IDs). The shared shield functions check
			# ownership against current_player, which the server otherwise never sets — so set it to the
			# acting player for the duration and restore afterwards (this also fixes system↔system
			# shields for non-zero players, which were previously gated by current_player == 0).
			var _saved_cp = game.current_player
			game.current_player = player_id
			game._activate_shield_by_entities(order.get("system_a", -1), order.get("system_b", -1), false)
			game.current_player = _saved_cp
		elif type == "build_station":
			var pos = Vector2(float(order.get("x", 0.0)), float(order.get("y", 0.0)))
			if game._count_player_stations(player_id) < ShipTypes.MAX_STATIONS_PER_PLAYER:
				if game._is_valid_station_placement(pos):
					game._place_station_for_player(pos, player_id)
		elif type == "build_station_battery":
			var idx = game._find_station_by_id(order.get("station_id", -1))
			if idx >= 0:
				var st = game.stations[idx]
				if st["owner_id"] == player_id and st["operative"]:
					if st["battery_count"] < ShipTypes.STATION_MAX_BATTERIES and not st["building_battery"]:
						st["building_battery"] = true
						st["battery_build_progress"] = 0
						st["battery_material"] = 0
		elif type == "build_station_carrier":
			# FUT-38 CR-09: start carrier construction at the station (mirrors StationController
			# .on_station_carrier_pressed). Carrier and battery share the build slot.
			var idx = game._find_station_by_id(order.get("station_id", -1))
			if idx >= 0:
				var st = game.stations[idx]
				if st["owner_id"] == player_id and st["operative"]:
					st["building_battery"] = false
					st["building_carrier"] = true
					st["carrier_build_progress"] = 0
					st["carrier_material"] = StationController.ships_to_fae(
						st["fighter_count"], st["bomber_count"])
					st["fighter_count"] = 0
					st["bomber_count"] = 0


static func _apply_send_fleet(game: Node, player_id: int, order: Dictionary) -> void:
	# Source may be a system OR a station (stations use STATION_ID_OFFSET entity IDs). The shared
	# main.gd arrival loop routes station-targeted fleets and resolves station positions, so once the
	# fleet is created with the right entity IDs and the source garrison is debited, the rest is shared.
	var source_id: int = order.get("source", -1)
	var fighters: int = order.get("fighters", 0)
	var bombers: int = order.get("bombers", 0)
	var carriers: int = order.get("carriers", 0)
	var escort: int = clampi(order.get("escort", 0), 0, fighters)

	# Resolve the source entity into owner + available counts.
	var src_sys: StarSystem = null
	var src_station: Dictionary = {}
	var src_owner := -1
	var avail_f := 0
	var avail_b := 0
	var avail_c := 0
	if game._is_station_id(source_id):
		var idx: int = game._find_station_by_id(source_id - ShipTypes.STATION_ID_OFFSET)
		if idx < 0:
			return
		src_station = game.stations[idx]
		if not src_station.get("operative", false):
			return
		src_owner = src_station["owner_id"]
		avail_f = src_station["fighter_count"]
		avail_b = src_station["bomber_count"]
		avail_c = src_station.get("carrier_count", 0)
	else:
		src_sys = game._find_system_node(source_id)
		if src_sys == null:
			return
		src_owner = src_sys.owner_id
		avail_f = src_sys.fighter_count
		avail_b = src_sys.bomber_count
		avail_c = src_sys.carrier_count
	if src_owner != player_id:
		return
	if fighters > avail_f or bombers > avail_b or carriers > avail_c:
		return
	# FUT-38 CR-09: carrier cargo must fit capacity.
	if carriers > 0:
		var cargo: int = bombers + (fighters - escort)
		if cargo > carriers * ShipTypes.CARRIER_CAPACITY:
			return

	var target_id: int = order.get("target", -1)
	var target_pos: Vector2 = game._get_entity_world_pos(target_id)
	if target_pos == Vector2.ZERO:
		return
	var source_pos: Vector2 = game._get_entity_world_pos(source_id)
	var distance = source_pos.distance_to(target_pos)
	var fleet = Fleet.new(player_id, fighters, source_id, target_id,
						  game.current_turn, distance, bombers, carriers, escort)
	# FUT-42: raid mode — only for enemy/neutral targets (not own/allied). The shared main.gd
	# combat loop handles the raids-first pass + return fleets.
	if order.get("raid", false) and (game.game_ruleset == null or game.game_ruleset.raid_mode):  # FUT-45 MP
		var _rt_owner: int = game._get_entity_owner(target_id)
		if _rt_owner != player_id and not game._are_allied(player_id, _rt_owner):
			fleet.is_raid = true
	# Debit the source garrison.
	if src_sys != null:
		src_sys.remove_fighters(fighters)
		src_sys.remove_bombers(bombers)
		src_sys.carrier_count = max(0, src_sys.carrier_count - carriers)
	else:
		src_station["fighter_count"] = max(0, avail_f - fighters)
		src_station["bomber_count"] = max(0, avail_b - bombers)
		src_station["carrier_count"] = max(0, avail_c - carriers)
	game.fleets_in_transit.append(fleet)
	# FUT-32: log human fleet dispatch
	var _mp_tgt_owner: int = game._get_entity_owner(target_id)
	var _mp_tgt_fighters := 0
	for _mp_sys in game.systems:
		if _mp_sys.system_id == target_id:
			_mp_tgt_fighters = _mp_sys.fighter_count
			break
	game._game_logger.log_fleet_sent(game.current_turn, player_id, false,
		source_id, target_id, fighters, bombers, _mp_tgt_owner, _mp_tgt_fighters,
		"", Fleet.calculate_travel_time(distance, fighters, bombers))


## MP patrol order (EF-19): launch a looping patrol from an owned system to a free-space waypoint.
## Mirrors PatrolController.on_patrol_confirm_pressed / the AI patrol apply. Counts are clamped to the
## system's garrison at apply time (queue validation is light).
static func _apply_patrol(game: Node, player_id: int, order: Dictionary) -> void:
	var source = game._find_system_node(order.get("source", -1))
	if source == null or source.owner_id != player_id:
		return
	var pf: int = min(int(order.get("fighters", 0)), source.fighter_count)
	var pb: int = min(int(order.get("bombers", 0)), source.bomber_count)
	if pf + pb <= 0:
		return
	var wp := Vector2(float(order.get("waypoint_x", 0.0)), float(order.get("waypoint_y", 0.0)))
	var dist: float = source.position.distance_to(wp)
	var fleet := Fleet.new(player_id, pf, source.system_id, -1, game.current_turn, dist, pb)
	fleet.is_patrol = true
	fleet.waypoint = wp
	fleet.outbound = true
	fleet.cyclic = bool(order.get("cyclic", true))
	source.remove_fighters(pf)
	source.remove_bombers(pb)
	game.fleets_in_transit.append(fleet)
	game._game_logger.log_fleet_sent(game.current_turn, player_id, false,
		source.system_id, -1, pf, pb, -1, 0, "patrol",
		Fleet.calculate_travel_time(dist, pf, pb))


## MP intercept order (EF-20 / EF-20a): one-shot intercept from an owned system to a free-space point,
## travelling at the boosted intercept speed. Mirrors PatrolController.on_intercept_confirm_pressed.
static func _apply_intercept(game: Node, player_id: int, order: Dictionary) -> void:
	var source = game._find_system_node(order.get("source", -1))
	if source == null or source.owner_id != player_id:
		return
	var fi: int = min(int(order.get("fighters", 0)), source.fighter_count)
	var bi: int = min(int(order.get("bombers", 0)), source.bomber_count)
	if fi + bi <= 0:
		return
	var ipt := Vector2(float(order.get("point_x", 0.0)), float(order.get("point_y", 0.0)))
	var dist: float = source.position.distance_to(ipt)
	var fleet := Fleet.new(player_id, fi, source.system_id, -1, game.current_turn, dist, bi)
	fleet.is_intercept = true
	fleet.intercept_point = ipt
	fleet.arrival_turn = game.current_turn + Fleet.calculate_intercept_travel_time(dist, fi, bi)
	source.remove_fighters(fi)
	source.remove_bombers(bi)
	game.fleets_in_transit.append(fleet)
	game._game_logger.log_fleet_sent(game.current_turn, player_id, false,
		source.system_id, -1, fi, bi, -1, 0, "intercept",
		Fleet.calculate_intercept_travel_time(dist, fi, bi))


## FUT-38 MP: park a carrier from a system/station at a free-space hold point (mirrors the SP park
## branch of _on_send_confirmed). Cargo = fighters + bombers (no escort), must fit carrier capacity.
static func _apply_park_carrier(game: Node, player_id: int, order: Dictionary) -> void:
	var source_id: int = order.get("source", -1)
	var fighters: int = maxi(0, int(order.get("fighters", 0)))
	var bombers: int = maxi(0, int(order.get("bombers", 0)))
	var carriers: int = maxi(0, int(order.get("carriers", 0)))
	if carriers <= 0:
		return
	var src_sys: StarSystem = null
	var src_station: Dictionary = {}
	var src_owner := -1
	var avail_f := 0
	var avail_b := 0
	var avail_c := 0
	if game._is_station_id(source_id):
		var idx: int = game._find_station_by_id(source_id - ShipTypes.STATION_ID_OFFSET)
		if idx < 0:
			return
		src_station = game.stations[idx]
		if not src_station.get("operative", false):
			return
		src_owner = src_station["owner_id"]
		avail_f = src_station["fighter_count"]
		avail_b = src_station["bomber_count"]
		avail_c = src_station.get("carrier_count", 0)
	else:
		src_sys = game._find_system_node(source_id)
		if src_sys == null:
			return
		src_owner = src_sys.owner_id
		avail_f = src_sys.fighter_count
		avail_b = src_sys.bomber_count
		avail_c = src_sys.carrier_count
	if src_owner != player_id:
		return
	if fighters > avail_f or bombers > avail_b or carriers > avail_c:
		return
	if bombers + fighters > carriers * ShipTypes.CARRIER_CAPACITY:
		return
	var point := Vector2(float(order.get("wx", 0.0)), float(order.get("wy", 0.0)))
	var dist: float = game._get_entity_world_pos(source_id).distance_to(point)
	var fleet = Fleet.new(player_id, fighters, source_id, -1, game.current_turn, dist, bombers, carriers, 0)
	fleet.is_parked = true
	fleet.waypoint = point
	if src_sys != null:
		src_sys.remove_fighters(fighters)
		src_sys.remove_bombers(bombers)
		src_sys.carrier_count = max(0, src_sys.carrier_count - carriers)
	else:
		src_station["fighter_count"] = max(0, avail_f - fighters)
		src_station["bomber_count"] = max(0, avail_b - bombers)
		src_station["carrier_count"] = max(0, avail_c - carriers)
	game.fleets_in_transit.append(fleet)


## FUT-38 MP: reload fighters from a system into a held carrier (loads as cargo on arrival).
static func _apply_reload_carrier(game: Node, player_id: int, order: Dictionary) -> void:
	var src = game._find_system_node(order.get("source", -1))
	if src == null or src.owner_id != player_id:
		return
	var fighters: int = mini(maxi(0, int(order.get("fighters", 0))), src.fighter_count)
	if fighters <= 0:
		return
	var point := Vector2(float(order.get("wx", 0.0)), float(order.get("wy", 0.0)))
	var dist: float = src.position.distance_to(point)
	var fleet = Fleet.new(player_id, fighters, src.system_id, -1, game.current_turn, dist, 0)
	fleet.is_reload = true
	fleet.waypoint = point
	src.remove_fighters(fighters)
	game.fleets_in_transit.append(fleet)


## FUT-38 MP: re-task a held carrier (found by its hold-point waypoint). mode 0 = send whole carrier
## to the target system; mode 1 = launch its cargo fighters as a strike (carrier stays).
static func _apply_carrier_dispatch(game: Node, player_id: int, order: Dictionary) -> void:
	var point := Vector2(float(order.get("wx", 0.0)), float(order.get("wy", 0.0)))
	var carrier = game._find_held_carrier_at(player_id, point)
	if carrier == null:
		return
	var target = game._find_system_node(order.get("target", -1))
	if target == null:
		return
	if int(order.get("mode", 0)) == 1:
		game._launch_fighters_to_system(carrier, target)
	else:
		game._dispatch_carrier_to_system(carrier, target)


## FUT-38 MP: move a held carrier to a new hold point.
static func _apply_carrier_repark(game: Node, player_id: int, order: Dictionary) -> void:
	var point := Vector2(float(order.get("wx", 0.0)), float(order.get("wy", 0.0)))
	var carrier = game._find_held_carrier_at(player_id, point)
	if carrier == null:
		return
	var new_point := Vector2(float(order.get("nwx", 0.0)), float(order.get("nwy", 0.0)))
	game._repark_carrier(carrier, new_point)


## FUT-46 S3 — GATHER (compute, no apply) one AI / disconnected-human slot's decision on the CURRENT
## (start-of-round) state. A connected LLM slot runs the async controller and falls back to the BALANCED
## heuristic on an empty result (so a turn is never lost); everything else uses the shared heuristic gather.
## Pair with _apply_gathered_ai_orders.
func _gather_ai_orders(player_id: int, is_disconnected: bool) -> Dictionary:
	if player_id >= _game.players.size() or _game.players[player_id].is_eliminated:
		return {}
	var player: Player = _game.players[player_id]
	if not is_disconnected and player.ai_tactic == Player.AiTactic.LLM:
		_game.update_system_memory_for_player(player_id)
		var d: Dictionary = await _game._get_llm_controller(player_id, player.llm_persona).execute_turn_async(
			player_id, player.ai_tactic, _game.systems, _game.fleets_in_transit, _game.system_memory,
			_game.shield_lines, _game.shield_activations, _game.stations,
			player.ai_state, _game.pending_combat_reports.get(player_id, []),
			_game.current_turn, _game.alliances, _game.alliance_negotiations, _game.players,
			_game._contested_system_ids, _game._next_contested_rotation_turn, _chat_history,
			_game._relations_to_array())  # FUT-47
		if not d.is_empty():
			return d  # LLM turn (orders + optional diplomacy + chat)
		# empty => controller aborted/failed: fall through to the heuristic
	# Build a flat negotiations array for the heuristic; disconnected humans + LLM fallback play BALANCED.
	var _negs_arr: Array = []
	for _nid in _alliance_negotiations:
		var _neg: Dictionary = _alliance_negotiations[_nid].duplicate()
		_neg["negotiation_id"] = _nid
		_negs_arr.append(_neg)
	var tactic: int = player.ai_tactic
	if is_disconnected or player.ai_tactic == Player.AiTactic.LLM:
		tactic = Player.AiTactic.BALANCED
	return GameSession.compute_ai_decisions(_game, player_id, tactic, player.ai_state,
		_game.pending_combat_reports.get(player_id, []), _game.current_turn, _negs_arr)


## FUT-46 S3 — APPLY a gathered decision (orders + diplomacy + optional chat). One path for LLM and
## heuristic (a heuristic decision simply carries no chat_message).
func _apply_gathered_ai_orders(player_id: int, decisions: Dictionary) -> void:
	if player_id >= _game.players.size() or _game.players[player_id].is_eliminated or decisions.is_empty():
		return
	_game.players[player_id].ai_state = GameSession.apply_decisions(
		_game, player_id, decisions, _game.current_turn).get("new_ai_state", {})
	_apply_mp_diplomacy(player_id, decisions.get("diplomacy_actions", []))
	var cm: Dictionary = decisions.get("chat_message", {})
	if not cm.is_empty():
		_post_ai_chat(player_id, str(cm.get("text", "")), int(cm.get("recipient_id", -1)))


## AL-59–68 / FUT-37: apply a diplomacy_actions list via the server-side instance methods (shared by the
## heuristic and LLM paths). Invalid ids are ignored inside the handlers.
func _apply_mp_diplomacy(player_id: int, actions: Array) -> void:
	if not _game.game_ruleset.diplomacy:
		return  # FUT-45 P3: diplomacy module gate (MP server-side)
	for _dip_action in actions:
		var _dip_type: String = _dip_action.get("type", "")
		if _dip_type == "negotiate":
			# Stufe 4 (AL-95) — the contract numbers ride in the action; a missing field means the
			# default, so nothing that omits them changes. Mirrors main._apply_diplomacy_actions.
			_ai_alliance_negotiate(player_id, int(_dip_action.get("partner_id", -1)),
				int(_dip_action.get("notice_rounds", ShipTypes.ALLIANCE_NOTICE_MID)),
				int(_dip_action.get("term_rounds", ShipTypes.ALLIANCE_TERM_DEFAULT)),
				int(_dip_action.get("offer_f", 0)), int(_dip_action.get("offer_b", 0)),
				int(_dip_action.get("demand_f", 0)), int(_dip_action.get("demand_b", 0)),
				int(_dip_action.get("telemetry_grant", ShipTypes.TELEMETRY_UNSET)),
				int(_dip_action.get("telemetry_demand", ShipTypes.TELEMETRY_UNSET)))
		elif _dip_type == "approve":
			var _aid: String = str(_dip_action.get("negotiation_id", ""))
			_auto_alliance_logistics(_aid, player_id)  # fulfil our side of the payment before approving
			_handle_alliance_approve(player_id, {"negotiation_id": _aid})
		elif _dip_type == "cancel":
			_handle_alliance_cancel(player_id, {"negotiation_id": str(_dip_action.get("negotiation_id", ""))},
				str(_dip_action.get("reason", "")))
		elif _dip_type == "terminate":
			_handle_alliance_terminate(player_id,
				{"alliance_id": str(_dip_action.get("alliance_id", ""))},
				str(_dip_action.get("reason", "")))
		elif _dip_type == "affirm":
			# #95: standing by the pact — no state change by design (see LlmPromptBuilder._diplo_rules).
			# Handled explicitly rather than falling through, so MP and SP agree on the action catalogue.
			pass


## FUT-37 Phase 2: post a chat message from an AI/LLM slot (which has no _players entry, so it can't use
## _handle_chat_send). Stores in history + delivers to connected human recipients.
func _post_ai_chat(player_id: int, text: String, recipient_id: int) -> void:
	text = text.strip_edges()
	if text.is_empty() or _game == null or player_id < 0 or player_id >= _game.players.size():
		return
	if text.length() > CHAT_MAX_LENGTH:
		text = text.substr(0, CHAT_MAX_LENGTH)
	if _game._chat_is_duplicate(player_id, recipient_id, text):
		return  # FUT-37 dedup: drop repetition / parroting (shared with SP via _game)
	var msg := {
		"type": "chat_message",
		"sender_id": player_id,
		"sender_name": _game.players[player_id].player_name,
		"recipient_id": recipient_id,
		"text": text,
		"turn": _game.current_turn,
		"ts": int(Time.get_unix_time_from_system()),
		"anonymous": false,
	}
	var seq: int = _chat_msg_seq
	_chat_msg_seq += 1
	msg["seq"] = seq
	if _chat_history.size() >= CHAT_HISTORY_MAX:
		_chat_history.pop_front()
	_chat_history.append(msg)
	if recipient_id == -1:
		for other in _players:
			if not other["is_ai"] and not other["disconnected"]:
				_deliver_chat(other["player_id"], msg, seq)
	elif recipient_id >= 0:
		var e = _find_player(recipient_id)
		if e != null and not e["is_ai"] and not e["disconnected"]:
			_deliver_chat(recipient_id, msg, seq)


## FUT-32 (Architecture 2B): Static entry point used by simulation_runner.gd.
## Applies AI orders for one player slot directly against a game node.
## tactic: int from Player.AiTactic.
## Returns {"new_ai_state": Dictionary, "diplomacy_actions": Array}.
## Diplomacy actions require instance methods — callers must apply them separately.
static func apply_ai_orders(game: Node, player_id: int, tactic: int,
		ai_state: Dictionary, reports: Array, current_turn: int,
		p_negotiations: Array) -> Dictionary:   # ⚠ #155: no default here either — this wrapper currently
		                                        # has no callers, and a trap that costs nothing to remove
		                                        # should not wait for the next one to arrive.
	# = GATHER + APPLY back-to-back (the sequential, reactive path). Kept as one call for callers that
	# don't need the simultaneous split.
	var decisions: Dictionary = compute_ai_decisions(game, player_id, tactic, ai_state, reports,
		current_turn, p_negotiations)
	return apply_decisions(game, player_id, decisions, current_turn)


## FUT-46 S1 — the GATHER half of apply_ai_orders: compute (but do NOT apply) one heuristic AI player's
## decisions against the CURRENT game state. Pairs with apply_decisions (the APPLY half). Splitting the two
## lets a SIMULTANEOUS round gather every player's decisions on the start-of-round state before any are
## applied (FUT-46), instead of the reactive "compute+apply per player" loop. Behaviour-identical when
## called immediately before apply_decisions on an unchanged state.
## ⚠ ToDo #155 — `p_negotiations` has NO DEFAULT any more, on purpose. It had `= []`, and one of the five
## call sites (the simulator) omitted it; the AI then ran blind to every incoming offer, in the one path
## whose whole purpose is measurement. A default turned a missing argument into plausible behaviour, which
## is the same shape as #45's silent guard and FUT-47's four call sites. Without it the compiler names the
## caller that forgot.
static func compute_ai_decisions(game: Node, player_id: int, tactic: int,
		ai_state: Dictionary, reports: Array, current_turn: int,
		p_negotiations: Array) -> Dictionary:
	game.update_system_memory_for_player(player_id)
	return AiController.execute_turn(
		player_id, tactic,
		game.systems, game.fleets_in_transit,
		game.system_memory, game.shield_lines,
		game.shield_activations, game.stations,
		ai_state, reports, current_turn,
		game.alliances, p_negotiations, game.players,
		game._contested_system_ids,
		game._next_contested_rotation_turn,
		game.game_victory_condition, game.game_allied_victory  # TODO-92
	)


## Apply an already-computed AI decisions dict (from the heuristic AiController OR the async LLM
## controller) to the game. Split out of apply_ai_orders so the LLM path — which fetches its decisions
## asynchronously over HTTP — reuses the exact same application logic. Returns {new_ai_state, diplomacy_actions}.
static func apply_decisions(game: Node, player_id: int, decisions: Dictionary, current_turn: int) -> Dictionary:
	var new_ai_state: Dictionary = decisions.get("ai_state", {})

	# Production changes.
	# FUT-37 §27 P2: shield activation goes through game._try_activate_shield, which gates on
	# game.current_player (== the source owner). The sim never sets current_player and the MP server keeps
	# it 0, so without this guard shields silently fail for every non-zero player (latent bug that also hit
	# heuristic FORTRESS shields). Mirror the activate_shield-order fix: pin current_player to player_id
	# for the whole loop, then restore.
	var _saved_cp: int = game.current_player
	game.current_player = player_id
	for change in decisions["production_changes"]:
		var sys = game.systems[change["system_id"]]
		if sys.owner_id != player_id:
			continue
		if change.has("shield_partner"):
			var partner = game.systems[change["shield_partner"]]
			game._try_activate_shield(sys, partner, true)
		elif change.has("shield_partner_station"):
			var stn_idx: int = game._find_station_by_id(change["shield_partner_station"])
			if stn_idx >= 0:
				var stn = game.stations[stn_idx]
				if stn["owner_id"] == player_id and stn["operative"]:
					if stn["battery_count"] >= ShipTypes.SHIELD_MIN_BATTERIES and not stn.get("shield_activating", false):
						if sys.battery_count >= ShipTypes.SHIELD_MIN_BATTERIES:
							var stn_eid: int = stn["id"] + ShipTypes.STATION_ID_OFFSET
							if not game._shield_line_matches(sys.system_id, stn_eid):
								sys.set_production_mode(StarSystem.ProductionMode.SHIELD_ACTIVATE)
								sys.shield_activate_partner_id = stn_eid
								stn["shield_activating"] = true
								stn["shield_activate_progress"] = 0
								game.shield_activations.append({
									"system_a": sys.system_id, "system_b": stn_eid,
									"owner_id": player_id, "progress": 0
								})
		elif change.has("mode"):
			sys.set_production_mode(change["mode"])
			game._game_logger.log_production_change(current_turn, player_id, true,
				sys.system_id, change["mode"])
	game.current_player = _saved_cp

	# Station actions
	for action in decisions.get("station_actions", []):
		if action["type"] == "build_station":
			if game._count_player_stations(player_id) < ShipTypes.MAX_STATIONS_PER_PLAYER:
				if game._is_valid_station_placement(action["position"]):
					game._place_station_for_player(action["position"], player_id)
		elif action["type"] == "build_battery":
			var idx = game._find_station_by_id(action["station_id"])
			if idx >= 0:
				var st = game.stations[idx]
				if st["owner_id"] == player_id and st["operative"]:
					if st["battery_count"] < ShipTypes.STATION_MAX_BATTERIES and not st["building_battery"]:
						st["building_battery"] = true
						st["battery_build_progress"] = 0
						st["battery_material"] = 0
						var fae: int = game._ships_to_fae(st["fighter_count"], st["bomber_count"])
						st["battery_material"] += fae
						st["fighter_count"] = 0
						st["bomber_count"] = 0

	# Fleet orders
	for order in decisions["fleet_orders"]:
		var source = game.systems[order["source_id"]]
		if source.owner_id != player_id:
			continue
		var fighters = min(order["fighters"], source.fighter_count)
		var bombers = min(order["bombers"], source.bomber_count)
		if fighters <= 0 and bombers <= 0:
			continue
		var target_id: int = order["target_id"]
		var target_pos: Vector2 = game._get_entity_world_pos(target_id)
		var distance = source.position.distance_to(target_pos)
		var fleet = Fleet.new(player_id, fighters, source.system_id, target_id,
							  current_turn, distance, bombers)
		if order.get("raid", false):  # FUT-42: AI raid (Bomber tactic)
			fleet.is_raid = true
		source.remove_fighters(fighters)
		source.remove_bombers(bombers)
		game.fleets_in_transit.append(fleet)
		# FUT-32: log AI fleet dispatch
		var _s_tgt_owner := -1
		var _s_tgt_fighters := 0
		for _s_sys in game.systems:
			if _s_sys.system_id == target_id:
				_s_tgt_owner = _s_sys.owner_id
				_s_tgt_fighters = _s_sys.fighter_count
				break
		game._game_logger.log_fleet_sent(current_turn, player_id, true,
			source.system_id, target_id, fighters, bombers, _s_tgt_owner, _s_tgt_fighters,
			order.get("subtype", ""), Fleet.calculate_travel_time(distance, fighters, bombers))

	# Patrol orders (I1)
	for order in decisions.get("patrol_orders", []):
		var source = game.systems[order["source_id"]]
		if source.owner_id != player_id:
			continue
		var pf: int = min(order["fighters"], source.fighter_count)
		var pb: int = min(order.get("bombers", 0), source.bomber_count)
		if pf + pb <= 0:
			continue
		var wp: Vector2 = order["waypoint"]
		var dist: float = source.position.distance_to(wp)
		var fleet := Fleet.new(player_id, pf, source.system_id, -1, current_turn, dist, pb)
		fleet.is_patrol = true
		fleet.waypoint = wp
		fleet.outbound = true
		fleet.cyclic = order.get("cyclic", true)
		source.remove_fighters(pf)
		source.remove_bombers(pb)
		game.fleets_in_transit.append(fleet)
		game._game_logger.log_fleet_sent(current_turn, player_id, true,
			source.system_id, -1, pf, pb, -1, 0, "patrol",
			Fleet.calculate_travel_time(dist, pf, pb))

	# Intercept orders (J1)
	for order in decisions.get("intercept_orders", []):
		var source = game.systems[order["source_id"]]
		if source.owner_id != player_id:
			continue
		var fi: int = min(order["fighters"], source.fighter_count)
		if fi <= 0:
			continue
		var ipt: Vector2 = order["intercept_point"]
		var dist: float = source.position.distance_to(ipt)
		var fleet := Fleet.new(player_id, fi, source.system_id, -1, current_turn, dist, 0)
		fleet.is_intercept = true
		fleet.intercept_point = ipt
		source.remove_fighters(fi)
		game.fleets_in_transit.append(fleet)
		game._game_logger.log_fleet_sent(current_turn, player_id, true,
			source.system_id, -1, fi, 0, -1, 0, "intercept",
			Fleet.calculate_travel_time(dist, fi, 0))

	# AL-59–AL-68: diplomacy_actions require instance methods; returned to caller
	return {"new_ai_state": new_ai_state, "diplomacy_actions": decisions.get("diplomacy_actions", [])}


# ── Order validation ───────────────────────────────────────────────────────────

func _validate_order(player_id: int, order: Dictionary) -> String:
	if _game == null:
		return "game not running"
	var msg_type: String = order.get("type", "")
	if msg_type == "set_production":
		return _validate_set_production(player_id, order)
	elif msg_type == "send_fleet":
		return _validate_send_fleet(player_id, order)
	elif msg_type == "activate_shield":
		return _validate_activate_shield(player_id, order)
	elif msg_type in ["build_station", "build_station_battery", "build_station_carrier"]:
		return ""  # Validated at apply time (placement and ownership checks)
	elif msg_type == "patrol" or msg_type == "intercept":
		return _validate_patrol_intercept(player_id, order)
	elif msg_type in ["park_carrier", "reload_carrier", "carrier_dispatch", "carrier_repark"]:
		return ""  # FUT-38: validated at apply time (source ownership / held-carrier resolution)
	return ""


## Light validation for patrol/intercept: source is a system the player owns and the fleet is non-empty.
## Exact counts are clamped to the garrison at apply time.
func _validate_patrol_intercept(player_id: int, order: Dictionary) -> String:
	var fighters: int = order.get("fighters", 0)
	var bombers: int = order.get("bombers", 0)
	if fighters < 0 or bombers < 0:
		return "negative ship count"
	if fighters == 0 and bombers == 0:
		return "empty fleet"
	var src = _find_system(order.get("source", -1))
	if src == null:
		return "source system not found"
	if src.owner_id != player_id:
		return "source not owned by you"
	return ""


func _validate_set_production(player_id: int, order: Dictionary) -> String:
	var system_id: int = order.get("system_id", -1)
	var sys = _find_system(system_id)
	if sys == null:
		return "system not found"
	if sys.owner_id != player_id:
		return "system not owned by you"
	var mode: int = order.get("mode", -1)
	if mode < 0 or mode >= StarSystem.ProductionMode.size():
		return "invalid production mode"
	return ""


func _validate_send_fleet(player_id: int, order: Dictionary) -> String:
	var source_id: int = order.get("source", -1)
	var target_id: int = order.get("target", -1)
	var fighters: int = order.get("fighters", 0)
	var bombers: int = order.get("bombers", 0)

	if fighters < 0 or bombers < 0:
		return "negative ship count"
	if fighters == 0 and bombers == 0:
		return "empty fleet"

	# Source may be a system OR an operative station owned by the player.
	var src_owner := -1
	var src_avail_f := 0
	var src_avail_b := 0
	var src_avail_c := 0
	if _game._is_station_id(source_id):
		var idx: int = _game._find_station_by_id(source_id - ShipTypes.STATION_ID_OFFSET)
		if idx < 0:
			return "source station not found"
		var st: Dictionary = _game.stations[idx]
		if not st.get("operative", false):
			return "source station not operative"
		src_owner = st["owner_id"]
		src_avail_f = st["fighter_count"]
		src_avail_b = st["bomber_count"]
		src_avail_c = st.get("carrier_count", 0)
	else:
		var src = _find_system(source_id)
		if src == null:
			return "source system not found"
		src_owner = src.owner_id
		src_avail_f = src.fighter_count
		src_avail_b = src.bomber_count
		src_avail_c = src.carrier_count
	if src_owner != player_id:
		return "source not owned by you"

	# Count already-queued ships leaving this source this turn
	var queued_f: int = 0
	var queued_b: int = 0
	var queued_c: int = 0
	if _pending_orders.has(player_id):
		for prev in _pending_orders[player_id]["orders"]:
			if prev.get("type") == "send_fleet" and prev.get("source") == source_id:
				queued_f += int(prev.get("fighters", 0))
				queued_b += int(prev.get("bombers", 0))
				queued_c += int(prev.get("carriers", 0))

	if src_avail_f - queued_f < fighters:
		return "not enough fighters"
	if src_avail_b - queued_b < bombers:
		return "not enough bombers"

	# FUT-38 CR-09: validate carrier count + cargo capacity for carrier sends.
	var carriers: int = order.get("carriers", 0)
	if carriers < 0:
		return "negative carrier count"
	if src_avail_c - queued_c < carriers:
		return "not enough carriers"
	if carriers > 0:
		var escort: int = clampi(order.get("escort", 0), 0, fighters)
		var cargo: int = bombers + (fighters - escort)
		if cargo > carriers * ShipTypes.CARRIER_CAPACITY:
			return "over carrier capacity"

	# Target may be a system OR a station; _get_entity_world_pos resolves both (ZERO = unknown).
	if source_id == target_id:
		return "source and target are the same"
	if _game._get_entity_world_pos(target_id) == Vector2.ZERO:
		return "target not found"
	# Note: allied stars are allowed as targets (Phase 4 garrison landing); the shared arrival/
	# combat code resolves enemy/allied station targets the same way it does for systems.

	return ""


func _validate_activate_shield(player_id: int, order: Dictionary) -> String:
	# Endpoints may be systems or stations (entity IDs ≥ STATION_ID_OFFSET). Light check here (own +
	# distinct); batteries / distance / limits are enforced by the shared activation at apply time.
	var a: int = order.get("system_a", -1)
	var b: int = order.get("system_b", -1)
	if a == b:
		return "source and target are the same"
	if _game._get_entity_owner(a) != player_id or _game._get_entity_owner(b) != player_id:
		return "endpoints not owned by you"
	return ""


## Serialize game state for player_id, ensuring system_memory is up to date first.
## The server never calls _update_fog_of_war() (UI function), so memory for human
## players must be refreshed here so that previously-seen-but-now-hidden systems
## are included in the state as "remembered" rather than dropped entirely.
func _state_for(pid: int) -> Dictionary:
	_game.update_system_memory_for_player(pid)
	if _fow_enabled:
		_game.update_blip_memory_for_player(pid)
	var state := GameStateSerializer.serialize_for_player(_game, pid, _fow_enabled)
	state["negotiations"] = _negotiations_for(pid)
	state["alliances"] = _alliances_for(pid)
	# FUT-49 Stufe 3a (protocol v7) — who this player may still approach. The client CANNOT work this out:
	# the personalised alliance shape drops player_a/player_b (AL-30, #56), so it knows its own partners
	# but not theirs, and the join rule turns on the whole bloc. Sending the answer keeps the offer form
	# from either hiding legal partners or offering ones the server will silently reject — the #45 gap,
	# which cost 96% of 534 proposals when it existed on the AI side.
	var eligible: Array = []
	for other in range(_game.players.size()):
		# ⚠ Mirror _handle_alliance_negotiate EXACTLY, is_ai included (AL-02, human-only pacts on this
		# path) — a candidate the guard will reject is the #45 gap rebuilt in the offer form.
		if other == pid or _game.players[other].is_eliminated or _game.players[other].is_ai:
			continue
		if AllianceRules.may_negotiate(pid, other, _game.alliances, _game._active_player_ids(), _game.game_ruleset.blocs, _game.game_allied_victory) \
				and not AllianceRules.bloc_busy(pid, other, _game.alliances, _alliance_negotiations.values()) \
				and not AllianceRules.bloc_busy(other, pid, _game.alliances, _alliance_negotiations.values()):
			eligible.append(other)
	state["alliance_candidates"] = eligible
	# ⚠ ToDo #164 (protocol v12) — how many players each candidate would bind. The client cannot work this
	# out: the personalised alliance shape drops player_a/player_b (AL-30, #56), so a foreign bloc is
	# invisible to it. The LLM has been told this at its own option since AL-73/#128 ("would bind 3
	# players"); the human saw a bare name list and only learned the size once the negotiation was open
	# (`group_total`). Same information, both kinds of player.
	var cand_blocs: Dictionary = {}
	for c in eligible:
		cand_blocs[str(c)] = AllianceRules.required_approvers(pid, int(c), _game.alliances).size()
	state["alliance_candidate_blocs"] = cand_blocs
	# Stufe 3′f/3′g — motions this player is entitled to vote on. Filtered server-side for the same
	# reason as the negotiations: the personalised alliance shape drops player_a/player_b (#56), so a
	# client cannot work out who the voters are.
	var motions: Array = []
	for m in _game.bloc_motions:
		var voters: Array = AllianceRules.motion_approvers(str(m["kind"]), int(m["target"]),
			int(m["proposer"]), _game.alliances)
		if not pid in voters:
			continue
		motions.append({
			"motion_id": str(m["motion_id"]), "kind": str(m["kind"]),
			"target": int(m["target"]), "value": int(m["value"]),
			"proposer": int(m["proposer"]),
			"i_agreed": pid in m["approved_by"],
			"agreed_count": voters.filter(func(v): return v in m["approved_by"]).size(),
			"voters_total": voters.size(),
			"expires_turn": int(m["expires_turn"]),
		})
	state["bloc_motions"] = motions
	return state


# ── Broadcast helpers ──────────────────────────────────────────────────────────

func _broadcast(data: Dictionary) -> void:
	for entry in _players:
		if not entry["disconnected"]:
			_server.send_to_peer(entry["peer_id"], data)


func _send_to_player(player_id: int, data: Dictionary) -> void:
	var entry = _find_player(player_id)
	if entry and not entry["disconnected"]:
		_server.send_to_peer(entry["peer_id"], data)


func _broadcast_lobby_state() -> void:
	var claimed: Dictionary = {}
	for e in _players:
		claimed[e["player_id"]] = {"player_name": e["player_name"]}
	var slots_out: Array = []
	for i in range(_slot_configs.size()):
		var cfg = _slot_configs[i]
		var slot = {"slot": i, "type": cfg["type"], "tactic": cfg.get("tactic", 0),
			"persona": str(cfg.get("persona", ""))}  # LM-81
		if claimed.has(i):
			slot["player_name"] = claimed[i]["player_name"]
			slot["claimed"] = true
		else:
			slot["claimed"] = false
		slots_out.append(slot)
	_broadcast({
		"type": "lobby_state",
		"slots": slots_out,
		"game_code": game_code,
		# LM-87: the SERVER is the only side that talks to the model, so only it can answer this. The
		# client cannot probe for a multiplayer game — its own machine says nothing about the host's.
		"llm_available": ServerLlmStatus.available,
		"game_settings": {
			"galaxy_size":    _galaxy_size,
			"combat_balance": _combat_balance,
			"fow":            _fow_enabled,
			"victory":        _victory_condition,
			"slow_mode":              _slow_mode,
			"slow_turn_hour":         _slow_turn_hour,
			"slow_ai_takeover_hours": int(_slow_ai_takeover_sec / 3600.0),
		},
	})


# ── Utilities ──────────────────────────────────────────────────────────────────

func _find_player(player_id: int) -> Variant:
	for entry in _players:
		if entry["player_id"] == player_id:
			return entry
	return null


func _peer_id_to_player_id(peer_id: int) -> int:
	for entry in _players:
		if entry["peer_id"] == peer_id:
			return entry["player_id"]
	return -1


func _get_submitted_player_ids() -> Array:
	var result: Array = []
	for entry in _players:
		if entry["orders_submitted"]:
			result.append(entry["player_id"])
	return result


func _get_missing_player_ids() -> Array:
	var result: Array = []
	for entry in _players:
		# Include connected players and disconnected players still in their
		# reconnect window — both are blocking turn resolution.
		if not entry["is_ai"] and not entry.get("ai_permanent", false) and not entry["orders_submitted"]:
			result.append(entry["player_id"])
	return result


## Returns true if pid_a and pid_b are currently in an active alliance.
func _are_allied_gs(pid_a: int, pid_b: int) -> bool:
	if _game == null:
		return false
	for al in _game.alliances:
		# AL-23a (#60): an alliance under notice still binds — no combat between the two, allied
		# garrison keeps landing — until it actually dissolves.
		var st: String = str(al.get("status", ""))
		if st != "active" and st != "terminating":
			continue
		var a: int = al.get("player_a", -1)
		var b: int = al.get("player_b", -1)
		if (a == pid_a and b == pid_b) or (a == pid_b and b == pid_a):
			return true
	return false


func _find_system(system_id: int) -> StarSystem:
	if _game == null:
		return null
	for sys in _game.systems:
		if sys.system_id == system_id:
			return sys
	return null


func _generate_token() -> String:
	var bytes = PackedByteArray()
	for i in range(16):
		bytes.append(randi() % 256)
	return bytes.hex_encode()


## Returns player_name unchanged if unique, otherwise appends " 2", " 3", … until unique.
## #59: `exclude_player_id` is the slot whose name is about to be REPLACED. Without it, reclaiming a
## slot compared the incoming name against a list that still contained that very slot's current name,
## so rejoining under the name you already had collided with yourself and came back suffixed —
## "Player 2" turned into "Player 2 2", and each further round of takeover/reclaim could add another.
func _unique_player_name(base_name: String, exclude_player_id: int = -1) -> String:
	var existing: Array = []
	for e in _players:
		if e["player_id"] == exclude_player_id:
			continue
		existing.append(e["player_name"])
	if not (base_name in existing):
		return base_name
	var suffix = 2
	while ("%s %d" % [base_name, suffix]) in existing:
		suffix += 1
	return "%s %d" % [base_name, suffix]


## Called when a disconnected player's reconnect window expires.
## Permanently assigns AI control to that slot.
func _on_reconnect_timeout(player_id: int) -> void:
	var entry = _find_player(player_id)
	if entry == null:
		return
	entry["ai_permanent"] = true
	_broadcast({"type": "player_ai_takeover", "player_id": player_id})
	print("GameSession %s: reconnect timeout for player %d — AI permanent takeover" % [game_code, player_id])
	# Discard any accumulated combat reports — the slot is now permanently AI.
	_reconnect_combat_reports.erase(player_id)
	# Now that AI has permanently taken over, auto-submit empty orders so the
	# turn can proceed (AI decisions are applied in _resolve_turn step 3).
	if state == SessionState.IN_PROGRESS and not entry["orders_submitted"]:
		_pending_orders[player_id] = {"orders": []}
		entry["orders_submitted"] = true
	_try_resolve_turn()
	_check_abandon()


## Called when a connected player fails to submit their turn within _inactivity_timeout_sec.
## Sends an error, kicks the WebSocket connection, and assigns AI permanently.
func _on_inactivity_timeout(player_id: int) -> void:
	var entry = _find_player(player_id)
	if entry == null or entry.get("ai_permanent", false):
		return
	print("GameSession %s: inactivity timeout for player %d — kicking and AI takeover" % [game_code, player_id])
	# Notify the player before closing the connection
	_send_to_player(player_id, {"type": "error", "message": "kicked for inactivity"})
	# Kick: forcefully close the WebSocket connection
	_server.kick_peer(entry["peer_id"])
	# Mark permanently as AI and disconnected
	entry["ai_permanent"] = true
	entry["disconnected"] = true
	# Broadcast disconnect and permanent takeover to remaining players
	_broadcast({
		"type": "player_disconnected",
		"player_id": player_id,
		"reconnect_timeout": 0.0,
	})
	_broadcast({"type": "player_ai_takeover", "player_id": player_id})
	# Auto-submit empty orders so the turn is not blocked
	if state == SessionState.IN_PROGRESS and not entry["orders_submitted"]:
		_pending_orders[player_id] = {"orders": []}
		entry["orders_submitted"] = true
	_try_resolve_turn()
	_check_abandon()


## (Re)start inactivity timers for all connected, unsubmitted human players.
## Called at game start and after each turn's results are distributed.
func _start_inactivity_timers() -> void:
	if _inactivity_timeout_sec <= 0.0:
		return
	for entry in _players:
		if not entry["is_ai"] and not entry["disconnected"] and not entry.get("ai_permanent", false) and not entry["orders_submitted"]:
			_inactivity_timers[entry["player_id"]] = _inactivity_timeout_sec


## True while at least one human slot holds a live connection. A slot the AI took over permanently is
## not a human any more. Shared by _check_abandon and the round-start AI gathering gate (MP-77a).
func _any_human_connected() -> bool:
	return _players.any(func(e):
		return not e["is_ai"] and not e.get("ai_permanent", false) and not e["disconnected"]
	)


## Start the abandon timer if no human player is currently connected.
## Disconnected players do not count — the game freezes and waits for reconnect.
## FUT-28: In slow mode the game never abandons — it continues indefinitely with AI.
func _check_abandon() -> void:
	if _slow_mode:
		return
	if _abandon_timer >= 0.0:
		return  # already counting down
	if not _any_human_connected():
		_abandon_timer = _abandon_timeout_sec
		print("GameSession %s: no humans connected, abandon timer started (%.0fs)" % [game_code, _abandon_timeout_sec])


# ── FUT-01 Phase 2: Server-side save / resume ──────────────────────────────────

func _build_chat_delivered_dict() -> Dictionary:
	var result := {}
	for entry in _players:
		result[str(entry["player_id"])] = entry.get("last_chat_seq", -1)
	return result


## Persist full game state to user://mp_saves/<game_code>.json.
## Called after every resolved turn and before abandon tear-down.
func _save_mp_game() -> void:
	if _game == null:
		return
	var tokens: Dictionary = {}
	for entry in _players:
		tokens[str(entry["player_id"])] = entry["token"]
	var envelope = {
		"save_version": ShipTypes.SAVE_VERSION,
		"game_version": ShipTypes.GAME_VERSION,
		"timestamp": int(Time.get_unix_time_from_system()),
		"slot_name": "%s – Turn %d" % [game_code, _game.current_turn],
		"mp_player_tokens": tokens,
		"game_settings": {
			"galaxy_size":    _galaxy_size,
			"combat_balance": _combat_balance,
			"fow":            _fow_enabled,
			"victory":        _victory_condition,
			"public":         _public,
			"slow_mode":              _slow_mode,
			"slow_turn_hour":         _slow_turn_hour,
			"slow_ai_takeover_hours": int(_slow_ai_takeover_sec / 3600.0),
		},
		"turn_deadline_unix": _turn_deadline_unix,
		"reconnect_combat_reports": _reconnect_combat_reports,
		"chat_history": _chat_history,
		"chat_msg_seq": _chat_msg_seq,
		"chat_delivered": _build_chat_delivered_dict(),
		"alliance_negotiations": _alliance_negotiations,
		"alliance_next_neg_seq": _next_neg_seq,
		"alliance_next_seq": _next_alliance_seq,
		"alliances": _game.alliances if _game != null else [],
		"state": GameStateSerializer.serialize(_game),
	}
	DirAccess.make_dir_recursive_absolute("user://mp_saves")
	var path = "user://mp_saves/%s.json" % game_code
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("GameSession._save_mp_game: could not write %s" % path)
		return
	f.store_string(JSON.stringify(envelope, "\t"))
	if DEBUG_SESSION:
		print("[Session %s] saved to %s (turn %d)" % [game_code, path, _game.current_turn])


## Same JSON float/int hazard as the alliances restore: `player_a`/`player_b`/`approved_by` etc.
## come back as floats after a save round-trip, which silently breaks `in`/`.has()` checks against
## them even though `==` comparisons still work (see resume_from_save's alliances loop for the
## measured evidence). Normalises every id-typed field a negotiation dict carries.
func _normalized_neg(neg: Dictionary) -> Dictionary:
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
	return n


## Restore a session from a save envelope (already version-checked by ServerMain).
## Populates _game, _players (all disconnected), _slot_configs, and _max_players.
## Returns true on success.
func resume_from_save(envelope: Dictionary) -> bool:
	var migrated = SaveMigrator.migrate(envelope)
	if migrated.is_empty():
		push_error("GameSession.resume_from_save: migration failed for %s" % game_code)
		return false

	var saved_state: Dictionary = migrated["state"]
	var tokens: Dictionary = envelope.get("mp_player_tokens", {})
	_save_timestamp = float(envelope.get("timestamp", 0))

	var gs = envelope.get("game_settings", {})
	_galaxy_size       = gs.get("galaxy_size", "medium")
	_combat_balance    = gs.get("combat_balance", "standard")
	_fow_enabled       = gs.get("fow", true)
	_victory_condition = gs.get("victory", "conquest")
	_public            = gs.get("public", false)
	_slow_mode              = gs.get("slow_mode", false)
	_slow_turn_hour         = int(gs.get("slow_turn_hour", ShipTypes.SLOW_TURN_HOUR_DEFAULT))
	_slow_ai_takeover_sec   = float(gs.get("slow_ai_takeover_hours", ShipTypes.SLOW_AI_TAKEOVER_HOURS_DEFAULT)) * 3600.0
	_turn_deadline_unix     = float(envelope.get("turn_deadline_unix", 0.0))
	# Restore pending combat reports for disconnected players
	var saved_reports = envelope.get("reconnect_combat_reports", {})
	_reconnect_combat_reports.clear()
	for pid_str in saved_reports:
		var reports_arr = saved_reports[pid_str]
		if not (reports_arr is Array) or reports_arr.is_empty():
			continue
		# Backwards-compat: old saves stored a flat Array of report dicts.
		# New format is Array[Array] (one inner Array per turn).
		if reports_arr[0] is Dictionary:
			_reconnect_combat_reports[int(pid_str)] = [reports_arr]
		else:
			_reconnect_combat_reports[int(pid_str)] = reports_arr
	# Restore chat history
	_chat_history.clear()
	for entry in envelope.get("chat_history", []):
		if entry is Dictionary:
			_chat_history.append(entry)
	_chat_msg_seq = envelope.get("chat_msg_seq", _chat_history.size())
	var _chat_delivered_saved: Dictionary = envelope.get("chat_delivered", {})
	# Restore alliance state (FUT-29)
	_alliance_negotiations.clear()
	for neg_id in envelope.get("alliance_negotiations", {}):
		_alliance_negotiations[neg_id] = _normalized_neg(envelope["alliance_negotiations"][neg_id])
	_next_neg_seq = int(envelope.get("alliance_next_neg_seq", 0))
	_next_alliance_seq = int(envelope.get("alliance_next_seq", 0))
	# If the deadline passed during a server restart, recalculate for the next slot
	if _slow_mode and _turn_deadline_unix > 0.0 and Time.get_unix_time_from_system() >= _turn_deadline_unix:
		_turn_deadline_unix = _calculate_next_deadline()

	# Rebuild _players — all disconnected, marked for first-connect detection
	_players.clear()
	for pid_str in tokens:
		var pid: int = int(pid_str)
		if pid >= saved_state["players"].size():
			continue
		var p: Dictionary = saved_state["players"][pid]
		if p.get("is_ai", false):
			continue  # AI slots have no human peer
		_players.append({
			"peer_id": -1,
			"player_id": pid,
			"player_name": p.get("player_name", "Player %d" % (pid + 1)),
			"token": tokens[pid_str],
			"is_ai": false,
			"disconnected": true,
			"orders_submitted": false,
			"ever_connected": false,  # Triggers game_started on first reconnect
			"last_chat_seq": int(_chat_delivered_saved.get(pid_str, -1)),
		})

	_max_players = saved_state["players"].size()

	# Rebuild slot configs from saved player list
	_slot_configs.clear()
	for p in saved_state["players"]:
		if p.get("is_ai", false):
			# LM-81: keep the LLM persona across a server restart (Player.to_dict persists it, SV-13a).
			_slot_configs.append({"type": "ai", "tactic": p.get("ai_tactic", Player.AiTactic.BALANCED),
				"persona": str(p.get("llm_persona", ""))})
		else:
			_slot_configs.append({"type": "human", "tactic": Player.AiTactic.NONE})

	# Instantiate and restore the game world
	var scene = load("res://scenes/main.tscn")
	_game = scene.instantiate()
	_game.player_count = _max_players
	var _bal_map = {"aggressive": 1.0, "standard": Combat.DEFENDER_BONUS, "defensive": 2.0}
	_game.game_defender_bonus           = _bal_map.get(_combat_balance, Combat.DEFENDER_BONUS)
	_game.game_fow_enabled              = _fow_enabled
	_game.game_victory_condition        = _victory_condition
	_game.game_rebels_enabled           = _rebels_enabled
	_game.game_marauders_enabled          = _marauders_enabled
	_game.game_contested_enabled = _contested_enabled
	_game.game_allied_victory = _allied_victory  # FUT-44
	# FUT-45 MP: optional modules → _finalize_ruleset (in _start_game) builds game_ruleset from these.
	_game.game_diplomacy_enabled = _diplomacy_enabled
	_game.game_stations_enabled = _stations_enabled
	_game.game_shields_enabled = _shields_enabled
	_game.game_raid_enabled = _raid_enabled
	_game.game_patrols_enabled = _patrols_enabled
	_game.game_intercept_enabled = _intercept_enabled
	_game.game_carriers_enabled = _carriers_enabled
	_game.server_mode = true
	add_child(_game)
	_game.game_over.connect(_on_game_over)
	_game._start_game_from_state(saved_state)
	# FUT-29: restore alliance array from envelope (separate from game state serializer)
	_game.alliances.clear()
	for al in envelope.get("alliances", []):
		if al is Dictionary:
			var _al: Dictionary = (al as Dictionary).duplicate()
			# JSON.parse_string turns every number into a float. Dictionary key lookups (e.g.
			# allied_ids.has(sys.owner_id) in game_state_serializer/update_system_memory_for_player)
			# treat int and float as DIFFERENT keys even when numerically equal — {1.0:true}.has(1) is
			# false — so an un-normalised player_a/player_b silently breaks shared vision after a
			# resume (the == comparisons used elsewhere still work fine, masking this for a long time).
			for _k in ["player_a", "player_b", "formed_turn", "notice_rounds", "expires_turn",
					"terminated_by", "termination_turn"]:
				if _al.has(_k):
					_al[_k] = int(_al[_k])
			_game.alliances.append(_al)

	state = SessionState.IN_PROGRESS
	_resumed_from_save = true

	# #46: a save is always written right after a round fully resolved (_save_mp_game in
	# _resolve_turn), so resuming lands exactly at a round-start boundary — kick off gathering here too.
	# MP-77a: at this point NO human has reconnected yet (both callers — the startup restore and
	# _handle_load_game — resume first and let the client reconnect after), so this call only ARMS the
	# gathering; it actually starts on the first reconnect. Without that, restoring N saved games at
	# server startup fired N LLM turns at once for games nobody was playing.
	_start_ai_gathering()

	# Start abandon timer immediately — players must reconnect within the window
	_check_abandon()

	print("GameSession %s: resumed from save (turn %d, %d human players)" % [
		game_code, _game.current_turn, _players.size()])
	return true
