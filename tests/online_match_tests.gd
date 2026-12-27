extends "res://tests/test_case.gd"
## A real game against one friend. The friend's game is played by hand here, so every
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
const KATANA := 8
const BUTTERFLY := 9
const BAT := 11
const REVOLVER := 10
enum { GRAPPLE, SHOCKWAVE, BLINK, REWIND, BARRIER, SWAP, CLOAK, OVERDRIVE, SLIPSTREAM }
enum { DOUBLE_DASH, LONG_BREATH, FEATHERWEIGHT, THICK_SKIN }

var _online: Variant
var _settings: Variant
var _game: Variant
var _player: Variant
## What the two games can tell each other.
var _say: Dictionary

## Where you sit and where they do.
var _here := 0
var _there := 1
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
		_link.send(PackedByteArray([_there]) + _look.to_bytes())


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
	_link.clock = _net.now
	_link.heard.connect(func(message: Array) -> void: _heard.append(message))
	_link.seen.connect(func(bundle: PackedByteArray) -> void:
		_check(bundle.size() == Snapshot.SIZE + 1 and bundle[0] == _here, "a picture of nobody but you")
		_pictures.append(Snapshot.from_bytes(bundle.slice(1)))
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
	_here = 0 if as_host else 1
	_there = 1 - _here
	_online._on_met(THERE, 7, 1234)
	# Tests run faster than a real clock, and a ping measured with one would be far too short.
	for link: Link in _online.links.values():
		link.clock = _net.now
	if not as_host:
		_link.tell([_say.RULES, rules])
		_link.tell([_say.SEAT, _here, 0])
		_link.tell([_say.HERE, _there, true, ""])
		_link.tell([_say.START, 1, _place_of("SpawnB"), _game.GET_READY])
	await _wait(0.3)


## Leaves the match, as you would in the menu.
func _part() -> void:
	_online.stop()
	_link = null
	# Whoever died in one test does not count in the next.
	_game.get_node("Hud/Screen/KillFeed").clear()
	await _physics_ticks(2)


## What this game said about something.
func _told(what: int) -> Array:
	return _heard.filter(func(message: Array) -> bool: return message[0] == what)


## What comes with the last word about the score: the two of you, and whether it is over.
func _told_score() -> Array:
	var last: Array = _told(_say.SCORE)[-1]
	return [Array(last[1].slice(0, 4)), Array(last[1].slice(4, 8)), last[2]]


## The host's word about the score, with your side first.
func _tell_score(yours: Array, theirs: Array, is_the_end := false) -> void:
	var counts := PackedInt32Array()
	counts.resize(Seat.MOST * Tally.COUNTED)
	for i in Tally.COUNTED:
		counts[_here * Tally.COUNTED + i] = yours[i]
		counts[_there * Tally.COUNTED + i] = theirs[i]
	_link.tell([_say.SCORE, counts, is_the_end])


func _tell_hit(life: int, gun: int, amount: float, is_special := false, is_unscoped := false, push := Vector3.ZERO,
		clocks := Vector2.ZERO) -> void:
	_link.tell([_say.HIT, _there, _here, life, gun, amount, is_special, is_unscoped, push, Vector3.ZERO, clocks])


## They died, of your shot or of their own, or in a deadly place.
func _tell_death(killer: int, gun: int, is_special := false, is_unscoped := false, place := 0, push := Vector3.ZERO) -> void:
	_link.tell([_say.DEATH, _there, 1, _look.life, killer, gun, push, Vector3.ZERO, is_special, is_unscoped, place,
			Vector2.ZERO])


## How messages name an ability that hit or killed somebody.
func _by(ability: int) -> int:
	return -2 - ability


## Puts one colour all over the figure.
func _paint(paintwork: Paintwork, color: Color) -> void:
	Painter.new(PaintSheet.of(Paintwork.FIGURE), paintwork.painting_for(Paintwork.FIGURE)).fill_all(color)
	paintwork.changed.emit()


## All that they got of your paint so far, put together again.
func _told_paint() -> Array:
	var whole := []
	var post := PaintPost.new()
	post.arrived.connect(func(_seat: int, paint: PackedByteArray) -> void: whole.append(paint))
	for message: Array in _told(_say.PAINT):
		post.take.callv(message.slice(1))
	return whole


func _tell_paint(paint: PackedByteArray) -> void:
	_link.tell([_say.PAINT, _there, paint.size(), 0, paint])


## The number of a spawn on the map they both play.
func _place_of(title: String) -> int:
	return _game.spawns().find(_game.arena.get_node(title))


func _points(who: Fighter) -> int:
	return _game.tally_of(who).points


func _meet_for_dodgeball(as_host := true) -> void:
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.DODGEBALL)
	_settings.change(_settings.rules, &"map", MatchRules.Map.OCTAGON)
	await _meet(as_host, {} if as_host else _settings.shared_changes())
	# With nothing around them, so the rocket can get there.
	_look.position = Vector3(9, 0, -8)
	_look.gun = BAT
	await _wait(_game.GET_READY)


func _part_from_dodgeball() -> void:
	await _part()
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	_settings.change(_settings.rules, &"map", MatchRules.Map.FIGURE_EIGHT)


## Which match this is, for both.
func _round_of(as_host: bool) -> int:
	return _game.online._round if as_host else 1


func _tell_chase(count: int, by: int, after: int, at: Vector3, velocity: Vector3, age := 0.5) -> void:
	_link.tell([_say.CHASE, _there, _game.online._round, count, by, after, at, velocity, age, by != after, false, 1.0])


## The same for this game, by the seats.
func _course(by: int, after: int, at: Vector3, velocity: Vector3) -> DodgeRocket.Course:
	var course := DodgeRocket.Course.new()
	course.by = _game.fighters[by]
	course.after = _game.fighters[after]
	course.at = at
	course.velocity = velocity
	course.age = 1.0
	course.is_turned = by != after
	return course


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


## Turns the ground there into lava.
func _deadly_place(at: Vector3) -> DeadlyPlace:
	var place := DeadlyPlace.new()
	place.kind = DeadlyPlace.Kind.LAVA
	place.size = Vector3(3, 3, 3)
	_game.arena.add_child(place)
	place.global_position = at + Vector3.UP * 0.5
	return place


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
	_check(_told(_say.START) == [[_say.START, 1, _place_of("SpawnB"), _game.GET_READY]], "only after that")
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
	_check(_told(_say.START) == [[_say.START, 2, _place_of("SpawnB"), _game.GET_READY]], "which starts a new match")
	_settings.reset(_settings.rules)
	_settings.rules.opponent = MatchRules.Opponent.TARGET
	await _part()


func test_the_computer_is_back_when_the_friend_leaves() -> void:
	await _meet()
	_check(_game.rival() is Friend, "a friend is there")
	_link.leave()
	_link = null
	await _wait(0.2)
	_check(_game.rival() is Bot and _game.online == null, "then the computer again")
	_check(not _game.is_over() and _points(_player) == 0, "in a new match")
	_check(_online.stage == _online.Stage.HOSTING, "and they can come back")
	await _part()


# --- What you see of them -------------------------------------------------


func test_your_paint_goes_to_the_friend() -> void:
	_paint(_settings.paintwork, Color.RED)
	await _meet()
	await _wait(0.3)
	_check(_told_paint() == [_settings.paintwork.to_bytes()], "they have all of it")
	var menu: Variant = _game.get_node("Menu")
	menu._set_open(true)
	_paint(_settings.paintwork, Color.BLUE)
	await _wait(0.5)
	_check(_told_paint().size() == 1, "nothing goes out while you still paint")
	menu._set_open(false)
	await _wait(0.5)
	_check(_told_paint().size() == 2 and _told_paint()[1] == _settings.paintwork.to_bytes(), "but as soon as you play on")
	_settings.paintwork.paintings.clear()
	_settings.paintwork.changed.emit()
	await _wait(0.5)
	_check(_told_paint().size() == 3 and _told_paint()[2].is_empty(), "and they hear that it is gone")
	await _part()


