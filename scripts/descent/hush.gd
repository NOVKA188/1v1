class_name Hush
extends Node3D
## What there is to hear on the floors below while nothing happens: a hum all around you, and now
## and then a groan or a bang from far away. It comes from where the closest monster is, so whoever
## listens knows where to look.

const HUM_DB := -15.0
const FAR: Array[AudioStream] = [preload("res://audio/far_groan.wav"), preload("res://audio/far_bang.wav")]
const FAR_DB := 0.0
## Seconds between two of them, at least and at most, and how far away they are, in metres.
const BREAK := Vector2(10.0, 24.0)
const AWAY := 22.0

## Those who live here, or null while there is nobody.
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
		var ears := get_viewport().get_camera_3d().global_position
		Effects.sound(self, ears + _way_from(ears) * AWAY, FAR.pick_random(), FAR_DB)


func _way_from(ears: Vector3) -> Vector3:
	var closest := lair.closest_to(ears) if lair else null
	return ears.direction_to(closest.middle()) if closest else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
