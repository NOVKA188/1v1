extends "res://tests/fight_case.gd"
## Those who live on the floors below: what each kind of them does, how they find somebody, and
## what gets them. All of it happens in the hall at the bottom, which is wide and empty.

const State := Monster.State

var _plan: FloorPlan
var _floor: BuiltFloor
var _lair: Lair
var _slain: Array = []


## An empty hall with nobody in it but one fighter, who looks ahead.
func _hall(at := Vector3(0.0, 0.0, -12.0), which := FloorPlan.FLOORS + 1, luck := 3) -> void:
	if _floor:
		_floor.free()
	for group: StringName in [Fighter.GROUP, ThrownHead.GROUP]:
		for thing in tree.get_nodes_in_group(group):
			thing.free()
	_plan = FloorPlan.of(luck, which)
	_plan.monsters.clear()
	_floor = BuiltFloor.new(_plan)
	_floor.build_all()
	stage.add_child(_floor)
	var ways := Ways.new(_plan)
	ways.build_all()
	_lair = Lair.new(_plan, ways)
	_floor.add_child(_lair)
	_slain.clear()
	_lair.lost.connect(func(who: Monster, hit: Hit) -> void: _slain.append([who, hit.shooter if hit else null]))
	_target = _friend(at)
	_lair.open()
	await _settle()


func _friend(at: Vector3) -> Dummy:
	var friend: Node3D = FIGHTER.instantiate()
	friend.set_script(Dummy)
	_enter(friend, at - _origin())
	friend.rules.mode = MatchRules.Mode.DESCENT
	friend.was_hit.connect(func(hit: Hit) -> void: _hits.append(hit))
	_hits.clear()
	return friend


func _awake(kind: int, at: Vector3) -> Monster:
	var one := _lair.bring(_lair.monsters.size(), kind, at)
	one.turn_to(State.HUNT)
	return one


func _wound(at: Monster, amount: float, push := Vector3.ZERO, from := Vector3.INF) -> void:
	var hit := Hit.new()
	hit.shooter = _target
	hit.gun = _target.gun()
	hit.amount = amount
	hit.push = push
	hit.from = _target.eyes() if from == Vector3.INF else from
	at.take(hit)


# --- All of them ----------------------------------------------------------


func test_they_sleep_until_somebody_comes_close() -> void:
	await _hall()
	var one := _lair.bring(0, MonsterKind.CRAWLER, Vector3(0.0, 0.0, -28.0))
	await _wait(0.5)
	_check(one.state == State.ASLEEP and one.velocity == Vector3.ZERO, "it does not notice anybody that far away")
	_target.put_at(Vector3(0.0, 0.0, -22.0))
	await _wait(0.8)
	_check(one.is_awake(), "but there it does")


func test_whoever_crouches_gets_closer() -> void:
	await _hall(Vector3(0.0, 0.0, -20.0))
	var one := _lair.bring(0, MonsterKind.CRAWLER, Vector3(0.0, 0.0, -26.0))
	_target._command.slide = true
	await _wait(0.05)
	_target.state.low = true
	_check(_target.state.low, "low on the floor")
	one.think()
	_check(one._wakes_in == INF, "it does not notice them")


func test_a_shot_wakes_everybody_around() -> void:
	await _hall()
	var near := _lair.bring(0, MonsterKind.CRAWLER, Vector3(6.0, 0.0, -22.0))
	var far := _lair.bring(1, MonsterKind.CRAWLER, Vector3(8.0, 0.0, -28.0))
	_target.fired.emit(_target.gun())
	await _wait(0.8)
	_check(near.is_awake(), "whoever is near")
	_check(not far.is_awake(), "but not everybody in the building")


## A place right behind a wall without a door, one on the other side of it, and one behind a door.
func _around_a_wall(plan: FloorPlan) -> Array[Vector3]:
	for room in plan.rooms:
		for side in 4:
			var next := plan.neighbour(room, side)
			if room.is_hallway() or next == null or next.is_hallway() or room.doors.has(side):
				continue
			var out := Vector3(RoomPlan.SIDES[side].x, 0.0, -RoomPlan.SIDES[side].y)
			var here := _open_ground(plan, room, out * 4.0)
			var there := _open_ground(plan, next, out * -4.0)
			for other: int in room.doors:
				var beyond := plan.neighbour(room, other)
				var behind := _open_ground(plan, beyond, Vector3.ZERO) if beyond else here
				if beyond and plan.way_of_noise(here, behind, Lair.NOISE) < INF and plan.way_of_noise(here, there, Lair.NOISE) == INF:
					return [here, there, behind]
	return []


