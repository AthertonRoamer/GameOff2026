class_name HudDressing
extends Control

##The hardware the in-match display is mounted in, drawn behind it (and, with `over`, in front of it): the vitals unit round the health and breath gauges,
##the shift clock's window, the target's lit sign, the numbers on the belt's pouches, the minimap's bezel, and the key cap on the prompt.
##It only reads the HUD's own labels and bars, which stay what the game sets; the prompt's and the target's labels are hidden and redrawn here.

@export var hud : CanvasLayer
@export var over : bool = false ## the second one, above the HUD's controls: the slot numbers, the minimap's bezel

var _plate : ShiftStyle = ShiftStyle.make(ShiftStyle.Kind.PLATE)
var _screen : ShiftStyle = ShiftStyle.make(ShiftStyle.Kind.SCREEN)
var _time : float = 0.0
const REDRAWS_PER_SECOND : float = 30.0
var _since_redraw : float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta : float) -> void:
	_time += delta
	if hud != null and not over:
		(hud.get_node("InteractPrompt") as Label).self_modulate.a = 0.0
		(hud.get_node("TargetLabel") as Label).self_modulate.a = 0.0
		(hud.get_node("ClockLabel") as Label).self_modulate.a = 0.0
		(hud.get_node("ShiftEndLabel") as Label).self_modulate.a = 0.0
	#30 redraws a second keep its beat and sweep smooth and its copied labels current, for far less than every frame (most in the web build)
	_since_redraw += delta
	if _since_redraw >= 1.0 / REDRAWS_PER_SECOND:
		_since_redraw = 0.0
		queue_redraw()


func _draw() -> void:
	if hud == null:
		return
	if over:
		_slot_numbers()
		_minimap_bezel()
		return
	_vitals()
	_clock()
	_target()
	_prompt()
	_ammo_window()


func _vitals() -> void:
	var health : ProgressBar = hud.get_node("HealthBar")
	var stamina : ProgressBar = hud.get_node("StaminaBar")
	var unit : Rect2 = Rect2(8.0, 8.0, health.position.x + health.size.x + 2.0, stamina.position.y + stamina.size.y + 2.0)
	draw_style_box(_plate, unit)
	var low : bool = health.value < health.max_value * 0.3
	var cross : Vector2 = Vector2(33.0, health.position.y + health.size.y / 2.0)
	var beat : float = 1.0 + (0.18 if fmod(_time, 0.55 if low else 1.2) < 0.14 else 0.0)
	var colour : Color = Palette.ALARM if low else Palette.BACKUP
	draw_rect(Rect2(cross - Vector2(3.0, 8.0) * beat, Vector2(6.0, 16.0) * beat), colour)
	draw_rect(Rect2(cross - Vector2(8.0, 3.0) * beat, Vector2(16.0, 6.0) * beat), colour)
	var breath : Vector2 = Vector2(33.0, stamina.position.y + stamina.size.y / 2.0) #a pair of lungs, simply
	for side : float in [-1.0, 1.0]:
		draw_circle(breath + Vector2(side * 4.5, 1.5), 4.0, Palette.MUTED)
	draw_line(breath + Vector2(0.0, -6.0), breath + Vector2(0.0, 1.0), Palette.MUTED, 2.0)


func _clock() -> void:
	var clock : Label = hud.get_node("ClockLabel")
	if not clock.visible or clock.text == "":
		return
	var window : Rect2 = Rect2(size.x - 138.0, 8.0, 130.0, 54.0)
	draw_style_box(_screen, window)
	draw_string(ShiftUI.title_font(), window.position + Vector2(0.0, 18.0), "SHIFT CLOCK", HORIZONTAL_ALIGNMENT_CENTER, window.size.x, 10, Palette.MUTED)
	var text : String = clock.text
	var digit : float = 17.0
	var total : float = 0.0
	for i in text.length():
		total += digit * (0.55 if text[i] == ":" else 1.0)
	var x : float = window.get_center().x - total / 2.0
	for i in text.length(): #each digit in its own fixed cell, so the clock does not jiggle as it counts
		var cell : float = digit * (0.55 if text[i] == ":" else 1.0)
		draw_string(ShiftUI.title_font(), Vector2(x, window.position.y + 43.0), "8" if text[i] != ":" else " ", HORIZONTAL_ALIGNMENT_CENTER, cell, 24, Color(Palette.BACKUP, 0.1))
		draw_string(ShiftUI.title_font(), Vector2(x, window.position.y + 43.0), text[i], HORIZONTAL_ALIGNMENT_CENTER, cell, 24, Palette.BACKUP)
		x += cell
	var ends : Label = hud.get_node("ShiftEndLabel")
	if ends.visible and ends.text != "": #when the shift ends, on a small plate under the window
		var plate : Rect2 = Rect2(window.position.x, window.end.y + 4.0, window.size.x, 20.0)
		draw_style_box(_plate, plate)
		draw_string(ShiftUI.title_font(), plate.position + Vector2(0.0, 14.0), ends.text, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 10, Palette.BACKUP)


