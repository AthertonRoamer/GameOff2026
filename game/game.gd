class_name Game
extends Node2D

##Main game scene. Set player_scene on $Spawner once a player scene exists, then set
##game_manager_scene to rollback_game_manager.tscn and game_scene to this scene in a Configuration resource.
##The world itself (map, darkness, projectiles, doors, consoles) is the Level, shared with the playground. Players are spawned into its actors
##node, so they are y-sorted with the rest of the facility.
##DebugRemover (the first child) turns every debug setting in this scene off when it is enabled; see game/debug/debug_remover.gd.
##
##Roles and teams: when the game loads, the lobby randomly gives every member a role (public) and a team (secret), see RoleAssigner.
##Each client asks the lobby for its share before it spawns the players; the lobby spawns its own copies once every client has spawned.
##The game reports itself loaded only once it has spawned them
##(is_setup_complete, waited for by RollbackGameManager), so every peer has its players before the shared start tick.

const DEBUG_SETTINGS : Array[StringName] = [&"debug_respawn_dead_players", &"debug_show_role_rings", &"debug_show_team_rings", &"debug_skip_phases"] #turned off by DebugRemover

signal setup_complete #the players have been spawned with their roles and teams
signal play_started #every peer: the phases are over and the players can move (the shift clock starts now)

@export_group("Roles and teams")
@export var guard_roles : Array[Role] = [] #every guard gets a different one while they last
@export var intruder_roles : Array[Role] = []
@export var intruder_count : int = 1
@export var attacking_guard_count : int = 1 #guards who are secretly attackers. At least one guard always defends
@export var min_players_for_attacking_guards : int = 4 #with fewer players no guard secretly attacks (three players: two loyal guards and one intruder)
@export var two_attacking_guards_min_players : int = 7 #with this many players or more, two guards secretly attack
@export var intruders_know_attackers : bool = true #intruders are told which guards are secretly on their side
@export var attacking_guards_know_each_other : bool = true #secretly attacking guards are told about each other (the role reveal shows the imposters to each other and to the intruder)

@export_group("Intruder deployment")
@export var delayed_intruder_spawn : bool = true ## intruders come into the match some seconds after play begins. Off: they start with everyone
@export_range(0.0, 600.0, 1.0, "suffix:s") var intruder_spawn_delay_seconds : float = 45.0 ## how long they wait, unless their player count has its own below
@export var intruder_spawn_delay_by_player_count : Dictionary[int, float] = {3: 20.0} ## player count -> seconds: overrides the wait above for that many players
## While they wait, intruders stand hidden in the spawn room they picked (nothing can see, hit or touch them, and they cannot act), watch the imposter (seeing what they
## see) and can chat with them. With no imposter to watch (too few players, or not told who it is, or dead) they see from their spawn.

@export_group("Debug")
@export var debug_respawn_dead_players : bool = false #hides dead players and revives them (full health) after 3 seconds
@export var debug_show_role_rings : bool = false #a ring in each player's role colour
@export var debug_show_team_rings : bool = false #green rings around defenders, red around attackers. Every peer is told every team for this
@export var debug_skip_phases : bool = false #play begins on the start tick, without the phases (role reveal...) before it

@onready var level : NightShiftLevel = $Level
@onready var spawner : RollbackPlayerSpawner = $Spawner
@onready var player_setup : PlayerSetup = $PlayerSetup
@onready var player_hud : CanvasLayer = $PlayerHud
@onready var lag_compensator : LagCompensator = $LagCompensator
@onready var game_clock : GameClock = $GameClock
@onready var match_director : MatchDirector = $MatchDirector
@onready var end_screen : EndScreen = $EndScreen
@onready var pickups : PickupControl = $PickupControl
@onready var artifact_placer : ArtifactPlacer = $ArtifactPlacer
@onready var ammo_placer : AmmoPlacer = $AmmoPlacer
@onready var item_spawner : ItemSpawner = $ItemSpawner #items found lying in the item rooms, rolled once when the match loads
@onready var gadgets : GadgetSystem = $Gadgets #smoke, tripwires, coms hackers, and the carried night vision and radar
@onready var abilities : AbilityControl = $AbilityControl #what the roles can do: revive, vents
@onready var target_chooser : TargetArtifactChooser = $TargetArtifactChooser
@onready var exit_chooser : DesignatedExitChooser = $DesignatedExitChooser
@onready var artifact_escape : ArtifactEscape = $ArtifactEscape
@onready var phases : MatchPhases = $MatchPhases
@onready var chat_relay : ChatRelay = $ChatRelay #the text chat: the lobby passes each message to the players on its channel only
@onready var map_intel : MapIntel = $MapIntel #what every map shows, and the pings
@onready var spectator : Spectator = $Spectator #once this peer's player is dead, its camera follows a living one

var started : bool = false #play has begun: the phases are over. (The test harness waits for this)

