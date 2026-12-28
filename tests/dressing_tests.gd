extends "res://tests/test_case.gd"
## What there is to look at on the floors below: statues made of stone, those who were there
## before, what they have written, and pipes and stains that nobody runs into.

const Pose := Dressing.Pose
const SEEDS := 8

static var _plans: Array[FloorPlan] = []


func _all_plans() -> Array[FloorPlan]:
	if _plans.is_empty():
		for seed_number in SEEDS:
			for number in range(1, FloorPlan.FLOORS + 2):
				_plans.append(_dressed(seed_number, number))
	return _plans


func _dressed(seed_number: int, number: int, people := 1) -> FloorPlan:
	var plan := FloorPlan.of(seed_number, number, people)
	for room in plan.rooms:
		plan.dress(room)
	return plan


func _those_who(pose: Pose, plan: FloorPlan) -> Array[Dressing.Figure]:
	return plan.dressing.figures.filter(func(one: Dressing.Figure) -> bool: return one.pose == pose)


func _describe(plan: FloorPlan) -> Array:
	var found := []
	for room in plan.rooms:
		found.append(room.looks.map(func(piece: RoomPiece) -> Array: return [piece.at, piece.size, piece.lean, piece.spin, piece.paint]))
		found.append(room.sheets.map(func(sheet: Sheet) -> Array: return [sheet.points, sheet.paint, sheet.glow]))
	for one in plan.dressing.figures:
		found.append([one.pose, one.at, one.yaw, one.variant])
	for word in plan.dressing.words:
		found.append([word.text, word.later, word.place, word.strokes.map(func(stroke: Sheet) -> PackedVector3Array: return stroke.points)])
	return found


func test_the_same_numbers_always_look_the_same() -> void:
	for number in range(1, FloorPlan.FLOORS + 2):
		_check(_describe(_dressed(7, number)) == _describe(_dressed(7, number)), "floor %d looks the same twice" % number)
	_check(_describe(_dressed(7, 3)) != _describe(_dressed(8, 3)), "another number looks different")


func test_nobody_runs_into_what_is_only_there_to_be_looked_at() -> void:
	for plan in _all_plans():
		for room in plan.rooms:
			_check(not room.looks.any(func(piece: RoomPiece) -> bool: return piece.solid), "something is in the way on floor %d" % plan.number)


func test_statues_of_stone_stand_on_every_floor_that_has_real_ones() -> void:
	for plan in _all_plans():
		var real := plan.monsters.filter(func(spot: FloorPlan.Spot) -> bool: return spot.kind == MonsterKind.STATUE)
		var stone := _those_who(Pose.STATUE, plan)
		_check(stone.is_empty() == real.is_empty(), "%d of stone and %d that are not on floor %d" % [stone.size(), real.size(), plan.number])


func test_statues_of_stone_are_in_nobodys_way() -> void:
	for plan in _all_plans():
		for one in _those_who(Pose.STATUE, plan):
			var room := plan.room_at(one.at)
			_near(plan.height_of(FloorPlan.cell_at(one.at)), Dressing.STONE.y, 0.01, "nobody walks through one on floor %d" % plan.number)
			_check(not room.is_in_a_lane(one.at), "one stands in front of a door on floor %d" % plan.number)
			_check(plan.errand.jobs.all(func(job: ErrandPlan.Job) -> bool: return job.at.distance_to(one.at) >= Dressing.APART),
					"one stands in front of something to do on floor %d" % plan.number)
			_check(plan._hangs_together(room), "one shuts somebody in on floor %d" % plan.number)


func test_real_statues_mostly_stand_among_those_of_stone() -> void:
	var among := 0
	var all := 0
	for plan in _all_plans():
		for spot in plan.monsters:
			if spot.kind == MonsterKind.STATUE and spot.wave == 0:
				all += 1
				among += int(plan.dressing.has_statue(plan.room_at(spot.at)))
	_check(among > all * 0.5 and among < all, "%d of %d" % [among, all])


