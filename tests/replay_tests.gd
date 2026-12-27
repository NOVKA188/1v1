extends "res://tests/test_case.gd"
## Plays in the real game, and then looks at the recording of it: in a killcam, in the menu
## and out of a file.

const Level := MatchRules.Opponent
const What := Recording.What
## Nobody's own replays get in the way.
const FOLDER := "user://replay_tests"

var _game: Variant
var _player: Variant
var _killcam: Variant
var _menu: Variant
var _settings: Variant


func prepare() -> void:
	_settings = tree.root.get_node("Settings")
	_settings.rules.opponent = Level.TARGET
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_player = _game.get_node("Player")
	_killcam = _game.get_node("Killcam")
	_menu = _game.get_node("Menu")
	await _wait(0.2)


# --- What is in a recording -----------------------------------------------


func test_actors_are_where_the_fighters_were() -> void:
	_fight(Level.MEDIUM)
	var recording: Recording = _game.recorder.recording
	var rival: Fighter = _game.rival()
	var places := {}
	Input.action_press("move_forward")
	for i in 600:
		await tree.physics_frame
		places[recording.length] = [_player.position, rival.position]
	Input.action_release("move_forward")

	var screen: Variant = _show(recording, 60.0)
	var worst := [0.0, 0.0]
	for i in 480:
		await tree.physics_frame
		var at := roundi(screen.at)
		for off: float in [_actor(screen, _player).position.distance_to(places[at][0]),
				_actor(screen, rival).position.distance_to(places[at][1])]:
			worst[at % 2] = maxf(worst[at % 2], off)
	_check(worst[0] < 0.01, "nobody is off by more than %.3f metres where there is a picture" % worst[0])
	_check(worst[1] < 0.25, "and by %.3f between two, where somebody may have started a dash" % worst[1])
	screen.free()


func test_everything_happens_once_and_at_its_time() -> void:
	_settings.rules.opponents = 4
	_fight(Level.EXTRA_HARD)
	var recording: Recording = _game.recorder.recording
	var fired := [0]
	var count := func(_number: int, _from: Vector3, _way: Vector3) -> void: fired[0] += 1
	for who: Fighter in _game.others():
		who.shot_left.connect(count)
	var time := 0.0
	while fired[0] <= 50 and time < 60.0:
		await _wait(5.0)
		time += 5.0
	var shots := recording.events.filter(func(event: Array) -> bool: return event[1] == What.SHOT)
	_check(shots.size() == fired[0] and fired[0] > 50, "all %d shots are in it, and it has %d" % [fired[0], shots.size()])

	var screen: Variant = _show(recording, 0.0)
	var seen: Array[Array] = []
	for who: Fighter in _game.everybody():
		var actor: Variant = _actor(screen, who)
		actor.shot_left.connect(func(_number: int, _from: Vector3, _way: Vector3) -> void:
			seen.append([screen.at, What.SHOT, actor.role]))
		actor.was_hit.connect(func(_hit: Hit) -> void: seen.append([screen.at, What.WOUND, actor.role]))
		actor.died.connect(func(_hit: Hit) -> void: seen.append([screen.at, What.DEATH, actor.role]))
	var end := recording.length
	await _physics_ticks(end)
	var wanted := recording.between(0.0, screen.at).filter(func(event: Array) -> bool:
		return event[1] in [What.SHOT, What.WOUND, What.DEATH])
	_check(seen.size() == wanted.size(), "%d things happen, and %d did" % [seen.size(), wanted.size()])
	# In the same tick, everybody shoots before anybody gets hit.
	for event: Array in wanted:
		var place := seen.find_custom(func(one: Array) -> bool:
			return one.slice(1) == event.slice(1, 3) and absf(one[0] - event[0]) <= 1.0)
		_check(place >= 0, "%s of %d at %d happens then" % [What.find_key(event[1]), event[2], event[0]])
		if place >= 0:
			seen.remove_at(place)
	screen.free()
	_settings.rules.opponents = 1


## Sixty pictures and ten metres each second, a kill in the middle.
func test_others_are_where_the_shooter_saw_them() -> void:
	var recording := _made_up(4.0)
	var late := 12
	recording.note([240, What.DEATH, 1, 0, 0, Vector3.ZERO, Vector3.ZERO, false, false, 0, late])
	var screen: Variant = _show(recording, 120.0)
	_near(screen.actor(1).position.x, 10.0, 0.05, "nobody watches, so they are where they were")
	screen.watch(0)
	screen.jump_to(120.0)
	_near(screen.actor(1).position.x, 9.0, 0.05, "the shooter saw them a moment ago")
	_near(screen.actor(0).position.x, 0.0, 0.01, "but not themselves")
	await _physics_ticks(60)
	_near(screen.actor(1).position.x, 14.0, 0.15, "and it stays that way")
	screen.watch(1)
	await _physics_ticks(1)
	_near(screen.actor(1).position.x, screen.at / 12.0, 0.15, "whoever died is not late for themselves")
	screen.free()


func test_a_recording_loses_its_beginning() -> void:
	var recording := _made_up(4.0)
	recording.note([100, What.BURST, 0, 1, Vector3.ZERO])
	recording.note([300, What.BURST, 0, 2, Vector3.ZERO])
	var before := recording.look(1, 251.0)
	recording.forget_before(200)
	_check(recording.start == 200 and recording.events.size() == 1, "what happened before is gone")
	recording.note([210, What.PACKS, -1, true])
	recording.note([220, What.PACKS, -1, false])
	recording.forget_before(230)
	_check(recording.events[0] == [230, What.PACKS, -1, false] and recording.events.size() == 2, "but what still holds is not")
	recording.forget_before(200)
	_check(recording.look(1, 150.0) == null, "nobody is there then")
	_check(recording.look(1, 251.0).position == before.position, "and nothing has moved after that")


