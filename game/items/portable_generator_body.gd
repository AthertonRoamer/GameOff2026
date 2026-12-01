class_name PortableGeneratorBody
extends StaticBody2D

##What a player works on a portable generator lying on the floor (see PortableGeneratorVisual, which makes it). It is an interactable (PlayerInteractor) with a
##tap and a hold on the same E: a tap picks the generator up (as its Pickup would), and holding E starts it, turns it off, or (a guard) repairs it once shot
##down, like a facility generator. It is in the shootable group on FacilityTileSet.GADGET_LAYER: a shot damages it (lobby only). The lobby decides it all (PowerGrid).

var visual : PortableGeneratorVisual
var _asked : Node #the player can_interact was last asked about (for the prompt)


func _ready() -> void:
	add_to_group(PlayerInteractor.GROUP)
	add_to_group(HitscanManager.SHOOTABLE_GROUP)


func _pickup() -> Pickup:
	return visual.pickup if is_instance_valid(visual) else null


func _grid() -> PowerGrid:
	return visual.grid if is_instance_valid(visual) else null


func _key() -> String:
	return visual.key if is_instance_valid(visual) else ""


## Whether this player could pick it up now: allowed, and with room for it.
func can_take(player : Node) -> bool:
	var pickup : Pickup = _pickup()
	return pickup != null and pickup.can_interact(player) and player is Player and pickup.item.slot_for((player as Player).inventory) >= 0


func can_work(player : Node) -> bool:
	return _grid() != null and _grid().can_work_portable(_key(), player)


# ------------------------------------------------------------------ interactable (see PlayerInteractor)
func get_prompt() -> String:
	var parts : PackedStringArray = PackedStringArray()
	var player : Node = _local_player()
	if _pickup() != null and (player == null or can_take(player)):
		parts.append(_pickup().get_prompt())
	if player == null or can_work(player):
		match _grid().portable_state(_key()) if _grid() != null else -1:
			Generator.State.RUNNING: parts.append("Hold E   turn the generator off")
			Generator.State.DESTROYED: parts.append("Hold E   repair the generator")
			Generator.State.OFF: parts.append("Hold E   start the generator")
	return "     ".join(parts)


func is_in_reach(world_position : Vector2) -> bool:
	var pickup : Pickup = _pickup()
	return pickup != null and pickup.is_in_reach(world_position)


func can_interact(player : Node) -> bool:
	_asked = player
	return can_take(player) or can_work(player)


func hold_seconds(_player : Node) -> float:
	return _grid().portable_hold_seconds(_key()) if _grid() != null else 1.0


func hold_started(_player : Node) -> void:
	if _grid() != null:
		_grid().request_portable_hold(_key(), true)


func hold_cancelled(_player : Node) -> void:
	if _grid() != null:
		_grid().request_portable_hold(_key(), false)


## The hold finished: ask the lobby to start it, stop it or repair it (it checks the hold took long enough).
func interact(player : Node) -> Control:
	if _grid() != null and can_work(player):
		_grid().request_portable_finish(_key())
	return null


## E pressed and let go at once: pick it up.
func tap_interact(player : Node) -> void:
	var pickup : Pickup = _pickup()
	if pickup != null and can_take(player):
		pickup.control.request_pickup(pickup)


## A shot ended on it. Lobby only (HitscanManager reports hits there); the grid tells every peer.
func take_damage(damage : float, _direction : Vector2 = Vector2.ZERO) -> void:
	if _grid() != null:
		_grid().damage_portable(_key(), damage)


## The player the prompt is for: the last one asked about (PlayerInteractor asks can_interact for the local player just before it reads the prompt).
func _local_player() -> Node:
	return _asked if is_instance_valid(_asked) else null
