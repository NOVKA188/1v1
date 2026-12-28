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
## All of the next floor is there, with everybody who lives on it.
signal furnished
## A monster is gone, and perhaps somebody did it.
signal slain(who: Monster, by: Fighter)
## All of you are down, or the biggest of them is.
signal ended(is_won: bool)

const PLACE := "res://scenes/arena/depths.tscn"
## Seconds from one floor to the next, and to the first one.
const RIDE := 7.0
const FIRST_RIDE := 5.0
## Everybody has to be on board for that long.
const WAITS := 1.2
## Nobody could help any more for that long.
const GIVES_UP := 1.5
## How long you see the biggest of them fall before the run is over.
const FALLS := 4.0
## Everybody starts with so many boxes of shots for each gun, besides what is in it.
const BOXES := 2
## On the way down everybody gets back to this share of their health, if they had less.
const RESTED := 0.5
## One part of the next floor comes in so many ticks.
const BUILDS := 3
## Seconds for which the lamps are out when some more of them come, and how weak the light that
## you carry is then.
const DARK := 1.3
const WEAK := 0.25

var phase := Phase.OFF
## Which floor it is, counted down from the top.
var number := 0
var seed_number := 0
var people := 1
var is_won := false
## Seconds since the first ride began, until it is over.
var time := 0.0
var plan: FloorPlan
var built: BuiltFloor
var ways: Ways
var lair: Lair
var elevator: Elevator
var rescue := Rescue.new()

var _decides := false
## By the ids of those who carry them, because somebody may leave.
var _torches: Dictionary[int, Torch] = {}
## Seconds for which nothing has kept you here any more.
var _ready_for := 0.0
var _hopeless_for := 0.0
var _dark_left := 0.0


func _ready() -> void:
	add_child(rescue)


func is_on() -> bool:
	return phase != Phase.OFF


## A new run, from the top. Only one game decides, and the others hear of it.
func begin(is_descent: bool, decides: bool) -> void:
	_leave_floor()
	rescue.stop()
	_decides = decides
	number = 0
	time = 0.0
	is_won = false
	elevator = Nearby.all(Elevator.GROUP, self).front() if is_descent else null
	if elevator == null:
		_turn_to(Phase.OFF)
		_put_torches_away()
		return
	for who in everybody():
		if who.decides_hits():
			who.ration(BOXES)
	if decides:
		seed_number = randi() & 0xffffff
		go_down_to(1, everybody().size())


## Nothing goes on until the next run.
func stop() -> void:
	if phase not in [Phase.OFF, Phase.OVER]:
		_turn_to(Phase.OVER)


## What the middle of the screen says while somebody is down.
func what_comes(who: Fighter) -> String:
	if phase == Phase.OVER or rescue.is_hopeless(everybody()):
		return "Nobody is left to help you"
	if rescue.is_strong(who, everybody()):
		return "You get up in %.1f" % ((1.0 - rescue.progress_of(who)) * Rescue.ALONE)
	if rescue.helper_of(who):
		return "Up in %.1f" % ((1.0 - rescue.progress_of(who)) * Rescue.SECONDS)
	return "Somebody has to stand next to you"


## What there is to do right now, for the top of the screen.
func what_to_do() -> String:
	match phase:
		Phase.HUNT:
			return "%d left" % left()
		Phase.CLEAR:
			return "" if plan.is_bottom() else "Go back to the elevator"
	return ""


## Monsters that are still somewhere on this floor.
func left() -> int:
	return lair.left() if lair else 0


func everybody() -> Array[Fighter]:
	var found: Array[Fighter] = []
	found.assign(Nearby.all(Fighter.GROUP, self))
	return found


func _turn_to(next: Phase) -> void:
	phase = next
	_ready_for = 0.0
	_hopeless_for = 0.0
	turned.emit(phase)


func _physics_process(delta: float) -> void:
	if not is_on():
		return
	_hand_out_torches()
	_shine(delta)
	rescue.step(everybody(), delta)
	match phase:
		Phase.RIDE:
			_go_on_with_ride()
		Phase.HUNT:
			if _decides and lair.left() == 0:
				_turn_to(Phase.CLEAR)
				elevator.call_back(not plan.is_bottom())
		Phase.CLEAR:
			_ready_for = _ready_for + delta if plan.is_bottom() or _are_all_aboard() else 0.0
			if _decides and _ready_for >= (FALLS if plan.is_bottom() else WAITS):
				_leave()
	if phase in [Phase.HUNT, Phase.CLEAR]:
		time += delta
		_look_for_hope(delta)


