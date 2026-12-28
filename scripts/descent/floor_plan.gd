class_name FloorPlan
extends RefCounted
## One floor below, worked out from a few numbers: its rooms, what stands in them, who lives
## there and what there is to find. The same numbers always make the same floor, so every game
## of a match can build it without sending it around.
##
## The elevator is always at the same place, in the middle of the world. Rooms lie ahead of it,
## that is towards -z. Every room has at least two doors, so there are no dead ends.

const Kind := RoomPlan.Kind
const Lamp := RoomPlan.Lamp
enum Supply { AMMO, HEALTH }

## Rooms next to each other, and behind each other. The last one is the bottom.
const SIZES: Array[Vector2i] = [Vector2i(5, 4), Vector2i(5, 5), Vector2i(6, 5), Vector2i(6, 6), Vector2i(7, 6), Vector2i(3, 3)]
const FLOORS := 5
## Who lives on each floor if you come alone.
const CROWDS: Array[Dictionary] = [
	{MonsterKind.CRAWLER: 21},
	{MonsterKind.CRAWLER: 21, MonsterKind.STATUE: 5},
	{MonsterKind.CRAWLER: 21, MonsterKind.STATUE: 4, MonsterKind.THROWER: 6},
	{MonsterKind.CRAWLER: 21, MonsterKind.STATUE: 4, MonsterKind.THROWER: 5, MonsterKind.BRUTE: 3},
	{MonsterKind.CRAWLER: 24, MonsterKind.STATUE: 5, MonsterKind.THROWER: 6, MonsterKind.BRUTE: 4},
	{},
]
## Boxes of shots on each floor if you come alone, and so many more for each friend, as a share.
const SHOTS: Array[int] = [3, 4, 4, 5, 5]
const SHOTS_FOR_EACH_FRIEND := 0.75
## So many more for each one who comes along, as a share, but never more than this in all.
const FOR_EACH_FRIEND := 0.5
const MOST := 60
## This share of them is there from the start, and this one only comes at the very end. All the
## others come bit by bit, with each thing that somebody does here.
const AT_FIRST := 0.55
const AT_LAST := 0.2
## Crawlers stay together in groups like this, and with every second friend there is one more in
## each of them.
const PACK := 3
## Nobody waits for you in so many rooms at both ends of the way out.
const HEAD_START := 3
## So many statues stand among those that are made of stone, as a share.
const AMONG_STONE := 0.7
## So many of these groups on each floor never sleep.
const ROAMING: Array[int] = [0, 1, 1, 2, 2]

## From the middle of the elevator to that of the first room.
const FIRST_ROOM := 10.0
## The elevator is this wide inside, in metres.
const CABIN := 5
const HALL_HEIGHT := 9.0
## How often the way goes on from where it has just got to. The more, the longer it winds around.
const WINDS := 0.75
## Chances for a door that nobody needs, and for a missing wall instead of a door.
const MORE_DOORS := 0.1
const HALLS := 0.25
## Chances for a hallway where there are two, three or four ways out, and the most that there are,
## as a share of all rooms.
const HALLWAYS: Array[float] = [0.45, 0.35, 0.2]
const MOST_HALLWAYS := 0.42
## Chances for a lamp, how much less that is on each floor, and for one that flickers. The lamps of
## a few rooms have power from the start.
const LAMPS := 0.62
const FEWER_LAMPS := 0.03
const FLICKERS := 0.12
const OWN_POWER := 0.13
## At least this much of what belongs to a room has space in it, as a share. And it would be nothing
## to look for the best one of more rooms than that.
const ENOUGH := 0.62
const LOOKS_AT := 6
## Nobody gets into a corner that is shut off and has at most so many whole metres.
const POCKET := 10
## Whoever tells what has happened is at least so many rooms away from the elevator.
const TELLS_FROM := 4
## Whatever begins above this nobody runs into.
const HEAD_ROOM := 2.0
## How high it is where there is a wall up to the ceiling, and where there is no floor.
const WALL := 99.0
const HOLE := -99.0