## The open metre closest to that place, seen from the middle of the room.
func _open_ground(plan: FloorPlan, room: RoomPlan, away: Vector3) -> Vector3:
	var at := room.middle + away
	var ground := plan.ground_of(room).map(func(cell: Vector2i) -> Vector3: return plan.place_of(cell))
	return ground.reduce(func(best: Vector3, one: Vector3) -> Vector3: return one if one.distance_to(at) < best.distance_to(at) else best)


func test_a_shot_is_heard_through_doors_but_not_through_walls() -> void:
	var luck := 0
	while luck < 40 and _around_a_wall(FloorPlan.of(luck, 1)).is_empty():
		luck += 1
	await _hall(Vector3.ZERO, 1, luck)
	var places := _around_a_wall(_plan)
	_check(places.size() == 3, "there is such a place")
	_target.put_at(places[0])
	var walled := _lair.bring(0, MonsterKind.THROWER, places[1])
	var behind_door := _lair.bring(1, MonsterKind.THROWER, places[2])
	_check(places[0].distance_to(places[1]) < Lair.NOISE, "%.1f m to the one behind the wall" % places[0].distance_to(places[1]))
	_target.fired.emit(_target.gun())
	await _wait(0.8)
	_check(not walled.is_awake(), "that one sleeps on")
	_check(behind_door.is_awake(), "the one behind the door does not")


func test_they_go_where_the_noise_was() -> void:
	await _hall()
	_lair.tells_all = false
	var one := _lair.bring(0, MonsterKind.CRAWLER, Vector3(0.0, 0.0, -24.0))
	_target.fired.emit(_target.gun())
	_target.put_at(Vector3(18.0, 0.0, -42.0))
	await _wait(2.2)
	_check(one.state == State.SEARCH and one.prey == null, "it does not know who made it")
	_check(one.position.distance_to(Vector3(0.0, 0.0, -12.0)) < 4.0, "but it has a look there")


func test_they_lose_whoever_gets_away() -> void:
	await _hall(Vector3.ZERO, 1)
	var room := _plan.rooms[1]
	_target.put_at(_open_ground(_plan, room, Vector3.LEFT * 4.0))
	var one := _awake(MonsterKind.THROWER, _open_ground(_plan, room, Vector3.RIGHT * 4.0))
	await _wait(0.3)
	_check(one.prey == _target, "it is after somebody")
	_target.put_at(_open_ground(_plan, _plan.rooms.back(), Vector3.ZERO))
	await _wait(Monster.REMEMBERS - 0.5)
	_check(one.prey == _target, "it still knows where they went")
	await _wait_for(func() -> bool: return one.state == State.SEARCH, 6.0)
	_check(one.prey == null and one.state == State.SEARCH, "but not for ever")
	var way := one.gait
	await _wait(6.0)
	_check(one.gait > way + 5.0, "it goes on looking, %.1f m so far" % (one.gait - way))


func test_whoever_looks_into_the_elevator_goes_on_from_there() -> void:
	await _hall(Vector3.ZERO, 1)
	_target.put_at(_open_ground(_plan, _plan.rooms.back(), Vector3.ZERO))
	var one := _awake(MonsterKind.CRAWLER, Vector3(0.0, 0.0, 1.0))
	one.look_for(Vector3.ZERO)
	one.turn_to(State.SEARCH)
	await _wait_for(func() -> bool: return one.position.z < -8.0, 8.0)
	_check(one.position.z < -8.0, "it is at %v" % one.position)
	_check(_plan.room_at(one.goal) != _plan.entry(), "the first room is none that they look for you in")


func test_they_find_whoever_they_come_across() -> void:
	await _hall()
	_lair.tells_all = false
	var one := _awake(MonsterKind.CRAWLER, Vector3(0.0, 0.0, -30.0))
	one.look_for(Vector3(0.0, 0.0, -40.0))
	one.turn_to(State.SEARCH)
	await _wait(0.3)
	_check(one.state == State.SEARCH, "%.1f m are too far to see through the fog" % one.position.distance_to(_target.position))
	_target._command.slide = true
	_target.put_at(one.position + Vector3.BACK * Monster.SEES * 0.7)
	_target.state.low = true
	one.think()
	_check(one.state == State.SEARCH, "somebody low on the floor is hard to find")
	_target.state.low = false
	one.think()
	_check(one.state == State.HUNT and one.prey == _target, "but not somebody who stands there")


