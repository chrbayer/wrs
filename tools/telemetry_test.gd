extends SceneTree

## FUT-49 Stufe 5 (§7.6) — Sicht kommt aus dem TERM, nicht aus dem Bestehen des Pakts. Laufen mit:
##     godot --headless --script res://tools/telemetry_test.gd
##
## ⚠ Die Stufe ist EINSEITIG (E2-i): `telemetry_a` ist, was A dem B gewährt. Wer als B fragt, muss
## `telemetry_a` lesen. Diese Richtung ist die eigentliche Fehlerquelle — sie dreht sich lautlos um,
## und ein Pakt, der Sicht in die falsche Richtung gibt, sieht von außen völlig normal aus.

var _fails: Array[String] = []
var _state_cache: Dictionary = {}


func _init() -> void:
	_test_flip_swaps_direction()
	_test_clamp()
	_test_vision_reads_the_term()
	_test_the_real_producer_carries_it()
	_test_heuristic_sets_a_level()
	_test_llm_branch_sets_a_level()
	_test_grammar_offers_every_rung()
	_test_grammar_with_state_offers_it()
	_test_option_line_names_the_levels()
	_test_prompt_matches_the_shipped_rule()
	_test_every_rung_differs()
	_test_default_is_dark_but_legacy_is_not()
	_test_sight_buys_duration()
	_test_sight_moves_the_counter_one_rung()
	_test_knowledge_outlives_the_pact()
	_test_level4_never_downgrades()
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
	# ⚠ FUT-49 §7.6, NEUE Fassung: die Stufen haengen nicht mehr an der Groesse, sondern an UNKENNTNIS
	# (fordern) und eigener Verwundbarkeit (gewaehren). Die Groessenargumente bleiben nur fuer den
	# Ablationsarm `size_telemetry` in der Signatur.
	#
	# Blind gegenueber dem Partner, selbst nicht angriffsbereit: Hoechststufe fordern, offen gewaehren.
	var weak: Dictionary = AllianceRules.proposed_telemetry(2, 6, 0.9, false)
	if int(weak["demand"]) != ShipTypes.TELEMETRY_MAX:
		_fails.append("wer blind ist, fordert nicht die Höchststufe: %s" % weak)
	if int(weak["grant"]) >= int(weak["demand"]):
		_fails.append("es wird mindestens so viel gewährt wie gefordert — das ist kein Handel: %s" % weak)
	# ⚠ DER Riegel gegen einen Rueckfall in die alte Fassung: die beiden Richtungen muessen auf
	# VERSCHIEDENE Eingaenge reagieren. Haengen sie wieder an derselben Zahl, ist die Telemetrie nur
	# eine Umbenennung der Laufzeit-Achse (gemessen: nur DREI moegliche Kombinationen der vier Zahlen).
	var same_size_other_facts: Dictionary = AllianceRules.proposed_telemetry(2, 6, 0.0, true)
	if int(same_size_other_facts["demand"]) == int(weak["demand"]) \
			and int(same_size_other_facts["grant"]) == int(weak["grant"]):
		_fails.append("bei gleicher Größenlage, aber voller Kenntnis und eigener Angriffsvorbereitung "
			+ "kommt dasselbe heraus — die Achse haengt weiter allein an der Größe")
	# ⚠ FUT-49 §4 (AL-107): der Kleine ZAHLT mit Einsicht in sich — er will die lange Bindung. Ohne
	# diese Prüfung fiele der Handel lautlos auf "fordern ohne zahlen" zurück, und AL-107 wäre wieder
	# wirkungslos (gemessen: beide Arme byte-identisch, weil nie jemand Stufe 3 GEWÄHRTE).
	if int(weak["grant"]) < ShipTypes.TELEMETRY_LIVE:
		_fails.append("der Kleine bietet keine laufende Einsicht an — dann kann Sicht nie Laufzeit "
			+ "erkaufen und die zweite Achse ist bloß eine Kopie der ersten: %s" % weak)

	# Umgekehrte Lage: ich sehe den Partner vollstaendig und sammle selbst Kraefte — ich brauche keine
	# Sicht mehr und darf mich nicht zeigen.
	var strong: Dictionary = AllianceRules.proposed_telemetry(6, 2, 0.0, true)
	if int(strong["grant"]) != ShipTypes.TELEMETRY_MIN:
		_fails.append("wer Kräfte sammelt, macht sich trotzdem durchschaubar: %s" % strong)
	if int(strong["demand"]) >= int(weak["demand"]):
		_fails.append("wer alles sieht, fordert so viel wie der Blinde — die Achse trennt nicht")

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


