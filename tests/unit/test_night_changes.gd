extends Node

## Doors worn down by a full magazine (through real shots), the facility alerts in the chat, spoken words stacking instead of covering each other,
## and the guns' and portable generator's pictures.
##   Godot_console.exe --headless --path . res://tests/unit/test_night_changes.tscn

const SETTLE : int = 100000 #a tick far ahead: every scheduled change is due

var _failures : int = 0


class QuietSound extends SoundSystem:
	func _ready() -> void:
		chat_voice = load("res://game/audio/definitions/chat_voice.tres")
	func play(_def : SoundDef, _at : Vector2, _own : bool = false, _cue : bool = true) -> float:
		return 0.5
	func audibility(_def : SoundDef, _at : Vector2, _own : bool = false) -> float:
		return 0.5


func check(ok : bool, what : String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failures += 1


func _ready() -> void:
	await _test_doors()
	await _test_alerts_and_speech()
	_test_item_art()
	print("RESULT: %s (%d failures)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(_failures)


func _test_doors() -> void:
	print("a full magazine opens a shut door")
	var map : FacilityMap = (load("res://game/environment/facility_map.tscn") as PackedScene).instantiate()
	map.doors_start = FacilityDoor.State.OPEN
	add_child(map)
	var control : FacilityControl = FacilityControl.new()
	control.facility = map
	add_child(control)
	var hitscan : HitscanManager = HitscanManager.new()
	hitscan.lag_compensator = LagCompensator.new()
	add_child(hitscan.lag_compensator)
	add_child(hitscan)
	var struck : Array = []
	hitscan.door_shot.connect(func(door : FacilityDoor, _shooter : Node) -> void: struck.append(door))

	var door : FacilityDoor = null
	for candidate : FacilityDoor in map.doors:
		if candidate.horizontal:
			door = candidate
			break
	door.state = FacilityDoor.State.CLOSED
	for i in 3:
		await get_tree().physics_frame

	var shotgun : Gun = load("res://game/items/guns/shotgun.tres")
	hitscan.fire(self, 1, door.global_position + Vector2(0, 40), Vector2.UP, 1000, shotgun.damage, 300.0, 0, Color.WHITE, shotgun.pellets, shotgun.spread_degrees)
	check(struck == [door], "a shot with several pellets counts once against a door (%d)" % struck.size())

	for gun_name : String in ["pistol", "pistol_suppressed", "shotgun"]:
		var gun : Gun = load("res://game/items/guns/%s.tres" % gun_name)
		door.state = FacilityDoor.State.CLOSED
		for i in gun.magazine_size - 1:
			control.shoot_door(door, 1.0 / gun.magazine_size)
		control._apply_due(NetworkTime.tick + SETTLE)
		check(door.state == FacilityDoor.State.CLOSED and door.wear > 0.0 and door.get_node_or_null("Damage") != null, "%s: %d of %d shots leave it shut and damaged" % [gun_name, gun.magazine_size - 1, gun.magazine_size])
		control.shoot_door(door, 1.0 / gun.magazine_size)
		control._apply_due(NetworkTime.tick + SETTLE)
		check(door.state == FacilityDoor.State.OPEN and door.wear == 0.0, "%s: the last one opens it, and the damage is gone" % gun_name)

	door.state = FacilityDoor.State.LOCKED
	control.shoot_door(door, 1.0)
	control._apply_due(NetworkTime.tick + SETTLE)
	check(door.state == FacilityDoor.State.LOCKED and door.wear == 0.0, "a locked door takes no damage")
	map.queue_free()
	control.queue_free()
	hitscan.queue_free()
	await get_tree().process_frame


func _test_alerts_and_speech() -> void:
	print("alerts in the chat")
	var player : Player = (load("res://game/player/player.tscn") as PackedScene).instantiate()
	add_child(player)
	var other : Player = (load("res://game/player/player.tscn") as PackedScene).instantiate()
	add_child(other)
	other.global_position = player.global_position + Vector2(30, 0)
	var relay : ChatRelay = ChatRelay.new()
	add_child(relay)
	var hud : CanvasLayer = (load("res://game/player_hud/player_hud.tscn") as PackedScene).instantiate()
	add_child(hud)
	await get_tree().process_frame
	var chat : ChatWindow = hud.chat
	chat.alert("nothing yet", Palette.ALARM)
	hud.bind_chat(relay, player, [0, 1] as Array[int])
	check((chat._history[0] as Array).is_empty(), "with no chat there is no alert")
	chat.idle_hide_seconds = 0.2
	await get_tree().create_timer(0.4).timeout
	chat.alert("NORTH WING: power is DOWN", Palette.ALARM)
	check((chat._history[0] as Array).size() == 1 and (chat._history[1] as Array).size() == 1 and "power is DOWN" in String(chat._history[1][0]), "an alert goes into every channel's log")
	check(not chat.is_faded(), "and brings a faded chat back")

	print("spoken words")
	var bubbles : SpeechBubbles = hud.speech_bubbles
	bubbles.sound = QuietSound.new()
	bubbles.add_child(bubbles.sound)
	bubbles.player_of = func(id : int) -> Player: return player if id == 1 else other
	bubbles.say(1, "they went into the vault")
	bubbles.say(2, "which way did they go")
	for i in 20:
		await get_tree().process_frame
	var labels : Array = bubbles.get_children().filter(func(n : Node) -> bool: return n is Label and (n as Label).visible)
	check(labels.size() == 2, "both are floating text (%d labels)" % labels.size())
	if labels.size() == 2:
		check(not (labels[0] as Label).get_global_rect().intersects((labels[1] as Label).get_global_rect()), "two people standing close do not cover each other's words")
		check((labels[0] as Label).get_theme_stylebox("normal") is StyleBoxEmpty, "with no box behind them")
	hud.queue_free()
	player.queue_free()
	other.queue_free()
	relay.queue_free()


func _test_item_art() -> void:
	print("item pictures")
	for path : String in ["res://game/items/guns/pistol.tres", "res://game/items/guns/pistol_suppressed.tres", "res://game/items/guns/shotgun.tres", "res://game/items/portable_generator/portable_generator.tres"]:
		var item : Item = load(path)
		check(item.icon != null and item.icon.resource_path.get_extension() == "png" and item.icon.get_width() == 256, "%s has its own detailed picture" % item.item_name)
