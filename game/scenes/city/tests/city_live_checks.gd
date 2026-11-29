extends SceneTree
## The city against net's real server, end to end (T-139). Starts the live server harness
## (live_server.mts: server/src/index.ts with the city of server/src/city/, on the chain's
## in-memory program), drives CityService through every city flow as the screens do, then opens
## every city page and tab on the live data. Fails on any field a screen reads that the server
## does not send in that shape, on any refusal code or price that differs from what the screens
## expect, and on any script error while the screens draw live data. Run from tools/:
##   tools/test-city-live.cmd   (Windows)   or   tools/test-city-live.sh
## or headless:
##   godot --headless --path game -s res://scenes/city/tests/city_live_checks.gd [-- --node <node> --port <n>]
## `-- --server <url> --fixture-file <file>` uses a harness already running instead.
## Ends with ALL CITY LIVE CHECKS PASSED, or exits with code 1. Routes another lane has not built
## yet answer "not yet available" (CityService "unavailable"): each is listed with what it waits
## on, and one that starts answering fails until the screen's not-yet-available state is removed.
## The same shapes are checked on CityMock, so the offline stand-in never drifts from the server.

const BOOT_TIMEOUT_S := 60.0
const RUN_TIMEOUT_S := 420.0

## What each not-yet-available answer waits on.
const WAITS := {
	"temple/delete": "chain T-098 (the deleteEssence hook)",
	"heir": "chain T-099 (POST /api/characters/:asset/heir)",
	"surrender": "chain T-098 (POST /api/characters/:asset/surrender)",
	"purse": "chain T-095 (POST /api/wallets/:wallet/purse)",
	"items": "chain T-100 (GET /api/items/:asset)",
	"wallet items": "chain T-100 and T-095 (the wallet view's items, owed and purse)",
	"epitaphs": "chain T-069 (GET /api/epitaphs)",
}

## The shapes the screens read (a leading "?" allows null).
const CITY := {"asset": "str", "balance": "int", "earned": "int", "marked": "int", "worn": "dict", "pack": "array",
	"buttons": "dict", "vault": "dict", "pieces": "dict", "heir": "str", "heirloom": "?str", "finds": "array",
	"inheritance": "array", "tithe": "dict", "board": "int", "bound": "dict"}
const VAULT := {"slots": "int", "goods": "array"}
const PIECE := {"id": "str", "pattern": "str", "tier": "int", "wear": "int", "durability": "int", "repairs": "int", "appraised": "bool"}
const TITHE := {"year": "int", "bellsEntered": "int", "dueAt": "int", "bellsLeft": "int", "rate": "int", "amount": "int",
	"deferralsLeft": "int", "deferred": "?dict", "deferring": "?int", "debt": "?dict", "barred": "bool", "paid": "array", "condemns": "bool"}
const DEBT := {"amount": "int", "grace": "int", "condemnAfter": "int", "year": "int"}
const FIND := {"id": "int", "item": "str", "from": "str", "name": "str", "assay": "int", "keep": "int", "bounty": "int", "heirloom": "bool"}
const ESTATE := {"from": "str", "name": "str", "state": "str", "owed": "int", "goods": "array", "returned": "array", "forfeitAt": "int"}
const PRICES := {"goods": "dict", "services": "dict", "next": "array"}
const GOOD := {"price": "int", "where": "str"}
const STOCK := {"id": "str", "count": "int", "price": "int"}
const GRADE := {"soul": "int", "guild": "int", "passed": "int", "essences": "array"}
const MINE := {"listings": "array", "sales": "array", "gate": "dict"}
const GATE := {"ageDays": "int", "bells": "int", "listingsThisWeek": "int", "open": "bool"}
const BOARD := {"listings": "array"}
const LISTING := {"listing": "str", "seller": "str", "item": "dict", "price": "int", "fee": "int", "listedBell": "int", "expiresBell": "int", "state": "str"}
const ROOM := {"code": "str", "state": "str", "bell": "int", "tether": "bool", "players": "array", "host": "int"}
const TETHERED := {"code": "str", "bell": "int", "tether": "bool", "paid": "array"}
const SHARDS := {"balance": "int", "earned": "int", "marked": "int", "entries": "array"}
const VIEW := {"asset": "str", "owner": "str", "state": "str", "race": "str", "class": "str", "name": "str", "level": "int", "essences": "array", "bellsEntered": "int"}

## Every page of the city, each with its tabs (the panels' TABS).
const PAGES: Array[String] = ["map", "stalls", "smithy", "temple", "guild_desk", "tithe", "wall", "assay", "bank", "market",
	"guild_hall", "greenstall", "pack", "gear", "wallet", "mark_house", "pact_ring", "brood_house"]


## Script errors while the screens draw are failures: Logger (Godot 4.5+) sees them all.
class Catcher:
	extends Logger
	var errors: Array[String] = []
	var _lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT and not file.begins_with("res://"):
			return
		_lock.lock()
		errors.append("%s:%d %s: %s" % [file, line, function, rationale if not rationale.is_empty() else code])
		_lock.unlock()

	func take() -> Array[String]:
		_lock.lock()
		var out := errors.duplicate()
		errors.clear()
		_lock.unlock()
		return out


var _failures: Array[String] = []
var _waiting: Array[String] = []
var _gaps: Array[String] = []
var _checks: int = 0
var _started: bool = false
var _finished: bool = false
var _elapsed: float = 0.0
var _pid: int = -1
var _fx: Dictionary = {}
var _catcher: Catcher = null
## The autoloads and the city's scripts, reached at run time: a `-s` script is compiled before the
## autoloads exist, so it never names them (nor the panels, which do).
var _cs: Node = null
var _api: Node = null
var _wallet: Node = null
var _chars: Node = null
var _CS: Script = null
var _scripts: Dictionary = {}
## The suite's name in its last line, and what the harness is started with (the lobby's check,
## lobby_live_checks.gd, extends this one with its own).
var suite: String = "CITY LIVE"
var harness_args: Array = []
var fixture_name: String = "city_live_fixture.json"


func _init() -> void:
	_catcher = Catcher.new()
	OS.add_logger(_catcher)


func _process(delta: float) -> bool:
	_elapsed += delta
	if not _started:
		_started = true
		_main()
	elif not _finished and _elapsed > RUN_TIMEOUT_S:
		_fail("the check did not finish in %d s" % int(RUN_TIMEOUT_S))
		_finish()
	return false


