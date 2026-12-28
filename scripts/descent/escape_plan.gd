class_name EscapePlan
extends RefCounted
## The way out of a floor below once somebody has thrown its main switch: from there, far away, back
## to the elevator. It takes its time and goes through no room twice, and all doors that would make
## it shorter jam. Behind you one room after the other falls into the deep, along with everything
## that hangs on it.

## How many rooms it goes through on each floor, if it finds a way like that. Somebody who runs and
## does nothing else gets through two of them in about three seconds.
const LENGTHS: Array[int] = [13, 16, 19, 22, 26]
const TRIES := 60

## From the room of the main switch to the first one of all. Empty at the bottom.
var route: Array[RoomPlan] = []

## The place in the route of every room. Those beside it hang on the last one of it that they lead
## to, so nobody in there is cut off before their time.
var _places: Dictionary[RoomPlan, int] = {}
## The side on which each room has its way out.
var _exits: Dictionary[RoomPlan, int] = {}


## As soon as it is known which rooms have doors to each other.
static func of(plan: FloorPlan, chance: RandomNumberGenerator) -> EscapePlan:
	var escape := EscapePlan.new()
	for i in TRIES:
		var way := _wander(plan, chance)
		if escape.route.is_empty() or _worth(way) > _worth(escape.route):
			escape.route = way
	escape.route.reverse()
	for i in range(escape.route.size() - 1, -1, -1):
		escape._hang_on(i, plan)
	return escape


## The place in the route of a room, or of the one that it hangs on. At the bottom nobody runs.
func place_of(room: RoomPlan) -> int:
	return _places.get(room, 0)


## All rooms, and each of them comes after the one that its way out leads to.
func in_order() -> Array[RoomPlan]:
	return _places.keys()


## All rooms that fall together with that one of the route.
func rooms_at(place: int) -> Array[RoomPlan]:
	return _places.keys().filter(func(room: RoomPlan) -> bool: return _places[room] == place)


## The door on that side leads to the elevator, sooner or later.
func exit_of(room: RoomPlan) -> int:
	return _exits[room]


## Nobody gets through between these two any more, because that would be shorter.
func jams(one: RoomPlan, other: RoomPlan) -> bool:
	var apart := absi(_places[one] - _places[other])
	return apart != (1 if one in route and other in route else 0)


# --- Finding it -----------------------------------------------------------


## From the elevator to anywhere, without going back.
static func _wander(plan: FloorPlan, chance: RandomNumberGenerator) -> Array[RoomPlan]:
	var way: Array[RoomPlan] = [plan.entry()]
	while way.size() < LENGTHS[plan.number - 1]:
		var here: RoomPlan = way.back()
		var ahead := here.doors.keys().filter(func(side: int) -> bool: return plan.neighbour(here, side) not in way)
		if ahead.is_empty():
			break
		way.append(plan.neighbour(here, ahead[chance.randi() % ahead.size()]))
	return way


## The longer the better, and then the further away from the elevator it begins.
static func _worth(way: Array[RoomPlan]) -> int:
	return way.size() * 100 + way.back().depth


## With all rooms behind it that hang on nothing yet, and that somebody gets to from there without
## following the route.
func _hang_on(place: int, plan: FloorPlan) -> void:
	var first := route[place]
	_places[first] = place
	_exits[first] = RoomPlan.BACK if place == route.size() - 1 else _side_of(first, route[place + 1])
	var open: Array[RoomPlan] = [first]
	while open:
		var room: RoomPlan = open.pop_front()
		for side: int in room.doors:
			var next := plan.neighbour(room, side)
			if not _places.has(next) and next not in route:
				_places[next] = place
				_exits[next] = _side_of(next, room)
				open.append(next)


static func _side_of(room: RoomPlan, next: RoomPlan) -> int:
	return RoomPlan.SIDES.find(next.place - room.place)
