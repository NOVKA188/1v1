extends "res://tests/fight_case.gd"
## What the karambit, the katana, the butterfly knife and the baseball bat do, and what is
## left of whoever they get.

## Longer than any move of any blade, apart from showing it off.
const LONGEST_MOVE := 2.0
## Until everybody who was thrown has come to rest again.
const LONGEST_FLIGHT := 3.0


# --- How they hit ---------------------------------------------------------


func test_a_katana_hits_harder_and_a_butterfly_knife_faster() -> void:
	var karambit: Blade = _guns[KARAMBIT]
	var katana: Blade = _guns[KATANA]
	var butterfly: Blade = _guns[BUTTERFLY]
	_check(katana.damage > karambit.damage and karambit.damage > butterfly.damage, "health that one hit takes")
	_check(katana.heavy_damage > karambit.heavy_damage and karambit.heavy_damage > butterfly.heavy_damage, "or a heavy strike")
	_check(katana.reach > karambit.reach and karambit.reach > butterfly.reach, "how far they reach")
	_check(katana.fire_rate < karambit.fire_rate and karambit.fire_rate < butterfly.fire_rate, "how often they hit")
	_check(katana.heavy_delay > karambit.heavy_delay and karambit.heavy_delay > butterfly.heavy_delay, "how long a heavy strike takes")


func test_a_blade_reaches_whoever_is_close_enough() -> void:
	for which in BLADES:
		var blade: Blade = _guns[which]
		for case: Array in [[1.0, true], [blade.reach + 0.1, true], [blade.reach + 0.8, false]]:
			await _face_off(case[0])
			_check((_cut(which, _target.middle()) != null) == case[1], "%s, %.1f m away" % [blade.title, case[0]])


func test_a_blade_meets_whoever_is_not_too_far_aside() -> void:
	await _face_off(1.6)
	for which in BLADES:
		var blade: Blade = _guns[which]
		for heavy: bool in [false, true]:
			var width := blade.heavy_width if heavy else blade.width
			for case: Array in [[0.0, true], [width - 5.0, true], [width + 5.0, false], [180.0, false]]:
				var aside := _shooter.eyes() + (_target.eyes() - _shooter.eyes()).rotated(Vector3.UP, deg_to_rad(case[0]))
				_target.health = 100000.0
				_check((_cut(which, aside, heavy) != null) == case[1], "%s, heavy: %s, %d degrees aside" % [blade.title, heavy, case[0]])
	_block(Vector3(0.8, 0, 0), Vector3(0.1, 4, 4))
	await _settle()
	_check(BLADES.all(func(which: int) -> bool: return _cut(which, _target.middle()) == null), "but never through a wall")


func test_it_hurts_more_from_behind_and_a_heavy_strike_there_kills() -> void:
	for which in BLADES:
		var blade: Blade = _guns[which]
		for case: Array in [[90.0, false], [0.0, false], [-90.0, true], [-60.0, true]]:
			await _face_off(1.5)
			_target.yaw = deg_to_rad(case[0])
			_target.health = 1000.0
			var times := blade.behind_bonus if case[1] else 1.0
			_near(_cut(which, _target.middle()).amount, blade.damage * times, 0.01,
					"%s, while they look %d degrees around" % [blade.title, case[0]])
			_check(_hits[-1].is_special == case[1] and not _target.down, "and it says so")
			_target.health = 5000.0
			var strike := _cut(which, _target.middle(), true)
			_check(_target.down == case[1] and strike.is_special == case[1], "a heavy strike kills from behind, whatever health they have")
			_check(is_finite(strike.amount) and (case[1] or strike.amount == blade.heavy_damage), "a heavy strike takes %.0f" % strike.amount)