## FUT-49 Stufe 5 (AL-103) — der LLM-Zweig. Das Modell nennt "show" (was es zeigt) und "see" (was es
## sehen will); der Parser muss beides als `telemetry_grant`/`telemetry_demand` weiterreichen.
##
## ⚠ Der zweite Teil ist der wichtigere: ein FEHLENDES Feld muss UNSET bleiben, nicht 0 werden. Klemmte
## man es hier, hiesse "nichts gesagt" plötzlich "zeig mir nichts" — die Ruheposition aus §7.9 waere weg,
## und das Modell muesste eine Stufe waehlen, statt sie waehlen zu koennen.
func _test_llm_branch_sets_a_level() -> void:
	var llm = load("res://scripts/llm_ai_controller.gd").new()
	# ⚠ `_parse_diplomacy` liest das GANZE Antwortobjekt, nicht die Aktionsliste.
	var raw := '{"diplomacy":[{"type":"negotiate","id":"1","why":"x","show":1,"see":4}]}'
	var acts: Array = llm._parse_diplomacy(raw)
	if acts.is_empty():
		_fails.append("LLM: die negotiate-Aktion wurde gar nicht geparst")
	else:
		var a: Dictionary = acts[0]
		if int(a.get("telemetry_grant", -1)) != 1:
			_fails.append("LLM: \"show\" kam nicht als telemetry_grant an: %s" % str(a))
		if int(a.get("telemetry_demand", -1)) != ShipTypes.TELEMETRY_MAX:
			_fails.append("LLM: \"see\" kam nicht als telemetry_demand an: %s" % str(a))

	# Ruheposition: keine Felder genannt → UNSET, damit die Vorgabe greift.
	var bare: Array = llm._parse_diplomacy('{"diplomacy":[{"type":"negotiate","id":"1","why":"x"}]}')
	if not bare.is_empty():
		if int(bare[0].get("telemetry_grant", 0)) != ShipTypes.TELEMETRY_UNSET \
				or int(bare[0].get("telemetry_demand", 0)) != ShipTypes.TELEMETRY_UNSET:
			_fails.append("LLM: ein weggelassenes Feld wurde zu einer echten Stufe statt UNSET zu bleiben "
				+ "— damit gibt es keine Ruheposition mehr: %s" % str(bare[0]))

	# Und die Klemme greift trotzdem, wenn das Modell etwas Ungueltiges nennt.
	var wild: Array = llm._parse_diplomacy('{"diplomacy":[{"type":"negotiate","id":"1","why":"x","show":9,"see":-3}]}')
	if not wild.is_empty():
		if int(wild[0].get("telemetry_grant", -1)) != ShipTypes.TELEMETRY_MAX \
				or int(wild[0].get("telemetry_demand", -1)) != ShipTypes.TELEMETRY_MIN:
			_fails.append("LLM: Stufen ausserhalb 0..%d wurden nicht geklemmt: %s"
				% [ShipTypes.TELEMETRY_MAX, str(wild[0])])


## ⚠ Die Grammatik muss JEDE Stufe anbieten, und die Leiter muss aus den Konstanten kommen. Steht im
## Prompt eine Stufe, die die Grammatik nicht kennt, faellt der ganze Zug still auf die Heuristik zurueck
## — das sieht nicht nach einem Grammatikproblem aus (siehe die Unterstrich-Falle im selben Modul).
func _test_grammar_offers_every_rung() -> void:
	var g: String = LlmPromptBuilder.stage1_grammar()
	if not g.contains("tele    ::="):
		_fails.append("Grammatik: die tele-Regel fehlt ganz")
		return
	# ⚠ Die Sprossen NUR in der telv-Zeile suchen. Ueber die ganze Grammatik gesucht bestuende dieser
	# Test auch ohne die tele-Regel: `int ::= "-"? ( "0" | [1-9] [0-9]* )` enthaelt schon "0", und die
	# Fristsprossen liefern weitere Ziffern. Genau die Abdeckungsfalle, die dieses Projekt kennt.
	var telv := ""
	for line in g.split("\n"):
		if str(line).begins_with("telv"):
			telv = str(line)
			break
	if telv.is_empty():
		_fails.append("Grammatik: die telv-Regel fehlt — dann ist keine Stufe erreichbar")
		return
	for lvl in range(ShipTypes.TELEMETRY_MIN, ShipTypes.TELEMETRY_MAX + 1):
		if not telv.contains('"%d"' % lvl):
			_fails.append("Grammatik: Stufe %d fehlt in telv: %s" % [lvl, telv])
	if telv.contains("TELERUNGS"):
		_fails.append("Grammatik: der Platzhalter TELERUNGS wurde nie ersetzt")
	# ⚠ GBNF-Regelnamen duerfen nur [a-zA-Z0-9-] — ein Unterstrich macht die GANZE Grammatik ungueltig.
	for line in g.split("\n"):
		if not str(line).contains("::="):
			continue
		var nm: String = str(line).split("::=")[0].strip_edges()
		if nm.contains("_"):
			_fails.append("Grammatik: Regelname mit Unterstrich (macht die ganze Grammatik ungueltig): %s" % nm)


