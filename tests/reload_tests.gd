extends "res://tests/fight_case.gd"
## Loading guns, what shots do to your aim, and shots that use up nothing.


func test_a_magazine_goes_in_all_at_once() -> void:
	for which: int in [RIFLE, PLASMA, RAIL, EAGLE]:
		var gun := _guns[which]
		var g := Hands.new([gun])
		g.pull(0.0)
		g.wait(1.0 / gun.fire_rate)
		_check(g.state.loaded[0] == gun.shots - 1, "%s: one shot is gone" % gun.title)
		g.press_reload()
		_check(g.state.is_loading and g.state.loaded[0] == 0, "the old magazine goes with whatever was in it")
		g.wait(gun.reload_time - 0.05)
		_check(g.state.is_loading and g.state.loaded[0] == 0, "nothing is in it yet")
		var before := g.state.fired
		g.pull(0.01)
		_check(g.state.fired == before and g.clicks == 1, "so it only clicks")
		g.wait(0.06)
		_check(not g.state.is_loading and g.state.loaded[0] == gun.shots, "then all of them are (%d)" % g.state.loaded[0])


func test_other_guns_take_one_shot_after_the_other() -> void:
	for which: int in [SHOTGUN, ROCKETS, GRENADES]:
		var gun := _guns[which]
		var g := Hands.new([gun])
		g.state.loaded[0] = 0
		g.wait(0.02)
		_check(g.state.is_loading, "%s: empty, it loads by itself" % gun.title)
		g.wait(gun.reload_time)
		_check(g.state.loaded[0] == 1 and g.state.is_loading, "one is in, and the next is on its way")
		g.pull(0.01)
		_check(g.state.fired == 0, "firing has to wait for that one")
		g.wait(gun.reload_time)
		_check(g.state.fired == 1 and g.state.loaded[0] == 1, "then it fires, and one is left (%d)" % g.state.loaded[0])
		g.wait(3.0)
		_check(not g.state.is_loading and g.state.loaded[0] == 1, "nobody goes on loading it")
		g.press_reload()
		g.wait(gun.reload_time * (gun.shots - 1) + 0.05)
		_check(g.state.loaded[0] == gun.shots and not g.state.is_loading, "until you say so")


func test_an_empty_gun_loads_itself_after_the_last_shot() -> void:
	for gun in _guns.slice(0, KARAMBIT):
		var g := Hands.new([gun])
		g.state.loaded[0] = 1
		g.pull(0.0)
		g.wait(1.0 / gun.fire_rate - 0.03)
		_check(not g.state.is_loading, "%s: not before it could fire again" % gun.title)
		g.wait(0.05)
		_check(g.state.is_loading, "but right then")


func test_nothing_loads_unless_you_ask_for_it() -> void:
	var g := Hands.new(_guns)
	g.pull(0.0)
	g.wait(6.0)
	_check(g.state.loaded[RIFLE] == _guns[RIFLE].shots - 1, "not in your hand")
	g.take_out(SHOTGUN)
	g.wait(6.0)
	_check(g.state.loaded[RIFLE] == _guns[RIFLE].shots - 1, "and not while you hold another")
	g.press_reload()
	_check(not g.state.is_loading, "a full gun does not load either")


func test_putting_a_gun_away_breaks_off_the_loading() -> void:
	var g := Hands.new(_guns)
	g.pull(0.0)
	g.wait(0.2)
	g.press_reload()
	g.wait(_guns[RIFLE].reload_time - 0.1)
	g.take_out(SHOTGUN)
	g.wait(GunHandler.SWAP_TIME)
	g.pull(0.0)
	g.wait(1.0)
	g.press_reload()
	g.wait(0.2)
	g.take_out(RIFLE)
	_check(g.state.loaded[RIFLE] == 0 and not g.state.is_loading, "you come back to an empty rifle")
	g.wait(GunHandler.SWAP_TIME + _guns[RIFLE].reload_time - 0.1)
	_check(g.state.loaded[RIFLE] == 0, "and start all over")
	g.wait(0.2)
	_check(g.state.loaded[RIFLE] == _guns[RIFLE].shots, "with a new magazine")
	_check(g.state.loaded[SHOTGUN] == _guns[SHOTGUN].shots - 1, "the shotgun keeps the shells that are in")


