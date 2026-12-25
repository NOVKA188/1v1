extends "res://tools/shaper.gd"
## Shapes the revolver from a few numbers and saves its parts, one for each colour. Run it
## after changing a number here:
##   godot --headless --path . -s tools/write_revolver.gd
##
## The proportions are those of a big double action revolver, about half as large again,
## like the other guns. Only the cylinder is a bit thicker than that.
##
## What nobody ever sees is left out. It would take up room on the sheet that people paint
## on, and make the paint coarser everywhere else.

## Sides are drawn from the right: how far back and how high, seen from the hand. A curve
## goes on from the last point, with the next two pulling at it.
const FRAME := [
	Vector2(-0.151, 0.113), Vector2(-0.131, 0.113), Vector2(-0.131, 0.0215), Vector2(-0.0365, 0.0215),
	Vector2(-0.0365, 0.113), Vector2(-0.012, 0.113),
	[Vector2(-0.002, 0.104), Vector2(-0.004, 0.07), Vector2(0.019, 0.06)],
	[Vector2(0.032, 0.0545), Vector2(0.043, 0.05), Vector2(0.036, 0.034)],
	Vector2(0.018, 0.003), Vector2(-0.112, 0.003),
	[Vector2(-0.137, 0.003), Vector2(-0.151, 0.013), Vector2(-0.151, 0.038)],
]
const FRAME_HALF := 0.0175
const BEVEL := 0.003

## Around a joint at the bottom of it.
const HAMMER_JOINT := Vector2(0.004, 0.058)
const HAMMER := [
	Vector2(-0.006, 0.056), Vector2(-0.012, 0.098), Vector2(-0.008, 0.1075),
	[Vector2(0.008, 0.106), Vector2(0.018, 0.099), Vector2(0.042, 0.114)],
	Vector2(0.0455, 0.1095),
	[Vector2(0.034, 0.094), Vector2(0.02, 0.092), Vector2(0.0145, 0.074)],
	Vector2(0.014, 0.056),
]
const HAMMER_HALF := 0.0062
## Its end is wider, for the thumb.
const SPUR := [
	Vector2(0.0225, 0.1035), [Vector2(0.03, 0.1055), Vector2(0.036, 0.11), Vector2(0.0425, 0.115)], Vector2(0.0465, 0.1095),
	[Vector2(0.04, 0.1025), Vector2(0.034, 0.0975), Vector2(0.0245, 0.0965)],
]
const SPUR_HALF := 0.0095

const TRIGGER_JOINT := Vector2(-0.048, 0.008)
const TRIGGER := [
	Vector2(-0.057, 0.01), Vector2(-0.041, 0.01),
	[Vector2(-0.0415, -0.008), Vector2(-0.0445, -0.02), Vector2(-0.0555, -0.0295)], Vector2(-0.0605, -0.0265),
	[Vector2(-0.0535, -0.017), Vector2(-0.0535, -0.006), Vector2(-0.057, 0.01)],
]
const TRIGGER_HALF := 0.0052

## The way of the trigger guard, from the front to the grip.
const GUARD: Array[Vector2] = [Vector2(-0.1, 0.008), Vector2(-0.092, -0.052), Vector2(-0.03, -0.05), Vector2(0.002, -0.004)]
const GUARD_SIZE := Vector2(0.0075, 0.0038)
const GUARD_STEPS := 20

## Both edges of the grip from the top to the butt, and half as wide as it is on the way.
const GRIP_FRONT: Array[Vector2] = [Vector2(-0.021, 0.01), Vector2(0.016, -0.022), Vector2(0.004, -0.075), Vector2(0.008, -0.119)]
const GRIP_BACK: Array[Vector2] = [Vector2(0.033, 0.04), Vector2(0.012, 0.0), Vector2(0.066, -0.03), Vector2(0.068, -0.101)]
const GRIP_WIDTH: Array[Vector2] = [Vector2(0.0195, 0.0), Vector2(0.0225, 0.0), Vector2(0.018, 0.0), Vector2(0.0235, 0.0)]
## Its top is round. That much of the way it takes to get as wide as it is.
const GRIP_ROUND := 0.16
## The frame goes on between both of its sides, and stands out that far all around. Further
## in than the last number, the grip covers it.
const BACKBONE := 0.0016
const BACKBONE_HALF := 0.0075
const BACKBONE_DEEP := 0.0035
const BUTT := 0.004
const GRIP_STEPS := 24
const GRIP_SIDES := 36

