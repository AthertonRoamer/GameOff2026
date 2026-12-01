extends Control

## The how-to-play slides: the film's pictures (taken with --clean, see film_set.gd) laid out on the game's steel and dark floor, with the story in a
## few lines beside them and the keys that matter. Saves one PNG per slide. Not part of the game (tools/film).
##
##   Godot.exe --path . --resolution 1920x1080 res://tools/film/slides.tscn -- --from=<stills dir> --out=<dir>
## (window size override 1920x1080, as record.ps1 does)

const FLOOR : Texture2D = preload("res://game/environment/art/floors.png")
const CONTROLS : Script = preload("res://tools/film/film_controls.gd")

const MARGIN : float = 56.0
const TEXT_WIDTH : float = 404.0
const PICTURES_WIDTH : float = 612.0
const TOP : float = 92.0
const BOTTOM : float = 628.0
const GAP : float = 16.0

## Each slide: kicker, heading, body, keys ([[key, ...], words]), the big picture [still, caption], the small ones.
const SLIDES : Array = [
	{
		"kicker": "THE JOB",
		"heading": "You are a guard at a\nhigh-security facility.",
		"body": "You and your fellow guards are tasked with guarding its artifacts.\n\nEvery guard has a distinct role: a gunner, a medic, a technician, and you.",
		"keys": [],
		"big": ["roles_row", "Every guard has a role", Rect2(120, 130, 1680, 945)],
		"small": [["artifacts_relics", "The artifacts you guard", Rect2(400, 180, 1360, 765)], ["clock_in_calm", "Your team, on shift", Rect2(330, 200, 1300, 731)]],
	},
	{
		"kicker": "LIGHTS OUT",
		"heading": "Then the power goes out.",
		"body": "You clocked in not knowing the chaos to come. Every generator dies and the facility goes dark.\n\nYour team scrambles to get the power back on, then the alert comes in.",
		"keys": [[["E"], "hold on a generator to start it"], [["F"], "flashlight"]],
		"big": ["scramble_alert", ""],
		"small": [["clock_in_beams", "Blackout"], ["scramble_hold", "Hold E on a generator", Rect2(400, 380, 1120, 630)]],
	},
	{
		"kicker": "THE INTRUDER",
		"heading": "One player is the intruder.",
		"body": "He is tasked with stealing one specific artifact, at all costs, and getting out through a marked exit.\n\nYour team must find him and eliminate him.",
		"keys": [[["Caps Lock"], "map"], [["Middle Click"], "ping"]],
		"big": ["intruder_target", "What the intruder sees"],
		"small": [["intruder_exit", "His way out", Rect2(300, 150, 1333, 750)], ["hunt_hunt", "The hunt", Rect2(620, 100, 1300, 731)]],
	},
	{
		"kicker": "YOUR TOOLS",
		"heading": "Limited power.\nSpend it well.",
		"body": "Generators power each wing. At a control panel, spend that power to shut doors, turn on lights, switch on turrets and check the cameras.\n\nEverything you switch on draws from its wing.",
		"keys": [[["E"], "use a control panel"], [["Click"], "a door, a light, a turret"], [["Right Click"], "watch a room's camera"]],
		"big": ["console_feed", "The control panel's map"],
		"small": [["console_shut", "Shut a door", Rect2(560, 200, 1120, 630)], ["console_lit", "Light a room", Rect2(500, 180, 1280, 720)], ["console_turret", "Switch on a turret", Rect2(160, 40, 1440, 810)]],
	},
	{
		"kicker": "THE CATCH",
		"heading": "There's only one problem.",
		"body": "The intruder is not alone. One of your fellow guards is an imposter, who will go to any cost to help him escape with the artifact.\n\nWatch your team as closely as the doors.",
		"keys": [],
		"big": ["imposter_door", "A guard opens the door for him"],
		"small": [["imposter_taken", "...and helps him take it", Rect2(330, 180, 1440, 810)], ["roles_row", "Any guard could be the one", Rect2(120, 130, 1680, 945)]],
	},
]

