class_name LlmAiController
extends Node

## FUT-37 — LLM-backed AI player (Phase 2 hybrid; diplomacy deferred).
##
## Node (owns an HTTPRequest) that mirrors AiController.execute_turn's contract but resolves the turn
## by asking a local llama.cpp model (:8001). The model SELECTS among engine-generated legal options
## (LlmPromptBuilder); the engine builds the actual orders (amounts/garrisons) — "LLM decides, engine
## executes". Any failure (timeout / bad JSON / illegal ids) falls back to the heuristic AiController
## for that turn, so a turn is never lost or illegal.
##
## v1 = single-stage end-to-end PoC (one call → orders). The two-stage doctrine→selection flow
## (FUT-37 §10.1) layers on top once this loop is proven against a live model.

var persona_key: String = LlmConfig.DEFAULT_PERSONA
var _http: HTTPRequest


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = LlmConfig.REQUEST_TIMEOUT_SEC
	_http.body_size_limit = -1  # no cap on the response body (long reasoning + JSON)
	add_child(_http)


## Async turn resolution — same inputs as AiController.execute_turn, same output dict.
func execute_turn_async(player_id: int, tactic: int, p_systems: Array, fleets: Array,
		p_system_memory: Dictionary, p_shield_lines: Array = [], p_shield_activations: Array = [],
		p_stations: Array = [], p_ai_state: Dictionary = {}, p_combat_reports: Array = [],
		p_current_turn: int = 0, p_alliances: Array = [], p_negotiations: Array = [],
		p_players_info: Array = [], p_contested_ids: Array = [],
		p_next_contested_rotation_turn: int = 0) -> Dictionary:

	var state: Dictionary = AiController._build_state(player_id, tactic, p_systems, fleets,
		p_system_memory, p_shield_lines, p_shield_activations, p_stations, p_ai_state,
		p_combat_reports, p_current_turn, p_alliances, p_negotiations, p_players_info)
	state["contested_ids"] = p_contested_ids
	state["next_contested_rotation_turn"] = p_next_contested_rotation_turn

	var messages := [
		{"role": "system", "content": LlmPromptBuilder.system_prompt(persona_key)},
		{"role": "user", "content": LlmPromptBuilder.world_state(state) + "\n\n"
			+ LlmPromptBuilder.action_options(state)
			+ "\n\nDecide this turn. Output ONLY the Stage 2 orders JSON."},
	]
	_log("turn %d player %d [%s]" % [p_current_turn, player_id, persona_key], messages, "")
	var content: String = await _chat(messages)
	_log("turn %d player %d RESPONSE" % [p_current_turn, player_id], [],
		content if not content.is_empty() else "(empty / request failed)")
	if content.is_empty():
		push_warning("LlmAiController: no/invalid response — heuristic fallback this turn.")
		return _fallback(player_id, tactic, p_systems, fleets, p_system_memory, p_shield_lines,
			p_shield_activations, p_stations, p_ai_state, p_combat_reports, p_current_turn,
			p_alliances, p_negotiations, p_players_info, p_contested_ids, p_next_contested_rotation_turn)

	var orders = _map_orders(content, state)
	if orders == null:
		push_warning("LlmAiController: unparseable orders — heuristic fallback this turn.")
		return _fallback(player_id, tactic, p_systems, fleets, p_system_memory, p_shield_lines,
			p_shield_activations, p_stations, p_ai_state, p_combat_reports, p_current_turn,
			p_alliances, p_negotiations, p_players_info, p_contested_ids, p_next_contested_rotation_turn)
	return orders


