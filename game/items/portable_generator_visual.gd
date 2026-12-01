class_name PortableGeneratorVisual
extends Node2D

##A portable generator on the floor (smaller than the facility's backup generators): its picture (tools/art/make_items.py). Running, its fan turns, its lamp
##pulses with the engine and a little warm light shines round it; off, it sits still and dark; shot down, it is darkened with its lamp blinking red. Damaged, a
##bar over it shows what is left. Made by PortableGeneratorItem.on_floor, with its body (PortableGeneratorBody); the Pickup it sits on fades it with the local player's view.

const ART : Texture2D = preload("res://game/items/portable_generator/portable_generator_world.png")
const ART_SCALE : float = 0.21 #world pixels per pixel of the picture: its body comes out about 34 x 27, against a facility generator's 52 x 34
const FAN_AT : Vector2 = Vector2(-8.0, 2.5) #where the picture has its fan and lamp, in world pixels from the middle
const LAMP_AT : Vector2 = Vector2(11.6, 0.4)
const BODY_SIZE : Vector2 = Vector2(30.0, 22.0) #what a shot hits and E finds

var pickup : Pickup
var grid : PowerGrid
var key : String = ""
var body : PortableGeneratorBody

var _time : float = 0.0
var _light : PointLight2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_light = PointLight2D.new()
	_light.name = "Light"
	var gradient : Gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color.BLACK])
	var texture : GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_light.texture = texture
	_light.texture_scale = 1.0
	_light.color = Palette.BACKUP
	_light.energy = 0.45
	add_child(_light)
	body = PortableGeneratorBody.new()
	body.name = "Body"
	body.visual = self
	body.collision_layer = FacilityTileSet.GADGET_LAYER #(only instant shots test it: it stops nobody walking and no line of sight)
	body.collision_mask = 0
	var shape : CollisionShape2D = CollisionShape2D.new()
	var rect : RectangleShape2D = RectangleShape2D.new()
	rect.size = BODY_SIZE
	shape.shape = rect
	body.add_child(shape)
	add_child(body)


func state() -> int:
	return grid.portable_state(key) if grid != null else Generator.State.RUNNING


func _process(delta : float) -> void:
	var now : int = state()
	if now == Generator.State.RUNNING:
		_time += delta
	_light.visible = now == Generator.State.RUNNING
	_light.energy = 0.42 + 0.06 * sin(_time * 9.0)
	queue_redraw()


func _draw() -> void:
	var now : int = state()
	var art_size : Vector2 = ART.get_size() * ART_SCALE
	var tint : Color = Color(0.45, 0.42, 0.42) if now == Generator.State.DESTROYED else Color.WHITE
	draw_texture_rect(ART, Rect2(-art_size / 2.0, art_size), false, tint) #(its soft shadow is in the picture)
	if now == Generator.State.RUNNING:
		for i in 3:
			var blade : Vector2 = Vector2.from_angle(_time * 14.0 + i * TAU / 3.0)
			draw_line(FAN_AT + blade * 1.2, FAN_AT + blade * 3.8, Color(0.75, 0.8, 0.88, 0.6), 1.0, true)
		var lamp : Color = Palette.BACKUP.lerp(Palette.FLASH, 0.25 + 0.25 * sin(_time * 9.0))
		draw_circle(LAMP_AT, 2.4, Color(lamp, 0.3))
		draw_circle(LAMP_AT, 1.1, lamp)
	elif now == Generator.State.DESTROYED:
		var blink : Color = Palette.ALARM if fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.4 else Palette.ALARM.darkened(0.6)
		draw_circle(LAMP_AT, 2.4, Color(blink, 0.28))
		draw_circle(LAMP_AT, 1.1, blink)
	else:
		draw_circle(LAMP_AT, 1.1, Generator.LAMP_OFF)
	if grid != null and now != Generator.State.DESTROYED:
		var health : float = grid.portable_health(key)
		var most : float = grid.portable_max_health()
		if health < most: #damage: a bar over it
			var bar : Rect2 = Rect2(Vector2(-BODY_SIZE.x / 2.0, -BODY_SIZE.y / 2.0 - 7.0), Vector2(BODY_SIZE.x, 3.0))
			draw_rect(bar, Palette.VOID)
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(health / most, 0.0, 1.0), bar.size.y)), Palette.ALARM if health < most * 0.35 else Palette.BACKUP)
