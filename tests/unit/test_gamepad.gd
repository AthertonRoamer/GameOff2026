extends Node

# Offline test of the gamepad support (game/input/gamepad.gd), with pad events made up and fed in as a pad would send them. Run as a scene so the
# Gamepad autoload exists:
#   Godot_console.exe --headless --path . res://tests/unit/test_gamepad.tscn

var failures : int = 0
var _clicks : Array = []


func check(condition : bool, what : String) -> void:
	if condition:
		print("  ok   " + what)
	else:
		print("  FAIL " + what)
		failures += 1


func _ready() -> void:
	await _frames(2)
	var pad : Node = get_node("/root/Gamepad")

	# the bindings: the pad's buttons are on the project's actions, beside the keys
	check(_has_button("player_interact", JOY_BUTTON_A) and _has_button("player_reload", JOY_BUTTON_X) and _has_button("player_flashlight", JOY_BUTTON_Y), "A, X and Y are use, reload and flashlight")
	check(_has_axis("player_use_active_item", JOY_AXIS_TRIGGER_RIGHT) and _has_axis("player_run", JOY_AXIS_TRIGGER_LEFT), "RT uses the item, LT runs")
	check(_has_axis("player_left", JOY_AXIS_LEFT_X) and _has_axis("player_up", JOY_AXIS_LEFT_Y), "the left stick moves")
	check(InputMap.action_get_events("player_interact").size() >= 2, "the key E is still on use, next to A")

	# the device in use follows the last one touched
	check(not pad.using_pad and pad.glyph_for("E") == "", "at the start the keyboard is in use and the hints are keys")
	_button(JOY_BUTTON_A, true)
	_button(JOY_BUTTON_A, false)
	await _frames(2)
	check(pad.using_pad, "a pad button switches to the pad")
	check(pad.glyph_for("E") == "A" and pad.glyph_for("Click") == "RT" and pad.glyph_for("Caps Lock") == "VIEW", "the hints name the pad's buttons")
	check(not pad.wants_cursor(), "the mouse cursor hides while the pad is in use")

	# aiming with the right stick: the aim swings round to it, further out the further it is pushed
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_axis(JOY_AXIS_RIGHT_Y, 1.0)
	await _frames(30)
	var aim : Vector2 = pad.aim_from(Vector2(100, 100)) - Vector2(100, 100)
	check(aim.normalized().dot(Vector2.DOWN) > 0.99, "the right stick down aims down (%s)" % aim)
	check(absf(aim.length() - pad.AIM_REACH) < 1.0, "the aim is always the same distance out (%.0f px)" % aim.length())
	_axis(JOY_AXIS_RIGHT_Y, 0.08) #inside the deadzone: let go
	await _frames(10)
	check((pad.aim_from(Vector2.ZERO) as Vector2).normalized().dot(Vector2.DOWN) > 0.99, "let go, the aim stays where it was")
	_axis(JOY_AXIS_RIGHT_X, -0.5)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _frames(30)
	aim = pad.aim_from(Vector2.ZERO)
	check(aim.normalized().dot(Vector2.LEFT) > 0.99, "half pushed left: aims left (%s)" % aim)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _frames(2)
	check(pad.stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y) == Vector2.ZERO, "a stick at rest reads zero")

	# a map screen: the left stick moves a cursor, A clicks where it is
	var screen : Control = Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	screen.gui_input.connect(func(event : InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_clicks.append([(event as InputEventMouseButton).button_index, (event as InputEventMouseButton).position]))
	var layer : CanvasLayer = CanvasLayer.new()
	add_child(layer)
	layer.add_child(screen)
	screen.add_to_group(pad.POINTER_GROUP)
	await _frames(3)
	check(pad.wants_cursor(), "on a map screen the cursor shows")
	var before : Vector2 = pad.pointer_position()
	_axis(JOY_AXIS_LEFT_X, 1.0)
	await _frames(20)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await _frames(2)
	var after : Vector2 = pad.pointer_position()
	check(after.x > before.x + 20.0 and absf(after.y - before.y) < 1.0, "the left stick moves the cursor right (%s to %s)" % [before, after])
	_button(JOY_BUTTON_A, true)
	_button(JOY_BUTTON_A, false)
	await _frames(3)
	check(_clicks.size() == 1 and _clicks[0][0] == MOUSE_BUTTON_LEFT and (_clicks[0][1] as Vector2).distance_to(after) < 2.0, "A is a left click at the cursor (%s)" % [_clicks])
	_button(JOY_BUTTON_X, true)
	_button(JOY_BUTTON_X, false)
	await _frames(3)
	check(_clicks.size() == 2 and _clicks[1][0] == MOUSE_BUTTON_RIGHT, "X is a right click")
	screen.visible = false
	await _frames(3)
	check(not pad.wants_cursor(), "the screen closed, the cursor hides again")
	layer.visible = false
	screen.visible = true
	await _frames(3)
	check(pad.pointer_screen() == null, "a map on a hidden layer (the spawn map between matches) is not up")
	layer.queue_free()

	# a menu: the first button gets the focus, A presses it, B presses Back
	var menu_layer : CanvasLayer = CanvasLayer.new()
	add_child(menu_layer)
	var menu : VBoxContainer = VBoxContainer.new()
	menu.position = Vector2(100, 100)
	menu.custom_minimum_size = Vector2(240, 0)
	menu_layer.add_child(menu)
	var name_box : LineEdit = LineEdit.new()
	name_box.text = "Player"
	menu.add_child(name_box)
	var host : Button = Button.new()
	host.text = "Host"
	menu.add_child(host)
	var option : OptionButton = OptionButton.new()
	option.add_item("Facility")
	option.add_item("Wings")
	menu.add_child(option)
	var back : Button = Button.new()
	back.text = "Back"
	menu.add_child(back)
	var pressed : Array = []
	host.pressed.connect(func() -> void: pressed.append("host"))
	back.pressed.connect(func() -> void: pressed.append("back"))
	await _seconds(0.35)
	check(host.has_focus(), "a menu: the first button gets the focus")
	await _tap(JOY_BUTTON_A)
	check(pressed == ["host"], "A presses the button with the focus (%s)" % [pressed])
	await _tap(JOY_BUTTON_B)
	check(pressed == ["host", "back"], "B presses Back (%s)" % [pressed])
	host.grab_focus()
	await _tap(JOY_BUTTON_DPAD_DOWN)
	check(option.has_focus(), "the d-pad moves down to the list")
	await _tap(JOY_BUTTON_A)
	check(option.get_popup().visible, "A opens the list")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	check(option.selected == 1 and not option.get_popup().visible, "the d-pad and A pick from it (picked %d)" % option.selected)
	await _tap(JOY_BUTTON_A)
	await _tap(JOY_BUTTON_B)
	check(not option.get_popup().visible and pressed.size() == 2, "B closes the list, and does not go back as well (%s)" % [pressed])

	# a text box: A brings up the keyboard on the screen, which takes the pad until done
	name_box.grab_focus()
	await _frames(1)
	await _tap(JOY_BUTTON_A)
	var keys : PadKeyboard = pad.keyboard
	check(keys.is_open() and keys.target == name_box, "A on a text box opens the keyboard on the screen")
	check(keys.current_key() == "q", "it starts on q (%s)" % keys.current_key())
	for i in 6:
		await _tap(JOY_BUTTON_B)
	check(name_box.text == "", "B deletes (%s)" % name_box.text)
	await _tap(JOY_BUTTON_X)
	await _tap(JOY_BUTTON_A)
	await _tap(JOY_BUTTON_X)
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	await _tap(JOY_BUTTON_A)
	await _tap(JOY_BUTTON_Y)
	await _tap(JOY_BUTTON_DPAD_UP)
	await _tap(JOY_BUTTON_A)
	check(name_box.text == "Qw 2", "X shifts, the d-pad moves, A types, Y is a space (%s)" % name_box.text)
	check(name_box.has_focus() and pressed.size() == 2, "the pad worked the keyboard only, not the menu behind")
	_axis(JOY_AXIS_LEFT_Y, 1.0) #the stick moves on the keys too
	await _frames(2)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _frames(2)
	check(keys.current_key() == "w", "the stick moves on the keys too (%s)" % keys.current_key())
	var submitted : Array = []
	name_box.text_submitted.connect(func(text : String) -> void: submitted.append(text))
	await _tap(JOY_BUTTON_START)
	check(not keys.is_open() and submitted == ["Qw 2"], "Start is done: the text is submitted (%s)" % [submitted])
	check(host.has_focus(), "and the focus goes on to the next thing")
	name_box.grab_focus()
	await _tap(JOY_BUTTON_A)
	await _tap(JOY_BUTTON_A)
	await _tap(JOY_BUTTON_BACK)
	check(not keys.is_open() and name_box.text == "Qw 2q" and name_box.has_focus(), "View cancels, the box keeping its text (%s)" % name_box.text)
	await _tap(JOY_BUTTON_A)
	check(keys.is_open(), "open again")
	menu_layer.queue_free()
	await _frames(3)
	check(not keys.is_open(), "the box gone, the keyboard closes")

	# back to the keyboard
	var key : InputEventKey = InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await _frames(2)
	check(not pad.using_pad and pad.glyph_for("E") == "" and pad.wants_cursor(), "a key switches back to the keyboard and the mouse")

	print("RESULT: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	get_tree().quit()


func _frames(count : int) -> void:
	for i in count:
		await get_tree().process_frame


func _seconds(seconds : float) -> void:
	await get_tree().create_timer(seconds).timeout


## A press and a release, a few frames apart as a hand would.
func _tap(button : JoyButton) -> void:
	_button(button, true)
	await _frames(2)
	_button(button, false)
	await _frames(2)


func _button(button : JoyButton, pressed : bool) -> void:
	var event : InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)


func _axis(which : JoyAxis, value : float) -> void:
	var event : InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.axis = which
	event.axis_value = value
	Input.parse_input_event(event)


func _has_button(action : String, button : JoyButton) -> bool:
	for event : InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == button:
			return true
	return false


func _has_axis(action : String, which : JoyAxis) -> bool:
	for event : InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion and (event as InputEventJoypadMotion).axis == which:
			return true
	return false
