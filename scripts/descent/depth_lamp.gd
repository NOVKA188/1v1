class_name DepthLamp
extends Node3D
## A lamp at the ceiling of a floor below. It only lights what is below it, so no light gets
## through the walls, and it needs no shadows. Most of them have no power at first. Some flicker,
## some hang from a cable and swing, and a few burst as soon as somebody is below them. All of them
## go out when something is about to happen, and in an alarm they glow red.

const SIZE := Vector3(1.6, 0.12, 0.35)
const ANGLE := 50.0
const STRENGTH := 2.3
## How quickly it follows what it should be, per second.
const PACE := 26.0
## Seconds that one flicker takes on average, and how long it stays on in between.
const FLICKER := 0.09
const REST := 2.6
## In an alarm, they swell up and down between these two along with the siren.
const ALARM := Color("ff2d1f")
const ALARM_GLOW := Vector2(0.06, 1.0)
## The cable is this share of the height, and the lamp swings by so much, in radians, in so many
## radians per second. Nobody knows why.
const CABLE := 0.2
const SWINGS := 0.3
const SWING_PACE := 1.7
## Whoever is this close to being below it, in metres, makes it burst after so many seconds. At most
## so many do on each floor.
const BURST_AT := 3.2
const TREMBLES := 0.35
const MOST_BURST := 3
const SPARKS := Color("ffd9a0")
const BANG := preload("res://audio/lamp_bursts.wav")
## One that is not quite right buzzes, and it is heard from this far away, in metres.
const BUZZES := -13.0
const BUZZ_REACH := 11.0

var color := Color.WHITE
var flickers := false
var swings := false
var bursts := false
var is_broken := false
## The metres between it and the floor.
var height := 5.0
## Somebody has brought it back, or it had it all along. And something else turns all of them down,
## from 1 to 0.
var has_power := false
var power := 1.0
var is_alarm := false
## How loud the siren is right now, from 0 to 1.
var swell := 0.0
## How bright it is right now, from 0 to 1.
var glow := 0.0

var _light: SpotLight3D
var _look := StandardMaterial3D.new()
## Turns around the point at the ceiling that the lamp hangs from.
var _arm := Node3D.new()
var _buzz: AudioStreamPlayer3D
var _wanted := 1.0
var _wait := 0.0
var _trembles_for := 0.0
var _time := randf() * TAU


func _ready() -> void:
	_wait = randf() * REST
	add_child(_arm, false, Node.INTERNAL_MODE_BACK)
	if flickers or bursts:
		_buzz = PlainShapes.voice(_arm, preload("res://audio/lamp_loop.wav"), BUZZES, 3.0)
		_buzz.max_distance = BUZZ_REACH
	if DisplayServer.get_name() == "headless":
		return
	var low := height * CABLE if swings else 0.0
	if swings:
		PlainShapes.box(_arm, Vector3(0.03, low, 0.03), Vector3.DOWN * low * 0.5, PlainShapes.painted(Color.BLACK))
	var tube := MeshInstance3D.new()
	tube.mesh = BoxMesh.new()
	tube.mesh.size = SIZE
	tube.position.y = -low
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tube.material_override = _look
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arm.add_child(tube)
	_light = SpotLight3D.new()
	_light.light_color = color
	_light.light_specular = 0.0
	_light.spot_angle = ANGLE
	_light.spot_attenuation = 0.7
	_light.spot_range = height * 2.2
	_light.rotation.x = -PI * 0.5
	_light.position.y = -low - SIZE.y
	_arm.add_child(_light)


## The middle of its light on the ground, seen from the lamp.
func shines_at() -> Vector3:
	var way := _arm.basis * Vector3.DOWN
	return way * height / -way.y


func _physics_process(delta: float) -> void:
	if not bursts or is_broken or is_alarm or glow < 0.4 and _trembles_for == 0.0:
		return
	if _trembles_for > 0.0 or _is_somebody_below():
		_trembles_for += delta
	if _trembles_for > TREMBLES:
		_burst()


## For good, and without a sound.
func go_out() -> void:
	is_broken = true
	glow = 0.0


func _is_somebody_below() -> bool:
	return Nearby.all(Fighter.GROUP, self).any(func(who: Fighter) -> bool:
		return Vector2(who.position.x - position.x, who.position.z - position.z).length() < BURST_AT)


func _burst() -> void:
	is_broken = true
	glow = 0.0
	Effects.sound(self, position, BANG, 9.0)
	Effects.sparks(self, position + Vector3.DOWN * 0.1, Vector3.DOWN, SPARKS, 26, 7.0, 70.0, 0.7)
	Effects.glow(self, position + Vector3.DOWN * 0.4, SPARKS, 2.5, 9.0, 0.3)


func _process(delta: float) -> void:
	_time += delta
	if swings:
		_arm.rotation = Vector3(sin(_time * SWING_PACE), 0.0, 0.6 * sin(_time * SWING_PACE * 0.83)) * SWINGS
	if is_broken:
		_show_glow()
		return
	if flickers:
		_wait -= delta
		if _wait <= 0.0:
			var goes_out := _wanted > 0.5
			_wanted = randf_range(0.0, 0.35) if goes_out else randf_range(0.7, 1.0)
			_wait = randf_range(0.3, 1.8) * FLICKER if goes_out or randf() < 0.6 else randf_range(0.2, 1.8) * REST
	var wanted := _wanted
	if is_alarm:
		wanted = lerpf(ALARM_GLOW.x, ALARM_GLOW.y, swell)
	elif _trembles_for > 0.0:
		wanted = 0.5 + 0.7 * signf(sin(_time * 90.0))
	glow = lerpf(glow, wanted * power, 1.0 - exp(-PACE * delta))
	_show_glow()


func _show_glow() -> void:
	if _buzz:
		_buzz.volume_db = BUZZES + linear_to_db(clampf(glow, 0.001, 1.0))
		if glow < 0.02:
			_buzz.stop()
		elif not _buzz.playing:
			_buzz.play(randf())
	if _light == null:
		return
	var shade := ALARM if is_alarm else color
	_light.visible = glow > 0.02
	_light.light_color = shade
	_light.light_energy = STRENGTH * glow
	_look.albedo_color = shade * (0.05 + 0.95 * glow)
