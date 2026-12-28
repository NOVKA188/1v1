class_name DepthLamp
extends Node3D
## A lamp at the ceiling of a floor below. It only lights what is below it, so no light gets
## through the walls, and it needs no shadows. Most of them have no power at first. Some flicker,
## all of them go out when something is about to happen, and in an alarm they glow red.

const SIZE := Vector3(1.6, 0.12, 0.35)
const ANGLE := 50.0
const STRENGTH := 2.3
## How quickly it follows what it should be, per second.
const PACE := 26.0
## Seconds that one flicker takes on average, and how long it stays on in between.
const FLICKER := 0.09
const REST := 2.6
## In an alarm, they swell up and down like this: how bright that is at most, and how quickly it
## goes, in radians per second.
const ALARM := Color("ff2d1f")
const ALARM_GLOW := 0.55
const ALARM_PACE := PI * 0.5

var color := Color.WHITE
var flickers := false
## The metres between it and the floor.
var height := 5.0
## Something else turns all of them down, from 1 to 0.
var power := 1.0
var is_alarm := false
## How bright it is right now, from 0 to 1.
var glow := 0.0

var _light: SpotLight3D
var _look := StandardMaterial3D.new()
var _wanted := 1.0
var _wait := 0.0


func _ready() -> void:
	_wait = randf() * REST
	if DisplayServer.get_name() == "headless":
		return
	var tube := MeshInstance3D.new()
	tube.mesh = BoxMesh.new()
	tube.mesh.size = SIZE
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tube.material_override = _look
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tube, false, Node.INTERNAL_MODE_BACK)
	_light = SpotLight3D.new()
	_light.light_color = color
	_light.light_specular = 0.0
	_light.spot_angle = ANGLE
	_light.spot_attenuation = 0.7
	_light.spot_range = height * 2.2
	_light.rotation.x = -PI * 0.5
	_light.position.y = -SIZE.y
	add_child(_light, false, Node.INTERNAL_MODE_BACK)


func _process(delta: float) -> void:
	if flickers:
		_wait -= delta
		if _wait <= 0.0:
			var goes_out := _wanted > 0.5
			_wanted = randf_range(0.0, 0.35) if goes_out else randf_range(0.7, 1.0)
			_wait = randf_range(0.3, 1.8) * FLICKER if goes_out or randf() < 0.6 else randf_range(0.2, 1.8) * REST
	var wanted := _wanted
	if is_alarm:
		wanted = ALARM_GLOW * (0.55 - 0.45 * cos(Time.get_ticks_msec() * 0.001 * ALARM_PACE))
	glow = lerpf(glow, wanted * power, 1.0 - exp(-PACE * delta))
	if _light == null:
		return
	var shade := ALARM if is_alarm else color
	_light.visible = glow > 0.02
	_light.light_color = shade
	_light.light_energy = STRENGTH * glow
	_look.albedo_color = shade * (0.05 + 0.95 * glow)