func test_reload_waits_until_the_gun_is_ready() -> void:
	var g := Hands.new([_guns[RAIL]])
	g.pull(0.0)
	g.press_reload()
	_check(not g.state.is_loading and g.state.loaded[0] == 2, "not between two shots")
	g.wait(1.0 / _guns[RAIL].fire_rate)
	_check(g.state.is_loading, "but it is not forgotten")


func test_holding_the_trigger_goes_on_after_loading() -> void:
	var g := Hands.new([_guns[RIFLE]])
	g.trigger.fire = true
	g.wait(3.0 + _guns[RIFLE].reload_time + 0.5)
	_check(g.state.fired > 33, "it fires again without letting go (%d shots)" % g.state.fired)
	_check(g.clicks == 0, "and does not click all the while")


func test_shots_in_a_slide_use_up_nothing() -> void:
	await _empty_floor()
	var fighter := _fighter(Vector3(0, 0, 10))
	await _wait(0.3)
	var free_after := fighter.rules.slide_free_after
	_near(free_after, 0.05, 0.0, "seconds after the slide began")
	fighter.take_out(RIFLE)
	fighter._trigger.aim = Vector3.FORWARD
	fighter.state.velocity = Vector3(0, 0, -14)
	fighter._command.slide = true
	fighter._command.slide_pressed = true
	fighter._trigger.fire = true
	await _wait(1.0 / 120.0)
	fighter._command.slide_pressed = false
	var paid := _guns[RIFLE].shots - fighter.guns.loaded[RIFLE]
	_check(fighter.guns.fired == 1 and paid == 1, "the first shot of a tapped slide still counts")
	await _wait(0.6)
	_check(fighter.state.mode == MoveState.Mode.SLIDE and fighter.fires_for_free(), "sliding")
	_check(fighter.guns.fired >= 6 and _guns[RIFLE].shots - fighter.guns.loaded[RIFLE] == paid,
			"%d shots, and only %d used up" % [fighter.guns.fired, _guns[RIFLE].shots - fighter.guns.loaded[RIFLE]])
	fighter._command.slide = false
	await _wait(0.5)
	_check(_guns[RIFLE].shots - fighter.guns.loaded[RIFLE] >= paid + 3, "on foot they count again")
	fighter._trigger.fire = false


func test_zooming_in_makes_shots_stray_less() -> void:
	for gun in _guns.slice(0, KARAMBIT):
		_check(gun.spread_at(1.0) <= gun.spread * 0.5 and (gun.spread == 0.0 or gun.spread_at(1.0) < gun.spread_at(0.5)),
				"%s: from %.2f to %.2f degrees" % [gun.title, gun.spread, gun.spread_at(1.0)])
	await _empty_floor()
	var fighter := _fighter(Vector3.ZERO)
	await _settle()
	var widest := [0.0, 0.0]
	for zoomed in 2:
		fighter.zoomed = zoomed
		var keep := func(_gun: Gun, where: Trace) -> void:
			var way := (where.point - fighter.eyes()).normalized()
			widest[zoomed] = maxf(widest[zoomed], rad_to_deg(way.angle_to(Vector3.FORWARD)))
		fighter.shot_landed.connect(keep)
		_guns[SHOTGUN].shoot(fighter, fighter.eyes(), Vector3.FORWARD, 1)
		fighter.shot_landed.disconnect(keep)
	_between(widest[0], 4.5, 5.0, "degrees from the hip")
	_near(widest[1] / widest[0], _guns[SHOTGUN].zoom_spread, 0.02, "of that when zoomed in")