func test_you_see_the_friends_paint() -> void:
	var theirs := Paintwork.new()
	_paint(theirs, Color.GREEN)
	for as_host: bool in [true, false]:
		await _meet(as_host)
		_check(_game.rival().paintwork.is_blank(), "they come in plain colours")
		_tell_paint(theirs.to_bytes())
		await _wait(0.3)
		_check(_game.rival().paintwork.to_values() == theirs.to_values(), "and then you see it")
		_tell_paint("no paint at all".to_ascii_buffer())
		await _wait(0.3)
		_check(_game.rival().paintwork.to_values() == theirs.to_values(), "nonsense changes nothing")
		_settings.change(_settings.options, &"paint_of_others", false)
		_check(_game.rival().paintwork.is_blank(), "you do not have to look at it")
		_settings.change(_settings.options, &"paint_of_others", true)
		_check(_game.rival().paintwork.to_values() == theirs.to_values(), "but it is still there")
		_tell_paint(PackedByteArray())
		await _wait(0.3)
		_check(_game.rival().paintwork.is_blank(), "and they can take it off")
		_tell_paint(theirs.to_bytes())
		await _wait(0.3)
		await _part()
		_check(_game.rival().paintwork.is_blank(), "nobody else gets it when they leave")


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
	var friend: Friend = _game.rival()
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
	await _meet_with(GRAPPLE)
	_net.delay = 0.0
	await _wait(_game.GET_READY)
	# This map has no rails of its own, so you begin on this one.
	var rail := ArenaRail.new()
	rail.corners = PackedVector3Array([Vector3(-4, 1.5, -4), Vector3(4, 1.5, -4), Vector3(4, 1.5, 4), Vector3(-4, 1.5, 4)])
	rail.is_loop = true
	rail.position = _player.position
	_game.arena.add_child(rail)
	_player.state.position = rail.place(0.0) + Vector3.UP * 0.2
	_pictures.clear()
	_places.clear()
	var random := RandomNumberGenerator.new()
	random.seed = 6
	var modes := {}
	for i in 300:
		for action: String in ["move_forward", "move_left", "move_right", "jump", "slide", "latch", "ability_1"]:
			if random.randf() < 0.2:
				if Input.is_action_pressed(action):
					Input.action_release(action)
				else:
					Input.action_press(action)
		_player.yaw += random.randfn(0.0, 0.3)
		modes[_player.state.mode] = true
		await _physics_ticks(12)
	for action: String in ["move_forward", "move_left", "move_right", "jump", "slide", "latch", "ability_1"]:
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
	rail.free()
	await _part_without_abilities()


func test_a_friend_who_starts_a_new_life_does_not_fly_there() -> void:
	await _meet()
	await _put(Vector3(-10, 0, 0))
	var friend: Friend = _game.rival()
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
	var friend: Friend = _game.rival()
	var events: Array[int] = []
	friend.happened.connect(func(event: int, _amount: float) -> void: events.append(event))
	var shots: Array[Gun] = []
	friend.fired.connect(func(gun: Gun) -> void: shots.append(gun))
	var health: float = _player.health
	_link.tell([_say.MOVE, _there, Event.SLIDE, 2.0])
	_link.tell([_say.SHOT, _there, RIFLE, 4, Vector3(0, 1.6, 0), Vector3.BACK, false, 0.0, 1])
	await _wait(0.1)
	_check(events.size() == 1 and events[0] == Event.SLIDE, "a slide")
	_link.tell([_say.MOVE, _there, Event.DIVE, 20.0])
	_link.tell([_say.MOVE, _there, Event.LAND, 24.0])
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
	var friend: Friend = _game.rival()
	_link.tell([_say.SHOT, _there, EAGLE, 1, Vector3(0, 1.6, 0), Vector3.BACK, false, 0.0, 1])
	await _wait(0.1)
	_check(friend.guns.cooldown(friend.gun()) > 0.3, "their gun has to rest after a shot")
	_link.tell([_say.LOAD, _there, EAGLE, 0, true])
	await _wait(0.5)
	_check(friend.guns.is_loading and friend.guns.loaded[EAGLE] == 0, "they load")
	_near(friend.guns.loading(friend.gun()) * friend.gun().reload_time, 0.5, 0.15, "s into it")
	_link.tell([_say.LOAD, _there, EAGLE, 7, false])
	await _wait(0.1)
	_check(not friend.guns.is_loading and friend.guns.loaded[EAGLE] == 7, "until it is full")

	await _press("gun_1", 0.1)
	await _wait(0.4)
	_heard.clear()
	_player.guns.loaded[_player.guns.current] = 0
	await _wait(0.1)
	var told := _told(_say.LOAD)
	_check(told.size() == 1 and told[0][1] == _here and told[0][4], "and they see you load")
	await _part()


func test_a_revolver_gets_ready_in_both_games() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3.ZERO)
	var friend: Friend = _game.rival()
	var landed: Array[Gun] = []
	friend.shot_landed.connect(func(gun: Gun, _found: Trace) -> void: landed.append(gun))
	_look.gun = REVOLVER
	_look.charged = 4
	await _wait(0.2)
	_check(friend.gun() is Revolver and friend.guns.charged == 4, "you see how many of theirs are ready (%d)" % friend.guns.charged)
	var lights := func() -> int: return friend.get_node("Body")._gun.find_children("Light*").filter(
			func(light: Node3D) -> bool: return light.visible).size()
	_check(lights.call() == 4, "because as many chambers are lit (%d)" % lights.call())
	_link.tell([_say.SHOT, _there, REVOLVER, 1, Vector3(0, 1.6, 0), Vector3.UP, false, 0.0, 4])
	_look.charged = 0
	await _wait(0.1)
	_check(landed.size() == 4 and friend.guns.charged == 0 and lights.call() == 0, "%d leave, and it is dark" % landed.size())
	_link.tell([_say.SHOT, _there, REVOLVER, 2, Vector3(0, 1.6, 0), Vector3.UP, false, 0.0, 99])
	await _wait(0.1)
	_check(landed.size() == 4 + Revolver.CHAMBERS, "and never more than there is room for")

	_player.guns.current = REVOLVER
	_player.guns.raise_left = 0.0
	_heard.clear()
	var revolver: Revolver = _settings.guns[REVOLVER]
	Input.action_press("fire")
	await _wait(revolver.charge_time * 2.5)
	_check(_pictures[-1].gun == REVOLVER and _pictures[-1].charged == 3, "they see yours (%d)" % _pictures[-1].charged)
	Input.action_release("fire")
	await _wait(0.2)
	var shots := _told(_say.SHOT)
	_check(shots.size() == 1 and shots[0][8] == 3, "and get to know how many leave")
	_player.guns.current = RIFLE
	await _part()


func test_their_rockets_go_off_where_their_game_says() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3.ZERO)
	var health: float = _player.health
	for gun: int in [ROCKET, GRENADE]:
		_link.tell([_say.SHOT, _there, gun, gun, Vector3(0, 1.6, 0), Vector3.BACK, false, 0.0, 1])
		await _wait(0.1)
		var shots := tree.get_nodes_in_group(Projectile.GROUP)
		_check(shots.size() == 1, "it flies here, too")
		await _wait(_settings.guns[gun].fuse + 1.5)
		_check(tree.get_nodes_in_group(Projectile.GROUP).size() == 1, "it waits at the end of its way")
		_check(_player.health == health, "without hurting you on the way")
		_link.tell([_say.BURST, _there, gun, Vector3(0, 1, 7)])
		await _wait(0.1)
		_check(tree.get_nodes_in_group(Projectile.GROUP).is_empty(), "until it goes off")
		_check(_player.health == health, "and the damage comes from their game")
	await _part()


