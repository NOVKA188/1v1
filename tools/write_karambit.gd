extends SceneTree
## Shapes the karambit from a few curves and saves its parts, one for each colour.
## Run it after changing a number here:
##   godot --headless --path . -s tools/write_karambit.gd
##
## The proportions are those of a real one. Handle and ring together are a little
## shorter than the blade, which is a third as wide as it is long where it begins, and
## bends by about 60 degrees on its way to the tip.

const FOLDER := "res://scenes/guns/karambit_%s.res"

## Seen from the side, with the middle of the ring at 0. The handle goes down from
## there and the blade bends to the left. Four points for each curve.
const HANDLE_BACK: Array[Vector2] = [Vector2(0.0145, -0.013), Vector2(0.0215, -0.044), Vector2(0.0275, -0.08), Vector2(0.0165, -0.112)]
const HANDLE_FRONT: Array[Vector2] = [Vector2(-0.0145, -0.013), Vector2(-0.0125, -0.044), Vector2(-0.0105, -0.076), Vector2(-0.0235, -0.112)]
const BLADE_BACK: Array[Vector2] = [Vector2(0.0145, -0.112), Vector2(0.018, -0.174), Vector2(-0.034, -0.246), Vector2(-0.126, -0.242)]
const BLADE_EDGE: Array[Vector2] = [Vector2(-0.037, -0.112), Vector2(-0.036, -0.152), Vector2(-0.063, -0.211), Vector2(-0.126, -0.242)]
## The guard between them. It ends in a spur that keeps the hand off the edge.
const GUARD: Array[Vector2] = [Vector2(0.0185, -0.101), Vector2(0.018, -0.117), Vector2(-0.002, -0.1235),
		Vector2(-0.039, -0.1225), Vector2(-0.049, -0.1125), Vector2(-0.0225, -0.1)]

const HANDLE_DEPTH := 0.0235
## Three hollows for the fingers, this deep.
const HOLLOW := 0.0042
## Metal shows this much around the handle, and is this thick.
const FRAME := 0.0016
const FRAME_DEPTH := 0.0065
const GUARD_DEPTH := 0.0255
const CHAMFER := 0.0035
const BLADE_DEPTH := 0.0095
const BACK_DEPTH := 0.0065
## Across the blade from its back: here it is thickest, and here the bright edge begins.
const RIDGE := 0.42
const BRIGHT := 0.86
const PINS: Array[float] = [0.24, 0.72]
const PIN := 0.0042
const STEPS := 28
const SIDES := 20


func _initialize() -> void:
	_save(_handle(HANDLE_DEPTH, 0.0), "handle")
	_save(_handle(FRAME_DEPTH, FRAME), "frame")
	_save(_guard(), "guard")
	_save(_blade(0), "blade")
	_save(_blade(1), "bevel")
	_save(_blade(2), "edge")
	quit()


## A round tube along the handle, wider than its curves by this much.
func _handle(depth: float, wider: float) -> ArrayMesh:
	var tool := _start()
	var rings: Array[PackedVector3Array] = []
	for i in STEPS + 1:
		var along := float(i) / STEPS
		var back := _on(HANDLE_BACK, along)
		var front := _on(HANDLE_FRONT, along)
		var across := (back - front).normalized()
		front += across * HOLLOW * (1.0 - cos(along * TAU * 3.0)) * 0.5
		front -= across * wider
		back += across * wider
		var ring := PackedVector3Array()
		for side in SIDES:
			var turn := Vector2.from_angle(TAU * side / SIDES)
			# Flatter sides than those of an egg.
			turn = turn.sign() * Vector2(pow(absf(turn.x), 0.7), pow(absf(turn.y), 0.7))
			var flat := (back + front) * 0.5 + (back - front) * 0.5 * turn.x
			ring.append(Vector3(flat.x, flat.y, depth * 0.5 * turn.y))
		rings.append(ring)
	for i in STEPS:
		for side in SIDES:
			var next := (side + 1) % SIDES
			_face(tool, 0, [rings[i][side], rings[i][next], rings[i + 1][next], rings[i + 1][side]], _middle(rings[i]))
	for end: int in [0, STEPS]:
		for side in SIDES - 2:
			_face(tool, 1 + end, [rings[end][0], rings[end][side + 1], rings[end][side + 2]], _middle(rings[STEPS / 2]))
	return _finish(tool)