func test_nobody_can_tell_stone_from_a_statue_that_sleeps() -> void:
	var lair := Lair.new(FloorPlan.of(1, 2), Ways.new(FloorPlan.of(1, 2)))
	stage.add_child(lair)
	for variant in 4:
		var figure := Dressing.Figure.new()
		figure.variant = variant
		var stone := StillFigure.new(figure)
		stage.add_child(stone)
		var real := lair.bring(variant, MonsterKind.STATUE, Vector3.ZERO)
		_check(stone.multimesh.buffer == real.body.multimesh.buffer and stone.material_override == real.body.material_override, "number %d looks different" % variant)


func test_next_to_everybody_who_was_here_there_is_a_box() -> void:
	for plan in _all_plans():
		var lost := plan.dressing.figures.filter(func(one: Dressing.Figure) -> bool: return one.pose != Pose.STATUE)
		_check(lost.is_empty() == plan.is_bottom(), "%d of them on floor %d" % [lost.size(), plan.number])
		for one: Dressing.Figure in lost:
			var closest: float = plan.supplies.map(func(spot: FloorPlan.Spot) -> float: return spot.at.distance_to(one.at)).min()
			_check(closest < 4.0, "the next box is %.1f m away on floor %d" % [closest, plan.number])


## One about whoever is new on that floor, and one about the Stalker wherever it is.
func test_warnings_stand_in_the_first_room() -> void:
	var warnings := 0
	var hints := 0
	for plan in _all_plans():
		if plan.is_bottom():
			_check(plan.dressing.words.is_empty(), "nobody has ever been at the bottom")
			continue
		var warning := Dressing.WARNINGS[plan.number - 1]
		var hint := Dressing.HINTS[plan.number - Director.FOLLOWS_FROM] if plan.number >= Director.FOLLOWS_FROM else warning
		var said := plan.dressing.words.filter(func(word: Dressing.Word) -> bool: return plan.room_at(word.place * Vector3.BACK) == plan.entry())\
				.map(func(word: Dressing.Word) -> String: return word.text)
		_check(said.all(func(text: String) -> bool: return text in [warning, hint]), "on floor %d they say %s" % [plan.number, said])
		warnings += said.count(warning)
		hints += said.count(hint) if hint != warning else 0
	_between(warnings, SEEDS * FloorPlan.FLOORS * 0.9, SEEDS * FloorPlan.FLOORS, "warnings")
	_between(hints, SEEDS * (FloorPlan.FLOORS - 1) * 0.9, SEEDS * (FloorPlan.FLOORS - 1), "hints")


func test_words_stand_on_bare_walls_and_face_the_room() -> void:
	for plan in _all_plans():
		for word in plan.dressing.words:
			var wide := Scrawl.width_of(word.text, Dressing.LETTERS)
			_check(plan.has_bare_wall(word.place, wide), "\"%s\" is not on a wall on floor %d" % [word.text, plan.number])


func test_seven_went_down_and_one_of_them_still_walks() -> void:
	var lost := 0
	for number in FloorPlan.FLOORS:
		lost += Dressing.LOST[number]
		_check(Dressing.LAST_WORDS[number].size() == Dressing.LOST[number], "each of them has something to say on floor %d" % (number + 1))
	_check(lost == 6, "%d of them lie there" % lost)


## Nobody has to find all of it, but there is some of it on every floor.
func test_what_they_wrote_can_be_read_on_every_floor() -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		var told := 0
		var counted := 0
		for plan: FloorPlan in _all_plans().filter(func(one: FloorPlan) -> bool: return one.number == number):
			var said := plan.dressing.words.map(func(word: Dressing.Word) -> String: return word.text)
			told += said.filter(func(text: String) -> bool: return text in Dressing.STORIES[number - 1]).size()
			counted += said.filter(func(text: String) -> bool: return text in Dressing.LAST_WORDS[number - 1]).size()
			_check(said.size() == Array(said).reduce(func(all: Dictionary, text: String) -> Dictionary: all[text] = true; return all, {}).size(), "nothing is there twice")
		_check(told >= SEEDS * Dressing.TOLD * 0.8, "%d stories on floor %d" % [told, number])
		_check(counted >= SEEDS * Dressing.LOST[number - 1] * 0.7, "%d last words on floor %d" % [counted, number])


