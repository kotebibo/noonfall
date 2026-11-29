class_name CityMock
extends RefCounted
## OFFLINE MOCK of the city's server (net T-088 to T-094, chain T-095 to T-100): every route the
## client's Dunmarrow screens call, answered in memory the way contracts C14 to C19 and the M3
## amendments of C5 describe, with their bodies, their refusals and their ledger entries. It
## exists so the screens can be built and checked before those lanes land; CityService uses it
## only when the server does not answer the city routes, and every screen then says OFFLINE MOCK.
## Nothing here is on chain or on the server, and nothing here touches the simulation.
##
## `handle(method, path, body)` returns {"status", "data"} as the server would. A route that
## needs the owner's signature answers {"transaction": "<id>"}; `confirm(id)` applies it once
## "signed", as the chain's indexer would on the live path. Mock-only routes live under /mock/.

const SERVICES := {"board": 400, "appraisal": 3000, "search": 30, "vault_slots": 20000, "heirloom_seal": 1000,
	"deletion": 50000, "cure": 300}
const TETHER := 1500
const VAULT_START := 30
const VAULT_MAX := 60
const TITHE_RATE := {"human": 80, "barbarian": 120, "dwarf": 100, "beastfolk": 100, "elf": 100, "dragonkin": 0}
const DEFERRALS := {"beastfolk": 2, "elf": 3}
const LISTING_BELLS := 336
const MINT_NEEDS := 7736160          # C16: a mint needs this much in the purse
const MINT_SPENDS := 6406800         # and spends this much (the Rimeseal Ring's 577 bytes)
## C14 G4: the only names an entry may carry, by class.
const NAMES := {
	"faucet": ["drop", "assay", "bounty", "quest"],
	"transfer": ["sale", "inheritance"],
	"reversal": ["reversal"],
	"sink": ["board", "goods", "tether", "repair", "mend", "deletion", "cure", "appraisal", "search", "vault_slots",
		"heirloom_seal", "market_fee", "salvage_duty", "redeem_fee", "death_duty", "tithe"],
}

var wallet: String = ""
var chars: Dictionary = {}            # character asset -> its city record
var ledger: Array[Dictionary] = []    # C14 entries, ascending id
var keys: Dictionary = {}             # idempotency key -> the first response
var pieces: Dictionary = {}           # "g:n" -> registry row (C16)
var items: Dictionary = {}            # item asset address -> item view (C5)
var owed: Array[Dictionary] = []      # owed finds of this wallet
var listings: Dictionary = {}         # listing id -> listing (C17)
var sales: Array[Dictionary] = []     # closed sales, newest last
var assay_stock: Array[Dictionary] = []
var epitaphs: Array[Dictionary] = []
var estates: Array[Dictionary] = []   # vaults waiting for an heir's character (C19)
var rooms: Dictionary = {}            # room code -> {members: [{asset, name, leader}], tether, started}
var pending: Dictionary = {}          # transaction id -> what it does once signed
var purse_lamports: int = 52_000_000
var purse_address: String = ""
var condemn_switch: bool = false      # TITHE_CONDEMN (C18), off by default as on the server
var heirs_any_wallet: bool = false    # HEIRS_ANY_WALLET (C19)
var wallet_since: int = 0             # the wallet's first character's rolled_ts (the trade gate)
var wallet_bells: int = 31            # Bells its characters have entered between them

var _next_entry: int = 1
var _next_piece: int = 1
var _next_find: int = 1
var _rng := RandomNumberGenerator.new()


func _init(wallet_key: String = "") -> void:
	_rng.seed = 20261128
	wallet = wallet_key if not wallet_key.is_empty() else _key(44)
	wallet_since = int(Time.get_unix_time_from_system()) - 20 * 86400
	purse_address = _key(44)
	_seed_world()


# ---------------------------------------------------------------- characters

## Makes or refreshes the city record of a character from its C5 view (the mock chain's or the
## live one). A new record holds the class's start: the bound kit worn, its torch and rations in
## the pack (C7 M3), and three verified descents' worth of earned shards so the stalls have a use.
func attach(view: Dictionary) -> void:
	var asset := String(view.get("asset", ""))
	if asset.is_empty() or String(view.get("class", "")).is_empty() and not chars.has(asset):
		return
	var c: Dictionary = chars.get(asset, {})
	var fresh := c.is_empty()
	for k: String in ["asset", "name", "race", "class", "look", "level"]:
		if view.get(k) != null:
			c[k] = view[k]
	c["essences"] = (view.get("essences", []) as Array).duplicate(true)
	c["deletions"] = int(view.get("deletions", c.get("deletions", 0)))
	c["curses"] = int(view.get("curses", view.get("curseStacks", c.get("curses", 21 if fresh else 0))))
	c["state"] = String(view.get("state", "alive"))
	# One wallet per stand-in: the mock chain's (or the live wallet's) own.
	if view.get("owner") is String and String(view["owner"]).length() >= 32 and String(view["owner"]) != wallet:
		for a: String in items:
			if String((items[a] as Dictionary).get("owner", "")) == wallet:
				(items[a] as Dictionary)["owner"] = view["owner"]
		wallet = String(view["owner"])
	c["wallet"] = wallet
	if fresh:
		c["bellsEntered"] = maxi(int(view.get("bellsEntered", 0)), 9)
		var cls := Content.class_def(String(c.get("class", "")))
		c["worn"] = {"weapon": {"id": String(cls.get("weapon", "axe_shield"))}, "body": {"id": "plain_clothes"}}
		c["pack"] = [] as Array
		c["bound"] = {}
		for s: Dictionary in cls.get("start", []):
			var id := String(s.get("id", ""))
			if id == String(cls.get("weapon", "")) or id == "plain_clothes":
				continue
			_add_stack(c["pack"], id, int(s.get("count", 1)))
			(c["bound"] as Dictionary)[id] = int(s.get("count", 1))
		c["buttons"] = {"2": "ration"} if _count_in(c["pack"], "ration") > 0 else {}
		c["vault"] = {"slots": VAULT_START, "goods": [] as Array}
		c["heir"] = c["wallet"]
		c["heirloom"] = null
		c["finds"] = [] as Array
		c["tithe"] = {"settled": 0, "deferred": null, "deferrals": 0, "deferNext": 0, "debt": null, "paid": [] as Array, "barred": false}
		c["rolledTs"] = int(view.get("rolledTs", Time.get_unix_time_from_system()))
		chars[asset] = c
		_seed_character(c)
	else:
		chars[asset] = c


func record(asset: String) -> Dictionary:
	return chars.get(asset, {})


# ---------------------------------------------------------------- the router

func handle(method: String, full_path: String, body: Dictionary = {}) -> Dictionary:
	var path := full_path
	var query := {}
	var q := full_path.find("?")
	if q >= 0:
		path = full_path.substr(0, q)
		for pair: String in full_path.substr(q + 1).split("&", false):
			var eq := pair.find("=")
			if eq > 0:
				query[pair.substr(0, eq)] = pair.substr(eq + 1).uri_decode()
	var s := path.trim_prefix("/").split("/", false)
	if s.size() < 2:
		return _no(404, "unknown")
	if s[0] == "mock":
		return _mock_route(s, body)
	if s[0] != "api":
		return _no(404, "unknown")
	match s[1]:
		"city":
			if method == "GET" and s.size() == 3 and s[2] == "prices":
				return _ok(prices())
			if method == "GET" and s.size() == 3 and s[2] == "assay":
				return _ok(assay_stock.duplicate(true))
		"market":
			if s.size() == 2 and method == "GET":
				return _ok(_board(query))
			if s.size() == 4 and s[3] == "buy" and method == "POST":
				return _market_buy(s[2], body)
			if s.size() == 3 and method == "DELETE":
				return _market_delist(s[2], body)
		"rooms":
			if s.size() == 4 and s[3] == "tether" and method == "POST":
				return _tether(s[2], body)
		"epitaphs":
			return _ok(_epitaphs(query))
		"wallets":
			if s.size() == 3 and method == "GET":
				return _ok(_wallet_view())
			if s.size() == 4 and s[3] == "purse" and method == "POST":
				return _tx({"kind": "purse", "lamports": int(body.get("lamports", 0))})
		"items":
			if s.size() == 3 and items.has(s[2]):
				return _ok(items[s[2]])
			return _no(404, "unknown")
		"characters":
			if s.size() >= 4:
				return _character_route(method, s[2], s.slice(3), body)
	return _no(404, "unknown")


