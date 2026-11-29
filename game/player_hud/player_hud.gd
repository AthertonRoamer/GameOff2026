extends CanvasLayer

##Shows the locally-controlled player's health and inventory. Call bind_player() with that one
##player once it spawns (Game only calls this for spawner.local_player, never for remote players).

@onready var sound_cue : SoundCue = $SoundCue #the arcs at the edge of the screen that point to where a sound came from
@onready var health_bar : ProgressBar = $HealthBar
@onready var slots_box : HBoxContainer = $InventorySlots
@onready var interact_prompt : Label = $InteractPrompt #"E   use the ..." while a console is in reach
@onready var inventory_full_label : Label = $InventoryFullLabel #while an item in reach can't be taken for lack of room
@onready var target_label : Label = $TargetLabel #attackers only: which artifact they are after
@onready var clock_label : Label = $ClockLabel #hidden until bind_clock(): the playground has no clock
@onready var score_label : Label = $ScoreLabel #hidden until bind_deathmatch()

@onready var stamina_bar : ProgressBar = $StaminaBar
@onready var ammo_label : Label = $AmmoLabel #the gun in the hands: rounds in the magazine / the supply
@onready var minimap : Minimap = $Minimap
@onready var map_screen : MapScreen = $MapScreen #the full map, on the map key
@onready var power_readout : PowerReadout = $PowerReadout #guards: the power free in the region they are in
@onready var hold_bar : ProgressBar = $HoldBar #fills while E is held on something that needs holding (starting a generator)
@onready var chat : ChatWindow = $ChatLayer/ChatWindow #the text chat: hidden until bind_chat (no chat in a deathmatch or the playground)
@onready var chat_layer : CanvasLayer = $ChatLayer #its own layer, over the phases' screens: the chat is there from the role reveal on
@onready var ping_overlay : PingOverlay = $PingOverlay #pings, over where they are in the world
@onready var speech_bubbles : SpeechBubbles = $SpeechBubbles #chat messages said aloud, over the speaker's head
@onready var ping_control : PingControl = $PingControl

var _chat_early : bool = false #the chat shows although the HUD does not yet (the phases)

var _player : Player
var _slot_panels : Array[PanelContainer] = []
var _slot_counts : Array[Label] = [] #the supply on the ammo's slot
var _slot_icons : Array[TextureRect] = []
var _normal_style : StyleBoxFlat
var _active_style : StyleBoxFlat
var _fill_style : StyleBoxFlat #the health bar's fill: the accent, alarm red when low
var _stamina_fill : StyleBoxFlat #the stamina bar's: pale, alarm red while winded
var _inventory : Inventory
var _abilities : AbilityControl #the medic's next dose of medicine (bind_medicine)
var _medicine_bar : ProgressBar
var _medicine_label : Label
var _medicine_fill : StyleBoxFlat


func _ready() -> void:
	_normal_style = StyleBoxFlat.new() #a slot is a dark panel, and the selected one has the accent's border
	_normal_style.bg_color = Color(Palette.SHADOW, 0.8)
	_normal_style.border_color = Palette.PANEL_LINE
	_normal_style.set_border_width_all(2)
	_active_style = StyleBoxFlat.new()
	_active_style.bg_color = Palette.DEEP
	_active_style.border_color = Palette.BACKUP
	_active_style.set_border_width_all(2)
	_fill_style = health_bar.get_theme_stylebox("fill").duplicate()
	health_bar.add_theme_stylebox_override("fill", _fill_style)

	for slot in slots_box.get_children():
		var panel : PanelContainer = slot as PanelContainer
		panel.add_theme_stylebox_override("panel", _normal_style)
		_slot_panels.append(panel)
		_slot_icons.append(panel.get_node("Icon"))
		_slot_icons.back().texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS #(the detailed icons are drawn much bigger than the slot)
		_slot_counts.append(panel.get_node("Count"))
	_stamina_fill = stamina_bar.get_theme_stylebox("fill").duplicate()
	stamina_bar.add_theme_stylebox_override("fill", _stamina_fill)


## A hit marker over the mouse whenever one of this player's instant shots hits (the lobby says so).
func bind_hitscan(hitscan : HitscanManager) -> void:
	var marker : HitMarker = HitMarker.new()
	add_child(marker)
	hitscan.hit_confirmed.connect(func(_damage : float) -> void: marker.flash())


