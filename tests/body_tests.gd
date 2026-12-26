extends "res://tests/fight_case.gd"
## Every weapon leaves a dead body of its own kind. The shooter stands in the middle, and
## whoever dies further along +x.

const FAR := 8.0
const CLOSE := 1.6
## What still hangs together after so many bullets, out of eleven parts.
const LEFT_OVER := [9, 7, 5, 3, 2, 1]


## Somebody whose own game is another one. This one only hears that they died.
class Told extends "res://tests/dummy.gd":
	func decides_hits() -> bool:
		return false


func test_every_weapon_leaves_something_else() -> void:
	var kinds := _guns.map(func(gun: Gun) -> GDScript: return gun.leaves)
	for which in _guns.size():
		_check(kinds.count(kinds[which]) == 1, "%s: a kind of its own" % _guns[which].title)
		var body := await _kill(which)
		_check(body.get_script() == kinds[which], "and that is what you see")
	var fall := Hit.new()
	fall.gun = _guns[KATANA]
	fall.place = DeadlyPlace.Kind.VOID
	_check(fall.leaves() == LostBody, "but nobody who falls into the void breaks")


func test_all_of_it_stays_on_the_floor_and_is_soon_gone() -> void:
	for which in _guns.size():
		var body := await _kill(which)
		var lowest := INF
		for i in 7:
			await _wait(0.2)
			for piece in body.pieces:
				lowest = minf(lowest, piece.global_position.y)
				_check(piece.collision_layer == 0, "in nobody's way")
		_check(lowest > -0.05, "%s: never below the floor (%.2f)" % [_guns[which].title, lowest])
		await _wait(Fighter.RESPAWN_TIME - 1.4 + DeadBody.SHRINK + 0.1)
		_check(_bodies().is_empty() and _things("Remains").is_empty(), "nothing is left when they are back")


func test_what_a_blast_throws_high_up_does_not_sink_as_if_in_water() -> void:
	var piece := (await _kill(ROCKETS)).pieces[0]
	_target.stay_down(5.0)
	piece.linear_velocity = Vector3.UP * 24.0
	var fastest := 0.0
	for tick in 4 * 120:
		await tree.physics_frame
		fastest = maxf(fastest, -piece.linear_velocity.y)
	_check(fastest > 15.0, "it comes down about as fast as it went up (%.0f m/s)" % fastest)


## Some come to make fun of them, and their own view goes along with it.
func test_it_is_easy_to_find_as_long_as_they_are_down() -> void:
	for which in _guns.size():
		await _face_off(CLOSE if which in BLADES else FAR)
		for fighter: Fighter in [_shooter, _target]:
			fighter.state.position.y += 3.0
			fighter.position = fighter.state.position
		_target.state.velocity = Vector3(0, 2, 9)
		var body := await _finish(which)
		_target.stay_down(6.0)
		var title := _guns[which].title
		await _wait(4.0)
		_check(is_instance_valid(body) and _target.lies_at() == body.place(), "%s: it is still there" % title)
		_between(_target.lies_at().y, 0.0, 1.2, "%s: on the floor, at this height" % title)
		var speeds := body.pieces.map(func(piece: Remains) -> float: return 0.0 if piece.freeze else piece.linear_velocity.length())
		_check(speeds.is_empty() or speeds.max() < 0.2, "%s: at rest: %s" % [title, speeds])
		var parts := body.pieces.map(func(piece: Remains) -> float: return piece.global_position.distance_to(body.place()))
		_check(parts.is_empty() or parts.min() < 0.7, "%s: some of it is right there: %s" % [title, parts])
		_target.appear_at(_target.spawn)
		await _wait(DeadBody.SHRINK + 0.1)
		_check(_bodies().is_empty() and _things("Remains").is_empty(), "but not when they are back")


