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
	_test_the_real_producer_carries_it()
	_test_heuristic_sets_a_level()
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


## ⚠ DER eigentliche Riegel, und der Grund, warum es ihn gibt: der erste Anlauf war WIRKUNGSLOS.
##
## Der Bündnissatz flacht die Terme heraus (`notice_rounds`, `expires_turn`) und verwarf den Rest —
## also trug ein geschlossener Pakt nie eine Telemetriestufe, und `_get_vision_ally_ids` fiel still auf
## die Vorgabe zurück. Der damalige Test merkte davon nichts, weil er den Bündnissatz VON HAND baute.
## Ein Fixture kann nicht zeigen, dass der Produzent ein Feld vergisst.
##
## Deshalb wird hier der echte Weg gefahren: Verhandlung anlegen, beide zustimmen lassen, Pakt
## entstehen lassen — und DANN prüfen, ob die Stufe angekommen ist.
func _test_the_real_producer_carries_it() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.current_turn = 5
	game.alliances = []
	game.alliance_negotiations = []

	var terms: Dictionary = AllianceRules.make_terms(5, 20, 0, 0, 0, 0, 1, ShipTypes.TELEMETRY_MAX)
	game.alliance_negotiations = [{
		"negotiation_id": "neg_p", "player_a": 0, "player_b": 1,
		"created_turn": 5, "expires_turn": 15, "terms": terms,
		"pay_a_sources": [], "pay_a_target": -1, "pay_b_sources": [], "pay_b_target": -1,
		"approved_by": [0, 1], "last_modified_by": 0, "group_id": "grp_p",
	}]
	# ⚠ Der ECHTE Weg, nicht ein nachgebauter: dieselbe Funktion, die der Einzelspieler-Ablauf aufruft,
	# wenn alle Zustimmungen vorliegen (main.gd:13642).
	game._hotseat_try_form_group("grp_p")

	if game.alliances.is_empty():
		_fails.append("die echte Kette bildete keinen Pakt — der Riegel prüft nichts")
		root.remove_child(game); game.free(); return
	var al: Dictionary = game.alliances[0]
	if not al.has("terms"):
		_fails.append("der ERZEUGTE Pakt trägt keine `terms` — die Stufe kommt nie an, "
			+ "und die Sicht fällt still auf die Vorgabe zurück")
	else:
		if int((al["terms"] as Dictionary).get("telemetry_a", -1)) != 1 \
				or int((al["terms"] as Dictionary).get("telemetry_b", -1)) != ShipTypes.TELEMETRY_MAX:
			_fails.append("der erzeugte Pakt trägt andere Stufen als verhandelt: %s"
				% str(al.get("terms", {})))
	root.remove_child(game)
	game.free()


## FUT-49 Stufe 5 — die HEURISTIK muss die Stufe setzen, sonst wäre Telemetrie ein LLM-only-Feature
## (§9s ausdrückliche Sorge).
##
## ⚠ Geprüft wird die RICHTUNG mit, und zwar an der Lage: wer klein ist, will viel sehen und wenig
## zeigen. Kämen `demand` und `grant` vertauscht an, gäbe der Schwache dem Starken Einblick und stünde
## selbst im Dunkeln — ein Pakt, der von außen völlig normal aussieht.
func _test_heuristic_sets_a_level() -> void:
	# Ich bin klein (2 Systeme), der Partner groß (6 gesehene): ich will Höchststufe, gebe fast nichts.
	var weak: Dictionary = AllianceRules.proposed_telemetry(2, 6)
	if int(weak["demand"]) != ShipTypes.TELEMETRY_MAX:
		_fails.append("der Kleine fordert nicht die Höchststufe: %s" % weak)
	if int(weak["grant"]) >= int(weak["demand"]):
		_fails.append("der Kleine gewährt mindestens so viel, wie er fordert — das ist kein Handel: %s"
			% weak)
	# Umgekehrte Lage: ich bin groß, brauche keine Warnung und will nicht durchschaubar sein.
	var strong: Dictionary = AllianceRules.proposed_telemetry(6, 2)
	if int(strong["grant"]) != ShipTypes.TELEMETRY_MIN:
		_fails.append("der Große macht sich trotzdem durchschaubar: %s" % strong)
	if int(strong["demand"]) >= int(weak["demand"]):
		_fails.append("der Große fordert so viel wie der Kleine — die Achse trennt die Lagen nicht")

	# ⚠ Und jetzt die KETTE: die Aktion der Heuristik muss als Verhandlungsterm ankommen, richtigherum.
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.current_turn = 5
	game.alliances = []
	game.alliance_negotiations = []
	game.current_player = 0
	game._apply_diplomacy_actions(0, [{
		"type": "negotiate", "partner_id": 1,
		"notice_rounds": ShipTypes.ALLIANCE_NOTICE_MID,
		"term_rounds": ShipTypes.ALLIANCE_TERM_MID,
		"telemetry_grant": 1, "telemetry_demand": ShipTypes.TELEMETRY_MAX,
	}])
	if game.alliance_negotiations.is_empty():
		_fails.append("die Heuristik-Aktion erzeugte keine Verhandlung — die Kette prüft nichts")
	else:
		var t: Dictionary = game.alliance_negotiations[0].get("terms", {})
		if int(t.get("telemetry_a", -1)) != 1:
			_fails.append("`grant` kam nicht als telemetry_a an: %s" % str(t))
		if int(t.get("telemetry_b", -1)) != ShipTypes.TELEMETRY_MAX:
			_fails.append("`demand` kam nicht als telemetry_b an: %s" % str(t))
	root.remove_child(game)
	game.free()