var settings : MatchSettings = MatchSettings.new() #what the host chose for this match: the map, debug, the mode (see MatchSetupPanel)
var deathmatch : DeathmatchMode #only in a deathmatch: the kills, the five minutes, the result
var role_assigner : RoleAssigner = RoleAssigner.new()
var assignment : Dictionary = {} #lobby: every member's role and team. The win check will use it
var _roles : Dictionary = {} #member id -> role index, every member
var _known_teams : Dictionary = {} #member id -> Team, only the teams this peer may know
var _imposter_count : int = 0 #how many guards are secretly attackers: public, every peer is told the number (not who)
var _artifact_picks : PackedInt32Array = PackedInt32Array() #lobby: which artifact goes on each location, see ArtifactPlacer
var _item_spawns : Dictionary = {"items": PackedInt32Array(), "at": PackedVector2Array()} #lobby: which item lies where, see ItemSpawner
var _target_artifact : int = -1 #lobby: the artifact the attackers are after, see TargetArtifactChooser
var _designated_exit : String = "" #lobby: the exit the attackers must leave by, see DesignatedExitChooser
var _setup_complete : bool = false
var _spawned_members : Dictionary = {} #lobby: members whose game has spawned the players
var _deploy_tick : int = -1 #the tick the waiting intruders come in (the same on every peer), -1 while nobody waits


##The match setup is applied here, before the children are ready: the map is swapped and debug switched off (DebugRemover strips it when its own _ready runs) before anything reads them.
func _enter_tree() -> void:
	if get_parent() is GameManager:
		settings = MatchSettings.from_dict((get_parent() as GameManager).lobby.match_settings)
	_choose_map(settings.map_option())
	if not settings.debug:
		$DebugRemover.enabled = true


## Puts the chosen map in the level where the first one stands (the nodes that point at the map are pointed at the new one) and says where the players start.
func _choose_map(option : MapOption) -> void:
	var level_node : NightShiftLevel = $Level
	var current : FacilityMap = level_node.get_node("FacilityMap")
	if option.scene_path != "" and option.scene_path != current.scene_file_path:
		var chosen : FacilityMap = (load(option.scene_path) as PackedScene).instantiate()
		chosen.doors_start = current.doors_start
		current.name = &"ReplacedMap"
		chosen.name = &"FacilityMap"
		level_node.add_child(chosen)
		level_node.move_child(chosen, current.get_index())
		for node_name : String in ["FacilityControl", "UtilityConsoles", "Sound", "PowerGrid", "RoomLights", "Turrets"]: #(every node of the level that points at the map)
			level_node.get_node(node_name).facility = chosen
		current.free()
	level_node.spawn_room = option.spawn_room