## The maps show this facility (the minimap and the full map on the map key).
func bind_map(facility : FacilityMap) -> void:
	minimap.facility = facility
	map_screen.facility = facility


## The full map outlines the target exit, for intruders only (see MapScreen.shows_exit_to).
func bind_exit(exit_chooser : DesignatedExitChooser) -> void:
	map_screen.exit_chooser = exit_chooser


## The full map outlines the treasure rooms the relics are placed in at the start of the match, and keeps them outlined after a relic is taken.
func bind_relics(placer : ArtifactPlacer) -> void:
	placer.placed.connect(map_screen.mark_relic_rooms)


## Guards see the power: the readout of the region they stand in, and every region's power on the full map.
func bind_power(grid : PowerGrid) -> void:
	power_readout.grid = grid
	map_screen.power = grid


func bind_player(player : Player) -> void:
	_player = player
	minimap.track(player)
	map_screen.player = player
	power_readout.player = player
	stamina_bar.max_value = player.stamina_max
	health_bar.max_value = player.starting_health
	_show_health(player.health)
	player.health_changed.connect(_show_health)
	var interactor : PlayerInteractor = player.get_node("Interactor") #by node: the player is not in the tree yet, so its @onready vars are unset
	interactor.prompt_changed.connect(_show_prompt)
	interactor.inventory_full_changed.connect(inventory_full_label.set_visible)
	interactor.hold_progress_changed.connect(_show_hold)
	call_deferred("_bind_inventory", player) #player hasn't entered the tree yet, so Inventory._ready() hasn't populated slots


func _process(_delta : float) -> void:
	chat_layer.visible = (visible or _chat_early) and not map_screen.visible #(the full map covers the chat)
	if not is_instance_valid(_player) or _inventory == null:
		return
	stamina_bar.value = _player.stamina
	_show_medicine()
	_stamina_fill.bg_color = Palette.ALARM if _player.winded else Palette.MUTED
	var gun : Gun = _inventory.active_item as Gun
	ammo_label.visible = gun != null
	if gun != null:
		ammo_label.text = "RELOADING" if _inventory.is_reloading() else "%d / %d" % [_inventory.magazine, _inventory.reserve_now()]
		ammo_label.add_theme_color_override("font_color", Palette.ALARM if _inventory.magazine <= 0 else Palette.BACKUP)
	for i in _slot_counts.size():
		_slot_counts[i].text = str(_inventory.reserve_now()) if i < _inventory.slots.size() and _inventory.slots[i] is AmmoItem else ""


## A medic sees how long until their next dose of medicine: a bar under the stamina that fills up to it, and the seconds left (or, full, that Q held makes it).
func bind_medicine(abilities : AbilityControl) -> void:
	_abilities = abilities
	_medicine_bar = ProgressBar.new()
	_medicine_bar.name = "MedicineBar"
	_medicine_bar.show_percentage = false
	_medicine_bar.max_value = 1.0
	_medicine_bar.step = 0.0
	_medicine_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_medicine_bar.position = Vector2(stamina_bar.offset_left, stamina_bar.offset_bottom + 8.0)
	_medicine_bar.size = Vector2(stamina_bar.offset_right - stamina_bar.offset_left, 8.0)
	_medicine_fill = (stamina_bar.get_theme_stylebox("fill") as StyleBoxFlat).duplicate() if stamina_bar.get_theme_stylebox("fill") is StyleBoxFlat else StyleBoxFlat.new()
	_medicine_fill.bg_color = Color("#ff73bf") #the medic's pink
	_medicine_bar.add_theme_stylebox_override("fill", _medicine_fill)
	_medicine_bar.visible = false
	add_child(_medicine_bar)
	_medicine_label = Label.new()
	_medicine_label.name = "MedicineLabel"
	_medicine_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_medicine_label.add_theme_font_size_override("font_size", 11)
	_medicine_label.add_theme_color_override("font_color", Palette.MUTED)
	_medicine_label.position = _medicine_bar.position + Vector2(0.0, 10.0)
	_medicine_label.visible = false
	add_child(_medicine_label)


