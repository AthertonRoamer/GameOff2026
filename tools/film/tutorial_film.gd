extends "res://tools/film/film_set.gd"

## Lockdown's intro film, about two minutes, played out on the big map by scripted players. See film_set.gd for how to run it.
## The story parts are letterboxed with the narration in the bottom bar; where the HUD matters the bars go and a hint line shows the keys.
## The words are the user's script; change them in LINES. [Key] draws a key cap, *word* is amber. Not part of the game (tools/film).

const LINES : Dictionary = {
	"open": "You are a guard at a high-security facility.",
	"artifacts": "You are tasked with guarding the artifacts in the facility.",
	"roles": "Your fellow guards and you all have distinct roles.",
	"clock_in": "You clocked into your shift today, not knowing the chaos that was soon to ensue.",
	"power_out": "Then the power in the facility goes out.",
	"scramble": "You and your team scramble to turn it back on…",
	"alert": "…when you receive a disturbing alert:",
	"intruder": "The intruder is a player tasked with stealing a specific artifact, at all costs.",
	"hunt": "Your team must find and eliminate him, using the tools at your disposal and the limited power.",
	"panel": "Turn on generators and access control panels to use power…",
	"doors": "…to shut doors,",
	"lights": "turn on lights,",
	"turrets": "switch on turrets,",
	"cams": "and check the cameras.",
	"problem": "There's only one problem.",
	"not_alone": "The intruder is not alone in his mission.",
	"imposter": "One of your fellow guards is an imposter, who will go to any cost to help him escape with the artifact.",
	"luck": "Good luck.",
}
const HINTS : Dictionary = {
	"scramble": "Hold [E] on a generator to start it",
	"panel": "[E] use a console",
	"doors": "[Click] a door on the console's map",
	"lights": "[Click] a room",
	"turrets": "[Click] a turret",
	"cams": "[Right Click] a room to watch it live",
}

const PARK : Vector2 = Vector2(3471, 300) #the north pad: where actors wait when they are not in a shot
const RELIC : Color = Color("#e8c978")
const GUARD_ITEMS : Array[String] = ["res://game/items/guns/pistol.tres", "res://game/items/ammo/ammo_box.tres", "res://game/items/medicine/medicine.tres", "res://game/items/knife/knife.tres"]
const WEST_ROOMS : Array[String] = ["west_corridor", "west_vault", "doors_west", "west_records", "west_server", "west_lights", "west_lab_b", "spawn_west", "west_lobby", "entrance_west", "west_lab_a", "west_boat_house"]

var you : Player
var micah : Player
var rae : Player
var sam : Player
var kade : Player
var chalice : Node2D
var keep_kade_alive : bool = true
var _screen : DoorMapScreen
var _panel : ControlPanel


func run() -> void:
	await _set_up()
	await _open()
	await _artifacts()
	await _roles()
	await _clock_in()
	await _scramble()
	await _intruder()
	await _hunt()
	await _console()
	await _problem()
	await _imposter()
	await _controls()
	await _luck()


# ------------------------------------------------------------------ the set, before the first frame anyone sees
func _set_up() -> void:
	fade_to(1.0 if only.is_empty() or only.has("open") else 0.0, 0.0) #(the opening fades in from black)
	bars(true, 0.0)
	_power_all(true)
	for door : FacilityDoor in facility.doors:
		level.control.force_open(door)
	you = spawn(2, "You", "guard", PARK + Vector2(-600, 0))
	micah = spawn(3, "Gunner", "gunner", PARK + Vector2(-300, 0))
	rae = spawn(4, "Medic", "medic", PARK)
	sam = spawn(5, "Technician", "technician", PARK + Vector2(300, 0))
	kade = spawn(6, "Intruder", "infiltrator", PARK + Vector2(600, 0))
	level.player_lookup = func(peer_id : int) -> Player: return actors.get(peer_id) if actors.has(peer_id) else you #(this process is peer 1: its requests are yours)
	set_pov(you)
	show_hud(false)
	_give_guard_kit(you)
	_generator_named("WestGenerator").start_seconds_override = 2.4
	chalice = _relic("ruby_chalice", Vector2(1290, 2470))
	_relic("gilded_scarab", Vector2(1440, 2480))
	_relic("jade_dagger", Vector2(1450, 2650))
	_only_lights(["atrium"])
	clock_seconds = -1.0
	_panel = level.consoles.panel_for("doors")
	_screen = _panel.screen
	for turret : Turret in level.turrets.turrets:
		print("FILM turret %d at %s facing %.0f in %s" % [turret.index, turret.global_position.round(), turret.facing_degrees, facility.room_at(turret.global_position)])
	await wait(0.5)
	clear_chat()
	announce_power = false


