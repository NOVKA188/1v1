class_name Giant
extends Monster
## The biggest of them all waits at the bottom. It looks like the figure on a restroom door, as
## high as a house, and its head is a lamp. It turns slowly, so whoever is not the one it is after
## can get behind it, where it is soft.
##
## It stomps, and a wave runs over the floor that everybody has to jump over. Its light turns into
## a beam that follows somebody around, and only a post stops it. Whoever stands at its feet gets
## its arm. A hard strike in its back hurts it a lot and spoils whatever it is doing, but then it
## spins around with both arms out. And when it is hurt badly enough, all lamps go out and it
## calls the small ones.

enum Act { NOTHING, STOMP, BEAM, SLAM, CALL, SPIN }

## Seconds for which it warns, goes on, and rests, by what it does.
const WARN_TIMES := {Act.NOTHING: 1.0, Act.STOMP: 0.95, Act.BEAM: 1.4, Act.SLAM: 0.7, Act.CALL: 1.3, Act.SPIN: 0.55}
const TIMES := {Act.NOTHING: 0.1, Act.STOMP: 0.45, Act.BEAM: 3.6, Act.SLAM: 0.45, Act.CALL: 1.6, Act.SPIN: 0.4}
const REST_TIMES := {Act.NOTHING: 0.5, Act.STOMP: 1.0, Act.BEAM: 1.7, Act.SLAM: 1.1, Act.CALL: 0.7, Act.SPIN: 0.9}
## The next stomp of a row comes sooner than the first.
const NEXT_STOMP := 0.62
const WAITS := 1.3
## It stays between the posts, this far from the middle of the hall at most.
const HOME := Vector2(4.2, 4.2)
const KEEPS_AWAY := 5.0
## How quickly it turns, in radians per second, and how quickly the beam does.
const TURNS_ROUND := 1.15
const FOLLOWS := 0.62
## Whoever is this close may get its arm, in metres, if they are not too far beside where it looks.
const ARM := 6.6
const ARM_WIDTH := 75.0
const ALL_AROUND := 200.0
const ARM_HEIGHT := 4.0
## What each of them takes, as a share of what it takes at most.
const STOMP_SHARE := 0.85
const SLAM_SHARE := 1.2
const SPIN_SHARE := 1.0
const BEAM_SHARE := 0.25
## The beam hurts again after so many seconds, and is so thick.
const BURNS := 0.2
const BEAM_WIDTH := 0.45
## No single hit takes more than this, and a strike that would kill anybody else this much.
const MOST_AT_ONCE := 120.0
const BACKSTAB := 200.0
## In its back everything counts that many times as much. How far that reaches from straight
## behind it, in degrees.
const BEHIND := 1.5
const BACK := 70.0
## It calls the others when it has only this share of its health left, and how many of them come.
const CALLS_AT: Array[float] = [0.75, 0.5, 0.25]
const CALLED := 4
const CALLED_FOR_EACH := 2
## It stays angry at somebody who hurt it for so many seconds.
const ANGRY := 4.0
const EYES := 5.35
## The light in its head, when it looks for somebody and when it gets dangerous.
const LOOKS := 7.0

var act := Act.NOTHING
## How far its light points up, in radians.
var tilt := -0.2

var _wait := WAITS
var _stomps_left := 0
var _calls := 0
var _last_act := Act.NOTHING
var _angry_at: Fighter
var _angry_for := 0.0
var _burn_left := 0.0
var _is_stabbed := false
var _lamp := SpotLight3D.new()
var _beam := GhostLight.new()
var _hum := AudioStreamPlayer3D.new()


func _ready() -> void:
	super()
	_lamp.light_color = color()
	_lamp.light_specular = 0.0
	_lamp.spot_range = 48.0
	_lamp.spot_angle = 26.0
	_lamp.spot_attenuation = 0.6
	_lamp.position.y = EYES
	add_child(_lamp)
	add_child(_beam)
	_hum.stream = preload("res://audio/giant_beam_loop.wav")
	_hum.position.y = EYES
	_hum.unit_size = 18.0
	add_child(_hum)


# --- What it does ---------------------------------------------------------