## ⚠ DER Riegel, den `_test_grammar_offers_every_rung` NICHT stellt — und der Grund, warum es ihn gibt.
##
## Ohne Zustand nimmt `_diplo_rules` einen ANDEREN Zweig (`dact`) als im echten Spiel (`dneg`). Der
## Test ohne Zustand kann also gruen sein, waehrend die `tele`-Regel an der Regel, die das Modell
## tatsaechlich benutzt, gar nicht haengt — die Stufe koennte dann nie ankommen, und das saehe von
## aussen exakt aus wie "das Modell will keine Stufe nennen". Genau diese Verwechslung ist der
## Unterschied zwischen einem Verhaltensbefund und einem toten Feld.
func _test_grammar_with_state_offers_it() -> void:
	var players: Array = []
	for i in range(3):
		players.append(Player.new(i, "p%d" % i, true, Player.AiTactic.LLM))
	# ⚠ Das Eroeffnungsgate muss aufgehen, sonst ist `partner_ids` leer und `dneg` fehlt — dann prueft
	# dieser Test wieder nichts. Runde ueber ALLIANCE_OPENING_MIN_TURN und ein gescoutetes Rivalensystem.
	var systems: Array = [_sys(0, 0), _sys(1, 1), _sys(2, 2)]
	# `known_systems` speist sich aus dem GEDAECHTNIS, nicht aus der Sichtweite — ohne Eintrag bleibt
	# das Gate zu (kein gescouteter Rivale) und `partner_ids` leer.
	var mem: Dictionary = {0: {
		1: {"owner_id": 1, "fighter_count": 3, "bomber_count": 0, "battery_count": 0, "seen_turn": 4},
		2: {"owner_id": 2, "fighter_count": 2, "bomber_count": 0, "battery_count": 0, "seen_turn": 4},
	}}
	var state: Dictionary = AiController._build_state(0, Player.AiTactic.LLM, systems, [], mem,
		[], [], [], {}, [], ShipTypes.ALLIANCE_OPENING_MIN_TURN + 4, [], [], players)
	var sets: Dictionary = LlmPromptBuilder.diplomacy_id_sets(state)
	if (sets["partner_ids"] as Array).is_empty():
		_fails.append("Aufbaufehler: keine Verhandlungspartner im Zustand — der Riegel prueft NICHTS")
		return
	_state_cache = state
	var g: String = LlmPromptBuilder.stage1_grammar(null, state)
	var dneg := ""
	for line in g.split("\n"):
		if str(line).begins_with("dneg"):
			dneg = str(line)
			break
	if dneg.is_empty():
		_fails.append("mit Zustand fehlt die dneg-Regel ganz")
	elif not dneg.contains("tele"):
		_fails.append("die LIVE-Regel dneg verweist NICHT auf tele — die Stufe kann nie ankommen, "
			+ "und das saehe aus wie ein Modell, das keine nennen will: %s" % dneg)


func _sys(id: int, owner: int) -> StarSystem:
	var s := StarSystem.new()
	s.system_id = id
	s.owner_id = owner
	s.position = Vector2(100 * id, 100)
	return s


## FUT-49 Stufe 5 (AL-103) — die Stufen muessen AN DER OPTION stehen, nicht nur im Regelblock.
##
## ⚠ Das ist der einzige Teil dieser Stufe, der GEMESSEN wurde statt hergeleitet: mit dem Absatz nur im
## Regelblock nannte qwen-moe in 0 von 14 Verhandlungen eine Stufe, mit der Optionszeile in 4 von 16
## (p = 0,10 — ein Richtungssignal, keine belegte Wirkung). Verschwindet die Zeile wieder, faellt das
## Feld lautlos auf 0 zurueck und niemand merkt es, weil ein nicht genanntes Feld voellig normal aussieht.
func _test_option_line_names_the_levels() -> void:
	if _state_cache.is_empty():
		_fails.append("kein Zustand zwischengespeichert — die Optionszeile wurde nicht geprueft")
		return
	var opts: String = LlmPromptBuilder.diplomacy_options(_state_cache)
	if not opts.contains("\"show\"") or not opts.contains("\"see\""):
		_fails.append("die Optionszeile nennt die Sichtstufen nicht — gemessen faellt das Feld dann auf "
			+ "0 von 14 zurueck: %s" % opts.substr(0, 240))