func test_nothing_flashes_in_your_own_face() -> void:
	for own: bool in [false, true]:
		for which: int in [RIFLE, SHOTGUN, EAGLE, KARAMBIT, BUTTERFLY, REVOLVER, BAT]:
			for body in _bodies():
				body.free()
			await _face_off(CLOSE)
			_target.get_node("Effects").own = own
			var flashes := [0]
			var count := func(thing: Node) -> void: flashes[0] += int(thing is MeshInstance3D)
			stage.child_entered_tree.connect(count)
			_target.die(_hit(which))
			await _wait(0.5)
			stage.child_entered_tree.disconnect(count)
			_check(flashes[0] == 0 if own else flashes[0] > 0, "%s: %d, own %s" % [_guns[which].title, flashes[0], own])


## The hit has already pushed them where they are at home. Everywhere else it has not.
func test_it_flies_the_same_way_in_every_game() -> void:
	for which: int in [RIFLE, EAGLE, ROCKETS]:
		var speeds: Array[Vector3] = []
		for script: GDScript in [Dummy, Told]:
			await _empty_floor()
			_shooter = _fighter(Vector3.ZERO)
			_target = _fighter(Vector3(FAR, 0, 0), script)
			await _wait(0.1)
			_target.state.velocity = Vector3(0, 0, 6)
			var hit := _hit(which)
			hit.amount = 1000.0
			hit.push = Vector3(5, 1, 0)
			if script == Dummy:
				_target.take(hit)
			else:
				_target.die(hit)
			speeds.append(_target.dead_body.velocity)
		_check(speeds[0].is_equal_approx(speeds[1]), "%s: %s and %s" % [_guns[which].title, speeds[0], speeds[1]])


# --- Guns -----------------------------------------------------------------


func test_a_rifle_leaves_a_limp_body_full_of_holes() -> void:
	var body := await _kill(RIFLE)
	var before := _middle(body)
	_check(_holes(body) == LimpBody.HOLES, "%d holes" % _holes(body))
	await _wait(1.2)
	_check(_width(body) < 1.9, "in one piece, %.2f m from end to end" % _width(body))
	_check(_middle(body).y < 0.45 and _middle(body).x > before.x + 0.2, "on its back")


func test_a_shotgun_leaves_two_legs_that_stand_for_a_moment() -> void:
	var body := await _kill(SHOTGUN)
	var legs := body.pieces.slice(-2)
	var bits := body.pieces.slice(0, -2)
	_check(bits.size() >= 12, "the upper half is %d bits" % bits.size())
	var upright := legs.map(func(leg: Remains) -> Basis: return leg.global_basis)
	await _wait(0.25)
	for i in 2:
		_check(legs[i].global_basis.is_equal_approx(upright[i]), "a leg still stands")
	_check(_middle(body, bits).x > _middle(body, legs).x + 1.0, "the bits fly on")
	# Now and then one of them takes its time.
	await _wait(1.6)
	_check(legs.all(func(leg: Remains) -> bool: return leg.global_position.y < 0.3), "then the legs fall over")


func test_a_rocket_leaves_black_pieces_that_smoke() -> void:
	var body := await _kill(ROCKETS)
	_check(body.skin.get_shader_parameter(&"soot") > 0.5, "more than half of it is black")
	_check(body.find_children("*", "CPUParticles3D", true, false).size() >= 3, "some of them smoke")
	for piece in body.pieces:
		_check((piece.global_position - body.hit.from).dot(piece.linear_velocity) > 0.0, "away from the blast")


