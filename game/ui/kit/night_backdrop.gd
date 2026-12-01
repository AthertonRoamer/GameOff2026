class_name NightBackdrop
extends Control

##The menu's background: the facility's own floor in the dark with a guard's flashlight sweeping slowly across it, the game's name on a bolted sign with a
##lamp that now and then stutters, and the console plate the menu sits on (fitted round whichever menu is showing).

const FLOOR : Texture2D = preload("res://game/environment/art/floors.png")
const CONE : Texture2D = preload("res://game/player/flashlight/flashlight_cone.png")
const FLOOR_SCALE : float = 0.5

@export var menus : NodePath ## the node whose children are the menus, each with a VBoxContainer

var _time : float = 0.0
var _plate : ShiftStyle = ShiftStyle.make(ShiftStyle.Kind.PLATE, 0.0, true)
var _beam : TextureRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_beam = TextureRect.new() #the cone picture is light on black: added onto the dark, the black adds nothing
	_beam.texture = CONE
	_beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_beam.show_behind_parent = false
	var glow : CanvasItemMaterial = CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_beam.material = glow
	_beam.modulate = Color(1.0, 0.92, 0.68, 0.13)
	_beam.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_beam.size = Vector2(1100.0, 620.0)
	_beam.pivot_offset = Vector2(0.0, 310.0)
	add_child(_beam)


func _process(delta : float) -> void:
	_time += delta
	_beam.position = Vector2(-90.0, size.y * 0.92 - 310.0)
	_beam.rotation = deg_to_rad(-34.0 + sin(_time * 0.23) * 17.0)
	queue_redraw()


func _draw() -> void:
	draw_texture_rect_region(FLOOR, Rect2(Vector2.ZERO, size), Rect2(Vector2.ZERO, size / FLOOR_SCALE), Color(0.68, 0.65, 0.58))
	for i in 5: #the dark closing in from the edges
		var edge : float = 34.0 * (5 - i)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-edge + 17.0), Color(0.0, 0.0, 0.0, 0.09), false, 34.0)
	_sign()
	var content : Rect2 = _menu_rect()
	if content.size.y > 4.0:
		draw_style_box(_plate, content.grow_individual(30.0, 30.0, 30.0, 22.0))


func _sign() -> void:
	var name_size : int = 54
	var title : String = "LOCKDOWN"
	var width : float = ShiftUI.title_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	var board : Rect2 = Rect2((size.x - width) / 2.0 - 46.0, 22.0, width + 92.0, 94.0)
	draw_style_box(_plate, board)
	var stutter : bool = fmod(_time, 7.3) < 0.09 or (fmod(_time, 7.3) > 0.16 and fmod(_time, 7.3) < 0.2)
	var light : Color = Palette.BACKUP.darkened(0.55) if stutter else Palette.BACKUP
	var at : Vector2 = Vector2((size.x - width) / 2.0, 86.0)
	draw_string_outline(ShiftUI.title_font(), at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, 12, ShiftStyle.INK)
	draw_string(ShiftUI.title_font(), at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, light)
	for k in 3: #the stencil's bridges: the plate showing through the letters
		draw_rect(Rect2(at.x - 4.0, at.y - 28.0 + k * 1.0, width + 8.0, 1.0), Color(ShiftStyle.STEEL, 1.0))
	draw_string(ShiftUI.title_font(), Vector2(board.position.x, 105.0), "FACILITY SECURITY  /  POST 04", HORIZONTAL_ALIGNMENT_CENTER, board.size.x, 11, Palette.MUTED)
	ShiftUI.lamp(self, Vector2(board.position.x + 24.0, 70.0), Palette.ALARM, not stutter and fmod(_time, 1.6) < 0.9)
	ShiftUI.lamp(self, Vector2(board.end.x - 24.0, 70.0), Palette.OK, not stutter)


## Where the showing menu's content is, in this control's coordinates.
func _menu_rect() -> Rect2:
	var holder : Node = get_node_or_null(menus)
	if holder == null:
		return Rect2()
	for menu : Node in holder.get_children():
		if menu is Control and (menu as Control).visible and menu.has_node("VBoxContainer"):
			var rows : Control = menu.get_node("VBoxContainer")
			var area : Rect2 = get_global_transform().affine_inverse() * rows.get_global_rect()
			var bottom : float = area.position.y
			for row : Node in rows.get_children():
				if row is Control and (row as Control).visible:
					bottom = maxf(bottom, area.position.y + (row as Control).position.y + (row as Control).size.y)
			return Rect2(area.position, Vector2(area.size.x, bottom - area.position.y))
	return Rect2()
