class_name BlockMesh
extends RefCounted
## Draws many blocks as one mesh. That costs hardly more than drawing one, no matter how
## many there are.
##
## Every corner carries the colour of its block, how far it is to an edge with a trim and
## where it is on its face, and the shader does the rest.

const Shape := ArenaBlock.Shape
const Pattern := ArenaBlock.Pattern
const SHADER := preload("res://scripts/arena/arena_painter.gdshader")
## Sides of a pillar, or more of them for each metre of a wide one's radius.
const ROUND := 14
const ROUNDER := 10.0
## For faces without a trim.
const NO_EDGE := 1000.0
## Metres between two ribs of a roof, about so many between two posts of a wall, and the
## same for boards and slabs.
const SPACING := {
	Pattern.TILES: 0.9, Pattern.BEAMS: 2.6, Pattern.BOARDS: 0.5, Pattern.SLABS: 3.0, Pattern.WAVES: 1.6, Pattern.STRIPES: 1.6,
	Pattern.GRID: 0.5,
}

## Sides of a pillar that nobody can run into, if it is thinner than this many metres. There are many
## of those.
const FEW := 7
const THIN := 0.95

## By the colour of their trims.
static var _materials: Dictionary[Color, ShaderMaterial] = {}
## Corners and directions of a box and of pillars, one metre in each direction, by their sides.
static var _plain_box := _make_plain_box()
static var _plain_pillars: Dictionary[int, Array] = {}

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
## Metres along the face and up it.
var _places := PackedVector2Array()
## Metres to the nearest trimmed edge, and the number of the pattern.
var _edges := PackedVector2Array()
## The colour of the pattern, and how much the block glows.
var _accents := PackedByteArray()
## Metres between the lines of the pattern, and how high the face is.
var _measures := PackedFloat32Array()

var _block: ArenaBlock
var _place: Transform3D
var _color: Color
var _accent := PackedByteArray([0, 0, 0, 0])


## One flat face of a block: its corners in order, and which of the edges from one corner
## to the next have a trim.
class Face:
	var points: PackedVector3Array
	var normal: Vector3
	var trims: Array[bool] = []

	func is_part_of(other: Face) -> bool:
		for point in points:
			if not other.points.has(point):
				return false
		return true


func add(block: ArenaBlock, place: Transform3D) -> void:
	_block = block
	_place = place
	_color = block.color()
	_accent.encode_u32(0, block.accent.to_abgr32())
	_accent[3] = roundi(block.glow * 255.0)
	if block.shape == Shape.PILLAR:
		_add_pillar()
		return
	for face in _faces_of(block):
		_add_face(face)


## A box or a pillar in one colour, one metre big until the place makes it bigger. It is ten times as
## quick as a block, for the many things that are only there to be looked at.
func add_plain(shape: Shape, place: Transform3D, color: Color, glow: float) -> void:
	var plain := _plain_box
	if shape == Shape.PILLAR:
		var wide := place.basis.x.length()
		plain = _plain_pillar(FEW if wide < THIN else maxi(ROUND, roundi(wide * 0.5 * ROUNDER)))
	_points.append_array(place * plain[0])
	_normals.append_array(Transform3D(place.basis.orthonormalized(), Vector3.ZERO) * plain[1])
	_paint_plain(plain[0].size(), color, glow)


## One flat side and nothing else, for what is painted on other blocks or lies on them.
func add_sheet(sheet: Sheet, place: Transform3D) -> void:
	var points := place * sheet.points
	var normal := place.basis * sheet.normal
	if sheet.pattern == Pattern.NONE:
		var corners := PackedVector3Array()
		for i in range(1, points.size() - 1):
			corners.append(points[0])
			corners.append(points[i + 1])
			corners.append(points[i])
		_points.append_array(corners)
		var normals := PackedVector3Array()
		normals.resize(corners.size())
		normals.fill(normal)
		_normals.append_array(normals)
		_paint_plain(corners.size(), sheet.paint, sheet.glow)
		return
	_color = sheet.paint
	_accent.encode_u32(0, sheet.accent.to_abgr32())
	_accent[3] = roundi(sheet.glow * 255.0)
	_add_part(points, normal, _find_axes(sheet.pattern, Vector3.RIGHT, points, normal), Plane(Vector3.ZERO, -NO_EDGE))


## So many corners in a row without a trim or a pattern.
func _paint_plain(count: int, color: Color, glow: float) -> void:
	var colors := PackedColorArray()
	colors.resize(count)
	colors.fill(color)
	_colors.append_array(colors)
	var edges := PackedVector2Array()
	edges.resize(count)
	_places.append_array(edges)
	edges.fill(Vector2(NO_EDGE, 0.0))
	_edges.append_array(edges)
	var accents := PackedInt32Array()
	accents.resize(count)
	accents.fill(roundi(glow * 255.0) << 24)
	_accents.append_array(accents.to_byte_array())
	_measures.resize(_measures.size() + count * 2)


