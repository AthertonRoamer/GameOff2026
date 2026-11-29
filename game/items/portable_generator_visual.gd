class_name PortableGeneratorVisual
extends Node2D

##A running portable generator on the floor (smaller than the facility's backup generators): its picture (tools/art/make_items.py), with its fan turning and its
##lamp pulsing with the engine drawn over it, and a little warm light round it. Made by PortableGeneratorItem.on_floor; the Pickup it sits on fades it with the local player's view.

const ART : Texture2D = preload("res://game/items/portable_generator/portable_generator_world.png")
const ART_SCALE : float = 0.21 #world pixels per pixel of the picture: its body comes out about 34 x 27, against a facility generator's 52 x 34
const FAN_AT : Vector2 = Vector2(-8.0, 2.5) #where the picture has its fan and lamp, in world pixels from the middle
const LAMP_AT : Vector2 = Vector2(11.6, 0.4)

var _time : float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var light : PointLight2D = PointLight2D.new()
	light.name = "Light"
	var gradient : Gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color.BLACK])
	var texture : GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	light.texture = texture
	light.texture_scale = 1.0
	light.color = Palette.BACKUP
	light.energy = 0.45
	add_child(light)


func _process(delta : float) -> void:
	_time += delta
	var light : PointLight2D = get_node_or_null("Light")
	if light != null:
		light.energy = 0.42 + 0.06 * sin(_time * 9.0)
	queue_redraw()


func _draw() -> void:
	var art_size : Vector2 = ART.get_size() * ART_SCALE
	draw_texture_rect(ART, Rect2(-art_size / 2.0, art_size), false) #(its soft shadow is in the picture)
	for i in 3:
		var blade : Vector2 = Vector2.from_angle(_time * 14.0 + i * TAU / 3.0)
		draw_line(FAN_AT + blade * 1.2, FAN_AT + blade * 3.8, Color(0.75, 0.8, 0.88, 0.6), 1.0, true)
	var lamp : Color = Palette.BACKUP.lerp(Palette.FLASH, 0.25 + 0.25 * sin(_time * 9.0))
	draw_circle(LAMP_AT, 2.4, Color(lamp, 0.3))
	draw_circle(LAMP_AT, 1.1, lamp)