## The barrel is as high as the chamber that is on top.
const BARREL := 0.092
const BARREL_SIZE := 0.0185
const MUZZLE := -0.425
## What hangs below it is thinner, and slants up to it at the muzzle.
const LUG := 0.0605
const LUG_SIZE := 0.0145
const LUG_ENDS := 0.035
## Between both there is a hollow. It begins and ends that many degrees below the middle of
## the barrel and above that of the lug.
const HOLLOW := [38.0, 25.0]
## Corners around the barrel and around the lug.
const ROUNDS := [22, 14]

## Six openings below the rib on top of the barrel, between seven posts.
const RIB_FROM := -0.152
const RIB_BOTTOM := 0.1085
const RIB_TOP := 0.121
const RIB_HALF := 0.0045
const POST := 0.0085
const OPENING := 0.033

## Screws on both sides of the frame, and the latch of the cylinder.
const SCREWS := [Vector2(-0.024, 0.036), Vector2(-0.1415, 0.0225), Vector2(-0.0905, 0.0125)]
const SCREW := 0.0042
const LATCH := [Vector2(-0.031, 0.0735), Vector2(-0.031, 0.0835), Vector2(-0.0135, 0.0835), Vector2(-0.0095, 0.0785), Vector2(-0.0135, 0.0735)]
const STUD := 0.0024

const CHAMBERS := 6
## The cylinder, seen from its own middle.
const LONG := 0.08
const ROUND := 0.042
const CHAMBER := 0.0275
const CHAMBER_SIZE := 0.0098
## Each chamber is open to the outside: half as wide in degrees, and how deep down.
const GROOVE := 13.5
const GROOVE_FLOOR := 0.0335
## There is something black in them that is this thick.
const CORE := 0.0352
## That much of the length is left closed at the back.
const GROOVE_ENDS := 0.02

## What comes in sixes, turned around the middle of each chamber: how far back, seen from the
## middle of the cylinder, and how wide it is there.
const HOLES := [[Vector2(-0.0408, CHAMBER_SIZE), Vector2(-0.03, CHAMBER_SIZE)], [Vector2(0.0385, CHAMBER_SIZE), Vector2(0.0408, CHAMBER_SIZE)]]
const RIMS := [[Vector2(0.0398, 0.0116), Vector2(0.0432, 0.0116), Vector2(0.044, 0.0108)]]
const PRIMERS := [[Vector2(0.043, 0.004), Vector2(0.0447, 0.004)]]
## The rest is seen from the rim of a round.
const CASE := [Vector2(-0.052, 0.0092), Vector2(-0.0034, 0.0092), Vector2(-0.0034, 0.0116), Vector2(0.0, 0.0116), Vector2(0.0008, 0.0108)]
const TIP := [Vector2(-0.071, 0.002), Vector2(-0.0695, 0.0048), Vector2(-0.065, 0.0074), Vector2(-0.058, 0.0088), Vector2(-0.051, 0.0088)]
const TURNED_SIDES := 20

## Whether something hides that point of the shape that is being made.
var _hidden: Callable


func _initialize() -> void:
	_save(_frame(), "revolver_frame")
	_save(_hammer(), "revolver_hammer")
	_save(_trigger(), "revolver_trigger")
	_save(_guard(), "revolver_guard")
	_save(_grip(), "revolver_grip")
	_save(_barrel(), "revolver_barrel")
	_save(_posts(), "revolver_posts")
	_save(_bits(), "revolver_bits")
	_save(_cylinder(), "revolver_cylinder")
	_save(_turned(HOLES, 0.0385), "revolver_holes")
	_save(_turned(RIMS, 0.0398), "revolver_rims")
	_save(_turned(PRIMERS, 0.043), "revolver_primers")
	_save(_turned([CASE]), "revolver_cases")
	_save(_turned([TIP]), "revolver_tips")
	_save(_case(), "revolver_case")
	quit()


func _start(hidden := func(_at: Vector3) -> bool: return false) -> SurfaceTool:
	_hidden = hidden
	return super()


func _face(tool: SurfaceTool, group: int, points: Array, inside: Vector3, sheet: Array[Vector2] = []) -> void:
	if not points.all(_hidden):
		super(tool, group, points, inside, sheet)


# --- Plates ---------------------------------------------------------------


func _frame() -> ArrayMesh:
	var tool := _start()
	_plate(tool, _drawn(FRAME), FRAME_HALF, BEVEL)
	_plate(tool, _backbone(), BACKBONE_HALF, 0.001, 0.0, BACKBONE_DEEP)
	return _finish(tool)


