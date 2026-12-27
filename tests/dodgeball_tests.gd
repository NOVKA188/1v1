extends "res://tests/fight_case.gd"
## The rocket of a dodgeball match: how it flies, who can bat it, and when the next one comes.

const LIGHT := BaseballBat.LIVELIER
const FAR := 20.0

var _bat: BaseballBat = _guns[BAT]
var _game: Dodgeball
## How they died, one after the other.
var _ends: Array[Hit] = []
## What the others would hear of, as [count, by, after].
var _said: Array[Array] = []


# --- Whom it hits ---------------------------------------------------------


func test_one_hit_is_enough_and_whoever_sent_it_gets_the_kill() -> void:
	for health: float in [100.0, 400.0]:
		await _court(FAR)
		_target.health = health
		var rocket := _send(_shooter, _target)
		await _wait(2.0)
		_check(_ends.size() == 1 and not is_instance_valid(rocket), "with %.0f health" % health)
		_check(_ends.size() == 1 and _ends[0].shooter == _shooter and _ends[0].is_sent_back(), "by whoever sent it")
		_check(_ends.size() == 1 and _ends[0].gun == _guns[ROCKETS], "with a rocket")


func test_it_goes_through_everybody_else() -> void:
	await _court(FAR)
	var between := _fighter(Vector3(FAR * 0.5, 0, 0))
	await _wait(0.1)
	_send(_shooter, _target)
	await _wait(1.5)
	_check(_ends.size() == 1 and between.health == between.rules.health, "somebody in its way is not hurt")
	_check(_own_hits.is_empty(), "nor is whoever sent it")


func test_whoever_stands_next_to_them_is_not_hurt() -> void:
	await _court(FAR)
	var beside := _fighter(Vector3(FAR, 0, 1.0))
	await _wait(0.1)
	_send(_shooter, _target)
	await _wait(1.5)
	_check(_ends.size() == 1 and beside.health == beside.rules.health, "there is no blast")


func test_nobody_is_to_thank_for_the_first_one() -> void:
	await _court(FAR)
	_send(_target, _target)
	await _wait(2.0)
	_check(_ends.size() == 1 and _ends[0].shooter == _target, "whoever does not bat it dies without help")


# --- How it flies ---------------------------------------------------------


func test_it_goes_after_them_wherever_they_walk() -> void:
	for keys: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		await _court(FAR)
		_target.walk(keys)
		_send(_shooter, _target)
		await _wait(2.5)
		_check(_ends.size() == 1, "walking %s" % keys)


## So the same aim always takes it around the same corner.
func test_it_flies_the_same_way_however_fast_it_is() -> void:
	var ways: Array[PackedVector3Array] = []
	for speed: float in [18.0, 40.0, 90.0]:
		await _court(FAR)
		var rocket := _send(_shooter, _target, Vector3(0.2, 0.5, 1.0).normalized() * speed)
		var way := PackedVector3Array()
		while is_instance_valid(rocket) and way.size() < 1000:
			way.append(rocket.global_position - _origin())
			await _physics_ticks(1)
		ways.append(way)
	for i in [1, 2]:
		var most := 0.0
		for at in ways[i]:
			most = maxf(most, _distance_to_way(at, ways[0]))
		_check(most < 1.2, "a faster one is %.2f m aside at most" % most)
	_check(_furthest_aside(ways[0]) > 4.0, "it makes an arc of %.1f m" % _furthest_aside(ways[0]))


func test_it_bounces_off_walls_and_goes_on() -> void:
	await _court(FAR)
	_block(Vector3(0, 0, -4.0), Vector3(30, 8, 1))
	await _settle()
	var rocket := _send(_shooter, _target, Vector3(0.3, 0, -1).normalized() * 30.0)
	await _wait(0.3)
	_check(is_instance_valid(rocket) and rocket.velocity.length() > 29.0, "it is as fast as before")
	await _wait(2.0)
	_check(_ends.size() == 1, "and gets them all the same")


