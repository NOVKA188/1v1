extends "res://tools/shaper.gd"
## Shapes the butterfly knife from a few numbers and saves its parts, one for each colour.
## Run it after changing a number here:
##   godot --headless --path . -s tools/write_butterfly_knife.gd
##
## The blade is as long as each handle, so it just fits between them when it is folded up.
## It bends the way they do then. Open, it is 21 cm long.

## Between its two pins is 0. The blade goes down from there, with its edge on the right
## and a corner in its back. Each handle turns around a pin, and both go up when it is open.
const TIP := Vector2(-0.0085, -0.108)
const CORNER := Vector2(-0.0138, -0.0735)
const EDGE: Array[Vector2] = [Vector2(0.0115, -0.0165), Vector2(0.0125, -0.052), Vector2(0.0105, -0.084), TIP]
const BACK: Array[Vector2] = [Vector2(-0.0105, -0.0165), Vector2(-0.008, -0.034), Vector2(-0.0098, -0.056), CORNER]
const CLIP: Array[Vector2] = [CORNER, Vector2(-0.0108, -0.082), Vector2(-0.0094, -0.095), TIP]
const DEPTH := 0.0036
## Across the blade from its back: here it is thickest, and here the edge begins.
const RIDGE := 0.4
const BRIGHT := 0.74
## The end of the blade that sits between the handles, from top to bottom: how far up, and
## where it ends on both sides.
const NECK := [[0.0052, -0.0085, 0.0085], [0.002, -0.0112, 0.0112], [-0.0022, -0.0112, 0.0112], [-0.0062, -0.0082, 0.0085],
		[-0.0105, -0.0078, 0.0085], [-0.0135, -0.0098, 0.0108], [-0.0165, -0.0105, 0.0115]]
## Cuts across the blade, up to the corner and from there on.
const STEPS := 20
const LAST_STEPS := 16

const PIN := 0.0064
const PIN_SIZE := 0.0044
const HANDLE := 0.106
## The way a handle takes from its pin.
const BEND: Array[Vector2] = [Vector2.ZERO, Vector2(0.0, 0.0353), Vector2(0.002, 0.0707), Vector2(0.0125, HANDLE)]
const HANDLE_WIDTH := 0.0116
const HANDLE_DEPTH := 0.0138
## It is round and a little wider around its pin.
const HEAD := 0.0068
const BOXY := 4.5
const SIDES := 24
## Each handle has an inlay near the pin and a long one, on both sides: how far up they
## begin and end, and half as wide as they are.
const INLAYS := [[0.0135, 0.0275], [0.035, 0.09]]
const INLAY := 0.003
## Corners around each of its ends, and along each of its sides.
const INLAY_ROUND := 7
const INLAY_LONG := 9


func _initialize() -> void:
	_save(_steel(0), "butterfly_back")
	_save(_steel(1), "butterfly_side")
	_save(_steel(2), "butterfly_edge")
	_save(_handle(), "butterfly_handle")
	_save(_inlays(), "butterfly_inlays")
	_save(_pins(), "butterfly_pins")
	_save(_latch(), "butterfly_latch")
	quit()


# --- The blade ------------------------------------------------------------


## A cut across the blade, as in the katana: how far down, both ends, and how thick it is.
func _sections() -> Array[Array]:
	var sections: Array[Array] = []
	for level: Array in NECK:
		sections.append([Vector2(level[1], level[0]), Vector2(level[2], level[0]), 1.0, 0.0])
	for i in range(1, STEPS + LAST_STEPS + 1):
		var back := _on(BACK, float(i) / STEPS)
		if i > STEPS:
			# Closer together at the point.
			back = _on(CLIP, 1.0 - pow(1.0 - float(i - STEPS) / LAST_STEPS, 1.3))
		var down := inverse_lerp(EDGE[0].y, TIP.y, back.y)
		sections.append([back, _edge_at(back.y), 1.0 - pow(down, 4.0) * 0.95, smoothstep(0.0, 0.1, down)])
	return sections


## Where the edge is, that far down.
func _edge_at(y: float) -> Vector2:
	var low := 0.0
	var high := 1.0
	for i in 30:
		var middle := (low + high) * 0.5
		if _on(EDGE, middle).y > y:
			low = middle
		else:
			high = middle
	return _on(EDGE, high)


## The flat sides and the back, the part that gets thinner, or the edge. Where the blade
## has not been ground yet, it is just as thick everywhere.
func _steel(which: int) -> ArrayMesh:
	var tool := _start()
	var lines: Array[Array] = [[], []]
	var insides := PackedVector3Array()
	for section in _sections():
		var spot := func(across: float, side: float) -> Vector3:
			var flat: Vector2 = section[0].lerp(section[1], across)
			var thin := lerpf(0.8, 1.0, across / RIDGE) if across < RIDGE else (1.0 - across) / (1.0 - RIDGE)
			return Vector3(flat.x, flat.y, side * DEPTH * 0.5 * section[2] * lerpf(1.0, thin, section[3]))
		var spots: Array = [
			[[RIDGE, 1.0], [0.0, 1.0], [0.0, -1.0], [RIDGE, -1.0]],
			[[RIDGE, 1.0], [BRIGHT, 1.0]],
			[[BRIGHT, 1.0], [1.0, 1.0], [1.0, -1.0], [BRIGHT, -1.0]]][which]
		lines[0].append(PackedVector3Array(spots.map(func(each: Array) -> Vector3: return spot.call(each[0], each[1]))))
		if which == 1:
			lines[1].append(PackedVector3Array(spots.map(func(each: Array) -> Vector3: return spot.call(each[0], -each[1]))))
		insides.append((spot.call(0.5, 1.0) + spot.call(0.5, -1.0)) * 0.5)
	var first: Array[PackedVector3Array] = []
	first.assign(lines[0])
	if which != 1:
		_skin(tool, first, insides)
		return _finish(tool)
	var second: Array[PackedVector3Array] = []
	second.assign(lines[1])
	_skin(tool, first, insides, 0.0, 0.5)
	_skin(tool, second, insides, 1.0, 0.5, 2)
	return _finish(tool)


