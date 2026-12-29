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


func _tell_word(phase: Phase, floor_number := 1, is_won := false, seconds := 0.0, broken := 0) -> void:
	_tell_below(Tell.WORD, [SEED, 2, 0, phase, is_won, seconds, broken], floor_number)


## What the friend's game says about the errand: all of it waits but one thing, which somebody at
## that seat has in their hands, or which is done if nobody has.
func _tell_errand(which: int, seat: int, floor_number := 1) -> void:
	var jobs := FloorPlan.of(SEED, floor_number, 2).errand.jobs
	var states := jobs.map(func(_job: ErrandPlan.Job) -> int: return Chore.State.WAITS)
	var seats := jobs.map(func(_job: ErrandPlan.Job) -> int: return -1)
	states[which] = Chore.State.DONE if seat < 0 else Chore.State.HELD
	seats[which] = seat
	_tell_below(Tell.ERRAND, [PackedInt32Array(states), PackedInt32Array(seats),
			PackedVector3Array(jobs.map(func(job: ErrandPlan.Job) -> Vector3: return job.at)),
			PackedFloat32Array(jobs.map(func(_job: ErrandPlan.Job) -> float: return 0.0)), 0.0], floor_number)


## The first floor that has something to carry.
func _floor_with_fuses(seed_number: int) -> int:
	return range(1, 4).filter(func(number: int) -> bool: return FloorPlan.of(seed_number, number).errand.count_of(ErrandPlan.Kind.FUSE) > 0)[0]


## The ride is over at once.
func _arrive() -> void:
	_descent.elevator.ride_left = 0.05
	await _wait_for(func() -> bool: return _descent.phase != Phase.RIDE, 1.0)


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
	for chore in _descent.errand.chores:
		_descent.errand.turn(chore, Chore.State.DONE, null, chore.position)
	await _wait(0.1)
	var last: Array = _told_below(Tell.WORD)[-1]
	_check(last[3] == Phase.CLEAR and last[6] == 0, "they hear that they have to run (%s)" % [last])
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
	var dark := _descent.plan.rooms.find(_descent.built.lamps.keys()[2])
	_descent.built.lamps[_descent.plan.rooms[dark]].shatter()
	_heard.clear()
	_game.online.tell_how_far(_there)
	await _wait(0.1)
	_check(_told_below(Tell.WORD)[0][3] == Phase.HUNT, "which floor")
	_check(_told_below(Tell.SO_FAR) == [[PackedInt32Array([0]), PackedInt32Array([1]), PackedInt32Array([dark])]],
			"and who is gone, which box is empty and which lamp is broken")
	_check(_told_below(Tell.ERRAND).size() == 1, "and what there is left to do")
	await _come_back()


func test_a_friend_carries_a_fuse() -> void:
	await _go_below(true)
	var number := _floor_with_fuses(_descent.seed_number)
	_descent.go_down_to(number, 2)
	await _arrive()
	var fuse := _descent.errand.chores[0]
	_look.position = fuse.job.at
	await _wait(0.3)
	var told: Array = _told_below(Tell.ERRAND)[-1]
	_check(told[0][0] == Chore.State.HELD and told[1][0] == _there, "they hear that they have it (%s)" % [told.slice(0, 2)])
	_check(_game.rival().gun() is Burden, "and you see it")
	_tell_done(Tell.LET_GO, [], number)
	await _wait(0.1)
	told = _told_below(Tell.ERRAND)[-1]
	_check(told[0][0] == Chore.State.WAITS and fuse.state == Chore.State.WAITS and _game.rival().burden == null, "until they let go")
	_near(told[2][0].distance_to(fuse.job.at), 0.0, 0.5, "metres from where it was")
	await _come_back()


func test_everybody_helps_a_friend_up_at_the_same_place() -> void:
	await _go_below(true)
	await _arrive()
	_player.put_at(_descent.plan.entry().middle)
	await _wait(0.2)
	var hit := Hit.new()
	hit.shooter = _player
	hit.amount = 1000.0
	hit.monster = MonsterKind.CRAWLER
	_player.take(hit)
	await _wait(0.1)
	var told := _told_done(Tell.LIES)
	_check(told.size() == 1 and told[0][0] == _descent.rescue.place_of(_player), "they hear where you lie (%s)" % [told])
	_link.tell([_say.DEATH, _there, _game.online._round, _look.life, _there, Hit.NOTHING, Vector3.ZERO, Vector3.ZERO, false,
			false, 0, MonsterKind.CRAWLER, Vector2.ZERO])
	_look.down = true
	_tell_done(Tell.LIES, [Vector3(4.0, 0.0, -9.0)])
	await _wait(0.2)
	_check(_descent.rescue.place_of(_game.rival()) == Vector3(4.0, 0.0, -9.0), "and their game knows best where they do")
	await _come_back()


