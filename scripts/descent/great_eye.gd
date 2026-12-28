class_name GreatEye
extends MeshInstance3D
## Something far too big that is awake below the floors. All that anybody ever sees of it is an eye,
## wider than any room. It follows you while the floor falls away, and the deeper you are, the
## further it is open. In the end it looks into the elevator. It never does anything else, and nothing
## tells what it is.
##
## The fog hides everything that is further away than the end of a few rooms, and so does the camera.
## So the eye is drawn closer than it is, and just as much smaller.

const LOOK := preload("res://scripts/descent/great_eye.gdshader")
## How far it reaches from its middle to its sides, how deep down it is, and how close it is drawn,
## in metres.
const REACH := 15.0
const DEEP := 26.0
const DRAWN_AT := 16.0
## How far it is open on each floor, from 0 to 1, and how bright it is.
const OPENS: Array[float] = [0.05, 0.3, 0.6, 0.85, 1.0]
const POWER := 0.8
## How fast it follows you, in m/s, and how quickly it turns, per second.
const FOLLOWS := 11.0
const TURNS := 1.6
## Seconds that its lids take to open.
const LIDS := 0.7
## In the end it comes up, still shut, to where it can look into the elevator. Where that is, how
## fast it gets there, how far it is open at least, and what shines in: how strongly, how far, and
## from where.
const LOOKS_IN := Vector3(0.0, 0.5, -27.0)
const RISES := 40.0
const LOOKS_IN_OPEN := 0.09
const SHINES := 1.1
const SHINES_FAR := 8.0
const SHINES_FROM := Vector3(0.0, 1.5, -4.2)
const COLOR := Color("b8e6d6")
## Seconds between two blinks, at least and at most, and for how long it is shut.
const BLINKS := Vector2(5.0, 11.0)
const SHUTS := 0.45
## How loud it is, and seconds until it can be heard again.
const MOANS_DB := -3.0
const MOANS := Vector2(9.0, 15.0)

## Where it really is, and where it goes.
var place := Vector3.ZERO
var goal := Vector3.ZERO

var _opens := 1.0
var _is_open := 0.0
var _is_rising := false
var _light: OmniLight3D
## Where it has just looked, as a way from there.
var _sight := Vector3.UP
var _blinks_in := BLINKS.x
var _moans_in := 1.2


func _init(number: int) -> void:
	_opens = OPENS[clampi(number, 1, OPENS.size()) - 1]
	mesh = QuadMesh.new()
	mesh.size = Vector2.ONE * 2.0
	material_override = new_look()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# After the camera has moved.
	process_priority = 101
	_light = PlainShapes.lamp(self, COLOR, SHINES_FAR, 0.0, Vector3.ZERO)
	_light.top_level = true
	_light.position = SHINES_FROM


static func new_look() -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = LOOK
	look.set_shader_parameter(&"color", COLOR)
	return look


func appear_below(at: Vector3) -> void:
	goal = Vector3(at.x, -DEEP, at.z)
	place = goal + Vector3.DOWN * DEEP


func follow(at: Vector3) -> void:
	if not _is_rising:
		goal = Vector3(at.x, -DEEP, at.z)


## There is no floor any more between it and the elevator.
func rise() -> void:
	_is_rising = true
	_is_open = 0.0
	goal = LOOKS_IN
	_blinks_in = INF
	_opens = maxf(_opens, LOOKS_IN_OPEN)
	_moans_in = 0.7


func _physics_process(delta: float) -> void:
	place = place.move_toward(goal, (RISES if _is_rising else FOLLOWS) * delta)
	_moans_in -= delta
	if _moans_in <= 0.0:
		_moans_in = randf_range(MOANS.x, MOANS.y)
		_moan()


## From where it is, but as loud as something that big has to be.
func _moan() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		var from := camera.global_position + camera.global_position.direction_to(place) * DRAWN_AT
		Effects.sound(get_parent(), from, preload("res://audio/it_stirs.wav"), MOANS_DB, randf_range(0.92, 1.04)).unit_size = 24.0


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_is_open = move_toward(_is_open, 0.0 if _is_rising and place != goal else 1.0, delta / LIDS)
	_light.light_energy = SHINES * _opens * smoothstep(0.0, 1.0, _is_open) if _is_rising else 0.0
	_blinks_in -= delta
	if _blinks_in < -SHUTS:
		_blinks_in = randf_range(BLINKS.x, BLINKS.y)
	var way := place - camera.global_position
	var size := REACH * DRAWN_AT / way.length()
	var ahead := way.normalized()
	_sight = _sight.lerp(-ahead, 1.0 - exp(-TURNS * delta)).normalized()
	var facing := Basis.looking_at(ahead, Vector3.UP if absf(ahead.y) < 0.98 else Vector3.FORWARD)
	global_transform = Transform3D(facing.scaled(Vector3.ONE * size), camera.global_position + ahead * DRAWN_AT)
	var late := facing.inverse() * (-ahead - _sight)
	material_override.set_shader_parameter(&"looks", Vector2(-late.x, -late.y).limit_length(1.0))
	material_override.set_shader_parameter(&"open", _opens * smoothstep(0.0, 1.0, _is_open) * (1.0 - _shut()))
	material_override.set_shader_parameter(&"power", POWER)


## From 0 to 1, for a moment every now and then.
func _shut() -> float:
	return sin(clampf(-_blinks_in / SHUTS, 0.0, 1.0) * PI)
