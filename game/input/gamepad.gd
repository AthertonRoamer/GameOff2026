extends Node

## Gamepad support (an autoload: Gamepad). The keyboard and mouse keep working as they always have; this adds a controller beside them.
##
##   In play:   left stick move · right stick aim (released: the aim stays, or follows the walk) · RT use the item (shoot) · LT or L3 run · B sneak
##              A use (hold on a generator) · X reload · Y flashlight · LB / RB previous / next item · d-pad: up night vision, down holster,
##              left drop, right make medicine · View the map · Start the menu · R3 ping where you aim
##   On a map screen (the door console, the map, the vents): the left stick moves a cursor · A click · X right click (a camera) · R3 ping
##              right stick pan · LT / RT zoom out / in · B close
##   In menus:  the d-pad or left stick moves between buttons · A press · B back (presses the screen's "Back" button)
##   Text boxes (the name, the Game ID, the ping's label, the chat): A on one opens an on-screen keyboard (PadKeyboard). The chat is started from the
##              Start menu's "Chat" button.
##
## Which one is in use is whichever was touched last (`using_pad`, `device_changed`): the mouse cursor hides in play while the pad is used, a reticle shows
## the aim instead, and the key hints draw the pad's buttons (ShiftUI.key_cap asks glyph_for). The bindings are added to the project's input actions here,
## at start, so project.godot keeps only the keyboard's. A map screen joins the group "pad_pointer" to get the cursor (it must have a FacilityMapView `map`);
## an overlay menu in play (the escape menu) joins "pad_menu" so its buttons get the focus.

signal device_changed(using_pad : bool)

const POINTER_GROUP : StringName = &"pad_pointer"
const MENU_GROUP : StringName = &"pad_menu"
const INPUT_GROUP : StringName = &"player_inputs" #every PlayerInput; the local one is the one that is active (or look_only)

const DEADZONE : float = 0.18 #radial, on both sticks
const AIM_REACH : float = 190.0 #px from the player to the aim point (the reticle): always the same, so it circles the player and never wanders off
const AIM_PUSH : float = 0.35 #the right stick must be pushed this far (past the deadzone, 0 to 1) to turn the aim: a stick drifting back to the middle does not
const AIM_TURN_RATE : float = 22.0 #how quickly the aim swings to the stick (1/s): quick, but smooth
const WALK_TURN_RATE : float = 5.0 #with the right stick let go a while, how quickly the aim drifts round to the way the player walks
const WALK_TURN_AFTER : float = 1.5 #seconds after the right stick is let go before the aim follows the walk
const CURSOR_SPEED : float = 820.0 #UI px per second, stick pushed all the way (the push is squared: small pushes are slow and exact)
const PAN_SPEED : float = 900.0 #map px per second with the right stick
const ZOOM_RATE : float = 1.6 #the map zooms by e^(this) per second with a trigger held

## The project's actions and the controller inputs added to them. An entry is a button (JoyButton) or [axis, direction].
const BINDINGS : Dictionary = {
	"player_up": [[JOY_AXIS_LEFT_Y, -1.0]],
	"player_down": [[JOY_AXIS_LEFT_Y, 1.0]],
	"player_left": [[JOY_AXIS_LEFT_X, -1.0]],
	"player_right": [[JOY_AXIS_LEFT_X, 1.0]],
	"player_use_active_item": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	"player_run": [[JOY_AXIS_TRIGGER_LEFT, 1.0], JOY_BUTTON_LEFT_STICK],
	"player_sneak": [JOY_BUTTON_B],
	"player_interact": [JOY_BUTTON_A],
	"player_reload": [JOY_BUTTON_X],
	"player_flashlight": [JOY_BUTTON_Y],
	"inventory_scroll_up": [JOY_BUTTON_LEFT_SHOULDER],
	"inventory_scroll_down": [JOY_BUTTON_RIGHT_SHOULDER],
	"player_holster": [JOY_BUTTON_DPAD_DOWN],
	"item_night_vision": [JOY_BUTTON_DPAD_UP],
	"player_drop": [JOY_BUTTON_DPAD_LEFT],
	"player_make_medicine": [JOY_BUTTON_DPAD_RIGHT],
	"player_map": [JOY_BUTTON_BACK],
	#Godot's own UI actions have the d-pad and the stick for moving between buttons, but nothing on the pad to press one or to go back
	"ui_accept": [JOY_BUTTON_A],
	"ui_cancel": [JOY_BUTTON_B],
}

