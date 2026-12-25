@tool
class_name ArenaGate
extends Node3D
## A gate that leads to another one, wherever that stands. Whoever goes in here comes
## out there and goes on just as fast, turned the way the other gate is turned.
##
## It works from both sides. The origin is the middle of the opening, at floor height,
## and the z axis runs through it. PlayerMover looks who goes through. Shots do not.

const GROUP := &"gates"
const SHADER := preload("res://scripts/arena/arena_gate.gdshader")
## Not loaded along with this script. The settings need that one before Godot has made
## anything out of the sounds of a fresh copy.
const SOUND := "res://audio/gate.wav"
const FRAME := Color("c9402c")
const DARK := Color("38302e")
const POST := 0.5
## The frame of a mirror.
const GOLD := Color("ffc857")
const RIM := 0.3
## Whoever comes out stands at least this far from the middle of the gate, so that they
## do not go back at once.
const CLEAR := 0.02
## They may have their feet this far below the threshold.
const SUNK := 0.5
const FLASH_SECONDS := 0.6

@export var partner: ArenaGate
## A pair has a colour of its own, so that you know where it leads.
@export var color := Color("3db8ff"):
	set(value):
		color = value
		_paint()
## Width and height of the opening.
@export var size := Vector2(3.6, 3.4)
## A big mirror in a golden frame instead of a gate with beams. It fits below a ceiling.
@export var is_mirror := false

static var _by_space := {}

var _sheet: MeshInstance3D
var _sound: AudioStreamPlayer3D
var _reaction: Tween
## From the world into this gate.
var _inwards := Transform3D.IDENTITY


## All gates of an arena, for whoever moves around in it. New ones show up in the same list.
static func in_space(space: RID) -> Array[ArenaGate]:
	if not _by_space.has(space):
		var none: Array[ArenaGate] = []
		_by_space[space] = none
	return _by_space[space]


func _enter_tree() -> void:
	in_space(get_world_3d().space).append(self)


func _exit_tree() -> void:
	in_space(get_world_3d().space).erase(self)


func _ready() -> void:
	add_to_group(GROUP)
	set_notify_transform(true)
	_inwards = global_transform.affine_inverse()
	_build_frame()
	var sheet := QuadMesh.new()
	sheet.size = size
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"half_size", size * 0.5)
	_sheet = MeshInstance3D.new()
	_sheet.mesh = sheet
	_sheet.material_override = material
	_sheet.position.y = size.y * 0.5
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sheet, false, Node.INTERNAL_MODE_BACK)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = load(SOUND)
	_sound.volume_db = -7.0
	_sound.max_db = -7.0
	_sound.unit_size = 9.0
	_sound.max_polyphony = 3
	_sound.position.y = size.y * 0.4
	add_child(_sound, false, Node.INTERNAL_MODE_BACK)
	_paint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_inwards = global_transform.affine_inverse()


## Whether feet that go straight from one place to another go through the opening.
func is_crossed(from: Vector3, to: Vector3) -> bool:
	var before := _inwards * from
	var after := _inwards * to
	if (before.z < 0.0) == (after.z < 0.0):
		return false
	var at := before.lerp(after, before.z / (before.z - after.z))
	return absf(at.x) < size.x * 0.5 and at.y > -SUNK and at.y < size.y


## Takes everything from this gate to its partner. The way back is the partner's.
func way_through() -> Transform3D:
	return partner.global_transform * _inwards


## Where somebody comes out who got to this place behind the gate.
func far_side(at: Vector3) -> Vector3:
	var beyond := _inwards * at
	if absf(beyond.z) < CLEAR:
		beyond.z = -CLEAR if beyond.z < 0.0 else CLEAR
	return partner.global_transform * beyond


## Shows at both ends that somebody just went through.
func react() -> void:
	for gate: ArenaGate in [self, partner]:
		gate._flash()


func is_reacting() -> bool:
	return _reaction != null and _reaction.is_running()


func _flash() -> void:
	_sound.pitch_scale = randf_range(0.96, 1.04)
	_sound.play()
	if _reaction:
		_reaction.kill()
	_reaction = create_tween()
	_reaction.tween_method(func(strength: float) -> void:
		_sheet.material_override.set_shader_parameter(&"flash", strength), 1.0, 0.0, FLASH_SECONDS)


func _paint() -> void:
	if _sheet:
		_sheet.material_override.set_shader_parameter(&"color", color)


func _build_mirror() -> void:
	for side: float in [-1.0, 1.0]:
		_add_part(ArenaBlock.Shape.BOX, Vector3(side * (size.x + RIM) * 0.5, 0.0, 0.0), Vector3(RIM, size.y + RIM, RIM), GOLD)
		_add_part(ArenaBlock.Shape.BOX, Vector3(side * (size.x + RIM) * 0.5, 0.0, 0.0), Vector3(RIM + 0.14, 0.3, RIM + 0.14), DARK)
	_add_part(ArenaBlock.Shape.BOX, Vector3(0.0, size.y, 0.0), Vector3(size.x, RIM, RIM), GOLD)


## Two posts, two beams, and a dark one on top.
func _build_frame() -> void:
	if is_mirror:
		_build_mirror()
		return
	var out := (size.x + POST) * 0.5
	for side: float in [-out, out]:
		_add_part(ArenaBlock.Shape.PILLAR, Vector3(side, 0.0, 0.0), Vector3(POST, size.y + 0.85, POST), FRAME)
		_add_part(ArenaBlock.Shape.PILLAR, Vector3(side, 0.0, 0.0), Vector3(POST + 0.14, 0.45, POST + 0.14), DARK)
	_add_part(ArenaBlock.Shape.BOX, Vector3(0.0, size.y, 0.0), Vector3(size.x + 2.0, 0.34, 0.3), FRAME)
	_add_part(ArenaBlock.Shape.BOX, Vector3(0.0, size.y + 0.85, 0.0), Vector3(size.x + 2.4, 0.34, 0.5), FRAME)
	_add_part(ArenaBlock.Shape.BOX, Vector3(0.0, size.y + 1.19, 0.0), Vector3(size.x + 2.9, 0.2, 0.72), DARK)


func _add_part(shape: ArenaBlock.Shape, at: Vector3, extent: Vector3, paint: Color) -> void:
	var part := ArenaBlock.new()
	part.shape = shape
	part.size = extent
	part.paint = paint
	part.trimmed = false
	part.position = at
	add_child(part)
