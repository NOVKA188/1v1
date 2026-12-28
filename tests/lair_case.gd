extends "res://tests/fight_case.gd"
## What tests share that need somebody from the floors below: the hall at the bottom, which is wide
## and empty, or any other floor.

const State := Monster.State

var _plan: FloorPlan
var _floor: BuiltFloor
var _lair: Lair
var _slain: Array = []


## An empty hall with nobody in it but one fighter, who looks ahead.
func _hall(at := Vector3(0.0, 0.0, -12.0), which := FloorPlan.FLOORS + 1, luck := 3) -> void:
	if _floor:
		_floor.free()
	for group: StringName in [Fighter.GROUP, ThrownHead.GROUP]:
		for thing in tree.get_nodes_in_group(group):
			thing.free()
	_plan = FloorPlan.of(luck, which)
	_plan.monsters.clear()
	_floor = BuiltFloor.new(_plan)
	_floor.build_all()
	stage.add_child(_floor)
	var ways := Ways.new(_plan)
	ways.build_all()
	_lair = Lair.new(_plan, ways)
	_floor.add_child(_lair)
	_slain.clear()
	_lair.lost.connect(func(who: Monster, hit: Hit) -> void: _slain.append([who, hit.shooter if hit else null]))
	_target = _friend(at)
	_lair.open()
	await _settle()


func _friend(at: Vector3) -> Dummy:
	var friend: Node3D = FIGHTER.instantiate()
	friend.set_script(Dummy)
	_enter(friend, at - _origin())
	friend.rules.mode = MatchRules.Mode.DESCENT
	friend.was_hit.connect(func(hit: Hit) -> void: _hits.append(hit))
	_hits.clear()
	return friend


func _awake(kind: int, at: Vector3) -> Monster:
	var one := _lair.bring(_lair.monsters.size(), kind, at)
	one.turn_to(State.HUNT)
	return one


func _wound(at: Monster, amount: float, push := Vector3.ZERO, from := Vector3.INF) -> void:
	var hit := Hit.new()
	hit.shooter = _target
	hit.gun = _target.gun()
	hit.amount = amount
	hit.push = push
	hit.from = _target.eyes() if from == Vector3.INF else from
	at.take(hit)
