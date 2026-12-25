extends "res://tests/arena_case.gd"
## Checks the map for duels with abilities: fair for both sides, no dead ends, and a drop
## that kills who falls in, but only by mistake or because somebody else wants it.

## From the middle to every one of the outer walls, and how many there are.
const REACH := 27.0
const SIDES := 24


func prepare() -> void:
	await _open("yin_yang")


# --- Layout ---------------------------------------------------------------


func test_both_sides_are_equal() -> void:
	_check_both_sides_are_equal("ArenaBlock", [&"size", &"shape", &"corners"], 300)
	_check_both_sides_are_equal("ArenaPad", [&"size", &"kind"], 8)
	_check_both_sides_are_equal("HealthPack", [&"amount", &"most", &"back_after"], 5)
	_check_both_sides_are_equal("DeadlyPlace", [&"size", &"kind"], 3)


func test_spawns_are_solid_and_hidden_from_each_other() -> void:
	_check_the_starts()


func test_every_place_has_a_second_way_in_and_out() -> void:
	_check_every_place_has_a_second_way()


func test_nobody_sees_across_the_whole_map() -> void:
	_check_the_views(20.0, 40.0, 38.0, 48.0)


func test_both_reach_the_big_health_at_the_same_time() -> void:
	_check_the_big_health_is_fair(32.0)


func test_the_opponent_can_get_to_every_health_pack() -> void:
	for pack: Node3D in tree.get_nodes_in_group(HealthPack.GROUP):
		var spot := _paths.spots[_paths.nearest(pack.global_position)]
		_check(spot.distance_to(pack.global_position) < 0.8, "%s has a place on it" % pack.name)


# --- How it looks ---------------------------------------------------------


## The round rims are made of many pieces, so any gap or spike would show up again and again.
func test_the_white_lines_run_evenly_along_every_edge() -> void:
	var checked := 0
	for block: ArenaBlock in _arena.find_children("*", "ArenaBlock", true, false):
		if block.shape in [ArenaBlock.Shape.PILLAR, ArenaBlock.Shape.BOX] or not block.has_trim():
			continue
		var mesh := BlockMesh.new()
		mesh.add(block, Transform3D.IDENTITY)
		for face: BlockMesh.Face in BlockMesh._faces_of(block):
			for i in face.points.size():
				var a := face.points[i]
				var b := face.points[(i + 1) % face.points.size()]
				if not face.trims[i] or a.distance_to(b) < 0.3:
					continue
				var inwards := face.normal.cross(a.direction_to(b))
				for share: float in [0.1, 0.5, 0.9]:
					var off := _metres_to_a_line(mesh, a.lerp(b, share) + inwards * 0.03, face.normal)
					checked += 1
					if absf(off - 0.03) > 0.002:
						_check(false, "%s: %.3f m from the edge the line thinks it is %.3f m" % [block.name, 0.03, off])
	_check(checked > 500, "%d places next to an edge" % checked)


## What the mesh says there, on the side that looks this way.
func _metres_to_a_line(mesh: BlockMesh, at: Vector3, normal: Vector3) -> float:
	for i in range(0, mesh._points.size(), 3):
		var a := mesh._points[i]
		var b := mesh._points[i + 1]
		var c := mesh._points[i + 2]
		if (mesh._normals[i].dot(normal) < 0.999 or absf((a - at).dot(normal)) > 0.001
				or (b - a).cross(c - a).length() < 0.0001):
			continue
		var share := Geometry3D.get_triangle_barycentric_coords(at, a, b, c)
		if share.x > -0.001 and share.y > -0.001 and share.z > -0.001:
			return share.dot(Vector3(mesh._edges[i].x, mesh._edges[i + 1].x, mesh._edges[i + 2].x))
	return INF