# ------------------------------------------------------------------ the story
## Black, then the facility at night from high up, the camera coming down to one guard in the middle of it.
func _open() -> void:
	if not shot("open"):
		return
	fade_to(1.0, 0.0)
	_only_lights(["atrium", "west_corridor", "spawn_west", "doors_north", "spawn_north", "south_break_room", "spawn_south", "doors_east", "spawn_east"])
	place(you, Vector2(3430, 3230), Vector2(0.2, -1))
	place(micah, Vector2(3020, 2930), Vector2.RIGHT)
	place(rae, Vector2(3900, 3450), Vector2.LEFT)
	place(sam, Vector2(2400, 3030), Vector2.RIGHT)
	walk(micah, [Vector2(3900, 2930)])
	walk(rae, [Vector2(3200, 3500)])
	walk(sam, [Vector2(3050, 3060), Vector2(3220, 3200)])
	see_all(true)
	frame(Vector2(3250, 3100), 0.42)
	cut()
	fade_to(0.0, 1.6)
	glide(Vector2(3430, 3215), 1.75, 7.0)
	await wait(1.0)
	say(LINES["open"])
	await still("wide")
	await wait(2.6)
	await wait(2.4)
	await still("close")
	unsay()
	await wait(0.6)


## The vault: three artifacts on the floor, a guard walks in to look them over.
func _artifacts() -> void:
	if not shot("artifacts"):
		return
	for actor : Player in [micah, rae, sam]:
		stop(actor)
	_park_all_but([you])
	_only_lights(["west_vault", "west_corridor"])
	place(you, Vector2(1020, 2728), Vector2.RIGHT)
	you.input.want_flashlight = true
	walk(you, [Vector2(1200, 2728), Vector2(1290, 2705)])
	look(you, null)
	frame(Vector2(1355, 2565), 1.9)
	cut()
	glide(Vector2(1355, 2565), 2.05, 6.5)
	await wait(0.4)
	say(LINES["artifacts"])
	await wait(0.9)
	look(you, chalice.global_position)
	callouts.add("chalice", chalice, "ARTIFACT", "Ruby Chalice", RELIC, Vector2(-70, 26), 0.0)
	await wait(0.45)
	callouts.add("scarab", Vector2(1440, 2480), "ARTIFACT", "Gilded Scarab", RELIC, Vector2(60, -26))
	await wait(0.45)
	callouts.add("dagger", Vector2(1450, 2650), "ARTIFACT", "Jade Dagger", RELIC, Vector2(60, 20))
	await wait(2.2)
	await still("relics")
	await wait(1.6)
	callouts.clear()
	unsay()
	await wait(0.5)


