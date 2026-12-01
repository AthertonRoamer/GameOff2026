class_name ShiftUI
extends RefCounted

##The pieces of the interface that are more than a box (see ShiftStyle), for screens that draw themselves: call these from _draw().

static var _title_font : Font

static var _plate : ShiftStyle
static var _glass : ShiftStyle
static var _sign : ShiftStyle


##The headings' font. Loaded when first asked for, not with the script: preloading it adds to the load order cycle the tests hit.
static func title_font() -> Font:
	if _title_font == null:
		_title_font = load("res://game/ui/fonts/ChakraPetch-Bold.ttf")
	return _title_font


##A console screen's frame: the room behind it dimmed, a bolted plate with a vented header, its name on a lit sign, and a bezel round where the content goes.
static func console_frame(on : CanvasItem, whole : Vector2, panel : Rect2, content : Rect2, title : String, hint : String, font : Font) -> void:
	if _plate == null:
		_plate = ShiftStyle.make(ShiftStyle.Kind.PLATE, 0.0, true)
		_glass = ShiftStyle.make(ShiftStyle.Kind.SCREEN)
	on.draw_rect(Rect2(Vector2.ZERO, whole), Color(0.015, 0.02, 0.028, 0.82))
	on.draw_style_box(_plate, panel)
	sign_plate(on, panel.position + Vector2(18.0, 17.0), title, 19)
	on.draw_style_box(_glass, content.grow(5.0))
	if hint != "":
		on.draw_string(font, Vector2(panel.position.x + 22.0, panel.end.y - 15.0), hint, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 44.0, 12, Palette.MUTED)


##Words on a lit sign, its top left corner at `at`. Returns the sign's rectangle.
static func sign_plate(on : CanvasItem, at : Vector2, text : String, size : int = 16) -> Rect2:
	if _sign == null:
		_sign = ShiftStyle.make(ShiftStyle.Kind.SIGN)
	var width : float = title_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var plate : Rect2 = Rect2(at, Vector2(width + 28.0, size + 11.0))
	on.draw_style_box(_sign, plate)
	var baseline : Vector2 = at + Vector2(14.0, size + 2.5)
	on.draw_string_outline(title_font(), baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(Palette.BACKUP, 0.16)) #the glow round the letters
	on.draw_string(title_font(), baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ShiftStyle.SIGN_TEXT)
	return plate

##A keyboard key with its letter, its middle at `at`. Returns its width. While a pad is in use (Gamepad), the pad's button for that key instead.
static func key_cap(on : CanvasItem, at : Vector2, letter : String, size : int = 15) -> float:
	var pad : Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"Gamepad") if Engine.get_main_loop() is SceneTree else null
	if pad != null:
		var glyph : String = pad.glyph_for(letter)
		if glyph != "":
			return pad_glyph(on, at, glyph, size)
	var width : float = maxf(title_font().get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 14.0, size + 12.0)
	var cap : Rect2 = Rect2(at - Vector2(width / 2.0, (size + 14.0) / 2.0), Vector2(width, size + 14.0))
	on.draw_rect(cap, ShiftStyle.INK)
	on.draw_rect(cap.grow(-1.5), Color("#99937f"))
	on.draw_rect(Rect2(cap.position + Vector2(2.5, 2.0), cap.size - Vector2(5.0, 7.0)), Color("#e4e2d8"))
	on.draw_string(title_font(), Vector2(cap.position.x, cap.position.y + size + 3.0), letter, HORIZONTAL_ALIGNMENT_CENTER, cap.size.x, size, ShiftStyle.KEY_INK)
	return width


