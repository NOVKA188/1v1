extends "res://tests/descent_case.gd"
## What the screen, the board and the menu show on the floors below, and what there is to hear.


func test_the_name_of_a_floor_is_there_for_a_moment() -> void:
	await _start_floor(2)
	_check(_banner().visible and _banner_says() == ["Floor 2", "Storage\n" + _descent.errand.orders()], "when the gate opens (%s)" % [_banner_says()])
	await _wait(3.5)
	_check(not _banner().visible, "and then nothing is in the way")
	_check(_goal() == "Floor 2\n" + _descent.errand.what_to_do(), "at the top it says what is left to do (%s)" % _goal())
	_finish_errand()
	await _wait(0.1)
	_check(_banner().visible and _banner_says()[0] == "Run", "in the end nobody has to read much (%s)" % [_banner_says()])
	_check(_goal() == "Floor 2\nRun to the elevator", "only where to go (%s)" % _goal())


func test_with_both_hands_full_there_is_nothing_to_aim_with() -> void:
	await _start_floor(1)
	_player.guns.current = RIFLE
	await _wait(0.1)
	var hud: Node = _game.get_node("Hud")
	var gun_name: Label = hud.find_child("GunName", true, false)
	var rows: Array = hud.get_node("Screen/Guns/List")._rows
	var lit := func() -> int: return rows.filter(func(row: Array) -> bool: return row[0].modulate == Color.WHITE and row[0].visible).size()
	var crosshair: Variant = hud.find_child("Crosshair", true, false)
	_check(crosshair.has_dot() and lit.call() == 1 and gun_name.text == "Rifle", "with a gun there is a dot (%s)" % gun_name.text)
	_player.burden = Burden.new()
	await _wait(0.1)
	_check(not crosshair.has_dot() and lit.call() == 0 and gun_name.text == "Fuse", "with a fuse there is not (%s)" % gun_name.text)
	_check(not hud.find_child("Reserve", true, false).visible and hud.find_child("Shots", true, false).self_modulate.a == 0.0, "and no shots to count")
	_player.burden = null
	await _wait(0.1)
	_check(crosshair.has_dot() and lit.call() == 1, "then it is back")


func test_you_see_all_the_shots_that_you_have() -> void:
	await _start_floor(1)
	_player.guns.current = RIFLE
	await _wait(0.1)
	var shots: Label = _game.get_node("Hud").find_child("Shots", true, false)
	var reserve: Label = _game.get_node("Hud").find_child("Reserve", true, false)
	_check(shots.text == "30" and reserve.visible and reserve.text == "/ 60", "in the gun and with you (%s, %s)" % [shots.text, reserve.text])
	var rows: Array = _game.get_node("Hud/Screen/Guns/List")._rows
	_check(rows[_player.carried.find(RIFLE)][2].text == "90", "and all of them in the list")
	_player.guns.loaded[RIFLE] = 0
	_player.guns.spare[RIFLE] = 0
	await _wait(0.1)
	var gun_name: Label = _game.get_node("Hud").find_child("GunName", true, false)
	_check(gun_name.text == "Nothing left", "until there is nothing left (%s)" % gun_name.text)
	_player.guns.current = _player.carried.back()
	await _wait(0.1)
	_check(not reserve.visible, "a blade has no shots")


func test_shots_do_not_run_out_in_other_modes() -> void:
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(0.1)
	_player.guns.current = RIFLE
	await _wait(0.1)
	_check(not _game.get_node("Hud").find_child("Reserve", true, false).visible, "so there is nothing to show")
	_check(_game.get_node("Hud/Screen/Guns/List")._rows[_player.carried.find(RIFLE)][2].text == "30", "but what is in the gun")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DESCENT)
	await _wait(0.1)