## POST the chat request; return the assistant message content, or "" on any failure.
func _chat(messages: Array) -> String:
	var body := JSON.stringify({
		"model": LlmConfig.MODEL,
		"messages": messages,
		"temperature": LlmConfig.TEMPERATURE,
		"max_tokens": LlmConfig.MAX_TOKENS,
		"response_format": {"type": "json_object"},
		"cache_prompt": true,
	})
	var err := _http.request(LlmConfig.ENDPOINT, ["Content-Type: application/json"],
		HTTPClient.METHOD_POST, body)
	if err != OK:
		return ""
	var res: Array = await _http.request_completed  # [result, code, headers, body]
	if int(res[1]) != 200:
		return ""
	var parsed = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("choices"):
		return ""
	var choices = parsed["choices"]
	if typeof(choices) != TYPE_ARRAY or choices.is_empty():
		return ""
	return str(choices[0].get("message", {}).get("content", ""))


## Map the model's order JSON onto the engine order contract, validating every id against the
## FoW state. The engine (_build_fleet_order) decides amounts. Returns null if the JSON is unusable.
func _map_orders(content: String, state: Dictionary):
	var json_str := _extract_json(content)
	if json_str.is_empty():
		return null
	var data = JSON.parse_string(json_str)
	if typeof(data) != TYPE_DICTIONARY:
		return null

	# Index owned systems by id; collect legal ATTACKABLE targets (known, not self, not ally).
	var owned_by_id: Dictionary = {}
	for sys in state.get("owned_systems", []):
		owned_by_id[sys.system_id] = sys
	var pid: int = state.get("player_id", -1)
	var ally_ids: Array = AiController._get_ally_ids(pid, state.get("alliances", []))
	var attackable: Dictionary = {}
	for k in state.get("known_systems", []):
		var o: int = int(k.get("owner_id", -1))
		if o != pid and not (o in ally_ids):
			attackable[int(k.get("system_id", -1))] = true

	var fleet_orders: Array = []
	var seen_sources: Dictionary = {}  # one fleet per source system this turn

	# Attacks: may carry bombers and/or be a raid (hit-and-run).
	for mv in data.get("attacks", []):
		if typeof(mv) != TYPE_DICTIONARY:
			continue
		var from_id: int = int(mv.get("from", -1))
		var to_id: int = int(mv.get("to", -1))
		if not owned_by_id.has(from_id) or seen_sources.has(from_id) or not attackable.has(to_id):
			continue
		var bf: float = 1.0 if bool(mv.get("bombers", false)) else 0.0
		var order: Dictionary = AiController._build_fleet_order(owned_by_id[from_id], to_id, 0.75, bf, 4)
		if not order.is_empty():
			if bool(mv.get("raid", false)):
				order["raid"] = true
			fleet_orders.append(order)
			seen_sources[from_id] = true

	# Expansions: fighters only, into reachable neutral/enemy targets.
	for mv in data.get("expansions", []):
		if typeof(mv) != TYPE_DICTIONARY:
			continue
		var from_id: int = int(mv.get("from", -1))
		var to_id: int = int(mv.get("to", -1))
		if not owned_by_id.has(from_id) or seen_sources.has(from_id) or not attackable.has(to_id):
			continue
		var order: Dictionary = AiController._build_fleet_order(owned_by_id[from_id], to_id, 0.75, 0.0, 4)
		if not order.is_empty():
			fleet_orders.append(order)
			seen_sources[from_id] = true

	# Reinforce: move fighters between your OWN systems (lower garrison, no bombers).
	for mv in data.get("reinforce", []):
		if typeof(mv) != TYPE_DICTIONARY:
			continue
		var from_id: int = int(mv.get("from", -1))
		var to_id: int = int(mv.get("to", -1))
		if not owned_by_id.has(from_id) or seen_sources.has(from_id):
			continue
		if not owned_by_id.has(to_id) or to_id == from_id:
			continue
		var order: Dictionary = AiController._build_fleet_order(owned_by_id[from_id], to_id, 0.75, 0.0, 2)
		if not order.is_empty():
			fleet_orders.append(order)
			seen_sources[from_id] = true

	var production_changes: Array = []
	for pc in data.get("production", []):
		if typeof(pc) != TYPE_DICTIONARY:
			continue
		var sid: int = int(pc.get("system", -1))
		if not owned_by_id.has(sid):
			continue
		var mode = _mode_from_string(str(pc.get("mode", "")))
		if mode >= 0:
			production_changes.append({"system_id": sid, "mode": mode})

	# Persist for next-turn FoW delta + carry persona; doctrine persistence comes with stage 1.
	var ai_state: Dictionary = state.get("new_ai_state", {})
	ai_state["prev_system_memory"] = state.get("player_mem", {}).duplicate(true)
	ai_state["llm_persona"] = persona_key

	return {
		"production_changes": production_changes,
		"fleet_orders": fleet_orders,
		"station_actions": [],
		"patrol_orders": [],
		"intercept_orders": [],
		"ai_state": ai_state,
		"diplomacy_actions": [],
	}


