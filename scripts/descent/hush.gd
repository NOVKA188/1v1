class_name Hush
extends Node3D
## What there is to hear on the floors below besides those who live there: the air of that floor all
## around you, and now and then something from far away. That comes from where the closest monster
## is, so whoever listens knows where to look. Once nobody is left, there is only the air.
##
## Every game has its own. So the others do not hear what you are afraid of, or what is not there, and
## what happens behind your back only happens to you.

const HUM_DB := -15.0
const AIR_DB := -16.0
const FAR: Array[AudioStream] = [preload("res://audio/far_groan.wav"), preload("res://audio/far_bang.wav")]
const FAR_DB := 0.0
## Seconds between two of them, at least and at most, and how far away they are, in metres.
const BREAK := Vector2(10.0, 24.0)
const AWAY := 22.0
## When the power goes, so does the air. It holds its breath for so many seconds, and then it takes
## so many until everything is as before. When something comes close, it stops within so many.
const HOLDS := 1.8
const RETURNS := 4.0
const STOPS := 0.5
## Nobody who is awake is this close to you, in metres, while something looks at you, and nobody who is
## after somebody is as close as that.
const ALONE := 8.0
const HUNTED := 16.0

## Whoever plays this game, or null.
var who: Fighter
var built: BuiltFloor
## Those who live here, or null on the way from one floor to the next.
var lair: Lair
var dread := Dread.new()
var unseen := Unseen.new()
var behind := Behind.new()
var murmur := Murmur.new()

var _echo := Echo.new()
var _hum := AudioStreamPlayer.new()
var _air := AudioStreamPlayer.new()
var _wait := 0.0
var _breath := 1.0
var _turn := 0


func _ready() -> void:
	_hum.stream = preload("res://audio/depths_loop.wav")
	for part: Node in [_hum, _air, dread, unseen, behind, murmur]:
		add_child(part)


func begin() -> void:
	if not is_playing():
		_echo.begin()
		_breath = 0.0
		_hum.play()
		_wait = randf_range(BREAK.x, BREAK.y)


func stop() -> void:
	if is_playing():
		_echo.stop()
		_hum.stop()
		_air.stop()
		dread.stop()
		murmur.stop()


func is_playing() -> bool:
	return _hum.playing


func hold_breath() -> void:
	_breath = -HOLDS / RETURNS


func _physics_process(delta: float) -> void:
	if not is_playing():
		return
	var left := _air_left()
	_breath = move_toward(_breath, left, delta / (STOPS if left < _breath else RETURNS))
	_hum.volume_db = HUM_DB + linear_to_db(maxf(_breath, 0.0001))
	_air.volume_db = _hum.volume_db + AIR_DB - HUM_DB
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(BREAK.x, BREAK.y)
		_groan()
	if built and is_instance_valid(who):
		_listen(delta)


## While something goes by below or looks at you, everything else falls silent.
func _air_left() -> float:
	var left := 1.0 - built.presence() if built else 1.0
	if lair and lair.beneath and is_instance_valid(who):
		left = minf(left, 1.0 - lair.beneath.closeness(who.position))
	return left


func _listen(delta: float) -> void:
	var theme := built.plan.theme
	_echo.follow(theme, built.plan.room_at(who.position), delta)
	if _air.stream != theme.air or not _air.playing:
		_air.stream = theme.air
		_air.play()
	var is_calm := lair != null and lair.time > 0.0 and not built.is_alarm and lair.beneath == null
	_let_it_look(is_calm)
	if lair == null or lair.time == 0.0 or lair.left() == 0 and lair.stalker() == null:
		dread.fade(delta)
		murmur.stop()
		return
	_listen_to_one()
	dread.step(who, lair.living, built, lair, delta)
	if is_calm:
		unseen.step(who, lair.living, built, lair, delta)
		behind.step(who, lair, built, delta)
		murmur.step(who, lair, built, delta)
	else:
		murmur.stop()


## In some rooms something looks at whoever comes in, as long as nothing else happens to them.
func _let_it_look(is_calm: bool) -> void:
	var here := built.plan.room_at(who.position)
	for room in built.watchers:
		built.watchers[room].who = who if is_calm and room == here and _is_left_alone() else null


func _is_left_alone() -> bool:
	return not who.down and lair.monsters.values().all(func(one: Monster) -> bool:
		var close := HUNTED if one.state == Monster.State.HUNT else ALONE
		return not one.is_awake() or one.is_safe() or one.position.distance_to(who.position) > close)


## Whether there is a wall in between, one of them after the other. In the hall at the bottom there
## is nothing big enough to keep anything back.
func _listen_to_one() -> void:
	var awake := lair.monsters.values().filter(func(one: Monster) -> bool: return one.is_awake())
	if awake.is_empty() or built.plan.is_bottom():
		return
	_turn = (_turn + 1) % awake.size()
	awake[_turn].is_behind_a_wall = not Trace.is_clear(self, _ears(), awake[_turn].middle())


func _groan() -> void:
	var what := _something_far_away()
	if lair == null:
		Effects.sound(self, _ears() + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * AWAY, what, FAR_DB)
		return
	var closest := lair.closest_to(_ears())
	if closest:
		var sound := closest.say(what, FAR_DB)
		# As far away as always, even if it turns around or walks on.
		sound.top_level = true
		sound.global_position = _ears() + _ears().direction_to(closest.middle()) * AWAY


## Every other time it is something that only this floor has.
func _something_far_away() -> AudioStream:
	return built.plan.theme.far if built and randf() < 0.5 else FAR.pick_random()


func _ears() -> Vector3:
	return get_viewport().get_camera_3d().global_position