func test_no_wall_is_high_or_wide_enough() -> void:
	for wall: Array in [[Vector3(FAR * 0.5, 0, 0), Vector3(1, 6, 24)], [Vector3(FAR - 1.5, 0, 0), Vector3(1, 4, 6)]]:
		await _court(FAR)
		_block(wall[0], wall[1])
		await _settle()
		_send(_shooter, _target)
		await _wait(4.0)
		_check(_ends.size() == 1, "a wall of %v" % wall[1])


## Behind a wall with a roof, it takes the way somebody would walk.
func test_it_knows_the_way_that_somebody_would_walk() -> void:
	await _court(FAR)
	var paths := await _behind_a_wall_with_a_roof()
	var rocket := _send(_shooter, _target)
	rocket.paths = paths
	await _wait(DodgeRocket.LOST - 0.2)
	_check(_ends.size() == 1, "around the corner")


func test_no_box_is_safe_for_long() -> void:
	await _court(FAR)
	await _put_into_a_box()
	_send(_shooter, _target)
	await _wait(DodgeRocket.LOST - 0.1)
	_check(_ends.is_empty(), "for a while no way leads in")
	await _wait(2.0)
	_check(_ends.size() == 1, "then it goes through the wall")


func test_a_dash_gets_you_out_of_its_way_but_it_comes_back() -> void:
	await _court(FAR)
	var rocket := _send(_shooter, _target)
	while rocket.global_position.distance_to(_target.middle()) > 3.5:
		await _physics_ticks(1)
	_target.state.velocity = Vector3.BACK * 25.0
	_target.state.position.y += 0.02
	_target.state.mode = MoveState.Mode.AIR
	await _wait(0.4)
	_check(_ends.is_empty(), "it flies past you")
	await _wait(4.0)
	_check(_ends.size() == 1, "and turns around")


## In circles, as fast as somebody can hop, or straight ahead.
func test_nobody_runs_away_from_it_for_ever() -> void:
	for turning: float in [0.0, 0.9, 2.0]:
		await _court(8.0)
		var seconds := 0.0
		# All of the circle has to be on the floor.
		_target.state.position.z += 17.0 / turning if turning else 0.0
		_send(_shooter, _target)
		while _ends.is_empty() and seconds < 20.0:
			var way := Vector3.RIGHT.rotated(Vector3.UP, seconds * turning)
			_target.state.velocity = Vector3(way.x * 17.0, _target.state.velocity.y, way.z * 17.0)
			if turning == 0.0:
				_target.state.position.x = fposmod(_target.state.position.x + 90.0, 180.0) - 90.0
			await _physics_ticks(1)
			seconds += TICK
		_check(_ends.size() == 1, "turning %.1f times a second: %.1f s" % [turning / TAU, seconds])


## Whoever hides or takes a long way must not get a faster one for that.
func test_only_a_hit_makes_it_faster_for_good() -> void:
	await _court(FAR)
	await _put_into_a_box()
	for speed: float in [18.0, 40.0]:
		var rocket := _send(_shooter, _target, Vector3.RIGHT * speed)
		var fastest := 0.0
		var before := rocket.global_position
		while rocket._age < DodgeRocket.LOST - 0.1:
			await _physics_ticks(1)
			fastest = maxf(fastest, rocket.global_position.distance_to(before) / TICK)
			before = rocket.global_position
		_between(fastest, maxf(speed, 21.0), maxf(speed, DodgeRocket.OUTRUNS) + 0.1, "one of %.0f m/s flies at, m/s" % speed)
		_near(rocket.velocity.length(), speed, 0.01, "and the next hit counts from, m/s")
		rocket.free()


## Or nobody could see it coming from around one.
func test_it_slows_down_around_a_corner() -> void:
	for speed: float in [18.0, 40.0, 80.0]:
		await _court(FAR)
		_block(Vector3(FAR * 0.5, 0, 0), Vector3(1, 6, 24))
		await _settle()
		var rocket := _send(_shooter, _target, Vector3(1.0, 0.2, 0.0).normalized() * speed)
		var paces := PackedFloat32Array()
		var before := rocket.global_position
		while is_instance_valid(rocket) and paces.size() < 600:
			await _physics_ticks(1)
			if is_instance_valid(rocket) and not rocket.has_struck:
				paces.append(rocket.global_position.distance_to(before) / TICK / speed)
				before = rocket.global_position
		paces.sort()
		var least := clampf(DodgeRocket.OUTRUNS / speed, 0.5, 1.0)
		_check(_ends.size() == 1, "%.0f m/s: it gets there" % speed)
		_between(paces[2], least - 0.02, minf(least + 0.12, 1.0), "%.0f m/s: at the slowest it has a share of" % speed)
		_near(paces[-3], 1.0, 0.02, "%.0f m/s: and later all of it again" % speed)


