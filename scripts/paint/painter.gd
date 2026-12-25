class_name Painter
extends RefCounted
## Paints on one model: with a brush, by filling, and with everything taken back again.

## How often you can take something back.
const STEPS := 60
## Paint also reaches around edges, but not through to the far side of a thin blade.
const SAME_WAY := -0.3
## Half of the thinnest line that you can draw, in texels.
const THINNEST := 0.75
## Filling never steps further than the thinnest line is wide, so it does not get across. On
## the side that a surface faces the most, it is never more than 1.42 to the next texel.
const NEXT_TO := THINNEST * 2.0
## Every place on a sheet fits into this many, see Painting.LARGEST.
const BITS := 10
const MOST := (1 << BITS) - 1

var sheet: PaintSheet
var painting: Painting
## Paints the other half of the model in the same way.
var is_mirrored := false

var _undo: Array[Array] = []
var _redo: Array[Array] = []


func _init(on: PaintSheet, with: Painting) -> void:
	sheet = on
	painting = with
	painting.fit(sheet)


## Where a line from the eye meets the model first: the number of the part, its side, the
## point and its normal. Empty if it misses.
func meet(from: Vector3, way: Vector3) -> Dictionary:
	var nearest := {}
	for i in sheet.parts.size():
		var found := sheet.parts[i].meet(from, way)
		if found and (nearest.is_empty() or from.distance_to(found.point) < from.distance_to(nearest.point)):
			nearest = found
			nearest.part = i
	return nearest


## To be called before something new, so that it can be taken back.
func remember() -> void:
	_undo.append([painting.colors.duplicate(), painting.texels.duplicate()])
	if _undo.size() > STEPS:
		_undo.pop_front()
	_redo.clear()


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func undo() -> void:
	_swap(_undo, _redo)


func redo() -> void:
	_swap(_redo, _undo)


## One round spot, as wide as the brush. Without a colour, it takes paint away.
func dab(point: Vector3, normal: Vector3, radius: float, color: Variant) -> void:
	var number := painting.number_of(color) if color is Color else 0
	_dab(point, normal, radius, number)
	if is_mirrored:
		_dab(_mirrored(point), _mirrored(normal), radius, number)


## Everything around there that has the same colour, as far as the part goes.
func fill(hit: Dictionary, color: Variant) -> void:
	var number := painting.number_of(color) if color is Color else 0
	_fill(hit, number)
	if is_mirrored:
		var normal := _mirrored(hit.normal)
		var opposite := meet(_mirrored(hit.point) + normal * 0.01, -normal)
		if opposite:
			_fill(opposite, number)


func fill_all(color: Variant) -> void:
	painting.texels.fill(painting.number_of(color) if color is Color else 0)


## Null where nothing is painted.
func color_at(hit: Dictionary) -> Variant:
	var part := sheet.parts[hit.part]
	return painting.color_of(painting.texels[_place(part, hit.side, _texel_at(part, hit.side, hit.point))])


func _swap(from: Array[Array], to: Array[Array]) -> void:
	if from.is_empty():
		return
	to.append([painting.colors.duplicate(), painting.texels.duplicate()])
	var before: Array = from.pop_back()
	painting.set_paint(before[0], before[1])


func _dab(point: Vector3, normal: Vector3, radius: float, number: int) -> void:
	for part in sheet.parts:
		var inside := part.place.affine_inverse() * point
		var reach := Vector3.ONE * radius / part.place.basis.get_scale().abs()
		if not AABB(part.box.position - reach, part.box.size + reach * 2.0).has_point(inside):
			continue
		for side in PaintSheet.SIDES:
			if part.facing(side).dot(normal) > SAME_WAY:
				_dab_side(part, side, point, radius, inside, reach, number)


func _dab_side(part: PaintSheet.Part, side: int, point: Vector3, radius: float, inside: Vector3, reach: Vector3,
		number: int) -> void:
	var along := part.axes(side)
	var across := part.area(side).size
	var first := Vector2i.ZERO
	var last := Vector2i.ZERO
	for i in 2:
		var texels := across[i] / part.box.size[along[i]]
		var middle := (inside[along[i]] - part.box.position[along[i]]) * texels
		first[i] = clampi(floori(middle - reach[along[i]] * texels), 0, across[i] - 1)
		last[i] = clampi(floori(middle + reach[along[i]] * texels), 0, across[i] - 1)
	var points := part.points(side)
	var most := radius * radius
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			if points[y * across.x + x].distance_squared_to(point) <= most:
				painting.texels[_place(part, side, Vector2i(x, y))] = number


## Goes from texel to texel, also around the edges onto the other sides. There are tens of
## thousands of them, so it looks everything up before, and a texel is only one number.
func _fill(hit: Dictionary, number: int) -> void:
	var part := sheet.parts[hit.part]
	var start := _texel_at(part, hit.side, hit.point)
	var old := painting.texels[_place(part, hit.side, start)]
	if old == number:
		return
	var points: Array[PackedVector3Array] = []
	var across: Array[Vector2i] = []
	var along: Array[Vector2i] = []
	var corners: Array[int] = []
	for side in PaintSheet.SIDES:
		points.append(part.points(side))
		across.append(part.area(side).size)
		along.append(part.axes(side))
		corners.append(_place(part, side, Vector2i.ZERO))
	var inward := part.place.affine_inverse()
	var close := (part.widest_texel() * NEXT_TO) ** 2
	var texels := painting.texels
	texels[_place(part, hit.side, start)] = number
	var edge := PackedInt32Array([_packed(start.x, start.y, hit.side)])
	while edge:
		var beyond := PackedInt32Array()
		for at in edge:
			var x := at & MOST
			var y := at >> BITS & MOST
			var side := at >> BITS * 2
			var area := across[side]
			var point := points[side][y * area.x + x]
			var beside := PackedInt32Array()
			if x > 0:
				beside.append(at - 1)
			if x < area.x - 1:
				beside.append(at + 1)
			if y > 0:
				beside.append(at - (1 << BITS))
			if y < area.y - 1:
				beside.append(at + (1 << BITS))
			var share := (inward * point - part.box.position) / part.box.size
			for other in PaintSheet.SIDES:
				if other / 2 != side / 2:
					var room := across[other]
					var axes := along[other]
					beside.append(_packed(clampi(int(share[axes.x] * room.x), 0, room.x - 1),
							clampi(int(share[axes.y] * room.y), 0, room.y - 1), other))
			for next in beside:
				var other := next >> BITS * 2
				var place := corners[other] + (next >> BITS & MOST) * sheet.size.x + (next & MOST)
				if texels[place] == old and points[other][(next >> BITS & MOST) * across[other].x + (next & MOST)]\
						.distance_squared_to(point) < close:
					texels[place] = number
					beyond.append(next)
		edge = beyond
	painting.texels = texels


## A texel of a side as one number.
static func _packed(x: int, y: int, side: int) -> int:
	return side << BITS * 2 | y << BITS | x


## The texel of a side that is closest to a point of the model.
func _texel_at(part: PaintSheet.Part, side: int, point: Vector3) -> Vector2i:
	var share := (part.place.affine_inverse() * point - part.box.position) / part.box.size
	var along := part.axes(side)
	var across := part.area(side).size
	return Vector2i(Vector2(share[along.x], share[along.y]) * Vector2(across)).clamp(Vector2i.ZERO, across - Vector2i.ONE)


func _place(part: PaintSheet.Part, side: int, texel: Vector2i) -> int:
	var corner := part.area(side).position
	return (corner.y + texel.y) * sheet.size.x + corner.x + texel.x


static func _mirrored(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z)
