class_name PowerReadout
extends Control

##The guard's power readout on the HUD: the region the player is standing in, and the power still free there out of what it could have, in points per
##second, with a bar. Red when not even the cheapest thing could be switched on. Only guards see it (every guard, so a secret attacker among them
##is not given away by a missing readout). Set `grid` and `player` (PlayerHud.bind_power / bind_player).

const CHECK_SECONDS : float = 0.25 #how often it looks which region the player is in

var grid : PowerGrid : set = set_grid
var player : Player

var _region : String = "?" #(not a region id: the first check always redraws)
var _since : float = CHECK_SECONDS
var _font : Font
var _screen : ShiftStyle
var _track : ShiftStyle
var _meter : ShiftStyle


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()
	visible = false


func set_grid(value : PowerGrid) -> void:
	if grid != null and grid.changed.is_connected(queue_redraw):
		grid.changed.disconnect(queue_redraw)
	grid = value
	if grid != null:
		grid.changed.connect(queue_redraw)
	queue_redraw()


##Guards see the power (a player with no role, in the playground, counts as one).
static func shows_power_to(who : Node) -> bool:
	if who == null or not is_instance_valid(who):
		return false
	var role : Role = who.get("role")
	return role == null or role.kind == Role.Kind.GUARD


func _process(delta : float) -> void:
	visible = is_instance_valid(grid) and is_instance_valid(grid.facility) and grid.facility.is_inside_tree() and shows_power_to(player) and player.is_inside_tree()
	if not visible:
		return
	_since += delta
	if _since < CHECK_SECONDS:
		return
	_since = 0.0
	var now : String = grid.facility.region_at(grid.facility.to_local(player.global_position))
	if now != _region:
		_region = now
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(grid) or not is_instance_valid(grid.facility) or _region == "?":
		return
	var map : FacilityMap = grid.facility
	var free : float = grid.available(_region)
	var most : float = grid.capacity(_region)
	var short : bool = free + 0.0001 < grid.settings.cheapest_cost()
	var colour : Color = Palette.ALARM if short else Palette.BACKUP
	var box : Rect2 = Rect2(Vector2.ZERO, size)
	if _screen == null:
		_screen = ShiftStyle.make(ShiftStyle.Kind.SCREEN)
		_track = ShiftStyle.make(ShiftStyle.Kind.TRACK)
		_meter = ShiftStyle.make(ShiftStyle.Kind.SEGMENTS)
	draw_style_box(_screen, box)
	draw_rect(Rect2(Vector2(5.0, 5.0), Vector2(4.0, size.y - 10.0)), map.region_colour(_region))
	ShiftUI.lamp(self, Vector2(size.x - 16.0, 15.0), colour, true, 3.5)
	draw_string(ShiftUI.title_font(), Vector2(16.0, 18.0), map.region_name(_region).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 44.0, 12, Palette.MUTED)
	var text : String = "POWER  %d / %d" % [floori(free), roundi(most)]
	draw_string(_font, Vector2(16.0, 35.0), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, 15, Palette.ALARM if short else Palette.TEXT)
	draw_string(_font, Vector2(size.x - 50.0, 35.0), "pts/s", HORIZONTAL_ALIGNMENT_RIGHT, 38.0, 11, Palette.MUTED)
	var bar : Rect2 = Rect2(Vector2(15.0, size.y - 12.0), Vector2(size.x - 26.0, 8.0))
	draw_style_box(_track, bar)
	if most > 0.0 and free > 0.0:
		_meter.bg_color = colour
		draw_style_box(_meter, Rect2(bar.position, Vector2(bar.size.x * clampf(free / most, 0.0, 1.0), bar.size.y)))