func test_blades_move_the_same_in_both_games() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3.ZERO)
	var friend: Friend = _game.rival()
	var seen: Array[String] = []
	var blade_before: int = _player.carried[-1]
	friend.wound_up.connect(func() -> void: seen.append("wind up"))
	friend.twirled.connect(func() -> void: seen.append("show off"))
	friend.fired.connect(func(_gun: Gun) -> void: seen.append("strike" if friend.guns.is_heavy else "attack"))
	for which: int in [KARAMBIT, KATANA, BUTTERFLY, BAT]:
		var blade: Blade = _settings.guns[which]
		seen.clear()
		_look.gun = which
		await _wait(0.2)
		_link.tell([_say.GESTURE, _there, which, false])
		_link.tell([_say.SHOT, _there, which, 1, Vector3(0, 1.6, 0), Vector3.BACK, false, 0.0, 1])
		_link.tell([_say.GESTURE, _there, which, true])
		_link.tell([_say.SHOT, _there, which, 2, Vector3(0, 1.6, 0), Vector3.BACK, true, 0.0, 1])
		await _wait(0.1)
		_check(friend.gun() == blade, "they hold their %s" % blade.title)
		_check(seen == ["show off", "attack", "wind up", "strike"], "you see how they use it (%s)" % ", ".join(seen))

		_heard.clear()
		_player.carried[-1] = which
		_player.guns.current = which
		await _press("knife", 0.05)
		await _press("fire", 0.05)
		await _wait(1.0)
		await _press("zoom", 0.05)
		await _wait(0.5)
		_check(_told(_say.GESTURE) == [[_say.GESTURE, _here, which, false], [_say.GESTURE, _here, which, true]],
				"they get to know that you show it off and that you wind up")
		var strikes := _told(_say.SHOT)
		_check(strikes.size() == 2 and not strikes[0][6] and strikes[1][6], "and which strike is the heavy one")
		await _wait(1.0)
	_player.carried[-1] = blade_before
	await _part()


func test_both_see_how_a_gun_is_shown_off() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3.ZERO)
	var friend: Friend = _game.rival()
	var seen: Array[String] = []
	friend.wound_up.connect(func() -> void: seen.append("wind up"))
	friend.twirled.connect(func() -> void: seen.append("show off"))
	for which: int in [RIFLE, RAIL]:
		var gun: Gun = _settings.guns[which]
		seen.clear()
		_look.gun = which
		_look.zoomed = 0.0
		await _wait(0.2)
		_link.tell([_say.GESTURE, _there, which, false])
		await _wait(0.3)
		_check(seen == ["show off"] and friend.guns.showing(gun) > 0.1, "you see them show off their %s" % gun.title)
		_link.tell([_say.GESTURE, _there, which, true])
		await _wait(0.1)
		_check(seen == ["show off"], "nobody winds up with a gun")
		_look.zoomed = 1.0
		await _wait(0.2)
		_check(friend.guns.showing(gun) < 0.0, "it is over when they aim")
		_look.zoomed = 0.0
		await _wait(0.2)
		_link.tell([_say.GESTURE, _there, which, false])
		await _wait(gun.trick_time + 0.2)
		_check(seen.size() == 2 and friend.guns.showing(gun) < 0.0, "or when it is done")

		_heard.clear()
		_player.guns.current = which
		await _press("inspect", 0.05)
		await _wait(0.3)
		_check(_told(_say.GESTURE) == [[_say.GESTURE, _here, which, false]], "and they get to know that you show off yours")
		await _wait(gun.trick_time)
	await _part()


# --- Abilities ------------------------------------------------------------


## The two of you play with these. Yours is the first one, and the second does not matter.
func _meet_with(ability: int) -> void:
	_settings.rules.mode = MatchRules.Mode.ABILITIES
	var second := CLOAK if ability != CLOAK else BLINK
	_settings.loadout.abilities = PackedStringArray(
			[_settings.abilities[ability].title, _settings.abilities[second].title])
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3.ZERO)
	_heard.clear()


func _part_without_abilities() -> void:
	await _part()
	_settings.rules.mode = MatchRules.Mode.GUNS
	_settings.reset(_settings.loadout)


func _walls() -> Array:
	return tree.get_nodes_in_group(&"raised_walls")


func test_a_friend_hears_of_your_abilities_and_when_they_are_over() -> void:
	await _meet_with(BARRIER)
	_check(_player.carried.size() == 2 and _player.equipped == [BARRIER, CLOAK], "one gun, a blade and two abilities")
	_player.pitch = deg_to_rad(-20.0)
	await _press("ability_1", 0.05)
	await _wait(0.1)
	var told := _told(_say.ABILITY)
	_check(told.size() == 1 and told[0].slice(1, 3) == [_here, BARRIER], "they hear of it")
	_check(_walls().size() == 1 and _walls()[0]._use.from.is_equal_approx(told[0][3]), "with the place where it stands")
	await _press("ability_1", 0.05)
	_check(_told(_say.ABILITY).size() == 1, "but not of a press that does nothing")
	for i in 3:
		_settings.guns[RAIL].shoot(_player, _player.eyes(), _player.look(), i)
	await _wait(0.1)
	var over := _told(_say.ABILITY_OVER)
	_check(over.size() == 1 and over[0].slice(1, 3) == [_here, BARRIER] and over[0][4], "and when it breaks")
	await _press("ability_2", 0.05)
	await _wait(0.1)
	_check(_told(_say.ABILITY).size() == 2, "the second one goes the same way")
	await _part_without_abilities()


func test_you_see_the_abilities_of_a_friend() -> void:
	await _meet_with(BLINK)
	var friend: Friend = _game.rival()
	_link.tell([_say.ABILITY, _there, BARRIER, Vector3(0, 0, 3), Vector3(0, 0, 4)])
	await _wait(0.3)
	_check(_walls().size() == 1 and not Trace.is_clear(_player, _player.eyes(), friend.eyes()), "their wall is in your way")
	for i in 5:
		_settings.guns[RAIL].shoot(_player, _player.eyes(), Vector3.FORWARD, i)
	_check(_walls().size() == 1 and _told(_say.HIT).is_empty(), "you cannot break it by yourself")
	_link.tell([_say.ABILITY_OVER, _there, BARRIER, Vector3(0, 0, 3), true])
	await _wait(0.1)
	_check(_walls().is_empty(), "their game says when it is broken")

	_link.tell([_say.ABILITY, _there, CLOAK, Vector3.ZERO, Vector3.ZERO])
	await _wait(0.1)
	_check(friend.is_hidden() and friend._body.clearness < 0.4, "they are hard to see")
	_link.tell([_say.ABILITY_OVER, _there, CLOAK, Vector3.ZERO, false])
	await _wait(0.1)
	_check(not friend.is_hidden() and friend._body.clearness == 1.0, "until it is over")

	_link.tell([_say.ABILITY, _there, REWIND, Vector3.ZERO, Vector3.ZERO])
	await _wait(0.1)
	_settings.guns[RAIL].shoot(_player, _player.eyes(), (friend.middle() - _player.eyes()).normalized(), 9)
	await _wait(0.1)
	_check(_told(_say.HIT).is_empty(), "nothing hits them on their way back")
	_link.tell([_say.ABILITY_OVER, _there, REWIND, Vector3.ZERO, false])
	_link.tell([_say.ABILITY, _there, CLOAK, Vector3.ZERO, Vector3.ZERO])
	await _put(Vector3(1, 0, 0))
	_check(not friend.is_hidden(), "nothing goes on into another life")
	await _part_without_abilities()


## A gun can be better where it is somebody's only one.
func test_you_see_the_pace_and_feel_the_might_of_a_friends_only_gun() -> void:
	var rifle: Rifle = _settings.guns[RIFLE]
	rifle.pace_alone = 1.5
	rifle.might_alone = 2.0
	await _meet_with(OVERDRIVE)
	var friend: Friend = _game.rival()
	_look.gun = RIFLE
	await _wait(0.1)
	_link.tell([_say.LOAD, _there, RIFLE, 0, true])
	await _wait(0.6)
	_near(friend.guns.loading(rifle) * rifle.reload_time, 0.6 * 1.5, 0.15, "s of it are done")
	_link.tell([_say.LOAD, _there, RIFLE, 0, false])
	_link.tell([_say.ABILITY, _there, OVERDRIVE, Vector3.ZERO, Vector3.ZERO])
	_link.tell([_say.LOAD, _there, RIFLE, 0, true])
	await _wait(0.6)
	var hands: float = _settings.abilities[OVERDRIVE].hands
	_near(friend.guns.loading(rifle) * rifle.reload_time, 0.6 * 1.5 * hands, 0.15, "s in overdrive")

	rifle.shoot(_player, _player.eyes(), (friend.middle() - _player.eyes()).normalized(), 0)
	await _wait(0.1)
	var told := _told(_say.HIT)
	_check(told.size() == 1 and rifle.damage * 2.0 in told[0], "and they lose twice as much (%s)" % [told])
	_settings.reset(rifle)
	await _part_without_abilities()


