class_name Awakening
extends Node3D
## What comes after the Giant. For a moment all is well, and nobody is left to be afraid of. Then the light
## goes out, the ground begins to shake and to shine, and it turns out what all of you have been standing
## on, and whom each lamp has woken a bit more. It opens, as wide as the hall, and looks at you. More than
## that nobody ever sees of it.
##
## Every game shows it by itself, as soon as the Giant is dead there.

## Seconds after which the light goes out, the ground begins to shine, the lids open, everything is black,
## and the run is over.
const GOES_DARK := 2.8
const SHINES := 4.2
const OPENS := 6.3
const BLACK := 10.1
const ENDS := 11.3
## So long it takes to shine, and its lids to open.
const GROWS := 2.2
const LIDS := 1.7
## Half as wide as it is, in metres, how bright, and how clear the ground gets above it.
const REACH := 21.0
const POWER := 0.8
const CLEAR := 0.9
const TURNS := 1.8
## What it lights up from below: how strongly, how far, and how far above the ground that begins.
const LIGHT := 2.6
const LIGHT_REACH := 30.0
const LIGHT_HIGH := 0.8
## The light that you carry gets this weak.
const KEEPS := 0.3
## How much everybody is shaken, at first and at last, and how often, in seconds.
const SHAKES := Vector2(0.12, 0.6)
const SHAKES_EVERY := 0.3
const DUST := Color("6d675f")
## So far around you it falls, in metres.
const DUST_AROUND := 7.0
const LOUD := 1.0
const HEARD_FROM := 40.0

## Seconds since the Giant fell.
var time := 0.0
var looks := Vector2.ZERO

var _murk: Murk
var _high := 0.0
var _shakes_in := 0.0
var _light: OmniLight3D
var _voice: AudioStreamPlayer3D


## In the middle of a hall that is so high.
func _init(at: Vector3, high: float, murk: Murk) -> void:
	position = at
	_high = high
	_murk = murk
	_light = PlainShapes.lamp(self, GreatEye.COLOR, LIGHT_REACH, 0.0, Vector3.UP * LIGHT_HIGH)
	_voice = PlainShapes.voice(self, preload("res://audio/it_wakes.wav"), LOUD, HEARD_FROM)


func _exit_tree() -> void:
	Beneath.shine_nowhere()


## What is left of all lamps, from 1 to 0.
func light_left() -> float:
	return 1.0 if time < GOES_DARK else 0.0


## The same for the light that somebody carries.
func torch_left() -> float:
	return lerpf(1.0, KEEPS, clampf((time - GOES_DARK) / 0.4, 0.0, 1.0))


## How far it is by now, from 0 to 1.
func _share(from: float, seconds: float) -> float:
	return smoothstep(0.0, 1.0, clampf((time - from) / seconds, 0.0, 1.0))


func _physics_process(delta: float) -> void:
	var before := time
	time += delta
	if before < GOES_DARK and time >= GOES_DARK:
		Effects.sound(self, Vector3.UP * 3.0, preload("res://audio/lights_out.wav"), 2.0).unit_size = HEARD_FROM
	if before < SHINES and time >= SHINES:
		_voice.play()
	if before < BLACK and time >= BLACK:
		_voice.stop()
		_murk.dims = 0.0
	_shakes_in -= delta
	if time > SHINES and time < BLACK and _shakes_in <= 0.0:
		_shakes_in = SHAKES_EVERY
		_shake(lerpf(SHAKES.x, SHAKES.y, (time - SHINES) / (BLACK - SHINES)))


func _shake(strength: float) -> void:
	for who: Fighter in Nearby.all(Fighter.GROUP, self):
		who.shaken.emit(strength)
		if who.own_camera():
			var beside := Vector3(randf_range(-DUST_AROUND, DUST_AROUND), 0.0, randf_range(-DUST_AROUND, DUST_AROUND))
			Effects.chips(get_parent(), Vector3(who.position.x, _high - 0.2, who.position.z) + beside, Vector3.DOWN, DUST, 6, 0.6, 0.8)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or time < SHINES:
		return
	var to := (camera.global_position - position) / REACH
	looks = looks.lerp(Vector2(to.x, to.z).limit_length(1.0), 1.0 - exp(-TURNS * delta))
	var shines := _share(SHINES, GROWS)
	var is_open := _share(OPENS, LIDS)
	Beneath.shine(position, REACH, POWER * shines, looks, is_open, CLEAR * is_open)
	_light.light_energy = LIGHT * shines * lerpf(0.2, 1.0, is_open)
