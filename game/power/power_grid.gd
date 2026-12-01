class_name PowerGrid
extends Node

##The facility's power, owned by the lobby. Power is a flow, in points per second:
##  - Supply. Each running generator gives its output to its region (the wing of the room it stands in), and to nowhere else.
##    A portable generator (the technician's, PortableGeneratorItem) on the floor gives its output to the region it lies in while it runs: put down on
##    purpose it starts running; found lying about or fallen from a dead player it is off. It is started, stopped, shot and repaired like a facility generator.
##  - Load. Everything that is on takes its cost while it is on (PowerSettings: a closed door, a light, a camera, a turret). A light or a camera
##    is paid for by the region of its room, a turret by the region of the room it stands in (see TurretSystem).
##  - A wing runs on its own supply alone: with its generator down nothing in it can be switched on, and what was on goes off. No wing helps another.
##  - A shared region (FacilityRegion.shared: the atrium) needs no generator of its own: what it uses comes out of the spare power of any wing, and of
##    several together. So it can be powered from whichever wings are running. A room in no region ("") is shared too.
##  - Something can be switched on only if its cost fits in what is free for its region: available(region), checked by can_afford. A wing keeps free no
##    more than the other wings can still cover for the shared regions, so it never takes back power the atrium is using without somewhere else to get it.
##  - When supply drops (a generator shot down), the lobby switches things off until what is left fits again: first in each wing that is short, then in
##    the shared regions. First the category that comes first in PowerSettings.shed_order, and within it the thing that was switched on last.
##
##Every peer works out the same numbers itself, from the doors (FacilityControl already keeps them the same everywhere) and the generators' states,
##which only the lobby changes and which it sends to every peer when they change. Starting or repairing a generator: the player holds E on it
##(PlayerInteractor), and when the hold is done asks the lobby, which checks the player is a guard at the generator, alive, and has been holding for
##long enough, then starts it. Switching a door off when power runs short goes through FacilityControl.force_open, so the door opens on the same tick everywhere.
##Offline (the playground, tests) the local peer is the lobby, so the same path runs with no network.

signal changed #the supply or the load changed somewhere: numbers shown on screen should be read again
signal region_power_changed(region : String, powered : bool) ## on every peer: a wing got its first power, or lost the last of it (shared regions are not wings)
signal generator_switched(key : String, at : Vector2, running : bool, announce : bool) ## a generator (or a portable one) began or stopped running, on every peer. announce: it was just started (its engine is heard starting up), not running from the start
signal generator_worked(key : String, at : Vector2, work : int) ## on every peer: someone began holding E on a generator to start it (Work.CRANK: its starter is heard grinding) or to repair it (Work.REPAIR), or stopped (Work.NONE)

signal portable_changed(key : String) ## on every peer: a portable generator on the floor was started, stopped, damaged or repaired (its looks follow)

enum Work { NONE, CRANK, REPAIR } ## what is being done to a generator by hand, heard while E is held

const DEFAULT_SETTINGS : PowerSettings = preload("res://game/power/power_settings.tres")
const HOLD_SLACK_SECONDS : float = 0.6 #the lobby lets a hold be this much shorter than it should, for the time the messages take
const REACH_SLACK : float = 1.5 #the lobby's view of a player can be a few ticks behind, so its reach check is a little looser
const STALE_HOLD_SECONDS : float = 2.0 #a hold this much longer than it needs was never ended (its player left): the lobby lets it go
const PORTABLE_STOP_SECONDS : float = 2.0 #how long E is held to turn a running portable generator off (as Generator.stop_seconds)
const PORTABLE_REACH_PX : float = 1.2 * 44.0 #how close a player stands to work a portable generator (its Pickup's reach)

@export var facility : FacilityMap
@export var control : FacilityControl
@export var settings : PowerSettings = DEFAULT_SETTINGS

##(peer_id : int) -> Player or null. Set by the level; unset, the lobby does not check who works a generator (tests).
var player_of : Callable = Callable()

var generators : Array[Generator] = []
var portables : Dictionary = {} ## key -> {region, output, at, state (Generator.State), health}: the portable generators on the floor (PortableGeneratorItem). Every peer adds and removes them on the same tick (PickupControl)

