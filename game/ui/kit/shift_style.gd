@tool
class_name ShiftStyle
extends StyleBox

##The interface's look: the facility's own security hardware, in the same inked, two-tone steel as the game's art. One StyleBox drawn in code (so it is
##crisp at any window size), with a `kind` for each piece. The theme (night_shift_theme.tres) and the screens that style themselves use these and nothing else.
##
##  PLATE      a bolted steel plate: chamfered corners, lit top edge, a line cut round it, a screw in each corner. `header` adds a vent strip with a power line
##  SCREEN     a screen sunk into a bezel: dark glass with scan lines
##  KEY..      a push button standing proud of the panel (KEY), lit under the finger (KEY_HOVER), pushed down (KEY_PRESSED), dead (KEY_OFF)
##  FIELD..    somewhere to type: a slot in a screen, lined in amber while it has the keys (FIELD_ON)
##  TRACK      the channel a gauge runs in;  SEGMENTS  the gauge's light: blocks of `bg_color`
##  SIGN       a lit sign: amber light behind dark glass in a riveted steel frame, for headings and labels (its words are SIGN_TEXT)
##  SLOT..     a pouch on the equipment belt, and the one in the hand (SLOT_ON)
##  FOCUS      amber corner brackets

enum Kind { PLATE, SCREEN, KEY, KEY_HOVER, KEY_PRESSED, KEY_OFF, FIELD, FIELD_ON, TRACK, SEGMENTS, SIGN, SLOT, SLOT_ON, FOCUS }

const INK : Color = Color("#06070a")
const STEEL : Color = Color("#2b2a26")
const STEEL_LIT : Color = Color("#5c584b")
const STEEL_DARK : Color = Color("#191815")
const KEY_FACE : Color = Color("#3d3b33")
const KEY_FACE_LIT : Color = Color("#524f43")
const GLASS : Color = Color("#0e0f0f")
const SCAN : Color = Color(0.95, 0.85, 0.62, 0.03)
const SIGN_GLASS : Color = Color("#141009")
const SIGN_TEXT : Color = Color("#ffd27a")
const KEY_INK : Color = Color("#1a140a") #the letter on a keyboard key
const HEADER_HEIGHT : float = 12.0
const SEGMENT : float = 9.0 #a gauge's block and the gap after it

@export var kind : Kind = Kind.PLATE:
	set(value):
		kind = value
		emit_changed()
@export var bg_color : Color = Color("#f2b544"): ## a gauge's light (SEGMENTS); on a SCREEN, a tint over the glass
	set(value):
		bg_color = value
		emit_changed()
@export var header : bool = false: ## PLATE: a vent strip with a power line along the top
	set(value):
		header = value
		emit_changed()
@export var screws : bool = true
@export_range(0.0, 1.0, 0.01) var opacity : float = 1.0


static func make(new_kind : Kind, margin : float = -1.0, with_header : bool = false) -> ShiftStyle:
	var style : ShiftStyle = ShiftStyle.new()
	style.kind = new_kind
	style.header = with_header
	if margin >= 0.0:
		style.set_content_margin_all(margin)
	return style


func _draw(item : RID, rect : Rect2) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	match kind:
		Kind.PLATE: _plate(item, rect)
		Kind.SCREEN: _screen(item, rect, Color(bg_color, 0.0) if bg_color == Color("#f2b544") else bg_color)
		Kind.KEY: _key(item, rect, KEY_FACE, 4.0, 0.0, Color.TRANSPARENT)
		Kind.KEY_HOVER: _key(item, rect, KEY_FACE_LIT, 4.0, 0.0, Palette.BACKUP)
		Kind.KEY_PRESSED: _key(item, rect, Palette.BACKUP, 1.0, 3.0, Palette.FLASH)
		Kind.KEY_OFF: _key(item, rect, Color("#201f1c"), 2.0, 2.0, Color.TRANSPARENT)
		Kind.FIELD: _field(item, rect, Color("#35332c"))
		Kind.FIELD_ON: _field(item, rect, Palette.BACKUP)
		Kind.TRACK: _track(item, rect)
		Kind.SEGMENTS: _segments(item, rect)
		Kind.SIGN: _sign(item, rect)
		Kind.SLOT: _slot(item, rect, false)
		Kind.SLOT_ON: _slot(item, rect, true)
		Kind.FOCUS: _brackets(item, rect.grow(2.0), Palette.BACKUP, 7.0, 2.0)


