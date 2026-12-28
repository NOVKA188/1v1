class_name Hush
extends Node3D
## What there is to hear on the floors below while nothing happens: a hum all around you, and now
## and then a groan or a bang from far away. It comes from where the closest monster is, so whoever
## listens knows where to look. Once nobody is left, there is only the hum.

const HUM_DB := -15.0
const FAR: Array[AudioStream] = [preload("res://audio/far_groan.wav"), preload("res://audio/far_bang.wav")]
const FAR_DB := 0.0
## Seconds between two of them, at least and at most, and how far away they are, in metres.
const BREAK := Vector2(10.0, 24.0)
const AWAY := 22.0

## Those who live here, or null on the way from one floor to the next.
var lair: Lair

var _hum := AudioStreamPlayer.new()
var _wait := 0.0


func _ready() -> void:
	_hum.stream = preload("res://audio/depths_loop.wav")
	_hum.volume_db = HUM_DB
	add_child(_hum)


func begin() -> void:
	if not is_playing():
		_hum.play()
		_wait = randf_range(BREAK.x, BREAK.y)


func stop() -> void:
	_hum.stop()


func is_playing() -> bool:
	return _hum.playing


func _physics_process(delta: float) -> void:
	if not is_playing():
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(BREAK.x, BREAK.y)
		_groan()


func _groan() -> void:
	var ears := get_viewport().get_camera_3d().global_position
	if lair == null:
		Effects.sound(self, ears + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * AWAY, FAR.pick_random(), FAR_DB)
		return
	var closest := lair.closest_to(ears)
	if closest:
		var sound := closest.say(FAR.pick_random(), FAR_DB)
		# As far away as always, even if it turns around or walks on.
		sound.top_level = true
		sound.global_position = ears + ears.direction_to(closest.middle()) * AWAY
