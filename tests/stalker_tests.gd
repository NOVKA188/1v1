extends "res://tests/lair_case.gd"
## Whoever follows you on the floors below and cannot be killed: where it stands, what makes it come,
## what keeps it away, and how to get rid of it for a while.

const LEFT := Vector3(-1.0, 0.0, 0.0)

var _one: Stalker
## Whether somebody had to hurt it, each time that it has gone.
var _gone: Array[bool] = []


## In the middle of the dark hall, with somebody in it who looks ahead.
func _begin(at := Vector3(0.0, 0.0, -30.0), which := FloorPlan.FLOORS + 1, luck := 3) -> void:
	await _hall(at, which, luck)
	_lair.built = _floor
	_target.look_at_point(at + Vector3(0.0, 1.6, -10.0))
	_send()


func _send() -> void:
	_gone.clear()
	_one = _lair.send_stalker()
	_one.left.connect(_gone.append)


func _until_it_is_there(longest := 6.0) -> float:
	return await _wait_for(func() -> bool: return is_instance_valid(_one) and _one.is_here, longest)


func _until(state: State, longest := 6.0) -> float:
	return await _wait_for(func() -> bool: return not is_instance_valid(_one) or _one.state == state, longest)


## Once, and that is whether somebody had to hurt it.
func _has_gone(was_hurt := false) -> bool:
	return _gone.size() == 1 and _gone[0] == was_hurt


func _look_away_from_it() -> void:
	_target.look_at_point(_target.eyes() * 2.0 - _one.middle())


## It stands so far behind somebody and has not been seen yet.
func _behind(metres: float, step := 1) -> void:
	_one._step = step
	_put(_target.position - _flat(_target.look()).normalized() * metres)


func _put(at: Vector3) -> void:
	_one.prey = _target
	_one._stand(at)


func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)


# --- It only stands there -------------------------------------------------


func test_it_stands_in_the_dark_where_nobody_looks() -> void:
	for i in 4:
		await _begin(Vector3(0.0, 0.0, -24.0))
		_target.look_at_point(_target.eyes() + Vector3.FORWARD.rotated(Vector3.UP, i * PI * 0.5) * 9.0)
		_check(not _one.is_here and not _one.is_awake() and _one.is_safe(), "at first it is nowhere")
		_check(_lair.closest_to(_target.position) == null, "so nobody can be afraid of it yet")
		var took := await _until_it_is_there()
		_check(took < 4.0, "it does not take long to find a place, %.1f s" % took)
		_between(_one.gap if _one.gap < INF else _one.position.distance_to(_target.position), 7.0, 20.0, "metres away")
		_check(not _lair.is_watched(_one), "nobody has seen it come")
		_check(Trace.is_clear(_lair, _one.eyes(), _target.eyes()), "but it sees somebody")
		_check(_one.ahead().angle_to(_target.position - _one.position) < 0.1, "and looks at them")


func test_nothing_moves_while_it_stands_there() -> void:
	await _begin()
	_behind(10.0)
	var at := _one.position
	await _wait(1.5)
	_near(_one.position.distance_to(at), 0.0, 0.001, "metres that it has gone")


func test_it_comes_closer_as_long_as_nobody_notices_it() -> void:
	await _begin(Vector3(0.0, 0.0, -24.0))
	var gaps: Array[float] = []
	for i in 3:
		await _until_it_is_there()
		gaps.append(_one.position.distance_to(_target.position))
		_one._stood_for = 100.0
		await _wait_for(func() -> bool: return not _one.is_here, 2.0)
	_check(gaps.size() == 3 and gaps[1] < gaps[0] + 1.0 and gaps[2] < gaps[0] - 2.0, "metres away: %s" % [gaps])


