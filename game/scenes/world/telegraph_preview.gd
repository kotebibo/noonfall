extends Node2D
## Every telegraph shape in every class, on the cave floor, filling over a loop: the check that
## cone, line, circle, ring, projectile lane and snare read on a projector.
##   godot --path game res://scenes/world/telegraph_preview.tscn -- --shots ../shots/tele.png@1.2

const SHAPES: Array[String] = ["cone", "line", "circle", "ring", "projectile", "snare"]
const DIMS: Dictionary = {
	"cone": {"range": 40, "arc": 32},
	"line": {"length": 80, "width": 12},
	"circle": {"radius": 22, "ahead": 0},
	"ring": {"inner": 10, "radius": 24, "ahead": 0},
	"projectile": {"range": 90},
	"snare": {"radius": 16},
}
## Columns: class, element, lingering field, fill offset.
const COLUMNS: Array[Dictionary] = [
	{"hit": "light", "type": "slashing", "field": false, "label": "light, physical"},
	{"hit": "heavy", "type": "piercing", "field": false, "label": "heavy, physical"},
	{"hit": "crushing", "type": "cold", "field": false, "label": "crushing, cold"},
	{"hit": "lethal", "type": "slashing", "field": false, "label": "lethal, physical"},
	{"hit": "heavy", "type": "cold", "field": true, "label": "field, cold"},
]
const LOOP_SECONDS := 2.0

var _clock: float = 0.0
var _board: Node2D = null


func _ready() -> void:
	var bg := TileLayer.new()
	bg.margin = Vector3i(0, 0, 0)
	add_child(bg)
	bg.configure(640, 360, [], "lantern_caves")
	_board = Node2D.new()
	add_child(_board)
	_board.draw.connect(_paint)
	PreviewCapture.run(self)


func _exit_tree() -> void:
	WorldView.release_caches()


func _process(delta: float) -> void:
	_clock += delta
	_board.queue_redraw()


func _paint() -> void:
	var col_w := 124.0
	var row_h := 56.0
	for c in COLUMNS.size():
		var col: Dictionary = COLUMNS[c]
		WorldView.outlined_text(_board, WorldView.small_font(), String(col["label"]),
				Vector2(14 + c * col_w + col_w / 2.0, 12), Pal.RIME, true)
		for r in SHAPES.size():
			var shape := SHAPES[r]
			var origin := Vector2(14 + c * col_w + 20, 24 + r * row_h + row_h / 2.0)
			if shape in ["circle", "ring", "snare"]:
				origin.x += 40
			var fill := fposmod(_clock / LOOP_SECONDS + float(c) * 0.18 + float(r) * 0.07, 1.0)
			TelegraphPainter.paint(_board, shape, origin, 0, DIMS[shape], fill, Pal.element(String(col["type"])),
					String(col["hit"]), bool(col["field"]) or shape == "snare", _clock)
			if c == 0:
				WorldView.outlined_text(_board, WorldView.small_font(), shape, Vector2(4, origin.y - 18), Pal.ICE, false)
