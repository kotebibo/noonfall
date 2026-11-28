class_name Content
## Loads the content data (contract C7) from res://data/*.json into plain dictionaries.
## JSON numbers arrive as floats, so every whole number is converted back to int here,
## once, at load. Nothing in the simulation ever sees a float.

static var _cache: Dictionary = {}


static func table(name: String) -> Dictionary:
	if not _cache.has(name):
		var f := FileAccess.open("res://data/%s.json" % name, FileAccess.READ)
		if f == null:
			push_error("Content: cannot read res://data/%s.json" % name)
			_cache[name] = {}
		else:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			_cache[name] = _ints(parsed) if parsed is Dictionary else {}
	return _cache[name]


## A band's Baseline sheet (C9 form), for tests and reference pilots only: "vanguard_b1".
static func baseline(id: String) -> Dictionary:
	return table("baselines").get(id, {})


static func class_def(id: String) -> Dictionary:
	return table("classes").get(id, {})


static func race(id: String) -> Dictionary:
	return table("races").get(id, {})


static func item(id: String) -> Dictionary:
	return table("items").get(id, {})


static func essence(id: String) -> Dictionary:
	return table("essences").get(id, {})


static func monster(id: String) -> Dictionary:
	return table("monsters").get(id, {})


## The 37 sub-stat codes in C10 index order.
static func stat_order() -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in table("stats").get("stats", []):
		out.append(String(row.get("code", "")))
	return out


## Rifts are keyed by their string id; the .nfl header stores the numeric id.
static func rift_by_number(number: int) -> Dictionary:
	var rifts := table("rifts")
	var keys := rifts.keys()
	keys.sort()
	for key: String in keys:
		var r: Dictionary = rifts[key]
		if int(r.get("number", -1)) == number:
			return r
	return {}


## Floors are keyed by id (C7, floors.json); a Bell descent's config and header carry the number.
static func floor_by_number(number: int) -> Dictionary:
	var floors := table("floors")
	var keys := floors.keys()
	keys.sort()
	for key: String in keys:
		var f: Dictionary = floors[key]
		if int(f.get("number", -1)) == number:
			return f
	return {}


static func clear_cache() -> void:
	_cache.clear()


## Canonical JSON: keys sorted, no whitespace, integers and strings only.
## Used for sheet hashes, so two implementations must agree byte for byte.
static func canonical_json(value: Variant) -> String:
	if value is Dictionary:
		var d: Dictionary = value
		var keys := d.keys()
		keys.sort()
		var parts: PackedStringArray = []
		for key: Variant in keys:
			parts.append("%s:%s" % [_quote(str(key)), canonical_json(d[key])])
		return "{" + ",".join(parts) + "}"
	if value is Array:
		var parts: PackedStringArray = []
		for item: Variant in value:
			parts.append(canonical_json(item))
		return "[" + ",".join(parts) + "]"
	if value is String:
		return _quote(value)
	if value is bool:
		return "true" if value else "false"
	return str(int(value))


## The sheet hash (contract C9): SHA-256 of canonical_json(sheet) + "#" + sim version.
static func sheet_hash(sheet: Dictionary, sim_version: int) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update((canonical_json(sheet) + "#" + str(sim_version)).to_utf8_buffer())
	return ctx.finish()


## A deep copy of parsed JSON with every whole-number float turned back into an int.
## A float with a fraction is left as it is, so a check for int refuses it.
static func ints(value: Variant) -> Variant:
	return _ints(value.duplicate(true) if value is Dictionary or value is Array else value)


static func _quote(s: String) -> String:
	return "\"" + s.replace("\\", "\\\\").replace("\"", "\\\"") + "\""


static func _ints(value: Variant) -> Variant:
	if value is Dictionary:
		var d: Dictionary = value
		for key: Variant in d.keys():
			d[key] = _ints(d[key])
		return d
	if value is Array:
		var a: Array = value
		for k in a.size():
			a[k] = _ints(a[k])
		return a
	if typeof(value) == TYPE_FLOAT and value == int(value):
		return int(value)
	return value