func test_whoever_looks_away_again_gets_rid_of_it_for_a_while() -> void:
	await _begin()
	_behind(10.0, 2)
	_target.look_at_point(_one.head())
	await _wait(0.6)
	_check(_one.is_here and _one.state == State.LURK, "it stands there and looks back")
	_look_away_from_it()
	await _wait(0.3)
	_check(not _one.is_here and _one._step == 1, "and then it is gone")
	await _wait(Stalker.SHY.x - 1.0)
	_check(not _one.is_here, "it does not come back right away")


func test_after_a_few_looks_it_gives_up() -> void:
	await _begin()
	for i in Stalker.LOOKS:
		_check(_gone.is_empty(), "%d looks are not enough" % i)
		_behind(10.0)
		_target.look_at_point(_one.head())
		await _wait(0.5)
		_look_away_from_it()
		await _wait(0.3)
	_check(_has_gone(false), "it has gone by itself")
	_check(_lair.stalker() == null, "and is not on this floor any more")


func test_it_follows_whoever_is_most_alone() -> void:
	await _begin(Vector3(0.0, 0.0, -20.0))
	var friend := _friend(Vector3(2.0, 0.0, -20.0))
	var loner := _friend(Vector3(-14.0, 0.0, -40.0))
	await _physics_ticks(2)
	_check(_one._most_alone() == loner, "not one of those two who stay together")
	loner.down = true
	await _physics_ticks(2)
	_check(_one._most_alone() in [_target, friend], "nobody who is down is worth it")


func test_whoever_has_walked_on_finds_it_somewhere_else() -> void:
	await _begin()
	_behind(10.0)
	_target.put_at(Vector3(0.0, 0.0, -13.0))
	_one.position = Vector3(-18.0, 0.0, -44.0)
	await _wait(Stalker.WAITS * 0.5)
	_check(_one.is_here, "it waits for a moment whether they come back")
	await _wait(Stalker.WAITS * 0.5 + 0.3)
	_check(not _one.is_here, "but it does not stay behind")
	_check(_one._stood_for < 1.0, "and it is no closer for that")


# --- What makes it come ---------------------------------------------------


func test_whoever_stares_at_it_makes_it_come() -> void:
	await _begin()
	_behind(10.0)
	_target.look_at_point(_one.head())
	var took := await _until(State.SCREAM)
	_near(took, Stalker.STARE, 0.25, "seconds are too long")
	_check(_one.prey == _target, "it is after whoever stared")
	took = await _until(State.HUNT)
	_near(took, Stalker.SCREAMS, 0.05, "seconds to run")


func test_whoever_only_has_it_at_the_edge_of_their_view_does_not_stare() -> void:
	await _begin()
	_behind(10.0)
	_target.look_at_point(_target.eyes() + (_one.middle() - _target.eyes()).rotated(Vector3.UP, deg_to_rad(35.0)))
	await _wait(Stalker.STARE + 1.0)
	_check(_lair.is_watched(_one), "they could see it")
	_check(_one.state == State.LURK and _one.is_here, "it does not mind")


func test_a_shot_makes_it_come() -> void:
	await _begin()
	_behind(10.0)
	_wound(_one, 5.0)
	_check(_one.state == State.SCREAM and _one.prey == _target, "that was a mistake")


func test_whoever_never_notices_it_gets_it_from_behind() -> void:
	await _begin(Vector3(0.0, 0.0, -24.0))
	var took := await _until(State.SCREAM, 70.0)
	_between(took, 15.0, 55.0, "seconds until it has seen enough")
	_check(_one.position.distance_to(_target.position) < 11.0, "it is close by then")
	_check(_hits.is_empty(), "but it says so first")
	await _wait_for(func() -> bool: return not _hits.is_empty(), 5.0)
	_check(_hits.size() == 1 and _hits[0].monster == MonsterKind.STALKER, "and gets whoever stands still")
	_near(_target.health, 100.0 - MonsterKind.DAMAGE[MonsterKind.STALKER], 0.1, "health left")
	_check(_target.state.velocity.length() > 6.0, "it throws them")


