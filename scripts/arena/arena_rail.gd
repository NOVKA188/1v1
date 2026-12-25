@tool
class_name ArenaRail
extends Node3D
## A pipe to ride on, like the track of a roller coaster. Whoever comes onto it through the
## air goes along it by themselves, until they jump off, let go or get to its end.
##
## It carries nobody else: nothing bumps into it, and shots pass through. PlayerMover looks
## for it.

const GROUP := &"rails"
## Metres between two places that are worked out once, more or less.
const STEP := 0.5
const PIPE := 0.13
## Two thin pipes run below it, this far to the side and down, and bars hold them together.
const BELOW := Vector2(0.32, 0.5)
const THIN := 0.05
const BARS_EVERY := 3

## What it goes through, one after the other. It bends gently between them.
@export var corners := PackedVector3Array():
	set(value):
		corners = value
		_rebuild()
## The last corner leads back to the first one.
@export var is_loop := false:
	set(value):
		is_loop = value
		_rebuild()
@export var color := Color("ffcf33"):
	set(value):
		color = value
		_rebuild()
@export var frame_color := Color("f4f1ea"):
	set(value):
		frame_color = value
		_rebuild()

static var _by_space := {}

## In metres.
var length := 0.0

var _curve := Curve3D.new()
var _step := STEP
## Where it is and which way it goes, every so many metres. Out in the world, not in here.
var _places := PackedVector3Array()
var _ways := PackedVector3Array()
var _box := AABB()
var _look: MeshInstance3D


## All rails of an arena, for whoever moves around in it. New ones show up in the same list.
static func in_space(space: RID) -> Array[ArenaRail]:
	if not _by_space.has(space):
		var none: Array[ArenaRail] = []
		_by_space[space] = none
	return _by_space[space]


func _enter_tree() -> void:
	in_space(get_world_3d().space).append(self)


func _exit_tree() -> void:
	in_space(get_world_3d().space).erase(self)


func _ready() -> void:
	add_to_group(GROUP)
	_look = MeshInstance3D.new()
	add_child(_look, false, Node.INTERNAL_MODE_BACK)
	_rebuild()


## Whether it is worth asking where it is nearest, for somebody who is caught that far away.
func may_catch(at: Vector3, reach: float) -> bool:
	return _box.grow(reach).has_point(at)


## How far along the place is that is nearest to this one.
func nearest(at: Vector3) -> float:
	return _curve.get_closest_offset(to_local(at))


## A loop goes on where it began. Everything else is over at its ends.
func along(metres: float) -> float:
	return fposmod(metres, length) if is_loop else clampf(metres, 0.0, length)


func has_end_before(metres: float) -> bool:
	return not is_loop and (metres < 0.0 or metres > length)


func place(metres: float) -> Vector3:
	return _between(_places, metres)


## Which way it goes there, from its first corner to the last.
func way(metres: float) -> Vector3:
	return _between(_ways, metres).normalized()


func _between(list: PackedVector3Array, metres: float) -> Vector3:
	var at := along(metres) / _step
	var before := mini(int(at), list.size() - 2)
	return list[before].lerp(list[before + 1], at - before)


func _rebuild() -> void:
	if _look == null or corners.size() < 2:
		return
	_bend()
	length = _curve.get_baked_length()
	var pieces := maxi(roundi(length / STEP), 2)
	_step = length / pieces
	_places.clear()
	_ways.clear()
	for i in pieces + 1:
		_places.append(to_global(_curve.sample_baked(i * _step, true)))
	for i in pieces + 1:
		var before := _places[pieces - 1 if is_loop and i == 0 else maxi(i - 1, 0)]
		var after := _places[1 if is_loop and i == pieces else mini(i + 1, pieces)]
		_ways.append(before.direction_to(after))
	_box = AABB(_places[0], Vector3.ZERO)
	for at in _places:
		_box = _box.expand(at)
	_look.mesh = _build()


