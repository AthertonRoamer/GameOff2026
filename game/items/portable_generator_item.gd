class_name PortableGeneratorItem
extends Item

##The technician's portable generator. Carried, it takes a slot like any item. On the floor it is a generator like the facility's (PowerGrid.add_portable): while it
##runs it adds as much power as a facility region generator (or `output`, if set) to the region it stands in, and hums.
##  Put down on purpose (chosen and clicked, or dropped with G) it starts running. Found lying about, or fallen from a dead player, it is off.
##  Hold E on it to start it or turn it off; a shot damages it, shot down it stops, and a guard repairs it by holding E. Tap E to pick it up (not while it is shot down).
##While it is on the floor it is a Pickup like any other, with a generator drawn in place of the icon (PortableGeneratorVisual) and a body that takes the E and
##the shots (PortableGeneratorBody). It is not drawn on the maps: it is an item lying about.

@export_range(-1.0, 200.0, 1.0, "or_greater", "suffix:pts/s") var output : float = -1.0 ## -1: the same as a facility region generator (PowerSettings.region_generator_output)


func _init() -> void:
	click_use = ClickUse.PLACE


static func key_of(pickup : Pickup) -> String:
	return "portable:%d" % pickup.pickup_id


func on_floor(pickup : Pickup, control : PickupControl) -> void:
	var visual : PortableGeneratorVisual = PortableGeneratorVisual.new()
	visual.name = "Generator"
	visual.pickup = pickup
	visual.grid = control.power
	visual.key = key_of(pickup)
	pickup.add_child(visual)
	pickup.icon_sprite.visible = false
	pickup.remove_from_group(PlayerInteractor.GROUP) #(its body takes the E: a tap picks it up, a hold works the generator)
	if control.power != null:
		var map : FacilityMap = control.power.facility
		var region : String = map.region_at(map.to_local(pickup.global_position)) if map != null else ""
		control.power.add_portable(key_of(pickup), region, output_on(control.power), pickup.global_position, pickup.placed_by >= 0)


func off_floor(pickup : Pickup, control : PickupControl) -> void:
	if control.power != null:
		control.power.remove_portable(key_of(pickup))


func can_take_from_floor(pickup : Pickup) -> bool:
	var grid : PowerGrid = pickup.control.power if pickup.control != null else null
	return grid == null or grid.portable_state(key_of(pickup)) != Generator.State.DESTROYED


## Points per second it gives on this grid: its own output if set, otherwise the same as a facility generator powering a region.
func output_on(grid : PowerGrid) -> float:
	if output >= 0.0:
		return output
	return grid.settings.region_generator_output if grid != null and grid.settings != null else PowerGrid.DEFAULT_SETTINGS.region_generator_output