func test_whoever_never_stands_still_gets_it_in_the_end() -> void:
	await _begin()
	_one._follows_for = Stalker.PATIENCE - 0.5
	_behind(12.0)
	await _wait(0.3)
	_check(_one.state == State.LURK, "not yet")
	await _until(State.SCREAM, 1.0)
	_check(_one.state == State.SCREAM, "it has followed them for long enough")


func test_somebody_may_walk_right_towards_it() -> void:
	await _begin(Vector3(0.0, 0.0, -10.0))
	_target.look_at_point(Vector3(0.0, 1.6, -40.0))
	var ahead := 0
	for i in 8:
		_one._step = 0
		_one._go_away(0.0)
		await _until_it_is_there()
		var way := _one.position - _target.position
		if _flat(_target.look()).angle_to(way) < deg_to_rad(Stalker.AHEAD + 5.0):
			ahead += 1
			_check(way.length() > Murk.HIDES - 1.0, "where the fog hides it, %.1f m away" % way.length())
	_between(ahead, 3, 8, "times out of 8 it is ahead of them")


func test_the_first_time_it_only_shows_itself() -> void:
	await _begin()
	_one.only_shows = true
	_behind(12.0, 0)
	var blinked := [0]
	_lair.blinked.connect(func() -> void: blinked[0] += 1)
	_target.look_at_point(_one.head())
	await _wait_for(func() -> bool: return not _gone.is_empty(), 4.0)
	_check(_has_gone(false) and blinked[0] == 1, "for a blink all light is out, and then nobody is there")
	_check(_hits.is_empty() and _lair.stalker() == null, "nobody got hurt")


# --- It comes -------------------------------------------------------------


func test_there_is_time_to_get_out_of_its_way() -> void:
	await _begin()
	_behind(7.0)
	_one._come_for(_target)
	await _until(State.WARN)
	_check(_hits.is_empty() and _one.position.distance_to(_target.position) < Stalker.REACH + 0.3, "it raises its arm")
	_target.put_at(_one.position - _one.ahead() * 5.0)
	await _until(State.ATTACK)
	await _until(State.HUNT)
	_check(_hits.is_empty(), "and strikes at nothing")
	_check(_one.state == State.HUNT, "so it comes again")


func test_after_a_strike_it_runs_off_and_is_gone() -> void:
	await _begin()
	_behind(7.0)
	_one._come_for(_target)
	await _wait_for(func() -> bool: return not _hits.is_empty(), 5.0)
	await _until(State.FLEE, 1.0)
	_check(_one.state == State.FLEE, "it has what it wanted")
	var took := await _wait_for(func() -> bool: return not _gone.is_empty(), 5.0)
	_check(took <= Stalker.GONE_AFTER + 0.1 and _has_gone(false), "%.1f s later nobody is there" % took)
	await _wait(0.5)
	_check(_hits.size() == 1, "one strike is all")


func test_it_does_not_come_for_ever() -> void:
	await _begin(Vector3(0.0, 0.0, -14.0))
	_behind(7.0)
	_one._come_for(_target)
	await _until(State.HUNT)
	var began := _lair.time
	while is_instance_valid(_one) and _one.state != State.FLEE and _lair.time - began < 15.0:
		# Always at the other end of the hall.
		if _one.position.distance_to(_target.position) < 6.0:
			_target.put_at(Vector3(0.0, 0.0, -14.0 if _one.position.z < -28.0 else -42.0))
		await tree.physics_frame
	_near(_lair.time - began, Stalker.HUNTS, 1.2, "seconds are enough")
	_check(_hits.is_empty(), "whoever is quick gets away")


func test_nobody_is_safe_on_top_of_something_low() -> void:
	await _begin()
	_behind(7.0)
	_target.state.position.y = 1.9
	_target.position.y = 1.9
	_put(_target.position * Vector3(1.0, 0.0, 1.0) + Vector3(0.0, 0.0, 1.5))
	_one.turn_to(State.ATTACK)
	_check(_one._gets(_target), "its arms are long")
	_target.position.y = 3.2
	_check(not _one._gets(_target), "but not that long")