func _character_route(method: String, asset: String, rest: PackedStringArray, body: Dictionary) -> Dictionary:
	var c := record(asset)
	if c.is_empty():
		return _no(404, "unknown")
	var head := rest[0]
	if method == "GET":
		match head:
			"city": return _ok(city_state(c))
			"shards": return _ok(_shards(c))
			"inheritance": return _ok(_inheritance(c))
			"tithe": return _ok(tithe_view(c))
			"market": return _ok(_my_market(c))
			"guild":
				if rest.size() == 2 and rest[1] == "grade":
					return _ok(grade_card(c))
		return _no(404, "unknown")
	# Every POST (C15 common rules): the owner's session, a living character not in a descent,
	# and a request id that keys its ledger entries and makes a retry harmless.
	if String(c.get("wallet", "")) != wallet:
		return _no(403, "not_owner")
	if head == "surrender":
		return _surrender_tx(c, body)
	if head == "heir":
		return _heir_tx(c, body)
	var request := String(body.get("request", ""))
	var key := "req:%s:%s" % [asset, request]
	if not request.is_empty() and keys.has(key):
		return (keys[key] as Dictionary).duplicate(true)
	if String(c.get("state", "")) == "dead":
		return _no(409, "dead")
	if String(c.get("state", "")) == "descent":
		return _no(409, "in_descent")
	var res := {}
	match head:
		"loadout": res = _loadout(c, body) if method == "PUT" else _no(404, "unknown")
		"buy": res = _buy(c, body, key)
		"sell": res = _sell(c, body, key)
		"appraise": res = _appraise(c, body, key)
		"search": res = _search(c, body, key)
		"repair": res = _repair(c, body, key)
		"salvage": res = _salvage(c, body, key)
		"vault": res = _vault_slots(c, key) if rest.size() == 2 and rest[1] == "slots" else _no(404, "unknown")
		"heirloom": res = _heirloom(c, body, key)
		"finds": res = _find_choice(c, rest[1] if rest.size() > 1 else "", body, key)
		"inheritance": res = _redeem(c, body, key)
		"temple":
			if rest.size() == 2 and rest[1] == "delete":
				res = _delete_essence(c, body, key)
			elif rest.size() == 2 and rest[1] == "cure":
				res = _cure(c, body, key)
		"tithe":
			if rest.size() == 2 and rest[1] == "pay":
				res = _tithe_pay(c, key)
			elif rest.size() == 2 and rest[1] == "defer":
				res = _tithe_defer(c)
		"market": res = _market_list(c, body, key)
	if res.is_empty():
		return _no(404, "unknown")
	if not request.is_empty() and int(res.get("status", 0)) < 300:
		keys[key] = res.duplicate(true)
	return res


func _mock_route(s: PackedStringArray, body: Dictionary) -> Dictionary:
	var c := record(String(body.get("asset", "")))
	match s[1]:
		"bell":
			if c.is_empty():
				return _no(404, "unknown")
			return play_bell(c, int(body.get("shards", 4500)))
		"condemn_switch":
			condemn_switch = bool(body.get("on", false))
			return _ok({"on": condemn_switch})
		"confirm":
			return confirm(String(body.get("transaction", "")))
		"room":
			return _ok(mock_room(String(body.get("code", "")), c))
	return _no(404, "unknown")


# ---------------------------------------------------------------- the ledger (C14)

func balance(asset: String) -> int:
	var n := 0
	for e in ledger:
		if String(e["asset"]) == asset:
			n += int(e["delta"])
	return n


func earned(asset: String) -> int:
	var n := 0
	for e in ledger:
		if String(e["asset"]) == asset:
			n += int(e["earned"])
	return n


## Writes one entry, or returns the first entry for a key already written (rule 1). Refuses a
## name outside the fixed list (G4) and a debit past 0, except board (rule 3).
func entry(asset: String, delta: int, cls: String, name: String, key: String, ref: String = "") -> Dictionary:
	assert((NAMES.get(cls, []) as Array).has(name), "G4: %s is not a %s name" % [name, cls])
	for e in ledger:
		if String(e["key"]) == key:
			return e
	if delta == 0:
		return {}
	if delta < 0 and name != "board" and balance(asset) + delta < 0:
		return {}
	var e := {"id": _next_entry, "asset": asset, "delta": delta, "class": cls, "name": name, "key": key, "ref": ref,
		"bell": CityItems.bell_now(), "earned": delta, "ts": int(Time.get_unix_time_from_system())}
	_next_entry += 1
	ledger.append(e)
	return e


## A sink debit for a service or a good: refused 409 short with `need` when the balance is short.
func _debit(c: Dictionary, price: int, name: String, key: String, ref: String = "") -> Dictionary:
	var asset := String(c["asset"])
	if price <= 0:
		return {}
	var have := balance(asset)
	if have < price:
		return _no(409, "short", {"need": price, "balance": have})
	entry(asset, -price, "sink", name, key, ref)
	return {}


func _shards(c: Dictionary) -> Dictionary:
	var asset := String(c["asset"])
	var out: Array = []
	for i in range(ledger.size() - 1, -1, -1):
		var e := ledger[i]
		if String(e["asset"]) == asset:
			out.append({"id": e["id"], "delta": e["delta"], "class": e["class"], "name": e["name"], "source": e["name"],
				"ref": e["ref"], "bell": e["bell"], "ts": e["ts"]})
		if out.size() >= 50:
			break
	return {"balance": balance(asset), "earned": earned(asset), "marked": 0, "entries": out}


# ---------------------------------------------------------------- the city state (C15)

func prices() -> Dictionary:
	var goods := {}
	for id: String in Content.table("items"):
		var e := Content.item(id)
		if int(e.get("price", 0)) > 0 and e.has("sold"):
			goods[id] = {"price": int(e["price"]), "where": String(e["sold"])}
	# A smithy's entry is its tier-1 price with each tier it makes (C15 GET /api/city/prices).
	for id: String in Content.table("items"):
		var e := Content.item(id)
		if String(e.get("sold", "")) == "smithy":
			var tiers := {}
			for tier in [1, 2]:
				tiers[str(tier)] = CityItems.units(id) * CityItems.gear("unit_price", tier)
			goods[id] = {"price": tiers["1"], "where": "smithy", "tiers": tiers}
	var services := SERVICES.duplicate()
	services["tether"] = TETHER
	return {"goods": goods, "services": services, "levers": {"assay_rate": 50, "repair_share": 50}, "next": []}


func city_state(c: Dictionary) -> Dictionary:
	var asset := String(c["asset"])
	var refs := {}
	for slot: String in c["worn"]:
		var w: Dictionary = (c["worn"] as Dictionary)[slot]
		if w.has("ref"):
			refs[String(w["ref"])] = true
	for list: Array in [c["pack"], (c["vault"] as Dictionary)["goods"]]:
		for g: Dictionary in list:
			if g.has("ref"):
				refs[String(g["ref"])] = true
	for f: Dictionary in c["finds"]:
		if String(f["item"]).begins_with("g:"):
			refs[String(f["item"])] = true
	var rows := {}
	for r: String in refs:
		if pieces.has(r):
			var p: Dictionary = pieces[r]
			rows[r] = {"id": p["id"], "pattern": p["pattern"], "tier": p["tier"], "wear": p["wear"],
				"durability": p["durability"], "repairs": p["repairs"], "appraised": p.get("appraised", false)}
	var mod := CityItems.modifier(String(c.get("race", "")), "board")
	return {"asset": asset, "balance": balance(asset), "earned": earned(asset), "marked": 0,
		"bound": (c["bound"] as Dictionary).duplicate(),
		"worn": (c["worn"] as Dictionary).duplicate(true), "pack": (c["pack"] as Array).duplicate(true),
		"buttons": (c["buttons"] as Dictionary).duplicate(), "vault": (c["vault"] as Dictionary).duplicate(true),
		"pieces": rows, "heir": c["heir"], "heirloom": c["heirloom"], "finds": _finds_view(c),
		"inheritance": _inheritance(c), "tithe": tithe_view(c), "board": CityItems.priced(SERVICES["board"], mod)}


## C19's finds as the server answers them: {id, item (its key), from (the dead one's asset), name
## (the dead one's, T-141), assay, keep (the 10% duty), bounty (the 2%), heirloom}.
func _finds_view(c: Dictionary) -> Array:
	var out: Array = []
	for f: Dictionary in c["finds"]:
		var value := CityItems.assay(thing_of(CityItems.held_of(String(f["item"]))))
		out.append({"id": f["id"], "item": f["item"], "from": f["from"], "name": String(f.get("name", "")), "assay": value, "keep": maxi(1, ceili(value * 10 / 100.0)),
			"bounty": maxi(1, value * 2 / 100), "heirloom": f.get("heirloom", false)})
	return out


# ---------------------------------------------------------------- loadout (C15 PUT loadout)