func _main() -> void:
	_cs = root.get_node("/root/CityService")
	_api = root.get_node("/root/Api")
	_wallet = root.get_node("/root/Wallet")
	_chars = root.get_node("/root/Characters")
	_CS = load("res://autoload/city_service.gd")
	if await _boot():
		await _flows()
		await _screens()
	_mock_shapes()
	_finish()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	for e in _catcher.take():
		_fail("script error: " + e)
	if _pid > 0:
		OS.kill(_pid)
	for w in _waiting:
		print("NOT YET AVAILABLE: ", w)
	for g in _gaps:
		print("ASKED OF ANOTHER LANE: ", g)
	if _failures.is_empty():
		print("ALL %s CHECKS PASSED (%d checks, %d routes not yet available)" % [suite, _checks, _waiting.size()])
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL: ", f)
		printerr("%d of %d %s checks failed" % [_failures.size(), _checks, suite.to_lower()])
		quit(1)


# ---------------------------------------------------------------- the server

func _arg(name: String, fallback: String = "") -> String:
	var args := OS.get_cmdline_user_args()
	var at := args.find(name)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else fallback


## Starts the harness (or reads the one given), waits for its fixture, and points the autoloads at it.
func _boot() -> bool:
	var file := _arg("--fixture-file")
	if file.is_empty():
		var node := _arg("--node", OS.get_environment("NODE_BIN") if not OS.get_environment("NODE_BIN").is_empty() else "node")
		var port := int(_arg("--port", str(18500 + OS.get_process_id() % 400)))
		file = OS.get_user_data_dir().path_join(fixture_name)
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
		var harness := ProjectSettings.globalize_path("res://scenes/city/tests/live_server.mts")
		_pid = OS.create_process(node, ["--disable-warning=ExperimentalWarning", harness, "--port", str(port), "--out", file, "--ttl", str(int(RUN_TIMEOUT_S) + 60)] + harness_args)
		if _pid <= 0:
			_fail("could not start the live server harness with %s (set NODE_BIN or pass -- --node <path>)" % node)
			return false
		print("city live: started the server harness (pid %d, port %d)" % [_pid, port])
	var waited := 0.0
	while waited < BOOT_TIMEOUT_S:
		if FileAccess.file_exists(file):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
			if parsed is Dictionary and (parsed as Dictionary).has("base"):
				_fx = parsed
				break
		if _pid > 0 and not OS.is_process_running(_pid):
			_fail("the live server harness exited before it was ready (is pnpm install done?)")
			return false
		await create_timer(0.25).timeout
		waited += 0.25
	if _fx.is_empty():
		_fail("the live server harness was not ready in %d s" % int(BOOT_TIMEOUT_S))
		return false
	_api.set("base_url", String(_fx["base"]))
	for n: Node in [_chars, _cs]:
		n.set("offline_mock", false)
		n.set("decided", true)
		n.set("mock_reason", "")
	_as("a")
	var probe: Dictionary = await _cs.call("prices")
	return _ok(bool(probe["ok"]), "the live server answers GET /api/city/prices (%s)" % _words(probe))


## Signs the client in as one of the harness's wallets.
func _as(who: String) -> void:
	var w: Dictionary = (_fx["wallets"] as Dictionary)[who]
	for n: Node in [_wallet, _chars]:
		n.set("public_key", String(w["key"]))
		n.set("session", String(w["session"]))


func _asset(who: String) -> String:
	return String((_fx["characters"] as Dictionary)[who])


# ---------------------------------------------------------------- checks

func _ok(cond: bool, what: String) -> bool:
	_checks += 1
	if not cond:
		_failures.append(what)
	return cond


func _fail(what: String) -> void:
	_checks += 1
	_failures.append(what)


## The keys a screen reads, each of its type ("?" first allows null). Extra keys are fine.
func _keys(v: Variant, spec: Dictionary, what: String) -> bool:
	if not v is Dictionary:
		return _ok(false, "%s is an object (got %s)" % [what, type_string(typeof(v))])
	var d: Dictionary = v
	var good := true
	for k: String in spec:
		var want := String(spec[k])
		var nullable := want.begins_with("?")
		want = want.trim_prefix("?")
		if not d.has(k):
			good = _ok(false, "%s has `%s`" % [what, k]) and good
			continue
		var x: Variant = d[k]
		if x == null:
			good = _ok(nullable, "%s `%s` is not null" % [what, k]) and good
			continue
		var fits := false
		match want:
			"int": fits = x is int or (x is float and float(x) == floorf(float(x)))
			"str": fits = x is String
			"bool": fits = x is bool
			"dict": fits = x is Dictionary
			"array": fits = x is Array
		good = _ok(fits, "%s `%s` is a %s (got %s)" % [what, k, want, type_string(typeof(x))]) and good
	return good


## A success: the route answered 2xx with no refusal.
func _done(res: Dictionary, what: String) -> bool:
	return _ok(bool(res["ok"]), "%s succeeds (got %s %s: %s)" % [what, res["status"], res["error"], _words(res)])


## A refusal with its code, its status and the fields its words need.
func _refused(res: Dictionary, code: String, status: int, what: String, fields: Array = []) -> bool:
	var good := _ok(String(res["error"]) == code and int(res["status"]) == status,
		"%s is refused %d %s (got %s %s)" % [what, status, code, res["status"], res["error"]])
	var r: Dictionary = res["refusal"]
	for f: String in fields:
		good = _ok(r.has(f), "%s's refusal carries `%s`" % [what, f]) and good
	good = _ok(not _words(res).begins_with("Refused ("), "%s has plain words (%s)" % [what, _words(res)]) and good
	return good


## A route another lane has not built: "not yet available" today, listed with what it waits on.
func _wait(key: String, res: Dictionary, what: String) -> void:
	_checks += 1
	if _unavail(res):
		_waiting.append("%s: waits on %s" % [what, WAITS[key]])
		_ok(_words(res).begins_with("Not yet available"), "%s reads as not yet available" % what)
	elif bool(res["ok"]):
		_failures.append("%s now answers: replace its not-yet-available state on the screen and drop it from WAITS" % what)
	else:
		_failures.append("%s answers %s %s, neither a result nor not yet available" % [what, res["status"], res["error"]])