func test_a_heavy_strike_lands_after_a_moment() -> void:
	for which in BLADES:
		var blade: Blade = _guns[which]
		var handler := GunHandler.new(_guns)
		var state := GunState.new()
		var trigger := GunCommand.new()
		var seen: Array[String] = []
		handler.wound_up.connect(func() -> void: seen.append("wind-up"))
		handler.fired.connect(func(_gun: Gun, _number: int) -> void: seen.append("heavy" if state.is_heavy else "light"))
		handler.refill(state)
		trigger.second = true
		_run(handler, state, trigger, 0.5)
		_check(state.fired == 0 and seen.is_empty(), "a gun does nothing with the right mouse button")

		trigger.choose = which
		_run(handler, state, trigger, GunHandler.SWAP_TIME + 0.02)
		trigger.second = false
		_run(handler, state, trigger, blade.heavy_delay - 0.05)
		_check(seen == ["wind-up"], "%s: first it only winds up (%s)" % [blade.title, seen])
		_run(handler, state, trigger, 0.05)
		_check(seen == ["wind-up", "heavy"], "then it lands (%s)" % [seen])
		trigger.fire = true
		_run(handler, state, trigger, blade.heavy_pause - blade.heavy_delay - 0.05)
		_check(state.fired == 1, "after that you have to wait")
		_run(handler, state, trigger, 0.1)
		_check(seen[-1] == "light", "until you can go on")

		trigger.fire = false
		_run(handler, state, trigger, 1.0)
		trigger.second = true
		_run(handler, state, trigger, 0.05)
		trigger.second = false
		trigger.choose = RIFLE
		_run(handler, state, trigger, 0.5)
		_check(seen[-1] == "wind-up" and state.fired == 2, "swapping to a gun calls it off")


func test_a_blade_never_runs_out() -> void:
	for which in BLADES:
		_near(_fire_for(_guns[which], 10.0), 10.0 * _guns[which].fire_rate + 1.0, 1.0, "%s in ten seconds" % _guns[which].title)


func test_showing_off_waits_for_the_blade_and_stops_for_a_fight() -> void:
	for which in BLADES:
		var blade := _guns[which]
		var handler := GunHandler.new(_guns)
		var state := GunState.new()
		var trigger := GunCommand.new()
		var shows := [0]
		var tap := func() -> void:
			trigger.show_off = true
			_run(handler, state, trigger, TICK)
			trigger.show_off = false
		handler.twirled.connect(func() -> void: shows[0] += 1)
		handler.refill(state)
		trigger.choose = which
		_run(handler, state, trigger, TICK)
		trigger.choose = -1
		tap.call()
		_check(shows[0] == 0, "%s: not while it is still coming up" % blade.title)
		_run(handler, state, trigger, GunHandler.SWAP_TIME)
		_check(shows[0] == 1, "but right after that")
		tap.call()
		_run(handler, state, trigger, blade.trick_time + 0.1)
		_check(shows[0] == 1, "once is enough (%d)" % shows[0])

		tap.call()
		_check(shows[0] == 2 and state.twirl_left > 0.0, "the next time you ask for it")
		trigger.fire = true
		_run(handler, state, trigger, TICK)
		_check(state.fired == 1 and state.twirl_left == 0.0, "an attack comes right away")
		trigger.fire = false
		tap.call()
		_run(handler, state, trigger, 1.0 / blade.fire_rate)
		_check(shows[0] == 3, "after it, it is shown off as soon as the blade is ready")

		trigger.second = true
		_run(handler, state, trigger, TICK)
		trigger.second = false
		tap.call()
		trigger.choose = RIFLE
		_run(handler, state, trigger, 3.0)
		trigger.choose = which
		_run(handler, state, trigger, 1.0)
		_check(shows[0] == 3, "nobody remembers it after another gun")

		trigger.reload = true
		_run(handler, state, trigger, 1.0)
		_check(shows[0] == 3, "and the key for loading does nothing with a blade")


# --- How they throw -------------------------------------------------------


func test_a_bat_takes_little_health_and_throws_them_far() -> void:
	var bat: BaseballBat = _guns[BAT]
	for heavy: bool in [false, true]:
		for which in BLADES:
			await _face_off(1.6)
			var from := _target.position
			var hit := _cut(which, _target.middle(), heavy)
			await _wait(LONGEST_FLIGHT)
			var far := _target.position.distance_to(from)
			if which == BAT:
				_check(hit.amount <= (25.0 if heavy else 12.0), "it takes %.0f, heavy: %s" % [hit.amount, heavy])
				_between(far, 14.0 if heavy else 5.0, 32.0 if heavy else 12.0, "m that they land away, heavy: %s" % heavy)
				_check(absf(_target.position.z - from.z) < 0.3, "straight away from whoever holds it")
			else:
				_check(hit.amount > (bat.heavy_damage if heavy else bat.damage), "%s takes more" % _guns[which].title)
				_check(far < 2.0, "and throws them only %.1f m, heavy: %s" % [far, heavy])