static func _make_plain_box() -> Array[PackedVector3Array]:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var block := ArenaBlock.new()
	block.size = Vector3.ONE
	for face in _box_faces(block):
		for corner: int in [0, 2, 1, 0, 3, 2]:
			points.append(face.points[corner])
			normals.append(face.normal)
	block.free()
	return [points, normals]


static func _plain_pillar(sides: int) -> Array[PackedVector3Array]:
	if _plain_pillars.has(sides):
		return _plain_pillars[sides]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in sides:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / sides)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / sides)
		var low := [a * 0.5, b * 0.5]
		var top := [a * 0.5 + Vector3.UP, b * 0.5 + Vector3.UP]
		points.append_array([low[0], top[0], top[1], low[0], top[1], low[1]])
		normals.append_array([a, a, b, a, b, b])
		points.append_array([Vector3.UP, top[1], top[0], Vector3.ZERO, low[0], low[1]])
		normals.append_array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	var plain: Array[PackedVector3Array] = [points, normals]
	_plain_pillars[sides] = plain
	return plain


## Null if nothing was added.
func finish(trim := ArenaBlock.TRIM) -> ArrayMesh:
	if _points.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _places
	arrays[Mesh.ARRAY_TEX_UV2] = _edges
	arrays[Mesh.ARRAY_CUSTOM0] = _accents
	arrays[Mesh.ARRAY_CUSTOM1] = _measures
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			| Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	mesh.surface_set_material(0, _material_with(trim))
	return mesh


static func _material_with(trim: Color) -> ShaderMaterial:
	if not _materials.has(trim):
		_materials[trim] = ShaderMaterial.new()
		_materials[trim].shader = SHADER
		_materials[trim].set_shader_parameter(&"trim", trim)
	return _materials[trim]


# --- Faces ----------------------------------------------------------------


static func _faces_of(block: ArenaBlock) -> Array[Face]:
	match block.shape:
		Shape.BOX:
			return _box_faces(block)
		Shape.RAMP:
			var raised := PackedVector3Array()
			for point in block._ramp_points():
				raised.append(point + Vector3.UP * block.size.y * 0.5)
			var faces := _hull_faces(raised)
			for face in faces:
				_trim_ramp(face, block)
			return faces
	var found := _hull_faces(block.corners)
	if block.has_trim():
		_trim_hull(found, block.joined)
	return found


static func _box_faces(block: ArenaBlock) -> Array[Face]:
	var h := block.size * 0.5
	var faces: Array[Face] = []
	# For each face the way it points, its two sides and what the edges there belong to.
	for way: Array in [
		[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD, [8, 2, 4, 1]],
		[Vector3.DOWN, Vector3.RIGHT, Vector3.BACK, [0, 0, 0, 0]],
		[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP, [0, 4, 16, 8]],
		[Vector3.LEFT, Vector3.BACK, Vector3.UP, [0, 8, 16, 4]],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP, [0, 2, 16, 1]],
		[Vector3.FORWARD, Vector3.LEFT, Vector3.UP, [0, 1, 16, 2]],
	]:
		var face := Face.new()
		face.normal = way[0]
		var middle: Vector3 = way[0] * h + Vector3.UP * h.y
		var across: Vector3 = way[1] * h
		var up: Vector3 = way[2] * h
		face.points = [middle - across - up, middle + across - up, middle + across + up, middle - across + up]
		for side: int in way[3]:
			face.trims.append(block.has_trim() and side > 0 and not block.joined & side)
		faces.append(face)
	return faces


## The slope ends in a trim at the top, and so does the back.
static func _trim_ramp(face: Face, block: ArenaBlock) -> void:
	var top := block.size.y - 0.001
	var counts := block.has_trim() and (face.normal.y > 0.1 or face.normal.x > 0.9)
	for i in face.points.size():
		face.trims[i] = (counts and face.points[i].y > top
				and face.points[(i + 1) % face.points.size()].y > top)


## Begins with one face and turns its plane around each of its edges until it meets the next
## one.
static func _hull_faces(corners: PackedVector3Array) -> Array[Face]:
	var faces: Array[Face] = []
	var first := _first_plane(corners)
	if first.normal == Vector3.ZERO:
		return faces
	faces.append(_face_on(first, corners))
	var number := 0
	while number < faces.size():
		var rim := _rim(faces[number])
		var plane := Plane(faces[number].normal, rim[0])
		for i in rim.size():
			var beyond := _plane_beyond(rim[i], rim[(i + 1) % rim.size()], plane, corners)
			if beyond.normal == Vector3.ZERO:
				continue
			var next := _face_on(beyond, corners)
			var is_new := true
			for face in faces:
				if face.normal.dot(next.normal) > 0.999 and next.is_part_of(face):
					is_new = false
					break
			if is_new:
				faces.append(next)
		number += 1
	return faces


