class_name ShiftCard
extends Control

##A bolted plate drawn behind another control and fitted round it, wherever it is and however big it gets: put it just before that control, set `around`.
##For screens whose content is laid out by containers. Optional: a name on a lit sign at the top, and a rubber stamp.

@export var around : NodePath ## the control to frame
@export var title : String = ""
@export var padding : Vector2 = Vector2(30.0, 26.0)

var stamp_text : String = "" ## a rubber stamp across the lower right corner ("" for none)
var stamp_colour : Color = Palette.OK

var _target : Control
var _plate : ShiftStyle = ShiftStyle.make(ShiftStyle.Kind.PLATE, 0.0, true)
var _last : Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_target = get_node_or_null(around)


func set_stamp(text : String, colour : Color) -> void:
	stamp_text = text
	stamp_colour = colour
	queue_redraw()


func frame() -> Rect2:
	if _target == null:
		return Rect2()
	var inner : Rect2 = get_global_transform().affine_inverse() * _target.get_global_rect()
	return inner.grow_individual(padding.x, padding.y + (ShiftStyle.HEADER_HEIGHT + (22.0 if title != "" else 0.0)), padding.x, padding.y)


func _process(_delta : float) -> void:
	if _target == null or not is_visible_in_tree():
		return
	var now : Array = [frame(), _target.visible]
	if now != _last:
		_last = now
		queue_redraw()


func _draw() -> void:
	if _target == null or not _target.visible or _target.size.y < 4.0:
		return
	var rect : Rect2 = frame()
	draw_style_box(_plate, rect)
	if title != "":
		var width : float = ShiftUI.title_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 28.0
		ShiftUI.sign_plate(self, Vector2(rect.get_center().x - width / 2.0, rect.position.y + ShiftStyle.HEADER_HEIGHT + 9.0), title, 16)
	if stamp_text != "":
		ShiftUI.stamp(self, Vector2(rect.end.x - 100.0, rect.position.y + ShiftStyle.HEADER_HEIGHT + 66.0), stamp_text, stamp_colour, 22, -12.0)
