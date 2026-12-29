extends "res://tests/picture_check.gd"
## Lets everything happen once in real matches. The game stops for a moment whenever the
## graphics card has to learn to draw something, so by then it has to know all of it:
##   godot --rendering-driver d3d12 --fixed-fps 20 -s tests/first_times.gd -- first.jpg
## That takes a while, so the fights against each other and the floors below can be looked at one
## by one, or side by side: -- first.jpg above, and -- first.jpg below

const Mode := MatchRules.Mode
## Until everything is over that comes before a fight.
const BEFORE := 1.5
const SOON := 0.3
## The opponent stands there, seen from you, so that you do not hit them.
const PLACE := Vector3(-1.5, 0.0, -4.0)
## More than anybody has.
const DEADLY := 1000.0
## The numbers of monsters that no floor has by itself.
const EXTRA := 900
## A run in which nobody waits close to the elevator, so nothing is there to see at first.
const SEED := 50

var _settings: Variant
var _game: Variant
var _me: Fighter
var _them: Fighter


func _initialize() -> void:
	await process_frame
	_settings = root.get_node("Settings")
	_settings.path = "user://first_times.cfg"
	# A small window is drawn quickly, even without a graphics card.
	_settings.change(_settings.options, &"fullscreen", false)
	root.size = SIZE
	# With a dummy there is no killcam.
	_settings.rules.opponent = MatchRules.Opponent.EASY
	if not "below" in OS.get_cmdline_user_args():
		await _fight_each_other()
	if not "above" in OS.get_cmdline_user_args():
		# Godot prepares new shapes for smooth edges by itself, but not for a picture without them.
		_settings.options.use(GameOptions.Quality.LOW)
		await _start(Mode.DESCENT)
		await _go_below()
	_close()


func _fight_each_other() -> void:
	await _start(Mode.GUNS)
	await _fire_everything()
	await _see_signs()
	await _die()
	await _choose_low_quality()
	await _fire_everything()
	await _look("A kill", func() -> void: _them.take(_hit(DEADLY, _me)))
	await _start(Mode.ABILITIES)
	for which in _me.abilities.size():
		await _use(which)
	await _start(Mode.DODGEBALL)
	await _look("A swing at a rocket", func() -> void: _press(&"fire"), 1.0)
	await _look("A hard one", func() -> void: _press(&"zoom"), 1.0)
	await _look("A rocket that flies into a trail", _meet_a_rocket)
	await _start(Mode.CARDS)
	await _see_cards()
	await _start(Mode.SUMO, MatchRules.Map.SKY_PILLAR)
	await _see_rounds()


## The way it is after an update: the menu shows the news before anybody plays.
func _start(mode: MatchRules.Mode, map := MatchRules.Map.FIGURE_EIGHT) -> void:
	if _game:
		_game.free()
	_settings.news_read = "an older one"
	_settings.rules.mode = mode
	_settings.rules.map = map
	_game = load("res://scenes/main.tscn").instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(SOON)
	_check(_game.get_node("Menu").visible, "The menu is open")
	_game.get_node("Menu")._set_open(false)
	_me = _game.get_node("Player")
	if mode == Mode.DESCENT:
		_bring_a_friend()
		_game.descent.seed_number = SEED
		_game.descent.go_down_to(1, 2)
	_them = _game.others()[0]
	# So that whatever happens to them lasts.
	_game.get_node("Reveals").set_physics_process(false)
	await _wait(BEFORE)
	_face_each_other()
	await _wait(SOON)
	_made = _made_so_far()


## Nobody else is there on the floors below, as long as you play alone.
func _bring_a_friend() -> void:
	var friend: Node3D = preload("res://scenes/bot.tscn").instantiate()
	friend.set_script(preload("res://tests/dummy.gd"))
	_game._add(friend, 1)


## They only do what they are told here.
func _face_each_other() -> void:
	var spot := Marker3D.new()
	_game.add_child(spot)
	spot.global_position = _me.position + PLACE.rotated(Vector3.UP, _me.yaw)
	spot.global_rotation.y = _me.yaw + PI * 0.75
	_them.appear_at(spot)
	_them.set_physics_process(false)
	# No rocket goes after whoever has to wait.
	_them.held_left = INF


