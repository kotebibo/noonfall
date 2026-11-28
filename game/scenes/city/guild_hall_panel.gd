extends CityPanel
## The Guild hall's grade office (Guild and Delver Grades, C15 GET guild/grade): the soul grade,
## (2 x sum + n) / (2n) over the printed grades with a floor lord's essence counting 1 and 9 with
## none; the Guild grade, the worse of it and the best grade passed (9 to 7 need nothing passed);
## each essence with its grade. Reviews, exams and requests come later (M6).

var _card: Dictionary = {}
var _loaded: bool = false


func build() -> void:
	var head := hbox()
	head.add_child(UiKit.icon("ui/city_facility_guild", 16))
	heading("The Guild hall: the grade card", head)
	if not _loaded:
		_loaded = true
		_load()
		text("Reading the card...", null, UiKit.STEEL)
		return
	if _card.is_empty():
		return
	var row := hbox(null, 10)
	for pair: Array in [["SOUL GRADE", int(_card.get("soul", 9))], ["GUILD GRADE", int(_card.get("guild", 9))], ["PASSED", int(_card.get("passed", 9))]]:
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(col)
		var badge := UiKit.icon("ui/guild_grade_%d" % clampi(int(pair[1]), 1, 9), 20)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(badge)
		col.add_child(UiKit.label(String(pair[0]), UiKit.ICE, true))
	var stamp := TextureRect.new()
	stamp.texture = UiKit.frame("ui/guild_graded", UiKit.frame_count("ui/guild_graded") - 1)
	row.add_child(stamp)
	var essences: Array = _card.get("essences", [])
	var sum := 0
	for e: Dictionary in essences:
		sum += int(e.get("grade", 9))
	heading("Essences on the soul")
	var list := scroll_list(null, 70)
	for e: Dictionary in essences:
		var id := String(e.get("id", ""))
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 4)
		list.add_child(r)
		r.add_child(UiKit.icon("icons/" + id, 16))
		var name := UiKit.label(String(Content.essence(id).get("name", id)).to_upper(), UiKit.WHITE, true)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(name)
		r.add_child(UiKit.label("GRADE %d" % int(e.get("grade", 9)), UiKit.ICE, true))
	if essences.is_empty():
		list.add_child(UiKit.label("NONE: A SOUL WITH NO ESSENCE IS GRADE 9.", UiKit.STEEL, true))
	else:
		var n := essences.size()
		text("(2 X %d + %d) / (2 X %d) = %d, ROUNDED DOWN: TIES GO TO THE WEAKER GRADE." % [sum, n, n, (2 * sum + n) / (2 * n)], null, UiKit.ICE)
	text("The Guild grade is the worse of the soul grade and the best grade passed. Grades 9 to 7 need nothing passed; grade 6 needs a review and 5 to 1 an exam (later). A grade decides requests, priests and party adverts, never what a delver may enter or stake.", null, UiKit.STEEL)


func _load() -> void:
	var res: Dictionary = await CityService.get_route(CityService.character_path(asset(), "guild/grade"))
	if not is_inside_tree():
		return
	_card = res["data"] if bool(res["ok"]) and res["data"] is Dictionary else {}
	if not bool(res["ok"]):
		say(CityService.words(res), UiKit.SIGNAL)
	refresh()