func test_a_recording_remembers_when_the_round_began() -> void:
	var recording := _made_up(4.0)
	recording.note([100, What.ROUND, -1, 90])
	recording.note([150, What.ROUND, -1, -1])
	recording.note([160, What.PACKS, -1, true])
	for at: int in [200, 300]:
		recording.forget_before(at)
		_check(Array(recording.events) == [[150, What.ROUND, -1, -1], [at, What.PACKS, -1, true]], "%s" % [recording.events])
	_check(Recording.from_data(recording.to_data()) != null, "and a file does not mind")


func test_a_life_does_not_run_into_the_next_one() -> void:
	var recording := Recording.new()
	recording.cast(0, "One", true)
	for i in 4:
		recording.length += Recording.EVERY
		recording.add_picture(0, _picture(Vector3.RIGHT * (0.0 if i < 2 else 50.0), 1 if i < 2 else 2))
	_near(recording.look(0, 5.0).position.x, 0.0, 0.01, "until the very end")
	_near(recording.look(0, 6.0).position.x, 50.0, 0.01, "then there")


## Two pictures before a gate and two behind it, which is turned to the left.
func test_nobody_flies_from_one_gate_to_the_other() -> void:
	var recording := _made_up(1.0)
	for i in 4:
		recording.length += Recording.EVERY
		var picture := _picture(Vector3.RIGHT * (i * 0.2 if i < 2 else 50.0 + i * 0.2), 1)
		picture.velocity = Vector3.RIGHT * 12.0
		picture.is_beyond = i >= 2
		picture.yaw = PI / 2.0 if i >= 2 else 0.0
		recording.add_picture(0, picture)
	var gate := recording.length - 3.0
	_near(recording.look(0, gate).position.x, 0.3, 0.001, "still on the way into the gate")
	_near(recording.look(0, gate + 1.0).position.x, 50.4, 0.001, "then behind the other one")

	var screen: Variant = _show(recording, gate - 1.0)
	var turns: Array[float] = []
	screen.actor(0).passed_gate.connect(func(turn: float) -> void: turns.append(turn))
	await _physics_ticks(5)
	_check(turns.size() == 1 and is_equal_approx(turns[0], PI / 2.0), "whoever watches is turned with them")
	screen.free()


# --- Killcam --------------------------------------------------------------


## On the rail over the sharks.
func test_a_ride_looks_the_same_in_a_replay() -> void:
	var before: MatchRules.Map = _settings.rules.map
	_settings.change(_settings.rules, &"map", MatchRules.Map.COASTER_PARK)
	_fight(Level.DUMMY)
	var rail: ArenaRail = _game.arena.find_child("RailSling", true, false)
	_player.state.position = rail.place(8.0) + Vector3.UP * 0.3
	_player.state.velocity = rail.way(8.0) * 17.0
	await _wait(0.3)
	var recording: Recording = _game.recorder.recording
	var began := recording.length
	await _wait(1.5)
	_check(_player.state.mode == MoveState.Mode.RAIL, "you have been on it all the time")

	var screen: Variant = _show(recording, began)
	var rides := 0
	var worst := 0.0
	for i in 150:
		await tree.physics_frame
		var rider := _actor(screen, _player)
		rides += int(rider.state.mode == MoveState.Mode.RAIL)
		worst = maxf(worst, rider.position.distance_to(rail.place(rail.nearest(rider.position))))
	_check(rides == 150, "they ride in %d of 150 ticks" % rides)
	_check(worst < 0.1, "and never leave the pipe (%.2f m)" % worst)
	screen.free()
	_settings.change(_settings.rules, &"map", before)
	_game.restart()


func test_you_see_through_their_eyes_how_they_got_you() -> void:
	_fight(Level.TARGET)
	await _wait(5.0)
	var rival: Fighter = _game.rival()
	_beat(_player, rival)
	await _wait(_player.LOOK - 0.1)
	_check(not _killcam.is_on(), "first you see what is left of you")
	await _wait(0.2)
	_check(_killcam.is_on() and _shown() == _killcam.stage, "then the window shows the replay")
	var star: Variant = _killcam.stage.star
	_check(star and star.seat == rival.seat, "out of the eyes of who got you")
	_check(not _game.get_node("Hud").get_node("%Sight").visible, "your own health makes room for theirs")
	var deaths: Array[Fighter] = []
	_killcam.stage.somebody_died.connect(func(who: Fighter, _hit: Hit) -> void: deaths.append(who))
	await _wait(_settings.rules.respawn_after - _player.LOOK - 1.2)
	_check(deaths.size() == 1 and deaths[0].seat == _player.seat, "you see yourself die, and a second of what is left")
	await _wait(0.9)
	_check(deaths.size() == 1, "only once")
	await _wait(0.4)
	_check(not _player.down and not _killcam.is_on() and _shown() == null, "it ends when you are back")
	_check(_game.get_node("Hud").get_node("%Sight").visible, "and so is your health")


func test_a_press_of_jump_brings_you_back_early() -> void:
	_fight(Level.TARGET)
	await _wait(4.0)
	_beat(_player, _game.rival())
	await _wait(0.4)
	await _tap("jump")
	await _wait(Fighter.RESPAWN_TIME - 0.4)
	_check(_player.down, "a jump you were still doing does not count")
	await _tap("jump")
	await _wait(0.05)
	_check(not _player.down and not _killcam.is_on(), "this one does")

	await _wait(4.0)
	_beat(_player, _game.rival())
	await _wait(_player.LOOK + 0.1)
	await _tap("jump")
	_check(_player.down, "nobody is back at once")
	await _wait(Fighter.RESPAWN_TIME - _player.LOOK)
	_check(not _player.down, "but the game remembers that you want to")


func test_there_is_nothing_to_show_if_it_was_your_own_fault() -> void:
	_fight(Level.TARGET)
	await _wait(4.0)
	_beat(_player, _player)
	await _wait(_player.LOOK + 0.2)
	_check(_player.down and not _killcam.is_on(), "no killcam")
	await _wait(Fighter.RESPAWN_TIME - _player.LOOK)
	_check(not _player.down, "and you do not wait as long")