## The new worn set and pack must come out of what the character holds (worn, pack, vault, the
## kit); every other good goes to the vault. Checks the carry limits, the audit and the vault.
func _loadout(c: Dictionary, body: Dictionary) -> Dictionary:
	var worn: Dictionary = body.get("worn", {}) if body.get("worn") is Dictionary else {}
	var pack: Array = body.get("pack", []) if body.get("pack") is Array else []
	var buttons: Dictionary = body.get("buttons", {}) if body.get("buttons") is Dictionary else {}
	# What it holds now, as stacks by id and pieces by ref.
	var stacks := {}
	var refs := {}
	var held_assets := {}
	for list: Array in [c["pack"], (c["vault"] as Dictionary)["goods"]]:
		for g: Dictionary in list:
			if g.has("ref"):
				refs[String(g["ref"])] = true
			elif g.has("asset"):
				held_assets[String(g["asset"])] = true
			else:
				stacks[String(g["id"])] = int(stacks.get(String(g["id"]), 0)) + int(g["count"])
	for slot: String in c["worn"]:
		var w: Dictionary = (c["worn"] as Dictionary)[slot]
		if w.has("ref"):
			refs[String(w["ref"])] = true
	var kit := _kit(c)
	# The new worn set.
	for slot: String in worn:
		var w: Dictionary = worn[slot]
		if w.has("ref") and not refs.has(String(w["ref"])):
			return _no(404, "unknown")
		if w.has("id") and not kit.has(String(w["id"])):
			return _no(404, "unknown")
		if w.has("asset"):
			var a: Dictionary = items.get(String(w["asset"]), {})
			if a.is_empty() or String(a.get("owner", "")) != wallet:
				return _no(404, "unknown")
			if String(a.get("state", "")) != "free":
				return _no(409, "held")
		if w.has("ref"):
			refs.erase(String(w["ref"]))
	var audit := GearAudit.check(_worn_things(worn), 1, int(c.get("level", 1)))
	if not String(audit.get("code", "")).is_empty():
		return _no(409, "audit", {"code": audit["code"]})
	# The new pack.
	var new_pack: Array = []
	var shared := {}
	for g: Dictionary in pack:
		if g.has("ref"):
			if not refs.has(String(g["ref"])):
				return _no(404, "unknown")
			refs.erase(String(g["ref"]))
			new_pack.append({"ref": String(g["ref"])})
		elif g.has("asset"):
			var a: Dictionary = items.get(String(g["asset"]), {})
			if a.is_empty():
				return _no(404, "unknown")
			if String(a.get("state", "")) != "free":
				return _no(409, "held")
			new_pack.append({"asset": String(g["asset"])})
		else:
			var id := String(g.get("id", ""))
			var n := int(g.get("count", 0))
			if n <= 0:
				continue
			if int(stacks.get(id, 0)) < n:
				return _no(404, "unknown")
			var lim := CityItems.carry(id)
			if lim > 0 and n > lim:
				return _no(409, "carry", {"limit": lim, "id": id})
			var sl := CityItems.shared_limit(id)
			if not sl.is_empty():
				shared[sl] = int(shared.get(sl, 0)) + n
				if int(shared[sl]) > int(CityItems.SHARED_LIMITS.get(sl, 99)):
					return _no(409, "carry", {"limit": CityItems.SHARED_LIMITS.get(sl, 99), "id": sl})
			stacks[id] = int(stacks[id]) - n
			_add_stack(new_pack, id, n)
	# The bound start stays with the character: it is never banked (C16).
	for id: String in c["bound"]:
		if _count_in(new_pack, id) < mini(int((c["bound"] as Dictionary)[id]), _count_in(c["pack"], id)):
			return _no(409, "bound")
	for b: String in ["1", "2"]:
		var id := String(buttons.get(b, ""))
		if not id.is_empty() and (_count_in(new_pack, id) == 0 or not CityItems.can_button(id)):
			return _no(409, "not_sold")
	# Everything else held goes to the vault.
	var vault: Array = []
	for id: String in stacks:
		if int(stacks[id]) > 0:
			_add_stack(vault, id, int(stacks[id]))
	for r: String in refs:
		vault.append({"ref": r})
	if vault.size() > int((c["vault"] as Dictionary)["slots"]):
		return _no(409, "vault_full", {"slots": (c["vault"] as Dictionary)["slots"]})
	for r: String in refs:
		(pieces[r] as Dictionary)["state"] = "vault"
	for g: Dictionary in new_pack:
		if g.has("ref"):
			(pieces[String(g["ref"])] as Dictionary)["state"] = "pack"
	c["worn"] = worn.duplicate(true)
	c["pack"] = new_pack
	(c["vault"] as Dictionary)["goods"] = vault
	var kept := {}
	for b: String in ["1", "2"]:
		if not String(buttons.get(b, "")).is_empty():
			kept[b] = String(buttons[b])
	c["buttons"] = kept
	return _ok(city_state(c))


## The C9 `items` of the next descent from the city state (what `loadoutOf` would return).
func sheet_items(c: Dictionary) -> Array:
	var out: Array = []
	for slot in CityItems.SLOTS:
		var w: Dictionary = (c["worn"] as Dictionary).get(slot, {})
		if w.is_empty():
			continue
		out.append(_sheet_entry(w, slot))
	var b1 := String((c["buttons"] as Dictionary).get("1", ""))
	var b2 := String((c["buttons"] as Dictionary).get("2", ""))
	var rest: Array = []
	for g: Dictionary in c["pack"]:
		var e := _sheet_entry(g, "")
		if g.has("id") and String(g["id"]) == b1 and not b1.is_empty():
			e["button"] = 1
			out.append(e)
		elif g.has("id") and String(g["id"]) == b2 and not b2.is_empty():
			e["button"] = 2
			rest.push_front(e)
		else:
			rest.append(e)
	var buttoned: Array = rest.filter(func(e: Dictionary) -> bool: return e.has("button"))
	var plain: Array = rest.filter(func(e: Dictionary) -> bool: return not e.has("button"))
	plain.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["id"]) < String(b["id"]))
	return out + buttoned + plain


func _sheet_entry(g: Dictionary, slot: String) -> Dictionary:
	var e := {}
	if g.has("ref"):
		var p: Dictionary = pieces.get(String(g["ref"]), {})
		e = {"id": p.get("id", ""), "count": 1, "pattern": p.get("pattern", ""), "tier": p.get("tier", 1), "wear": p.get("wear", 0)}
	elif g.has("asset"):
		var a: Dictionary = items.get(String(g["asset"]), {})
		e = {"id": a.get("id", ""), "count": 1, "asset": g["asset"], "wear": a.get("wear", 0)}
		if a.has("pattern"):
			e["pattern"] = a["pattern"]
			e["tier"] = a["tier"]
	else:
		e = {"id": g.get("id", ""), "count": int(g.get("count", 1))}
	if not slot.is_empty():
		e["slot"] = slot
	return e


func _worn_things(worn: Dictionary) -> Dictionary:
	var out := {}
	for slot: String in worn:
		out[slot] = thing_of(worn[slot])
	return out


## A worn or carried entry as a thing CityItems reads: the piece's registry row, the asset's view.
func thing_of(g: Dictionary) -> Dictionary:
	if g.has("ref"):
		var p: Dictionary = (pieces.get(String(g["ref"]), {}) as Dictionary).duplicate()
		p["ref"] = g["ref"]
		return p
	if g.has("asset"):
		return (items.get(String(g["asset"]), {}) as Dictionary).duplicate()
	return g.duplicate()


func _kit(c: Dictionary) -> Array:
	var cls := Content.class_def(String(c.get("class", "")))
	return [String(cls.get("weapon", "")), "plain_clothes"]


# ---------------------------------------------------------------- stalls, smithies, the Assay House

func _buy(c: Dictionary, body: Dictionary, key: String) -> Dictionary:
	var to := String(body.get("to", "pack"))
	var count := maxi(1, int(body.get("count", 1)))
	if String(body.get("from", "")) == "assay":
		return _buy_assay(c, body, key, to)
	var id := String(body.get("id", ""))
	var tier := int(body.get("tier", 0))
	var thing := {"id": id, "count": count}
	var price := 0
	if tier > 0:
		var pattern := String(body.get("pattern", ""))
		var fam := CityItems.slot_family(id)
		if tier > 2 or fam.is_empty() or not CityItems.patterns(id).has(pattern):
			return _no(409, "not_sold")
		if fam == "weapon" and not (Content.class_def(String(c.get("class", ""))).get("families", []) as Array).has(id):
			return _no(409, "not_sold")
		thing = {"id": id, "pattern": pattern, "tier": tier, "kind": "equipment"}
		price = CityItems.list_price(thing) * count
	else:
		var e := Content.item(id)
		if String(e.get("sold", "")) != "stall" or int(e.get("price", 0)) <= 0:
			return _no(409, "not_sold")
		price = int(e["price"]) * count
	var room := _room_for(c, thing, count, to)
	if not room.is_empty():
		return room
	var short := _debit(c, price, "goods", key, id)
	if not short.is_empty():
		return short
	for i in (count if tier > 0 else 1):
		if tier > 0:
			var ref := _new_piece(id, String(thing["pattern"]), tier, CityItems.gear("durability", tier), String(c["asset"]), to)
			_place(c, {"ref": ref}, to)
		else:
			_place(c, {"id": id, "count": count}, to)
	return _ok(city_state(c))


func _buy_assay(c: Dictionary, body: Dictionary, key: String, to: String) -> Dictionary:
	var want_ref := String(body.get("ref", ""))
	var want_id := String(body.get("id", ""))
	var count := maxi(1, int(body.get("count", 1)))
	for i in assay_stock.size():
		var s := assay_stock[i]
		if (not want_ref.is_empty() and String(s.get("ref", "")) == want_ref) or (want_ref.is_empty() and String(s.get("id", "")) == want_id):
			if int(s.get("count", 1)) < count:
				return _no(409, "carry", {"limit": s.get("count", 1)})
			var thing: Dictionary = thing_of({"ref": want_ref}) if not want_ref.is_empty() else {"id": want_id, "count": count}
			var room := _room_for(c, thing, count, to)
			if not room.is_empty():
				return room
			var short := _debit(c, int(s["price"]) * count, "goods", key, want_ref if not want_ref.is_empty() else want_id)
			if not short.is_empty():
				return short
			if not want_ref.is_empty():
				assay_stock.remove_at(i)
				(pieces[want_ref] as Dictionary)["character"] = c["asset"]
				_place(c, {"ref": want_ref}, to)
			else:
				s["count"] = int(s["count"]) - count
				if int(s["count"]) <= 0:
					assay_stock.remove_at(i)
				_place(c, {"id": want_id, "count": count}, to)
			return _ok(city_state(c))
	return _no(404, "unknown")


