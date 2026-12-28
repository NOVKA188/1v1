class_name Crawler
extends Monster
## Small and quick, and never alone. It comes in curves, crouches with a screech, and leaps. It
## gets up everything that is not much higher than you.

const LEAPS_FROM := 5.5
const WARNS := 0.42
## How fast it leaps, along and up, in m/s.
const LEAP := Vector2(13.0, 4.6)
const SLOWEST := 7.0
## Nobody is safe from it because they stand a little higher.
const HIGHEST := 2.4
const RESTS := 0.8
## How close the middle of it has to come to somebody's body, in metres.
const REACH := 0.55
## It leaps to where you will be so many seconds later.
const LEAD := 0.22
## How far it swerves on its way, in radians, and how often.
const SWERVE := 0.65
const SWERVES := 4.2
const PUSH := Vector2(4.0, 2.0)

var _voice: AudioStreamPlayer3D


func _ready() -> void:
	super()
	_voice = AudioStreamPlayer3D.new()
	_voice.stream = preload("res://audio/crawler_loop.wav")
	_voice.volume_db = -9.0
	_voice.pitch_scale = randf_range(0.85, 1.2)
	_voice.max_distance = 28.0
	add_child(_voice)


func _hunt(delta: float) -> void:
	var way := _heading()
	var looks_at := way
	if sees_prey and _is_straight:
		looks_at = _flat(prey.position - position)
		if gap < LEAPS_FROM and absf(prey.position.y - position.y) < HIGHEST:
			if on_ground and lair.may_attack(self):
				turn_to(State.WARN)
				return
			# It goes round them until it is its turn.
			way = way.rotated(Vector3.UP, 1.75 if number % 2 else -1.75)
		else:
			way = way.rotated(Vector3.UP, sin(clock * SWERVES + number) * SWERVE)
	_go(way, MonsterKind.SPEED[kind])
	_face(looks_at, delta)


func _warn(delta: float) -> void:
	if prey == null or not on_ground:
		turn_to(State.REST)
		return
	_face(prey.position - position, delta)
	if clock >= WARNS:
		_leap()


func _leap() -> void:
	var way := _flat(prey.position + prey.moving() * LEAD - position)
	var up := LEAP.y + maxf(prey.position.y - position.y, 0.0) * 1.6
	var seconds := 2.0 * up / GRAVITY
	velocity = way.normalized() * clampf(way.length() / seconds, SLOWEST, LEAP.x) + Vector3.UP * up
	on_ground = false
	turn_to(State.ATTACK)


func _attack(_delta: float) -> void:
	if on_ground and clock > 0.1:
		turn_to(State.REST)


func _rest(_delta: float) -> void:
	if clock >= RESTS:
		turn_to(State.HUNT)


func harm() -> void:
	if state != State.ATTACK:
		return
	for who in lair.own:
		if who not in _got and who.distance_to(middle()) < REACH:
			_hurt(who, _flat(velocity).normalized() * PUSH.x + Vector3.UP * PUSH.y)


func _show_change() -> void:
	if state == State.WARN:
		Effects.sound(self, middle(), preload("res://audio/crawler_screech.wav"), -5.0, randf_range(0.9, 1.15))
	if is_awake() and not _voice.playing:
		_voice.play(randf() * 0.8)


## Whatever takes it off its feet also spoils its leap.
func _on_hurt(hit: Hit) -> void:
	super(hit)
	if state == State.WARN and not on_ground:
		turn_to(State.REST)


## It is long and low.
func spine() -> Array[Vector3]:
	var along := ahead() * 0.35
	var at := position + Vector3.UP * 0.45
	return [at - along, at + along]


func head() -> Vector3:
	return position + Vector3.UP * 0.6 + ahead() * 0.55


func middle() -> Vector3:
	return position + Vector3.UP * 0.45
