extends "res://tests/online_case.gd"
## The floors below with a friend: what the two games tell each other, whoever of them decides.

const Phase := Descent.Phase
const State := Monster.State
const Tell := DescentPost.Tell
const SEED := 4711

var _descent: Descent


func _go_below(as_host: bool) -> void:
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DESCENT)
	_settings.change(_settings.rules, &"opponent", MatchRules.Opponent.HARD)
	await _meet(as_host, {} if as_host else _settings.shared_changes())
	_look.position = Vector3(1.0, 0.0, 1.0)
	_descent = _game.descent
	if not as_host:
		_player.held_left = 0.0


func _come_back() -> void:
	await _part()
	_settings.change(_settings.rules, &"opponent", MatchRules.Opponent.TARGET)
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)


## What this game said about the floors below, or about what its own player did there.
func _told_below(what: Tell) -> Array:
	return _told(_say.BELOW).filter(func(message: Array) -> bool: return message[3] == what).map(func(message: Array) -> Array: return message[4])


func _told_done(what: Tell) -> Array:
	return _told(_say.BELOW_BY).filter(func(message: Array) -> bool: return message[4] == what).map(func(message: Array) -> Array: return message[5])


func _tell_below(what: Tell, rest: Array, floor_number := 1) -> void:
	_link.tell([_say.BELOW, _game.online._round, floor_number, what, rest])


func _tell_done(what: Tell, rest: Array, floor_number := 1) -> void:
	_link.tell([_say.BELOW_BY, _there, _game.online._round, floor_number, what, rest])


func _tell_word(phase: Phase, floor_number := 1, is_won := false, seconds := 0.0) -> void:
	_tell_below(Tell.WORD, [SEED, 2, 0, phase, is_won, seconds], floor_number)


## The ride is over at once.
func _arrive() -> void:
	_descent.elevator.ride_left = 0.05
	await _until(func() -> bool: return _descent.phase == Phase.HUNT, 1.0)


func _until(what: Callable, longest: float) -> void:
	for i in roundi(longest * 120.0):
		if what.call():
			return
		await tree.physics_frame


func _bring(kind: int, at: Vector3, state := State.HUNT) -> Monster:
	var one := _descent.lair.bring(100 + _descent.lair.monsters.size(), kind, at)
	if state != State.ASLEEP:
		one.turn_to(state)
	return one


## The same from the friend's game, where that one is at some place and up to something.
func _picture(number: int, kind: int, at: Vector3, state := State.HUNT) -> MonsterPicture:
	var picture := MonsterPicture.new()
	picture.number = number
	picture.kind = kind
	picture.position = at
	picture.state = state
	return picture


func _bundle(pictures: Array[MonsterPicture], floor_number := 1) -> PackedByteArray:
	return MonsterPicture.bundle(floor_number, _look.time, pictures)


# --- In the host's game ---------------------------------------------------


func test_a_friend_hears_which_floor_it_is() -> void:
	await _go_below(true)
	var word: Array = _told_below(Tell.WORD)[0]
	_check(word[0] == _descent.seed_number and word[1] == 2 and word[3] == Phase.RIDE, "the way down for two (%s)" % [word])
	_check(_told(_say.START).size() == 1 and _heard.find(_told(_say.START)[0]) < _heard.find(_told(_say.BELOW)[0]), "after the start of the match")
	_check(_player.held_left == 0.0, "nobody has to wait, because the elevator takes a while")
	await _arrive()
	for id: int in _descent.lair.monsters.keys():
		_descent.lair.monsters[id].die(null)
	for i in _descent.plan.monsters.size():
		_descent._gone[i] = true
	# News of so many deaths at once does not fit into one packet.
	await _until(func() -> bool: return _told_below(Tell.WORD)[-1][3] == Phase.CLEAR, 1.0)
	_check(_descent.phase == Phase.CLEAR and _told_below(Tell.WORD)[-1][3] == Phase.CLEAR, "they hear that it is clear")
	_look.position = Vector3(0.0, 0.0, -9.0)
	await _wait(Descent.WAITS + 0.5)
	_check(_descent.number == 1, "the elevator waits for them")
	_look.position = Vector3(1.0, 0.0, 1.0)
	await _wait(Descent.WAITS + 0.5)
	_check(_descent.number == 2 and _told(_say.BELOW)[-1].slice(2, 4) == [2, Tell.WORD], "and then both go on")
	await _come_back()