## The Assay House pays assay (C15 sell). A stack or a good piece is paid at once; an asset
## answers a burn_item transaction for the owner to sign, and the credit lands when it confirms.
func _sell(c: Dictionary, body: Dictionary, key: String) -> Dictionary:
	var asset := String(c["asset"])
	if body.has("asset"):
		var a: Dictionary = items.get(String(body["asset"]), {})
		if a.is_empty() or String(a.get("owner", "")) != wallet:
			return _no(404, "unknown")
		if bool(a.get("heirloom", false)) or String(a.get("state", "")) != "free":
			return _no(409, "held")
		var pay := CityItems.assay(a)
		if pay <= 0:
			return _no(409, "not_sold")
		return _tx({"kind": "burn", "why": "assay", "asset": body["asset"], "character": asset, "pay": pay, "key": key})
	if body.has("ref"):
		var ref := String(body["ref"])
		if not _holds_ref(c, ref, false):
			return _no(404, "unknown") if not _holds_ref(c, ref, true) else _no(409, "held")
		if c["heirloom"] is String and String(c["heirloom"]) == ref:
			return _no(409, "held")
		var row: Dictionary = pieces[ref]
		var pay := CityItems.assay(row)
		_take(c, {"ref": ref})
		row["state"] = "sold"
		assay_stock.append({"ref": ref, "id": row["id"], "count": 1, "price": CityItems.list_price(row)})
		entry(asset, pay, "faucet", "assay", key, ref)
		return _ok(city_state(c))
	var id := String(body.get("id", ""))
	var count := maxi(1, int(body.get("count", 1)))
	if _kit(c).has(id):
		return _no(409, "bound")
	var free := _count_in(c["pack"], id) + _count_in((c["vault"] as Dictionary)["goods"], id) - int((c["bound"] as Dictionary).get(id, 0))
	if free < count:
		return _no(409, "bound") if _count_in(c["pack"], id) >= count else _no(404, "unknown")
	var pay := CityItems.assay({"id": id}) * count
	if pay <= 0:
		return _no(409, "not_sold")
	_take(c, {"id": id, "count": count})
	_add_stack(assay_stock, id, count)
	for s in assay_stock:
		if String(s.get("id", "")) == id:
			s["price"] = CityItems.list_price({"id": id})
	entry(asset, pay, "faucet", "assay", key, id)
	return _ok(city_state(c))


func _appraise(c: Dictionary, body: Dictionary, key: String) -> Dictionary:
	var row := _target(c, body)
	if row.is_empty():
		return _no(404, "unknown")
	var short := _debit(c, CityItems.priced(SERVICES["appraisal"], _mod(c)), "appraisal", key)
	if not short.is_empty():
		return short
	row["appraised"] = true
	return _ok(city_state(c))


func _search(c: Dictionary, body: Dictionary, key: String) -> Dictionary:
	var id := String(body.get("id", ""))
	var short := _debit(c, CityItems.priced(SERVICES["search"], _mod(c)), "search", key, id)
	if not short.is_empty():
		return short
	var found: Array = []
	for s in sales:
		if String(s.get("id", "")) == id:
			found.append(s)
	var asks: Array = (_board({"id": id})["listings"] as Array).slice(0, 5)
	var out := city_state(c)
	out["search"] = {"id": id, "sales": found.slice(maxi(0, found.size() - 20)), "asks": asks}
	return _ok(out)


func _repair(c: Dictionary, body: Dictionary, key: String) -> Dictionary:
	var row := _target(c, body)
	if row.is_empty():
		return _no(404, "unknown")
	if int(row.get("repairs", 0)) >= 3:
		return _no(409, "not_sold")
	var price := CityItems.repair_price(row, _mod(c))
	if price <= 0:
		return _no(409, "not_sold")
	var relic := String(row.get("kind", "")) == "relic"
	var short := _debit(c, price, "mend" if relic else "repair", key)
	if not short.is_empty():
		return short
	row["wear"] = CityItems.durability(row)
	row["repairs"] = int(row.get("repairs", 0)) + 1
	row["fade"] = 100
	return _ok(city_state(c))


func _salvage(c: Dictionary, body: Dictionary, key: String) -> Dictionary:
	if body.has("asset"):
		var a: Dictionary = items.get(String(body["asset"]), {})
		if a.is_empty() or not a.has("pattern"):
			return _no(409, "not_sold")
		if String(a.get("state", "")) != "free" or bool(a.get("heirloom", false)):
			return _no(409, "held")
		return _tx({"kind": "burn", "why": "salvage", "asset": body["asset"], "character": c["asset"], "key": key})
	var ref := String(body.get("ref", ""))
	if not _holds_ref(c, ref, false):
		return _no(404, "unknown")
	var row: Dictionary = pieces[ref]
	_take(c, {"ref": ref})
	row["state"] = "lost"
	_add_stack(c["pack"], "material_%d" % CityItems.gear("material", int(row["tier"])), maxi(1, CityItems.units(String(row["id"])) / 2))
	return _ok(city_state(c))


# ---------------------------------------------------------------- the bank (C19)

func _vault_slots(c: Dictionary, key: String) -> Dictionary:
	var v: Dictionary = c["vault"]
	if int(v["slots"]) >= VAULT_MAX:
		return _no(409, "not_sold")
	var short := _debit(c, CityItems.priced(SERVICES["vault_slots"], _mod(c)), "vault_slots", key)
	if not short.is_empty():
		return short
	v["slots"] = int(v["slots"]) + 10
	return _ok(city_state(c))


func _heirloom(c: Dictionary, body: Dictionary, key: String) -> Dictionary:
	if not body.has("ref") and not body.has("asset"):
		_set_heirloom(c, null)
		return _ok(city_state(c))
	if body.has("asset"):
		var a: Dictionary = items.get(String(body["asset"]), {})
		if a.is_empty() or String(a.get("owner", "")) != wallet:
			return _no(404, "unknown")
		if String(a.get("state", "")) == "listed":
			return _no(409, "held")
	elif not _holds_ref(c, String(body["ref"]), true):
		return _no(404, "unknown")
	var short := _debit(c, CityItems.priced(SERVICES["heirloom_seal"], _mod(c)), "heirloom_seal", key)
	if not short.is_empty():
		return short
	_set_heirloom(c, String(body["asset"]) if body.has("asset") else String(body["ref"]))
	return _ok(city_state(c))


func _set_heirloom(c: Dictionary, which: Variant) -> void:
	for a: String in items:
		(items[a] as Dictionary)["heirloom"] = false
	for r: String in pieces:
		(pieces[r] as Dictionary)["heirloom"] = false
	# C15: the city state's `heirloom` is the sealed thing's key (a ref or an asset), or null.
	c["heirloom"] = which
	if which is String:
		var k: String = which
		if items.has(k):
			(items[k] as Dictionary)["heirloom"] = true
		elif pieces.has(k):
			(pieces[k] as Dictionary)["heirloom"] = true


## C19 the finder's choice: Keep pays 10% of assay (salvage_duty); Return earns 2% (bounty) and
## sends the piece to the Guild for the dead one's heir. A sealed heirloom is always Returned.
func _find_choice(c: Dictionary, id: String, body: Dictionary, key: String) -> Dictionary:
	var finds: Array = c["finds"]
	for i in finds.size():
		var f: Dictionary = finds[i]
		if str(f["id"]) != id:
			continue
		var held := CityItems.held_of(String(f["item"]))
		var thing := thing_of(held)
		var value := CityItems.assay(thing)
		if bool(body.get("keep", false)):
			if bool(f.get("heirloom", false)):
				return _no(409, "held")
			var short := _debit(c, maxi(1, value * 10 / 100), "salvage_duty", key, id)
			if not short.is_empty():
				return short
			if held.has("asset"):
				var a: Dictionary = items[String(held["asset"])]
				a["owner"] = wallet
				a["state"] = "free"
			else:
				_place(c, held, "pack")
		else:
			entry(String(c["asset"]), maxi(1, value * 2 / 100), "faucet", "bounty", key, id)
		finds.remove_at(i)
		return _ok(city_state(c))
	return _no(404, "unknown")


func _inheritance(c: Dictionary) -> Array:
	var out: Array = []
	for e in estates:
		if String(e["heirWallet"]) == String(c.get("wallet", "")) and String(e["from"]) != String(c["asset"]):
			var returned: Array = []
			for r: Dictionary in e["returned"]:
				var fee := maxi(1, ceili(CityItems.assay(thing_of(CityItems.held_of(String(r["item"])))) * int(e.get("redeemPct", 10)) / 100.0))
				returned.append({"id": r["id"], "item": r["item"], "fee": fee})
			out.append({"from": e["from"], "name": e["name"], "state": e["state"], "owed": e["owed"],
				"goods": (e["goods"] as Array).duplicate(true), "returned": returned, "forfeitAt": 12})
	return out


func _redeem(c: Dictionary, body: Dictionary, key: String) -> Dictionary:
	for e in estates:
		if String(e["heirWallet"]) != String(c["wallet"]):
			continue
		if body.has("from") and String(e["from"]) == String(body["from"]) and String(e["state"]) == "sealed":
			var short := _debit(c, int(e["owed"]), "death_duty", key, String(e["from"]))
			if not short.is_empty():
				return short
			for g: Dictionary in e["goods"]:
				_place(c, g, "vault")
			e["goods"] = []
			e["owed"] = 0
			e["state"] = "waiting"
			return _ok(city_state(c))
		if body.has("item"):
			var returned: Array = e["returned"]
			for i in returned.size():
				var r: Dictionary = returned[i]
				if str(r["id"]) == str(body["item"]):
					var held := CityItems.held_of(String(r["item"]))
					var fee := maxi(1, ceili(CityItems.assay(thing_of(held)) * int(e.get("redeemPct", 10)) / 100.0))
					var short := _debit(c, fee, "redeem_fee", key, String(e["from"]))
					if not short.is_empty():
						return short
					_place(c, held, "vault")
					returned.remove_at(i)
					return _ok(city_state(c))
	return _no(404, "unknown")


func _heir_tx(c: Dictionary, body: Dictionary) -> Dictionary:
	var heir := String(body.get("heir", ""))
	if heir.length() < 32:
		return _no(400, "unknown")
	if heir != wallet and not heirs_any_wallet:
		return _no(403, "heir_wallet")
	if String(c.get("state", "")) == "descent":
		return _no(409, "in_descent")
	return _tx({"kind": "heir", "character": c["asset"], "heir": heir})


# ---------------------------------------------------------------- the temple and the Guild