func test_whoever_finds_you_tells_those_around() -> void:
	await _hall()
	_lair.tells_all = false
	var one := _awake(MonsterKind.CRAWLER, Vector3(0.0, 0.0, -30.0))
	var friend := _awake(MonsterKind.CRAWLER, Vector3(3.0, 0.0, -31.0))
	var far := _awake(MonsterKind.CRAWLER, Vector3(-19.0, 0.0, -43.0))
	for each: Monster in [one, friend, far]:
		each.turn_to(State.SEARCH)
		each.look_for(each.position)
	_target.put_at(one.position + Vector3.BACK * 14.0)
	one.think()
	_check(one.prey == _target and friend.prey == _target, "both of them come")
	_check(far.prey == null, "whoever is further away does not know")


func test_nobody_sees_anybody_through_all_that_fog() -> void:
	await _hall()
	var one := _awake(MonsterKind.STATUE, Vector3(0.0, 0.0, -12.0 - Murk.HIDES - 2.0))
	_target.look_at_point(one.middle())
	_check(not _lair.is_watched(one), "it may come as long as the fog hides it")
	one.position.z += 4.0
	_check(_lair.is_watched(one), "and stops where somebody can see it")


func test_a_blade_makes_no_noise() -> void:
	await _hall()
	var near := _lair.bring(0, MonsterKind.CRAWLER, Vector3(6.0, 0.0, -22.0))
	_target.fired.emit(Karambit.new())
	await _wait(0.8)
	_check(not near.is_awake(), "it sleeps on")


func test_guns_and_blades_get_them() -> void:
	for kind: int in [MonsterKind.CRAWLER, MonsterKind.STATUE, MonsterKind.THROWER, MonsterKind.BRUTE]:
		await _hall(Vector3(0.0, 0.0, -20.0))
		var one := _lair.bring(0, kind, Vector3(0.0, 0.0, -23.0))
		one.yaw = 0.0
		one.rotation.y = 0.0
		_target.look_at_point(one.middle())
		await _physics_ticks(2)
		var before := one.health
		_target.arsenal[0].shoot(_target, _target.eyes(), (one.middle() - _target.eyes()).normalized(), 1)
		_check(one.health < before, "a shot hurts a %s" % MonsterKind.NAMES[kind])
		var found := Trace.line(_target, one.head() + Vector3.BACK * 3.0, one.head(), _target)
		_check(found.target == one and found.head, "and it has a head")
		_target.put_at(one.position + Vector3.BACK * 1.6)
		one.state = State.REST
		one.clock = 0.0
		var hit := Hit.new()
		hit.amount = Blade.DEADLY if Karambit.new()._is_behind(_target, one) else 1.0
		_check(hit.amount == Blade.DEADLY, "somebody can get behind it")
		hit.shooter = _target
		hit.from = _target.eyes()
		one.take(hit)
		_check(one.down and _slain.size() == 1 and _slain[0][1] == _target, "and a hard strike in the back is enough")


func test_whoever_is_slain_is_gone_after_a_while() -> void:
	await _hall()
	var one := _awake(MonsterKind.CRAWLER, Vector3(0.0, 0.0, -24.0))
	_wound(one, 100.0, Vector3.FORWARD * 10.0)
	_check(one.down and _lair.monsters.size() == 1, "it lies there in pieces")
	await _wait(MonsterBody.LIES + MonsterBody.SHRINKS + 0.2)
	_check(_lair.monsters.is_empty() and not is_instance_valid(one), "and then it is gone")


## All that can be heard of those who live here, by the names of the files.
func _heard() -> Array[String]:
	var names: Array[String] = []
	for sound: AudioStreamPlayer3D in _lair.find_children("*", "AudioStreamPlayer3D", true, false):
		if sound.playing:
			names.append(sound.stream.resource_path.get_file())
	return names