## The points of a face that are not in a dent of it or in the middle of one of its edges.
static func _rim(face: Face) -> PackedVector3Array:
	var right := face.points[0].direction_to(face.points[1])
	var up := face.normal.cross(right)
	var flat := PackedVector2Array()
	for point in face.points:
		flat.append(Vector2((point - face.points[0]).dot(right), (point - face.points[0]).dot(up)))
	var rim := PackedVector3Array()
	for at in Geometry2D.convex_hull(flat).slice(1):
		rim.append(face.points[0] + right * at.x + up * at.y)
	return rim


## Tries three corners after the other, until all others are on one side of them.
static func _first_plane(corners: PackedVector3Array) -> Plane:
	for i in corners.size():
		for j in range(i + 1, corners.size()):
			for k in range(j + 1, corners.size()):
				var normal := (corners[j] - corners[i]).cross(corners[k] - corners[i])
				if normal.length_squared() < 1e-8:
					continue
				var plane := Plane(normal.normalized(), corners[i])
				var above := 0
				var below := 0
				for corner in corners:
					var off := plane.distance_to(corner)
					above += int(off > 0.001)
					below += int(off < -0.001)
					if above and below:
						break
				if above == 0 and below > 0:
					return plane
				if below == 0 and above > 0:
					return -plane
	return Plane()


## The face on the other side of this edge of a face. The edge runs against the clock, seen
## from outside.
static func _plane_beyond(from: Vector3, to: Vector3, face: Plane, corners: PackedVector3Array) -> Plane:
	var beyond := Plane()
	for corner in corners:
		if face.distance_to(corner) > -0.002 or beyond.normal != Vector3.ZERO and beyond.distance_to(corner) < 0.001:
			continue
		var normal := (from - to).cross(corner - to)
		if normal.length_squared() > 1e-8:
			beyond = Plane(normal.normalized(), to)
	return beyond


## The corners on that plane, in order around their middle.
static func _face_on(plane: Plane, corners: PackedVector3Array) -> Face:
	var on := PackedVector3Array()
	var middle := Vector3.ZERO
	for corner in corners:
		if absf(plane.distance_to(corner)) < 0.002:
			on.append(corner)
			middle += corner
	middle /= on.size()
	var right := (on[0] - middle).normalized()
	var up := plane.normal.cross(right)
	var order := Array(on)
	order.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return (atan2((a - middle).dot(up), (a - middle).dot(right))
				< atan2((b - middle).dot(up), (b - middle).dot(right))))
	var face := Face.new()
	face.normal = plane.normal
	face.points = PackedVector3Array(order)
	face.trims.resize(on.size())
	return face


## Where something to walk on ends and it goes straight down.
static func _trim_hull(faces: Array[Face], joined: int) -> void:
	for face in faces:
		if face.normal.y < PlayerMover.WALKABLE:
			continue
		for i in face.points.size():
			var a := face.points[i]
			var b := face.points[(i + 1) % face.points.size()]
			for other in faces:
				if other == face or other.normal.y > 0.3:
					continue
				var n := other.points.size()
				for k in n:
					if a.distance_squared_to(other.points[(k + 1) % n]) + b.distance_squared_to(other.points[k]) < 1e-5:
						var is_open := not joined & _side_of(other.normal)
						face.trims[i] = is_open
						other.trims[k] = is_open


static func _side_of(normal: Vector3) -> int:
	if absf(normal.x) > absf(normal.z):
		return 1 if normal.x < 0.0 else 2
	return 4 if normal.z < 0.0 else 8


# --- Corners --------------------------------------------------------------


func _add_face(face: Face) -> void:
	var points := PackedVector3Array()
	for point in face.points:
		points.append(_place * point)
	var normal := (_place.basis * face.normal).normalized()
	var on := _find_axes(_block.pattern, _place.basis.x.normalized(), points, normal)
	var edges := _trimmed_edges(face, points, normal)
	if edges.is_empty():
		_add_part(points, normal, on, Plane(Vector3.ZERO, -NO_EDGE))
	# Every edge with a trim gets what is closest to it, so that two trims meet exactly and
	# one alone goes on to the very end of its edge.
	for edge in edges:
		var part := points
		for other in edges:
			if other != edge:
				part = _closer_to(edge, other, part)
		_add_part(part, normal, on, edge)


## Each as the plane that stands on it and looks into the face, which knows how far away a
## point is.
func _trimmed_edges(face: Face, points: PackedVector3Array, normal: Vector3) -> Array[Plane]:
	var edges: Array[Plane] = []
	for i in points.size():
		if face.trims[i]:
			var along := points[i].direction_to(points[(i + 1) % points.size()])
			edges.append(Plane(normal.cross(along).normalized(), points[i]))
	return edges