func test_a_shot_that_is_turned_around_changes_sides_in_both_games() -> void:
	await _meet_with(SHOCKWAVE)
	_link.tell([_say.SHOT, _there, ROCKET, 5, Vector3(0, 1.6, 0), Vector3.BACK, false, 0.0, 1])
	await _wait(0.08)
	await _press("ability_1", 0.05)
	var turns := _told(_say.TURN)
	_check(turns.size() == 1 and turns[0].slice(1, 5) == [_here, _there, 5, -1], "they hear whose shot it was and is")
	await _wait(0.5)
	var hits := _told(_say.HIT)
	_check(hits.size() == 1 and hits[0][4] == ROCKET and hits[0][1] == _here, "now it hits them, and that is your doing")
	_check(_player.health == 100.0, "and not you")

	# The other way around: they send yours back.
	var before: int = _player.guns.fired
	_settings.guns[ROCKET].shoot(_player, _player.eyes(), Vector3.UP, 77)
	await _wait(0.05)
	_link.tell([_say.TURN, _there, _here, 77, -1, Vector3(0, 5, 8), Vector3.UP * 40.0])
	await _wait(0.1)
	var shots := tree.get_nodes_in_group(Projectile.GROUP)
	_check(shots.size() == 1 and shots[0].shooter == _game.rival() and before == _player.guns.fired, "it is theirs here, too")
	_link.tell([_say.BURST, _there, -1, _player.position])
	await _wait(0.1)
	_check(tree.get_nodes_in_group(Projectile.GROUP).is_empty() and _player.health == 100.0, "and goes off when they say so")
	await _part_without_abilities()


## Their game shows you a moment late, so your shot is there before you could know.
func test_your_shot_waits_a_moment_if_a_friend_may_bat_it_back() -> void:
	await _meet()
	for way: float in [0.02, 0.06, 0.12]:
		_net.delay = way
		await _wait(1.5)
		var took: Array[float] = []
		for case: Array in [[RIFLE, false], [BAT, false], [BAT, true]]:
			_look.gun = case[0]
			_look.yaw = PI
			_stand(Vector3(0, 0, 8))
			await _put(Vector3.ZERO)
			await _wait(way)
			_heard.clear()
			var friend: Friend = _game.rival()
			var aim: Vector3 = (friend.middle() - _player.eyes()).normalized()
			_settings.guns[ROCKET].shoot(_player, _player.eyes(), aim, 60)
			var shot: Projectile = Nearby.all(Projectile.GROUP, _player)[0]
			while is_instance_valid(shot) and shot.is_flying():
				await tree.physics_frame
			if case[1]:
				# In their game it gets there that much later, and they only bat it then.
				await _wait(way)
				_link.tell([_say.SHOT, _there, BAT, 9, Vector3(0, 1.6, 0), Vector3.BACK, true, 0.0, 1])
				_link.tell([_say.TURN, _there, _here, 60, -1, Vector3(0, 1.6, 0), Vector3.BACK * 72.0])
			var seconds := 0.0
			while _told(_say.HIT).is_empty() and seconds < way + 0.4:
				await tree.physics_frame
				seconds += TICK
			took.append(seconds - way)
			if case[1]:
				_check(_told(_say.HIT).is_empty(), "%.2f s there: it does not hit them any more" % way)
				_check(is_instance_valid(shot) and shot.shooter == friend, "%.2f s there: but flies back and is theirs" % way)
				_link.tell([_say.BURST, _there, -1, Vector3(0, 1.6, 20)])
		_check(took[0] < 0.05, "without a bat it goes off at once (%.3f s)" % took[0])
		_near(took[1] - took[0], _game.rival().ping + 0.05, 0.03, "s more with a bat")
		_between(_game.rival().ping, way * 2.0, way * 2.0 + 0.05, "s there and back")
	await _part()


func test_you_bat_the_shots_of_a_friend_back() -> void:
	_settings.loadout.blade = "Baseball bat"
	await _meet()
	for heavy: bool in [false, true]:
		_stand(Vector3(0, 0, 8))
		await _put(Vector3.ZERO)
		_player.guns.current = BAT
		await _wait(0.3)
		_heard.clear()
		var delay: float = _settings.guns[BAT].heavy_delay if heavy else 0.0
		Input.action_press("zoom" if heavy else "fire")
		await _wait(delay)
		_link.tell([_say.SHOT, _there, ROCKET, 5, Vector3(0, 1.6, 1.0), Vector3.BACK, false, 0.0, 1])
		await _wait(0.3)
		Input.action_release("zoom" if heavy else "fire")
		var turns := _told(_say.TURN)
		_check(turns.size() == 1 and turns[0].slice(1, 5) == [_here, _there, 5, turns[0][4]] and turns[0][4] < 0, "%s: they hear that it is yours now" % heavy)
		await _wait(0.2)
		var hits := _told(_say.HIT)
		var rocket: RocketLauncher = _settings.guns[ROCKET]
		_check(hits.size() == 1 and hits[0].slice(1, 3) == [_here, _there] and hits[0][4] == ROCKET and hits[0][6], "and that it hit them")
		_near(hits[0][5] if hits else 0.0, rocket.damage * (_settings.guns[BAT].home_run if heavy else 1.0), 0.1, "health")
	_settings.reset(_settings.loadout)
	await _part()


func test_you_see_and_hear_a_friend_bat_a_shot_back() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3.ZERO)
	for which: int in [RIFLE, BAT]:
		_look.gun = which
		await _wait(0.1)
		var before: Array[Node] = _game.find_children("*", "AudioStreamPlayer3D", true, false)
		_settings.guns[ROCKET].shoot(_player, _player.eyes(), Vector3.UP, 70 + which)
		if which == BAT:
			_link.tell([_say.SHOT, _there, BAT, 9, Vector3(0, 1.6, 0), Vector3.BACK, false, 0.0, 1])
		_link.tell([_say.TURN, _there, _here, 70 + which, -1 - which, Vector3(0, 1.6, 0), Vector3.UP * 53.0])
		await _wait(0.1)
		var clangs := _sounds_in(_game, "bat_shot.wav", before)
		_check(clangs == int(which == BAT), "%s in their hands: %d clangs" % [_settings.guns[which].title, clangs])
	await _part()