# ------------------------------------------------------------------ the pieces
func _plate(item : RID, rect : Rect2) -> void:
	var cut : float = minf(7.0, minf(rect.size.x, rect.size.y) * 0.2)
	_poly(item, _chamfered(Rect2(rect.position + Vector2(3.0, 5.0), rect.size), cut), Color(0.0, 0.0, 0.0, 0.4 * opacity)) #its shadow on whatever is behind
	_poly(item, _chamfered(rect, cut), Color(INK, opacity))
	var inner : Rect2 = rect.grow(-2.0)
	_poly(item, _chamfered(inner, cut - 1.0), Color(STEEL_LIT, opacity)) #the lit bevel...
	_poly(item, _chamfered(Rect2(inner.position + Vector2(2.0, 2.0), inner.size - Vector2(2.0, 2.0)), cut - 1.0), Color(STEEL_DARK, opacity)) #...and the shaded one
	var face : Rect2 = inner.grow(-2.0)
	_poly(item, _chamfered(face, cut - 2.0), Color(STEEL, opacity))
	if header and rect.size.y > HEADER_HEIGHT * 2.0:
		_vents(item, Rect2(face.position.x + cut, face.position.y + 2.0, face.size.x - cut * 2.0, HEADER_HEIGHT - 5.0), opacity)
		var line : Rect2 = Rect2(face.position.x, face.position.y + HEADER_HEIGHT - 1.0, face.size.x, 2.0)
		_rect(item, line.grow_individual(0.0, 2.0, 0.0, 2.0), Color(Palette.BACKUP, 0.1 * opacity)) #the glow of the power line...
		_rect(item, line, Color(Palette.BACKUP, 0.75 * opacity)) #...under the vents
	if rect.size.x >= 90.0 and rect.size.y >= 56.0:
		var top : float = HEADER_HEIGHT + 2.0 if header else 0.0
		var line : Rect2 = Rect2(face.position + Vector2(4.0, 4.0 + top), face.size - Vector2(8.0, 8.0 + top))
		_outline(item, line, Color(INK, 0.45 * opacity), 1.0)
		_outline(item, Rect2(line.position + Vector2.ONE, line.size), Color(STEEL_LIT, 0.22 * opacity), 1.0)
		if screws:
			for x : float in [rect.position.x + 9.0, rect.end.x - 9.0]:
				for y : float in [rect.position.y + 9.0 + top, rect.end.y - 9.0]:
					screw(item, Vector2(x, y), 3.2, opacity)


func _screen(item : RID, rect : Rect2, tint : Color) -> void:
	_rect(item, rect, Color(INK, opacity))
	_rect(item, rect.grow(-1.5), Color(STEEL_LIT, 0.75 * opacity))
	_rect(item, Rect2(rect.position + Vector2(1.5, 1.5), rect.size - Vector2(3.0, 5.0)), Color(STEEL_DARK, opacity))
	var glass : Rect2 = rect.grow(-4.0)
	if glass.size.x <= 0.0 or glass.size.y <= 0.0:
		return
	_rect(item, glass, Color(GLASS, 0.93 * opacity))
	if tint.a > 0.0:
		_rect(item, glass, tint)
	var y : float = glass.position.y + 2.0
	while y < glass.end.y:
		_rect(item, Rect2(glass.position.x, y, glass.size.x, 1.0), Color(SCAN, SCAN.a * opacity))
		y += 3.0
	_rect(item, Rect2(glass.position, Vector2(glass.size.x, 3.0)), Color(0.0, 0.0, 0.0, 0.45 * opacity)) #the shadow of the bezel on the glass