# --- The bat --------------------------------------------------------------


func test_only_whoever_it_is_after_can_bat_it() -> void:
	await _court(FAR)
	var between := _fighter(Vector3(FAR * 0.5, 0, 0.6))
	between.carry([BAT] as Array[int])
	await _wait(0.4)
	between.look_at_point(_shooter.eyes())
	var rocket := _send(_shooter, _target)
	while rocket.global_position.distance_to(between.eyes()) > 2.2:
		await _physics_ticks(1)
	between.hold_fire()
	await _wait(0.2)
	_check(is_instance_valid(rocket) and rocket.target == _target and rocket.shooter == _shooter, "it flies on past anybody else's bat")
	await _swing_in_time(_target, rocket)
	_check(is_instance_valid(rocket) and rocket.target != _target and rocket.shooter == _target, "but not past theirs")


func test_every_hit_makes_it_faster_and_a_hard_one_much_faster() -> void:
	await _court(FAR)
	var rocket := _send(_target, _shooter)
	var speed := DodgeRocket.FIRST_SPEED
	_near(rocket.velocity.length(), speed, 0.01, "the first one, m/s")
	for heavy: bool in [false, false, true, false]:
		var who: Dummy = rocket.target
		await _swing_in_time(who, rocket, heavy)
		speed *= _bat.home_run if heavy else LIGHT
		_check(rocket.shooter == who, "somebody met it")
		_near(rocket.velocity.length(), speed, 0.01, "heavy %s, m/s" % heavy)


func test_it_never_gets_faster_than_anybody_can_see() -> void:
	await _court(FAR)
	var rocket := _send(_target, _shooter)
	for i in 30:
		var who: Dummy = rocket.target
		rocket.global_position = who.eyes() + who.look()
		rocket._age = 1.0
		who.guns.is_heavy = false
		_bat.send_back(who, who.look())
	_near(rocket.velocity.length(), BaseballBat.FASTEST, 0.01, "after thirty hits, m/s")


## Otherwise nobody could keep up with a fast one.
func test_whoever_meets_it_can_swing_again_at_once() -> void:
	for meets: bool in [true, false]:
		await _court(FAR)
		var rocket := _send(_shooter, _target)
		if meets:
			await _swing_in_time(_target, rocket)
		else:
			_target.hold_fire()
			await _physics_ticks(1)
			_target.hold_fire(false)
		await _physics_ticks(2)
		var wait := _target.guns.fire_wait[BAT]
		_check((wait <= 0.0) == meets, "met it %s: %.2f s until the next swing" % [meets, wait])


func test_it_hangs_at_the_bat_for_a_moment() -> void:
	await _court(FAR)
	var rocket := _send(_shooter, _target)
	await _swing_in_time(_target, rocket)
	var at := _look_of(rocket).global_position
	await _physics_ticks(3)
	_check(_look_of(rocket).global_position.distance_to(at) < 0.01, "right after the hit")
	await _wait(DodgeRocket.HANGS)
	_check(_look_of(rocket).global_position.distance_to(at) > 0.3, "and then it is off")


## It does not matter how far away they are, nor how fast it is.
func test_it_flies_where_you_face() -> void:
	for distance: float in [FAR, 9.0]:
		for speed: float in [18.0, 60.0]:
			for look: Vector3 in [Vector3.RIGHT, Vector3(1, 0, 1), Vector3.BACK, Vector3(-1, 0, 1), Vector3.LEFT, Vector3(1, 1.4, 0)]:
				await _court(distance)
				var way := look.normalized()
				var rocket := _bat_away(way, speed)
				await _until(func() -> bool: return not is_instance_valid(rocket) or rocket.global_position.distance_to(_shooter.eyes()) > 7.0)
				var off := rad_to_deg(way.angle_to(rocket.global_position - _shooter.eyes())) if is_instance_valid(rocket) else INF
				var words := "%.0f m apart, %.0f m/s and facing %.1v" % [distance, speed, way]
				_check(off < 6.0, "%s: 7 m away it is %.1f degrees off" % [words, off])
				await _until(func() -> bool: return _ends.size() == 1)
				_check(_ends.size() == 1, "%s: then it turns to them" % words)


