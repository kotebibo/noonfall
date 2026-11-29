extends Node
## Every Dunmarrow screen calls the city through here: the routes of contracts C14 to C19 and the
## M3 amendments of C5 (the ledger, the city state and its services, items, the market, the Tithe,
## heirs and the vault), with the signing the owner must do going through Characters and the
## Wallet autoload (C10).
##
## Live by default: net's city (server/src/city/) answers every route. At boot decide() asks the
## server once (GET /api/city/prices): when it answers, every call is live. Only when no server
## answers (or `-- --mock`, or a `--fixture` for screenshots) does this node answer from CityMock,
## an in-memory server that follows the live shapes, and every city screen says "OFFLINE MOCK"
## with mock_reason; `-- --live` skips the probe. Nothing here touches the simulation.
##
## NOT YET AVAILABLE. Some routes wait on another lane: the chain's item, purse, heir, surrender
## and epitaph routes (C5 M3, T-095 to T-100, T-069) answer the server's generic 404 "not found",
## and a city action whose chain hook is not built answers 503 "unavailable" (or 502 "chain" with
## "not built yet" from the temple, which refunds first). request() reports all three as the code
## "unavailable", which the screens show as a plain "not yet available" state, never as the mock
## and never as an error.

## decide() has settled offline_mock (once, at boot).
signal mode_decided(offline_mock: bool)
## A city action changed a character's city state (its balance, pack, vault or Tithe).
signal changed(asset: String)

const PROBE_TIMEOUT_S := 3.0

var offline_mock: bool = true
var mock_reason: String = "checking the server"
var decided: bool = false
var mock: CityMock = null

var _deciding: bool = false


func _ready() -> void:
	var cmd := OS.get_cmdline_args()
	if cmd.has("-s") or cmd.has("--script"):
		return
	decide()


func decide() -> void:
	if decided:
		return
	if _deciding:
		await mode_decided
		return
	_deciding = true
	var args := OS.get_cmdline_user_args()
	var live := false
	if Characters.showcase:
		mock_reason = "kept on this device"
	elif args.has("--mock") or args.has("--fixture"):
		mock_reason = "asked for on the command line"
	elif args.has("--live") or args.has("--session"):
		live = true
	else:
		var res: Dictionary = await Api.get_json("/api/city/prices", PROBE_TIMEOUT_S)
		var status := int(res.get("status", 0))
		if status == 0:
			# The first seconds of a boot load textures on the main thread: a probe can time out
			# with the server there. Ask once more, with longer to answer, before the mock.
			res = await Api.get_json("/api/city/prices", PROBE_TIMEOUT_S * 2.0)
			status = int(res.get("status", 0))
		if status == 200 and res.get("data") is Dictionary and (res["data"] as Dictionary).has("goods"):
			live = true
		elif status == 0:
			mock_reason = "no server at " + (Api.base_url if not Api.base_url.is_empty() else "this address")
		else:
			mock_reason = "the server has no city routes yet"
	offline_mock = not live
	if offline_mock:
		mock = CityMock.new(Characters.public_key if Characters.public_key.length() >= 32 else "")
	else:
		mock_reason = ""
	decided = true
	_deciding = false
	print("CityService: ", "OFFLINE MOCK (%s)" % mock_reason if offline_mock else "live city routes")
	mode_decided.emit(offline_mock)


func is_mock() -> bool:
	return offline_mock


## The words every city screen shows while the mock is in use.
func mock_label() -> String:
	return "OFFLINE MOCK: " + mock_reason.to_upper() + ". THE CITY IS KEPT IN MEMORY, NOT ON THE SERVER"


## Gives the mock the character a screen is about to show (live: nothing to do).
func attach(view: Dictionary) -> void:
	if offline_mock and mock != null and not view.is_empty():
		mock.attach(view)
		var c := mock.record(String(view.get("asset", "")))
		if not c.is_empty():
			mock.claim_estates(c)


# ---------------------------------------------------------------- requests

