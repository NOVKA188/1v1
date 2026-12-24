extends SceneTree
## Shapes the handle and the blade of the karambit from a few curves, and saves them.
## Run it after changing a number here:
##   godot --headless --path . -s tools/write_karambit.gd

const FOLDER := "res://scenes/guns/karambit_%s.res"

## Seen from the side, with the middle of the ring at 0. The handle goes down from
## there and the blade bends to the left. Four points for each curve.
const HANDLE_BACK: Array[Vector2] = [Vector2(0.0125, -0.017), Vector2(0.02, -0.05), Vector2(0.021, -0.085), Vector2(0.0165, -0.13)]
const HANDLE_FRONT: Array[Vector2] = [Vector2(-0.0125, -0.017), Vector2(-0.007, -0.05), Vector2(-0.007, -0.085), Vector2(-0.0165, -0.13)]
const BLADE_BACK: Array[Vector2] = [Vector2(0.0175, -0.126), Vector2(0.023, -0.195), Vector2(-0.034, -0.245), Vector2(-0.118, -0.218)]
const BLADE_FRONT: Array[Vector2] = [Vector2(-0.0165, -0.126), Vector2(-0.017, -0.163), Vector2(-0.047, -0.198), Vector2(-0.118, -0.218)]

const HANDLE_DEPTH := 0.02
## Three hollows for the fingers, this deep.
const HOLLOW := 0.0022
const BLADE_DEPTH := 0.0085
const BACK_DEPTH := 0.006
## How much of the blade is ground down to the edge.
const GROUND := 0.44
const STEPS := 24
const SIDES := 16


func _initialize() -> void:
	_save(_handle(), "handle")
	_save(_blade(), "blade")
	_save(_edge(), "edge")
	quit()


func _handle() -> ArrayMesh:
	var tool := _start()
	var rings: Array[PackedVector3Array] = []
	for i in STEPS + 1:
		var along := float(i) / STEPS
		var back := _on(HANDLE_BACK, along)
		var front := _on(HANDLE_FRONT, along)
		front += (back - front).normalized() * HOLLOW * (1.0 - cos(along * TAU * 3.0)) * 0.5
		var ring := PackedVector3Array()
		for side in SIDES:
			var turn := Vector2.from_angle(TAU * side / SIDES)
			var flat := (back + front) * 0.5 + (back - front) * 0.5 * turn.x
			ring.append(Vector3(flat.x, flat.y, HANDLE_DEPTH * 0.5 * turn.y))
		rings.append(ring)
	for i in STEPS:
		for side in SIDES:
			var next := (side + 1) % SIDES
			_face(tool, 0, [rings[i][side], rings[i][next], rings[i + 1][next], rings[i + 1][side]], _middle(rings[i]))
	for end: int in [0, STEPS]:
		for side in SIDES - 2:
			_face(tool, 1 + end, [rings[end][0], rings[end][side + 1], rings[end][side + 2]], _middle(rings[STEPS / 2]))
	return _finish(tool)


## The two flat sides of the blade, and its back.
func _blade() -> ArrayMesh:
	var tool := _start()
	for i in STEPS:
		var here := _section(i)
		var next := _section(i + 1)
		var inside := _middle(here)
		_face(tool, 0, [here[0], next[0], next[1], here[1]], inside)
		_face(tool, 1, [here[2], next[2], next[3], here[3]], inside)
		_face(tool, 2, [here[0], next[0], next[2], here[2]], inside)
	return _finish(tool)


## The part that is ground down, on both sides.
func _edge() -> ArrayMesh:
	var tool := _start()
	for i in STEPS:
		var here := _section(i)
		var next := _section(i + 1)
		var inside := _middle(here)
		_face(tool, 0, [here[1], next[1], next[4], here[4]], inside)
		_face(tool, 1, [here[3], next[3], next[4], here[4]], inside)
	return _finish(tool)


## A cut across the blade: back and ridge on one side, the same on the other, and
## the edge.
func _section(step: int) -> PackedVector3Array:
	# Closer together at the tip, where it bends the most.
	var along := 1.0 - pow(1.0 - float(step) / STEPS, 1.4)
	var back := _on(BLADE_BACK, along)
	var front := _on(BLADE_FRONT, along)
	var ridge := front.lerp(back, GROUND)
	var thin := 1.0 - pow(along, 3.0) * 0.9
	var deep := BLADE_DEPTH * 0.5 * thin
	var shallow := BACK_DEPTH * 0.5 * thin
	return PackedVector3Array([
		Vector3(back.x, back.y, shallow), Vector3(ridge.x, ridge.y, deep),
		Vector3(back.x, back.y, -shallow), Vector3(ridge.x, ridge.y, -deep),
		Vector3(front.x, front.y, 0.0),
	])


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
