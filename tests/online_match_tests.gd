extends "res://tests/test_case.gd"
## A real game against a friend. The friend's game is played by hand here, so every
## word that goes back and forth can be checked.

const PretendNet := preload("res://tests/pretend_net.gd")
const TICK := 1.0 / 120.0
const HERE := "203.0.113.1:12662"
const THERE := "203.0.113.2:12662"
const RIFLE := 0
const ROCKET := 2
const RAIL := 3
const GRENADE := 4
const EAGLE := 6
const KARAMBIT := 7

var _online: Variant
var _settings: Variant
var _game: Variant
var _player: Variant
## What the two games can tell each other.
var _say: Dictionary

## The friend's side: the connection, how they look and what they were told.
var _net: PretendNet
var _wire: Wire
var _link: Link
var _look: Snapshot
var _heard: Array[Array] = []
## Every picture they got of the player, and where the player really was then.
var _pictures: Array[Snapshot] = []
var _places := PackedVector3Array()
## Runs every tick, to move them.
var _moves := Callable()
var _ticks := 0


func prepare() -> void:
	_online = tree.root.get_node("Online")
	_settings = tree.root.get_node("Settings")
	_say = load("res://scripts/match/online_match.gd").Say
	_settings.rules.opponent = MatchRules.Opponent.TARGET
	_settings.rules.map = MatchRules.Map.FIGURE_EIGHT
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_player = _game.get_node("Player")
	tree.physics_frame.connect(_tick)
	await _wait(0.2)


func _tick() -> void:
	if _net:
		_net.step(TICK)
	if _link == null:
		return
	_link.step(TICK)
	var packet := _wire.receive()
	while packet:
		_link.hear(packet)
		packet = _wire.receive()
	_look.time += TICK
	if _moves:
		_moves.call()
	_ticks += 1
	if _ticks % 2 == 0:
		_link.send(_look.to_bytes())


## Somebody comes to play, and the match starts if they are ready.
func _meet(as_host := true, rules := {}, away := false) -> void:
	_net = PretendNet.new()
	_net.random.seed = 3
	_net.delay = 0.02
	var here := _net.pc("203.0.113.1")
	here.open(true)
	_wire = _net.pc("203.0.113.2")
	_wire.open(true)
	_link = Link.new(_wire, HERE, 7)
	_link.heard.connect(func(message: Array) -> void: _heard.append(message))
	_link.seen.connect(func(picture: PackedByteArray) -> void:
		_pictures.append(Snapshot.from_bytes(picture))
		_places.append(_player.position))
	_heard.clear()
	_pictures.clear()
	_places.clear()
	_look = Snapshot.new()
	_look.life = 1
	_look.health = 100.0
	_look.position = Vector3(5.0, 0.0, 5.0)
	_look.mode = Mode.GROUND
	_look.away = away
	_moves = Callable()
	_player.guns.current = RIFLE

	_online._wire = here
	_online._meeting = Meeting.new(here, "1", null, [])
	_online._meeting.host()
	_online.is_host = as_host
	_online._on_met(THERE, 7)
	if not as_host:
		_link.tell([_say.RULES, rules])
		_link.tell([_say.START, 1])
	await _wait(0.3)


## Leaves the match, as you would in the menu.
func _part() -> void:
	_online.stop()
	_link = null
	await _physics_ticks(2)


## What this game said about something.
func _told(what: int) -> Array:
	return _heard.filter(func(message: Array) -> bool: return message[0] == what)


## Puts the player there, facing that way, ready to go.
func _stand(at: Vector3, yaw := 0.0) -> void:
	var spot := Marker3D.new()
	stage.add_child(spot)
	spot.position = at
	spot.rotation.y = yaw
	_player.held_left = 0.0
	_player.appear_at(spot)
	spot.free()


## Puts the friend there.
func _put(at: Vector3) -> void:
	_look.position = at
	_look.life += 1
	await _wait(0.15)


## The names in one line of the kill feed.
func _feed_says(line: Node) -> Array:
	return line.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)


func _press(action: String, seconds: float) -> void:
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)


