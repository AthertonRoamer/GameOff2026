extends RefCounted

## netfox counts its ticks on the wall clock. Movie Maker renders frames slower or faster than real time, so the film swaps both of netfox's clocks for
## these, which run on the film's own time (set by the director every frame with set_now). Not part of the game (tools/film).


class Stepping extends NetworkClocks.SteppingClock:
	static var now : float = 1000.0
	func get_raw_time() -> float:
		return now


class System extends NetworkClocks.SystemClock:
	static var now : float = 1000.0
	func get_raw_time() -> float:
		return now


static func set_now(seconds : float) -> void:
	Stepping.now = seconds
	System.now = seconds


## Puts the film's clocks into netfox. Call before NetworkTime.start().
static func install() -> void:
	var stepping : Stepping = Stepping.new()
	stepping.set_time(Stepping.now)
	NetworkTime._clock = stepping
	var system : System = System.new()
	system.set_time(0.0)
	NetworkTimeSynchronizer._clock = system