## The four guards in a row in the atrium, each one's role marked.
func _roles() -> void:
	if not shot("roles"):
		return
	callouts.clear_now()
	_only_lights(["atrium"])
	see_all(true)
	var row : Array[Player] = [you, micah, rae, sam]
	for i in row.size():
		place(row[i], Vector2(3230 + i * 115, 3270), Vector2(0, 1))
		row[i].input.want_flashlight = false
		if row[i].name_display != null:
			row[i].name_display.visible = false #(the labels name them)
	frame(Vector2(3402, 3215), 2.0)
	cut()
	glide(Vector2(3402, 3210), 2.15, 7.5)
	await wait(0.3)
	say(LINES["roles"])
	var lines : Array = [["YOU  ·  GUARD", "a pistol"], ["GUNNER", "a shotgun"], ["MEDIC", "heals and revives"], ["TECHNICIAN", "a portable generator"]]
	for i in row.size():
		await wait(0.55)
		callouts.add("role%d" % i, row[i], lines[i][0], lines[i][1], row[i].role.color, Vector2(-24 if i < 2 else 24, -84), 6.0)
	await wait(2.2)
	await still("row")
	await wait(1.4)
	callouts.clear()
	unsay()
	await wait(0.5)
	set_pov(you) #(the name labels back)


## The atrium, lit, the shift going on as normal; then every generator stops and the lights go out, and the guards' flashlights come on one by one.
func _clock_in() -> void:
	if not shot("clock_in"):
		return
	callouts.clear_now()
	_power_all(true)
	see_all(true)
	_only_lights(["atrium", "west_corridor", "spawn_west", "doors_north", "south_break_room", "doors_east"])
	place(you, Vector2(3150, 3330), Vector2.RIGHT)
	place(micah, Vector2(3800, 3060), Vector2.LEFT)
	place(rae, Vector2(3280, 3100), Vector2(1, 1))
	place(sam, Vector2(3780, 3380), Vector2(-1, -0.3))
	for actor : Player in [you, micah, rae, sam]:
		actor.input.want_flashlight = false
	walk(you, [Vector2(3600, 3260)])
	walk(micah, [Vector2(3350, 3110)])
	walk(rae, [Vector2(3700, 3330)])
	walk(sam, [Vector2(3250, 3380)])
	frame(Vector2(3471, 3220), 1.3)
	cut()
	glide(Vector2(3471, 3220), 1.5, 11.0)
	await wait(0.4)
	say(LINES["clock_in"])
	await wait(2.4)
	await still("calm")
	await wait(1.6)
	unsay()
	await wait(0.5)
	for actor : Player in [you, micah, rae, sam]:
		stop(actor)
	say(LINES["power_out"])
	await wait(0.6)
	mark("power_out")
	for generator : Generator in level.power.generators: #every wing at once, a beat apart: the lights die room by room
		level.power.set_generator(generator, Generator.State.OFF)
		await wait(0.12)
	await wait(0.2)
	await still("dark")
	var looks : Array = [Vector2(2900, 3000), Vector2(4000, 3100), Vector2(3300, 3700), Vector2(3600, 2800)]
	var cast : Array[Player] = [you, micah, rae, sam]
	for i in cast.size():
		await wait(0.32)
		look(cast[i], looks[i]) #(their flashlights come on by themselves, each a moment after the dark: see auto_flashlights)
	await wait(1.0)
	await still("beams")
	await wait(0.6)
	unsay()
	await wait(0.2)


