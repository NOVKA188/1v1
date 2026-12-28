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
const SIZES: Array[Vector2i] = [Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(4, 3), Vector2i(3, 3)]
const FLOORS := 5
## Who lives on each floor if you come alone.
const CROWDS: Array[Dictionary] = [
	{MonsterKind.CRAWLER: 12},
	{MonsterKind.CRAWLER: 11, MonsterKind.STATUE: 3},
	{MonsterKind.CRAWLER: 12, MonsterKind.STATUE: 2, MonsterKind.THROWER: 4},
	{MonsterKind.CRAWLER: 12, MonsterKind.STATUE: 3, MonsterKind.THROWER: 3, MonsterKind.BRUTE: 3},
	{MonsterKind.CRAWLER: 14, MonsterKind.STATUE: 4, MonsterKind.THROWER: 4, MonsterKind.BRUTE: 3},
	{},
]
## Boxes of shots on each floor if you come alone, and so many more for each friend, as a share.
const SHOTS: Array[int] = [2, 3, 3, 4, 4]
const SHOTS_FOR_EACH_FRIEND := 0.75
## So many more for each one who comes along, as a share, but never more than this in all.
const FOR_EACH_FRIEND := 0.5
const MOST := 40
## This share of them is not there at first.
const LATER := 0.3
## Crawlers stay together in groups like this.
const PACK := 3

## From the middle of the elevator to that of the first room.
const FIRST_ROOM := 10.0
## The elevator is this wide inside, in metres.
const CABIN := 5
const HALL_HEIGHT := 9.0
## Chances for a door that nobody needs, and for a missing wall instead of a door.
const MORE_DOORS := 0.35
const HALLS := 0.25
## Whatever begins above this nobody runs into.
const HEAD_ROOM := 2.0
## How high it is where there is a wall up to the ceiling, and where there is no floor.
const WALL := 99.0
const HOLE := -99.0


## Where somebody waits, or something lies.
class Spot:
	var kind := 0
	var at := Vector3.ZERO
	## Nobody is there at first. They come from behind when nobody expects it.
	var comes_later := false

	func _init(what: int, where: Vector3, later := false) -> void:
		kind = what
		at = where
		comes_later = later


var number := 1
## How many play it, and how much help they need, from 0 to 2.
var people := 1
var help := 0
var theme: DepthTheme
var rooms: Array[RoomPlan] = []
var monsters: Array[Spot] = []
var supplies: Array[Spot] = []
## All whole metres that somebody can be on.
var area := Rect2i()

var _by_place: Dictionary[Vector2i, RoomPlan] = {}
var _size := Vector2i.ONE
var _chance := RandomNumberGenerator.new()
## How high it is there, for each whole metre.
var _heights := PackedFloat32Array()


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
	plan._chance.seed = hash([seed_number, which, "supplies"])
	plan._add_supplies()
	plan._chance.seed = hash([seed_number, which, "monsters"])
	plan._add_monsters(crowd)
	return plan


func is_bottom() -> bool:
	return number > FLOORS


## The first one that anybody gets into.
func entry() -> RoomPlan:
	return rooms[0]


## At the bottom there is only one, and this is its middle.
func middle_of_hall() -> Vector3:
	return Vector3(0.0, 0.0, -FIRST_ROOM - RoomPlan.PITCH)


func room_at(at: Vector3) -> RoomPlan:
	for room in rooms:
		if room.holds(at):
			return room
	return null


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
	var first := 1 if is_bottom() else _chance.randi() % _size.x
	for row in _size.y:
		for column in _size.x:
			var room := RoomPlan.new()
			room.place = Vector2i(column, row)
			room.middle = Vector3((column - first) * RoomPlan.PITCH, 0.0, -FIRST_ROOM - row * RoomPlan.PITCH)
			if is_bottom():
				room.height = HALL_HEIGHT
			_by_place[room.place] = room
	var corner := Vector2i(roundi(-first * RoomPlan.PITCH) - 7, roundi(-FIRST_ROOM - (_size.y - 1) * RoomPlan.PITCH) - 7)
	area = Rect2i(corner, Vector2i(roundi(_size.x * RoomPlan.PITCH) + 1, 4 - corner.y))
	var entry_room := _by_place[Vector2i(first, 0)]
	if is_bottom():
		_open_everything()
	else:
		_connect(entry_room)
	_measure_depth(entry_room)
	entry_room.doors[2] = Vector2(0.0, RoomPlan.DOOR)


