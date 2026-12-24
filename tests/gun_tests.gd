extends "res://tests/test_case.gd"
## What guns do: how fast they fire, what they hit, and how they throw people.

const Dummy := preload("res://tests/dummy.gd")
const FIGHTER := preload("res://scenes/fighter.tscn")
const TICK := 1.0 / 120.0

enum { RIFLE, SHOTGUN, ROCKETS, RAIL, GRENADES, PLASMA }

var _guns: Array[Gun] = [
	Rifle.new(), Shotgun.new(), RocketLauncher.new(),
	RailGun.new(), GrenadeLauncher.new(), PlasmaGun.new(),
]
var _shooter: Dummy
var _target: Dummy
## Every hit the target took, and every hit on the shooter.
var _hits: Array[Hit] = []
var _own_hits: Array[Hit] = []


func test_guns_fire_at_their_own_rate() -> void:
	for gun in _guns:
		var fired := _fire_for(gun, 2.0)
		var wanted := mini(floori(2.0 * gun.fire_rate) + 1, gun.shots)
		_near(fired, wanted, 1, "%s: shots in two seconds" % gun.title)


func test_an_empty_gun_clicks_and_then_loads_itself() -> void:
	for gun in _guns:
		var handler := GunHandler.new([gun] as Array[Gun])
		var state := GunState.new()
		var trigger := GunCommand.new()
		var clicks := [0]
		handler.clicked.connect(func() -> void: clicks[0] += 1)
		handler.refill(state)
		state.loaded[0] = 0
		state.load_wait[0] = gun.reload_pause
		trigger.fire = true
		handler.step(state, trigger, TICK)
		_check(clicks[0] == 1 and state.fired == 0, "%s only clicks" % gun.title)

		trigger.fire = false
		_run(handler, state, trigger, gun.reload_pause + gun.reload_time * gun.shots + 0.1)
		_check(state.loaded[0] == gun.shots, "%s is full again (%d)" % [gun.title, state.loaded[0]])


func test_guns_you_are_not_holding_load_too() -> void:
	var handler := GunHandler.new(_guns)
	var state := GunState.new()
	var trigger := GunCommand.new()
	handler.refill(state)
	trigger.fire = true
	handler.step(state, trigger, TICK)
	_check(state.loaded[RIFLE] == _guns[RIFLE].shots - 1, "one shot fired")
	trigger.fire = false
	trigger.choose = RAIL
	_run(handler, state, trigger, 1.0)
	_check(state.current == RAIL and state.loaded[RIFLE] == _guns[RIFLE].shots, "the rifle is full again")


func test_swapping_guns_takes_a_moment() -> void:
	var handler := GunHandler.new(_guns)
	var state := GunState.new()
	var trigger := GunCommand.new()
	handler.refill(state)
	trigger.choose = SHOTGUN
	trigger.fire = true
	_run(handler, state, trigger, GunHandler.SWAP_TIME - 0.03)
	_check(state.fired == 0, "nothing fires on the way up")
	_run(handler, state, trigger, 0.05)
	_check(state.fired == 1, "then it does")
	_check(state.last == RIFLE, "the gun before is remembered")


func test_ray_guns_hit_bodies_and_heads() -> void:
	await _face_off(10.0)
	for case: Array in [[RIFLE, false, 8.0], [RIFLE, true, 12.0], [RAIL, false, 70.0], [RAIL, true, 105.0]]:
		var hit := _shoot(case[0], _target.head() if case[1] else _target.middle())
		_check(hit != null, "%s hits" % _guns[case[0]].title)
		if hit:
			_near(hit.amount, case[2], 0.01, "%s damage, head: %s" % [_guns[case[0]].title, case[1]])
			_check(hit.head == case[1], "tells heads from bodies")
	_check(_shoot(RAIL, _target.middle() + Vector3.BACK * 0.6) == null, "a shot beside them misses")
	_check(_shoot(RAIL, _target.position + Vector3.UP * 2.1) == null, "and one above them")


func test_crouching_makes_you_smaller() -> void:
	await _face_off(10.0)
	_target._command.slide = true
	await _wait(0.5)
	_check(_target.state.low, "crouches")
	_check(_shoot(RAIL, _target.position + Vector3.UP * 1.45) == null, "a shot at chest height misses")
	_check(_shoot(RAIL, _target.head()) != null, "a shot at the head does not")


