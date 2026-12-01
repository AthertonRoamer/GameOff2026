extends Control

## Words in the middle of the screen. "plain": a line on its own, large (on black, between scenes). "alarm": the intruder alert, a dark band across the
## picture with the words in alarm red between two blinking lamps, the picture washed red behind it. Not part of the game (tools/film).

const PLAIN_SIZE : int = 30
const ALARM_SIZE : int = 40

var _text : String = ""
var _style : String = "plain"
var _shown : float = 0.0
var _goal : float = 0.0
var _time : float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_card(text : String, style : String = "plain") -> void:
	_text = text
	_style = style
	_goal = 1.0
	_shown = 0.0
	_time = 0.0


func hide_card() -> void:
	_goal = 0.0


func _process(delta : float) -> void:
	_time += delta
	_shown = move_toward(_shown, _goal, delta / (0.12 if _style == "alarm" else 0.45))
	queue_redraw()


func _draw() -> void:
	if _shown <= 0.0 or _text == "":
		return
	var font : Font = ShiftUI.title_font()
	var a : float = ease(_shown, -2.0)
	if _style == "plain":
		var runs : Array = preload("res://tools/film/film_caption.gd").parse(_text)
		var total : float = 0.0
		for run : Dictionary in runs:
			total += font.get_string_size(run["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, PLAIN_SIZE).x
		var x : float = (size.x - total) / 2.0
		var y : float = size.y / 2.0 + PLAIN_SIZE * 0.35 + (1.0 - a) * 5.0
		for run : Dictionary in runs:
			var colour : Color = Palette.BACKUP if run["kind"] == "amber" else Palette.TEXT
			draw_string(font, Vector2(x, y), run["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, PLAIN_SIZE, Color(colour, a))
			x += font.get_string_size(run["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, PLAIN_SIZE).x
		return
	# the alarm: a red wash that throbs, a band, the words flickering on like a failing sign
	var throb : float = 0.5 + 0.5 * cos(_time * TAU / 0.9)
	draw_rect(Rect2(Vector2.ZERO, size), Color(Palette.ALARM.darkened(0.3), (0.04 + 0.05 * throb) * a))
	var band : Rect2 = Rect2(0.0, size.y / 2.0 - 47.0, size.x, 94.0)
	draw_rect(band, Color(0.03, 0.025, 0.02, 0.9 * a))
	draw_rect(Rect2(band.position.x, band.position.y, band.size.x, 2.0), Color(Palette.ALARM, a))
	draw_rect(Rect2(band.position.x, band.end.y - 2.0, band.size.x, 2.0), Color(Palette.ALARM, a))
	for k in 40: #hazard ticks along the band's edges
		var x0 : float = k * 32.0 - fmod(_time * 24.0, 32.0)
		draw_rect(Rect2(x0, band.position.y + 5.0, 16.0, 2.5), Color(Palette.ALARM, 0.35 * a))
		draw_rect(Rect2(x0 + 16.0, band.end.y - 7.5, 16.0, 2.5), Color(Palette.ALARM, 0.35 * a))
	var flicker : bool = (_time < 0.08) or (_time > 0.14 and _time < 0.19)
	var width : float = font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, ALARM_SIZE).x
	var at : Vector2 = Vector2((size.x - width) / 2.0, size.y / 2.0 + ALARM_SIZE * 0.36)
	var colour : Color = Palette.ALARM.darkened(0.55) if flicker else Palette.ALARM
	draw_string_outline(font, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, ALARM_SIZE, 8, Color(ShiftStyle.INK, a))
	draw_string(font, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, ALARM_SIZE, Color(colour, a))
	var lit : bool = fmod(_time, 0.5) < 0.3
	if a > 0.5:
		ShiftUI.lamp(self, Vector2(at.x - 42.0, size.y / 2.0), Palette.ALARM, lit, 7.0)
		ShiftUI.lamp(self, Vector2(at.x + width + 42.0, size.y / 2.0), Palette.ALARM, lit, 7.0)