## Somebody who comes at you quickly would only be stopped by an ordinary push.
func test_a_bat_throws_them_away_however_you_meet() -> void:
	var bat: BaseballBat = _guns[BAT]
	for case: Array in [[0.0, 0.0], [0.0, -18.0], [12.0, 0.0], [12.0, -18.0], [12.0, 12.0]]:
		await _face_off(1.6)
		_shooter.state.velocity = Vector3.RIGHT * case[0]
		_target.state.velocity = Vector3.RIGHT * case[1]
		_cut(BAT, _target.middle(), true)
		var apart: float = _target.state.velocity.x - _shooter.state.velocity.x
		_check(apart > bat.heavy_push * 0.8, "you at %.0f m/s, they at %.0f: they leave you at %.1f" % [case[0], case[1], apart])
		_check(_target.state.velocity.y > 3.0, "and upwards")


func test_a_bat_throws_up_whoever_is_falling() -> void:
	for case: Array in [[0.0, 0.0], [-15.0, 0.0], [0.0, 1.0]]:
		await _face_off(1.6)
		_target.state.position.y += 1.0
		_target.state.velocity = Vector3.UP * case[0]
		_target.state.mode = MoveState.Mode.AIR
		_shooter.pitch = case[1]
		_cut(BAT, _shooter.eyes() + Vector3.RIGHT.rotated(Vector3.BACK, case[1]), false)
		var speed := _target.state.velocity
		_check(speed.y > 4.0, "falling at %.0f m/s, they go up at %.1f" % [-case[0], speed.y])
		if case[1] > 0.0:
			_check(speed.y > absf(speed.x), "and steeply if you look up (%s)" % speed)


# --- How they move --------------------------------------------------------


func test_every_move_ends_where_it_is_held() -> void:
	for motion: BladeMotion in _motions():
		motion.draw()
		motion.step(LONGEST_MOVE)
		var rest := motion.pose()
		for move: Array in _moves(motion):
			move[1].call()
			motion.step(5.0)
			_check(_apart(motion.pose(), rest) < 0.01, "%s after %s" % [_name_of(motion), move[0]])


## However you press the buttons, at any moment. It has to be quickest for an attack out of
## showing off, which comes right away.
func test_a_blade_never_jumps_from_one_place_to_another() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for motion: BladeMotion in _motions():
		var handler := GunHandler.new([_blade_of(motion)] as Array[Gun])
		var state := GunState.new()
		var trigger := GunCommand.new()
		handler.wound_up.connect(motion.wind_up)
		handler.twirled.connect(motion.show_off)
		handler.fired.connect(func(_gun: Gun, _number: int) -> void:
			if state.is_heavy:
				motion.strike()
			else:
				motion.attack())
		handler.refill(state)
		motion.draw()
		var before := motion.pose()
		var fastest := 0.0
		for i in 60 * 120:
			if i % 10 == 0:
				trigger.fire = rng.randf() < 0.2
				trigger.second = rng.randf() < 0.1
				trigger.show_off = rng.randf() < 0.1
			handler.step(state, trigger, TICK)
			motion.step(TICK)
			var now := motion.pose()
			fastest = maxf(fastest, now.place.distance_to(before.place) / TICK)
			before = now
		_between(fastest, 5.0, 35.0, "%s: m/s at which the hand moves at most" % _name_of(motion))


func test_a_katana_slides_back_into_its_sheath() -> void:
	var motion := KatanaMotion.new()
	motion.is_own = true
	var sheathed := [0]
	motion.sheathed.connect(func() -> void: sheathed[0] += 1)
	for move: Array in [["drawing it", motion.draw], ["a cut", motion.attack], ["a heavy strike", motion.strike], ["showing off", motion.show_off]]:
		sheathed[0] = 0
		move[1].call()
		for i in roundi(5.0 / TICK):
			motion.step(TICK)
		_check(sheathed[0] == 1, "once after %s (%d)" % [move[0], sheathed[0]])
	motion.attack()
	motion.step(0.3)
	motion.attack()
	motion.step(0.3)
	_check(sheathed[0] == 1, "but not between two cuts")