var _loads : Dictionary = {} #key (String) -> {category, region, order}. A door's key is "door:<index>"
var _order : int = 0 #counts switch-ons, so the last one switched on goes first
var _local : Dictionary = {} #region -> its running region generators' output
var _powered : Dictionary = {} #wing -> true while it has any supply, as last counted (empty until the first count)
var _powered_counted : bool = false
var _load : Dictionary = {} #region -> what its loads take
var _holds : Dictionary = {} #lobby: peer id -> {index, since (msec)}: who is holding E on which generator
var _work : Dictionary = {} #every peer: generator index -> Work, while someone holds E to start or repair it (it is heard)
var _portable_holds : Dictionary = {} #lobby: peer id -> {key, since (msec), stop}: who is holding E on which portable generator
var _portable_work : Dictionary = {} #every peer: portable key -> Work (as _work)
var _early_portables : Dictionary = {} #client: portable key -> [state, health] the lobby sent before this peer had put it down
var _active : bool = true
var _built : bool = false
var _watching : bool = false #the doors' state_changed are connected (once, however often build() runs)
var _lights_watched : FacilityControl = null #the control whose light_changed is connected


##Finds the generators (under the map's Props, in scene order: the same on every peer), starts the ones set to start running, and counts the doors
##that are shut. Call once the map is built.
func build() -> void:
	generators.clear()
	_built = false
	_powered_counted = false
	if facility == null:
		return
	for node : Node in _descendants(facility.props_node):
		if node is Generator:
			var generator : Generator = node
			generator.grid = self
			generator.index = generators.size()
			generator.region = facility.region_at(facility.to_local(generator.global_position))
			generator.health = generator.max_health()
			generators.append(generator)
			generator.state = Generator.State.OFF
			_switch_state(generator, Generator.State.RUNNING if generator.starts_running else Generator.State.OFF, false) #(one running from the start hums, unannounced)
	_loads.clear()
	for door : FacilityDoor in facility.doors:
		if not _watching:
			door.state_changed.connect(_on_door_changed.bind(door))
		_on_door_changed(door.state, door, false)
	_watching = true
	if control != null:
		if control.lights_on.size() != facility.light_rooms.size():
			control.build_lights()
		if _lights_watched != control:
			control.light_changed.connect(_on_light_changed)
			control.camera_changed.connect(_on_camera_changed)
			control.turret_changed.connect(_on_turret_changed)
			_lights_watched = control
		for index in control.light_count():
			if control.is_light_on(index):
				_on_light_changed(index, true, false)
		for index in control.camera_count():
			if control.is_camera_on(index):
				_on_camera_changed(index, true, false)
		for index in control.turret_count():
			if control.is_turret_on(index):
				_on_turret_changed(index, true, false)
	_built = true
	_recount()


# ------------------------------------------------------------------ the numbers
##Region generators' output in this region now.
func local_supply(region : String) -> float:
	return _local.get(region, 0.0)


func load_of(region : String) -> float:
	return _load.get(region, 0.0)


##Is this region powered out of the wings' spare power (the atrium, and rooms in no region)?
func is_shared(region : String) -> bool:
	return region == "" or (facility != null and facility.regions.has(region) and facility.regions[region].get("shared", false))


##A wing's own power not in use by its own things (0 for a shared region).
func spare_of(region : String) -> float:
	return 0.0 if is_shared(region) else maxf(0.0, local_supply(region) - load_of(region))


##What the shared regions take from the wings: what they use beyond any generator lying in them (a portable one).
func borrowed(region : String) -> float:
	return maxf(0.0, load_of(region) - local_supply(region)) if is_shared(region) else 0.0


##The wings' spare power left after the shared regions have taken what they need (below zero while power is short).
func shared_free() -> float:
	var free : float = 0.0
	for region : String in _local:
		free += spare_of(region)
	for region : String in _load:
		free -= borrowed(region)
	return free


##The power still free for something new in this region.
func available(region : String) -> float:
	if is_shared(region):
		return maxf(0.0, local_supply(region) - load_of(region)) + maxf(0.0, shared_free())
	return maxf(0.0, minf(spare_of(region), shared_free()))


##The most this region could have: a wing its own generators, a shared region its own and every wing's.
func capacity(region : String) -> float:
	var most : float = local_supply(region)
	if is_shared(region):
		for other : String in _local:
			if not is_shared(other):
				most += local_supply(other)
	return most


