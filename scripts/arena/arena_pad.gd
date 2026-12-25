@tool
class_name ArenaPad
extends StaticBody3D
## A patch of floor that throws you up, speeds you up or throws you somewhere else in the
## arena. It lies on its own physics layer, where PlayerMover looks for it, so nothing ever
## bumps into it.
##
## The origin is the middle of the patch, at floor height.

enum Kind { JUMP, SPEED, LAUNCH }

const GROUP := &"pads"
const SHADER := preload("res://scripts/arena/arena_pad.gdshader")
const GLOW_SHADER := preload("res://scripts/arena/arena_pad_glow.gdshader")
const COLORS := {
	Kind.JUMP: Color("6fcf3f"),
	Kind.SPEED: Color("ee4f9b"),
	# It throws you as well, and its arrows say where to.
	Kind.LAUNCH: Color("6fcf3f"),
}
const THICKNESS := 0.05
## It already works while your middle is this far outside it.
const MARGIN := 0.2
const GLOW_HEIGHT := 1.6
## How far the plate of a jump pad jumps along with you.
const POP := 0.45

@export var kind := Kind.JUMP:
	set(value):
		kind = value
		_rebuild()
## Along x and z. A jump pad is round. A speed tile's arrows run along x, but it
## works whichever way you cross it.
@export var size := Vector2(2.4, 2.4):
	set(value):
		size = value.abs().max(Vector2.ONE * 0.5)
		_rebuild()
## Where a launch pad throws you, seen from it, and how many seconds that takes. It does
## not matter how you got onto it.
@export var throw := Vector3(0.0, 5.0, -20.0)
@export_range(0.3, 4.0, 0.05, "suffix:s") var flight := 1.3
## For arenas that look like a place: a round pad is a drum there, let into the floor.
@export var is_drum := false:
	set(value):
		is_drum = value
		_rebuild()

var _plate: MeshInstance3D
var _glow: MeshInstance3D
var _collision: CollisionShape3D
var _reaction: Tween


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = PlayerMover.PAD_LAYER
	collision_mask = 0
	_plate = MeshInstance3D.new()
	_glow = MeshInstance3D.new()
	_collision = CollisionShape3D.new()
	for part: Node3D in [_plate, _glow, _collision]:
		add_child(part, false, Node.INTERNAL_MODE_BACK)
	_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rebuild()


func landing() -> Vector3:
	return to_global(throw)


## Shows that somebody just used it.
func react() -> void:
	if _reaction:
		_reaction.kill()
	_reaction = create_tween()
	_reaction.tween_method(_show_reaction, 1.0, 0.0, 0.6)


func _show_reaction(strength: float) -> void:
	_plate.material_override.set_shader_parameter("flash", strength)
	_glow.material_override.set_shader_parameter("flash", strength)
	if kind != Kind.SPEED:
		_plate.position.y = THICKNESS * 0.5 + POP * strength * strength


func _rebuild() -> void:
	if _plate == null:
		return
	var solid: Shape3D
	var reach := size + Vector2.ONE * MARGIN * 2.0
	if kind != Kind.SPEED:
		var radius := minf(size.x, size.y) * 0.5
		var disc := CylinderMesh.new()
		disc.top_radius = radius
		disc.bottom_radius = radius
		disc.height = THICKNESS
		_plate.mesh = disc
		var pillar := CylinderMesh.new()
		pillar.top_radius = radius * 0.94
		pillar.bottom_radius = radius * 0.94
		pillar.height = GLOW_HEIGHT
		pillar.cap_top = false
		pillar.cap_bottom = false
		_glow.mesh = pillar
		solid = CylinderShape3D.new()
		solid.radius = radius + MARGIN
		solid.height = THICKNESS
	else:
		var tile := BoxMesh.new()
		tile.size = Vector3(size.x, THICKNESS, size.y)
		_plate.mesh = tile
		_glow.mesh = null
		solid = BoxShape3D.new()
		solid.size = Vector3(reach.x, THICKNESS, reach.y)
	_collision.shape = solid
	_plate.position.y = THICKNESS * 0.5
	_collision.position.y = THICKNESS * 0.5
	_glow.position.y = THICKNESS + GLOW_HEIGHT * 0.5

	_plate.material_override = _material(SHADER)
	_glow.material_override = _material(GLOW_SHADER)
	_plate.material_override.set_shader_parameter("half_size", size * 0.5)
	_plate.material_override.set_shader_parameter("is_round", kind != Kind.SPEED)
	_plate.material_override.set_shader_parameter("is_drum", is_drum and kind != Kind.SPEED)
	if kind == Kind.LAUNCH:
		_plate.material_override.set_shader_parameter("throws_to", Vector2(throw.x, throw.z).normalized())
	_glow.material_override.set_shader_parameter("height", GLOW_HEIGHT)


func _material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("color", COLORS[kind])
	return material