func _ready() -> void:
	spawner.spawn_parent = level.actors
	spawner.player_spawned.connect(_on_player_spawned)
	level.player_lookup = func(peer_id : int) -> Player: return spawner.players.get(peer_id)
	pickups.spawn_parent = level.actors
	pickups.player_lookup = level.player_lookup
	pickups.power = level.power #a portable generator put down runs on the grid
	pickups.rule_for = func(item : Item) -> Callable: return artifact_placer._can_player_carry if item is Artifact else Callable() #a dropped relic keeps its rule: defenders still can't take it
	item_spawner.facility = level.facility
	gadgets.facility = level.facility
	gadgets.players = _players_in_world #(radar)
	gadgets.player_lookup = level.player_lookup
	gadgets.local_player = func() -> Player: return spawner.local_player if is_instance_valid(spawner.local_player) else null
	gadgets.chat = chat_relay
	gadgets.map_intel = map_intel
	gadgets.sight = $PlayerSight
	level.hitscan.world_collision_mask |= FacilityTileSet.GADGET_LAYER #(a shot can break a coms hacker)
	abilities.pickups = pickups
	abilities.players = _players_in_world
	abilities.player_lookup = level.player_lookup
	abilities.build(level.facility)
	artifact_escape.facility = level.facility
	artifact_escape.players = _players_in_world
	level.projectiles.lag_compensator = lag_compensator
	level.projectiles.can_hit = func(target : Node) -> bool: return target.is_alive() and not target.get(&"waiting_to_deploy")
	level.projectiles.projectile_hit.connect(_on_projectile_hit)
	player_setup.lag_compensator = lag_compensator
	player_setup.projectile_manager = level.projectiles
	player_setup.hitscan_manager = level.hitscan
	level.hitscan.lag_compensator = lag_compensator
	level.hitscan.can_hit = func(target : Node) -> bool: return target.is_alive() and not target.get(&"waiting_to_deploy")
	level.hitscan.targets = _players_in_world
	level.hitscan.player_of = func(peer_id : int) -> Player: return spawner.players.get(peer_id)
	level.turrets.players = _players_in_world #who the turrets watch for (intruders only, once they have deployed)
	level.hitscan.sight = $PlayerSight.visibility #shots and bullets are only seen as well as the local player can see where they are
	level.projectiles.sight = $PlayerSight.visibility
	level.blood.sight = $PlayerSight.visibility #and so is blood on the floor
	pickups.sight = $PlayerSight.visibility #and items on the floor: ammo and relics
	$PlayerSight.ambient = level.darkness.color
	$PlayerSight.players = _players_in_world #(an intruder waiting to deploy is seen by nobody)
	$PlayerSight.local_player = func() -> Player: #an intruder waiting to deploy sees what the imposter they watch sees
		var me : Player = spawner.local_player
		if is_instance_valid(me) and me.waiting_to_deploy and spectator.is_spectating() and spectator.target is Player:
			return spectator.target
		return me
	$PlayerSight.room_lights = level.lights #rooms' ceiling lights are drawn where the local player has a line of sight to them
	level.hitscan.shot_hit.connect(_on_projectile_hit) #(the same hit as a bullet makes: damage and the way it was going)
	level.hitscan.door_shot.connect(func(door : FacilityDoor, shooter : Node) -> void: #(lobby) a full magazine into a shut door breaks it open; it can be shut again. A locked one stays
		var gun : Gun = (shooter as Player).inventory.active_item as Gun if shooter is Player else null
		if gun != null:
			level.control.shoot_door(door, 1.0 / maxi(gun.magazine_size, 1)))
	player_hud.bind_hitscan(level.hitscan)
	player_hud.bind_map(level.facility)
	player_hud.bind_exit(exit_chooser) #the target exit on the full map, for intruders only
	player_hud.bind_power(level.power)
	level.power.region_power_changed.connect(_announce_power) #(every peer works the power out itself, so each tells its own player)
	player_hud.bind_medicine(abilities) #a medic's bar: how long until their next dose
	abilities.own_player = func() -> Player: return spawner.local_player if is_instance_valid(spawner.local_player) else null
	chat_relay.game = self
	_setup_map_intel()
	spectator.players = _players_in_world
	spectator.local_player = func() -> Player: return spawner.local_player
	spectator.name_of = func(player : Player) -> String: return chat_relay._name_of(player.member_id()) if spawner.lobby != null else String(player.name)
	spectator.allowed = func() -> bool: return started and not settings.is_deathmatch() and not end_screen.visible
	spectator.deploy_seconds_left = func() -> float:
		var me : Player = spawner.local_player
		return float(_deploy_tick - NetworkTime.tick) / NetworkTime.tickrate if is_instance_valid(me) and me.waiting_to_deploy else -1.0
	spectator.ally = _watched_ally
	level.sound.listener = func() -> Variant: #sounds are heard from where this peer's own player is, or from the one being spectated
		if spectator.is_spectating():
			return spectator.target.global_position
		return spawner.local_player.global_position if is_instance_valid(spawner.local_player) else null
	level.sound.heard.connect(player_hud.sound_cue.ping)
	player_hud.bind_speech(chat_relay, level.sound, level.player_lookup, func() -> Player: return spawner.local_player) #chat said aloud (ChatRelay.speech_bubbles_enabled turns it off)
	level.blood.splat_made.connect(func(kind : int, at : Vector2) -> void: level.sound.play(level.sound.blood_drip if kind == BloodSplat.Kind.BLEED else level.sound.blood_splat, at))
	level.hitscan.wall_hit.connect(func(at : Vector2, own_shot : bool) -> void:
		await get_tree().create_timer(IMPACT_SOUND_DELAY).timeout #(after the bang, so a loud shot does not hide it)
		level.sound.play(level.sound.bullet_ricochet if _player_near(at) else level.sound.bullet_wall, at, false, not own_shot)) #(a shot that strikes the wall by a player whines off it; the impact of your own shot is heard, but gives no cue)
	player_setup.spawn_point = level.spawn_position()
	if settings.is_deathmatch():
		_setup_deathmatch()
	else:
		player_hud.bind_clock(game_clock) #(a deathmatch counts down its own five minutes instead)
	player_hud.visible = false #shown when play begins, after the phases
	phases.game = self
	phases.finished.connect(_begin_play)
	phases.phase_changed.connect(func(phase : MatchPhase) -> void: player_hud.show_chat_early(phase != null, phase is RoleRevealPhase)) #the chat is open from the role reveal on
	_configure_role_assigner()
	if debug_show_role_rings or debug_show_team_rings:
		_add_debug_rings()
	if get_parent() is GameManager:
		var lobby : Lobby = get_parent().lobby
		spawner.setup(lobby)
		if get_parent() is RollbackGameManager: #the loading cover says how many players are ready while the lobby waits for them all (so the role reveal comes up for everyone at once)
			(get_parent() as RollbackGameManager).waiting_for_players.connect(phases.show_waiting)
		if lobby.is_master:
			_ensure_assignment()
			lobby.member_left.connect(func(_m : LobbyMember) -> void: _spawn_on_lobby_when_ready())
			lobby.member_left.connect(func(_m : LobbyMember) -> void: match_director.check_elimination())
			lobby.member_left.connect(chat_relay._on_member_left)
			artifact_escape.watch() #the attackers win when the target artifact is carried into an exit zone
			_spawn_on_lobby_when_ready() #no members: spawns now
		else:
			_request_assignment.rpc_id(1)


##Every peer, on the start tick the lobby picked. The phases (MatchPhases' children: the role reveal...) run first, and play begins when they end.
func start() -> void:
	level.control.broadcast_snapshot() #lobby only: every peer starts from the lobby's doors
	level.power.broadcast_snapshot() #and from its generators
	level.turrets.broadcast_snapshot() #and its turrets' health
	var start_tick : int = (get_parent() as RollbackGameManager).start_tick
	if debug_skip_phases or settings.is_deathmatch(): #(a deathmatch has no roles to reveal and nowhere to choose: everyone is dropped in)
		Main.output("Phases skipped (%s)" % ("deathmatch" if settings.is_deathmatch() else "debug_skip_phases"))
		phases.hide_cover()
		_begin_play(start_tick)
	else:
		phases.run(start_tick)