##Has this wing any power at all?
func is_powered(region : String) -> bool:
	return local_supply(region) > 0.0


func can_afford(region : String, cost : float) -> bool:
	return cost <= available(region) + 0.0001

func cost_of(category : PowerSettings.Category) -> float:
	return settings.cost_of(category)


func door_cost() -> float:
	return settings.door_cost


func light_cost() -> float:
	return settings.light_cost


func camera_cost() -> float:
	return settings.camera_cost


func turret_cost() -> float:
	return settings.turret_cost


# ------------------------------------------------------------------ loads
##Something switched on. Safe to call again for something already on.
func add_load(key : String, category : PowerSettings.Category, region : String) -> void:
	if _loads.has(key):
		return
	_order += 1
	_loads[key] = {"category": category, "region": region, "order": _order}
	_recount()


func remove_load(key : String) -> void:
	if _loads.erase(key):
		_recount()


func has_load(key : String) -> bool:
	return _loads.has(key)


static func door_key(door : FacilityDoor) -> String:
	return "door:%d" % door.door_index


##Lobby: a door has been allowed to close and will on its tick. Its power is counted now, so two quick requests cannot both take the last of it.
func reserve_door(door : FacilityDoor) -> void:
	add_load(door_key(door), PowerSettings.Category.DOORS, facility.region_of_door(door))


static func light_key(index : int) -> String:
	return "light:%d" % index


##Lobby: a light has been allowed to come on and will on its tick. Its power is counted now (see reserve_door).
func reserve_light(index : int, region : String) -> void:
	add_load(light_key(index), PowerSettings.Category.LIGHTS, region)


static func camera_key(index : int) -> String:
	return "camera:%d" % index


##Lobby: a camera has been allowed to come on and will on its tick. Its power is counted now (see reserve_door).
func reserve_camera(index : int, region : String) -> void:
	add_load(camera_key(index), PowerSettings.Category.CAMERAS, region)


static func turret_key(index : int) -> String:
	return "turret:%d" % index


##Lobby: a turret has been allowed to come on and will on its tick. Its power is counted now (see reserve_door).
func reserve_turret(index : int, region : String) -> void:
	add_load(turret_key(index), PowerSettings.Category.TURRETS, region)


func _on_light_changed(index : int, on : bool, recount : bool = true) -> void:
	_on_room_switch_changed(light_key(index), PowerSettings.Category.LIGHTS, control.light_region(index), on, recount)


func _on_camera_changed(index : int, on : bool, recount : bool = true) -> void:
	_on_room_switch_changed(camera_key(index), PowerSettings.Category.CAMERAS, control.light_region(index), on, recount)


func _on_turret_changed(index : int, on : bool, recount : bool = true) -> void:
	_on_room_switch_changed(turret_key(index), PowerSettings.Category.TURRETS, control.turret_region(index), on, recount)


func _on_room_switch_changed(key : String, category : PowerSettings.Category, region : String, on : bool, recount : bool) -> void:
	if on:
		if not _loads.has(key):
			_order += 1
			_loads[key] = {"category": category, "region": region, "order": _order}
	else:
		_loads.erase(key)
	if recount:
		_recount()


func _on_door_changed(state : FacilityDoor.State, door : FacilityDoor, recount : bool = true) -> void:
	var key : String = door_key(door)
	if state == FacilityDoor.State.CLOSED: #a locked door is kept shut by its lock, not by power
		if not _loads.has(key):
			_order += 1
			_loads[key] = {"category": PowerSettings.Category.DOORS, "region": facility.region_of_door(door), "order": _order}
	else:
		_loads.erase(key)
	if recount:
		_recount()


# ------------------------------------------------------------------ generators: asked by any peer, decided by the lobby
##Holding E on a generator began (started = true) or stopped before it was done.
func request_hold(generator : Generator, started : bool) -> void:
	if not _active:
		return
	if _is_lobby():
		_decide_hold(multiplayer.get_unique_id(), generator.index, started)
	else:
		_hold_request.rpc_id(1, generator.index, started)


##The hold on a generator is done: start it (or repair it).
func request_finish(generator : Generator) -> void:
	if not _active:
		return
	if _is_lobby():
		_decide_finish(multiplayer.get_unique_id(), generator.index)
	else:
		_finish_request.rpc_id(1, generator.index)