## The guards run for the generators. You into the west wing's dark server room: E held on the generator, it catches, the lights come back...
## and the alert comes in.
func _scramble() -> void:
	if not shot("scramble"):
		return
	callouts.clear_now()
	for actor : Player in [you, micah, rae, sam]:
		look(actor, null)
	walk(micah, [Vector2(3300, 2780), Vector2(3190, 2700)], "run")
	walk(rae, [Vector2(2950, 3600), Vector2(2948, 3720)], "run")
	walk(sam, [Vector2(4050, 3300), Vector2(4131, 2882)], "run")
	walk(you, [Vector2(2900, 3030), Vector2(2600, 3030)], "run")
	say(LINES["scramble"])
	await wait(1.4)
	# the server room
	see_all(false)
	stop(you)
	_park_all_but([you])
	for room : String in WEST_ROOMS:
		light(room, false)
	bars(false, 0.45)
	show_hud(true)
	clear_chat()
	place(you, Vector2(2552, 3060), Vector2.UP)
	you.input.want_flashlight = true
	walk(you, [Vector2(2552, 2860), Vector2(2548, 2668)], "run")
	follow(you, 2.3, Vector2(0, -60), 0.22)
	cut()
	say(LINES["scramble"], HINTS["scramble"])
	var west : Generator = _generator_named("WestGenerator")
	await arrive(you)
	look(you, west.global_position)
	callouts.add("gen", west, "GENERATOR", "powers this wing", Palette.BACKUP, Vector2(90, -24))
	await wait(0.3)
	Input.action_press("player_interact")
	you.interactor.start_hold(west)
	await wait(1.4)
	await still("hold")
	await wait(1.3)
	Input.action_release("player_interact")
	callouts.remove("gen")
	hud.interact_prompt.visible = false
	await wait(0.25)
	for room : String in ["west_server", "west_corridor", "spawn_west", "atrium"]:
		light(room, true)
	await wait(0.9)
	await still("lit")
	unsay()
	await wait(0.3)
	bars(true, 0.35)
	show_hud(false)
	say(LINES["alert"])
	await wait(1.1)
	show_card("INTRUDER DETECTED", "alarm")
	mark("alert")
	look(you, Vector2(2552, 3100))
	await wait(0.5)
	await still("alert")
	await wait(1.9)
	hide_card()
	unsay()
	await wait(0.4)
	look(you, null)


## The intruder, seen as himself: his target named at the top of his screen, his way out marked on his map.
func _intruder() -> void:
	if not shot("intruder"):
		return
	callouts.clear_now()
	_power_all(true)
	_park_all_but([kade])
	_only_lights(["entrance_west"])
	see_all(false)
	place(kade, Vector2(430, 2760), Vector2.RIGHT)
	kade.input.want_flashlight = true
	set_pov(kade)
	bars(false, 0.0)
	show_hud(true)
	hud.chat_layer.visible = false
	hud.interact_prompt.visible = false
	hud.show_target(load("res://game/items/artifacts/ruby_chalice.tres"))
	var chooser : DesignatedExitChooser = DesignatedExitChooser.new()
	chooser.set_designated("exit_west")
	add_child(chooser)
	hud.bind_exit(chooser)
	hud.map_screen.exit_needs_intruder = false
	walk(kade, [Vector2(800, 2760)], "sneak")
	follow(kade, 2.2, Vector2(80, -10), 0.3)
	cut()
	await wait(0.3)
	callouts.add("kade", kade, "THE INTRUDER", "another player", Palette.ALARM, Vector2(-72, -66))
	say(LINES["intruder"])
	await wait(1.4)
	var label : Rect2 = hud.target_label.get_global_rect()
	callouts.add("target", Vector2(label.get_center().x, label.end.y + 4.0), "HIS TARGET", "one artifact, named on his screen", Palette.ALARM, Vector2(90, 54), 0.0, true)
	await wait(1.8)
	await still("target")
	await wait(0.8)
	callouts.clear()
	await wait(0.3)
	hud.map_screen.open()
	await wait(0.1)
	hud.map_screen.map.fit_all()
	await wait(0.4)
	var map : FacilityMapView = hud.map_screen.map
	var exit_world : Vector2 = _exit_middle("exit_west")
	callouts.add("exit", map.global_position + map.world_to_screen(exit_world), "HIS WAY OUT", "the marked exit", Palette.ALARM, Vector2(96, -66), 0.0, true)
	await wait(2.0)
	await still("exit")
	await wait(0.6)
	callouts.clear()
	unsay()
	await wait(0.4)
	hud.map_screen.close()
	hud.show_target(null)
	stop(kade)
	set_pov(you)
	show_hud(false)