func test_walls_stop_shots() -> void:
	await _face_off(10.0)
	_block(Vector3(5, 0, 0), Vector3(0.4, 4, 4))
	await _settle()
	for which: int in [RIFLE, SHOTGUN, RAIL]:
		_check(_shoot(which, _target.middle()) == null, "%s" % _guns[which].title)
	_shoot(ROCKETS, _target.middle())
	await _wait(0.5)
	_check(_hits.is_empty(), "rockets")


func test_ray_guns_get_weaker_far_away() -> void:
	for case: Array in [[10.0, 8.0], [20.0, 8.0], [40.0, 4.0]]:
		await _face_off(case[0])
		_near(_shoot(RIFLE, _target.middle()).amount, case[1], 0.2, "rifle at %d m" % case[0])
		_near(_shoot(RAIL, _target.middle()).amount, 70.0, 0.01, "rail gun at %d m" % case[0])


func test_the_shotgun_is_one_big_hit_up_close() -> void:
	var most: float = _guns[SHOTGUN].damage * _guns[SHOTGUN].pellets
	await _face_off(2.5)
	_near(_shoot(SHOTGUN, _target.middle()).amount, most, 0.01, "all pellets land at 2.5 m")
	_check(_hits.size() == 1, "as one hit")
	await _face_off(6.0)
	_between(_shoot(SHOTGUN, _target.middle()).amount, most * 0.35, most * 0.9, "most of them at 6 m")
	await _face_off(16.0)
	_between(_shoot(SHOTGUN, _target.middle()).amount, 0.0, most * 0.2, "hardly any at 16 m")


func test_rockets_and_bolts_take_time_to_arrive() -> void:
	for which: int in [ROCKETS, PLASMA]:
		await _face_off(20.0)
		var gun: Launcher = _guns[which]
		_shoot(which, _target.middle())
		var time := await _until_hit(3.0)
		_near(time, 20.0 / gun.flight_speed, 0.05, "%s: seconds for 20 m" % gun.title)
		_near(_hits[0].amount, gun.damage, 0.01, "%s: a direct hit" % gun.title)
		_check(_hits.size() == 1, "%s: the blast does not count on top" % gun.title)


func test_blasts_fade_and_stop_at_walls() -> void:
	await _face_off(10.0)
	var gun: Launcher = _guns[ROCKETS]
	var side := _target.nearest_point(_target.middle() + Vector3.LEFT)
	var amounts: Array[float] = []
	for gap: float in [0.2, 1.0, 2.0, 3.0, 4.0]:
		_hits.clear()
		_target.health = 100.0
		gun.burst(side + Vector3.LEFT * gap, _shooter)
		amounts.append(_hits[0].amount if _hits else 0.0)
		if _hits:
			_check(_hits[0].push.x > 0.0, "pushes away from the blast")
	_near(amounts[0], gun.blast_damage, 5.0, "right beside it")
	for i in 4:
		_check(amounts[i + 1] < amounts[i], "less further away: %s" % [amounts])
	_check(amounts[4] == 0.0, "nothing out of its reach")

	_block(Vector3(9.2, 0, 0), Vector3(0.2, 4, 4))
	await _settle()
	_hits.clear()
	gun.burst(_target.position + Vector3(-1.4, 0.5, 0), _shooter)
	_check(_hits.is_empty(), "nothing through a wall")


func test_a_rocket_jump_flies_higher_than_a_jump_and_costs_health() -> void:
	await _face_off(30.0)
	var start := _shooter.position.y
	_shooter.jump()
	await _physics_ticks(4)
	_shoot(ROCKETS, _shooter.position)
	var top := 0.0
	for i in 200:
		await tree.physics_frame
		top = maxf(top, _shooter.position.y - start)
	_between(top, 4.0, 8.0, "metres high")
	_check(_own_hits.size() == 1, "hurts once")
	_between(_shooter.rules.health - _shooter.health, 5.0, 20.0, "health it costs")


func test_grenades_bounce_and_go_off_in_time() -> void:
	await _face_off(40.0)
	_target.appear_at(_shooter)
	_target.position = _shooter.position + Vector3(12, 0, 0)
	_target._mover.place(_target.state, _target.position)
	var gun: Launcher = _guns[GRENADES]
	_shoot(GRENADES, _shooter.eyes() + Vector3(1, -0.4, 0.9))
	var shot: Projectile = tree.get_nodes_in_group(Projectile.GROUP)[0]
	var bounces := 0
	var time := 0.0
	var up := false
	while is_instance_valid(shot) and time < 3.0:
		if shot.velocity.y > 0.0 and not up:
			bounces += 1
		up = shot.velocity.y > 0.0
		await tree.physics_frame
		time += TICK
	_near(time, gun.fuse, 0.05, "seconds until it goes off")
	_check(bounces >= 2, "bounces on the way (%d)" % bounces)

	_hits.clear()
	_shoot(GRENADES, _target.middle() + Vector3.UP * 0.5)
	time = await _until_hit(1.4)
	_check(time < 0.8, "but goes off at once when it hits somebody (%.2f s)" % time)
	_near(_hits[0].amount, gun.damage, 0.01, "for full damage")


