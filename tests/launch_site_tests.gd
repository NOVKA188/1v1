extends "res://tests/arena_case.gd"
## Checks the map for dodgeball: fair for both sides, no dead ends, and a silo in the middle
## that a good run-up carries you across and everybody else falls into.

## The outer walls: half of the length, half of the width, and |x| + |z| at the corners.
const LENGTH := 27.0
const WIDTH := 21.0
const CORNER := 38.0
## From the middle to each of the eight sides of the silo, and of the pit around it.
const SILO := 4.5
const PIT := 9.0
const LOW := -2.5
const DECK := 3.0
const TANK := 5.0
const SMALL_TANK := 3.0
const TOP := 4.25
const ON_THE_ARM := Vector3(-11.0, DECK, -11.0)


func prepare() -> void:
	await _open("launch_site")


# --- Layout ---------------------------------------------------------------


func test_both_sides_are_equal() -> void:
	_check_both_sides_are_equal("ArenaBlock", [&"size", &"shape", &"corners"], 150)
	_check_both_sides_are_equal("ArenaPad", [&"size", &"kind"], 10)
	_check_both_sides_are_equal("HealthPack", [&"amount", &"most", &"back_after"], 4)
	_check_both_sides_are_equal("DeadlyPlace", [&"size", &"kind"], 1)


func test_spawns_are_solid_and_hidden_from_each_other() -> void:
	_check(_spawns().size() == 8, "%d of them" % _spawns().size())
	_check_the_starts()


func test_nobody_can_sit_on_top_of_the_outer_walls() -> void:
	_check_nobody_can_sit_on_the_walls(LENGTH, WIDTH, CORNER)


func test_every_place_has_a_second_way_in_and_out() -> void:
	_check_every_place_has_a_second_way()


## Whoever the rocket is after has to see it come, so there is a bit more in sight than elsewhere.
func test_views_are_wide_but_not_endless() -> void:
	_check_the_views(35.0, 50.0, 48.0, 56.0)


func test_the_opponent_can_get_to_every_health_pack() -> void:
	for pack: Node3D in tree.get_nodes_in_group(HealthPack.GROUP):
		var spot := _paths.spots[_paths.nearest(pack.global_position)]
		_check(spot.distance_to(pack.global_position) < 0.8, "%s has a place on it" % pack.name)


func test_a_lap_leads_around_everything() -> void:
	var starts := _starts()
	var sim := _player(starts[0].global_position, Vector3(-25, 0, 10))
	_check(_walk(sim, [Vector3(-25, 0, 10), Vector3(-25, 0, -10), Vector3(-19.5, 0, -16), Vector3(-15, 0, -20),
			Vector3(-7, 0, -18.6), Vector3(4, 0, -19.6), Vector3(13, 0, -19), starts[1].global_position]),
			"from one start to the other")
	_check(absf(sim.s.position.y) < 0.05, "always on the ground")
	_check(sim.time < 10.0, "in %.1f s" % sim.time)


# --- The silo -------------------------------------------------------------


func test_the_starts_lie_away_from_the_silo() -> void:
	for spawn: Node3D in _spawns():
		_check(_metres_to_death(spawn.global_position, 8.0) >= 7.0, "%s is away from it" % spawn.name)


func test_whoever_runs_over_the_rim_of_the_silo_dies_or_gets_across() -> void:
	var deaths := 0
	for turn in 16:
		for speed: float in [2.0, 6.0, 9.0, 16.0]:
			var way := _towards(turn / 16.0)
			var sim := _player(way * -(SILO + 1.6) + Vector3.UP * LOW, way * 100.0)
			sim.s.velocity = way * speed
			sim.forward()
			sim.run(0.25)
			sim.run_until(func() -> bool: return _kills(sim) or (sim.grounded() and sim.s.position.dot(way) > 0.0), 3.0)
			deaths += int(_kills(sim) == Kind.VOID)
			_check(_kills(sim) == Kind.VOID or sim.grounded(), "towards %d of 16 at %.0f m/s to %v" % [turn, speed, sim.s.position])
	_check(deaths > 40, "%d of them die" % deaths)


