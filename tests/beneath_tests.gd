extends "res://tests/lair_case.gd"
## Something far too big that goes by below the floor.

const Going := Beneath.State


## On a floor above it, with somebody it comes for.
func _begin(which := 3, from := Vector3(0.0, 0.0, -Beneath.FAR)) -> Beneath:
	await _hall(Vector3(0.0, 0.0, -12.0), which)
	_lair.go_by_below(_target, _target.position + from)
	return _lair.beneath


## Until it does that, or so many seconds at most. Returns how long it took.
func _until(one: Beneath, what: Going, longest := 20.0) -> float:
	var spent := 0.0
	while is_instance_valid(one) and one.state != what and spent < longest:
		await tree.physics_frame
		spent += TICK
	return spent


func _until_it_has_gone(longest := 20.0) -> float:
	var spent := 0.0
	while _lair.beneath and spent < longest:
		await tree.physics_frame
		spent += TICK
	return spent


# --- Where it goes --------------------------------------------------------


func test_it_comes_to_somebody_looks_up_and_goes_on() -> void:
	var one := await _begin()
	_check(one.distance_to(_target.position) > Beneath.FAR - 1.0, "it begins far away")
	var took := await _until(one, Going.STAYS)
	_between(took, 3.0, 7.0, "seconds until it is there")
	_check(one.distance_to(_target.position) <= Beneath.BELOW, "right below them")
	var way := one.way
	await _wait(Beneath.LOOKS_UP * 0.5)
	_near(one.open, GreatEye.OPENS[2], 0.01, "it opens as far as it does on that floor")
	_between(await _until(one, Going.GOES), 0.5, Beneath.LOOKS_UP, "seconds more")
	await _wait(1.0)
	_check((one.place - _target.position).normalized().dot(way) > 0.9, "then it goes on the way it came")
	await _until_it_has_gone()
	_check(_lair.beneath == null and not is_instance_valid(one), "until it is gone")
	_check(_target.health == _target.most_health(), "and it has not touched anybody")


## In wide circles, because nothing is in the way there.
func test_whoever_runs_gets_away_from_it() -> void:
	var one := await _begin(FloorPlan.FLOORS + 1)
	var middle: Vector3 = _plan.rooms.back().middle
	var spent := 0.0
	var closest := INF
	while one.state == Going.COMES and spent < Beneath.TRIES + 1.0:
		_target.put_at(middle + Vector3(14.0, 0.0, 0.0).rotated(Vector3.UP, spent * 9.0 / 14.0))
		await tree.physics_frame
		spent += TICK
		closest = minf(closest, one.distance_to(_target.position))
	_check(one.state == Going.GOES and closest > Beneath.BELOW, "it gives up after %.1f s (at most %.1f m away)" % [spent, closest])


func test_it_follows_whoever_only_walks() -> void:
	var one := await _begin()
	await _until(one, Going.STAYS)
	for i in 120:
		_target.put_at(_target.position + Vector3.RIGHT * 3.0 * TICK)
		await tree.physics_frame
	_check(one.distance_to(_target.position) < Beneath.BELOW + 0.5, "%.1f m next to them" % one.distance_to(_target.position))


func test_it_lets_go_of_whoever_gets_into_the_elevator_or_goes_down() -> void:
	var one := await _begin(3, Vector3(0.0, 0.0, -15.0))
	await _wait(0.5)
	_target.put_at(Vector3.ZERO)
	await _physics_ticks(2)
	_check(one.state == Going.GOES, "it cannot get there")
	one = await _begin(3, Vector3(0.0, 0.0, -15.0))
	await _wait(0.5)
	_target.down = true
	await _physics_ticks(2)
	_check(one.state == Going.GOES, "and it does not care about the dead")


func test_a_shot_makes_it_come_to_whoever_fired() -> void:
	await _hall(Vector3(0.0, 0.0, -12.0), 3)
	var other := _friend(Vector3(8.0, 0.0, -12.0))
	_lair.go_by_below(_target, _target.position + Vector3(0.0, 0.0, -18.0))
	var one := _lair.beneath
	await _wait(0.5)
	other.fired.emit(other.arsenal[KARAMBIT])
	_check(one.who == _target, "a blade makes no noise")
	other.fired.emit(other.arsenal[RIFLE])
	_check(one.who == other and one.state == Going.COMES, "it wants to know who that was")
	for i in Beneath.PATIENCE:
		_target.fired.emit(_target.arsenal[RIFLE])
	_check(one.who == _target, "or that")
	other.fired.emit(other.arsenal[RIFLE])
	_check(one.who == _target, "but it does not go back and forth for ever")