## One call to a route: {"ok", "status", "data", "error" ("" or the refusal's code), "refusal"
## (the refusal's body, with `need`, `limit`, `code`, `slots` or `condition`)}.
func request(method: String, path: String, body: Dictionary = {}) -> Dictionary:
	var res: Dictionary = {}
	if offline_mock:
		await get_tree().create_timer(0.12).timeout
		res = mock.handle(method, path, body)
		res["ok"] = int(res["status"]) >= 200 and int(res["status"]) < 300
	else:
		var m := HTTPClient.METHOD_GET
		match method:
			"POST": m = HTTPClient.METHOD_POST
			"PUT": m = HTTPClient.METHOD_PUT
			"DELETE": m = HTTPClient.METHOD_DELETE
		res = await Api.request_json(m, path, body)
	var data: Variant = res.get("data")
	var refusal: Dictionary = data if data is Dictionary and (data as Dictionary).has("error") else {}
	var error := ""
	var status := int(res.get("status", 0))
	if not bool(res.get("ok", false)):
		error = String(refusal.get("error", "no_server" if status == 0 else "status_%d" % status))
		if not_built(status, error, String(refusal.get("message", ""))):
			error = "unavailable"
	return {"ok": error.is_empty(), "status": status, "data": data, "error": error, "refusal": refusal}


## True for an answer that means "the server does not do this yet", not a refusal: a 503 (a chain
## hook or the sim data a route needs is not built), the server's generic 404 "not found" (a route
## with no handler: the city's own 404s say "unknown"), or a refunded 502 "chain" whose hook is not
## built yet.
static func not_built(status: int, error: String, message: String) -> bool:
	if status == 503 or error == "unavailable":
		return true
	if status == 404 and error == "not found":
		return true
	return error == "chain" and message.contains("not built yet")


static func is_unavailable(res: Dictionary) -> bool:
	return String(res.get("error", "")) == "unavailable"


## A flag of a live view that may be null (C18 `deferring` is a year or null): bool(null) is an
## error in GDScript.
static func truthy(v: Variant) -> bool:
	if v == null:
		return false
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	if v is String:
		return not (v as String).is_empty()
	if v is Dictionary:
		return not (v as Dictionary).is_empty()
	if v is Array:
		return not (v as Array).is_empty()
	return true


func get_route(path: String) -> Dictionary:
	return await request("GET", path)


## A client action (C15 common rules): the body carries a fresh request id, its ledger key.
func act(method: String, path: String, body: Dictionary = {}) -> Dictionary:
	var b := body.duplicate(true)
	if not b.has("request"):
		b["request"] = uuid4()
	return await request(method, path, b)


static func uuid4() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80
	var h := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [h.substr(0, 8), h.substr(8, 4), h.substr(12, 4), h.substr(16, 4), h.substr(20, 12)]


func character_path(asset: String, sub: String) -> String:
	return "/api/characters/%s/%s" % [asset, sub]


func city(asset: String) -> Dictionary:
	return await get_route(character_path(asset, "city"))


func prices() -> Dictionary:
	return await get_route("/api/city/prices")


## A character's city action: POST (or PUT) under /api/characters/:asset/.
func character_act(asset: String, sub: String, body: Dictionary = {}, method: String = "POST") -> Dictionary:
	var res: Dictionary = await act(method, character_path(asset, sub), body)
	if bool(res["ok"]):
		changed.emit(asset)
	return res


## The wallet's item assets, owed finds and purse (C5 M3 wallet view).
func wallet_view() -> Dictionary:
	var key := Characters.public_key if not offline_mock else mock.wallet
	if key.is_empty():
		return {}
	var res: Dictionary = await get_route("/api/wallets/" + key)
	return res["data"] if bool(res["ok"]) and res["data"] is Dictionary else {}


## Signs a transaction a route handed back (list_item, burn_item, name_heir, surrender, a purse
## transfer) and waits for it. Live: through Characters (the Wallet autoload, C10). The mock
## applies it as the indexer would. Returns true once confirmed.
func sign(transaction: String, asset: String = "") -> bool:
	if transaction.is_empty():
		return false
	if offline_mock:
		await get_tree().create_timer(0.4).timeout
		var res := mock.handle("POST", "/mock/confirm", {"transaction": transaction})
		_sync_mock_deaths()
		if not asset.is_empty():
			changed.emit(asset)
		return int(res["status"]) == 200
	var signature: String = await Characters.sign_and_send(transaction)
	if not asset.is_empty():
		changed.emit(asset)
	return not signature.is_empty()


# ---------------------------------------------------------------- mock-only

## OFFLINE MOCK of one Bell's settlement for this character (C15 at the verdict, C18 at the due
## Noonfall): to follow the calendar and the Tithe on the stand-in.
func mock_bell(asset: String, shards: int) -> Dictionary:
	if not offline_mock:
		return {"ok": false, "error": "not_sold", "status": 409, "data": null, "refusal": {}}
	var res: Dictionary = await request("POST", "/mock/bell", {"asset": asset, "shards": shards})
	_sync_mock_deaths()
	changed.emit(asset)
	return res