## What is left of a part of a face without everything that the other edge is closer to.
func _closer_to(edge: Plane, other: Plane, part: PackedVector3Array) -> PackedVector3Array:
	var left := PackedVector3Array()
	for i in part.size():
		var a := part[i]
		var b := part[(i + 1) % part.size()]
		var far_a := edge.distance_to(a) - other.distance_to(a)
		var far_b := edge.distance_to(b) - other.distance_to(b)
		if far_a <= 0.0:
			left.append(a)
		if far_a < 0.0 and far_b > 0.0 or far_a > 0.0 and far_b < 0.0:
			left.append(a.lerp(b, far_a / (far_a - far_b)))
	return left


func _add_part(points: PackedVector3Array, normal: Vector3, on: Axes, edge: Plane) -> void:
	for i in range(1, points.size() - 1):
		for point: Vector3 in [points[0], points[i + 1], points[i]]:
			_add_corner(point, normal, on, edge.distance_to(point))


## What the lines of a pattern run along on one face.
class Axes:
	var origin := Vector3.ZERO
	var along := Vector3.RIGHT
	var up := Vector3.UP
	var pattern := 0
	var spacing := 1.0
	var height := 0.0


## Boards and stripes lie along the block.
func _find_axes(pattern: Pattern, lengthwise: Vector3, points: PackedVector3Array, normal: Vector3) -> Axes:
	var on := Axes.new()
	var is_flat := absf(normal.y) > 0.99
	if pattern == Pattern.NONE or normal.y < -0.5:
		return on
	if pattern == Pattern.BEAMS and absf(normal.y) > 0.3 or pattern == Pattern.TILES and normal.y < 0.3:
		return on
	if pattern in [Pattern.BOARDS, Pattern.SLABS, Pattern.WAVES] and normal.y < 0.3:
		return on
	on.pattern = pattern
	on.spacing = SPACING[pattern]
	if is_flat:
		on.along = lengthwise if pattern in [Pattern.BOARDS, Pattern.STRIPES] else Vector3.RIGHT
		on.up = on.along.cross(Vector3.DOWN)
		return on
	on.along = Vector3.UP.cross(normal).normalized()
	on.up = normal.cross(on.along)
	if pattern == Pattern.BOARDS and absf(lengthwise.dot(on.along)) < 0.7:
		# Boards lie across the way up a bridge.
		on.along = on.up
	# From one end of the face to the other.
	var least := Vector2.INF
	var most := -Vector2.INF
	for point in points:
		var place := Vector2(point.dot(on.along), point.dot(on.up))
		least = least.min(place)
		most = most.max(place)
	on.origin = on.along * least.x + on.up * least.y
	on.height = most.y - least.y
	var width := most.x - least.x
	if pattern in [Pattern.BEAMS, Pattern.TILES, Pattern.STRIPES]:
		on.spacing = width / maxf(roundf(width / on.spacing), 1.0)
	return on


func _add_corner(at: Vector3, normal: Vector3, on: Axes, to_edge: float) -> void:
	var from := at - on.origin
	_points.append(at)
	_normals.append(normal)
	_colors.append(_color)
	_places.append(Vector2(from.dot(on.along), from.dot(on.up)))
	_edges.append(Vector2(to_edge, on.pattern))
	_accents.append_array(_accent)
	_measures.append(on.spacing)
	_measures.append(on.height)


func _add_pillar() -> void:
	var radius := minf(_block.size.x, _block.size.z) * 0.5
	var high := _block.size.y
	var plain := Axes.new()
	var up := _place.basis.y.normalized()
	var rim := NO_EDGE if not _block.has_trim() else 0.0
	var sides := maxi(ROUND, roundi(radius * ROUNDER))
	for i in sides:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / sides)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / sides)
		var na := _place.basis * a
		var nb := _place.basis * b
		var low_a := _place * (a * radius)
		var low_b := _place * (b * radius)
		var top_a := _place * (a * radius + Vector3.UP * high)
		var top_b := _place * (b * radius + Vector3.UP * high)
		var far := NO_EDGE if rim > 0.0 else high
		for corner: Array in [[low_a, na, far], [top_a, na, rim], [top_b, nb, rim],
				[low_a, na, far], [top_b, nb, rim], [low_b, nb, far]]:
			_add_corner(corner[0], corner[1], plain, corner[2])
		_add_corner(_place * (Vector3.UP * high), up, plain, NO_EDGE if rim > 0.0 else radius)
		_add_corner(top_b, up, plain, rim)
		_add_corner(top_a, up, plain, rim)
		_add_corner(_place.origin, -up, plain, NO_EDGE)
		_add_corner(low_a, -up, plain, NO_EDGE)
		_add_corner(low_b, -up, plain, NO_EDGE)