##Every peer, on the tick the last phase ended (the same tick everywhere): the players can move, the HUD shows, the shift clock starts counting
##from now, and only now can the match be won or lost.
func _begin_play(tick : int) -> void:
	started = true
	player_hud.show_chat_early(false)
	_hold_back_intruders(tick) #(before the players are switched on: a waiting intruder stays off)
	set_players_active(true)
	player_hud.visible = true
	if spawner.lobby != null and spawner.lobby.is_master:
		abilities.start_medicine() #medics make medicine from now on
	if settings.is_deathmatch():
		deathmatch.begin(tick, spawner.lobby != null and spawner.lobby.is_master) #(no shift clock, no teams, no artifacts: kills and the five minutes)
		if spawner.lobby != null and spawner.lobby.is_master:
			ammo_placer.start_trickle() #(everyone dies and returns with what they had: the lobby brings new boxes over time)
		play_started.emit()
		return
	game_clock.start(tick)
	if spawner.lobby != null and spawner.lobby.is_master:
		match_director.is_intruder = is_intruder
		match_director.could_be_revived = _could_be_revived
		match_director.begin(assignment["teams"], _build_roster(), _is_in_play)
		match_director.check_elimination() #in case every attacker left during the phases
	play_started.emit()


## How long the intruders wait before they deploy, in a match of this many players: 0 when delayed_intruder_spawn is off, and in a deathmatch (it has no intruders).
func intruder_spawn_delay(player_count : int) -> float:
	if not delayed_intruder_spawn or settings.is_deathmatch():
		return 0.0
	return maxf(intruder_spawn_delay_by_player_count.get(player_count, intruder_spawn_delay_seconds), 0.0)


## Every peer, as play begins: the intruders are held back (Player.set_waiting) until the deploy tick. Every peer works it out from the same start tick and the same
## players (all of them were spawned before the phases), so they all hold them back, and let them in, on the same tick.
func _hold_back_intruders(tick : int) -> void:
	var delay : float = intruder_spawn_delay(spawner.players.size())
	if delay <= 0.0:
		return
	var held : bool = false
	for player : Variant in spawner.players.values():
		if is_instance_valid(player) and player.role != null and player.role.is_intruder():
			player.set_waiting(true)
			held = true
	if held:
		_deploy_tick = tick + ceili(delay * NetworkTime.tickrate)
		Main.output("Intruders deploy in %.0f s (tick %d)" % [delay, _deploy_tick])


func _process(_delta : float) -> void:
	if _deploy_tick >= 0 and NetworkTime.tick >= _deploy_tick:
		_deploy_intruders()


## Every peer, on the deploy tick: the waiting intruders come in where they picked to start, and can act if play is still on.
func _deploy_intruders() -> void:
	_deploy_tick = -1
	var arrived : int = 0
	for player : Variant in spawner.players.values():
		if is_instance_valid(player) and player.waiting_to_deploy:
			player.set_waiting(false)
			player.set_active(player.is_alive() and not end_screen.visible)
			arrived += 1
	if arrived > 0 and not end_screen.visible: #everyone is told
		player_hud.chat.alert("INTRUDER ALERT: %s entered the facility" % ("an intruder has" if arrived == 1 else "intruders have"), Palette.ALARM)
	Main.output("Intruders deployed")


## A wing got power or lost it: said in everyone's chat, once play has begun.
func _announce_power(region : String, powered : bool) -> void:
	if started and not end_screen.visible:
		player_hud.chat.alert("%s: power is %s" % [level.facility.region_name(region).to_upper(), "ON" if powered else "DOWN"], Palette.TEXT if powered else Palette.ALARM)


## Every player who is in the world: not an intruder still waiting to deploy. Dead bodies are in it. What sees, hits or senses players uses this.
func _players_in_world() -> Array:
	return spawner.players.values().filter(func(player : Variant) -> bool: return is_instance_valid(player) and player.is_present())


## The ally an intruder waiting to deploy watches: a living guard this peer knows to be on the attackers' side (the imposter), or null.
func _watched_ally() -> Player:
	for player : Variant in spawner.players.values():
		if is_instance_valid(player) and player != spawner.local_player and player.is_alive() and player.is_present() \
				and player.team == Team.ATTACKERS and not (player.role != null and player.role.is_intruder()):
			return player
	return null


func end() -> void:
	game_clock.stop()
	$NetworkUnloader.initiate_unload()


func is_setup_complete() -> bool:
	return _setup_complete


func set_players_active(active : bool) -> void:
	for player in spawner.players.values():
		if is_instance_valid(player):
			player.set_active(active)


func _configure_role_assigner() -> void:
	role_assigner.guard_roles = guard_roles
	role_assigner.intruder_roles = intruder_roles
	role_assigner.intruder_count = intruder_count
	role_assigner.attacking_guard_count = attacking_guard_count
	role_assigner.min_players_for_attacking_guards = min_players_for_attacking_guards
	role_assigner.two_attacking_guards_min_players = two_attacking_guards_min_players
	role_assigner.intruders_know_attackers = intruders_know_attackers
	role_assigner.attacking_guards_know_each_other = attacking_guards_know_each_other
	role_assigner.everyone_knows_all_teams = debug_show_team_rings
	if settings.is_deathmatch():
		role_assigner.intruder_count = 0 #everyone is a guard, and nobody is secretly on a side
		role_assigner.attacking_guard_count = 0


