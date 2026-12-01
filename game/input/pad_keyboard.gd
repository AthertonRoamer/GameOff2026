class_name PadKeyboard
extends Control

## An on-screen keyboard for typing with a controller, into a LineEdit that keeps the focus the whole time (so the chat still counts as being typed in and
## the player stands still). Gamepad opens it: A on a focused text box (the name, the Game ID, the ping's label), or the chat started from the pad.
##
##   d-pad / left stick: move · A: type the key · B: delete (with nothing left to delete: cancel) · Y: space · X: shift · LB / RB: move the caret
##   START: done (the box's text is submitted, as Enter would) · VIEW: cancel
##
## Gamepad hands it every pad event while it is open (pad_event), so nothing else sees them. Touching the keyboard or the mouse closes it: the box still
## has the focus, so the typing just carries on from the real keyboard.

signal closed
signal cancelled(line : LineEdit)

const KEY_SIZE : Vector2 = Vector2(42.0, 38.0)
const GAP : float = 5.0
const PAD : float = 14.0
const PREVIEW_HEIGHT : float = 40.0
const HINT_HEIGHT : float = 34.0
const ROWS : Array[String] = ["1234567890", "qwertyuiop", "asdfghjkl-", "zxcvbnm_.?"]
## The last row: each key's name and how many columns wide it is (ten in all).
const SPECIAL : Array = [["SHIFT", 2], ["SPACE", 4], ["DELETE", 2], ["PASTE", 1], ["DONE", 1]]
const COLUMNS : int = 10
const REPEAT_AFTER : float = 0.38
const REPEAT_EVERY : float = 0.085

var target : LineEdit
var shift : bool = false
var _col : int = 0
var _row : int = 1
var _dirs : Dictionary = {} #JoyButton (the d-pad) -> held
var _stick : Vector2 = Vector2.ZERO
var _held_dir : Vector2i = Vector2i.ZERO
var _repeat : float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	set_process(false)


func is_open() -> bool:
	return visible and is_instance_valid(target)


func open(line : LineEdit) -> void:
	target = line
	_col = 0
	_row = 1
	shift = false
	_dirs.clear()
	_stick = Vector2.ZERO
	_held_dir = Vector2i.ZERO
	if not line.has_focus():
		line.grab_focus()
	line.caret_column = line.text.length()
	visible = true
	set_process(true)
	queue_redraw()


func close() -> void:
	if not visible:
		return
	visible = false
	set_process(false)
	target = null
	closed.emit()


## The key under the cursor: a character, or one of SPECIAL's names.
func current_key() -> String:
	if _row < ROWS.size():
		var letter : String = ROWS[_row][_col]
		return letter.to_upper() if shift else letter
	return SPECIAL[_special_at(_col)][0]


func _special_at(col : int) -> int:
	var start : int = 0
	for i in SPECIAL.size():
		start += SPECIAL[i][1]
		if col < start:
			return i
	return SPECIAL.size() - 1


func _special_start(index : int) -> int:
	var start : int = 0
	for i in index:
		start += SPECIAL[i][1]
	return start


# ------------------------------------------------------------------ input
## A pad event, while open. Every one is the keyboard's.
func pad_event(event : InputEvent) -> void:
	if event is InputEventJoypadMotion:
		var motion : InputEventJoypadMotion = event
		if motion.axis == JOY_AXIS_LEFT_X:
			_stick.x = motion.axis_value
		elif motion.axis == JOY_AXIS_LEFT_Y:
			_stick.y = motion.axis_value
		_steer()
		return
	if not event is InputEventJoypadButton:
		return
	var button : InputEventJoypadButton = event
	if button.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		_dirs[button.button_index] = button.pressed
		_steer()
		return
	if not button.pressed:
		return
	match button.button_index:
		JOY_BUTTON_A:
			press(current_key())
		JOY_BUTTON_B:
			if target.text.is_empty():
				cancel()
			else:
				press("DELETE")
		JOY_BUTTON_Y:
			press("SPACE")
		JOY_BUTTON_X:
			press("SHIFT")
		JOY_BUTTON_LEFT_SHOULDER:
			target.caret_column = maxi(target.caret_column - 1, 0)
		JOY_BUTTON_RIGHT_SHOULDER:
			target.caret_column = mini(target.caret_column + 1, target.text.length())
		JOY_BUTTON_START:
			press("DONE")
		JOY_BUTTON_BACK:
			cancel()
	queue_redraw()


