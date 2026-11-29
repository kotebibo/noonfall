extends RefCounted
## The reference pilots' checks (P9 of the parallel work amendment): the cases that assert what
## Pilot.decide does, moved out of run_all.gd. The client lane owns this file and pilot.gd; run_all.gd
## runs these cases among its own, in its list's order, and counts their checks with its own. The
## golden run, the vectors and floor_cost stay in run_all.gd on Pilot.row and Pilot.record.

const Suite := preload("res://sim/tests/run_all.gd")
const PilotRun := preload("res://sim/pilot_run.gd")
const Resim := preload("res://sim/resim.gd")
## The cases here, by the names run_all.gd lists.
const NAMES: Array[String] = ["rimehollow_walk", "pilot_decide", "pilot_run_harness", "pilot_rimehollow"]

var _runner: Object                # run_all.gd: its _check counts and reports every check


func _init(runner: Object) -> void:
	_runner = runner


func _check(condition: bool, what: String) -> void:
	_runner.call("_check", condition, what)


func _eq(got: Variant, want: Variant, what: String) -> void:
	_runner.call("_eq", got, want, what)


## A pilot party of three walks from the entry tunnel to the arena: fights the hall's Yetis,
## lights both hall braziers, fights the den, and steps in until the arena seals.
func _test_rimehollow_walk() -> void:
	for seed_tag: int in [57, 58, 59]:
		_walk_rimehollow(seed_tag)


func _walk_rimehollow(seed_tag: int) -> void:
	# The route: the reference pilot (T-029's Pilot.decide, patience 0) follows the open doors,
	# lights the hall fires, keeps warm and fights its way to a sealed arena. The sheets carry
	# deep health so this tests the rift's route (doors, fires, seal), not the pilot's dodging,
	# which T-029 and the Margin Rule test (T-010) measure on the bare Baselines.
	var party: Array = []
	var ids: Array[String] = ["vanguard_b1", "striker_b1", "ranger_b1"]
	for k in 3:
		var s := Content.baseline(ids[k]).duplicate(true)
		party.append({"slot": k, "sheet": s})
	var sim := Sim.create({"seed": Suite._seed(seed_tag), "rift": Suite.RIME, "party": party})
	for k in 3:
		Suite._raise(sim, k, "BON", 200)
	while sim.seal_tick < 0 and not sim.is_over() and sim.tick < 9000:
		var row := PackedByteArray()
		for d in sim.delvers:
			row.append_array(Pilot.decide(sim, d.slot, 0))
		sim.step(row)
	_check(sim.seal_tick > 0, "seed %d: the party reaches the arena and it seals (tick %d)" % [seed_tag, sim.seal_tick])
	var inside := 0
	for d in sim.delvers:
		if d.alive() and sim._in_room(d.x, d.y, "arena"):
			inside += 1
	_check(inside >= 1, "the living stand in the arena")



