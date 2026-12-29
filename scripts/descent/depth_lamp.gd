class_name DepthLamp
extends Node3D
## A lamp at the ceiling of a floor below. It only lights what is below it, so no light gets
## through the walls, and it needs no shadows. Most of them have no power at first. Some flicker,
## some hang from a cable and swing, and a few burst as soon as somebody is below them. All of them
## go out when something is about to happen, and in an alarm they glow red.
##
## Whoever shoots at one breaks it, and so does a blast next to it. Every game finds that out by itself,
## because it sees the same shots.

const GROUP := &"depth_lamps"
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
## Without power there is only glass to break. And how loud it is, in dB, when it bursts by itself, and when
## there was a shot anyway.
const BREAKS := preload("res://audio/glass_breaks.wav")
const FRIGHTENS := 9.0
const SHOT := -4.0
## A shot that goes past it this close, in metres, meets it, too. One that swings may be anywhere on its way.
const CLOSE := 0.1
## What is left of it comes loose at one end and hangs down so far, in radians. It sways that quickly, in
## radians per second, until it hangs still. One on a cable only leans.
const LEANS := 0.7
const LEANS_ON_CABLE := 0.22
const SWAYS := 8.0
const SETTLES := 1.9
## Seconds between two times that it sparks, as long as it has power.
const SPUTTERS := Vector2(4.0, 13.0)
const FRAME := Color("4c5059")
const HOLDERS := Color("17181b")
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
## What lies below it once it has burst.
var glass: Shards

## What is left of any of them.
static var _rest_mesh: ArrayMesh

var _light: SpotLight3D
var _tube: MeshInstance3D
var _rest: MeshInstance3D
## Which end has come loose, and how many seconds ago.
var _side := 1.0
var _broken_for := 0.0
var _look := StandardMaterial3D.new()
## Turns around the point at the ceiling that the lamp hangs from.
var _arm := Node3D.new()
var _buzz: AudioStreamPlayer3D
var _wanted := 1.0
var _wait := 0.0
var _trembles_for := 0.0
var _time := randf() * TAU


func _ready() -> void:
	add_to_group(GROUP)
	_wait = randf() * REST
	add_child(_arm, false, Node.INTERNAL_MODE_BACK)
	if flickers or bursts:
		_buzz = PlainShapes.voice(_arm, preload("res://audio/lamp_loop.wav"), BUZZES, 3.0)
		_buzz.max_distance = BUZZ_REACH
	if DisplayServer.get_name() == "headless":
		return
	var low := _cable()
	if swings:
		PlainShapes.box(_arm, Vector3(0.03, low, 0.03), Vector3.DOWN * low * 0.5, PlainShapes.painted(Color.BLACK))
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tube = PlainShapes.box(_arm, SIZE, Vector3.DOWN * low, _look)
	_light = SpotLight3D.new()
	_light.light_color = color
	_light.light_specular = 0.0
	_light.spot_angle = ANGLE
	_light.spot_attenuation = 0.7
	_light.spot_range = height * 2.2
	_light.rotation.x = -PI * 0.5
	_light.position.y = -low - SIZE.y
	_arm.add_child(_light)


func _cable() -> float:
	return height * CABLE if swings else 0.0


## Where it is while it does not swing.
func hangs_at() -> Vector3:
	return global_position + Vector3.DOWN * _cable()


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
		shatter()


func _is_somebody_below() -> bool:
	return Nearby.all(Fighter.GROUP, self).any(func(who: Fighter) -> bool:
		return Vector2(who.position.x - position.x, who.position.z - position.z).length() < BURST_AT)


# --- When it breaks -------------------------------------------------------


## Somebody has fired from there to there, or struck.
static func take_shot(near: Node3D, from: Vector3, to: Vector3) -> void:
	for lamp: DepthLamp in Nearby.all(GROUP, near):
		if not lamp.is_broken and lamp._space().intersects_segment(from, to) != null:
			lamp.shatter(from.direction_to(to), SHOT)


## Something has gone off there, and that is how far it reaches.
static func take_blast(near: Node3D, at: Vector3, radius: float) -> void:
	for lamp: DepthLamp in Nearby.all(GROUP, near):
		var hangs := lamp.hangs_at()
		if not lamp.is_broken and hangs.distance_to(at) < radius and Trace.is_clear(near, at, hangs):
			lamp.shatter(at.direction_to(hangs), SHOT)


