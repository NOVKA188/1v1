class_name Lair
extends Node3D
## Everybody who lives on one floor below. It lets them think one after the other, wakes them,
## keeps them apart, and brings some more from behind when nobody expects it.

## Somebody did it, or nobody if there is no hit.
signal lost(who: Monster, hit: Hit)
## One of them was hit in a game that does not decide about it.
signal wounded(who: Monster, hit: Hit)
## The lights go out, because some more of them are on their way.
signal sprung
## The same, but only in the game that decides, and the others have not heard of it yet.
signal ambushed
## What there was to find is there again.
signal refilled
signal threw(number: int, from: Vector3, velocity: Vector3)
## A thrown head has met somebody whom this game decides about, or whom they have sent it to.
signal burst(number: int, by: Fighter, at: Vector3)

const Opponent := MatchRules.Opponent
## Each of them thinks once in so many ticks.
const THINKS := 12
## A shot wakes whoever is this close, in metres.
const NOISE := 17.0
## So does somebody who wakes up next to them, and so many seconds later at most.
const PACK := 6.0
const DAWDLES := 0.6
## They keep this far away from each other.
const APART := 1.3
const PUSHES := 5.0
## Not more than this many of a kind go for the same one at once.
const AT_ONCE := {MonsterKind.CRAWLER: 3, MonsterKind.STATUE: 1}
## The last few do not wait until somebody finds them.
const LAST := 3
## Those who come later do so in two groups: when this share of the first ones is gone, or after
## so many seconds.
const AMBUSHES: Array[Vector2] = [Vector2(0.35, 55.0), Vector2(0.75, 110.0)]
## They come from somewhere out of sight, not closer than this and not much further.
const OUT_OF_SIGHT := Vector2(12.0, 30.0)
const TRIES := 60
## Somebody sees whatever is this far beside the middle of their view, in degrees.
const VIEW := 56.0
## So many of them fit into one packet. If more are awake, they take turns.
const PICTURES := 16
## How many more or fewer there are on each level, and how much they hurt.
const CROWD := {Opponent.EASY: 0.8, Opponent.MEDIUM: 1.0, Opponent.HARD: 1.15, Opponent.EXTRA_HARD: 1.35}
const HARM := {Opponent.EASY: 0.6, Opponent.MEDIUM: 0.8, Opponent.HARD: 1.0, Opponent.EXTRA_HARD: 1.3}
const KINDS := {
	MonsterKind.CRAWLER: preload("res://scripts/descent/crawler.gd"),
	MonsterKind.STATUE: preload("res://scripts/descent/statue.gd"),
	MonsterKind.THROWER: preload("res://scripts/descent/thrower.gd"),
	MonsterKind.BRUTE: preload("res://scripts/descent/brute.gd"),
	MonsterKind.GIANT: preload("res://scripts/descent/giant.gd"),
}

var plan: FloorPlan
var ways: Ways
## By their numbers.
var monsters: Dictionary[int, Monster] = {}
## How many times as much as usual they hurt.
var harm := 1.0
## This game lets them think and move. If it does not, this tells the time in the pictures of the
## one that does.
var decides := true
var their_clock := Callable()
## Everybody on two feet, and those of them whom this game decides about.
var living: Array[Fighter] = []
var own: Array[Fighter] = []
## Seconds since the gate opened.
var time := 0.0
## The numbers of all that are dead.
var gone: Dictionary[int, bool] = {}

var _is_open := false
var _next := 0
var _later: Array[FloorPlan.Spot] = []
var _first := 0
var _ambushes := 0
var _thrown := 0
var _called := 0
var _turn := 0


## What is left of the numbers of the menu: whoever wants no computer at all gets the easiest.
static func level_of(rules: MatchRules) -> Opponent:
	return rules.opponent if CROWD.has(rules.opponent) else Opponent.EASY


func _init(of_plan: FloorPlan, their_ways: Ways) -> void:
	plan = of_plan
	ways = their_ways


# --- Moving in ------------------------------------------------------------


func is_finished() -> bool:
	return _next >= plan.monsters.size()


