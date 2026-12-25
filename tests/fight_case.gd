extends "res://tests/test_case.gd"
## What tests with several fighters share.

const Dummy := preload("res://tests/dummy.gd")
const FIGHTER := preload("res://scenes/fighter.tscn")
const TICK := 1.0 / 120.0

enum { RIFLE, SHOTGUN, ROCKETS, RAIL, GRENADES, PLASMA, EAGLE, KARAMBIT, KATANA, BUTTERFLY, REVOLVER }
const BLADES: Array[int] = [KARAMBIT, KATANA, BUTTERFLY]
const SHOOTERS: Array[int] = [RIFLE, SHOTGUN, ROCKETS, RAIL, GRENADES, PLASMA, EAGLE, REVOLVER]
enum { GRAPPLE, SHOCKWAVE, BLINK, REWIND, BARRIER, SWAP, CLOAK, OVERDRIVE }

var _guns: Array[Gun] = [
	Rifle.new(), Shotgun.new(), RocketLauncher.new(),
	RailGun.new(), GrenadeLauncher.new(), PlasmaGun.new(),
	DesertEagle.new(), Karambit.new(), Katana.new(), ButterflyKnife.new(),
	Revolver.new(),
]
var _abilities: Array[Ability] = [
	Grapple.new(), Shockwave.new(), Blink.new(), Rewind.new(),
	Barrier.new(), Swap.new(), Cloak.new(), Overdrive.new(),
]
var _shooter: Dummy
var _target: Dummy
## Every hit the target took, and every hit on the shooter.
var _hits: Array[Hit] = []
var _own_hits: Array[Hit] = []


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
	fighter.abilities = _abilities
	fighter.spawn = _spawn(at)
	fighter.spawn.remove_from_group(Fighter.SPAWNS)
	stage.add_child(fighter)


func _spawn(at: Vector3) -> Marker3D:
	var spot := Marker3D.new()
	spot.position = _origin() + at
	spot.add_to_group(Fighter.SPAWNS)
	stage.add_child(spot)
	return spot


## Two fighters on an open floor, the second one that many metres along +x.
func _face_off(distance: float) -> void:
	await _empty_floor()
	_shooter = _fighter(Vector3.ZERO)
	_target = _fighter(Vector3(distance, 0, 0))
	_hits.clear()
	_own_hits.clear()
	_target.was_hit.connect(_hits.append)
	_shooter.was_hit.connect(_own_hits.append)
	await _wait(0.1)


## One shot at a point. Returns the hit if it landed at once.
func _shoot(which: int, at: Vector3) -> Hit:
	var before := _hits.size()
	_guns[which].shoot(_shooter, _shooter.eyes(), (at - _shooter.eyes()).normalized(), 0)
	return _hits[-1] if _hits.size() > before else null


## How often a gun fires while the button is held.
func _fire_for(gun: Gun, seconds: float) -> int:
	var handler := GunHandler.new([gun] as Array[Gun])
	var state := GunState.new()
	var trigger := GunCommand.new()
	handler.refill(state)
	trigger.fire = true
	_run(handler, state, trigger, seconds)
	return state.fired


func _run(handler: GunHandler, state: GunState, trigger: GunCommand, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		handler.step(state, trigger, TICK)


## Hands that hold a few guns, without anybody around them.
class Hands:
	var state := GunState.new()
	var trigger := GunCommand.new()
	var clicks := 0
	var _handler: GunHandler

	func _init(guns: Array) -> void:
		_handler = GunHandler.new(Array(guns, TYPE_OBJECT, &"Resource", Gun))
		_handler.clicked.connect(func() -> void: clicks += 1)
		_handler.refill(state)

	func wait(seconds: float) -> void:
		for i in maxi(roundi(seconds * 120.0), 1):
			_handler.step(state, trigger, 1.0 / 120.0)

	func pull(seconds: float) -> void:
		trigger.fire = true
		wait(seconds)
		trigger.fire = false

	func press_reload() -> void:
		trigger.reload = true
		wait(0.0)
		trigger.reload = false

	func take_out(which: int) -> void:
		trigger.choose = which
		wait(0.0)
		trigger.choose = -1
