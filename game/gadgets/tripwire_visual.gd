class_name TripwireVisual
extends Node2D

##A tripwire's wire on the floor: a thin line between its two ends with a peg at each. A child of its Pickup, so it is seen as well as the pickup is.

const WIRE : Color = Color(0.82, 0.86, 0.9, 0.55)
const PEG : Texture2D = preload("res://game/items/tripwire/tripwire_peg.png") #drawn by tools/art/make_gear.py
const PEG_SCALE : float = 0.22

var ends : PackedVector2Array = PackedVector2Array() #world


func _ready() -> void:
	z_index = -1 #(under the device's icon)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()


func _draw() -> void:
	if ends.size() < 2:
		return
	var a : Vector2 = to_local(ends[0])
	var b : Vector2 = to_local(ends[1])
	draw_line(a + Vector2(0.8, 1.2), b + Vector2(0.8, 1.2), Color(0, 0, 0, 0.35), 1.2, true) #its shadow on the floor
	draw_line(a, b, WIRE, 1.0, true)
	var peg_size : Vector2 = PEG.get_size() * PEG_SCALE
	for end : Vector2 in [a, b]:
		draw_texture_rect(PEG, Rect2(end - peg_size / 2.0, peg_size), false)
