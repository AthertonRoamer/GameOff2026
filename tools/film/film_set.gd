extends Node2D

## The tutorial film's set: the real level on the big map, real players and the real HUD, all in one process with no network (like the playground),
## the players' input played by the director (film_input.gd) instead of a keyboard. A film script extends this and writes its shots in run().
## Not part of the game (tools/film).
##
##   Stills (fast, to check the framing):  Godot.exe --path . --resolution 1920x1080 res://tools/film/tutorial_film.tscn -- --stills=<dir> [--only=<shot>,<shot>]
##   The film:                              Godot.exe --path . --resolution 1920x1080 --fixed-fps 30 --write-movie <out.avi> res://tools/film/tutorial_film.tscn
##
## Time: netfox's clocks are swapped for the film's (film_clock.gd), so the players move by frames, not by the wall clock. When a frame renders faster
## than real time the director waits, so the game's own wall-clock timers (pings, blinking doors) keep step too.

const LEVEL : PackedScene = preload("res://game/level/night_shift_level.tscn")
const HUD : PackedScene = preload("res://game/player_hud/player_hud.tscn")
const PLAYER : PackedScene = preload("res://game/player/player.tscn")
const FILM_INPUT : Script = preload("res://tools/film/film_input.gd")
const FILM_CLOCK : Script = preload("res://tools/film/film_clock.gd")
const CAPTION : Script = preload("res://tools/film/film_caption.gd")
const TITLE : Script = preload("res://tools/film/film_title.gd")
const POINTER : Script = preload("res://tools/film/film_pointer.gd")
const CALLOUT : Script = preload("res://tools/film/film_callout.gd")
const CARD : Script = preload("res://tools/film/film_card.gd")
const CONTROLS : Script = preload("res://tools/film/film_controls.gd")
const MAP_PATH : String = "res://game/environment/facility_map_wings.tscn"

const ARRIVE_PX : float = 14.0

var level : NightShiftLevel
var facility : FacilityMap
var hud : CanvasLayer
var sight : PlayerSight
var relay : ChatRelay
var intel : MapIntel
var cam : Camera2D
var caption : Control
var title : Control #the title card (show_title)
var pointer : Control #a mouse pointer drawn over the picture
var callouts : Control #labels pointing at things (film_callout.gd)
var card : Control #words in the middle of the screen (film_card.gd)
var controls : Control #the controls board (film_controls.gd)
var clock_seconds : float = -1.0 ## the shift clock on the HUD, counting down (below 0: hidden)
var auto_flashlights : bool = true ## everyone's flashlight follows the room they are in, as a player's does: on in the dark, off under a lit ceiling, a moment after it changes
var announce_power : bool = false ## a wing's power going down or coming back is put in the chat, as in a match
var pov : Player #whose eyes the facility is seen with: the HUD, the sight lines and the sounds are theirs
var actors : Dictionary = {} #member id -> Player
var film_time : float = 0.0
var stills_dir : String = ""
var only : PackedStringArray = []
var clean : bool = false ## --clean: pictures for the slides (slides.gd): no narration, no letterbox, no chat box, no name tags
var worst_lag : float = 0.0

var _fade : ColorRect
var _top : CanvasLayer
var _walks : Dictionary = {} #Player -> {"path": Array[Vector2], "gait": String}
var _looks : Dictionary = {} #Player -> Variant: a world point to look at, or null to look where they walk
var _follow : Player = null
var _follow_offset : Vector2 = Vector2.ZERO
var _follow_lag : float = 0.12
var _wall_start : int = 0
var _movie : bool = false
var _shot_name : String = ""
var _frames : int = 0
var _freeze : TextureRect
var _freeze_frames : int = 0


func _init() -> void:
	process_priority = -10000 #first every frame: the film clock moves on before netfox reads it