func test_only_your_own_katana_has_its_sheath_in_your_hands() -> void:
	await _face_off(3.0)
	_shooter.take_out(KATANA)
	await _wait(1.0)
	var sheath: Node3D = _shooter.get_node("Body").find_child("Sheath", true, false)
	_check(sheath.visible, "a figure wears it")
	var hip := _shooter.position + Vector3.UP * 0.95
	_check(sheath.global_position.distance_to(hip) < 0.45, "at the hip, %.2f m from the middle" % sheath.global_position.distance_to(hip))


# --- What is left of them -------------------------------------------------


func test_a_katana_cuts_whoever_it_kills_in_two() -> void:
	for heavy: bool in [false, true]:
		await _killed_by(KATANA, heavy)
		var pieces := _pieces()
		_check(pieces.size() >= 2, "at least two halves (%d)" % pieces.size())
		_check(pieces.all(func(piece: Remains) -> bool: return piece.freeze), "for a moment nothing happens")
		var places := pieces.map(func(piece: Remains) -> Vector3: return piece.position)
		await _wait(0.4)
		pieces.sort_custom(func(a: Remains, b: Remains) -> bool: return a.get_child(0).get_child_count() > b.get_child(0).get_child_count())
		var apart := pieces[0].position.distance_to(pieces[1].position)
		_check(apart > 0.5, "then the two biggest are %.1f m apart" % apart)
		_check(not pieces[0].position.is_equal_approx(places[0]), "and tumble")
		await _wait(Fighter.RESPAWN_TIME + DeadBody.SHRINK)
		_check(_pieces().is_empty(), "nothing is left when they are back")


func test_nothing_gets_lost_when_somebody_is_cut_in_two() -> void:
	await _killed_by(KATANA, false)
	var body: Node = _target.get_node("Body")
	var parts := body.find_children("*", "MeshInstance3D")
	var seen := {}
	for piece in _pieces():
		for look: MeshInstance3D in piece.get_child(0).get_children():
			seen[look.mesh] = true
	for part: MeshInstance3D in parts:
		_check(part.mesh in seen, "the %s is still there" % part.name)


# --- Helpers --------------------------------------------------------------


func _cut(which: int, at: Vector3, heavy := false) -> Hit:
	_shooter.guns.is_heavy = heavy
	return _shoot(which, at)


## The target takes a last hit from that. One tick later it has come apart.
func _killed_by(which: int, heavy: bool) -> void:
	await _face_off(1.6)
	for body in stage.find_children("*", "DeadBody", true, false):
		body.free()
	_shooter.take_out(which)
	await _wait(1.0)
	_shooter.look_at_point(_target.middle())
	_target.health = 1.0
	_shooter.guns.is_heavy = heavy
	_shoot(which, _target.middle())
	_shooter.fired.emit(_guns[which])
	await _physics_ticks(2)


func _pieces() -> Array[Remains]:
	var pieces: Array[Remains] = []
	pieces.assign(stage.find_children("*", "Remains", true, false).filter(func(piece: Node) -> bool:
		return not piece.is_queued_for_deletion()))
	return pieces


## Each of them in your own hands and in those of a figure.
func _motions() -> Array[BladeMotion]:
	var motions: Array[BladeMotion] = []
	for is_own: bool in [true, false]:
		for motion: BladeMotion in [KarambitMotion.new(), KatanaMotion.new(), ButterflyKnifeMotion.new(), BaseballBatMotion.new()]:
			motion.is_own = is_own
			motions.append(motion)
	return motions


func _moves(motion: BladeMotion) -> Array:
	return [["an attack", motion.attack], ["winding up", motion.wind_up], ["a heavy strike", motion.strike], ["showing off", motion.show_off]]


func _blade_of(motion: BladeMotion) -> Blade:
	for which in BLADES:
		var model: BladeModel = _guns[which].model.instantiate()
		var is_its: bool = model._motion.get_script() == motion.get_script()
		model.free()
		if is_its:
			return _guns[which]
	return null


func _name_of(motion: BladeMotion) -> String:
	return "%s, own: %s" % [(motion.get_script() as Script).get_global_name(), motion.is_own]


## How far a hand is from where it was, with what it holds turned the other way as a metre.
func _apart(a: HandPose, b: HandPose) -> float:
	var turned := 0.0
	for i in a.spins.size():
		turned += absf(wrapf(a.spins[i] - b.spins[i], -0.5, 0.5))
	return a.place.distance_to(b.place) + a.turn.angle_to(b.turn) + turned