##Lobby: a shot ended on a generator.
func damage_generator(generator : Generator, damage : float) -> void:
	if not _active or not _is_lobby() or generator.state == Generator.State.DESTROYED or damage <= 0.0:
		return
	var health : float = maxf(0.0, generator.health - damage)
	_set_generator(generator.index, Generator.State.DESTROYED if health <= 0.0 else generator.state, health)


##Lobby, and tests: sets a generator's state and health here and on every peer.
func set_generator(generator : Generator, state : Generator.State, health : float = -1.0) -> void:
	if _is_lobby():
		_set_generator(generator.index, state, generator.max_health() if health < 0.0 else health)


func _decide_hold(peer_id : int, index : int, started : bool) -> void:
	if index < 0 or index >= generators.size():
		return
	if started and _may_work(peer_id, generators[index]):
		_holds[peer_id] = {"index": index, "since": Time.get_ticks_msec(), "stop": generators[index].state == Generator.State.RUNNING}
	elif not started and _holds.has(peer_id) and _holds[peer_id]["index"] == index:
		_holds.erase(peer_id)
	_update_cranking()


func _decide_finish(peer_id : int, index : int) -> void:
	if index < 0 or index >= generators.size() or not _holds.has(peer_id) or _holds[peer_id]["index"] != index:
		return
	var generator : Generator = generators[index]
	var held : float = (Time.get_ticks_msec() - int(_holds[peer_id]["since"])) / 1000.0
	var stopping : bool = _holds[peer_id].get("stop", false)
	_holds.erase(peer_id)
	_update_cranking() #(before it starts: the starter stops as the engine catches)
	if stopping != (generator.state == Generator.State.RUNNING): #(someone else started or stopped it while this hold ran)
		return
	if held < generator.hold_seconds(null) - HOLD_SLACK_SECONDS or not _may_work(peer_id, generator):
		return
	if stopping:
		_set_generator(index, Generator.State.OFF, generator.health) #(its damage stays)
	else:
		_set_generator(index, Generator.State.RUNNING, generator.max_health())


##Lobby: is this peer's player a living player who may work the generator (see Generator.can_interact) at it (as the lobby sees them)? Unchecked while there is no way to find the player.
func _may_work(peer_id : int, generator : Generator) -> bool:
	if not player_of.is_valid():
		return true
	var player : Player = player_of.call(peer_id)
	if player == null or not is_instance_valid(player) or not player.is_alive() or not generator.can_interact(player):
		return false
	return generator.global_position.distance_to(player.global_position) <= (generator.reach_m * 44.0 + Generator.SIZE.x / 2.0) * REACH_SLACK


func _set_generator(index : int, state : int, health : float) -> void:
	_apply_generator(index, state, health)
	if not multiplayer.get_peers().is_empty():
		_generator_changed.rpc(index, state, health)
	_update_cranking() #(someone else may have started it, or shot it down, while a hold was cranking it)


# ------------------------------------------------------------------ heard while someone holds E on a generator: the starter cranking, or the repair
##Lobby: which generators are being worked on now (someone holds E to start one that is off, or to repair a shot-down one), told to every peer when it changes.
func _update_cranking() -> void:
	if not _active or not _is_lobby():
		return
	var now : Dictionary = {}
	for peer_id : int in _holds:
		var hold : Dictionary = _holds[peer_id]
		var index : int = hold["index"]
		if hold.get("stop", false) or index < 0 or index >= generators.size():
			continue
		match generators[index].state:
			Generator.State.OFF: now[index] = Work.CRANK
			Generator.State.DESTROYED: now[index] = Work.REPAIR
	for index : int in _work.keys():
		if not now.has(index):
			_set_work(index, Work.NONE)
	for index : int in now:
		if _work.get(index, Work.NONE) != now[index]:
			_set_work(index, now[index])


func _set_work(index : int, work : Work) -> void:
	_apply_work(index, work)
	if not multiplayer.get_peers().is_empty():
		_work_remote.rpc(index, work)


func _apply_work(index : int, work : Work) -> void:
	if index < 0 or index >= generators.size() or _work.get(index, Work.NONE) == work:
		return
	if work == Work.NONE:
		_work.erase(index)
	else:
		_work[index] = work
	generator_worked.emit(generator_key(generators[index]), generators[index].global_position, work)


