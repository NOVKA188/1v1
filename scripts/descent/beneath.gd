class_name Beneath
extends Node3D
## Something far too big goes by below the floor. All that anybody ever sees of it is its light, which
## comes up through the gaps of the ground. Lamps fail above it, and whoever lives there stops and
## cowers. It comes for one of you, stays below them for a moment and looks up, and then it goes on. If
## somebody fires meanwhile, it comes to them. It never does anything else, and nothing tells what
## it is.
##
## Every game shows it by itself, because all that it takes is whom it comes for, and from where.

enum State { COMES, STAYS, GOES }

## It begins this far away, and is gone once it is as far from everybody, in metres.
const FAR := 38.0
## How fast it comes, goes on, and follows whoever it looks at, in m/s, and how quickly it turns, per
## second. Whoever runs is faster.
const COMES := 7.5
const GOES := 10.0
const FOLLOWS := 3.5
const TURNS := 1.4
## Seconds after which it lets go of somebody whom it cannot get to, and in which it goes in any case.
const TRIES := 13.0
const LEAVES := 6.0
## Its light and its sound come and go within so many seconds.
const FADES := 1.5
## It is below somebody when it is this close, in metres. Then it looks up for so many seconds.
const BELOW := 1.2
const LOOKS_UP := 3.2
## A shot this close, in metres, makes it come to whoever fired, but not more often than that.
const HEARS := 26.0
const PATIENCE := 2
## Half as long as it is across the ground, in metres.
const REACH := 9.0
## How bright it is, and how far its lids are open on the way, as a share of how far they get on that
## floor. The deeper the floor, the more of it comes through the ground itself.
const POWER := 1.25
const DOZES := 0.3
const COMES_THROUGH: Array[float] = [0.0, 0.04, 0.12, 0.2, 0.3]
const LIDS := 0.8
## Lamps fail between these distances, in metres, and the light that you carry keeps so much.
const DIMS := Vector2(17.0, 6.0)
const KEEPS := 0.3
## Whoever lives there and is this close to it does not dare to move.
const FEARED := 20.0
## How much it shakes whoever is right above it, how often, and from how far away, in seconds and
## metres. Dust falls as often.
const SHAKES := 0.24
const SHAKES_EVERY := 0.42
const FELT := 24.0
const DUST := Color("6d675f")
## How loud it is, and how close it is as loud as that, in metres.
const LOUD := -4.0
const MOANS := -7.0
const HEARD_FROM := 9.0
const HEARD_MOANING := 20.0
const LIGHT := 0.5
const LIGHT_REACH := 9.0

var state := State.COMES
var place := Vector3.ZERO
var way := Vector3.FORWARD
## Whoever it is after.
var who: Fighter
## How far its lids are open, from 0 to 1, and where it looks, as x and z from -1 to 1.
var open := 0.0
var looks := Vector2.ZERO

var _opens := 1.0
var _comes_through := 0.0
var _clock := 0.0
var _heard := 0
var _shakes_in := 0.0
var _plan: FloorPlan
var _light: OmniLight3D
var _sound: AudioStreamPlayer3D


func _init(plan: FloorPlan, target: Fighter, from: Vector3) -> void:
	_plan = plan
	who = target
	place = Vector3(from.x, 0.0, from.z)
	var deep := clampi(plan.number, 1, GreatEye.OPENS.size()) - 1
	_opens = GreatEye.OPENS[deep]
	_comes_through = COMES_THROUGH[deep]
	way = _way_to(who.position)
	_light = PlainShapes.lamp(self, GreatEye.COLOR, LIGHT_REACH, 0.0, Vector3.UP * 0.5)
	_sound = PlainShapes.voice(self, preload("res://audio/it_passes_loop.wav"), LOUD, HEARD_FROM)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position = place
	_sound.play()
	for one: Fighter in Nearby.all(Fighter.GROUP, self):
		one.fired.connect(func(gun: Gun) -> void:
			if not gun is Blade:
				hear(one))


func _exit_tree() -> void:
	shine_nowhere()


## For the ground above it: where its middle is, how far it reaches to its sides, how bright it is, where
## it looks, how far it is open, and how much of the ground can be seen through.
static func shine(at: Vector3, reach: float, power: float, to: Vector2, is_open: float, is_clear: float) -> void:
	RenderingServer.global_shader_parameter_set(&"beneath", Vector4(at.x, at.z, reach, power))
	RenderingServer.global_shader_parameter_set(&"beneath_eye", Vector4(to.x, to.y, is_open, is_clear))


static func shine_nowhere() -> void:
	shine(Vector3.ZERO, 1.0, 0.0, Vector2.ZERO, 0.0, 0.0)


