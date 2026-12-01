extends Control

## Labels that point at things in the picture: a ring on the thing, a thin leader line out to a small plate with a name and a line under it, like a
## briefing photo marked up in grease pencil. A label follows a node in the world (or stays on a world point, or on a screen point) as the camera moves.
## Not part of the game (tools/film).

const TITLE_SIZE : int = 14
const SUB_SIZE : int = 10
const GROW : float = 0.28 #seconds the leader takes to reach out
const FADE : float = 0.25

var _marks : Dictionary = {} #id -> {target, lift, offset, title, sub, colour, age, dying, screen}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## target: a Node2D in the world (followed), a Vector2 world point, or a Vector2 screen point with on_screen. offset: where the plate sits from the
## thing, in screen pixels. lift: world pixels above a node's middle to point at (a player's head).
func add(id : String, target : Variant, title : String, sub : String = "", colour : Color = Palette.BACKUP, offset : Vector2 = Vector2(42, -54), lift : float = 0.0, on_screen : bool = false) -> void:
	_marks[id] = {"target": target, "lift": lift, "offset": offset, "title": title, "sub": sub, "colour": colour, "age": 0.0, "dying": -1.0, "screen": on_screen}


func remove(id : String) -> void:
	if _marks.has(id) and _marks[id]["dying"] < 0.0:
		_marks[id]["dying"] = 0.0


func clear() -> void:
	for id : String in _marks:
		remove(id)


func clear_now() -> void:
	_marks.clear()


func _process(delta : float) -> void:
	for id : String in _marks.keys():
		var mark : Dictionary = _marks[id]
		mark["age"] += delta
		if mark["dying"] >= 0.0:
			mark["dying"] += delta
			if mark["dying"] > FADE:
				_marks.erase(id)
	queue_redraw()


func _point_of(mark : Dictionary) -> Variant:
	var target : Variant = mark["target"]
	if mark["screen"]:
		return target
	var world : Vector2
	if target is Node2D:
		if not is_instance_valid(target):
			return null
		world = (target as Node2D).global_position + Vector2(0.0, -mark["lift"])
	else:
		world = target
	return get_viewport().get_canvas_transform() * world


func _draw() -> void:
	var font : Font = ShiftUI.title_font()
	for id : String in _marks:
		var mark : Dictionary = _marks[id]
		var at : Variant = _point_of(mark)
		if at == null:
			continue
		var alpha : float = 1.0 if mark["dying"] < 0.0 else 1.0 - mark["dying"] / FADE
		var grow : float = ease(clampf(mark["age"] / GROW, 0.0, 1.0), -2.0)
		var plate_in : float = ease(clampf((mark["age"] - GROW * 0.6) / 0.25, 0.0, 1.0), -2.0) * alpha
		var alarm : bool = mark["colour"] == Palette.ALARM #(red only for the intruder and his side: everything else is the dusty cream of the HUD)
		var colour : Color = Palette.ALARM if alarm else Palette.MUTED.darkened(0.15)
		var offset : Vector2 = mark["offset"]
		var elbow : Vector2 = at + offset * grow
		# the ring on the thing
		var ring_r : float = 6.0 + (1.0 - grow) * 6.0
		draw_arc(at, ring_r, 0.0, TAU, 32, Color(ShiftStyle.INK, 0.7 * alpha), 3.5, true)
		draw_arc(at, ring_r, 0.0, TAU, 32, Color(colour, alpha), 1.4, true)
		draw_circle(at, 1.6, Color(colour, alpha))
		var start : Vector2 = at + (elbow - at).normalized() * ring_r if elbow.distance_to(at) > ring_r else at
		draw_line(start, elbow, Color(ShiftStyle.INK, 0.7 * alpha), 3.0, true)
		draw_line(start, elbow, Color(colour, alpha), 1.4, true)
		if plate_in <= 0.0:
			continue
		var title : String = mark["title"]
		var sub : String = mark["sub"]
		var title_w : float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
		var sub_w : float = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, SUB_SIZE).x if sub != "" else 0.0
		var plate_size : Vector2 = Vector2(maxf(title_w, sub_w) + 20.0, 25.0 if sub == "" else 39.0)
		var left : bool = offset.x < 0.0
		var plate_pos : Vector2 = Vector2(elbow.x - plate_size.x if left else elbow.x, elbow.y - plate_size.y / 2.0)
		var plate : Rect2 = Rect2(plate_pos, plate_size)
		draw_rect(plate.grow(1.5), Color(ShiftStyle.INK, 0.6 * plate_in))
		draw_rect(plate, Color(Palette.PANEL, 0.93 * plate_in))
		draw_rect(plate, Color(Palette.PANEL_LINE, plate_in), false, 1.0)
		var edge : Rect2 = Rect2(Vector2(plate.end.x - 3.0, plate.position.y) if left else plate.position, Vector2(3.0, plate.size.y))
		draw_rect(edge, Color(colour, plate_in))
		var text_x : float = plate.position.x + (7.0 if left else 11.0)
		draw_string(font, Vector2(text_x, plate.position.y + 18.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, Color(Palette.ALARM if alarm else Palette.TEXT, plate_in))
		if sub != "":
			draw_string(font, Vector2(text_x, plate.position.y + 32.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, SUB_SIZE, Color(Palette.MUTED, plate_in))
