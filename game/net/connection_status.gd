extends CanvasLayer

## Shows the player when their connection is in trouble (an autoload, ConnectionStatus, so it works while a match loads too): nothing while all is well, an
## amber symbol when packets are being lost or the ping is high, a red one with a count of seconds when nothing is arriving from the lobby.
## The lobby sends every peer a small numbered heartbeat, unreliably, so one that is missing really was lost on the way. Each peer judges only its own
## connection (ConnectionMonitor); this changes nothing in the game.

signal state_changed(state : ConnectionMonitor.State)

@export var beats_per_second : float = 10.0
@export_group("When to show")
@export var lost_after_seconds : float = 3.5
@export_range(0.0, 1.0) var weak_loss : float = 0.08
@export var weak_ping_ms : float = 300.0

@onready var panel : Control = $Panel
@onready var icon : ConnectionIcon = $Panel/Row/Icon
@onready var title : Label = $Panel/Row/Text/Title
@onready var detail : Label = $Panel/Row/Text/Detail

var monitor : ConnectionMonitor = ConnectionMonitor.new()
var _number : int = 0
var _since_beat : float = 0.0
var _shown : ConnectionMonitor.State = ConnectionMonitor.State.GOOD

const PING_INTERVAL : float = 0.5 #seconds between ping stamps, when the connection has no round-trip statistic of its own (WebRTC)
var _since_ping : float = 0.0
var _rtt_ms : float = 0.0 #the timed round trip, smoothed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	monitor.lost_after_seconds = lost_after_seconds
	monitor.weak_loss = weak_loss
	monitor.weak_ping_ms = weak_ping_ms
	panel.visible = false


func _process(delta : float) -> void:
	var peer : MultiplayerPeer = multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		monitor.reset() #(not in a lobby, or dropped: the menus say so themselves)
		_rtt_ms = 0.0
		_show(ConnectionMonitor.State.GOOD, 0.0)
		return
	if multiplayer.is_server():
		_since_beat += delta
		if _since_beat >= 1.0 / beats_per_second:
			_since_beat = 0.0
			_number += 1
			for id : int in multiplayer.get_peers():
				_heartbeat.rpc_id(id, _number)
		return
	var ping : float = _rtt_ms
	var enet : ENetMultiplayerPeer = peer as ENetMultiplayerPeer
	if enet != null:
		var link : ENetPacketPeer = enet.get_peer(1)
		ping = link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) if link != null else 0.0
	else: #WebRTC (online play, and the web build) has no round-trip statistic, so the ping is timed here: a stamp to the lobby and back
		_since_ping += delta
		if _since_ping >= PING_INTERVAL:
			_since_ping = 0.0
			_ping.rpc_id(1, Time.get_ticks_msec())
	_show(monitor.evaluate(Time.get_ticks_msec() / 1000.0, ping), ping)


@rpc("authority", "call_remote", "unreliable")
func _heartbeat(number : int) -> void:
	monitor.beat(number, Time.get_ticks_msec() / 1000.0)


@rpc("any_peer", "call_remote", "unreliable")
func _ping(sent_ms : int) -> void: #on the lobby: sends the stamp straight back
	_pong.rpc_id(multiplayer.get_remote_sender_id(), sent_ms)


@rpc("authority", "call_remote", "unreliable")
func _pong(sent_ms : int) -> void:
	var rtt : float = Time.get_ticks_msec() - sent_ms
	_rtt_ms = rtt if _rtt_ms <= 0.0 else lerpf(_rtt_ms, rtt, 0.25) #smoothed, like ENet's own round-trip time


## Fills in the symbol and its two lines (public so a preview can show each state).
func _show(state : ConnectionMonitor.State, ping : float) -> void:
	if state != _shown:
		_shown = state
		panel.visible = state != ConnectionMonitor.State.GOOD
		print("ConnectionStatus: %s (loss %d%%, ping %d ms, silent %.1f s)" % [ConnectionMonitor.State.keys()[state], roundi(monitor.loss * 100.0), roundi(ping), monitor.silence])
		state_changed.emit(state)
	if state == ConnectionMonitor.State.GOOD:
		return
	icon.state = state
	var lost : bool = state == ConnectionMonitor.State.LOST
	title.text = "NO SIGNAL" if lost else "WEAK CONNECTION"
	title.add_theme_color_override("font_color", Palette.ALARM if lost else Palette.TEXT)
	if lost:
		detail.text = "Waiting for the server... %d s" % floori(monitor.silence)
	else:
		detail.text = "%d%% packets missed   ping %d ms" % [roundi(monitor.loss * 100.0), roundi(ping)]