func test_nobody_who_is_dead_makes_a_sound() -> void:
	for kind in MonsterKind.NAMES.size():
		var title := MonsterKind.NAMES[kind]
		# Nobody looks at it while it comes.
		await _hall(Vector3(0.0, 0.0, -24.0))
		var one := _awake(kind, Vector3(0.0, 0.0, -12.0))
		await _wait(0.3)
		for state: State in [State.WARN, State.ATTACK, State.REST]:
			one.turn_to(state)
		_check(not _heard().is_empty(), "%s: you hear it while it lives" % title)
		one.die(null)
		var after := _heard().filter(func(file: String) -> bool: return not file.ends_with("_dies.wav"))
		_check(after.is_empty(), "%s: and then only its end, not %s" % [title, after])
		one.turn_to(State.HUNT)
		one.turn_to(State.WARN)
		after = _heard().filter(func(file: String) -> bool: return not file.ends_with("_dies.wav"))
		_check(after.is_empty(), "%s: whatever it was up to, not %s" % [title, after])


func test_a_push_into_a_hole_gets_them_all() -> void:
	for seed_number in 40:
		var plan := FloorPlan.of(seed_number, 3)
		var rooms := plan.rooms.filter(func(room: RoomPlan) -> bool: return not room.holes.is_empty())
		if rooms.is_empty():
			continue
		await _hall(Vector3.ZERO, 3)
		_plan = plan
		_lair.plan = plan
		var hole: Rect2 = rooms[0].holes[0]
		var middle := hole.get_center()
		var one := _awake(MonsterKind.CRAWLER, Vector3(hole.position.x - 0.4, 0.0, middle.y + 2.0))
		one.prey = null
		_wound(one, 1.0, Vector3(8.0, 3.0, 0.0))
		await _wait_for(func() -> bool: return _slain.size() == 1, 3.0)
		_check(_slain.size() == 1 and _slain[0][1] == _target, "whoever pushed it gets it")
		return


func test_they_find_their_way_through_the_rooms() -> void:
	await _hall(Vector3(0.0, 0.0, 0.0), 2)
	_lair.tells_all = true
	var last: RoomPlan = _plan.rooms.back()
	for kind: int in [MonsterKind.CRAWLER, MonsterKind.BRUTE]:
		var one := _awake(kind, _plan.place_of(_plan.ground_of(last)[0]))
		var took := await _wait_for(func() -> bool: return one.position.distance_to(_target.position) < 5.0, 40.0)
		_check(took < 39.0, "a %s gets from the last room to the elevator" % MonsterKind.NAMES[kind])
		_check(absf(one.position.y - _plan.ground_at(one.position)) < 1.5, "and is never inside of anything")
		one.down = true


func test_crawlers_get_up_to_you() -> void:
	for seed_number in 40:
		var plan := FloorPlan.of(seed_number, 2)
		var containers := plan.rooms.filter(func(room: RoomPlan) -> bool: return room.kind == RoomPlan.Kind.CONTAINERS and room.pieces.size() > 1)
		if containers.is_empty():
			continue
		await _hall(Vector3.ZERO, 2)
		_floor.free()
		_plan = plan
		_floor = BuiltFloor.new(plan)
		_floor.build_all()
		stage.add_child(_floor)
		var ways := Ways.new(plan)
		ways.build_all()
		_lair = Lair.new(plan, ways)
		_floor.add_child(_lair)
		_lair.open()
		await _settle()
		var box: RoomPiece = containers[0].pieces[0]
		_target.put_at(box.at + Vector3.UP * (box.size.y + 0.1))
		var one := _awake(MonsterKind.CRAWLER, _plan.place_of(_plan.ground_of(containers[0])[0]))
		await _wait_for(func() -> bool: return not _hits.is_empty(), 12.0)
		_check(not _hits.is_empty(), "nobody is safe on top of a container")
		_check(one.position.y > 1.0, "it is up there")
		return


# --- One kind after the other ---------------------------------------------


func test_a_crawler_warns_before_it_leaps() -> void:
	await _hall(Vector3(0.0, 0.0, -30.0))
	var one := _awake(MonsterKind.CRAWLER, Vector3(0.0, 0.0, -18.0))
	var took := await _wait_for(func() -> bool: return one.state == State.WARN, 5.0)
	_check(took < 3.0 and _hits.is_empty(), "it comes and crouches")
	took = await _wait_for(func() -> bool: return one.state == State.ATTACK, 5.0)
	_near(took, Crawler.WARNS, 0.03, "seconds to get out of its way")
	await _wait_for(func() -> bool: return one.state == State.REST, 2.0)
	_check(_hits.size() == 1 and _hits[0].monster == MonsterKind.CRAWLER, "it gets whoever stands still, once")
	_near(_target.health, 100.0 - MonsterKind.DAMAGE[MonsterKind.CRAWLER], 0.1, "health left")