func _next(room: RoomPlan, side: int) -> RoomPlan:
	return _by_place.get(room.place + RoomPlan.SIDES[side])


## Goes from room to room until all of them hang together. After that it adds doors until
## nobody can get stuck in a corner.
func _connect(from: RoomPlan) -> void:
	var reached: Array[RoomPlan] = [from]
	while reached.size() < _by_place.size():
		var room := reached[_chance.randi() % reached.size()]
		var side := _chance.randi() % 4
		var next := _next(room, side)
		if next and next not in reached:
			_open(room, side)
			reached.append(next)
	for room: RoomPlan in _by_place.values():
		for side in 2:
			if _next(room, side) and not room.doors.has(side) and _chance.randf() < MORE_DOORS:
				_open(room, side)
	for room: RoomPlan in _by_place.values():
		for side in 4:
			if room.doors.size() < 2 and _next(room, side) and not room.doors.has(side):
				_open(room, side)


func _open(room: RoomPlan, side: int) -> void:
	var is_hall := _chance.randf() < HALLS
	var along := _chance.randi_range(-1, 1) * 3.0
	_put_door(room, side, Vector2(0.0, RoomPlan.INSIDE) if is_hall else Vector2(along, RoomPlan.DOOR))


func _put_door(room: RoomPlan, side: int, door: Vector2) -> void:
	room.doors[side] = door
	_next(room, side).doors[(side + 2) % 4] = door


## The bottom is one big hall.
func _open_everything() -> void:
	for room: RoomPlan in _by_place.values():
		for side in 2:
			if _next(room, side):
				_put_door(room, side, Vector2(0.0, RoomPlan.INSIDE))


## The rooms come in the order in which somebody gets to them.
func _measure_depth(from: RoomPlan) -> void:
	from.depth = 1
	rooms = [from]
	var i := 0
	while i < rooms.size():
		for side: int in rooms[i].doors:
			var next := _next(rooms[i], side)
			if next.depth == 0:
				next.depth = rooms[i].depth + 1
				rooms.append(next)
		i += 1


# --- What stands in them --------------------------------------------------


## The first room is empty and has light.
func _furnish() -> void:
	_heights.resize(area.size.x * area.size.y)
	_heights.fill(WALL)
	_carve(Rect2(-CABIN * 0.5, -CABIN * 0.5, CABIN, CABIN))
	for room in rooms:
		if is_bottom():
			_add_posts(room)
			room.lamp = Lamp.NONE if room.place == Vector2i(1, 1) else Lamp.FLICKERS
		elif room != entry():
			room.furnish(_some_kind(room), theme, _chance)
			room.lamp = _some_lamp()
		_carve_room(room)
		if not _hangs_together(room):
			room.furnish(Kind.EMPTY, theme, _chance)
			_carve_room(room)
	entry().lamp = Lamp.STEADY


func _some_kind(room: RoomPlan) -> Kind:
	var kind: Kind = theme.rooms[_chance.randi() % theme.rooms.size()]
	if kind == Kind.GALLERY and not room.has_space_for_gallery(theme):
		kind = theme.rooms[0]
	return kind


## It gets darker the further down it is.
func _some_lamp() -> Lamp:
	var luck := _chance.randf()
	if luck < 0.42 - number * 0.05:
		return Lamp.STEADY
	return Lamp.FLICKERS if luck < 0.7 - number * 0.06 else Lamp.NONE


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