##Lobby only: rolls the roles and teams the first time it is needed.
func _ensure_assignment() -> void:
	if not assignment.is_empty():
		return
	var member_ids : Array[int] = []
	for member in spawner.lobby.members:
		member_ids.append(member.id)
	var rng : RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	assignment = role_assigner.assign(member_ids, rng)
	_imposter_count = role_assigner.attacking_guard_count_of(assignment)
	_item_spawns = item_spawner.roll(rng) #(in a deathmatch too: anything lying about is fair game)
	if not settings.is_deathmatch(): #(a deathmatch has no artifacts to steal, and no exit to take them out by)
		_artifact_picks = artifact_placer.roll(rng)
		_target_artifact = target_chooser.choose(_artifact_picks, rng)
		_designated_exit = exit_chooser.choose(level.facility.exits.keys(), rng)


##Client -> lobby. Asked instead of pushed: the lobby's game always exists by the time a client's request arrives, whereas a pushed
##answer could reach a client before its own game had loaded.
@rpc("any_peer", "call_remote", "reliable")
func _request_assignment() -> void:
	var sender : int = multiplayer.get_remote_sender_id()
	if not spawner.lobby.is_master or not spawner.lobby.has_member_with_id(sender):
		return
	_ensure_assignment()
	var is_attacker : bool = assignment["teams"].get(sender) == Team.ATTACKERS #defenders are never sent the target or the exit
	var target_for_sender : int = _target_artifact if is_attacker else -1
	_receive_assignment.rpc_id(sender, assignment["roles"], role_assigner.teams_visible_to(sender, assignment), _artifact_picks, target_for_sender, _designated_exit if is_attacker else "", _item_spawns["items"], _item_spawns["at"], _imposter_count)


@rpc("authority", "call_remote", "reliable")
func _receive_assignment(roles : Dictionary, known_teams : Dictionary, artifact_picks : PackedInt32Array, target_artifact : int, designated_exit : String, item_picks : PackedInt32Array, item_spots : PackedVector2Array, imposters : int) -> void:
	if not _setup_complete:
		_imposter_count = imposters
		artifact_placer.place(artifact_picks)
		ammo_placer.place()
		item_spawner.place(item_picks, item_spots) #(after the ammo, as on the lobby: the pickups are numbered in the order they are made)
		target_chooser.set_target(target_artifact)
		exit_chooser.set_designated(designated_exit)
		_spawn_players(roles, known_teams)
		_confirm_spawned.rpc_id(1)


##Client -> lobby: this client has spawned the players. The lobby spawns its own copies only once every member has, because the lobby's
##players start sending state right away, and a client that hasn't spawned them yet would log "Node not found" for each message.
@rpc("any_peer", "call_remote", "reliable")
func _confirm_spawned() -> void:
	if spawner.lobby.is_master:
		_spawned_members[multiplayer.get_remote_sender_id()] = true
		_spawn_on_lobby_when_ready()


func _spawn_on_lobby_when_ready() -> void:
	if _setup_complete:
		return
	for member in spawner.lobby.members:
		if not _spawned_members.has(member.id):
			return
	artifact_placer.place(_artifact_picks)
	ammo_placer.place()
	item_spawner.place(_item_spawns["items"], _item_spawns["at"])
	target_chooser.set_target(_target_artifact)
	exit_chooser.set_designated(_designated_exit)
	_spawn_players(assignment["roles"], assignment["teams"]) #the lobby knows every team


func _spawn_players(roles : Dictionary, known_teams : Dictionary) -> void:
	_roles = roles
	_known_teams = known_teams
	for index : int in roles.values(): #the skins of the roles in this game are loaded now, while it loads, not when the first player is drawn (each is shared by every player with that role)
		var role : Role = role_assigner.role_at(index)
		if role != null:
			SkinFrames.load_role("res://game/player/skin", role.skin)
	spawner.spawn_all()
	_refresh_chat()
	var summary : Array[String] = []
	for id : int in roles:
		var role : Role = role_assigner.role_at(roles[id])
		summary.append("%d=%s/%s" % [id, role.role_name if role else "none", Team.name_of(known_teams.get(id, Team.UNKNOWN))])
	Main.output("Roles (as this peer knows them): " + ", ".join(summary))
	_setup_complete = true
	setup_complete.emit()


##Lobby only, for the debug commands: whether roles and teams can be changed now (the players exist).
func can_change_roles() -> bool:
	return spawner.lobby.is_master and _setup_complete and not assignment.is_empty()


const ROLE_CHANGE_DELAY_TICKS : int = 8 ## how far ahead a role change's ammunition reset is scheduled: it should cover the lobby -> client delay

##Lobby only, debug: gives a member another role. Roles are public, so every peer is told. An intruder role makes the member an attacker, and leaving one
## makes them a defender. A role changes who may know whose team (an intruder's team is public), so the teams are sent out again.
func debug_set_role(member_id : int, role_index : int) -> void:
	var was_intruder : bool = is_intruder(member_id)
	assignment["roles"][member_id] = role_index
	_apply_role.rpc(member_id, role_index, NetworkTime.tick + ROLE_CHANGE_DELAY_TICKS)
	if is_intruder(member_id):
		assignment["teams"][member_id] = Team.ATTACKERS
	elif was_intruder:
		assignment["teams"][member_id] = Team.DEFENDERS
	_send_teams(member_id)


