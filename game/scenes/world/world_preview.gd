extends Node
## The world view on a live offline run: the training yard played by the reference pilots
## with a party of mixed races, classes and looks, to see sprites, telegraphs, effects and the
## character moments in the engine.
##   godot --path game res://scenes/world/world_preview.tscn -- --party 5
##   ... -- --shots ../shots/run_a.png@4,../shots/run_b.png@9   (PreviewCapture)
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
		if not args.has("--veteran"):
			# Fresh characters: every kill is a first kill, every slot is open for its orb.
			sheet["firstKills"] = []
			sheet["essences"] = []
		party.append({"slot": i, "sheet": sheet})
	var run_seed := PackedByteArray()
	for k in 32:
		run_seed.append((k * 37 + 11) & 0xFF)
	driver = LocalDriver.new()
	driver.autopilot = true
	add_child(driver)
	world = WorldView.new()
	add_child(world)
	world.bind(driver, null)
	world.moment.connect(func(kind: String, info: Dictionary) -> void: print("MOMENT ", kind, " ", info))
	driver.local_slot = 0
	driver.sim = Sim.create({"seed": run_seed, "rift": 0, "party": party})
	driver.started.emit(driver.sim)
	var shots := args.find("--tick-shots")
	if shots >= 0 and shots + 2 < args.size():
		_shoot_at_ticks(args[shots + 1], args[shots + 2])
	else:
		PreviewCapture.run(self)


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
	get_tree().quit(0)