func test_a_grenade_throws_them_high_up() -> void:
	for ceiling: float in [0.0, 3.4]:
		await _face_off(FAR)
		if ceiling:
			_block(Vector3(FAR, ceiling, 0), Vector3(12, 1, 12))
			await _settle()
		var body := await _finish(GRENADES)
		_check(body.pieces.size() == 1, "in one piece")
		var highest := 0.0
		var whole := body.pieces[0]
		var seconds := 0.0
		while is_instance_valid(whole) and seconds < 2.0:
			highest = maxf(highest, whole.global_position.y)
			seconds += TICK
			await _physics_ticks(1)
		var count := body.pieces.size()
		_check(count > 8, "it comes apart after %.2f s" % seconds)
		await _physics_ticks(roundi(HurledBody.SECONDS_UP / TICK))
		_check(body.pieces.size() == count, "but only once")
		if ceiling:
			_check(highest < ceiling and seconds < 0.6, "at the ceiling (%.1f m)" % highest)
		else:
			_between(highest, 3.8, 5.5, "at the top")


func test_a_rail_gun_burns_them_away_from_where_it_hit() -> void:
	for at_head: bool in [false, true]:
		var body := await _kill(RAIL, at_head)
		var from: Vector3 = body.middle + body.skin.get_shader_parameter(&"burns_from")
		_between(from.distance_to(_target.head() if at_head else _target.middle()), 0.0, 0.5, "it starts at the hit")
		_between(body.skin.get_shader_parameter(&"burnt"), 0.05, 0.3, "with a hole")
		var furthest := 0.0
		for look: MeshInstance3D in body.looks.values():
			for end in DeadBody._ends(look):
				furthest = maxf(furthest, from.distance_to(end) + look.mesh.radius)
		await _wait(DissolvedBody.BURNS)
		_check(body.skin.get_shader_parameter(&"burnt") > furthest + 0.2, "until nothing is left, %.1f m away" % furthest)


func test_a_plasma_gun_leaves_a_puddle() -> void:
	var body := await _kill(PLASMA)
	await _wait(0.3)
	var puddle := body.pieces[-1]
	_check(body.pieces.size() == 2 and _middle(body, [puddle]).distance_to(_target.position) < 0.2, "at their feet")
	await _wait(MeltedBody.MELTS)
	_check(body.skin.get_shader_parameter(&"melted") == 1.0, "which is all that is left of them")
	_between(_reach(puddle), 0.4, 0.9, "how wide it is")


func test_a_puddle_ends_where_the_floor_does() -> void:
	await _face_off(FAR)
	_block(Vector3(FAR + 1.4, 0, 0), Vector3(3, 1, 6))
	await _settle()
	_target.state.position = _origin() + Vector3(FAR + 0.1, 1.01, 0)
	_target.position = _target.state.position
	await _wait(0.1)
	var body := await _finish(PLASMA)
	await _wait(0.4)
	var puddle: Node3D = body.pieces[-1]
	_near(puddle.global_position.y, 1.0, 0.05, "it lies up there")
	puddle = puddle.looks
	puddle.scale = Vector3.ONE
	var leftmost := INF
	for shape: MeshInstance3D in puddle.get_children():
		leftmost = minf(leftmost, (shape.global_transform * shape.get_aabb()).position.x)
	_check(leftmost > _origin().x + FAR - 0.15, "none of it hangs in the air (%.2f)" % (leftmost - FAR))


func test_a_desert_eagle_throws_them_back() -> void:
	var body := await _kill(EAGLE)
	var before := _middle(body)
	_check(_holes(body) == 1, "one hole")
	await _wait(1.2)
	_check(_middle(body).x > before.x + 2.5, "%.1f m further" % (_middle(body).x - before.x))
	_check(_width(body) < 1.9, "in one piece")


func test_without_its_head_a_body_stands_and_sinks_down() -> void:
	var body := await _kill(EAGLE, true)
	var head := body.pieces[0]
	_check(_is_head(head) and head.linear_velocity.y > 4.0, "the head flies up")
	await _wait(0.2)
	_between(_middle(body, [body.pieces[1]]).y, 0.8, 1.0, "how high its middle is while it stands")
	await _wait(0.5)
	var trunk := _piece_with(body, &"Trunk")
	_between(trunk.global_position.y, 0.35, 0.95, "how high the trunk is on its knees")
	_check(trunk.lock_rotation, "upright")
	await _wait(0.8)
	_check(trunk.global_position.y < 0.45, "and then it falls over")