func test_the_killcam_can_be_turned_off() -> void:
	_fight(Level.TARGET)
	_settings.change(_settings.options, &"killcam", false)
	await _wait(4.0)
	_beat(_player, _game.rival())
	await _wait(2.0)
	_check(_player.down and not _killcam.is_on(), "you wait, but see nothing else")
	_settings.change(_settings.options, &"killcam", true)


func test_you_watch_them_instead_while_they_make_fun_of_you() -> void:
	for points: int in [20, 1]:
		_fight(Level.HARD, points)
		var rival: Fighter = _game.rival()
		rival.skill.shoots = false
		await _wait(4.0)
		rival.appear_at(_player.spawn)
		rival._gloater.temper = 1.0
		_beat(_player, rival)
		await _wait(_player.LOOK + 0.1)
		_check(rival.is_gloating(), "it makes fun of you")
		if points > 1:
			_check(not _killcam.is_on(), "and you see that instead of the killcam")
		else:
			_check(_killcam.is_on(), "but the last kill of a match is shown all the same")
			await _wait(_killcam.FINAL + 0.5)
			_check(not _killcam.is_on() and rival.is_gloating(), "and after that you see the rest of the fun")


## There is no body to look at, but what threw you off is a while ago.
func test_in_sumo_you_see_the_hit_that_threw_you_off() -> void:
	var before: MatchRules.Map = _settings.rules.map
	_settings.change(_settings.rules, &"map", MatchRules.Map.SKY_PILLAR)
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.SUMO)
	_fight(Level.TARGET)
	await _wait(3.0)
	var recording: Recording = _game.recorder.recording
	var hit := Hit.new()
	hit.amount = 10.0
	hit.shooter = _game.rival()
	hit.gun = _settings.guns[11]
	hit.push = Vector3(0, 6, 25)
	_player.take(hit)
	var hit_at := recording.length
	while not _player.down:
		await tree.physics_frame
	var fell_at := recording.length
	await _wait(_player.LOOK + 0.05)
	_check(_killcam.is_on() and _killcam.stage.star.seat == _game.rival().seat, "out of the eyes of who hit you")
	_check(_killcam.stage.at < hit_at, "%.1f s before you fell, and the hit was %.1f s before" % [(fell_at - _killcam.stage.at) / 120.0, (fell_at - hit_at) / 120.0])
	await tree.process_frame
	_check(_text("Killcam/Screen", "Hint").begins_with("Next round in "), "no key makes that shorter")
	await _wait(MatchRules.BETWEEN_ROUNDS - _player.LOOK)
	_check(not _player.down and not _killcam.is_on(), "it ends with the next round")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	_settings.change(_settings.rules, &"map", before)


func test_the_last_kill_of_a_match_is_shown_to_everybody() -> void:
	_fight(Level.TARGET, 1)
	await _wait(4.0)
	_beat(_game.rival(), _player)
	await _wait(_player.LOOK + 0.1)
	_check(_killcam.is_on() and _killcam.stage.star.seat == _player.seat, "even if it was yours")
	await _tap("jump")
	_check(not _killcam.is_on(), "but you can skip it")


# --- Files ----------------------------------------------------------------


func test_a_match_becomes_a_file() -> void:
	_fight(Level.TARGET, 2)
	_use_folder()
	_game.restart()
	_check(Archive.entries().is_empty(), "nobody wants to see one without a fight")
	await _wait(1.0)
	_beat(_game.rival(), _player)
	await _wait(Fighter.RESPAWN_TIME + 0.2)
	_beat(_game.rival(), _player)
	await _wait(3.3)
	_game.recorder._wait_for_file()
	var entries := Archive.entries()
	_check(entries.size() == 1, "it is there shortly after the last kill")
	var entry := entries[0]
	_check(entry.map == _settings.rules.map and entry.players.size() == 2, "with the map and the two of you")
	_check(entry.players[0].points == 2 and entry.players[0].seat == _player.seat, "the winner comes first")
	_near(entry.seconds, 1.0 + Fighter.RESPAWN_TIME + 0.2 + 3.0, 0.1, "its length")
	await _wait(_game.LAST_LOOK)
	_beat(_game.rival(), _player)
	_game.restart()
	_game.recorder._wait_for_file()
	_check(Archive.entries().size() == 2, "a match that you break off is kept as well")
	_drop_folder()


func test_a_file_brings_everything_back() -> void:
	_use_folder()
	_fight(Level.EXTRA_HARD)
	await _wait(6.0)
	_beat(_player, _game.rival())
	var recording: Recording = _game.recorder.recording
	var again := Archive.bring(Archive.keep(recording))
	_check(again != null and again.to_data() == recording.to_data(), "nothing is lost")
	_drop_folder()


func test_everybody_wears_their_paint_in_a_replay() -> void:
	_use_folder()
	var recording := _made_up(1.0)
	recording.own = 0
	recording.note([60, What.DEATH, 1, 0, 0, Vector3.ZERO, Vector3.ZERO, false, false, 0, 0])
	for role: int in 2:
		var painting := recording.roles[role].paintwork.painting_for(Paintwork.FIGURE)
		Painter.new(PaintSheet.of(Paintwork.FIGURE), painting).fill_all([Color.RED, Color.BLUE][role])
	var paints: Array = recording.roles.map(func(role: Recording.Role) -> Dictionary: return role.paintwork.to_values())
	var again := Archive.bring(Archive.keep(recording))
	var worn := func(screen: Variant) -> Array:
		return range(2).map(func(role: int) -> Dictionary: return screen.actor(role).paintwork.to_values())
	var screen: Variant = _show(again, 0.5)
	_check(worn.call(screen) == paints, "out of a file, too")
	screen.free()
	_settings.change(_settings.options, &"paint_of_others", false)
	screen = _show(again, 0.5)
	_check(worn.call(screen) == [paints[0], {}], "or only yours, if you do not want to see that of others")
	screen.free()
	_settings.change(_settings.options, &"paint_of_others", true)

	# Up to version 0.11 nobody could paint.
	var data := recording.to_data()
	data.roles = data.roles.map(func(role: Array) -> Array: return role.slice(0, 5))
	var old := Recording.from_data(data)
	_check(old != null and old.roles[1].paintwork.is_blank(), "older files still open")
	data.roles[0].append({Paintwork.FIGURE: "paint"})
	old = Recording.from_data(data)
	_check(old != null and old.roles[0].paintwork.is_blank(), "so do those with broken paint, but without it")
	data.roles[0].append("paint")
	_check(Recording.from_data(data) == null, "something else in its place does not go through")
	_drop_folder()