## You have to look at it to hit it, and then you look where you want it.
func test_it_turns_along_with_you_until_it_leaves_the_bat() -> void:
	await _court(FAR)
	var rocket := _bat_away(Vector3.RIGHT)
	await _physics_ticks(2)
	_shooter.look_at_point(_shooter.eyes() + Vector3.BACK * 10.0)
	await _until(func() -> bool: return rocket._age > 0.2)
	_check(rocket.velocity.angle_to(Vector3.BACK) < 0.2, "it flies where you look by then")
	_shooter.look_at_point(_shooter.eyes() + Vector3.LEFT * 10.0)
	await _physics_ticks(3)
	_check(rocket.velocity.angle_to(Vector3.BACK) < 0.2, "and from there on you cannot change it any more")


func test_it_comes_off_walls_and_floors_that_you_face() -> void:
	await _court(FAR)
	_block(Vector3(0, 0, -5.0), Vector3(30, 8, 1))
	await _settle()
	var rocket := _bat_away(Vector3(1, 0, -1).normalized())
	await _until(func() -> bool: return rocket._age * rocket.velocity.length() > 7.5)
	_check(rocket.velocity.angle_to(Vector3(1, 0, 1)) < 0.2, "at the same angle, %.1v" % rocket.velocity.normalized())


## Straight on for as long as it can, but not past them.
func test_it_turns_early_enough_to_get_them() -> void:
	for degrees: float in [15.0, 30.0, 45.0]:
		for speed: float in [18.0, 45.0, 90.0]:
			await _court(12.0)
			_bat_away(Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degrees)), speed)
			var seconds := 0.0
			while _ends.is_empty() and seconds < 4.0:
				await _physics_ticks(1)
				seconds += TICK
			# Not twice as long as the straight way, and the time that they have to see it.
			var most := 12.0 * 1.9 / speed + lerpf(0.12, 0.35, inverse_lerp(18.0, 100.0, speed))
			_check(seconds < most, "%.0f degrees aside and %.0f m/s: after %.2f s, %.2f at most" % [degrees, speed, seconds, most])


func test_it_never_flies_in_circles_around_anybody() -> void:
	for distance: float in [4.0, 7.0, 11.0]:
		for degrees: float in [45.0, 90.0, 135.0]:
			await _court(distance)
			_bat_away(Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degrees)), 40.0)
			await _wait(2.4)
			_check(_ends.size() == 1, "%.0f m away and %.0f degrees aside" % [distance, degrees])


## Somebody right in front of you could not see it coming.
func test_it_gives_them_time_to_see_it_coming() -> void:
	for case: Array in [[2.5, 18.0], [2.5, 60.0], [6.0, 40.0], [12.0, 90.0]]:
		await _court(case[0])
		var rocket := _send(_target, _shooter, Vector3.LEFT * case[1])
		_shooter.guns.is_heavy = false
		rocket.global_position = _shooter.eyes() + Vector3.RIGHT
		_bat.send_back(_shooter, Vector3.RIGHT)
		var seconds := 0.0
		while _ends.is_empty() and seconds < 3.0:
			await _physics_ticks(1)
			seconds += TICK
		_between(seconds, 0.24, 0.62, "%.1f m away and at %.0f m/s, seconds" % case)


# --- Whom it goes after next ----------------------------------------------


func test_a_batted_rocket_goes_after_whoever_you_aim_at() -> void:
	for which in 3:
		await _court(12.0)
		var others: Array[Fighter] = [_target, _fighter(Vector3(0, 0, 12.0)), _fighter(Vector3(0, 0, -12.0))]
		await _wait(0.1)
		var rocket := _send(_target, _shooter)
		_shooter.look_at_point(others[which].eyes())
		rocket.global_position = _shooter.eyes() + _shooter.look()
		_bat.send_back(_shooter, _shooter.look())
		_check(rocket.target == others[which], "number %d" % which)


