extends SceneTree

## Raid report rendering test (#58).
##
## The FUT-42 raid dialog was the odd one out among the combat reports: hard-coded English next to
## a localized Close button, raw "%d F, %d B" where every other report drops a zero component, and
## no mention of either force that actually met — only their losses, with nothing to measure them
## against. This pins the corrected rendering down in both languages and in the cases that are easy
## to get wrong again: a wiped-out raid, and survivors whose home base no longer exists.
##
## Run:  godot --headless --script res://tools/raid_report_test.gd

const MainScript = preload("res://scripts/main.gd")

var _fails: Array[String] = []


func _init() -> void:
	var m = MainScript.new()

	# The reported case: 22-fighter garrison, 7-fighter raid, nobody comes back.
	var wiped := {
		"is_raid": true, "system_name": "Sirius I", "system_id": 3,
		"attacker_name": "Merchant", "defender_name": "LinuxUser",
		"raid_def_f": 22, "raid_def_b": 0, "raid_def_left_f": 21, "raid_def_left_b": 0,
		"raid_att_f": 6, "raid_att_b": 0, "raid_att_morale": 1.0, "raid_att_carriers": 0,
		"raid_def_f_losses": 1, "raid_def_b_losses": 0,
		"raid_att_f_losses": 6, "raid_att_b_losses": 0,
		"raid_batteries_destroyed": 0, "raid_production_damage": 0,
		"raid_survivor_f": 0, "raid_survivor_b": 0, "raid_return_ok": false,
	}

	for lang in ["de", "en"]:
		UiStrings.lang = lang
		m.ui_language = lang
		var txt: String = m._build_raid_report_text(wiped)
		print("[raid] ---- %s ----\n%s" % [lang, txt])
		if "0 B" in txt or "0 F" in txt:
			_fail("%s: a zero component is still printed (should be dropped like every other report)" % lang)
		# Nobody returned: the survivor line must be replaced, not printed with zeros.
		if _t_of("cr_raid_returning", lang).split("%")[0] in txt:
			_fail("%s: still says survivors are returning although none survived" % lang)
		if not _t_of("cr_raid_wiped", lang) in txt:
			_fail("%s: missing the 'raiding fleet wiped out' outcome" % lang)
		# Both forces must be named with their strength, not just their losses.
		if not ("22 F" in txt):
			_fail("%s: the defending garrison (22 F) is not shown" % lang)
		if not ("6 F" in txt):
			_fail("%s: the incoming raid force (6 F) is not shown" % lang)
		# Localisation: no English left over in the German rendering.
		if lang == "de":
			for leak in ["losses:", "Survivors returning", "Batteries destroyed", "raided"]:
				if leak in txt:
					_fail("de: untranslated English fragment '%s'" % leak)

	# Survivors that cannot get home must not be promised a return trip.
	UiStrings.lang = "en"
	m.ui_language = "en"
	var stranded: Dictionary = wiped.duplicate()
	stranded["raid_survivor_f"] = 2
	stranded["raid_att_f_losses"] = 4
	stranded["raid_return_ok"] = false
	var stxt: String = m._build_raid_report_text(stranded)
	if "returning to base" in stxt:
		_fail("survivors with no home base are still described as returning to base")
	if not ("stranded" in stxt):
		_fail("stranded survivors are not called out")

	# And the normal case still reads as a return.
	var returning: Dictionary = stranded.duplicate()
	returning["raid_return_ok"] = true
	var rtxt: String = m._build_raid_report_text(returning)
	if not ("returning to base" in rtxt):
		_fail("a returning raid no longer says the survivors are returning")

	m.free()
	var ok := _fails.is_empty()
	print("[raid] RESULT %s — raid report is localized, drops zeros, names both forces%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


func _t_of(key: String, lang: String) -> String:
	UiStrings.lang = lang
	return UiStrings.t(key)


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[raid]   FAIL ", msg)