func _ready() -> void:
	for arg : String in OS.get_cmdline_user_args():
		if arg.begins_with("--stills="):
			stills_dir = arg.substr(9)
		elif arg.begins_with("--only="):
			only = arg.substr(7).split(",")
		elif arg == "--clean":
			clean = true
	_movie = OS.get_cmdline_args().has("--write-movie") or Engine.has_method("get_write_movie_path") and Engine.call("get_write_movie_path") != ""
	if stills_dir != "":
		DirAccess.make_dir_recursive_absolute(stills_dir)
	_build_level()
	FILM_CLOCK.install()
	if await NetworkTime.start() != OK:
		push_error("film: NetworkTime did not start")
	_build_view()
	for i in 4:
		await get_tree().process_frame
	_wall_start = Time.get_ticks_usec()
	film_time = 0.0
	await run()
	print("FILM %d frames, %.1f ms each on average, worst lag behind real time %.2fs" % [_frames, (Time.get_ticks_usec() - _wall_start) / 1000.0 / maxi(_frames, 1), worst_lag])
	get_tree().quit()


## The film. Overridden by the script.
func run() -> void:
	pass


func _process(delta : float) -> void:
	_frames += 1
	if _freeze_frames > 0:
		_freeze_frames -= 1
		if _freeze_frames == 0:
			_freeze.visible = false
	film_time += delta
	FILM_CLOCK.set_now(1000.0 + film_time)
	var wall : float = (Time.get_ticks_usec() - _wall_start) / 1000000.0
	if _wall_start != 0:
		if wall < film_time: #ahead of the wall clock: wait for it, so wall-clock timers in the game keep step
			OS.delay_usec(int((film_time - wall) * 1000000.0))
		else:
			worst_lag = maxf(worst_lag, wall - film_time)
	for actor : Player in _walks.keys():
		_step_walk(actor, delta)
	for actor : Player in actors.values():
		_turn(actor, delta)
	if auto_flashlights:
		_auto_flashlights(delta)
	_keep_clocks_honest()
	if clean:
		hud.chat.visible = false #(the HUD shows it again whenever its own visibility changes)
	if clock_seconds >= 0.0:
		clock_seconds = maxf(clock_seconds - delta, 0.0)
		hud.clock_label.visible = true
		hud.clock_label.text = "%02d:%02d" % [int(clock_seconds) / 60, int(clock_seconds) % 60]
	else:
		hud.clock_label.visible = false
	if _follow != null and is_instance_valid(_follow):
		var goal : Vector2 = _follow.global_position + _follow_offset
		cam.global_position = cam.global_position.lerp(goal, 1.0 - exp(-delta / maxf(_follow_lag, 0.001)))


# ------------------------------------------------------------------ the set
func _build_level() -> void:
	level = LEVEL.instantiate()
	var current : FacilityMap = level.get_node("FacilityMap")
	var chosen : FacilityMap = (load(MAP_PATH) as PackedScene).instantiate()
	chosen.doors_start = current.doors_start
	current.name = &"ReplacedMap"
	chosen.name = &"FacilityMap"
	level.add_child(chosen)
	level.move_child(chosen, current.get_index())
	for node_name : String in ["FacilityControl", "UtilityConsoles", "Sound", "PowerGrid", "RoomLights", "Turrets"]:
		level.get_node(node_name).facility = chosen
	current.free()
	add_child(level)
	facility = level.facility
	level.player_lookup = func(peer_id : int) -> Player: return actors.get(peer_id) if actors.has(peer_id) else pov #(this process is the lobby, peer 1: its requests are the point of view's)
	hud = HUD.instantiate()
	add_child(hud)
	relay = ChatRelay.new()
	relay.name = "ChatRelay"
	add_child(relay)
	intel = MapIntel.new()
	intel.name = "MapIntel"
	add_child(intel)