##What is being done to this generator by hand now (every peer): NONE, CRANK (being started) or REPAIR.
func work_on(generator : Generator) -> Work:
	return _work.get(generator.index, Work.NONE)


##Is someone cranking this generator's starter now (every peer)?
func is_cranking(generator : Generator) -> bool:
	return work_on(generator) == Work.CRANK


##Lobby: lets go of holds that were never ended (a player who left mid-hold), so their starter does not crank on for ever.
func _process(_delta : float) -> void:
	if not _active or not _is_lobby():
		return
	var now_msec : int = Time.get_ticks_msec()
	if not _portable_holds.is_empty():
		var stale_portables : Array = []
		for peer_id : int in _portable_holds:
			var hold : Dictionary = _portable_holds[peer_id]
			if (now_msec - int(hold["since"])) / 1000.0 > portable_hold_seconds(hold["key"]) + STALE_HOLD_SECONDS:
				stale_portables.append(peer_id)
		for peer_id : int in stale_portables:
			_portable_holds.erase(peer_id)
		if not stale_portables.is_empty():
			_update_portable_work()
	if _holds.is_empty():
		return
	var stale : Array = []
	for peer_id : int in _holds:
		var index : int = _holds[peer_id]["index"]
		var longest : float = generators[index].hold_seconds(null) + STALE_HOLD_SECONDS if index >= 0 and index < generators.size() else 0.0
		if (now_msec - int(_holds[peer_id]["since"])) / 1000.0 > longest:
			stale.append(peer_id)
	if stale.is_empty():
		return
	for peer_id : int in stale:
		_holds.erase(peer_id)
	_update_cranking()


func _apply_generator(index : int, state : int, health : float) -> void:
	if index < 0 or index >= generators.size():
		return
	var generator : Generator = generators[index]
	generator.health = health
	_switch_state(generator, state as Generator.State, true)
	_recount() #(cheap; also picks up an output changed by hand, in a test or the debug console)


##Lobby only: sends every generator's state to every peer. Called when the game starts, next to FacilityControl.broadcast_snapshot().
func broadcast_snapshot() -> void:
	if not _active or not _is_lobby() or multiplayer.get_peers().is_empty():
		return
	var states : PackedByteArray = PackedByteArray()
	var healths : PackedFloat32Array = PackedFloat32Array()
	for generator in generators:
		states.append(generator.state)
		healths.append(generator.health)
	_receive_snapshot.rpc(states, healths)


##Stops sending and applying changes. Call it when the game starts to end, before the node is freed (see NetworkUnloader).
func quiesce() -> void:
	_active = false
	_holds.clear()
	for index : int in _work.keys(): #(the starters and repairs fall silent)
		_apply_work(index, Work.NONE)
	_portable_holds.clear()
	for key : String in _portable_work.keys():
		_apply_portable_work(key, Work.NONE)


static func generator_key(generator : Generator) -> String:
	return "generator:%d" % generator.index


## Sets a generator's state and tells the sound when it starts or stops running. announce: a start heard as one (not a snapshot catching up).
func _switch_state(generator : Generator, state : Generator.State, announce : bool) -> void:
	var was_running : bool = generator.is_running()
	generator.state = state
	if was_running != generator.is_running():
		generator_switched.emit(generator_key(generator), generator.global_position, generator.is_running(), announce and generator.is_running())


# ------------------------------------------------------------------ portable generators (every peer, on the tick PickupControl puts one down or takes it up)
##A portable generator came to lie here (PortableGeneratorItem.on_floor). While it runs it adds its output to the region it stands in ("" is the rooms in no
##region). running: put down on purpose by a player; one found lying about or fallen from a dead player is off until someone starts it.
##Like a facility generator, anyone starts or stops it by holding E, a shot damages it, and a guard repairs one shot down; the lobby decides, and says so to every peer.
func add_portable(key : String, region : String, output : float, at : Vector2, running : bool = true) -> void:
	var health : float = portable_max_health()
	portables[key] = {"region": region, "output": output, "at": at, "state": Generator.State.RUNNING if running else Generator.State.OFF, "health": health}
	if _early_portables.has(key): #(the lobby changed it before this peer had it down: a shot straight after it landed)
		portables[key]["state"] = _early_portables[key][0]
		portables[key]["health"] = _early_portables[key][1]
		_early_portables.erase(key)
	_recount()
	if is_portable_running(key):
		generator_switched.emit(key, at, true, true)