## One after the other, while the elevator is on its way.
func build_next() -> void:
	if is_finished():
		return
	var spot := plan.monsters[_next]
	if gone.has(_next):
		pass
	elif spot.comes_later:
		_later.append(spot)
	else:
		_first += 1
		bring(_next, spot.kind, spot.at)
	_next += 1


func bring(number: int, kind: int, at: Vector3) -> Monster:
	var one: Monster = KINDS[kind].new(kind, number, self)
	one.position = at
	monsters[number] = one
	add_child(one)
	return one


## The gate opens. Before that, nobody hears or sees anybody.
func open() -> void:
	_is_open = true
	for who: Fighter in Nearby.all(Fighter.GROUP, self):
		who.fired.connect(_on_fired.bind(who))


## The small ones that somebody called do not count.
func left() -> int:
	var count := plan.monsters.size()
	for number: int in gone:
		if number < plan.monsters.size():
			count -= 1
	return count


# --- Every tick -----------------------------------------------------------


func _physics_process(delta: float) -> void:
	if not _is_open:
		return
	time += delta
	living.assign(Nearby.all(Fighter.GROUP, self).filter(func(who: Fighter) -> bool: return not who.down))
	own = living.filter(func(who: Fighter) -> bool: return who.decides_hits())
	if decides:
		_wait_for_ambush()
		var turn := Engine.get_physics_frames() % THINKS
		for one: Monster in monsters.values():
			if one.down:
				continue
			if one.number % THINKS == turn:
				one.think()
			one.step(delta)
	else:
		var now: float = their_clock.call()
		for one: Monster in monsters.values():
			if not one.down:
				one.follow(now, delta)
	for one: Monster in monsters.values():
		if not one.down:
			one.harm()


func lose(who: Monster, hit: Hit) -> void:
	gone[who.number] = true
	lost.emit(who, hit)
	get_tree().create_timer(MonsterBody.LIES + MonsterBody.SHRINKS, false).timeout.connect(func() -> void:
		if is_instance_valid(who):
			monsters.erase(who.number)
			who.queue_free())
	if left() <= LAST and _later.is_empty():
		for one: Monster in monsters.values():
			one.wake(randf() * DAWDLES * 2.0)


# --- Between games --------------------------------------------------------


## What those who are awake look like right now.
func pictures(now: float) -> Array[MonsterPicture]:
	var awake := monsters.values().filter(func(one: Monster) -> bool: return one.is_awake())
	if awake.size() > PICTURES:
		_turn = (_turn + PICTURES) % awake.size()
		awake = (awake.slice(_turn) + awake.slice(0, _turn)).slice(0, PICTURES)
	var made: Array[MonsterPicture] = []
	made.assign(awake.map(func(one: Monster) -> MonsterPicture: return one.picture(now)))
	return made


## Whoever is not here yet has just come out of the dark.
func show_pictures(news: Array[MonsterPicture]) -> void:
	for picture in news:
		if not gone.has(picture.number):
			if not monsters.has(picture.number):
				bring(picture.number, picture.kind, picture.position)
			monsters[picture.number].hear(picture)


# --- What they know of each other -----------------------------------------


func _on_fired(gun: Gun, who: Fighter) -> void:
	if not gun is Blade:
		hear(who.position, NOISE)


func hear(at: Vector3, how_far: float) -> void:
	for one: Monster in monsters.values():
		if one.state == Monster.State.ASLEEP and one.position.distance_to(at) < how_far:
			one.wake(randf() * DAWDLES)


func wake_pack(who: Monster) -> void:
	who.wake()
	for one: Monster in monsters.values():
		if one != who and one.position.distance_to(who.position) < PACK:
			one.wake(randf_range(0.2, 1.0) * DAWDLES)


func can_see(one: Monster, who: Fighter) -> bool:
	return Trace.is_clear(self, one.eyes(), who.eyes()) or Trace.is_clear(self, one.eyes(), who.middle())


## Whether anybody sees it right now. The more somebody zooms in, the less there is beside that.
func is_watched(one: Monster) -> bool:
	for who in living:
		var way := one.middle() - who.eyes()
		var half := atan(tan(deg_to_rad(VIEW)) / who.wanted_zoom())
		if who.look().angle_to(way) < half and (Trace.is_clear(self, who.eyes(), one.middle()) or Trace.is_clear(self, who.eyes(), one.head())):
			return true
	return false