func _build_view() -> void:
	facility.streamer.focus = func() -> Rect2: return _view_rect()
	sight = PlayerSight.new()
	sight.name = "PlayerSight"
	add_child(sight)
	sight.ambient = level.darkness.color
	sight.players = func() -> Array: return actors.values()
	sight.local_player = func() -> Player: return pov
	sight.room_lights = level.lights
	level.blood.sight = sight.visibility
	level.hitscan.sight = sight.visibility
	level.projectiles.sight = sight.visibility
	level.blood.players = func() -> Array: return actors.values()
	level.hitscan.targets = func() -> Array: return actors.values()
	level.hitscan.can_hit = func(target : Node) -> bool: return target.is_alive()
	level.hitscan.shot_hit.connect(func(shot : Dictionary, target : Node) -> void: target.take_damage(shot["damage"], shot["direction"]))
	level.hitscan.door_shot.connect(func(door : FacilityDoor, shooter : Node) -> void:
		var gun : Gun = (shooter as Player).inventory.active_item as Gun if shooter is Player else null
		if gun != null:
			level.control.shoot_door(door, 1.0 / maxi(gun.magazine_size, 1)))
	level.turrets.players = func() -> Array: return actors.values()
	level.sound.listener = func() -> Variant: return pov.global_position if is_instance_valid(pov) else null
	hud.bind_hitscan(level.hitscan)
	hud.bind_map(facility)
	hud.bind_power(level.power)
	hud.bind_speech(relay, level.sound, func(id : int) -> Player: return actors.get(id), func() -> Player: return pov)
	hud.bind_pings(relay, intel, func() -> Player: return pov)
	level.power.region_power_changed.connect(func(region : String, powered : bool) -> void:
		if announce_power:
			hud.chat.alert("%s: power is %s" % [facility.region_name(region).to_upper(), "ON" if powered else "DOWN"], Palette.TEXT if powered else Palette.ALARM))
	cam = Camera2D.new()
	cam.name = "FilmCamera"
	add_child(cam)
	cam.make_current()
	var title_layer : CanvasLayer = CanvasLayer.new()
	title_layer.layer = 80
	add_child(title_layer)
	title = TITLE.new()
	title.visible = false
	title_layer.add_child(title)
	controls = CONTROLS.new()
	controls.visible = false
	title_layer.add_child(controls)
	_top = CanvasLayer.new()
	_top.layer = 90
	add_child(_top)
	callouts = CALLOUT.new()
	_top.add_child(callouts)
	var freeze_layer : CanvasLayer = CanvasLayer.new()
	freeze_layer.layer = 120
	add_child(freeze_layer)
	_freeze = TextureRect.new()
	_freeze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_freeze.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_freeze.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_freeze.visible = false
	freeze_layer.add_child(_freeze)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top.add_child(_fade)
	caption = CAPTION.new()
	_top.add_child(caption)
	card = CARD.new()
	_top.add_child(card)
	pointer = POINTER.new()
	_top.add_child(pointer)


## A player on the set. id: their member id (their node's name). role: a file in game/roles. The first one made is the point of view until pov is set.
func spawn(id : int, shown_name : String, role_name : String, at : Vector2, facing : Vector2 = Vector2.UP) -> Player:
	var actor : Player = PLAYER.instantiate()
	actor.name = str(id)
	actor.get_node("Input").set_script(FILM_INPUT)
	actor.player_name = shown_name
	actor.hitscan_manager = level.hitscan
	actor.projectile_manager = level.projectiles
	var role : Role = load("res://game/roles/%s.tres" % role_name)
	actor.role = role
	role.apply(actor)
	level.actors.add_child(actor)
	actor.position = at
	actor.input.want_aim = at + facing.normalized() * 300.0
	actor.input.aim = actor.input.want_aim
	actor.set_active(true)
	actor.camera.enabled = false
	actor.damaged.connect(level.blood.on_player_damaged.bind(actor))
	actor.died.connect(level.blood.on_player_died.bind(actor), CONNECT_DEFERRED)
	actors[id] = actor
	if pov == null:
		set_pov(actor)
	return actor


## Whose eyes we see with: the HUD, the sight lines (what is lit and who can be seen) and the sound.
func set_pov(actor : Player) -> void:
	var first : bool = pov == null
	pov = actor
	hud.bind_player(actor)
	if first:
		var channels : Array[int] = [ChatRules.Channel.GUARDS]
		hud.bind_chat(relay, actor, channels)
	for each : Player in actors.values():
		if each.name_display != null:
			each.name_display.visible = each != actor and not clean
		(each.get_node("Interactor") as Node).set_process(each == actor)


# ------------------------------------------------------------------ directing the actors
## Walks (or "run"s, or "sneak"s) an actor along these world points, the way a player on a keyboard does: in the eight directions WASD gives, a diagonal
## until one axis lines up and then straight, after a moment to react (react: seconds, below 0 for a random human delay). The actor stops looking at
## whatever they were told to and looks where they go. Returns at once; await arrive(actor) to wait for them.
func walk(actor : Player, path : Array, gait : String = "walk", react : float = -1.0) -> void:
	_walks[actor] = {"path": path.duplicate(), "gait": gait, "wait": react if react >= 0.0 else randf_range(0.05, 0.3), "axes": Vector2i.ONE}
	_looks[actor] = null
	var input : Object = actor.input
	input.want_run = gait == "run"
	input.want_sneak = gait == "sneak"