func test_whoever_steps_aside_is_not_hit() -> void:
	await _hall(Vector3(0.0, 0.0, -30.0))
	var one := _awake(MonsterKind.CRAWLER, Vector3(0.0, 0.0, -18.0))
	await _wait_for(func() -> bool: return one.state == State.ATTACK, 5.0)
	_target.walk(Vector2(1.0, 0.0))
	_target.jump()
	await _wait_for(func() -> bool: return one.state == State.REST, 2.0)
	_check(_hits.is_empty(), "it flies past")


func test_not_all_of_them_leap_at_once() -> void:
	await _hall(Vector3(0.0, 0.0, -30.0))
	_target.rules.health = 400.0
	_target.health = 400.0
	for i in 9:
		_awake(MonsterKind.CRAWLER, Vector3(i * 1.5 - 6.0, 0.0, -20.0))
	var most := 0
	for i in 600:
		await tree.physics_frame
		var busy := _lair.monsters.values().filter(func(one: Monster) -> bool: return one.state in [State.WARN, State.ATTACK]).size()
		most = maxi(most, busy)
	_check(most == Lair.AT_ONCE[MonsterKind.CRAWLER], "%d at once" % most)


func test_a_push_spoils_the_leap() -> void:
	await _hall(Vector3(0.0, 0.0, -30.0))
	var one := _awake(MonsterKind.CRAWLER, Vector3(0.0, 0.0, -18.0))
	await _wait_for(func() -> bool: return one.state == State.WARN, 5.0)
	_wound(one, 5.0, Vector3(0.0, 5.0, 8.0))
	_check(one.state == State.REST, "it has to get up first")


func test_a_statue_only_moves_while_nobody_looks() -> void:
	await _hall(Vector3(0.0, 0.0, -14.0))
	var one := _awake(MonsterKind.STATUE, Vector3(2.0, 0.0, -26.0))
	_target.look_at_point(one.middle())
	await _wait(1.0)
	_near(one.position.distance_to(Vector3(2.0, 0.0, -26.0)), 0.0, 0.01, "it stands there")
	_target.look_at_point(Vector3(0.0, 1.6, 20.0))
	await _wait(0.6)
	_check(one.position.z > -23.0, "then it comes")
	_target.look_at_point(one.middle())
	await _wait(0.1)
	var at := one.position
	await _wait(0.5)
	_near(one.position.distance_to(at), 0.0, 0.01, "and stops as soon as you look")


func test_a_statue_gets_whoever_never_looks() -> void:
	await _hall(Vector3(0.0, 0.0, -14.0))
	_target.look_at_point(Vector3(0.0, 1.6, 20.0))
	_awake(MonsterKind.STATUE, Vector3(2.0, 0.0, -34.0))
	await _wait_for(func() -> bool: return not _hits.is_empty(), 5.0)
	_check(_hits.size() == 1 and _hits[0].amount == MonsterKind.DAMAGE[MonsterKind.STATUE], "it strikes hard")


func test_statues_take_turns() -> void:
	await _hall(Vector3(0.0, 0.0, -14.0))
	_target.look_at_point(Vector3(0.0, 1.6, 20.0))
	for x: float in [-3.0, 0.0, 3.0]:
		_awake(MonsterKind.STATUE, Vector3(x, 0.0, -28.0))
	await _wait_for(func() -> bool: return not _hits.is_empty(), 5.0)
	await _wait(0.4)
	_check(_hits.size() == 1, "the others wait a moment (%d)" % _hits.size())


func test_a_look_in_the_last_moment_stops_the_strike() -> void:
	await _hall(Vector3(0.0, 0.0, -14.0))
	_target.look_at_point(Vector3(0.0, 1.6, 20.0))
	var one := _awake(MonsterKind.STATUE, Vector3(2.0, 0.0, -34.0))
	await _wait_for(func() -> bool: return one.state == State.WARN, 5.0)
	_target.look_at_point(one.middle())
	await _wait(1.0)
	_check(_hits.is_empty() and one.state == State.WARN, "it stands right in front of you")


