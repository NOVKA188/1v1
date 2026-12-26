extends "res://tests/fight_case.gd"
## Showing off a gun. Each of them has a trick of its own.

## Degrees in one tick. The revolver goes around the finger the fastest.
const FASTEST_TURN := 20.0
## Metres in one tick, for the hand.
const FASTEST_HAND := 0.07


func test_showing_off_waits_until_the_gun_is_ready() -> void:
	for which in SHOOTERS:
		var gun := _guns[which]
		var g := Hands.new([_guns[KARAMBIT], gun])
		g.take_out(1)
		g.show_off()
		_check(g.tricks == 0, "%s: not while it is still coming up" % gun.title)
		g.wait(GunHandler.SWAP_TIME)
		_check(g.tricks == 1 and g.state.twirl_left > 0.0, "but right after that")
		g.show_off()
		g.wait(gun.trick_time)
		_check(g.tricks == 1 and g.state.twirl_left == 0.0, "once is enough (%d)" % g.tricks)

		g.pull(0.0)
		g.wait(0.02)
		g.show_off()
		if gun is RailGun:
			_check(g.tricks == 2, "it can turn while its light comes back")
			continue
		_check(g.state.fired == 1 and g.tricks == 1, "not between two shots")
		g.wait(1.0 / gun.fire_rate)
		_check(g.tricks == 2, "but as soon as the next one is ready")


func test_whatever_you_do_with_a_gun_ends_its_trick() -> void:
	for which in SHOOTERS:
		var gun := _guns[which]
		var g := Hands.new([gun, _guns[KARAMBIT]])
		g.show_off()
		g.wait(0.3)
		g.pull(0.0)
		g.wait(0.02)
		_check(g.tricks == 1 and g.state.fired == 1 and g.state.twirl_left == 0.0, "%s: a shot comes right away" % gun.title)
		g.wait(1.0 / gun.fire_rate)

		g.show_off()
		_check(g.tricks == 2, "after it, you can show it off again")
		g.press_reload()
		_check(g.state.is_loading and g.state.twirl_left == 0.0, "loading ends it")
		g.show_off()
		g.wait(gun.reload_time + 0.1)
		_check(not g.state.is_loading and g.tricks == 2, "and nobody remembers what you ask for meanwhile")

		g.show_off()
		g.trigger.second = true
		g.wait(0.0)
		_check(g.tricks == 3 and g.state.twirl_left == 0.0, "so does aiming")
		g.show_off()
		g.trigger.second = false
		g.wait(0.1)
		_check(g.tricks == 3, "and nobody shows it off while they aim")

		g.show_off()
		g.take_out(1)
		_check(g.tricks == 4 and g.state.twirl_left == 0.0, "and so does another weapon")


func test_faster_hands_take_as_long_for_a_trick() -> void:
	for which: int in [RIFLE, KATANA]:
		var g := Hands.new([_guns[which]])
		g.trigger.haste = 1.5
		g.show_off()
		g.wait(_guns[which].trick_time - 0.05)
		_check(g.state.twirl_left > 0.0, "%s: it is still going on" % _guns[which].title)
		g.wait(0.06)
		_check(g.state.twirl_left == 0.0, "and then over")


# --- How they look --------------------------------------------------------


func test_every_gun_has_a_trick_of_its_own() -> void:
	var seen: Dictionary[String, String] = {}
	for show: Showing in _showings():
		show.settle()
		var parts := {}
		var tipped := 0.0
		for now: float in Trick.new(show):
			tipped = maxf(tipped, show.tipped())
			for part in show.moved():
				parts[part] = true
		var trick := ", ".join(parts.keys())
		_check(tipped > 0.6, "%s: turned by up to %.0f°" % [show.gun.title, rad_to_deg(tipped)])
		_check(not seen.has(trick), "nothing else moves like this: %s (%s)" % [trick, seen.get(trick, "")])
		seen[trick] = show.gun.title
		show.settle()
		_check(show.moved().is_empty(), "and all of it is back afterwards: %s" % show.moved())
		_check(show.model.hand().length() < 0.001 and show.model.fist().distance_to(GunModel.FIST) < 0.001, "with the hand where it was")
		show.model.free()


func test_the_rail_gun_turns_all_the_way_around() -> void:
	var show := Showing.new(_guns[RAIL], stage)
	show.settle()
	var held: Node3D = show.model.get_node("Held")
	var turned := 0.0
	var before := Vector2.ZERO
	for now: float in Trick.new(show):
		# Where the barrel points in the picture you see.
		var points := Vector2(-held.basis.z.x, -held.basis.z.y)
		if before.length() > 0.9 and points.length() > 0.9:
			turned += rad_to_deg(before.angle_to(points))
		before = points
	_near(absf(turned), 360.0, 5.0, "degrees around its middle")
	show.model.free()