var _from : String = ""
var _out : String = ""
var _index : int = 0
var _pictures : Dictionary = {} #still name -> Texture2D
var _plate : ShiftStyle = ShiftStyle.make(ShiftStyle.Kind.PLATE, 0.0, false)
var _body_font : Font
var _controls : Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_body_font = get_theme_default_font()
	for arg : String in OS.get_cmdline_user_args():
		if arg.begins_with("--from="):
			_from = arg.substr(7)
		elif arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	for slide : Dictionary in SLIDES:
		for entry : Array in [slide["big"]] + slide["small"]:
			_picture(entry[0])
	for i in SLIDES.size():
		_index = i
		queue_redraw()
		await _save("slide_%d.png" % (i + 1))
	_index = SLIDES.size() #the last one: the controls, and good luck
	_controls = CONTROLS.new()
	add_child(_controls)
	_controls.set("_time", 30.0)
	var last : Control = Control.new()
	last.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	last.draw.connect(_draw_luck.bind(last))
	add_child(last)
	queue_redraw()
	await _save("slide_%d.png" % (SLIDES.size() + 1))
	get_tree().quit()


func _save(file_name : String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(file_name))
	print("SLIDE %s" % file_name)


func _picture(still : String) -> Texture2D:
	if not _pictures.has(still):
		var image : Image = Image.load_from_file(_from.path_join(still + ".png"))
		_pictures[still] = ImageTexture.create_from_image(image) if image != null else null
	return _pictures[still]


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	_backdrop(self)
	if _index >= SLIDES.size():
		return
	var slide : Dictionary = SLIDES[_index]
	var title : Font = ShiftUI.title_font()
	# the header: the game's sign, the page
	ShiftUI.sign_plate(self, Vector2(MARGIN, 30.0), "LOCKDOWN", 15)
	draw_string(title, Vector2(size.x - MARGIN - 200.0, 50.0), "HOW TO PLAY   %d / %d" % [_index + 1, SLIDES.size() + 1], HORIZONTAL_ALIGNMENT_RIGHT, 200.0, 12, Palette.MUTED)
	draw_rect(Rect2(MARGIN, 74.0, size.x - MARGIN * 2.0, 1.0), Color(Palette.PANEL_LINE, 1.0))
	# the pictures, the block of them in the middle of the page below the header
	var smalls : Array = slide["small"]
	var w_small : float = (PICTURES_WIDTH - GAP * (smalls.size() - 1)) / smalls.size()
	var big_height : float = PICTURES_WIDTH * 9.0 / 16.0
	var block : float = big_height + GAP + 4.0 + w_small * 9.0 / 16.0
	var top : float = TOP + (BOTTOM - TOP - block) / 2.0
	var px : float = size.x - MARGIN - PICTURES_WIDTH
	var big : Rect2 = Rect2(px, top, PICTURES_WIDTH, big_height)
	_framed(big, slide["big"], 13)
	for i in smalls.size():
		_framed(Rect2(px + i * (w_small + GAP), big.end.y + GAP + 4.0, w_small, w_small * 9.0 / 16.0), smalls[i], 11)
	# the words, the block of them level with the pictures
	var height : float = _words(slide, 0.0, false)
	_words(slide, TOP + (BOTTOM - TOP - height) / 2.0, true)