##A controller's button, its middle at `at`: "A" "B" "X" "Y" round, the face buttons' letters in muted versions of their usual colours; "LT" "RT" "LB" "RB"
##"L3" "R3" "VIEW" "MENU" as small dark plates; "DPAD_UP" (and DOWN, LEFT, RIGHT) as a cross with that arm lit. Returns its width.
static func pad_glyph(on : CanvasItem, at : Vector2, glyph : String, size : int = 15) -> float:
	var r : float = (size + 12.0) / 2.0
	match glyph:
		"A", "B", "X", "Y":
			var tint : Color = {"A": Palette.OK, "B": Palette.ALARM, "X": Color("#8fa3b8"), "Y": Palette.BACKUP}[glyph]
			on.draw_circle(at, r + 1.5, ShiftStyle.INK)
			on.draw_circle(at, r, Color("#2f2e29"))
			on.draw_arc(at, r - 1.0, 0.0, TAU, 32, Color(tint, 0.9), 1.6)
			on.draw_string(title_font(), Vector2(at.x - r, at.y + size * 0.36), glyph, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, size, tint)
			return r * 2.0 + 3.0
		"DPAD_UP", "DPAD_DOWN", "DPAD_LEFT", "DPAD_RIGHT":
			var arm : float = r * 0.62
			var thick : float = r * 0.62
			on.draw_rect(Rect2(at.x - thick / 2.0 - 1.5, at.y - arm - thick / 2.0 - 1.5, thick + 3.0, arm * 2.0 + thick + 3.0), ShiftStyle.INK)
			on.draw_rect(Rect2(at.x - arm - thick / 2.0 - 1.5, at.y - thick / 2.0 - 1.5, arm * 2.0 + thick + 3.0, thick + 3.0), ShiftStyle.INK)
			on.draw_rect(Rect2(at.x - thick / 2.0, at.y - arm - thick / 2.0, thick, arm * 2.0 + thick), Color("#4a473e"))
			on.draw_rect(Rect2(at.x - arm - thick / 2.0, at.y - thick / 2.0, arm * 2.0 + thick, thick), Color("#4a473e"))
			var way : Vector2 = {"DPAD_UP": Vector2.UP, "DPAD_DOWN": Vector2.DOWN, "DPAD_LEFT": Vector2.LEFT, "DPAD_RIGHT": Vector2.RIGHT}[glyph]
			var tip : Vector2 = at + way * arm
			on.draw_rect(Rect2(tip - Vector2(thick, thick) / 2.0, Vector2(thick, thick)), Color("#e4e2d8"))
			return arm * 2.0 + thick + 3.0
	var label : String = {"VIEW": "VIEW", "MENU": "MENU"}.get(glyph, glyph)
	var text_size : int = maxi(size - 3, 9)
	var width : float = maxf(title_font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x + 14.0, r * 2.0 + 4.0)
	var plate : Rect2 = Rect2(at - Vector2(width / 2.0, r), Vector2(width, r * 2.0))
	on.draw_rect(plate.grow(1.5), ShiftStyle.INK)
	on.draw_rect(plate, Color("#2f2e29"))
	on.draw_rect(Rect2(plate.position.x, plate.position.y, plate.size.x, 2.0), Color("#5c584b"))
	on.draw_string(title_font(), Vector2(plate.position.x, at.y + text_size * 0.36), label, HORIZONTAL_ALIGNMENT_CENTER, width, text_size, Palette.TEXT)
	return width


##A rubber stamp: words in a double border, slightly crooked, the ink patchy.
static func stamp(on : CanvasItem, centre : Vector2, text : String, colour : Color, size : int, angle_deg : float = -6.0) -> void:
	var width : float = title_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var box : Rect2 = Rect2(-width / 2.0 - size * 0.45, -size * 0.72, width + size * 0.9, size * 1.44)
	on.draw_set_transform(centre, deg_to_rad(angle_deg), Vector2.ONE)
	on.draw_rect(box, Color(colour, 0.08))
	on.draw_rect(box, Color(colour, 0.9), false, maxf(size * 0.08, 2.0))
	on.draw_rect(box.grow(-size * 0.14), Color(colour, 0.7), false, maxf(size * 0.03, 1.0))
	on.draw_string(title_font(), Vector2(-width / 2.0, size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
	var rng : RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(text)
	for i in 70: #where the ink did not take
		var spot : Vector2 = Vector2(rng.randf_range(box.position.x, box.end.x), rng.randf_range(box.position.y, box.end.y))
		on.draw_circle(spot, rng.randf_range(0.6, 1.7), Color(ShiftStyle.STEEL, 0.75))
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


##An indicator lamp in its collar.
static func lamp(on : CanvasItem, at : Vector2, colour : Color, lit : bool = true, radius : float = 5.0) -> void:
	on.draw_circle(at, radius + 2.0, ShiftStyle.INK)
	on.draw_circle(at, radius + 0.8, Color("#787261"))
	on.draw_circle(at, radius - 0.6, colour if lit else colour.darkened(0.72))
	if lit:
		on.draw_circle(at, radius + 5.0, Color(colour, 0.16))
		on.draw_circle(at - Vector2(radius, radius) * 0.28, radius * 0.28, Color(1.0, 1.0, 1.0, 0.8))