# --- What keeps it away ---------------------------------------------------


## Every lamp of these rooms has power.
func _give_power(rooms: Array[RoomPlan]) -> void:
	for room in rooms:
		if not _floor.lamps.has(room):
			_floor.lamps[room] = DepthLamp.new()
			_floor.add_child(_floor.lamps[room])
		_floor.lamps[room].has_power = true


func test_it_never_goes_into_the_light() -> void:
	await _begin(Vector3(-11.0, 0.0, -10.0))
	var bright := _plan.room_at(Vector3(-14.0, 0.0, -10.0))
	_target.put_at(bright.middle)
	_give_power([bright] as Array[RoomPlan])
	_check(_lair.is_lit(_target.position) and _lair.is_lit(Vector3.ZERO), "there is light around somebody, and in the elevator")
	_put(Vector3(3.0, 0.0, -10.0))
	_one._come_for(_target)
	await _until(State.HUNT)
	var took := await _until(State.FLEE, 6.0)
	_check(_hits.is_empty() and not _lair.is_lit(_one.position), "it stops where the light begins, at %v" % _one.position)
	_check(took < 4.0, "and gives up after a moment, %.1f s" % took)


func test_a_broken_lamp_keeps_nobody_away() -> void:
	await _begin()
	var here := _plan.room_at(_target.position)
	_give_power([here] as Array[RoomPlan])
	_check(_lair.is_lit(_target.position), "a lamp with power does")
	_floor.lamps[here].is_broken = true
	_check(not _lair.is_lit(_target.position), "one that has burst does not")


func test_in_an_alarm_no_light_helps() -> void:
	await _begin()
	_give_power(_plan.rooms)
	_check(not _one._dares(_target.position), "before that it does not dare")
	_floor.is_alarm = true
	_check(_one._dares(_target.position), "then it does")
	_check(not _one._dares(Vector3.ZERO), "but never into the elevator")
	_put(_target.position + Vector3(0.0, 0.0, 8.0))
	_one._come_for(_target)
	_check(_one._hunts_for > Stalker.HUNTS_IN_ALARM, "and it does not give up that soon")
	await _wait_for(func() -> bool: return not _hits.is_empty(), 5.0)
	_check(_hits.size() == 1, "whoever stands still gets it")


func test_if_there_is_light_everywhere_it_gives_up() -> void:
	await _begin()
	_give_power(_plan.rooms)
	var took := await _wait_for(func() -> bool: return not _gone.is_empty(), 20.0)
	_check(_has_gone(false), "after %.1f s it is gone" % took)


# --- Getting rid of it ----------------------------------------------------


func test_nothing_kills_it_but_enough_shots_drive_it_off() -> void:
	await _begin()
	_behind(9.0)
	_one._come_for(_target)
	await _until(State.HUNT)
	_wound(_one, _one.most_health() - 1.0)
	_check(_one.state == State.HUNT, "almost")
	_wound(_one, 2.0)
	_check(_one.state == State.FLEE and not _one.down and _slain.is_empty(), "it runs, but nobody has killed it")
	_wound(_one, 1000.0)
	_check(not _one.down, "no matter what")
	await _wait_for(func() -> bool: return not _gone.is_empty(), 5.0)
	_check(_has_gone(true), "that hurt")
	_send()
	await _until_it_is_there()
	_check(_one.is_here, "and still it comes back")


func test_a_hard_strike_in_its_back_drives_it_off() -> void:
	await _begin()
	_behind(3.0)
	_wound(_one, Blade.DEADLY)
	_check(_one.state == State.FLEE and _one._was_hurt, "one is enough")


