class_name LlmPromptBuilder
extends RefCounted

## FUT-37 — State→Prompt serializer for the LLM AI player.
##
## Produces the three prompt building blocks (see FUT-37-LLM-KI-PLANUNG.md §10):
##   1. rules_digest()    — CONSTANT mechanic digest + role + output schema (the KV-cached prefix;
##                          must be byte-identical every call → no per-turn values here).
##   2. world_state()     — FoW-filtered world digest (per-turn volatile).
##   3. action_options()  — engine-generated LEGAL candidate actions with metrics (per-turn volatile).
##
## The serializer consumes the same `state` Dictionary that AiController._build_state produces
## (owned_systems = StarSystem-like objects, known_systems = FoW dicts with "?" for unknowns).
## Geometry/strength are pre-computed here so the model only SELECTS, never invents numbers (§10.3).

const _MAX_DIST: float = 250.0  # UniverseGenerator.MAX_SYSTEM_DISTANCE (in-range threshold)
const _SEND_RESERVE: int = 2    # fighters kept when reporting "surplus available to send"


## Full system message: [shared rules digest + schema] then [per-player persona suffix].
## Ordering matters for KV-cache reuse — the big rules block is byte-identical across all LLM
## players/turns (cached); only the short persona tail differs per player (FUT-37 §10.2).
static func system_prompt(persona_key: String = LlmConfig.DEFAULT_PERSONA) -> String:
	var base := rules_digest() + "\n\n" + output_schema()
	var persona := LlmConfig.persona_text(persona_key)
	if persona.is_empty():
		return base
	return base + "\n\n== YOUR PERSONA ==\n" + persona


## ── 1. Constant prefix (rules + role + schema) ─────────────────────────────────
## Pure compile-time constants only — identical every call so llama.cpp reuses the KV cache.
static func rules_digest() -> String:
	var s := ShipTypes
	var lines: Array[String] = []
	lines.append("You are an AI commander in the turn-based 2D space-strategy game Weltraumschlacht.")
	lines.append("You command one empire. Goal: win by controlling >= 60% of all production (dom60).")
	lines.append("")
	lines.append("== RULES (fixed) ==")
	lines.append("UNITS:")
	lines.append("- Fighter: attack %.1f, defense %.1f, speed %d px/turn." % [s.FIGHTER_ATTACK, s.FIGHTER_DEFENSE, int(s.FIGHTER_SPEED)])
	lines.append("- Bomber: attack %.1f, defense %.1f, speed %d px/turn; damages enemy production and destroys batteries; immune to travel-morale loss; produced at half rate." % [s.BOMBER_ATTACK, s.BOMBER_DEFENSE, int(s.BOMBER_SPEED)])
	lines.append("COMBAT:")
	lines.append("- Defenders are %.1fx more effective (defender bonus). To take a system, attacking force must clearly exceed defense x%.1f." % [Combat.DEFENDER_BONUS, Combat.DEFENDER_BONUS])
	lines.append("- Batteries fire before ship combat (%d dmg/round, half vs bombers; max %d per system); they lose effectiveness against successive attack waves the same turn." % [int(s.BATTERY_DAMAGE_PER_ROUND), s.MAX_BATTERIES])
	lines.append("- Fighter morale decays after %d travel turns (-%d%%/turn, floor %d%%); attack over long distance is weaker. Bombers are immune." % [s.FIGHTER_MORALE_THRESHOLD, int(s.FIGHTER_MORALE_PENALTY * 100), int(s.FIGHTER_MORALE_MIN * 100)])
	lines.append("PRODUCTION (each owned system, per turn): make Fighters, make Bombers, UPGRADE rate (max %d), or build a Battery. Conquering a system drops its rate by %d." % [s.MAX_PRODUCTION_RATE, s.CONQUEST_PRODUCTION_LOSS])
	lines.append("STRATEGY: shield lines (between battery systems) and stations extend defense; dominating too much risks rebellions; late-game raiders attack; contested systems are high-value objectives.")
	lines.append("FOG OF WAR: you only know scouted systems; unknown garrisons show as \"?\". Do not assume hidden information.")
	lines.append("")
	lines.append("== HOW YOU PLAY ==")
	lines.append("You set high-level strategy; the engine executes the mechanical details (routing, garrisons).")
	lines.append("You choose only among the LEGAL options the engine offers — never invent system ids, distances or counts.")
	return "\n".join(lines)


## Output schema description — also part of the constant prefix.
static func output_schema() -> String:
	return """== OUTPUT (strict JSON) ==
Stage 1 (direction): {"posture": "expand"|"attack"|"consolidate"|"defend", "primary_target_owner": <player_id or -1>, "production_stance": "fighters"|"bombers"|"upgrade"|"batteries", "reason": "<short>"}
Stage 2 (orders): {"attacks": [{"from": <sys_id>, "to": <sys_id>}], "expansions": [{"from": <sys_id>, "to": <sys_id>}], "production": [{"system": <sys_id>, "mode": "fighters"|"bombers"|"upgrade"|"battery"}]}
Use only ids from the provided options. Omit empty arrays."""