func test_the_lights_go_out_in_both_games() -> void:
	await _go_below(true)
	await _arrive()
	_descent.lair.send(1)
	await _wait(0.1)
	_check(_told_below(Tell.DARK).size() == 1, "they hear that some more are coming")
	await _come_back()


func test_something_goes_by_below_in_both_games() -> void:
	await _go_below(true)
	await _arrive()
	_player.put_at(Vector3(0.0, 0.0, -10.0))
	await _wait(0.1)
	_descent.lair.stir()
	var one := _descent.lair.beneath
	await _wait(0.1)
	var told := _told_below(Tell.BENEATH)
	_check(told.size() == 1 and told[0][0] == one.who.seat, "they hear whom it comes for (%s)" % [told])
	_check(told[0][1].distance_to(one.who.position) > Beneath.FAR - 2.0, "and from where")
	await _come_back()
	await _go_below(false)
	_tell_word(Phase.HUNT, 2, false, 1.0)
	await _wait(0.1)
	await _arrive()
	_tell_below(Tell.BENEATH, [_here, Vector3(20.0, 0.0, -30.0)], 2)
	await _wait(0.1)
	_check(_descent.lair.beneath != null and _descent.lair.beneath.who == _player, "or that it comes for you")
	_tell_below(Tell.BENEATH, [9, Vector3(20.0, 0.0, -30.0)], 2)
	await _wait(0.1)
	_check(_descent.lair.beneath != null, "and nobody has to know who sits nowhere")
	await _come_back()


func test_what_falls_behind_the_elevator_is_not_missing_on_the_next_floor() -> void:
	await _go_below(true)
	await _arrive()
	var old := _descent.lair
	_descent.go_down_to(2, 2)
	_heard.clear()
	old.forget(old.monsters[0])
	old.monsters[1].die(null)
	old.ambushed.emit()
	old.threw.emit(1, Vector3.ZERO, Vector3.UP)
	old.stirred.emit(_player, Vector3.ZERO)
	_descent.errand.changed.emit()
	_descent.collapse.went_on.emit(1, 1)
	await _wait(0.1)
	var told := _told(_say.BELOW).filter(func(message: Array) -> bool: return message[3] != Tell.WORD)
	var kinds := {}
	for message: Array in told:
		kinds[message[3]] = true
	_check(kinds.size() == 6, "they still hear of all that (%s)" % [kinds.keys()])
	_check(told.all(func(message: Array) -> bool: return message[2] == 1), "but it happened on the first floor (%s)" % [told])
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


func test_a_guest_does_what_there_is_to_do_along_with_the_host() -> void:
	await _go_below(false)
	var number := _floor_with_fuses(SEED)
	_tell_word(Phase.RIDE, number)
	await _wait(0.1)
	await _arrive()
	var fuse := _descent.errand.chores[0]
	_player.put_at(fuse.job.at)
	await _wait(0.3)
	_check(fuse.state == Chore.State.WAITS and _player.burden == null, "it takes nothing without the host")
	_tell_errand(0, _here, number)
	await _wait(0.1)
	_check(fuse.holder == _player and _player.gun() is Burden, "but when the host says so")
	_player.let_go.emit()
	await _wait(0.1)
	_check(_told_done(Tell.LET_GO).size() == 1 and _player.burden != null, "and the host hears when they have enough of it")
	_tell_errand(0, -1, number)
	await _wait(0.1)
	_check(fuse.is_done() and _player.burden == null, "now it is where it belongs")
	_check(_descent.what_to_do().contains("Fuses 1 / %d" % _descent.plan.errand.count_of(ErrandPlan.Kind.FUSE)), _descent.what_to_do())
	_tell_word(Phase.CLEAR, number, false, 40.0)
	await _wait(0.1)
	_check(_descent.what_to_do() == "Run to the elevator", "and the host says when to run (%s)" % _descent.what_to_do())
	await _come_back()


func test_a_guest_goes_where_the_host_goes() -> void:
	await _go_below(false)
	_check(_descent.phase == Phase.RIDE and _descent.number == 0, "nothing begins without the host")
	_tell_word(Phase.RIDE)
	await _wait(0.1)
	_check(_descent.number == 1 and _descent.elevator.is_riding(), "down")
	var same := FloorPlan.of(SEED, 1, 2, Lair.CROWD[MatchRules.Opponent.HARD])
	_check(_descent.plan._heights == same._heights and _descent.plan.monsters.size() == same.monsters.size(), "to the same floor")
	await _arrive()
	_check(not _descent.lair.decides and _descent.lair.left() == same.monsters.size(), "with the same monsters")
	_tell_word(Phase.CLEAR, 1, false, 33.0)
	await _wait(0.1)
	_check(_descent.phase == Phase.CLEAR and _descent.time > 32.9, "the host says when it is clear")
	await _wait(Descent.WAITS + 0.3)
	_check(_descent.number == 1, "and when it goes on")
	_tell_word(Phase.RIDE, 2)
	await _wait(0.1)
	_check(_descent.number == 2, "to the next one")
	_tell_word(Phase.RIDE, FloorPlan.FLOORS + 1)
	await _wait(0.1)
	await _arrive()
	_tell_word(Phase.CLEAR, FloorPlan.FLOORS + 1)
	await _wait(0.1)
	_check(_descent.awakening != null, "and what comes after the Giant comes for everybody")
	_tell_word(Phase.OVER, FloorPlan.FLOORS + 1, true)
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


