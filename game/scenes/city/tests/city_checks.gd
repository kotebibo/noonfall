extends SceneTree
## Checks of the Dunmarrow screens and of the city stand-in that need no window. Run headless:
##   godot --headless --path game -s res://scenes/city/tests/city_checks.gd
## Ends with ALL CITY CHECKS PASSED, or exits with code 1.
##  - every city panel script loads
##  - the stand-in (CityMock) answers with the contracts' own numbers: the worked examples of
##    C17 (the fee), C18 (the Tithe's table and its grace), C19 (the duty), Guild and Delver Grades
##    (the soul grade), City Facilities (temple prices), Wear and Repair (repair and fade) and
##    Equipment Tiers (lines and load); every ledger entry carries a fixed name (G4) and the
##    balance is the sum of its entries; a replayed request writes once (C14 rule 1)
##  - the audit preview names the errors it should

const PANELS: Array[String] = ["city_screen", "city_panel", "city_items", "gear_audit", "bank_panel", "stall_panel",
	"assay_panel", "pack_panel", "equipment_panel", "forge_panel", "temple_panel", "guild_desk_panel",
	"guild_hall_panel", "market_panel", "wallet_panel", "tithe_panel", "wall_panel"]

var _failures: Array[String] = []
var _checks: int = 0


var _done: bool = false


func _init() -> void:
	_prices()
	_ledger()
	_tithe()
	_estate()
	_grades()
	_audit()
	_market()