func test_a_statue_is_hard_in_front_and_soft_behind() -> void:
	await _hall(Vector3(0.0, 0.0, -14.0))
	var one := _awake(MonsterKind.STATUE, Vector3(0.0, 0.0, -20.0))
	one.yaw = PI
	_wound(one, 40.0)
	_check(one.health == 140.0, "a quarter in front")
	_wound(one, 40.0, Vector3.ZERO, one.position + Vector3(0.0, 1.0, -5.0))
	_check(one.health == 100.0, "and all of it from behind")


func test_a_thrower_throws_its_head_and_waits_for_a_new_one() -> void:
	await _hall(Vector3(0.0, 0.0, -14.0))
	var one := _awake(MonsterKind.THROWER, Vector3(0.0, 0.0, -26.0))
	await _wait_for(func() -> bool: return one.state == State.WARN, 5.0)
	await _wait_for(func() -> bool: return one.state == State.ATTACK, 5.0)
	_check(tree.get_nodes_in_group(ThrownHead.GROUP).size() == 1, "it flies")
	await _wait_for(func() -> bool: return not _hits.is_empty(), 3.0)
	_check(_hits.size() == 1 and _hits[0].monster == MonsterKind.THROWER, "and gets whoever stands still")
	_near(_target.health, 100.0 - MonsterKind.DAMAGE[MonsterKind.THROWER], 0.1, "health left")
	var waited := await _wait_for(func() -> bool: return one.state == State.ATTACK, 8.0)
	_check(waited > Thrower.RESTS, "the next one takes a while")


func test_a_bat_sends_the_head_back() -> void:
	await _hall(Vector3(0.0, 0.0, -14.0))
	var bat := _guns.find_custom(func(gun: Gun) -> bool: return gun is BaseballBat)
	_target.carry([0, bat] as Array[int])
	_target.take_out(bat)
	var one := _awake(MonsterKind.THROWER, Vector3(0.0, 0.0, -26.0))
	await _wait_for(func() -> bool: return not tree.get_nodes_in_group(ThrownHead.GROUP).is_empty(), 5.0)
	var head: ThrownHead = tree.get_nodes_in_group(ThrownHead.GROUP)[0]
	await _wait_for(func() -> bool: return head.position.distance_to(_target.eyes()) < 3.2, 3.0)
	_target.look_at_point(one.middle())
	_target.hold_fire()
	await _wait_for(func() -> bool: return head.turned_by != null, 0.5)
	_check(head.turned_by == _target, "it is theirs now")
	await _wait_for(func() -> bool: return _slain.size() > 0, 2.0)
	_check(_hits.is_empty(), "nobody is hurt")
	_check(_slain.size() == 1 and _slain[0][0] == one, "and it gets whoever threw it")


func test_a_brute_runs_into_walls() -> void:
	await _hall(Vector3(-3.0, 0.0, -38.0))
	var one := _awake(MonsterKind.BRUTE, Vector3(-3.0, 0.0, -28.0))
	await _wait_for(func() -> bool: return one.state == State.ATTACK, 5.0)
	_target.put_at(Vector3(6.0, 0.0, -20.0))
	await _wait_for(func() -> bool: return one.state == State.REST, 3.0)
	_check(_hits.is_empty(), "nobody was in its way")
	_check(one._rests_for == Brute.DIZZY and one.position.z < -40.0, "but the wall was")
	var waited := await _wait_for(func() -> bool: return one.state == State.HUNT, 5.0)
	_near(waited, Brute.DIZZY, 0.05, "seconds in which it does nothing")


func test_a_brute_runs_over_whoever_stays() -> void:
	await _hall(Vector3(-3.0, 0.0, -31.0))
	_awake(MonsterKind.BRUTE, Vector3(-3.0, 0.0, -21.0))
	await _wait_for(func() -> bool: return not _hits.is_empty(), 5.0)
	_check(_hits.size() == 1 and _hits[0].amount == MonsterKind.DAMAGE[MonsterKind.BRUTE], "it hurts")
	_check(_target.state.velocity.length() > 8.0, "and throws them")
	await _wait(1.0)
	_check(_hits.size() == 1, "once")


# --- The biggest one ------------------------------------------------------


func _giant(at := Vector3(0.0, 0.0, -10.0)) -> Giant:
	await _hall(at)
	_plan.monsters.append(FloorPlan.Spot.new(MonsterKind.GIANT, _plan.middle_of_hall()))
	_lair.build_next()
	_floor.supplies.map(func(box: SupplyBox) -> void: box.go_away())
	return _lair.monsters[0]


