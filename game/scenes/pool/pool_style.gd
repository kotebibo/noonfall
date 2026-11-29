class_name PoolStyle
## The pool screens (stake, standings, payout) in the HUD and city's look: the lobby panel behind
## them, the pixel font at its own sizes (never a fractional scale of a 7 px bitmap font, which
## blurs it), titles in lantern, the rest in rime and ice, and each card as a city row.

## Behind a pool screen: the ink backdrop and the lobby panel, filling it.
static func backdrop(view: Control) -> void:
	var dim := ColorRect.new()
	dim.color = UiKit.INK
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(dim)
	view.move_child(dim, 0)
	var panel := UiKit.panel("ui/lobby_panel", 10)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 6
	panel.offset_top = 4
	panel.offset_right = -6
	panel.offset_bottom = -4
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(panel)
	view.move_child(panel, 1)


## Every label and link under `node` at the pixel font's own sizes, by the size the screen asked
## for: a title (16 px and over) at twice the big font, a line (13 to 15 px) at the big font, a
## note (12 px and under) at the small font. Cards become city rows. Run after each render.
static func restyle(node: Node) -> void:
	if node is PanelContainer and String((node as PanelContainer).theme_type_variation).is_empty():
		(node as PanelContainer).theme_type_variation = "Row"
	if (node is Label or node is LinkButton) and not node.has_meta("pool_styled"):
		var c := node as Control
		c.set_meta("pool_styled", true)      # once: a second pass must not read its own size back
		var asked := c.get_theme_font_size("font_size") if c.has_theme_font_size_override("font_size") else 12
		if asked >= 16:
			c.add_theme_font_override("font", UiKit.font())
			c.add_theme_font_size_override("font_size", UiKit.FONT_SIZE * 2)
			if not c.has_theme_color_override("font_color"):
				c.add_theme_color_override("font_color", UiKit.LANTERN)
		elif asked >= 13:
			c.add_theme_font_override("font", UiKit.font())
			c.add_theme_font_size_override("font_size", UiKit.FONT_SIZE)
			if not c.has_theme_color_override("font_color"):
				c.add_theme_color_override("font_color", UiKit.RIME)
		else:
			c.add_theme_font_override("font", UiKit.font_small())
			c.add_theme_font_size_override("font_size", UiKit.FONT_SMALL_SIZE)
			if not c.has_theme_color_override("font_color"):
				c.add_theme_color_override("font_color", UiKit.ICE)
		if node is Label:
			(node as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for child in node.get_children():
		restyle(child)