## FUT-49 Stufe 5 (AL-105) — JEDE Sprosse muss etwas anderes tun.
##
## ⚠ Das ist der eigentliche Riegel dieser Stufe. Vorher wirkte nur die Schwelle bei 3: 0/1/2 gaben
## gleich viel (nichts), 3/4 gleich viel (alles). Der Schieber hatte fuenf Rastungen und ZWEI
## Wirkungen — man konnte sich auf ihm nicht in der Mitte treffen, und damit war die Achse als
## Verhandlungsgegenstand wertlos. Ein Test, der nur 0 gegen 3 prueft, haette das nie gezeigt.
func _test_every_rung_differs() -> void:
	var seen: Dictionary = {}
	for lvl in range(ShipTypes.TELEMETRY_MIN, ShipTypes.TELEMETRY_MAX + 1):
		var game: Node = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.current_turn = 7
		# ⚠ Ein DRITTER muss im Spiel sein, sonst sind 3 und 4 nicht unterscheidbar — Stufe 4 besteht
		# genau aus dem Wissen ueber Dritte. Ohne ihn meldet dieser Test faelschlich eine tote Sprosse.
		var sl: Array[StarSystem] = [_mk_sys(game, 0, 0, 5, 2, 1), _mk_sys(game, 1, 1, 9, 4, 3),
			_mk_sys(game, 2, 2, 6, 1, 0)]
		game.systems = sl
		game.system_memory = {0: {}, 1: {2: {"owner_id": 2, "fighter_count": 6, "bomber_count": 1,
			"battery_count": 0, "has_batteries": false, "seen_turn": 6}}}
		game.alliances = []
		# p1 gewaehrt p0 die Stufe `lvl` (telemetry_b ist, was B dem A gewaehrt).
		var terms: Dictionary = AllianceRules.make_terms(5, 20, 0, 0, 0, 0, 0, lvl)
		game.alliances = [{"id": "al_l%d" % lvl, "player_a": 0, "player_b": 1,
			"status": "active", "terms": terms}]
		game._apply_telemetry_snapshot(0, 1, terms)
		game._merge_ally_memory(0)
		var live: bool = 1 in game._get_vision_ally_ids(0)
		var m: Dictionary = (game.system_memory[0] as Dictionary).get(1, {})
		var third: bool = (game.system_memory[0] as Dictionary).has(2)
		var sig := "live=%s owner=%s fighters=%s third=%s" % [live, m.get("owner_id", "-"),
			m.get("fighter_count", "-"), third]
		if seen.has(sig):
			_fails.append("Stufe %d wirkt genau wie Stufe %s (%s) — die Skala hat weniger Sprossen "
				% [lvl, seen[sig], sig] + "als Rastungen, damit ist sie kein Verhandlungsgegenstand")
		seen[sig] = lvl
		root.remove_child(game)
		game.free()


## ⚠ Stufe 4 darf NIEMALS schlechter informieren als gar keine. Ohne den `seen_turn`-Vergleich
## ueberschreibt der alte Stand des Partners meine frische eigene Aufklaerung — die hoechste Stufe
## machte den Empfaenger dann blinder, und beim Spielen faellt das fast nicht auf.
func _test_level4_never_downgrades() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.current_turn = 20
	var sl2: Array[StarSystem] = [_mk_sys(game, 0, 0, 1, 0, 0), _mk_sys(game, 1, 1, 1, 0, 0),
		_mk_sys(game, 2, 2, 7, 3, 2)]
	game.systems = sl2
	# Ich weiss ueber das Drittsystem etwas FRISCHES, der Partner etwas ALTES.
	game.system_memory = {
		0: {2: {"owner_id": 2, "fighter_count": 7, "bomber_count": 3, "battery_count": 2,
			"has_batteries": true, "seen_turn": 19}},
		1: {2: {"owner_id": 2, "fighter_count": 1, "bomber_count": 0, "battery_count": 0,
			"has_batteries": false, "seen_turn": 4}},
	}
	game.alliances = [{"id": "al_m", "player_a": 0, "player_b": 1, "status": "active",
		"terms": AllianceRules.make_terms(5, 20, 0, 0, 0, 0, 0, ShipTypes.TELEMETRY_MEMORY)}]
	game._merge_ally_memory(0)
	var e: Dictionary = (game.system_memory[0] as Dictionary).get(2, {})
	if int(e.get("seen_turn", -1)) != 19 or int(e.get("fighter_count", -1)) != 7:
		_fails.append("Stufe 4 hat frische eigene Aufklaerung mit einem AELTEREN Partnerstand "
			+ "ueberschrieben — die hoechste Stufe informiert damit schlechter als keine: %s" % str(e))

	# Abdeckungsriegel: umgekehrt MUSS der Partnerstand ankommen, sonst prueft der Test nur ein No-Op.
	game.system_memory[1][3] = {"owner_id": 2, "fighter_count": 4, "bomber_count": 0,
		"battery_count": 0, "has_batteries": false, "seen_turn": 18}
	game._merge_ally_memory(0)
	if not (game.system_memory[0] as Dictionary).has(3):
		_fails.append("Stufe 4 uebernahm gar nichts vom Partner — der Riegel oben prueft dann nichts")
	root.remove_child(game)
	game.free()