func _delete_essence(c: Dictionary, body: Dictionary, key: String) -> Dictionary:
	var slot := int(body.get("slot", -1))
	var ess: Dictionary = {}
	for e: Dictionary in c["essences"]:
		if int(e.get("slot", -1)) == slot:
			ess = e
	if ess.is_empty():
		return _no(404, "unknown")
	var def := Content.essence(String(ess["id"]))
	var kind := String(def.get("kind", "normal"))
	if kind == "lord" or kind == "floor_lord":
		return _no(409, "not_sold")
	var typed := String(body.get("name", "")).strip_edges().to_lower()
	if typed != String(def.get("name", ess["id"])).to_lower():
		return _no(409, "confirm")
	if kind == "warden" and int(ess.get("grade", 9)) <= 5 and not bool(body.get("again", false)):
		return _no(409, "confirm")
	var price := CityItems.priced(SERVICES["deletion"] * (1 << int(c.get("deletions", 0))), _mod(c))
	var short := _debit(c, price, "deletion", key, String(ess["id"]))
	if not short.is_empty():
		return short
	(c["essences"] as Array).erase(ess)
	c["deletions"] = int(c.get("deletions", 0)) + 1
	return _ok(city_state(c))


func _cure(c: Dictionary, body: Dictionary, key: String) -> Dictionary:
	var stacks := int(body.get("stacks", 0))
	if stacks <= 0 or stacks > int(c.get("curses", 0)):
		return _no(404, "unknown")
	var short := _debit(c, CityItems.priced(SERVICES["cure"] * stacks, _mod(c)), "cure", key)
	if not short.is_empty():
		return short
	c["curses"] = int(c["curses"]) - stacks
	return _ok(city_state(c))


## Guild and Delver Grades: soul grade = (2 x sum + n) / (2n) over printed grades, a floor-lord
## essence counting 1, and 9 with none; the Guild grade is the worse of it and the best passed
## (grades 9 to 7 need nothing passed).
static func soul_grade(essences: Array) -> int:
	var n := essences.size()
	if n == 0:
		return 9
	var total := 0
	for e: Dictionary in essences:
		var kind := String(Content.essence(String(e.get("id", ""))).get("kind", "normal"))
		total += 1 if kind == "lord" or kind == "floor_lord" else int(e.get("grade", 9))
	return (2 * total + n) / (2 * n)


func grade_card(c: Dictionary) -> Dictionary:
	var soul := soul_grade(c["essences"])
	var passed := 9
	var list: Array = []
	for e: Dictionary in c["essences"]:
		list.append({"id": e["id"], "grade": e["grade"]})
	return {"soul": soul, "guild": maxi(soul, mini(passed, 7)), "passed": passed, "essences": list}


## A stand-in party for the Guild's board: the local character and two mates of the mock.
func mock_room(code: String, c: Dictionary) -> Dictionary:
	var k := code if not code.is_empty() else "DUN7"
	if not rooms.has(k):
		var members: Array = [{"asset": c.get("asset", ""), "name": c.get("name", "You"), "leader": true}]
		for mate: Array in [["Isolde", "elf", "ranger"], ["Hrafn", "barbarian", "mender"]]:
			var a := _key(44)
			members.append({"asset": a, "name": mate[0], "race": mate[1], "class": mate[2], "leader": false})
			entry(a, 2400 + _rng.randi_range(0, 4000), "faucet", "drop", "drop:%s:%s" % [_hex(16), a])
		rooms[k] = {"code": k, "members": members, "tether": false, "started": false}
	var room: Dictionary = (rooms[k] as Dictionary).duplicate(true)
	for m: Dictionary in room["members"]:
		m["balance"] = balance(String(m["asset"]))
	return room


## C15 the Tether: 1,500 / n from each of the n members, the leader paying any remainder; refused
## for a solo room, a started or Tethered one, and when a member is short (with its slot).
func _tether(code: String, body: Dictionary) -> Dictionary:
	if not rooms.has(code):
		return _no(404, "unknown")
	var room: Dictionary = rooms[code]
	var members: Array = room["members"]
	if members.size() < 2 or bool(room["started"]) or bool(room["tether"]):
		return _no(409, "not_sold")
	var n := members.size()
	var share := TETHER / n
	var leader_share := share + TETHER - share * n
	for i in n:
		var m: Dictionary = members[i]
		var cost := leader_share if bool(m.get("leader", false)) else share
		if balance(String(m["asset"])) < cost:
			return _no(409, "short", {"need": cost, "balance": balance(String(m["asset"])), "slot": i})
	var request := String(body.get("request", _hex(16)))
	for m: Dictionary in members:
		var cost := leader_share if bool(m.get("leader", false)) else share
		entry(String(m["asset"]), -cost, "sink", "tether", "req:%s:%s" % [String(m["asset"]), request], code)
	room["tether"] = true
	# The server answers {code, bell, tether, paid}; the desk reads the room again for its members.
	var paid: Array = []
	for i in n:
		var m: Dictionary = members[i]
		paid.append({"slot": i, "character": m["asset"], "amount": leader_share if bool(m.get("leader", false)) else share})
	return _ok({"code": code, "bell": CityItems.bell_now() + 1, "tether": true, "paid": paid})


# ---------------------------------------------------------------- the calendar and the Tithe (C18)

static func tithe_for(year: int, race: String) -> int:
	var base := mini(60000 + 30000 * (year - 1), 300000)
	return base * int(TITHE_RATE.get(race, 100)) / 100


func tithe_view(c: Dictionary) -> Dictionary:
	var t: Dictionary = c["tithe"]
	var bells := int(c.get("bellsEntered", 0))
	var year := bells / 12 + 1
	var race := String(c.get("race", "human"))
	var debt: Variant = null
	if t["debt"] is Dictionary:
		var d: Dictionary = t["debt"]
		debt = {"amount": d["amount"], "grace": d["grace"], "condemnAfter": d["condemnAfter"], "year": d["year"]}
	return {"year": year, "bellsEntered": bells, "dueAt": 12 * year, "bellsLeft": 12 * year - bells,
		"rate": TITHE_RATE.get(race, 100), "amount": tithe_for(year, race),
		"deferralsLeft": int(DEFERRALS.get(race, 0)) - int(t["deferrals"]), "deferred": t["deferred"],
		"deferring": year if int(t["deferNext"]) == year else null, "debt": debt, "paid": (t["paid"] as Array).duplicate(true),
		"condemns": condemn_switch, "barred": bool(t.get("barred", false))}


func _tithe_pay(c: Dictionary, key: String) -> Dictionary:
	var t: Dictionary = c["tithe"]
	if not t["debt"] is Dictionary:
		return _no(404, "unknown")
	var d: Dictionary = t["debt"]
	var have := earned(String(c["asset"]))
	if have < int(d["amount"]):
		return _no(409, "short", {"need": int(d["amount"]), "balance": have})
	_pay_tithe(c, int(d["year"]), int(d["amount"]))
	return _ok(city_state(c))


func _tithe_defer(c: Dictionary) -> Dictionary:
	var t: Dictionary = c["tithe"]
	var race := String(c.get("race", ""))
	var year := int(c["bellsEntered"]) / 12 + 1
	if int(DEFERRALS.get(race, 0)) - int(t["deferrals"]) <= 0 or t["debt"] is Dictionary:
		return _no(409, "not_sold")
	if t["deferred"] is Dictionary and int((t["deferred"] as Dictionary)["year"]) == year:
		return _no(409, "not_sold")
	t["deferNext"] = year
	return _ok(city_state(c))


func _pay_tithe(c: Dictionary, year: int, amount: int) -> void:
	var t: Dictionary = c["tithe"]
	if amount > 0:
		entry(String(c["asset"]), -amount, "sink", "tithe", "tithe:%s:%d" % [String(c["asset"]), year], "year %d" % year)
	(t["paid"] as Array).append({"year": year, "amount": amount, "bell": CityItems.bell_now(), "tx": _key(88)})
	t["settled"] = year
	t["debt"] = null
	t["deferred"] = null
	t["barred"] = false


## OFFLINE MOCK of one Bell's settlement for a living delver (what settleRun does at the verdict,
## C15): the Bell is entered (a grace Bell raises the debt), the haul's shards land as `drop`,
## board is taken, and the Tithe falls due at the 12y-th Bell, is paid whole from earned shards
## or opens grace, and after the second grace Noonfall bars or condemns.
func play_bell(c: Dictionary, shards: int) -> Dictionary:
	var t: Dictionary = c["tithe"]
	if String(c.get("state", "")) == "dead":
		return _no(409, "dead")
	if bool(t.get("barred", false)):
		return _no(409, "tithe")
	var asset := String(c["asset"])
	c["bellsEntered"] = int(c["bellsEntered"]) + 1
	wallet_bells += 1
	var b := int(c["bellsEntered"])
	if t["debt"] is Dictionary:
		var d: Dictionary = t["debt"]
		d["grace"] = b - int(d["dueBell"])
		d["amount"] = int(d["base"]) * (100 + 10 * int(d["grace"])) / 100
	var run := _hex(16)
	if shards > 0:
		entry(asset, shards, "faucet", "drop", "drop:%s:%s" % [run, asset], run)
	var board := CityItems.priced(SERVICES["board"], CityItems.modifier(String(c.get("race", "")), "board"))
	entry(asset, -mini(board, maxi(0, balance(asset))), "sink", "board", "board:%s:%s" % [run, asset], run)
	var race := String(c.get("race", "human"))
	if t["debt"] is Dictionary:
		var d: Dictionary = t["debt"]
		if earned(asset) >= int(d["amount"]):
			_pay_tithe(c, int(d["year"]), int(d["amount"]))
		elif int(d["grace"]) >= 2:
			if condemn_switch:
				_city_death(c, "tithe")
			else:
				t["barred"] = true
	elif b % 12 == 0:
		var y := b / 12
		var amount := tithe_for(y, race)
		if int(t["deferNext"]) == y:
			t["deferred"] = {"year": y, "amount": amount}
			t["deferrals"] = int(t["deferrals"]) + 1
			t["deferNext"] = 0
			t["settled"] = y
			(t["paid"] as Array).append({"year": y, "amount": 0, "bell": CityItems.bell_now(), "tx": _key(88), "deferred": true})
		else:
			if t["deferred"] is Dictionary and int((t["deferred"] as Dictionary)["year"]) == y - 1:
				amount += int((t["deferred"] as Dictionary)["amount"])
			if amount == 0 or earned(asset) >= amount:
				_pay_tithe(c, y, amount)
			else:
				t["debt"] = {"amount": amount, "base": amount, "grace": 0, "year": y, "dueBell": b, "condemnAfter": b + 2}
	return _ok(city_state(c))