func _backbone() -> PackedVector2Array:
	var around := PackedVector2Array()
	for i in GRIP_STEPS + 1:
		around.append(_on(GRIP_FRONT, float(i) / GRIP_STEPS) + Vector2.LEFT * BACKBONE)
	var end := (GRIP_BACK[3] - GRIP_FRONT[3]).normalized().orthogonal() * BUTT
	around.append(GRIP_FRONT[3] + end + Vector2(0.0015, -BACKBONE))
	around.append(GRIP_BACK[3] + end + Vector2(-0.003, -BACKBONE))
	for i in GRIP_STEPS + 1:
		around.append(_on(GRIP_BACK, 1.0 - float(i) / GRIP_STEPS) + Vector2.RIGHT * BACKBONE)
	return around


func _hammer() -> ArrayMesh:
	var tool := _start()
	_plate(tool, _seen_from(HAMMER_JOINT, HAMMER), HAMMER_HALF, 0.002)
	_plate(tool, _seen_from(HAMMER_JOINT, SPUR), SPUR_HALF, 0.0015)
	return _finish(tool)


func _trigger() -> ArrayMesh:
	var tool := _start()
	_plate(tool, _seen_from(TRIGGER_JOINT, TRIGGER), TRIGGER_HALF, 0.0015)
	return _finish(tool)


func _seen_from(joint: Vector2, line: Array) -> PackedVector2Array:
	return Transform2D(0.0, -joint) * _drawn(line)