func test_no_trick_jumps_even_when_it_is_broken_off() -> void:
	for show: Showing in _showings():
		show.settle()
		_check_that_nothing_jumps(show, "from the start to the end", show.gun.trick_time)
		for tenth in range(1, 10):
			var share := tenth / 10.0
			show.hands.trigger.second = false
			_check_that_nothing_jumps(show, "broken off after %.0f%%" % (share * 100.0), show.gun.trick_time * share)
			_check(show.moved().is_empty() and show.model.hand().length() < 0.001, "and soon it is as before: %s" % show.moved())
		show.model.free()


## The rail gun does not wait for its light before it turns.
func test_a_trick_right_after_a_shot_does_not_jump_either() -> void:
	var show := Showing.new(_guns[RAIL], stage)
	show.settle()
	show.fire()
	show.look()
	_check_that_nothing_jumps(show, "right after a shot, broken off in the middle", 0.5)
	show.model.free()


func test_a_shot_out_of_a_trick_leaves_from_where_it_points() -> void:
	for show: Showing in _showings():
		show.settle()
		var muzzle := show.model.muzzle()
		var furthest := 0.0
		for now: float in Trick.new(show):
			furthest = maxf(furthest, show.model.muzzle().distance_to(muzzle))
		_near(furthest, 0.0, 0.03, "%s: metres from the muzzle at rest" % show.gun.title)

		show.hands.show_off()
		for i in 60:
			show.hands.wait(TICK)
			show.look()
		_check(show.tipped() > 0.3, "it is in the middle of it")
		show.fire()
		show.hands.wait(0.02)
		show.look()
		_check(show.hands.state.fired == 1 and show.tipped() < 0.01 and show.model.hand().is_zero_approx(), "and up again with the shot")
		show.model.free()


# --- What you hear --------------------------------------------------------


func test_everybody_hears_a_trick() -> void:
	await _face_off(6.0)
	for which in SHOOTERS:
		var gun := _guns[which]
		_check(gun.trick_sounds.keys().max() < gun.trick_time and not gun.trick_sounds.is_empty(), "%s: every sound has its moment" % gun.title)
		_shooter.take_out(which)
		await _wait(0.5)
		var heard := {}
		_shooter._trigger.show_off = true
		for i in ceili(gun.trick_time / TICK) + 2:
			await tree.physics_frame
			await tree.process_frame
			_shooter._trigger.show_off = false
			for stream: AudioStream in gun.trick_sounds.values():
				var sound := _player_of(stream)
				if sound and sound.playing:
					heard[stream] = true
		var missing := gun.trick_sounds.values().filter(func(stream: AudioStream) -> bool: return not heard.has(stream))
		_check(missing.is_empty(), "you hear all of them: %s" % [missing])
		_check(_shooter.quiet_for < gun.trick_time, "so whoever shows off is not silent")


func test_a_shot_silences_the_trick() -> void:
	await _face_off(6.0)
	_shooter.take_out(PLASMA)
	await _wait(0.5)
	_shooter._trigger.show_off = true
	await _wait(TICK)
	_shooter._trigger.show_off = false
	await _wait(0.6)
	var hum := _player_of(_guns[PLASMA].trick_sounds.values()[0])
	_check(hum != null and hum.playing, "the ball hums on its way around the barrel")
	_shooter._trigger.fire = true
	await _wait(3.0 * TICK)
	_shooter._trigger.fire = false
	_check(not hum.playing, "and no longer after a shot")


# --- Helpers --------------------------------------------------------------


func _check_that_nothing_jumps(show: Showing, what: String, seconds: float) -> void:
	var held: Node3D = show.model.get_node("Held")
	var fastest := [0.0, 0.0]
	var last := [held.basis.get_rotation_quaternion(), show.model.hand()]
	show.hands.show_off()
	for i in roundi((seconds + 0.3) / TICK):
		if i == roundi(seconds / TICK):
			show.hands.trigger.second = true
		show.hands.wait(TICK)
		show.look()
		var now := [held.basis.get_rotation_quaternion(), show.model.hand()]
		fastest[0] = maxf(fastest[0], rad_to_deg(last[0].angle_to(now[0])))
		fastest[1] = maxf(fastest[1], last[1].distance_to(now[1]))
		last = now
	_check(fastest[0] < FASTEST_TURN and fastest[1] < FASTEST_HAND,
			"%s, %s: at most %.1f° and %.1f cm in a tick" % [show.gun.title, what, fastest[0], fastest[1] * 100.0])


## What plays that sound of the shooter, if it was ever needed.
func _player_of(stream: AudioStream) -> AudioStreamPlayer3D:
	for sound: AudioStreamPlayer3D in _shooter.get_node("Sounds").find_children("*", "AudioStreamPlayer3D", true, false):
		if sound.stream == stream:
			return sound
	return null


## Goes through a gun's trick tick by tick, and tells how many seconds of it are over.
class Trick:
	var _show: Showing

	func _init(show: Showing) -> void:
		_show = show

	func _iter_init(_iterator: Array) -> bool:
		_show.hands.show_off()
		_show.look()
		return true

	func _iter_next(_iterator: Array) -> bool:
		_show.hands.wait(TICK)
		_show.look()
		return _show.hands.state.twirl_left > 0.0

	func _iter_get(_iterator: Variant) -> float:
		return _show.hands.state.showing(_show.gun)
