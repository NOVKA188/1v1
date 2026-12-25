extends "res://tools/shaper.gd"
## Shapes the katana and its sheath from a few numbers and saves the parts, one for each
## colour. Run it after changing a number here:
##   godot --headless --path . -s tools/write_katana.gd
##
## The measures are those of real ones: a blade of 70 cm that is bent by a bit more than
## 2 cm, 3 cm wide at the guard and 2 at the point, a guard of 8 cm across and a handle
## for two hands of 27 cm.

## The middle of the guard is at 0. The blade goes down from there with its edge on the
## right, and bends to the left.
const LENGTH := 0.7
const BEND := 0.196
const WIDTH := 0.0315
const POINT_WIDTH := 0.0225
const POINT := 0.04
const DEPTH := 0.0072
const POINT_DEPTH := 0.0054
## Across the blade from its back: here it is thickest, and around here the bright edge
## begins, in waves.
const RIDGE := 0.33
const BRIGHT := 0.7
const STEPS := 130

const COLLAR := 0.028
const GUARD := 0.039
const GUARD_DEPTH := 0.0064
const HANDLE := 0.27
const HANDLE_WIDTH := 0.036
const HANDLE_DEPTH := 0.026
## The handle bends on the way the blade does, and is this much thinner in the middle.
const HANDLE_BEND := 0.1
const WAIST := 0.12
const BOXY := 2.3
## Diamonds that the cord around the handle leaves free, on each side of it.
const DIAMONDS := 8
const DIAMOND := Vector2(0.0078, 0.0124)
const FIRST_DIAMOND := 0.034
const NEXT_DIAMOND := 0.0272
const FINE := 4

const SHEATH := 0.735
const SHEATH_WIDTH := 0.0385
const SHEATH_DEPTH := 0.0265
const SIDES := 24


func _initialize() -> void:
	_save(_back(), "katana_back")
	_save(_side(), "katana_side")
	_save(_edge(), "katana_edge")
	_save(_collar(), "katana_collar")
	_save(_guard(), "katana_guard")
	_save(_handle(0.004, HANDLE - 0.006, 0.0, 14), "katana_handle")
	_save(_diamonds(), "katana_diamonds")
	_save(_ends_of_handle(), "katana_ends")
	_save(_sheath([[0.02, 0.0], [SHEATH - 0.03, 0.0]], 30), "katana_sheath")
	_save(_sheath([[0.0035, 0.0012], [0.024, 0.0012], [0.0245, 0.0]], 2, [2]), "katana_mouth")
	_save(_sheath([[SHEATH - 0.045, 0.0], [SHEATH - 0.0445, 0.0012], [SHEATH - 0.006, 0.0012], [SHEATH - 0.0015, -0.0025], [SHEATH, -0.008]], 2, [2]), "katana_foot")
	_save(_cord(), "katana_cord")
	quit()


# --- The blade ------------------------------------------------------------


## A place on the back of the blade, that far from the guard.
func _at(down: float) -> Vector2:
	return Vector2(-WIDTH * 0.5 - BEND * down * down, -down)


## The way from there to the edge.
func _across(down: float) -> Vector2:
	var along := Vector2(-2.0 * BEND * down, -1.0).normalized()
	return Vector2(-along.y, along.x)


## How far the point has begun there, from 0 to 1.
func _in_point(down: float) -> float:
	return clampf((down - LENGTH + POINT) / POINT, 0.0, 1.0)


func _width(down: float) -> float:
	var wide := lerpf(WIDTH, POINT_WIDTH, minf(down / (LENGTH - POINT), 1.0))
	return wide * pow(1.0 - _in_point(down) ** 2.0, 0.8)


## A place on one side of the blade: how far down, how far across from the back, and how
## thick it is there.
func _on_blade(down: float, across: float, side: float) -> Vector3:
	var flat := _at(down) + _across(down) * _width(down) * across
	var thick := lerpf(DEPTH, POINT_DEPTH, minf(down / (LENGTH - POINT), 1.0)) * pow(1.0 - _in_point(down), 0.6)
	var share := lerpf(0.78, 1.0, across / RIDGE) if across < RIDGE else (1.0 - across) / (1.0 - RIDGE)
	return Vector3(flat.x, flat.y, side * thick * 0.5 * share)