## All points of an outline.
func _drawn(line: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for next: Variant in line:
		if next is Vector2:
			points.append(next)
			continue
		var from := points[-1]
		for i in range(1, 9):
			points.append(from.bezier_interpolate(next[0], next[1], next[2], i / 8.0))
	if points[0].is_equal_approx(points[-1]):
		points.resize(points.size() - 1)
	return points


## Something flat with that outline and slanted edges, that far to the right. If something
## covers its sides, they only go on as deep as the last number.
func _plate(tool: SurfaceTool, around: PackedVector2Array, half: float, bevel: float, right := 0.0, deep := 0.0) -> void:
	var count := around.size()
	var area := 0.0
	for i in count:
		area += around[i - 1].cross(around[i])
	var inner := PackedVector2Array()
	var deeper := PackedVector2Array()
	var corners := PackedInt32Array()
	var corner := 0
	for i in count:
		var before := (around[i] - around[i - 1]).normalized()
		var after := (around[(i + 1) % count] - around[i]).normalized()
		var inward := (before + after).normalized().rotated(PI * 0.5 * signf(area))
		inward /= maxf(absf(inward.cross(before)), 0.5)
		inner.append(around[i] + inward * bevel)
		deeper.append(around[i] + inward * (bevel + deep))
		if absf(before.angle_to(after)) > 0.5:
			corner += 1
		corners.append(corner)
	var at := func(point: Vector2, side: float) -> Vector3: return Vector3(right + side, point.y, point.x)
	# In metres, the engine takes the smallest corners for none at all.
	var triangles := Geometry2D.triangulate_polygon(Transform2D.IDENTITY.scaled(Vector2.ONE * 1000.0) * inner)
	for side: float in [1.0, -1.0]:
		var pieces := []
		if deep:
			for i in count:
				pieces.append([inner[i], inner[(i + 1) % count], deeper[(i + 1) % count], deeper[i]])
		else:
			for i in range(0, triangles.size(), 3):
				pieces.append([inner[triangles[i]], inner[triangles[i + 1]], inner[triangles[i + 2]]])
		for piece: Array in pieces:
			var points := piece.map(func(point: Vector2) -> Vector3: return at.call(point, half * side))
			_face(tool, 1 if side > 0.0 else 2, points, _middle(PackedVector3Array(points)) - Vector3.RIGHT * side)
	for i in count:
		var next := (i + 1) % count
		# Where a curve runs over the start of the list, it is one with the end of it.
		var group := 10 + 3 * (corners[i] if corners[i] < corner or corners[0] > 0 else 0)
		var heart: Vector3 = at.call((inner[i] + inner[next]) * 0.5, 0.0)
		for side: float in [1.0, -1.0]:
			_face(tool, group + (1 if side > 0.0 else 2), [
				at.call(inner[i], half * side), at.call(inner[next], half * side),
				at.call(around[next], (half - bevel) * side), at.call(around[i], (half - bevel) * side)], heart)
		_face(tool, group, [
			at.call(around[i], half - bevel), at.call(around[next], half - bevel),
			at.call(around[next], bevel - half), at.call(around[i], bevel - half)], heart)


# --- Tubes ----------------------------------------------------------------


func _guard() -> ArrayMesh:
	var tool := _start()
	var rings: Array[PackedVector3Array] = []
	for i in GUARD_STEPS + 1:
		var along := float(i) / GUARD_STEPS
		var at := _on(GUARD, along)
		var out := GUARD[0].bezier_derivative(GUARD[1], GUARD[2], GUARD[3], along).normalized().orthogonal()
		rings.append(_oval(Vector3(0.0, at.y, at.x), Vector3.RIGHT * GUARD_SIZE.x, Vector3(0.0, out.y, out.x) * GUARD_SIZE.y, 16, 4.0))
	_tube(tool, rings)
	return _finish(tool)


func _grip() -> ArrayMesh:
	var tool := _start(func(at: Vector3) -> bool: return absf(at.x) < BACKBONE_HALF - 0.001)
	var rings: Array[PackedVector3Array] = []
	for i in GRIP_STEPS + 2:
		var along := minf(float(i) / GRIP_STEPS, 1.0)
		var front := _on(GRIP_FRONT, along)
		var back := _on(GRIP_BACK, along)
		var middle := (front + back) * 0.5
		var half := (front - back) * 0.5
		var wide := _on(GRIP_WIDTH, along).x
		half *= sqrt(1.0 - (1.0 - clampf(along / GRIP_ROUND, 0.04, 1.0)) ** 2)
		if i > GRIP_STEPS:
			# The butt has a slanted edge.
			middle -= half.normalized().orthogonal() * BUTT
			half *= 0.88
			wide *= 0.8
		# Flat at the top, where it lies on the frame, and round below.
		var boxy := lerpf(7.0, 2.6, smoothstep(0.0, 0.5, along))
		rings.append(_oval(Vector3(0.0, middle.y, middle.x), Vector3.RIGHT * wide, Vector3(0.0, half.y, half.x), GRIP_SIDES, boxy))
	_tube(tool, rings, [GRIP_STEPS])
	return _finish(tool)


## Seen from the hand, like all of the frame.
func _barrel() -> ArrayMesh:
	var end := RIB_FROM + 0.002
	var tool := _start(func(at: Vector3) -> bool: return at.z > end - 0.0001)
	var rings: Array[PackedVector3Array] = [_barrel_ring(MUZZLE, 0.0, 0.0022)]
	for i in 9:
		var along := i / 8.0
		rings.append(_barrel_ring(MUZZLE + 0.0022 + LUG_ENDS * along, sin(along * PI * 0.5)))
	rings.append(_barrel_ring(end, 1.0))
	_tube(tool, rings, [1], 0.0, 1.0, [0, ROUNDS[0] - 1, ROUNDS[0], ROUNDS[0] + ROUNDS[1] - 1])
	return _finish(tool)


## A cut across it, around both of its circles. Without a lug, the lower one lies on the
## upper one.
func _barrel_ring(back: float, lug: float, thinner := 0.0) -> PackedVector3Array:
	var ring := PackedVector3Array()
	var ends := [HOLLOW[0], lerpf(-HOLLOW[0] - 10.0, HOLLOW[1], lug)]
	for which in 2:
		var middle: float = [BARREL, lerpf(BARREL, LUG, lug)][which]
		var size: float = [BARREL_SIZE, lerpf(BARREL_SIZE, LUG_SIZE, lug)][which] - thinner
		var from: float = -ends[0] if which == 0 else 180.0 - ends[1]
		var to: float = 180.0 + ends[0] if which == 0 else 360.0 + ends[1]
		for i in ROUNDS[which]:
			var out := Vector2.from_angle(deg_to_rad(lerpf(from, to, i / (ROUNDS[which] - 1.0)))) * size
			ring.append(Vector3(out.x, middle + out.y, back))
	return ring


## They stand in the barrel.
func _posts() -> ArrayMesh:
	var tool := _start(func(at: Vector3) -> bool: return at.y < RIB_BOTTOM + 0.0001)
	for i in CHAMBERS + 1:
		var back := RIB_FROM - i * (POST + OPENING)
		var rings: Array[PackedVector3Array] = []
		for height: float in [RIB_TOP, RIB_BOTTOM]:
			rings.append(PackedVector3Array([
				Vector3(-RIB_HALF, height, back - POST), Vector3(RIB_HALF, height, back - POST),
				Vector3(RIB_HALF, height, back), Vector3(-RIB_HALF, height, back)]))
		_tube(tool, rings, [], 0.0, 1.0, [0, 1, 2, 3])
	return _finish(tool)


## Whatever stands out from the frame a little, on both sides.
func _bits() -> ArrayMesh:
	var foot := FRAME_HALF - 0.001
	var tool := _start(func(at: Vector3) -> bool: return absf(at.x) < foot + 0.0001)
	for side: float in [1.0, -1.0]:
		for at: Vector2 in SCREWS:
			var rings: Array[PackedVector3Array] = []
			for level: Vector2 in [Vector2(foot, 1.0), Vector2(FRAME_HALF + 0.0002, 1.0), Vector2(FRAME_HALF + 0.0012, 0.75)]:
				rings.append(_oval(Vector3(level.x * side, at.y, at.x), Vector3.UP * SCREW * level.y, Vector3.BACK * SCREW * level.y, TURNED_SIDES))
			_tube(tool, rings, [1])
		_plate(tool, _drawn(LATCH), STUD, 0.0012, FRAME_HALF * side)
	return _finish(tool)


# --- The cylinder ---------------------------------------------------------


func _cylinder() -> ArrayMesh:
	# Only the floors of the grooves, not the front of it.
	var tool := _start(func(at: Vector3) -> bool:
		return Vector2(at.x, at.y).length() < CORE - 0.0005 and at.z > LONG * -0.5 + 0.001)
	var rings: Array[PackedVector3Array] = []
	var front := -LONG * 0.5
	var end := LONG * 0.5 - GROOVE_ENDS
	for level: Array in [
			[front, 1.0, 1.0, 0.0025], [front + 0.0025, 1.0, 1.0, 0.0], [end - 0.009, 1.0, 1.0, 0.0],
			[end - 0.0055, 0.86, 1.0, 0.0], [end - 0.0025, 0.6, 0.9, 0.0], [end, 0.3, 0.0, 0.0],
			[-front - 0.0025, 0.3, 0.0, 0.0], [-front, 0.3, 0.0, 0.0025]]:
		rings.append(_cylinder_ring(level[0], level[1], level[2], level[3]))
	_tube(tool, rings, [1, 6], 0.0, 1.0, _groove_edges())
	return _finish(tool)


## One round of it, with grooves that are that wide and deep.
func _cylinder_ring(back: float, wide: float, deep: float, thinner: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for chamber in CHAMBERS:
		var middle := TAU * chamber / CHAMBERS
		var half := deg_to_rad(GROOVE) * wide
		var rest := TAU / CHAMBERS - 2.0 * half
		var points := [[-half, 0.0], [-half * 0.72, deep], [0.0, deep], [half * 0.72, deep], [half, 0.0]]
		for i in range(1, 6):
			points.append([half + rest * i / 6.0, 0.0])
		for point: Array in points:
			var way := Vector2.UP.rotated(middle + point[0]) * lerpf(ROUND - thinner, GROOVE_FLOOR, point[1])
			ring.append(Vector3(way.x, -way.y, back))
	return ring


## Where a sharp line runs along it: both edges and both walls of every groove.
func _groove_edges() -> Array[int]:
	var edges: Array[int] = []
	for chamber in CHAMBERS:
		for point: int in [0, 1, 3, 4]:
			edges.append(chamber * 10 + point)
	return edges


## One of these for every chamber. Whatever is that far back lies in the cylinder.
func _turned(shapes: Array, inside := INF) -> ArrayMesh:
	var tool := _start(func(at: Vector3) -> bool: return is_equal_approx(at.z, inside))
	for chamber in CHAMBERS:
		var way := Vector2.UP.rotated(TAU * chamber / CHAMBERS) * CHAMBER
		for shape: Array in shapes:
			_turn(tool, shape, Vector3(way.x, -way.y, 0.0))
	return _finish(tool)


## One that falls out alone.
func _case() -> ArrayMesh:
	var tool := _start()
	_turn(tool, CASE, Vector3.ZERO)
	return _finish(tool)


func _turn(tool: SurfaceTool, shape: Array, middle: Vector3) -> void:
	var rings: Array[PackedVector3Array] = []
	var sharp: Array[int] = []
	for level: Vector2 in shape:
		sharp.append(rings.size())
		rings.append(_oval(middle + Vector3.BACK * level.x, Vector3.RIGHT * level.y, Vector3.UP * level.y, TURNED_SIDES))
	_tube(tool, rings, sharp)
