class_name Beyond
extends MeshInstance3D
## On one of the rides the wall of the shaft ends, and for a while there is nothing in front of the gate
## but the dark, and what is in it. It is the same as everywhere, only this time it is close: first
## folds go by, each as thick as you are tall, and then the elevator hangs right in front of its lids.
##
## All of it is one flat window right behind the wall that shows something round further away. So it
## costs no more than a wall, and like a wall it hides that one floor is swapped for the next.

const LOOK := preload("res://scripts/descent/beyond.gdshader")
const SIZE := Vector2(9.0, 6.0)
const BEHIND := -3.45
## Where the middle of its eye is while the elevator hangs there, in metres from the middle of the
## cabin's ground.
const EYE := Vector3(0.0, 0.5, -11.5)
## Seconds in which it opens, how quickly it finds you, per second, and how far you have to be to its
## side until it looks as far as it can, in metres.
const LIDS := 1.5
const TURNS := 2.6
const LOOKS := 4.5
## How strongly it shines into the cabin, how far, and from where.
const SHINES := 1.3
const SHINES_FAR := 8.5
const SHINES_FROM := Vector3(0.0, 1.4, -4.4)
## How loud it is to be close to it, and how loud it is once it is awake.
const LOUD := -9.0
const MOANS := -4.0
const FROM := Vector3(0.0, 1.0, -8.0)
const QUICKLY := 3.0

## How far it is open, from 0 to 1, and where it looks, from -1 to 1.
var open := 0.0
var looks := Vector2.ZERO
## How bright the cabin is, and whether the light that you carry works.
var lamp := 1.0
var torch := 1.0

var _is_awake := false
var _shaft: Shaft
var _stops_at := 0.0
var _torch := 1.0
var _light: OmniLight3D
var _sound: AudioStreamPlayer3D


## It hangs in the shaft along with everything else, and is in front of the gate once the shaft is at
## that height.
func _init(shaft: Shaft, stops_at: float) -> void:
	_shaft = shaft
	_stops_at = stops_at
	mesh = QuadMesh.new()
	mesh.size = SIZE
	position = Vector3(0.0, 1.5, BEHIND)
	material_override = new_look()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# After the camera has moved.
	process_priority = 101
	_light = PlainShapes.lamp(self, GreatEye.COLOR, SHINES_FAR, 0.0, SHINES_FROM - position)
	_sound = PlainShapes.voice(self, preload("res://audio/it_passes_loop.wav"), LOUD, 12.0)
	_sound.position = FROM - position
	hide()


static func new_look() -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = LOOK
	look.set_shader_parameter(&"color", GreatEye.COLOR)
	return look


## The wall in front of it is about to end.
func appear() -> void:
	_is_awake = false
	open = 0.0
	looks = Vector2.UP
	show()
	_sound.play()


func vanish() -> void:
	hide()
	_sound.stop()


func wake() -> void:
	_is_awake = true
	Effects.sound(self, FROM - position, preload("res://audio/it_stirs.wav"), MOANS, 0.9).unit_size = 24.0


## Where the middle of its eye is right now.
func eye_at() -> Vector3:
	return EYE + Vector3.UP * (_shaft.get_global_transform_interpolated().origin.y - _stops_at)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not visible or camera == null:
		return
	open = move_toward(open, 1.0 if _is_awake else 0.0, delta / LIDS)
	_torch = lerpf(_torch, torch, 1.0 - exp(-QUICKLY * delta))
	var at := eye_at()
	var to := camera.global_position - at
	looks = looks.lerp((Vector2(to.x, to.y) / LOOKS).limit_length(1.0), 1.0 - exp(-TURNS * delta))
	var is_open := smoothstep(0.0, 1.0, open)
	_light.light_energy = SHINES * is_open * clampf(1.0 - absf(at.y - EYE.y) / 9.0, 0.0, 1.0)
	for value: Array in [[&"place", at], [&"open", is_open], [&"looks", looks], [&"lamp", lamp], [&"torch", _torch]]:
		material_override.set_shader_parameter(value[0], value[1])