## Where the bright edge begins. It goes up and down, and up to the back at the point.
func _bright(down: float) -> float:
	var wave := sin(down * TAU / 0.054) * 0.045 + sin(down * TAU / 0.0315 + 1.0) * 0.03
	return lerpf(BRIGHT + wave, 0.6, smoothstep(0.0, 1.0, _in_point(down)))


## Closer together at the point, where the edge bends.
func _steps() -> PackedFloat64Array:
	var steps := PackedFloat64Array()
	for i in STEPS + 1:
		steps.append(lerpf(0.0, LENGTH, 1.0 - pow(1.0 - float(i) / STEPS, 1.25)))
	return steps


## Lines across the blade, through these places on it for each step along it.
func _lines(across: Callable) -> Array[PackedVector3Array]:
	var lines: Array[PackedVector3Array] = []
	for down in _steps():
		var line := PackedVector3Array()
		for spot: Array in across.call(down):
			line.append(_on_blade(down, spot[0], spot[1]))
		lines.append(line)
	return lines


func _insides() -> PackedVector3Array:
	var insides := PackedVector3Array()
	for down in _steps():
		insides.append((_on_blade(down, 0.5, 1.0) + _on_blade(down, 0.5, -1.0)) * 0.5)
	return insides


## The flat part next to the back, on both sides, and the back between them.
func _back() -> ArrayMesh:
	var tool := _start()
	_skin(tool, _lines(func(_down: float) -> Array:
		return [[RIDGE, 1.0], [0.0, 1.0], [0.0, -1.0], [RIDGE, -1.0]]), _insides())
	return _finish(tool)


## From there it gets thinner.
func _side() -> ArrayMesh:
	var tool := _start()
	_skin(tool, _lines(func(down: float) -> Array:
		return [[RIDGE, 1.0], [_bright(down), 1.0]]), _insides(), 0.0, 0.5)
	_skin(tool, _lines(func(down: float) -> Array:
		return [[_bright(down), -1.0], [RIDGE, -1.0]]), _insides(), 0.5, 1.0, 2)
	return _finish(tool)


func _edge() -> ArrayMesh:
	var tool := _start()
	_skin(tool, _lines(func(down: float) -> Array:
		return [[_bright(down), 1.0], [1.0, 1.0], [_bright(down), -1.0]]), _insides())
	return _finish(tool)


## Metal around the blade right below the guard.
func _collar() -> ArrayMesh:
	var tool := _start()
	var lines: Array[PackedVector3Array] = []
	var insides := PackedVector3Array()
	for ring: Array in [[0.0, 0.0014], [COLLAR, 0.0009], [COLLAR, 0.0]]:
		var middle := (_on_blade(ring[0], 0.5, 1.0) + _on_blade(ring[0], 0.5, -1.0)) * 0.5
		var line := PackedVector3Array()
		for spot: Array in [[0.0, 1.0], [RIDGE, 1.0], [1.0, 1.0], [1.0, -1.0], [RIDGE, -1.0], [0.0, -1.0], [0.0, 1.0]]:
			var at := _on_blade(ring[0], spot[0], spot[1])
			line.append(at + Vector3(signf(at.x - middle.x), 0.0, spot[1]) * ring[1])
		lines.append(line)
		insides.append(middle)
	_skin(tool, lines, insides)
	return _finish(tool)


# --- Guard and handle -----------------------------------------------------


## A round plate, a little rounder at its four corners.
func _guard() -> ArrayMesh:
	var tool := _start()
	var rings: Array[PackedVector3Array] = []
	for level: Array in [[0.5, 0.92], [0.22, 1.0], [-0.22, 1.0], [-0.5, 0.92]]:
		var ring := PackedVector3Array()
		for side in SIDES * 2:
			var turn := TAU * side / (SIDES * 2)
			var out: float = GUARD * level[1] * (1.0 - 0.045 * cos(turn * 4.0))
			ring.append(Vector3(cos(turn) * out, level[0] * GUARD_DEPTH, sin(turn) * out))
		rings.append(ring)
	_tube(tool, rings, [1, 2])
	return _finish(tool)


## Half as wide and half as thick as the handle is, that far above the guard.
func _handle_size(up: float) -> Vector2:
	var along := up / HANDLE
	return Vector2(HANDLE_WIDTH, HANDLE_DEPTH) * 0.5 * (1.0 - WAIST * sin(along * PI) ** 2.0)