## The keys as the hints name them, and the pad's button for each (see ShiftUI.pad_glyph for how each is drawn).
const GLYPHS : Dictionary = {
	"E": "A", "F": "Y", "R": "X", "H": "DPAD_DOWN", "N": "DPAD_UP", "G": "DPAD_LEFT", "Q": "DPAD_RIGHT",
	"Shift": "LT", "Ctrl": "B", "Click": "RT", "Right Click": "X", "Middle Click": "R3", "Caps Lock": "VIEW", "Esc": "B", "Enter": "",
	"1": "LB", "2": "RB", "3": "LB", "4": "RB",
}

var using_pad : bool = false
var device : int = 0 #the pad last used
var _aim_dir : Vector2 = Vector2.RIGHT
var _aim_idle : float = 0.0
var _cursor : Vector2 = Vector2.ZERO
var _cursor_on : bool = false
var _warped_to : Vector2 = Vector2(-1.0e9, -1.0e9)
var _held : Dictionary = {} #JoyButton -> the MouseButton it pushed, so the release goes to the same one
var _pushing : bool = false #an event this pushed is on its way through: it is not the player touching the mouse or the keyboard
var _focus_check : float = 0.0
var _mouse_mode : int = -1
var _reticle : Control
var _axes : Dictionary = {} #JoyAxis -> its value, from the pad's motion events (the last pad used)
var keyboard : PadKeyboard


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bind()
	var layer : CanvasLayer = CanvasLayer.new()
	layer.layer = 99
	add_child(layer)
	_reticle = Control.new()
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reticle.draw.connect(_draw_reticle)
	_reticle.visible = false
	layer.add_child(_reticle)
	keyboard = PadKeyboard.new()
	keyboard.name = "PadKeyboard"
	layer.add_child(keyboard)
	keyboard.cancelled.connect(func(line : LineEdit) -> void:
		if is_instance_valid(line) and line.has_focus():
			_push_key(KEY_ESCAPE)) #(the chat stops typing, the ping box closes)
	Input.joy_connection_changed.connect(func(_device : int, connected : bool) -> void:
		if not connected and Input.get_connected_joypads().is_empty():
			_set_pad(false))


func _bind() -> void:
	for action : String in BINDINGS:
		if not InputMap.has_action(action):
			continue
		for entry : Variant in BINDINGS[action]:
			var event : InputEvent
			if entry is Array:
				var motion : InputEventJoypadMotion = InputEventJoypadMotion.new()
				motion.axis = entry[0]
				motion.axis_value = entry[1]
				event = motion
			else:
				var button : InputEventJoypadButton = InputEventJoypadButton.new()
				button.button_index = entry
				event = button
			event.device = -1 #any pad
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)


# ------------------------------------------------------------------ which device
func _input(event : InputEvent) -> void:
	if _pushing:
		return
	if event is InputEventJoypadButton:
		device = event.device
		if event.pressed:
			_set_pad(true)
		if keyboard.is_open(): #typing: every button is the keyboard's
			keyboard.pad_event(event)
			get_viewport().set_input_as_handled()
			return
		_pad_button(event as InputEventJoypadButton)
	elif event is InputEventJoypadMotion:
		var motion : InputEventJoypadMotion = event
		if absf(motion.axis_value) > 0.4:
			if motion.device != device:
				_axes.clear()
			device = motion.device
			_set_pad(true)
		if motion.device == device:
			_axes[motion.axis] = motion.axis_value
		if keyboard.is_open():
			keyboard.pad_event(event)
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed:
		_set_pad(false)
	elif event is InputEventMouseButton and event.pressed:
		_set_pad(false)
	elif event is InputEventMouseMotion:
		var motion : InputEventMouseMotion = event
		if motion.position.distance_to(_warped_to) > 3.0 and motion.relative.length() > 3.0: #(not the warp of the pad's own cursor)
			_set_pad(false)