## Where somebody waits, or something lies.
class Spot:
	var kind := 0
	var at := Vector3.ZERO
	## Whoever has a number here is not there at first. They come from out of sight along with that
	## many things that somebody has done, and those with the highest once all of it is done.
	var wave := 0
	## They never sleep, and go from room to room instead.
	var roams := false

	func _init(what: int, where: Vector3, comes_with := 0) -> void:
		kind = what
		at = where
		wave = comes_with


var number := 1
## How many play it, and how much help they need, from 0 to 2.
var people := 1
var help := 0
var theme: DepthTheme
var rooms: Array[RoomPlan] = []
## The way back to the elevator once there is nothing left to do.
var escape := EscapePlan.new()
## What there is to do before the elevator goes on.
var errand: ErrandPlan
var monsters: Array[Spot] = []
var supplies: Array[Spot] = []
## What there is to look at and nothing more.
var dressing: Dressing
var fittings: Fittings
## All whole metres that somebody can be on.
var area := Rect2i()

var _by_place: Dictionary[Vector2i, RoomPlan] = {}
var _size := Vector2i.ONE
## The column of the first room.
var _first := 0
var _chance := RandomNumberGenerator.new()
## How high it is there, for each whole metre.
var _heights := PackedFloat32Array()
## How many groups wait in each room.
var _groups: Dictionary[RoomPlan, int] = {}
## Those that have fallen into the deep.
var _gone: Dictionary[RoomPlan, bool] = {}


## The crowd is how many times as many monsters as usual there are.
static func of(seed_number: int, which: int, how_many := 1, crowd := 1.0, needs := 0) -> FloorPlan:
	var plan := FloorPlan.new()
	plan.number = which
	plan.people = how_many
	plan.help = needs
	plan._chance.seed = hash([seed_number, which])
	plan.theme = DepthTheme.of(which)
	plan._lay_out()
	plan._furnish()
	# The number of people must not change the rooms, or the crowd what there is to find.
	plan._chance.seed = hash([seed_number, which, "errand"])
	plan.errand = ErrandPlan.of(plan, seed_number, plan._chance)
	plan._chance.seed = hash([seed_number, which, "dressing"])
	plan.dressing = Dressing.new(plan, plan._chance)
	plan.dressing.add_statues()
	plan._chance.seed = hash([seed_number, which, "supplies"])
	plan._add_supplies()
	plan._chance.seed = hash([seed_number, which, "monsters"])
	plan._add_monsters(crowd)
	plan._chance.seed = hash([seed_number, which, "looks"])
	plan.fittings = Fittings.new(plan, plan._chance)
	if not plan.is_bottom():
		plan.dressing.add_those_who_were_here()
		plan.dressing.change_lamps()
	return plan


## Adds all that there is only to look at. That takes a while, so it is for whoever builds the room.
## All games have to do it in the order of the rooms, or they do not look the same.
func dress(room: RoomPlan) -> void:
	if room.purpose:
		room.add_looks(theme)
	if not is_bottom():
		var look := look_of(room)
		if look:
			Lining.line(room, look)
		Lining.name_doors(self, room)
		if room == entry():
			Lining.name_floor(room, theme)
		fittings.fit(room)
	if room != entry():
		dressing.leave_traces(room)


## What it was for tells what its ground and its walls look like. All others look like the hallways.
func look_of(room: RoomPlan) -> Purpose:
	return room.purpose if room.purpose else theme.ways


func is_bottom() -> bool:
	return number > FLOORS


## The first one that anybody gets into.
func entry() -> RoomPlan:
	return rooms[0]


## Where the way out begins, or null at the bottom.
func room_of_switch() -> RoomPlan:
	return null if is_bottom() else escape.route[0]


## At the bottom there is only one, and this is its middle.
func middle_of_hall() -> Vector3:
	return Vector3(0.0, 0.0, -FIRST_ROOM - RoomPlan.PITCH)


## All of it, from the bottoms of its holes to its highest ceiling.
func box() -> AABB:
	var low := Vector3(area.position.x, -RoomPlan.DEEP, area.position.y)
	return AABB(low, Vector3(area.size.x, RoomPlan.DEEP + HALL_HEIGHT, area.size.y))


