class_name PaintSheet
extends RefCounted
## The sheet that the paint of one model is on, and how the parts of the model lie on it,
## like on a cut-out sheet for a paper model.
##
## Each part is looked at along its own three axes, from both ends. That makes six sides,
## and each of them has a place on the sheet. A point of the surface belongs to the side it
## faces the most. For every pixel, paint.gdshaderinc looks up the texel in the same way.

## About how many texels a model gets. With more of them you could draw finer lines, but
## there would be more to send to friends.
const TEXELS := 90000.0
const SIDES := 6
## Two parts do not touch each other on the sheet.
const GAP := 1
## Numbers that differ by less are meant to be the same.
const EXACT := 0.0001
## The engine's test of rays against triangles overlooks those smaller than a few square
## millimetres. So everything is that much larger for it.
const LARGER := 1000.0
## What is drawn with one of these can be painted.
const SHADERS := [
	preload("res://scripts/player/player_body.gdshader"), preload("res://scripts/guns/gun_model.gdshader"),
]

## Sheets of the models that somebody has painted, by the files they are in.
static var _known: Dictionary[String, PaintSheet] = {}

var parts: Array[Part] = []
var size := Vector2i.ZERO
## About how long and wide a texel is on the model, in metres.
var texel := 0.0


## The place of a part on the sheet.
class Spot:
	## Where it begins.
	var corner := Vector2i.ZERO
	## Texels along each axis of the part.
	var count := Vector3i.ONE:
		set(value):
			count = value
			long = value.max_axis_index()
	## The axis with the most of them.
	var long := 0

	## Four sides lie below each other along the longest axis. The two ends stand beside them.
	func size() -> Vector2i:
		return Vector2i(count[long] + count[_second()], 2 * (count[_second()] + count[_third()]))

	## The axes that run across and down a side.
	func axes(side: int) -> Vector2i:
		var facing := side / 2
		if facing == long:
			return Vector2i(_second(), _third())
		return Vector2i(long, _second() if facing == _third() else _third())

	## Where a side is.
	func area(side: int) -> Rect2i:
		var facing := side / 2
		var along := axes(side)
		var at := Rect2i(corner, Vector2i(count[along.x], count[along.y]))
		if facing == long:
			at.position.x += count[long]
		elif facing == _second():
			at.position.y += 2 * count[_second()]
		at.position.y += side % 2 * at.size.y
		return at

	func _second() -> int:
		return (long + 1) % 3

	func _third() -> int:
		return (long + 2) % 3


## One shape of the model.
class Part extends Spot:
	var title := ""
	var mesh: Mesh
	## The space it takes up, seen from itself.
	var box: AABB
	## From itself into the model.
	var place: Transform3D

	var _shape: TriangleMesh
	var _points: Array[PackedVector3Array] = []

	func _init(instance: MeshInstance3D, model: Node3D) -> void:
		title = String(model.get_path_to(instance))
		mesh = instance.mesh
		box = mesh.get_aabb()
		# A flat shape would leave nothing to divide by.
		box.size = box.size.max(Vector3.ONE * EXACT)
		var node: Node3D = instance
		while node != model:
			place = node.transform * place
			node = node.get_parent()
		_points.resize(SIDES)

	## Metres along each axis.
	func extent() -> Vector3:
		return (box.size * place.basis.get_scale().abs()).snappedf(EXACT)

	## How much there is to paint, in square metres.
	func surface() -> float:
		if mesh is PrimitiveMesh:
			var metres := extent()
			return 2.0 * (metres.x * metres.y + metres.y * metres.z + metres.z * metres.x)
		# Much of the space around a curved blade is empty, and that would make its sheet very
		# large. So it counts four times, and gets a quarter of the texels.
		var corners := mesh.get_faces()
		var all := 0.0
		for i in range(0, corners.size(), 3):
			all += (corners[i + 1] - corners[i]).cross(corners[i + 2] - corners[i]).length() * 0.5
		return 4.0 * all * absf(place.basis.determinant()) ** (2.0 / 3.0)

	## Small parts do not come out even, so their texels are a little longer or shorter.
	func widest_texel() -> float:
		var widths := extent() / Vector3(count)
		return widths[widths.max_axis_index()]

	## Tells the shader where the paint for this shape is.
	func show_on(instance: MeshInstance3D) -> void:
		show_piece_on(instance, box)

	## The same for a shape that shows this space of the part.
	func show_piece_on(instance: MeshInstance3D, space: AABB) -> void:
		instance.set_instance_shader_parameter(&"paint_from", space.position)
		instance.set_instance_shader_parameter(&"paint_size", Vector4(space.size.x, space.size.y, space.size.z, long))
		instance.set_instance_shader_parameter(&"paint_count", Vector3(count))
		instance.set_instance_shader_parameter(&"paint_corner", Vector2(corner))

	## Which way a side faces, seen from the model.
	func facing(side: int) -> Vector3:
		return (place.basis * _outward(side)).normalized()

	## Where the middle of each texel of a side is on the model, row by row. Vector3.INF
	## where the part has nothing.
	func points(side: int) -> PackedVector3Array:
		if _points[side].is_empty():
			_points[side] = _find_points(side)
		return _points[side]

	## Where a line, seen from the model, meets the part first: its side, the point and its
	## normal. Empty if it misses.
	func meet(from: Vector3, way: Vector3) -> Dictionary:
		var inward := place.affine_inverse()
		var found := _solid().intersect_ray(inward * from * LARGER, inward.basis * way)
		if found.is_empty():
			return {}
		var normal: Vector3 = found.normal
		return {side = PaintSheet.side_of(normal), point = place * (found.position / LARGER as Vector3),
				normal = (place.basis.inverse().transposed() * normal).normalized()}

	func _solid() -> TriangleMesh:
		if _shape == null:
			_shape = TriangleMesh.new()
			_shape.create_from_faces(Transform3D(Basis.from_scale(Vector3.ONE * LARGER)) * mesh.get_faces())
		return _shape

	func _outward(side: int) -> Vector3:
		var way := Vector3.ZERO
		way[side / 2] = -1.0 if side % 2 else 1.0
		return way

	func _find_points(side: int) -> PackedVector3Array:
		var along := axes(side)
		var spot := area(side)
		var way := -_outward(side)
		var found := PackedVector3Array()
		var step := Vector3.ZERO
		step[along.x] = box.size[along.x] / spot.size.x
		var down := Vector3.ZERO
		down[along.y] = box.size[along.y] / spot.size.y
		# From just outside of it all the way through.
		var start := box.position - way * box.size[side / 2] * 0.01 + (step + down) * 0.5
		if side % 2 == 0:
			start[side / 2] += box.size[side / 2]
		for y in spot.size.y:
			for x in spot.size.x:
				var hit := _solid().intersect_ray((start + step * x + down * y) * LARGER, way)
				found.append(place * (hit.position / LARGER as Vector3) if hit else Vector3.INF)
		return _with_rims(found, spot.size, place.basis * step, place.basis * down)

	## Texels that a part covers only in part, so not in their middle, lie beside one that
	## it does cover there. Without them, the outline of a blade would stay bare.
	func _with_rims(found: PackedVector3Array, across: Vector2i, step: Vector3, down: Vector3) -> PackedVector3Array:
		var all := found.duplicate()
		for y in across.y:
			for x in across.x:
				if found[y * across.x + x].is_finite():
					continue
				for beside: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var there := Vector2i(x, y) + beside
					if Rect2i(Vector2i.ZERO, across).has_point(there) and found[there.y * across.x + there.x].is_finite():
						all[y * across.x + x] = found[there.y * across.x + there.x] - step * beside.x - down * beside.y
						break
		return all


