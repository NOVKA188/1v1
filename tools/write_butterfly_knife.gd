extends "res://tools/shaper.gd"
## Shapes the butterfly knife from a few numbers and saves its parts, one for each colour.
## Run it after changing a number here:
##   godot --headless --path . -s tools/write_butterfly_knife.gd
##
## The measures are those of real ones: a blade of 10 cm and handles of 13, which make
## 22.5 cm when it is open. Both handles together are 2.5 cm wide and the blade 2.2.

## Between its two pins is 0. The blade goes down from there, with its edge on the right.
## Each handle turns around a pin, and both go up when it is open.
const BACK: Array[Vector2] = [Vector2(-0.0105, -0.0165), Vector2(-0.0112, -0.05), Vector2(-0.0112, -0.066), Vector2(0.0022, -0.0986)]
const EDGE: Array[Vector2] = [Vector2(0.0118, -0.0165), Vector2(0.0112, -0.048), Vector2(0.0148, -0.079), Vector2(0.0022, -0.0986)]
const DEPTH := 0.0036
## Across the blade from its back: here it is thickest, and here the edge begins.
const RIDGE := 0.4
const BRIGHT := 0.74
## The end of the blade that sits between the handles, from top to bottom: how far up, and
## where it ends on both sides.
const NECK := [[0.0052, -0.0085, 0.0085], [0.002, -0.0112, 0.0112], [-0.0022, -0.0112, 0.0112], [-0.0062, -0.0082, 0.0085],
		[-0.0105, -0.0078, 0.0085], [-0.0135, -0.0098, 0.0112], [-0.0165, -0.0105, 0.0118]]
const STEPS := 34

const PIN := 0.0064
const PIN_SIZE := 0.0046
const HANDLE := 0.128
const HANDLE_WIDTH := 0.0122
const HANDLE_DEPTH := 0.0138
## Below its pin, a handle ends here.
const HEAD := 0.0075
const BOXY := 4.5
const SIDES := 24
## Each handle has holes on both sides: how far up they begin and end, and half as wide as
## they are.
const HOLES := [[0.017, 0.034], [0.041, 0.058], [0.065, 0.082], [0.089, 0.106]]
const HOLE := 0.0028
const HOLE_SIDES := 16


func _initialize() -> void:
	_save(_steel(0), "butterfly_back")
	_save(_steel(1), "butterfly_side")
	_save(_steel(2), "butterfly_edge")
	_save(_handle(), "butterfly_handle")
	_save(_holes(), "butterfly_holes")
	_save(_pins(), "butterfly_pins")
	_save(_latch(), "butterfly_latch")
	quit()


# --- The blade ------------------------------------------------------------


## A cut across the blade, as in the katana: how far down, both ends, and how thick it is.
func _sections() -> Array[Array]:
	var sections: Array[Array] = []
	for level: Array in NECK:
		sections.append([Vector2(level[1], level[0]), Vector2(level[2], level[0]), 1.0, 0.0])
	for i in range(1, STEPS + 1):
		# Closer together at the point.
		var along := 1.0 - pow(1.0 - float(i) / STEPS, 1.3)
		sections.append([_on(BACK, along), _on(EDGE, along), 1.0 - pow(along, 4.0) * 0.95, smoothstep(0.0, 0.1, along)])
	return sections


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


## Half as wide and half as thick as a handle is, that far above its pin.
func _handle_size(up: float) -> Vector2:
	var half := Vector2(HANDLE_WIDTH, HANDLE_DEPTH) * 0.5
	# Round at the pin, and a little thicker at the other end.
	var round_off := sqrt(maxf(1.0 - pow(clampf(-up / HEAD, 0.0, 1.0), 2.0), 0.0))
	var flare := smoothstep(0.1, 0.12, up) * 0.0007
	return Vector2(half.x * maxf(round_off, 0.35), half.y + flare)


## Seen from its pin.
func _handle() -> ArrayMesh:
	var tool := _start()
	var rings: Array[PackedVector3Array] = []
	for up: float in [-HEAD, -HEAD * 0.9, -HEAD * 0.7, -HEAD * 0.4, 0.0, 0.03, 0.06, 0.09, 0.1, 0.11, 0.12, HANDLE - 0.0025, HANDLE]:
		var half := _handle_size(up)
		if up == HANDLE:
			half -= Vector2.ONE * 0.0018
		rings.append(_oval(Vector3(0.0, up, 0.0), Vector3.RIGHT * half.x, Vector3.BACK * half.y, SIDES, BOXY))
	_tube(tool, rings)
	return _finish(tool)


## What can be seen inside of the holes: plates that stand out from the handle a tiny bit,
## next to each other on the sheet for the one side and for the other.
func _holes() -> ArrayMesh:
	var tool := _start()
	for number in HOLES.size():
		var low: float = HOLES[number][0]
		var high: float = HOLES[number][1]
		for side in 2:
			var up := 1.0 - 2.0 * side
			var middle := Vector3(0.0, (low + high) * 0.5, up * (_handle_size(low).y + 0.0002))
			var rim := PackedVector3Array()
			var sheet := PackedVector2Array()
			for i in HOLE_SIDES:
				var turn := Vector2.from_angle(TAU * (i + 0.5) / HOLE_SIDES)
				var half := (high - low) * 0.5 - HOLE
				rim.append(middle + Vector3(turn.x * HOLE, turn.y * HOLE + signf(turn.y) * half, 0.0))
				var share := Vector2(turn.x, (turn.y * HOLE + signf(turn.y) * half) / (half + HOLE)) * 0.45 + Vector2(0.5, 0.5)
				sheet.append(Vector2((side + share.x) / 2.0, (number + share.y) / HOLES.size()))
			for i in HOLE_SIDES:
				var next := (i + 1) % HOLE_SIDES
				_face(tool, side, [middle, rim[i], rim[next]], Vector3(middle.x, middle.y, 0.0),
						[Vector2((side + 0.5) / 2.0, (number + 0.5) / HOLES.size()), sheet[i], sheet[next]])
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
		rings.append(_oval(Vector3(level[0], HANDLE + 0.0012, 0.0), Vector3.UP * level[1], Vector3.BACK * level[1], 12))
	_tube(tool, rings, [1, 2])
	return _finish(tool)
