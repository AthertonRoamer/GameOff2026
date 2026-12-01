extends PlayerInput

## A player's input played by the film's director instead of the keyboard and mouse: it is gathered into the same synced input every tick, so the player
## moves, aims, runs, shoots and reloads exactly as a real one does. Not part of the game (tools/film).

var want_move : Vector2 = Vector2.ZERO
var want_aim : Vector2 = Vector2.ZERO #a world position
var want_use : bool = false
var want_run : bool = false
var want_sneak : bool = false
var want_flashlight : bool = true
var _press_holster : bool = false
var _press_reload : bool = false
var _press_slot : int = -1


func press_holster() -> void:
	_press_holster = true


func press_reload() -> void:
	_press_reload = true


func press_slot(slot : int) -> void:
	_press_slot = slot


func _gather() -> void:
	movement = want_move.limit_length(1.0)
	aim = want_aim
	use_item = want_use
	run = want_run
	sneak = want_sneak
	holster = _press_holster
	reload = _press_reload
	slot_select = _press_slot
	slot_delta = 0
	_press_holster = false
	_press_reload = false
	_press_slot = -1
	interacting = at_console
	view_lag = 0
	flashlight_on = want_flashlight
