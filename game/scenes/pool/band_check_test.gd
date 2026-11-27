extends SceneTree
## Headless regression for BandCheck.refusal (C6). Run with:
##   godot --headless --path game -s res://scenes/pool/band_check_test.gd
## Exits with code 0 when every case passes, 1 otherwise. The sim test harness owns
## game/sim/tests, so this stays in the chain lane under scenes/pool.

const BandCheckClass := preload("res://scenes/pool/band_check.gd")


func _init() -> void:
	var failures: int = 0
	var checks: int = 0

	# ---------- level band -----------------------------------------------------
	# Band I: level must be 2..3 and every rated essence >= 7 (weakest grade).
	var band_i_open: Dictionary = {"id": "1", "band": 1, "state": "open"}
	var band_ii_open: Dictionary = {"id": "2", "band": 2, "state": "open"}
	var alive_level_1: Dictionary = {"state": "alive", "level": 1, "essences": []}
	var alive_level_2: Dictionary = {"state": "alive", "level": 2, "essences": []}
	var alive_level_3: Dictionary = {"state": "alive", "level": 3, "essences": []}
	var alive_level_4: Dictionary = {"state": "alive", "level": 4, "essences": []}

	checks += _expect_refuses(BandCheckClass.refusal(alive_level_1, band_i_open), "Below the band", "level 1 cannot enter band I (Lantern Caves first)")
	failures += checks & 0  # neatly
	checks += _expect_passes(BandCheckClass.refusal(alive_level_2, band_i_open), "level 2 can enter band I")
	checks += _expect_passes(BandCheckClass.refusal(alive_level_3, band_i_open), "level 3 (cap) can still enter band I")
	checks += _expect_refuses(BandCheckClass.refusal(alive_level_4, band_i_open), "Above the band", "level 4 is above the band I cap of 3")
	checks += _expect_refuses(BandCheckClass.refusal(alive_level_3, band_ii_open), "Below the band", "level 3 cannot enter band II (needs 4)")

	# ---------- essence grade (grade 9 weakest, 1 strongest) ------------------
	var g9 := {"state": "alive", "level": 2, "essences": [{"rated": 9}]}
	var g7 := {"state": "alive", "level": 2, "essences": [{"rated": 7}]}
	var g6 := {"state": "alive", "level": 2, "essences": [{"rated": 6}]}
	var g1 := {"state": "alive", "level": 2, "essences": [{"rated": 1}]}
	var empty_slot := {"state": "alive", "level": 2, "essences": [{"rated": 0}]}
	checks += _expect_passes(BandCheckClass.refusal(g9, band_i_open), "a grade 9 essence is at the band I cap (weakest)")
	checks += _expect_passes(BandCheckClass.refusal(g7, band_i_open), "a grade 7 essence equals the band I best grade")
	checks += _expect_refuses(BandCheckClass.refusal(g6, band_i_open), "stronger than this band", "a grade 6 essence is stronger than band I allows")
	checks += _expect_refuses(BandCheckClass.refusal(g1, band_i_open), "stronger than this band", "a grade 1 essence (warden) is forbidden in band I")
	checks += _expect_passes(BandCheckClass.refusal(empty_slot, band_i_open), "an empty essence slot (rated 0) is never a refusal")

	# ---------- character states ---------------------------------------------
	checks += _expect_refuses(BandCheckClass.refusal({"state": "dead", "level": 3}, band_i_open), "fallen", "dead characters cannot stake")
	checks += _expect_refuses(BandCheckClass.refusal({"state": "descent", "level": 3}, band_i_open), "in a descent", "in-descent characters cannot stake")
	checks += _expect_refuses(BandCheckClass.refusal({"state": "dealt", "level": 1}, band_i_open), "not chosen a class", "dealt but classless cannot stake")
	checks += _expect_refuses(BandCheckClass.refusal({}, band_i_open), "Roll a character", "an empty character view asks for a roll")

	# ---------- pool state -----------------------------------------------------
	var band_i_settling := {"id": "3", "band": 1, "state": "settling"}
	checks += _expect_refuses(BandCheckClass.refusal(alive_level_2, band_i_settling), "entries for this pool have closed", "a settling pool cannot be entered")
	checks += _expect_refuses(BandCheckClass.refusal(alive_level_2, {"id": "4", "band": 0, "state": "open"}), "band the program does not know", "band 0 is refused as unknown")

	# ---------- band I-V matrix (every entry_level / cap endpoint) ----------
	for band in range(1, 6):
		var entry_level := BandCheckClass.BAND_ENTRY_LEVEL[band]
		var cap := BandCheckClass.BAND_LEVEL_CAP[band]
		var best := BandCheckClass.BAND_BEST_GRADE[band]
		var pool := {"id": str(10 + band), "band": band, "state": "open"}
		checks += _expect_passes(BandCheckClass.refusal({"state": "alive", "level": entry_level, "essences": []}, pool),
			"band %d: level %d (entry) passes" % [band, entry_level])
		checks += _expect_passes(BandCheckClass.refusal({"state": "alive", "level": cap, "essences": []}, pool),
			"band %d: level %d (cap) passes" % [band, cap])
		checks += _expect_refuses(BandCheckClass.refusal({"state": "alive", "level": entry_level - 1, "essences": []}, pool),
			"Below the band", "band %d: level %d is below the band" % [band, entry_level - 1])
		checks += _expect_refuses(BandCheckClass.refusal({"state": "alive", "level": cap + 1, "essences": []}, pool),
			"Above the band", "band %d: level %d is above the band" % [band, cap + 1])
		checks += _expect_passes(BandCheckClass.refusal({"state": "alive", "level": entry_level, "essences": [{"rated": best}]}, pool),
			"band %d: an essence at the band's best grade passes" % band)
		if best > 1:
			checks += _expect_refuses(BandCheckClass.refusal({"state": "alive", "level": entry_level, "essences": [{"rated": best - 1}]}, pool),
				"stronger than this band", "band %d: an essence stronger than the cap is refused" % band)

	# ---------- summary --------------------------------------------------------
	for assertion in _assertions:
		if not (assertion as Dictionary).get("ok", false):
			failures += 1
			var msg: String = String((assertion as Dictionary).get("msg", ""))
			var got: String = String((assertion as Dictionary).get("got", ""))
			var want: String = String((assertion as Dictionary).get("want", ""))
			printerr("FAIL: %s\n   want: %s\n   got:  %s" % [msg, want, got])

	print("BandCheck regression: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


var _assertions: Array = []


func _expect_passes(got: String, label: String) -> int:
	_assertions.append({"ok": got.is_empty(), "msg": label, "want": "(empty)", "got": got})
	return 1


func _expect_refuses(got: String, contains: String, label: String) -> int:
	var ok: bool = not got.is_empty() and got.findn(contains) >= 0
	_assertions.append({"ok": ok, "msg": label, "want": "contains '%s'" % contains, "got": got})
	return 1