# --- Handles --------------------------------------------------------------


## Takes a place in a straight handle to where it is in the bent one.
func _bent(point: Vector3) -> Vector3:
	var along := clampf(point.y / HANDLE, 0.0, 1.0)
	var ahead := BEND[0].bezier_derivative(BEND[1], BEND[2], BEND[3], along).normalized()
	var at := _on(BEND, along) + ahead * (point.y - along * HANDLE) + Vector2(ahead.y, -ahead.x) * point.x
	return Vector3(at.x, at.y, point.z)


func _all_bent(points: PackedVector3Array) -> PackedVector3Array:
	for i in points.size():
		points[i] = _bent(points[i])
	return points


## Half as wide and half as thick as a handle is, that far above its pin.
func _handle_size(up: float) -> Vector2:
	var half := Vector2(HANDLE_WIDTH, HANDLE_DEPTH) * 0.5
	var head := sqrt(maxf(HEAD * HEAD - up * up, 0.0))
	return Vector2(maxf(head, half.x if up > 0.0 else HEAD * 0.35), half.y)


## Seen from its pin.
func _handle() -> ArrayMesh:
	var tool := _start()
	var rings: Array[PackedVector3Array] = []
	var levels := [-HEAD, -HEAD * 0.9, -HEAD * 0.7, -HEAD * 0.4, 0.0, HEAD * 0.3, HEAD * 0.5, HEAD * 0.7]
	levels.append_array(range(1, 12).map(func(i: int) -> float: return lerpf(HEAD * 0.7, HANDLE - 0.002, i / 11.0)))
	for up: float in levels + [HANDLE]:
		var half := _handle_size(up)
		if up == HANDLE:
			half -= Vector2.ONE * 0.0016
		rings.append(_all_bent(_oval(Vector3(0.0, up, 0.0), Vector3.RIGHT * half.x, Vector3.BACK * half.y, SIDES, BOXY)))
	_tube(tool, rings)
	return _finish(tool)


## Around an inlay, seen from its middle. It is that long on either side, without its ends.
func _rim(half: float) -> PackedVector2Array:
	var rim := PackedVector2Array()
	for side: float in [1.0, -1.0]:
		for i in INLAY_ROUND:
			rim.append(Vector2(0.0, half * side) + Vector2.from_angle(PI * i / (INLAY_ROUND - 1)) * INLAY * side)
		for i in range(1, INLAY_LONG):
			rim.append(Vector2(-INLAY, lerpf(half, -half, float(i) / INLAY_LONG)) * side)
	return rim


## Plates that stand out from the handle a tiny bit, next to each other on the sheet for
## the one side and for the other.
func _inlays() -> ArrayMesh:
	var tool := _start()
	for number in INLAYS.size():
		var half: float = (INLAYS[number][1] - INLAYS[number][0]) * 0.5
		var rim := _rim(half - INLAY)
		for side in 2:
			var middle := Vector3(0.0, INLAYS[number][0] + half, (1.0 - 2.0 * side) * (HANDLE_DEPTH * 0.5 + 0.0004))
			var heart := _bent(middle)
			var points := PackedVector3Array()
			var sheet := PackedVector2Array()
			for corner in rim:
				points.append(_bent(middle + Vector3(corner.x, corner.y, 0.0)))
				var place := corner / Vector2(INLAY, half) * 0.45 + Vector2(0.5, 0.5)
				sheet.append(Vector2((side + place.x) / 2.0, (number + place.y) / INLAYS.size()))
			for i in rim.size():
				var next := (i + 1) % rim.size()
				_face(tool, side, [heart, points[i], points[next]], Vector3(heart.x, heart.y, 0.0),
						[Vector2((side + 0.5) / 2.0, (number + 0.5) / INLAYS.size()), sheet[i], sheet[next]])
	return _finish(tool)


## Both pins that the handles turn around, a bit longer than the handles are thick.
func _pins() -> ArrayMesh:
	var tool := _start()
	for side in 2:
		var rings: Array[PackedVector3Array] = []
		for level: Array in [[-1.0, 0.75], [-0.96, 1.0], [0.96, 1.0], [1.0, 0.75]]:
			rings.append(_oval(Vector3(PIN * (2 * side - 1), 0.0, (HANDLE_DEPTH * 0.5 + 0.0011) * level[0]),
					Vector3.RIGHT * PIN_SIZE * level[1], Vector3.UP * PIN_SIZE * level[1], SIDES))
		_tube(tool, rings, [1, 2], side * 0.5, side * 0.5 + 0.5)
	return _finish(tool)


## The little bar at the end of a handle that holds both together.
func _latch() -> ArrayMesh:
	var tool := _start()
	var rings: Array[PackedVector3Array] = []
	for level: Array in [[-0.0075, 0.0016], [-0.007, 0.0024], [0.007, 0.0024], [0.0075, 0.0016]]:
		rings.append(_all_bent(_oval(Vector3(level[0], HANDLE + 0.0012, 0.0), Vector3.UP * level[1], Vector3.BACK * level[1], 12)))
	_tube(tool, rings, [1, 2])
	return _finish(tool)
