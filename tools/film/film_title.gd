extends Control

## The film's title card: the facility's floor in the dark, a guard's flashlight sweeping across it, and the game's name on the bolted sign from the
## menu, larger, with its lamps. Not part of the game (tools/film).

const FLOOR : Texture2D = preload("res://game/environment/art/floors.png")
const CONE : Texture2D = preload("res://game/player/flashlight/flashlight_cone.png")
const NAME_SIZE : int = 72

var stutter_at : float = 1.1 ## seconds in when the sign's lamp stutters
var _time : float = 0.0
var _plate : ShiftStyle = ShiftStyle.make(ShiftStyle.Kind.PLATE, 0.0, true)
var _beam : TextureRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_beam = TextureRect.new()
	_beam.texture = CONE
	_beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow : CanvasItemMaterial = CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_beam.material = glow
	_beam.modulate = Color(1.0, 0.92, 0.68, 0.12)
	_beam.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_beam.size = Vector2(1200.0, 680.0)
	_beam.pivot_offset = Vector2(0.0, 340.0)
	add_child(_beam)


func restart() -> void:
	_time = 0.0


func _process(delta : float) -> void:
	_time += delta
	_beam.position = Vector2(-120.0, size.y * 0.95 - 340.0)
	_beam.rotation = deg_to_rad(-40.0 + _time * 9.0)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.VOID)
	draw_texture_rect_region(FLOOR, Rect2(Vector2.ZERO, size), Rect2(Vector2(90.0, 40.0), size / 0.5), Color(0.42, 0.42, 0.4))
	for i in 6: #the dark closing in from the edges
		var edge : float = 40.0 * (6 - i)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-edge + 20.0), Color(0.0, 0.0, 0.0, 0.11), false, 40.0)
	var title : String = "LOCKDOWN"
	var font : Font = ShiftUI.title_font()
	var width : float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
	var board : Rect2 = Rect2((size.x - width) / 2.0 - 62.0, size.y * 0.5 - 92.0, width + 124.0, 124.0)
	draw_style_box(_plate, board)
	var t : float = _time - stutter_at
	var stutter : bool = (t > 0.0 and t < 0.09) or (t > 0.16 and t < 0.21) or (t > 0.27 and t < 0.31)
	var light : Color = Palette.BACKUP.darkened(0.6) if stutter else Palette.BACKUP
	var at : Vector2 = Vector2((size.x - width) / 2.0, board.position.y + 88.0)
	draw_string_outline(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, 14, ShiftStyle.INK)
	draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, light)
	for k in 3: #the stencil's bridges
		draw_rect(Rect2(at.x - 4.0, at.y - 37.0 + k * 1.0, width + 8.0, 1.0), Color(ShiftStyle.STEEL, 1.0))
	draw_string(font, Vector2(board.position.x, board.end.y - 12.0), "FACILITY SECURITY  /  POST 04", HORIZONTAL_ALIGNMENT_CENTER, board.size.x, 12, Palette.MUTED)
	ShiftUI.lamp(self, Vector2(board.position.x + 30.0, board.position.y + 62.0), Palette.ALARM, not stutter and fmod(_time, 1.6) < 0.9, 6.0)
	ShiftUI.lamp(self, Vector2(board.end.x - 30.0, board.position.y + 62.0), Palette.OK, not stutter, 6.0)