func room_at(at: Vector3) -> RoomPlan:
	return _by_place.get(Vector2i(roundi(at.x / RoomPlan.PITCH) + _first, roundi((-FIRST_ROOM - at.z) / RoomPlan.PITCH)))


## Whoever is in the elevator is as good as in the first room.
func room_near(at: Vector3) -> RoomPlan:
	var room := room_at(at)
	return room if room else entry()


## Metres that a noise goes to get there. It does not get through walls, only through doors. INF
## if that is too far.
func way_of_noise(from: Vector3, to: Vector3, most: float) -> float:
	return _way_through(room_near(from), from, room_near(to), to, most, null)


func _way_through(room: RoomPlan, from: Vector3, last: RoomPlan, to: Vector3, most: float, before: RoomPlan) -> float:
	var straight := from.distance_to(to)
	if straight > most:
		return INF
	if room == last:
		return straight
	var least := INF
	for side: int in room.doors:
		var next := neighbour(room, side)
		if next == null or next == before:
			continue
		var door := room.through(side, from, to)
		var way := from.distance_to(door)
		least = minf(least, way + _way_through(next, door, last, to, most - way, room))
	return least


static func cell_at(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x), roundi(at.z))


## How high somebody stands on that whole metre.
func height_of(cell: Vector2i) -> float:
	return _heights[_index(cell)] if area.has_point(cell) else WALL


## How high it is right at that point. Ramps go up bit by bit, and all the rest has edges.
func ground_at(at: Vector3) -> float:
	var cell := cell_at(at)
	var here := height_of(cell)
	var aside := Vector2(at.x - cell.x, at.z - cell.y)
	return here + _rise(cell + Vector2i(1 if aside.x > 0.0 else -1, 0), here) * absf(aside.x)\
			+ _rise(cell + Vector2i(0, 1 if aside.y > 0.0 else -1), here) * absf(aside.y)


func _rise(next: Vector2i, here: float) -> float:
	var more := height_of(next) - here
	return more if absf(more) <= Ways.STEP else 0.0


func is_ground(cell: Vector2i) -> bool:
	return absf(height_of(cell)) < 0.1


func place_of(cell: Vector2i) -> Vector3:
	return Vector3(cell.x, height_of(cell), cell.y)


## It falls into the deep, with everything that stands in it and the ground below its doors. Returns
## all whole metres that are gone with it.
func take_away(room: RoomPlan) -> Array[Vector2i]:
	_gone[room] = true
	var middle := cell_at(room.middle)
	var cells: Array[Vector2i] = []
	for z in range(-7, 8):
		for x in range(-7, 8):
			var cell := middle + Vector2i(x, z)
			var is_inside := maxi(absi(x), absi(z)) < 7
			if area.has_point(cell) and (is_inside or height_of(cell) < WALL):
				_heights[_index(cell)] = HOLE
				cells.append(cell)
	return cells


func is_gone(room: RoomPlan) -> bool:
	return _gone.has(room)


## All rooms that somebody gets to from there through so many doors, without the first one.
func rooms_around(room: RoomPlan, doors: int) -> Array[RoomPlan]:
	var found: Array[RoomPlan] = [room]
	var from := 0
	for door in doors:
		for i in range(from, found.size()):
			from += 1
			for side: int in found[i].doors:
				var next := neighbour(found[i], side)
				if next and next not in found and not is_gone(next):
					found.append(next)
	return found.slice(1)


## Any place in there that is open ground, or its middle if nothing is left of it. Every game would
## find another one.
func some_ground_in(room: RoomPlan) -> Vector3:
	return room.middle if is_gone(room) else place_of(ground_of(room).pick_random())


## Any whole metre in there, whether there is something or not.
func somewhere_in(room: RoomPlan, chance: RandomNumberGenerator) -> Vector3:
	return place_of(cell_at(room.middle) + Vector2i(chance.randi_range(-6, 6), chance.randi_range(-6, 6)))


## Whether there is only ground, and nothing next to it either.
func is_open(at: Vector3) -> bool:
	return is_ground(cell_at(at)) and is_flat(cell_at(at))