func test_you_see_where_your_friends_are_and_who_needs_you() -> void:
	var friend := await _with_a_friend()
	friend.put_at(Vector3(0.0, 0.0, -9.0))
	_player.put_at(Vector3(0.0, 0.0, 1.0))
	await _wait(0.1)
	var ways: Variant = _ways()
	_check(ways.spots.size() == 1 and ways.spots[0].who == friend and not ways.spots[0].is_urgent, "one sign for each of them")
	_kill(friend)
	await _wait(0.2)
	_check(ways.spots[0].is_urgent and ways.spots[0].words.text == "%s 10 m" % _game.name_of(friend), "how far it is if they are down (%s)" % ways.spots[0].words.text)
	_check(_goal().ends_with("Help %s up" % _game.name_of(friend)), "and that comes first now")
	_player.put_at(_descent.rescue.place_of(friend))
	await _wait(Rescue.SECONDS * 0.5)
	_between(ways.spots[0].share, 0.4, 0.6, "of the way up")
	_check(ways.spots[0].words.text == "Helping %s up" % _game.name_of(friend) and ways.spots[0].is_in_view, "right in front of you")
	_game._remove(friend)
	await _wait(0.1)
	_check(ways.spots.is_empty(), "nobody is there any more")


func test_you_see_where_to_go() -> void:
	await _start_floor(1)
	_player.put_at(_descent.plan.entry().middle)
	await _wait(0.1)
	_check(_ways().spots.is_empty(), "not while there is something to do")
	_player.burden = Burden.new()
	await _wait(0.1)
	_check(_ways().spots.size() == 1 and _ways().spots[0].who == null, "unless you have something that belongs there")
	_player.burden = null
	await _wait(0.1)
	_check(_ways().spots.is_empty(), "and not any more after that")
	var lever := _leave_only_the_switch()
	await _wait(0.1)
	_check(_ways().spots.size() == 1 and _ways()._goal().distance_to(lever.position) < 2.0, "the main switch is easy to find")
	_player.put_at(lever.job.stand())
	await _wait(0.1)
	_check(_ways().spots.is_empty(), "until you stand there")
	_finish_errand()
	await _wait(0.1)
	var way_out := _descent.collapse.way_out
	_check(_ways().spots.size() == 1 and _ways()._goal().distance_to(way_out.next_from(_player.position)) < 2.0, "then it is the next door on the way out")
	_check(_ways().spots[0].words.text == "%d m" % roundi(way_out.metres_from(_player.position)), "and how far it is from there (%s)" % _ways().spots[0].words.text)
	_player.put_at(Vector3(0.0, 0.1, 0.0))
	await _wait(0.1)
	_check(_ways().spots.is_empty(), "until you are on board")


func test_the_giant_has_a_bar() -> void:
	await _start_floor(1)
	var bar: ProgressBar = _game.get_node("Hud").find_child("GiantHealth", true, false)
	_check(not bar.visible, "nobody else has one")
	await _start_floor(FloorPlan.FLOORS + 1)
	var giant: Monster = _descent.lair.monsters[0]
	_check(not bar.visible, "nor does it while it sleeps")
	giant.turn_to(Monster.State.HUNT)
	giant.health = giant.most_health() * 0.25
	await _wait(0.1)
	_check(bar.visible and is_equal_approx(bar.value, 0.25), "a quarter is left")
	_check(_goal() == "Floor 6\nThe Giant", "with its name above it (%s)" % _goal())
	giant.die(null)
	await _wait(0.1)
	_check(not bar.visible, "then it is gone")


func test_what_a_monster_does_to_you_comes_from_where_it_is() -> void:
	await _start_floor(1)
	var marks: Control = _game.get_node("Hud/Screen/Sight/HitMarks")
	_player.take(_bite(_player, 10.0))
	_check(marks._wounds.size() == 1 and marks._wounds[0].from == _player.position + Vector3.FORWARD, "an arc points there")


func test_the_feed_tells_which_monster_it_was() -> void:
	var friend := await _with_a_friend()
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	feed.clear()
	_kill(friend)
	await _wait(0.1)
	_check(feed.lines.size() == 1, "one line")
	var row: Node = feed.lines[0].get_child(0)
	_check(row.get_child_count() == 2 and not row.get_child(0) is Label and row.get_child(1).text == _game.name_of(friend), "a picture and whom it got")
	_descent.lair.monsters[0].die(null)
	await _wait(0.1)
	_check(feed.lines.size() == 1, "but nothing about monsters")
	_game._remove(friend)


