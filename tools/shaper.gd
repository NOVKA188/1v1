extends SceneTree
## What the tools that shape weapons share. They put together the parts of one from a few
## curves and save each part, which has one colour. Wherever a part can be painted on, it
## also lies flat on a sheet that goes from 0 to 1, with no place used twice.

const FOLDER := "res://scenes/guns/%s.res"
## The groups of both ends of a tube.
const LIDS := 100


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


## Adds a flat piece that faces away from a point inside. Pieces of the same group look
## like one round surface. Its corners may also have places on the sheet.
func _face(tool: SurfaceTool, group: int, points: Array, inside: Vector3, sheet: Array[Vector2] = []) -> void:
	for i in points.size() - 2:
		var corners: Array[int] = [0, i + 1, i + 2]
		var a: Vector3 = points[0]
		var b: Vector3 = points[i + 1]
		var c: Vector3 = points[i + 2]
		var out := (c - a).cross(b - a)
		if out.length() < 1e-12:
			continue
		if out.dot((a + b + c) / 3.0 - inside) < 0.0:
			corners.reverse()
		for corner in corners:
			tool.set_smooth_group(group)
			if sheet:
				tool.set_uv(sheet[corner])
			tool.add_vertex(points[corner])


## Skin around rings that all have the same number of points. At both ends it is closed by
## a lid. The sheet goes around once from left to right, and from the middle of one lid to
## that of the other from top to bottom. Every ring in the list has a sharp edge. If there
## are other things on the same sheet, it only gets the column between the last numbers. A
## sharp edge also runs along each of the points in the second list.
func _tube(tool: SurfaceTool, rings: Array[PackedVector3Array], sharp: Array[int] = [], from := 0.0, to := 1.0,
		edges: Array[int] = []) -> void:
	var sides := rings[0].size()
	var ends := [_middle(rings[0]), _middle(rings[-1])]
	var down := PackedFloat64Array([0.0, ends[0].distance_to(rings[0][0])])
	for i in rings.size() - 1:
		var most := 0.0
		for side in sides:
			most = maxf(most, rings[i][side].distance_to(rings[i + 1][side]))
		down.append(down[-1] + most)
	down.append(down[-1] + ends[1].distance_to(rings[-1][0]))
	var place := func(side: float, ring: int) -> Vector2: return Vector2(lerpf(from, to, side / sides), down[ring] / down[-1])
	var group := 0
	for i in rings.size() - 1:
		if i in sharp:
			group += LIDS + 2
		var inside := (_middle(rings[i]) + _middle(rings[i + 1])) * 0.5
		var strip := 0
		for side in sides:
			var next := (side + 1) % sides
			if side in edges:
				strip += 1
			_face(tool, group + strip, [rings[i][side], rings[i][next], rings[i + 1][next], rings[i + 1][side]], inside,
					[place.call(side, i + 1), place.call(side + 1, i + 1), place.call(side + 1, i + 2), place.call(side, i + 2)])
	var heart: Vector3 = (ends[0] + ends[1]) * 0.5
	for side in sides:
		var next := (side + 1) % sides
		_face(tool, LIDS, [ends[0], rings[0][side], rings[0][next]], heart,
				[place.call(side + 0.5, 0), place.call(side, 1), place.call(side + 1, 1)])
		_face(tool, LIDS + 1, [ends[1], rings[-1][side], rings[-1][next]], heart,
				[place.call(side + 0.5, down.size() - 1), place.call(side, down.size() - 2), place.call(side + 1, down.size() - 2)])


## Skin over open lines that all have the same number of points, with a sharp edge along
## each point. The sheet goes along the lines from the one side to the other, and from the
## first line to the last from top to bottom.
func _skin(tool: SurfaceTool, lines: Array[PackedVector3Array], insides: PackedVector3Array, from := 0.0, to := 1.0, group := 0) -> void:
	var last := lines.size() - 1
	var points := lines[0].size()
	var across := PackedFloat64Array([0.0])
	var widest := lines[last / 3]
	for i in points - 1:
		across.append(across[-1] + widest[i].distance_to(widest[i + 1]))
	for i in last:
		for point in points - 1:
			var left := lerpf(from, to, across[point] / across[-1])
			var right := lerpf(from, to, across[point + 1] / across[-1])
			var top := float(i) / last
			var bottom := float(i + 1) / last
			_face(tool, group + point, [lines[i][point], lines[i][point + 1], lines[i + 1][point + 1], lines[i + 1][point]],
					insides[i], [Vector2(left, top), Vector2(right, top), Vector2(right, bottom), Vector2(left, bottom)])


## Points around an oval. The higher the last number, the more it looks like a box.
func _oval(middle: Vector3, right: Vector3, ahead: Vector3, sides: int, boxy := 2.0) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for side in sides:
		var turn := Vector2.from_angle(TAU * side / sides)
		turn = turn.sign() * Vector2(pow(absf(turn.x), 2.0 / boxy), pow(absf(turn.y), 2.0 / boxy))
		ring.append(middle + right * turn.x + ahead * turn.y)
	return ring


func _finish(tool: SurfaceTool) -> ArrayMesh:
	tool.generate_normals()
	tool.index()
	return tool.commit()


func _save(mesh: ArrayMesh, part: String) -> void:
	var failed := ResourceSaver.save(mesh, FOLDER % part, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d corners%s" % [part, mesh.surface_get_array_len(0), "" if failed == OK else ", could not be saved"])
