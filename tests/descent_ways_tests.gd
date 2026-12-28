extends "res://tests/test_case.gd"
## Ways over the floors below, for those who walk and for those who climb.

const SEEDS := 6


func _ways(plan: FloorPlan) -> Ways:
	var ways := Ways.new(plan)
	ways.build_all()
	return ways


## One on the second floor that was for that, and in which there is a piece of that size.
func _room_with(title: String, size: Vector3) -> Array:
	for seed_number in 60:
		var plan := FloorPlan.of(seed_number, 2)
		for room in plan.rooms:
			for piece in room.pieces:
				if room.purpose and room.purpose.title == title and piece.size == size:
					return [plan, piece]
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
	var found := _room_with("Containers", Vector3(2.2, 2.6, 6.0))
	var plan: FloorPlan = found[0]
	var container: RoomPiece = found[1]
	var ways := _ways(plan)
	var top := container.at
	var from := Vector3.ZERO
	var climbed := ways.between(from, top, true)
	var walked := ways.between(from, top, false)
	_check(plan.height_of(Vector2i(climbed[-1])) > 2.0, "a climber gets up there")
	_check(plan.height_of(Vector2i(walked[-1])) < 1.0, "a walker stays below")
	var beside := Vector3.RIGHT.rotated(Vector3.UP, container.turns * PI * 0.5) * 2.0
	_check(not ways.is_open(top + beside, top, false), "and a walker cannot go straight there")


func test_walkers_take_the_ramp_to_a_deck() -> void:
	var found := _room_with("Upper stock", Vector3(RoomPlan.INSIDE, RoomPlan.DECK, 3.0))
	var plan: FloorPlan = found[0]
	var way := _ways(plan).between(Vector3.ZERO, (found[1] as RoomPiece).at, false)
	_check(absf(plan.height_of(Vector2i(way[-1])) - RoomPlan.DECK) < 0.1, "they get up to %.1f" % plan.height_of(Vector2i(way[-1])))


func test_the_straight_way_is_open_unless_something_is_in_between() -> void:
	var plan := FloorPlan.of(1, 1)
	var ways := _ways(plan)
	var room := plan.entry()
	_check(ways.is_open(room.middle + Vector3(-4, 0, 0), room.middle + Vector3(4, 0, 3), false), "in an empty room")
	_check(not ways.is_open(Vector3(-2, 0, 0), Vector3(-2, 0, -6), false), "but not through the wall of the elevator")
	_check(ways.is_open(Vector3(0, 0, 0), Vector3(0, 0, -6), false), "through its door it is")