func _set_pad(on : bool) -> void:
	if on == using_pad:
		return
	using_pad = on
	_cursor_on = false
	if on:
		var input : Node = local_input()
		if input != null:
			var from : Vector2 = (input.get_parent() as Node2D).global_position
			if input.aim != Vector2.ZERO and input.aim.distance_to(from) > 1.0:
				_aim_dir = (input.aim - from).normalized()
	else:
		_release_held()
		keyboard.close() #(the box keeps the focus: the typing carries on from the real keyboard)
		var owner : Control = get_viewport().gui_get_focus_owner()
		if owner is BaseButton: #(the pad's focus ring is not wanted under the mouse)
			owner.release_focus()
	device_changed.emit(on)


# ------------------------------------------------------------------ every frame
func _process(delta : float) -> void:
	var pointer : Control = pointer_screen()
	var input : Node = local_input()
	var playing : bool = input != null and (input.active or input.look_only) and not input.typing
	var mode : int = Input.MOUSE_MODE_VISIBLE if wants_cursor() else Input.MOUSE_MODE_HIDDEN
	if mode != _mouse_mode:
		_mouse_mode = mode
		Input.mouse_mode = mode
	if not using_pad:
		_reticle.visible = false
		return
	_update_aim(delta)
	if keyboard.is_open():
		_reticle.visible = false
		return
	if pointer != null:
		_drive_pointer(pointer, delta)
	else:
		_cursor_on = false
		_release_held()
	_reticle.visible = pointer == null and playing
	if _reticle.visible:
		_reticle.queue_redraw()
	_focus_check -= delta
	if _focus_check <= 0.0:
		_focus_check = 0.2
		_keep_focus(pointer, playing)


## Whether the mouse cursor should show: with the mouse, or on a map screen (where the pad drives it). In play with the pad, the reticle shows instead.
func wants_cursor() -> bool:
	return not using_pad or pointer_screen() != null


## A stick, past the deadzone, scaled so the deadzone's edge is zero and full tilt is one.
func stick(axis_x : JoyAxis, axis_y : JoyAxis) -> Vector2:
	var v : Vector2 = Vector2(axis(axis_x), axis(axis_y))
	var m : float = v.length()
	if m < DEADZONE:
		return Vector2.ZERO
	return v / m * clampf((m - DEADZONE) / (1.0 - DEADZONE), 0.0, 1.0)


## One axis of the pad last used, -1 to 1 (a trigger 0 to 1), as its motion events last said.
func axis(which : JoyAxis) -> float:
	return _axes.get(which, 0.0)


func _update_aim(delta : float) -> void:
	var right : Vector2 = stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	if right.length() >= AIM_PUSH:
		_aim_idle = 0.0
		_aim_dir = _turn(_aim_dir, right.normalized(), AIM_TURN_RATE * delta)
		return
	if right != Vector2.ZERO: #barely pushed (or on its way back to the middle): the aim holds still
		_aim_idle = 0.0
		return
	_aim_idle += delta
	var left : Vector2 = stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	if _aim_idle > WALK_TURN_AFTER and left.length() > 0.35: #nobody aiming: look where you walk, as the flashlight would
		_aim_dir = _turn(_aim_dir, left.normalized(), WALK_TURN_RATE * delta)


func _turn(from : Vector2, to : Vector2, amount : float) -> Vector2:
	return Vector2.from_angle(lerp_angle(from.angle(), to.angle(), 1.0 - exp(-amount)))


## Where a player standing at `origin` aims with the pad (PlayerInput asks each tick).
func aim_from(origin : Vector2) -> Vector2:
	return origin + _aim_dir * AIM_REACH


## Where the pointer is on the screen, in the viewport's coordinates: the pad's reticle or cursor while the pad is used, else the mouse.
func pointer_position() -> Vector2:
	if not using_pad:
		return get_viewport().get_mouse_position()
	if _cursor_on:
		return _cursor
	var input : Node = local_input()
	if input == null:
		return get_viewport().get_visible_rect().size / 2.0
	#from where the player is drawn now (not the aim the last tick sent): the reticle moves with the player and the camera, without jitter
	return get_viewport().get_canvas_transform() * aim_from((input.get_parent() as Node2D).global_position)


