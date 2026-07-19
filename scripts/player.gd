class_name Player
extends RefCounted

## Represents a player in the game

enum AiTactic { NONE, RANDOM, RUSH, FORTRESS, ECONOMY, BALANCED, BOMBER, LLM }

var id: int
var player_name: String
var color: Color
var is_eliminated: bool = false
var is_ai: bool = false
var ai_tactic: AiTactic = AiTactic.NONE
var home_system_id: int = -1
var ai_state: Dictionary = {}
var llm_persona: String = ""  # FUT-37: persona key for AiTactic.LLM players ("" → LlmConfig default)

# Player colors for up to 4 players
const PLAYER_COLORS = [
	Color(0.2, 0.6, 1.0),   # Blue - Player 1
	Color(1.0, 0.3, 0.3),   # Red - Player 2
	Color(0.3, 1.0, 0.3),   # Green - Player 3
	Color(1.0, 1.0, 0.3),   # Yellow - Player 4
]

const NEUTRAL_COLOR = Color(0.5, 0.5, 0.5)  # Gray for neutral systems
const REBEL_COLOR = Color(1.0, 0.5, 0.1)   # Orange for rebel systems
const MARAUDER_COLOR = Color(0.8, 0.2, 0.8)  # Purple for marauders (FUT-34)


const TACTIC_NAMES = {
	AiTactic.NONE: "",
	AiTactic.RANDOM: "Random",
	AiTactic.RUSH: "Rush",
	AiTactic.FORTRESS: "Fortress",
	AiTactic.ECONOMY: "Economy",
	AiTactic.BALANCED: "Balanced",
	AiTactic.BOMBER: "Bomber",
	AiTactic.LLM: "LLM",
}

# Default auto-assignment pool (RANDOM / sim default) — kept FFA-balanced WITHOUT Bomber:
# a dedicated Bomber AI spoils 4-way games (drags them to timeout, see FUT-40 C). Bomber is a
# strong duelist and remains fully playable, but only when explicitly selected — not auto-assigned.
const CONCRETE_TACTICS = [AiTactic.RUSH, AiTactic.FORTRESS, AiTactic.ECONOMY, AiTactic.BALANCED]
# Manually-selectable tactics (lobby/setup dropdowns) — superset including Bomber and the LLM player.
# LLM is human-facing only (live games) — never auto-assigned and excluded from the simulation harness.
const SELECTABLE_TACTICS = [AiTactic.RUSH, AiTactic.FORTRESS, AiTactic.ECONOMY, AiTactic.BALANCED, AiTactic.BOMBER, AiTactic.LLM]


func _init(player_id: int, name: String = "", p_is_ai: bool = false, p_ai_tactic: AiTactic = AiTactic.NONE) -> void:
	id = player_id
	is_ai = p_is_ai
	# Resolve RANDOM to a concrete tactic
	if p_ai_tactic == AiTactic.RANDOM:
		ai_tactic = CONCRETE_TACTICS.pick_random()
	else:
		ai_tactic = p_ai_tactic
	if name != "":
		player_name = name
	elif is_ai:
		player_name = "AI %d (%s)" % [player_id + 1, TACTIC_NAMES[ai_tactic]]
	else:
		player_name = UiStrings.t("player_default_name") % (player_id + 1)
	if player_id >= 0 and player_id < PLAYER_COLORS.size():
		color = PLAYER_COLORS[player_id]
	else:
		color = NEUTRAL_COLOR


## FUT-37: give an LLM AI a persona-flavored display NAME (e.g. "Warlord", "Opportunist") so humans face a
## character, not "AI 3 (LLM)". _init runs BEFORE llm_persona is assigned (main/game_session set it after
## construction), so the caller re-applies this once the persona is known. No-op for non-LLM / persona-less
## players. Callers disambiguate duplicate personas (see main._init_game).
func apply_persona_name() -> void:
	if ai_tactic == AiTactic.LLM and not llm_persona.strip_edges().is_empty():
		player_name = llm_persona.capitalize()


static func get_neutral_color() -> Color:
	return NEUTRAL_COLOR


static func get_rebel_color() -> Color:
	return REBEL_COLOR


static func get_player_color(player_id: int) -> Color:
	if player_id == ShipTypes.MARAUDER_OWNER_ID:
		return MARAUDER_COLOR
	if player_id >= 0 and player_id < PLAYER_COLORS.size():
		return PLAYER_COLORS[player_id]
	return NEUTRAL_COLOR


func to_dict() -> Dictionary:
	return {
		"id": id,
		"player_name": player_name,
		"is_ai": is_ai,
		"ai_tactic": int(ai_tactic),
		"home_system_id": home_system_id,
		"is_eliminated": is_eliminated,
		"ai_state": ai_state.duplicate(true),
		"llm_persona": llm_persona,  # FUT-37: persist persona so an LLM keeps its character across save/load
	}


## Reconstruct a Player from a Dictionary (tactic already concrete, no re-randomization)
static func from_dict(d: Dictionary) -> Player:
	var p = Player.new(d["id"], d["player_name"], d["is_ai"], d["ai_tactic"] as AiTactic)
	p.home_system_id = d["home_system_id"]
	p.is_eliminated = d["is_eliminated"]
	p.ai_state = d.get("ai_state", {})
	p.llm_persona = d.get("llm_persona", "")  # FUT-37: restore persona (empty for non-LLM / old saves)
	return p