func test_the_board_has_a_map_of_the_rooms_that_you_have_been_in() -> void:
	await _start_floor(1)
	var board: Control = _game.get_node("Hud").find_child("Board", true, false)
	board._show()
	_check(board._map.is_visible_in_tree() == board.is_visible_in_tree() and board._map.visible, "it is on the board")
	_check(_descent.seen.is_empty(), "nobody has been anywhere yet")
	for room: RoomPlan in _descent.plan.rooms.slice(0, 3):
		_player.put_at(_descent.plan.place_of(_descent.plan.ground_of(room)[0]))
		await _wait(0.1)
	_check(_descent.seen.size() == 3, "only rooms that somebody was in, %d of them" % _descent.seen.size())
	var entry_spot: Vector2 = board._map.spot_of(_descent.plan.entry().middle)
	var cabin_spot: Vector2 = board._map.spot_of(Vector3.ZERO)
	_check(cabin_spot.y > entry_spot.y and absf(cabin_spot.x - entry_spot.x) < 0.1, "the elevator is below the first room")
	for room in _descent.plan.rooms:
		_check(Rect2(Vector2.ZERO, board._map.get_combined_minimum_size()).has_point(board._map.spot_of(room.middle)), "all of them fit on it")
	_check(board._map.marks().is_empty(), "nobody knows yet where there is something to do")
	var found := _descent.errand.chores[0]
	_descent.seen[found.job.room] = true
	_check(board._map.marks() == [found], "but as soon as somebody has been there")
	var lever := _leave_only_the_switch()
	_check(board._map.marks().has(found) != (found is Fuse), "and a fuse that is in its box needs no mark any more")
	_check(board._map.marks().has(lever) and board._map.way_out().is_empty(), "nobody has to look for the main switch")
	await _begin_run()
	_check(not board._map.marks().has(lever), "once somebody has thrown it, nobody needs it any more")
	var line: PackedVector2Array = board._map.way_out()
	_check(line.size() > 2 and line[-1].distance_to(Vector2(0.0, -FloorPlan.CABIN * 0.5)) < 4.0, "but a line leads to the elevator")
	_descent.go_down_to(2, 1)
	_check(_descent.seen.is_empty(), "the next floor is a new one")
	await _start_floor(FloorPlan.FLOORS + 1)
	board._show()
	_check(not board._map.visible, "at the bottom there is only one hall")


func test_a_small_map_stays_in_the_corner() -> void:
	await _start_floor(1)
	var map: Control = _game.get_node("Hud/Screen/Map")
	var screen: Control = _game.get_node("Hud/Screen")
	await _wait(0.1)
	_check(map.visible, "it is there without any key")
	for number in range(1, FloorPlan.FLOORS + 1):
		await _start_floor(number)
		await _wait(0.1)
		_check(screen.get_global_rect().encloses(map.get_global_rect()), "all of floor %d fits on the screen" % number)
		_between(map.size.x / screen.size.x, 0.05, 0.15, "of the width of the screen on floor %d" % number)
		for room in _descent.plan.rooms:
			_check(Rect2(Vector2.ZERO, map.size).has_point(map.spot_of(room.middle)), "every room fits on it")


func test_the_small_map_names_the_room_that_you_are_in() -> void:
	await _start_floor(1)
	var map: Variant = _game.get_node("Hud/Screen/Map")
	await _wait(0.1)
	_check(map.room_name() == "", "next to the elevator there is no plate (%s)" % map.room_name())
	for room in _descent.plan.rooms.filter(func(one: RoomPlan) -> bool: return one.purpose or one.is_hallway()):
		_player.put_at(_descent.plan.place_of(_descent.plan.ground_of(room)[0]))
		_check(map.room_name() == (room.purpose.title if room.purpose else ""), "in there it says %s" % map.room_name())
	await _start_floor(FloorPlan.FLOORS)
	await _wait(0.1)
	var last := _descent.plan.rooms.filter(func(one: RoomPlan) -> bool: return one.purpose != null)[0] as RoomPlan
	_player.put_at(_descent.plan.place_of(_descent.plan.ground_of(last)[0]))
	_check(map.room_name() == "", "and nobody has a name for what is down there")