func remove_portable(key : String) -> void:
	if not portables.has(key):
		return
	var at : Vector2 = portables[key]["at"]
	var was_running : bool = is_portable_running(key)
	portables.erase(key)
	for peer_id : int in _portable_holds.keys():
		if _portable_holds[peer_id]["key"] == key:
			_portable_holds.erase(peer_id)
	_apply_portable_work(key, Work.NONE, at)
	_recount() #(the lobby switches things off if the region now has too little)
	if was_running:
		generator_switched.emit(key, at, false, false)


func is_portable_running(key : String) -> bool:
	return portables.has(key) and portables[key]["state"] == Generator.State.RUNNING


## Generator.State of a portable generator on the floor, or -1 for none.
func portable_state(key : String) -> int:
	return int(portables[key]["state"]) if portables.has(key) else -1


func portable_health(key : String) -> float:
	return float(portables[key]["health"]) if portables.has(key) else 0.0


func portable_max_health() -> float:
	return settings.generator_health if settings != null else DEFAULT_SETTINGS.generator_health


## How long E is held on a portable generator: to turn it off, to repair it, or to start it.
func portable_hold_seconds(key : String) -> float:
	match portable_state(key):
		Generator.State.RUNNING: return PORTABLE_STOP_SECONDS
		Generator.State.DESTROYED: return settings.repair_seconds if settings != null else DEFAULT_SETTINGS.repair_seconds
	return settings.start_seconds if settings != null else DEFAULT_SETTINGS.start_seconds


## Anyone starts or stops one; only a guard repairs one shot down (a player with no role, in the playground, counts as one). As Generator.can_interact.
func can_work_portable(key : String, player : Node) -> bool:
	if not portables.has(key):
		return false
	if portable_state(key) != Generator.State.DESTROYED:
		return true
	var role : Role = player.get("role")
	return role == null or role.kind == Role.Kind.GUARD


func request_portable_hold(key : String, started : bool) -> void:
	if not _active:
		return
	if _is_lobby():
		_decide_portable_hold(multiplayer.get_unique_id(), key, started)
	else:
		_portable_hold_request.rpc_id(1, key, started)


func request_portable_finish(key : String) -> void:
	if not _active:
		return
	if _is_lobby():
		_decide_portable_finish(multiplayer.get_unique_id(), key)
	else:
		_portable_finish_request.rpc_id(1, key)


## Lobby: a shot ended on a portable generator.
func damage_portable(key : String, damage : float) -> void:
	if not _active or not _is_lobby() or not portables.has(key) or portable_state(key) == Generator.State.DESTROYED or damage <= 0.0:
		return
	var health : float = maxf(0.0, portable_health(key) - damage)
	_set_portable(key, Generator.State.DESTROYED if health <= 0.0 else portable_state(key), health)


## Lobby, and tests: sets a portable generator's state and health here and on every peer.
func set_portable(key : String, state : Generator.State, health : float = -1.0) -> void:
	if _is_lobby() and portables.has(key):
		_set_portable(key, state, portable_max_health() if health < 0.0 else health)


func _decide_portable_hold(peer_id : int, key : String, started : bool) -> void:
	if not portables.has(key):
		return
	if started and _may_work_portable(peer_id, key):
		_portable_holds[peer_id] = {"key": key, "since": Time.get_ticks_msec(), "stop": is_portable_running(key)}
	elif not started and _portable_holds.has(peer_id) and _portable_holds[peer_id]["key"] == key:
		_portable_holds.erase(peer_id)
	_update_portable_work()


func _decide_portable_finish(peer_id : int, key : String) -> void:
	if not portables.has(key) or not _portable_holds.has(peer_id) or _portable_holds[peer_id]["key"] != key:
		return
	var held : float = (Time.get_ticks_msec() - int(_portable_holds[peer_id]["since"])) / 1000.0
	var stopping : bool = _portable_holds[peer_id]["stop"]
	_portable_holds.erase(peer_id)
	_update_portable_work()
	if stopping != is_portable_running(key): #(someone else started or stopped it while this hold ran)
		return
	if held < portable_hold_seconds(key) - HOLD_SLACK_SECONDS or not _may_work_portable(peer_id, key):
		return
	if stopping:
		_set_portable(key, Generator.State.OFF, portable_health(key)) #(its damage stays)
	else:
		_set_portable(key, Generator.State.RUNNING, portable_max_health())