## Both hear of everything that happens to it. Whoever it is after decides.
func test_the_rocket_of_a_dodgeball_match_is_the_same_in_both_games() -> void:
	for as_host: bool in [true, false]:
		await _meet_for_dodgeball(as_host)
		var game: Dodgeball = _game.dodgeball
		if as_host:
			await _wait(Dodgeball.BREAK + 0.1)
			_check(_told(_say.CHASE)[0].slice(1, 4) == [_here, _round_of(as_host), 2], "a new rocket is news for them")
			# The host picks anybody for the first one.
			game.rocket.follow(_course(_there, _there, Vector3(5, 3, 5), Vector3.UP * 18.0))
		else:
			await _wait(3.0)
			_check(not is_instance_valid(game.rocket) and _told(_say.CHASE).is_empty(), "a guest does not bring any")
			_tell_chase(2, _there, _there, Vector3(5, 3, 5), Vector3.UP * 18.0)
			await _wait(0.1)
			_check(is_instance_valid(game.rocket) and game.rocket.target == _game.rival(), "but sees the one of the host")
		await _wait(2.0)
		_check(is_instance_valid(game.rocket) and not _game.rival().down, "it stays with them until their game says something")
		# It may have come from above, and then it is as far as that from their middle to their head.
		_near(game.rocket.global_position.distance_to(_game.rival().middle()), 0.6, 0.6, "m away from them")

		_heard.clear()
		var from: Vector3 = _game.rival().eyes()
		_link.tell([_say.SHOT, _there, BAT, 9, from, Vector3.BACK, false, 0.0, 1])
		_link.tell([_say.TURN, _there, _there, 0, -1, from, Vector3.BACK * 19.8])
		_tell_chase(4, _there, _here, from, Vector3.BACK * 19.8, -0.1)
		await _wait(0.05)
		_check(game.count == 4 and game.rocket.target == _player and game.rocket.shooter == _game.rival(), "they batted it to you")
		_check(_told(_say.CHASE).is_empty(), "but as long as it hangs at their bat, you say nothing about it")
		_tell_chase(5, _there, _here, from, Vector3.BACK * 19.8, 0.0)
		await _wait(0.3)
		_near(game.rocket.velocity.length(), 19.8, 0.1, "m/s")
		var words := _told(_say.CHASE)
		_check(words.size() > 1 and words[0].slice(1, 6) == [_here, _round_of(as_host), 5, _there, _here], "now you say where it is")
		await _wait(2.5)
		_check(_told(_say.DEATH).size() == 1 and _told(_say.DEATH)[0].slice(4, 6) == [_there, ROCKET], "and that it got you")
		var last: Array = _told(_say.CHASE).filter(func(message: Array) -> bool: return message[3] == 6)[-1]
		_check(last[5] == -1, "and that it is over")
		await _part_from_dodgeball()


func test_a_rocket_that_you_bat_goes_after_them_in_both_games() -> void:
	await _meet_for_dodgeball()
	var game: Dodgeball = _game.dodgeball
	await _wait(Dodgeball.BREAK + 0.1)
	_heard.clear()
	var ahead: Vector3 = _player.eyes() + _player.look() * 1.5
	game.rocket.follow(_course(_there, _here, ahead - _player.look(), Vector3.BACK * 18.0))
	await _press("fire", 0.05)
	var order := _heard.map(func(message: Array) -> int: return message[0])
	_check(order.find(_say.TURN) >= 0 and order.find(_say.TURN) < order.rfind(_say.CHASE), "they hear the clang and where it goes")
	var word: Array = _told(_say.CHASE)[-1]
	_check(word.slice(3, 6) == [4, _here, _there] and word[8] < 0.0, "after them, once it has left your bat")
	_check(game.rocket.target == _game.rival(), "here, too")
	_player.yaw += 0.7
	await _wait(DodgeRocket.HANGS + 0.05)
	word = _told(_say.CHASE)[-1]
	_check(word.slice(3, 6) == [5, _here, _there] and word[7].angle_to(_player.look()) < 0.2, "and where you looked when it did")
	var words := _told(_say.CHASE).size()
	await _wait(1.0)
	_check(_told(_say.CHASE).size() == words, "from now on they are the ones to say something")
	_tell_chase(6, _here, -1, _look.position, Vector3.ZERO)
	_tell_death(_here, ROCKET, true)
	await _wait(0.2)
	_check(not is_instance_valid(game.rocket) and _points(_player) == 1, "it got them, and that is your point")
	await _part_from_dodgeball()


func test_a_rocket_that_meets_your_trail_goes_after_them_in_both_games() -> void:
	await _meet_for_dodgeball()
	var game: Dodgeball = _game.dodgeball
	await _wait(Dodgeball.BREAK + 0.1)
	_heard.clear()
	var before: Array[Node] = _game.find_children("*", "AudioStreamPlayer3D", true, false)
	game.rocket.follow(_course(_there, _here, _player.middle() + _player.look() * 7.0, _player.look() * -30.0))
	await _press("ability_1", 0.05)
	await _wait(0.7)
	var told := _told(_say.ABILITY)
	_check(told.size() == 1 and told[0].slice(1, 3) == [_here, SLIPSTREAM], "they hear of your dash")
	_check(_told(_say.ABILITY_OVER).size() == 1, "and when its trail is gone")
	_check(_told(_say.TURN).size() == 1 and _told(_say.TURN)[0][1] == _here, "and that it sends the rocket back")
	_check(_told(_say.CHASE).any(func(word: Array) -> bool: return word.slice(4, 6) == [_here, _there]), "after them")
	_check(game.rocket.target == _game.rival() and _player.health == 100.0, "here, too")
	_check(_sounds_in(_game, "slip_back.wav", before) == 1 and _sounds_in(_game, "bat_shot.wav", before) == 0, "with a sound of its own")
	await _part_from_dodgeball()


## Their game says when they begin, and only a moment later you can see them move.
func test_you_see_the_trail_of_a_friend_and_what_it_sends_back() -> void:
	await _meet_for_dodgeball()
	var friend: Friend = _game.rival()
	var from := friend.middle()
	_link.tell([_say.ABILITY, _there, SLIPSTREAM, from, from + Vector3.BACK * 12.0])
	var left := [29]
	_moves = func() -> void:
		if left[0] > 0:
			left[0] -= 1
			_look.position += Vector3.BACK * 12.0 / 29.0
	await _wait(0.43)
	_check(friend.uses.running.size() == 1, "it is not over yet")
	var trail: SlipTrail = friend.uses.running[0].sight
	_near(trail.length(), 12.0, 0.8, "metres of it")
	var before: Array[Node] = _game.find_children("*", "AudioStreamPlayer3D", true, false)
	var middle := from + Vector3.BACK * 6.0
	_tell_chase(4, _there, _there, middle, Vector3.BACK * 20.0)
	_link.tell([_say.TURN, _there, _there, 0, -1, middle, Vector3.BACK * 22.0])
	await _wait(0.05)
	_check(_sounds_in(_game, "slip_back.wav", before) == 1 and _sounds_in(_game, "bat_shot.wav", before) == 0, "you hear it, and no bat")
	_link.tell([_say.ABILITY_OVER, _there, SLIPSTREAM, friend.middle(), false])
	await _wait(0.1)
	_check(friend.uses.running.is_empty() and not is_instance_valid(trail), "then it is gone")
	_moves = Callable()
	await _part_from_dodgeball()


func test_a_rocket_after_somebody_who_leaves_is_over() -> void:
	await _meet_for_dodgeball()
	var game: Dodgeball = _game.dodgeball
	await _wait(Dodgeball.BREAK + 0.1)
	game.rocket.follow(_course(_there, _there, Vector3(0, 9, 0), Vector3.UP * 18.0))
	await _part_from_dodgeball()
	await _physics_ticks(5)
	_check(not is_instance_valid(game.rocket), "nobody has to go on without them")


func _meet_for_sumo(as_host := true) -> void:
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.SUMO)
	_settings.change(_settings.rules, &"map", MatchRules.Map.SKY_PILLAR)
	await _meet(as_host, {} if as_host else _settings.shared_changes())
	_look.position = Vector3(3, 0, 0)
	_look.gun = BAT
	await _wait(_game.GET_READY)


func _part_from_sumo() -> void:
	await _part()
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	_settings.change(_settings.rules, &"map", MatchRules.Map.FIGURE_EIGHT)


func test_the_host_begins_every_round_of_sumo() -> void:
	await _meet_for_sumo()
	var round: int = _game.online._round
	var life: int = _player.life
	_tell_death(_here, BAT, false, false, DeadlyPlace.Kind.VOID)
	await _wait(0.1)
	_check(_told_score() == [[1, 1, 0, 0], [0, 0, 1, 0], false], "whoever stays on the ring has a point")
	_look.life += 1
	await _wait(MatchRules.BETWEEN_ROUNDS - 0.3)
	_check(_told(_say.ROUND).is_empty() and _player.life == life, "there is a break")
	await _wait(0.4)
	_check(_told(_say.ROUND) == [[_say.ROUND, round + 1, _place_of("SpawnB"), Sumo.HELD]], "then the friend hears of the next round")
	_check(_player.life == life + 1 and _player.held_left > 0.5, "and both start again")
	_check(_told(_say.START).size() == 1 and _points(_player) == 1, "in the same match")

	_link.tell([_say.DEATH, _there, round, _look.life, _there, -1, Vector3.ZERO, Vector3.ZERO, false, false,
			DeadlyPlace.Kind.VOID, Vector2.ZERO])
	await _wait(0.1)
	_check(_points(_player) == 1 and not _game.sumo.is_break(), "a fall from the last round comes too late")
	await _part_from_sumo()


