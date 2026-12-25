extends "res://tests/test_case.gd"
## What tests with several fighters share.

const Dummy := preload("res://tests/dummy.gd")
const FIGHTER := preload("res://scenes/fighter.tscn")
const TICK := 1.0 / 120.0

enum { RIFLE, SHOTGUN, ROCKETS, RAIL, GRENADES, PLASMA, EAGLE, KARAMBIT, KATANA, BUTTERFLY }

var _guns: Array[Gun] = [
	Rifle.new(), Shotgun.new(), RocketLauncher.new(),
	RailGun.new(), GrenadeLauncher.new(), PlasmaGun.new(),
	DesertEagle.new(), Karambit.new(), Katana.new(), ButterflyKnife.new(),
]


## A new patch of floor, with nobody left on the others.
func _empty_floor() -> void:
	for group: StringName in [Fighter.GROUP, HealthPack.GROUP]:
		for thing in tree.get_nodes_in_group(group):
			thing.free()
	_next_plot += 1
	_block(Vector3(0, -1, 0), Vector3(200, 1, 60))
	await _settle()


func _fighter(at: Vector3) -> Dummy:
	var fighter: Node3D = FIGHTER.instantiate()
	fighter.set_script(Dummy)
	_enter(fighter, at)
	return fighter


func _enter(fighter: Fighter, at: Vector3) -> void:
	fighter.tuning = MoveTuning.new()
	fighter.rules = MatchRules.new()
	fighter.arsenal = _guns
	fighter.spawn = _spawn(at)
	fighter.spawn.remove_from_group(Fighter.SPAWNS)
	stage.add_child(fighter)


func _spawn(at: Vector3) -> Marker3D:
	var spot := Marker3D.new()
	spot.position = _origin() + at
	spot.add_to_group(Fighter.SPAWNS)
	stage.add_child(spot)
	return spot