func mock_condemn_switch(on: bool) -> void:
	if offline_mock:
		mock.condemn_switch = on


## A death in the city written by the mock (condemned, surrendered) is written to the mock chain
## too, so the character screen shows the epitaph.
func _sync_mock_deaths() -> void:
	if mock == null or Characters.mock == null:
		return
	for asset: String in mock.chars:
		var c: Dictionary = mock.chars[asset]
		if String(c.get("state", "")) != "dead":
			continue
		var m := Characters.mock.find(asset)
		if m.is_empty() or String(m.get("state", "")) == "dead":
			continue
		var cause := "tithe"
		for e: Dictionary in mock.epitaphs:
			if String(e.get("asset", "")) == asset:
				cause = String(e.get("cause", "tithe"))
		m["state"] = "dead"
		m["death"] = {"slot": 0, "inputHash": "", "tick": 0, "cause": cause}
		Characters.mock.deaths += 1
		Characters.mock.save_state()
		Characters.character_changed.emit(asset)


# ---------------------------------------------------------------- words

## A refusal in plain words for the screen (C15's codes and C17's).
static func words(res: Dictionary) -> String:
	var r: Dictionary = res.get("refusal", {})
	var code := String(res.get("error", ""))
	var message := String(r.get("message", "")) if r.get("message") is String else ""
	match code:
		"": return ""
		"no_server": return "The server did not answer."
		"unavailable": return "This comes with the on-chain version." if Characters.showcase else "Not yet available: the server does not do this yet."
		"session": return "Sign in with the wallet first."
		"not_owner": return "This wallet does not own the character."
		"unknown": return "That is not there any more." if message.is_empty() else "Not there: %s." % message
		"dead": return "The character is dead."
		"in_descent": return "The character is in the Hollow: the city waits for Noonfall."
		"short": return "Short by %s shards." % CityItems.shards(shortfall(r))
		"carry":
			var what := String(r.get("id", ""))
			return "Over the carry limit of %d%s." % [int(r.get("limit", 0)), "" if what.is_empty() else " " + (what + "s" if what == "draught" else CityItems.name_of({"id": what}).to_lower())]
		"vault_full": return "The vault is full (%d slots)." % int(r.get("slots", 30))
		"audit": return "The audit refuses it: %s." % String(GearAudit.WORDS.get(String(r.get("code", "")), String(r.get("code", ""))))
		"held": return "It is held: listed, owed, carried, at the Guild or sealed as the heirloom."
		"bound": return "The bound kit is never sold, listed or banked."
		"not_sold": return "The city will not do that." if message.is_empty() else "The city will not do that: %s." % message
		"confirm": return "Type the name exactly, and confirm a second time where asked."
		"chain": return "The chain write failed; the shards were given back."
		"gate":
			match String(r.get("condition", "")):
				"age", "ageDays": return "The trade gate: the wallet must have held a character for 14 days (%d so far)." % int(r.get("ageDays", 0))
				"bells": return "The trade gate: its characters must have entered 24 Bells (%d so far)." % int(r.get("bells", 0))
				"listings", "listingsThisWeek": return "The trade gate: at most 10 listings a week."
			return "The trade gate is shut."
		"own_listing": return "That is your own listing."
		"closed": return "The listing is closed."
		"stack": return "A listing holds at most 20 of one good."
		"heir_wallet": return "Another player's wallet cannot be named heir yet (the owner's decision)."
		"tithe": return "Barred from the Bells until the Tithe is paid."
		"not_ready": return "The character has not chosen its class yet."
		"bad_request": return "The request was malformed: %s." % (message if not message.is_empty() else "a field is missing")
	# The server's own words for a code this screen does not know (net sends a human `message`).
	if not message.is_empty():
		return message.capitalize() + "."
	# The chain's routes answer a missing asset 404 with its words as the error (C5: "no such item").
	if int(res.get("status", 0)) == 404:
		return "Not there: %s." % code
	return "Refused (%s)." % code


## How many shards a `short` refusal lacks: C15's `need` is what the action costs, beside the
## `balance` there is, so the shortfall is their difference (a refusal without `balance` names it).
static func shortfall(r: Dictionary) -> int:
	if r.has("balance"):
		return maxi(0, int(r.get("need", 0)) - int(r.get("balance", 0)))
	return int(r.get("need", maxi(0, int(r.get("price", 0)))))