## Where it flies and whom it is after belong together, so both are settled when it leaves.
func test_whoever_you_face_when_it_leaves_gets_it() -> void:
	await _court(12.0)
	var other := _fighter(Vector3(0, 0, 2.5))
	await _wait(0.1)
	var rocket := _bat_away(Vector3.RIGHT)
	_check(rocket.target == _target, "at first it is after whoever you look at")
	_shooter.look_at_point(other.eyes())
	await _until(func() -> bool: return rocket.target == other)
	var seconds := 0.0
	while not other.down and seconds < 2.0:
		await _physics_ticks(1)
		seconds += TICK
	_between(seconds, 0.4, 0.62, "somebody 2.5 m away still has time to see it, seconds")


func test_nobody_who_is_out_gets_it() -> void:
	await _court(12.0)
	var other := _fighter(Vector3(0, 0, 12.0))
	await _wait(0.1)
	var rocket := _send(_target, _shooter)
	_target.stay_down(10.0)
	_target.down = true
	rocket.global_position = _shooter.eyes() + Vector3.RIGHT
	_bat.send_back(_shooter, Vector3.RIGHT)
	_check(rocket.target == other, "the other one does")


func test_alone_you_play_against_yourself() -> void:
	await _court(12.0)
	_target.free()
	await _settle()
	_play()
	await _wait(Dodgeball.BREAK + DodgeRocket.RISES_FOR + 0.37)
	_check(_rocket() != null and _rocket().target == _shooter, "a rocket comes for you")
	await _swing_in_time(_shooter, _rocket())
	_check(_rocket().target == _shooter and _rocket().shooter == _shooter, "and after a hit it comes back to you")
	await _wait(4.0)
	_check(_ends.size() == 1, "until you miss it")


# --- One rocket after the other -------------------------------------------


func test_a_rocket_comes_once_everybody_is_there() -> void:
	await _court(FAR)
	_shooter.held_left = 1.0
	_play()
	await _wait(0.9 + Dodgeball.BREAK)
	_check(_rocket() == null, "not while somebody still has to stand still")
	await _wait(0.2)
	_check(_rocket() != null, "but a moment later")
	_near(_rocket().global_position.distance_to(_place()), 0.0, 0.1, "metres from where they come from")


## So you see it come, and whom it is after.
func test_a_new_one_lifts_off_slowly() -> void:
	await _court(FAR)
	_play()
	await _next_rocket()
	var heights: Array[float] = []
	for i in 4:
		var at := _rocket().global_position
		heights.append(at.y - _place().y)
		_check(Vector2(at.x, at.z).distance_to(Vector2(_place().x, _place().z)) < 0.01, "straight up")
		await _wait(DodgeRocket.RISES_FOR / 3.0)
	_between(heights[1], 0.05, 0.6, "metres after a third of the time")
	_between(heights[2], 1.0, 3.0, "after two thirds")
	_between(heights[3], 5.0, 9.0, "and in the end")


func test_the_next_one_goes_after_whoever_got_somebody() -> void:
	for round in 3:
		await _court(FAR)
		_play()
		await _next_rocket()
		var first: Dummy = _rocket().target
		var other := _target if first == _shooter else _shooter
		await _swing_in_time(first, _rocket())
		await _next_rocket()
		_check(_ends.size() == 1 and _rocket().target == first and not other.down, "after whoever hit it")
		_check(_rocket().velocity.length() == DodgeRocket.FIRST_SPEED, "and it is as slow as the first one")


func test_whoever_misses_the_first_one_is_not_after_that() -> void:
	await _court(FAR)
	_play()
	await _next_rocket()
	var first := _rocket().target
	await _next_rocket()
	_check(_rocket().target != first, "it is the turn of the other one")


func test_it_is_over_when_somebody_falls_out() -> void:
	for whom: bool in [true, false]:
		await _court(FAR)
		_play()
		await _until(func() -> bool: return _rocket() != null and _rocket()._age > 0.0)
		var after := _rocket().target
		var who := after if whom else (_target if after == _shooter else _shooter)
		who._perish(DeadlyPlace.Kind.VOID)
		await _physics_ticks(2)
		_check(_rocket() == null, "it was after them: %s" % whom)