func test_each_bullet_of_a_revolver_knocks_one_part_off() -> void:
	for bullets in range(1, Revolver.CHAMBERS + 1):
		var body := await _kill(REVOLVER, false, bullets)
		await _wait(0.4)
		_check(body.looks.size() == LEFT_OVER[bullets - 1], "%d bullets: %d parts still hang together" % [bullets, body.looks.size()])
		await _wait(1.0)
		_check(absf(_piece_with(body, &"Trunk").global_basis.y.y) < 0.7, "%d bullets: the rest falls over" % bullets)
	var beheaded := await _kill(REVOLVER, true)
	await _wait(0.1)
	_check(not beheaded.looks.has(&"Head") and beheaded.looks.size() == 10, "a shot at the head takes only that")
	_guns[REVOLVER].push = 0.0
	var same := await _kill(REVOLVER, false, 3)
	await _wait(0.4)
	_check(same.looks.size() == LEFT_OVER[2], "without a push it goes by how many left")
	_guns[REVOLVER].push = 1.5


func test_a_head_shot_shows_with_every_gun() -> void:
	for which: int in [RIFLE, RAIL, EAGLE, REVOLVER]:
		var body := await _kill(which, true)
		var heads := body.pieces.filter(_is_head)
		_check(heads.size() == 1 and heads[0].linear_velocity.y > 1.0, "%s: the head flies off" % _guns[which].title)


func test_a_stab_in_the_back_leaves_the_head_on() -> void:
	for which in BLADES:
		await _face_off(CLOSE)
		var hit := _hit(which)
		hit.is_special = true
		_target.die(hit)
		await _wait(1.0)
		_check(not _bodies()[0].pieces.any(func(piece: Remains) -> bool: return _is_head(piece) and piece.global_position.y > 1.5),
				"%s" % _guns[which].title)


# --- Melee weapons --------------------------------------------------------


func test_a_karambit_leaves_slices() -> void:
	var body := await _kill(KARAMBIT)
	_check(body.pieces.size() >= SlicedBody.CLAWS + 1, "at least four (%d)" % body.pieces.size())
	_check(body.pieces.all(func(piece: Remains) -> bool: return piece.freeze), "for a moment nothing happens")
	await _wait(0.4)
	_check(body.pieces.any(func(piece: Remains) -> bool: return piece.global_position.z > _origin().z + 0.15)
			and body.pieces.any(func(piece: Remains) -> bool: return piece.global_position.z < _origin().z - 0.15), "to both sides")


func test_a_butterfly_knife_leaves_a_body_that_tips_over() -> void:
	var body := await _kill(BUTTERFLY)
	var before := body.middle
	await _wait(0.5)
	_check(_holes(body) == StabbedBody.STABS, "%d stabs" % _holes(body))
	await _wait(0.25)
	var trunk := _piece_with(body, &"Trunk")
	_between(trunk.global_position.y, 0.35, 0.95, "how high the trunk is on its knees")
	await _wait(0.75)
	_check(_piece_with(body, &"Head").global_position.x < before.x, "towards whoever did it")
	_check(_width(body) < 1.9, "in one piece")


func test_a_bat_leaves_a_star_in_the_sky() -> void:
	var body := await _kill(BAT)
	_check(body.pieces.size() == 1, "in one piece")
	var before := _middle(body)
	await _wait(BattedBody.FLIES * 0.5)
	var way := _middle(body) - before
	_check(way.x > 15.0 and way.y > 6.0, "up and away (%s)" % way)
	_check(_stars() == 0, "no star yet")
	await _wait(BattedBody.FLIES * 0.5 + 0.1)
	_check(_stars() == 1 and body.pieces.is_empty(), "nothing but a star is left")
	await _wait(Effects.STAR_SECONDS)
	_check(_stars() == 0, "and soon that is gone, too")