func test_the_desert_eagle_throws_your_aim_up_and_back() -> void:
	await _empty_floor()
	var fighter := _fighter(Vector3.ZERO)
	await _settle()
	fighter.take_out(EAGLE)
	await _wait(0.3)
	fighter._trigger.aim = Vector3.FORWARD
	fighter._trigger.fire = true
	await _wait(1.0 / 120.0)
	fighter._trigger.fire = false
	var highest := 0.0
	for i in 60:
		await _wait(1.0 / 120.0)
		highest = maxf(highest, rad_to_deg(fighter.pitch))
	_near(highest, _guns[EAGLE].recoil, 0.6, "degrees up")
	_between(rad_to_deg(fighter.pitch), 0.0, 1.2, "degrees left after half a second")
	await _wait(0.6)
	_near(rad_to_deg(fighter.pitch), 0.0, 0.1, "degrees in the end")
	_near(rad_to_deg(fighter.yaw), 0.0, 0.1, "degrees aside in the end")


func test_whoever_pulls_the_aim_back_down_is_not_pulled_twice() -> void:
	await _empty_floor()
	var fighter := _fighter(Vector3.ZERO)
	await _settle()
	fighter.take_out(EAGLE)
	await _wait(0.3)
	fighter._trigger.aim = Vector3.FORWARD
	fighter._trigger.fire = true
	await _wait(1.0 / 120.0)
	fighter._trigger.fire = false
	await _wait(0.06)
	fighter.pitch = 0.0
	await _wait(1.0)
	_between(rad_to_deg(fighter.pitch), -0.2, 0.9, "degrees, not far below where it was")
	fighter.pitch = deg_to_rad(88.0)
	await _wait(0.1)
	fighter._trigger.fire = true
	await _wait(1.0 / 120.0)
	fighter._trigger.fire = false
	await _wait(0.05)
	_check(rad_to_deg(fighter.pitch) <= 89.01, "never beyond straight up")
	await _wait(1.0)
	_near(rad_to_deg(fighter.pitch), 88.0, 0.3, "degrees again after that")


func test_a_desert_eagle_has_enough_for_three_heads() -> void:
	var gun: DesertEagle = _guns[EAGLE]
	_check(gun.damage * gun.head_bonus > MatchRules.new().health * 3.0, "%.0f health" % (gun.damage * gun.head_bonus))
	_check(gun.damage < MatchRules.new().health and gun.damage * 2.0 >= MatchRules.new().health, "and the body takes two")


## Hands that hold a few guns, without anybody around them.
class Hands:
	var state := GunState.new()
	var trigger := GunCommand.new()
	var clicks := 0
	var _handler: GunHandler

	func _init(guns: Array) -> void:
		_handler = GunHandler.new(Array(guns, TYPE_OBJECT, &"Resource", Gun))
		_handler.clicked.connect(func() -> void: clicks += 1)
		_handler.refill(state)

	func wait(seconds: float) -> void:
		for i in maxi(roundi(seconds * 120.0), 1):
			_handler.step(state, trigger, 1.0 / 120.0)

	func pull(seconds: float) -> void:
		trigger.fire = true
		wait(seconds)
		trigger.fire = false

	func press_reload() -> void:
		trigger.reload = true
		wait(0.0)
		trigger.reload = false

	func take_out(which: int) -> void:
		trigger.choose = which
		wait(0.0)
		trigger.choose = -1


func test_a_gun_at_rest_has_every_part_in_its_place() -> void:
	for show: Showing in _showings():
		show.settle()
		_check(show.moved().is_empty(), "%s: nothing is out of place at rest: %s" % [show.gun.title, show.moved()])
		_check(show.model.help() < 0.01, "the left hand is free")
		show.model.free()