func test_a_replay_shows_the_same_body_as_the_match() -> void:
	var recording := _made_up(3.0)
	for which: int in _settings.guns.size():
		var gun: Gun = _settings.guns[which]
		var push := Vector3.RIGHT * 6.0
		var death := [60, What.DEATH, 1, 0, which, push, Vector3.UP, false, false, DeadlyPlace.Kind.NONE, 0]
		recording.events = [death] as Array[Array]
		var screen: Variant = _show(recording, 50.0)
		await _wait(0.5)
		var bodies: Array = screen.find_children("*", "DeadBody", true, false)
		_check(bodies.size() == 1 and bodies[0].get_script() == gun.leaves, "%s" % gun.title)
		if gun is Revolver:
			_check(bodies[0].looks.size() == 3, "that was hit by four bullets")
		screen.hold(true)
		await _wait(0.1)
		var place: Vector3 = bodies[0].place()
		await _wait(0.5)
		_check(bodies[0].place() == place, "nothing falls while time stands still")
		screen.hold(false)
		screen.jump_to(40.0)
		_check(screen.find_children("*", "DeadBody", true, false).is_empty(), "and is not there before it happens")
		screen.free()


## Up to version 0.12 every shot was a single one, so the files did not say how many.
func test_shots_in_older_files_are_single_ones() -> void:
	var recording := _made_up(1.0)
	recording.note([60, What.SHOT, 1, 0, 1, Vector3.ZERO, Vector3.FORWARD, false, 0.0, 6])
	var data := recording.to_data()
	_check(Recording.from_data(data).events[0][-1] == 6, "six from a revolver stay six")
	data.events = data.events.map(func(event: Array) -> Array: return event.slice(0, -1))
	var old := Recording.from_data(data)
	_check(old != null and old.events[0].size() == 10 and old.events[0][-1] == 1, "older ones still open")


## Up to version 0.25 they did not say whether anybody had hit the rocket of a dodgeball match,
## and it flew as fast through a curve as anywhere else.
func test_the_rocket_of_a_dodgeball_match_is_in_older_files() -> void:
	var recording := _made_up(1.0)
	recording.note([60, What.CHASE, 1, 1, Vector3.ZERO, Vector3.UP * 18.0, -1.2, false, false, 1.0])
	recording.note([90, What.CHASE, 0, 1, Vector3.ZERO, Vector3.RIGHT * 20.0, -0.1, true, false, 0.7])
	var data := recording.to_data()
	_check(Recording.from_data(data).events[1].slice(-3) == [true, false, 0.7], "new ones say it")
	data.events = data.events.map(func(event: Array) -> Array: return event.slice(0, -3))
	var old := Recording.from_data(data)
	_check(old != null, "older ones still open")
	_check(old.events[0].slice(-3) == [false, true, 1.0], "a new rocket is after whoever it belongs to")
	_check(old.events[1].slice(-3) == [true, true, 1.0], "and one that is after somebody else has been hit")


## What the second one of the two does here shows up again, also for somebody who looks at the
## middle of it.
func test_abilities_are_in_a_replay() -> void:
	const BARRIER := 4
	const SWAP := 5
	const CLOAK := 6
	var recording := _made_up(8.0)
	recording.note([60, What.ABILITY, 1, CLOAK, Vector3.ZERO, Vector3.ZERO])
	# Up to version 0.23.1, a swap was a ball on its way for a while.
	recording.note([70, What.ABILITY, 1, SWAP, Vector3.UP, Vector3(1, 1, 0)])
	recording.note([110, What.ABILITY_OVER, 1, SWAP, Vector3(9, 1, 0), true])
	recording.note([120, What.ABILITY, 1, BARRIER, Vector3(20, 0, 0), Vector3(21, 0, 0)])
	recording.note([240, What.ABILITY_OVER, 1, CLOAK, Vector3.ZERO, false])
	recording.note([480, What.ABILITY_OVER, 1, BARRIER, Vector3(20, 0, 0), true])
	recording.note([500, What.DEATH, 0, 1, -2 - 5, Vector3.ZERO, Vector3.ZERO, false, false, DeadlyPlace.Kind.VOID, 0])
	_check(Recording.from_data(recording.to_data()) != null, "it goes into a file")
	_check(recording.tell(recording.events[-1], _settings.guns, _settings.abilities) == "Two got you with a swap",
			"\"%s\"" % recording.tell(recording.events[-1], _settings.guns, _settings.abilities))
	var screen: Variant = _show(recording, 0.0)
	var walls := func() -> int: return Nearby.all(&"raised_walls", screen._cast).size()
	_check(walls.call() == 0 and not screen.actor(1).is_hidden(), "nothing yet")
	await _physics_ticks(130)
	_check(walls.call() == 1 and screen.actor(1).is_hidden(), "a wall, and they are hard to see")
	screen.jump_to(200.0)
	await _physics_ticks(1)
	_check(walls.call() == 1 and screen.actor(1).is_hidden(), "also if you look at the middle of it")
	screen.jump_to(300.0)
	await _physics_ticks(1)
	_check(walls.call() == 1 and not screen.actor(1).is_hidden(), "the cloak is over sooner")
	screen.jump_to(10.0)
	await _physics_ticks(1)
	_check(walls.call() == 0 and not screen.actor(1).is_hidden(), "and before that there was nothing")
	screen.jump_to(470.0)
	await _physics_ticks(15)
	_check(walls.call() == 0, "it breaks when it broke")
	screen.free()


