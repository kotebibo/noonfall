extends CityPanel
## The Guild desk of a Gateward (Parties and Tether, C15, C4 M3): the party board moved from the
## lobby into the Guild, and the Tether, bought by the leader for 1,500 a party a Bell, split
## equally between the members (the leader paying any odd shard). With the Tether the party starts
## together in the leader's zone; without it each member starts in its own, and the packs are
## sized for the whole party all the same. A solo delver needs none.

var _room: Dictionary = {}
var _code: String = ""


func build() -> void:
	var head := hbox()
	head.add_child(UiKit.icon("ui/city_facility_guild", 16))
	heading("The Guild desk: the party and the Tether", head)
	if _code.is_empty():
		var saved: Dictionary = OnlineLobby.saved_room()
		_code = String(saved.get("code", ""))
	if _room.is_empty():
		_load_room()
		text("Reading the party board...", null, UiKit.STEEL)
		return
	_board()
	gap(4)
	_tether()
	gap(4)
	var go := hbox()
	button("Open the party board", func() -> void: screen.closed.emit("gate"), go)
	go.add_child(UiKit.label("HOST OR JOIN A ROOM FOR THE NEXT BELL;\nTHE LEADER BUYS THE TETHER HERE.", UiKit.STEEL, true))


func _load_room() -> void:
	if CityService.is_mock():
		var res: Dictionary = await CityService.request("POST", "/mock/room", {"code": _code if not _code.is_empty() else "DUN7", "asset": asset()})
		if not is_inside_tree():
			return
		_room = res["data"] if bool(res["ok"]) and res["data"] is Dictionary else {}
		_code = String(_room.get("code", _code))
	else:
		# Live: the room is the lobby's (C4); its members and `tether` come from the relay's lobby
		# frame, so the desk shows the code and the lobby shows the party.
		_room = {"code": _code, "members": [], "tether": false, "live": true}
	refresh()


func _board() -> void:
	var members: Array = _room.get("members", [])
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.nine("ui/guild_board", 6))
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panel.add_child(col)
	col.add_child(UiKit.label("THE PARTY FOR BELL %d%s" % [CityItems.bell_now() + 1, "  /  ROOM " + _code if not _code.is_empty() else ""], UiKit.WHITE, true))
	if members.is_empty():
		col.add_child(UiKit.label("NO PARTY YET: OPEN THE PARTY BOARD TO HOST OR JOIN A ROOM." if _code.is_empty() else "THE ROOM'S MEMBERS SHOW IN THE LOBBY.", UiKit.ICE, true))
		return
	for i in members.size():
		var m: Dictionary = members[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		col.add_child(row)
		var swatch := ColorRect.new()
		swatch.color = UiKit.SLOT_COLOURS[i % UiKit.SLOT_COLOURS.size()]
		swatch.custom_minimum_size = Vector2(4, 10)
		row.add_child(swatch)
		var race := String(m.get("race", screen.view.get("race", ""))) if i > 0 else String(screen.view.get("race", ""))
		var cls := String(m.get("class", screen.view.get("class", ""))) if i > 0 else String(screen.view.get("class", ""))
		var face := TextureRect.new()
		face.texture = UiKit.face(race, cls, 0)
		face.custom_minimum_size = Vector2(16, 16)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		row.add_child(face)
		var name := UiKit.label("%s%s" % [String(m.get("name", "")), "  (LEADER)" if bool(m.get("leader", false)) else ""], UiKit.WHITE, true)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name)
		if m.has("balance"):
			row.add_child(UiKit.label(CityItems.shards(int(m["balance"])), UiKit.LANTERN, true))


func _tether() -> void:
	var members: Array = _room.get("members", [])
	var n := maxi(1, members.size())
	var tethered := bool(_room.get("tether", false))
	var row := hbox(null, 6)
	row.add_child(UiKit.icon("icons/scroll_tether", 16))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	row.add_child(col)
	col.add_child(UiKit.label("THE TETHER: " + ("BOUGHT FOR THIS BELL" if tethered else "NOT BOUGHT"), UiKit.VENOM if tethered else UiKit.WHITE, true))
	if n <= 1:
		col.add_child(UiKit.label("A SOLO DELVER NEEDS NO TETHER: IT IS ALWAYS TETHERED.", UiKit.ICE, true))
		return
	var share := CityMock.TETHER / n
	var leader := share + CityMock.TETHER - share * n
	col.add_child(UiKit.label("1,500 FOR THE PARTY: %s EACH%s" % [CityItems.shards(share), ", THE LEADER %s" % CityItems.shards(leader) if leader != share else ""], UiKit.ICE, true))
	text("With it the party starts together in the leader's zone, within 48 px. Without it each member starts in its own zone, and the packs are still sized for all.", null, UiKit.STEEL)
	if tethered:
		return
	var buy := button("Buy the Tether (leader)", _buy)
	buy.disabled = _code.is_empty()


func _buy() -> void:
	say("...", UiKit.STEEL)
	var res: Dictionary = await CityService.act("POST", "/api/rooms/%s/tether" % _code)
	if not is_inside_tree():
		return
	if bool(res["ok"]):
		if res["data"] is Dictionary and (res["data"] as Dictionary).has("members"):
			_room = res["data"]
		else:
			_room["tether"] = true
		await screen.reload()
		say("The party is Tethered for the next Bell.", UiKit.VENOM)
	else:
		var r: Dictionary = res["refusal"]
		var words := CityService.words(res)
		if String(res["error"]) == "short" and r.has("slot"):
			words = "Member %d is short by %s shards." % [int(r["slot"]) + 1, CityItems.shards(int(r.get("need", 0)))]
		elif String(res["error"]) == "not_sold":
			words = "Refused: a solo room, a started room, or one already Tethered."
		say(words, UiKit.SIGNAL)
