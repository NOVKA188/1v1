extends "res://tests/test_case.gd"
## What there is to do on the floors below before the elevator goes on: which kinds of things, how
## many of them, and where. All of it comes out of a number, so a few dozen floors are tried.

const Kind := ErrandPlan.Kind
const SEEDS := 14

## By the number of people. Many tests look at the same ones.
static var _plans := {}


func _all_plans(people := 1) -> Array[FloorPlan]:
	if not _plans.has(people):
		var plans: Array[FloorPlan] = []
		for seed_number in SEEDS:
			for number in range(1, FloorPlan.FLOORS + 1):
				plans.append(FloorPlan.of(seed_number, number, people))
		_plans[people] = plans
	return _plans[people]


## Besides the main switch, which is on every floor.
func _kinds_on(plan: FloorPlan) -> Array:
	var found := []
	for job in plan.errand.jobs:
		if job.kind not in found and job.kind != Kind.SWITCH:
			found.append(job.kind)
	return found


func test_there_is_something_to_do_on_every_floor_but_the_last() -> void:
	for plan in _all_plans():
		var jobs := plan.errand.jobs
		_check(jobs.size() == ErrandPlan.COUNTS[plan.number - 1] + 1, "%d things on floor %d" % [jobs.size(), plan.number])
		_check(plan.errand.count_of(Kind.SWITCH) == 1 and jobs[-1].kind == Kind.SWITCH, "the main switch comes last")
	_check(FloorPlan.of(1, FloorPlan.FLOORS + 1).errand.jobs.is_empty(), "at the bottom only the Giant matters")


## Not even where all walls far away from the elevator are taken. That is one floor in 200.
func test_no_floor_has_less_to_do_than_the_others() -> void:
	for seed_number in range(1000, 1200):
		var plan := FloorPlan.of(seed_number, 1)
		if plan.errand.jobs.size() != ErrandPlan.COUNTS[0] + 1:
			_check(false, "%d things in floor 1 of %d" % [plan.errand.jobs.size(), seed_number])
	_check(true, "all of them have been counted")


func test_with_more_people_there_is_more_to_do() -> void:
	for plan in _all_plans(4):
		_check(plan.errand.jobs.size() == ErrandPlan.COUNTS[plan.number - 1] + 2, "one more on floor %d" % plan.number)


func test_each_of_the_first_three_floors_brings_something_new() -> void:
	var first := {}
	for seed_number in 40:
		var seen := []
		for number in range(1, 4):
			var kinds := _kinds_on(FloorPlan.of(seed_number, number))
			_check(kinds.size() == mini(number, 2), "%d kinds on floor %d" % [kinds.size(), number])
			_check(kinds.filter(func(kind: Kind) -> bool: return kind not in seen).size() == 1, "one of them is new")
			for kind: Kind in kinds:
				if kind not in seen:
					seen.append(kind)
		first[seen[0]] = true
	_check(first.keys().size() == 2 and not first.has(Kind.BREAKER), "nobody has to hurry on the first one, but it is not always the same")


func test_further_down_there_is_everything_to_do() -> void:
	for plan in _all_plans():
		var kinds := _kinds_on(plan)
		_check(plan.number <= 3 or kinds.size() == 3, "%d kinds on floor %d" % [kinds.size(), plan.number])
		for kind: Kind in kinds:
			_check(plan.errand.count_of(kind) >= 2, "and at least two of each")


func test_nothing_is_right_next_to_the_elevator_or_to_something_else() -> void:
	for people: int in [1, 4]:
		for plan in _all_plans(people):
			var rooms := []
			for job in plan.errand.jobs:
				_check(job.room.depth >= ErrandPlan.LEAST_DEPTH, "%d doors away on floor %d" % [job.room.depth, plan.number])
				_check(job.room not in rooms and plan.room_at(job.stand()) == job.room, "each one has a room to itself")
				rooms.append(job.room)


func test_nobody_finds_supplies_right_next_to_something_to_do() -> void:
	for plan in _all_plans(4):
		var rooms := plan.errand.jobs.map(func(job: ErrandPlan.Job) -> RoomPlan: return job.room)
		_check(plan.supplies.all(func(spot: FloorPlan.Spot) -> bool: return plan.room_at(spot.at) not in rooms), "they lie elsewhere on floor %d" % plan.number)