# --- From floor to floor --------------------------------------------------


func _leave() -> void:
	if plan.is_bottom():
		_finish(true)
	else:
		go_down_to(number + 1, everybody().size())


## The gate shuts, and the next floor is on its way.
func go_down_to(next: int, how_many: int) -> void:
	number = next
	people = how_many
	plan = FloorPlan.of(seed_number, number, people, Lair.CROWD[Lair.level_of(everybody()[0].rules)])
	elevator.call_back(false)
	elevator.show_floor(number)
	elevator.ride(FIRST_RIDE if number == 1 else RIDE)
	rescue.begin_floor()
	for who in everybody():
		if who.decides_hits():
			_take_along(who)
	_turn_to(Phase.RIDE)


## Nobody stays behind, whether they can stand or not.
func _take_along(who: Fighter) -> void:
	if who.down:
		who.yaw = who.spawn.global_rotation.y
		who.pitch = 0.0
		who.get_up(who.spawn.global_position, RESTED)
	elif not Elevator.holds(who.position):
		who.put_at(who.spawn.global_position)
	who.heal(maxf(who.most_health() * RESTED - who.health, 0.0))


## While nobody can see it, the old floor goes and the next one comes, one part at a time: its
## rooms, the ways through them, and then whoever lives there.
func _go_on_with_ride() -> void:
	if elevator.is_covered() and not _is_right_floor():
		_change_floor()
	elif _is_right_floor() and not _is_furnished() and Engine.get_physics_frames() % BUILDS == 0:
		_build_next()
	if not elevator.is_riding():
		if not _is_right_floor():
			_change_floor()
		while not _is_furnished():
			_build_next()
		lair.open()
		_turn_to(Phase.HUNT)


func _is_right_floor() -> bool:
	return built != null and built.plan == plan


func _is_furnished() -> bool:
	return built.is_finished() and ways.is_finished() and lair.is_finished()


func _change_floor() -> void:
	_leave_floor()
	built = BuiltFloor.new(plan)
	add_child(built)
	ways = Ways.new(plan)
	lair = Lair.new(plan, ways)
	lair.harm = Lair.HARM[Lair.level_of(everybody()[0].rules)]
	lair.decides = _decides
	lair.lost.connect(slain.emit)
	lair.sprung.connect(func() -> void: _go_dark())
	lair.refilled.connect(built.refill)
	built.add_child(lair)


func _build_next() -> void:
	if not built.is_finished():
		built.build_next()
	elif not ways.is_finished():
		ways.build_next()
	else:
		lair.build_next()
	if _is_furnished():
		furnished.emit()


func _leave_floor() -> void:
	if built:
		built.free()
		built = null
		lair = null


func _are_all_aboard() -> bool:
	var living := everybody().filter(func(who: Fighter) -> bool: return not who.down)
	return not living.is_empty() and living.all(func(who: Fighter) -> bool: return Elevator.holds(who.position))


## Once nobody is left who could help anybody, it is over.
func _look_for_hope(delta: float) -> void:
	_hopeless_for = _hopeless_for + delta if rescue.is_hopeless(everybody()) else 0.0
	if _decides and _hopeless_for >= GIVES_UP:
		_finish(false)


func _finish(won: bool) -> void:
	is_won = won
	_turn_to(Phase.OVER)
	ended.emit(won)


# --- Light ----------------------------------------------------------------


func _go_dark() -> void:
	_dark_left = DARK
	Effects.sound(self, Vector3.UP * 2.0, preload("res://audio/lights_out.wav"), 2.0)


## All lamps go out for a moment, and even the light that you carry gets weak.
func _shine(delta: float) -> void:
	_dark_left -= delta
	var power := 0.0 if _dark_left > 0.0 else 1.0
	if built:
		built.dim(power)
	for torch: Torch in _torches.values():
		torch.power = move_toward(torch.power, WEAK if _dark_left > 0.0 else 1.0, delta * 4.0)


func _hand_out_torches() -> void:
	for id: int in _torches.keys():
		if not is_instance_id_valid(id):
			_torches[id].queue_free()
			_torches.erase(id)
	for who in everybody():
		var id := who.get_instance_id()
		if not _torches.has(id):
			_torches[id] = Torch.new(who, who.own_camera())
			add_child(_torches[id])


func _put_torches_away() -> void:
	for torch: Torch in _torches.values():
		torch.queue_free()
	_torches.clear()