func _may_work_portable(peer_id : int, key : String) -> bool:
	if not player_of.is_valid():
		return true
	var player : Player = player_of.call(peer_id)
	if player == null or not is_instance_valid(player) or not player.is_alive() or not can_work_portable(key, player):
		return false
	return (portables[key]["at"] as Vector2).distance_to(player.global_position) <= PORTABLE_REACH_PX * REACH_SLACK


func _set_portable(key : String, state : int, health : float) -> void:
	_apply_portable(key, state, health)
	if not multiplayer.get_peers().is_empty():
		_portable_changed.rpc(key, state, health)
	_update_portable_work()


func _apply_portable(key : String, state : int, health : float) -> void:
	if not portables.has(key):
		return
	var was_running : bool = is_portable_running(key)
	portables[key]["state"] = state
	portables[key]["health"] = health
	_recount()
	if was_running != is_portable_running(key):
		generator_switched.emit(key, portables[key]["at"], is_portable_running(key), is_portable_running(key))
	portable_changed.emit(key)


## Lobby: which portable generators are being started or repaired by hand now (heard, as for a facility generator).
func _update_portable_work() -> void:
	if not _active or not _is_lobby():
		return
	var now : Dictionary = {}
	for peer_id : int in _portable_holds:
		var hold : Dictionary = _portable_holds[peer_id]
		if hold["stop"] or not portables.has(hold["key"]):
			continue
		match portable_state(hold["key"]):
			Generator.State.OFF: now[hold["key"]] = Work.CRANK
			Generator.State.DESTROYED: now[hold["key"]] = Work.REPAIR
	for key : String in _portable_work.keys():
		if not now.has(key):
			_set_portable_work(key, Work.NONE)
	for key : String in now:
		if _portable_work.get(key, Work.NONE) != now[key]:
			_set_portable_work(key, now[key])


func _set_portable_work(key : String, work : Work) -> void:
	_apply_portable_work(key, work)
	if not multiplayer.get_peers().is_empty():
		_portable_work_remote.rpc(key, work)


func _apply_portable_work(key : String, work : Work, at : Vector2 = Vector2.INF) -> void:
	if _portable_work.get(key, Work.NONE) == work:
		return
	if at == Vector2.INF:
		if not portables.has(key):
			return
		at = portables[key]["at"]
	if work == Work.NONE:
		_portable_work.erase(key)
	else:
		_portable_work[key] = work
	generator_worked.emit(key, at, work)


# ------------------------------------------------------------------ counting, and switching off when short
func _recount() -> void:
	if not _built:
		return
	_local.clear()
	for generator in generators:
		if generator.region != "":
			_local[generator.region] = _local.get(generator.region, 0.0) + generator.supply()
	for key : String in portables:
		var portable : Dictionary = portables[key]
		if portable.get("state", Generator.State.RUNNING) == Generator.State.RUNNING:
			_local[portable["region"]] = _local.get(portable["region"], 0.0) + float(portable["output"])
	_load.clear()
	for key : String in _loads:
		var entry : Dictionary = _loads[key]
		_load[entry["region"]] = _load.get(entry["region"], 0.0) + settings.cost_of(entry["category"])
	if _active and _is_lobby():
		_shed()
	changed.emit()
	_report_power()


##Says which wings got power or lost it since the last count. The first count (the match's start) says nothing.
func _report_power() -> void:
	if facility == null:
		return
	for region : String in facility.regions:
		if is_shared(region):
			continue
		var powered : bool = is_powered(region)
		var before : bool = _powered.get(region, false)
		_powered[region] = powered
		if _powered_counted and _active and powered != before:
			region_power_changed.emit(region, powered)
	_powered_counted = true


##Lobby: switches things off until what is left fits. First every wing that uses more than it makes (a wing with its generator down loses everything),
##then, while the shared regions need more than the wings can spare, their things. Each time the load that goes first (shed_order, then the last switched on).
func _shed() -> void:
	var guard : int = _loads.size()
	while guard > 0:
		guard -= 1
		var victim : String = _next_to_shed(func(region : String) -> bool: return not is_shared(region) and load_of(region) > local_supply(region) + 0.0001)
		if victim == "" and shared_free() < -0.0001:
			victim = _next_to_shed(func(region : String) -> bool: return borrowed(region) > 0.0)
		if victim == "":
			return
		_switch_off(victim)