func test_the_giant_sleeps_until_somebody_comes_close() -> void:
	var giant := await _giant()
	await _wait(0.5)
	_check(giant.state == State.ASLEEP, "there is time to look around")
	_target.put_at(giant.position + Vector3(0.0, 0.0, 8.0))
	await _wait(0.5)
	_check(giant.is_awake(), "but not that close to it")


func test_somebody_in_the_air_gets_over_the_wave() -> void:
	var giant := await _giant()
	giant.turn_to(State.HUNT)
	await _wait_for(func() -> bool: return giant.state == State.ATTACK, 8.0)
	_check(giant.act == Giant.Act.STOMP, "first it stomps")
	await _wait_for(func() -> bool: return not _hits.is_empty(), 3.0)
	_check(_hits.size() == 1 and _hits[0].monster == MonsterKind.GIANT, "whoever just stands there gets it")
	giant = await _giant()
	giant.turn_to(State.HUNT)
	await _wait_for(func() -> bool: return giant.state == State.ATTACK, 8.0)
	var away := _target.position.distance_to(giant.position)
	await _wait((away - 1.5) / StompWave.PACE - 0.35)
	_target.jump()
	await _wait(1.0)
	_check(_hits.is_empty(), "whoever jumps in time does not")


func test_the_beam_follows_and_ends_at_a_post() -> void:
	var giant := await _giant(Vector3(0.0, 0.0, -12.0))
	giant.turn_to(State.HUNT)
	giant.yaw = PI
	giant._begin(Giant.Act.BEAM)
	await _wait_for(func() -> bool: return giant.state == State.ATTACK, 3.0)
	await _wait_for(func() -> bool: return giant.state == State.REST, 6.0)
	_check(_hits.size() > 8, "it burns whoever stands in it, %d times" % _hits.size())
	giant = await _giant(Vector3(12.0, 0.0, -12.0))
	giant.turn_to(State.HUNT)
	giant.yaw = PI
	giant._begin(Giant.Act.BEAM)
	await _wait_for(func() -> bool: return giant.state == State.REST, 8.0)
	_check(_hits.is_empty(), "nobody is hurt behind a post")


func test_it_turns_slowly_enough_to_get_behind_it() -> void:
	var giant := await _giant()
	giant.turn_to(State.HUNT)
	giant.yaw = 0.0
	await _wait(0.6)
	var ahead := giant.ahead().angle_to(_target.position - giant.position)
	_check(ahead > deg_to_rad(90.0), "it still shows its back")


func test_a_strike_in_its_back_spoils_the_beam_and_then_it_spins() -> void:
	var giant := await _giant()
	giant.turn_to(State.HUNT)
	giant._begin(Giant.Act.BEAM)
	await _wait(0.2)
	_target.put_at(giant.position - giant.ahead() * 3.0)
	_wound(giant, Blade.DEADLY)
	_near(giant.health, giant.most_health() - Giant.BACKSTAB, 0.1, "it does not kill it")
	_check(giant.act == Giant.Act.SPIN and not giant._is_beaming(), "no beam any more")
	await _wait_for(func() -> bool: return not _hits.is_empty(), 2.0)
	_check(_hits.size() == 1, "whoever stays gets its arms")
	_check(_target.state.velocity.length() > 8.0, "and flies")


func test_its_back_is_soft_and_no_shot_takes_too_much() -> void:
	var giant := await _giant()
	giant.yaw = 0.0
	var most := giant.health
	_wound(giant, 50.0, Vector3.ZERO, giant.position + Vector3(0.0, 1.0, -8.0))
	_near(giant.health, most - 50.0, 0.1, "in front")
	_wound(giant, 50.0, Vector3.ZERO, giant.position + Vector3(0.0, 1.0, 8.0))
	_near(giant.health, most - 125.0, 0.1, "from behind")
	_wound(giant, 330.0, Vector3.ZERO, giant.position + Vector3(0.0, 1.0, -8.0))
	_near(giant.health, most - 125.0 - Giant.MOST_AT_ONCE, 0.1, "a shot that is enough for three people")