func test_everybody_has_their_cards_in_a_replay() -> void:
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.CARDS)
	_fight(Level.TARGET)
	var recording: Recording = _game.recorder.recording
	var rival: Fighter = _game.rival()
	await _wait(0.5)
	for card: int in [3, 7]:
		rival.pick(card)
		_player.pick(card + 1)
		await _wait(0.5)
	_check(recording.events.filter(func(event: Array) -> bool: return event[1] == What.CARDS).size() == 4, "each one is in there once")

	var file := Recording.from_data(bytes_to_var(var_to_bytes(recording.to_data())))
	for each: Recording in [recording, file]:
		var screen: Variant = _show(each, 0.0)
		var picks := []
		screen.somebody_picked.connect(func(who: Fighter, card: int) -> void: picks.append([who.seat, card]))
		_check(_actor(screen, rival).cards.is_empty(), "nobody has any at the start")
		await _wait(0.75)
		_check(_actor(screen, rival).cards == PackedInt32Array([3]) and _actor(screen, _player).cards == PackedInt32Array([4]), "then the first ones")
		_check(_actor(screen, rival).most_health() == rival.most_health(), "which change as much as they did then")
		await _wait(0.5)
		_check(_actor(screen, rival).cards == rival.cards and _actor(screen, _player).cards == _player.cards, "and then the others")
		_check(picks == [[_player.seat, 4], [rival.seat, 3], [_player.seat, 8], [rival.seat, 7]], "everybody hears of it in time (%s)" % [picks])
		screen.jump_to(0.8 * Recording.SECOND)
		_check(_actor(screen, rival).cards == PackedInt32Array([3]) and picks.size() == 4, "you can go back to when there were fewer")
		screen.free()

	recording.forget_before(roundi(1.3 * Recording.SECOND))
	var late: Variant = _show(recording, recording.start)
	_check(_actor(late, rival).cards == rival.cards and _actor(late, _player).cards == _player.cards, "a long match forgets its beginning, but not the cards")
	late.free()
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)


func test_guns_are_shown_off_in_a_replay_too() -> void:
	const RIFLE := 0
	var recording := _made_up(8.0)
	recording.note([120, What.GESTURE, 1, RIFLE, false])
	recording.note([600, What.GESTURE, 1, 99, false])
	recording.note([610, What.GESTURE, 1, RIFLE, true])
	var screen: Variant = _show(recording, 0.0)
	var friend: Friend = screen.actor(1)
	var rifle: Gun = friend.arsenal[RIFLE]
	var shows := [0]
	friend.twirled.connect(func() -> void: shows[0] += 1)
	friend.wound_up.connect(func() -> void: shows[0] += 100)
	await _physics_ticks(180)
	_check(shows[0] == 1 and friend.guns.showing(rifle) > 0.3, "you see it")
	screen.jump_to(110.0)
	_check(friend.guns.showing(rifle) < 0.0, "and no longer after a jump back")
	await _physics_ticks(60)
	_check(shows[0] == 2 and friend.guns.showing(rifle) > 0.3, "but once more when it comes again")
	await _physics_ticks(roundi(rifle.trick_time * 120.0))
	_check(friend.guns.showing(rifle) < 0.0, "until it is over")
	await _physics_ticks(280)
	_check(shows[0] == 2, "a weapon that does not exist does no harm, and nobody winds up with a gun")
	screen.free()


## In a match with abilities, a gun may load faster than elsewhere.
func test_a_gun_loads_as_fast_as_in_the_match() -> void:
	const RIFLE := 0
	var recording := _made_up(4.0)
	recording.note([120, What.LOAD, 1, RIFLE, 0, true])
	var screen: Variant = _show(recording, 0.0)
	var friend: Friend = screen.actor(1)
	var rifle: Gun = friend.arsenal[RIFLE]
	rifle.pace_alone = 2.0
	for mode: MatchRules.Mode in [MatchRules.Mode.GUNS, MatchRules.Mode.ABILITIES]:
		var share := (1.0 if mode == MatchRules.Mode.GUNS else 2.0) * 0.5 / rifle.reload_time
		screen.rules.mode = mode
		screen.jump_to(115.0)
		await _physics_ticks(65)
		_near(friend.guns.loading(rifle), share, 0.02, "of it are done after half a second")
		screen.jump_to(180.0)
		_near(friend.guns.loading(rifle), share, 0.02, "also if you look at the middle of it")
	_settings.reset(rifle)
	screen.free()


## A rocket of the first one that the second one sends back.
func test_shots_that_were_turned_around_fly_back_in_a_replay() -> void:
	const ROCKET := 2
	var recording := _made_up(3.0)
	recording.note([60, What.SHOT, 0, ROCKET, 3, Vector3(0, 9, 0), Vector3.RIGHT, false, 0.0, 1])
	recording.note([80, What.TURN, 1, 0, 3, -1, Vector3(6, 9, 0), Vector3.LEFT * 48.0])
	recording.note([120, What.BURST, 1, -1, Vector3(-9, 9, 0)])
	_check(Recording.from_data(recording.to_data()) != null, "it goes into a file")
	var screen: Variant = _show(recording, 50.0)
	await _physics_ticks(20)
	var shots: Array = Nearby.all(Projectile.GROUP, screen._cast)
	_check(shots.size() == 1 and shots[0].shooter == screen.actor(0) and shots[0].velocity.x > 0.0, "it flies")
	await _physics_ticks(20)
	_check(shots[0].shooter == screen.actor(1) and shots[0].velocity.x < 0.0, "it flies back")
	await _physics_ticks(45)
	_check(Nearby.all(Projectile.GROUP, screen._cast).is_empty(), "and goes off")
	screen.free()