func test_nobody_far_away_brings_it() -> void:
	var one := await _begin()
	_target.fired.emit(_target.arsenal[RIFLE])
	_check(one._heard == 0, "it has not heard that")


func test_whoever_fires_after_it_has_gone_only_fires() -> void:
	await _begin(3, Vector3(0.0, 0.0, -5.0))
	_lair.beneath.free()
	_target.fired.emit(_target.arsenal[RIFLE])
	_check(_lair.beneath == null, "nobody is there any more")


# --- What it does to a floor ----------------------------------------------


func test_lamps_fail_above_it_and_the_light_that_you_carry_only_gets_weak() -> void:
	var one := await _begin()
	_check(one.light_left(_target.position) == 1.0 and one.torch_left(_target.position) == 1.0, "not yet")
	_check(one.closeness(_target.position) == 0.0, "it is too far away")
	await _until(one, Going.STAYS)
	_check(one.light_left(_target.position) == 0.0, "right above it all lamps are out")
	_check(one.torch_left(_target.position) == Beneath.KEEPS, "but nobody has to stand in the dark")
	_check(one.light_left(_target.position + Vector3(30.0, 0.0, 0.0)) == 1.0, "and further away nothing has happened")


func test_whoever_stands_above_it_is_shaken_a_little() -> void:
	var one := await _begin()
	var shaken: Array[float] = []
	_target.shaken.connect(func(strength: float) -> void: shaken.append(strength))
	await _wait(0.5)
	_check(shaken.is_empty(), "it is still too far away")
	await _until(one, Going.STAYS)
	await _wait(1.0)
	_check(shaken.max() > Beneath.SHAKES * 0.9 and shaken.max() <= Beneath.SHAKES, "%.2f at most" % shaken.max())


func test_it_leaves_as_soon_as_you_have_to_run() -> void:
	var one := await _begin()
	await _wait(1.0)
	_lair.rouse()
	_check(one.state == Going.GOES, "one thing after the other")


func test_there_is_never_a_second_one() -> void:
	var one := await _begin()
	_lair.go_by_below(_target, _target.position + Vector3.RIGHT * 20.0)
	_check(_lair.beneath == one, "it is the same one")


# --- Those who live there -------------------------------------------------


func test_even_they_cower_from_it() -> void:
	for kind: int in [MonsterKind.CRAWLER, MonsterKind.STATUE, MonsterKind.THROWER, MonsterKind.BRUTE]:
		var name := MonsterKind.NAMES[kind]
		var one := await _begin(3, Vector3(0.0, 0.0, -14.0))
		var monster := _awake(kind, _target.position + Vector3(0.0, 0.0, -6.0))
		await _wait(0.3)
		_check(monster.state == State.COWER, "%s makes itself small" % name)
		_check(monster._sounds().all(func(sound: AudioStreamPlayer3D) -> bool: return not sound.playing), "and is quiet")
		await _until(one, Going.STAYS)
		var before := monster.position
		await _wait(2.0)
		_check(monster.position.distance_to(before) < 0.05 and _hits.is_empty(), "%s does not dare to move" % name)
		await _until_it_has_gone()
		await _wait(Lair.COWERS + 0.5)
		_check(monster.state != State.COWER, "and then it remembers what it was about to do")


func test_whoever_sleeps_does_not_notice_and_whoever_strikes_finishes() -> void:
	await _begin(3, Vector3(0.0, 0.0, -14.0))
	var sleeper := _lair.bring(7, MonsterKind.BRUTE, _target.position + Vector3(0.0, 0.0, -17.0))
	var striker := _awake(MonsterKind.CRAWLER, _target.position + Vector3(0.0, 0.0, -6.0))
	striker.turn_to(State.WARN)
	striker.cower(1.0)
	_check(striker.state == State.WARN, "it has already begun")
	sleeper.cower(1.0)
	_check(sleeper.state == State.ASLEEP, "it sleeps too well")


func test_the_others_see_them_cower() -> void:
	await _begin(3, Vector3(0.0, 0.0, -14.0))
	var one := _awake(MonsterKind.CRAWLER, _target.position + Vector3(0.0, 0.0, -6.0))
	one.cower(1.0)
	var pictures := MonsterPicture.unpack(MonsterPicture.bundle(3, 1.0, [one.picture(1.0)]))
	_check(pictures.size() == 1 and pictures[0].state == State.COWER, "that gets through")