func test_a_guest_waits_for_the_next_round_of_sumo() -> void:
	await _meet_for_sumo(false)
	var rim: BreakingRim = _game.sumo.rim()
	var life: int = _player.life
	_check(rim._runs, "the rim breaks in both games")
	rim._go_to(BreakingRim.RINGS[0][2] + 1.0)
	_player.held_left = 0.0
	_player._mover.place(_player.state, Vector3(30.0, -8.5, 0.0))
	await _wait(0.1)
	_check(_told(_say.DEATH).size() == 1 and _points(_game.rival()) == 0, "the host counts it")
	_check(_game.sumo.is_break(), "but you see that the round is over, too")
	await _wait(MatchRules.BETWEEN_ROUNDS + 0.5)
	_check(_player.down and _player.life == life, "and nothing begins without the host")
	_link.tell([_say.ROUND, 2, _place_of("SpawnA"), Sumo.HELD])
	await _wait(0.1)
	_check(not _player.down and _player.life == life + 1 and _game.online._round == 2, "until they say so")
	_near(_player.position.distance_to(_game.arena.get_node("SpawnA").global_position), 0.0, 0.1, "you stand where they say")
	_check(rim._runs and rim.reaches() > 7.0, "on a whole ring")
	await _part_from_sumo()


func test_there_are_only_rounds_in_sumo() -> void:
	await _meet(false, {})
	var life: int = _player.life
	_link.tell([_say.ROUND, 2, _place_of("SpawnA"), Sumo.HELD])
	await _wait(0.1)
	_check(_player.life == life and _game.online._round == 1, "elsewhere that means nothing")
	await _part()


func _meet_with_cards(as_host := true) -> void:
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.CARDS)
	await _meet(as_host, {} if as_host else _settings.shared_changes())


func _part_without_cards() -> void:
	await _part()
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)


func _tell_cards(cards: Array, turn := -1) -> void:
	_link.tell([_say.CARDS, _there, turn if turn >= 0 else _game.online._round, PackedInt32Array(cards)])


func test_each_game_deals_to_its_own_player_and_tells_what_they_took() -> void:
	for as_host: bool in [true, false]:
		await _meet_with_cards(as_host)
		_check(_settings.rules.has_cards(), "both play with cards")
		_stand(Vector3(0, 0, 8))
		_heard.clear()
		_tell_hit(_player.life, ROCKET, 10000.0)
		await _wait(0.1)
		_check(_player.down and _player.offer.size() == Deck.CHOICE, "whoever dies has three to choose from")
		_check(_told(_say.CARDS).is_empty(), "and nobody else has to know which")
		var wanted: int = _player.offer[0]
		await _wait(0.6)
		await _press("gun_1", 0.03)
		await _wait(0.1)
		_check(_told(_say.CARDS) == [[_say.CARDS, _here, _round_of(as_host), PackedInt32Array([wanted])]], "but they hear what you took")

		_tell_death(_here, RIFLE)
		await _wait(0.1)
		_check(_game.rival().down and _game.rival().offer.is_empty(), "their game deals to them")
		await _part_without_cards()


func test_you_see_which_cards_a_friend_has() -> void:
	await _meet_with_cards()
	var rival: Fighter = _game.rival()
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	_tell_cards([THICK_SKIN])
	await _wait(0.1)
	_check(rival.cards == PackedInt32Array([THICK_SKIN]) and rival.most_health() > 100.0, "it counts for them here, too")
	_check(feed.lines.size() == 1 and _feed_says(feed.lines[0]) == ["Friend", "Thick skin"], "and the feed says so")
	_tell_cards([THICK_SKIN])
	await _wait(0.1)
	_check(feed.lines.size() == 1, "nothing is new if they say it again")
	_tell_cards([THICK_SKIN, DOUBLE_DASH, THICK_SKIN])
	await _wait(0.1)
	_check(rival.cards.size() == 3 and feed.lines.size() == 1, "nobody saw them pick what they had before you came")
	var held: PackedInt32Array = rival.cards
	for wrong: Array in [[DOUBLE_DASH, DOUBLE_DASH], [99], [-1], [12, 13, 14], range(1000)]:
		_tell_cards(wrong)
	_tell_cards([LONG_BREATH], _game.online._round + 1)
	await _wait(0.1)
	_check(rival.cards == held, "nobody can have such cards, or those of another match")
	_game.restart()
	await _wait(0.1)
	_check(rival.cards.is_empty(), "the next match starts without")
	await _part_without_cards()
	_check(not _settings.rules.has_cards(), "then it is as before")


func test_whoever_comes_later_hears_which_cards_there_are() -> void:
	await _meet_with_cards()
	_player.cards = PackedInt32Array([DOUBLE_DASH, THICK_SKIN])
	_heard.clear()
	_game.online.tell_how_far(_there)
	await _wait(0.1)
	_check(_told(_say.CARDS) == [[_say.CARDS, _here, _game.online._round, _player.cards]], "yours, but nothing of those who have none")
	await _part_without_cards()


func test_cards_mean_nothing_in_another_mode() -> void:
	await _meet()
	_tell_cards([THICK_SKIN])
	await _wait(0.1)
	_check(_game.rival().cards.is_empty() and _game.rival().most_health() == 100.0, "they have not changed")
	await _part()


func test_two_games_trade_places() -> void:
	const FAR_SIDE := Vector3(3, 0, -4)
	await _meet_with(SWAP)
	var rival: Fighter = _game.rival()
	var mine: Vector3 = _player.position
	_look.velocity = Vector3.LEFT * 8.0
	_moves = func() -> void: _look.position += _look.velocity * TICK
	await _press("ability_1", 0.05)
	_check(_player.position.distance_to(_look.position) < 1.0, "you are where they were")
	_check(rival.position.distance_to(mine) < 0.05, "they stand where you were, before their game has said so")
	await _wait(0.1)
	var hits := _told(_say.HIT)
	_check(hits.size() == 1 and hits[0].slice(1, 6) == [_here, _there, _look.life, _by(SWAP), 0.0], "their game hears of it")
	_check(hits[0][9].distance_to(mine) < 0.1, "and knows where to put them")
	_look.position = mine + Vector3.RIGHT
	_look.velocity = Vector3.ZERO
	_look.is_beyond = true
	await _wait(0.2)
	_check(rival.position.distance_to(_look.position) < 0.1, "from then on they are where their game says")

	for is_late: bool in [false, true]:
		_stand(Vector3(0, 0, 8))
		# If word of it gets lost at first, you see them there before you hear why.
		_look.position = mine if is_late else FAR_SIDE
		await _wait(0.2)
		_link.tell([_say.HIT, _there, _here, _player.life % 256, _by(SWAP), 0.0, false, false, Vector3.ZERO, FAR_SIDE, Vector2.ZERO])
		await _wait(0.05)
		_check(_player.position.distance_to(FAR_SIDE) < 0.3 and _player.health == 100.0, "they trade with you the same way")
		_check(rival.position.distance_to(mine) < 0.3, "and they are where you were")
		await _wait(0.6)
		_check(rival.position.distance_to(_look.position) < 0.1, "unless their game goes on saying something else")
	await _part_without_abilities()


func test_whoever_an_ability_sends_into_the_void_counts() -> void:
	await _meet_with(SHOCKWAVE)
	_tell_death(_here, _by(SHOCKWAVE), false, false, DeadlyPlace.Kind.VOID)
	await _wait(0.1)
	_check(_points(_player) == 1, "they fell because of you")
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	_check(_feed_says(feed.lines[-1]) == ["You", "Friend"], "and the feed says so")
	await _part_without_abilities()