func test_a_friend_sees_the_monsters_that_are_awake() -> void:
	await _go_below(true)
	await _arrive()
	await _wait(0.1)
	_check(_monsters.is_empty(), "nobody is awake yet")
	var one := _bring(MonsterKind.CRAWLER, Vector3(0.0, 0.0, -20.0))
	await _wait(0.15)
	_check(MonsterPicture.floor_of(_monsters) == 1, "on which floor")
	var seen := MonsterPicture.unpack(_monsters)
	_check(seen.size() == 1 and seen[0].number == one.number and seen[0].kind == MonsterKind.CRAWLER, "who")
	_near(seen[0].position.distance_to(one.position), 0.0, 1.0, "and where")
	await _come_back()


func test_a_friend_hurts_monsters_and_gets_the_kill() -> void:
	await _go_below(true)
	await _arrive()
	var one := _bring(MonsterKind.BRUTE, Vector3(0.0, 0.0, -30.0))
	_tell_done(Tell.WOUND, [one.number, RIFLE, 100.0, false, Vector3.ZERO, Vector3(0.0, 1.0, 0.0)])
	_tell_done(Tell.WOUND, [one.number, RIFLE, 100.0, false, Vector3.ZERO, Vector3(0.0, 1.0, 0.0)], 2)
	await _wait(0.1)
	_near(one.health, 300.0, 0.1, "only what they did on this floor")
	_tell_done(Tell.WOUND, [one.number, KARAMBIT, Blade.DEADLY, true, Vector3.BACK, Vector3(0.0, 1.0, 0.0)])
	await _wait(0.1)
	_check(one.down, "a strike in the back is enough")
	var slain: Array = _told_below(Tell.SLAIN)
	_check(slain.size() == 1 and slain[0].slice(0, 3) == [one.number, _there, KARAMBIT], "they hear that it was them (%s)" % [slain])
	_check(_told_score()[1].slice(0, 2) == [1, 1], "and it counts")
	await _come_back()


func test_a_friend_sends_a_head_back() -> void:
	await _go_below(true)
	await _arrive()
	_descent.lair.throw_head(Vector3(0.0, 2.0, -14.0), Vector3(0.0, 4.0, 1.0))
	await _wait(0.1)
	var head := _descent.lair.head_by_number(1)
	_check(_told_below(Tell.HEAD).size() == 1 and _told_below(Tell.HEAD)[0][0] == 1, "they hear of it")
	_tell_done(Tell.TURN, [1, Vector3(0.0, 2.0, -8.0), Vector3.FORWARD])
	await _wait(0.06)
	_check(head.turned_by == _game.rival() and head.velocity.z < -20.0, "they have sent it back")
	_tell_done(Tell.BURST, [1, Vector3(0.0, 2.0, -12.0)])
	await _wait(0.06)
	_check(_descent.lair.head_by_number(1) == null, "and where it ends is for their game to say")
	await _come_back()


func test_somebody_who_comes_later_hears_how_far_it_is() -> void:
	await _go_below(true)
	await _arrive()
	_descent.lair.monsters[0].die(null)
	_descent.built.supplies[1].go_away()
	_heard.clear()
	_game.online.tell_how_far(_there)
	await _wait(0.1)
	_check(_told_below(Tell.WORD)[0][3] == Phase.HUNT, "which floor")
	_check(_told_below(Tell.SO_FAR) == [[PackedInt32Array([0]), PackedInt32Array([1])]], "and who is gone and which box is empty")
	await _come_back()


func test_the_lights_go_out_in_both_games() -> void:
	await _go_below(true)
	await _arrive()
	_descent.lair.time = Lair.AMBUSHES[0].y
	await _wait(0.1)
	_check(_told_below(Tell.DARK).size() == 1, "they hear that some more are coming")
	await _come_back()


func test_you_help_a_friend_up() -> void:
	await _go_below(true)
	await _arrive()
	_link.tell([_say.DEATH, _there, _game.online._round, _look.life, _there, Hit.NOTHING, Vector3.ZERO, Vector3.ZERO, false,
			false, 0, MonsterKind.CRAWLER, Vector2.ZERO])
	_look.down = true
	await _wait(0.2)
	var friend: Fighter = _game.rival()
	_check(friend.down, "a crawler got them")
	await _wait(1.0)
	_check(_descent.phase == Phase.HUNT, "you go on")
	_player.put_at(_descent.rescue.place_of(friend))
	await _wait(Rescue.SECONDS + 0.2)
	_check(friend.down and _descent.rescue.progress_of(friend) >= 1.0, "their game says when they are up")
	_look.life += 1
	_look.down = false
	await _wait(0.2)
	_check(not friend.down and _game.tally_of(_player).assists == 1, "and you have helped them")
	await _come_back()


