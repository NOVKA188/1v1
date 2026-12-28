extends "res://tests/fight_case.gd"
## Those who live on the floors below: what each kind of them does, how they find somebody, and
## what gets them. All of it happens in the hall at the bottom, which is wide and empty.

const State := Monster.State

var _plan: FloorPlan
var _floor: BuiltFloor
var _lair: Lair
var _slain: Array = []


## An empty hall with nobody in it but one fighter, who looks ahead.
func _hall(at := Vector3(0.0, 0.0, -12.0), which := FloorPlan.FLOORS + 1) -> void:
	if _floor:
		_floor.free()
	for group: StringName in [Fighter.GROUP, ThrownHead.GROUP]:
		for thing in tree.get_nodes_in_group(group):
			thing.free()
	_plan = FloorPlan.of(3, which)
	_plan.monsters.clear()
	_floor = BuiltFloor.new(_plan)
	_floor.build_all()
	stage.add_child(_floor)
	var ways := Ways.new(_plan)
	ways.build_all()
	_lair = Lair.new(_plan, ways)
	_floor.add_child(_lair)
	_slain.clear()
	_lair.lost.connect(func(who: Monster, by: Fighter) -> void: _slain.append([who, by]))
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


func _until(what: Callable, longest: float) -> float:
	var ticks := 0
	while not what.call() and ticks < longest * 120.0:
		await tree.physics_frame
		ticks += 1
	return ticks / 120.0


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
	var near := _lair.bring(0, MonsterKind.CRAWLER, Vector3(8.0, 0.0, -24.0))
	var far := _lair.bring(1, MonsterKind.CRAWLER, Vector3(14.0, 0.0, -44.0))
	_target.fired.emit(_target.gun())
	await _wait(0.8)
	_check(near.is_awake(), "whoever is near")
	_check(not far.is_awake(), "but not everybody in the building")


func test_a_blade_makes_no_noise() -> void:
	await _hall()
	var near := _lair.bring(0, MonsterKind.CRAWLER, Vector3(8.0, 0.0, -24.0))
	_target.fired.emit(Karambit.new())
	await _wait(0.8)
	_check(not near.is_awake(), "it sleeps on")


func test_guns_and_blades_get_them() -> void:
	for kind: int in Lair.KINDS:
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
		await _until(func() -> bool: return _slain.size() == 1, 3.0)
		_check(_slain.size() == 1 and _slain[0][1] == _target, "whoever pushed it gets it")
		return


func test_they_find_their_way_through_the_rooms() -> void:
	await _hall(Vector3(0.0, 0.0, 0.0), 2)
	var last: RoomPlan = _plan.rooms.back()
	for kind: int in [MonsterKind.CRAWLER, MonsterKind.BRUTE]:
		var one := _awake(kind, _plan.place_of(_plan.ground_of(last)[0]))
		var took := await _until(func() -> bool: return one.position.distance_to(_target.position) < 5.0, 40.0)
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
		await _until(func() -> bool: return not _hits.is_empty(), 12.0)
		_check(not _hits.is_empty(), "nobody is safe on top of a container")
		_check(one.position.y > 1.0, "it is up there")
		return


# --- One kind after the other ---------------------------------------------


func test_a_crawler_warns_before_it_leaps() -> void:
	await _hall(Vector3(0.0, 0.0, -30.0))
	var one := _awake(MonsterKind.CRAWLER, Vector3(0.0, 0.0, -18.0))
	var took := await _until(func() -> bool: return one.state == State.WARN, 5.0)
	_check(took < 3.0 and _hits.is_empty(), "it comes and crouches")
	took = await _until(func() -> bool: return one.state == State.ATTACK, 5.0)
	_near(took, Crawler.WARNS, 0.03, "seconds to get out of its way")
	await _until(func() -> bool: return one.state == State.REST, 2.0)
	_check(_hits.size() == 1 and _hits[0].monster == MonsterKind.CRAWLER, "it gets whoever stands still, once")
	_near(_target.health, 100.0 - MonsterKind.DAMAGE[MonsterKind.CRAWLER], 0.1, "health left")