# --- Starting and ending --------------------------------------------------


func test_a_match_starts_once_nobody_has_the_menu_open() -> void:
	await _meet()
	_check(_told(_say.RULES).size() == 1, "the friend gets to know the rules")
	_check(_told(_say.START).size() == 1 and not _game.is_over(), "and the match starts")
	await _part()

	await _meet(true, {}, true)
	_check(_told(_say.START).is_empty() and _game.is_over(), "but not while they are in the menu")
	_look.away = false
	_player.hands_off = true
	await _wait(0.3)
	_check(_told(_say.START).is_empty(), "or you are")
	_player.hands_off = false
	await _wait(0.2)
	_check(_told(_say.START) == [[_say.START, 1]], "only after that")
	await _part()


func test_nobody_moves_for_the_first_moment() -> void:
	await _meet()
	var start: Vector3 = _player.position
	Input.action_press("move_forward")
	Input.action_press("fire")
	await _wait(_game.GET_READY - 0.6)
	_near(_player.position.distance_to(start), 0.0, 0.1, "steps taken while waiting")
	_check(_told(_say.SHOT).is_empty(), "no shots either")
	await _wait(1.0)
	_check(_player.position.distance_to(start) > 1.0, "then you can run")
	_check(not _told(_say.SHOT).is_empty(), "and shoot")
	Input.action_release("move_forward")
	Input.action_release("fire")
	await _part()


func test_a_guest_plays_by_the_hosts_rules_and_gets_their_own_back() -> void:
	_settings.change(_settings.tuning, &"run_speed", 7.0)
	_settings.change(_settings.rules, &"kills_to_win", 5)
	var theirs := {match = {kills_to_win = 3, map = MatchRules.Map.PLAYGROUND},
			movement = {gravity = 20.0, jump_height = "high", soft_cap = 1e9}, rifle = {damage = 12.0}, shotgun = 4,
			karambit = {heavy_damage = 50.0}, loadout = {guns = PackedStringArray(["Shotgun", "Rifle", "Plasma gun"])}}
	await _meet(false, theirs)
	_check(_settings.rules.kills_to_win == 3 and _settings.tuning.gravity == 20.0, "the host's values count")
	_check(_settings.guns[RIFLE].damage == 12.0 and _settings.guns[KARAMBIT].heavy_damage == 50.0, "also for the guns")
	_check(_settings.loadout.guns[0] == "Rifle", "but nobody else chooses which ones you carry")
	_check(_settings.tuning.run_speed == MoveTuning.new().run_speed, "whatever they did not change is as always")
	_check(_settings.tuning.jump_height == MoveTuning.new().jump_height
			and _settings.tuning.soft_cap == MoveTuning.new().soft_cap, "nonsense is left out")
	_check(_game.arena.scene_file_path.contains("playground"), "you play on their map")
	_near(_player.position.x, _game.arena.get_node("SpawnB").global_position.x, 0.1, "and start on the other side")
	_check(_settings.is_borrowed(_settings.tuning) and not _settings.is_borrowed(_settings.options), "only these are taken")

	_settings.save()
	var saved := ConfigFile.new()
	saved.load(_settings.path)
	_check(saved.get_value("movement", "run_speed", 0.0) == 7.0 and not saved.has_section_key("movement", "gravity"),
			"your own values are the ones that are kept")
	await _part()
	_check(_settings.tuning.run_speed == 7.0 and _settings.rules.kills_to_win == 5, "and they come back")
	_check(_settings.tuning.gravity == MoveTuning.new().gravity, "without the friend's")
	_check(_game.arena.scene_file_path.contains("figure_eight"), "with your map")
	_settings.reset(_settings.tuning)
	_settings.reset(_settings.rules)
	_settings.rules.opponent = MatchRules.Opponent.TARGET