## Append the prompt/response to the log file (full content) + a short console marker.
static var _log_path_announced := false
func _log(header: String, messages: Array, response: String) -> void:
	if not LlmConfig.LOG_PROMPTS:
		return
	var body := "\n===== %s @ %s =====\n" % [header, Time.get_datetime_string_from_system()]
	for m in messages:
		body += "[%s]\n%s\n" % [m.get("role", "?"), m.get("content", "")]
	if not response.is_empty():
		body += response + "\n"
	var f := FileAccess.open(LlmConfig.LOG_PATH, FileAccess.READ_WRITE if FileAccess.file_exists(LlmConfig.LOG_PATH) else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_string(body)
		f.close()
	if not _log_path_announced:
		_log_path_announced = true
		print("[LLM] logging prompts/responses to: ", ProjectSettings.globalize_path(LlmConfig.LOG_PATH))
	print("[LLM] ", header, response.substr(0, 80) if not response.is_empty() else "")


## Extract the first balanced {...} JSON object from a model response that may also contain
## reasoning text (Qwen <think>…</think>), markdown fences, or trailing commentary. Returns "" if none.
func _extract_json(content: String) -> String:
	var t := content
	# Strip <think>…</think> reasoning blocks (their braces would confuse the scan).
	while true:
		var ts := t.find("<think>")
		if ts == -1:
			break
		var te := t.find("</think>", ts)
		if te == -1:
			break  # unterminated think → leave as-is; the brace scan finds the first JSON object
		t = t.substr(0, ts) + t.substr(te + 8)
	# Scan for the first balanced top-level object (string-aware).
	var start := t.find("{")
	if start == -1:
		return ""
	var depth := 0
	var in_str := false
	var esc := false
	for i in range(start, t.length()):
		var ch := t[i]
		if in_str:
			if esc:
				esc = false
			elif ch == "\\":
				esc = true
			elif ch == "\"":
				in_str = false
		elif ch == "\"":
			in_str = true
		elif ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
			if depth == 0:
				return t.substr(start, i - start + 1)
	return ""  # unbalanced / truncated


func _mode_from_string(m: String) -> int:
	match m.to_lower():
		"fighters": return StarSystem.ProductionMode.FIGHTERS
		"bombers": return StarSystem.ProductionMode.BOMBERS
		"upgrade": return StarSystem.ProductionMode.UPGRADE
		"battery": return StarSystem.ProductionMode.BATTERY_BUILD
	return -1


func _fallback(player_id: int, tactic: int, p_systems: Array, fleets: Array,
		p_system_memory: Dictionary, p_shield_lines: Array, p_shield_activations: Array,
		p_stations: Array, p_ai_state: Dictionary, p_combat_reports: Array, p_current_turn: int,
		p_alliances: Array, p_negotiations: Array, p_players_info: Array, p_contested_ids: Array,
		p_next_contested_rotation_turn: int) -> Dictionary:
	# BALANCED is a sane heuristic stand-in for an LLM player's tactic slot.
	return AiController.execute_turn(player_id, Player.AiTactic.BALANCED, p_systems, fleets,
		p_system_memory, p_shield_lines, p_shield_activations, p_stations, p_ai_state,
		p_combat_reports, p_current_turn, p_alliances, p_negotiations, p_players_info,
		p_contested_ids, p_next_contested_rotation_turn)