## A plate with its corners cut off, and the two pins that hold the handle.
func _guard() -> ArrayMesh:
	var tool := _start()
	var middle := Vector2.ZERO
	for corner in GUARD:
		middle += corner / GUARD.size()
	var inside := Vector3(middle.x, middle.y, 0.0)
	for side: float in [-1.0, 1.0]:
		var top := GUARD.map(func(corner: Vector2) -> Vector3:
			var pulled := corner.move_toward(middle, CHAMFER)
			return Vector3(pulled.x, pulled.y, side * GUARD_DEPTH * 0.5))
		var rim := GUARD.map(func(corner: Vector2) -> Vector3:
			return Vector3(corner.x, corner.y, side * (GUARD_DEPTH * 0.5 - CHAMFER)))
		for i in GUARD.size() - 2:
			_face(tool, 0, [top[0], top[i + 1], top[i + 2]], inside)
		for i in GUARD.size():
			var next := (i + 1) % GUARD.size()
			_face(tool, 10 + i, [top[i], top[next], rim[next], rim[i]], inside)
			if side > 0.0:
				var under := Vector3(1.0, 1.0, -1.0)
				_face(tool, 30 + i, [rim[i], rim[next], rim[next] * under, rim[i] * under], inside)
	for along in PINS:
		var at := (_on(HANDLE_BACK, along) + _on(HANDLE_FRONT, along)) * 0.5
		for i in SIDES:
			var from := Vector2.from_angle(TAU * i / SIDES) * PIN + at
			var to := Vector2.from_angle(TAU * (i + 1) / SIDES) * PIN + at
			for side: float in [-1.0, 1.0]:
				var high := side * (HANDLE_DEPTH * 0.5 + 0.0008)
				_face(tool, 60, [Vector3(at.x, at.y, high), Vector3(from.x, from.y, high), Vector3(to.x, to.y, high)], Vector3(at.x, at.y, 0.0))
	return _finish(tool)


## One of the three colours of the blade: its flat sides and its back, the part that is
## ground down, or the edge.
func _blade(which: int) -> ArrayMesh:
	var tool := _start()
	for i in STEPS:
		var here := _section(i)
		var next := _section(i + 1)
		var inside := _middle(here)
		for side in 2:
			var a := side * 3 + which
			var b := a + 1 if which < 2 else 6
			_face(tool, side, [here[a], next[a], next[b], here[b]], inside)
		if which == 0:
			_face(tool, 2, [here[0], next[0], next[3], here[3]], inside)
	return _finish(tool)


## A cut across the blade: its back, its thickest place and the beginning of the edge,
## on one side and on the other, and the edge itself.
func _section(step: int) -> PackedVector3Array:
	# Closer together at the tip, where it bends the most.
	var along := 1.0 - pow(1.0 - float(step) / STEPS, 1.4)
	var back := _on(BLADE_BACK, along)
	var edge := _on(BLADE_EDGE, along)
	var ridge := back.lerp(edge, RIDGE)
	var bright := back.lerp(edge, BRIGHT)
	var thin := 1.0 - pow(along, 3.0) * 0.92
	var points := PackedVector3Array()
	for side: float in [0.5, -0.5]:
		points.append(Vector3(back.x, back.y, side * BACK_DEPTH * thin * (1.0 - smoothstep(0.45, 1.0, along))))
		points.append(Vector3(ridge.x, ridge.y, side * BLADE_DEPTH * thin))
		points.append(Vector3(bright.x, bright.y, side * BLADE_DEPTH * 0.34 * thin))
	points.append(Vector3(edge.x, edge.y, 0.0))
	return points


# --- Helpers --------------------------------------------------------------


func _on(curve: Array[Vector2], along: float) -> Vector2:
	return curve[0].bezier_interpolate(curve[1], curve[2], curve[3], along)


func _middle(points: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for point in points:
		sum += point
	return sum / points.size()


func _start() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


## Adds a flat piece that faces away from a point inside. Pieces of the same group
## look like one round surface.
func _face(tool: SurfaceTool, group: int, points: Array, inside: Vector3) -> void:
	for i in points.size() - 2:
		var corners: Array[Vector3] = [points[0], points[i + 1], points[i + 2]]
		var out := (corners[2] - corners[0]).cross(corners[1] - corners[0])
		if out.length() < 1e-12:
			continue
		if out.dot((corners[0] + corners[1] + corners[2]) / 3.0 - inside) < 0.0:
			corners.reverse()
		for corner in corners:
			tool.set_smooth_group(group)
			tool.add_vertex(corner)


func _finish(tool: SurfaceTool) -> ArrayMesh:
	tool.generate_normals()
	tool.index()
	return tool.commit()


func _save(mesh: ArrayMesh, part: String) -> void:
	var failed := ResourceSaver.save(mesh, FOLDER % part, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d corners%s" % [part, mesh.surface_get_array_len(0), "" if failed == OK else ", could not be saved"])
