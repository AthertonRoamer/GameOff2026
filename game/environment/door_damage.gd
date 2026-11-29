class_name DoorDamage
extends Node2D

##What shooting has done to a shut door (FacilityDoor.wear): a bar by it with what is left. Made by the door the first time it is hit.

var _wear : float = 0.0
var _horizontal : bool = true


func show_wear(wear : float, horizontal : bool) -> void:
	_wear = wear
	_horizontal = horizontal
	queue_redraw()


func _draw() -> void:
	if _wear <= 0.0:
		return
	var along : Vector2 = Vector2.RIGHT if _horizontal else Vector2.DOWN
	var across : Vector2 = along.orthogonal()
	var length : float = FacilityDoor.LENGTH_PX - 8.0
	var start : Vector2 = -along * length / 2.0 - across.abs() * 11.0
	draw_line(start - along, start + along * (length + 1.0), Palette.VOID, 4.0)
	draw_line(start, start + along * length * (1.0 - _wear), Palette.ALARM if _wear > 0.65 else Palette.BACKUP, 2.0)
