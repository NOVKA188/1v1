extends "res://tests/test_case.gd"
## What tests need that let a real game play with one friend. The friend's game is played by hand
## here, so every word that goes back and forth can be checked.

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
## What came with the last one of them, if there are monsters.
var _monsters := PackedByteArray()
## Runs every tick, to move them.
var _moves := Callable()
## What goes along with the pictures of them, if they are the host and there are monsters.
var _herd := Callable()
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
		var herd: PackedByteArray = _herd.call() if _herd else PackedByteArray()
		_link.send(PackedByteArray([_there]) + _look.to_bytes() + herd)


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
		_check(bundle[0] == _here, "a picture of nobody but you")
		_pictures.append(Snapshot.from_bytes(bundle.slice(1, Snapshot.SIZE + 1)))
		_places.append(_player.position)
		_monsters = bundle.slice(Snapshot.SIZE + 1)
		_check(_monsters.is_empty() or _game.is_descent(), "and monsters only on the floors below"))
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
	_herd = Callable()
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
			Hit.NOTHING, Vector2.ZERO])


## The number of a spawn on the map they both play.
func _place_of(title: String) -> int:
	return _game.spawns().find(_game.arena.get_node(title))


func _points(who: Fighter) -> int:
	return _game.tally_of(who).points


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


func _press(action: String, seconds: float) -> void:
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)
