class_name SaveMigrator
extends RefCounted

## FUT-01 – Migrates save-file envelopes to the current SAVE_VERSION.
##
## Each _vN_to_vN1() function receives the full envelope dict and returns a
## transformed copy.  Return an empty dict {} to signal an unrecoverable error.
## migrate() chains transformations until save_version == ShipTypes.SAVE_VERSION.


## Migrate envelope from its stored save_version up to ShipTypes.SAVE_VERSION.
## Returns the migrated envelope, or {} if migration is impossible.
static func migrate(envelope: Dictionary) -> Dictionary:
	var v: int = envelope.get("save_version", 0)

	if v < ShipTypes.MIN_SUPPORTED_SAVE_VERSION:
		push_error("SaveMigrator: save_version %d is too old (min supported: %d)" % [
			v, ShipTypes.MIN_SUPPORTED_SAVE_VERSION])
		return {}

	if v > ShipTypes.SAVE_VERSION:
		push_error("SaveMigrator: save_version %d is newer than game (%d)" % [
			v, ShipTypes.SAVE_VERSION])
		return {}

	# Chain migrations: v → v+1 → … → SAVE_VERSION
	while v < ShipTypes.SAVE_VERSION:
		var result: Dictionary = _step(envelope, v)
		if result.is_empty():
			return {}
		result["save_version"] = v + 1
		envelope = result
		v += 1

	return envelope


## Dispatch one migration step from version v to v+1.
static func _step(envelope: Dictionary, v: int) -> Dictionary:
	match v:
		1: return _v1_to_v2(envelope)
		_:
			push_error("SaveMigrator: no migration defined from v%d to v%d" % [v, v + 1])
			return {}


## v1 → v2: add ai_state: {} to every player entry.
static func _v1_to_v2(envelope: Dictionary) -> Dictionary:
	var e: Dictionary = envelope.duplicate(true)
	for player in e.get("players", []):
		if not player.has("ai_state"):
			player["ai_state"] = {}
	return e