func test_the_friend_hears_about_new_rules_in_the_middle() -> void:
	await _meet()
	_heard.clear()
	for value in 20:
		_settings.change(_settings.rules, &"kills_to_win", value + 1)
		await _physics_ticks(2)
	await _wait(0.3)
	var rules := _told(_say.RULES)
	_check(rules.size() in range(1, 5), "a slider sends the rules %d times" % rules.size())
	_check(rules[-1][1].match.kills_to_win == 20, "the last one is right")
	_settings.change(_settings.rules, &"map", MatchRules.Map.PLAYGROUND)
	await _wait(0.2)
	_check(_told(_say.RULES)[-1][1].match.map == MatchRules.Map.PLAYGROUND, "so is a new map")
	_check(_told(_say.START) == [[_say.START, 2]], "which starts a new match")
	_settings.reset(_settings.rules)
	_settings.rules.opponent = MatchRules.Opponent.TARGET
	await _part()


func test_the_computer_is_back_when_the_friend_leaves() -> void:
	await _meet()
	_check(_game.opponent is Friend, "a friend is there")
	_link.leave()
	_link = null
	await _wait(0.2)
	_check(_game.opponent is Bot and _game.online == null, "then the computer again")
	_check(not _game.is_over() and _game.your_kills == 0, "in a new match")
	_check(_online.stage == _online.Stage.HOSTING, "and they can come back")
	await _part()


# --- What you see of them -------------------------------------------------


func test_a_friend_moves_smoothly_over_a_bad_connection() -> void:
	await _meet()
	_net.delay = 0.04
	_net.jitter = 0.03
	_net.loss = 0.1
	# Round and round, at 10 m/s.
	_moves = func() -> void:
		var angle := _look.time * 2.0
		_look.position = Vector3(cos(angle), 0.0, sin(angle)) * 5.0
		_look.velocity = Vector3(-sin(angle), 0.0, cos(angle)) * 10.0
		_look.yaw = wrapf(-angle, -PI, PI)
	await _wait(1.5)
	var friend: Friend = _game.opponent
	var before := friend.position
	var least := INF
	var most := 0.0
	var behind := 0.0
	var turned := 0.0
	var yaw := friend.yaw
	for i in 600:
		await _physics_ticks(1)
		var speed := friend.position.distance_to(before) / TICK
		before = friend.position
		least = minf(least, speed)
		most = maxf(most, speed)
		behind = maxf(behind, friend.position.angle_to(_look.position) / 2.0)
		turned = maxf(turned, absf(angle_difference(yaw, friend.yaw)))
		yaw = friend.yaw
	_check(least > 5.0 and most < 15.0, "they run at %.1f to %.1f m/s, really 10" % [least, most])
	_between(behind, 0.04, 0.12, "seconds behind")
	_check(turned < deg_to_rad(5.0), "turning is smooth, too: %.1f degrees at once" % rad_to_deg(turned))
	await _part()


func test_the_friend_sees_everything_you_do() -> void:
	await _meet()
	_net.delay = 0.0
	await _wait(_game.GET_READY)
	_pictures.clear()
	_places.clear()
	var random := RandomNumberGenerator.new()
	random.seed = 6
	var modes := {}
	for i in 300:
		for action: String in ["move_forward", "move_left", "move_right", "jump", "slide", "latch"]:
			if random.randf() < 0.2:
				if Input.is_action_pressed(action):
					Input.action_release(action)
				else:
					Input.action_press(action)
		_player.yaw += random.randfn(0.0, 0.3)
		modes[_player.state.mode] = true
		await _physics_ticks(12)
	for action: String in ["move_forward", "move_left", "move_right", "jump", "slide", "latch"]:
		Input.action_release(action)
	_check(modes.size() == Mode.size(), "in %d of %d ways to move" % [modes.size(), Mode.size()])
	_check(_pictures.size() > 1700, "they got %d pictures" % _pictures.size())
	var broken := _pictures.count(null)
	_check(broken == 0, "%d of them could not be read" % broken)
	var furthest := 0.0
	for i in _pictures.size():
		if _pictures[i]:
			furthest = maxf(furthest, _pictures[i].position.distance_to(_places[i]))
	_check(furthest < 0.5, "you were at most %.2f m from where they saw you" % furthest)
	await _part()