func _surrender_tx(c: Dictionary, body: Dictionary) -> Dictionary:
	if String(body.get("name", "")).strip_edges() != String(c.get("name", "")):
		return _no(400, "confirm")
	if String(c.get("state", "")) != "alive":
		return _no(409, String(c.get("state", "dead")))
	return _tx({"kind": "surrender", "character": c["asset"]})


## A death in the city (C19 at a death, with the Tithe's or a surrender's cause): listings close,
## the open Tithe is taken, the duty falls on the estate, and the vault opens or is sealed for
## the heir's next character. The epitaph wall gains it.
func _city_death(c: Dictionary, cause: String) -> void:
	var asset := String(c["asset"])
	c["state"] = "dead"
	for l: String in listings:
		var listing: Dictionary = listings[l]
		if String(listing["seller"]) == asset and String(listing["state"]) == "open":
			_close_listing(listing)
	var t: Dictionary = c["tithe"]
	if t["debt"] is Dictionary:
		var owe := int((t["debt"] as Dictionary)["amount"])
		var take := mini(owe, balance(asset))
		if take > 0:
			entry(asset, -take, "sink", "tithe", "death:%s:tithe" % asset, "estate")
		t["debt"] = null
	var goods: Array = ((c["vault"] as Dictionary)["goods"] as Array).duplicate(true)
	for g: Dictionary in c["pack"]:
		if not (g.has("id") and (c["bound"] as Dictionary).has(String(g["id"]))):
			goods.append(g)
	var value := balance(asset)
	for g: Dictionary in goods:
		value += CityItems.assay(thing_of(g)) * maxi(1, int(g.get("count", 1)))
	var duty := estate_duty(value)
	var cash := balance(asset)
	var estate := {"from": asset, "name": c.get("name", ""), "heirWallet": c.get("heir", wallet), "goods": goods,
		"returned": [], "owed": 0, "state": "waiting", "redeemPct": 10}
	if cash >= duty:
		if duty > 0:
			entry(asset, -duty, "sink", "death_duty", "death:%s:duty" % asset, asset)
		var rest := balance(asset)
		if rest > 0:
			entry(asset, -rest, "transfer", "inheritance", "death:%s:inheritance" % asset, asset)
			estate["shards"] = rest
	else:
		if cash > 0:
			entry(asset, -cash, "sink", "death_duty", "death:%s:duty" % asset, asset)
		estate["state"] = "sealed"
		estate["owed"] = duty - cash
	estates.append(estate)
	epitaphs.push_front({"asset": asset, "name": c.get("name", ""), "race": c.get("race", ""), "class": c.get("class", ""),
		"level": c.get("level", 1), "cause": cause, "tick": 0, "inputHash": "", "diedTs": int(Time.get_unix_time_from_system())})


## C19 step 3: the duty is 30% of the assayed value, rounded in the city's favour.
static func estate_duty(value: int) -> int:
	return (value * 30 + 99) / 100


## Passes an open estate's shards to the heir's new character (its first city visit).
func claim_estates(c: Dictionary) -> void:
	for e in estates:
		if String(e["heirWallet"]) == String(c.get("wallet", "")) and String(e["from"]) != String(c["asset"]) and String(e["state"]) == "waiting" and int(e.get("shards", 0)) > 0:
			entry(String(c["asset"]), int(e["shards"]), "transfer", "inheritance", "death:%s:heir" % String(e["from"]), String(e["from"]))
			for g: Dictionary in e["goods"]:
				_place(c, g, "vault")
			e["goods"] = []
			e["shards"] = 0


# ---------------------------------------------------------------- the market (C17)

func _board(query: Dictionary) -> Dictionary:
	_settle_market()
	var out: Array = []
	for l: String in listings:
		var listing: Dictionary = listings[l]
		if String(listing["state"]) != "open":
			continue
		var it: Dictionary = listing["item"]
		if query.has("id") and not String(query["id"]).is_empty() and String(it.get("id", "")) != String(query["id"]):
			continue
		if query.has("kind") and not String(query["kind"]).is_empty() and _kind_of(it) != String(query["kind"]):
			continue
		if query.has("tier") and not String(query["tier"]).is_empty() and int(it.get("tier", 0)) != int(query["tier"]):
			continue
		out.append(_public_listing(listing))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["price"]) != int(b["price"]):
			return int(a["price"]) < int(b["price"])
		return int(a["listedBell"]) < int(b["listedBell"]) or (int(a["listedBell"]) == int(b["listedBell"]) and String(a["listing"]) < String(b["listing"])))
	return {"listings": out, "next": null}


static func _kind_of(it: Dictionary) -> String:
	if it.has("asset"):
		return String(it.get("kind", "equipment"))
	var k := String(CityItems.entry(String(it.get("id", ""))).get("kind", ""))
	return "consumable" if k == "draught" or k == "tool" else k


func _public_listing(l: Dictionary) -> Dictionary:
	var it: Dictionary = l["item"]
	var item: Dictionary = (items[String(it["asset"])] as Dictionary).duplicate(true) if it.has("asset") and items.has(String(it["asset"])) else it.duplicate()
	return {"listing": l["listing"], "seller": l["seller"], "item": item, "price": l["price"], "fee": l["fee"],
		"listedBell": l["listedBell"], "expiresBell": l["expiresBell"], "state": l["state"]}


## C17 the fee: price x rate / 100, rounded down, at least 1; rate 5, or 10 for a Dragonkin seller.
static func fee_for(price: int, race: String) -> int:
	return maxi(1, price * (10 if race == "dragonkin" else 5) / 100)


func gate(c: Dictionary) -> Dictionary:
	var age := (int(Time.get_unix_time_from_system()) - wallet_since) / 86400
	var week := 0
	var since := CityItems.bell_now() - LISTING_BELLS
	for l: String in listings:
		var listing: Dictionary = listings[l]
		if String(listing["seller"]) == String(c["asset"]) and int(listing["listedBell"]) > since:
			week += 1
	return {"ageDays": age, "bells": wallet_bells, "listingsThisWeek": week, "open": age >= 14 and wallet_bells >= 24 and week < 10}


func _my_market(c: Dictionary) -> Dictionary:
	_settle_market()
	var mine: Array = []
	var sold: Array = []
	for l: String in listings:
		var listing: Dictionary = listings[l]
		if String(listing["seller"]) != String(c["asset"]):
			continue
		if String(listing["state"]) == "sold":
			sold.append(_public_listing(listing))
		elif String(listing["state"]) in ["open", "pending", "settling"]:
			mine.append(_public_listing(listing))
	return {"listings": mine, "sales": sold, "gate": gate(c)}


func _market_list(c: Dictionary, body: Dictionary, key: String) -> Dictionary:
	var g := gate(c)
	if not bool(g["open"]):
		var why := "age" if int(g["ageDays"]) < 14 else ("bells" if int(g["bells"]) < 24 else "listings")
		return _no(409, "gate", {"condition": why, "ageDays": g["ageDays"], "bells": g["bells"], "listingsThisWeek": g["listingsThisWeek"]})
	var price := int(body.get("price", 0))
	if price < 1:
		return _no(404, "unknown")
	var id := _hex(16)
	var fee := fee_for(price, String(c.get("race", "")))
	var listing := {"listing": id, "seller": c["asset"], "price": price, "fee": fee, "listedBell": CityItems.bell_now(),
		"expiresBell": CityItems.bell_now() + LISTING_BELLS, "state": "open"}
	if body.has("asset"):
		var a: Dictionary = items.get(String(body["asset"]), {})
		if a.is_empty() or String(a.get("owner", "")) != wallet:
			return _no(404, "unknown")
		if bool(a.get("heirloom", false)) or String(a.get("state", "")) != "free" or _worn_asset(c, String(body["asset"])):
			return _no(409, "held")
		if String(a.get("kind", "")) == "relic" and int(a.get("number", 0)) < 10:
			return _no(409, "not_sold")
		listing["item"] = {"asset": body["asset"]}
		listing["state"] = "pending"
		listings[id] = listing
		var tx := _tx({"kind": "list", "listing": id, "asset": body["asset"]})
		(tx["data"] as Dictionary)["listing"] = id
		return tx
	var item_id := String(body.get("id", ""))
	var count := int(body.get("count", 1))
	if count > 20:
		return _no(409, "stack")
	if _kit(c).has(item_id):
		return _no(409, "bound")
	var free := _count_in(c["pack"], item_id) + _count_in((c["vault"] as Dictionary)["goods"], item_id) - int((c["bound"] as Dictionary).get(item_id, 0))
	if free < count:
		return _no(409, "bound") if _count_in(c["pack"], item_id) >= count else _no(404, "unknown")
	_take(c, {"id": item_id, "count": count})
	listing["item"] = {"id": item_id, "count": count}
	listings[id] = listing
	return _ok({"listing": id})