## What a key does: a character is typed at the caret, the rest do as they say.
func press(key : String) -> void:
	if not is_open():
		return
	match key:
		"SHIFT":
			shift = not shift
		"SPACE":
			_type(" ")
		"DELETE":
			var at : int = target.caret_column
			if at > 0:
				target.delete_text(at - 1, at)
				target.caret_column = at - 1
		"PASTE":
			_type(DisplayServer.clipboard_get().replace("\r", "").replace("\n", " ").strip_edges())
		"DONE":
			var line : LineEdit = target
			close()
			line.text_submitted.emit(line.text)
			if line.is_inside_tree() and line.has_focus(): #a menu's box (the chat and the ping let go of it themselves): on to the next thing, the button
				var next : Control = line.find_next_valid_focus()
				if next != null and next != line:
					next.grab_focus()
		_:
			_type(key)
	queue_redraw()


## Closes without submitting. Gamepad passes it on as Esc to the box (the chat stops typing, the ping box drops its ping); a menu's box keeps what is in it.
func cancel() -> void:
	var line : LineEdit = target
	close()
	cancelled.emit(line)


func _type(text : String) -> void:
	if text.is_empty() or not target.editable:
		return
	if target.max_length > 0:
		text = text.left(maxi(target.max_length - target.text.length(), 0))
	if text.is_empty():
		return
	target.insert_text_at_caret(text)


func _steer() -> void:
	var dir : Vector2i = Vector2i.ZERO
	if _dirs.get(JOY_BUTTON_DPAD_LEFT, false): dir.x -= 1
	if _dirs.get(JOY_BUTTON_DPAD_RIGHT, false): dir.x += 1
	if _dirs.get(JOY_BUTTON_DPAD_UP, false): dir.y -= 1
	if _dirs.get(JOY_BUTTON_DPAD_DOWN, false): dir.y += 1
	if dir == Vector2i.ZERO and _stick.length() > 0.5: #the stick: its main way only
		if absf(_stick.x) > absf(_stick.y):
			dir.x = int(signf(_stick.x))
		else:
			dir.y = int(signf(_stick.y))
	if dir == _held_dir:
		return
	_held_dir = dir
	if dir != Vector2i.ZERO:
		move(dir)
		_repeat = REPEAT_AFTER


func _process(delta : float) -> void:
	if not is_instance_valid(target) or not target.is_visible_in_tree() or not target.has_focus() or not target.editable:
		close() #the box went away (the match started, the player died) or something else took the focus
		return
	if _held_dir != Vector2i.ZERO:
		_repeat -= delta
		if _repeat <= 0.0:
			_repeat = REPEAT_EVERY
			move(_held_dir)


## Moves the cursor one key that way, round the edges.
func move(dir : Vector2i) -> void:
	var rows : int = ROWS.size() + 1
	if dir.y != 0:
		_row = posmod(_row + dir.y, rows)
	if dir.x != 0:
		if _row < ROWS.size():
			_col = posmod(_col + dir.x, COLUMNS)
		else:
			_col = _special_start(posmod(_special_at(_col) + dir.x, SPECIAL.size()))
	queue_redraw()


# ------------------------------------------------------------------ drawing
func _board_rect() -> Rect2:
	var width : float = COLUMNS * KEY_SIZE.x + (COLUMNS - 1) * GAP + PAD * 2.0
	var height : float = PREVIEW_HEIGHT + (ROWS.size() + 1) * (KEY_SIZE.y + GAP) + HINT_HEIGHT + PAD * 2.0
	var area : Vector2 = get_viewport_rect().size
	return Rect2(Vector2((area.x - width) / 2.0, area.y - height - 18.0), Vector2(width, height))