func _key(item : RID, rect : Rect2, face : Color, depth : float, pushed : float, lamp : Color) -> void:
	var cap : Rect2 = Rect2(rect.position + Vector2(0.0, pushed), rect.size - Vector2(0.0, pushed))
	_poly(item, _chamfered(cap, 4.0), INK)
	_poly(item, _chamfered(cap.grow(-1.5), 3.0), face.darkened(0.55)) #the side of the key, seen below its face
	var top : Rect2 = Rect2(cap.position + Vector2(1.5, 1.5), cap.size - Vector2(3.0, 3.0 + depth))
	_poly(item, _chamfered(top, 3.0), face.lightened(0.2))
	_poly(item, _chamfered(Rect2(top.position + Vector2(0.0, 2.0), top.size - Vector2(0.0, 2.0)), 3.0), face)
	if lamp.a > 0.0 and top.size.x > 40.0:
		var bar : Rect2 = Rect2(top.position + Vector2(5.0, 5.0), Vector2(4.0, maxf(top.size.y - 10.0, 3.0)))
		_rect(item, bar.grow(2.0), Color(lamp, 0.25))
		_rect(item, bar, lamp)


func _field(item : RID, rect : Rect2, line : Color) -> void:
	_screen(item, rect, Color.TRANSPARENT)
	_rect(item, Rect2(rect.position.x + 5.0, rect.end.y - 6.0, rect.size.x - 10.0, 2.0), line)


func _track(item : RID, rect : Rect2) -> void:
	_rect(item, rect, INK)
	_rect(item, rect.grow(-1.0), STEEL_LIT.darkened(0.25))
	_rect(item, Rect2(rect.position + Vector2.ONE, rect.size - Vector2(2.0, 3.0)), Color("#0f0e0c"))


func _segments(item : RID, rect : Rect2) -> void:
	var inner : Rect2 = rect.grow_individual(-2.0, -2.0, -1.0, -2.0)
	var x : float = inner.position.x
	while x < inner.end.x - 0.5:
		var block : Rect2 = Rect2(x, inner.position.y, minf(SEGMENT - 2.0, inner.end.x - x), inner.size.y)
		_rect(item, block, bg_color.darkened(0.25))
		_rect(item, Rect2(block.position, Vector2(block.size.x, block.size.y * 0.6)), bg_color)
		_rect(item, Rect2(block.position, Vector2(block.size.x, maxf(block.size.y * 0.18, 1.0))), bg_color.lightened(0.35))
		x += SEGMENT


func _sign(item : RID, rect : Rect2) -> void:
	_poly(item, _chamfered(Rect2(rect.position + Vector2(2.0, 3.0), rect.size), 4.0), Color(0.0, 0.0, 0.0, 0.4 * opacity))
	_poly(item, _chamfered(rect, 4.0), Color(INK, opacity))
	_poly(item, _chamfered(rect.grow(-1.5), 3.0), Color(STEEL_LIT, opacity))
	var glass : Rect2 = rect.grow_individual(-6.0, -3.0, -6.0, -3.0)
	if glass.size.x <= 2.0 or glass.size.y <= 2.0:
		return
	_rect(item, glass.grow(1.0), Color(INK, opacity))
	_rect(item, glass, Color(SIGN_GLASS, opacity))
	for k in 3: #the lamp behind it, brightest low in the middle
		var spread : float = 0.5 - k * 0.14
		_rect(item, Rect2(glass.get_center().x - glass.size.x * spread, glass.position.y + glass.size.y * (0.35 + k * 0.17), glass.size.x * spread * 2.0, glass.size.y * (0.65 - k * 0.17)), Color(Palette.BACKUP, 0.055 * opacity))
	_rect(item, Rect2(glass.position.x, glass.end.y - 2.0, glass.size.x, 2.0), Color(Palette.BACKUP, 0.8 * opacity))
	_rect(item, Rect2(glass.position, Vector2(glass.size.x, 1.0)), Color(1.0, 1.0, 1.0, 0.1 * opacity))
	for x : float in [rect.position.x + 3.5, rect.end.x - 3.5]: #the rivets in the frame's ends
		RenderingServer.canvas_item_add_circle(item, Vector2(x, rect.get_center().y), 1.6, Color(Color("#b4ae9a"), opacity))