## Somebody makes a noise, so it wants to know who that is.
func hear(from: Fighter) -> void:
	if _heard < PATIENCE and distance_to(from.position) < HEARS and not Elevator.holds(from.position):
		_heard += 1
		who = from
		_turn_to(State.COMES if distance_to(from.position) > BELOW else State.STAYS)


## There is nobody left for it here.
func leave() -> void:
	if state != State.GOES:
		_turn_to(State.GOES)


func distance_to(at: Vector3) -> float:
	return Vector2(at.x - place.x, at.z - place.z).length()


## How close it is, from 0 to 1.
func closeness(at: Vector3) -> float:
	return clampf(inverse_lerp(DIMS.x, DIMS.y, distance_to(at)), 0.0, 1.0)


## What it leaves of the light of a lamp there, from 1 to 0, and it flickers before it is out.
func light_left(at: Vector3) -> float:
	var near := closeness(at)
	if near == 0.0:
		return 1.0
	return (1.0 - near) * (0.7 + 0.3 * signf(sin(_clock * 37.0 + at.x) + 0.4 * sin(_clock * 91.0 + at.z)))


## The same for the light that somebody carries, but that never goes out.
func torch_left(at: Vector3) -> float:
	return maxf(light_left(at), KEEPS)


func _turn_to(next: State) -> void:
	state = next
	_clock = 0.0
	if state == State.STAYS:
		Effects.sound(self, Vector3.ZERO, preload("res://audio/it_stirs.wav"), MOANS, randf_range(0.95, 1.1)).unit_size = HEARD_MOANING


func _physics_process(delta: float) -> void:
	_clock += delta
	if state != State.GOES and (not is_instance_valid(who) or who.down or Elevator.holds(who.position)):
		leave()
	match state:
		State.COMES:
			way = way.slerp(_way_to(who.position), 1.0 - exp(-TURNS * delta)).normalized()
			_go(minf(COMES * delta, distance_to(who.position)))
			if distance_to(who.position) < BELOW:
				_turn_to(State.STAYS)
			elif _clock > TRIES:
				leave()
		State.STAYS:
			_go(minf(FOLLOWS * delta, distance_to(who.position)), _way_to(who.position))
			if _clock > LOOKS_UP:
				leave()
		State.GOES:
			_go(GOES * delta)
			if _clock > LEAVES or _is_far_from_all():
				queue_free()
	_shakes_in -= delta
	if _shakes_in <= 0.0:
		_shakes_in = SHAKES_EVERY
		_shake()


func _go(metres: float, along := way) -> void:
	place += along * metres
	position = place


func _way_to(at: Vector3) -> Vector3:
	var to := Vector3(at.x - place.x, 0.0, at.z - place.z)
	return to.normalized() if to.length() > 0.01 else way


func _is_far_from_all() -> bool:
	return Nearby.all(Fighter.GROUP, self).all(func(one: Fighter) -> bool: return distance_to(one.position) > FAR)


func _shake() -> void:
	for one: Fighter in Nearby.all(Fighter.GROUP, self):
		var close := 1.0 - distance_to(one.position) / FELT
		if close > 0.0:
			one.shaken.emit(SHAKES * close)
	var at := place + Vector3(randf_range(-REACH, REACH), 0.0, randf_range(-REACH, REACH))
	var room := _plan.room_at(at)
	if room and not _plan.is_gone(room):
		Effects.chips(get_parent(), at + Vector3.UP * (room.height - 0.1), Vector3.DOWN, DUST, 5, 0.6, 0.6)


## It fades in and out at the ends of its way, and only its light can be seen.
func _process(delta: float) -> void:
	open = move_toward(open, _opens * (1.0 if state == State.STAYS else DOZES), delta * _opens / LIDS)
	var goal := Vector2.ZERO
	if is_instance_valid(who):
		var to := (who.position - place) / REACH
		goal = Vector2(to.x, to.z).limit_length(1.0)
	looks = looks.lerp(goal, 1.0 - exp(-3.0 * delta))
	var power := POWER * _share()
	shine(place, REACH, power, looks, open, _comes_through)
	_light.light_energy = LIGHT * power * (0.5 + 0.5 * open)
	_sound.volume_db = LOUD + linear_to_db(maxf(_share(), 0.001))


## How much of it is there already, or still.
func _share() -> float:
	if state == State.GOES:
		return clampf((LEAVES - _clock) / FADES, 0.0, 1.0)
	return minf(_clock / FADES, 1.0) if state == State.COMES and _heard == 0 else 1.0