func _mk_sys(game: Node, id: int, owner: int, f: int, b: int, bat: int) -> StarSystem:
	var sy := StarSystem.new()
	sy.system_id = id
	sy.owner_id = owner
	sy.fighter_count = f
	sy.bomber_count = b
	sy.battery_count = bat
	sy.position = Vector2(120 * id, 100)
	return sy


## FUT-49 Stufe 5a (AL-106) — der Pakt allein gibt NICHTS mehr, ein ALTER Pakt aber schon.
##
## ⚠ Das ist ein PAAR, und nur als Paar taugt es. Die eine Haelfte allein liesse sich erfuellen, indem
## man ueberall 0 einsetzt (dann verlieren alte Spielstaende lautlos ihre Sicht); die andere allein,
## indem man ueberall 3 laesst (dann ist 5a wirkungslos und der Schalter tut nichts — die Bauform, die
## in diesem Projekt schon einmal eine Aenderung als Nullbefund getarnt hat).
func _test_default_is_dark_but_legacy_is_not() -> void:
	# (a) NEUER Vertrag ohne genannte Stufen: das Basis-Buendnis ist Nichtangriff, sonst nichts.
	var bare: Dictionary = AllianceRules.make_terms(5, 20, 0, 0, 0, 0)
	if int(bare["telemetry_a"]) != ShipTypes.TELEMETRY_MIN \
			or int(bare["telemetry_b"]) != ShipTypes.TELEMETRY_MIN:
		_fails.append("5a wirkungslos: ein Vertrag ohne genannte Stufe gibt weiter Sicht (%s)" % str(bare))

	# ... und auch die uebrigen Paare einer Blockaufnahme, die vorher die GROSSZUEGIGSTE Stufe bekamen.
	var blank: Dictionary = AllianceRules.blank_terms(ShipTypes.ALLIANCE_NOTICE_MID, 20)
	if int(blank["telemetry_a"]) != ShipTypes.TELEMETRY_MIN \
			or int(blank["telemetry_b"]) != ShipTypes.TELEMETRY_MIN:
		_fails.append("blank_terms diktiert zwei Dritten weiter eine Sichtstufe: %s" % str(blank))

	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.alliances = [{"id": "al_bare", "player_a": 0, "player_b": 1, "status": "active",
		"terms": bare}]
	if not game._get_vision_ally_ids(0).is_empty() or not game._get_vision_ally_ids(1).is_empty():
		_fails.append("ein Pakt ohne vereinbarte Stufe gewaehrt trotzdem Sicht — 5a ist wirkungslos")

	# (b) ALTER Datensatz, ganz ohne `terms`: der stammt von vor Stufe 5 und hatte Sicht aus dem blossen
	# Bestehen des Pakts. Ein Update darf sie ihm nicht nachtraeglich wegnehmen.
	game.alliances = [{"id": "al_old", "player_a": 0, "player_b": 1, "status": "active"}]
	if not (1 in game._get_vision_ally_ids(0)) or not (0 in game._get_vision_ally_ids(1)):
		_fails.append("ein Buendnis aus einem ALTEN Spielstand hat beim Laden seine Sicht verloren — "
			+ "der Spieler sieht ohne Zutun weniger als vor dem Update")
	root.remove_child(game)
	game.free()