## Whether there is a wall and nothing else, so wide, and open ground in front of it.
func has_bare_wall(place: Transform3D, wide: float) -> bool:
	var steps := ceili(wide)
	for i in steps + 1:
		var x := wide * (float(i) / steps - 0.5)
		if height_of(cell_at(place * Vector3(x, 0.0, -0.5))) != WALL or not is_ground(cell_at(place * Vector3(x, 0.0, 0.5))):
			return false
	return true


## All whole metres of a room that are open ground.
func ground_of(room: RoomPlan) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var from := cell_at(room.middle) - Vector2i.ONE * 6
	for z in 13:
		for x in 13:
			if is_ground(from + Vector2i(x, z)):
				found.append(from + Vector2i(x, z))
	return found


# --- Rooms and doors ------------------------------------------------------


func _lay_out() -> void:
	_size = SIZES[number - 1]
	_first = 1 if is_bottom() else _chance.randi() % _size.x
	for row in _size.y:
		for column in _size.x:
			var room := RoomPlan.new()
			room.place = Vector2i(column, row)
			room.middle = Vector3((column - _first) * RoomPlan.PITCH, 0.0, -FIRST_ROOM - row * RoomPlan.PITCH)
			if is_bottom():
				room.height = HALL_HEIGHT
			_by_place[room.place] = room
	var corner := Vector2i(roundi(-_first * RoomPlan.PITCH) - 7, roundi(-FIRST_ROOM - (_size.y - 1) * RoomPlan.PITCH) - 7)
	area = Rect2i(corner, Vector2i(roundi(_size.x * RoomPlan.PITCH) + 1, 4 - corner.y))
	var entry_room := _by_place[Vector2i(_first, 0)]
	if is_bottom():
		_open_everything()
		_measure_depth(entry_room)
	else:
		_connect(entry_room)
		_measure_depth(entry_room)
		escape = EscapePlan.of(self, _chance)
		_choose_hallways()
		_shape_doors()
	entry_room.doors[RoomPlan.BACK] = Vector2(0.0, RoomPlan.DOOR)


## Whatever is next to it on that side, with or without a door in between. Null at the edge.
func neighbour(room: RoomPlan, side: int) -> RoomPlan:
	return _by_place.get(room.place + RoomPlan.SIDES[side])


## Goes from room to room until all of them hang together, most of the time on from the newest one.
## After that it adds doors until nobody can get stuck in a corner, and a few more. What the doors
## look like is for later.
func _connect(from: RoomPlan) -> void:
	var reached: Dictionary[RoomPlan, bool] = {from: true}
	var open: Array[RoomPlan] = [from]
	while open:
		var room: RoomPlan = open.back() if _chance.randf() < WINDS else open[_chance.randi() % open.size()]
		var ahead := range(4).filter(func(side: int) -> bool: return neighbour(room, side) != null and not reached.has(neighbour(room, side)))
		if ahead.is_empty():
			open.erase(room)
			continue
		var side: int = ahead[_chance.randi() % ahead.size()]
		_put_door(room, side, Vector2.ZERO)
		reached[neighbour(room, side)] = true
		open.append(neighbour(room, side))
	for room: RoomPlan in _by_place.values():
		for side in 2:
			if neighbour(room, side) and _chance.randf() < MORE_DOORS:
				_put_door(room, side, Vector2.ZERO)
	for room: RoomPlan in _by_place.values():
		var first := _chance.randi() % 4
		for more in 4:
			var side := (first + more) % 4
			if room.doors.size() < 2 and neighbour(room, side):
				_put_door(room, side, Vector2.ZERO)


## But not at either end of the way out.
func _choose_hallways() -> void:
	var left := floori(_by_place.size() * MOST_HALLWAYS)
	for room: RoomPlan in _by_place.values():
		var is_free := room != entry() and room != room_of_switch()
		if is_free and left > 0 and _chance.randf() < HALLWAYS[room.doors.size() - 2]:
			room.kind = Kind.HALLWAY
			room.height = RoomPlan.HALLWAY_HEIGHT
			left -= 1