func test_a_replay_has_the_clang_of_a_bat() -> void:
	const ROCKET := 2
	const BAT := 11
	for swings: bool in [false, true]:
		var recording := _made_up(3.0, BAT)
		recording.note([60, What.SHOT, 0, ROCKET, 3, Vector3(0, 9, 0), Vector3.RIGHT, false, 0.0, 1])
		if swings:
			recording.note([75, What.SHOT, 1, BAT, 1, Vector3(6, 9, 0), Vector3.LEFT, true, 0.0, 1])
		recording.note([80, What.TURN, 1, 0, 3, -1, Vector3(6, 9, 0), Vector3.LEFT * 72.0])
		var screen: Variant = _show(recording, 50.0)
		await _physics_ticks(40)
		var clangs := _sounds_in(screen, "bat_shot.wav")
		_check(clangs == int(swings), "with a swing: %s, clangs: %d" % [swings, clangs])
		screen.free()


## Also if you jump to the middle of its flight.
func test_the_rocket_of_a_dodgeball_match_flies_in_the_replay() -> void:
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DODGEBALL)
	seed(3)
	_fight(Level.EXTRA_HARD)
	var recording: Recording = _game.recorder.recording
	var places := {}
	for i in 120 * 14:
		await tree.physics_frame
		var rocket: Variant = _game.dodgeball.rocket
		if is_instance_valid(rocket):
			places[recording.length] = [rocket.global_position, _game.recorder._role_of(rocket.target)]
	_check(places.size() > 500, "a rocket was there for %d ticks" % places.size())

	var screen: Variant = _show(recording, 60.0)
	var off: Array[float] = []
	var right := 0
	var wanted := 0
	for share: float in [0.0, 0.3, 0.6, 0.8]:
		screen.jump_to(places.keys()[int(places.size() * share)])
		for i in 300:
			await tree.physics_frame
			var place: Variant = places.get(roundi(screen.at))
			var rocket: Variant = screen._dodgeball.rocket
			wanted += int(place != null)
			if place and is_instance_valid(rocket):
				off.append(rocket.global_position.distance_to(place[0]))
				right += int(rocket.target.role == place[1])
	off.sort()
	_check(off.size() > wanted * 0.95 and wanted > 300, "it is there for %d of %d ticks" % [off.size(), wanted])
	# Around a corner it can be off until there is news again.
	_check(off[int(off.size() * 0.9)] < 0.5, "%.2f m away from where it was" % off[int(off.size() * 0.9)])
	_check(right > off.size() * 0.97, "and after the same one in %d of them" % right)
	screen.free()
	var file := Recording.from_data(recording.to_data())
	_check(file != null and file.events.size() == recording.events.size(), "and it fits into a file")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)


func test_a_dash_leaves_its_trail_in_the_replay_too() -> void:
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DODGEBALL)
	_fight(Level.DUMMY)
	var recording: Recording = _game.recorder.recording
	await _wait(0.5)
	var start := recording.length
	await _tap(&"ability_1")
	await _wait(0.3)
	var gone: float = _player.uses.running[0].sight.length()
	await _wait(0.7)
	_check(gone > 4.0, "%.1f m, up to a wall" % gone)
	var screen: Variant = _show(recording, start - 12.0)
	await _physics_ticks(12 + 40)
	var use: AbilityUse = screen.actor(0).uses.running[0]
	_check(use.ability is Slipstream, "it is a %s" % use.ability.title)
	_near(use.sight.length(), gone, 0.8, "metres long there")
	await _physics_ticks(60)
	_check(screen.actor(0).uses.running.is_empty(), "and it is over")
	screen.jump_to(start + 15.0)
	await _physics_ticks(20)
	_check(screen.actor(0).uses.running.size() == 1, "you can also jump to the middle of it")
	screen.free()
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)


## Whatever breaks follows from when the round began and when it was over.
func test_the_rim_of_a_ring_breaks_in_the_replay() -> void:
	var recording := _made_up(50.0)
	recording.map = MatchRules.Map.SKY_PILLAR
	recording.note([0, What.ROUND, -1, -1])
	recording.note([20 * 120, What.ROUND, -1, 20 * 120])
	recording.note([30 * 120, What.ROUND, -1, -1])
	var screen: Variant = _show(recording, 10.0 * 120)
	for case: Array in [[10.0, 8.0], [18.0, 6.5], [10.0, 8.0], [29.0, 6.5], [31.0, 8.0], [44.0, 8.0], [46.0, 6.5]]:
		screen.jump_to(case[0] * 120)
		await _physics_ticks(2)
		_near(screen._rim.reaches(), case[1] * cos(PI / BreakingRim.SIDES), 0.01, "after %.0f s" % case[0])
	screen.jump_to((30.0 + 15.0 - BreakingRim.SHAKES - 0.1) * 120)
	_check(_sounds_in(screen._arena, "rim_breaks.wav") == 0, "you do not hear what you jumped over")
	await _wait(0.2)
	_check(_sounds_in(screen._arena, "rim_breaks.wav") == 1, "but you hear it break")
	screen.free()


func test_the_rounds_of_a_sumo_match_are_in_its_recording() -> void:
	var before: MatchRules.Map = _settings.rules.map
	_settings.change(_settings.rules, &"map", MatchRules.Map.SKY_PILLAR)
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.SUMO)
	_fight(Level.DUMMY)
	var recording: Recording = _game.recorder.recording
	await _wait(0.5)
	_beat(_game.rival(), _player)
	await _wait(MatchRules.BETWEEN_ROUNDS + 0.2)
	var rounds := recording.events.filter(func(event: Array) -> bool: return event[1] == What.ROUND)
	_check(rounds.map(func(event: Array) -> bool: return event[3] < 0) == [true, false, true], "one begins, it is over, another one begins")
	_check(rounds[0][0] == 0 and rounds[1][3] == rounds[1][0], "it took %d ticks" % rounds[1][3])
	_near(rounds[2][0] - rounds[1][0], MatchRules.BETWEEN_ROUNDS * 120, 3.0, "ticks later")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	_settings.change(_settings.rules, &"map", before)