## The guards move out down the west corridor in the dark, guns drawn.
func _hunt() -> void:
	if not shot("hunt"):
		return
	callouts.clear_now()
	_park_all_but([you, micah, rae, sam])
	_power_all(true)
	_only_lights([])
	see_all(true)
	set_pov(you)
	show_hud(false)
	bars(true, 0.0)
	_give_guard_kit(you)
	you.input.press_slot(0)
	place(you, Vector2(2650, 3030), Vector2.LEFT)
	place(micah, Vector2(2730, 2965), Vector2.LEFT)
	place(sam, Vector2(2740, 3095), Vector2.LEFT)
	place(rae, Vector2(2840, 3030), Vector2.LEFT)
	micah.input.press_slot(0)
	for actor : Player in [you, micah, rae, sam]:
		actor.input.want_flashlight = true
		look(actor, null)
	walk(you, [Vector2(1650, 3030)])
	walk(micah, [Vector2(1730, 2965)])
	walk(sam, [Vector2(1740, 3095)])
	walk(rae, [Vector2(1840, 3030)])
	follow(you, 2.0, Vector2(-260, 0), 0.4)
	cut()
	await wait(0.4)
	say(LINES["hunt"])
	await wait(3.0)
	await still("hunt")
	await wait(2.8)
	unsay()
	await wait(0.5)
	for actor : Player in [you, micah, rae, sam]:
		stop(actor)


