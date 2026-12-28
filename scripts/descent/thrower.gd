class_name Thrower
extends Monster
## Thin, tall and slow. It stays away from you, takes its own shining head off and throws it. Then
## it has to wait until it has grown a new one. Whoever has a bat can send the head back.

## It wants to be this far away, from and to.
const LIKES := Vector2(7.0, 12.0)
## Seconds between two throws, besides those that it needs for them.
const AIMS := 0.7
const WARNS := 0.65
const THROWS := 0.3
const RESTS := 2.2
## How fast it throws, in m/s, and it aims where you will be, but not quite.
const SPEED := 16.0
const LEAD := 0.75
## Where its hand lets go.
const HAND := Vector3(0.2, 1.75, -0.6)

var _hum: AudioStreamPlayer3D
var _light: OmniLight3D


func _ready() -> void:
	super()
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = preload("res://audio/thrower_loop.wav")
	_hum.volume_db = -10.0
	_hum.max_distance = 26.0
	add_child(_hum)
	_light = OmniLight3D.new()
	_light.light_color = color()
	_light.light_specular = 0.0
	_light.omni_range = 5.0
	_light.position.y = 2.0
	_light.visible = false
	add_child(_light)


func _hunt(delta: float) -> void:
	var way := _heading()
	if sees_prey:
		var to := _flat(prey.position - position)
		_face(to, delta)
		if gap < LIKES.x:
			way = -to.normalized()
		elif gap < LIKES.y:
			# From one side to the other.
			way = to.normalized().rotated(Vector3.UP, PI * 0.5) * signf(sin(clock * 0.9 + number))
		if clock > AIMS and gap < LIKES.y + 4.0:
			turn_to(State.WARN)
			return
	else:
		_face(way, delta)
	_go(way, MonsterKind.SPEED[kind])


func _warn(delta: float) -> void:
	if prey:
		_face(prey.position - position, delta)
	if clock >= WARNS:
		turn_to(State.ATTACK)
		if prey:
			_throw()


func _throw() -> void:
	var from := position + HAND.rotated(Vector3.UP, yaw)
	var seconds := maxf(from.distance_to(prey.middle()) / SPEED, 0.1)
	var goal := prey.middle() + _flat(prey.moving()) * seconds * LEAD
	lair.throw_head(from, (goal - from) / seconds + Vector3.UP * ThrownHead.DROP * seconds * 0.5)


func _attack(_delta: float) -> void:
	if clock >= THROWS:
		turn_to(State.REST)


## Until the new one is there, it gets out of the way.
func _rest(delta: float) -> void:
	if prey and gap < LIKES.x:
		_go(-_flat(prey.position - position).normalized(), MonsterKind.SPEED[kind])
	if prey:
		_face(prey.position - position, delta, 4.0)
	if clock >= RESTS:
		turn_to(State.HUNT)


func _show_change() -> void:
	if state == State.WARN:
		say(preload("res://audio/thrower_rips.wav"), -2.0)
	if is_awake() and state != State.COWER and not _hum.playing:
		_hum.play(randf() * 3.0)


func _process(_delta: float) -> void:
	_light.visible = is_awake() and state not in [State.ATTACK, State.REST, State.COWER]
