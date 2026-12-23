@tool
class_name ArenaBlock
extends StaticBody3D
## One solid, flat-coloured shape. Arenas are made of nothing else.
##
## The origin is the middle of the block's base, so y is the height it stands at.
## Ramps rise towards +x.

enum Shape { BOX, RAMP, PILLAR }
enum Role { FLOOR, WALL, DECK, RAMP, COVER, CLIMB, TEAM }

const SHADER := preload("res://scripts/arena/arena_block.gdshader")

## One plain colour per job, so the shape of a route can be read at a glance.
const COLORS := {
	Role.FLOOR: Color("c9ccd3"),
	Role.WALL: Color("8d97ab"),
	Role.DECK: Color("eceef2"),
	Role.RAMP: Color("f2b84b"),
	Role.COVER: Color("6d7891"),
	Role.CLIMB: Color("6a5fc1"),
	Role.TEAM: Color("e8604c"),
}
const TRIM := Color("ffffff")
## Edges at least this high above the block's base get a bright trim: those are
## the ones an edge boost works on.
const TRIM_MIN_HEIGHT := 0.9

@export var shape := Shape.BOX:
	set(value):
		shape = value
		_rebuild()
@export var role := Role.COVER:
	set(value):
		role = value
		_rebuild()
@export var size := Vector3(2.0, 2.0, 2.0):
	set(value):
		size = value.abs().max(Vector3.ONE * 0.05)
		_rebuild()
## Colour for TEAM blocks, set by the half of the arena they belong to.
var team_color: Color = COLORS[Role.TEAM]:
	set(value):
		team_color = value
		_rebuild()

var _mesh: MeshInstance3D
var _collision: CollisionShape3D


func _ready() -> void:
	collision_layer = PlayerMover.WORLD_LAYER
	collision_mask = 0
	_mesh = MeshInstance3D.new()
	_collision = CollisionShape3D.new()
	add_child(_mesh, false, Node.INTERNAL_MODE_BACK)
	add_child(_collision, false, Node.INTERNAL_MODE_BACK)
	_rebuild()


func _rebuild() -> void:
	if _mesh == null:
		return
	match shape:
		Shape.BOX:
			var mesh := BoxMesh.new()
			mesh.size = size
			var solid := BoxShape3D.new()
			solid.size = size
			_mesh.mesh = mesh
			_collision.shape = solid
		Shape.RAMP:
			var mesh := PrismMesh.new()
			mesh.size = size
			mesh.left_to_right = 1.0
			var solid := ConvexPolygonShape3D.new()
			solid.points = _ramp_points()
			_mesh.mesh = mesh
			_collision.shape = solid
		Shape.PILLAR:
			var radius := minf(size.x, size.z) * 0.5
			var mesh := CylinderMesh.new()
			mesh.top_radius = radius
			mesh.bottom_radius = radius
			mesh.height = size.y
			var solid := CylinderShape3D.new()
			solid.radius = radius
			solid.height = size.y
			_mesh.mesh = mesh
			_collision.shape = solid

	var middle := Vector3.UP * size.y * 0.5
	_mesh.position = middle
	_collision.position = middle
	_mesh.material_override = _material()


func _ramp_points() -> PackedVector3Array:
	var h := size * 0.5
	return PackedVector3Array([
		Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z),
		Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z),
		Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z),
	])


func _material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("color", team_color if role == Role.TEAM else COLORS[role])
	material.set_shader_parameter("trim", TRIM)
	material.set_shader_parameter("half_size", size * 0.5)
	material.set_shader_parameter("shape", shape)
	var raised := size.y >= TRIM_MIN_HEIGHT or position.y >= TRIM_MIN_HEIGHT
	material.set_shader_parameter("trimmed", raised and role != Role.FLOOR and role != Role.WALL)
	return material