## Of a model the way it is right now.
func _init(model: Node3D) -> void:
	for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if _can_be_painted(instance, model):
			parts.append(Part.new(instance, model))
	_count_texels()
	_lay_out()


## The sheet of the model in that file.
static func of(file: String) -> PaintSheet:
	if not _known.has(file):
		var fresh: Node3D = load(file).instantiate()
		_known[file] = PaintSheet.new(fresh)
		fresh.free()
	return _known[file]


## Which of its six sides a surface with this normal belongs to, seen from the part: two for
## each axis, the one that faces along it first.
static func side_of(normal: Vector3) -> int:
	var axis := normal.abs().max_axis_index()
	return axis * 2 + int(normal[axis] < 0.0)


## The space the model takes up.
func extent() -> AABB:
	var all := parts[0].place * parts[0].box
	for part in parts:
		all = all.merge(part.place * part.box)
	return all


## The names of all parts, where they begin and how many texels they have. A painting takes
## this along, so it still fits when a later version changes the model.
func plan() -> Dictionary:
	var all := {}
	for part in parts:
		all[part.title] = [part.corner, part.count]
	return all


## Shows the same paint on another shape with the same material: on all of the first one, or
## on a piece whose middle was that far from the middle of the whole.
static func copy_place(from: MeshInstance3D, to: MeshInstance3D, middle := Vector3.ZERO) -> void:
	for value: StringName in [&"paint_size", &"paint_count", &"paint_corner"]:
		to.set_instance_shader_parameter(value, from.get_instance_shader_parameter(value))
	var start: Variant = from.get_instance_shader_parameter(&"paint_from")
	to.set_instance_shader_parameter(&"paint_from", start - middle if start else null)


## Neither what flies through the air nor what lights up.
static func _can_be_painted(instance: MeshInstance3D, model: Node3D) -> bool:
	if not instance.mesh or instance.mesh is ImmediateMesh:
		return false
	var node: Node3D = instance
	while node != model:
		if not node.visible:
			return false
		node = node.get_parent()
	var material := instance.material_override as ShaderMaterial
	return material and material.shader in SHADERS


## The same number for each square metre.
func _count_texels() -> void:
	var metres := 0.0
	for part in parts:
		metres += part.surface()
	texel = sqrt(snappedf(metres, EXACT * EXACT) / TEXELS)
	for part in parts:
		part.count = Vector3i((part.extent() / texel).round()).max(Vector3i.ONE)


## In rows, the tallest ones first.
func _lay_out() -> void:
	var order := range(parts.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var heights := Vector2i(parts[a].size().y, parts[b].size().y)
		return heights.x > heights.y or (heights.x == heights.y and a < b))
	var width := ceili(sqrt(TEXELS) * 1.2)
	for part in parts:
		width = maxi(width, part.size().x)
	var at := Vector2i.ZERO
	var row := 0
	for i: int in order:
		var needs := parts[i].size()
		if at.x + needs.x > width:
			at = Vector2i(0, at.y + row + GAP)
			row = 0
		parts[i].corner = at
		at.x += needs.x + GAP
		row = maxi(row, needs.y)
	size = Vector2i(width, at.y + row)