##Lobby only, debug: puts a member on a team. Teams are secret, so each peer is sent only what RoleAssigner.teams_visible_to lets it know.
func debug_set_team(member_id : int, team : int) -> void:
	assignment["teams"][member_id] = team
	_send_teams(member_id)


func is_intruder(member_id : int) -> bool:
	var role : Role = role_assigner.role_at(assignment["roles"].get(member_id, -1))
	return role != null and role.is_intruder()


func _send_teams(changed_member_id : int) -> void:
	var role : Role = role_assigner.role_at(assignment["roles"].get(changed_member_id, -1))
	match_director.update_roster(changed_member_id, role.role_name if role else "No role", assignment["teams"][changed_member_id])
	_imposter_count = role_assigner.attacking_guard_count_of(assignment)
	_apply_teams(assignment["teams"]) #the lobby knows every team
	for member in spawner.lobby.members:
		if member.id != multiplayer.get_unique_id():
			var is_attacker : bool = assignment["teams"].get(member.id) == Team.ATTACKERS
			_receive_teams.rpc_id(member.id, role_assigner.teams_visible_to(member.id, assignment), _target_artifact if is_attacker else -1, _designated_exit if is_attacker else "", _imposter_count)


@rpc("authority", "call_local", "reliable")
func _apply_role(member_id : int, role_index : int, reset_tick : int) -> void:
	_roles[member_id] = role_index
	var player : Player = spawner.players.get(member_id)
	if is_instance_valid(player):
		player.change_role(role_assigner.role_at(role_index), reset_tick) #(the ammunition starts again on one tick everywhere, so a rollback keeps it)
	_refresh_chat()


@rpc("authority", "call_remote", "reliable")
func _receive_teams(known_teams : Dictionary, target_artifact : int, designated_exit : String, imposters : int) -> void:
	_imposter_count = imposters
	target_chooser.set_target(target_artifact)
	exit_chooser.set_designated(designated_exit)
	_apply_teams(known_teams)


func _apply_teams(known_teams : Dictionary) -> void:
	_known_teams = known_teams
	for id : int in spawner.players:
		var player : Player = spawner.players[id]
		if is_instance_valid(player):
			player.team = known_teams.get(id, Team.UNKNOWN)
	var local : Player = spawner.local_player
	if is_instance_valid(local):
		player_hud.show_target(target_chooser.target if local.team == Team.ATTACKERS else null)
	_refresh_chat()


##The local player's chat window, on the channels this peer's own role and team put it on (a peer always knows its own team). None in a deathmatch,
##and none on the lobby, which has no player of its own.
func _refresh_chat() -> void:
	var local : Player = spawner.local_player
	if not is_instance_valid(local):
		return
	var channels : Array[int] = []
	if not settings.is_deathmatch():
		channels = ChatRules.channels_for(multiplayer.get_unique_id(), {"roles": _roles, "teams": _known_teams}, role_assigner)
	player_hud.bind_chat(chat_relay, local, channels, _imposter_count)


func _add_debug_rings() -> void:
	var rings : DebugPlayerRings = DebugPlayerRings.new()
	rings.name = "DebugPlayerRings"
	rings.show_roles = debug_show_role_rings
	rings.show_teams = debug_show_team_rings
	rings.players = func() -> Array: return spawner.players.values()
	add_child(rings)


func _on_player_spawned(player : Node, member : LobbyMember, index : int) -> void:
	var role : Role = role_assigner.role_at(_roles.get(member.id, -1))
	player_setup.setup_player(player, member, index, spawner.lobby.members.size(), role, _known_teams.get(member.id, Team.UNKNOWN))
	if player == spawner.local_player:
		player_hud.bind_player(player)
		if player.team == Team.ATTACKERS:
			player_hud.show_target(target_chooser.target)
	var is_local : bool = player == spawner.local_player
	(player as Player).get_node("Revivable").control = abilities
	player.footsteps.stepped.connect(func(def : SoundDef, at : Vector2) -> void: level.sound.play(def, at, is_local)) #every peer sees every player's feet, so every peer hears them
	player.shot_fired.connect(_on_shot_fired.bind(player, is_local))
	player.reload_started.connect(func(gun : Gun) -> void: level.sound.play(gun.reload_sound, player.global_position, is_local))
	player.damaged.connect(func(_direction : Vector2) -> void: #the health sync tells every peer, so every peer hears the hit (a killing shot has the kill sound instead)
		if player.health > 0.0:
			level.sound.play(level.sound.bullet_flesh, player.global_position))
	player.died.connect(func() -> void: level.sound.play(level.sound.kill, player.global_position))
	level.blood.players = func() -> Array: return spawner.players.values()
	player.died.connect(level.blood.on_player_died.bind(player), CONNECT_DEFERRED) #the puddle under the body, on every peer (after the skin has laid the body)
	if spawner.lobby.is_master:
		player.damaged.connect(level.blood.on_player_damaged.bind(player)) #a splash where a bullet came through, decided by the lobby
		player.died.connect(match_director.check_elimination)
		player.died.connect(_recheck_after_revive_window) #a fallen intruder who could still be revived: look again once nobody can
		player.died.connect(pickups.drop_all.bind(player)) #everything they carried falls where they lie, for anyone to take
	if debug_respawn_dead_players or settings.is_deathmatch():
		player.died.connect(_on_player_died.bind(player))
		player.health_changed.connect(_on_player_health_changed.bind(player))