func test_kickback_only_moves_you_in_the_air() -> void:
	await _face_off(30.0)
	_shooter.look_at_point(_target.middle())
	_shooter.take_out(SHOTGUN)
	await _wait(0.4)
	_shooter.hold_fire()
	await _physics_ticks(2)
	_near(_shooter.state.flat_speed(), 0.0, 0.01, "speed on the ground")
	_shooter.hold_fire(false)
	await _wait(1.0)
	_shooter.jump()
	await _physics_ticks(4)
	_shooter.hold_fire()
	await _physics_ticks(2)
	_near(_shooter.state.velocity.x, -_guns[SHOTGUN].kickback, 0.3, "speed backwards in the air")


func test_dying_breaks_you_apart_and_you_come_back() -> void:
	await _face_off(20.0)
	var near := _spawn(Vector3(4, 0, 0))
	var far := _spawn(Vector3(-60, 0, 10))
	_shoot(RAIL, _target.middle())
	_shoot(RAIL, _target.middle())
	_check(_target.down, "two rail shots are enough")
	_check(not _target.get_node("Body").visible, "the figure is gone")
	var pieces := stage.find_children("*", "Remains", true, false)
	_check(pieces.size() == 11, "its %d parts fall down" % pieces.size())
	_check(_shoot(RAIL, _target.middle()) == null, "and cannot be hit")
	await _wait(Fighter.RESPAWN_TIME + 0.1)
	_check(not _target.down and _target.health == _target.rules.health, "back with full health")
	_near(_target.position.distance_to(far.global_position), 0.0, 0.1, "metres from the far spawn")
	await _wait(1.0)
	_check(stage.find_children("*", "Remains", true, false).is_empty(), "the parts are cleared away")
	near.free()
	far.free()


## How often a gun fires while the button is held.
func _fire_for(gun: Gun, seconds: float) -> int:
	var handler := GunHandler.new([gun] as Array[Gun])
	var state := GunState.new()
	var trigger := GunCommand.new()
	handler.refill(state)
	trigger.fire = true
	_run(handler, state, trigger, seconds)
	return state.fired


func _run(handler: GunHandler, state: GunState, trigger: GunCommand, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		handler.step(state, trigger, TICK)


## Two fighters on an open floor, the second one that many metres along +x.
func _face_off(distance: float) -> void:
	for fighter in tree.get_nodes_in_group(Fighter.GROUP):
		fighter.free()
	_next_plot += 1
	_block(Vector3(0, -1, 0), Vector3(200, 1, 60))
	await _settle()
	_shooter = _fighter(Vector3.ZERO)
	_target = _fighter(Vector3(distance, 0, 0))
	_hits.clear()
	_own_hits.clear()
	_target.was_hit.connect(_hits.append)
	_shooter.was_hit.connect(_own_hits.append)
	await _wait(0.1)


func _fighter(at: Vector3) -> Dummy:
	var fighter: Node3D = FIGHTER.instantiate()
	fighter.set_script(Dummy)
	fighter.tuning = MoveTuning.new()
	fighter.rules = MatchRules.new()
	fighter.arsenal = _guns
	fighter.spawn = _spawn(at)
	fighter.spawn.remove_from_group(Fighter.SPAWNS)
	stage.add_child(fighter)
	return fighter


func _spawn(at: Vector3) -> Marker3D:
	var spot := Marker3D.new()
	spot.position = _origin() + at
	spot.add_to_group(Fighter.SPAWNS)
	stage.add_child(spot)
	return spot


## One shot at a point. Returns the hit if it landed at once.
func _shoot(which: int, at: Vector3) -> Hit:
	var before := _hits.size()
	_guns[which].shoot(_shooter, (at - _shooter.eyes()).normalized(), 0)
	return _hits[-1] if _hits.size() > before else null


func _until_hit(limit: float) -> float:
	var time := 0.0
	while _hits.is_empty() and time < limit:
		await tree.physics_frame
		time += TICK
	return time


func _physics_ticks(count: int) -> void:
	for i in count:
		await tree.physics_frame


func _wait(seconds: float) -> void:
	await _physics_ticks(ceili(seconds / TICK))