func test_a_dash_saves_whoever_runs_over_the_rim() -> void:
	for turn in 8:
		var way := _towards(turn / 8.0)
		var sim := _player(way * -(SILO + 1.6) + Vector3.UP * LOW, way * 100.0)
		sim.forward()
		_check(sim.run_until(func() -> bool: return not sim.grounded(), 1.0), "over it")
		sim.run(0.1)
		_face(sim, way * -100.0)
		sim.press_dash()
		sim.run(0.5)
		_check(sim.grounded() and sim.s.position.y > LOW - 0.1, "and back up, towards %d of 8" % turn)


## With the bat everybody runs faster. That changes nothing.
func test_only_a_dash_or_a_jump_right_at_the_rim_takes_you_over_the_silo() -> void:
	for is_light: bool in [false, true]:
		for leap: Array in [["a plain jump", false, false], ["a dash", true, false], ["a jump right at the rim", false, true]]:
			var sim := _player(Vector3(-8.0, LOW, 0), Vector3.ZERO)
			sim.cmd.light = is_light
			_leap(sim, Vector3.RIGHT, 10.35 if is_light else 9.0, leap[1], leap[2])
			_check((_kills(sim) == Kind.NONE) == (leap[1] or leap[2]), "%s ends at %v" % [leap[0], sim.s.position])


func test_a_slide_down_the_lane_carries_you_across_and_up_to_the_other_deck() -> void:
	var sim := _player(Vector3(-26.4, DECK, 0), Vector3.ZERO)
	sim.forward()
	_check(sim.run_until(func() -> bool: return sim.s.position.x > -22.4, 2.0), "to the edge of the deck")
	_check(sim.count(Event.SPEED_TILE) == 1, "over the tile")
	sim.hold_slide()
	sim.run_until(func() -> bool: return sim.s.position.x > -8.0, 3.0)
	_check(sim.speed() > 14.0, "%.1f m/s at the bottom" % sim.speed())
	sim.hold_slide(false)
	_leap(sim, Vector3.RIGHT, sim.speed(), false)
	_check(sim.grounded() and sim.s.position.x > 0.0, "over the silo to %v" % sim.s.position)
	_check(sim.run_until(func() -> bool: return sim.s.position.x > 23.5, 3.0), "and up the other lane")
	_near(sim.s.position.y, DECK, 0.05, "height of the other deck")
	_check(sim.time < 4.5, "in %.1f s" % sim.time)


# --- Up and down ----------------------------------------------------------


func test_jump_pads_lead_to_the_high_ground() -> void:
	var yard := Vector3(-20, 0, 10)
	var tanks := Vector3(-9.8, 0, 17.3)
	var gantry := Vector3(-10.4, 0, -18.6)
	var pit := Vector3(0, LOW, -6.95)
	for route: Array in [
		# from, over this pad, to, height there
		[Vector3(-20.5, 0, 13), yard, Vector3(-25, DECK, 6), DECK],
		[Vector3(-22.5, 0, 9), yard, Vector3(-14, TANK, 13), TANK],
		[Vector3(-10, 0, 20), tanks, Vector3(-13, TANK, 14), TANK],
		[Vector3(-13, 0, 19), tanks, Vector3(-7, SMALL_TANK, 16.8), SMALL_TANK],
		[Vector3(-7, 0, -19), gantry, Vector3(-14.8, TOP, -14.8), TOP],
		[Vector3(3, LOW, -6.5), pit, Vector3(-4.4, DECK, -4.4), DECK],
		[Vector3(-3, LOW, -6.5), pit, Vector3(5.5, 0, -11.5), 0.0],
	]:
		var sim := _player(route[0], route[1])
		sim.forward()
		_check(sim.run_until(func() -> bool: return sim.count(Event.JUMP_PAD) > 0, 2.0), "steps on the pad")
		sim.run_until(func() -> bool:
			_steer_to(sim, route[2])
			return sim.grounded() or _kills(sim), 3.0)
		_near(sim.s.position.y, route[3], 0.25, "height reached from %v towards %v" % [route[0], route[2]])