func test_it_calls_the_small_ones_and_brings_new_supplies() -> void:
	var giant := await _giant()
	giant.turn_to(State.HUNT)
	_check(not _floor.supplies.any(func(box: SupplyBox) -> bool: return box.is_there()), "everything is taken")
	_lair.refilled.connect(_floor.refill)
	_wound(giant, 1.0)
	giant.health = giant.most_health() * 0.7
	await _wait_for(func() -> bool: return giant.act == Giant.Act.CALL and giant.state == State.ATTACK, 12.0)
	await _physics_ticks(2)
	_check(_lair.monsters.size() == 1 + Giant.CALLED, "%d are there" % _lair.monsters.size())
	_check(_lair.left() == 1, "but only the big one counts")
	_check(_floor.supplies.all(func(box: SupplyBox) -> bool: return box.is_there()), "there is something to find again")
	_wound(giant, 100.0)
	giant.health = 1.0
	_wound(giant, 1.0)
	_check(_lair.monsters.values().all(func(one: Monster) -> bool: return one.down) and _lair.left() == 0, "all of them fall with it")


func test_the_giant_has_more_health_for_two_of_you() -> void:
	var giant := await _giant()
	var alone := giant.most_health()
	_plan.people = 2
	_near(giant.most_health(), alone * (1.0 + MonsterKind.FOR_EACH_FRIEND), 0.1, "health")


# --- Out of the dark ------------------------------------------------------


func test_some_of_them_come_later_from_out_of_sight() -> void:
	await _hall(Vector3.ZERO, 2)
	var plan := FloorPlan.of(3, 2)
	_plan.monsters = plan.monsters
	while not _lair.is_finished():
		_lair.build_next()
	var all := plan.monsters.size()
	var later := plan.monsters.filter(func(spot: FloorPlan.Spot) -> bool: return spot.wave > 0).size()
	var first := plan.monsters.filter(func(spot: FloorPlan.Spot) -> bool: return spot.wave == 1).size()
	_check(later > first and _lair.monsters.size() == all - later, "%d of %d are not there" % [later, all])
	_check(_lair.left() == all, "but they count")
	await _physics_ticks(3)
	var before := _lair.monsters.keys()
	var dark := [0]
	_lair.sprung.connect(func() -> void: dark[0] += 1)
	_lair.send(1)
	var new_ones := _lair.monsters.values().filter(func(one: Monster) -> bool: return one.number not in before)
	_check(first > 0 and new_ones.size() == first and dark[0] == 1, "%d of them come along with the first thing that is done" % new_ones.size())
	for one: Monster in new_ones:
		var away := one.position.distance_to(_target.position)
		_check(away > 11.0, "one is %.1f m away" % away)
		_check(not Trace.is_clear(_lair, _target.eyes(), one.middle()), "out of sight")
	await _wait(2.2)
	_check(new_ones.all(func(one: Monster) -> bool: return one.is_awake() or one.down), "and all of them are awake")


func test_at_the_end_all_of_them_know_where_you_are() -> void:
	await _hall(Vector3.ZERO, 2)
	_plan.monsters = FloorPlan.of(3, 2).monsters
	while not _lair.is_finished():
		_lair.build_next()
	await _physics_ticks(3)
	_lair.rouse()
	_check(_lair.monsters.size() == _plan.monsters.size(), "nobody is missing")
	await _wait(0.1)
	var small := _lair.monsters.values().filter(func(one: Monster) -> bool: return one.kind == MonsterKind.CRAWLER)
	_check(small.all(func(one: Monster) -> bool: return one.is_awake() or one._wakes_in < Lair.ROUSED), "the small ones come first")
	await _wait(Lair.ROUSED + Lair.LATER.values().max())
	_check(_lair.monsters.values().all(func(one: Monster) -> bool: return one.is_awake() or one.down), "nobody sleeps through it")
	_check(_lair.monsters.values().all(func(one: Monster) -> bool: return one.prey == _target or one.down), "and nobody has to look for you")


func test_some_of_them_never_sleep() -> void:
	await _hall(Vector3.ZERO, 2)
	_plan.monsters = FloorPlan.of(3, 2).monsters
	while not _lair.is_finished():
		_lair.build_next()
	await _wait(0.5)
	var awake := _lair.monsters.values().filter(func(one: Monster) -> bool: return one.is_awake())
	_check(awake.size() == FloorPlan.PACK, "%d walk around" % awake.size())
	_check(awake.all(func(one: Monster) -> bool: return one.state == State.SEARCH and one.prey == null), "and look for somebody")