## In the middle of a match, while the menu stops it and you look up into the sky. From then
## on, the card has to draw everything in another way.
func _choose_low_quality() -> void:
	_me.pitch = 1.3
	await _wait(SOON)
	_game.get_node("Menu")._set_open(true)
	_settings.options.use(GameOptions.Quality.LOW)
	_settings.changed.emit()
	await _wait(BEFORE)
	_game.get_node("Menu")._set_open(false)
	_me.appear_at(_me.spawn)
	_face_each_other()
	await _wait(SOON)
	_made = _made_so_far()


func _fire_everything() -> void:
	for which in _me.arsenal.size():
		await _fire(which)


## You and the opponent both, because your own hands are drawn another way.
func _fire(which: int) -> void:
	var gun := _me.arsenal[which]
	_take(which)
	await _wait(SOON)
	await _look(gun.title, func() -> void:
		_press(&"fire")
		_them.fired.emit(gun)
		if gun is Launcher:
			gun.shoot(_them, _them.eyes(), Vector3.UP, 1))
	if gun is Blade:
		await _look(gun.title + ", a hard strike", func() -> void: _press(&"zoom"), 0.6)


## Both have it in their hands then. Everybody gets the first blade there is along with a gun,
## and whoever holds that one already goes on holding it. So they take the last one before.
func _take(which: int) -> void:
	for who: Fighter in [_me, _them]:
		who.carry([who.arsenal.rfind_custom(func(gun: Gun) -> bool: return gun is Blade)])
		who.carry([which])
		if who.guns.current != which:
			_check(false, "%s is in hand" % who.arsenal[which].title)


func _see_signs() -> void:
	await _look("Through a scope", func() -> void:
		_take(_me.arsenal.find_custom(func(gun: Gun) -> bool: return gun.has_scope))
		Input.action_press(&"zoom"), 0.6)
	Input.action_release(&"zoom")
	await _look("A dash and a jump", func() -> void:
		_press(&"jump")
		_press(&"dash"))
	await _look("A hit", func() -> void: _me.landed_hit.emit(_them, _hit(10.0, _me)))
	await _look("A hard hit", func() -> void: _me.landed_hit.emit(_them, _hit(60.0, _me)))
	await _look("A kill", func() -> void: _them.take(_hit(DEADLY, _me)))
	_face_each_other()
	await _look("A hit on you", func() -> void: _me.take(_hit(10.0, _them)))
	await _look("Hardly any health", func() -> void: _me.health = 5.0)
	_me.health = _me.rules.health
	await _look("The board", func() -> void: _press(&"scores"))
	await _look("Somebody is given away", func() -> void: _them.is_revealed = true)
	await _look("You are given away", func() -> void: _me.is_revealed = true)


## And then the killcam.
func _die() -> void:
	await _look("Your death", func() -> void: _me.take(_hit(DEADLY, _them)))
	await _look("How they got you", func() -> void: pass, _me.down_left - 1.0)
	_check(_game.get_node("Killcam").is_on(), "The killcam is on")


func _use(which: int) -> void:
	_me.equip([which])
	await _look(_me.abilities[which].title, func() -> void: _press(&"ability_1"), 0.6)
	if _me.abilities[which] is Cloak:
		await _hide_with_everything()


## You see how your trail sends it back while you turn around.
func _meet_a_rocket() -> void:
	var rocket: DodgeRocket = _game.dodgeball.rocket
	var from := _me.middle() + _me.look() * 9.0
	rocket.place(from, from)
	rocket.velocity = _me.look() * -30.0
	rocket.target = _me
	rocket.shooter = _them
	rocket._age = 0.0
	_press(&"ability_1")


## You and the opponent both. For you it is over after a while.
func _hide_with_everything() -> void:
	_face_each_other()
	_them.show_as_clear_as(0.3)
	for which in _me.arsenal.size():
		_take(which)
		await _wait(0.1)
	await _look("With every weapon", func() -> void: pass, 0.1)
	_check(_me.is_hidden(), "You are still hidden")