## Pilot.decide returns valid C2 records, dodges away from a telegraph at patience 0,
## and never dodges when told not to.
func _test_pilot_decide() -> void:
	# A rift built for this test: a single goblin (the only telegraphing monster) spawns
	# within reach of the delver, so a telegraph fires in the first handful of ticks.
	Content.table("rifts")["test_pilot_telegraph"] = {
		"number": 911, "name": "Pilot Telegraph", "kind": "sealed", "floor": 0, "band": 1,
		"time_limit": 600, "arena": {"w": 160, "h": 160},
		"starts": [{"x": 80, "y": 80}],
		"monsters": [{"kind": "goblin", "x": 100, "y": 80, "role": "warden"}],
	}
	# Valid C2 records for every slot.
	var sim := Sim.create(Suite._config(Suite.TRIO, 31))
	for d in sim.delvers:
		var rec := Pilot.decide(sim, d.slot, 0)
		_eq(rec.size(), SimInput.SIZE, "record size for slot %d" % d.slot)
		_check(SimInput.valid(rec, 0), "record for slot %d is a valid C2" % d.slot)
	# No telegraphs on tick 0 of the training rift: decide matches record.
	var twin := Sim.create(Suite._config(Suite.TRIO, 31))
	for d in twin.delvers:
		_eq(Pilot.decide(twin, d.slot, 0), Pilot.record(twin, d.slot), "no telegraph -> same as record (slot %d)" % d.slot)
	# A goblin within reach produces a telegraph the pilot either flees or endures.
	var flawless := Sim.create({"seed": Suite._seed(32), "rift": 911, "party": Suite._party(["vanguard_b1"] as Array[String])})
	var brave := Sim.create({"seed": Suite._seed(32), "rift": 911, "party": Suite._party(["vanguard_b1"] as Array[String])})
	var dodged_flawless := false
	var dodged_brave := false
	for _t in 120:
		var row_a := PackedByteArray()
		row_a.append_array(Pilot.decide(flawless, 0, 0))
		var row_b := PackedByteArray()
		row_b.append_array(Pilot.decide(brave, 0, Pilot.NEVER_DODGES))
		if (row_a[2] & SimInput.DODGE) != 0:
			dodged_flawless = true
		if (row_b[2] & SimInput.DODGE) != 0:
			dodged_brave = true
		flawless.step(row_a)
		brave.step(row_b)
	_check(dodged_flawless, "the flawless pilot dodges a telegraph that threatens it")
	_check(not dodged_brave, "the never-dodges pilot never dodges")
	# Having dodged, the flawless pilot takes fewer hits than the never-dodges pilot.
	_check(flawless.delvers[0].hp >= brave.delvers[0].hp, "the flawless pilot ends with at least as much HP as the never-dodges pilot (%d vs %d)" % [flawless.delvers[0].hp, brave.delvers[0].hp])
	# A Vanguard with the active ready and a monster in the Shield Bash cone presses R.
	# Cooldown starts at 0 so the first in-reach tick qualifies.
	Content.table("rifts")["test_pilot_bash"] = {
		"number": 912, "name": "Pilot Bash", "kind": "sealed", "floor": 0, "band": 1,
		"time_limit": 600, "arena": {"w": 160, "h": 160},
		"starts": [{"x": 80, "y": 80}],
		"monsters": [{"kind": "training_dummy", "x": 96, "y": 80, "role": "warden"}],
	}
	var bash := Sim.create({"seed": Suite._seed(35), "rift": 912, "party": Suite._party(["vanguard_b1"] as Array[String])})
	var saw_bash := false
	for _t in 60:
		var r := Pilot.decide(bash, 0, 0)
		if (r[2] & Delver.ACTIVE_KEY) != 0:
			saw_bash = true
		bash.step(r)
	_check(saw_bash, "the Vanguard presses R when a target sits in its Shield Bash cone")
	_check(bash.delvers[0].active_cd > 0, "the active went on cooldown")
	Content.table("rifts").erase("test_pilot_bash")
	# A visible orb nearer than any monster pulls the pilot off the monster line.
	Content.table("rifts")["test_pilot_orb"] = {
		"number": 913, "name": "Pilot Orb", "kind": "sealed", "floor": 0, "band": 1,
		"time_limit": 600, "arena": {"w": 160, "h": 160},
		"starts": [{"x": 80, "y": 80}],
		"monsters": [{"kind": "training_dummy", "x": 140, "y": 80, "role": "warden"}],
	}
	var lure := Sim.create({"seed": Suite._seed(36), "rift": 913, "party": Suite._party(["vanguard_b1"] as Array[String])})
	# Plant a public orb just north of the delver: closer than the dummy at (140, 80).
	lure.orbs.append(Orb.drop(1000, "goblin", "green", -1, 80 << 16, 70 << 16))
	var pull := Pilot.decide(lure, 0, 0)
	_eq(pull[2], 0, "orb pickup is a plain move, no buttons")
	_eq(pull[1], 192, "aims north toward the orb")
	# A monster's shot aimed at the delver pulls a DODGE when react window allows it.
	Content.table("rifts")["test_pilot_shot"] = {
		"number": 914, "name": "Pilot Shot", "kind": "sealed", "floor": 0, "band": 1,
		"time_limit": 600, "arena": {"w": 320, "h": 160},
		"starts": [{"x": 80, "y": 80}],
		"monsters": [{"kind": "training_dummy", "x": 200, "y": 80, "role": "warden"}],
	}
	var shot := Sim.create({"seed": Suite._seed(38), "rift": 914, "party": Suite._party(["vanguard_b1"] as Array[String])})
	# Craft a shot flying east toward the delver, close enough to arrive in the react window.
	var proj := Projectile.new()
	proj.id = 9999
	proj.slot = -1
	proj.monster = shot.monsters[0].id
	# Muzzle 40 px west of the delver, flying east into it: the delver is at (80, 80).
	proj.x = 40 << 16
	proj.y = 80 << 16
	proj.dir = 0              # east (0 units)
	proj.speed = 5
	proj.range_px = 200
	proj.kind = "shot"
	shot.projectiles.append(proj)
	var react := Pilot.decide(shot, 0, 0)
	_check((react[2] & SimInput.DODGE) != 0, "a shot aimed at the delver pulls a dodge")
	# NEVER_DODGES never dodges a projectile.
	var brave_shot := Sim.create({"seed": Suite._seed(38), "rift": 914, "party": Suite._party(["vanguard_b1"] as Array[String])})
	var proj2 := Projectile.new()
	proj2.id = 9998
	proj2.slot = -1
	proj2.monster = brave_shot.monsters[0].id
	proj2.x = 40 << 16
	proj2.y = 80 << 16
	proj2.dir = 0
	proj2.speed = 5
	proj2.range_px = 200
	proj2.kind = "shot"
	brave_shot.projectiles.append(proj2)
	var brave_react := Pilot.decide(brave_shot, 0, Pilot.NEVER_DODGES)
	_check((brave_react[2] & SimInput.DODGE) == 0, "NEVER_DODGES ignores projectiles too")
	Content.table("rifts").erase("test_pilot_shot")
	# Regression guard: in a solo Striker training run, NEVER_DODGES decide matches
	# Pilot.record tick-for-tick. The Striker never triggers Shield Bash or Pinning Shot
	# (wrong class), its Sidestep only fires on telegraph threat (gated by patience),
	# and training_dummy drops no orb, so the two pilots must agree.
	var witness := Sim.create(Suite._config(["striker_b1"] as Array[String], 37))
	for _t in 300:
		var want := Pilot.row(witness)
		var got := Pilot.decide(witness, 0, Pilot.NEVER_DODGES)
		_eq(got, want, "solo Striker NEVER_DODGES matches Pilot.row at tick %d" % witness.tick)
		witness.step(want)
	Content.table("rifts").erase("test_pilot_telegraph")
	Content.table("rifts").erase("test_pilot_orb")


