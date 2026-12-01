extends CanvasLayer

##Opens/closes on the ui_cancel action (Escape by default), or a pad's Start, and lets the player quit the game. A pad's B (also ui_cancel) only closes it:
##in play B is sneak. While the chat is up it also has a button to chat on each channel the player writes in: a pad has no Enter, so this is how it chats.

@onready var panel : Control = $Panel
@onready var buttons : VBoxContainer = $Panel/CenterContainer/Buttons

var _chat_buttons : Array[Button] = []


func _ready() -> void:
	panel.visible = false
	panel.add_to_group(Gamepad.MENU_GROUP) #(a pad's focus goes to its buttons while it is open)
	panel.visibility_changed.connect(func() -> void:
		if panel.visible:
			_refresh_chat_buttons())


func _unhandled_input(event : InputEvent) -> void:
	var pad_button : int = (event as InputEventJoypadButton).button_index if event is InputEventJoypadButton and event.pressed else -1
	if pad_button == JOY_BUTTON_START or (event.is_action_pressed("ui_cancel") and (pad_button != JOY_BUTTON_B or panel.visible)):
		panel.visible = not panel.visible
		get_viewport().set_input_as_handled()


func _refresh_chat_buttons() -> void:
	for button : Button in _chat_buttons:
		button.queue_free()
	_chat_buttons.clear()
	var chat : Node = get_tree().get_first_node_in_group(&"chat_window")
	if chat == null or not chat.can_type():
		return
	var channels : Array[int] = chat.channels()
	for channel : int in channels:
		var button : Button = Button.new()
		button.text = "Chat" if channels.size() == 1 else "Chat to %s" % ChatRules.channel_name(channel).to_lower()
		button.pressed.connect(_on_chat_pressed.bind(channel))
		buttons.add_child(button)
		buttons.move_child(button, _chat_buttons.size())
		_chat_buttons.append(button)


func _on_chat_pressed(channel : int) -> void:
	panel.visible = false
	var chat : Node = get_tree().get_first_node_in_group(&"chat_window")
	if chat != null:
		chat.switch_to(channel)
		chat.start_typing()


func _on_quit_button_pressed() -> void:
	var game : Node = get_parent()
	if game.get_parent().lobby.has_authority:
		game.get_parent().lobby.trigger_request_end_game()
	else:
		Main.mode.leave_lobby()
