extends "res://tests/test_case.gd"
## The floors below: how their rooms hang together, what stands in them and who waits there.
## All of it comes out of a number, so a few dozen of them are tried.

const Kind := RoomPlan.Kind
const SEEDS := 24


func _all_plans(people := 1) -> Array[FloorPlan]:
	var plans: Array[FloorPlan] = []
	for seed_number in SEEDS:
		for number in range(1, FloorPlan.FLOORS + 2):
			plans.append(FloorPlan.of(seed_number, number, people))
	return plans


func _describe(plan: FloorPlan) -> Array:
	var found: Array = [plan.area, plan._heights]
	for room in plan.rooms:
		found.append([room.place, room.kind, room.lamp, room.doors, room.pieces.map(func(piece: RoomPiece) -> Array:
				return [piece.at, piece.size, piece.turns, piece.paint])])
	for spot: FloorPlan.Spot in plan.monsters + plan.supplies:
		found.append([spot.kind, spot.at, spot.comes_later])
	return found


func test_the_same_numbers_always_make_the_same_floor() -> void:
	for number in range(1, FloorPlan.FLOORS + 2):
		_check(_describe(FloorPlan.of(7, number, 2)) == _describe(FloorPlan.of(7, number, 2)), "floor %d is the same twice" % number)
	_check(_describe(FloorPlan.of(7, 3)) != _describe(FloorPlan.of(8, 3)), "another number makes another floor")


func test_friends_do_not_change_the_rooms() -> void:
	var alone := FloorPlan.of(3, 4, 1)
	var together := FloorPlan.of(3, 4, 4, 1.35, 2)
	_check(alone._heights == together._heights, "they stand in the same rooms")
	_check(together.monsters.size() > alone.monsters.size(), "but more wait for them")
	_check(together.supplies.size() > alone.supplies.size(), "and they find more")


func test_no_room_is_a_dead_end() -> void:
	for plan in _all_plans():
		for room in plan.rooms:
			_check(room.doors.size() >= 2, "floor %d has a room with %d doors" % [plan.number, room.doors.size()])
			for side: int in room.doors:
				var next := plan._next(room, side)
				if room == plan.entry() and side == 2:
					continue
				_check(next != null and next.doors[(side + 2) % 4] == room.doors[side], "a door leads into a wall")


func test_everything_can_be_reached_on_foot() -> void:
	for plan in _all_plans():
		var reached: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
		var open: Array[Vector2i] = [Vector2i.ZERO]
		while open:
			var cell: Vector2i = open.pop_back()
			for step in RoomPlan.SIDES:
				var next := cell + step
				if not reached.has(next) and plan.height_of(next) - plan.height_of(cell) < 0.6 and plan.height_of(next) > -1.0:
					reached[next] = true
					open.append(next)
		for room in plan.rooms:
			for cell in plan.ground_of(room):
				if not reached.has(cell):
					_check(false, "%s in a room of kind %d on floor %d cannot be reached" % [cell, room.kind, plan.number])
					break
		for spot in plan.supplies + plan.monsters:
			_check(reached.has(FloorPlan.cell_at(spot.at)), "%s on floor %d cannot be reached" % [spot.at, plan.number])


func test_nothing_stands_in_front_of_a_door() -> void:
	for plan in _all_plans():
		for room in plan.rooms:
			for side: int in room.doors:
				if room.doors[side].y > RoomPlan.DOOR:
					continue
				var middle := room.lane(side).get_center()
				var cell := FloorPlan.cell_at(room.middle + Vector3(middle.x, 0.0, middle.y))
				_check(plan.is_ground(cell), "a door of a room of kind %d is blocked" % room.kind)


func test_all_kinds_of_rooms_turn_up() -> void:
	var seen: Dictionary[Kind, int] = {}
	for plan in _all_plans():
		for room in plan.rooms:
			seen[room.kind] = seen.get(room.kind, 0) + 1
	for kind: int in Kind.values():
		_check(seen.get(kind, 0) >= 5, "only %d rooms of kind %d" % [seen.get(kind, 0), kind])


func test_a_gallery_has_a_way_up() -> void:
	for plan in _all_plans():
		for room in plan.rooms:
			if room.kind == Kind.GALLERY:
				_check(room.pieces.any(func(piece: RoomPiece) -> bool: return piece.shape == RoomPiece.Shape.RAMP), "there is a ramp")


func test_a_ramp_is_as_high_as_what_it_leads_to() -> void:
	for turns in 4:
		var ramp := RoomPiece.new(Vector3(4.0, 0.0, 0.0), Vector3(5.0, 2.4, 2.0), Color.RED)
		ramp.shape = RoomPiece.Shape.RAMP
		ramp.turned(turns)
		var block := ramp.to_block()
		var high := block.transform * Vector3(2.4, 0.0, 0.0)
		var low := block.transform * Vector3(-2.4, 0.0, 0.0)
		_check(ramp.height_at(Vector2(high.x, high.z)) > 2.3 and ramp.height_at(Vector2(low.x, low.z)) < 0.1, "turned %d times it rises the right way" % turns)
		block.free()


func test_nobody_waits_next_to_the_elevator() -> void:
	for plan in _all_plans(3):
		for spot in plan.monsters:
			_check(plan.room_at(spot.at) != plan.entry(), "somebody waits in the first room of floor %d" % plan.number)


func test_each_floor_brings_somebody_new_until_the_bottom() -> void:
	var known: Array[int] = []
	for number in range(1, FloorPlan.FLOORS):
		var plan := FloorPlan.of(1, number)
		var fresh := plan.monsters.filter(func(spot: FloorPlan.Spot) -> bool: return spot.kind not in known)
		_check(not fresh.is_empty(), "nobody new on floor %d" % number)
		for spot: FloorPlan.Spot in fresh:
			if spot.kind not in known:
				known.append(spot.kind)
	var last := FloorPlan.of(1, FloorPlan.FLOORS + 1).monsters
	_check(last.size() == 1 and last[0].kind == MonsterKind.GIANT, "at the bottom only one waits")


func test_there_are_never_too_many_of_them() -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		_check(FloorPlan.of(2, number, 5, 1.35).monsters.size() <= FloorPlan.MOST + 2, "floor %d is not too full" % number)


func test_some_of_them_come_later() -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		var plan := FloorPlan.of(5, number)
		var later := plan.monsters.filter(func(spot: FloorPlan.Spot) -> bool: return spot.comes_later).size()
		_check(later >= 1 and later < plan.monsters.size() / 2, "%d of %d come later" % [later, plan.monsters.size()])
