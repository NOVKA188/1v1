extends "res://tests/arena_case.gd"
## Checks the map for duels with abilities: fair for both sides, no dead ends, and a drop
## that kills who falls in, but only by mistake or because somebody else wants it.

## From the middle to every one of the outer walls, and how many there are.
const REACH := 27.0
const SIDES := 24
const HILL := 2.0
const GALLERY := 3.0
const TOWER := 5.5
const ISLAND := -2.0
## The red hill is round, like the drop around it. The teal one is its twin.
const RED_HILL := Vector3(0, HILL, -15.5)
const HILL_RADIUS := 9.0
## How fast a wave throws somebody who stands a few steps away from where it starts.
const WAVE := 13.6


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


func test_nobody_can_sit_on_top_of_the_outer_walls() -> void:
	for i in SIDES * 2:
		_check_it_throws_you_back(_towards(i / (SIDES * 2.0)), REACH)


## Not even a wall that somebody puts there shuts anybody off.
func test_every_place_has_a_second_way_in_and_out() -> void:
	_check_every_place_has_a_second_way(2.5)


func test_nobody_sees_across_the_whole_map() -> void:
	_check_the_views(20.0, 40.0, 38.0, 48.0)


func test_both_reach_the_big_health_at_the_same_time() -> void:
	_check_the_big_health_is_fair(32.0)


func test_the_opponent_can_get_to_every_health_pack() -> void:
	for pack: Node3D in tree.get_nodes_in_group(HealthPack.GROUP):
		var spot := _paths.spots[_paths.nearest(pack.global_position)]
		_check(spot.distance_to(pack.global_position) < 0.8, "%s has a place on it" % pack.name)


func test_the_starts_and_the_health_lie_away_from_the_drop() -> void:
	for spawn: Node3D in _spawns():
		_check(_metres_to_death(spawn.global_position, 7.0) >= 4.0, "%s is away from it" % spawn.name)
	for pack: Node3D in tree.get_nodes_in_group(HealthPack.GROUP):
		if pack.name != "BigHealth":
			_check(_metres_to_death(pack.global_position, 5.0) >= 3.0, "%s is away from it" % pack.name)


# --- The drop -------------------------------------------------------------


func test_whoever_runs_over_the_rim_dies_or_gets_to_the_other_side() -> void:
	var deaths := 0
	for bearing in range(50, 220, 10):
		for speed: float in [2.0, 6.0, 9.0, 16.0]:
			var out := _bearing(bearing)
			var sim := _player(RED_HILL + out * (HILL_RADIUS - 1.0), RED_HILL + out * 100.0)
			sim.s.velocity = out * speed
			sim.forward()
			sim.run(0.2)
			sim.forward(0.0)
			sim.run_until(func() -> bool: return _kills(sim) or sim.grounded() and sim.s.position.y < HILL - 0.1, 3.0)
			deaths += int(_kills(sim) == Kind.VOID)
			_check(_kills(sim) == Kind.VOID or sim.grounded(), "towards %d at %.0f m/s to %v" % [bearing, speed, sim.s.position])
	_check(deaths > 30, "%d of them die" % deaths)


func test_a_dash_saves_whoever_runs_over_the_rim() -> void:
	for place: Array in [[RED_HILL + Vector3(7, 0, 0), Vector3.RIGHT], [Vector3(-12, 0, -3.5), Vector3.RIGHT]]:
		var sim := _player(place[0], place[0] + place[1] * 10.0)
		sim.forward()
		_check(sim.run_until(func() -> bool: return not sim.grounded(), 1.0), "over it")
		sim.run(0.1)
		_face(sim, place[0])
		sim.press_dash()
		sim.run(0.5)
		_check(sim.grounded() and sim.s.position.y > place[0].y - 0.1, "and back up from %v" % place[0])