func _market_buy(id: String, body: Dictionary) -> Dictionary:
	var l: Dictionary = listings.get(id, {})
	var c := record(String(body.get("character", "")))
	if l.is_empty() or c.is_empty():
		return _no(404, "unknown")
	if String(l["state"]) != "open":
		return _no(409, "closed")
	if String(l["seller"]) == String(c["asset"]):
		return _no(409, "own_listing")
	var request := String(body.get("request", _hex(16)))
	var price := int(l["price"])
	if balance(String(c["asset"])) < price:
		return _no(409, "short", {"need": price, "balance": balance(String(c["asset"]))})
	var it: Dictionary = l["item"]
	if it.has("asset"):
		entry(String(c["asset"]), -price, "transfer", "sale", "sale:%s:buyer" % id, id)
		l["state"] = "settling"
		l["buyer"] = c["asset"]
		l["settleAt"] = Time.get_ticks_msec() + 1500
		return {"status": 202, "data": {"state": "settling"}}
	var room := _room_for(c, it, int(it["count"]), "pack")
	var to := "pack"
	if not room.is_empty():
		if not _room_for(c, it, int(it["count"]), "vault").is_empty():
			return room
		to = "vault"
	entry(String(c["asset"]), -price, "transfer", "sale", "sale:%s:buyer" % id, id)
	entry(String(l["seller"]), price, "transfer", "sale", "sale:%s:seller" % id, id)
	entry(String(l["seller"]), -int(l["fee"]), "sink", "market_fee", "sale:%s:fee" % id, id)
	_place(c, it, to)
	l["state"] = "sold"
	sales.append({"id": it["id"], "count": it["count"], "price": price, "bell": CityItems.bell_now(), "request": request})
	return _ok({"state": "sold"})


## C17 step 3 for the stand-in: an asset sale settles a moment after the buy.
func _settle_market() -> void:
	for id: String in listings:
		var l: Dictionary = listings[id]
		if String(l["state"]) == "settling" and Time.get_ticks_msec() >= int(l.get("settleAt", 0)):
			var a: Dictionary = items.get(String((l["item"] as Dictionary)["asset"]), {})
			entry(String(l["seller"]), int(l["price"]), "transfer", "sale", "sale:%s:seller" % id, id)
			entry(String(l["seller"]), -int(l["fee"]), "sink", "market_fee", "sale:%s:fee" % id, id)
			a["owner"] = wallet if chars.has(String(l["buyer"])) else _key(44)
			a["state"] = "free"
			l["state"] = "sold"
			sales.append({"id": a.get("id", ""), "count": 1, "price": l["price"], "bell": CityItems.bell_now()})


func _market_delist(id: String, _body: Dictionary) -> Dictionary:
	var l: Dictionary = listings.get(id, {})
	if l.is_empty():
		return _no(404, "unknown")
	var c := record(String(l["seller"]))
	if c.is_empty():
		return _no(403, "not_owner")
	if not String(l["state"]) in ["open", "pending"]:
		return _no(409, "closed")
	_close_listing(l)
	return _ok(city_state(c))


func _close_listing(l: Dictionary) -> void:
	var it: Dictionary = l["item"]
	var c := record(String(l["seller"]))
	if it.has("asset"):
		var a: Dictionary = items.get(String(it["asset"]), {})
		if not a.is_empty():
			a["state"] = "free"
	elif not c.is_empty():
		_place(c, it, "vault")
	l["state"] = "closed"


func _worn_asset(c: Dictionary, asset: String) -> bool:
	for slot: String in c["worn"]:
		if String(((c["worn"] as Dictionary)[slot] as Dictionary).get("asset", "")) == asset:
			return true
	return false


# ---------------------------------------------------------------- the wallet, signatures, epitaphs

func _wallet_view() -> Dictionary:
	_settle_market()
	var mine: Array = []
	for a: String in items:
		var it: Dictionary = items[a]
		if String(it.get("owner", "")) == wallet and String(it.get("state", "")) != "burnt":
			mine.append(it.duplicate(true))
	var mints := 0
	if purse_lamports >= MINT_NEEDS:
		mints = 1 + (purse_lamports - MINT_NEEDS) / MINT_SPENDS
	return {"wallet": wallet, "items": mine, "owed": owed.duplicate(true),
		"purse": {"address": purse_address, "lamports": purse_lamports, "mints": mints}}


## What a signed transaction does, as the chain's indexer would report it (OFFLINE MOCK).
func confirm(tx: String) -> Dictionary:
	if not pending.has(tx):
		return _no(404, "unknown")
	var p: Dictionary = pending[tx]
	pending.erase(tx)
	match String(p["kind"]):
		"burn":
			var a: Dictionary = items[String(p["asset"])]
			a["state"] = "burnt"
			var c := record(String(p["character"]))
			if String(p["why"]) == "assay":
				entry(String(p["character"]), int(p["pay"]), "faucet", "assay", String(p["key"]), String(p["asset"]))
			elif a.has("pattern"):
				_add_stack(c["pack"], "material_%d" % CityItems.gear("material", int(a["tier"])), maxi(1, CityItems.units(String(a["id"])) / 2))
			return _ok(city_state(c))
		"list":
			var l: Dictionary = listings[String(p["listing"])]
			l["state"] = "open"
			(items[String(p["asset"])] as Dictionary)["state"] = "listed"
			return _ok({"listing": p["listing"]})
		"heir":
			var c := record(String(p["character"]))
			c["heir"] = p["heir"]
			return _ok(city_state(c))
		"surrender":
			var c := record(String(p["character"]))
			_city_death(c, "surrender")
			return _ok({"state": "dead"})
		"purse":
			purse_lamports += int(p["lamports"])
			return _ok(_wallet_view())
	return _no(404, "unknown")


func _epitaphs(query: Dictionary) -> Dictionary:
	var list := epitaphs.duplicate(true)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["level"]) != int(b["level"]):
			return int(a["level"]) > int(b["level"])
		return int(a["diedTs"]) > int(b["diedTs"]))
	var limit := int(query.get("limit", 50))
	return {"epitaphs": list.slice(0, limit), "next": null}


# ---------------------------------------------------------------- holdings

func _add_stack(list: Array, id: String, n: int) -> void:
	for g: Dictionary in list:
		if g.has("id") and not g.has("ref") and String(g["id"]) == id:
			g["count"] = int(g["count"]) + n
			return
	list.append({"id": id, "count": n})


static func _count_in(list: Array, id: String) -> int:
	var n := 0
	for g: Dictionary in list:
		if g.has("id") and not g.has("ref") and String(g["id"]) == id:
			n += int(g.get("count", 1))
	return n


func _place(c: Dictionary, g: Dictionary, to: String) -> void:
	var list: Array = c["pack"] if to == "pack" else (c["vault"] as Dictionary)["goods"]
	if g.has("ref"):
		list.append({"ref": g["ref"]})
		var row: Dictionary = pieces.get(String(g["ref"]), {})
		row["state"] = to
		row["character"] = c["asset"]
	elif g.has("asset"):
		pass
	else:
		_add_stack(list, String(g["id"]), int(g.get("count", 1)))


## Takes a stack (pack first, then the vault) or a piece out of the character's holdings.
func _take(c: Dictionary, g: Dictionary) -> void:
	for list: Array in [c["pack"], (c["vault"] as Dictionary)["goods"]]:
		for i in range(list.size() - 1, -1, -1):
			var h: Dictionary = list[i]
			if g.has("ref"):
				if String(h.get("ref", "")) == String(g["ref"]):
					list.remove_at(i)
					return
			elif h.has("id") and not h.has("ref") and String(h["id"]) == String(g["id"]):
				var left := int(g["count"])
				var take := mini(left, int(h["count"]))
				h["count"] = int(h["count"]) - take
				g = {"id": g["id"], "count": left - take}
				if int(h["count"]) <= 0:
					list.remove_at(i)
				if int(g["count"]) <= 0:
					return


## True when the character holds a piece in its pack or vault (or worn, when `worn_too`).
func _holds_ref(c: Dictionary, ref: String, worn_too: bool) -> bool:
	if ref.is_empty() or not pieces.has(ref):
		return false
	for list: Array in [c["pack"], (c["vault"] as Dictionary)["goods"]]:
		for g: Dictionary in list:
			if String(g.get("ref", "")) == ref:
				return true
	if worn_too:
		for slot: String in c["worn"]:
			if String(((c["worn"] as Dictionary)[slot] as Dictionary).get("ref", "")) == ref:
				return true
	return false


## The registry row (a good piece) or item view (an asset) a body names, if this character may act on it.
func _target(c: Dictionary, body: Dictionary) -> Dictionary:
	if body.has("asset"):
		var a: Dictionary = items.get(String(body["asset"]), {})
		return a if String(a.get("owner", "")) == wallet else {}
	var ref := String(body.get("ref", ""))
	return pieces[ref] if _holds_ref(c, ref, true) else {}


## Room for a purchase: the pack's carry limits, or a vault slot (C15 `carry`, `vault_full`).
func _room_for(c: Dictionary, thing: Dictionary, count: int, to: String) -> Dictionary:
	var id := String(thing.get("id", ""))
	if to == "vault":
		var v: Dictionary = c["vault"]
		var goods: Array = v["goods"]
		var needs := count if CityItems.is_piece(thing) else (0 if _count_in(goods, id) > 0 else 1)
		if goods.size() + needs > int(v["slots"]):
			return _no(409, "vault_full", {"slots": v["slots"]})
		return {}
	if CityItems.is_piece(thing):
		return {}
	var lim := CityItems.carry(id)
	if lim > 0 and _count_in(c["pack"], id) + count > lim:
		return _no(409, "carry", {"limit": lim, "id": id})
	var sl := CityItems.shared_limit(id)
	if not sl.is_empty():
		var n := count
		for g: Dictionary in c["pack"]:
			if g.has("id") and CityItems.shared_limit(String(g["id"])) == sl:
				n += int(g.get("count", 1))
		if n > int(CityItems.SHARED_LIMITS.get(sl, 99)):
			return _no(409, "carry", {"limit": CityItems.SHARED_LIMITS.get(sl, 99), "id": sl})
	return {}