func test_with_more_of_you_it_goes_on_until_it_gets_somebody() -> void:
	await _court(FAR)
	_fighter(Vector3(0, 0, 14.0))
	await _wait(0.1)
	_play()
	await _until(func() -> bool: return _rocket() != null and _rocket()._age > 0.0)
	for who: Fighter in [_shooter, _target]:
		if who != _rocket().target:
			who._perish(DeadlyPlace.Kind.VOID)
			break
	await _physics_ticks(2)
	_check(_rocket() != null, "somebody else falls into a pit")


## As friends do in the middle of an online match.
func test_it_goes_on_without_whoever_has_left() -> void:
	await _court(FAR)
	var third := _fighter(Vector3(0, 0, 14.0))
	await _wait(0.1)
	_play()
	await _until(func() -> bool: return _rocket() != null)
	var rocket := _rocket()
	_shooter.turn_shot(rocket, _shooter.eyes(), _shooter.eyes().direction_to(_target.middle()) * 40.0)
	_shooter.free()
	_check(rocket.shooter == _target, "it is nobody else's rocket any more")
	await _wait(0.3)
	_check(_rocket() == rocket and rocket.target == _target, "and it is still after them")
	_target.turn_shot(rocket, _target.eyes(), _target.eyes().direction_to(third.middle()) * 60.0)
	await _until(func() -> bool: return _rocket() == null)
	_check(_ends.is_empty() and third.down, "until it gets somebody else")
	_target.free()
	await _next_rocket()
	_check(_rocket().target == third, "the next one does not wait for whoever sent that one")


func test_no_rocket_comes_after_the_last_kill_or_in_another_match() -> void:
	await _court(FAR)
	_play()
	await _next_rocket()
	_game.stop()
	_check(_rocket() == null, "the last one is gone")
	await _wait(3.0)
	_check(_rocket() == null, "and that was it")
	_game.begin(false, true)
	await _wait(3.0)
	_check(_rocket() == null, "nor does one come where there are guns")
	_game.begin(true, true)
	await _wait(Dodgeball.BREAK + 0.1)
	_check(_rocket() != null, "but in the next match one does")
	_game.begin(true, true)
	_check(_rocket() == null, "which goes when that begins anew")


# --- What the other games hear --------------------------------------------


func test_it_says_everything_that_happens_to_a_rocket() -> void:
	await _court(FAR)
	_play()
	await _next_rocket()
	var first: Dummy = _rocket().target
	var other: Fighter = _target if first == _shooter else _shooter
	_check(_said.size() == 1 and _said[0] == [2, first, first], "a new one, and whom it is after")
	await _swing_in_time(first, _rocket())
	_check([4, first, other] in _said, "who hit it, and whom it is after now")
	await _until(func() -> bool: return not _rocket().is_in_their_hands())
	_check([5, first, other] in _said, "and that it has left them")
	var words := _said.size()
	await _wait(0.5)
	_between(_said.size() - words, 4, 6, "words in half a second")
	await _until(func() -> bool: return _rocket() == null)
	_check(_said[-1] == [6, first, null], "and that it is over")


## The other game may have to wait for the last word about where you look. If they send it back
## before that, it comes too late.
func test_whoever_sends_it_on_has_the_last_word() -> void:
	await _court(FAR)
	_play(false)
	var hit := _course(_shooter, _target, Vector3(1, 1, 0), Vector3.RIGHT * 30.0)
	hit.age = -0.1
	_game.hear(4, hit)
	_check(_rocket().is_in_their_hands(), "it hangs at the bat of whoever hit it")
	await _wait(0.15)
	_target.look_at_point(_shooter.eyes())
	_target.turn_shot(_rocket(), _rocket().global_position, Vector3.LEFT * 33.0)
	_check(_game.count == 6 and _rocket().target == _shooter, "they have sent it back")
	_game.hear(5, _course(_shooter, _target, Vector3(1, 1, 0), Vector3.BACK * 30.0))
	_check(_rocket().shooter == _target and _rocket().target == _shooter, "so it no longer matters where it flew before")