## What there is to choose, what you hear of others, and the pictures of all of them.
func _see_cards() -> void:
	await _look("Three cards", func() -> void: _me.take(_hit(DEADLY, _them)))
	await _look("One of them is yours", func() -> void: _me.pick(_me.offer[0]))
	await _look("Somebody else has one", func() -> void: _them.picked.emit(0))
	_me.appear_at(_me.spawn)
	var others := range(_me.deck.size()).filter(func(number: int) -> bool: return not _me.deck[number] is LearnedAbility)
	for number in _me.deck.size():
		# Nobody has more abilities than these.
		if number not in others and number % Loadout.ABILITIES == 0:
			await _look("%s and %s" % [_me.deck[number].title, _me.deck[number + 1].title], func() -> void:
				_me.cards = PackedInt32Array(others + [number, number + 1])
				_press(&"scores"))


## The rim breaks off, and you fall twice: by yourself, and because somebody has hit you.
func _see_rounds() -> void:
	var rim: BreakingRim = _game.sumo.rim()
	# By now they may have thrown you off.
	_game.restart()
	await _wait(Sumo.HELD)
	await _look("A swing", func() -> void: _press(&"fire"), 0.6)
	await _look("A rim that shakes", func() -> void: rim._go_to(BreakingRim.RINGS[0][2] - 1.0))
	await _look("One that breaks off", func() -> void: rim._go_to(BreakingRim.RINGS[0][2] + 0.3))
	for is_pushed: bool in [false, true]:
		# After a shorter round there is no killcam.
		await _wait(BEFORE)
		await _look("A fall", func() -> void:
			if is_pushed:
				_me.take(_hit(10.0, _them))
			_me.held_left = 0.0
			_me.state.position = rim.global_position + Vector3(12.0, -4.0, 0.0))
		await _look("What you see after that", func() -> void: pass, 1.6)
		_check(_me.down and _game.get_node("Killcam").is_on() == is_pushed, "You are out, and see who did it")
		await _look("The next round", func() -> void: pass, _game.sumo.break_left + 0.2)
		_check(not _me.down, "You are back")


## From the first floor right to the bottom. Those who live there only stand around.
func _go_below() -> void:
	var descent: Descent = _game.descent
	await _arrive(descent)
	descent.lair.set_physics_process(false)
	await _walk_around(descent.plan)
	var room := descent.plan.entry().middle
	_me.put_at(room + Vector3.BACK * 4.0)
	_me.yaw = 0.0
	_them.put_at(room + Vector3(-2.0, 0.0, -1.0))
	for kind in MonsterKind.GIANT:
		var one := descent.lair.bring(EXTRA + kind, kind, room)
		await _look("A " + MonsterKind.NAMES[kind], one.turn_to.bind(Monster.State.HUNT))
		await _look("It falls to pieces", one.take.bind(_hit(DEADLY, _me)))
	await _look("A thrown head", descent.lair.throw_head.bind(room + Vector3.UP * 1.5, Vector3(3.0, 3.0, -9.0)), 0.6)
	await _look("The lights go out", descent.go_dark)
	await _look("A friend goes down", func() -> void: _them.take(_bite(_them)), 0.6)
	await _look("You help them", func() -> void: _me.put_at(descent.rescue.place_of(_them)), 1.5)
	await _look("They are up again", func() -> void: pass, Rescue.SECONDS)
	await _look("You go down", func() -> void: _me.take(_bite(_me)), 0.6)
	await _look("They help you", func() -> void: _them.put_at(descent.rescue.place_of(_me)), Rescue.SECONDS + 1.0)
	_check(not _me.down, "You are up again")
	await _look("The board below", func() -> void: _press(&"scores"))
	await _lift_a_door(descent)
	var seen: Array[ErrandPlan.Kind] = []
	await _do_something_new(descent, seen)
	await _throw_the_main_switch(descent, seen)
	await _run_for_it(descent)
	var has_burst := false
	for number in range(2, FloorPlan.FLOORS + 1):
		if number > 2:
			descent.go_down_to(number, 2)
		else:
			await _see_the_shaft(descent.elevator)
		await _arrive(descent)
		descent.lair.set_physics_process(false)
		await _walk_around(descent.plan)
		has_burst = has_burst or await _let_a_lamp_burst(descent.built)
		if number == Director.FOLLOWS_FROM:
			await _meet_the_stalker(descent)
			await _ride_past_it(descent.elevator)
		await _let_it_look(descent)
		await _turn_your_back(descent)
		await _do_something_new(descent, seen)
	_check(seen.size() == ErrandPlan.Kind.size(), "You have done everything that there is to do")
	await _let_it_go_by(descent)
	_check(has_burst, "You have been below a lamp that bursts")
	await _meet_the_giant(descent)