func test_there_is_a_letter_for_everything_that_they_wrote() -> void:
	var texts := Dressing.WARNINGS + Dressing.HINTS
	for some: Array in Dressing.LAST_WORDS + Dressing.STORIES:
		texts.append_array(some)
	for text in texts:
		_check(_can_be_written(text) and _can_be_written(_later_than(text)), "there is a letter for all of \"%s\" and of \"%s\"" % [text, _later_than(text)])
		_check(Scrawl.width_of(text, Dressing.LETTERS) < 3.2, "\"%s\" is too wide" % text)
		_check(_later_than(text) != text and Scrawl.width_of(_later_than(text), Dressing.LETTERS) <= Scrawl.width_of(text, Dressing.LETTERS) + 0.1,
				"\"%s\" does not fit where \"%s\" was" % [_later_than(text), text])


func _can_be_written(text: String) -> bool:
	return Array(text.split("")).all(func(letter: String) -> bool: return letter in " \n" or Scrawl.LETTERS.has(letter))


## What it says once nobody has looked, with the longest word for how many they are.
func _later_than(text: String) -> String:
	return Dressing.LATER[text].replace("%s", "ELEVEN")


func test_seven_went_down_and_now_there_are_more() -> void:
	for people in range(1, 6):
		var said: Array = []
		for seed_number in 6:
			said.append_array(FloorPlan.of(seed_number, 1, people).dressing.words.map(func(word: Dressing.Word) -> String: return word.later))
		_check("WE ARE\n%s" % ["EIGHT", "NINE", "TEN", "ELEVEN", "TWELVE"][people - 1] in said, "with %d of you: %s" % [people, said])


func test_nothing_is_there_twice_later_on() -> void:
	for number in FloorPlan.FLOORS:
		var texts: Array = [Dressing.WARNINGS[number]] + Dressing.LAST_WORDS[number] + Dressing.STORIES[number]
		if number + 1 >= Director.FOLLOWS_FROM:
			texts.append(Dressing.HINTS[number + 1 - Director.FOLLOWS_FROM])
		var later := texts.map(_later_than)
		for text: String in later:
			_check(later.count(text) == 1 and text not in texts, "\"%s\" is there twice on floor %d" % [text, number + 1])


func test_letters_are_as_high_and_as_wide_as_they_should_be() -> void:
	var chance := RandomNumberGenerator.new()
	var box := Rect2()
	for line in Scrawl.lines_of("HAH", 0.6, chance):
		box = box.expand(line.from).expand(line.to)
	_near(box.size.y, 0.6, 0.07, "as high as it should be")
	_near(box.size.x, Scrawl.width_of("HAH", 0.6), 0.07, "as wide as somebody would think")
	_near(box.get_center().x, 0.0, 0.04, "around the middle")


func test_a_vent_is_above_open_space() -> void:
	var vents := 0
	for plan in _all_plans():
		for room: RoomPlan in plan.fittings.vents:
			var at: Vector3 = plan.fittings.vents[room]
			vents += 1
			_check(plan.room_at(at) == room and at.y < room.height and at.y > RoomPlan.DOOR_HEIGHT, "a vent is at %s on floor %d" % [at, plan.number])
	_check(vents > 20, "%d vents" % vents)


func test_a_floor_can_be_built_with_all_of_it() -> void:
	var plan := FloorPlan.of(3, 5)
	var built := BuiltFloor.new(plan)
	stage.add_child(built)
	built.build_all()
	var figures := built.get_children().filter(func(child: Node) -> bool: return child is StillFigure)
	_check(figures.size() == plan.dressing.figures.size() and not figures.is_empty(), "all figures stand there")
	var mesh := built.looks_of(plan.rooms[3])
	_check(mesh.finish() != null, "there is something to look at in each room")
