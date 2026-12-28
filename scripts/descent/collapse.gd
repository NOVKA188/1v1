class_name Collapse
extends Node3D
## The floor that falls into the deep once somebody has thrown its main switch. The rooms of the way
## out go one after the other, beginning at the switch, and each of them takes along all that hang
## on it. The rift comes after you quicker if you are far ahead, and gives you some time if you are
## not. So nobody can stay anywhere, but whoever keeps running gets there, and hears it right behind
## them all the way.
##
## The game that decides tells the others which rooms crack and which ones fall.

const Opponent := MatchRules.Opponent

## So many rooms of the way out crack or are gone, and so many are gone, in the game that decides.
signal went_on(cracked: int, fallen: int)
signal fell(room: RoomPlan)

## How quickly the rift comes, in m/s, if it is so many metres behind the last one of you who can
## stand. It may also be ahead of them. Whoever only runs gets 9 m in a second.
const PACES: Array[Vector2] = [Vector2(-12.0, 2.5), Vector2(0.0, 3.8), Vector2(8.0, 9.0), Vector2(20.0, 14.0), Vector2(40.0, 20.0)]
## How many times as quickly on each level.
const HURRIES := {Opponent.EASY: 0.8, Opponent.MEDIUM: 1.0, Opponent.HARD: 1.1, Opponent.EXTRA_HARD: 1.25}
## So many seconds after the switch it begins to come, from so many metres behind it. If nobody was
## on their feet, it waits a moment, too.
const RESTS := 2.0
const BEHIND := 12.0
const GETS_UP := 1.0
## A room cracks while the rift has fewer metres left to its way out, and falls once it gets there.
const CRACKS := 11.0
## How quickly a room falls, in m/s², which is a bit faster than you, how far it leans over
## meanwhile, in radians per second², and when it is out of sight, in seconds.
const FALLS := 30.0
const LEANS := 0.09
const OUT_OF_SIGHT := 2.4
## Whoever is this far down is gone, in metres. Below 10 m a fighter would be put back.
const DEEP := 8.0
## How hard it shakes somebody right there, and how far away nobody feels it, in metres.
const SHAKES := 0.6
const FELT := 34.0
## Once the elevator leaves, all that is left goes within so many seconds.
const TOGETHER := 0.9

## This game decides how far it is, and it comes so many times as quickly as usual.
var decides := true
var hurries := 1.0
## Rooms of the way out that crack or are gone, and only those that are gone.
var cracked := 0
var fallen := 0
var way_out: WayOut
var eye: GreatEye

var _plan: FloorPlan
var _ways: Ways
var _built: BuiltFloor
var _errand: Errand
var _lair: Lair
var _has_begun := false
var _elevator_left := false
var _wait := RESTS
## Seconds between two rooms once the elevator is on its way.
var _each := 0.0
## Where the rift is, as metres to the elevator.
var _rift := 0.0
## Those that hang on a room that is gone, and go right after it. One for each tick is enough work.
var _follow: Array[RoomPlan] = []
var _falling: Array[Fall] = []


## One room on its way down, with everything that was in it.
class Fall:
	var parts: Array[Node3D] = []
	var lean := Vector3.RIGHT
	var seconds := 0.0


func _init(built: BuiltFloor, ways: Ways, errand: Errand, lair: Lair) -> void:
	_plan = built.plan
	_built = built
	_ways = ways
	_errand = errand
	_lair = lair


## Nobody has to wait for the arrows once they run, so they are laid down before. They do not lead
## through any door that will jam.
func prepare() -> void:
	var jams := _built.doorman.cells_that_jam(_plan.escape)
	_ways.shut(jams)
	way_out = WayOut.new(_plan, _ways)
	_ways.shut(jams, false)
	way_out.hide()
	add_child(way_out)


## Somebody has thrown the switch. In a game that comes later, so many rooms are gone by then.
func begin(already := 0) -> void:
	_has_begun = true
	_errand.hide_cables()
	_built.doorman.jam(_plan.escape)
	_ways.shut(_built.doorman.cells_that_jam(_plan.escape))
	way_out.show()
	var deep := DeadlyPlace.new()
	deep.is_bare = true
	deep.size = Vector3(_plan.area.size.x + FELT, FELT, _plan.area.size.y + FELT)
	var middle := Vector2(_plan.area.get_center())
	deep.position = Vector3(middle.x, -DEEP, middle.y)
	add_child(deep)
	eye = GreatEye.new(_plan.number)
	eye.appear_below(_plan.room_of_switch().middle)
	add_child(eye)
	_rift = way_out.metres_from(_plan.errand.main_switch().stand()) + BEHIND
	cracked = mini(already, length())
	while fallen < cracked:
		_take_away(fallen)


func length() -> int:
	return _plan.escape.route.size()


## Nothing is left of the floor.
func is_over() -> bool:
	return _has_begun and fallen >= length()


## Nobody can get up there any more, or not for long.
func is_lost(at: Vector3) -> bool:
	var room := _plan.room_at(at)
	return _has_begun and room != null and _plan.escape.place_of(room) < cracked