# --- In a guest's game ----------------------------------------------------


func test_a_guest_goes_where_the_host_goes() -> void:
	await _go_below(false)
	_check(_descent.phase == Phase.RIDE and _descent.number == 0, "nothing begins without the host")
	_tell_word(Phase.RIDE)
	await _wait(0.1)
	_check(_descent.number == 1 and _descent.elevator.is_riding(), "down")
	var same := FloorPlan.of(SEED, 1, 2, Lair.CROWD[MatchRules.Opponent.HARD])
	_check(_descent.plan._heights == same._heights and _descent.plan.monsters.size() == same.monsters.size(), "to the same floor")
	await _arrive()
	_check(not _descent.lair.decides and _descent.left() == same.monsters.size(), "with the same monsters")
	_tell_word(Phase.CLEAR, 1, false, 33.0)
	await _wait(0.1)
	_check(_descent.phase == Phase.CLEAR and _descent.time > 32.9, "the host says when it is clear")
	await _wait(Descent.WAITS + 0.3)
	_check(_descent.number == 1, "and when it goes on")
	_tell_word(Phase.RIDE, 2)
	await _wait(0.1)
	_check(_descent.number == 2, "to the next one")
	_tell_word(Phase.OVER, 2, true)
	_tell_score([3, 3, 0, 0], [4, 4, 0, 0], true)
	await _wait(0.1)
	_check(_descent.phase == Phase.OVER and _descent.is_won and _game.is_over(), "and how it ended")
	await _come_back()


func test_monsters_go_where_the_host_sees_them() -> void:
	await _go_below(false)
	_tell_word(Phase.RIDE)
	await _wait(0.1)
	await _arrive()
	var from := Vector3(0.0, 0.0, -20.0)
	_herd = func() -> PackedByteArray:
		var here := from + Vector3.RIGHT * _look.time * 2.0
		var pictures: Array[MonsterPicture] = [_picture(0, MonsterKind.CRAWLER, here), _picture(90, MonsterKind.THROWER, here, State.WARN)]
		return _bundle(pictures)
	await _wait(0.5)
	var lair := _descent.lair
	_check(lair.monsters[0].state == State.HUNT, "it has woken up")
	_check(lair.monsters.has(90) and lair.monsters[90].state == State.WARN, "and one more came out of the dark")
	var shown: float = _game.online.clock_of(_game.rival())
	_near(lair.monsters[0].position.distance_to(from + Vector3.RIGHT * shown * 2.0), 0.0, 0.03, "metres from where it was over there")
	# A single tick may still have to make up for a picture that came late.
	var pace := 0.0
	for i in 24:
		await tree.physics_frame
		pace += lair.monsters[0].velocity.x / 24.0
	_near(pace, 2.0, 0.2, "and it moves like that")
	_tell_below(Tell.SLAIN, [90, -1, -1, Vector3.ZERO, Vector3.ZERO, false])
	await _wait(0.1)
	_check(lair.monsters[90].down, "it falls when the host says so")
	await _wait(MonsterBody.LIES + MonsterBody.SHRINKS + 0.2)
	_check(not lair.monsters.has(90), "and late pictures do not bring it back")
	_herd = func() -> PackedByteArray: return _bundle([_picture(5, MonsterKind.CRAWLER, Vector3.ONE)] as Array[MonsterPicture], 2)
	var before := lair.monsters.size()
	await _wait(0.1)
	_check(lair.monsters.size() == before, "nor does anything from another floor")
	await _come_back()