## pilot_run.play writes a .nfl + sheets sidecar that replays bit-for-bit under resim.
func _test_pilot_run_harness() -> void:
	var out_base := OS.get_user_data_dir() + "/t029_pilot_run"
	var ids: Array[String] = ["vanguard_b1", "striker_b1"]
	var summary := PilotRun.play(ids, 0, 33, 0, out_base, 1800)
	_check(not summary.has("error"), "harness plays: " + str(summary.get("error", "")))
	_check(summary.has("state") and String(summary["state"]).length() == 12, "summary carries a 12-hex state prefix")
	# Sidecar is the exact JSON shape resim expects.
	var sheets_text := FileAccess.get_file_as_string(out_base + ".sheets.json")
	var parsed: Variant = JSON.parse_string(sheets_text)
	_check(parsed is Array and (parsed as Array).size() == ids.size(), "sidecar is a JSON array of sheets")
	# The .nfl file replays bit-for-bit and matches a fresh in-memory run with the same inputs.
	var data := FileAccess.get_file_as_bytes(out_base + ".nfl")
	var log := Nfl.from_bytes(data)
	_eq(log.error, "", "the written .nfl parses")
	var res := Resim.replay(log, parsed)
	_check(not res.has("error"), "resim replays the written log: " + str(res.get("error", "")))
	_eq(String(res["outcome"]), summary["outcome"], "replay outcome matches")
	_eq(int(res["ticks"]), int(summary["ticks"]), "replay ticks match")
	# Determinism: a second play with the same arguments writes an identical .nfl.
	var twin_base := OS.get_user_data_dir() + "/t029_pilot_run_twin"
	PilotRun.play(ids, 0, 33, 0, twin_base, 1800)
	_eq(FileAccess.get_file_as_bytes(twin_base + ".nfl"), data, "two plays with the same inputs produce the same .nfl")
	# Changing patience changes the input stream (so the log, too).
	var patient_base := OS.get_user_data_dir() + "/t029_pilot_run_patient"
	PilotRun.play(ids, 0, 33, Pilot.NEVER_DODGES, patient_base, 1800)
	_check(FileAccess.get_file_as_bytes(patient_base + ".nfl") != data, "a different patience is a different run")