## That is only something to do once all the rest is done.
func _throw_the_main_switch(descent: Descent, seen: Array[ErrandPlan.Kind]) -> void:
	var lever := descent.errand.main_switch()
	seen.append(lever.job.kind)
	await _look("It is all that is left to do", func() -> void:
		for chore in descent.errand.chores:
			if chore != lever and not chore.is_done():
				descent.errand.turn(chore, Chore.State.DONE, null, chore.position)
		_me.put_at(lever.job.stand() + lever.job.into)
		_me.yaw = atan2(lever.job.into.x, lever.job.into.z))
	await _look("You pull at it together", func() -> void:
		lever.progress = 0.7
		_them.put_at(lever.job.stand())
		_me.put_at(lever.job.stand()))
	await _look("The floor wakes up", func() -> void: pass, Elevator.SIREN_TURN * 0.5)
	_check(descent.is_run(), "You have to run")


## One room goes behind you, and all the others once you are on board. This game lets them fall when
## it is time for a picture of it.
func _run_for_it(descent: Descent) -> void:
	var collapse := descent.collapse
	collapse.decides = false
	var route := descent.plan.escape.route
	var door := route[0].door_at(descent.plan.escape.exit_of(route[0]))
	var way := (route[1].middle - route[0].middle).normalized()
	await _look("You look back", func() -> void:
		_them.put_at(route[-1].middle)
		_me.put_at(door * Vector3(1.0, 0.0, 1.0) + way * 1.5)
		_me.yaw = atan2(way.x, way.z)
		_me.pitch = -0.7)
	await _look("A room cracks", collapse.hear.bind(1, 0))
	await _look("It falls", collapse.hear.bind(1, 1), 0.6)
	await _look("Nothing is left of it", func() -> void: pass, Collapse.OUT_OF_SIGHT)
	await _look("The elevator leaves", func() -> void:
		_me.pitch = 0.0
		_me.yaw = 0.0
		for who: Fighter in [_me, _them]:
			who.put_at(Vector3(float(who == _me), 0.0, 1.0)), Descent.WAITS + 0.4)
	_check(descent.phase == Descent.Phase.RIDE and collapse.is_over() == false, "All that is left falls")
	await _look("It hangs there", func() -> void: pass, 1.5)
	_check(collapse.eye.goal == collapse.eye.place, "Somebody looks in")
	await _look("It goes down", func() -> void: descent.elevator.wait_left = 0.01)


## On the way down, before one floor is swapped for the next.
func _see_the_shaft(elevator: Elevator) -> void:
	_me.put_at(Vector3(0.0, 0.0, 1.0))
	_me.yaw = 0.0
	await _look("What goes by on the way down", func() -> void: pass)
	await _look("Somebody in the shaft", elevator.shaft.show_stranger)
	_check(not elevator.is_covered() and elevator.is_riding(), "The floor is still the old one")
	elevator.shaft.stranger.hide()


## Once more on a floor that is already there, so nothing else is new.
func _ride_past_it(elevator: Elevator) -> void:
	_me.put_at(Vector3(0.0, 0.0, 1.0))
	_me.yaw = 0.0
	elevator.ride(4.0, Elevator.Ride.PAST_IT)
	await _look("The shaft has no wall any more", func() -> void: pass, elevator.ride_time * 0.3)
	_check(elevator.beyond.visible, "Something is there")
	await _look("It looks in", func() -> void: pass, elevator.ride_time * 0.35)
	_check(elevator.beyond.open == 1.0, "It is awake")
	await _look("The gate opens again", func() -> void: elevator.ride_left = 0.05, BEFORE)