func test_whoever_steps_aside_is_not_hit() -> void:
	await _hall(Vector3(0.0, 0.0, -30.0))
	var one := _awake(MonsterKind.CRAWLER, Vector3(0.0, 0.0, -18.0))
	await _until(func() -> bool: return one.state == State.ATTACK, 5.0)
	_target.walk(Vector2(1.0, 0.0))
	_target.jump()
	await _until(func() -> bool: return one.state == State.REST, 2.0)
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
	_check(most == Lair.AT_ONCE, "%d at once" % most)


func test_a_push_spoils_the_leap() -> void:
	await _hall(Vector3(0.0, 0.0, -30.0))
	var one := _awake(MonsterKind.CRAWLER, Vector3(0.0, 0.0, -18.0))
	await _until(func() -> bool: return one.state == State.WARN, 5.0)
	_wound(one, 5.0, Vector3(0.0, 5.0, 8.0))
	_check(one.state == State.REST, "it has to get up first")


func test_a_statue_only_moves_while_nobody_looks() -> void:
	await _hall(Vector3(0.0, 0.0, -14.0))
	var one := _awake(MonsterKind.STATUE, Vector3(2.0, 0.0, -34.0))
	_target.look_at_point(one.middle())
	await _wait(1.0)
	_near(one.position.distance_to(Vector3(2.0, 0.0, -34.0)), 0.0, 0.01, "it stands there")
	_target.look_at_point(Vector3(0.0, 1.6, 20.0))
	await _wait(0.6)
	_check(one.position.z > -31.0, "then it comes")
	_target.look_at_point(one.middle())
	await _wait(0.1)
	var at := one.position
	await _wait(0.5)
	_near(one.position.distance_to(at), 0.0, 0.01, "and stops as soon as you look")


func test_a_statue_gets_whoever_never_looks() -> void:
	await _hall(Vector3(0.0, 0.0, -14.0))
	_target.look_at_point(Vector3(0.0, 1.6, 20.0))
	_awake(MonsterKind.STATUE, Vector3(2.0, 0.0, -34.0))
	await _until(func() -> bool: return not _hits.is_empty(), 5.0)
	_check(_hits.size() == 1 and _hits[0].amount == MonsterKind.DAMAGE[MonsterKind.STATUE], "it strikes hard")


func test_a_look_in_the_last_moment_stops_the_strike() -> void:
	await _hall(Vector3(0.0, 0.0, -14.0))
	_target.look_at_point(Vector3(0.0, 1.6, 20.0))
	var one := _awake(MonsterKind.STATUE, Vector3(2.0, 0.0, -34.0))
	await _until(func() -> bool: return one.state == State.WARN, 5.0)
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
	await _until(func() -> bool: return one.state == State.WARN, 5.0)
	await _until(func() -> bool: return one.state == State.ATTACK, 5.0)
	_check(tree.get_nodes_in_group(ThrownHead.GROUP).size() == 1, "it flies")
	await _until(func() -> bool: return not _hits.is_empty(), 3.0)
	_check(_hits.size() == 1 and _hits[0].monster == MonsterKind.THROWER, "and gets whoever stands still")
	_near(_target.health, 100.0 - MonsterKind.DAMAGE[MonsterKind.THROWER], 0.1, "health left")
	var waited := await _until(func() -> bool: return one.state == State.ATTACK, 8.0)
	_check(waited > Thrower.RESTS, "the next one takes a while")


func test_a_bat_sends_the_head_back() -> void:
	await _hall(Vector3(0.0, 0.0, -14.0))
	var bat := _guns.find_custom(func(gun: Gun) -> bool: return gun is BaseballBat)
	_target.carry([0, bat] as Array[int])
	_target.take_out(bat)
	var one := _awake(MonsterKind.THROWER, Vector3(0.0, 0.0, -26.0))
	await _until(func() -> bool: return not tree.get_nodes_in_group(ThrownHead.GROUP).is_empty(), 5.0)
	var head: ThrownHead = tree.get_nodes_in_group(ThrownHead.GROUP)[0]
	await _until(func() -> bool: return head.position.distance_to(_target.eyes()) < 3.2, 3.0)
	_target.look_at_point(one.middle())
	_target.hold_fire()
	await _until(func() -> bool: return head.turned_by != null, 0.5)
	_check(head.turned_by == _target, "it is theirs now")
	await _until(func() -> bool: return _slain.size() > 0, 2.0)
	_check(_hits.is_empty(), "nobody is hurt")
	_check(_slain.size() == 1 and _slain[0][0] == one, "and it gets whoever threw it")