## T-029 in the Rimehollow: Pilot.decide's look-ahead (lead_ticks) reads every hit that many
## ticks later, the default is no look-ahead, the pilot rolls out of a mark it cannot walk out
## of, a Baseline party that never dodges fails the rift, and the flawless party walks the
## rooms to a sealed hall unhurt by any heavy hit.
func _test_pilot_rimehollow() -> void:
	var ids: Array[String] = ["vanguard_b1", "striker_b1", "ranger_b1"]
	# A mark on the Vanguard: landing 10 ticks out it cannot be walked out of; offline the
	# pilot walks for now, with 8 ticks of input delay it rolls now (it lands 2 after the input).
	var marked := func(land_in: int) -> Sim:
		var s := Suite._hall(ids, 61)
		var d := s.delvers[0]
		s.marks.append({"x": d.x, "y": d.y, "radius": 32, "land": s.tick + land_in, "total": 36, "damage": 52,
				"type": "cold", "snuff": 300, "by": Suite._warden(s).id, "kind": "hoarfang"})
		return s
	var offline: Sim = marked.call(10)
	var late: Sim = marked.call(10)
	var rec_offline := Pilot.decide(offline, 0, 0)
	_eq(rec_offline, Pilot.decide(offline, 0, 0, 0), "lead_ticks defaults to 0")
	_check((rec_offline[2] & SimInput.DODGE) == 0, "offline, a mark 10 ticks out is walked from, not rolled")
	var rec_late := Pilot.decide(late, 0, 0, 8)
	_check((rec_late[2] & SimInput.DODGE) != 0, "with 8 ticks of look-ahead the same mark is rolled through now")
	# The look-ahead is a shift of the clock: lead 8 on a mark 12 out decides as lead 0 on one 4 out.
	var far: Sim = marked.call(12)
	var near: Sim = marked.call(4)
	_eq(Pilot.decide(far, 0, 0, 8), Pilot.decide(near, 0, 0, 0), "lead 8 on a mark 12 ticks out = lead 0 on one 4 ticks out")
	# Never dodging, a Baseline party does not clear the rift.
	var party: Array = []
	for k in 3:
		party.append({"slot": k, "sheet": Content.baseline(ids[k]).duplicate(true)})
	var brave := Sim.create({"seed": Suite._seed(62), "rift": Suite.RIME, "party": party})
	while not brave.is_over() and brave.tick < 14400:
		var row := PackedByteArray()
		for d in brave.delvers:
			row.append_array(Pilot.decide(brave, d.slot, Pilot.NEVER_DODGES))
		brave.step(row)
	_check(String(brave.result()["outcome"]) != "clear", "the never-dodges pilot fails the Rimehollow (%s at %d)" % [String(brave.result()["outcome"]), brave.tick])
	# The flawless party: through the hall and the den, both hall fires lit, into a sealed hall
	# with every delver standing and no heavy hit taken.
	var sim := Sim.create({"seed": Suite._seed(63), "rift": Suite.RIME, "party": party})
	var heavy := 0
	while sim.seal_tick < 0 and not sim.is_over() and sim.tick < 6000:
		var row := PackedByteArray()
		for d in sim.delvers:
			row.append_array(Pilot.decide(sim, d.slot, 0))
		sim.step(row)
		for e: Dictionary in sim.events:
			if String(e.get("type", "")) == "hit" and int(e.get("amount", 0)) >= 40 and int(e.get("target", -1)) < 3 and int(e.get("by", -1)) >= 3:
				heavy += 1
	_check(sim.seal_tick > 0, "the flawless party reaches the warden's hall and it seals (tick %d)" % sim.seal_tick)
	var standing := 0
	for d in sim.delvers:
		if d.alive() and sim._in_room(d.x, d.y, "arena"):
			standing += 1
	_eq(standing, 3, "all three stand inside the sealed hall")
	_eq(heavy, 0, "no heavy hit lands on the way")
