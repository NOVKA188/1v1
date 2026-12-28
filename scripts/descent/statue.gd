class_name Statue
extends Monster
## Pale and still. It only moves while nobody looks at it, and then it is faster than you. Hardly
## any shot does much to its front. But as long as somebody keeps an eye on it, others can get
## behind it, or they walk around it themselves.

## What gets through in front, as a share, and how far to its sides the front goes, in degrees.
const IN_FRONT := 0.25
const FRONT := 100.0
const REACH := 1.5
## A strike that has begun gets this much further.
const FURTHER := 0.7
## So many seconds nobody may look before it strikes.
const WARNS := 0.28
const STRIKES := 0.22
const RESTS := 2.6
const PUSH := Vector2(8.0, 3.0)

var _is_still := true
var _scrape: AudioStreamPlayer3D


func _ready() -> void:
	super()
	_scrape = AudioStreamPlayer3D.new()
	_scrape.stream = preload("res://audio/statue_loop.wav")
	_scrape.volume_db = -3.0
	_scrape.max_distance = 30.0
	add_child(_scrape)


func step(delta: float) -> void:
	super(delta)
	_stand_still(velocity.length_squared() < 1.0)


func follow(now: float, delta: float) -> void:
	super(now, delta)
	_stand_still(velocity.length_squared() < 1.0)


func _hunt(delta: float) -> void:
	if lair.is_watched(self):
		velocity = Vector3.ZERO
		return
	_go(_heading(), MonsterKind.SPEED[kind])
	_face(_flat(prey.position - position) if gap < 4.0 else _heading(), delta, 30.0)
	if gap < REACH and sees_prey:
		velocity = Vector3.ZERO
		if lair.may_attack(self):
			turn_to(State.WARN)


func _search(delta: float) -> void:
	if lair.is_watched(self):
		velocity = Vector3.ZERO
	else:
		super(delta)


func _warn(delta: float) -> void:
	velocity = Vector3.ZERO
	if lair.is_watched(self):
		clock -= delta
	elif prey == null or gap > REACH + FURTHER:
		turn_to(State.HUNT)
	elif clock >= WARNS:
		turn_to(State.ATTACK)


func _attack(_delta: float) -> void:
	if clock >= STRIKES:
		turn_to(State.REST)


func _rest(_delta: float) -> void:
	if clock >= RESTS:
		turn_to(State.HUNT)


func harm() -> void:
	if state != State.ATTACK:
		return
	for who in lair.own:
		if who not in _got and _flat(who.position - position).length() < REACH + FURTHER and absf(who.position.y - position.y) < 1.8:
			_hurt(who, ahead() * PUSH.x + Vector3.UP * PUSH.y)


func _show_change() -> void:
	if state == State.ATTACK:
		Effects.sound(self, middle(), preload("res://audio/statue_strike.wav"), 0.0)


## What there is to hear and to see of it in every game: it scrapes over the floor, and stands
## there in another way each time.
func _stand_still(on: bool) -> void:
	if on == _is_still:
		return
	_is_still = on
	if on:
		variant += 1
		_scrape.stop()
	else:
		_scrape.play(randf())


func _softened(hit: Hit) -> float:
	var way := _flat(hit.from - position)
	return hit.amount * (IN_FRONT if ahead().angle_to(way) < deg_to_rad(FRONT) else 1.0)


## Nothing throws it around while somebody looks.
func shove(push: Vector3) -> void:
	if state == State.ASLEEP or not lair.is_watched(self):
		super(push)