func _shape_doors() -> void:
	for room: RoomPlan in _by_place.values():
		for side in 2:
			if room.doors.has(side):
				_put_door(room, side, _some_door(room, neighbour(room, side)))


## One hallway goes on into the next without a door in between, unless somebody has to be kept from
## going there later. The rooms at both ends of the way out have all of their walls.
func _some_door(room: RoomPlan, next: RoomPlan) -> Vector2:
	var jams := escape.jams(room, next)
	if room.is_hallway() or next.is_hallway():
		var is_open := room.is_hallway() and next.is_hallway() and not jams
		return Vector2(0.0, RoomPlan.HALLWAY if is_open else RoomPlan.DOOR)
	if _chance.randf() < HALLS and not jams and _is_for_something(room) and _is_for_something(next):
		return Vector2(0.0, RoomPlan.INSIDE)
	return Vector2(_chance.randi_range(-1, 1) * 3.0, RoomPlan.DOOR)


## Neither a hallway nor one of the ends of the way out.
func _is_for_something(room: RoomPlan) -> bool:
	return not room.is_hallway() and room != entry() and room != room_of_switch()


func _put_door(room: RoomPlan, side: int, door: Vector2) -> void:
	room.doors[side] = door
	neighbour(room, side).doors[(side + 2) % 4] = door


## The bottom is one big hall.
func _open_everything() -> void:
	for room: RoomPlan in _by_place.values():
		for side in 2:
			if neighbour(room, side):
				_put_door(room, side, Vector2(0.0, RoomPlan.INSIDE))


## The rooms come in the order in which somebody gets to them.
func _measure_depth(from: RoomPlan) -> void:
	from.depth = 1
	rooms = [from]
	var i := 0
	while i < rooms.size():
		for side: int in rooms[i].doors:
			var next := neighbour(rooms[i], side)
			if next.depth == 0:
				next.depth = rooms[i].depth + 1
				rooms.append(next)
		i += 1


# --- What stands in them --------------------------------------------------


## The first room is empty and has light. In the one with the main switch there is nothing else.
func _furnish() -> void:
	_heights.resize(area.size.x * area.size.y)
	_heights.fill(WALL)
	_carve(Rect2(-CABIN * 0.5, -CABIN * 0.5, CABIN, CABIN))
	for room in rooms:
		if is_bottom():
			_add_posts(room)
			room.lamp = Lamp.NONE if room.place == Vector2i(1, 1) else Lamp.FLICKERS
		elif room.is_hallway():
			room.become_hallway(theme)
		_carve_room(room)
	if not is_bottom():
		_give_purposes()
		for room in rooms:
			_hang_lamp(room)
	entry().lamp = Lamp.STEADY


## Each purpose is there once before one of them is there again. Without a wall in between, two rooms
## are for the same.
func _give_purposes() -> void:
	var left := rooms.filter(_is_for_something)
	left.erase(_furnish_the_one_that_tells(left))
	var bag: Array[Purpose] = []
	while left:
		var group := _open_from(left[0])
		left = left.filter(func(room: RoomPlan) -> bool: return room not in group)
		if bag.is_empty():
			bag = _all_purposes()
		if not _give_one_of(bag, group):
			_give_one_of(_all_purposes(), group)


## In any order.
func _all_purposes() -> Array[Purpose]:
	var all := theme.purposes.filter(func(purpose: Purpose) -> bool: return not purpose.tells)
	for i in all.size():
		var other := _chance.randi_range(i, all.size() - 1)
		var purpose: Purpose = all[i]
		all[i] = all[other]
		all[other] = purpose
	return all


## The first one that fits is not in there any more afterwards. If there is none, nothing stands in
## those rooms.
func _give_one_of(bag: Array[Purpose], group: Array[RoomPlan]) -> bool:
	for purpose in bag:
		if group.all(func(room: RoomPlan) -> bool: return _give(room, purpose) >= (1.0 if purpose.needs_all else ENOUGH)):
			bag.erase(purpose)
			return true
	for room in group:
		room.clear_out()
		_carve_room(room)
	return false