func _around_handle(up: float, wider: float) -> PackedVector3Array:
	var half := _handle_size(up) + Vector2.ONE * wider
	return _oval(Vector3(-HANDLE_BEND * up * up, up, 0.0), Vector3.RIGHT * half.x, Vector3.BACK * half.y, SIDES, BOXY)


func _handle(from: float, to: float, wider: float, steps: int) -> ArrayMesh:
	var tool := _start()
	var rings: Array[PackedVector3Array] = []
	for i in steps + 1:
		rings.append(_around_handle(lerpf(from, to, float(i) / steps), wider))
	_tube(tool, rings)
	return _finish(tool)


func _diamonds() -> ArrayMesh:
	var tool := _start()
	for number in DIAMONDS:
		var middle := FIRST_DIAMOND + NEXT_DIAMOND * number
		for side in 2:
			var spot := func(a: float, b: float) -> Vector3:
				var up := middle + (a - b) * DIAMOND.y
				var half := _handle_size(up)
				var x := (a + b - 1.0) * DIAMOND.x
				var z := half.y * pow(1.0 - pow(absf(x) / half.x, BOXY), 1.0 / BOXY) + 0.0006
				return Vector3(x - HANDLE_BEND * up * up, up, z * (1.0 - 2.0 * side))
			# Each has a field of its own on the sheet, two next to each other.
			var place := func(a: float, b: float) -> Vector2:
				return Vector2((side + 0.05 + 0.9 * a) / 2.0, (number + 0.05 + 0.9 * b) / DIAMONDS)
			for i in FINE:
				for k in FINE:
					var corners: Array = []
					var sheet: Array[Vector2] = []
					for corner: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
						corners.append(spot.call(float(corner[0]) / FINE, float(corner[1]) / FINE))
						sheet.append(place.call(float(corner[0]) / FINE, float(corner[1]) / FINE))
					_face(tool, side, corners, Vector3(-HANDLE_BEND * middle * middle, middle, 0.0), sheet)
	return _finish(tool)


## Metal at both ends of the handle.
func _ends_of_handle() -> ArrayMesh:
	var tool := _start()
	var ends: Array[Array] = [
		[[0.0032, 0.0014], [0.0175, 0.0014], [0.018, 0.0]],
		[[HANDLE - 0.022, 0.0], [HANDLE - 0.0215, 0.0014], [HANDLE - 0.004, 0.0012], [HANDLE - 0.0005, -0.002], [HANDLE, -0.007]],
	]
	for end in 2:
		var rings: Array[PackedVector3Array] = []
		for ring: Array in ends[end]:
			rings.append(_around_handle(ring[0], ring[1]))
		_tube(tool, rings, [1], end * 0.5, end * 0.5 + 0.5)
	return _finish(tool)


# --- The sheath -----------------------------------------------------------


func _around_sheath(down: float, wider: float) -> PackedVector3Array:
	var middle := _at(down) + _across(down) * WIDTH * 0.47
	var right := _across(down) * (SHEATH_WIDTH * 0.5 + wider)
	return _oval(Vector3(middle.x, middle.y, 0.0), Vector3(right.x, right.y, 0.0),
			Vector3.BACK * (SHEATH_DEPTH * 0.5 + wider), SIDES, 2.2)


## From one place on it to the next, each that far down and that much wider.
func _sheath(places: Array, steps: int, sharp: Array[int] = []) -> ArrayMesh:
	var tool := _start()
	var rings: Array[PackedVector3Array] = []
	for i in places.size() - 1:
		for step in steps:
			var share := float(step) / steps
			rings.append(_around_sheath(lerpf(places[i][0], places[i + 1][0], share), lerpf(places[i][1], places[i + 1][1], share)))
	rings.append(_around_sheath(places[-1][0], places[-1][1]))
	_tube(tool, rings, sharp)
	return _finish(tool)


## Three turns of cord around the sheath.
func _cord() -> ArrayMesh:
	var places: Array = []
	for i in 25:
		places.append([0.082 + 0.03 * i / 24.0, -0.0004 + 0.0034 * absf(sin(PI * 3.0 * i / 24.0))])
	return _sheath(places, 1)