func test_only_the_last_ones_are_kept() -> void:
	_use_folder()
	var recording := _made_up(1.0)
	recording.note([60, What.DEATH, 1, 0, 0, Vector3.ZERO, Vector3.ZERO, false, false, 0, 0])
	for i in Archive.MOST + 3:
		recording.began = 1000000 + i * 60
		Archive.keep(recording)
	var entries := Archive.entries()
	_check(entries.size() == Archive.MOST, "there are %d" % entries.size())
	_check(entries[0].began == recording.began, "the newest one comes first")
	_check(entries[-1].began == 1000000 + 3 * 60, "and the oldest ones had to go")
	Archive.throw_away(entries[0].path)
	_check(Archive.entries().size() == Archive.MOST - 1, "you can throw one away")
	_drop_folder()


## A file can come from anybody, and from a PC that lost its power.
func test_broken_files_do_no_harm() -> void:
	_use_folder()
	var recording := _made_up(2.0)
	recording.note([60, What.DEATH, 1, 0, 0, Vector3.ZERO, Vector3.ZERO, false, false, 0, 0])
	var path := Archive.keep(recording)
	var whole := FileAccess.get_file_as_bytes(path)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 200:
		var bytes := whole.duplicate()
		if i % 4 == 0:
			bytes.resize(rng.randi_range(0, whole.size() - 1))
		else:
			for j in rng.randi_range(1, 4):
				bytes[rng.randi_range(0, bytes.size() - 1)] = rng.randi_range(0, 255)
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(bytes)
		file.close()
		Archive.entries()
		Archive.bring(path)
	_check(Archive.bring(FOLDER + "/none") == null, "one that is not there is none")

	var good := recording.to_data()
	_check(Recording.from_data(good) != null, "a good one is fine")
	for bad: Array in [
		["map", 77], ["map", "a"], ["roles", [[9, "a", true, 0, PackedByteArray()]]], ["roles", [1]], ["own", 5],
		["roles", [[0, "a", true, 0, PackedByteArray([1, 2, 3])]]], ["values", []], ["length", 1.5],
		["events", [[1, What.MOVE, 7, 1, 1.0]]], ["events", [[1, What.MOVE, 0, 1]]], ["events", [[1, 99, 0]]],
		["events", [[5, What.MOVE, 0, 1, 1.0], [4, What.MOVE, 0, 1, 1.0]]], ["events", [[1, What.SCORE, -1, PackedInt32Array()]]],
		["events", [[1, What.SHOT, 0, 0, 1, Vector3.INF, Vector3.ZERO, false, 0.0, 1]]], ["events", [[1, 99, 0, null]]],
		["events", [[1, What.SHOT, 0, 0, 1, Vector3.ZERO, Vector3.ZERO, false]]], ["events", [["a", "b", 0, 0, 0, 0, 0, 0, 0]]],
		["events", [[1, What.WOUND, 0, 2, 0, 5.0, false, Vector3.ZERO]]],
	]:
		var data := good.duplicate()
		data[bad[0]] = bad[1]
		_check(Recording.from_data(data) == null, "%s does not go through" % [bad])
	_drop_folder()


# --- In the menu ----------------------------------------------------------


func test_you_can_watch_a_match_again() -> void:
	_use_folder()
	_fight(Level.TARGET)
	await _wait(4.0)
	_beat(_game.rival(), _player)
	await _wait(3.0)
	_beat(_game.rival(), _player)
	await _wait(1.0)
	_menu._set_open(true)
	var page: Variant = _menu._pages.get_node("Replays")
	_menu._pages.current_tab = page.get_index()
	page._rows.find_children("*", "Button", true, false)[0].pressed.emit()
	var viewer: Variant = _menu._viewer
	var screen: Variant = viewer.stage
	_check(viewer != null and tree.paused and not _menu.visible, "the menu makes room, and the match waits")
	await _wait(0.5)
	_near(screen.at, 60.0, 3.0, "it runs")
	_check(screen.star.seat == _player.seat, "you see yourself first")

	await _key(KEY_SPACE)
	var held: float = screen.at
	await _wait(0.3)
	_check(screen.at == held, "it stops")
	await _key(KEY_UP)
	_near(screen.at, (4.0 - viewer.LEAD) * 120.0, 8.0, "to shortly before the first kill")
	_check(not screen.is_held(), "and goes on from there")
	await _key(KEY_UP)
	_near(screen.at, (7.0 - viewer.LEAD) * 120.0, 8.0, "to the second one")
	await _wait(1.2)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	_near(screen.at, (4.0 - viewer.LEAD) * 120.0, 8.0, "and back to the first one")
	await _key(KEY_LEFT)
	_near(screen.at, 0.0, 4.0, "never before the beginning")
	await _key(KEY_RIGHT)
	_near(screen.at, viewer.STEP * 120.0, 8.0, "5 seconds on")

	await _key(KEY_2)
	_check(screen.star.seat == _game.rival().seat, "their eyes")
	await _key(KEY_V)
	_check(screen.star.is_from_behind, "from behind")
	await _key(KEY_F)
	_check(screen.star == null, "or on your own")
	var camera: Camera3D = screen.camera()
	var from := camera.position
	Input.action_press("move_forward")
	await _wait(0.5)
	Input.action_release("move_forward")
	_near((camera.position - from).dot(-camera.basis.z), viewer.FLIGHT * 0.5, 0.5, "you fly where you look")
	await _key(KEY_V)
	await _key(KEY_LEFT)
	await _key(KEY_1)
	_check(screen.star.is_from_behind, "nobody is there to be seen from behind while you fly")
	await _key(KEY_V)
	await _wait(1.0)
	from = screen.star.eyes()
	_near(screen.camera().global_position.distance_to(from), 0.0, 0.3, "back in their head")
	await _key(KEY_F)
	_check(camera.position.distance_to(from) > 1.0, "a flight does not start in there")

	viewer._set_speed(0.25)
	held = screen.at
	await _physics_ticks(80)
	_near(screen.at - held, 20.0, 1.0, "a quarter of the speed")
	await _key(KEY_ESCAPE)
	_check(_menu.visible and _menu._viewer == null and tree.paused, "Esc brings the menu back")
	_check(Engine.time_scale == 1.0 and AudioServer.playback_speed_scale == 1.0, "nothing else is slow")
	_menu._set_open(false)
	var before: Vector3 = _player.position
	Input.action_press("move_back")
	await _wait(0.3)
	Input.action_release("move_back")
	_check(not tree.paused and _player.position.distance_to(before) > 0.5, "and the match goes on")
	_drop_folder()