## Tells how much of it has space there, or nothing if somebody would be shut in.
func _give(room: RoomPlan, purpose: Purpose) -> float:
	var share := room.furnish(purpose, theme, _chance)
	_carve_room(room)
	return share if _shut_pockets(room) else 0.0


## Further in, and in the one of a few rooms where most of it has space.
func _furnish_the_one_that_tells(among: Array[RoomPlan]) -> RoomPlan:
	var telling := theme.purposes.filter(func(purpose: Purpose) -> bool: return purpose.tells)
	var fitting := among.filter(func(room: RoomPlan) -> bool: return room.depth >= TELLS_FROM and _open_from(room).size() == 1)
	if telling.is_empty() or fitting.is_empty():
		return null
	var purpose: Purpose = telling[_chance.randi() % telling.size()]
	var best: RoomPlan = null
	var most := 0.0
	for i in mini(LOOKS_AT, fitting.size()):
		var room: RoomPlan = fitting.pop_at(_chance.randi() % fitting.size())
		var share := _give(room, purpose)
		if share > most:
			most = share
			best = room
		room.clear_out()
		_carve_room(room)
	if best:
		_give(best, purpose)
	return best


## All rooms that hang together with that one without a wall in between, and itself.
func _open_from(room: RoomPlan) -> Array[RoomPlan]:
	var found: Array[RoomPlan] = [room]
	for one in found:
		for side: int in one.doors:
			if one.doors[side].y == RoomPlan.INSIDE and neighbour(one, side) not in found:
				found.append(neighbour(one, side))
	return found


## It gets darker the further down it is. Most of them do not work until somebody does something
## about it, and those that do are on their last legs.
func _hang_lamp(room: RoomPlan) -> void:
	var luck := _chance.randf()
	room.has_own_power = luck < OWN_POWER
	if room.has_own_power or luck > 1.0 - FLICKERS:
		room.lamp = Lamp.FLICKERS
	elif luck < LAMPS - number * FEWER_LAMPS:
		room.lamp = Lamp.STEADY


## Thick ones carry the hall at the bottom, where four of its rooms meet. Whoever stands
## behind one is out of sight.
func _add_posts(room: RoomPlan) -> void:
	if room.place.x < _size.x - 1 and room.place.y < _size.y - 1:
		var post := RoomPiece.new(room.middle + Vector3(1.0, 0.0, -1.0) * RoomPlan.PITCH * 0.5, Vector3(3.0, HALL_HEIGHT, 3.0), theme.wall)
		room.pieces.append(post)


func _index(cell: Vector2i) -> int:
	return (cell.y - area.position.y) * area.size.x + cell.x - area.position.x


## The whole metres that a piece of ground touches, by more than a hair.
static func _cells_in(ground: Rect2) -> Rect2i:
	var from := Vector2i(floori(ground.position.x + 0.501), floori(ground.position.y + 0.501))
	return Rect2i(from, Vector2i(ceili(ground.end.x - 0.501), ceili(ground.end.y - 0.501)) - from + Vector2i.ONE)


## Makes all of them this high, or with a floor they already have, no lower than they are.
func _raise(ground: Rect2, high: Callable, at_least := false) -> void:
	var cells := _cells_in(ground).intersection(area)
	for z in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			var i := _index(Vector2i(x, z))
			var here: float = high.call(Vector2(x, z))
			_heights[i] = maxf(_heights[i], here) if at_least else here


func _carve(ground: Rect2) -> void:
	_raise(ground, func(_at: Vector2) -> float: return 0.0)


func _carve_room(room: RoomPlan) -> void:
	var middle := Vector2(room.middle.x, room.middle.z)
	_carve(Rect2(middle - Vector2.ONE * RoomPlan.INSIDE * 0.5, Vector2.ONE * RoomPlan.INSIDE))
	for side: int in room.doors:
		var lane := room.lane(side)
		lane.position += middle
		# One metre further out is the wall that the door is in.
		_carve(lane.merge(Rect2(lane.position + Vector2(RoomPlan.SIDES[side]) * Vector2(1.0, -1.0), lane.size)))
	for hole in room.holes:
		_raise(hole, func(_at: Vector2) -> float: return HOLE)
	for piece in room.pieces:
		if piece.solid and piece.at.y < HEAD_ROOM and piece.top() > -0.1:
			_raise(piece.ground(), piece.height_at if piece.top() < room.height else func(_at: Vector2) -> float: return WALL, true)