## Lets it go through each corner the way that leads from the one before to the one after.
func _bend() -> void:
	_curve.clear_points()
	_curve.bake_interval = STEP
	var count := corners.size()
	for i in count + int(is_loop):
		var at := corners[i % count]
		var before := corners[posmod(i - 1, count)] if is_loop or i > 0 else at
		var after := corners[(i + 1) % count] if is_loop or i < count - 1 else at
		var heading := before.direction_to(after)
		_curve.add_point(at, -heading * at.distance_to(before) / 3.0, heading * at.distance_to(after) / 3.0)


# --- Looks ----------------------------------------------------------------


func _build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var pipe := SurfaceTool.new()
	pipe.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_pipe(pipe, Vector2(0.0, -PIPE), PIPE, 10, 2)
	pipe.set_material(_material(color, 0.55))
	pipe.commit(mesh)
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		_add_pipe(frame, Vector2(side * BELOW.x, -BELOW.y), THIN, 5, 2)
	for i in range(0, _places.size() - 1, BARS_EVERY):
		var top := Vector2(0.0, -PIPE)
		var left := Vector2(-BELOW.x, -BELOW.y)
		var right := Vector2(BELOW.x, -BELOW.y)
		for bar: Array in [[top, left], [top, right], [left, right]]:
			_add_bar(frame, _beside(i, bar[0]), _beside(i, bar[1]))
	frame.set_material(_material(frame_color, 0.0))
	frame.commit(mesh)
	return mesh


func _material(tint: Color, glow: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.6
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = tint
		material.emission_energy_multiplier = glow
	return material


## A place next to the middle of the pipe: so far to its right, and up.
func _beside(number: int, off: Vector2) -> Vector3:
	var right := _ways[number].cross(Vector3.UP).normalized()
	var up := right.cross(_ways[number])
	return to_local(_places[number] + right * off.x + up * off.y)


func _add_pipe(tool: SurfaceTool, off: Vector2, radius: float, sides: int, every: int) -> void:
	var rings: Array[PackedVector3Array] = []
	var last := _places.size() - 1
	for i in range(0, last + every, every):
		var ring := PackedVector3Array()
		for side in sides:
			ring.append(_beside(mini(i, last), off + Vector2.from_angle(TAU * side / sides) * radius))
		rings.append(ring)
	for i in rings.size() - 1:
		var middle := Vector3.ZERO
		var next := Vector3.ZERO
		for side in sides:
			middle += rings[i][side] / sides
			next += rings[i + 1][side] / sides
		for side in sides:
			var other := (side + 1) % sides
			for corner: Array in [[rings[i], side, middle], [rings[i], other, middle], [rings[i + 1], other, next],
					[rings[i], side, middle], [rings[i + 1], other, next], [rings[i + 1], side, next]]:
				var at: Vector3 = corner[0][corner[1]]
				tool.set_normal((at - corner[2]).normalized())
				tool.add_vertex(at)
	if not is_loop:
		_add_cap(tool, rings[0], rings[0][0].direction_to(rings[1][0]) * -1.0)
		_add_cap(tool, rings[-1], rings[-2][0].direction_to(rings[-1][0]))


func _add_cap(tool: SurfaceTool, ring: PackedVector3Array, normal: Vector3) -> void:
	for side in range(1, ring.size() - 1):
		var corners_of := [ring[0], ring[side], ring[side + 1]]
		if (corners_of[1] - corners_of[0]).cross(corners_of[2] - corners_of[0]).dot(normal) > 0.0:
			corners_of.reverse()
		for at: Vector3 in corners_of:
			tool.set_normal(normal)
			tool.add_vertex(at)


## A thin bar with three sides.
func _add_bar(tool: SurfaceTool, from: Vector3, to: Vector3) -> void:
	var way_there := from.direction_to(to)
	var right := way_there.cross(Vector3.RIGHT if absf(way_there.x) < 0.7 else Vector3.UP).normalized()
	var up := right.cross(way_there)
	for side in 3:
		var a := (right * cos(TAU * side / 3.0) + up * sin(TAU * side / 3.0)) * THIN * 0.7
		var b := (right * cos(TAU * (side + 1) / 3.0) + up * sin(TAU * (side + 1) / 3.0)) * THIN * 0.7
		tool.set_normal((a + b).normalized())
		for at: Vector3 in [from + a, to + b, from + b, from + a, to + a, to + b]:
			tool.add_vertex(at)