func test_the_first_cable_leads_to_the_closest_thing() -> void:
	for plan in _all_plans():
		var first := plan.errand.nearest()
		var others := plan.errand.jobs.filter(func(job: ErrandPlan.Job) -> bool: return job.kind not in [Kind.FUSE, Kind.SWITCH])
		if others.is_empty():
			_check(first == null, "nothing leads to a fuse or to the main switch")
		else:
			_check(first in others and others.all(func(job: ErrandPlan.Job) -> bool: return job.room.depth >= first.room.depth), "%d doors away" % first.room.depth)


func test_somebody_can_walk_up_to_all_of_it() -> void:
	for plan: FloorPlan in _all_plans().slice(0, 30):
		var ways := Ways.new(plan)
		ways.build_all()
		for job in plan.errand.jobs:
			var way := ways.between(Vector3.ZERO, job.stand(), false)
			var end := Vector2(job.stand().x, job.stand().z)
			_check(not way.is_empty() and way[-1].distance_to(end) < 0.8, "a job of kind %d on floor %d" % [job.kind, plan.number])


func test_what_belongs_to_a_wall_has_one_behind_it_and_room_in_front() -> void:
	for people: int in [1, 4]:
		for plan in _all_plans(people):
			for job in plan.errand.jobs:
				if job.kind in [Kind.FUSE, Kind.SWITCH]:
					continue
				_check(job.into.length() == 1.0, "it looks into the room")
				_check(plan.height_of(FloorPlan.cell_at(job.at - job.into * 0.5)) == FloorPlan.WALL, "with a wall behind it on floor %d" % plan.number)
				for step: Vector3 in [Vector3.ZERO, job.into * 0.9, job.into.cross(Vector3.UP), -job.into.cross(Vector3.UP)]:
					_check(plan.is_ground(FloorPlan.cell_at(job.stand() + step)), "and open ground where somebody stands")


func test_most_rooms_get_their_light_from_something_that_is_to_be_done() -> void:
	for plan in _all_plans():
		var parts := {}
		var alone := 0
		for room in plan.rooms:
			if room.lamp == RoomPlan.Lamp.NONE:
				continue
			if room.part == RoomPlan.ALONE:
				alone += 1
			else:
				parts[room.part] = parts.get(room.part, 0) + 1
		_check(plan.entry().part == RoomPlan.ALONE and plan.entry().lamp != RoomPlan.Lamp.NONE, "the first room always has light")
		_check(alone <= plan.rooms.size() * 0.4, "%d of %d lamps on floor %d work anyway" % [alone, plan.rooms.size(), plan.number])
		for part: int in parts:
			_check(part >= 0 and part < plan.errand.jobs.size(), "a lamp belongs to one of them")
	var lit := 0
	var all := 0
	for plan in _all_plans():
		# The last one only turns all of them red.
		for i in plan.errand.jobs.size() - 1:
			all += 1
			lit += int(plan.rooms.any(func(room: RoomPlan) -> bool: return room.part == i and room.lamp != RoomPlan.Lamp.NONE))
	_check(lit > all * 0.9, "%d of %d bring back any light" % [lit, all])


func test_somebody_else_comes_with_each_thing_that_is_done() -> void:
	for people: int in [1, 4]:
		for plan in _all_plans(people):
			var last := plan.errand.jobs.size() + 1
			var waves := {}
			for spot in plan.monsters:
				waves[spot.wave] = waves.get(spot.wave, 0) + 1
			_check(waves.keys().max() == last, "some come at the very end on floor %d" % plan.number)
			_check(waves[0] >= plan.monsters.size() * 0.45 and waves[0] <= plan.monsters.size() * 0.7, "%d of %d are there at first" % [waves[0], plan.monsters.size()])
			for wave in range(1, last - 2):
				_check(waves.get(wave, 0) > 0, "somebody comes with number %d on floor %d" % [wave, plan.number])
			_check(not waves.has(last - 2), "it stays quiet before the main switch")
			_check(not waves.has(last - 1), "and nobody comes with that one alone, because they wait along the way out")