func test_a_cooldown_and_loading_look_different() -> void:
	for show: Showing in _showings():
		show.settle()
		show.fire()
		var parts := {}
		for i in 10:
			show.hands.wait(0.1 / show.gun.fire_rate)
			show.look()
			for part in show.moved():
				parts[part] = true
			_check(show.tipped() < 0.01, "%s stays up between two shots" % show.gun.title)
		_check(not parts.is_empty() or show.gun is PlasmaGun, "while parts of it move: %s" % ", ".join(parts.keys()))
		show.hands.wait(0.05)
		show.hands.state.loaded[0] = show.gun.shots
		show.settle()
		_check(show.moved().is_empty(), "and is back for the next one: %s" % show.moved())

		show.empty()
		show.hands.press_reload()
		var helped := 0.0
		var tipped := 0.0
		while show.hands.state.is_loading:
			show.hands.wait(TICK)
			show.look()
			helped = maxf(helped, show.model.help())
			tipped = maxf(tipped, show.tipped())
		_check(helped > 0.8 and tipped > 0.3, "loading tips it over, and the left hand helps (%.2f, %.2f)" % [helped, tipped])
		show.settle()
		_check(show.moved().is_empty(), "then it is as before: %s" % show.moved())
		show.model.free()


func test_the_slide_stays_back_on_an_empty_desert_eagle() -> void:
	var show := Showing.new(_guns[EAGLE], stage)
	show.settle()
	show.hands.state.loaded[0] = 1
	show.fire()
	show.hands.state.loaded[0] = 0
	show.hands.state.fire_wait[0] = 0.0
	show.settle()
	_check(show.moved().has("Slide"), "back without a shot in it")
	show.hands.state.loaded[0] = 7
	show.settle()
	_check(not show.moved().has("Slide"), "ahead again with some")
	show.model.free()


func test_the_rail_gun_is_dark_until_it_is_ready() -> void:
	var show := Showing.new(_guns[RAIL], stage)
	show.settle()
	var core: Node3D = show.model.get_node("Held/Core")
	show.fire()
	show.look()
	_check(not core.visible, "a shot takes all of its light")
	show.hands.wait(0.5 / show.gun.fire_rate)
	show.look()
	_near(core.scale.z, 0.5, 0.02, "of it is back halfway to the next shot")
	show.empty()
	show.hands.press_reload()
	show.hands.wait(show.gun.reload_time * 0.5)
	show.look()
	_check(not core.visible, "and it is dark without a cell")
	show.model.free()


func _showings() -> Array[Showing]:
	var showings: Array[Showing] = []
	for gun in _guns:
		if not gun is Karambit:
			showings.append(Showing.new(gun, stage))
	return showings


## A gun's model together with the hands that work the gun.
class Showing:
	var gun: Gun
	var model: GunModel
	var hands: Hands
	var _rest := {}

	func _init(which: Gun, stage: Node) -> void:
		gun = which
		hands = Hands.new([which])
		model = which.model.instantiate()
		stage.add_child(model)
		for part: Node3D in model.find_children("*", "Node3D"):
			_rest[part] = [part.transform, part.visible]

	func fire() -> void:
		hands.pull(0.0)

	func empty() -> void:
		hands.state.loaded[0] = 0 if not gun.loads_singly else gun.shots - 1
		hands.state.fire_wait[0] = 0.0

	func look() -> void:
		model.step(TICK)
		model.work(hands.state, gun)

	func settle() -> void:
		for i in 240:
			look()

	func tipped() -> float:
		return model.get_node("Held").basis.get_rotation_quaternion().get_angle()

	## Parts that are not where the scene has them.
	func moved() -> PackedStringArray:
		var names := PackedStringArray()
		for part: Node3D in _rest:
			# A drum with four chambers looks the same after a quarter turn.
			var now := part.transform
			if part.name == "Drum":
				now.basis = Basis(Vector3.BACK, roundf(now.basis.get_euler().z / (PI * 0.5)) * -PI * 0.5) * now.basis
			var rest: Transform3D = _rest[part][0]
			var away := now.origin.distance_to(rest.origin) \
					+ now.basis.x.distance_to(rest.basis.x) + now.basis.z.distance_to(rest.basis.z)
			if part.visible != _rest[part][1] or part.visible and away > 0.002:
				names.append(part.name)
		return names