## The door console: E on it, then a click on the map for each thing it works, and a cut to what that click did out in the facility.
func _console() -> void:
	if not shot("console"):
		return
	callouts.clear_now()
	_park_all_but([you, kade])
	_power_all(true)
	_only_lights(["doors_east", "east_corridor", "entrance_west"])
	see_all(false)
	set_pov(you)
	bars(false, 0.0)
	show_hud(true)
	hud.chat_layer.visible = false
	clear_chat()
	clock_seconds = 9 * 60 + 12.0
	_give_guard_kit(you)
	you.input.press_holster()
	place(you, _panel.global_position + Vector2(0, 230), Vector2.UP)
	walk(you, [_panel.global_position + Vector2(0, 50)])
	follow(you, 2.2, Vector2(0, -60), 0.25)
	cut()
	await wait(0.3)
	say(LINES["panel"], HINTS["panel"])
	callouts.add("panel", _panel, "CONTROL PANEL", "doors, lights, turrets, cameras", Palette.BACKUP, Vector2(-110, -30))
	await arrive(you)
	look(you, _panel.global_position)
	await wait(0.6)
	var readout : Rect2 = hud.power_readout.get_global_rect()
	callouts.add("power", Vector2(readout.position.x + 20.0, readout.get_center().y), "POWER LEFT", "in the wing you are in", Palette.BACKUP, Vector2(-90, -50), 0.0, true)
	await wait(1.6)
	await still("panel")
	callouts.clear()
	you.interactor.use(_panel)
	await wait(0.35)
	var map : FacilityMapView = _screen.map
	map.set_zoom(minf(map.size.x / 2950.0, map.size.y / 2000.0))
	map.center_on(Vector2(1420, 3020))
	await wait(0.4)
	pointer.position = map.global_position + map.size * Vector2(0.7, 0.6)
	pointer.visible = true
	await wait(0.4)
	unsay()

	# doors: the tunnel door shut in the intruder's face
	var door : FacilityDoor = facility.doors[112]
	say(LINES["doors"], HINTS["doors"])
	await _click_map(map.global_position + map.world_to_screen(door.position), 0.9)
	await wait(0.2)
	await _cut_to_kade(Vector2(560, 2800), Vector2(800, 2760), Vector2(790, 2760), 2.2, "run")
	await wait(0.35)
	_screen.toggle_door(door)
	callouts.add("door", door.position, "DOOR SHUT", "from the console", Palette.BACKUP, Vector2(70, -50))
	await wait(0.5)
	await still("shut")
	await wait(1.6)
	callouts.clear_now()
	unsay()
	await _back_to_console()

	# lights: the dark lab lit up round him
	say(LINES["lights"], HINTS["lights"])
	var lab : Vector2 = facility.room_center_px("west_lab_a")
	await _click_map(map.global_position + map.world_to_screen(lab + Vector2(60, 30)), 0.7)
	await wait(0.2)
	await _cut_to_kade(Vector2(530, 3260), Vector2(640, 3360), Vector2(611, 3339), 2.6, "sneak")
	await wait(0.5)
	_screen.toggle_light(facility.light_of_room("west_lab_a"))
	await wait(0.6)
	look(kade, Vector2(611, 3700))
	await still("lit")
	await wait(1.4)
	unsay()
	await _back_to_console()

	# turrets: the vault's turret wakes and fires on him
	say(LINES["turrets"], HINTS["turrets"])
	var turret : Turret = _turret_near(Vector2(1540, 2321))
	var warm : float = turret.the_settings().warmup_seconds
	turret.the_settings().warmup_seconds = 0.2 #(no waiting about on film)
	light("west_vault", true)
	await _click_map(map.global_position + map.world_to_screen(turret.global_position), 0.7)
	_screen.toggle_turret(turret.index)
	await wait(0.3)
	chalice.visible = true
	await _cut_to_kade(Vector2(1050, 2464), Vector2(1260, 2520), Vector2(1380, 2450), 1.9, "walk")
	callouts.add("turret", turret, "TURRET", "fires on intruders only", Palette.BACKUP, Vector2(-100, -30))
	await wait(1.9)
	await still("turret")
	walk(kade, [Vector2(1200, 2520), Vector2(1139, 2464), Vector2(960, 2464)], "run")
	await wait(1.3)
	callouts.clear()
	unsay()
	_screen.toggle_turret(turret.index)
	turret.the_settings().warmup_seconds = warm
	await _back_to_console()

	# cameras: a live feed of the records room, the intruder in it
	say(LINES["cams"], HINTS["cams"])
	light("west_records", true)
	stop(kade)
	place(kade, Vector2(2150, 2370), Vector2.DOWN)
	walk(kade, [Vector2(2150, 2640)], "sneak")
	var records : Vector2 = facility.room_center_px("west_records")
	map.set_zoom(map.zoom * 1.8)
	map.center_on(records + Vector2(0, 60))
	await wait(0.2)
	await _click_map(map.global_position + map.world_to_screen(records + Vector2(-40, 120)), 0.7)
	_screen.toggle_camera(facility.light_of_room("west_records"))
	await wait(0.7)
	callouts.add("feed", map.global_position + map.world_to_screen(records), "LIVE CAMERA", "what the room sees, now", Palette.BACKUP, Vector2(110, -70), 0.0, true)
	await wait(1.8)
	await still("feed")
	await wait(1.0)
	callouts.clear()
	unsay()
	await wait(0.3)
	pointer.visible = false
	_screen.toggle_camera(facility.light_of_room("west_records"))
	_screen.close()
	stop(kade)
	clock_seconds = -1.0


## Black. One line.
func _problem() -> void:
	if not shot("problem"):
		return
	callouts.clear_now()
	bars(true, 0.0)
	fade_to(1.0, 0.45)
	await wait(0.5)
	show_hud(false)
	show_card(LINES["problem"])
	mark("problem_card")
	await wait(2.2)
	await still("card")
	hide_card()
	await wait(0.5)