func test_a_brute_runs_into_walls() -> void:
	await _hall(Vector3(-3.0, 0.0, -38.0))
	var one := _awake(MonsterKind.BRUTE, Vector3(-3.0, 0.0, -28.0))
	await _until(func() -> bool: return one.state == State.ATTACK, 5.0)
	_target.put_at(Vector3(6.0, 0.0, -20.0))
	await _until(func() -> bool: return one.state == State.REST, 3.0)
	_check(_hits.is_empty(), "nobody was in its way")
	_check(one._rests_for == Brute.DIZZY and one.position.z < -40.0, "but the wall was")
	var waited := await _until(func() -> bool: return one.state == State.HUNT, 5.0)
	_near(waited, Brute.DIZZY, 0.05, "seconds in which it does nothing")


func test_a_brute_runs_over_whoever_stays() -> void:
	await _hall(Vector3(-3.0, 0.0, -31.0))
	_awake(MonsterKind.BRUTE, Vector3(-3.0, 0.0, -21.0))
	await _until(func() -> bool: return not _hits.is_empty(), 5.0)
	_check(_hits.size() == 1 and _hits[0].amount == MonsterKind.DAMAGE[MonsterKind.BRUTE], "it hurts")
	_check(_target.state.velocity.length() > 8.0, "and throws them")
	await _wait(1.0)
	_check(_hits.size() == 1, "once")


# --- From behind ----------------------------------------------------------


func test_some_of_them_come_later_from_out_of_sight() -> void:
	await _hall(Vector3.ZERO, 2)
	var plan := FloorPlan.of(3, 2)
	_plan.monsters = plan.monsters
	while not _lair.is_finished():
		_lair.build_next()
	var all := plan.monsters.size()
	var later := plan.monsters.filter(func(spot: FloorPlan.Spot) -> bool: return spot.comes_later).size()
	_check(later > 0 and _lair.monsters.size() == all - later, "%d of %d are not there" % [later, all])
	_check(_lair.left() == all, "but they count")
	var before := _lair.monsters.keys()
	for number: int in before.slice(0, ceili(before.size() * 0.4)):
		_wound(_lair.monsters[number], Blade.DEADLY * 10.0)
	await _physics_ticks(3)
	var new_ones := _lair.monsters.values().filter(func(one: Monster) -> bool: return one.number not in before)
	_check(new_ones.size() == ceili(later * 0.5), "half of them come once some are gone")
	for one: Monster in new_ones:
		var away := one.position.distance_to(_target.position)
		_check(away > 11.0, "one is %.1f m away" % away)
		_check(not Trace.is_clear(_lair, _target.eyes(), one.middle()), "out of sight")
	await _wait(2.2)
	_check(new_ones.all(func(one: Monster) -> bool: return one.is_awake() or one.down), "and all of them are awake")


func test_the_last_few_come_to_you() -> void:
	await _hall(Vector3.ZERO, 2)
	for i in 5:
		_plan.monsters.append(FloorPlan.Spot.new(MonsterKind.CRAWLER, _plan.place_of(_plan.ground_of(_plan.rooms.back())[i * 7])))
	while not _lair.is_finished():
		_lair.build_next()
	_wound(_lair.monsters[0], 1000.0)
	_lair.monsters[1].state = State.ASLEEP
	await _wait(0.1)
	_wound(_lair.monsters[1], 1000.0)
	await _wait(1.5)
	_check(_lair.left() == 3 and _lair.monsters.values().all(func(one: Monster) -> bool: return one.is_awake() or one.down), "nobody has to look for them")