func test_the_small_map_is_gone_when_nobody_needs_it() -> void:
	await _start_floor(1)
	var map: Control = _game.get_node("Hud/Screen/Map")
	Input.action_press("scores")
	await _wait(0.1)
	_check(not map.visible, "not next to the big one")
	Input.action_release("scores")
	await _wait(0.1)
	_check(map.visible, "but after it")
	_descent.go_down_to(2, 1)
	await _wait(0.1)
	_check(_descent.phase == Phase.RIDE and not map.visible, "not in the elevator")
	await _start_floor(FloorPlan.FLOORS + 1)
	await _wait(0.1)
	_check(not map.visible, "not at the bottom, where there is only one hall")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(0.1)
	_check(not map.visible, "and not anywhere else")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DESCENT)
	await _wait(0.1)


func test_the_board_counts_who_helped_whom() -> void:
	await _start_floor(3)
	var board: Control = _game.get_node("Hud").find_child("Board", true, false)
	board._show()
	_check(board._head.title.text == "Floor 3" and _words(board._head) == ["Kills", "Downs", "Saves", "Accuracy"], "other words (%s)" % [_words(board._head)])
	_check(board._lines[0].visible and not board._lines[1].visible, "also if you are alone")


func test_the_menu_only_offers_what_matters() -> void:
	var rows: Array = _game.get_node("Menu").find_child("Match", true, false).find_children("*", "HBoxContainer", true, false)\
			.filter(func(row: Node) -> bool: return row.get("_name") != null)
	var shown := func() -> Array: return rows.filter(func(row: Control) -> bool: return row.visible).map(func(row: Control) -> String: return row._name)
	_check(shown.call() == ["mode", "opponent"], "how dangerous it is (%s)" % [shown.call()])
	var opponent: Variant = rows[rows.find_custom(func(row: Control) -> bool: return row._name == "opponent")]
	var offered := func() -> Array: return opponent._choices.filter(func(button: Button) -> bool: return button.visible)\
			.map(func(button: Button) -> String: return button.text)
	_check(offered.call() == ["Easy", "Medium", "Hard", "Extra Hard"], "and nobody who does nothing (%s)" % [offered.call()])
	_settings.change(_settings.rules, &"opponent", MatchRules.Opponent.NONE)
	_check(opponent._choices.map(func(button: Button) -> bool: return button.button_pressed).count(true) == 1
			and opponent._choices[3].button_pressed, "without a fighter to choose from it is easy")
	_settings.change(_settings.rules, &"opponent", MatchRules.Opponent.EASY)
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	_check("map" in shown.call() and "opponents" in shown.call() and "kills_to_win" in shown.call(), "elsewhere there is more (%s)" % [shown.call()])
	_check(offered.call().size() == MatchRules.Opponent.size(), "and everybody to choose from")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DESCENT)
	await _wait(0.1)


func test_nobody_is_given_away_for_keeping_quiet() -> void:
	var friend := await _with_a_friend()
	_settings.rules.reveal_after = 0.2
	await _wait(0.6)
	_check(not _player.is_revealed and not friend.is_revealed, "it is good to be quiet down there")
	_settings.rules.reveal_after = 10.0
	_game._remove(friend)