func _key_rect(board : Rect2, col : int, row : int, span : int = 1) -> Rect2:
	var at : Vector2 = board.position + Vector2(PAD + col * (KEY_SIZE.x + GAP), PAD + PREVIEW_HEIGHT + row * (KEY_SIZE.y + GAP))
	return Rect2(at, Vector2(span * KEY_SIZE.x + (span - 1) * GAP, KEY_SIZE.y))


func _draw() -> void:
	if not is_open():
		return
	var font : Font = ShiftUI.title_font()
	var board : Rect2 = _board_rect()
	draw_rect(board.grow(2.0), ShiftStyle.INK)
	draw_rect(board, Palette.PANEL)
	draw_rect(Rect2(board.position, Vector2(board.size.x, 3.0)), Palette.BACKUP)
	#what is typed so far, with the caret
	var field : Rect2 = Rect2(board.position + Vector2(PAD, PAD - 2.0), Vector2(board.size.x - PAD * 2.0, PREVIEW_HEIGHT - 10.0))
	draw_rect(field, Palette.VOID)
	draw_rect(field, Palette.PANEL_LINE, false, 1.0)
	var text : String = target.text
	var shown : String = text if not target.secret else target.secret_character.repeat(text.length())
	var caret : int = clampi(target.caret_column, 0, shown.length())
	var before : String = shown.left(caret)
	var base : Vector2 = field.position + Vector2(10.0, field.size.y / 2.0 + 6.0)
	var room : float = field.size.x - 20.0
	var lead : float = font.get_string_size(before, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var shift_x : float = minf(0.0, room - lead - 4.0) #a long line scrolls so the caret stays in view
	if shown.is_empty():
		draw_string(font, base, target.placeholder_text, HORIZONTAL_ALIGNMENT_LEFT, room, 17, Color(Palette.MUTED, 0.6))
	else:
		draw_string(font, base + Vector2(shift_x, 0.0), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.TEXT)
	var caret_x : float = base.x + shift_x + lead + 1.0
	draw_rect(Rect2(caret_x, field.position.y + 6.0, 2.0, field.size.y - 12.0), Palette.BACKUP)
	#the keys
	for row in ROWS.size():
		for col in COLUMNS:
			var letter : String = ROWS[row][col]
			_draw_key(font, _key_rect(board, col, row), letter.to_upper() if shift else letter, row == _row and col == _col, false)
	for i in SPECIAL.size():
		var name_ : String = SPECIAL[i][0]
		var label : String = {"SHIFT": "Shift", "SPACE": "Space", "DELETE": "Delete", "PASTE": "Paste", "DONE": "Done"}[name_]
		_draw_key(font, _key_rect(board, _special_start(i), ROWS.size(), SPECIAL[i][1]), label, _row == ROWS.size() and _special_at(_col) == i, name_ == "SHIFT" and shift)
	#the pad's shortcuts
	var y : float = board.end.y - PAD - HINT_HEIGHT / 2.0 + 4.0
	var x : float = board.position.x + PAD + 4.0
	for entry : Array in [["A", "type"], ["B", "delete"], ["Y", "space"], ["X", "shift"], ["MENU", "done"], ["VIEW", "cancel"]]:
		var half : float = 13.0 if entry[0].length() == 1 else (font.get_string_size(entry[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 14.0) / 2.0 #(as pad_glyph sizes it)
		var w : float = ShiftUI.pad_glyph(self, Vector2(x + half, y), entry[0], 12)
		x += w + 6.0
		draw_string(font, Vector2(x, y + 5.0), entry[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.MUTED)
		x += font.get_string_size(entry[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 8.0


func _draw_key(font : Font, rect : Rect2, label : String, lit : bool, on : bool) -> void:
	draw_rect(rect, Color("#2f2e29") if not lit else Palette.BACKUP)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 2.0)), Color("#5c584b") if not lit else Palette.FLASH)
	if on and not lit:
		draw_rect(rect, Color(Palette.BACKUP, 0.8), false, 2.0)
	var size : int = 18 if label.length() == 1 else 14
	draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y / 2.0 + size * 0.36), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, size, Palette.VOID if lit else Palette.TEXT)