## FUT-49 Stufe 5c (E2-iii) — der letzte Stand BLEIBT. Live-Zugang endet mit dem Pakt, das empfangene
## Wissen bleibt im Gedaechtnis des Empfaengers stehen und altert dort.
##
## ⚠ Das gilt hier durch die BAUART, nicht durch Code: `update_system_memory_for_player` schreibt nur
## fuer SICHTBARE Systeme, und nichts loescht Eintraege. Genau deshalb braucht es den Riegel — eine
## Eigenschaft, die niemand hergestellt hat, kann jederzeit von jemandem entfernt werden, der gar nicht
## weiss, dass sie eine Zusage ist.
func _test_knowledge_outlives_the_pact() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.current_turn = 10
	var sl: Array[StarSystem] = [_mk_sys(game, 0, 0, 3, 0, 0), _mk_sys(game, 1, 1, 8, 2, 1)]
	game.systems = sl
	game.system_memory = {0: {}, 1: {}}
	game.alliances = [{"id": "al_c", "player_a": 0, "player_b": 1, "status": "active",
		"terms": AllianceRules.make_terms(5, 20, 0, 0, 0, 0, 0, ShipTypes.TELEMETRY_LIVE)}]
	game.update_system_memory_for_player(0)
	var during: Dictionary = (game.system_memory[0] as Dictionary).get(1, {})
	if int(during.get("fighter_count", -1)) != 8:
		_fails.append("waehrend des Pakts kam die Live-Sicht gar nicht an: %s" % str(during))
		root.remove_child(game); game.free(); return

	# Pakt endet, die Lage aendert sich, mehrere Runden vergehen.
	game.alliances = []
	game.systems[1].fighter_count = 99
	game.current_turn = 14
	game.update_system_memory_for_player(0)
	var after: Dictionary = (game.system_memory[0] as Dictionary).get(1, {})
	if after.is_empty():
		_fails.append("nach dem Paktende wurde das empfangene Wissen GELOESCHT — E2-iii sagt, der "
			+ "letzte Stand bleibt")
	elif int(after.get("fighter_count", -1)) != 8 or int(after.get("seen_turn", -1)) != 10:
		_fails.append("nach dem Paktende wurde weiter aktualisiert — der Live-Zugang endet nicht: %s"
			% str(after))
	root.remove_child(game)
	game.free()


## FUT-49 §4 (AL-107) — Sicht erkauft LAUFZEIT. Der Ersatz fuer den verworfenen 5d-Versuch.
##
## ⚠ Drei Faelle, und der dritte ist der eigentliche Riegel: die Schranke darf sich nur NACH OBEN
## bewegen. Senkte sie sich bei wenig Sicht, entstuende ein Gegenangebot anstelle einer ZUSAGE — und
## genau daran ist 5d gescheitert (3,6-mal so viele Gegenangebote, trotzdem WENIGER Pakte).
func _test_sight_buys_duration() -> void:
	var long_term: int = ShipTypes.ALLIANCE_TERM_LONG
	# (a) lange Laufzeit OHNE Sicht: bleibt eine Ablehnung, wie vor AL-107.
	if _term_refusal(long_term, ShipTypes.TELEMETRY_MIN) != "term_too_long":
		_fails.append("lange Laufzeit ohne Sicht wird nicht mehr abgelehnt — die Regel wirkt in die "
			+ "falsche Richtung und verschenkt die Laufzeit")
	# (b) ⚠ Dieselbe Laufzeit MIT Einsicht bleibt ABGELEHNT — und das ist Absicht. Der Schwache setzt
	# "Sicht gegen lange Dauer" nicht 1:1 durch; gemessen kostete der Freibrief Pakte (4,62 → 3,85) und
	# geteilte Siege (0,33 → 0,24). Die Sicht wirkt statt dessen als WECHSELKURS im Gegenangebot: eine
	# Sprosse mehr Laufzeit. Das prüft `_test_sight_moves_the_counter_one_rung`.
	if _term_refusal(long_term, ShipTypes.TELEMETRY_LIVE) != "term_too_long":
		_fails.append("laufende Einsicht hebt die Laufzeitschranke ganz auf — der Schwache setzt seine "
			+ "Forderung 1:1 durch, statt Kompromisse eingehen zu müssen")
	# (c) ⚠ Kurze Laufzeit bei wenig Sicht darf NICHT wegen der Laufzeit abgelehnt werden. Sonst
	# ersetzte die Regel eine Zusage durch ein Gegenangebot, was gemessen Pakte kostet.
	#
	# ⚠ Geprueft wird gezielt `term_too_long`, NICHT "gar keine Ablehnung": es gibt weitere Gruende
	# (`would_leave:*` wird dynamisch zusammengesetzt), die dieser Kunstzustand ausloest und die mit
	# AL-107 nichts zu tun haben. Auf Leerheit zu pruefen hiesse, fremde Regeln mitzumessen.
	if _term_refusal(ShipTypes.ALLIANCE_TERM_SHORT, ShipTypes.TELEMETRY_MIN) == "term_too_long":
		_fails.append("eine KURZE Laufzeit wurde wegen fehlender Sicht abgelehnt — die Schranke bewegt "
			+ "sich nach unten, und das unterbricht eine Zusage")


