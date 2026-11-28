extends SceneTree
## The public re-build of a revealed Bell (contract C12, T-058). After the reveal anyone can take
## the seed from GET /api/bells/:id (or the chain's Bell account), check it against the
## commitment published before the Bell, and rebuild every floor of that Bell exactly as the
## simulation built it for every party:
##
##   godot --headless --path game -s res://net/bell_floors.gd -- --bell-seed <64 hex>
##       [--commitment <64 hex>] [--cooldown <mask>] [--out floors.json]
##
## It prints (or writes) JSON:
##   {"commitment": "<SHA-256 of the seed>", "commitmentOk": true | null,
##    "floors": [{"floor": 1, "seed": "<floor seed>", "layoutHash": "<64 hex>", "rooms": 41,
##                "opening": {"rift": "rimehollow" | null, "number", "quakeTick" | null, "anchorDraw"}}]}
## `layoutHash` is SHA-256 of the canonical JSON (Content.canonical_json) of Floorgen.build for
## the floor's seed: the same floor Sim.create builds for a Bell descent of that Bell, so two
## parties, the server and a stranger can compare one hash. `--cooldown` is the Bell's rift
## cooldown (GET /api/bells/:id riftCooldown); without it the opening assumes none.
## Exit code 0, or 1 with {"error": "..."} for a bad argument.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var opts := {}
	for i in args.size() - 1:
		if (args[i] as String).begins_with("--"):
			opts[(args[i] as String).substr(2)] = args[i + 1]
	var result := rebuild(str(opts.get("bell-seed", "")), str(opts.get("commitment", "")), int(str(opts.get("cooldown", "0"))))
	var text := JSON.stringify(result)
	var out := str(opts.get("out", ""))
	if out.is_empty():
		print(text)
	else:
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f == null:
			printerr("bell_floors: cannot write " + out)
			quit(1)
			return
		f.store_string(text)
		f.close()
	quit(1 if result.has("error") else 0)


## The rebuild of every floor the Bell rebuilds (floors.json `rebuilt` 1) that the simulation can
## generate, in floor order.
static func rebuild(bell_hex: String, commitment_hex: String = "", cooldown: int = 0) -> Dictionary:
	var bell_seed := bell_hex.hex_decode()
	if bell_hex.length() != 64 or bell_seed.size() != 32:
		return {"error": "--bell-seed is not 64 hex digits"}
	var commitment := Seeds.commitment(bell_seed).hex_encode()
	var floors: Array = []
	var table := Content.table("floors")
	var numbers: Array[int] = []
	for id: String in table:
		var f: Dictionary = table[id]
		if int(f.get("rebuilt", 0)) == 1 and String(f.get("generator", "")) == "compass_rose":
			numbers.append(int(f["number"]))
	numbers.sort()
	for n in numbers:
		var f := Content.floor_by_number(n)
		var floor_seed := Seeds.floor_seed(bell_seed, n)
		var built := Floorgen.build(f, floor_seed)
		var o := Seeds.opening(floor_seed, f, cooldown)
		floors.append({
			"floor": n, "seed": floor_seed.hex_encode(), "layoutHash": layout_hash(built),
			"rooms": (built["rooms"] as Array).size(),
			"opening": {"rift": null if String(o["rift"]).is_empty() else o["rift"], "number": o["number"],
					"quakeTick": null if String(o["rift"]).is_empty() else o["quake_tick"], "anchorDraw": o["anchor_draw"]},
		})
	return {"commitment": commitment, "commitmentOk": null if commitment_hex.is_empty() else commitment_hex.to_lower() == commitment,
			"floors": floors}


## SHA-256 of a built floor's canonical JSON, 64 hex.
static func layout_hash(built: Dictionary) -> String:
	return Seeds.sha256(Content.canonical_json(built).to_utf8_buffer()).hex_encode()