## What a shot has to go through to meet it. Where it swings to is different in every game.
func _space() -> AABB:
	return AABB(hangs_at() - SIZE * 0.5, SIZE).grow(CLOSE + _cable() * SWINGS)


## For good, and without a sound.
func go_out() -> void:
	is_broken = true
	glow = 0.0


## Its glass comes down, and what is left hangs there. Whoever comes later only finds it like that.
func shatter(way := Vector3.ZERO, volume_db := FRIGHTENS, quietly := false) -> void:
	var had_power := glow > 0.1
	go_out()
	_side = signf(randf() - 0.5)
	_broken_for = INF if quietly else 0.0
	_wait = randf_range(SPUTTERS.x, SPUTTERS.y)
	glass = Shards.new(SIZE.x, height - _cable(), way, quietly)
	glass.position.y = -_cable()
	add_child(glass)
	if _tube:
		_tube.hide()
		_rest = PlainShapes.shape(_arm, _what_is_left(), Vector3.DOWN * _cable(), null)
	if quietly:
		return
	Effects.sound(self, hangs_at(), BANG if had_power else BREAKS, volume_db)
	if had_power:
		_spark(26, 7.0, 0.7)
		Effects.glow(self, hangs_at() + Vector3.DOWN * 0.4, SPARKS, 2.5, 9.0, 0.3)


## Without its glass there is only a frame with a holder at each end, in which something is still stuck. It
## is seen from the end that still holds.
static func _what_is_left() -> ArrayMesh:
	if _rest_mesh == null:
		var mesh := BlockMesh.new()
		var add := func(at: Vector3, size: Vector3, color: Color, lean := 0.0) -> void:
			mesh.add_plain(ArenaBlock.Shape.BOX, Transform3D(Basis(Vector3.BACK, lean) * Basis.from_scale(size), at), color, 0.0)
		add.call(Vector3(SIZE.x * 0.5, 0.01, 0.0), Vector3(SIZE.x, 0.045, SIZE.z), FRAME)
		for end: float in [0.06, SIZE.x - 0.06]:
			add.call(Vector3(end, -0.1, 0.0), Vector3(0.09, 0.12, 0.2), HOLDERS)
			var inside := signf(SIZE.x * 0.5 - end)
			for i in 3:
				add.call(Vector3(end + inside * 0.04, -0.09 + i * 0.03, -0.06 + i * 0.05), Vector3(0.03, 0.1 + i * 0.03, 0.012), Shards.COLOR, -inside * (1.2 + i * 0.2))
		_rest_mesh = mesh.finish(BuiltFloor.TRIM)
	return _rest_mesh


## How far what is left of it hangs down, in radians, with its loose end to the right or to the left.
func leans() -> float:
	if glass == null:
		return 0.0
	var sways := exp(-SETTLES * _broken_for) * cos(SWAYS * _broken_for) if _broken_for < INF else 0.0
	return -_side * (LEANS_ON_CABLE if swings else LEANS) * (1.0 - sways)


func _spark(count: int, speed: float, seconds: float) -> void:
	Effects.sparks(self, hangs_at() + Vector3.DOWN * 0.1, Vector3.DOWN, SPARKS, count, speed, 70.0, seconds)


## It still hangs there, and sparks now and then.
func _hang(delta: float) -> void:
	if glass == null:
		return
	_broken_for += delta
	if _rest:
		var end := Transform3D(Basis(Vector3.UP, 0.0 if _side > 0.0 else PI), Vector3.LEFT * _side * SIZE.x * 0.5)
		var holds := Vector3.ZERO if swings else end.origin
		_rest.transform = Transform3D(Basis(Vector3.BACK, leans()), Vector3.DOWN * _cable() + holds) * end.translated(-holds)
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(SPUTTERS.x, SPUTTERS.y)
		if has_power and power > 0.0:
			_spark(5, 3.0, 0.8)


func _process(delta: float) -> void:
	_time += delta
	if swings:
		_arm.rotation = Vector3(sin(_time * SWING_PACE), 0.0, 0.6 * sin(_time * SWING_PACE * 0.83)) * SWINGS
	if is_broken:
		_show_glow()
		_hang(delta)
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