func think() -> void:
	if state == State.ASLEEP:
		super()
		return
	prey = _choose_prey()
	sees_prey = prey != null


## Whoever hurt it last draws it away from the others.
func _choose_prey() -> Fighter:
	if _angry_for > 0.0 and is_instance_valid(_angry_at) and not _angry_at.down:
		return _angry_at
	return super()


func _on_hurt(hit: Hit) -> void:
	super(hit)
	if _angry_for <= 0.0 or hit.shooter == _angry_at:
		_angry_at = hit.shooter
		_angry_for = ANGRY
	if _is_stabbed and (act not in [Act.SPIN, Act.CALL] or state not in [State.WARN, State.ATTACK]):
		_begin(Act.SPIN)
	_is_stabbed = false


func step(delta: float) -> void:
	_angry_for -= delta
	super(delta)
	var middle := lair.plan.middle_of_hall()
	position.x = clampf(position.x, middle.x - HOME.x, middle.x + HOME.x)
	position.z = clampf(position.z, middle.z - HOME.y, middle.z + HOME.y)


func _hunt(delta: float) -> void:
	var to := _flat(prey.position - position)
	_face(to, delta, TURNS_ROUND)
	_look_at(prey, delta, 1.5)
	if gap > KEEPS_AWAY:
		_go(ahead(), MonsterKind.SPEED[kind])
	_wait -= delta
	if _wait <= 0.0:
		_begin(_next_act())


## The less it has left, the less it waits, and the more often it stomps.
func _next_act() -> Act:
	var left := health / most_health()
	if _calls < CALLS_AT.size() and left < CALLS_AT[_calls]:
		_calls += 1
		return Act.CALL
	if gap < ARM and ahead().angle_to(_flat(prey.position - position)) < deg_to_rad(ARM_WIDTH) and _last_act != Act.SLAM:
		return Act.SLAM
	if _last_act == Act.STOMP:
		return Act.BEAM
	_stomps_left = 1 if left > 0.66 else 2 if left > 0.33 else 3
	return Act.STOMP


func _begin(next: Act) -> void:
	act = next
	_last_act = _last_act if next in [Act.CALL, Act.SPIN] else next
	turn_to(State.WARN)


func _warn(delta: float) -> void:
	if prey and act not in [Act.SLAM, Act.SPIN]:
		_face(prey.position - position, delta, TURNS_ROUND * 0.7)
		_look_at(prey, delta, 2.0 if act == Act.BEAM else 1.0)
	if clock >= WARN_TIMES[act]:
		turn_to(State.ATTACK)


func _attack(delta: float) -> void:
	if act == Act.BEAM and prey:
		_face(prey.position - position, delta, FOLLOWS)
		_look_at(prey, delta, FOLLOWS)
	if clock < TIMES[act]:
		return
	if act == Act.STOMP:
		_stomps_left -= 1
		if _stomps_left > 0:
			turn_to(State.WARN)
			clock = WARN_TIMES[act] - NEXT_STOMP
			return
	turn_to(State.REST)


func _rest(_delta: float) -> void:
	if clock >= REST_TIMES[act]:
		_wait = WAITS * (0.35 + 0.65 * health / most_health())
		turn_to(State.HUNT)


func _look_at(who: Fighter, delta: float, pace: float) -> void:
	var from := lamp_at()
	var way := who.middle() - from
	tilt = move_toward(tilt, atan2(way.y, _flat(way).length()), pace * delta)


# --- In every game --------------------------------------------------------


func picture(now: float) -> MonsterPicture:
	var made := super(now)
	made.tilt = tilt
	made.act = act
	return made


func _copy(last: MonsterPicture, next: MonsterPicture, share: float) -> void:
	tilt = lerpf(last.tilt, next.tilt, share)
	act = last.act as Act


func lamp_at() -> Vector3:
	return position + Vector3.UP * EYES


## The way its light goes.
func beam_way() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, tilt).rotated(Vector3.UP, yaw)


