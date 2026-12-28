extends "res://tests/test_case.gd"
## The way out of a floor below: from the main switch, far away, back to the elevator and through no
## room twice. It comes out of a number like everything else there, so a few dozen floors are tried.

const SEEDS := 14
## Rooms that it goes through at the least on each floor, no matter how the doors turn out.
const LEAST: Array[int] = [11, 12, 14, 17, 19]

static var _plans: Array[FloorPlan] = []


func prepare() -> void:
	await super()
	if _plans.is_empty():
		for seed_number in SEEDS:
			for number in range(1, FloorPlan.FLOORS + 1):
				_plans.append(FloorPlan.of(seed_number, number))


## All pairs of rooms with a door in between.
func _pairs(plan: FloorPlan) -> Array[Array]:
	var pairs: Array[Array] = []
	for room in plan.rooms:
		for side in 2:
			if room.doors.has(side):
				pairs.append([room, plan.neighbour(room, side)])
	return pairs


func test_it_leads_from_the_main_switch_to_the_elevator() -> void:
	for plan in _plans:
		var route := plan.escape.route
		_check(route[0] == plan.room_of_switch() and route[0] == plan.errand.main_switch().room, "it begins where the switch is")
		_check(route[-1] == plan.entry(), "it ends in the first room")
		for i in route.size():
			_check(route.find(route[i]) == i, "no room comes twice")
			if i > 0:
				var side := RoomPlan.SIDES.find(route[i].place - route[i - 1].place)
				_check(route[i - 1].doors.has(side), "there is a door to the next one")


func test_it_is_long_and_gets_longer_with_each_floor() -> void:
	var lengths := {}
	for plan in _plans:
		var length := plan.escape.route.size()
		_check(length >= LEAST[plan.number - 1] and length <= EscapePlan.LENGTHS[plan.number - 1], "%d rooms on floor %d" % [length, plan.number])
		lengths[plan.number] = lengths.get(plan.number, 0) + length
	for number in range(2, FloorPlan.FLOORS + 1):
		_check(lengths[number] > lengths[number - 1], "floor %d has the longer way" % number)


func test_every_room_has_a_way_out() -> void:
	for plan in _plans:
		_check(plan.escape.in_order().size() == plan.rooms.size(), "all rooms belong to it")
		for room in plan.rooms:
			var here := room
			var steps := 0
			while here != plan.entry() and steps < plan.rooms.size():
				var next := plan.neighbour(here, plan.escape.exit_of(here))
				var further := plan.escape.place_of(next) - plan.escape.place_of(here)
				_check(further == (1 if here in plan.escape.route else 0), "nobody goes back, and nobody is cut off before their time")
				_check(not plan.escape.jams(here, next), "and that door works")
				here = next
				steps += 1
			_check(here == plan.entry(), "it ends at the elevator")


func test_every_shorter_way_is_shut() -> void:
	for plan in _plans:
		var next: Dictionary[RoomPlan, Array] = {}
		for pair in _pairs(plan):
			if plan.escape.jams(pair[0], pair[1]):
				var side := RoomPlan.SIDES.find(pair[1].place - pair[0].place)
				_check(pair[0].doors[side].y == RoomPlan.DOOR, "only a real door can jam")
			else:
				next.get_or_add(pair[0], []).append(pair[1])
				next.get_or_add(pair[1], []).append(pair[0])
		var steps: Dictionary[RoomPlan, int] = {plan.room_of_switch(): 0}
		var open: Array[RoomPlan] = [plan.room_of_switch()]
		while open:
			var room: RoomPlan = open.pop_front()
			for other: RoomPlan in next[room]:
				if not steps.has(other):
					steps[other] = steps[room] + 1
					open.append(other)
		_check(steps[plan.entry()] == plan.escape.route.size() - 1, "%d doors on floor %d" % [steps[plan.entry()], plan.number])


func test_where_the_switch_is_there_is_nothing_else() -> void:
	for plan in _plans:
		var room := plan.room_of_switch()
		var in_the_way := room.pieces.filter(func(piece: RoomPiece) -> bool: return piece.at.distance_to(room.middle) < 4.0)
		_check(room.kind == RoomPlan.Kind.EMPTY and in_the_way.size() == 1, "only the switch stands there")
		_check(plan.monsters.all(func(spot: FloorPlan.Spot) -> bool: return plan.room_at(spot.at) != room), "nobody waits there")
		_check(plan.supplies.all(func(spot: FloorPlan.Spot) -> bool: return plan.room_at(spot.at) != room), "and nothing lies there")
		var job := plan.errand.main_switch()
		_check(job.at == room.middle and plan.is_ground(FloorPlan.cell_at(job.stand())), "somebody can stand in front of it")
		_check(not plan.is_ground(FloorPlan.cell_at(job.at)), "and nobody can walk through it")


func test_those_who_come_last_wait_along_it() -> void:
	for plan in _plans:
		var last := plan.errand.jobs.size() + 1
		var rooms := {}
		for spot in plan.monsters:
			if spot.wave == last:
				var place := plan.escape.route.find(plan.room_at(spot.at))
				_check(place >= FloorPlan.HEAD_START and place < plan.escape.route.size() - FloorPlan.HEAD_START, "at place %d of %d" % [place, plan.escape.route.size()])
				rooms[place] = true
		_check(rooms.size() >= 2, "in more than one room on floor %d" % plan.number)


func test_the_same_numbers_always_make_the_same_way() -> void:
	for people: int in [1, 5]:
		var plan := FloorPlan.of(3, 2, people)
		var places := plan.escape.route.map(func(room: RoomPlan) -> Vector2i: return room.place)
		_check(places == _plans[3 * FloorPlan.FLOORS + 1].escape.route.map(func(room: RoomPlan) -> Vector2i: return room.place), "for %d people" % people)


func test_at_the_bottom_nobody_has_to_run() -> void:
	var plan := FloorPlan.of(1, FloorPlan.FLOORS + 1)
	_check(plan.escape.route.is_empty() and plan.room_of_switch() == null and plan.errand.main_switch() == null, "there is only the Giant")


# --- What is left of a floor ----------------------------------------------


func test_nothing_is_left_of_a_room_that_falls() -> void:
	var plan := FloorPlan.of(5, 1)
	var ways := Ways.new(plan)
	ways.build_all()
	var room := plan.escape.route[1]
	var next := plan.escape.route[2]
	var door := room.door_at(plan.escape.exit_of(room))
	_check(ways.between(room.middle, next.middle, false).size() > 1, "there is a way out of it")
	ways.take_out(plan.take_away(room))
	_check(plan.is_gone(room) and not plan.is_gone(next), "one of them is gone")
	_check(plan.ground_of(room).is_empty() and plan.height_of(FloorPlan.cell_at(door)) == FloorPlan.HOLE, "with all of its ground, up to its doors")
	_check(plan.ground_of(next).size() > 20, "the next one is still there")
	_check(room not in plan.rooms_around(next, 2) and plan.some_ground_in(room) == room.middle, "nobody goes there any more")
	var way := ways.between(next.middle, room.middle, false)
	_check(plan.room_at(Vector3(way[-1].x, 0.0, way[-1].y)) != room, "and no way leads there")