func test_new_guns_come_with_the_next_life() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	var before: Array = _player.carried.duplicate()
	_settings.change(_settings.loadout, &"guns", PackedStringArray(["Plasma gun", "Shotgun", "Rifle"]))
	_settings.change(_settings.loadout, &"blade", "Katana")
	await _wait(0.1)
	_check(_player.carried == before, "nobody swaps their guns in the middle of a fight")
	_stand(Vector3(0, 0, 8))
	_check(_player.carried == [5, 1, 0, KATANA], "the next life has them (%s)" % [_player.carried])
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
	_check(hits[0].slice(1, 8) == [_here, _there, _look.life, RIFLE, rifle.damage * rifle.head_bonus, true, false], "right in the head")
	_check(not _game.rival().down and _points(_player) == 0, "they live until they say otherwise")

	_tell_death(_here, RIFLE, true)
	await _wait(0.1)
	_check(_game.rival().down and killed.size() == 1, "now it was a kill")
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	_check(feed.lines.size() == 1 and _feed_says(feed.lines[0]) == ["You", "Friend"], "which the feed shows")
	_check(killed[0].is_special, "as a head shot")
	_check(_points(_player) == 1, "which counts")
	_check(_told(_say.SCORE).size() == 1 and _told_score() == [[1, 1, 0, 0], [0, 0, 1, 0], false], "and they get to know the score")
	_look.life += 1
	await _wait(0.1)
	_check(not _game.rival().down, "then they are back")
	_tell_death(_there, ROCKET)
	await _wait(0.1)
	_check(_points(_player) == 2 and killed.size() == 1, "blowing themselves up counts, too, but was not your kill")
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
		_check(hits.size() == 1 and hits[0][7] == not zoomed, "your game says so when zoomed is %s (%s)" % [zoomed, hits])
	_tell_death(_here, RAIL, false, true)
	await _wait(0.1)
	_check(_feed_says(feed.lines[-1]) == ["You", "No scope", "Friend"], "and theirs tells it back")

	_heard.clear()
	_tell_hit(_player.life, RAIL, 200.0, false, true)
	await _wait(0.1)
	_check(_told(_say.DEATH)[0][9] == true, "the same when they get you")
	_check(_feed_says(feed.lines[-1]) == ["Friend", "No scope", "You"], "so both see it")
	await _part()


func test_who_falls_into_a_deadly_place_is_told_with_the_place() -> void:
	await _meet()
	for pushed: bool in [false, true]:
		var life: int = _player.life
		if pushed:
			_tell_hit(life, RIFLE, 1.0)
			await _wait(0.1)
		var place := _deadly_place(_player.position)
		await _wait(0.1)
		place.free()
		var death: Array = _told(_say.DEATH)[-1]
		_check(_player.down and death[3] == life, "it was your end")
		_check(death[4] == (_there if pushed else _here), "%s: who did it (%s)" % [pushed, death])
		_check(death[5] == (RIFLE if pushed else Hit.NOTHING) and death[10] == DeadlyPlace.Kind.LAVA, "and how")
		_check(_told_score() == ([[0, 0, 2, 0], [2, 1, 0, 0], false] if pushed else [[0, 0, 1, 0], [1, 0, 0, 0], false]),
				"%s: the score (%s)" % [pushed, _told_score()])
		await _wait(Fighter.RESPAWN_TIME + 0.1)
	await _part()


func test_a_friend_only_falls_when_their_game_says_so() -> void:
	await _meet()
	var them: Fighter = _game.rival()
	var deaths: Array[Hit] = []
	them.died.connect(func(hit: Hit) -> void: deaths.append(hit))
	var place := _deadly_place(them.position)
	await _wait(0.3)
	_check(not them.down, "you may see them somewhere else than they are")
	place.free()

	for nonsense: Array in [[_there, -1, 0], [_there, -1, 7], [_there, RIFLE, -1], [_there, -50, 1], [_there, 99, 2]]:
		_tell_death(nonsense[0], nonsense[1], false, false, nonsense[2])
	await _wait(0.1)
	_check(deaths.is_empty(), "nobody dies of a place or a gun that does not exist")

	_tell_death(_there, -1, false, false, DeadlyPlace.Kind.VOID)
	await _wait(0.1)
	_check(deaths.size() == 1 and deaths[0].place == DeadlyPlace.Kind.VOID and deaths[0].gun == null, "they fell")
	_check(_told_score() == [[1, 0, 0, 0], [0, 0, 1, 0], false], "which gives you the point")
	await _put(Vector3(5, 0, 5))
	_tell_death(_here, RIFLE, false, false, DeadlyPlace.Kind.LAVA)
	await _wait(0.1)
	_check(deaths.size() == 2 and deaths[1].shooter == _player, "you pushed them")
	_check(_told_score() == [[2, 1, 0, 0], [0, 0, 2, 0], false], "which is a kill")
	await _part()


func test_the_host_counts_for_both() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3(0, 0, 0))
	await _press("fire", 0.05)
	await _wait(0.1)
	_check(_told(_say.HIT).size() == 1, "you hurt them")
	_tell_death(_there, ROCKET)
	await _wait(0.1)
	_check(_told_score() == [[1, 0, 0, 1], [0, 0, 1, 0], false], "then they blow themselves up: your assist")

	_tell_hit(_player.life, RIFLE, 8.0)
	await _wait(0.05)
	var own := Hit.new()
	own.amount = 10000.0
	own.shooter = _player
	own.gun = _settings.guns[ROCKET]
	_player.take(own)
	await _wait(0.1)
	_check(_told_score() == [[1, 0, 1, 1], [1, 0, 1, 1], false], "and the other way around")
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
		_check(hits.size() == 1 and hits[0].slice(3, 7) == [_look.life, KARAMBIT, amount, behind],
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
	_check(shots.size() == 1 and bursts.size() == 1 and shots[0][3] == bursts[0][2], "the same shot")
	_check(bursts[0][3].distance_to(Vector3(0, 1.5, 0.5)) < 1.0, "it burst on them, at %s" % bursts[0][3])
	_check(_told(_say.HIT).size() == 1 and _told(_say.HIT)[0][5] == _settings.guns[ROCKET].damage, "with full damage")
	await _part()


## Their game only tells you with what they died, and how hard it pushed them.
func test_a_friend_leaves_the_same_body_here() -> void:
	await _meet()
	await _put(Vector3(0, 0, -5))
	var revolver: Revolver = _settings.guns[REVOLVER]
	_tell_death(_here, REVOLVER, false, false, 0, Vector3.FORWARD * revolver.push * 4.0)
	await _wait(0.4)
	var bodies: Array = _game.find_children("*", "DeadBody", true, false)
	_check(bodies.size() == 1 and bodies[0] is ShotApartBody, "from a revolver")
	_check(bodies[0].looks.size() == 3, "four bullets leave three parts together (%d)" % bodies[0].looks.size())
	_look.life += 1
	await _wait(0.6)
	_check(_game.find_children("*", "DeadBody", true, false).is_empty(), "it is gone when they are back")
	await _part()


func test_their_hits_hurt_but_not_after_you_died() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8))
	await _put(Vector3.ZERO)
	var health: float = _player.health
	_tell_hit(_player.life, RIFLE, 8.0, false, false, Vector3.BACK * 3.0)
	await _wait(0.05)
	_near(_player.health, health - 8.0, 0.01, "health after a hit")
	_tell_hit(_player.life - 1, RIFLE, 8.0)
	await _wait(0.05)
	_near(_player.health, health - 8.0, 0.01, "health after a hit on somebody who is long gone")

	var life: int = _player.life
	_tell_hit(life, ROCKET, 200.0, false, false, Vector3.UP * 9.0)
	await _wait(0.1)
	_check(_player.down and _points(_game.rival()) == 1, "a deadly one gives them the point")
	var deaths := _told(_say.DEATH)
	_check(deaths.size() == 1 and deaths[0].slice(1, 6) == [_here, 1, life, _there, ROCKET], "and they get to know")
	_check(deaths[0].slice(8, 11) == [false, false, 0], "also that it was nothing special")
	var feed: Control = _game.get_node("Hud/Screen/KillFeed")
	_check(_feed_says(feed.lines[-1]) == ["Friend", "You"], "the feed shows who got you")
	await _part()


