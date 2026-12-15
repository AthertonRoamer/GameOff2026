class_name GeneratorsLayer
extends MapLayer

##The facility's generators, as small squares coloured by state: grey off, amber running, red shot down. Needs `grid`.
##Portable generators are not drawn: one on the floor is an item lying about, and no map shows those.

@export var size_px : float = 11.0 ## a generator's square on screen

var grid : PowerGrid


func _draw() -> void:
	var map : FacilityMap = facility()
	if map == null or grid == null:
		return
	for generator in grid.generators:
		if not is_instance_valid(generator):
			continue
		var at : Vector2 = map.to_local(generator.global_position)
		var colour : Color = Palette.MUTED
		match generator.state:
			Generator.State.RUNNING: colour = Palette.BACKUP
			Generator.State.DESTROYED: colour = Palette.ALARM
		var half : float = px(size_px) / 2.0
		draw_rect(Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0).grow(px(1.5)), Palette.VOID)
		draw_rect(Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0), colour)


func icon_label(world : Vector2) -> String:
	var map : FacilityMap = facility()
	if map == null or grid == null:
		return ""
	for generator in grid.generators:
		if not is_instance_valid(generator) or map.to_local(generator.global_position).distance_to(world) > px(size_px / 2.0 + 4.0):
			continue
		var state : String = ["off", "running", "shot down"][generator.state]
		return "Generator: %s (%s)" % [state, _region_name(generator.region)]
	return ""


func _region_name(region : String) -> String:
	if region == "":
		return "no region"
	return grid.facility.region_name(region) if grid.facility != null else region


##Changes only with the game's state: redrawn a few times a second (see MapLayer.animates).
func animates() -> bool:
	return false
