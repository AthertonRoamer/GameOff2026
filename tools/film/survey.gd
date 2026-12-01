extends Node2D

## Prints where everything is on a map and saves a labelled picture of it, for blocking out the tutorial film's shots. Not part of the game.
##   Godot.exe --path . res://tools/film/survey.tscn -- <map scene> <out.png>

const LEVEL : PackedScene = preload("res://game/level/night_shift_level.tscn")

var _map : FacilityMap
var _level : NightShiftLevel


func _ready() -> void:
	var args : PackedStringArray = OS.get_cmdline_user_args()
	var map_path : String = args[0] if args.size() > 0 else "res://game/environment/facility_map_wings.tscn"
	var out : String = args[1] if args.size() > 1 else "survey.png"
	_level = LEVEL.instantiate()
	var current : FacilityMap = _level.get_node("FacilityMap")
	var chosen : FacilityMap = (load(map_path) as PackedScene).instantiate()
	chosen.doors_start = current.doors_start
	current.name = &"ReplacedMap"
	chosen.name = &"FacilityMap"
	chosen.stream_tiles = false
	_level.add_child(chosen)
	_level.move_child(chosen, current.get_index())
	for node_name : String in ["FacilityControl", "UtilityConsoles", "Sound", "PowerGrid", "RoomLights", "Turrets"]:
		_level.get_node(node_name).facility = chosen
	current.free()
	add_child(_level)
	_map = _level.facility
	_level.darkness.visible = false
	await get_tree().process_frame
	_map.paint_all()
	var bounds : Rect2 = _map.map_bounds_px()
	print("BOUNDS ", bounds)
	for id : String in _map.rooms:
		var room : Dictionary = _map.rooms[id]
		print("ROOM %s name=\"%s\" kind=%s fn=%s region=%s centre=%s rects=%s" % [id, room["name"], room["kind"], room["function"], room["region"], _map.room_center_px(id).round(), _map.room_rects_px(id)])
	for i in _map.doors.size():
		var door : FacilityDoor = _map.doors[i]
		print("DOOR %d at=%s horizontal=%s rooms=%s region=%s" % [i, door.position.round(), door.horizontal, _map.room_at(door.position + (Vector2(0, -40) if door.horizontal else Vector2(-40, 0))) + "|" + _map.room_at(door.position + (Vector2(0, 40) if door.horizontal else Vector2(40, 0))), _map.region_of_door(door)])
	for generator : Generator in _level.power.generators:
		print("GENERATOR %s at=%s region=%s room=%s" % [generator.name, generator.global_position.round(), generator.region, _map.room_at(generator.global_position)])
	for function : String in ["doors", "lights", "cameras", "turrets"]:
		var panel : Node2D = _level.consoles.panel_for(function)
		if panel != null:
			print("PANEL %s at=%s room=%s" % [function, panel.global_position.round(), _map.room_at(panel.global_position)])
	for id : String in _map.exits:
		print("EXIT %s rects=%s" % [id, _map.exits[id]])
	for id : String in _map.regions:
		print("REGION %s name=%s rooms=%s" % [id, _map.regions[id]["name"], _map.regions[id]["rooms"]])
	for kind in 2:
		print("SPAWNS kind=%d rooms=%s" % [kind, _map.spawn_rooms(kind)])
	var camera : Camera2D = Camera2D.new()
	add_child(camera)
	camera.position = bounds.get_center()
	var view : Vector2 = Vector2(get_viewport().get_visible_rect().size)
	camera.zoom = Vector2.ONE * minf(view.x / bounds.size.x, view.y / bounds.size.y) * 0.97
	camera.make_current()
	var labels : Node2D = Node2D.new()
	labels.z_index = 100
	labels.draw.connect(_draw_labels.bind(labels, 1.0 / camera.zoom.x))
	add_child(labels)
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("SAVED ", out)
	get_tree().quit()


func _draw_labels(on : Node2D, scale : float) -> void:
	var font : Font = ThemeDB.fallback_font
	var size : int = int(11 * scale)
	for id : String in _map.rooms:
		var at : Vector2 = _map.to_global(_map.room_center_px(id))
		on.draw_string_outline(font, at, id, HORIZONTAL_ALIGNMENT_CENTER, -1, size, int(4 * scale), Color.BLACK)
		on.draw_string(font, at, id, HORIZONTAL_ALIGNMENT_CENTER, -1, size, Color.YELLOW)
	for i in _map.doors.size():
		var at : Vector2 = _map.doors[i].global_position
		on.draw_circle(at, 6 * scale, Color.RED)
		on.draw_string(font, at + Vector2(6, -6) * scale, str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, int(9 * scale), Color.RED)
	for generator : Generator in _level.power.generators:
		on.draw_circle(generator.global_position, 9 * scale, Color.CYAN)
	var step : float = 1000.0
	var bounds : Rect2 = _map.map_bounds_px()
	var x : float = floorf(bounds.position.x / step) * step
	while x < bounds.end.x:
		on.draw_line(Vector2(x, bounds.position.y), Vector2(x, bounds.end.y), Color(1, 1, 1, 0.25), scale)
		on.draw_string(font, Vector2(x + 4 * scale, bounds.position.y + 14 * scale), str(int(x)), HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * scale), Color.WHITE)
		x += step
	var y : float = floorf(bounds.position.y / step) * step
	while y < bounds.end.y:
		on.draw_line(Vector2(bounds.position.x, y), Vector2(bounds.end.x, y), Color(1, 1, 1, 0.25), scale)
		on.draw_string(font, Vector2(bounds.position.x + 4 * scale, y - 4 * scale), str(int(y)), HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * scale), Color.WHITE)
		y += step