const IMPACT_SOUND_DELAY : float = 0.14 ## seconds after the bang that a bullet's strike on the wall is heard
const RICOCHET_NEAR_METRES : float = 5.0 ## a wall impact this close to a living player is a ricochet

##Whether a living player is close to a point (as this peer sees the players).
func _player_near(point : Vector2) -> bool:
	var near_px : float = RICOCHET_NEAR_METRES * Acoustics.PX_PER_METRE
	for player in spawner.players.values():
		if is_instance_valid(player) and player.is_alive() and player.global_position.distance_to(point) < near_px:
			return true
	return false


##A shot, on every peer (the shooter's own, and the lobby's word for everyone else's): the gun's bang, heard through the map from the shooter.
func _on_shot_fired(player : Player, is_local : bool) -> void:
	var gun : Gun = player.inventory.active_item as Gun
	if gun != null:
		level.sound.play(gun.shot_sound, player.global_position, is_local)


const DEATHMATCH_RESPAWN_SECONDS : float = 4.0 #how long a fallen body lies there (its fall plays and it rests) before the player comes back elsewhere


func _on_player_died(player : Node) -> void:
	var in_deathmatch : bool = settings.is_deathmatch()
	if not in_deathmatch:
		player.visible = false #(the debug respawn hides them at once; in a deathmatch the body stays and the fall is seen)
	if player.is_multiplayer_authority(): #only the authority decides when health comes back; HealthSynchronizer broadcasts it
		await get_tree().create_timer(DEATHMATCH_RESPAWN_SECONDS if in_deathmatch else 3.0).timeout
		if is_instance_valid(player) and not (in_deathmatch and deathmatch.is_over): #(nobody comes back once the deathmatch is over)
			pickups.restock(player) #(what they carried was dropped where they fell: they come back with their kit)
			if in_deathmatch:
				_respawn_at.rpc(int(String(player.name)), _respawn_point()) #a deathmatch brings them back somewhere else
			player.health = player.starting_health


##Somewhere on the floor that is far from every living player (the best of a few tries).
func _respawn_point() -> Vector2:
	var best : Vector2 = level.spawn_position()
	var best_gap : float = -1.0
	for attempt in 6:
		var point : Vector2 = level.facility.random_floor_point()
		var gap : float = INF
		for other in spawner.players.values():
			if is_instance_valid(other) and other.is_alive():
				gap = minf(gap, other.global_position.distance_to(point))
		if gap > best_gap:
			best_gap = gap
			best = point
	return best


@rpc("authority", "call_local", "reliable")
func _respawn_at(member_id : int, point : Vector2) -> void:
	var player : Player = spawner.players.get(member_id)
	if is_instance_valid(player):
		player.visible = player.is_alive() #the body is gone from where it lay (it shows again as the player comes back, see _on_player_health_changed; if that has already come, they are simply shown)
		player.teleport(point)


func _on_player_health_changed(h : float, player : Node) -> void:
	if h > 0:
		player.visible = true


func _on_projectile_hit(projectile : Dictionary, target : Node) -> void:
	var was_alive : bool = target is Player and target.is_alive()
	target.take_damage(projectile["damage"], projectile["direction"]) #the direction decides how a player killed by it falls
	if deathmatch != null and was_alive and not target.is_alive():
		deathmatch.record_kill(int(projectile.get("owner_id", -1)), int(String(target.name))) #(the lobby counts it: only it hears of hits)


##Lobby only. Who played what, for the end screen. Built when the match starts so players who leave part way through are still listed.
func _build_roster() -> Array:
	var roster : Array = []
	for member in spawner.lobby.members:
		var role : Role = role_assigner.role_at(assignment["roles"].get(member.id, -1))
		roster.append({"id": member.id, "name": member.name, "role": role.role_name if role else "No role", "team": assignment["teams"].get(member.id, Team.UNKNOWN)})
	return roster


##A player who left is out. So is a dead one, unless debug_respawn_dead_players is going to bring them back.
func _is_in_play(member_id : int) -> bool:
	var player : Variant = spawner.players.get(member_id)
	return is_instance_valid(player) and (debug_respawn_dead_players or player.is_alive() or player.debug_killed) #(a player killed with the debug K key still counts)


## Every map is fed from MapIntel, and pings are shown from it.
func _setup_map_intel() -> void:
	map_intel.viewer = func() -> Player: return spawner.local_player if is_instance_valid(spawner.local_player) else null
	map_intel.power = level.power
	map_intel.control = level.control
	map_intel.abilities = abilities
	map_intel.exit_chooser = exit_chooser
	player_hud.bind_pings(chat_relay, map_intel, map_intel.viewer)


## Everyone in the match as every player may know them: name and role (roles are public). Teams are secret and are not in it: a secretly attacking guard is listed as the guard they appear to be.
func public_roster() -> Array[Dictionary]:
	var roster : Array[Dictionary] = []
	for id : int in _roles:
		var role : Role = role_assigner.role_at(_roles[id])
		if role != null:
			roster.append({"id": id, "name": _member_name(id), "role": role})
	roster.sort_custom(func(a : Dictionary, b : Dictionary) -> bool: return String(a["name"]).naturalnocasecmp_to(String(b["name"])) < 0)
	return roster