func _script(name: String) -> Script:
	if not _scripts.has(name):
		_scripts[name] = load("res://scenes/city/%s.gd" % name)
	return _scripts[name]


func _words(res: Dictionary) -> String:
	return String(_CS.call("words", res))


func _unavail(res: Dictionary) -> bool:
	return bool(_CS.call("is_unavailable", res))


func _truthy(v: Variant) -> bool:
	return bool(_CS.call("truthy", v))


func _shortfall(r: Dictionary) -> int:
	return int(_CS.call("shortfall", r))


func _uuid() -> String:
	return String(_CS.call("uuid4"))


func _path(asset: String, sub: String) -> String:
	return "/api/characters/%s/%s" % [asset, sub]


func _state(asset: String) -> Dictionary:
	var res: Dictionary = await _cs.call("city", asset)
	return res["data"] if bool(res["ok"]) and res["data"] is Dictionary else {}


func _act(asset: String, sub: String, body: Dictionary = {}, method: String = "POST") -> Dictionary:
	var res: Dictionary = await _cs.call("character_act", asset, sub, body, method)
	return res


static func _balance(res: Dictionary) -> int:
	return int((res["data"] as Dictionary).get("balance", -1)) if res["data"] is Dictionary else -1


static func _count(list: Variant, id: String) -> int:
	var n := 0
	if list is Array:
		for g: Variant in list:
			if g is Dictionary and String((g as Dictionary).get("id", "")) == id and not (g as Dictionary).has("ref"):
				n += int((g as Dictionary).get("count", 1))
	return n


static func _holds(list: Variant, key: String) -> bool:
	if list is Array:
		for g: Variant in list:
			if CityItems.key_of(g) == key:
				return true
	return false


# ---------------------------------------------------------------- the flows

