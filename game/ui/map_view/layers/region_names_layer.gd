class_name RegionNamesLayer
extends MapLayer

##The zone names (and, for who may see it, their power), drawn for a RegionsLayer near the top of the map so no icon runs through them. Set `source`.

@export var source : RegionsLayer


func _ready() -> void:
	if source != null:
		source.names_on_top = true


func _draw() -> void:
	if source != null and source.view != null:
		source.draw_names(self)


##A zone's name tag: what the zone is and, for who may see it, its power.
func icon_label(world : Vector2) -> String:
	if source == null or source.view == null or facility() == null:
		return ""
	var tags : Dictionary = source.name_tags(self)
	for id : String in tags:
		if (tags[id] as Rect2).has_point(world):
			var zone : String = String(facility().regions[id]["name"])
			if source.show_power and source.grid != null:
				return "%s power zone: %d of %d pts/s free" % [zone, floori(source.grid.available(id)), roundi(source.grid.capacity(id))]
			return "%s power zone: %s" % [zone, "powered by any wing" if source.grid != null and source.grid.is_shared(String(facility().regions.keys().filter(func(id : String) -> bool: return facility().regions[id]["name"] == zone)[0])) else "runs on its own generator"]
	return ""


##Changes only with the game's state: redrawn a few times a second (see MapLayer.animates).
func animates() -> bool:
	return false