## The closest place to those rooms where somebody can still stand. Everybody has one of their own.
func place_left(seat: int) -> Vector3:
	if cracked >= length():
		return Vector3(seat - 1.0, 0.0, 0.0)
	var room := _plan.escape.route[cracked]
	var ground := _plan.ground_of(room)
	var middle := FloorPlan.cell_at(room.middle)
	ground.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var nearer := a.distance_squared_to(middle) - b.distance_squared_to(middle)
		return nearer < 0 or nearer == 0 and a < b)
	return _plan.place_of(ground[mini(seat * 5, ground.size() - 1)])


## What the host has said: so many of them crack or are gone, and so many are gone.
func hear(how_many_crack: int, how_many_fell: int) -> void:
	while cracked < mini(how_many_crack, length()):
		_crack_next()
	while fallen < mini(how_many_fell, cracked):
		_let_fall(fallen)


## While nobody can stand, it waits.
func step(living: Array[Fighter], delta: float) -> void:
	if not decides or is_over():
		return
	_wait = maxf(_wait, GETS_UP) if living.is_empty() else _wait - delta
	if _wait > 0.0:
		return
	_rift -= pace_behind(_rift - _last_of(living)) * hurries * delta
	var before := cracked + fallen
	while cracked < length() and _rift <= _metres_after(cracked) + CRACKS:
		_crack_next()
	while fallen < cracked and _rift <= _metres_after(fallen):
		_let_fall(fallen)
	if cracked + fallen > before:
		went_on.emit(cracked, fallen)


static func pace_behind(gap: float) -> float:
	for i in range(1, PACES.size()):
		if gap < PACES[i].x:
			return remap(maxf(gap, PACES[0].x), PACES[i - 1].x, PACES[i].x, PACES[i - 1].y, PACES[i].y)
	return PACES[-1].y


## Metres that whoever is the furthest away still has to run.
func _last_of(living: Array[Fighter]) -> float:
	var most := 0.0
	for who in living:
		if not Elevator.holds(who.position):
			most = maxf(most, way_out.metres_from(who.position))
	return most


## Metres from the way out of that room to the elevator.
func _metres_after(place: int) -> float:
	return way_out.metres_after(_plan.escape.route[place])


## The elevator is on its way, and all that is left falls behind it.
func let_go() -> void:
	if not _has_begun or _elevator_left:
		return
	_elevator_left = true
	_each = TOGETHER / maxi(length() - fallen, 1)
	_wait = 0.0
	eye.rise()
	Effects.sound(self, Vector3(0.0, 0.0, -FELT * 0.5), preload("res://audio/all_falls.wav"), 2.0).unit_size = FELT


func _physics_process(delta: float) -> void:
	_wait += delta if _elevator_left else 0.0
	if _follow:
		_take_room(_follow.pop_front())
	while _elevator_left and _wait >= _each and fallen < length():
		_wait -= _each
		cracked = maxi(cracked, fallen + 1)
		_let_fall(fallen)
	for fall: Fall in _falling.duplicate():
		_go_down(fall, delta)


# --- One room -------------------------------------------------------------


func _crack_next() -> void:
	var place := cracked
	cracked += 1
	for room in _plan.escape.rooms_at(place):
		if _built.lamps.has(room):
			_built.lamps[room].go_out()
	var at := _plan.escape.route[place].middle
	Effects.sound(self, at + Vector3.UP * 2.0, preload("res://audio/room_cracks.wav"), -5.0, randf_range(0.9, 1.08)).unit_size = 12.0
	_shake(at, SHAKES * 0.6)


func _let_fall(place: int) -> void:
	_take_away(place)
	var at := _plan.escape.route[place].middle
	eye.follow(at)
	if not _elevator_left:
		Effects.sound(self, at, preload("res://audio/room_falls.wav"), 0.0, randf_range(0.88, 1.06)).unit_size = 14.0
		_shake(at, SHAKES)


## With all that hang on it.
func _take_away(place: int) -> void:
	fallen = place + 1
	way_out.forget(fallen)
	var rooms := _plan.escape.rooms_at(place)
	_take_room(rooms.pop_front())
	_follow.append_array(rooms)


func _take_room(room: RoomPlan) -> void:
	_ways.take_out(_plan.take_away(room))
	_lair.let_fall(room)
	var fall := Fall.new()
	fall.parts = _built.cut_loose(room)
	for chore in _errand.chores:
		if _plan.room_at(chore.position) == room:
			fall.parts.append(chore)
	if room == _plan.entry():
		fall.parts.append(_errand.board)
	fall.lean = Vector3.RIGHT.rotated(Vector3.UP, hash(room.place) % 628 * 0.01)
	_falling.append(fall)
	fell.emit(room)


func _shake(at: Vector3, strength: float) -> void:
	for who: Fighter in Nearby.all(Fighter.GROUP, self):
		var close := 1.0 - who.position.distance_to(at) / FELT
		if close > 0.0:
			who.shaken.emit(strength * close)


## The room itself comes first and leans over, and everything in it goes down along with it.
func _go_down(fall: Fall, delta: float) -> void:
	fall.seconds += delta
	var further := FALLS * fall.seconds * delta
	for part in fall.parts:
		part.position.y -= further
	fall.parts[0].basis = Basis(fall.lean, LEANS * fall.seconds * fall.seconds)
	if fall.seconds >= OUT_OF_SIGHT:
		for part in fall.parts:
			part.hide()
			part.process_mode = Node.PROCESS_MODE_DISABLED
			for sound: AudioStreamPlayer3D in part.find_children("*", "AudioStreamPlayer3D", true, false):
				sound.stop()
		_falling.erase(fall)