## The same pad throws whoever runs down the ramp to it over the silo, which is nine metres wide.
func test_a_pad_in_the_pit_takes_you_over_the_silo() -> void:
	var sim := _player(Vector3(0, 0, -15.5), Vector3.ZERO)
	sim.forward()
	_check(sim.run_until(func() -> bool: return sim.count(Event.JUMP_PAD) > 0, 2.0), "down the ramp onto the pad")
	sim.run_until(func() -> bool: return sim.grounded() or _kills(sim), 3.0)
	_check(sim.grounded() and sim.s.position.z > 0.0, "on the other side at %v" % sim.s.position)


func test_a_ramp_and_a_jump_lead_to_the_top_of_the_gantry() -> void:
	var sim := _player(Vector3(-20, 0, -4.8), Vector3(-15, 0, -10))
	_check(_walk(sim, [Vector3(-18.9, 0, -6.2), Vector3(-14.7, DECK, -10.4), Vector3(-12, DECK, -12)]), "up the ramp")
	_near(sim.s.position.y, DECK, 0.02, "height of the deck")
	_jump_to(sim, Vector3(-14.8, TOP, -14.8))
	_near(sim.s.position.y, TOP, 0.02, "height of the top")
	_check(sim.time < 4.0, "in %.1f s" % sim.time)


## One arm ends ten metres from the other, and the silo lies below.
func test_a_leap_takes_you_from_one_arm_to_the_other() -> void:
	for leap: Array in [["a plain jump", false, false], ["a dash", true, false], ["a jump right at the tip", false, true]]:
		var sim := _player(ON_THE_ARM, Vector3.ZERO)
		sim.cmd.light = true
		_leap(sim, Vector3(1, 0, 1).normalized(), 10.35, leap[1], leap[2])
		var is_over := sim.grounded() and sim.s.position.y > DECK - 0.1 and sim.s.position.x > 0.0
		_check(is_over == (leap[1] or leap[2]), "%s ends at %v" % [leap[0], sim.s.position])


func test_a_catwalk_leads_from_the_deck_to_the_top_of_the_gantry() -> void:
	var sim := _player(Vector3(-25, DECK, -4), Vector3(-22, DECK, -8))
	_check(_walk(sim, [Vector3(-21.9, DECK, -7.8), Vector3(-14.8, TOP, -14.8)]), "all the way")
	_near(sim.s.position.y, TOP, 0.02, "height of the top")
	_check(sim.time < 2.0, "in %.1f s" % sim.time)


# --- The opponent ---------------------------------------------------------


func test_no_way_of_the_opponent_goes_through_the_silo() -> void:
	_check_no_way_leads_into_death(0)


func test_the_opponent_gets_everywhere_alive() -> void:
	_check_the_opponent_gets_everywhere_alive(14.0)


func test_a_good_opponent_does_not_fall_in_by_itself() -> void:
	for area: Rect2 in [Rect2(-27, -21, 27, 42), Rect2(-10, -10, 20, 20)]:
		_check_a_good_opponent_does_not_fall_in(area, 40.0)


# --- Chaos ----------------------------------------------------------------


func test_random_play_never_breaks_out_or_gets_stuck() -> void:
	for seed_value in 14:
		_play_randomly(seed_value, 30.0)


func _is_inside(at: Vector3) -> bool:
	const SLACK := 0.05
	const REACH := PlayerMover.RADIUS - SLACK
	return (at.is_finite() and at.y > -14.0 and at.y < 50.0 and absf(at.x) < LENGTH - REACH and absf(at.z) < WIDTH - REACH
			and absf(at.x) + absf(at.z) < CORNER - REACH * sqrt(2.0))