func test_a_friend_who_starts_a_new_life_does_not_fly_there() -> void:
	await _meet()
	await _put(Vector3(-10, 0, 0))
	var friend: Friend = _game.opponent
	var spawns: Array[int] = [0]
	friend.spawned.connect(func() -> void: spawns[0] += 1)
	_look.position = Vector3(10, 0, 0)
	_look.life += 1
	var between := 0
	for i in 30:
		await _physics_ticks(1)
		between += 1 if absf(friend.position.x) < 9.9 else 0
	_check(between == 0 and friend.position.x > 9.9, "they are there at once")
	_check(spawns[0] == 1, "once")
	await _part()


func test_what_a_friend_does_shows_here() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3(0, 0, 0))
	var friend: Friend = _game.opponent
	var events: Array[int] = []
	friend.happened.connect(func(event: int, _amount: float) -> void: events.append(event))
	var shots: Array[Gun] = []
	friend.fired.connect(func(gun: Gun) -> void: shots.append(gun))
	var health: float = _player.health
	_link.tell([_say.MOVE, Event.SLIDE, 2.0])
	_link.tell([_say.SHOT, RIFLE, 4, Vector3(0, 1.6, 0), Vector3.BACK, false, 0.0])
	await _wait(0.1)
	_check(events.size() == 1 and events[0] == Event.SLIDE, "a slide")
	_link.tell([_say.MOVE, Event.DIVE, 20.0])
	_link.tell([_say.MOVE, Event.LAND, 24.0])
	await _wait(0.1)
	_check(events.size() == 3 and events[1] == Event.DIVE and events[2] == Event.LAND, "a dash down and its landing")
	_check(shots.size() == 1 and shots[0] is Rifle, "a shot")
	_check(_player.health == health, "which only hurts if their game says so")
	_look.gun = ROCKET
	_look.low = true
	_look.mode = Mode.SLIDE
	await _wait(0.1)
	_check(friend.gun() is RocketLauncher and friend.state.low, "the gun they hold and how they stand")
	await _part()


func test_you_see_a_friend_load() -> void:
	await _meet()
	await _put(Vector3(0, 0, 0))
	_look.gun = EAGLE
	await _wait(0.1)
	var friend: Friend = _game.opponent
	_link.tell([_say.SHOT, EAGLE, 1, Vector3(0, 1.6, 0), Vector3.BACK, false, 0.0])
	await _wait(0.1)
	_check(friend.guns.cooldown(friend.gun()) > 0.3, "their gun has to rest after a shot")
	_link.tell([_say.LOAD, EAGLE, 0, true])
	await _wait(0.5)
	_check(friend.guns.is_loading and friend.guns.loaded[EAGLE] == 0, "they load")
	_near(friend.guns.loading(friend.gun()) * friend.gun().reload_time, 0.5, 0.15, "s into it")
	_link.tell([_say.LOAD, EAGLE, 7, false])
	await _wait(0.1)
	_check(not friend.guns.is_loading and friend.guns.loaded[EAGLE] == 7, "until it is full")

	await _press("gun_1", 0.1)
	await _wait(0.4)
	_heard.clear()
	_player.guns.loaded[_player.guns.current] = 0
	await _wait(0.1)
	var told := _told(_say.LOAD)
	_check(told.size() == 1 and told[0][3], "and they see you load")
	await _part()


func test_their_rockets_go_off_where_their_game_says() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3.ZERO)
	var health: float = _player.health
	for gun: int in [ROCKET, GRENADE]:
		_link.tell([_say.SHOT, gun, gun, Vector3(0, 1.6, 0), Vector3.BACK, false, 0.0])
		await _wait(0.1)
		var shots := tree.get_nodes_in_group(Projectile.GROUP)
		_check(shots.size() == 1, "it flies here, too")
		await _wait(_settings.guns[gun].fuse + 1.5)
		_check(tree.get_nodes_in_group(Projectile.GROUP).size() == 1, "it waits at the end of its way")
		_check(_player.health == health, "without hurting you on the way")
		_link.tell([_say.BURST, gun, Vector3(0, 1, 7)])
		await _wait(0.1)
		_check(tree.get_nodes_in_group(Projectile.GROUP).is_empty(), "until it goes off")
		_check(_player.health == health, "and the damage comes from their game")
	await _part()


