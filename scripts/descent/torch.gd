class_name Torch
extends SpotLight3D
## The light that everybody carries on the floors below. It sits right next to the eyes, so
## whoever carries it never sees the shadows that it does not have. Each shot lights up what is
## around for a moment, too.

const BESIDE := Vector3(0.2, -0.14, 0.0)
const COLOR := Color("ffe8c2")
const REACH := 22.0
const ANGLE := 40.0
const STRENGTH := 34.0
## Eyes get used to what is bright right in front of them. So there it has only this share of its
## strength, and all of it from so many metres on.
const GLARING := 0.3
const FAR := 9.0
const PACE := 9.0
## A faint glow around you, so you do not run into what is next to you.
const NEAR := 5.0
const NEAR_STRENGTH := 0.16
## A shot shines this far, for so many seconds, and the heavier the gun, the brighter. Those that
## fire fast are weak, so nothing flickers in your face.
const FLASH_REACH := 15.0
const FLASHES := 0.13
const FLASH_STRENGTH := Vector2(0.25, 3.0)
## It goes out for so many seconds when the Stalker strikes whoever carries it.
const OUT := 2.5

var who: Fighter
## The camera that looks out of their eyes, or null if it is somebody else.
var camera: Camera3D
## Something can make it weaker for a while, from 1 to 0. So does the Stalker while it is close, but
## that comes and goes at once.
var power := 1.0
var spared := 1.0
## What is left of all that right now.
var shines := 1.0
## How bright the last shot still is, from 1 to 0.
var flash := 0.0
## How much light comes back from what is right in front of you, from 0 to 1.
var bounces := 0.0

## Only your own light has it.
var _around: OmniLight3D
var _shot := OmniLight3D.new()
var _shot_strength := 0.0
var _out_left := 0.0


func _init(of: Fighter, seen_by: Camera3D = null) -> void:
	who = of
	camera = seen_by
	light_color = COLOR
	light_specular = 0.1
	spot_range = REACH
	spot_angle = ANGLE
	spot_attenuation = 0.6
	spot_angle_attenuation = 12.0
	# After the camera has found its place.
	process_priority = 100
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	if camera:
		_around = OmniLight3D.new()
		_around.light_color = COLOR
		_around.omni_range = NEAR
		_around.light_specular = 0.0
		add_child(_around)
	_shot.omni_range = FLASH_REACH
	_shot.light_specular = 0.0
	_shot.visible = false
	add_child(_shot)
	who.fired.connect(_on_fired)
	who.was_hit.connect(_on_was_hit)


func _process(delta: float) -> void:
	if not is_instance_valid(who):
		return
	visible = not who.down
	_out_left -= delta
	shines = power * spared if _out_left <= 0.0 else 0.0
	light_energy = STRENGTH * shines * lerpf(1.0, GLARING, bounces)
	flash = maxf(flash - delta / FLASHES, 0.0)
	_shot.visible = flash > 0.0
	_shot.light_energy = _shot_strength * flash * flash
	if camera:
		_around.light_energy = NEAR_STRENGTH * (0.4 + 0.6 * shines)
		_look_ahead(delta)
	if camera and not who.is_seen_from_behind():
		global_transform = camera.global_transform.orthonormalized()
	else:
		var eyes := who.get_global_transform_interpolated().origin + (who.eyes() - who.position)
		global_transform = Transform3D(Basis.looking_at(who.look()), eyes)
	global_position += global_basis * BESIDE


func _look_ahead(delta: float) -> void:
	var from := camera.global_position
	var there := Trace.line(camera, from, from - camera.global_basis.z * FAR, null, 0.0, false).distance
	bounces = lerpf(bounces, 1.0 - smoothstep(0.0, FAR, there), 1.0 - exp(-PACE * delta))


func _on_fired(gun: Gun) -> void:
	if not gun is Blade:
		_shot.light_color = gun.color.lerp(COLOR, 0.6)
		_shot_strength = lerpf(FLASH_STRENGTH.x, FLASH_STRENGTH.y, gun.heft_of(who.guns.burst))
		flash = 1.0


func _on_was_hit(hit: Hit) -> void:
	if hit.monster == MonsterKind.STALKER:
		_out_left = OUT
