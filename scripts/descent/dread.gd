class_name Dread
extends Node
## How much there is to be afraid of right now, from 0 to 1, and what you hear of it: low notes that
## grow without a source, your own heart, and strings when something that hunts you comes into view
## after a quiet while.

## Somebody who is awake adds so much, from nothing at the first of these distances to all of it at
## the second, in metres.
const HUNTED := 0.7
const HUNTS := Vector2(24.0, 5.0)
## So do somebody who sleeps closer than this, the dark, nobody around you, wounds, full hands, an
## alarm, and what goes by below you or looks at you, even if you do not see it.
const SLEEPS := 9.0
const SLEEPER := 0.2
const IN_THE_DARK := 0.12
const BY_YOURSELF := 0.1
const WOUNDS := 0.25
const FULL_HANDS := 0.12
const ALARM := 0.45
const FAR_TOO_BIG := 0.85
## Between these two, wounds count more and more.
const HEALTH := Vector2(60.0, 20.0)
## Seconds that it takes to grow from nothing to everything, and to go away again.
const GROWS := 2.5
const FADES := 9.0
## How loud the low notes are at most, and from how much on they are there.
const NOTES_DB := -11.0
const NOTES_FROM := 0.25
## You hear your heart from so much on, or with less health than this. How many seconds there are
## between two beats and how loud they are, at first and at worst.
const BEATS_FROM := 0.55
const WEAK := 35.0
const BEATS := Vector2(1.05, 0.46)
const BEATS_DB := Vector2(-15.0, -8.0)
## Whatever comes into view this close, in metres, after so many quiet seconds, makes you jump. The
## Stalker does that from as far away as anybody can see it.
const STARTLES := 9.0
const CALM := 12.0
const STING_DB := -3.0
const VIEW := 40.0
## It looks around once in so many seconds.
const LOOKS := 0.1

var level := 0.0
## Seconds since the last time that somebody who is awake was close and in view.
var calm_for := 0.0

var _notes := AudioStreamPlayer.new()
var _heart := AudioStreamPlayer.new()
var _sting := AudioStreamPlayer.new()
var _goal := 0.0
var _look_in := 0.0
var _beat_in := 0.0


func _ready() -> void:
	_notes.stream = preload("res://audio/dread_loop.wav")
	_heart.stream = preload("res://audio/heartbeat.wav")
	_sting.stream = preload("res://audio/sting.wav")
	_sting.volume_db = STING_DB
	for sound: AudioStreamPlayer in [_notes, _heart, _sting]:
		add_child(sound)


func stop() -> void:
	level = 0.0
	calm_for = 0.0
	for sound: AudioStreamPlayer in [_notes, _heart, _sting]:
		sound.stop()


## Through the eyes of whoever plays this game.
func step(who: Fighter, living: Array[Fighter], built: BuiltFloor, lair: Lair, delta: float) -> void:
	calm_for += delta
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOKS
		_goal = 0.0 if who.down else _add_up(who, living, built, lair)
		if not who.down:
			_look_out(who, lair)
	_go_to(_goal, delta)
	_beat(who, delta)


## There is nothing left to be afraid of.
func fade(delta: float) -> void:
	_go_to(0.0, delta)


func _go_to(goal: float, delta: float) -> void:
	level = move_toward(level, goal, delta / (GROWS if goal > level else FADES))
	var share := clampf(inverse_lerp(NOTES_FROM, 1.0, level), 0.0, 1.0)
	_notes.volume_db = NOTES_DB + linear_to_db(maxf(share, 0.0001))
	if share == 0.0:
		_notes.stop()
	elif not _notes.playing:
		_notes.play(randf() * _notes.stream.get_length())


func _add_up(who: Fighter, living: Array[Fighter], built: BuiltFloor, lair: Lair) -> float:
	var sum := IN_THE_DARK * (1.0 - built.light_at(who.position))
	var hunter := lair.closest_to(who.position, true)
	if hunter:
		sum += HUNTED * clampf(inverse_lerp(HUNTS.x, HUNTS.y, hunter.position.distance_to(who.position)), 0.0, 1.0)
	var sleeper := lair.closest_to(who.position)
	if sleeper and not sleeper.is_awake() and sleeper.position.distance_to(who.position) < SLEEPS:
		sum += SLEEPER
	if Unseen.is_alone(who, living):
		sum += BY_YOURSELF
	if who.burden:
		sum += FULL_HANDS
	if built.is_alarm:
		sum += ALARM
	sum += FAR_TOO_BIG * maxf(built.presence(), lair.beneath.closeness(who.position) if lair.beneath else 0.0)
	sum += WOUNDS * clampf(inverse_lerp(HEALTH.x, HEALTH.y, who.health), 0.0, 1.0)
	return minf(sum, 1.0)


func _look_out(who: Fighter, lair: Lair) -> void:
	for one: Monster in lair.monsters.values():
		var way := one.middle() - who.eyes()
		if way.length() < (Murk.HIDES if one is Stalker else STARTLES) and one.is_awake() and who.look().angle_to(way) < deg_to_rad(VIEW) and lair.can_see(one, who):
			if calm_for > CALM:
				_sting.play()
			calm_for = 0.0


func _beat(who: Fighter, delta: float) -> void:
	_beat_in -= delta
	var fear := maxf(inverse_lerp(BEATS_FROM, 1.0, level), 1.0 - who.health / WEAK)
	if fear > 0.0 and _beat_in <= 0.0 and not who.down:
		_beat_in = lerpf(BEATS.x, BEATS.y, fear)
		_heart.volume_db = lerpf(BEATS_DB.x, BEATS_DB.y, fear)
		_heart.play()