func test_a_shot_out_of_the_closing_gate_hurts_nobody_on_the_next_floor() -> void:
	await _go_below(false)
	_tell_word(Phase.RIDE)
	await _wait(0.1)
	await _arrive()
	_tell_word(Phase.RIDE, 2)
	await _wait(0.1)
	_check(_descent.number == 2 and _descent.lair.plan.number == 1, "the old floor is still there while the gate shuts")
	var hit := Hit.new()
	hit.shooter = _player
	_descent.lair.wounded.emit(_descent.lair.monsters[0], hit)
	_descent.lair.burst.emit(1, _player, Vector3.ZERO)
	await _wait(0.1)
	var told := _told(_say.BELOW_BY)
	_check(told.size() == 2 and told.all(func(message: Array) -> bool: return message[3] == 1), "the host hears where that was (%s)" % [told])
	var last_one := _descent.lair.monsters[3]
	_tell_below(Tell.SLAIN, [3, _there, RIFLE, Vector3.ZERO, Vector3.ZERO, false], 1)
	_tell_below(Tell.SLAIN, [2, _there, RIFLE, Vector3.ZERO, Vector3.ZERO, false], 2)
	await _wait(0.1)
	_check(last_one.down and not _descent.lair.monsters[2].down, "whoever gets somebody up there still gets them")
	await _arrive()
	_check(_descent.lair.monsters.has(3) and not _descent.lair.monsters.has(2), "and down here, only those are missing who fell here")
	_check(_descent.lair.left() == _descent.plan.monsters.size() - 1, "and nobody else")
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
	await _wait_for(func() -> bool: return _player.down, 2.0)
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
	_tell_below(Tell.SO_FAR, [PackedInt32Array([0, 2]), PackedInt32Array([1]), PackedInt32Array(range(-1, 60))], 3)
	await _wait(0.1)
	_check(_descent.number == 3 and _descent.phase == Phase.RIDE, "the elevator takes them there")
	_tell_below(Tell.SLAIN, [1, -1, -1, Vector3.ZERO, Vector3.ZERO, false], 3)
	_tell_errand(1, -1, 3)
	_tell_word(Phase.CLEAR, 3, false, 200.0, 4)
	_tell_below(Tell.RIFT, [6, 5], 3)
	await _wait(0.1)
	await _arrive()
	_check(_descent.errand.chores[1].is_done() and not _descent.errand.chores[0].is_done(), "one thing is done")
	_check(_descent.collapse.fallen == 5 and _descent.plan.is_gone(_descent.plan.escape.route[4]), "%d rooms of the way out are gone" % _descent.collapse.fallen)
	_check(not _descent.plan.is_gone(_descent.plan.escape.route[5]), "and no more than that")
	_check(not _descent.lair.monsters.has(0) and _descent.lair.left() == _descent.plan.monsters.size() - 3, "three are gone already")
	_check(not _descent.built.supplies[1].is_there() and _descent.built.supplies[0].is_there(), "and one box is empty")
	_check(_descent.built.lamps.values().all(func(lamp: DepthLamp) -> bool: return lamp.is_broken and not lamp.glass.is_falling()), "somebody has broken every lamp a while ago")
	_check(_descent.phase == Phase.CLEAR, "it was clear before they got there")
	await _come_back()


func test_nonsense_from_below_does_no_harm() -> void:
	await _go_below(false)
	_tell_word(Phase.RIDE)
	await _wait(0.1)
	await _arrive()
	for what in 14:
		for rest: Array in [[], [1], [NAN, 2, 3], ["a", Vector3.ZERO], [99, 99, 99, Vector3.ZERO, Vector3.ZERO, true], [-1, 0, 0, 77, false, 0.0, 0.0],
				[PackedInt32Array([99]), PackedInt32Array([99]), PackedVector3Array([Vector3.ZERO]), PackedFloat32Array([0.0]), 0.0],
				[PackedInt32Array([1, 1]), PackedInt32Array(), PackedVector3Array(), PackedFloat32Array(), 0.0],
				[PackedInt32Array([2]), PackedInt32Array([0]), PackedVector3Array([Vector3.INF]), PackedFloat32Array([NAN]), 0.0]]:
			_tell_below(what, rest)
			_tell_below(what, rest, 77)
			_tell_done(what, rest)
	_herd = func() -> PackedByteArray: return PackedByteArray([255, 1, 3, 0, 0, 0, 0, 1, 2, 3])
	await _wait(0.2)
	_check(_descent.number == 1 and _descent.phase == Phase.HUNT, "nothing happens")
	await _come_back()