## Puts something more into a room, unless that would shut somebody in. Tells whether it is there.
func put_in(room: RoomPlan, piece: RoomPiece) -> bool:
	var before := _heights.duplicate()
	_raise(piece.ground(), piece.height_at, true)
	if not _hangs_together(room):
		_heights = before
		return false
	room.pieces.append(piece)
	return true


## Whether all doors of a room lead to each other inside of it, and nobody is shut in.
func _hangs_together(room: RoomPlan) -> bool:
	return room.is_hallway() or room.kind == Kind.EMPTY or _shut_off(room).is_empty()


## What little of it nobody gets to counts as wall from then on. Tells whether that was enough.
func _shut_pockets(room: RoomPlan) -> bool:
	var cells := _shut_off(room)
	if cells.size() > POCKET:
		return false
	for cell in cells:
		_heights[_index(cell)] = WALL
	return true


## All open ground in there that nobody who walks gets to from one of its doors.
func _shut_off(room: RoomPlan) -> Array[Vector2i]:
	var lane := room.lane(room.doors.keys()[0])
	var start := cell_at(room.middle + Vector3(lane.get_center().x, 0.0, lane.get_center().y))
	var inside := Rect2i(cell_at(room.middle) - Vector2i.ONE * 6, Vector2i.ONE * 13)
	var reached: Dictionary[Vector2i, bool] = {start: true}
	var open: Array[Vector2i] = [start]
	while open:
		var cell: Vector2i = open.pop_back()
		var high := height_of(cell)
		for step in RoomPlan.SIDES:
			var next := cell + step
			if inside.has_point(next) and not reached.has(next) and absf(height_of(next) - high) <= Ways.STEP:
				reached[next] = true
				open.append(next)
	return ground_of(room).filter(func(cell: Vector2i) -> bool: return not reached.has(cell))


# --- Who lives there, and what there is to find ---------------------------


func _add_supplies() -> void:
	if is_bottom():
		for side: float in [-1.0, 1.0]:
			_lay(Supply.AMMO, rooms[0].middle + Vector3(side * 18.0, 0.0, -4.0))
			_lay(Supply.HEALTH, rooms[0].middle + Vector3(side * 18.0, 0.0, -24.0))
			_lay(Supply.AMMO, rooms[0].middle + Vector3(side * 5.0, 0.0, -32.0))
		return
	var ammo := roundi(SHOTS[number - 1] * (1.0 + SHOTS_FOR_EACH_FRIEND * (people - 1))) + help
	var health := 2 + (people + number) / 4 + help
	var far: Array[RoomPlan] = []
	for i in ammo + health:
		if far.is_empty():
			# Something to do has the best place in its room for itself.
			far = rooms_from(2).filter(func(room: RoomPlan) -> bool:
				return errand.jobs.all(func(job: ErrandPlan.Job) -> bool: return job.room != room))
		var room: RoomPlan = far[_chance.randi() % far.size()]
		far.erase(room)
		_lay(Supply.AMMO if i < ammo else Supply.HEALTH, hidden_place(room))


## Those that are at least so deep. Nobody waits in a hallway, and nothing lies there, nor where the
## main switch is.
func rooms_from(depth: int) -> Array[RoomPlan]:
	return rooms.filter(func(room: RoomPlan) -> bool:
		return room.depth >= depth and not room.is_hallway() and room != room_of_switch())


func _lay(what: Supply, at: Vector3) -> void:
	supplies.append(Spot.new(what, at))


