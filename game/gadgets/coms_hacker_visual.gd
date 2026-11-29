class_name ComsHackerVisual
extends Node2D

##A coms hacker on the floor: a small box with an aerial and, while it listens, a blinking red light. It has a small body a shot can hit (physics layer 7,
##FacilityTileSet.GADGET_LAYER, which only instant shots test: it stops nobody walking and no line of sight), in the shootable group: the shot breaks it.

const RADIUS : float = 7.0
const ART : Texture2D = preload("res://game/items/coms_hacker/coms_hacker_world.png") #drawn by tools/art/make_gear.py
const ART_SCALE : float = 0.21
const LAMP_AT : Vector2 = Vector2(3.4, 6.1) #where the picture has its lamp, in world pixels from the middle

var pickup : Pickup
var listening : bool = false
var body : ComsHackerBody


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	body = ComsHackerBody.new()
	body.name = "Body"
	body.collision_layer = FacilityTileSet.GADGET_LAYER
	body.collision_mask = 0
	body.add_to_group(HitscanManager.SHOOTABLE_GROUP)
	body.visual = self
	var shape : CollisionShape2D = CollisionShape2D.new()
	var circle : CircleShape2D = CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	body.add_child(shape)
	add_child(body)


func _process(_delta : float) -> void:
	if listening:
		queue_redraw()


## Lobby: a shot struck it.
func struck() -> void:
	var gadgets : Node = get_tree().get_first_node_in_group(GadgetSystem.GROUP)
	if gadgets is GadgetSystem and is_instance_valid(pickup):
		(gadgets as GadgetSystem).break_hacker(pickup)


func _draw() -> void:
	var art_size : Vector2 = ART.get_size() * ART_SCALE
	draw_texture_rect(ART, Rect2(-art_size / 2.0, art_size), false) #(its soft shadow is in the picture)
	if listening and (Time.get_ticks_msec() / 450) % 2 == 0:
		draw_circle(LAMP_AT, 1.6, Color("#ff3b3b"))
		draw_circle(LAMP_AT, 3.8, Color(1.0, 0.23, 0.23, 0.3))