func arrive(actor : Player) -> void:
	while _walks.has(actor):
		await get_tree().process_frame


func stop(actor : Player) -> void:
	_walks.erase(actor)
	actor.input.want_move = Vector2.ZERO
	actor.input.want_run = false
	actor.input.want_sneak = false


## Turns an actor to look at a world point (null: where they walk).
func look(actor : Player, at : Variant) -> void:
	_looks[actor] = at


func place(actor : Player, at : Vector2, facing : Vector2 = Vector2.ZERO) -> void:
	stop(actor)
	actor.teleport(at)
	actor.position = at
	if facing != Vector2.ZERO:
		var aim : Vector2 = at + facing.normalized() * 300.0
		actor.input.want_aim = aim
		actor.input.aim = aim
		_looks[actor] = aim
		_aims.erase(actor) #(the mouse starts where they face)


const KEY_SLACK : float = 0.14 #radians past the half-way line between two key directions before the actor changes keys (no flicker)


## Steers along the straight line to the next point using only the eight key directions: the one nearest the way to go, pulled back towards the line when
## they drift off it (so they zigzag along it a little, like someone tapping keys, and never wander into a wall the line keeps clear of). If they stop
## moving against something, they slide free for a moment.
func _step_walk(actor : Player, delta : float) -> void:
	var walk_now : Dictionary = _walks[actor]
	if walk_now["wait"] > 0.0:
		walk_now["wait"] -= delta
		return
	var path : Array = walk_now["path"]
	if not walk_now.has("from"):
		walk_now["from"] = actor.global_position
	while not path.is_empty() and actor.global_position.distance_to(path[0]) < ARRIVE_PX:
		walk_now["from"] = path.pop_front()
		walk_now["last"] = INF
	if path.is_empty():
		stop(actor)
		return
	var here : Vector2 = actor.global_position
	var to : Vector2 = path[0] - here
	var line : Vector2 = path[0] - walk_now["from"]
	var want : Vector2 = to.normalized()
	if line.length() > 1.0 and to.length() > 40.0:
		var side : Vector2 = line.orthogonal().normalized()
		var off : float = (here - walk_now["from"]).dot(side)
		want = (want - side * clampf(off / 30.0, -1.0, 1.0) * 0.9).normalized()
	# stuck on a corner or a chair: slide free along the true way for a moment
	walk_now["check"] = walk_now.get("check", 0.0) + delta #(every half second: are they any nearer?)
	var stuck : bool = false
	if walk_now["check"] >= 0.5:
		stuck = walk_now.get("last", INF) - to.length() < 12.0
		walk_now["last"] = to.length()
		walk_now["check"] = 0.0
	if stuck:
		walk_now["free"] = 0.6
		print("FILM stuck %s at %s in %s (%s)" % [actor.player_name, here.round(), _shot_name, film_time])
		walk_now["stuck"] = 0.0
	if walk_now.get("free", 0.0) > 0.0:
		walk_now["free"] -= delta
		actor.input.want_move = to.normalized()
		return
	var keys : float = walk_now.get("keys", INF)
	var nearest : float = snappedf(want.angle(), PI / 4.0)
	if keys == INF or absf(angle_difference(keys, want.angle())) > PI / 8.0 + KEY_SLACK:
		keys = nearest
	walk_now["keys"] = keys
	actor.input.want_move = Vector2.from_angle(keys)

var _aims : Dictionary = {} #Player -> the mouse: {a: angle, v: angular speed, base: where it rests, glance, glance_left, next_glance, seed}
const AIM_HZ : float = 3.0 #how quickly the mouse gets where it is going
const AIM_DAMPING : float = 0.72 #under 1: a hand on a mouse overshoots a little and settles