func _show_medicine() -> void:
	if _medicine_bar == null:
		return
	var shown : bool = _abilities != null and _player.role != null and _player.role.medicine_item != null and _abilities.own_medicine_known
	_medicine_bar.visible = shown
	_medicine_label.visible = shown
	if not shown:
		return
	_medicine_bar.value = _abilities.own_medicine_progress()
	if _abilities.own_medicine_ready:
		_medicine_label.text = "MEDICINE READY: hold Q to make it" if _inventory == null or _inventory.first_free_slot() >= 0 else "MEDICINE READY: free a slot to make it"
		_medicine_label.add_theme_color_override("font_color", Palette.BACKUP)
	else:
		_medicine_label.text = "NEXT MEDICINE  %ds" % ceili(_abilities.own_medicine_seconds_left())
		_medicine_label.add_theme_color_override("font_color", Palette.MUTED)


func _show_health(health : float) -> void:
	health_bar.value = health
	_fill_style.bg_color = Palette.ALARM if health < health_bar.max_value * 0.3 else Palette.BACKUP


## A deathmatch has a countdown in the clock's place, and the kills under it.
func bind_deathmatch(mode : DeathmatchMode) -> void:
	var local_id : int = multiplayer.get_unique_id()
	clock_label.text = DeathmatchMode.format_time(mode.duration_seconds)
	clock_label.visible = true
	score_label.text = mode.scoreboard_text(local_id)
	score_label.visible = true
	mode.time_changed.connect(func(left : float) -> void: clock_label.text = DeathmatchMode.format_time(left))
	mode.scores_changed.connect(func() -> void: score_label.text = mode.scoreboard_text(local_id))


func bind_clock(clock : GameClock) -> void:
	clock_label.text = clock.get_time_text()
	clock_label.visible = true
	clock.time_changed.connect(clock_label.set_text)


func show_target(artifact : Artifact) -> void:
	target_label.visible = artifact != null
	if artifact != null:
		target_label.text = "Target: %s" % artifact.item_name


func _bind_inventory(player : Player) -> void:
	_inventory = player.get_node("Inventory")
	_refresh_icons()
	_highlight_slot(_inventory.active_slot)
	_inventory.active_slot_changed.connect(_highlight_slot)
	_inventory.items_changed.connect(_refresh_icons)


func _show_hold(progress : float) -> void:
	hold_bar.visible = progress >= 0.0
	hold_bar.value = maxf(progress, 0.0)


func _show_prompt(text : String) -> void:
	interact_prompt.text = text
	interact_prompt.visible = text != ""


func _refresh_icons() -> void:
	for i in _slot_icons.size():
		var item : Item = _inventory.slots[i] if i < _inventory.slots.size() else null
		_slot_icons[i].texture = item.icon if item else null


func _highlight_slot(slot : int) -> void:
	_refresh_icons()
	for i in _slot_panels.size():
		_slot_panels[i].add_theme_stylebox_override("panel", _active_style if i == slot else _normal_style)


## The text chat, for the local player, on the channels it is on (ChatRules.channels_for). Called again when its role or team changes.
func bind_chat(relay : ChatRelay, player : Player, channels : Array[int]) -> void:
	chat.bind(relay, player, channels)
	ping_control.bind(relay, player)


## While the phases run the HUD is hidden but the chat is not; held open, it does not fade (the role reveal).
func show_chat_early(shown : bool, hold_open : bool = false) -> void:
	_chat_early = shown
	chat_layer.visible = visible or shown
	if chat.held_open != hold_open:
		chat.held_open = hold_open


## Chat messages said aloud (ChatRelay.speech_received): the words over the speaker's head and a muffled voice, for whoever is near enough to hear.
func bind_speech(relay : ChatRelay, sound : SoundSystem, player_of : Callable, local_player : Callable) -> void:
	speech_bubbles.sound = sound
	speech_bubbles.player_of = player_of
	speech_bubbles.local_player = local_player
	speech_bubbles.listen_to(relay)


## Pings: shown in the world and on every map, and placed by middle clicking either.
func bind_pings(relay : ChatRelay, intel : MapIntel, viewer : Callable) -> void:
	ping_overlay.intel = intel
	ping_overlay.viewer = viewer
	ping_control.relay = relay
	ping_control.listen_to(intel)
	relay.ping_received.connect(func(channel : int, sender : String, at : Vector2, label : String, _own : bool) -> void:
		intel.add_ping(channel, sender, at, label)
		chat.chime())