func test_the_karambit_moves_the_same_in_both_games() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3.ZERO)
	var friend: Friend = _game.opponent
	var seen: Array[String] = []
	friend.wound_up.connect(func() -> void: seen.append("wind up"))
	friend.twirled.connect(func() -> void: seen.append("twirl"))
	friend.fired.connect(func(_gun: Gun) -> void: seen.append("strike" if friend.guns.is_heavy else "slash"))
	_look.gun = KARAMBIT
	await _wait(0.2)
	_link.tell([_say.KNIFE, false])
	_link.tell([_say.SHOT, KARAMBIT, 1, Vector3(0, 1.6, 0), Vector3.BACK, false, 0.0])
	_link.tell([_say.KNIFE, true])
	_link.tell([_say.SHOT, KARAMBIT, 2, Vector3(0, 1.6, 0), Vector3.BACK, true, 0.0])
	await _wait(0.1)
	_check(friend.gun() is Karambit, "they hold it")
	_check(seen == ["twirl", "slash", "wind up", "strike"], "you see how they use it (%s)" % ", ".join(seen))

	_player.guns.current = KARAMBIT
	await _press("reload", 0.05)
	await _press("fire", 0.05)
	await _wait(1.0)
	await _press("zoom", 0.05)
	await _wait(0.5)
	_check(_told(_say.KNIFE) == [[_say.KNIFE, false], [_say.KNIFE, true]], "they get to know that you spin it and that you wind up")
	var strikes := _told(_say.SHOT)
	_check(strikes.size() == 2 and not strikes[0][5] and strikes[1][5], "and which strike is the heavy one")
	await _part()


func test_new_guns_come_with_the_next_life() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	var before: Array = _player.carried.duplicate()
	_settings.change(_settings.loadout, &"guns", PackedStringArray(["Plasma gun", "Shotgun", "Rifle"]))
	await _wait(0.1)
	_check(_player.carried == before, "nobody swaps their guns in the middle of a fight")
	_stand(Vector3(0, 0, 8))
	_check(_player.carried == [5, 1, 0, KARAMBIT], "the next life has them (%s)" % [_player.carried])
	_settings.reset(_settings.loadout)
	await _part()


# --- Hitting each other ---------------------------------------------------


func test_you_decide_what_you_hit_and_they_decide_when_they_die() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3(0, 0, 0))
	var killed: Array[Hit] = []
	_player.killed.connect(func(_who: Fighter, hit: Hit) -> void: killed.append(hit))
	await _press("fire", 0.05)
	await _wait(0.1)
	var hits := _told(_say.HIT)
	_check(hits.size() == 1 and _told(_say.SHOT).size() == 1, "one shot, one hit")
	var rifle: Rifle = _settings.guns[RIFLE]
	_check(hits[0].slice(1, 6) == [_look.life, RIFLE, rifle.damage * rifle.head_bonus, true, false], "right in the head")
	_check(not _game.opponent.down and _game.your_kills == 0, "they live until they say otherwise")

	_link.tell([_say.DEATH, 1, _look.life, false, RIFLE, Vector3.ZERO, Vector3.ZERO, true, false])
	await _wait(0.1)
	_check(_game.opponent.down and killed.size() == 1, "now it was a kill")
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	_check(feed.lines.size() == 1 and _feed_says(feed.lines[0]) == ["You", "Friend"], "which the feed shows")
	_check(killed[0].is_special, "as a head shot")
	_check(_game.your_kills == 1, "which counts")
	_check(_told(_say.SCORE) == [[_say.SCORE, 1, 0, 0, 0, 1, 0, false]], "and they get to know the score")
	_look.life += 1
	await _wait(0.1)
	_check(not _game.opponent.down, "then they are back")
	_link.tell([_say.DEATH, 1, _look.life, true, ROCKET, Vector3.ZERO, Vector3.ZERO, false, false])
	await _wait(0.1)
	_check(_game.your_kills == 2 and killed.size() == 1, "blowing themselves up counts, too, but was not your kill")
	await _part()