## Sam, a guard, walks up to the shut tunnel door and opens it: the intruder steps in. Then the two of them in the vault, taking the chalice, and away.
func _imposter() -> void:
	if not shot("imposter"):
		return
	callouts.clear_now()
	_power_all(true)
	_park_all_but([sam, kade])
	_only_lights([])
	see_all(true)
	bars(true, 0.0)
	var door : FacilityDoor = facility.doors[112]
	_shut(door)
	place(kade, Vector2(800, 2760), Vector2.RIGHT)
	kade.input.want_flashlight = false
	place(sam, Vector2(1010, 2420), Vector2.DOWN)
	sam.input.want_flashlight = true
	set_pov(sam)
	show_hud(false)
	walk(sam, [Vector2(1010, 2700)])
	frame(Vector2(920, 2690), 2.3)
	cut()
	fade_to(0.0, 0.6)
	glide(Vector2(935, 2735), 2.6, 6.0)
	await wait(0.6)
	say(LINES["not_alone"])
	await arrive(sam)
	look(sam, door.position)
	await wait(0.5)
	level.control.force_open(door)
	await wait(0.5)
	walk(kade, [Vector2(880, 2752), Vector2(935, 2770)])
	kade.input.want_flashlight = true
	await wait(0.5)
	look(sam, kade.global_position + Vector2(0, 20))
	look(kade, sam.global_position)
	await wait(0.4)
	mark("reveal")
	callouts.add("sam", sam, "IMPOSTER", "one of your own guards", Palette.ALARM, Vector2(80, -54))
	callouts.add("kade", kade, "INTRUDER", "", Palette.ALARM, Vector2(-80, 36))
	await wait(1.6)
	await still("door")
	unsay()
	await wait(0.4)
	say(LINES["imposter"])
	await wait(1.4)
	callouts.clear()
	# the vault
	place(kade, Vector2(1180, 2600), Vector2(1, -0.5))
	place(sam, Vector2(1220, 2650), Vector2(1, -0.2))
	light("west_vault", true)
	walk(kade, [Vector2(1285, 2500)])
	frame(Vector2(1280, 2575), 2.2)
	cut()
	await arrive(kade)
	look(kade, chalice.global_position)
	await wait(0.4)
	var items : Array[Item] = [load("res://game/items/artifacts/ruby_chalice.tres")]
	kade.inventory.set_items(items)
	kade.input.press_slot(0)
	chalice.visible = false
	await wait(0.6)
	await still("taken")
	look(kade, null)
	look(sam, null)
	walk(kade, [Vector2(1139, 2464), Vector2(990, 2464), Vector2(990, 2752), Vector2(875, 2752), Vector2(700, 2760)], "run")
	walk(sam, [Vector2(1139, 2464), Vector2(1010, 2464), Vector2(1010, 2752), Vector2(875, 2752), Vector2(760, 2760)], "run", 0.9)
	follow(kade, 2.2, Vector2(-60, 40), 0.5)
	await wait(2.7)
	unsay()
	fade_to(1.0, 0.8)
	await wait(0.9)


## The controls board.
func _controls() -> void:
	if not shot("controls"):
		return
	callouts.clear_now()
	show_hud(false)
	bars(false, 0.0)
	show_controls(true)
	fade_to(1.0, 0.0)
	fade_to(0.0, 0.4)
	await wait(2.2)
	await still("board")
	await wait(4.0)
	fade_to(1.0, 0.4)
	await wait(0.45)
	show_controls(false)


## The sign, and good luck.
func _luck() -> void:
	if not shot("luck"):
		return
	callouts.clear_now()
	show_hud(false)
	bars(true, 0.0)
	show_title(true)
	mark("sign")
	fade_to(0.0, 0.5)
	await wait(0.5)
	say(LINES["luck"])
	await wait(2.0)
	await still("end")
	fade_to(1.0, 1.0)
	await wait(1.1)
	unsay()


# ------------------------------------------------------------------ the console's cuts
## The pointer moves to a point on the console's screen and clicks.
func _click_map(at : Vector2, seconds : float) -> void:
	pointer.visible = true
	pointer.glide(at, seconds)
	await wait(seconds + 0.1)
	pointer.click()


