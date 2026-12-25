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
## On the side that a surface faces the most, the next texel is never more than 1.42 texels
## away. So paint that you fill in reaches it, but does not get across a line.
const NEXT_TO := 1.5
## Where a surface bends from one side to another, both of them know it. This is how much it
## has to face a side for that, compared to the one it faces the most.
const KNOWN := 0.5
## Which way paint flows from a texel to those beside it when you fill.
const RIGHT := 1
const LEFT := 2
const DOWN := 4
const UP := 8
const ALL_WAYS := RIGHT | LEFT | DOWN | UP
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
## The names of all parts, where they begin and how many texels they have. A painting takes
## this along, so it still fits when a later version changes the model.
var plan := {}
## The ways that paint flows from every texel.
var ways := PackedByteArray()
## Around an edge, it follows links to other places on the sheet: the first one of every
## texel, or 0. In links, each has the place it leads to, and then the next one of the texel.
var first_links := PackedInt32Array()
var links := PackedInt32Array()

var _task := -1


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
	var _facing: Array[PackedByteArray] = []
	## Somebody may paint here while the rest is still being prepared.
	var _lock := Mutex.new()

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
		_facing.resize(SIDES)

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
		_lock.lock()
		if _points[side].is_empty():
			_find_points(side)
		_lock.unlock()
		return _points[side]

	## Which sides know the surface there: a bit for each of them.
	func facing_of(side: int) -> PackedByteArray:
		points(side)
		return _facing[side]

	## Where a line, seen from the model, meets the part first: its side, the point and its
	## normal. Empty if it misses.
	func meet(from: Vector3, way: Vector3) -> Dictionary:
		var inward := place.affine_inverse()
		var found := solid().intersect_ray(inward * from * LARGER, inward.basis * way)
		if found.is_empty():
			return {}
		var normal: Vector3 = found.normal
		return {side = PaintSheet.side_of(normal), point = place * (found.position / LARGER as Vector3),
				normal = (place.basis.inverse().transposed() * normal).normalized()}

	## What rays can meet.
	func solid() -> TriangleMesh:
		if _shape == null:
			_shape = TriangleMesh.new()
			_shape.create_from_faces(Transform3D(Basis.from_scale(Vector3.ONE * LARGER)) * mesh.get_faces())
		return _shape

	func _outward(side: int) -> Vector3:
		var way := Vector3.ZERO
		way[side / 2] = -1.0 if side % 2 else 1.0
		return way

	func _find_points(side: int) -> void:
		var along := axes(side)
		var spot := area(side)
		var way := -_outward(side)
		var found := PackedVector3Array()
		var facing := PackedByteArray()
		var normal := Vector3.ZERO
		var known := 0
		var step := Vector3.ZERO
		step[along.x] = box.size[along.x] / spot.size.x
		var down := Vector3.ZERO
		down[along.y] = box.size[along.y] / spot.size.y
		# From just outside of it all the way through.
		var shape := solid()
		var start := box.position - way * box.size[side / 2] * 0.01 + (step + down) * 0.5
		if side % 2 == 0:
			start[side / 2] += box.size[side / 2]
		for y in spot.size.y:
			for x in spot.size.x:
				var hit := shape.intersect_ray((start + step * x + down * y) * LARGER, way)
				if hit.is_empty():
					found.append(Vector3.INF)
					facing.append(0)
					continue
				found.append(place * (hit.position / LARGER as Vector3))
				# Most of them have the same one as the last.
				if hit.normal != normal:
					normal = hit.normal
					known = _known_to(normal)
				facing.append(known)
		_facing[side] = facing
		_points[side] = _with_rims(found, facing, spot.size, place.basis * step, place.basis * down)

	## The sides that know a surface with this normal.
	func _known_to(normal: Vector3) -> int:
		var least := normal.abs()[normal.abs().max_axis_index()] * KNOWN
		var sides := 0
		for axis in 3:
			if absf(normal[axis]) >= least:
				sides |= 1 << axis * 2 + int(normal[axis] < 0.0)
		return sides

	## Texels that a part covers only in part, so not in their middle, lie beside one that
	## it does cover there. Without them, the outline of a blade would stay bare.
	func _with_rims(found: PackedVector3Array, facing: PackedByteArray, across: Vector2i, step: Vector3,
			down: Vector3) -> PackedVector3Array:
		var all := found.duplicate()
		for y in across.y:
			for x in across.x:
				if found[y * across.x + x].is_finite():
					continue
				for beside: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var there := Vector2i(x, y) + beside
					if Rect2i(Vector2i.ZERO, across).has_point(there) and found[there.y * across.x + there.x].is_finite():
						all[y * across.x + x] = found[there.y * across.x + there.x] - step * beside.x - down * beside.y
						facing[y * across.x + x] = facing[there.y * across.x + there.x]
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