## Those that already go for the same one have to be through with it first.
func may_attack(who: Monster) -> bool:
	var others := 0
	for one: Monster in monsters.values():
		if one != who and one.prey == who.prey and one.kind == who.kind and one.state in [Monster.State.WARN, Monster.State.ATTACK]:
			others += 1
	return others < AT_ONCE[who.kind]


## Which way it should go to get away from the others, in m/s.
func keeps_apart(who: Monster) -> Vector3:
	var push := Vector3.ZERO
	for one: Monster in monsters.values():
		if one == who or one.down:
			continue
		var gap := who.position - one.position
		var room := APART + who.thickness() + one.thickness() - 0.84
		if absf(gap.y) < 1.5 and absf(gap.x) < room and absf(gap.z) < room:
			gap.y = 0.0
			var away := gap.length()
			if away < room:
				# Right on top of each other, their numbers tell them where to go.
				var out := gap / away if away > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, who.number)
				push += out * PUSHES * (1.0 - away / room)
	return push


## A Thrower lets go of its head.
func throw_head(from: Vector3, velocity: Vector3) -> void:
	_thrown += 1
	fly_head(_thrown, from, velocity)
	threw.emit(_thrown, from, velocity)


func fly_head(number: int, from: Vector3, velocity: Vector3) -> void:
	var head := ThrownHead.new(number, from, velocity, harm)
	head.met.connect(func(by: Fighter, at: Vector3) -> void: burst.emit(number, by, at))
	add_child(head)


## Null if it has burst already.
func head_by_number(number: int) -> ThrownHead:
	for head: ThrownHead in Nearby.all(ThrownHead.GROUP, self):
		if head.number == number and not head.is_queued_for_deletion():
			return head
	return null


# --- From behind ----------------------------------------------------------


func _wait_for_ambush() -> void:
	if _later.is_empty() or living.is_empty():
		return
	var when := AMBUSHES[_ambushes]
	if gone.size() < _first * when.x and time < when.y:
		return
	_ambushes += 1
	var how_many := ceili(_later.size() * 0.5) if _ambushes < AMBUSHES.size() else _later.size()
	for spot: FloorPlan.Spot in _later.slice(0, how_many):
		var number := plan.monsters.find(spot)
		bring(number, spot.kind, place_out_of_sight(spot.at)).wake(randf_range(0.4, 2.0))
	_later = _later.slice(how_many)
	ambushed.emit()
	sprung.emit()


## The Giant calls for help. They come out of the dark on all sides, and what lies around there
## to find is there again.
func call_others(how_many: int) -> void:
	sprung.emit()
	refilled.emit()
	for i in how_many if decides else 0:
		_called += 1
		bring(plan.monsters.size() + _called, MonsterKind.CRAWLER, place_out_of_sight(plan.rooms.back().middle)).wake(1.2 + i * 0.25)


## Without the Giant, none of them stays on its feet.
func give_up() -> void:
	for one: Monster in monsters.values():
		if not one.down:
			one.die(null)


## Somewhere behind a wall, but not far away.
func place_out_of_sight(otherwise: Vector3) -> Vector3:
	var best := otherwise
	var least := INF
	for i in TRIES:
		var room := plan.rooms[randi() % plan.rooms.size()]
		var cell := FloorPlan.cell_at(room.middle + Vector3(randi_range(-6, 6), 0.0, randi_range(-6, 6)))
		if not plan.is_ground(cell):
			continue
		var at := plan.place_of(cell)
		var close := INF
		for who in living:
			close = minf(close, who.position.distance_to(at))
		if close > OUT_OF_SIGHT.x and close < minf(least, OUT_OF_SIGHT.y) and not _is_seen(at + Vector3.UP):
			least = close
			best = at
	return best


func _is_seen(at: Vector3) -> bool:
	return living.any(func(who: Fighter) -> bool: return Trace.is_clear(self, who.eyes(), at))