## Cuts from the console to the intruder somewhere in the facility: placed at `from`, walking to `to`, the camera on `look_at`.
func _cut_to_kade(from : Vector2, to : Vector2, look_at : Vector2, zoom : float, gait : String) -> void:
	_screen.visible = false
	pointer.visible = false
	show_hud(false)
	place(kade, from, (to - from).normalized())
	kade.input.want_flashlight = true
	walk(kade, [to], gait)
	set_pov(kade)
	frame(look_at, zoom)
	cut()
	await wait(0.05)


## Back at the console, the screen as it was.
func _back_to_console() -> void:
	stop(kade)
	look(kade, null)
	set_pov(you)
	follow(you, 2.2, Vector2(0, -60), 0.0)
	show_hud(true)
	hud.chat_layer.visible = false
	_screen.visible = true
	cut()
	await wait(0.35)


# ------------------------------------------------------------------ helpers
func _relic(item_name : String, at : Vector2) -> Node2D:
	var pickup : Node2D = (load("res://game/pickups/pickup.tscn") as PackedScene).instantiate()
	pickup.item = load("res://game/items/artifacts/%s.tres" % item_name)
	pickup.position = at
	level.actors.add_child(pickup)
	return pickup


## Everyone not in the shot waits on the north pad, out of sight.
func _park_all_but(keep : Array) -> void:
	var spot : float = -900.0
	for actor : Player in [you, micah, rae, sam, kade]:
		spot += 300.0
		if keep.has(actor):
			continue
		place(actor, PARK + Vector2(spot, 0))
		actor.input.want_flashlight = false


func _power_all(on : bool) -> void:
	for generator : Generator in level.power.generators:
		level.power.set_generator(generator, Generator.State.RUNNING if on else Generator.State.OFF)


## Lights these rooms and no others (a wing's generator pays for a dozen lights at most: light them all and the grid switches them off again).
func _only_lights(rooms : Array) -> void:
	for room : String in facility.rooms:
		light(room, rooms.has(room))


func light(room : String, on : bool) -> void:
	var index : int = facility.light_of_room(room)
	if index >= 0:
		level.control.set_light_now(index, on)


## Shuts a door from off screen (the console rules let only a player at the door panel do it).
func _shut(door : FacilityDoor) -> void:
	var rule : Callable = level.control.can_operate
	level.control.can_operate = func(_peer : int, _function : String) -> bool: return true
	level.control.request_door(door, FacilityDoor.State.CLOSED)
	level.control.can_operate = rule


func _generator_named(generator_name : String) -> Generator:
	for generator : Generator in level.power.generators:
		if generator.name == generator_name:
			return generator
	return null


func _turret_near(at : Vector2) -> Turret:
	var best : Turret = null
	for turret : Turret in level.turrets.turrets:
		if best == null or turret.global_position.distance_to(at) < best.global_position.distance_to(at):
			best = turret
	return best


## The middle of an exit's rectangles, in the world.
func _exit_middle(exit_id : String) -> Vector2:
	var exits : Dictionary = facility.exits
	if exits.has(exit_id):
		var box : Rect2 = Rect2()
		var first : bool = true
		for rect : Rect2i in exits[exit_id]:
			var px : Rect2 = Rect2(facility.cell_to_world(rect.position), Vector2(rect.size) * (facility.cell_to_world(Vector2i(1, 1)) - facility.cell_to_world(Vector2i.ZERO)))
			box = px if first else box.merge(px)
			first = false
		return box.get_center()
	return Vector2(80, 2855)


func _give_guard_kit(actor : Player) -> void:
	var items : Array[Item] = []
	for path : String in GUARD_ITEMS:
		items.append(load(path))
	actor.inventory.set_items(items)
	actor.inventory.add_supply(NetworkTime.tick, 24 - actor.inventory.reserve_now()) #(a full belt of spare rounds each time)


func _process(delta : float) -> void:
	super(delta)
	if keep_kade_alive and kade != null and kade.health < 30.0 and kade.is_alive(): #(the turret's bursts would add up)
		kade.health = kade.starting_health