## The pad's button for a key as the hints name it ("E", "Shift", "Click"), or "" for none. Only while the pad is used.
func glyph_for(key : String) -> String:
	return GLYPHS.get(key, "") if using_pad else ""


func local_input() -> Node:
	for input : Node in get_tree().get_nodes_in_group(INPUT_GROUP):
		if input.active or input.look_only:
			return input
	return null


func pointer_screen() -> Control:
	for node : Node in get_tree().get_nodes_in_group(POINTER_GROUP):
		if node is Control and _shown(node as Control):
			return node
	return null


## Showing: visible all the way up, the CanvasLayers it is on included (the spawn map hides by hiding its layer).
func _shown(item : CanvasItem) -> bool:
	if not item.is_visible_in_tree():
		return false
	var up : Node = item.get_parent()
	while up != null:
		if up is CanvasLayer and not (up as CanvasLayer).visible:
			return false
		up = up.get_parent()
	return true


# ------------------------------------------------------------------ the cursor on a map screen
func _drive_pointer(screen : Control, delta : float) -> void:
	var area : Vector2 = get_viewport().get_visible_rect().size
	if not _cursor_on:
		_cursor_on = true
		_cursor = get_viewport().get_mouse_position()
		if not Rect2(Vector2.ZERO, area).has_point(_cursor):
			_cursor = area / 2.0
		_warp()
	var left : Vector2 = stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	if left != Vector2.ZERO:
		_cursor = (_cursor + left.normalized() * left.length() * left.length() * CURSOR_SPEED * delta).clamp(Vector2.ZERO, area)
		_warp()
	var map : Control = screen if screen.has_method("zoom_at") else screen.get("map") #(a screen with a FacilityMapView `map`, or the map itself)
	if map == null or not map.is_visible_in_tree():
		return
	var right : Vector2 = stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	if right != Vector2.ZERO:
		map.scroll_by(right * PAN_SPEED * delta)
	var zoom : float = axis(JOY_AXIS_TRIGGER_RIGHT) - axis(JOY_AXIS_TRIGGER_LEFT)
	if absf(zoom) > 0.1:
		var local : Vector2 = map.get_global_transform_with_canvas().affine_inverse() * _cursor
		if not Rect2(Vector2.ZERO, map.size).has_point(local):
			local = map.size / 2.0
		map.zoom_at(local, exp(zoom * ZOOM_RATE * delta))


func _warp() -> void:
	_warped_to = _cursor
	get_viewport().warp_mouse(_cursor)


## A pad button turned into the mouse button or key it stands for: on a map screen A, X and R3 click where the cursor is and B is Esc; in play R3 pings
## where the player aims (a middle click there, as PingControl takes it).
func _pad_button(event : InputEventJoypadButton) -> void:
	var on_screen : bool = pointer_screen() != null
	var mouse : int = -1
	match event.button_index:
		JOY_BUTTON_A:
			var box : LineEdit = _focused_text_box()
			if box != null: #a text box with the focus: A types in it, on the keyboard on the screen
				if event.pressed:
					open_keyboard(box)
				get_viewport().set_input_as_handled()
				return
			mouse = MOUSE_BUTTON_LEFT if on_screen else -1
		JOY_BUTTON_X:
			mouse = MOUSE_BUTTON_RIGHT if on_screen else -1
		JOY_BUTTON_RIGHT_STICK:
			var input : Node = local_input()
			mouse = MOUSE_BUTTON_MIDDLE if on_screen or (input != null and input.active and not input.typing) or _ping_box_open() else -1
		JOY_BUTTON_B:
			if event.pressed and (on_screen or _ping_box_open()):
				_push_key(KEY_ESCAPE)
				get_viewport().set_input_as_handled()
			elif event.pressed and _menu_back():
				get_viewport().set_input_as_handled()
			return
	if event.pressed and mouse >= 0:
		_held[event.button_index] = mouse
		_push_mouse.call_deferred(mouse, true, pointer_position())
	elif not event.pressed and _held.has(event.button_index):
		_push_mouse.call_deferred(_held[event.button_index], false, pointer_position())
		_held.erase(event.button_index)


