class_name Descent
extends Node3D
## Runs a match on the floors below, in which all of you are on the same side. An elevator takes
## you from one floor to the next. Each one is dark and full of monsters, and only once the last
## of them is gone the elevator goes on. At the bottom waits the biggest of all.
##
## In an online match the host decides what happens to the elevator and to the monsters. Every
## game builds the same floors by itself, because all that it takes is a few numbers.

enum Phase { OFF, RIDE, HUNT, CLEAR, OVER }

signal turned(to: Phase)

const PLACE := "res://scenes/arena/depths.tscn"
## Seconds from one floor to the next, and to the first one.
const RIDE := 7.0
const FIRST_RIDE := 5.0
## Everybody has to be on board for that long.
const WAITS := 1.2
const BOTTOM := FloorPlan.FLOORS + 1

var phase := Phase.OFF
## Which floor it is, counted down from the top.
var number := 0
var seed_number := 0
var people := 1
var plan: FloorPlan
var built: BuiltFloor
var elevator: Elevator

var _decides := false
var _torches: Dictionary[Fighter, Torch] = {}
var _aboard_for := 0.0


func is_on() -> bool:
	return phase != Phase.OFF


## A new run, from the top. Only one game decides, and the others hear of it.
func begin(is_descent: bool, decides: bool) -> void:
	_leave_floor()
	_decides = decides
	elevator = Nearby.all(Elevator.GROUP, self).front() if is_descent else null
	if elevator == null:
		_turn_to(Phase.OFF)
		_put_torches_away()
		return
	if decides:
		seed_number = randi() & 0xffffff
		go_down_to(1, everybody().size())


func everybody() -> Array[Fighter]:
	var found: Array[Fighter] = []
	found.assign(Nearby.all(Fighter.GROUP, self))
	return found


func _turn_to(next: Phase) -> void:
	phase = next
	_aboard_for = 0.0
	turned.emit(phase)


func _physics_process(delta: float) -> void:
	if not is_on():
		return
	_hand_out_torches()
	match phase:
		Phase.RIDE:
			_go_on_with_ride()
		Phase.HUNT:
			if _decides and _is_clear():
				_turn_to(Phase.CLEAR)
				elevator.call_back(true)
		Phase.CLEAR:
			_aboard_for = _aboard_for + delta if _are_all_aboard() else 0.0
			if _decides and _aboard_for >= WAITS:
				go_down_to(number + 1, everybody().size())


# --- From floor to floor --------------------------------------------------


## The gate shuts, and the next floor is on its way.
func go_down_to(next: int, how_many: int) -> void:
	number = next
	people = how_many
	plan = FloorPlan.of(seed_number, number, people)
	elevator.call_back(false)
	elevator.show_floor(number)
	elevator.ride(FIRST_RIDE if number == 1 else RIDE)
	for who in everybody():
		if who.decides_hits() and not Elevator.holds(who.position):
			who.put_at(who.spawn.global_position)
	_turn_to(Phase.RIDE)


## While nobody can see it, the old floor goes and the next one comes, one room at a time.
func _go_on_with_ride() -> void:
	if elevator.is_covered() and (built == null or built.plan != plan):
		_leave_floor()
		built = BuiltFloor.new(plan)
		add_child(built)
	elif built and built.plan == plan and Engine.get_physics_frames() % 3 == 0:
		built.build_next()
	if not elevator.is_riding():
		if built == null or built.plan != plan:
			_leave_floor()
			built = BuiltFloor.new(plan)
			add_child(built)
		built.build_all()
		_turn_to(Phase.HUNT)


func _leave_floor() -> void:
	if built:
		built.free()
		built = null


func _is_clear() -> bool:
	return false


func _are_all_aboard() -> bool:
	var living := everybody().filter(func(who: Fighter) -> bool: return not who.down)
	return not living.is_empty() and living.all(func(who: Fighter) -> bool: return Elevator.holds(who.position))


# --- Light ----------------------------------------------------------------


func _hand_out_torches() -> void:
	for who: Variant in _torches.keys():
		if not is_instance_valid(who):
			_torches[who].queue_free()
			_torches.erase(who)
	for who in everybody():
		if not _torches.has(who):
			_torches[who] = Torch.new(who, who.own_camera())
			add_child(_torches[who])


func _put_torches_away() -> void:
	for torch: Torch in _torches.values():
		torch.queue_free()
	_torches.clear()