func test_a_shot_without_the_scope_is_told_as_one() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	for zoomed: bool in [false, true]:
		_heard.clear()
		await _put(Vector3.ZERO)
		_player.guns.current = RAIL
		_player.guns.fire_wait[RAIL] = 0.0
		if zoomed:
			Input.action_press("zoom")
			await _wait(0.5)
		await _press("fire", 0.05)
		await _wait(0.1)
		Input.action_release("zoom")
		var hits := _told(_say.HIT)
		_check(hits.size() == 1 and hits[0][5] == not zoomed, "your game says so when zoomed is %s (%s)" % [zoomed, hits])
	_link.tell([_say.DEATH, 1, _look.life, false, RAIL, Vector3.ZERO, Vector3.ZERO, false, true])
	await _wait(0.1)
	_check(_feed_says(feed.lines[-1]) == ["You", "No scope", "Friend"], "and theirs tells it back")

	_heard.clear()
	_link.tell([_say.HIT, _player.life, RAIL, 200.0, false, true, Vector3.ZERO, Vector3.ZERO])
	await _wait(0.1)
	_check(_told(_say.DEATH)[0][8] == true, "the same when they get you")
	_check(_feed_says(feed.lines[-1]) == ["Friend", "No scope", "You"], "so both see it")
	await _part()


func test_the_host_counts_for_both() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3(0, 0, 0))
	await _press("fire", 0.05)
	await _wait(0.1)
	_check(_told(_say.HIT).size() == 1, "you hurt them")
	_link.tell([_say.DEATH, 1, _look.life, true, ROCKET, Vector3.ZERO, Vector3.ZERO, false, false])
	await _wait(0.1)
	_check(_told(_say.SCORE)[-1] == [_say.SCORE, 0, 0, 1, 0, 1, 0, false], "then they blow themselves up: your assist")

	_link.tell([_say.HIT, _player.life, RIFLE, 8.0, false, false, Vector3.ZERO, Vector3.ZERO])
	await _wait(0.05)
	var own := Hit.new()
	own.amount = 10000.0
	own.shooter = _player
	own.gun = _settings.guns[ROCKET]
	_player.take(own)
	await _wait(0.1)
	_check(_told(_say.SCORE)[-1] == [_say.SCORE, 0, 1, 1, 0, 1, 1, false], "and the other way around")
	await _part()


func test_a_heavy_stab_from_behind_always_kills_them() -> void:
	await _meet()
	var knife: Karambit = _settings.guns[KARAMBIT]
	for behind: bool in [true, false]:
		_heard.clear()
		_look.yaw = 0.0 if behind else PI
		await _put(Vector3.ZERO)
		_stand(Vector3(0, 0, 1.6))
		_player.guns.current = KARAMBIT
		await _press("zoom", 0.05)
		await _wait(0.4)
		var hits := _told(_say.HIT)
		var amount := Karambit.DEADLY if behind else knife.heavy_damage
		_check(hits.size() == 1 and hits[0].slice(1, 5) == [_look.life, KARAMBIT, amount, behind],
				"%s: %s" % ["from behind" if behind else "from the front", hits])
	await _part()


func test_your_rockets_burst_in_both_games() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3(0, 0, 0))
	_player.guns.current = ROCKET
	await _press("fire", 0.05)
	await _wait(0.5)
	var shots := _told(_say.SHOT)
	var bursts := _told(_say.BURST)
	_check(shots.size() == 1 and bursts.size() == 1 and shots[0][2] == bursts[0][1], "the same shot")
	_check(bursts[0][2].distance_to(Vector3(0, 1.5, 0.5)) < 1.0, "it burst on them, at %s" % bursts[0][2])
	_check(_told(_say.HIT).size() == 1 and _told(_say.HIT)[0][3] == _settings.guns[ROCKET].damage, "with full damage")
	await _part()