## The way around the back leads along the outer walls: from the gallery down the tail and up
## onto the hill of the other side.
func test_nobody_is_thrown_off_the_way_around_the_back() -> void:
	for stop: Vector3 in [Vector3(-25, GALLERY, -4), Vector3(-25, GALLERY, 3), Vector3(-18, 0.1, 17.5), Vector3(-15.4, 0.6, 19.5),
			Vector3(-11, 1.6, 22.5), Vector3(-6, HILL, 24.5), Vector3(0, HILL, 24), Vector3(6, HILL, 22), Vector3(11, 1.6, 22.5)]:
		for turn in 16:
			var sim := _player(stop, Vector3.ZERO)
			sim.mover.shove(sim.s, (_towards(turn / 16.0) + Vector3.UP * 0.45).normalized() * WAVE)
			sim.run(2.0)
			_check(not _kills(sim), "from %v towards %d of 16" % [stop, turn])


# --- Ways over it ---------------------------------------------------------


func test_a_leap_from_the_hill_crosses_the_arms_of_the_drop() -> void:
	for bearing in range(95, 115, 5):
		for run: Array in [
			# how fast, and whether with a dash
			[9.0, true], [13.0, false],
		]:
			var out := _bearing(bearing)
			var sim := _player(RED_HILL + out * 3.6, RED_HILL + out * 100.0)
			_leap(sim, out, run[0], run[1])
			_check(sim.grounded() and sim.s.position.x > 10.0, "towards %d at %.0f m/s it ends at %v" % [bearing, run[0], sim.s.position])


## From one hill to the other it is thirteen metres, with the island below.
func test_only_an_ability_or_a_perfect_edge_leads_straight_from_hill_to_hill() -> void:
	for speed: float in [9.0, 12.0, 14.0]:
		for is_perfect: bool in [false, true]:
			for dashes: bool in [false, true]:
				var sim := _player(RED_HILL + Vector3(0, 0, 3.2), Vector3(0, 0, 50))
				_leap(sim, Vector3.BACK, speed, dashes, is_perfect)
				var is_over := sim.grounded() and sim.s.position.y > HILL - 0.1 and sim.s.position.z > 6.0
				_check(is_over == (is_perfect and dashes), "at %.0f m/s%s%s it ends at %v" % [
						speed, ", off the very edge" if is_perfect else "", ", with a dash" if dashes else "", sim.s.position])


func test_a_wall_run_leads_along_the_fin_to_the_other_hill() -> void:
	var sim := _player(Vector3(-5.1, HILL, -12.5), Vector3(-8.8, HILL, 0))
	sim.forward()
	sim.run_until(func() -> bool: return sim.s.position.z > -9.2, 1.0)
	sim.press_jump()
	sim.run_until(func() -> bool: return sim.s.mode == Mode.WALL_RUN, 1.0)
	_check(sim.run_until(func() -> bool: return sim.grounded() or _kills(sim), 4.0), "it ends somewhere")
	_check(sim.s.position.y > HILL - 0.1 and sim.s.position.z > 6.0, "up on the other hill (%v)" % sim.s.position)
	_check(sim.time < 3.0, "in %.1f s" % sim.time)


func test_a_wall_run_leads_from_the_gallery_around_the_tail() -> void:
	var sim := _player(Vector3(-24.5, GALLERY, 8), Vector3(-24.6, 0, 20))
	sim.forward()
	var ran := 0.0
	while sim.time < 4.0 and not (ran > 0.5 and sim.grounded()):
		_face(sim, sim.s.position + sim.s.position.cross(Vector3.UP).normalized() * -5.0 + sim.s.position * Vector3(0.1, 0, 0.1))
		if sim.s.position.z > 9.3 and sim.count(Event.JUMP) == 0:
			sim.press_jump()
		sim.tick()
		ran += TICK if sim.s.mode == Mode.WALL_RUN else 0.0
	_check(ran > 1.4, "%.1f s along the wall" % ran)
	_check(sim.s.position.x > -13.0 and sim.s.position.z > 20.0, "around the bend (%v)" % sim.s.position)