## How many imposters there are in this match (every peer is told the number, not who).
func imposter_count() -> int:
	return _imposter_count


## The guards this peer has been told are secretly on the attackers' side (the imposters). Empty on a peer that is not told (a loyal guard, or an
## intruder when intruders_know_attackers is off).
func known_imposters() -> Array[int]:
	var ids : Array[int] = []
	for id : int in _roles:
		var role : Role = role_assigner.role_at(_roles[id])
		if role != null and not role.is_intruder() and _known_teams.get(id, Team.UNKNOWN) == Team.ATTACKERS:
			ids.append(id)
	return ids


## Deathmatch only. The node that counts kills and time, and what every peer does with its result.
func _setup_deathmatch() -> void:
	deathmatch = DeathmatchMode.new()
	deathmatch.name = "DeathmatchMode" #(the same on every peer: its messages find each other by this name)
	deathmatch.name_of = func(id : int) -> String: return _member_name(id)
	deathmatch.member_ids = func() -> Array: return spawner.lobby.members.map(func(m : LobbyMember) -> int: return m.id) if spawner.lobby != null else []
	add_child(deathmatch)
	deathmatch.finished.connect(_on_deathmatch_finished)
	deathmatch.return_to_lobby.connect(_on_match_director_return_to_lobby)
	player_hud.bind_deathmatch(deathmatch)


func _member_name(id : int) -> String:
	if spawner.lobby != null:
		for member : LobbyMember in spawner.lobby.members:
			if member.id == id:
				return member.name
	return str(id)


func _on_deathmatch_finished(table : Array) -> void:
	game_clock.stop()
	if is_instance_valid(spawner.local_player):
		spawner.local_player.interactor.close_screen()
	set_players_active(false)
	player_hud.visible = false
	var local_id : int = multiplayer.get_unique_id()
	var best : int = table[0]["kills"] if not table.is_empty() else 0
	var winners : Array = table.filter(func(entry : Dictionary) -> bool: return entry["kills"] == best and best > 0)
	var won : bool = winners.any(func(entry : Dictionary) -> bool: return entry["id"] == local_id)
	var title : String = "Victory" if won else "Defeat"
	var reason : String = "Nobody scored." if winners.is_empty() else ("%s wins with %d kills." % [winners[0]["name"], best] if winners.size() == 1 else "%s tie with %d kills." % [", ".join(winners.map(func(entry : Dictionary) -> String: return entry["name"])), best])
	var lines : Array = []
	for i in table.size():
		var entry : Dictionary = table[i]
		lines.append({"text": "%d. %s  -  %d kills" % [i + 1, entry["name"], entry["kills"]], "color": Palette.BACKUP if winners.any(func(w : Dictionary) -> bool: return w["id"] == entry["id"]) else Palette.TEXT})
	end_screen.show_custom(title, EndScreen.WIN_COLOR if won else EndScreen.LOSE_COLOR, reason, lines, deathmatch.results_seconds)


func _on_match_ended(reason : int, roster : Array) -> void:
	game_clock.stop()
	if is_instance_valid(spawner.local_player):
		spawner.local_player.interactor.close_screen() #first: closing a screen gives the player control back
	set_players_active(false)
	player_hud.visible = false
	end_screen.show_result(reason, roster, multiplayer.get_unique_id(), match_director.results_seconds)


func _on_match_director_return_to_lobby() -> void:
	if spawner.lobby.game_manager.in_game: #the host may have quit from the escape menu during the results
		spawner.lobby.trigger_end_game()


func _on_network_unloader_cease_rpcs_request_received() -> void:
	set_players_active(false)
	level.projectiles.quiesce()
	level.control.quiesce()
	level.power.quiesce()
	level.turrets.quiesce()
	level.consoles.quiesce()
	level.blood.quiesce()
	level.hitscan.quiesce()
	pickups.quiesce()
	abilities.quiesce()
	ammo_placer.quiesce()
	gadgets.quiesce()
	artifact_escape.quiesce()
	phases.quiesce()
	player_hud.show_chat_early(false)
	spawner.quiesce()
	($NetworkUnloader as NetworkUnloader).register_as_ceased()


## Lobby only. A fallen player an attacking medic (a secretly attacking guard who can revive) could still bring back: while one is in play, the
## intruders are not out for good (MatchDirector.are_intruders_down).
func _could_be_revived(member_id : int) -> bool:
	var player : Variant = spawner.players.get(member_id)
	if not is_instance_valid(player) or not abilities.revive_window_open(player):
		return false
	for id : int in spawner.players:
		var medic : Variant = spawner.players[id]
		if id != member_id and is_instance_valid(medic) and medic.is_alive() and medic.role != null and medic.role.can_revive \
				and assignment["teams"].get(id, Team.UNKNOWN) == Team.ATTACKERS:
			return true
	return false


## Lobby only. Once the revive window of a fallen player has passed, the match may be over (nobody can bring them back now).
func _recheck_after_revive_window() -> void:
	get_tree().create_timer(abilities.revive_window_seconds + 0.25).timeout.connect(match_director.check_elimination)