func _slot(item : RID, rect : Rect2, in_hand : bool) -> void:
	var cut : float = 6.0
	_poly(item, _chamfered(rect, cut), INK)
	_poly(item, _chamfered(rect.grow(-1.5), cut - 1.0), Palette.BACKUP if in_hand else STEEL_LIT)
	_poly(item, _chamfered(rect.grow(-3.5), cut - 2.0), Color("#3a3524") if in_hand else Color(STEEL_DARK, 0.94))
	_rect(item, Rect2(rect.position + Vector2(6.0, 5.0), Vector2(rect.size.x - 12.0, 2.0)), Color(INK, 0.75)) #the pouch's flap...
	screw(item, Vector2(rect.get_center().x, rect.end.y - 6.0), 2.0, 1.0) #...and its stud
	if in_hand:
		_rect(item, Rect2(rect.position.x + 8.0, rect.end.y + 3.0, rect.size.x - 16.0, 3.0), Palette.BACKUP)


# ------------------------------------------------------------------ the small things, also used by ShiftUI
##A row of vent slots in a shallow channel.
static func _vents(item : RID, rect : Rect2, alpha : float = 1.0) -> void:
	_rect(item, rect, Color(STEEL_DARK, alpha))
	var x : float = rect.position.x + 4.0
	while x < rect.end.x - 5.0:
		_rect(item, Rect2(x, rect.position.y + 1.0, 3.0, rect.size.y - 2.0), Color(INK, alpha))
		_rect(item, Rect2(x + 3.0, rect.position.y + 1.0, 1.0, rect.size.y - 2.0), Color(STEEL_LIT, 0.55 * alpha))
		x += 8.0

static func screw(item : RID, at : Vector2, radius : float, alpha : float = 1.0) -> void:
	RenderingServer.canvas_item_add_circle(item, at + Vector2(0.6, 0.9), radius + 1.0, Color(INK, 0.85 * alpha))
	RenderingServer.canvas_item_add_circle(item, at, radius, Color(Color("#837d6b"), alpha))
	RenderingServer.canvas_item_add_circle(item, at - Vector2(0.6, 0.7), radius * 0.55, Color(Color("#b4ae9a"), alpha))
	RenderingServer.canvas_item_add_line(item, at + Vector2(-radius, radius * 0.7) * 0.7, at + Vector2(radius, -radius * 0.7) * 0.7, Color(INK, alpha), 1.2, true)


static func _brackets(item : RID, rect : Rect2, colour : Color, length : float, width : float) -> void:
	for corner : Array in [[rect.position, 1.0, 1.0], [Vector2(rect.end.x, rect.position.y), -1.0, 1.0], [rect.end, -1.0, -1.0], [Vector2(rect.position.x, rect.end.y), 1.0, -1.0]]:
		var at : Vector2 = corner[0]
		RenderingServer.canvas_item_add_line(item, at, at + Vector2(length * corner[1], 0.0), colour, width)
		RenderingServer.canvas_item_add_line(item, at, at + Vector2(0.0, length * corner[2]), colour, width)


static func _chamfered(rect : Rect2, cut : float) -> PackedVector2Array:
	var c : float = clampf(cut, 0.5, minf(rect.size.x, rect.size.y) * 0.45)
	var a : Vector2 = rect.position
	var b : Vector2 = rect.end
	return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
		Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)])


static func _poly(item : RID, points : PackedVector2Array, colour : Color) -> void:
	if points.size() >= 3 and not Geometry2D.triangulate_polygon(points).is_empty():
		RenderingServer.canvas_item_add_polygon(item, points, PackedColorArray([colour]))


static func _rect(item : RID, rect : Rect2, colour : Color) -> void:
	if rect.size.x > 0.0 and rect.size.y > 0.0:
		RenderingServer.canvas_item_add_rect(item, rect, colour)


static func _outline(item : RID, rect : Rect2, colour : Color, width : float) -> void:
	_rect(item, Rect2(rect.position, Vector2(rect.size.x, width)), colour)
	_rect(item, Rect2(rect.position.x, rect.end.y - width, rect.size.x, width), colour)
	_rect(item, Rect2(rect.position, Vector2(width, rect.size.y)), colour)
	_rect(item, Rect2(rect.end.x - width, rect.position.y, width, rect.size.y), colour)