func test_another_game_can_tell_where_it_is() -> void:
	await _court(FAR)
	_play(false)
	await _wait(3.0)
	_check(_rocket() == null, "a guest waits for the first one")
	var course := _course(_shooter, _target, Vector3(4, 2, 1), Vector3.RIGHT * 30.0)
	_game.hear(2, course)
	_check(_rocket() != null and _rocket().target == _target and _rocket().shooter == _shooter, "it is there at once")
	_check(_rocket().global_position.is_equal_approx(course.at), "right there")
	_check(_rocket().is_turned, "and somebody has sent it back")
	_game.hear(2, _course(_shooter, _target, Vector3(5, 2, 1), Vector3.RIGHT * 30.0), 0.1)
	_near(_rocket().global_position.x - _origin().x, 8.0, 0.4, "where it must be by now, m")
	_check(_look_of(_rocket()).global_position.distance_to(course.at) < 0.1, "and nobody sees it jump")
	_game.hear(0, _course(_target, _shooter, Vector3.ZERO, Vector3.LEFT * 20.0))
	_check(_rocket().target == _target, "old news change nothing")
	_game.hear(4, _course(_shooter, null, Vector3(9, 1, 0), Vector3.ZERO))
	_check(_rocket() == null, "and it can say that it is over")
	_game.hear(2, course)
	_check(_rocket() == null, "which older news do not undo")


func test_another_game_shows_the_same_way_around_a_corner() -> void:
	await _court(FAR)
	var paths := await _behind_a_wall_with_a_roof()
	_play()
	_game.paths = paths
	_game._serve(_target)
	# Somebody comes in while it already looks for a way.
	await _wait(DodgeRocket.RISES_FOR + 0.37)
	var there := _send(_target, _target)
	there.paths = paths
	there.follow(_game.course())
	_game.went_on.connect(func(_is_ours: bool) -> void: there.follow(_game.course()))
	var worst := 0.0
	var ticks := 0
	while _rocket() and is_instance_valid(there):
		worst = maxf(worst, there.global_position.distance_to(_rocket().global_position))
		ticks += 1
		await tree.physics_frame
	_check(ticks > 120 and worst < 0.3, "never more than %.2f m beside it in %d ticks" % [worst, ticks])


# --- Helpers --------------------------------------------------------------


## Two of them with bats in their hands, that far from each other and face to face.
func _court(distance: float) -> void:
	for shot in tree.get_nodes_in_group(Projectile.GROUP):
		shot.free()
	if is_instance_valid(_game):
		_game.free()
	for place in tree.get_nodes_in_group(Dodgeball.PLACES):
		place.free()
	await _face_off(distance)
	var spot := Marker3D.new()
	spot.position = _place()
	spot.add_to_group(Dodgeball.PLACES)
	stage.add_child(spot)
	_ends.clear()
	for who: Dummy in [_shooter, _target]:
		who.died.connect(_ends.append)
		who.carry([BAT] as Array[int])
	await _wait(GunHandler.SWAP_TIME + 0.05)
	_shooter.look_at_point(_target.eyes())
	_target.look_at_point(_shooter.eyes())


## The target, so that only one way leads there, on foot.
func _behind_a_wall_with_a_roof() -> ArenaPaths:
	_block(Vector3(FAR * 0.5, 0, -3), Vector3(1, 12, 34))
	_block(Vector3(FAR, 5, 0), Vector3(20, 1, 60))
	await _settle()
	var paths := ArenaPaths.new()
	for spot: Vector3 in [Vector3.ZERO, Vector3(5, 0, 18), Vector3(15, 0, 18), Vector3(FAR, 0, 0)]:
		paths.spots.append(_origin() + spot)
	paths.prepare()
	for i in 3:
		paths.add_link(i, i + 1, ArenaPaths.Way.WALK)
	return paths


## The target, so that no way leads to it.
func _put_into_a_box() -> void:
	for side: Array in [[Vector3(-3, 0, 0), Vector3(1, 4, 7)], [Vector3(3, 0, 0), Vector3(1, 4, 7)], [Vector3(0, 0, -3), Vector3(5, 4, 1)],
			[Vector3(0, 0, 3), Vector3(5, 4, 1)], [Vector3(0, 4, 0), Vector3(7, 1, 7)]]:
		_block(Vector3(FAR, 0, 0) + side[0], side[1])
	await _settle()


