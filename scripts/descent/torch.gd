class_name Torch
extends SpotLight3D
## The light that everybody carries on the floors below. It sits right next to the eyes, so
## whoever carries it never sees the shadows that it does not have.

const BESIDE := Vector3(0.2, -0.14, 0.0)
const COLOR := Color("fff1d6")
const REACH := 34.0
const ANGLE := 44.0
const STRENGTH := 10.0
## A faint glow around you, so you do not run into what is next to you.
const NEAR := 6.0
const NEAR_STRENGTH := 0.35

var who: Fighter
## The camera that looks out of their eyes, or null if it is somebody else.
var camera: Camera3D
## Something can make it weaker for a while, from 1 to 0.
var power := 1.0

## Only your own light has it.
var _around: OmniLight3D


func _init(of: Fighter, seen_by: Camera3D = null) -> void:
	who = of
	camera = seen_by
	light_color = COLOR
	light_specular = 0.1
	spot_range = REACH
	spot_angle = ANGLE
	spot_attenuation = 0.9
	spot_angle_attenuation = 1.5
	# After the camera has found its place.
	process_priority = 100
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	if camera:
		_around = OmniLight3D.new()
		_around.light_color = COLOR
		_around.omni_range = NEAR
		_around.light_specular = 0.0
		add_child(_around)


func _process(_delta: float) -> void:
	if not is_instance_valid(who):
		return
	visible = not who.down
	light_energy = STRENGTH * power
	if camera:
		_around.light_energy = NEAR_STRENGTH * (0.4 + 0.6 * power)
	if camera and not who.is_seen_from_behind():
		global_transform = camera.global_transform.orthonormalized()
	else:
		var eyes := who.get_global_transform_interpolated().origin + (who.eyes() - who.position)
		global_transform = Transform3D(Basis.looking_at(who.look()), eyes)
	global_position += global_basis * BESIDE