## ── 2. FoW world-state digest (per-turn) ───────────────────────────────────────
static func world_state(state: Dictionary) -> String:
	var pid: int = state.get("player_id", -1)
	var turn: int = state.get("current_turn", 0)
	var lines: Array[String] = []
	lines.append("== STATE turn %d (you are player %d) ==" % [turn, pid])
	var dom: float = state.get("own_dominance", -1.0)
	if dom >= 0.0:
		lines.append("Your dominance: %.2f (1.0 = average; rebellion risk grows above ~1.3)." % dom)

	var owned: Array = state.get("owned_systems", [])
	lines.append("YOUR SYSTEMS (%d):" % owned.size())
	for sys in owned:
		var mode := _prod_mode_name(sys)
		var extra := ""
		if sys.battery_count > 0:
			extra += " bat%d" % sys.battery_count
		if sys.is_rebel:
			extra += " REBEL"
		lines.append("  S%d: F%d B%d prod%d/%s%s" % [sys.system_id, sys.fighter_count, sys.bomber_count, sys.production_rate, mode, extra])

	var known: Array = state.get("known_systems", [])
	if not known.is_empty():
		lines.append("KNOWN OTHER SYSTEMS (%d):" % known.size())
		for k in known:
			lines.append("  S%d: %s F%s%s" % [
				int(k.get("system_id", -1)), _owner_label(k.get("owner_id", -1), pid),
				str(k.get("fighter_count", "?")), _bat_label(k)])

	var fleets: Array = state.get("my_fleets", [])
	if not fleets.is_empty():
		lines.append("YOUR FLEETS IN TRANSIT (%d):" % fleets.size())
		for f in fleets:
			lines.append("  -> S%d: F%d B%d (arrives turn %d)" % [f.target_system_id, f.fighter_count, f.bomber_count, f.arrival_turn])
	return "\n".join(lines)


## ── 3. Engine-generated legal action options with metrics (per-turn) ───────────
## Per owned system: which known enemy/neutral systems are reachable, their estimated defense,
## whether the system has enough surplus to plausibly take them. The model selects among these.
static func action_options(state: Dictionary) -> String:
	var owned: Array = state.get("owned_systems", [])
	var known: Array = state.get("known_systems", [])
	var pid: int = state.get("player_id", -1)
	var lines: Array[String] = []
	lines.append("== LEGAL OPTIONS (choose only from these) ==")
	for sys in owned:
		var surplus: int = maxi(0, sys.fighter_count - _SEND_RESERVE)
		if surplus <= 0:
			continue
		var opts: Array[String] = []
		for k in known:
			var owner: int = int(k.get("owner_id", -1))
			if owner == pid:
				continue
			var kpos: Vector2 = k.get("position", Vector2.ZERO)
			var dist: float = sys.position.distance_to(kpos)
			var in_range: bool = dist <= _MAX_DIST
			var est: float = AiController._estimate_strength(k)
			var can_take: bool = float(surplus) >= est * Combat.DEFENDER_BONUS
			opts.append("S%d[%s d%d %s estDef%d %s]" % [
				int(k.get("system_id", -1)), _owner_label(owner, pid), int(dist),
				("inRange" if in_range else "far"), int(est),
				("CAN-TAKE" if can_take else "too-strong")])
		if not opts.is_empty():
			lines.append("From S%d (surplus F%d): %s" % [sys.system_id, surplus, ", ".join(opts)])
	if lines.size() == 1:
		lines.append("(no reachable targets — expand or build)")
	return "\n".join(lines)


# ── Helpers ────────────────────────────────────────────────────────────────────
static func _owner_label(owner_id: int, pid: int) -> String:
	if owner_id == -1:
		return "NEUTRAL"
	if owner_id == ShipTypes.RAIDER_OWNER_ID:
		return "RAIDER"
	if owner_id == pid:
		return "YOU"
	return "ENEMY-p%d" % owner_id


static func _bat_label(k: Dictionary) -> String:
	var bc: int = int(k.get("battery_count", -1))
	if bc > 0:
		return " bat%d" % bc
	if k.get("has_batteries", false):
		return " bat?"
	return ""


static func _prod_mode_name(sys) -> String:
	match sys.production_mode:
		StarSystem.ProductionMode.FIGHTERS: return "fighters"
		StarSystem.ProductionMode.BOMBERS: return "bombers"
		StarSystem.ProductionMode.UPGRADE: return "upgrade"
		StarSystem.ProductionMode.BATTERY_BUILD: return "battery"
		StarSystem.ProductionMode.SHIELD_ACTIVATE: return "shield"
	return "?"