func test_nobody_flies_through_a_wall_or_a_roof() -> void:
	for case: Array in [["a wall", Vector3(12, 0, 0), Vector3(1, 12, 40)], ["a roof", Vector3(0, 6, 0), Vector3(80, 1, 40)]]:
		await _face_off(CLOSE)
		_block(case[1], case[2])
		await _settle()
		var body := await _finish(BAT)
		var before := _middle(body)
		await _wait(0.5)
		if case[0] == "a wall":
			var way := _middle(body) - before
			_check(body.pieces.size() == 1 and way.y > way.x * 0.9, "steeply over %s (%s)" % [case[0], way])
		else:
			_check(body.pieces.size() > 1, "they go limp under %s" % case[0])
			_check(body.pieces.all(func(piece: Remains) -> bool: return piece.global_position.y < 6.0), "and stay there")
			await _wait(1.0)
			_check(_stars() == 0, "without a star")


# --- Helpers --------------------------------------------------------------


func _stars() -> int:
	return _things("MeshInstance3D").filter(func(thing: MeshInstance3D) -> bool:
		var look := thing.material_override as ShaderMaterial
		return look and look.shader == Effects.STAR_SHAPE).size()


## The target takes a last hit from that. One tick later it has come apart.
func _kill(which: int, special := false, bullets := 1) -> DeadBody:
	await _face_off(CLOSE if which in BLADES else FAR)
	return await _finish(which, special, bullets)


func _finish(which: int, special := false, bullets := 1) -> DeadBody:
	for body in _bodies():
		body.free()
	_target.health = 1.0
	_shooter.look_at_point(_target.middle())
	_shooter.guns.burst = bullets
	_shooter.zoomed = 1.0
	if _guns[which] is Launcher:
		_guns[which].burst(_target.middle() + Vector3(-0.5, -0.4, 0), _shooter, _target)
	else:
		_shoot(which, _target.head() if special else _target.middle())
	await _physics_ticks(2)
	return _bodies()[0]


func _fighter(at: Vector3, script: GDScript = Dummy) -> Dummy:
	var fighter: Node3D = FIGHTER.instantiate()
	fighter.set_script(script)
	_enter(fighter, at)
	return fighter


func _hit(which: int) -> Hit:
	var hit := Hit.new()
	hit.shooter = _shooter
	hit.gun = _guns[which]
	hit.from = _shooter.eyes()
	return hit


func _bodies() -> Array[DeadBody]:
	var bodies: Array[DeadBody] = []
	bodies.assign(_things("DeadBody"))
	return bodies


func _things(type: String) -> Array[Node]:
	return stage.find_children("*", type, true, false).filter(func(thing: Node) -> bool: return not thing.is_queued_for_deletion())


func _holes(body: DeadBody) -> int:
	return Array(body.skin.get_shader_parameter(&"holes")).filter(func(hole: Vector4) -> bool: return hole.w > 0.0).size()


func _middle(body: DeadBody, of: Array = body.pieces) -> Vector3:
	var sum := Vector3.ZERO
	for piece: Remains in of:
		sum += piece.global_position / of.size()
	return sum


## Metres between the two pieces that are the furthest apart.
func _width(body: DeadBody) -> float:
	var most := 0.0
	for a in body.pieces:
		for b in body.pieces:
			most = maxf(most, a.global_position.distance_to(b.global_position))
	return most


func _reach(puddle: Remains) -> float:
	return puddle.looks.get_child(0).get_aabb().size.x * 0.5


func _is_head(piece: Remains) -> bool:
	return piece.looks.get_child_count() == 1 and piece.looks.get_child(0).mesh is SphereMesh


func _piece_with(body: DeadBody, title: StringName) -> Remains:
	return body.looks[title].get_parent().get_parent()