func _flows() -> void:
	var a := _asset("a")
	_as("a")
	var view: Dictionary = await _chars.call("character", a)
	_keys(view, VIEW, "the character view (C5)")
	var race := String(view.get("race", ""))
	var mod := CityItems.modifier(race, "service")

	# ---- prices: the screens price with content and CityMock.SERVICES; the server's must agree.
	var p: Dictionary = await _cs.call("prices")
	if _keys(p["data"], PRICES, "GET /api/city/prices"):
		var goods: Dictionary = (p["data"] as Dictionary)["goods"]
		for id: String in goods:
			var g: Dictionary = goods[id]
			_keys(g, GOOD, "the price of %s" % id)
			if String(g.get("where", "")) == "stall":
				_ok(int(g["price"]) == int(Content.item(id).get("price", -1)), "%s's stall price %d is the content's" % [id, int(g["price"])])
			elif g.get("tiers") is Dictionary:
				var pattern := String(CityItems.patterns(id).keys()[0]) if not CityItems.patterns(id).is_empty() else ""
				for t: String in g["tiers"]:
					var mine := CityItems.list_price({"id": id, "pattern": pattern, "tier": int(t), "kind": "equipment"})
					_ok(int((g["tiers"] as Dictionary)[t]) == mine, "%s tier %s lists at %d on both sides (client %d)" % [id, t, int((g["tiers"] as Dictionary)[t]), mine])
			else:
				_fail("the smithy's %s has its tiers" % id)
		var services: Dictionary = (p["data"] as Dictionary)["services"]
		for name: String in ["board", "appraisal", "search", "vault_slots", "heirloom_seal", "cure", "deletion"]:
			_ok(int(services.get(name, -1)) == int(CityMock.SERVICES.get(name, -2)), "the %s price %s is the screens' %s" % [name, services.get(name), CityMock.SERVICES.get(name)])
		_ok(int(services.get("tether", -1)) == CityMock.TETHER, "the Tether is 1,500 on both sides")

	# ---- the city state
	var st := await _state(a)
	_city_shape(st, "Brannoc's city state")
	var b := int(st.get("balance", 0))
	var bound := CityItems.bound_of(st, view)
	_ok(bound.has("torch") and bound.has("ration"), "the bound kit is the class start's torch and rations (%s)" % JSON.stringify(bound))
	# T-141 (1): the server's own `bound`, which the screens now read (T-144).
	var start := {}
	for s0: Dictionary in Content.class_def(String(view["class"])).get("start", []):
		var sid := String(s0.get("id", ""))
		if CityItems.entry(sid).get("kind", "") in ["weapon", "armour"] or sid == "plain_clothes" or sid == String(Content.class_def(String(view["class"])).get("weapon", "")):
			continue
		start[sid] = int(start.get(sid, 0)) + int(s0.get("count", 1))
	if _ok(st.get("bound") is Dictionary, "the city state carries `bound` (T-141)"):
		_ok(JSON.stringify(st["bound"]) == JSON.stringify(bound), "the screens read the server's bound (%s)" % JSON.stringify(st["bound"]))
		for sid: String in start:
			_ok(int((st["bound"] as Dictionary).get(sid, 0)) == int(start[sid]), "the bound %s is the class start's %d" % [sid, int(start[sid])])

	# ---- stalls
	var res := await _act(a, "buy", {"id": "torch", "count": 1})
	if _done(res, "buying a torch"):
		_ok(_balance(res) == b - 300, "a torch costs its list 300, never marked up")
		b = _balance(res)
	res = await _act(a, "buy", {"id": "torch", "count": 1})
	if _refused(res, "carry", 409, "a third torch", ["limit"]):
		_ok(int(res["refusal"]["limit"]) == CityItems.carry("torch"), "the torch's carry limit is the content's")
	res = await _act(a, "buy", {"id": "grand_draught", "count": 3, "to": "vault"})
	if _refused(res, "short", 409, "three grand draughts", ["need", "balance"]):
		var lacks := int(res["refusal"]["need"]) - int(res["refusal"]["balance"])
		_ok(_words(res) == "Short by %s shards." % CityItems.shards(lacks), "short reads the shortfall, need minus balance (%s)" % _words(res))
	res = await _act(a, "buy", {"id": "flare", "count": 5, "to": "vault"})
	_done(res, "five flares into the vault")
	b = _balance(res) if bool(res["ok"]) else b

	# ---- the smithy
	res = await _act(a, "buy", {"id": "body", "pattern": "mail", "tier": 1, "count": 1, "to": "pack"})
	var mail := ""
	if _done(res, "a tier-1 mail body from the smithy"):
		mail = String((res["data"] as Dictionary).get("ref", ""))
		_ok(mail.begins_with("g:"), "a smithy piece is a good with a ref (%s)" % mail)
		_keys(((res["data"] as Dictionary)["pieces"] as Dictionary).get(mail), PIECE, "the piece's row in `pieces`")
		_ok(_balance(res) == b - CityItems.list_price({"id": "body", "pattern": "mail", "tier": 1, "kind": "equipment"}), "the mail body costs the screens' list price")
		b = _balance(res)
	_refused(await _act(a, "buy", {"id": "body", "pattern": "mail", "tier": 3, "count": 1}), "not_sold", 409, "a tier-3 piece from a smithy")
	_refused(await _act(a, "buy", {"id": "riftkey", "count": 1}), "not_sold", 409, "a riftkey at a stall")

	# ---- the common rules: the owner's session, a request id once
	_as("b")
	_refused(await _act(a, "buy", {"id": "ration", "count": 1}), "not_owner", 403, "another wallet's purchase")
	_wallet.set("session", "no-such-session")
	_refused(await _act(a, "buy", {"id": "ration", "count": 1}), "session", 401, "a purchase without a session")
	_as("a")
	var once := {"id": "flare", "count": 1, "request": _uuid()}
	var first := await _act(a, "sell", once)
	var again := await _act(a, "sell", once)
	if _done(first, "selling a flare from the vault") and _done(again, "the same request again"):
		_ok(_balance(again) == _balance(first) and _balance(first) == b + CityItems.assay({"id": "flare"}), "a replayed request pays once, at the screens' assay")
		b = _balance(first)

	# ---- the Assay House
	_refused(await _act(a, "sell", {"id": String(Content.class_def(String(view["class"])).get("weapon", "axe_shield")), "count": 1}), "bound", 409, "selling the kit's weapon")
	if not mail.is_empty():
		res = await _act(a, "sell", {"ref": mail})
		if _done(res, "selling the mail body"):
			_ok(_balance(res) == b + CityItems.assay({"id": "body", "pattern": "mail", "tier": 1, "kind": "equipment"}), "the Assay House pays the screens' assay for a piece")
			b = _balance(res)
		var stock: Dictionary = await _cs.call("get_route", "/api/city/assay")
		var row: Dictionary = {}
		if _ok(bool(stock["ok"]) and stock["data"] is Array, "GET /api/city/assay is a list"):
			for s: Variant in stock["data"]:
				_keys(s, STOCK, "an Assay House stock row")
				if s is Dictionary and String((s as Dictionary).get("ref", "")) == mail:
					row = s
		if _ok(not row.is_empty(), "the sold piece is on the Assay House's shelf"):
			if not row.get("piece") is Dictionary:
				_gaps.append("net: the Assay House stock row of a piece has no `piece` (pattern, tier, wear): the shelf shows only its kind")
			res = await _act(a, "buy", {"from": "assay", "ref": mail, "count": 1, "to": "pack"})
			if _done(res, "buying it back from the house's stock"):
				_ok(_balance(res) == b - int(row["price"]), "the stock sells at its listed price")
				b = _balance(res)
		res = await _act(a, "appraise", {"ref": mail})
		if _done(res, "appraising the mail body"):
			var item: Dictionary = (res["data"] as Dictionary).get("item", {})
			_ok(bool(item.get("appraised", false)) and bool((((res["data"] as Dictionary)["pieces"] as Dictionary)[mail] as Dictionary).get("appraised", false)), "an appraisal certifies the piece")
			_ok(_balance(res) == b - CityItems.priced(int(CityMock.SERVICES["appraisal"]), mod), "an appraisal costs 3,000 with the race's modifier")
			b = _balance(res)
	res = await _act(a, "search", {"id": "flare"})
	if _done(res, "a search of the flares' sales"):
		_keys((res["data"] as Dictionary).get("search"), {"id": "str", "sales": "array", "asks": "array"}, "a search's answer")
		_ok(_balance(res) == b - CityItems.priced(int(CityMock.SERVICES["search"]), mod), "a search costs 30 with the modifier")
		b = _balance(res)

	# ---- the finder's choice (C19) and the forge
	st = await _state(a)
	var finds: Array = st.get("finds", [])
	var found := ""
	if _ok(finds.size() == 1, "Brannoc has the find from Ysolde's remains (%d)" % finds.size()):
		var f: Dictionary = finds[0]
		_keys(f, FIND, "a find at the Guild")
		found = String(f.get("item", ""))
		# T-141 (3): the find names its dead, and its piece has a row in `pieces` (T-144).
		var dead_view: Dictionary = await _chars.call("character", String(f.get("from", "")))
		_ok(String(f.get("name", "")) == "Ysolde" and String(dead_view.get("name", "Ysolde")) == "Ysolde", "the find names its dead: %s" % f.get("name"))
		if _ok((st["pieces"] as Dictionary).has(found), "the find's piece %s has its row in the city state's pieces" % found):
			# What the bank's find row draws: the piece's row with kind equipment (CityPanel.thing).
			var row: Dictionary = ((st["pieces"] as Dictionary)[found] as Dictionary).duplicate()
			row["kind"] = "equipment"
			var shown := CityItems.name_of(row)
			_ok(shown != "A good piece" and shown.contains("I"), "the bank names the find's piece (%s)" % shown)
		var value := CityItems.assay({"id": "body", "pattern": "mail", "tier": 1, "kind": "equipment"})
		_ok(int(f.get("assay", 0)) == value, "the find's assay is the screens' (%s, %d)" % [f.get("assay"), value])
		res = await _act(a, "finds/%s" % CityItems.id_text(f["id"]), {"keep": true})
		if _done(res, "keeping the find"):
			_ok(_balance(res) == b - int(f["keep"]), "Keep pays its salvage duty")
			_ok(_holds((res["data"] as Dictionary).get("pack"), found), "the kept piece is in the pack")
			b = _balance(res)
			st = res["data"]
		_refused(await _act(a, "finds/%s" % CityItems.id_text(f["id"]), {"keep": false}), "unknown", 404, "a choice already made")
	if not found.is_empty():
		var piece: Dictionary = ((st["pieces"] as Dictionary).get(found, {}) as Dictionary).duplicate()
		piece["kind"] = "equipment"
		var price := CityItems.repair_price(piece, mod)
		res = await _act(a, "repair", {"ref": found})
		if _done(res, "repairing the worn mail body"):
			var after: Dictionary = ((res["data"] as Dictionary)["pieces"] as Dictionary)[found]
			_ok(_balance(res) == b - price, "the repair costs the forge's price on the screen (%d, charged %d)" % [price, b - _balance(res)])
			_ok(int(after["wear"]) == int(after["durability"]) and int(after["repairs"]) == 1, "a repair restores full durability and counts one")
			b = _balance(res)
	if not mail.is_empty():
		_refused(await _act(a, "repair", {"ref": mail}), "not_sold", 409, "repairing an unworn piece")
	# The mail body is salvaged at the end of the loadout checks, after the heirloom and the
	# off-hand have used it: a salvage that succeeds (items.json has materials since PR #74)
	# destroys the piece.

	# ---- the bank: slots and the heirloom
	res = await _act(a, "vault/slots")
	if _done(res, "ten more vault slots"):
		_ok(int(((res["data"] as Dictionary)["vault"] as Dictionary)["slots"]) == 40, "the vault grows from 30 to 40 slots")
		_ok(_balance(res) == b - CityItems.priced(int(CityMock.SERVICES["vault_slots"]), mod), "ten slots cost 20,000 with the modifier")
		b = _balance(res)
	if not mail.is_empty():
		res = await _act(a, "heirloom", {"ref": mail})
		if _done(res, "sealing the heirloom"):
			_ok(CityItems.key_of((res["data"] as Dictionary).get("heirloom")) == mail, "the city state's heirloom is the sealed piece's key")
			_ok(_balance(res) == b - CityItems.priced(int(CityMock.SERVICES["heirloom_seal"]), mod), "the seal costs 1,000 with the modifier")
			b = _balance(res)
		_refused(await _act(a, "sell", {"ref": mail}), "held", 409, "selling the sealed heirloom")
		res = await _act(a, "heirloom", {})
		if _done(res, "unsealing it"):
			_ok((res["data"] as Dictionary).get("heirloom") == null, "unsealed, the heirloom is null")

	# ---- the loadout
	st = await _state(a)
	var worn: Dictionary = (st["worn"] as Dictionary).duplicate(true)
	var pack: Array = (st["pack"] as Array).duplicate(true)
	if not found.is_empty():
		worn["body"] = {"ref": found}
		pack = pack.filter(func(g: Dictionary) -> bool: return CityItems.key_of(g) != found)
	var draft := {"worn": worn, "pack": pack, "buttons": {"1": "small_draught", "2": ""}}
	_refused(await _act(a, "loadout", draft, "PUT"), "unknown", 404, "a loadout with an empty button as \"\"")
	res = await _act(a, "loadout", _script("city_panel").call("loadout_body", draft) as Dictionary, "PUT")
	if _done(res, "setting the loadout as the pack page sends it"):
		var d: Dictionary = res["data"]
		_ok(CityItems.key_of((d["worn"] as Dictionary).get("body")) == found, "the kept mail body is worn")
		_ok(String((d["buttons"] as Dictionary).get("1", "")) == "small_draught" and not (d["buttons"] as Dictionary).has("2"), "button 1 holds the small draught, button 2 is empty")
		st = d
		# T-141 (5): the server audits with the real Budget.audit at band V; the editor's preview
		# (the same band, the sim's Budget through GearAudit) passes what the server took.
		var kept := {}
		for slot: String in d["worn"]:
			var t: Dictionary = ((d["worn"] as Dictionary)[slot] as Dictionary).duplicate()
			if t.has("ref"):
				t = ((d["pieces"] as Dictionary).get(String(t["ref"]), {}) as Dictionary).duplicate()
				t["kind"] = "equipment"
			kept[slot] = t
		var passed := GearAudit.check(kept, 5, int(view.get("level", 1)))
		_ok(String(passed["code"]).is_empty(), "the editor's band V preview passes the loadout the server accepted (%s)" % passed["code"])
	if not mail.is_empty():
		var wrong: Dictionary = (st["worn"] as Dictionary).duplicate(true)
		wrong["offhand"] = {"ref": mail}
		var things := {}
		for slot: String in wrong:
			var t: Dictionary = (wrong[slot] as Dictionary).duplicate()
			if t.has("ref"):
				t = ((st["pieces"] as Dictionary).get(String(t["ref"]), {}) as Dictionary).duplicate()
				t["kind"] = "equipment"
			things[slot] = t
		var preview := GearAudit.check(things, 5, int(view.get("level", 1)))
		var answer := await _act(a, "loadout", {"worn": wrong, "pack": (st["pack"] as Array).filter(func(g: Dictionary) -> bool: return CityItems.key_of(g) != mail), "buttons": st["buttons"]}, "PUT")
		if _refused(answer, "audit", 409, "a body piece worn as the off-hand", ["code"]):
			_ok(String(answer["refusal"]["code"]) == String(preview["code"]), "the audit preview names the server's code (%s, preview %s)" % [answer["refusal"]["code"], preview["code"]])
	var short_kit: Array = (st["pack"] as Array).duplicate(true)
	for g: Dictionary in short_kit:
		if String(g.get("id", "")) == "ration" and not g.has("ref"):
			g["count"] = int(bound.get("ration", 1)) - 1
	short_kit = short_kit.filter(func(g: Dictionary) -> bool: return g.has("ref") or int(g.get("count", 1)) > 0)
	_refused(await _act(a, "loadout", {"worn": st["worn"], "pack": short_kit, "buttons": st["buttons"]}, "PUT"), "bound", 409, "banking a bound ration (the client's bound kit agrees)")
	var flares: Array = (st["pack"] as Array).duplicate(true)
	flares.append({"id": "flare", "count": 4})
	_refused(await _act(a, "loadout", {"worn": st["worn"], "pack": flares, "buttons": st["buttons"]}, "PUT"), "carry", 409, "four flares in the pack", ["limit"])
	# The forge's salvage, last: nothing after this uses the mail body.
	if not mail.is_empty():
		res = await _act(a, "salvage", {"ref": mail})
		if String(res["error"]) == "not_sold" and String((res["refusal"] as Dictionary).get("message", "")).contains("material"):
			_checks += 1
			_waiting.append("salvage: waits on sim (no material of tier 1 in items.json yet); the screen shows the server's words")
		else:
			_done(res, "salvaging a piece")

	# ---- the temple
	var essences: Array = view.get("essences", [])
	if _ok(not essences.is_empty(), "Brannoc has essences for the temple"):
		var e: Dictionary = essences[0]
		var ename := String(Content.essence(String(e["id"])).get("name", ""))
		_refused(await _act(a, "temple/delete", {"slot": int(e["slot"]), "name": "not its name", "again": false}), "confirm", 409, "a deletion with the wrong name")
		var before := int((await _state(a)).get("balance", 0))
		var deleted := await _act(a, "temple/delete", {"slot": int(e["slot"]), "name": ename, "again": false})
		if _unavail(deleted):
			_wait("temple/delete", deleted, "deleting an essence")
			_ok(int((await _state(a)).get("balance", 0)) == before, "a deletion the chain cannot write leaves the balance as it was")
		elif _done(deleted, "deleting an essence (the temple on chain, net T-159)"):
			_ok(int((await _state(a)).get("balance", 0)) < before, "the deletion is paid for")
			view = await _chars.call("character", a)
			essences = view.get("essences", [])
			_ok(not essences.any(func(x: Variant) -> bool: return x is Dictionary and int((x as Dictionary).get("slot", -1)) == int(e["slot"]) and String((x as Dictionary).get("id", "")) == String(e["id"])),
					"the deleted essence has left the character's slot")
	if not view.has("curses"):
		_gaps.append("chain T-066: curses are not in the character view yet (Character v2): the temple shows no stacks to cure")
	_refused(await _act(a, "temple/cure", {"stacks": 1}), "not_sold", 409, "a cure with no curse")

	# ---- the Guild hall
	var grade: Dictionary = await _cs.call("get_route", _path(a, "guild/grade"))
	if _keys(grade["data"], GRADE, "the grade card"):
		_ok(int((grade["data"] as Dictionary)["soul"]) == CityMock.soul_grade(essences), "the soul grade is the screens' formula")

	# ---- the Tithe (C18): Brannoc owes nothing yet
	var tithe: Dictionary = await _cs.call("get_route", _path(a, "tithe"))
	if _keys(tithe["data"], TITHE, "the Tithe view"):
		var t: Dictionary = tithe["data"]
		_ok(_truthy(t.get("deferring")) == false, "a deferral not asked reads as none")
		_refused(await _act(a, "tithe/pay"), "not_sold", 409, "paying a Tithe not owed")
		var defer := await _act(a, "tithe/defer")
		if int(t["deferralsLeft"]) > 0:
			if _done(defer, "deferring the year"):
				_ok(_truthy((((defer["data"] as Dictionary)["tithe"]) as Dictionary).get("deferring")), "the year is marked to be deferred")
		else:
			_refused(defer, "not_sold", 409, "a deferral for a race with none")

	# ---- the ledger (C14)
	var shards: Dictionary = await _cs.call("get_route", _path(a, "shards"))
	if _keys(shards["data"], SHARDS, "the shard balance"):
		var names := {}
		for cls: String in CityMock.NAMES:
			for n: Variant in CityMock.NAMES[cls]:
				names[String(n)] = true
		for en: Variant in (shards["data"] as Dictionary)["entries"]:
			_ok(names.has(String((en as Dictionary).get("name", ""))) or String((en as Dictionary).get("name", "")) == "reversal", "the ledger entry name %s is one the screens know" % (en as Dictionary).get("name"))

	# ---- the market (C17): Ysolde II's two flares on the board
	var board: Dictionary = await _cs.call("get_route", "/api/market")
	var listing: Dictionary = {}
	if _keys(board["data"], BOARD, "the listing board"):
		for l: Variant in (board["data"] as Dictionary)["listings"]:
			_keys(l, LISTING, "a listing")
			listing = l
	if _ok(not listing.is_empty(), "the board shows Ysolde II's listing"):
		var id := String(listing["listing"])
		var bought: Dictionary = await _cs.call("act", "POST", "/api/market/%s/buy" % id, {"character": a})
		if _done(bought, "buying the flares on the board"):
			var after := await _state(a)
			_ok(int(after["balance"]) == b - int(listing["price"]), "a buyer pays the listed price")
			b = int(after["balance"])
			_ok(_count(after["pack"], "flare") + _count((after["vault"] as Dictionary)["goods"], "flare") >= 6, "the bought flares are Brannoc's")
		var twice: Dictionary = await _cs.call("act", "POST", "/api/market/%s/buy" % id, {"character": a})
		_ok(String(twice["error"]) in ["closed", "unknown"] and not _words(twice).begins_with("Refused ("), "a sold listing is closed (%s)" % twice["error"])
	var mine: Dictionary = await _cs.call("get_route", _path(a, "market"))
	if _keys(mine["data"], MINE, "a seller's listings"):
		_keys((mine["data"] as Dictionary)["gate"], GATE, "the trade gate")
	var gated := await _act(a, "market", {"id": "flare", "count": 1, "price": 250})
	if _refused(gated, "gate", 409, "listing before the trade gate opens", ["condition"]):
		_ok(_words(gated).contains("14 days"), "the gate names its condition (%s)" % _words(gated))
	_as("c")
	var c2 := _asset("c2")
	_refused(await _act(c2, "market", {"id": "flare", "count": 21, "price": 300}), "stack", 409, "a listing of 21")
	var listed := await _act(c2, "market", {"id": "flare", "count": 1, "price": 300})
	if _done(listed, "Ysolde II listing a flare"):
		var lid := String((listed["data"] as Dictionary).get("listing", ""))
		_ok(not lid.is_empty(), "a listing answers its id")
		_refused(await _cs.call("act", "POST", "/api/market/%s/buy" % lid, {"character": c2}), "own_listing", 409, "buying one's own listing")
		_done(await _cs.call("act", "DELETE", "/api/market/" + lid), "withdrawing it")
		var gone: Dictionary = await _cs.call("act", "DELETE", "/api/market/" + lid)
		_ok(String(gone["error"]) in ["closed", "unknown"], "a withdrawn listing is closed (%s)" % gone["error"])

	# ---- the heir's estate (C19): Ysolde's sealed vault waits for Ysolde II
	var inh: Dictionary = await _cs.call("get_route", _path(c2, "inheritance"))
	var estate: Dictionary = {}
	if _ok(bool(inh["ok"]) and inh["data"] is Array and not (inh["data"] as Array).is_empty(), "Ysolde II's inheritance lists Ysolde's estate"):
		estate = (inh["data"] as Array)[0]
		_keys(estate, ESTATE, "an estate")
		_ok(String(estate.get("state", "")) == "sealed" and int(estate.get("owed", 0)) > 0, "the vault is sealed with duty owed")
	var c2st := await _state(c2)
	_city_shape(c2st, "Ysolde II's city state")
	if not estate.is_empty():
		res = await _act(c2, "inheritance/redeem", {"from": String(estate["from"])})
		if _done(res, "redeeming the sealed vault"):
			_ok(_count(((res["data"] as Dictionary)["vault"] as Dictionary)["goods"], "grand_draught") == 1, "the dead one's grand draught is in the heir's vault")
			_ok(_balance(res) == int(c2st["balance"]) - int(estate["owed"]), "the redemption pays the duty owed")
	_refused(await _act(c2, "inheritance/redeem", {"item": 99999}), "unknown", 404, "redeeming a piece that is not there")

	# ---- the Tether (C15): Brannoc leads the Bell room, Wynn is in it
	var code := String((_fx["room"] as Dictionary)["code"])
	var room: Dictionary = await _cs.call("get_route", "/api/rooms/" + code)
	if _keys(room["data"], ROOM, "the room view (C5)"):
		var desk := _script("guild_desk_panel").call("room_of", room["data"]) as Dictionary
		_ok((desk["members"] as Array).size() == 2 and bool(((desk["members"] as Array)[0] as Dictionary)["leader"]), "the Guild desk shows two members, Brannoc leading")
	_as("b")
	_refused(await _cs.call("act", "POST", "/api/rooms/%s/tether" % code), "not_owner", 403, "a Tether bought by a member")
	_as("a")
	var tether: Dictionary = await _cs.call("act", "POST", "/api/rooms/%s/tether" % code)
	if _done(tether, "the leader buying the Tether") and _keys(tether["data"], TETHERED, "the Tether's answer"):
		var sum := 0
		for pd: Variant in (tether["data"] as Dictionary)["paid"]:
			sum += int((pd as Dictionary).get("amount", 0))
		_ok(sum == CityMock.TETHER, "the party pays 1,500 between it")
		room = await _cs.call("get_route", "/api/rooms/" + code)
		_ok(bool((room["data"] as Dictionary).get("tether", false)), "the room is Tethered")
	_refused(await _cs.call("act", "POST", "/api/rooms/%s/tether" % code), "not_sold", 409, "a second Tether")

	# ---- Wynn: the Tithe in grace
	_as("b")
	var wst := await _state(_asset("b"))
	var wt: Dictionary = wst.get("tithe", {})
	if _keys(wt.get("debt"), DEBT, "Wynn's Tithe debt"):
		_ok(int((wt["debt"] as Dictionary)["grace"]) == 1, "Wynn is in its first grace Bell")
		var pay := await _act(_asset("b"), "tithe/pay")
		if _refused(pay, "short", 409, "paying the debt short", ["need", "balance"]):
			_ok(_shortfall(pay["refusal"]) == int((wt["debt"] as Dictionary)["amount"]) - int(pay["refusal"]["balance"]), "the shortfall is the debt less the balance")
	_ok(not String(_script("city_screen").call("tithe_words", wt)).is_empty(), "the character card words the grace")

	# ---- what waits on the chain
	_as("a")
	var key := String(_chars.get("public_key"))
	# Built by net (T-161, T-159): each answers the transaction the bank and the Tithe desk have the
	# owner sign (CityService.sign); not signed here, so Brannoc keeps living.
	for pair: Array in [["heir", {"heir": key}, "naming an heir"], ["surrender", {"name": String(view["name"])}, "a surrender"]]:
		var built: Dictionary = await _cs.call("act", "POST", _path(a, String(pair[0])), pair[1])
		if _unavail(built):
			_wait(String(pair[0]), built, String(pair[2]))
		elif _done(built, String(pair[2])):
			_ok(String((built["data"] as Dictionary).get("transaction", "")).length() > 40, "%s answers a transaction for the owner to sign" % pair[2])
	_wait("purse", await _cs.call("act", "POST", "/api/wallets/%s/purse" % key, {"lamports": 50_000_000}), "funding the purse")
	# Built by net (T-177): the wallet view's items, owed finds and purse, which the wallet page reads.
	var wv: Dictionary = await _cs.call("wallet_view")
	_ok(not wv.is_empty(), "the wallet view answers (C5)")
	var item_key := key
	if wv.has("items"):
		_ok(wv["items"] is Array and wv.get("owed") is Array, "the wallet view's items and owed finds are lists")
		var purse: Variant = wv.get("purse")
		_ok(purse is Dictionary and (purse as Dictionary).has_all(["address", "lamports", "mints"]), "the wallet view's purse has its address, lamports and mints (%s)" % str(purse))
		for it: Variant in (wv["items"] as Array):
			_ok(it is Dictionary and (it as Dictionary).has_all(["asset", "kind", "id", "state"]), "a wallet item reads as the wallet page draws it (%s)" % str(it))
			if it is Dictionary and item_key == key:
				item_key = String((it as Dictionary).get("asset", key))
	else:
		_checks += 1
		_waiting.append("the wallet's items, owed finds and purse: waits on %s" % WAITS["wallet items"])
	# The item view (T-177): a wallet's own item answers its view, an asset that is no item 404 in words.
	var item: Dictionary = await _cs.call("get_route", "/api/items/" + item_key)
	if _unavail(item):
		_wait("items", item, "an item view")
	elif item_key == key:
		_ok(int(item["status"]) == 404 and not _words(item).begins_with("Refused ("), "an item view of an asset that is no item answers 404 in words (%s %s)" % [item["status"], _words(item)])
	elif _done(item, "an item view"):
		_ok((item["data"] as Dictionary).has_all(["asset", "owner", "kind", "id", "tier", "state"]), "the item view has its asset, owner, kind, id, tier and state")
	# The Noon Wall (T-175): the epitaphs the wall panel draws.
	var wall: Dictionary = await _cs.call("get_route", "/api/epitaphs?limit=50")
	if _unavail(wall):
		_wait("epitaphs", wall, "the Noon Wall")
	elif _done(wall, "the Noon Wall"):
		var d: Dictionary = wall["data"]
		_ok(d.get("epitaphs") is Array and d.has("next"), "the Noon Wall answers its epitaphs and a cursor")
		for e: Variant in (d.get("epitaphs", []) as Array):
			_ok(e is Dictionary and (e as Dictionary).has_all(["asset", "name", "race", "class", "level", "cause"]), "an epitaph reads as the wall draws it (%s)" % str(e))



