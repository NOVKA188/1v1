class_name MonsterBody
extends MultiMeshInstance3D
## What can be seen of a monster. It changes its pose only a few times a second, which looks wrong
## on purpose and costs little. When it is dead, it falls to pieces.

const Part := MonsterShape.Part
const SKIN := preload("res://scripts/descent/monster_skin.gdshader")
## New poses per second, and how many of those far away get. Who is behind you or deep in the fog
## needs none.
const POSES := 15.0
const FAR := 13.0
const FAR_POSES := 6.0
const FLASH := 0.09
## How long the pieces lie there, and then shrink away.
const LIES := 1.7
const SHRINKS := 0.4
const GRAVITY := 19.0
const BOUNCE := 0.35
## It can be anywhere in here, in metres around its feet.
const ROOM := AABB(Vector3(-3.0, -2.0, -3.0), Vector3(6.0, 7.0, 6.0))
## Some figures are drawn so many times as big as they are built.
const SIZES := {MonsterKind.GIANT: 3.45, MonsterKind.STALKER: 1.15}

static var _skins := {}

var who: Monster

var _shape := MonsterShape.new()
var _size := 1.0
var _wait := 0.0
var _flash_left := 0.0
var _speeds := PackedVector3Array()
var _spins := PackedVector3Array()
var _dead_for := 0.0


static func skin_of(kind: int) -> ShaderMaterial:
	if not _skins.has(kind):
		var skin := ShaderMaterial.new()
		skin.shader = SKIN
		skin.set_shader_parameter(&"color", MonsterKind.COLORS[kind])
		skin.set_shader_parameter(&"light", MonsterKind.LIGHTS[kind])
		_skins[kind] = skin
	return _skins[kind]


## Their eyes shine through this much of it.
static func set_fog(from: float, to: float, curve: float) -> void:
	for kind in MonsterKind.LIGHTS.size():
		skin_of(kind).set_shader_parameter(&"fog", Vector3(from, to, curve))


## What all parts of a figure are drawn with.
static func parts() -> MultiMesh:
	var made := MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_custom_data = true
	made.mesh = MonsterShape.mesh()
	made.custom_aabb = ROOM
	made.instance_count = MonsterShape.PARTS
	return made


func _init(of: Monster) -> void:
	who = of
	multimesh = parts()
	material_override = skin_of(who.kind)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wait = fmod(who.number * 0.37, 1.0) / POSES
	_size = SIZES.get(who.kind, 1.0)
	scale = Vector3.ONE * _size


func _ready() -> void:
	_strike_pose()
	set_process(DisplayServer.get_name() != "headless")


func _process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		set_instance_shader_parameter(&"flash", maxf(_flash_left / FLASH, 0.0))
	if who.down:
		_tumble(delta)
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = 1.0 / _poses_now()
		if _wait < 1.0:
			_strike_pose()


func flash() -> void:
	_flash_left = FLASH


func _poses_now() -> float:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(who.position + camera.global_basis.z * -2.5):
		return 1.0
	var away := camera.global_position.distance_to(who.position)
	if away > camera.far:
		return 1.0
	return FAR_POSES if away > FAR else POSES


func _strike_pose() -> void:
	MonsterPoses.pose(_shape, who)
	multimesh.buffer = _shape.numbers


# --- When it is dead ------------------------------------------------------


## Every part flies off on its own, away from whoever did it.
func fall_apart(hit: Hit) -> void:
	_strike_pose()
	var away := (hit.push.limit_length(14.0) * 0.55 if hit else Vector3.ZERO).rotated(Vector3.UP, -who.yaw)
	for part in MonsterShape.PARTS:
		var out := _shape.place_of(part).origin * Vector3(3.5, 0.0, 3.5)
		_speeds.append(away + out + Vector3(randf_range(-2.0, 2.0), randf_range(1.0, 5.5), randf_range(-2.0, 2.0)))
		_spins.append(DeadBody.any_way() * 14.0)
	for eye: Part in [Part.EYE_L, Part.EYE_R]:
		_shape.shrink(eye, 0.0)


func _tumble(delta: float) -> void:
	_dead_for += delta
	var smaller := 1.0
	if _dead_for > LIES:
		smaller = clampf((LIES + SHRINKS - _dead_for) / (LIES + SHRINKS - _dead_for + delta), 0.0, 1.0)
	for part in MonsterShape.PARTS:
		_speeds[part].y -= GRAVITY / _size * delta
		var place := _shape.place_of(part)
		place.origin += _speeds[part] * delta
		var ground := (who.lair.plan.ground_at(to_global(place.origin)) - who.position.y) / _size + 0.1
		if place.origin.y < ground and ground - place.origin.y < 1.0:
			place.origin.y = ground
			_speeds[part] = _speeds[part] * Vector3(0.7, -BOUNCE, 0.7)
			_spins[part] *= 0.6
		var spin := _spins[part]
		if spin.length_squared() > 0.01:
			place.basis = place.basis.rotated(spin.normalized(), spin.length() * delta)
		_shape.move(part, place)
		if smaller < 1.0:
			_shape.shrink(part, smaller)
	multimesh.buffer = _shape.numbers