## Whether all doors of a room lead to each other inside of it, and nobody is shut in.
func _hangs_together(room: RoomPlan) -> bool:
	var ground := ground_of(room)
	var lane := room.lane(room.doors.keys()[0])
	var start := cell_at(room.middle + Vector3(lane.get_center().x, 0.0, lane.get_center().y))
	var reached: Dictionary[Vector2i, bool] = {start: true}
	var open: Array[Vector2i] = [start]
	while open:
		var cell: Vector2i = open.pop_back()
		for step in RoomPlan.SIDES:
			var next := cell + step
			if not reached.has(next) and next in ground:
				reached[next] = true
				open.append(next)
	return reached.size() == ground.size()


# --- Who lives there, and what there is to find ---------------------------


func _add_supplies() -> void:
	if is_bottom():
		for side: float in [-1.0, 1.0]:
			_lay(Supply.AMMO, rooms[0].middle + Vector3(side * 18.0, 0.0, -4.0))
			_lay(Supply.HEALTH, rooms[0].middle + Vector3(side * 18.0, 0.0, -24.0))
			_lay(Supply.AMMO, rooms[0].middle + Vector3(side * 5.0, 0.0, -32.0))
		return
	var ammo := roundi(SHOTS[number - 1] * (1.0 + SHOTS_FOR_EACH_FRIEND * (people - 1))) + help
	var health := 1 + (people + number) / 3 + help
	var far := rooms.filter(func(room: RoomPlan) -> bool: return room.depth > 1)
	for i in ammo + health:
		var room: RoomPlan = far[_chance.randi() % far.size()]
		far.erase(room)
		if far.is_empty():
			far = rooms.slice(1)
		_lay(Supply.AMMO if i < ammo else Supply.HEALTH, _hidden_place(room))


func _lay(what: Supply, at: Vector3) -> void:
	supplies.append(Spot.new(what, at))


## Up on a deck if there is one, else in a corner away from the doors.
func _hidden_place(room: RoomPlan) -> Vector3:
	var best := room.middle
	var most := -INF
	var from := cell_at(room.middle) - Vector2i.ONE * 5
	for i in 24:
		var cell := from + Vector2i(_chance.randi() % 11, _chance.randi() % 11)
		var high := height_of(cell)
		if high < 0.0 or high > RoomPlan.DECK or supplies.any(func(spot: Spot) -> bool: return cell_at(spot.at).distance_to(cell) < 3.0):
			continue
		if high > 0.0 and room.kind != Kind.GALLERY:
			continue
		var worth := high * 3.0
		for side: int in room.doors:
			var lane := room.lane(side)
			worth += minf(Vector2(cell).distance_to(Vector2(room.middle.x, room.middle.z) + lane.get_center()), 7.0) * 0.5
		if worth > most and _is_flat(cell):
			most = worth
			best = place_of(cell)
	return best


## All around it is as high as there.
func _is_flat(cell: Vector2i) -> bool:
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
	for kind: int in living:
		var count := maxi(roundi(living[kind] * share), 1)
		var later := roundi(count * LATER)
		var room: RoomPlan = null
		for i in count:
			if room == null or kind != MonsterKind.CRAWLER or i % PACK == 0:
				room = _room_for(kind)
			monsters.append(Spot.new(kind, _waiting_place(room), i >= count - later))


## Those who are slow or need space wait further away.
func _room_for(kind: int) -> RoomPlan:
	var closest := 2 if kind in [MonsterKind.CRAWLER, MonsterKind.STATUE] else 3
	var fitting := rooms.filter(func(room: RoomPlan) -> bool: return room.depth >= closest)
	return fitting[_chance.randi() % fitting.size()] if fitting else rooms.back()


func _waiting_place(room: RoomPlan) -> Vector3:
	var ground := ground_of(room)
	for attempt in 12:
		var cell := ground[_chance.randi() % ground.size()]
		if _is_flat(cell) and monsters.all(func(spot: Spot) -> bool: return cell_at(spot.at).distance_to(cell) >= 2.0):
			return place_of(cell)
	return place_of(ground[_chance.randi() % ground.size()])