## Draws the kicker, heading, body and keys from `top` (or only measures them). Returns their height.
func _words(slide : Dictionary, top : float, drawing : bool) -> float:
	var title : Font = ShiftUI.title_font()
	var x : float = MARGIN
	var y : float = top + 13.0
	if drawing:
		draw_string(title, Vector2(x, y), slide["kicker"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.BACKUP)
	y += 14.0
	var heading_size : int = 32
	var heading_height : float = title.get_multiline_string_size(slide["heading"], HORIZONTAL_ALIGNMENT_LEFT, TEXT_WIDTH, heading_size).y
	if drawing:
		draw_multiline_string(title, Vector2(x, y + heading_size), slide["heading"], HORIZONTAL_ALIGNMENT_LEFT, TEXT_WIDTH, heading_size, -1, Palette.TEXT)
	y += heading_height + 18.0
	if drawing:
		draw_rect(Rect2(x, y, 44.0, 3.0), Palette.BACKUP)
	y += 26.0
	var body_size : int = 16
	for paragraph : String in (slide["body"] as String).split("\n\n"):
		var height : float = _body_font.get_multiline_string_size(paragraph, HORIZONTAL_ALIGNMENT_LEFT, TEXT_WIDTH, body_size).y
		if drawing:
			draw_multiline_string(_body_font, Vector2(x, y + body_size), paragraph, HORIZONTAL_ALIGNMENT_LEFT, TEXT_WIDTH, body_size, -1, Palette.TEXT.darkened(0.08))
		y += height + 12.0
	if not (slide["keys"] as Array).is_empty():
		y += 10.0
		for row : Array in slide["keys"]:
			var kx : float = x
			for key : String in row[0]:
				var w : float = maxf(title.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0, 24.0)
				if drawing:
					ShiftUI.key_cap(self, Vector2(kx + w / 2.0, y + 13.0), key, 12)
				kx += w + 6.0
			if drawing:
				draw_string(_body_font, Vector2(kx + 6.0, y + 18.0), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.MUTED)
			y += 36.0
	return y - top


## A picture in a steel bezel, its caption on a dark strip along its foot. entry: [still, caption, optional crop in the still's pixels].
func _framed(rect : Rect2, entry : Array, caption_size : int) -> void:
	var still : String = entry[0]
	var caption : String = entry[1]
	draw_style_box(_plate, rect.grow(7.0))
	draw_rect(rect.grow(1.5), ShiftStyle.INK)
	var texture : Texture2D = _picture(still)
	if texture != null:
		var crop : Rect2 = entry[2] if entry.size() > 2 else Rect2(Vector2.ZERO, texture.get_size())
		draw_texture_rect_region(texture, rect, crop)
	else:
		draw_rect(rect, Palette.VOID)
		draw_string(_body_font, rect.position + Vector2(10.0, 20.0), "missing: " + still, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.ALARM)
	if caption != "":
		var strip : float = caption_size + 14.0
		for k in 8: #a soft fade up from the foot
			draw_rect(Rect2(rect.position.x, rect.end.y - strip - (8 - k) * 3.0, rect.size.x, 3.0), Color(0.0, 0.0, 0.0, 0.07 * k))
		draw_rect(Rect2(rect.position.x, rect.end.y - strip, rect.size.x, strip), Color(0.0, 0.0, 0.0, 0.62))
		draw_rect(Rect2(rect.position.x, rect.end.y - strip, 3.0, strip), Palette.BACKUP)
		draw_string(ShiftUI.title_font(), Vector2(rect.position.x + 11.0, rect.end.y - 7.0), caption.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 20.0, caption_size, Palette.TEXT)


func _backdrop(on : CanvasItem) -> void:
	on.draw_rect(Rect2(Vector2.ZERO, size), Palette.VOID)
	on.draw_texture_rect_region(FLOOR, Rect2(Vector2.ZERO, size), Rect2(Vector2(220.0, 90.0), size / 0.5), Color(0.24, 0.24, 0.22))
	for i in 6: #the dark closing in from the edges
		var edge : float = 40.0 * (6 - i)
		on.draw_rect(Rect2(Vector2.ZERO, size).grow(-edge + 20.0), Color(0.0, 0.0, 0.0, 0.12), false, 40.0)


## Over the controls board: the sign above, good luck below.
func _draw_luck(on : Control) -> void:
	var title : Font = ShiftUI.title_font()
	var width : float = title.get_string_size("LOCKDOWN", HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 28.0
	ShiftUI.sign_plate(on, Vector2((on.size.x - width) / 2.0, 52.0), "LOCKDOWN", 22)
	on.draw_string(title, Vector2(on.size.x - MARGIN - 200.0, 50.0), "HOW TO PLAY   %d / %d" % [SLIDES.size() + 1, SLIDES.size() + 1], HORIZONTAL_ALIGNMENT_RIGHT, 200.0, 12, Palette.MUTED)
	var luck : String = "Good luck."
	var luck_size : int = 34
	var lw : float = title.get_string_size(luck, HORIZONTAL_ALIGNMENT_LEFT, -1, luck_size).x
	var at : Vector2 = Vector2((on.size.x - lw) / 2.0, on.size.y / 2.0 + 140.0 + 62.0)
	on.draw_string_outline(title, at, luck, HORIZONTAL_ALIGNMENT_LEFT, -1, luck_size, 10, Color(ShiftStyle.INK, 0.9))
	on.draw_string(title, at, luck, HORIZONTAL_ALIGNMENT_LEFT, -1, luck_size, Palette.TEXT)
	on.draw_rect(Rect2(on.size.x / 2.0 - 22.0, at.y + 16.0, 44.0, 3.0), Palette.BACKUP)