func _show_change() -> void:
	match [state, act]:
		[State.HUNT, Act.NOTHING]:
			Effects.sound(self, lamp_at(), preload("res://audio/giant_groan.wav"), 4.0)
		[State.ATTACK, Act.STOMP]:
			lair.add_child(StompWave.new(self, position + ahead() * 1.2))
			Effects.sound(self, position, preload("res://audio/giant_stomp.wav"), 6.0)
		[State.ATTACK, Act.SLAM], [State.ATTACK, Act.SPIN]:
			Effects.sound(self, middle(), preload("res://audio/brute_roars.wav"), 4.0, 0.62)
		[State.WARN, Act.CALL]:
			Effects.sound(self, lamp_at(), preload("res://audio/giant_groan.wav"), 5.0, 0.8)
		[State.ATTACK, Act.CALL]:
			lair.call_others(CALLED + CALLED_FOR_EACH * (lair.plan.people - 1))
		[State.WARN, Act.BEAM]:
			_hum.play()
			_burn_left = 0.0
	if not _is_beaming():
		_hum.stop()


func harm() -> void:
	_aim_light()
	if state != State.ATTACK:
		return
	match act:
		Act.SLAM:
			if clock < 0.2:
				_swing(ARM_WIDTH, SLAM_SHARE)
		Act.SPIN:
			_swing(ALL_AROUND, SPIN_SHARE)
		Act.BEAM:
			_burn()


## Its arms get whoever is not further aside than that, and throw them away from it.
func _swing(how_wide: float, share: float) -> void:
	for who in lair.own:
		var way := _flat(who.position - position)
		if who not in _got and way.length() < ARM and who.position.y < ARM_HEIGHT and ahead().angle_to(way) <= deg_to_rad(how_wide):
			_hurt(who, way.normalized() * 15.0 + Vector3.UP * 7.0, share)


## The wave of a stomp has met somebody on the floor.
func stomp_on(who: Fighter, way: Vector3) -> void:
	if not down:
		_hurt(who, _flat(way).normalized() * 5.0 + Vector3.UP * 8.0, STOMP_SHARE)


func _burn() -> void:
	_burn_left -= get_physics_process_delta_time()
	if _burn_left > 0.0:
		return
	var from := lamp_at()
	for who in lair.own:
		var near := Geometry3D.get_closest_point_to_segment(who.middle(), from, _beam.end)
		if who.distance_to(near) < BEAM_WIDTH:
			_burn_left = BURNS
			_hurt(who, Vector3.ZERO, BEAM_SHARE)
			_got.clear()


func _is_beaming() -> bool:
	return act == Act.BEAM and state in [State.WARN, State.ATTACK]


## A thin line shows where the beam will be.
func _aim_light() -> void:
	var way := beam_way()
	var is_dangerous := _is_beaming()
	_lamp.basis = Basis.looking_at(way.rotated(Vector3.UP, -yaw))
	_lamp.light_energy = 0.0 if state == State.ASLEEP or act == Act.CALL and state != State.REST else LOOKS * (1.8 if is_dangerous else 1.0)
	_beam.visible = is_dangerous
	if is_dangerous:
		var from := lamp_at()
		var wall := Trace.line(self, from, from + way * 60.0, null, 0.0, false)
		var is_on := state == State.ATTACK
		_beam.stretch(from, wall.point, BEAM_WIDTH if is_on else 0.04, 1.0 if is_on else 0.5)


# --- Hurting it -----------------------------------------------------------


func _softened(hit: Hit) -> float:
	if hit.amount >= Blade.DEADLY:
		_is_stabbed = true
		return BACKSTAB
	var from_behind := ahead().angle_to(_flat(position - hit.from)) < deg_to_rad(BACK)
	return minf(hit.amount, MOST_AT_ONCE) * (BEHIND if from_behind else 1.0)


## Nobody moves it.
func shove(_push: Vector3) -> void:
	pass


## The more of you there are, the longer it lasts.
func most_health() -> float:
	return super() * (1.0 + MonsterKind.FOR_EACH_FRIEND * (lair.plan.people - 1))


## All the others fall with it.
func die(hit: Hit) -> void:
	super(hit)
	_beam.visible = false
	_lamp.visible = false
	_hum.stop()
	lair.give_up()
	Effects.sound(self, lamp_at(), preload("res://audio/giant_dies.wav"), 6.0)


func head() -> Vector3:
	return lamp_at()