## The same sheet for a model whose parts have moved since then, as on the table of the
## Paint page. Every part keeps its place, so the paint fits both.
func for_model(model: Node3D) -> PaintSheet:
	var same := PaintSheet.new(model)
	for part in same.parts:
		part.corner = plan[part.title][0]
		part.count = plan[part.title][1]
	same.size = size
	same.plan = plan
	return same


## Works out what painting needs to know while nobody is painting yet. Most of that is to
## find out where on the model each texel is.
func prepare() -> void:
	for part in parts:
		part.solid()
	# In this form the task holds on to the sheet.
	_task = WorkerThreadPool.add_task(func() -> void: _find_ways())


## The ways that paint flows are known after this.
func know_ways() -> void:
	stop_preparing()
	if ways.is_empty():
		_find_ways()


## Waits until it is done. Whoever has called for it has to do this at some point.
func stop_preparing() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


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
		plan[parts[i].title] = [parts[i].corner, parts[i].count]
	size = Vector2i(width, at.y + row)


## There are tens of thousands of texels, so this takes longer than a picture may.
func _find_ways() -> void:
	ways.resize(size.x * size.y)
	first_links.resize(ways.size())
	links = [0, 0]
	for part in parts:
		var close := (part.widest_texel() * NEXT_TO) ** 2
		for side in SIDES:
			_join_beside(part, side, close)
		for side in SIDES:
			_join_around(part, side, close)


## Paint flows both ways between two texels beside each other, if this side knows both. If
## it knows only one of them, paint gets to the other one and no further.
func _join_beside(part: Part, side: int, close: float) -> void:
	var spot := part.area(side)
	var points := part.points(side)
	var facing := part.facing_of(side)
	var known := 1 << side
	for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		var on := RIGHT if step.x else DOWN
		var next := step.x + step.y * spot.size.x
		var next_place := step.x + step.y * size.x
		for y in spot.size.y - step.y:
			var i := y * spot.size.x
			var place := (spot.position.y + y) * size.x + spot.position.x
			for x in spot.size.x - step.x:
				if points[i].distance_squared_to(points[i + next]) < close:
					if facing[i] & facing[i + next] & known:
						ways[place] |= on
						ways[place + next_place] |= on << 1
					elif facing[i] & known:
						_link(place, place + next_place)
					elif facing[i + next] & known:
						_link(place + next_place, place)
				i += 1
				place += 1


## Where a surface goes on for another side: there it bends, or this side does not know the
## texel beside it.
func _join_around(part: Part, side: int, close: float) -> void:
	var spot := part.area(side)
	var points := part.points(side)
	var facing := part.facing_of(side)
	var along := part.axes(side)
	var known := 1 << side
	var inward := part.place.affine_inverse()
	var spots: Array[Rect2i] = []
	var axes: Array[Vector2i] = []
	var all_points: Array[PackedVector3Array] = []
	for other in SIDES:
		spots.append(part.area(other))
		axes.append(part.axes(other))
		all_points.append(part.points(other))
	for y in spot.size.y:
		var i := y * spot.size.x - 1
		var place := (spot.position.y + y) * size.x + spot.position.x - 1
		for x in spot.size.x:
			i += 1
			place += 1
			if not facing[i] & known or (facing[i] == known and ways[place] == ALL_WAYS):
				continue
			var others := facing[i] & ~known
			if ways[place] & (RIGHT | LEFT) != RIGHT | LEFT:
				others |= 3 << along.x * 2 | 1 << (side ^ 1)
			if ways[place] & (DOWN | UP) != DOWN | UP:
				others |= 3 << along.y * 2 | 1 << (side ^ 1)
			var share := (inward * points[i] - part.box.position) / part.box.size
			for other in SIDES:
				if others >> other & 1:
					var room := spots[other].size
					var at := Vector2i(Vector2(share[axes[other].x], share[axes[other].y]) * Vector2(room))\
							.clamp(Vector2i.ZERO, room - Vector2i.ONE)
					if all_points[other][at.y * room.x + at.x].distance_squared_to(points[i]) < close:
						at += spots[other].position
						_link(place, at.y * size.x + at.x)
						_link(at.y * size.x + at.x, place)


func _link(from: int, to: int) -> void:
	links.append(to)
	links.append(first_links[from])
	first_links[from] = links.size() - 2