func _city_shape(st: Dictionary, what: String) -> void:
	if not _keys(st, CITY, what):
		return
	_keys(st["vault"], VAULT, what + " vault")
	for k: String in st["pieces"]:
		_keys((st["pieces"] as Dictionary)[k], PIECE, "%s piece %s" % [what, k])
	_keys(st["tithe"], TITHE, what + " Tithe")
	for f: Variant in st["finds"]:
		_keys(f, FIND, what + " find")
	for e: Variant in st["inheritance"]:
		_keys(e, ESTATE, what + " estate")


# ---------------------------------------------------------------- the screens on live data

## Opens every page and tab of the city as three characters, on the live server, and fails on any
## script error, on the OFFLINE MOCK label, and on a page that draws nothing.
func _screens() -> void:
	for who: String in ["a", "c", "b"]:
		_as(who)
		if who == "a":
			# The way a game boots: CityService has not asked the server yet when the screen opens.
			_cs.set("decided", false)
			_cs.set("offline_mock", true)
			_cs.set("mock_reason", "checking the server")
		var screen := (_script("city_screen") as GDScript).new() as Control
		root.add_child(screen)
		var waited := 0.0
		while (screen.get("state") as Dictionary).is_empty() and waited < 15.0:
			await create_timer(0.25).timeout
			waited += 0.25
		_ok(not (screen.get("state") as Dictionary).is_empty(), "the city screen loads %s's live city state" % who)
		_ok(not _has_text(screen, "OFFLINE MOCK"), "the city screen shows no OFFLINE MOCK label live (%s)" % who)
		for page: String in PAGES:
			screen.call("open_page", page)
			await create_timer(0.9).timeout
			var panel: Variant = screen.get("_panel")
			var tabs := 1
			if panel is Control and (panel as Control).get("tab") != null:
				var consts: Dictionary = ((panel as Control).get_script() as Script).get_script_constant_map()
				tabs = maxi(1, (consts.get("TABS", []) as Array).size())
			for i in range(1, tabs):
				var now: Variant = screen.get("_panel")
				if now is Control and (now as Control).get("tab") != null:
					(now as Control).set("tab", i)
					(now as Control).call("refresh")
					await create_timer(0.7).timeout
			var drawn: Variant = screen.get("_panel")
			_ok(drawn is Control and (drawn as Control).get_child_count() > 0, "the %s page draws (%s)" % [page, who])
			for e in _catcher.take():
				_fail("script error on the %s page (%s): %s" % [page, who, e])
		_ok(not _has_text(screen, "OFFLINE MOCK"), "no OFFLINE MOCK label after every page (%s)" % who)
		screen.queue_free()
		await create_timer(0.2).timeout