## Aims like a hand on a mouse: towards what they are told to look at, or ahead along their way with a glance aside now and then, or resting with a slow
## drift; never quite still, and a fast swing overshoots a touch before it settles.
func _turn(actor : Player, delta : float) -> void:
	var input : Object = actor.input
	var here : Vector2 = actor.global_position
	var st : Dictionary = _aims.get(actor, {})
	if st.is_empty():
		var now_aim : Vector2 = input.want_aim - here
		var a0 : float = now_aim.angle() if now_aim.length() > 1.0 else -PI / 2.0
		st = {"a": a0, "v": 0.0, "base": a0, "glance": 0.0, "glance_left": 0.0, "next_glance": film_time + randf_range(1.2, 2.6), "seed": randf() * 100.0}
		_aims[actor] = st
	var goal : Variant = _looks.get(actor, null)
	var reach : float = 220.0
	var seed : float = st["seed"]
	var target : float
	if goal != null:
		var to : Vector2 = (goal as Vector2) - here
		if to.length() > 1.0:
			st["base"] = to.angle()
			reach = maxf(to.length(), 120.0)
		target = st["base"] + 0.025 * sin(film_time * 0.9 + seed)
	elif _walks.has(actor) and not (_walks[actor]["path"] as Array).is_empty() and _walks[actor]["wait"] <= 0.0:
		var ahead : Vector2 = (_walks[actor]["path"] as Array)[0] - here
		if ahead.length() > 1.0:
			st["base"] = ahead.angle()
		if film_time > st["next_glance"]: #a look aside, at a door or a corner
			st["glance"] = randf_range(0.3, 0.75) * (1.0 if randf() < 0.5 else -1.0)
			st["glance_left"] = randf_range(0.35, 0.8)
			st["next_glance"] = film_time + randf_range(1.8, 3.4)
		target = st["base"] + (st["glance"] if st["glance_left"] > 0.0 else 0.0) + 0.05 * sin(film_time * 1.3 + seed)
	else:
		target = st["base"] + 0.09 * sin(film_time * 0.55 + seed) + 0.04 * sin(film_time * 1.7 + seed * 2.0) #standing: the mouse drifts
	st["glance_left"] = maxf(0.0, st["glance_left"] - delta)
	var w : float = TAU * AIM_HZ
	var diff : float = angle_difference(st["a"], target)
	st["v"] += (w * w * diff - 2.0 * AIM_DAMPING * w * st["v"]) * delta
	st["a"] += st["v"] * delta
	var tremor : float = 0.008 * sin(film_time * 11.0 + seed) + 0.006 * sin(film_time * 17.3 + seed * 3.0)
	input.want_aim = here + Vector2.from_angle(st["a"] + tremor) * reach

# ------------------------------------------------------------------ the camera
## The world rectangle the camera shows (the map paints its tiles round it).
func _view_rect() -> Rect2:
	var half : Vector2 = get_viewport_rect().size / cam.zoom / 2.0
	return Rect2(cam.global_position - half, half * 2.0)


var _flash_wait : Dictionary = {} #Player -> seconds until they reach for the flashlight switch


func _in_dark(actor : Player) -> bool:
	var room : String = facility.room_at(actor.global_position)
	var index : int = facility.light_of_room(room) if room != "" else -1
	return index < 0 or not level.control.is_light_on(index)


func _auto_flashlights(delta : float) -> void:
	for actor : Player in actors.values():
		var dark : bool = _in_dark(actor)
		if actor.input.want_flashlight == dark:
			_flash_wait.erase(actor)
			continue
		if not _flash_wait.has(actor):
			_flash_wait[actor] = randf_range(0.25, 0.8) #(a moment to notice and reach for it)
			continue
		_flash_wait[actor] -= delta
		if _flash_wait[actor] <= 0.0:
			actor.input.want_flashlight = dark
			_flash_wait.erase(actor)


## Everyone's flashlight as it should be for where they stand, at once (a new shot starts with them already right).
func settle_flashlights() -> void:
	_flash_wait.clear()
	if auto_flashlights:
		for actor : Player in actors.values():
			actor.input.want_flashlight = _in_dark(actor)


## A cut: paints the tiles round the new view at once, and holds the last frame of the shot before for a couple of frames, while the new one settles
## (the players' teleports, the sight lines and the HUD all catch up a frame late).
func cut(hold_frames : int = 2) -> void:
	settle_flashlights()
	facility.streamer.refresh()
	var last : Image = get_viewport().get_texture().get_image()
	_freeze.texture = ImageTexture.create_from_image(last)
	_freeze.visible = true
	_freeze_frames = hold_frames


