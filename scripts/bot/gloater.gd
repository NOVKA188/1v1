class_name Gloater
extends RefCounted
## Some opponents make fun of you when they have got you in a duel. They run over to where you
## lie, and crouch up and down on you or show off what they have in their hands. That is the
## fun of it, so they stop as soon as you are back.

enum How { CROUCHING, SHOWING_OFF }

## How often they do it if they can: never, now and then, or after most of their kills. Every
## match brings another one.
const TEMPERS: Array[float] = [0.0, 0.35, 0.7]
## Only so many of them show off something. All the others crouch.
const SHOW_OFFS := 0.2
## So many seconds after you died your body has fallen over, and this close to the floor it has
## come down. Then they know whether they get there.
const FALLS := 0.8
const DOWN := 1.0
## They are done with it so many seconds before you are back.
const OVER_BEFORE := 0.5
## Getting there may take at most this share of the time they have.
const ON_THE_WAY := 0.65
## So many metres from where you lie they turn to you. From the next one on they are there,
## and they want to stop this close to the middle.
const CLOSE := 1.5
const THERE := 0.7
const MIDDLE := 0.25
## Seconds they are down, and then up again.
const BEAT := 0.17
## Whoever fell off a ring sees them so many metres from the edge of it, as it is in so many seconds.
const FROM_THE_EDGE := 1.0
const SOON := 2.0
## They only show something off once they face you.
const FACING_YOU := deg_to_rad(15.0)
const FLAT := Vector3(1.0, 0.0, 1.0)

var temper := 0.0
var likes := How.CROUCHING

var _me: Fighter
var _paths: ArenaPaths
var _pilot: Pilot
var _runner: Runner
var _hurrying := Runner.hurrying()
## Whoever it is in the mood to make fun of, until it notices that they are down, and whoever
## it makes fun of right now.
var _killed: Fighter
var _you: Fighter
var _were_you_down := false
var _is_worth_it := false
## The floor where you lie, if there is any right now, and which way you looked. You see yourself
## from behind.
var _has_a_place := false
var _place := Vector3.INF
var _your_look := Vector3.FORWARD
## Whether it can walk there in a straight line by now.
var _is_open := false
var _beat := 0.0


func _init(me: Fighter, paths: ArenaPaths, pilot: Pilot, runner: Runner) -> void:
	_me = me
	_paths = paths
	_pilot = pilot
	_runner = runner
	start_over()


## Somebody else in the next match, perhaps.
func start_over() -> void:
	temper = TEMPERS.pick_random()
	likes = How.SHOWING_OFF if randf() < SHOW_OFFS else How.CROUCHING
	stop()


func stop() -> void:
	_killed = null
	_you = null


func is_busy() -> bool:
	return is_instance_valid(_you)


## Nobody would see it if they vanished now.
func wants_to_be_seen() -> bool:
	return is_busy() or is_instance_valid(_killed)


## Crouching needs nothing but the legs.
func needs_hands() -> bool:
	return is_busy() and likes == How.SHOWING_OFF


func has_killed(you: Fighter) -> void:
	_killed = you if randf() < temper else null


## It starts when it notices that you are down, and goes on until you are back for all it knows,
## or until something else is more important.
func look_out(are_you_down: bool, has_time: bool) -> void:
	if are_you_down and not _were_you_down and is_instance_valid(_killed):
		_begin(_killed)
	_were_you_down = are_you_down
	if is_busy():
		_look_where_you_lie()
		if not are_you_down or not has_time or _time_left() <= 0.0 or not _is_still_worth_it():
			_you = null


func _begin(you: Fighter) -> void:
	_killed = null
	_you = you
	_place = you.position
	_your_look = you.look()
	_is_worth_it = false
	_beat = 0.0


func _time_left() -> float:
	return _you.down_left - OVER_BEFORE


## Your body may still fly, and slide on later. While there is no floor below, nobody knows
## where it will end up. Only on a ring that does not matter: you look on from beside it.
func _look_where_you_lie() -> void:
	var place := _runner.floor_under(_you.lies_at())
	var ring := BreakingRim.near(_me) if place == Vector3.INF and _me.rules.has_rounds() else null
	if ring:
		var out := ring.towards(_you.lies_at())
		place = ring.global_position + out * (ring.reaches(SOON) - FROM_THE_EDGE)
		_your_look = -out
	_has_a_place = place != Vector3.INF
	if _has_a_place:
		_place = place
	_is_open = _pilot.is_open(_me.position, _place)
	_runner.go_to(_paths.nearest(_place))


## It thinks about that once.
func _is_still_worth_it() -> bool:
	if not _is_worth_it and _you.down_time >= FALLS and _you.lies_at().y < _place.y + DOWN:
		_is_worth_it = _gets_there()
		return _is_worth_it
	return true


func _gets_there() -> bool:
	if not _has_a_place:
		return false
	var there := _paths.nearest(_place)
	var far := _paths.length(_paths.nearest(_me.position), there)
	return _pilot.is_open(_paths.spots[there], _place) and far / _me.tuning.run_speed < _time_left() * ON_THE_WAY


func go(s: MoveState, command: MoveCommand, delta: float) -> void:
	if not _is_open:
		_runner.taste = _hurrying
		_runner.follow(s, command, delta)
		return
	_pilot.steer(s, command, _place, ArenaPaths.Way.WALK)
	command.move = Runner.keys_for(command.wish(), _me.yaw) if _apart() > MIDDLE + _glides() else Vector2.ZERO
	if _is_there() and likes == How.CROUCHING:
		_beat += delta
		command.slide = fmod(_beat, BEAT * 2.0) < BEAT


## Seconds until it has to look somewhere else than where it goes, or INF.
func aims_in() -> float:
	return 0.0 if _is_open else INF


func way() -> Vector3:
	return -_your_look if _apart() < CLOSE else _place + Vector3.UP - _me.eyes()


## Nobody shows off an empty gun, so then it is the blade's turn.
func show(trigger: GunCommand) -> void:
	trigger.fire = false
	if _me.guns.is_loading or _me.guns.loaded[_me.guns.current] == 0:
		trigger.choose = _me.carried[-1]
	trigger.show_off = _is_there() and _me.look().angle_to(-_your_look) < FACING_YOU


func _is_there() -> bool:
	return _is_open and _apart() < THERE and _glides() < THERE


## Metres it still goes on if it lets go of the keys.
func _glides() -> float:
	return _me.state.flat_speed() / _me.tuning.ground_friction


func _apart() -> float:
	return ((_place - _me.position) * FLAT).length()