func _place() -> Vector3:
	return _origin() + Vector3(8, 4, 0)


## A match between them, which this game or another one decides about.
func _play(is_host := true) -> void:
	_game = Dodgeball.new()
	_game.launcher = _guns[ROCKETS]
	stage.add_child(_game)
	_said.clear()
	_game.went_on.connect(func(is_ours: bool) -> void:
		if is_ours:
			_said.append([_game.count, _game.course().by, _game.course().after]))
	_game.begin(true, is_host)


## The one of the match, or null.
func _rocket() -> DodgeRocket:
	return _game.rocket if is_instance_valid(_game.rocket) else null


func _next_rocket() -> void:
	await _until(func() -> bool: return _rocket() == null)
	await _until(func() -> bool: return _rocket() != null)


## One without a match, on its way from somebody's eyes.
func _send(by: Fighter, after: Fighter, velocity := Vector3.ZERO) -> DodgeRocket:
	var from := by if by != after else (_shooter if after == _target else _target)
	var way := velocity if velocity else from.eyes().direction_to(after.eyes()) * DodgeRocket.FIRST_SPEED
	var course := _course(by, after, from.eyes() - _origin(), way)
	var rocket := DodgeRocket.new(_guns[ROCKETS], course)
	rocket._has_left = true
	stage.add_child(rocket)
	rocket.place(course.at, course.at)
	_end_with_a_strike(rocket)
	return rocket


## It comes for the shooter at that speed, and they send it back the way they face.
func _bat_away(way: Vector3, speed := DodgeRocket.FIRST_SPEED) -> DodgeRocket:
	var rocket := _send(_target, _shooter, Vector3.LEFT * speed / LIGHT)
	_shooter.look_at_point(_shooter.eyes() + way * 10.0)
	_shooter.guns.is_heavy = false
	# As far beside the crosshair as it often is.
	rocket.global_position = _shooter.eyes() + way.rotated(Vector3.UP, 0.6) * 1.5
	_bat.send_back(_shooter, way)
	return rocket


## Without a match, nobody else would put it out.
func _end_with_a_strike(rocket: DodgeRocket) -> void:
	while is_instance_valid(rocket) and not rocket.has_struck:
		await tree.physics_frame
	if is_instance_valid(rocket):
		rocket.burn_out()


func _course(by: Fighter, after: Fighter, at: Vector3, velocity: Vector3) -> DodgeRocket.Course:
	var course := DodgeRocket.Course.new()
	course.by = by
	course.after = after
	course.at = _origin() + at
	course.velocity = velocity
	course.is_turned = by != after
	return course


## Whoever it is after looks at it and swings when it is about to come within reach. Returns
## as soon as they have met it.
func _swing_in_time(who: Dummy, rocket: DodgeRocket, heavy := false) -> void:
	var early := 0.06 + (_bat.heavy_delay if heavy else 0.0)
	var met: Array[bool] = []
	rocket.sent_on.connect(func() -> void: met.append(true))
	for i in 1200:
		if not is_instance_valid(rocket) or met:
			break
		who.look_at_point(rocket.global_position)
		var gap := rocket.global_position.distance_to(who.eyes()) - _bat.reach
		var is_time := rocket._age > 0.0 and gap < rocket.velocity.length() * early
		who.hold_fire(is_time and not heavy)
		who.hold_second(is_time and heavy)
		await _physics_ticks(1)
	who.hold_fire(false)
	who.hold_second(false)


func _until(happened: Callable) -> void:
	for i in 1500:
		if happened.call():
			return
		await _physics_ticks(1)
	_check(false, "this never happened")


func _look_of(rocket: DodgeRocket) -> Node3D:
	return rocket.get_child(0)


func _furthest_aside(way: PackedVector3Array) -> float:
	var most := 0.0
	for at in way:
		most = maxf(most, absf(at.z))
	return most


func _distance_to_way(at: Vector3, way: PackedVector3Array) -> float:
	var least := INF
	for i in way.size() - 1:
		least = minf(least, Geometry3D.get_closest_point_to_segment(at, way[i], way[i + 1]).distance_to(at))
	return least