## Ein Angebot von p1 an uns (p0): Laufzeit `term`, und p1 gewaehrt uns `sight`.
## Wir sind hier B, also ist `telemetry_a` das, was UNS gewaehrt wird.
func _term_refusal(term: int, sight: int) -> String:
	var neg := {"player_a": 1, "player_b": 0,
		"terms": AllianceRules.make_terms(ShipTypes.ALLIANCE_NOTICE_MID, term, 0, 0, 0, 0,
			sight, ShipTypes.TELEMETRY_MIN)}
	# ⚠ Die Lage muss "ich bin gross" ergeben, sonst greift die term_too_long-Regel gar nicht und der
	# Test bestuende, ohne etwas zu pruefen: sie verlangt proposed_contract == SHORT.
	var systems: Array = []
	for i in range(9):
		var sy := StarSystem.new()
		sy.system_id = i
		sy.owner_id = 0 if i < 8 else 1
		sy.position = Vector2(150 * i, 100)
		systems.append(sy)
	var mem: Dictionary = {0: {8: {"owner_id": 1, "fighter_count": 2, "bomber_count": 0,
		"battery_count": 0, "seen_turn": 6}}}
	var state: Dictionary = AiController._build_state(0, Player.AiTactic.BALANCED, systems, [], mem,
		[], [], [], {}, [], 9, [], [neg], [])
	return AiController._offer_refusal_reason(state, Player.AiTactic.BALANCED, 1, neg)


## FUT-49 §4 (AL-107) — die Sicht bewegt das GEGENANGEBOT um eine Sprosse.
##
## ⚠ Der Riegel prueft den WECHSELKURS, nicht bloss "irgendetwas passiert": ohne Sicht bietet der
## Grosse die kuerzeste Laufzeit, mit Sicht die mittlere — und eben NICHT die lange. Faellt der
## Unterschied weg, ist die Sicht wieder wertlos; faellt die Obergrenze weg, setzt der Schwache seine
## Forderung 1:1 durch. Beide Fehler hat diese Stufe schon einmal gemacht.
func _test_sight_moves_the_counter_one_rung() -> void:
	var dark: int = _countered_term(ShipTypes.TELEMETRY_MIN)
	var lit: int = _countered_term(ShipTypes.TELEMETRY_LIVE)
	if dark != ShipTypes.ALLIANCE_TERM_SHORT:
		_fails.append("ohne Sicht bietet der Grosse nicht die kuerzeste Laufzeit gegen: %d" % dark)
	if lit != ShipTypes.ALLIANCE_TERM_MID:
		_fails.append("mit laufender Einsicht bietet der Grosse %d statt der mittleren Laufzeit (%d) "
			% [lit, ShipTypes.ALLIANCE_TERM_MID] + "— der Wechselkurs stimmt nicht")


## Welche Laufzeit bietet der Grosse gegen, wenn ihm `sight` gewaehrt wird?
func _countered_term(sight: int) -> int:
	var neg := {"negotiation_id": "neg_c", "player_a": 1, "player_b": 0, "last_modified_by": 1,
		"approved_by": [1], "created_turn": 5, "expires_turn": 20,
		"terms": AllianceRules.make_terms(ShipTypes.ALLIANCE_NOTICE_MID,
			ShipTypes.ALLIANCE_TERM_LONG, 0, 0, 0, 0, sight, ShipTypes.TELEMETRY_MIN)}
	var systems: Array = []
	for i in range(9):
		var sy := StarSystem.new()
		sy.system_id = i
		sy.owner_id = 0 if i < 8 else 1
		sy.position = Vector2(150 * i, 100)
		systems.append(sy)
	var mem: Dictionary = {0: {8: {"owner_id": 1, "fighter_count": 2, "bomber_count": 0,
		"battery_count": 0, "seen_turn": 6}}}
	var state: Dictionary = AiController._build_state(0, Player.AiTactic.BALANCED, systems, [], mem,
		[], [], [], {}, [], 9, [], [neg], [])
	for a in AiController._compute_diplomacy_actions(state, Player.AiTactic.BALANCED):
		if str(a.get("type", "")) == "negotiate":
			return int(a.get("term_rounds", -1))
	return -1