func _next_to_shed(short : Callable) -> String:
	var victim : String = ""
	var best_rank : int = 0
	var best_order : int = 0
	for key : String in _loads:
		var entry : Dictionary = _loads[key]
		if not short.call(entry["region"]):
			continue
		var rank : int = settings.shed_rank(entry["category"])
		if victim == "" or rank < best_rank or (rank == best_rank and int(entry["order"]) > best_order):
			victim = key
			best_rank = rank
			best_order = entry["order"]
	return victim

func _switch_off(key : String) -> void:
	var entry : Dictionary = _loads[key]
	_loads.erase(key)
	_load[entry["region"]] = _load.get(entry["region"], 0.0) - settings.cost_of(entry["category"])
	if entry["category"] == PowerSettings.Category.DOORS:
		var index : int = int(key.get_slice(":", 1))
		if control != null and index >= 0 and index < facility.doors.size():
			control.force_open(facility.doors[index])
		elif index >= 0 and index < facility.doors.size():
			facility.doors[index].state = FacilityDoor.State.OPEN #(no control: a bare test)
	elif entry["category"] == PowerSettings.Category.LIGHTS and control != null:
		control.force_light_off(int(key.get_slice(":", 1))) #(only the lobby sheds, so this is the lobby)
	elif entry["category"] == PowerSettings.Category.CAMERAS and control != null:
		control.force_camera_off(int(key.get_slice(":", 1)))
	elif entry["category"] == PowerSettings.Category.TURRETS and control != null:
		control.force_turret_off(int(key.get_slice(":", 1)))


func _is_lobby() -> bool:
	return multiplayer.multiplayer_peer == null or multiplayer.is_server()


func _descendants(node : Node) -> Array[Node]:
	var result : Array[Node] = []
	if node == null:
		return result
	for child : Node in node.get_children():
		result.append(child)
		result.append_array(_descendants(child))
	return result


@rpc("any_peer", "call_remote", "reliable")
func _hold_request(index : int, started : bool) -> void:
	if _active and multiplayer.is_server():
		_decide_hold(multiplayer.get_remote_sender_id(), index, started)


@rpc("any_peer", "call_remote", "reliable")
func _finish_request(index : int) -> void:
	if _active and multiplayer.is_server():
		_decide_finish(multiplayer.get_remote_sender_id(), index)


@rpc("authority", "call_remote", "reliable")
func _work_remote(index : int, work : int) -> void:
	if _active and work >= Work.NONE and work <= Work.REPAIR:
		_apply_work(index, work as Work)


@rpc("authority", "call_remote", "reliable")
func _generator_changed(index : int, state : int, health : float) -> void:
	if _active:
		_apply_generator(index, state, health)


@rpc("any_peer", "call_remote", "reliable")
func _portable_hold_request(key : String, started : bool) -> void:
	if _active and multiplayer.is_server():
		_decide_portable_hold(multiplayer.get_remote_sender_id(), key, started)


@rpc("any_peer", "call_remote", "reliable")
func _portable_finish_request(key : String) -> void:
	if _active and multiplayer.is_server():
		_decide_portable_finish(multiplayer.get_remote_sender_id(), key)


@rpc("authority", "call_remote", "reliable")
func _portable_changed(key : String, state : int, health : float) -> void:
	if not _active or state < Generator.State.OFF or state > Generator.State.DESTROYED:
		return
	if portables.has(key):
		_apply_portable(key, state, health)
	else:
		_early_portables[key] = [state, health]


@rpc("authority", "call_remote", "reliable")
func _portable_work_remote(key : String, work : int) -> void:
	if _active and work >= Work.NONE and work <= Work.REPAIR:
		_apply_portable_work(key, work as Work)


@rpc("authority", "call_remote", "reliable")
func _receive_snapshot(states : PackedByteArray, healths : PackedFloat32Array) -> void:
	if not _active:
		return
	for i in mini(states.size(), generators.size()):
		generators[i].health = healths[i] if i < healths.size() else generators[i].max_health()
		_switch_state(generators[i], states[i] as Generator.State, false)
	_recount()