## The panels name the autoloads (CityService, Characters), which exist once the tree runs.
func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_scripts()
	if _failures.is_empty():
		print("ALL CITY CHECKS PASSED (%d checks)" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL: ", f)
		quit(1)
	return true


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


func _scripts() -> void:
	for name in PANELS:
		var path := "res://scenes/city/%s.gd" % name
		if not ResourceLoader.exists(path):
			continue
		var s := load(path) as Script
		_check(s != null and s.can_instantiate(), "%s loads" % path)


func _view(race: String, cls: String) -> Dictionary:
	return {"asset": "Char" + race.capitalize() + "1111111111111111111111111111", "name": "Brannoc", "race": race, "class": cls,
		"level": 2, "state": "alive", "essences": [{"slot": 0, "id": "goblin", "colour": "green", "grade": 9}],
		"bellsEntered": 1}


func _mock(race: String = "human", cls: String = "vanguard") -> Array:
	var m := CityMock.new("Wa11et1111111111111111111111111111111111111")
	var v := _view(race, cls)
	m.attach(v)
	return [m, m.record(String(v["asset"]))]


func _prices() -> void:
	# Wear and Repair, worked: a tier-3 mail body at 220 of 540 costs 8,000 to repair; at 124 it fades to 90%.
	var mail := {"id": "body", "pattern": "mail", "tier": 3, "wear": 220, "kind": "equipment"}
	_check(CityItems.list_price(mail) == 27000, "a tier-3 body lists at 27,000")
	_check(CityItems.repair_price(mail, 100) == 8000, "repair of the worked mail body is 8,000 (got %d)" % CityItems.repair_price(mail, 100))
	_check(CityItems.fade_pct(124, 540) == 90, "fade at 124 of 540 is 90%")
	_check(CityItems.fade_pct(200, 540) == 100, "no fade above 30%")
	_check(CityItems.assay({"id": "small_draught"}) == 400, "a small draught assays at half its 800")
	_check(CityItems.priced(SERVICE_DELETION() * 4, CityItems.modifier("barbarian", "service")) == 250000, "a Barbarian's third deletion is 250,000")
	_check(CityItems.priced(300 * 7, CityItems.modifier("barbarian", "service")) == 2625, "a Barbarian's 7-stack cure is 2,625")
	_check(CityItems.priced(400, CityItems.modifier("dragonkin", "board")) == 800, "Dragonkin board is 800")
	_check(CityItems.shards(148230) == "148,230", "shards are written with commas")


static func SERVICE_DELETION() -> int:
	return int(CityMock.SERVICES["deletion"])


func _ledger() -> void:
	var pair := _mock()
	var m: CityMock = pair[0]
	var c: Dictionary = pair[1]
	var asset := String(c["asset"])
	var before := m.balance(asset)
	var res := m.handle("POST", "/api/characters/%s/buy" % asset, {"id": "flare", "count": 1, "request": "r-1"})
	_check(int(res["status"]) == 200, "a flare is bought at a stall")
	var again := m.handle("POST", "/api/characters/%s/buy" % asset, {"id": "flare", "count": 1, "request": "r-1"})
	_check(int(again["status"]) == 200 and m.balance(asset) == before - 200, "a replayed request writes once (C14 rule 1)")
	var torches := m.handle("POST", "/api/characters/%s/buy" % asset, {"id": "torch", "count": 2, "request": "r-2"})
	_check(String((torches["data"] as Dictionary).get("error", "")) == "carry" and int((torches["data"] as Dictionary).get("limit", 0)) == 2,
		"a third torch in the pack is refused: carry, limit 2")
	var draughts := m.handle("POST", "/api/characters/%s/buy" % asset, {"id": "medium_draught", "count": 5, "request": "r-3"})
	_check(String((draughts["data"] as Dictionary).get("error", "")) in ["carry", "short"], "draughts share a limit of 6")
	var sold := m.handle("POST", "/api/characters/%s/sell" % asset, {"id": "small_draught", "count": 1, "request": "r-4"})
	_check(int(sold["status"]) == 200, "a draught sells to the Assay House")
	var kit := m.handle("POST", "/api/characters/%s/sell" % asset, {"id": "axe_shield", "count": 1, "request": "r-5"})
	_check(String((kit["data"] as Dictionary).get("error", "")) == "bound", "the kit is bound")
	var sum := 0
	for e in m.ledger:
		_check((CityMock.NAMES.get(String(e["class"]), []) as Array).has(String(e["name"])), "G4: %s is a %s name" % [e["name"], e["class"]])
		if String(e["asset"]) == asset:
			sum += int(e["delta"])
	_check(sum == m.balance(asset) and m.balance(asset) >= 0, "the balance is the sum of its entries, never negative")
	var state: Dictionary = m.city_state(c)
	for key: String in ["asset", "balance", "earned", "marked", "worn", "pack", "buttons", "vault", "pieces", "heir", "heirloom", "finds", "inheritance", "tithe", "board"]:
		_check(state.has(key), "the city state has %s (C15)" % key)
	var items := m.sheet_items(c)
	_check(String((items[0] as Dictionary).get("slot", "")) == "weapon", "the sheet's items start with the worn weapon (C9 M3 order)")
	# T-103: the two buttons set through PUT loadout reach the next sheet, button 1 first.
	var st: Dictionary = m.city_state(c)
	var put := m.handle("PUT", "/api/characters/%s/loadout" % asset, {"worn": st["worn"], "pack": st["pack"],
		"buttons": {"1": "small_draught", "2": "ration"}, "request": "l-1"})
	_check(int(put["status"]) == 200, "a loadout with both buttons is accepted")
	items = m.sheet_items(c)
	var b1 := -1
	var b2 := -1
	for i in items.size():
		var e: Dictionary = items[i]
		if int(e.get("button", 0)) == 1:
			b1 = i
		if int(e.get("button", 0)) == 2:
			b2 = i
	_check(b1 >= 0 and b2 == b1 + 1 and String((items[b1] as Dictionary)["id"]) == "small_draught", "button 1 then button 2 follow the worn pieces in the sheet")
	var bad := m.handle("PUT", "/api/characters/%s/loadout" % asset, {"worn": st["worn"], "pack": st["pack"],
		"buttons": {"1": "torch"}, "request": "l-2"})
	_check(int(bad["status"]) == 409, "a torch cannot sit on an item button")
	var banked := m.handle("PUT", "/api/characters/%s/loadout" % asset, {"worn": st["worn"], "pack": [], "buttons": {}, "request": "l-3"})
	_check(String((banked["data"] as Dictionary).get("error", "")) == "bound", "the bound start cannot be banked")


func _tithe() -> void:
	_check(CityMock.tithe_for(1, "human") == 48000 and CityMock.tithe_for(2, "human") == 72000 and CityMock.tithe_for(9, "human") == 240000, "the Human Tithe")
	_check(CityMock.tithe_for(1, "barbarian") == 72000 and CityMock.tithe_for(12, "barbarian") == 360000, "the Barbarian Tithe")
	_check(CityMock.tithe_for(2, "elf") == 90000 and CityMock.tithe_for(5, "dragonkin") == 0, "the Elf and Dragonkin Tithe")
	# C18 worked: a Human owing 48,000 with 41,000 earned enters grace; the debt is 52,800 at Bell 13
	# and 57,600 at Bell 14, when 58,200 earned pays it with 600 left.
	var pair := _mock()
	var m: CityMock = pair[0]
	var c: Dictionary = pair[1]
	var asset := String(c["asset"])
	m.ledger = m.ledger.filter(func(e: Dictionary) -> bool: return String(e["asset"]) != asset)
	c["bellsEntered"] = 11
	m.entry(asset, 41400, "faucet", "drop", "drop:t:" + asset)
	m.play_bell(c, 0)
	var t: Dictionary = m.tithe_view(c)
	_check(t["debt"] is Dictionary and int((t["debt"] as Dictionary)["amount"]) == 48000, "year 1 falls due at Bell 12 and opens grace")
	m.play_bell(c, 0)
	t = m.tithe_view(c)
	_check(int((t["debt"] as Dictionary)["amount"]) == 52800, "the debt is 52,800 at Bell 13")
	m.play_bell(c, 18000)
	t = m.tithe_view(c)
	_check(t["debt"] == null and m.earned(asset) == 600, "Bell 14 pays 57,600 and leaves 600 (got %d)" % m.earned(asset))
	# Unpaid through both grace Bells: barred while TITHE_CONDEMN is off, condemned when it is on.
	for on: bool in [false, true]:
		var p2 := _mock()
		var m2: CityMock = p2[0]
		var c2: Dictionary = p2[1]
		m2.condemn_switch = on
		c2["bellsEntered"] = 11
		for i in 3:
			m2.play_bell(c2, 0)
		if on:
			_check(String(c2["state"]) == "dead" and String((m2.epitaphs[0] as Dictionary)["cause"]) == "tithe", "condemned after the second grace Noonfall")
		else:
			_check(bool(m2.tithe_view(c2)["barred"]) and int(m2.play_bell(c2, 0)["status"]) == 409, "barred from Bells while the switch is off")


func _estate() -> void:
	_check(CityMock.estate_duty(100000) == 30000, "the duty on 100,000 is 30,000")
	_check(CityMock.estate_duty(4321) == 1297 and 4321 - CityMock.estate_duty(4321) == 3024, "4,321 shards pay 1,297 and pass 3,024")


func _grades() -> void:
	var six: Array = []
	for g in [9, 8, 7, 6, 5, 5]:
		six.append({"id": "goblin", "grade": g})
	_check(CityMock.soul_grade(six) == 7, "the level-6 delver's soul grade is 7")
	_check(CityMock.soul_grade([]) == 9, "no essence is grade 9")
	var pair := _mock()
	var m: CityMock = pair[0]
	var c: Dictionary = pair[1]
	var card := m.grade_card(c)
	_check(int(card["soul"]) == 9 and int(card["guild"]) == 9, "one grade-9 essence: soul and Guild grade 9")
	var asset := String(c["asset"])
	var wrong := m.handle("POST", "/api/characters/%s/temple/delete" % asset, {"slot": 0, "name": "goblin", "request": "d-1"})
	_check(String((wrong["data"] as Dictionary).get("error", "")) == "confirm", "a deletion needs the essence's name typed")
	m.entry(asset, 60000, "faucet", "drop", "drop:d:" + asset)
	var right := m.handle("POST", "/api/characters/%s/temple/delete" % asset, {"slot": 0, "name": "Goblin Essence", "request": "d-2"})
	_check(int(right["status"]) == 200 and int(c["deletions"]) == 1, "the first deletion goes through")
	# The Tether: 1,500 / n from each of n, the leader paying any remainder.
	var room := m.mock_room("ABCD", c)
	var paid := m.handle("POST", "/api/rooms/ABCD/tether", {"request": "t-1"})
	_check(int(paid["status"]) == 200 and bool((paid["data"] as Dictionary)["tether"]), "a party of three buys the Tether")
	var spent := 0
	for e in m.ledger:
		if String(e["name"]) == "tether":
			spent -= int(e["delta"])
	_check(spent == 1500 and (room["members"] as Array).size() == 3, "the Tether costs the party 1,500 in all")


func _audit() -> void:
	var kit := {"weapon": {"id": "axe_shield"}, "body": {"id": "plain_clothes"}}
	_check(String(GearAudit.check(kit, 1, 2)["code"]).is_empty(), "the bound kit passes")
	var set := {"weapon": {"id": "axe_shield"}, "body": {"id": "body", "pattern": "mail", "tier": 1, "kind": "equipment"},
		"head": {"id": "head", "pattern": "helm", "tier": 1, "kind": "equipment"}}
	var a := GearAudit.check(set, 1, 2)
	_check(String(a["code"]).is_empty() and int(a["score"]) == 20 and int(a["cap"]) == 60, "mail and helm at tier 1 score 20 of 60")
	var plate := GearAudit.check({"body": {"id": "body", "pattern": "plate", "tier": 3, "kind": "equipment"}}, 3, 6)
	_check(int(plate["score"]) == 45, "plate at tier 3 nets 45 (Equipment Tiers check)")
	var bow := GearAudit.check({"weapon": {"id": "bow"}, "offhand": {"id": "offhand", "pattern": "round", "tier": 1, "kind": "equipment"}}, 1, 2)
	_check(String(bow["code"]) == "ERR_TWO_HANDED", "a bow with a shield is refused")
	var grip := GearAudit.check({"weapon": {"id": "axe_shield"}, "offhand": {"id": "offhand", "pattern": "grip", "tier": 1, "kind": "equipment"}}, 1, 2)
	_check(String(grip["code"]) == "ERR_SLOT", "a grip with a one-handed weapon is refused")
	var pool := GearAudit.check({"body": {"id": "body", "pattern": "mail", "tier": 2, "kind": "equipment"}}, 1, 2, true)
	_check(String(pool["code"]) == "ERR_TIER", "a tier-2 piece is above band I in a pool")
	var load := GearAudit.load_state(25000, 10)
	_check(int(load["pct"]) == 62 and int(load["state"]) == 1, "25 kg on STR 10 is 62%: laden")


func _market() -> void:
	_check(CityMock.fee_for(40000, "human") == 2000, "a relic sold at 40,000 pays 2,000")
	_check(CityMock.fee_for(10, "elf") == 1 and CityMock.fee_for(1000, "dragonkin") == 100, "the fee is at least 1, and 10% for a Dragonkin")
	var pair := _mock()
	var m: CityMock = pair[0]
	var c: Dictionary = pair[1]
	var board: Array = m.handle("GET", "/api/market", {})["data"]["listings"]
	var sorted := true
	for i in range(1, board.size()):
		if int((board[i] as Dictionary)["price"]) < int((board[i - 1] as Dictionary)["price"]):
			sorted = false
	_check(board.size() > 0 and sorted, "the board is cheapest first")
	var asset := String(c["asset"])
	var listed := m.handle("POST", "/api/characters/%s/market" % asset, {"id": "flare", "count": 21, "price": 10, "request": "m-1"})
	_check(String((listed["data"] as Dictionary).get("error", "")) == "stack", "a listing holds at most 20")
	var ok := m.handle("POST", "/api/characters/%s/market" % asset, {"id": "small_draught", "count": 1, "price": 900, "request": "m-2"})
	_check(int(ok["status"]) == 200 and (ok["data"] as Dictionary).has("listing"), "goods are listed at once")
	# T-106: an asset is listed by the owner signing list_item; the listing opens once it confirms.
	var ring := ""
	for a: String in m.items:
		if String((m.items[a] as Dictionary).get("owner", "")) == m.wallet and String((m.items[a] as Dictionary).get("kind", "")) == "relic":
			ring = a
	var tx := m.handle("POST", "/api/characters/%s/market" % asset, {"asset": ring, "price": 40000, "request": "m-3"})
	var tx_data: Dictionary = tx["data"]
	_check(tx_data.has("transaction") and tx_data.has("listing"), "an asset's listing hands back list_item to sign")
	var lid := String(tx_data["listing"])
	_check(int((m.listings[lid] as Dictionary)["fee"]) == 2000, "the ring at 40,000 pays a 2,000 fee")
	m.confirm(String(tx_data["transaction"]))
	_check(String((m.listings[lid] as Dictionary)["state"]) == "open" and String((m.items[ring] as Dictionary)["state"]) == "listed", "the listing opens and the asset is frozen")
	var gone := m.handle("DELETE", "/api/market/" + lid, {"request": "m-4"})
	_check(int(gone["status"]) == 200 and String((m.items[ring] as Dictionary)["state"]) == "free", "a withdrawn asset is delisted and free")