func _has_text(n: Node, words: String) -> bool:
	if n is Label and (n as Label).text.contains(words):
		return true
	if n is Button and (n as Button).text.contains(words):
		return true
	for c in n.get_children():
		if _has_text(c, words):
			return true
	return false


# ---------------------------------------------------------------- the stand-in's shapes

## CityMock answers in the live shapes, so the offline screens are the live screens.
func _mock_shapes() -> void:
	var m := CityMock.new("Wa11et1111111111111111111111111111111111111")
	var v := {"asset": "Char1111111111111111111111111111111111111111", "name": "Brannoc", "race": "human", "class": "vanguard",
		"level": 2, "state": "alive", "essences": [{"slot": 0, "id": "goblin", "colour": "green", "grade": 9}], "bellsEntered": 1}
	m.attach(v)
	var asset := String(v["asset"])
	var st: Dictionary = m.handle("GET", "/api/characters/%s/city" % asset)["data"]
	_city_shape(st, "the mock's city state")
	_ok(st.get("bound") is Dictionary and (st["bound"] as Dictionary).has("ration"), "the mock's city state has `bound`, as the server's (T-141)")
	_keys(m.handle("GET", "/api/city/prices")["data"], PRICES, "the mock's prices")
	var body: Dictionary = (m.handle("GET", "/api/city/prices")["data"] as Dictionary)["goods"]["body"]
	_ok(body.get("tiers") is Dictionary, "the mock prices the smithy by tier, as the server")
	var short: Dictionary = m.handle("POST", "/api/characters/%s/buy" % asset, {"id": "grand_draught", "count": 6, "to": "vault", "request": "m-1"})["data"]
	_ok(String(short.get("error", "")) == "short" and short.has("need") and short.has("balance"), "the mock's short carries need and balance")
	var gate: Dictionary = m.handle("POST", "/api/characters/%s/market" % asset, {"id": "ration", "count": 1, "price": 90, "request": "m-2"})["data"]
	_ok(not gate.has("error") or String(gate.get("condition", "age")) in ["age", "bells", "listings"], "the mock's gate names age, bells or listings")
	var blank: Dictionary = m.handle("PUT", "/api/characters/%s/loadout" % asset, {"worn": st["worn"], "pack": st["pack"], "buttons": {"1": ""}})
	_ok(int(blank["status"]) == 200 and not ((blank["data"] as Dictionary)["buttons"] as Dictionary).has("1"), "the mock keeps no empty button")
	for f: Variant in st["finds"]:
		_keys(f, FIND, "the mock's find")
	_keys(m.handle("GET", "/api/characters/%s/tithe" % asset)["data"], TITHE, "the mock's Tithe view")
	_keys(m.handle("GET", "/api/characters/%s/market" % asset)["data"], MINE, "the mock's market")
	for s: Variant in m.handle("GET", "/api/city/assay")["data"]:
		_keys(s, STOCK, "the mock's stock row")