func test_nobody_hears_you_move_but_for_your_steps() -> void:
	await _start_floor(1)
	var sounds: Node = _player.get_node("Sounds")
	for event: PlayerMover.Event in [PlayerMover.Event.JUMP, PlayerMover.Event.SLIDE, PlayerMover.Event.DASH, PlayerMover.Event.DIVE, PlayerMover.Event.KICK, PlayerMover.Event.LAND]:
		_player.happened.emit(event, 25.0)
	_player.state.velocity = Vector3.FORWARD * 25.0
	_player.state.mode = MoveState.Mode.SLIDE
	await _wait(0.05)
	for sound: AudioStreamPlayer3D in sounds.find_children("*", "AudioStreamPlayer3D", true, false):
		_check(not sound.playing or sound.volume_linear < 0.01 or sound.name == &"Step", "%s cannot be heard" % sound.name)
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(0.1)
	_player.happened.emit(PlayerMover.Event.JUMP, 0.0)
	_check(sounds.get_node("Jump").playing, "but everywhere else it can")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DESCENT)
	await _wait(0.1)


func test_a_dead_monster_makes_no_sound_of_yours() -> void:
	await _start_floor(1)
	var marks: Control = _game.get_node("Hud/Screen/Sight/HitMarks")
	var hit := Hit.new()
	hit.shooter = _player
	marks.get_node("Kill").stop()
	_player.killed.emit(_descent.lair.monsters[0], hit)
	_check(marks._kill_left > 0.0 and not marks.get_node("Kill").playing, "you only see it")
	_player.killed.emit(_join(), hit)
	_check(marks.get_node("Kill").playing, "in a fight between people you hear it")


func test_there_is_something_to_hear_down_there() -> void:
	await _start_floor(1)
	_check(_descent.hush.is_playing(), "a hum all the time")
	_descent.hush._wait = 0.0
	await _wait(0.1)
	_check(_descent.lair.monsters.values().any(func(one: Monster) -> bool: return _groan_of(one) != null), "and something far away now and then")
	var before := _sounds()
	_kill(_player)
	await _wait(0.1)
	_check(_sounds() > before, "a sound for going down")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	await _wait(0.1)
	_check(not _descent.hush.is_playing(), "nothing of that anywhere else")
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DESCENT)
	await _wait(0.1)


func test_what_groans_far_away_is_where_the_closest_one_is() -> void:
	await _start_floor(1)
	var ears: Vector3 = tree.root.get_camera_3d().global_position
	var closest := _descent.lair.closest_to(ears)
	_descent.hush._groan()
	var groan := _groan_of(closest)
	_check(groan != null and groan.playing, "the closest one groans")
	_check(ears.direction_to(groan.global_position).is_equal_approx(ears.direction_to(closest.middle())), "so whoever listens knows where to look")
	_near(ears.distance_to(groan.global_position), Hush.AWAY, 0.01, "metres away, wherever it is")
	closest.die(null)
	_check(not groan.playing, "it ends along with it")
	_descent.hush._groan()
	_check(_groan_of(closest) == groan and _groan_of(_descent.lair.closest_to(ears)) != null, "and then somebody else does")


func test_once_nobody_is_left_nothing_groans() -> void:
	await _start_floor(1)
	_descent.lair.give_up()
	var before := _descent.find_children("*", "AudioStreamPlayer3D", true, false).size()
	_descent.hush._groan()
	_check(_descent.find_children("*", "AudioStreamPlayer3D", true, false).size() == before, "so quiet means that you got them all")


## The last one, or null.
func _groan_of(who: Monster) -> AudioStreamPlayer3D:
	for sound: AudioStreamPlayer3D in who.find_children("*", "AudioStreamPlayer3D", true, false):
		if sound.stream in Hush.FAR or sound.stream == _descent.plan.theme.far:
			return sound
	return null


# --- Helpers --------------------------------------------------------------


func _ways() -> Variant:
	return _game.get_node("Hud/Screen/Ways")


func _banner() -> Control:
	return _game.get_node("Hud").find_child("Banner", true, false)


func _banner_says() -> Array:
	return _banner().get_children().map(func(label: Label) -> String: return label.text)


func _goal() -> String:
	return _game.get_node("Hud").find_child("Goal", true, false).text


func _words(line: Variant) -> Array:
	return line.words.map(func(label: Label) -> String: return label.text)


## How many sounds are in the world right now.
func _sounds() -> int:
	return _game.find_children("*", "AudioStreamPlayer3D", true, false).size()