## Up on a deck if there is one, else in a corner away from the doors.
func hidden_place(room: RoomPlan) -> Vector3:
	var best := room.middle
	var most := -INF
	var from := cell_at(room.middle) - Vector2i.ONE * 5
	for i in 24:
		var cell := from + Vector2i(_chance.randi() % 11, _chance.randi() % 11)
		var high := height_of(cell)
		var is_up := room.purpose and room.purpose.has_deck and absf(high - RoomPlan.DECK) < 0.1
		if not is_up and not is_ground(cell) or supplies.any(func(spot: Spot) -> bool: return cell_at(spot.at).distance_to(cell) < 3.0):
			continue
		var worth := high * 3.0
		for side: int in room.doors:
			var lane := room.lane(side)
			worth += minf(Vector2(cell).distance_to(Vector2(room.middle.x, room.middle.z) + lane.get_center()), 7.0) * 0.5
		if worth > most and is_flat(cell):
			most = worth
			best = place_of(cell)
	return best


## All around it is as high as there.
func is_flat(cell: Vector2i) -> bool:
	return RoomPlan.SIDES.all(func(step: Vector2i) -> bool: return absf(height_of(cell + step) - height_of(cell)) < 0.1)


func _add_monsters(crowd: float) -> void:
	if is_bottom():
		monsters.append(Spot.new(MonsterKind.GIANT, middle_of_hall()))
		return
	var living: Dictionary = CROWDS[number - 1]
	var share := crowd * (1.0 + FOR_EACH_FRIEND * (people - 1))
	var all := 0.0
	for kind: int in living:
		all += living[kind] * share
	share *= minf(MOST / maxf(all, 1.0), 1.0)
	var with_steps := 0
	for kind: int in living:
		var count := maxi(roundi(living[kind] * share), 1)
		var here := ceili(count * AT_FIRST)
		var at_last := roundi(count * AT_LAST)
		var pack := PACK + people / 2 if kind == MonsterKind.CRAWLER else 1
		var room: RoomPlan = null
		for i in count:
			if i % pack == 0 or i >= here:
				room = _room_on_the_way() if i >= count - at_last else _room_for(kind)
				if i < here:
					_groups[room] = _groups.get(room, 0) + 1
			var spot := Spot.new(kind, _waiting_place(room))
			spot.roams = kind == MonsterKind.CRAWLER and i < mini(ROAMING[number - 1] * pack, here)
			if i >= count - at_last:
				spot.wave = errand.jobs.size() + 1
			elif i >= here:
				# Between the last thing and the main switch it stays quiet.
				spot.wave = with_steps % maxi(errand.jobs.size() - 2, 1) + 1
				with_steps += 1
			monsters.append(spot)


## One of those that have the least in them, so that the whole floor is lived in. Those who are
## slow or need space wait further away.
func _room_for(kind: int) -> RoomPlan:
	var fitting := rooms_from(3 if kind in [MonsterKind.CRAWLER, MonsterKind.STATUE] else 4)
	if kind == MonsterKind.STATUE and _chance.randf() < AMONG_STONE:
		var among := fitting.filter(dressing.has_statue)
		fitting = among if among else fitting
	var fewest: int = fitting.map(func(room: RoomPlan) -> int: return _groups.get(room, 0)).min()
	fitting = fitting.filter(func(room: RoomPlan) -> bool: return _groups.get(room, 0) == fewest)
	return fitting[_chance.randi() % fitting.size()]


## Those who come last do so while you run, so you meet them somewhere between both ends of the way
## out.
func _room_on_the_way() -> RoomPlan:
	var between := escape.route.slice(HEAD_START, -HEAD_START).filter(func(room: RoomPlan) -> bool: return not room.is_hallway())
	return between[_chance.randi() % between.size()] if between else escape.route[escape.route.size() / 2]


func _waiting_place(room: RoomPlan) -> Vector3:
	var from := cell_at(room.middle) - Vector2i.ONE * 6
	for attempt in 40:
		var cell := from + Vector2i(_chance.randi() % 13, _chance.randi() % 13)
		if is_ground(cell) and is_flat(cell) and monsters.all(func(spot: Spot) -> bool: return cell_at(spot.at).distance_to(cell) >= 2.0):
			return place_of(cell)
	var ground := ground_of(room)
	return place_of(ground[_chance.randi() % ground.size()])