func test_their_hits_hurt_but_not_after_you_died() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3.ZERO)
	var health: float = _player.health
	_link.tell([_say.HIT, _player.life, RIFLE, 8.0, false, false, Vector3.BACK * 3.0, Vector3.ZERO])
	await _wait(0.05)
	_near(_player.health, health - 8.0, 0.01, "health after a hit")
	_link.tell([_say.HIT, _player.life - 1, RIFLE, 8.0, false, false, Vector3.ZERO, Vector3.ZERO])
	await _wait(0.05)
	_near(_player.health, health - 8.0, 0.01, "health after a hit on somebody who is long gone")

	var life: int = _player.life
	_link.tell([_say.HIT, life, ROCKET, 200.0, false, false, Vector3.UP * 9.0, Vector3.ZERO])
	await _wait(0.1)
	_check(_player.down and _game.their_kills == 1, "a deadly one gives them the point")
	var deaths := _told(_say.DEATH)
	_check(deaths.size() == 1 and deaths[0].slice(1, 5) == [1, life, false, ROCKET], "and they get to know")
	_check(deaths[0].slice(7) == [false, false], "also that it was nothing special")
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	_check(_feed_says(feed.lines[-1]) == ["Friend", "You"], "the feed shows who got you")
	await _part()


func test_what_happened_in_the_last_match_does_not_count() -> void:
	await _meet()
	await _press("respawn", 0.03)
	_link.tell([_say.DEATH, 1, _look.life, false, RIFLE, Vector3.ZERO, Vector3.ZERO, false, false])
	await _wait(0.2)
	_check(_told(_say.START).size() == 2, "a new match")
	_check(_game.your_kills == 0 and not _game.opponent.down, "starts at zero")
	await _part()


func test_each_game_tells_how_well_its_own_player_aims() -> void:
	await _meet()
	_stand(Vector3(0, 0.05, 0))
	_player._trigger.aim = Vector3.UP
	_player._on_fired(_settings.guns[RIFLE], 1)
	await _wait(0.3)
	_check(_told(_say.ACCURACY)[-1] == [_say.ACCURACY, 1, 1, 0], "one shot, no hit: %s" % [_told(_say.ACCURACY)])
	_link.tell([_say.SHOT, RIFLE, 4, Vector3(0, 1.6, 0), Vector3.UP, false])
	_link.tell([_say.ACCURACY, 1, 8, 6])
	_link.tell([_say.ACCURACY, 0, 99, 99])
	await _wait(0.1)
	_check(_game.theirs.accuracy() == "75 %" and _game.yours.accuracy() == "0 %", "they know best themselves (%s)" % _game.theirs.accuracy())
	await _press("respawn", 0.03)
	_check(_game.theirs.accuracy() == "-", "and it starts over with a new match")
	await _wait(0.3)
	_check(_told(_say.ACCURACY)[-1] == [_say.ACCURACY, 2, 0, 0], "there too")
	await _part()


func test_a_guest_sees_the_hosts_score() -> void:
	await _meet(false)
	_check(not _game.is_over(), "the match is on")
	await _press("respawn", 0.03)
	_check(_told(_say.START).is_empty(), "only a host can start another")
	_link.tell([_say.DEATH, 1, _look.life, false, RIFLE, Vector3.ZERO, Vector3.ZERO, false, false])
	await _wait(0.1)
	_check(_game.your_kills == 0, "a guest does not count")
	_link.tell([_say.SCORE, 1, 1, 0, 1, 2, 1, false])
	await _wait(0.1)
	_check(_game.your_kills == 1 and _game.their_kills == 2, "but is told")
	_check(_game.yours.counts() == [1, 2, 1] and _game.theirs.counts() == [1, 1, 0], "all of it, from their own side")
	Input.action_press("scores")
	await _wait(0.1)
	var board: Control = _game.get_node("Hud").get_node("%Board")
	var words := board.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	_check(board.visible and "Friend" in words and "%d ms" % roundi(_online.link.ping * 1000.0) in words,
			"the board knows who they are and the ping (%s)" % [words])
	Input.action_release("scores")
	_link.tell([_say.SCORE, 2, 10, 0, 10, 2, 0, true])
	await _wait(0.1)
	_check(_game.is_over() and _game.your_kills == 10, "also when it is over")
	await _wait(_game.LAST_LOOK + 1.0)
	_check(_game.is_over(), "and waits for the host")
	_link.tell([_say.START, 2])
	await _wait(0.1)
	_check(not _game.is_over() and _game.your_kills == 0, "who starts the next one")
	await _part()