func _new_piece(id: String, pattern: String, tier: int, wear: int, character: String, state: String) -> String:
	var ref := "g:%d" % _next_piece
	_next_piece += 1
	pieces[ref] = {"key": ref, "kind": "equipment", "id": id, "pattern": pattern, "tier": tier, "wear": wear,
		"durability": CityItems.gear("durability", tier), "repairs": 0, "state": state, "character": character,
		"heirloom": false, "appraised": false}
	return ref


func _mod(c: Dictionary) -> int:
	return CityItems.modifier(String(c.get("race", "")), "service")


# ---------------------------------------------------------------- responses

static func _ok(data: Variant) -> Dictionary:
	return {"status": 200, "data": data}


static func _no(status: int, code: String, extra: Dictionary = {}) -> Dictionary:
	var data := {"error": code}
	data.merge(extra)
	return {"status": status, "data": data}


func _tx(effect: Dictionary) -> Dictionary:
	var id := "mocktx_" + _hex(24)
	pending[id] = effect
	return _ok({"transaction": id})


func _key(n: int = 44) -> String:
	const ALPHABET := "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
	var out := ""
	for i in n:
		out += ALPHABET[_rng.randi_range(0, ALPHABET.length() - 1)]
	return out


func _hex(n: int) -> String:
	var out := ""
	for i in n:
		out += "0123456789abcdef"[_rng.randi_range(0, 15)]
	return out


# ---------------------------------------------------------------- the stand-in's world

## Three verified descents' worth of shards, a mail body in the vault, a helm in the pack, a
## draught stack, the wallet's item assets (a tier-2 round shield, the Rimeseal Ring) and an owed
## find: enough for every panel to have something true-to-contract to show.
func _seed_character(c: Dictionary) -> void:
	var asset := String(c["asset"])
	for haul: int in [4620, 3980, 5210]:
		var run := _hex(16)
		entry(asset, haul, "faucet", "drop", "drop:%s:%s" % [run, asset], run)
		entry(asset, -CityItems.priced(SERVICES["board"], CityItems.modifier(String(c.get("race", "")), "board")), "sink", "board", "board:%s:%s" % [run, asset], run)
	_add_stack(c["pack"], "small_draught", 2)
	var helm := _new_piece("head", "helm", 1, 212, asset, "pack")
	(c["pack"] as Array).append({"ref": helm})
	var mail := _new_piece("body", "mail", 1, 61, asset, "vault")
	((c["vault"] as Dictionary)["goods"] as Array).append({"ref": mail})
	_add_stack((c["vault"] as Dictionary)["goods"], "flare", 3)
	_add_stack((c["vault"] as Dictionary)["goods"], "ration", 4)
	var origin := {"character": asset, "descent": 2, "place": 1, "runId": _hex(16), "bell": CityItems.bell_now() - 40, "minted": int(Time.get_unix_time_from_system()) - 72000}
	var shield := _key(44)
	items[shield] = {"asset": shield, "owner": wallet, "kind": "equipment", "id": "offhand", "pattern": "round", "tier": 2,
		"number": 0, "name": "Round shield II", "wear": 344, "durability": 400, "repairs": 0, "fade": 100, "state": "free",
		"heirloom": false, "appraised": false, "origin": origin}
	var ring := _key(44)
	var ring_origin := origin.duplicate()
	ring_origin["descent"] = 3
	ring_origin["place"] = 0
	items[ring] = {"asset": ring, "owner": wallet, "kind": "relic", "id": "rimeseal_ring", "number": 9311,
		"name": "№9311 Rimeseal Ring", "wear": 58, "durability": 80, "repairs": 0, "fade": 100, "state": "free",
		"heirloom": false, "appraised": true, "tier": 4, "origin": ring_origin}
	owed.append({"address": _key(44), "id": "body", "tier": 2, "needed": MINT_NEEDS})
	# A find from a party mate's remains (C19), waiting for the finder's choice.
	var axe := _new_piece("hands", "gauntlets", 1, 240, asset, "guild")
	(c["finds"] as Array).append({"id": _next_find, "item": axe, "from": _key(44), "name": "Ysolde", "heirloom": false})
	_next_find += 1
	# A dead character of this wallet whose vault waits for its heir (the open case of C19).
	if estates.is_empty():
		var dead := _key(44)
		estates.append({"from": dead, "name": "Odo", "heirWallet": wallet, "goods": [{"id": "antidote", "count": 2}],
			"returned": [{"id": _next_find, "item": _new_piece("head", "hood", 1, 180, "", "guild")}], "owed": 6800, "state": "sealed", "redeemPct": 10})
		_next_find += 1
	_seed_assay(asset)


func _seed_assay(_asset: String) -> void:
	if not assay_stock.is_empty():
		return
	_add_stack(assay_stock, "antidote", 3)
	_add_stack(assay_stock, "bandage", 5)
	for s in assay_stock:
		s["price"] = CityItems.list_price({"id": String(s["id"])})
	var boots := _new_piece("feet", "boots", 1, 150, "", "assay")
	assay_stock.append({"ref": boots, "id": "feet", "count": 1, "price": CityItems.list_price({"id": "feet", "pattern": "boots", "tier": 1, "kind": "equipment"})})


## What the stand-in shows of a piece on a shelf (beyond C15's {ref, count, price}).
func _piece_view(ref: String) -> Dictionary:
	var p: Dictionary = pieces.get(ref, {})
	return {"id": p.get("id", ""), "pattern": p.get("pattern", ""), "tier": p.get("tier", 1), "wear": p.get("wear", 0),
		"durability": p.get("durability", 0), "repairs": p.get("repairs", 0), "kind": "equipment"}


## Other delvers' listings and the Noon Wall, so the board and the wall are not empty.
func _seed_world() -> void:
	var sellers: Array = []
	for i in 4:
		sellers.append(_key(44))
	var now := CityItems.bell_now()
	var wares: Array = [
		[{"id": "flare", "count": 10}, 2000], [{"id": "small_draught", "count": 4}, 3600], [{"id": "great_draught", "count": 1}, 30000],
		[{"id": "antidote", "count": 5}, 1400], [{"id": "ration", "count": 20}, 1900], [{"id": "torch", "count": 2}, 640],
	]
	for i in wares.size():
		var w: Array = wares[i]
		var id := _hex(16)
		listings[id] = {"listing": id, "seller": sellers[i % 4], "item": w[0], "price": w[1], "fee": fee_for(int(w[1]), ""),
			"listedBell": now - 30 * (i + 1), "expiresBell": now - 30 * (i + 1) + LISTING_BELLS, "state": "open"}
	var assets: Array = [["equipment", "body", "mail", 2, "Mail body II", 1150, 310], ["equipment", "weapon_bow", "edge", 2, "Edge bow II", 1240, 400],
		["relic", "relic_4471", "", 4, "№4471 Relic", 21000, 0], ["phial", "essence_phial", "", 0, "Phial of Goblin (green)", 212000, 0]]
	for i in assets.size():
		var a: Array = assets[i]
		var address := _key(44)
		var view := {"asset": address, "owner": sellers[i], "kind": a[0], "id": "bow" if a[1] == "weapon_bow" else a[1],
			"name": a[4], "wear": a[6], "durability": 400 if a[0] == "equipment" else 0, "repairs": 1 if i == 0 else 0,
			"fade": 100, "state": "listed", "heirloom": false, "appraised": i == 2, "tier": a[3],
			"origin": {"character": sellers[i], "descent": 4 + i, "place": i, "runId": _hex(16), "bell": now - 200, "minted": int(Time.get_unix_time_from_system()) - 86400 * (i + 1)}}
		if a[0] == "equipment":
			view["pattern"] = a[2]
		if a[0] == "relic":
			view["number"] = 4471
		if a[0] == "phial":
			view["essence"] = "goblin"
			view["colour"] = "green"
		items[address] = view
		var id := _hex(16)
		listings[id] = {"listing": id, "seller": sellers[i], "item": {"asset": address}, "price": a[5], "fee": fee_for(int(a[5]), ""),
			"listedBell": now - 12 * (i + 2), "expiresBell": now - 12 * (i + 2) + LISTING_BELLS, "state": "open"}
	sales.append({"id": "flare", "count": 10, "price": 2100, "bell": now - 90})
	sales.append({"id": "flare", "count": 5, "price": 1000, "bell": now - 60})
	var dead: Array = [["Maelis", "elf", "ranger", 3, "hoarfang", 12880], ["Brannoc", "dwarf", "vanguard", 3, "tithe", 0],
		["Ysolde", "human", "mender", 2, "razorhound", 4512], ["Gorm", "barbarian", "striker", 2, "goblin", 2201],
		["Wren", "beastfolk", "caster", 2, "surrender", 0], ["Kael", "dragonkin", "vanguard", 1, "goblin_slinger", 903]]
	for i in dead.size():
		var d: Array = dead[i]
		var a := _key(44)
		epitaphs.append({"asset": a, "name": d[0], "race": d[1], "class": d[2], "level": d[3], "cause": d[4], "tick": d[5],
			"inputHash": _hex(64) if int(d[5]) > 0 else "", "diedTs": int(Time.get_unix_time_from_system()) - 3600 * (i * 5 + 2)})
	# Brannoc's heir: the next epitaph's parent, for the wall's lineage line.
	(epitaphs[0] as Dictionary)["parent"] = (epitaphs[1] as Dictionary)["asset"]
