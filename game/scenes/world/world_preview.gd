extends Node
## The world view on a live offline run: the training yard played by the reference pilots
## with a party of mixed races, classes and looks, to see sprites, telegraphs, effects and the
## character moments in the engine.
##   godot --path game res://scenes/world/world_preview.tscn -- --party 5
##   ... -- --shots ../shots/run_a.png@4,../shots/run_b.png@9   (PreviewCapture)
##   ... -- --rift 1 --tier 4 --fast 6 --tick-shots ../shots/rime 3000,5200
##   ... -- --rift 1 --arena --bon 400 --tick-shots ../shots/hoarfang 200,400
##        (--rift: 0 training yard, 1 the Rimehollow, 2 the Lantern Caves; --tier: draw the
##        party's gear at that tier; --fast: step the sim that many times faster; --bon: the
##        sheets' BON, for a party that lives long enough to watch a warden's whole pattern;
##        --stats STR=300,BON=400: any sub-stats of the sheets; --seed N: another run seed)
##   ... -- --bell 7200 --fast 8 --quit-tick 900
##        (--bell <offset>: a Bell descent of Floor 1 entered that many Bell ticks after the ring,
##        offline, on a fixed Bell seed; --quit-tick: quit at that tick, for headless runs with
##        --sound-log, which prints what the music does)
## Presentation only: the run is an ordinary Sim stepped by a LocalDriver.

const PARTY: Array[Dictionary] = [
	{"base": "vanguard_b1", "race": "dwarf", "look": 2, "name": "Brannoc"},
	{"base": "striker_b1", "race": "elf", "look": 1, "name": "Ilwen"},
	{"base": "ranger_b1", "race": "dragonkin", "look": 3, "name": "Saresh"},
	{"base": "vanguard_b1", "race": "barbarian", "look": 0, "name": "Hrodna"},
	{"base": "striker_b1", "race": "beastfolk", "look": 1, "name": "Tamsk"},
]

var driver: LocalDriver = null
var world: WorldView = null


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var size := 3
	var at := args.find("--party")
	if at >= 0 and at + 1 < args.size():
		size = clampi(int(args[at + 1]), 1, PARTY.size())
	var party: Array = []
	for i in size:
		var p: Dictionary = PARTY[i]
		var sheet: Dictionary = Content.baseline(String(p["base"])).duplicate(true)
		sheet["race"] = p["race"]
		sheet["look"] = p["look"]
		sheet["name"] = p["name"]
		var bon := args.find("--bon")
		if bon >= 0 and bon + 1 < args.size():
			# A deeper body for the sheet (an input, like any sheet): to watch a long fight through.
			(sheet["stats"] as Dictionary)["BON"] = int(args[bon + 1])
		var stats := args.find("--stats")
		if stats >= 0 and stats + 1 < args.size():
			for pair: String in args[stats + 1].split(","):
				var kv := pair.split("=")
				if kv.size() == 2:
					(sheet["stats"] as Dictionary)[kv[0]] = int(kv[1])
		if not args.has("--veteran"):
			# Fresh characters: every kill is a first kill, every slot is open for its orb.
			sheet["firstKills"] = []
			sheet["essences"] = []
		party.append({"slot": i, "sheet": sheet})
	var rift := 0
	var rift_at := args.find("--rift")
	if rift_at >= 0 and rift_at + 1 < args.size():
		rift = int(args[rift_at + 1])
	if args.has("--arena"):
		rift = _stage_arena(rift)
	var fast := args.find("--fast")
	if fast >= 0 and fast + 1 < args.size():
		Engine.physics_ticks_per_second = 30 * maxi(1, int(args[fast + 1]))
		Engine.max_physics_steps_per_frame = 64
	var seed_n := 0
	var seed_at := args.find("--seed")
	if seed_at >= 0 and seed_at + 1 < args.size():
		seed_n = int(args[seed_at + 1])
	var run_seed := PackedByteArray()
	for k in 32:
		run_seed.append((k * 37 + 11 + seed_n * 7) & 0xFF)
	driver = LocalDriver.new()
	driver.autopilot = true
	add_child(driver)
	world = WorldView.new()
	add_child(world)
	world.bind(driver, null)
	var tier := args.find("--tier")
	if tier >= 0 and tier + 1 < args.size():
		world.tier_override = clampi(int(args[tier + 1]), 1, 5)
	world.moment.connect(func(kind: String, info: Dictionary) -> void: print("MOMENT ", kind, " ", info))
	driver.local_slot = 0
	var bell_at := args.find("--bell")
	if bell_at >= 0 and bell_at + 1 < args.size():
		driver.sim = Sim.create(SheetDriver.bell_config(run_seed, party, int(args[bell_at + 1])))
	else:
		driver.sim = Sim.create({"seed": run_seed, "rift": rift, "party": party})
	driver.started.emit(driver.sim)
	var quit_at := args.find("--quit-tick")
	if quit_at >= 0 and quit_at + 1 < args.size():
		var last := int(args[quit_at + 1])
		while driver.sim.tick < last and not driver.sim.is_over():
			await get_tree().process_frame
		print("QUIT at tick ", driver.sim.tick)
		SoundDirector.quit_when_silent(get_tree())
		return
	var shots := args.find("--tick-shots")
	if shots >= 0 and shots + 2 < args.size():
		_shoot_at_ticks(args[shots + 1], args[shots + 2])
	else:
		PreviewCapture.run(self)


## `--arena`: a sealed rift's party starts in its warden's arena (a preview-only copy of the
## rift's content with the arena listed first, so the start row falls in it), to watch the
## warden's whole pattern without walking the rift. The same staging the sim's tests use: a
## content entry, never a change to a running Sim.
static func _stage_arena(rift_number: int) -> int:
	var rift: Dictionary = Content.rift_by_number(rift_number).duplicate(true)
	if not rift.has("map"):
		return rift_number
	var map: Dictionary = rift["map"]
	var rooms: Array = map["rooms"]
	var arena: Dictionary = rooms[rooms.size() - 1]
	rooms.remove_at(rooms.size() - 1)
	rooms.push_front(arena)
	map["spawn_row"] = int(arena["y"]) + int(arena["h"]) - 3
	rift["number"] = 950 + rift_number
	Content.table("rifts")["preview_arena_%d" % rift_number] = rift
	return 950 + rift_number


## `--tick-shots <dir> <t1,t2,...>`: a screenshot on the first frame drawn at or after each tick.
## The run is deterministic, so the ticks the MOMENT lines print are the same every time.
func _shoot_at_ticks(dir: String, list: String) -> void:
	var ticks: Array[int] = []
	for t: String in list.split(","):
		ticks.append(int(t))
	ticks.sort()
	DirAccess.make_dir_recursive_absolute(dir)
	for t in ticks:
		while driver.sim.tick < t:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/tick_%05d.png" % [dir, t]
		get_viewport().get_texture().get_image().save_png(path)
		print("SHOT ", path, " at tick ", driver.sim.tick)
	SoundDirector.quit_when_silent(get_tree())
