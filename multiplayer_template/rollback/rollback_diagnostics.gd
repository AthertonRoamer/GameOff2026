class_name RollbackDiagnostics
extends CanvasLayer

##Small on-screen readout of netfox timing and rollback cost. Toggle with F3.
##RollbackGameManager adds one automatically on non-lobby peers when Configuration.rollback_diagnostics is true.

var label : Label


func _ready() -> void:
	layer = 100
	label = Label.new()
	label.position = Vector2(8, 8)
	label.add_theme_color_override("font_color", Palette.TEXT)
	label.add_theme_color_override("font_outline_color", Palette.VOID)
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)


func _unhandled_key_input(event : InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		label.visible = not label.visible


func _process(_delta : float) -> void:
	if not label.visible:
		return
	var lines : Array[String] = []
	lines.append("fps %d  tick %d  (%d/s)" % [Engine.get_frames_per_second(), NetworkTime.tick, NetworkTime.tickrate])
	lines.append("rtt %.0f ms  offset %.1f ms  stretch %.2f" % [NetworkTime.remote_rtt * 1000.0, NetworkTime.clock_offset * 1000.0, NetworkTime.clock_stretch_factor])
	if NetworkPerformance.is_enabled():
		lines.append("rollback ticks/frame %d  nodes/tick %.1f" % [NetworkPerformance.get_rollback_ticks(), NetworkPerformance.get_rollback_nodes_simulated_per_tick()])
		lines.append("rollback loop %.2f ms  tick %.2f ms" % [NetworkPerformance.get_rollback_loop_duration_ms(), NetworkPerformance.get_rollback_tick_duration_ms()])
		lines.append("state props sent %d/%d" % [NetworkPerformance.get_sent_state_props_count(), NetworkPerformance.get_full_state_props_count()])
	lines.append("netfox %.1f ms (%d ticks), of which rollback %.1f ms (%d ticks)" % [_tick_loop_us / 1000.0, _ticks_shown, _rollback_us / 1000.0, _rollback_ticks_shown])
	#where the frame goes (Godot's own monitors, which also work in release builds)
	lines.append("process %.1f ms  physics %.1f ms  nav %.1f ms" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0])
	lines.append("draw calls %d  items %d  nodes %d  physics bodies %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.PHYSICS_2D_ACTIVE_OBJECTS)])
	label.text = "\n".join(lines)



# ------------------------------------------------------------------ netfox's own time per frame, measured from its signals (works in release builds,
# where NetworkPerformance is off): the tick loop runs every tick due since the last frame, the rollback loop re-simulates ticks a late state arrived for
var _tick_loop_start : int = 0
var _tick_loop_us : int = 0
var _ticks_this_frame : int = 0
var _ticks_shown : int = 0
var _rollback_start : int = 0
var _rollback_us : int = 0
var _rollback_ticks : int = 0
var _rollback_ticks_shown : int = 0


func _enter_tree() -> void:
	NetworkTime.before_tick_loop.connect(_on_before_tick_loop)
	NetworkTime.on_tick.connect(_on_tick)
	NetworkTime.after_tick_loop.connect(_on_after_tick_loop)
	NetworkRollback.before_loop.connect(_on_before_rollback)
	NetworkRollback.on_process_tick.connect(_on_rollback_tick)
	NetworkRollback.after_loop.connect(_on_after_rollback)


func _exit_tree() -> void:
	NetworkTime.before_tick_loop.disconnect(_on_before_tick_loop)
	NetworkTime.on_tick.disconnect(_on_tick)
	NetworkTime.after_tick_loop.disconnect(_on_after_tick_loop)
	NetworkRollback.before_loop.disconnect(_on_before_rollback)
	NetworkRollback.on_process_tick.disconnect(_on_rollback_tick)
	NetworkRollback.after_loop.disconnect(_on_after_rollback)


func _on_before_tick_loop() -> void:
	_tick_loop_start = Time.get_ticks_usec()
	_ticks_this_frame = 0


func _on_tick(_delta : float, _tick : int) -> void:
	_ticks_this_frame += 1


func _on_after_tick_loop() -> void:
	_tick_loop_us = Time.get_ticks_usec() - _tick_loop_start
	_ticks_shown = _ticks_this_frame


func _on_before_rollback() -> void:
	_rollback_start = Time.get_ticks_usec()
	_rollback_ticks = 0


func _on_rollback_tick(_tick : int) -> void:
	_rollback_ticks += 1


func _on_after_rollback() -> void:
	_rollback_us = Time.get_ticks_usec() - _rollback_start
	_rollback_ticks_shown = _rollback_ticks