func _target() -> void:
	var label : Label = hud.get_node("TargetLabel")
	if not label.visible or label.text == "":
		return
	var text : String = label.text.to_upper()
	var width : float = ShiftUI.title_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 28.0
	ShiftUI.sign_plate(self, Vector2((size.x - width) / 2.0, 12.0), text, 16)


## "E   use the door panel" becomes a key cap with the words beside it; "Hold E   ..." says so under the cap.
func _prompt() -> void:
	var label : Label = hud.get_node("InteractPrompt")
	if not label.visible or label.text == "":
		return
	var words : String = label.text
	var key : String = ""
	var holding : bool = words.begins_with("Hold ")
	var rest : String = words.substr(5) if holding else words
	var gap : int = rest.find("  ")
	if gap > 0 and gap <= 3:
		key = rest.substr(0, gap).strip_edges()
		words = rest.substr(gap).strip_edges()
		if holding:
			words = "HOLD  -  " + words
	elif rest.begins_with("E to ") and Gamepad.using_pad: #"E to pick up ...": the pad's button for E, not the letter
		key = "E"
		words = rest.substr(2)
	var font : Font = get_theme_default_font()
	var text_width : float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var width : float = text_width + (44.0 if key != "" else 0.0) + 28.0
	var strip : Rect2 = Rect2((size.x - width) / 2.0, label.position.y - 6.0, width, 36.0)
	draw_style_box(_screen, strip)
	var x : float = strip.position.x + 14.0
	if key != "":
		ShiftUI.key_cap(self, Vector2(x + 13.0, strip.get_center().y), key, 15) #(a pad's button when a pad is in use)
		x += 44.0
	draw_string(font, Vector2(x, strip.position.y + 24.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.TEXT)


func _ammo_window() -> void:
	var ammo : Label = hud.get_node("AmmoLabel")
	if ammo.visible and ammo.text != "":
		var width : float = ammo.get_theme_font("font").get_string_size(ammo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, ammo.get_theme_font_size("font_size")).x
		draw_style_box(_screen, Rect2(ammo.position - Vector2(6.0, 4.0), Vector2(width + 20.0, 28.0)))


func _slot_numbers() -> void:
	var slots : Control = hud.get_node("InventorySlots")
	var number : int = 1
	for slot : Node in slots.get_children():
		var at : Vector2 = slots.position + (slot as Control).position
		draw_rect(Rect2(at + Vector2(-2.0, -5.0), Vector2(15.0, 14.0)), ShiftStyle.INK)
		draw_string(ShiftUI.title_font(), at + Vector2(-2.0, 6.0), str(number), HORIZONTAL_ALIGNMENT_CENTER, 15.0, 11, Palette.MUTED)
		number += 1


func _minimap_bezel() -> void:
	var map : Control = hud.get_node("Minimap")
	if not map.visible:
		return
	var rect : Rect2 = Rect2(map.position, map.size)
	for k in 2:
		draw_rect(rect.grow(1.5 + k * 3.0), ShiftStyle.INK if k == 1 else ShiftStyle.STEEL_LIT, false, 3.0)
	for corner : Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		ShiftStyle.screw(get_canvas_item(), corner, 3.4)
	var y : float = rect.position.y + fposmod(_time * 46.0, rect.size.y) #the sweep of the screen
	draw_rect(Rect2(rect.position.x, y, rect.size.x, 1.5), Color(Palette.ITEM, 0.16))
