extends "res://tests/test_case.gd"
## Ways over the floors below, for those who walk and for those who climb.

const SEEDS := 6


func _ways(plan: FloorPlan) -> Ways:
	var ways := Ways.new(plan)
	ways.build_all()
	return ways


func _room_of(kind: RoomPlan.Kind) -> Array:
	for seed_number in 60:
		for number in range(1, FloorPlan.FLOORS + 1):
			var plan := FloorPlan.of(seed_number, number)
			for room in plan.rooms:
				if room.kind == kind:
					return [plan, room]
	return []


func test_a_way_leads_from_the_elevator_to_everybody_who_waits() -> void:
	for seed_number in SEEDS:
		for number in range(1, FloorPlan.FLOORS + 1):
			var plan := FloorPlan.of(seed_number, number)
			var ways := _ways(plan)
			for spot in plan.monsters:
				for climbs: bool in [false, true]:
					var way := ways.between(spot.at, Vector3.ZERO, climbs)
					_check(not way.is_empty() and way[-1].length() < 1.0, "from %s on floor %d" % [spot.at, number])


func test_nobody_walks_through_a_wall_or_into_a_hole() -> void:
	for seed_number in SEEDS:
		var plan := FloorPlan.of(seed_number, 5)
		var ways := _ways(plan)
		for spot in plan.monsters:
			var high := plan.height_of(FloorPlan.cell_at(spot.at))
			for corner in ways.between(spot.at, Vector3.ZERO, false):
				var here := plan.height_of(Vector2i(corner))
				_check(here - high <= Ways.STEP and here > -1.0, "a step from %.1f to %.1f" % [high, here])
				high = here


func test_only_climbers_get_onto_a_container() -> void:
	var found := _room_of(RoomPlan.Kind.CONTAINERS)
	var plan: FloorPlan = found[0]
	var room: RoomPlan = found[1]
	var ways := _ways(plan)
	var top := room.pieces.filter(func(piece: RoomPiece) -> bool: return piece.size.z == 6.0)[0].at as Vector3
	var from := Vector3.ZERO
	var climbed := ways.between(from, top, true)
	var walked := ways.between(from, top, false)
	_check(plan.height_of(Vector2i(climbed[-1])) > 2.0, "a climber gets up there")
	_check(plan.height_of(Vector2i(walked[-1])) < 1.0, "a walker stays below")
	_check(not ways.is_open(top + Vector3(3.0, 0.0, 0.0), top, false), "and a walker cannot go straight there")


func test_walkers_take_the_ramp_to_a_gallery() -> void:
	var found := _room_of(RoomPlan.Kind.GALLERY)
	var plan: FloorPlan = found[0]
	var room: RoomPlan = found[1]
	var deck := room.pieces.filter(func(piece: RoomPiece) -> bool: return piece.size.x == RoomPlan.INSIDE)[0].at as Vector3
	var way := _ways(plan).between(Vector3.ZERO, deck, false)
	_check(absf(plan.height_of(Vector2i(way[-1])) - RoomPlan.DECK) < 0.1, "they get up to %.1f" % plan.height_of(Vector2i(way[-1])))


func test_the_straight_way_is_open_unless_something_is_in_between() -> void:
	var plan := FloorPlan.of(1, 1)
	var ways := _ways(plan)
	var room := plan.entry()
	_check(ways.is_open(room.middle + Vector3(-4, 0, 0), room.middle + Vector3(4, 0, 3), false), "in an empty room")
	_check(not ways.is_open(Vector3(-2, 0, 0), Vector3(-2, 0, -6), false), "but not through the wall of the elevator")
	_check(ways.is_open(Vector3(0, 0, 0), Vector3(0, 0, -6), false), "through its door it is")
