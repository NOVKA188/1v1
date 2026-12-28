extends "res://tests/test_case.gd"
## What the rooms on the floors below were for. Whatever stands in them leaves the doors free and shuts
## nobody in, each floor has rooms of its own, and one of them tells what has happened there.

const SEEDS := 10
const Pattern := ArenaBlock.Pattern

static var _plans: Array[FloorPlan] = []


## The bottom is only one hall.
func _all_plans() -> Array[FloorPlan]:
	if _plans.is_empty():
		for seed_number in SEEDS:
			for number in range(1, FloorPlan.FLOORS + 1):
				_plans.append(FloorPlan.of(seed_number, number))
	return _plans


func _floors(number: int) -> Array[FloorPlan]:
	return _all_plans().filter(func(plan: FloorPlan) -> bool: return plan.number == number)


func _furnished(plan: FloorPlan) -> Array[RoomPlan]:
	return plan.rooms.filter(func(room: RoomPlan) -> bool: return room.purpose != null)


func _title(room: RoomPlan) -> String:
	return room.purpose.title


func test_nearly_every_room_was_for_something() -> void:
	var all := 0
	var empty := 0
	for plan in _all_plans():
		for room in plan.rooms.filter(plan._is_for_something):
			all += 1
			empty += int(room.purpose == null)
	_check(empty <= all * 0.03, "%d of %d are empty" % [empty, all])


func test_every_kind_of_room_turns_up_on_its_floor() -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		var seen: Dictionary[String, int] = {}
		for plan in _floors(number):
			for room in _furnished(plan):
				seen[_title(room)] = seen.get(_title(room), 0) + 1
		for purpose in DepthTheme.of(number).purposes:
			_check(seen.get(purpose.title, 0) >= SEEDS * 0.5, "%s turns up %d times on %d floors" % [purpose.title, seen.get(purpose.title, 0), SEEDS])


func test_a_floor_does_not_repeat_itself_more_than_it_has_to() -> void:
	for plan in _all_plans():
		var groups: Dictionary[String, int] = {}
		var known: Array[RoomPlan] = []
		for room in _furnished(plan):
			if room not in known:
				known.append_array(plan._open_from(room))
				groups[_title(room)] = groups.get(_title(room), 0) + 1
		var kinds := plan.theme.purposes.size() - 1
		var count := groups.values().reduce(func(sum: int, more: int) -> int: return sum + more, 0) as int
		var most := ceili(float(count) / kinds) + 2
		_check(groups.values().max() <= most, "%s among %d on floor %d" % [groups, count, plan.number])


func test_rooms_without_a_wall_in_between_were_for_the_same() -> void:
	var halls := 0
	for plan in _all_plans():
		for room in _furnished(plan):
			for next in plan._open_from(room):
				halls += int(next != room)
				_check(next.purpose == room.purpose, "%s and %s are one hall" % [_title(room), _title(next)])
	_check(halls > 20, "%d halls" % halls)


func test_one_room_on_each_floor_tells_what_has_happened() -> void:
	var told := 0
	for plan in _all_plans():
		var telling := _furnished(plan).filter(func(room: RoomPlan) -> bool: return room.purpose.tells)
		_check(telling.size() <= 1, "%d of them on floor %d" % [telling.size(), plan.number])
		for room: RoomPlan in telling:
			told += 1
			_check(room.depth >= FloorPlan.TELLS_FROM, "it is only %d rooms away" % room.depth)
			_check(plan._open_from(room).size() == 1, "it has all of its walls")
	_check(told >= _all_plans().size() * 0.9, "%d of %d floors have one" % [told, _all_plans().size()])


## Something to do may stand a little in the way. That is for other tests.
func test_doors_stay_free() -> void:
	for plan in _all_plans():
		for room in _furnished(plan):
			for side: int in room.doors:
				if room.doors[side].y > RoomPlan.DOOR:
					continue
				var lane := room.lane(side)
				lane.position += Vector2(room.middle.x, room.middle.z)
				for piece in room.pieces:
					if piece.top() <= 0.0 or plan.errand.jobs.any(func(job: ErrandPlan.Job) -> bool: return job.at.distance_to(piece.at) < 1.5):
						continue
					_check(not lane.grow(-0.01).intersects(piece.ground()), "something stands in front of a door in %s" % _title(room))
				for hole in room.holes:
					_check(not lane.grow(-0.01).intersects(hole), "there is a hole in front of a door in %s" % _title(room))


func test_nothing_hangs_where_there_is_no_wall() -> void:
	for plan in _all_plans():
		for room in _furnished(plan):
			for thing in room._on_walls:
				var door: Vector2 = room.doors.get(thing.side(), Vector2(99.0, 0.0))
				_check(absf(thing.along() - door.x) >= (door.y + thing.hangs) * 0.5 - 0.01, "something hangs in a door of %s" % _title(room))


