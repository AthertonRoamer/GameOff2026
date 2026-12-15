class_name RelicRoomsLayer
extends MapLayer

##The rooms an artifact starts in, filled and outlined in bright yellow, and called "Relic room" under the mouse: exactly the rooms with an
##ArtifactLocation node in them (FacilityMap.relic_rooms), so moving those nodes moves the yellow rooms. The rooms stay yellow once a relic is carried off.

const COLOUR : Color = Color("#e8c978")

@export var width_px : float = 2.5 ## the outline's width on screen

var _rooms : Array[String] = []
var _rooms_of : FacilityMap #the map _rooms were worked out for


## The room ids shown in yellow.
func rooms() -> Array[String]:
	var map : FacilityMap = facility()
	if map != _rooms_of or _rooms.is_empty(): #(again while empty: the map may not have read its layout yet)
		_rooms_of = map
		_rooms = map.relic_rooms() if map != null else [] as Array[String]
	return _rooms


func _draw() -> void:
	if facility() == null:
		return
	for id : String in rooms():
		for rect : Rect2 in room_rects(id):
			draw_rect(rect, Color(COLOUR, 0.22))
			draw_rect(rect, COLOUR, false, px(width_px))


func icon_label(world : Vector2) -> String:
	if facility() == null:
		return ""
	var id : String = facility().room_at(world)
	if id != "" and rooms().has(id):
		return "Relic room"
	return ""


##Its labels name whole rooms (see MapLayer.labels_areas).
func labels_areas() -> bool:
	return true


##Changes only with the game's state: redrawn a few times a second (see MapLayer.animates).
func animates() -> bool:
	return false
