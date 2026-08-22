extends SceneTree

## FUT-49 Stufe 5 (§7.6) — Sicht kommt aus dem TERM, nicht aus dem Bestehen des Pakts. Laufen mit:
##     godot --headless --script res://tools/telemetry_test.gd
##
## ⚠ Die Stufe ist EINSEITIG (E2-i): `telemetry_a` ist, was A dem B gewährt. Wer als B fragt, muss
## `telemetry_a` lesen. Diese Richtung ist die eigentliche Fehlerquelle — sie dreht sich lautlos um,
## und ein Pakt, der Sicht in die falsche Richtung gibt, sieht von außen völlig normal aus.

var _fails: Array[String] = []


func _init() -> void:
	_test_flip_swaps_direction()
	_test_clamp()
	_test_vision_reads_the_term()
	if _fails.is_empty():
		print("[telemetry] RESULT PASS — Sicht folgt der Stufe, und die Richtung stimmt")
	else:
		for f in _fails:
			print("[telemetry]   FAIL ", f)
		print("[telemetry] RESULT FAIL — %d Prüfung(en) fehlgeschlagen" % _fails.size())
	quit(0 if _fails.is_empty() else 1)


## ⚠ Der Vertrag von der anderen Seite gesehen: die Stufen tauschen wie die Zahlungen. Vergisst man sie
## in `flip_terms`, gewährt die gespiegelte Fassung die falsche Richtung.
func _test_flip_swaps_direction() -> void:
	var t: Dictionary = AllianceRules.make_terms(5, 20, 0, 0, 0, 0, 4, 1)
	var f: Dictionary = AllianceRules.flip_terms(t)
	if int(f.get("telemetry_a", -1)) != 1 or int(f.get("telemetry_b", -1)) != 4:
		_fails.append("flip_terms tauscht die Telemetriestufen nicht: a=%s b=%s (erwartet 1/4)"
			% [f.get("telemetry_a", "<fehlt>"), f.get("telemetry_b", "<fehlt>")])


func _test_clamp() -> void:
	var hi: Dictionary = AllianceRules.make_terms(5, 20, 0, 0, 0, 0, 99, -7)
	if int(hi["telemetry_a"]) != ShipTypes.TELEMETRY_MAX:
		_fails.append("Stufe 99 wurde nicht auf %d geklemmt" % ShipTypes.TELEMETRY_MAX)
	if int(hi["telemetry_b"]) != ShipTypes.TELEMETRY_MIN:
		_fails.append("Stufe -7 wurde nicht auf %d geklemmt" % ShipTypes.TELEMETRY_MIN)


## Der eigentliche Riegel: dieselbe Allianz, einmal mit Stufe 0 und einmal mit Stufe 3 — und getrennt
## je Richtung, damit eine vertauschte Richtung auffällt.
func _test_vision_reads_the_term() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)

	# p0 gewährt p1 NICHTS (telemetry_a = 0), p1 gewährt p0 laufende Einsicht (telemetry_b = 3).
	game.alliances = [{
		"id": "al_t", "player_a": 0, "player_b": 1, "status": "active",
		"terms": AllianceRules.make_terms(5, 20, 0, 0, 0, 0, 0, ShipTypes.TELEMETRY_LIVE),
	}]
	var sees_0: Array = game._get_vision_ally_ids(0)   # liest telemetry_b: 3 → sieht p1
	var sees_1: Array = game._get_vision_ally_ids(1)   # liest telemetry_a: 0 → sieht NICHTS
	if not (1 in sees_0):
		_fails.append("p0 bekam die gewährte Stufe %d nicht als Sicht" % ShipTypes.TELEMETRY_LIVE)
	if 0 in sees_1:
		_fails.append("p1 sieht p0, obwohl ihm Stufe 0 gewährt wurde — die Richtung ist vertauscht")

	# Gegenprobe in die andere Richtung, damit der Test nicht nur eine Seite prüft.
	game.alliances = [{
		"id": "al_t2", "player_a": 0, "player_b": 1, "status": "active",
		"terms": AllianceRules.make_terms(5, 20, 0, 0, 0, 0, ShipTypes.TELEMETRY_LIVE, 0),
	}]
	if 1 in game._get_vision_ally_ids(0):
		_fails.append("p0 sieht p1, obwohl ihm Stufe 0 gewährt wurde")
	if not (0 in game._get_vision_ally_ids(1)):
		_fails.append("p1 bekam die gewährte Stufe nicht als Sicht")

	# ⚠ Abdeckungsriegel: ohne diesen Fall wäre alles oben auch mit einer Konstante „true" grün.
	game.alliances = [{
		"id": "al_t3", "player_a": 0, "player_b": 1, "status": "active",
		"terms": AllianceRules.make_terms(5, 20, 0, 0, 0, 0, 0, 0),
	}]
	if not game._get_vision_ally_ids(0).is_empty() or not game._get_vision_ally_ids(1).is_empty():
		_fails.append("bei Stufe 0 auf beiden Seiten wird trotzdem Sicht gewährt")

	root.remove_child(game)
	game.free()
