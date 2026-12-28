class_name Brute
extends Monster
## As wide as a door. It roars, and then it runs straight ahead until something is in its way.
## Get out of there in time, and it runs into a wall and does not know where it is for a while.

const RUNS_FROM := 11.0
const WARNS := 1.0
const RUNS := 13.0
const LONGEST := 1.45
## It can turn a little while it runs, in radians per second.
const STEERS := 0.5
## How close its middle has to come to somebody's body, in metres.
const REACH := 1.0
const PUSH := Vector2(14.0, 6.0)
## Seconds until it goes on, after a wall and without one.
const DIZZY := 2.3
const RESTS := 0.9
## Metres between two of its steps.
const STRIDE := 1.85

var _rests_for := RESTS
var _steps := 0


func _hunt(delta: float) -> void:
	var way := _heading()
	_face(way, delta, 5.0)
	_go(way, MonsterKind.SPEED[kind])
	if sees_prey and _is_straight and gap < RUNS_FROM and clock > 0.4:
		turn_to(State.WARN)


func _warn(delta: float) -> void:
	if prey:
		_face(prey.position + prey.moving() * 0.25 - position, delta, 5.0)
	if clock >= WARNS:
		turn_to(State.ATTACK)


func _attack(delta: float) -> void:
	if prey and gap > 3.0:
		_face(prey.position - position, delta, STEERS)
	_wish = ahead() * RUNS
	if _met_wall and clock > 0.12:
		_rests_for = DIZZY
		turn_to(State.REST)
		velocity = Vector3.ZERO
	elif clock >= LONGEST:
		_rests_for = RESTS
		turn_to(State.REST)


## Nothing stops it while it runs, least of all a door.
func _gets_through(door: HeavyDoor) -> bool:
	if state == State.ATTACK:
		door.burst_open()
	return state == State.ATTACK


func _rest(_delta: float) -> void:
	if clock >= _rests_for:
		turn_to(State.HUNT)


func harm() -> void:
	if state != State.ATTACK:
		return
	for who in lair.own:
		if who not in _got and who.distance_to(middle()) < REACH:
			_hurt(who, ahead() * PUSH.x + Vector3.UP * PUSH.y)


func _show_change() -> void:
	match state:
		State.WARN:
			say(preload("res://audio/brute_roars.wav"), 0.0, randf_range(0.93, 1.05))
		State.REST:
			say(preload("res://audio/brute_crash.wav"))


## Everybody can hear it come.
func _process(_delta: float) -> void:
	if int(gait / STRIDE) != _steps and not down:
		_steps = int(gait / STRIDE)
		say(preload("res://audio/brute_step.wav"), -4.0, randf_range(0.9, 1.1))