func test_two_of_you_need_more_shots() -> void:
	await _begin()
	var alone := _one.most_health()
	_plan.people = 2
	_near(_one.most_health(), alone * (1.0 + Stalker.FOR_EACH_FRIEND), 0.1, "health")


func test_it_does_not_count() -> void:
	await _begin()
	_behind(9.0)
	_check(_lair.left() == 0, "nobody has to get rid of it")
	_check(_lair.closest_to(_target.position, true) == _one, "but it is there")


# --- Light and sound around it --------------------------------------------


func test_light_fails_close_to_it() -> void:
	await _begin()
	_behind(10.0)
	_one._light_left = 0.2
	_near(_one.light_left(_one.position + Vector3.RIGHT * 4.0), 0.2, 0.001, "right next to it")
	_between(_one.light_left(_one.position + Vector3.RIGHT * 10.0), 0.3, 0.9, "a little further away")
	_check(_one.light_left(_one.position + Vector3.RIGHT * 16.0) == 1.0, "nothing happens far away")
	var fails := 0
	var was := 1.0
	for i in 1200:
		_one._physics_process(TICK)
		fails += 1 if _one._light_left < 1.0 and was == 1.0 else 0
		was = _one._light_left
	_between(fails, 5, 25, "times in ten seconds, so nothing flashes in anybody's eyes")
	_one.is_here = false
	_check(_one.light_left(_one.position) == 1.0, "and not at all while it is nowhere")


func test_it_whispers_while_it_stands_there_and_not_while_it_is_gone() -> void:
	await _begin()
	_behind(8.0)
	_check(_one._whisper.playing, "whoever listens knows where it is")
	_one._go_away(3.0)
	_check(not _one._whisper.playing, "or that it is gone")


func test_whoever_it_strikes_is_left_without_light() -> void:
	await _begin()
	var torch := Torch.new(_target)
	_floor.add_child(torch)
	torch._process(TICK)
	_check(torch.shines == 1.0, "before that it is fine")
	var hit := Hit.new()
	hit.monster = MonsterKind.STALKER
	_target.was_hit.emit(hit)
	torch._process(TICK)
	_check(torch.shines == 0.0, "then it is dark")
	torch._process(Torch.OUT)
	torch._process(TICK)
	_check(torch.shines == 1.0, "for a few seconds")


# --- In other games -------------------------------------------------------


func test_other_games_see_it_until_nobody_tells_of_it_any_more() -> void:
	await _begin()
	_behind(9.0)
	var shown := _lair.pictures(5.0)
	_check(shown.size() == 1 and shown[0].number == Stalker.NUMBER, "there is a picture of it")
	var bytes := MonsterPicture.bundle(1, 5.0, shown)
	var told := MonsterPicture.unpack(bytes)
	_check(told.size() == 1 and told[0].state == State.LURK and told[0].kind == MonsterKind.STALKER, "which fits into a bundle")
	_one._go_away(3.0)
	_check(_lair.pictures(5.1).is_empty(), "and none while it is nowhere")
	var there := _one.position
	await _hall(Vector3(0.0, 0.0, -30.0))
	var now := [5.0]
	_lair.decides = false
	_lair.their_clock = func() -> float: return now[0]
	_lair.show_pictures(told)
	await _physics_ticks(3)
	_check(_lair.stalker() != null and _lair.stalker().is_here and _lair.stalker().position.distance_to(there) < 0.1, "there it is")
	now[0] = 5.0 + Stalker.FORGOTTEN + 0.1
	await _physics_ticks(3)
	_check(_lair.stalker() == null, "and there it is not any more")


func test_its_picture_always_comes_first() -> void:
	await _begin()
	_behind(9.0)
	for i in 20:
		_awake(MonsterKind.CRAWLER, Vector3(i - 10.0, 0.0, -12.0))
	for i in 4:
		var shown := _lair.pictures(float(i))
		_check(shown.size() == Lair.PICTURES and shown[0].number == Stalker.NUMBER, "%d of them" % shown.size())