func test_nobody_is_shut_in() -> void:
	for plan in _all_plans():
		for room in _furnished(plan):
			_check(plan._hangs_together(room), "somebody could get stuck in %s on floor %d" % [_title(room), plan.number])


func test_there_is_always_enough_space_to_fight_in() -> void:
	for plan in _all_plans():
		for room in _furnished(plan):
			var open := plan.ground_of(room).size()
			_check(open >= 13 * 13 * 0.45, "only %d m² are free in %s" % [open, _title(room)])


## Whoever plans a floor leaves out what is only there to be looked at. What somebody runs into has to
## be the same later, or they walk through a table.
func test_what_is_only_looked_at_changes_nothing_else() -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		var theme := DepthTheme.of(number)
		for purpose in theme.purposes:
			for luck in 5:
				var planned := purpose.put_together(Furnisher.new(theme, luck))
				var built := purpose.put_together(Furnisher.new(theme, luck).with_looks(Vector3.ZERO, 0))
				_check(_solid(planned) == _solid(built), "%s is not the same twice" % purpose.title)
				_check(planned.all(func(thing: Thing) -> bool: return thing.looks.is_empty() and thing.sheets.is_empty()), "nobody needs its looks yet")


func _solid(things: Array[Thing]) -> Array:
	return things.map(func(thing: Thing) -> Array:
		return [thing.at(), thing.hangs, thing.pieces.map(func(piece: RoomPiece) -> Array: return [piece.at, piece.size, piece.turns, piece.shape])])


## A weak graphics card has to draw it, and it has to be there in time.
func test_a_room_has_enough_to_look_at_but_not_too_much() -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		var plan := _floors(number)[0]
		for room in _furnished(plan):
			plan.dress(room)
			_between(room.looks.size() + room.sheets.size(), 40, 640, "things to look at in %s" % _title(room))


func test_whatever_can_be_seen_stays_inside_of_its_room() -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		var plan := _floors(number)[1]
		for room in _furnished(plan):
			room.add_looks(plan.theme)
			var inside := AABB(room.middle - Vector3(7.0, 6.2, 7.0), Vector3(14.0, room.height + 6.7, 14.0))
			for piece in room.looks:
				_check(inside.has_point(piece.at), "something of %s is at %s" % [_title(room), piece.at - room.middle])


func test_a_name_fits_above_its_door() -> void:
	_check(Lining.ABOVE + Lining.PLATE + Lining.CHANGED_THICK + Lining.CHANGED <= RoomPlan.HALLWAY_HEIGHT, "below the ceiling of a hallway")
	for number in range(1, FloorPlan.FLOORS + 1):
		var theme := DepthTheme.of(number)
		_check(_can_be_written(theme.title), "%s can be written" % theme.title)
		for purpose in theme.purposes:
			_check(purpose.height >= RoomPlan.HALLWAY_HEIGHT, "%s is high enough for the plate of the next room" % purpose.title)
			if theme.plate.a == 0.0:
				continue
			for text: String in [purpose.title, purpose.changed_to]:
				_check(_can_be_written(text), "%s can be written" % text)
				var wide := Scrawl.width_of(text.to_upper(), Lining.LETTERS) + Lining.AROUND * 2.0
				_check(wide <= RoomPlan.DOOR - Lining.ASIDE * 2.0 + 0.4, "%s is %.1f m wide" % [text, wide])


func _can_be_written(text: String) -> bool:
	return Array(text.to_upper().split("", false)).all(func(letter: String) -> bool: return letter == " " or Scrawl.LETTERS.has(letter))


func test_plates_name_what_is_behind_a_door() -> void:
	var plan := FloorPlan.of(4, 1)
	var named := 0
	for room in plan.rooms:
		var before := room.looks.size()
		Lining.name_doors(plan, room)
		var behind := room.doors.keys().filter(func(side: int) -> bool:
			var next := plan.neighbour(room, side)
			return next != null and next.purpose != null and room.doors[side].y == RoomPlan.DOOR)
		_check(room.looks.size() - before == behind.size(), "%d plates for %d doors" % [room.looks.size() - before, behind.size()])
		named += behind.size()
	_check(named > 10, "%d doors have a name" % named)


func test_somebody_has_changed_the_names_on_the_fourth_floor() -> void:
	var changed := DepthTheme.of(4).purposes.filter(func(purpose: Purpose) -> bool: return purpose.changed_to != "")
	_check(changed.size() >= 4, "%d of them" % changed.size())


func test_the_sign_is_open_further_on_each_floor() -> void:
	var before := 0.0
	for number in range(1, FloorPlan.FLOORS + 1):
		var chance := RandomNumberGenerator.new()
		var high := 0.0
		var lines := Omen.lines(1.0, DepthTheme.of(number).omen, chance)
		for i in range(Omen.AROUND * 2, lines.size()):
			high = maxf(high, lines[i].y)
		_check(high > before, "%.2f open on floor %d" % [high, number])
		before = high