func test_a_replay_stops_at_its_end_and_starts_again() -> void:
	var recording := _made_up(1.0)
	recording.map = _settings.rules.map
	_menu._set_open(true)
	_menu._watch(recording)
	var screen: Variant = _menu._viewer.stage
	await _wait(1.3)
	_check(screen.is_held() and screen.at >= recording.length, "it stands at the end")
	await _key(KEY_SPACE)
	_check(not screen.is_held() and screen.at < 30.0, "and starts from the beginning")
	_menu._set_open(false)
	# Its arena is on the way out, but not gone yet.
	for wanted: GameOptions.Smoothing in [GameOptions.Smoothing.OFF, GameOptions.Smoothing.FULL]:
		_settings.change(_settings.options, &"smooth_edges", wanted)
	_check(tree.root.msaa_3d == Viewport.MSAA_4X, "what you change right after that counts for the match")


## You play by other numbers now than you did back then.
func test_health_packs_only_show_while_the_match_had_them() -> void:
	_settings.change(_settings.rules, &"health_packs", false)
	_fight(Level.TARGET)
	await _physics_ticks(60)
	_settings.change(_settings.rules, &"health_packs", true)
	await _physics_ticks(60)
	var screen: Variant = _show(_game.recorder.recording, 10.0)
	_check(_packs_in(screen) == [0, 5], "none are there at first (%s)" % [_packs_in(screen)])
	await _physics_ticks(70)
	_check(_packs_in(screen) == [5, 0], "until they are switched on (%s)" % [_packs_in(screen)])
	screen.jump_to(30.0)
	_check(_packs_in(screen) == [0, 5], "and gone again when you go back (%s)" % [_packs_in(screen)])
	screen.free()


func test_a_replay_has_its_own_rules() -> void:
	var recording := _made_up(1.0)
	recording.map = _settings.rules.map
	recording.values = {"movement": {&"run_speed": 12.5}, "rifle": {&"shots": 7}, "match": {&"health_packs": false}}
	var speed: float = _settings.tuning.run_speed
	_menu._set_open(true)
	_menu._watch(recording)
	var screen: Variant = _menu._viewer.stage
	_check(screen.tuning.run_speed == 12.5 and screen.arsenal[0].shots == 7, "those from back then")
	_check(_packs_in(screen) == [0, 5], "and no health packs if there were none")
	_check(_settings.tuning.run_speed == speed and _settings.guns[0].shots != 7, "and yours stay the way they are")
	_menu._set_open(false)


# --- Helpers --------------------------------------------------------------


## A new match against somebody like that.
func _fight(level: Level, points := 20) -> void:
	_settings.rules.kills_to_win = points
	_settings.change(_settings.rules, &"opponent", level)
	_game.restart()
	# Whoever makes fun of you would keep the killcam waiting.
	_game.rival()._gloater.temper = 0.0


func _text(place: String, title: String) -> String:
	return _game.get_node(place).get_node("%" + title).text


func _beat(who: Fighter, by: Fighter) -> void:
	var hit := Hit.new()
	hit.amount = 10000.0
	hit.shooter = by
	hit.gun = _settings.guns[0]
	who.take(hit)


## Plays it from that time on, beside the game.
func _show(recording: Recording, from: float) -> Variant:
	var screen: Variant = load("res://scripts/replay/replay_stage.gd").new()
	screen.arsenal = _settings.guns
	screen.abilities = _settings.abilities
	screen.deck = _settings.cards
	stage.add_child(screen)
	screen.play(recording, from)
	return screen


## How many health packs you can see there, and how many you cannot.
func _packs_in(screen: Variant) -> Array:
	var packs: Array = Nearby.all(HealthPack.GROUP, screen._cast)
	var seen := packs.filter(func(pack: HealthPack) -> bool: return pack.visible).size()
	return [seen, packs.size() - seen]


## The stage that the window shows, if there is one.
func _shown() -> Variant:
	return _killcam.stage.get_script().shown


func _role(recording: Recording, who: Fighter) -> int:
	return recording.roles.find_custom(func(role: Recording.Role) -> bool: return role.seat == who.seat)


func _actor(screen: Variant, who: Fighter) -> Fighter:
	return screen.actor(_role(screen.recording, who))


## The first one stands still, and the second one runs past at ten metres per second and
## holds this weapon.
func _made_up(seconds: float, held := 0) -> Recording:
	var recording := Recording.new()
	recording.cast(0, "One", true)
	recording.cast(1, "Two", false)
	recording.add_picture(0, _picture(Vector3.ZERO))
	recording.add_picture(1, _picture(Vector3.ZERO, 1, held))
	while recording.length < seconds * Recording.SECOND:
		recording.length += Recording.EVERY
		recording.add_picture(0, _picture(Vector3.ZERO))
		recording.add_picture(1, _picture(Vector3.RIGHT * recording.length / Recording.SECOND * 10.0, 1, held))
	return recording


func _picture(at: Vector3, life := 1, held := 0) -> Snapshot:
	var picture := Snapshot.new()
	picture.position = at
	picture.gun = held
	picture.life = life
	picture.health = 100.0
	picture.mode = MoveState.Mode.GROUND
	return picture


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _physics_ticks(2)
	Input.action_release(action)
	await _physics_ticks(1)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await _physics_ticks(2)


func _use_folder() -> void:
	_drop_folder()
	Archive.folder = FOLDER


## Nothing stays behind.
func _drop_folder() -> void:
	Archive.folder = ""
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in DirAccess.get_files_at(FOLDER):
			DirAccess.remove_absolute(FOLDER.path_join(file))
		DirAccess.remove_absolute(FOLDER)
