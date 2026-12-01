extends Control

## The controls, all on one board at the end of the film: the facility's floor in the dark behind a steel plate, the keys as the HUD draws them, each with
## what it does. The rows come up one after another. Not part of the game (tools/film).

const FLOOR : Texture2D = preload("res://game/environment/art/floors.png")
const ROW_SIZE : int = 15
const ROWS_LEFT : Array = [
	[["W", "A", "S", "D"], "Move"],
	[["Shift"], "Run"],
	[["Ctrl"], "Sneak"],
	[["F"], "Flashlight"],
	[["E"], "Use   (hold on a generator)"],
]
const ROWS_RIGHT : Array = [
	[["1", "2", "3", "4"], "Choose an item"],
	[["Click"], "Use it   (shoot)"],
	[["R"], "Reload"],
	[["Caps Lock"], "Map"],
	[["Enter"], "Chat      [Middle Click]  Ping"],
]

var _time : float = 0.0
var _plate : ShiftStyle = ShiftStyle.make(ShiftStyle.Kind.PLATE, 0.0, true)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func restart() -> void:
	_time = 0.0


func _process(delta : float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.VOID)
	draw_texture_rect_region(FLOOR, Rect2(Vector2.ZERO, size), Rect2(Vector2(300.0 + _time * 6.0, 140.0), size / 0.5), Color(0.3, 0.3, 0.28))
	for i in 6:
		var edge : float = 40.0 * (6 - i)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-edge + 20.0), Color(0.0, 0.0, 0.0, 0.12), false, 40.0)
	var font : Font = ShiftUI.title_font()
	var board : Rect2 = Rect2(size.x / 2.0 - 420.0, size.y / 2.0 - 160.0, 840.0, 300.0)
	draw_style_box(_plate, board)
	draw_string(font, Vector2(board.position.x, board.position.y + 42.0), "CONTROLS", HORIZONTAL_ALIGNMENT_CENTER, board.size.x, 19, Palette.TEXT)
	draw_rect(Rect2(board.position.x + 40.0, board.position.y + 56.0, board.size.x - 80.0, 1.0), Color(Palette.PANEL_LINE, 1.0))
	for side in 2:
		var rows : Array = ROWS_LEFT if side == 0 else ROWS_RIGHT
		var x0 : float = board.position.x + 58.0 + side * 400.0
		for r in rows.size():
			var appear : float = clampf((_time - 0.25 - (r * 2 + side) * 0.07) / 0.25, 0.0, 1.0)
			if appear <= 0.0:
				continue
			var y : float = board.position.y + 92.0 + r * 41.0 + (1.0 - ease(appear, -2.0)) * 5.0
			_row(font, Vector2(x0, y), rows[r][0], rows[r][1], ease(appear, -2.0))


func _row(font : Font, at : Vector2, keys : Array, words : String, alpha : float) -> void:
	var x : float = at.x
	if alpha >= 0.6: #(key caps draw opaque: they come in once the row is mostly there)
		for key : String in keys:
			var w : float = maxf(font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0, 22.0)
			ShiftUI.key_cap(self, Vector2(x + w / 2.0, at.y), key, 12)
			x += w + 5.0
	else:
		for key : String in keys:
			x += maxf(font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0, 22.0) + 5.0
	x = maxf(x + 12.0, at.x + 140.0)
	var runs : Array = preload("res://tools/film/film_caption.gd").parse(words)
	for run : Dictionary in runs:
		if run["kind"] == "key":
			var w : float = maxf(font.get_string_size(run["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0, 22.0)
			if alpha >= 0.6:
				ShiftUI.key_cap(self, Vector2(x + w / 2.0, at.y), run["text"], 12)
			x += w + 7.0
		else:
			draw_string(font, Vector2(x, at.y + ROW_SIZE * 0.36), run["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, ROW_SIZE, Color(Palette.TEXT, alpha))
			x += font.get_string_size(run["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, ROW_SIZE).x