## On the last floor before the bottom, because that is where most of it can be seen.
func _let_it_go_by(descent: Descent) -> void:
	var room := descent.plan.entry().middle
	_me.put_at(room)
	_me.pitch = -0.8
	await _look("Something goes by below", descent.lair.go_by_below.bind(_me, room + Vector3.FORWARD * 8.0), 1.5)
	var beneath := descent.lair.beneath
	_check(beneath.state == Beneath.State.STAYS, "It has found you")
	await _look("It looks up", func() -> void: pass, 1.5)
	await _look("It goes on", beneath.leave, 1.0)
	beneath.queue_free()
	_me.pitch = 0.0


## One of each kind that looks at you on this floor. Nobody else is close.
func _let_it_look(descent: Descent) -> void:
	descent.hush.set_physics_process(false)
	var known: Array[Script] = []
	for room in descent.built.watchers:
		var one := descent.built.watchers[room]
		if one.get_script() in known:
			continue
		known.append(one.get_script())
		_stand_in(descent.plan, room)
		if one is HoleEye:
			_me.put_at(Vector3(room.middle.x, 0.0, room.holes[0].end.y + 0.7))
			_me.yaw = 0.0
			_me.pitch = -0.8
		elif one is LidEye:
			_me.put_at(room.middle + one.basis.x * 2.0)
			_me.yaw = atan2(-one.basis.z.x, -one.basis.z.z)
		else:
			_me.pitch = 0.9
		one.who = _me
		var most := [0.0]
		await _look("Something looks at you", _watch.bind(one, most), 3.0)
		_check(most[0] > 0.8, "It is there (%.2f)" % most[0])
		one.who = null
		_me.pitch = 0.0
	descent.hush.set_physics_process(true)


## Keeps how much there was of it at most.
func _watch(one: Watcher, most: Array) -> void:
	for i in 55:
		await process_frame
		most[0] = maxf(most[0], one.presence())


## A room is drawn again while you do not look, and then you do.
func _turn_your_back(descent: Descent) -> void:
	for room in descent.plan.rooms:
		if room.restless:
			_stand_in(descent.plan, room)
			await _look("This room was not like that", func() -> void:
				room.turn_to(_me.position, descent.plan.theme)
				descent.built.swap_looks(room, descent.built.looks_of(room)))
			return


## It follows you, comes for you, and is gone again.
func _meet_the_stalker(descent: Descent) -> void:
	var lair := descent.lair
	_me.put_at(descent.plan.entry().middle + Vector3.BACK * 4.0)
	_me.yaw = 0.0
	var one := lair.send_stalker()
	one.prey = _me
	await _look("Somebody who follows you", one._stand.bind(_me.position + Vector3.FORWARD * 6.0), 1.2)
	await _look("They have been seen", one.turn_to.bind(Monster.State.SCREAM), Stalker.SCREAMS)
	await _look("They raise an arm", one.turn_to.bind(Monster.State.WARN))
	var hit := _bite(_me)
	hit.monster = MonsterKind.STALKER
	hit.amount = 10.0
	await _look("They take your light", _me.take.bind(hit), Torch.OUT + 0.3)
	await _look("All light is gone for a blink", one.vanish, 0.6)
	_check(lair.stalker() == null, "Nobody is there any more")


## True if there is one that has power.
func _let_a_lamp_burst(built: BuiltFloor) -> bool:
	for room in built.lamps:
		var lamp := built.lamps[room]
		if lamp.bursts and lamp.glow > 0.5:
			await _look("A lamp bursts", func() -> void: _me.put_at(room.middle * Vector3(1.0, 0.0, 1.0) + Vector3.BACK), DepthLamp.TREMBLES + 0.5)
			return lamp.is_broken
	return false


## A floor is built while nobody can see it. That is a good moment to learn something new, because
## nothing else happens. So it only counts from when the gate opens.
func _arrive(descent: Descent) -> void:
	descent.elevator.ride_left = descent.elevator.ride_time * 0.7
	await descent.furnished
	await _wait(SOON)
	print("Learned on the way to floor %d: %d" % [descent.number, _made_so_far() - _made])
	_made = _made_so_far()
	await _look("The gate opens", func() -> void: descent.elevator.ride_left = 0.05, BEFORE)


