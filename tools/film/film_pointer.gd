extends Control

## A mouse pointer drawn over the picture, for the shots where the player clicks on a screen (Movie Maker does not record the real one).
## Not part of the game (tools/film).

var _press : float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	z_index = 10


## Moves the pointer to a screen position over some seconds. Returns at once.
func glide(to : Vector2, seconds : float) -> void:
	visible = true
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).tween_property(self, "position", to, seconds)


func click() -> void:
	_press = 1.0


func _process(delta : float) -> void:
	_press = move_toward(_press, 0.0, delta * 5.0)
	queue_redraw()


func _draw() -> void:
	if _press > 0.0:
		draw_arc(Vector2.ZERO, 6.0 + (1.0 - _press) * 12.0, 0.0, TAU, 24, Color(Palette.TEXT, _press * 0.8), 2.0)
	var squash : float = 1.0 - _press * 0.12
	var arrow : PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(0, 17), Vector2(4.5, 13), Vector2(7.5, 19.5), Vector2(10, 18.5), Vector2(7, 12), Vector2(12.5, 12)])
	for i in arrow.size():
		arrow[i] *= squash
	var ink : PackedVector2Array = arrow.duplicate()
	ink.append(arrow[0])
	draw_colored_polygon(arrow, Palette.TEXT)
	draw_polyline(ink, ShiftStyle.INK, 1.6, true)