func test_a_guest_tells_what_they_hit() -> void:
	await _go_below(false)
	_tell_word(Phase.RIDE)
	await _wait(0.1)
	await _arrive()
	var one := _bring(MonsterKind.STATUE, Vector3(0.0, 0.0, -9.0), State.ASLEEP)
	one.yaw = PI
	one.rotation.y = PI
	_player.put_at(Vector3(0.0, 0.0, -4.0))
	var marks: Array[Hit] = []
	var kills: Array[Target] = []
	_player.landed_hit.connect(func(_target: Target, hit: Hit) -> void: marks.append(hit))
	_player.killed.connect(func(target: Target, _hit: Hit) -> void: kills.append(target))
	_player.arsenal[RIFLE].shoot(_player, _player.eyes(), (one.middle() - _player.eyes()).normalized(), 1)
	await _wait(0.1)
	var told := _told_done(Tell.WOUND)
	_check(told.size() == 1 and told[0].slice(0, 3) == [one.number, RIFLE, 9.0], "with what, and how hard (%s)" % [told])
	_check(marks.size() == 1 and marks[0].amount < 3.0 and one.health == one.most_health(), "you see at once that not much gets through")
	_tell_below(Tell.SLAIN, [one.number, _here, RIFLE, Vector3.FORWARD, Vector3.ZERO, false])
	await _wait(0.1)
	_check(kills.size() == 1 and kills[0] == one and one.down, "and the host says when it was yours")
	await _come_back()


func test_what_a_monster_does_to_you_only_your_game_knows() -> void:
	await _go_below(false)
	_tell_word(Phase.RIDE)
	await _wait(0.1)
	await _arrive()
	_player.put_at(Vector3(0.0, 0.0, -10.0))
	var states: Array[State] = [State.WARN]
	_herd = func() -> PackedByteArray:
		return _bundle([_picture(90, MonsterKind.STATUE, Vector3(0.0, 0.0, -11.0), states[0])] as Array[MonsterPicture])
	_player.health = 30.0
	await _wait(0.3)
	_check(not _player.down, "it only warns")
	states[0] = State.ATTACK
	await _until(func() -> bool: return _player.down, 2.0)
	await _wait(0.1)
	_check(_player.down, "a statue got you")
	var death: Array = _told(_say.DEATH)[-1]
	_check(death[4] == _here and death[5] == Hit.NOTHING and death[11] == MonsterKind.STATUE, "they hear what did it (%s)" % [death])
	await _come_back()


func test_a_head_that_meets_you_bursts_in_both_games() -> void:
	await _go_below(false)
	_tell_word(Phase.RIDE)
	await _wait(0.1)
	await _arrive()
	_player.put_at(Vector3(0.0, 0.0, -10.0))
	_tell_below(Tell.HEAD, [7, Vector3(0.0, 1.0, -16.0), Vector3(0.0, 2.0, 16.0)])
	await _wait(0.6)
	_check(_player.health < _player.most_health(), "it hurts")
	_check(_told_done(Tell.BURST).size() == 1 and _told_done(Tell.BURST)[0][0] == 7, "and they hear where it ended")
	await _come_back()


func test_somebody_who_comes_later_finds_what_is_left() -> void:
	await _go_below(false)
	_tell_word(Phase.HUNT, 3, false, 200.0)
	_tell_below(Tell.SO_FAR, [PackedInt32Array([0, 2]), PackedInt32Array([1])], 3)
	await _wait(0.1)
	_check(_descent.number == 3 and _descent.phase == Phase.RIDE, "the elevator takes them there")
	_tell_below(Tell.SLAIN, [1, -1, -1, Vector3.ZERO, Vector3.ZERO, false], 3)
	_tell_word(Phase.CLEAR, 3)
	await _wait(0.1)
	await _arrive()
	_check(not _descent.lair.monsters.has(0) and _descent.left() == _descent.plan.monsters.size() - 3, "three are gone already")
	_check(not _descent.built.supplies[1].is_there() and _descent.built.supplies[0].is_there(), "and one box is empty")
	_check(_descent.phase == Phase.CLEAR, "it was clear before they got there")
	await _come_back()


func test_nonsense_from_below_does_no_harm() -> void:
	await _go_below(false)
	_tell_word(Phase.RIDE)
	await _wait(0.1)
	await _arrive()
	for what in 12:
		for rest: Array in [[], [1], [NAN, 2, 3], ["a", Vector3.ZERO], [99, 99, 99, Vector3.ZERO, Vector3.ZERO, true], [-1, 0, 0, 77, false, 0.0]]:
			_tell_below(what, rest)
			_tell_below(what, rest, 77)
			_tell_done(what, rest)
	_herd = func() -> PackedByteArray: return PackedByteArray([255, 1, 3, 0, 0, 0, 0, 1, 2, 3])
	await _wait(0.2)
	_check(_descent.number == 1 and _descent.phase == Phase.HUNT, "nothing happens")
	await _come_back()