## Follows an actor (lag: seconds to catch up; 0 for locked on).
func follow(actor : Player, zoom : float, offset : Vector2 = Vector2.ZERO, lag : float = 0.12) -> void:
	_stop_glide()
	_follow = actor
	_follow_offset = offset
	_follow_lag = lag
	cam.zoom = Vector2.ONE * zoom
	cam.global_position = actor.global_position + offset


## Holds the camera still at a point.
func frame(at : Vector2, zoom : float) -> void:
	_stop_glide()
	_follow = null
	cam.global_position = at
	cam.zoom = Vector2.ONE * zoom


## Moves the camera (and its zoom) smoothly over some seconds. Returns at once.
func glide(to : Vector2, zoom : float, seconds : float) -> void:
	_stop_glide()
	_follow = null
	_glide = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glide.tween_property(cam, "global_position", to, seconds)
	_glide.tween_property(cam, "zoom", Vector2.ONE * zoom, seconds)


var _glide : Tween = null


func _stop_glide() -> void:
	if _glide != null and _glide.is_valid():
		_glide.kill()
	_glide = null


# ------------------------------------------------------------------ the HUD and the title card
func show_hud(shown : bool) -> void:
	hud.visible = shown
	hud.chat_layer.visible = shown and not clean


func show_title(shown : bool) -> void:
	title.visible = shown
	if shown:
		title.restart()


## Empties the chat's log.
func clear_chat() -> void:
	var history : Dictionary = hud.chat.get("_history")
	for channel : int in history:
		history[channel] = []
	hud.chat.call("_redraw_log")


## The game times a few things on the wall clock (a hold on a generator, a ping's life). The film renders slower than real time, so those are rewritten
## every frame as if they had begun that long ago in film time.
func _keep_clocks_honest() -> void:
	var now : int = Time.get_ticks_msec()
	var holds : Dictionary = level.power.get("_holds")
	for peer : int in holds:
		var hold : Dictionary = holds[peer]
		if not hold.has("film"):
			hold["film"] = film_time
		hold["since"] = now - int((film_time - float(hold["film"])) * 1000.0)
	for ping : Dictionary in intel.pings:
		if not ping.has("film"):
			ping["film"] = film_time
		ping["born"] = now - int((film_time - float(ping["film"])) * 1000.0)


# ------------------------------------------------------------------ time, captions and pictures
func wait(seconds : float) -> void:
	await get_tree().create_timer(seconds).timeout


## Narration at the foot of the picture, and under it an optional hint (keys in [brackets]).
func say(text : String, hint : String = "") -> void:
	if clean:
		return
	caption.show_text(text, hint)


## The story's camera sees everyone (as a dead player or a camera feed does), not just what the point of view's eyes would: on for the story, off where the
## picture should be what a player sees.
func see_all(on : bool) -> void:
	var rooms : Array[Rect2] = []
	if on:
		rooms.append(facility.map_bounds_px().grow(3000.0))
	sight.watched = rooms


## The letterbox bars: in for the story, out when the HUD matters.
func bars(on : bool, seconds : float = 0.5) -> void:
	on = on and not clean
	caption.bars_goal = 1.0 if on else 0.0
	if seconds <= 0.0:
		caption.bars = 1.0 if on else 0.0
		return
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(caption, "bars", 1.0 if on else 0.0, seconds)


## Words in the middle of the screen: "plain" (between scenes) or "alarm" (the intruder alert).
func show_card(text : String, style : String = "plain") -> void:
	card.show_card(text, style)


func hide_card() -> void:
	card.hide_card()


func show_controls(shown : bool) -> void:
	controls.visible = shown
	if shown:
		controls.restart()


func unsay() -> void:
	caption.hide_text()


func fade_to(alpha : float, seconds : float) -> void:
	if seconds <= 0.0:
		_fade.color.a = alpha
		return
	create_tween().tween_property(_fade, "color:a", alpha, seconds)


## Starts a shot: in stills mode, shots not in --only are skipped (returns false).
func shot(shot_name : String) -> bool:
	_shot_name = shot_name
	if not only.is_empty() and not only.has(shot_name):
		return false
	print("FILM shot %s at %.2fs" % [shot_name, film_time])
	return true


## Notes a moment in the log (the score is cut to these).
func mark(moment : String) -> void:
	print("FILM mark %s at %.2fs" % [moment, film_time])


## Saves the frame as it is now, in stills mode.
func still(label : String) -> void:
	if stills_dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [stills_dir, _shot_name, label])