## ToDo #189 — der Prompt muss die AUSGELIEFERTE Regel lehren, nicht eine frühere.
##
## ⚠ Gefunden, weil er es nicht tat: nach AL-102 hängt die Sichtstufe an der UNKENNTNIS, im Prompt
## stand weiter die größengesteuerte Fassung ("the WEAKER side wants a high see"). Ein Prompt, der eine
## überholte Regel erklärt, ist schlimmer als einer, der schweigt — das Modell befolgt sie.
func _test_prompt_matches_the_shipped_rule() -> void:
	var p: String = LlmPromptBuilder.system_prompt()
	var tel := ""
	for line in p.split("\n"):
		if line.contains("TELEMETRY, THE PRICE OF SIGHT"):
			tel = line
			break
	if tel.is_empty():
		_fails.append("der Telemetrie-Absatz fehlt ganz")
		return
	if not tel.contains("IGNORANCE"):
		_fails.append("der Prompt nennt die Unkenntnis nicht als Maßstab — er lehrt dann eine andere "
			+ "Regel als die Heuristik befolgt")
	# ⚠ Die Sprossen muessen UNTERSCHEIDBAR erklaert sein. "0 bis 4" allein macht 1 und 2 gleich.
	for word in ["snapshot", "exact", "THIRD parties"]:
		if not tel.contains(word):
			_fails.append("der Prompt erklärt die Sprossen nicht unterscheidbar — `%s` fehlt" % word)
	# Und die Vorgabe muss aus der Konstante kommen, nicht aus einer getippten Zahl.
	if not tel.contains("signs %d / %d" % [ShipTypes.TELEMETRY_DEFAULT, ShipTypes.TELEMETRY_DEFAULT]):
		_fails.append("der Prompt nennt eine andere Vorgabe als TELEMETRY_DEFAULT")
	# ⚠ Und die zweite Haelfte der Regel: das Modell muss seine EIGENE Verwundbarkeit kennen, sonst kann
	# es die Gewaehren-Seite gar nicht anwenden. Sie stand im Prompt vorher ueberhaupt nicht.
	if not LlmPromptBuilder.system_prompt().contains("YOUR EXPOSURE") \
			and not _state_block_has_exposure():
		_fails.append("das Modell erfährt seine eigene Verwundbarkeit nicht — die Gewähren-Seite der "
			+ "Regel ist für den LLM-Zweig damit unanwendbar")

	# ⚠ Und die Zahl gehört AN DIE OPTION, sonst ist die Anweisung im Regelblock ohne Datengrundlage.
	var players: Array = []
	for i in range(3):
		players.append(Player.new(i, "p%d" % i, true, Player.AiTactic.LLM))
	var sl: Array[StarSystem] = []
	for i in range(12):
		var sy := StarSystem.new()
		sy.system_id = i
		sy.owner_id = 0 if i < 3 else (1 if i < 7 else 2)
		sy.position = Vector2(90 * i, 80)
		sl.append(sy)
	var mem: Dictionary = {0: {3: {"owner_id": 1, "fighter_count": 4, "bomber_count": 0,
		"battery_count": 0, "seen_turn": 6}}}
	var st: Dictionary = AiController._build_state(0, Player.AiTactic.LLM, sl, [], mem,
		[], [], [], {}, [], 9, [], [], players)
	var sit: String = LlmPromptBuilder.partner_situation(st, 1)
	if not sit.contains("unseen="):
		_fails.append("die Optionszeile nennt die Unkenntnis nicht — das Modell kann sie nicht selbst "
			+ "ausrechnen, `size>=Xx` sagt nur DASS beschnitten wurde, nicht um wie viel")
	# ⚠ ToDo #190: die Punktschaetzung (AI-82) muss NEBEN der Schranke stehen — beide, nicht eine.
	# Nur die Schranke liess die Korrektur beim Modell liegen; nur die Schaetzung verlöre, was sicher ist.
	if not sit.contains("size>=") or not sit.contains("size~"):
		_fails.append("die Optionszeile trägt nicht BEIDE Größenangaben (Schranke und Schätzung): %s" % sit)


## Steht die eigene Verwundbarkeit im Zustandsblock? (Sie gehoert dorthin, nicht in die festen Regeln.)
func _state_block_has_exposure() -> bool:
	var players: Array = []
	for i in range(3):
		players.append(Player.new(i, "p%d" % i, true, Player.AiTactic.LLM))
	var sl: Array[StarSystem] = []
	for i in range(6):
		var sy := StarSystem.new()
		sy.system_id = i
		sy.owner_id = 0 if i < 2 else 1
		sy.position = Vector2(90 * i, 80)
		sl.append(sy)
	var st: Dictionary = AiController._build_state(0, Player.AiTactic.LLM, sl, [], {},
		[], [], [], {}, [], 9, [], [], players)
	return LlmPromptBuilder.world_state(st).contains("YOUR EXPOSURE")
