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
Stage 2 (orders): {
  "attacks":    [{"from": <your_sys>, "to": <enemy/neutral_sys>, "bombers": <bool, send bombers too>, "raid": <bool, hit-and-run: damage then return, never occupies>}],
  "expansions": [{"from": <your_sys>, "to": <neutral_sys>}],
  "reinforce":  [{"from": <your_sys>, "to": <your_sys>}],
  "production": [{"system": <your_sys>, "mode": "fighters"|"bombers"|"upgrade"|"battery"}]
}
Use only ids from the provided options; never target an ALLY. "bombers"/"raid" default false. Omit empty arrays."""


## ── 2. FoW world-state digest (per-turn) ───────────────────────────────────────
static func world_state(state: Dictionary) -> String:
	var pid: int = state.get("player_id", -1)
	var turn: int = state.get("current_turn", 0)
	var lines: Array[String] = []
	lines.append("== STATE turn %d (you are player %d) ==" % [turn, pid])
	var ally_ids: Array = AiController._get_ally_ids(pid, state.get("alliances", []))
	var contested: Array = state.get("contested_ids", [])
	var threatened: Dictionary = state.get("recently_attacked", {})

	var dom: float = state.get("own_dominance", -1.0)
	if dom >= 0.0:
		var risk := ""
		if dom >= 1.3:
			risk = "  ⚠ HIGH rebellion risk — your systems may revolt (fighters desert); ease off / consolidate"
		elif dom >= 1.15:
			risk = "  (nearing rebellion risk)"
		lines.append("Your dominance: %.2f (1.0 = average; revolts start above ~1.3).%s" % [dom, risk])
	if not ally_ids.is_empty():
		lines.append("Allies — do NOT attack: %s" % ", ".join(ally_ids.map(func(a): return "p%d" % int(a))))
	if not contested.is_empty():
		lines.append("Contested systems (high-value; bounty at rotation turn %d): %s" % [
			int(state.get("next_contested_rotation_turn", 0)),
			", ".join(contested.map(func(c): return "S%d" % int(c)))])

	var owned: Array = state.get("owned_systems", [])
	lines.append("YOUR SYSTEMS (%d):" % owned.size())
	for sys in owned:
		var tags := ""
		if sys.battery_count > 0:
			tags += " bat%d" % sys.battery_count
		if sys.is_rebel:
			tags += " REBEL"
		if threatened.has(sys.system_id):
			tags += " THREATENED"
		elif AiController._is_frontier(sys, state):
			tags += " frontier"
		else:
			tags += " interior"
		if sys.system_id in contested:
			tags += " CONTESTED"
		if sys.production_rate >= ShipTypes.MAX_PRODUCTION_RATE:
			tags += " maxprod"
		lines.append("  S%d: F%d B%d prod%d/%s%s" % [sys.system_id, sys.fighter_count, sys.bomber_count, sys.production_rate, _prod_mode_name(sys), tags])

	var known: Array = state.get("known_systems", [])
	if not known.is_empty():
		lines.append("KNOWN OTHER SYSTEMS (%d):" % known.size())
		for k in known:
			var ko: int = int(k.get("owner_id", -1))
			var label := ("ALLY-p%d" % ko) if ko in ally_ids else _owner_label(ko, pid)
			var ktag := " CONTESTED" if int(k.get("system_id", -1)) in contested else ""
			lines.append("  S%d: %s F%s%s%s" % [
				int(k.get("system_id", -1)), label,
				str(k.get("fighter_count", "?")), _bat_label(k), ktag])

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
	var ally_ids: Array = AiController._get_ally_ids(pid, state.get("alliances", []))
	var contested: Array = state.get("contested_ids", [])
	var threatened: Dictionary = state.get("recently_attacked", {})
	var lines: Array[String] = []
	lines.append("== LEGAL OPTIONS (choose only from these) ==")

	# Reinforce destinations: your own frontier/threatened systems (send surplus from interior).
	var reinforce: Array[String] = []
	for sys in owned:
		if threatened.has(sys.system_id) or AiController._is_frontier(sys, state):
			reinforce.append("S%d" % sys.system_id)
	if not reinforce.is_empty():
		lines.append("Reinforce destinations (your frontier/threatened systems): %s" % ", ".join(reinforce))

	var has_targets := false
	for sys in owned:
		var surplus: int = maxi(0, sys.fighter_count - _SEND_RESERVE)
		if surplus <= 0:
			continue
		var opts: Array[String] = []
		for k in known:
			var owner: int = int(k.get("owner_id", -1))
			if owner == pid or owner in ally_ids:
				continue  # never attack self or allies
			var dist: float = sys.position.distance_to(k.get("position", Vector2.ZERO))
			var est: float = AiController._estimate_strength(k)
			var can_take: bool = float(surplus) >= est * Combat.DEFENDER_BONUS
			var ctag := " CONTESTED" if int(k.get("system_id", -1)) in contested else ""
			opts.append("S%d[%s d%d %s estDef%d %s%s]" % [
				int(k.get("system_id", -1)), _owner_label(owner, pid), int(dist),
				("inRange" if dist <= _MAX_DIST else "far"), int(est),
				("CAN-TAKE" if can_take else "too-strong"), ctag])
		if not opts.is_empty():
			has_targets = true
			var bn := " +%dB" % sys.bomber_count if sys.bomber_count > 0 else ""
			lines.append("From S%d (surplus F%d%s): %s" % [sys.system_id, surplus, bn, ", ".join(opts)])
	if not has_targets:
		lines.append("(no reachable enemy/neutral targets — reinforce, set production, or hold)")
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
