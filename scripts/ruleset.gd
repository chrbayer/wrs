class_name Ruleset
extends RefCounted

## FUT-45 P0 — central module-toggle config: the single source of truth for which OPTIONAL mechanics are
## active in a game. Base mechanics (systems/production, fighters/bombers, combat, movement, batteries,
## production upgrades, standing orders, conquest/dominance victory) are ALWAYS on and are NOT represented
## here. Default = everything on (FULL = today's behaviour), so introducing this changes nothing until
## later phases read the fields and the UI lets players flip them.
##
## Phase status of the fields (see FUT-45 §2):
##   - fow / rebellion / marauders / contested / allied_victory : already engine-gated today (P0 wires the
##     value in; reads stay on the legacy game_*_enabled bools for now).
##   - diplomacy / stations / shields / raid_mode / patrols / intercept / carriers : fields present now so
##     presets are meaningful, but the engine/AI reads are wired in P2–P4. Leaving them true keeps FULL.

# --- module toggles ---
var fow: bool = true             # fog of war (information filter)
var rebellion: bool = true       # dominant-player revolts (anti-snowball)
var marauders: bool = true       # marauder faction (MARAUDER_*, FUT-34; legacy bool game_marauders_enabled)
var contested: bool = true       # contested high-value systems + bounties
var diplomacy: bool = true       # alliances / chat / negotiation
var allied_victory: bool = true  # shared win — SUB-TOGGLE of diplomacy
var blocs: bool = true           # alliances may GROW past two (FUT-49 Stufe 3) — SUB-TOGGLE of diplomacy
                                 # off = strictly pairwise: one partner at a time, no admissions
var stations: bool = true        # free-space stations (FUT-20)
var shields: bool = true         # shield lines (FUT-19)
var raid_mode: bool = true       # hit-and-run fleet order (FUT-42) — NOT the marauder faction
var patrols: bool = true         # patrol / standing intercept routes
var intercept: bool = true       # fleet interception (EF-20)
var carriers: bool = true        # carrier / transporter (FUT-38)

## Field order = the canonical key list for (de)serialisation and iteration.
const KEYS: Array[String] = ["fow", "rebellion", "marauders", "contested", "diplomacy", "allied_victory",
	"blocs", "stations", "shields", "raid_mode", "patrols", "intercept", "carriers"]


## Enforce the FUT-45 §3 dependency graph — a module whose prerequisite is off cannot be on. Idempotent;
## call after any field change (presets, from_dict, UI edits).
func normalize() -> void:
	if not diplomacy:
		allied_victory = false          # no alliances → no shared win
		blocs = false                   # no alliances → nothing to grow past two (FUT-49)
	if not stations:
		carriers = false                # carriers are BUILT at a station (mechanical, FUT-38)
	# Intercept is NOT forced by carriers: the ruleset is a SHARED, symmetric setting, so "carriers on,
	# intercept off" is a deliberate meta choice (everyone gets carriers), not an unfair advantage —
	# intercept, the carrier COUNTER, stays optional. Shields depend only on batteries (base) → no gate.


func to_dict() -> Dictionary:
	var d: Dictionary = {}
	for k in KEYS:
		d[k] = bool(get(k))
	return d


## Rebuild from a dict. MIGRATION: a MISSING key defaults to true — an old save/setup predating a field had
## that module on (FULL). Always normalised so a restored config can't violate the dependency graph.
static func from_dict(d: Dictionary) -> Ruleset:
	var r := Ruleset.new()
	for k in KEYS:
		r.set(k, bool(d.get(k, true)))
	r.normalize()
	return r


func duplicate_ruleset() -> Ruleset:
	return Ruleset.from_dict(to_dict())


# --- presets (return a fresh, normalised Ruleset) ---

## Everything on — identical to today's behaviour.
static func preset_full() -> Ruleset:
	return Ruleset.new()

## Drops the modules the AI does not (yet) use well: stations/shields are behaviourally inert for the LLM
## (FUT-37 §29) and patrols/intercept/carriers are human-only. Keeps diplomacy + the engine-driven modules.
static func preset_ai_friendly() -> Ruleset:
	var r := Ruleset.new()
	r.stations = false
	r.shields = false
	r.patrols = false
	r.intercept = false
	r.carriers = false
	r.normalize()
	return r

## Lean classic game: base + diplomacy + rebellion only.
static func preset_classic() -> Ruleset:
	var r := Ruleset.new()
	r.contested = false
	r.stations = false
	r.shields = false
	r.raid_mode = false
	r.patrols = false
	r.intercept = false
	r.carriers = false
	r.normalize()
	return r
