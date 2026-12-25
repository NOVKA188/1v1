class_name Painter
extends RefCounted
## Paints on one model: with a brush, by filling, and with everything taken back again.

## How often you can take something back.
const STEPS := 60
## Paint also reaches around edges, but not through to the far side of a thin blade.
const SAME_WAY := -0.3
## Half of the thinnest line that you can draw, in texels. What you fill in does not get
## across.
const THINNEST := PaintSheet.NEXT_TO * 0.5

var sheet: PaintSheet
var painting: Painting
## Paints the other side of the model in the same way.
var is_mirrored := false
## What lies between its two sides.
var mirror := Plane(Vector3.RIGHT, 0.0)

var _undo: Array[Array] = []
var _redo: Array[Array] = []
## How it looked before what you are doing right now. Empty while you do nothing.
var _before: Array = []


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


## What comes now, up to finish(), is one step that can be taken back: a whole stroke for
## example.
func begin() -> void:
	_before = _look()


## If nothing has changed, there is nothing to take back.
func finish() -> void:
	if painting.texels != _before[1]:
		_undo.append(_before)
		if _undo.size() > STEPS:
			_undo.pop_front()
		_redo.clear()
	_before = []


func can_undo() -> bool:
	return not _undo.is_empty() and _before.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty() and _before.is_empty()


func undo() -> void:
	_swap(_undo, _redo)


func redo() -> void:
	_swap(_redo, _undo)


## One round spot, as wide as the brush. Without a colour, it takes paint away.
func dab(point: Vector3, normal: Vector3, radius: float, color: Variant) -> void:
	var number := painting.number_of(color) if color is Color else 0
	_dab(point, normal, radius, number)
	if is_mirrored:
		_dab(_mirrored(point), _turned(normal), radius, number)


## Everything around there that has the same colour, as far as the part goes.
func fill(hit: Dictionary, color: Variant) -> void:
	var number := painting.number_of(color) if color is Color else 0
	_fill(hit, number)
	if is_mirrored:
		var normal := _turned(hit.normal)
		var opposite := meet(_mirrored(hit.point) + normal * 0.01, -normal)
		if opposite:
			_fill(opposite, number)


func fill_all(color: Variant) -> void:
	painting.texels.fill(painting.number_of(color) if color is Color else 0)


## Null where nothing is painted.
func color_at(hit: Dictionary) -> Variant:
	var part := sheet.parts[hit.part]
	return painting.color_of(painting.texels[_place(part, hit.side, _texel_at(part, hit.side, hit.point))])


func _look() -> Array:
	return [painting.colors.duplicate(), painting.texels.duplicate()]


func _swap(from: Array[Array], to: Array[Array]) -> void:
	if from.is_empty():
		return
	to.append(_look())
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
## thousands of them, and still you should see it at once.
func _fill(hit: Dictionary, number: int) -> void:
	sheet.know_ways()
	var part := sheet.parts[hit.part]
	var old := painting.texels[_place(part, hit.side, _texel_at(part, hit.side, hit.point))]
	if old == number:
		return
	var texels := painting.texels
	var edge := PackedInt32Array()
	for place in _places_of(part, hit):
		if texels[place] == old:
			texels[place] = number
			edge.append(place)
	var ways := sheet.ways
	var first_links := sheet.first_links
	var links := sheet.links
	var width := sheet.size.x
	while edge:
		var beyond := PackedInt32Array()
		for at in edge:
			var way := ways[at]
			if way & PaintSheet.RIGHT and texels[at + 1] == old:
				texels[at + 1] = number
				beyond.append(at + 1)
			if way & PaintSheet.LEFT and texels[at - 1] == old:
				texels[at - 1] = number
				beyond.append(at - 1)
			if way & PaintSheet.DOWN and texels[at + width] == old:
				texels[at + width] = number
				beyond.append(at + width)
			if way & PaintSheet.UP and texels[at - width] == old:
				texels[at - width] = number
				beyond.append(at - width)
			var link := first_links[at]
			while link:
				var place := links[link]
				if texels[place] == old:
					texels[place] = number
					beyond.append(place)
				link = links[link + 1]
		edge = beyond
	painting.texels = texels


## The texels of all sides that show the point that was hit.
func _places_of(part: PaintSheet.Part, hit: Dictionary) -> PackedInt32Array:
	var close := (part.widest_texel() * PaintSheet.NEXT_TO) ** 2
	var places := PackedInt32Array([_place(part, hit.side, _texel_at(part, hit.side, hit.point))])
	for side in PaintSheet.SIDES:
		var texel := _texel_at(part, side, hit.point)
		if part.points(side)[texel.y * part.area(side).size.x + texel.x].distance_squared_to(hit.point) < close:
			places.append(_place(part, side, texel))
	return places


## The texel of a side that is closest to a point of the model.
func _texel_at(part: PaintSheet.Part, side: int, point: Vector3) -> Vector2i:
	var share := (part.place.affine_inverse() * point - part.box.position) / part.box.size
	var along := part.axes(side)
	var across := part.area(side).size
	return Vector2i(Vector2(share[along.x], share[along.y]) * Vector2(across)).clamp(Vector2i.ZERO, across - Vector2i.ONE)


func _place(part: PaintSheet.Part, side: int, texel: Vector2i) -> int:
	var corner := part.area(side).position
	return (corner.y + texel.y) * sheet.size.x + corner.x + texel.x


## A point on the other side.
func _mirrored(point: Vector3) -> Vector3:
	return point - mirror.normal * mirror.distance_to(point) * 2.0


## The same for the way that something faces.
func _turned(way: Vector3) -> Vector3:
	return way.bounce(mirror.normal)
