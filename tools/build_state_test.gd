extends SceneTree

## `_build_state` überlebt einen geladenen `ai_state` (ToDo #183) — laufen mit:
##     godot --headless --script res://tools/build_state_test.gd
##
## ⚠ Was hier bewacht wird, ist ein STILLER Totalausfall, kein Randfall. Nach einem JSON-Round-Trip
## sind Dictionary-Schlüssel Strings. `_compute_combat_derived_state` wies den Schlüssel aus
## `attacker_history` direkt einer `int`-Variablen zu (`nemesis_id = eid`); das warf "String an int",
## die Funktion brach ab und lieferte `{}`, worauf `_build_state` an `cds["force_ratio_history"]`
## scheiterte und SELBST `{}` zurückgab. Die KI bekam damit einen völlig leeren Zustand — keine
## eigenen Systeme, kein Gedächtnis — und stand handlungsunfähig da. In JEDEM geladenen Spielstand,
## aber nur für Spieler mit einem Angreifer ÜBER der Schwelle (> 2). Deshalb fiel es nie auf.
##
## Gefunden wurde es über eine einzige `-1` in 109 Vorschlägen eines Modellvergleichs.

var _fails: Array[String] = []


func _init() -> void:
	_test_string_keys_survive()
	_test_coverage_guard_is_real()
	if _fails.is_empty():
		print("[state] RESULT PASS — _build_state übersteht String-Schlüssel aus einem Spielstand")
	else:
		for f in _fails:
			print("[state]   FAIL ", f)
		print("[state] RESULT FAIL — %d Prüfung(en) fehlgeschlagen" % _fails.size())
	quit(0 if _fails.is_empty() else 1)


## Der eigentliche Riegel: derselbe Aufruf zweimal, einmal mit int-Schlüsseln (wie im Spiel) und
## einmal mit String-Schlüsseln (wie nach dem Laden). Beide müssen dasselbe liefern.
func _test_string_keys_survive() -> void:
	for variant in [["int-Schlüssel", 3], ["String-Schlüssel (nach dem Laden)", "3"]]:
		var label: String = variant[0]
		var ai_state: Dictionary = {
			# ⚠ Der Wert MUSS über der Nemesis-Schwelle (> 2) liegen, sonst wird die fehlerhafte
			# Zuweisung nie erreicht und der Test bestünde, ohne etwas zu prüfen.
			"attacker_history": {variant[1]: 5},
			"recent_attackers": {variant[1]: 4},
			"damaged_systems": {variant[1]: 2},
			"force_ratio_history": [],
		}
		var systems: Array = [_sys(0, 0), _sys(1, 0), _sys(2, 1)]
		var state: Dictionary = AiController._build_state(0, Player.AiTactic.BALANCED,
			systems, [], {}, [], [], [], ai_state, [], 10, [], [], [])
		if state.is_empty():
			_fails.append("%s: _build_state lieferte ein LEERES Dictionary — die KI hätte keinen Zustand"
				% label)
			continue
		if not state.has("owned_systems"):
			_fails.append("%s: kein `owned_systems` im Zustand" % label)
			continue
		var n: int = (state["owned_systems"] as Array).size()
		if n != 2:
			_fails.append("%s: %d eigene Systeme statt 2" % [label, n])


## ⚠ Abdeckungsprüfung: bleibt die Schwelle unerreicht, kann der Test gar nicht anschlagen. Ohne
## diesen zweiten Teil wäre ein grünes Ergebnis wertlos — genau die Falle, die dieses Projekt schon
## mehrfach erwischt hat.
func _test_coverage_guard_is_real() -> void:
	var ai_state := {"attacker_history": {"3": 1}, "force_ratio_history": []}   # 1 liegt UNTER der Schwelle
	var state: Dictionary = AiController._build_state(0, Player.AiTactic.BALANCED,
		[_sys(0, 0)], [], {}, [], [], [], ai_state, [], 10, [], [], [])
	if state.is_empty():
		_fails.append("selbst unter der Schwelle leer — dann prüft der Haupttest etwas anderes als gedacht")


func _sys(id: int, owner: int) -> StarSystem:
	var s := StarSystem.new()
	s.system_id = id
	s.owner_id = owner
	s.position = Vector2(100 * id, 100)
	return s