## The fog hides what is far away, so everything is new to whoever gets there. What stands in a room is
## always drawn in the same way, but what is in a hole is not.
func _walk_around(plan: FloorPlan) -> void:
	var known: Array[String] = []
	for room in plan.rooms:
		var title: String = room.purpose.title if room.holes else RoomPlan.Kind.find_key(room.kind)
		if title not in known:
			known.append(title)
			await _look("Floor %d, %s" % [plan.number, title], _stand_in.bind(plan, room))


func _stand_in(plan: FloorPlan, room: RoomPlan) -> void:
	_me.put_at(plan.place_of(plan.ground_of(room)[0]))
	var way := room.middle - _me.position
	_me.yaw = atan2(-way.x, -way.z)


func _lift_a_door(descent: Descent) -> void:
	var door: HeavyDoor = descent.built.doorman.doors[0]
	_me.put_at(Vector3(door.position.x, 0.0, door.position.z) + door.global_basis.z)
	_me.yaw = door.rotation.y
	await _look("You lift a door", func() -> void: pass, HeavyDoor.LIFTS + 0.2)
	_check(door.open == 1.0, "It is open")


## Whatever this floor has that none before had.
func _do_something_new(descent: Descent, seen: Array[ErrandPlan.Kind]) -> void:
	var chores := descent.errand.chores.filter(func(chore: Chore) -> bool: return chore.job.kind not in seen)
	if chores.is_empty():
		return
	var chore: Chore = chores[0]
	seen.append(chore.job.kind)
	var title: String = ErrandPlan.Kind.find_key(chore.job.kind)
	await _look("A %s waits" % title, func() -> void:
		_me.put_at(chore.job.stand() + chore.job.into)
		_me.yaw = atan2(chore.job.into.x, chore.job.into.z), 0.1)
	await _look("You get to work", func() -> void: _me.put_at(chore.job.stand()), Errand.CALM)
	if chore is Fuse:
		_check(_me.burden != null, "You carry it")
		await _look("You put it down", _me.let_go.emit)
	if chore is Breaker:
		await _look("It falls back", func() -> void: descent.errand.time_left = 0.01, Errand.RESTS + 0.5)
	await _look("It is done", descent.errand.turn.bind(chore, Chore.State.DONE, null, chore.position), Descent.DARK + SOON)


func _meet_the_giant(descent: Descent) -> void:
	descent.go_down_to(FloorPlan.FLOORS + 1, 2)
	await _arrive(descent)
	var giant := descent.giant()
	_me.put_at(descent.plan.middle_of_hall() + Vector3.BACK * 11.0)
	await _look("The Giant", giant.turn_to.bind(Monster.State.HUNT))
	for act: Giant.Act in [Giant.Act.STOMP, Giant.Act.BEAM, Giant.Act.CALL]:
		await _look("It does what it can", func() -> void:
			giant.act = act
			giant.turn_to(Monster.State.ATTACK), 0.6)
	await _look("It falls", giant.die.bind(_hit(DEADLY, _me)), 1.0)
	_me.pitch = -0.4
	for moment: Array in [["All light goes out", Awakening.GOES_DARK], ["The ground shines", Awakening.OPENS],
			["It opens", Awakening.BLACK - 1.0], ["Everything is black", Awakening.ENDS]]:
		await _look(moment[0], func() -> void: pass, moment[1] - descent.awakening.time + SOON)
	_check(descent.is_won, "And that was all of it")


func _bite(who: Fighter) -> Hit:
	var hit := Hit.new()
	hit.amount = DEADLY
	hit.shooter = who
	hit.monster = MonsterKind.CRAWLER
	hit.from = who.position + Vector3.FORWARD
	return hit


func _look(title: String, what: Callable, seconds := SOON) -> void:
	what.call()
	await _wait(seconds)
	_pictures.append(await _picture())
	_check_nothing_was_new(title)


func _press(key: StringName) -> void:
	Input.action_press(key)
	create_timer(0.1).timeout.connect(Input.action_release.bind(key))


func _hit(amount: float, shooter: Fighter) -> Hit:
	var hit := Hit.new()
	hit.amount = amount
	hit.shooter = shooter
	hit.gun = shooter.gun()
	hit.from = shooter.eyes()
	return hit


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## What you see, not a view of its own.
func _picture() -> Image:
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.resize(SIZE.x, SIZE.y)
	return picture