func test_jump_pads_lead_to_the_high_ground() -> void:
	var yard := Vector3(-17.4, 0, 8.6)
	var hill := Vector3(6, HILL, -17.7)
	for route: Array in [
		# from, over this pad, to, height there
		[Vector3(-19.6, 0, 5.4), yard, Vector3(-6.0, HILL, 13), HILL],
		[hill + Vector3(2.4, 0, -1.4), hill, Vector3(1.5, TOWER, -15.8), TOWER],
		[hill + Vector3(-2.6, 0, 0.3), hill, Vector3(16.5, 0, -18.5), 0.2],
	]:
		var sim := _player(route[0], route[1])
		sim.forward()
		_check(sim.run_until(func() -> bool: return sim.count(Event.JUMP_PAD) > 0, 2.0), "steps on the pad")
		sim.run_until(func() -> bool:
			_steer_to(sim, route[2])
			return sim.grounded() or _kills(sim), 3.0)
		_near(sim.s.position.y, route[3], 0.25, "height reached from %v towards %v" % [route[0], route[2]])


func test_the_roof_of_the_fin_leads_from_the_tower_to_the_other_hill() -> void:
	var sim := _player(Vector3(0, TOWER, -15.5), Vector3(-6.2, 0, -11.5))
	_check(_walk(sim, [Vector3(-2.2, TOWER, -13.6)]), "to the edge of the tower")
	sim.press_jump()
	_check(_walk(sim, [Vector3(-6.2, 0, -10), Vector3(-6.2, 0, 0), Vector3(-6.2, 0, 11), Vector3(-6.2, 0, 14)]), "over the fin")
	sim.forward(0.0)
	sim.run(0.6)
	_near(sim.s.position.y, HILL, 0.02, "height of the other hill")
	_check(sim.time < 5.0, "in %.1f s" % sim.time)


func test_the_way_down_to_the_big_health_goes_through_the_gate() -> void:
	var sim := _player(_starts()[0].global_position, Vector3.ZERO)
	_check(_walk(sim, [Vector3.ZERO]), "straight on from the start")
	_near(sim.s.position.y, ISLAND, 0.02, "height of the island")
	_check(sim.time < 3.5, "in %.1f s" % sim.time)


# --- The opponent ---------------------------------------------------------


func test_no_way_of_the_opponent_goes_through_a_deadly_place() -> void:
	_check_no_way_leads_into_death(10)


func test_the_opponent_gets_everywhere_alive() -> void:
	_check_the_opponent_gets_everywhere_alive(14.0)


func test_a_good_opponent_does_not_fall_in_by_itself() -> void:
	for area: Rect2 in [Rect2(-28, -28, 28, 56), Rect2(-14, -14, 28, 28)]:
		_check_a_good_opponent_does_not_fall_in(area, 40.0)


# --- Chaos ----------------------------------------------------------------


func test_random_play_never_breaks_out_or_gets_stuck() -> void:
	for seed_value in 14:
		_play_randomly(seed_value, 30.0)


func _is_inside(at: Vector3) -> bool:
	const SLACK := 0.05
	var limit := (REACH - PlayerMover.RADIUS + SLACK) / cos(PI / SIDES)
	return at.is_finite() and at.y > -12.0 and at.y < 50.0 and Vector2(at.x, at.z).length() < limit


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


# --- Helpers --------------------------------------------------------------


## One metre that way on a compass: 0 is north and 90 east.
func _bearing(degrees: float) -> Vector3:
	return _towards(-degrees / 360.0)


## Runs that way at that speed and jumps a good step before the rim, or with the last bit of
## ground under the feet. A dash comes on top once the jump goes down again.
func _leap(sim: Sim, way: Vector3, speed: float, dashes: bool, is_perfect := false) -> void:
	sim.s.velocity = way * speed
	sim.forward()
	var early := TICK * 1.5 if is_perfect else 0.13
	sim.run_until(func() -> bool:
		var feet := sim.s.position - way * PlayerMover.RADIUS + sim.s.velocity * early + Vector3.UP * 0.5
		return not _blocked(feet, feet + Vector3.DOWN), 2.0)
	sim.press_jump()
	sim.run(0.3)
	if dashes:
		sim.press_dash()
	sim.run_until(func() -> bool: return sim.grounded() or _kills(sim), 3.0)


## Runs from one stop to the next. Returns false if one of them takes too long.
func _walk(sim: Sim, stops: Array) -> bool:
	sim.forward()
	for stop: Vector3 in stops:
		var there := sim.run_until(func() -> bool:
			_face(sim, stop)
			return Vector2(sim.s.position.x - stop.x, sim.s.position.z - stop.z).length() < 0.8, 5.0)
		if not there:
			return false
	return true
