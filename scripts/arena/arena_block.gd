@tool
class_name ArenaBlock
extends StaticBody3D
## One solid, flat-coloured shape. Arenas are made of nothing else.
##
## The origin is the middle of the block's base, so y is the height it stands at.
## Ramps rise towards +x.

## A hull is any shape without dents, given by its corners: a roof, a bank, a hill.
enum Shape { BOX, RAMP, PILLAR, HULL }
## Land is the ground of one side: the colour of a floor with a breath of its team's.
enum Role { FLOOR, WALL, DECK, RAMP, COVER, CLIMB, TEAM, LAND }
## Lines in a second colour, for arenas that look like a place: ribs down a tiled roof,
## the beams of a plastered wall, boards, slabs of stone, light on water, the broad stripes of
## a tent, and small tiles on a wall or the ground.
enum Pattern { NONE, TILES, BEAMS, BOARDS, SLABS, WAVES, STRIPES, GRID }

const SHADER := preload("res://scripts/arena/arena_block.gdshader")

## One plain colour per job, so the shape of a route can be read at a glance.
const COLORS := {
	Role.FLOOR: Color("b7bdc9"),
	Role.WALL: Color("98a2b6"),
	Role.DECK: Color("78b0d2"),
	Role.RAMP: Color("f0b445"),
	Role.COVER: Color("6d7891"),
	Role.CLIMB: Color("6a5fc1"),
	Role.TEAM: Color("e8604c"),
}
const TRIM := Color("ffffff")
## How much of the team's colour is in its land.
const LAND_TINT := 0.24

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
## Only for a hull, seen from the origin. Its size does not matter then.
@export var corners := PackedVector3Array():
	set(value):
		corners = value
		_rebuild()
## Edges an edge boost works on get a bright trim. Off for edges that join
## something else, such as the top of a ramp that leads onto a platform.
@export var trimmed := true:
	set(value):
		trimmed = value
		_rebuild()
## Sides of a box that another block goes on from. Their edges get no trim.
@export_flags("-x", "+x", "-z", "+z", "Top") var joined := 0:
	set(value):
		joined = value
		_rebuild()

@export_group("Look")
## A colour of its own, for arenas that look like a place. Fully see-through means the
## colour of its job.
@export var paint := Color.TRANSPARENT:
	set(value):
		paint = value
		_rebuild()
@export var pattern := Pattern.NONE:
	set(value):
		pattern = value
		_rebuild()
## The colour of the pattern.
@export var accent := Color("3a302b"):
	set(value):
		accent = value
		_rebuild()
## How much it shines by itself, from 0 to 1, as a lantern does.
@export_range(0.0, 1.0, 0.05) var glow := 0.0:
	set(value):
		glow = value
		_rebuild()
## Off for things that are only there to be looked at. Nothing meets them then, no shot
## and no player.
@export var solid := true

## Colour for TEAM blocks, set by the half of the arena they belong to.
var team_color: Color = COLORS[Role.TEAM]:
	set(value):
		team_color = value
		_rebuild()

var _mesh: MeshInstance3D
var _collision: CollisionShape3D


func _ready() -> void:
	collision_layer = PlayerMover.WORLD_LAYER if solid else 0
	collision_mask = 0
	if solid:
		_collision = CollisionShape3D.new()
		add_child(_collision, false, Node.INTERNAL_MODE_BACK)
	if not _is_drawn_with_others():
		_mesh = MeshInstance3D.new()
		add_child(_mesh, false, Node.INTERNAL_MODE_BACK)
	_rebuild()


func color() -> Color:
	if paint.a > 0.0:
		return paint
	match role:
		Role.TEAM:
			return team_color
		Role.LAND:
			return COLORS[Role.FLOOR].lerp(team_color, LAND_TINT)
	return COLORS[role]


func has_trim() -> bool:
	return trimmed and role != Role.FLOOR and role != Role.WALL


## In a big arena all blocks are drawn together. While you edit it, each one draws itself.
func _is_drawn_with_others() -> bool:
	var above := get_parent()
	while above:
		if above is ArenaPainter:
			return not Engine.is_editor_hint()
		above = above.get_parent()
	return false


func _rebuild() -> void:
	if not is_node_ready():
		return
	if _collision:
		_collision.shape = _make_solid()
		_collision.position = Vector3.ZERO if shape == Shape.HULL else Vector3.UP * size.y * 0.5
	if _mesh:
		_draw()


func _make_solid() -> Shape3D:
	match shape:
		Shape.BOX:
			var box := BoxShape3D.new()
			box.size = size
			return box
		Shape.PILLAR:
			var pillar := CylinderShape3D.new()
			pillar.radius = minf(size.x, size.z) * 0.5
			pillar.height = size.y
			return pillar
	var hull := ConvexPolygonShape3D.new()
	hull.points = corners if shape == Shape.HULL else _ramp_points()
	return hull


func _draw() -> void:
	if shape == Shape.HULL or pattern != Pattern.NONE or glow > 0.0:
		var look := BlockMesh.new()
		look.add(self, Transform3D.IDENTITY)
		_mesh.mesh = look.finish()
		_mesh.position = Vector3.ZERO
		_mesh.material_override = null
		return
	match shape:
		Shape.BOX:
			var mesh := BoxMesh.new()
			mesh.size = size
			_mesh.mesh = mesh
		Shape.RAMP:
			var mesh := PrismMesh.new()
			mesh.size = size
			mesh.left_to_right = 1.0
			_mesh.mesh = mesh
		Shape.PILLAR:
			var radius := minf(size.x, size.z) * 0.5
			var mesh := CylinderMesh.new()
			mesh.top_radius = radius
			mesh.bottom_radius = radius
			mesh.height = size.y
			_mesh.mesh = mesh
	_mesh.position = Vector3.UP * size.y * 0.5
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
	material.set_shader_parameter("color", color())
	material.set_shader_parameter("trim", TRIM)
	material.set_shader_parameter("half_size", size * 0.5)
	material.set_shader_parameter("shape", shape)
	material.set_shader_parameter("trimmed", has_trim())
	material.set_shader_parameter("joined", joined)
	return material
