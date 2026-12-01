extends Control

## The film's words and its letterbox. The narration is at the foot of the picture in the game's heading font, cream with amber for what matters (a line
## too long for the screen is broken in two); under it, smaller, an optional hint with the keys drawn as the HUD's key caps. With the bars in (the story)
## the words sit in the bottom bar; with the bars out (the HUD showing) they sit above the HUD's bottom row on a soft dark band.
## Markup: [Shift] is a key cap, *Guards* is amber. Sizes are in the game's UI units (1152 x 648, scaled to the window). Not part of the game (tools/film).

const SIZE : int = 19
const HINT_SIZE : int = 13
const KEY_SIZE : int = 11
const BAR : float = 64.0 ## the letterbox bars' height
const WIDE_WITH_BARS : float = 1000.0 #the widest a line may be
const WIDE_OVER_HUD : float = 640.0 #between the HUD's item slots and its minimap

var bars : float = 0.0 ## 0: no bars, 1: in. Tweened by the director
var bars_goal : float = 0.0 ## where the bars are going: the words are laid out for that
var _main : Words
var _hint : Words
var _shown : float = 0.0 #the band behind the words, 0 to 1
var _goal : float = 0.0


## Words, one or two lines, faded by their own modulate (the key caps are drawn opaque).
class Words extends Control:
	var rows : Array = [] #Array of Arrays of runs
	var text_size : int = 19
	var main : bool = true
	var baseline : float = 0.0 #of the last row
	var leading : float = 24.0
	var goal : float = 0.0
	var shown : float = 0.0
	var delay : float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(delta : float) -> void:
		if delay > 0.0:
			delay -= delta
			return
		shown = move_toward(shown, goal, delta / 0.3)
		modulate.a = ease(shown, -2.0)
		position.y = (1.0 - ease(shown, -2.0)) * 4.0
		queue_redraw()

	func _draw() -> void:
		if rows.is_empty() or shown <= 0.0:
			return
		var font : Font = ShiftUI.title_font()
		for r in rows.size():
			var runs : Array = rows[r]
			var y : float = baseline - (rows.size() - 1 - r) * leading
			var x : float = (size.x - width_of_runs(runs, font, text_size)) / 2.0
			for run : Dictionary in runs:
				var width : float = width_of(run, font, text_size)
				if run["kind"] == "key":
					ShiftUI.key_cap(self, Vector2(x + width / 2.0, y - text_size * 0.36), run["text"], KEY_SIZE)
				else:
					var colour : Color = Palette.BACKUP if run["kind"] == "amber" else (Palette.TEXT if main else Palette.MUTED)
					draw_string_outline(font, Vector2(x, y), run["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, 5, ShiftStyle.INK)
					draw_string(font, Vector2(x, y), run["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, colour)
				x += width

	static func width_of(run : Dictionary, font : Font, at_size : int) -> float:
		if run["kind"] == "key":
			return maxf(font.get_string_size(run["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_SIZE).x + 10.0, KEY_SIZE + 8.0) + 3.0 * 2.0
		return font.get_string_size(run["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, at_size).x

	static func width_of_runs(runs : Array, font : Font, at_size : int) -> float:
		var total : float = 0.0
		for run : Dictionary in runs:
			total += width_of(run, font, at_size)
		return total


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main = Words.new()
	_main.text_size = SIZE
	add_child(_main)
	_hint = Words.new()
	_hint.text_size = HINT_SIZE
	_hint.main = false
	add_child(_hint)


func show_text(text : String, hint : String = "") -> void:
	var font : Font = ShiftUI.title_font()
	var boxed : bool = bars_goal >= 0.5
	_main.rows = _wrap(parse(text), font, SIZE, WIDE_WITH_BARS if boxed else WIDE_OVER_HUD)
	_hint.rows = [parse(hint)] if hint != "" else []
	if boxed: #in the bottom bar
		_main.baseline = size.y - (BAR / 2.0 - SIZE * 0.36) if _main.rows.size() == 1 else size.y - 16.0
		_main.leading = 22.0
	else: #above the HUD's bottom row
		_hint.baseline = size.y - 66.0
		_main.baseline = size.y - (88.0 if hint != "" else 70.0)
		_main.leading = 23.0
	for words : Words in [_main, _hint]:
		words.shown = 0.0
		words.goal = 1.0
		words.modulate.a = 0.0
	_main.delay = 0.0
	_hint.delay = 0.35
	_goal = 1.0


func hide_text() -> void:
	_goal = 0.0
	_main.goal = 0.0
	_hint.goal = 0.0
	_hint.delay = 0.0


func _process(delta : float) -> void:
	_shown = move_toward(_shown, _goal, delta / 0.3)
	queue_redraw()


## One row if it fits, else two, broken at the space nearest the middle.
static func _wrap(runs : Array, font : Font, at_size : int, widest : float) -> Array:
	if Words.width_of_runs(runs, font, at_size) <= widest:
		return [runs]
	var tokens : Array = [] #runs split into words, each keeping its trailing space
	for run : Dictionary in runs:
		if run["kind"] == "key":
			tokens.append(run)
			continue
		var words : PackedStringArray = (run["text"] as String).split(" ")
		for i in words.size():
			var word : String = words[i] + (" " if i < words.size() - 1 else "")
			if word != "":
				tokens.append({"kind": run["kind"], "text": word})
	var total : float = Words.width_of_runs(tokens, font, at_size)
	var best : int = 1
	var best_gap : float = INF
	var running : float = 0.0
	for i in tokens.size() - 1:
		running += Words.width_of(tokens[i], font, at_size)
		if (tokens[i]["text"] as String).ends_with(" ") and absf(running - total / 2.0) < best_gap:
			best_gap = absf(running - total / 2.0)
			best = i + 1
	var first : Array = tokens.slice(0, best)
	var second : Array = tokens.slice(best)
	if not first.is_empty():
		first[-1] = {"kind": first[-1]["kind"], "text": (first[-1]["text"] as String).strip_edges(false, true)}
	return [first, second]


static func parse(text : String) -> Array:
	var runs : Array = []
	var i : int = 0
	var plain : String = ""
	while i < text.length():
		var c : String = text[i]
		if c == "[" and text.find("]", i) > i:
			if plain != "":
				runs.append({"kind": "text", "text": plain})
				plain = ""
			var end : int = text.find("]", i)
			runs.append({"kind": "key", "text": text.substr(i + 1, end - i - 1)})
			i = end + 1
			continue
		if c == "*" and text.find("*", i + 1) > i:
			if plain != "":
				runs.append({"kind": "text", "text": plain})
				plain = ""
			var end : int = text.find("*", i + 1)
			runs.append({"kind": "amber", "text": text.substr(i + 1, end - i - 1)})
			i = end + 1
			continue
		plain += c
		i += 1
	if plain != "":
		runs.append({"kind": "text", "text": plain})
	return runs


func _draw() -> void:
	var bar : float = BAR * ease(clampf(bars, 0.0, 1.0), -2.0)
	if bar > 0.3:
		draw_rect(Rect2(0.0, 0.0, size.x, bar), Color.BLACK)
		draw_rect(Rect2(0.0, size.y - bar, size.x, bar), Color.BLACK)
	var band_alpha : float = (1.0 - clampf(bars, 0.0, 1.0)) * ease(_shown, -2.0)
	if band_alpha > 0.0: #no bars: the foot of the picture darkened, so the words read over a lit room
		var band : float = 150.0
		for k in 12:
			draw_rect(Rect2(0.0, size.y - band * (1.0 - k / 12.0), size.x, band / 12.0), Color(0.0, 0.0, 0.0, 0.06 * band_alpha))