## Both of you run while they shoot. So where you were for them is not where you were here.
func test_a_recording_has_you_where_they_saw_you() -> void:
	await _meet()
	_stand(Vector3(0, 0, 8), PI * 0.5)
	await _put(Vector3(-10, 0, 0))
	_moves = func() -> void: _look.position.x += 10.0 * TICK
	Input.action_press("move_forward")
	await _wait(0.8)
	var seen: Snapshot = _pictures[-1]
	var from := _look.position
	_tell_hit(_player.life, RIFLE, 500.0, false, false, Vector3.ZERO, Vector2(_look.time, seen.time))
	await _wait(0.4)
	Input.action_release("move_forward")
	var recording: Recording = _game.recorder.recording
	var death := recording.last_before(INF, func(event: Array) -> bool: return event[1] == Recording.What.DEATH)
	_check(not death.is_empty() and death[2] == recording.own, "you died")
	_near(recording.look(death[3], death[0]).position.distance_to(from), 0.0, 0.15, "how far they are from where they shot")
	_near(recording.look(death[2], death[0] - death[10]).position.distance_to(seen.position), 0.0, 0.1,
			"how far you are from where they saw you")
	_check(death[10] >= 3, "which was %d ticks ago" % death[10])
	await _part()


func test_what_happened_in_the_last_match_does_not_count() -> void:
	await _meet()
	await _press("respawn", 0.03)
	_tell_death(_here, RIFLE)
	await _wait(0.2)
	_check(_told(_say.START).size() == 2, "a new match")
	_check(_points(_player) == 0 and not _game.rival().down, "starts at zero")
	await _part()


func test_each_game_tells_how_well_its_own_player_aims() -> void:
	await _meet()
	_stand(Vector3(0, 0.05, 0))
	_player._trigger.aim = Vector3.UP
	_player._on_fired(_settings.guns[RIFLE], 1)
	await _wait(0.3)
	_check(_told(_say.ACCURACY)[-1] == [_say.ACCURACY, _here, 1, 1, 0], "one shot, no hit: %s" % [_told(_say.ACCURACY)])
	_link.tell([_say.SHOT, _there, RIFLE, 4, Vector3(0, 1.6, 0), Vector3.UP, false, 0.0, 1])
	_link.tell([_say.ACCURACY, _there, 1, 8, 6])
	_link.tell([_say.ACCURACY, _there, 0, 99, 99])
	await _wait(0.1)
	var theirs := func() -> String: return _game.tally_of(_game.rival()).accuracy()
	_check(theirs.call() == "75 %" and _game.tally_of(_player).accuracy() == "0 %", "they know best themselves (%s)" % theirs.call())
	await _press("respawn", 0.03)
	_check(theirs.call() == "-", "and it starts over with a new match")
	await _wait(0.3)
	_check(_told(_say.ACCURACY)[-1] == [_say.ACCURACY, _here, 2, 0, 0], "there too")
	await _part()


func test_a_guest_sees_the_hosts_score() -> void:
	await _meet(false)
	_check(not _game.is_over(), "the match is on")
	await _press("respawn", 0.03)
	_check(_told(_say.START).is_empty(), "only a host can start another")
	_tell_death(_here, RIFLE)
	await _wait(0.1)
	_check(_points(_player) == 0, "a guest does not count")
	_tell_score([1, 1, 2, 1], [2, 1, 1, 0])
	await _wait(0.1)
	_check(_points(_player) == 1 and _points(_game.rival()) == 2, "but is told")
	_check(_game.tally_of(_player).counts() == [1, 1, 2, 1] and _game.tally_of(_game.rival()).counts() == [2, 1, 1, 0],
			"all of it, from their own side")
	Input.action_press("scores")
	await _wait(0.1)
	var board: Control = _game.get_node("Hud").get_node("%Board")
	var words := board.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	_check(board.visible and "Friend" in words and "%d ms" % roundi(_online.links[0].ping * 1000.0) in words,
			"the board knows who they are and the ping (%s)" % [words])
	Input.action_release("scores")
	_tell_score([10, 10, 2, 0], [2, 2, 10, 0], true)
	await _wait(0.1)
	_check(_game.is_over() and _points(_player) == 10, "also when it is over")
	await _wait(_game.LAST_LOOK + 1.0)
	_check(_game.is_over(), "and waits for the host")
	_link.tell([_say.START, 2, _place_of("SpawnB"), _game.GET_READY])
	await _wait(0.1)
	_check(not _game.is_over() and _points(_player) == 0, "who starts the next one")
	await _part()


func test_health_packs_are_gone_in_both_games() -> void:
	await _meet()
	var packs := Nearby.all(HealthPack.GROUP, _game)
	_link.tell([_say.PACK, _there, 1])
	await _wait(0.1)
	_check(packs[1].wait_left > packs[1].back_after - 0.5 and packs[0].wait_left == 0.0, "theirs")
	_stand(packs[0].global_position)
	_player.health = 40.0
	await _wait(0.1)
	_check(_told(_say.PACK) == [[_say.PACK, _here, 0]] and _player.health > 40.0, "and yours")
	await _put(packs[2].global_position)
	_check(packs[2].wait_left == 0.0, "but a friend only takes one if their game says so")
	_settings.change(_settings.rules, &"health_packs", false)
	await _wait(0.3)
	_check(_told(_say.RULES)[-1][1]["match"].get(&"health_packs") == false and not packs[2].visible, "switching them off goes to both")
	_settings.change(_settings.rules, &"health_packs", true)
	await _part()
	await _meet(false, {"match": {health_packs = false}})
	_check(packs.all(func(pack: HealthPack) -> bool: return not pack.visible), "and yours are gone if they have none")
	await _part()
	_check(packs.all(func(pack: HealthPack) -> bool: return pack.visible), "until you leave")


func test_a_friend_who_hides_is_given_away_and_so_are_you() -> void:
	await _meet(true)
	_settings.rules.reveal_after = 1.0
	_stand(_player.position)
	_look.velocity = Vector3(20, 0, 0)
	await _wait(0.5)
	var friend: Friend = _game.rival()
	var mark: Label = _game.get_node("Hud/Screen/Reveal")._ways[_there].distance
	_check(not friend.is_revealed and not mark.visible, "nothing shows at first")
	await _wait(1.0)
	_check(_player.is_revealed and _pictures[-1].revealed, "after a second without a sound their game hears where you are")
	_check(not friend.is_revealed, "which says nothing about them")
	_look.velocity = Vector3.ZERO
	await _wait(1.5)
	_check(not friend.is_revealed, "about themselves, only their own game knows")
	_look.revealed = true
	await _wait(0.3)
	_check(friend.is_revealed and mark.visible, "and once it says so, you see them")
	_tell_death(_there, ROCKET)
	await _wait(0.1)
	_check(not mark.visible, "but not after they died")
	_look.revealed = false
	await _put(Vector3(-5.0, 0.0, 5.0))
	_check(not friend.is_revealed and not mark.visible, "nor in their next life")
	_player.state.velocity = Vector3(20, 0, 0)
	await _wait(0.1)
	_check(not _player.is_revealed and not _pictures[-1].revealed, "and once they can hear you, they no longer see you")
	_look.revealed = true
	await _wait(0.3)
	_check(mark.visible, "they hide again")
	_settings.reset(_settings.rules)
	_settings.rules.opponent = MatchRules.Opponent.TARGET
	await _part()
	_check(_game.rival() != friend and not mark.visible, "and leave: the one who comes instead has no mark")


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
		var bytes := PackedByteArray([_there]) + _look.to_bytes()
		bytes.encode_u32(random.randi_range(0, bytes.size() - 4), random.randi())
		_link.send(bytes if i % 3 else bytes.slice(0, random.randi_range(0, bytes.size())))
		await _physics_ticks(1)
	_check(_player.position.is_finite() and _game.rival().position.is_finite(), "everybody is still somewhere")
	await _part()