func test_health_packs_are_gone_in_both_games() -> void:
	await _meet()
	var packs := tree.get_nodes_in_group(HealthPack.GROUP)
	_link.tell([_say.PACK, 1])
	await _wait(0.1)
	_check(packs[1].wait_left > packs[1].back_after - 0.5 and packs[0].wait_left == 0.0, "theirs")
	_stand(packs[0].global_position)
	_player.health = 40.0
	await _wait(0.1)
	_check(_told(_say.PACK) == [[_say.PACK, 0]] and _player.health > 40.0, "and yours")
	await _put(packs[2].global_position)
	_check(packs[2].wait_left == 0.0, "but a friend only takes one if their game says so")
	await _part()


func test_a_friend_who_camps_is_given_away_and_so_are_you() -> void:
	await _meet(true)
	_settings.rules.reveal_after = 1.0
	_stand(_player.position)
	_look.velocity = Vector3(20, 0, 0)
	await _wait(0.5)
	var friend: Friend = _game.opponent
	var mark: Label = _game.get_node("Hud/Screen/Reveal/Distance")
	_check(not friend.is_revealed and not mark.visible, "nothing shows at first")
	await _wait(1.0)
	_check(_player.is_revealed and _pictures[-1].revealed, "after a second in one spot their game hears where you are")
	_check(not friend.is_revealed, "which says nothing about them")
	_look.velocity = Vector3.ZERO
	await _wait(1.5)
	_check(not friend.is_revealed, "about themselves, only their own game knows")
	_look.revealed = true
	await _wait(0.3)
	_check(friend.is_revealed and mark.visible, "and once it says so, you see them")
	_link.tell([_say.DEATH, 1, _look.life, true, ROCKET, Vector3.ZERO, Vector3.ZERO, false, false])
	await _wait(0.1)
	_check(not mark.visible, "but not after they died")
	_look.revealed = false
	await _put(Vector3(-5.0, 0.0, 5.0))
	_check(not friend.is_revealed and not mark.visible, "nor in their next life")
	_player.state.velocity = Vector3(20, 0, 0)
	await _wait(0.1)
	_check(not _player.is_revealed and not _pictures[-1].revealed, "and once you move on, they no longer see you")
	_look.revealed = true
	await _wait(0.3)
	_check(mark.visible, "they camp again")
	_settings.reset(_settings.rules)
	_settings.rules.opponent = MatchRules.Opponent.TARGET
	await _part()
	_check(_game.opponent != friend and not mark.visible, "and leave: the one who comes instead has no mark")


func test_nonsense_does_no_harm() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	var random := RandomNumberGenerator.new()
	random.seed = 9
	var parts := [0, 1, -1, 5, 1 << 40, 0.5, INF, NAN, true, "text", null, Vector3.ZERO, Vector3(NAN, 0, 0), {}, [], {1: 2},
			PackedByteArray([1, 2, 3])]
	for i in 3000:
		var message := [random.randi_range(-1, _say.size())]
		for j in random.randi_range(0, 7):
			message.append(parts[random.randi() % parts.size()])
		_link.tell(message)
	for what: int in _say.values():
		_link.tell([what])
	await _wait(2.0)
	for i in 200:
		var bytes := _look.to_bytes()
		bytes.encode_u32(random.randi_range(0, bytes.size() - 4), random.randi())
		_link.send(bytes if i % 3 else bytes.slice(0, random.randi_range(0, bytes.size())))
		await _physics_ticks(1)
	_check(_player.position.is_finite() and _game.opponent.position.is_finite(), "everybody is still somewhere")
	await _part()