## Opens the keyboard on the screen to type into a text box (it takes the focus if it has not got it). The chat calls this when started from the pad.
func open_keyboard(box : LineEdit) -> void:
	if box == null or not box.editable or not box.is_visible_in_tree():
		return
	_release_held()
	keyboard.open(box)


func _focused_text_box() -> LineEdit:
	var owner : Control = get_viewport().gui_get_focus_owner()
	if owner is LineEdit and (owner as LineEdit).editable and owner.is_visible_in_tree():
		return owner
	return null


## B out of play: the "Back" button on the screen, if there is one, as if pressed. Not in play (B is sneak), nor with a map screen or a menu over the game up.
func _menu_back() -> bool:
	if pointer_screen() != null or _ping_box_open() or _overlay() != null or not get_viewport().get_embedded_subwindows().is_empty(): #(B closes a list that is open)
		return false
	var input : Node = local_input()
	if input != null and input.active and not input.typing:
		return false
	var back : BaseButton = _first_button(get_tree().root, "back") as BaseButton
	if back == null:
		return false
	back.grab_focus()
	back.pressed.emit()
	return true


func _ping_box_open() -> bool:
	var ping : Node = get_tree().get_first_node_in_group(&"ping_control")
	return ping != null and ping.is_open()


func _release_held() -> void:
	for button : int in _held:
		_push_mouse.call_deferred(_held[button], false, pointer_position())
	_held.clear()


func _push_mouse(button : int, pressed : bool, at : Vector2) -> void:
	var event : InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = at
	event.global_position = at
	event.button_mask = (1 << (button - 1)) if pressed else 0
	_pushing = true
	get_viewport().push_input(event, true)
	_pushing = false


func _push_key(key : Key) -> void:
	for pressed : bool in [true, false]:
		var event : InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		_pushing = true
		get_viewport().push_input(event)
		_pushing = false


# ------------------------------------------------------------------ menus
## Out of play, something must have the focus for the d-pad to move it: the first button showing, or the first in an overlay menu. In play the buttons
## let it go, so A is "use" and not a press of whatever button was last focused.
func _keep_focus(pointer : Control, playing : bool) -> void:
	if pointer != null:
		return
	var overlay : Node = _overlay()
	var owner : Control = get_viewport().gui_get_focus_owner()
	if playing and overlay == null:
		if owner is BaseButton:
			owner.release_focus()
		return
	if owner != null and owner.is_visible_in_tree() and (overlay == null or overlay.is_ancestor_of(owner)):
		return
	var first : Control = _first_button(overlay if overlay != null else get_tree().root)
	if first != null:
		first.grab_focus()


## The menu showing over the game (the escape menu), or null.
func _overlay() -> CanvasItem:
	for node : Node in get_tree().get_nodes_in_group(MENU_GROUP):
		if node is CanvasItem and (node as CanvasItem).is_visible_in_tree():
			return node
	return null


## The first button showing that can be pressed, under `node`; with `text`, the first whose words are that (any case).
func _first_button(node : Node, text : String = "") -> Control:
	if node is CanvasLayer and not (node as CanvasLayer).visible:
		return null
	if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
		return null
	if node is BaseButton and not (node as BaseButton).disabled and (node as Control).focus_mode != Control.FOCUS_NONE:
		if text == "" or (node is Button and (node as Button).text.strip_edges().to_lower() == text):
			return node
	for child : Node in node.get_children():
		var found : Control = _first_button(child, text)
		if found != null:
			return found
	return null


# ------------------------------------------------------------------ the reticle
func _draw_reticle() -> void:
	var at : Vector2 = pointer_position()
	var ink : Color = Color(0.0, 0.0, 0.0, 0.55)
	var light : Color = Color(Palette.TEXT, 0.85)
	_reticle.draw_arc(at, 9.0, 0.0, TAU, 28, ink, 3.5)
	_reticle.draw_arc(at, 9.0, 0.0, TAU, 28, light, 1.5)
	_reticle.draw_circle(at, 2.2, ink)
	_reticle.draw_circle(at, 1.4, light)
