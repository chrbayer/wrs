extends SceneTree

## ToDo #186 — der Groessen-Schaetzer fuer unbeobachtete Gegner. Laufen mit:
##     godot --headless --script res://tools/size_prior_test.gd
##
## ⚠ Was hier bewacht wird, ist eine EINSEITIGE Verzerrung, kein Rundungsfehler. `_seen_systems_of`
## zaehlt nur Gesehenes, der Nenner der Groessenquote ist aber die exakte eigene Zahl — also haelt sich
## jeder fuer den Groesseren. Gemessen an 939 Pakten: 527 mal geglaubt, 376 mal wahr; sich zu
## ueberschaetzen war elfmal haeufiger als sich zu unterschaetzen.
##
## ⚠ Und der Schaetzer darf NUR legitimes Wissen benutzen. `all_systems[i].owner_id` ist Grundwahrheit;
## wer sie liest, baut keine bessere KI, sondern eine schummelnde. Der letzte Test prueft genau das.

var _fails: Array[String] = []


func _init() -> void:
	_test_arithmetic()
	_test_no_correction_without_evidence()
	_test_never_reads_ground_truth()
	_test_ablation_restores_raw()
	if _fails.is_empty():
		print("[prior] RESULT PASS — der Schaetzer korrigiert den Nebel, ohne zu schummeln")
	else:
		for f in _fails:
			print("[prior]   FAIL ", f)
		print("[prior] RESULT FAIL — %d Prüfung(en) fehlgeschlagen" % _fails.size())
	quit(0 if _fails.is_empty() else 1)


## 20 Systeme, ich habe 3, gesehen 5 fremde (4 gehoeren Rivalen, 1 ist neutral), 3 lebende Rivalen.
## unbeobachtet = 20-3-5 = 12, davon Rivalenanteil 4/5 = 9,6 Systeme.
## Verteilt nach UNKENNTNIS, Gewicht 1/(1+gesehen): p1 und p2 haben je 2 gesehen (0,333), p3 keins (1,0).
## p1 bekommt 9,6 * 0,333/1,667 = 1,92 → 2, ist also geschaetzt 4. p3 bekommt 5,76 → 6.
func _test_arithmetic() -> void:
	var st: Dictionary = _state(20, 3, [[1, 2], [2, 2], [-1, 1]], 3)
	var got: int = AiController._estimated_systems_of(st, 1)
	if got != 4:
		_fails.append("Arithmetik: p1 geschaetzt %d statt 4 (gesehen 2 + 2 unbeobachtete)" % got)
	# ⚠ Der eigentliche Punkt der Gewichtung: der UNBEKANNTE Rivale bekommt deutlich mehr als der
	# ausgeleuchtete. Ohne diesen Vergleich waere die Gewichtung durch eine Gleichverteilung ersetzbar,
	# und genau die hat die Aufloesungen verdoppelt.
	var unknown: int = AiController._estimated_systems_of(st, 3)
	if unknown != 6:
		_fails.append("der voellig unbeobachtete p3 wurde auf %d geschaetzt statt 6" % unknown)
	if unknown - 0 <= got - 2:
		_fails.append("der unbeobachtete Rivale bekommt nicht mehr unbeobachtete Masse als der "
			+ "ausgeleuchtete — die Gewichtung wirkt nicht")
	# ⚠ Abdeckung: ohne diesen Vergleich koennte der Schaetzer einfach `seen` zurueckgeben und bestehen.
	if got <= AiController._seen_systems_of(st, 1):
		_fails.append("der Schaetzer korrigiert gar nicht — er liefert nicht mehr als das Gesehene")


## Frueh im Spiel gibt es keinen Anteil zu schaetzen. Dann darf er NICHT raten.
func _test_no_correction_without_evidence() -> void:
	var nothing_seen: Dictionary = _state(20, 1, [], 3)
	if AiController._estimated_systems_of(nothing_seen, 1) != 0:
		_fails.append("ohne jede Beobachtung wurde trotzdem eine Groesse geraten")
	# Und wenn nichts unbeobachtet ist, gibt es nichts zu verteilen.
	var all_seen: Dictionary = _state(4, 1, [[1, 2], [2, 1]], 3)
	if AiController._estimated_systems_of(all_seen, 1) != 2:
		_fails.append("bei vollstaendig aufgeklaerter Karte wurde die Zahl trotzdem veraendert")


## ⚠ DER eigentliche Riegel: der Schaetzer darf die WAHREN Besitzer in `all_systems` nicht lesen.
## Dieselbe Karte, dieselbe Erinnerung — nur die Grundwahrheit wird umgedreht. Aendert sich das
## Ergebnis, schummelt er, und das saehe von aussen wie eine besonders gute KI aus.
func _test_never_reads_ground_truth() -> void:
	var a: Dictionary = _state(20, 3, [[1, 2], [2, 2], [-1, 1]], 3)
	var b: Dictionary = _state(20, 3, [[1, 2], [2, 2], [-1, 1]], 3, true)
	var ra: int = AiController._estimated_systems_of(a, 1)
	var rb: int = AiController._estimated_systems_of(b, 1)
	if ra != rb:
		_fails.append("der Schaetzer liest die GRUNDWAHRHEIT: %d gegen %d bei gleicher Erinnerung" % [ra, rb])


func _test_ablation_restores_raw() -> void:
	OS.set_environment("WRS_ABLATE", "no_size_prior")
	var st: Dictionary = _state(20, 3, [[1, 2], [2, 2], [-1, 1]], 3)
	var got: int = AiController._estimated_systems_of(st, 1)
	OS.set_environment("WRS_ABLATE", "")
	if got != 2:
		_fails.append("der Ablationsarm liefert nicht das rohe Gesehene: %d statt 2" % got)


## `seen_spec` = Liste [besitzer, anzahl] der GEMERKTEN fremden Systeme (-1 = neutral).
func _state(total: int, mine: int, seen_spec: Array, rivals: int, flip_truth: bool = false) -> Dictionary:
	var all_sys: Array = []
	for i in range(total):
		var sy := StarSystem.new()
		sy.system_id = i
		# Grundwahrheit, die der Schaetzer NICHT ansehen darf — im zweiten Fall bewusst anders belegt.
		sy.owner_id = (0 if flip_truth else 1) if i >= mine else 0
		sy.position = Vector2(40 * i, 0)
		all_sys.append(sy)
	var owned: Array = []
	for i in range(mine):
		owned.append(all_sys[i])
	var known: Array = []
	var sid: int = mine
	for spec in seen_spec:
		for _n in range(int(spec[1])):
			known.append({"system_id": sid, "owner_id": int(spec[0]), "fighter_count": 3,
				"bomber_count": 0, "battery_count": 0, "seen_turn": 5})
			sid += 1
	var pinfo: Array = [Player.new(0, "me", true, Player.AiTactic.BALANCED)]
	for r in range(rivals):
		pinfo.append(Player.new(r + 1, "r%d" % r, true, Player.AiTactic.BALANCED))
	return {"player_id": 0, "all_systems": all_sys, "owned_systems": owned,
		"known_systems": known, "players_info": pinfo}
