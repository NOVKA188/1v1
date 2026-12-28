extends "res://tests/descent_case.gd"
## Rooms that are not the same any more once you have turned your back on them. Nobody runs into any of
## that, and nobody ever sees it happen.

const LUCKS := 4
const AWAY := Vector3(9.0, 0.0, -4.0)


func _put_together(purpose: Purpose, theme: DepthTheme, luck: int, turned_to := Vector3.INF, quarters := 0) -> Array[Thing]:
	var furnisher := Furnisher.new(theme, luck).with_looks(Vector3.ZERO, quarters)
	furnisher.turned_to = turned_to
	return purpose.put_together(furnisher)


## Every kind of room in the game, with everything in it as it was and as it is later on.
func _every_room(check: Callable) -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		var theme := DepthTheme.of(number)
		for purpose in theme.purposes:
			for luck in LUCKS:
				check.call(purpose.title, _put_together(purpose, theme, luck), _put_together(purpose, theme, luck, AWAY))


func _solid(thing: Thing) -> Array:
	return thing.pieces.map(func(piece: RoomPiece) -> Array: return [piece.at, piece.size, piece.turns, piece.shape, piece.paint])


func _looks(thing: Thing) -> Array:
	return thing.looks.map(func(piece: RoomPiece) -> Array: return [piece.at, piece.size, piece.lean, piece.spin, piece.paint, piece.glow])\
			+ thing.sheets.map(func(sheet: Sheet) -> Array: return [sheet.points, sheet.paint, sheet.glow])


func test_every_kind_of_room_changes() -> void:
	_every_room(func(title: String, before: Array[Thing], later: Array[Thing]) -> void:
		var changed := 0
		for i in before.size():
			changed += int(_looks(before[i]) != _looks(later[i]))
		_check(changed > 0, "nothing is different in %s" % title))


func test_nobody_runs_into_what_has_changed() -> void:
	_every_room(func(title: String, before: Array[Thing], later: Array[Thing]) -> void:
		_check(before.size() == later.size(), "%d things in %s and then %d" % [before.size(), title, later.size()])
		_check(before.map(_solid) == later.map(_solid), "somebody would run into something else in %s" % title))


## Or it would change right before somebody's eyes.
func test_a_room_knows_where_it_changes() -> void:
	_every_room(func(title: String, before: Array[Thing], later: Array[Thing]) -> void:
		for i in before.size():
			_check(_looks(before[i]) == _looks(later[i]) or not before[i].restless.is_empty(), "thing %d of %s changes in secret" % [i, title]))


func test_a_room_that_has_changed_is_not_too_much_to_draw() -> void:
	_every_room(func(title: String, _before: Array[Thing], later: Array[Thing]) -> void:
		var all := 0
		for thing in later:
			all += thing.looks.size() + thing.sheets.size()
			for piece in thing.looks:
				_check(AABB(Vector3(-7.0, -6.2, -7.0), Vector3(14.0, 16.0, 14.0)).has_point(piece.at), "something of %s is at %s" % [title, piece.at])
		_between(all, 40, 900, "things to look at in %s" % title))


func test_chairs_and_those_who_kneel_turn_to_where_somebody_was() -> void:
	for quarters in 4:
		for goal: Vector3 in [Vector3(4.0, 0.0, 1.0), Vector3(-3.0, 0.0, 8.0), Vector3(0.0, 0.0, -9.0)]:
			var furnisher := Furnisher.new(DepthTheme.of(1), 1).with_looks(Vector3(1.0, 0.0, 2.0), quarters)
			furnisher.turned_to = goal
			var chair := furnisher.chair(Vector3(2.0, 0.0, -1.0), 0.3, Color.RED)
			var ahead := chair.looks[0].at - chair.looks[1].at
			_near(Vector2(ahead.x, ahead.z).angle_to(Vector2(goal.x - chair.at().x, goal.z - chair.at().z)), 0.0, 0.01, "away from its back")
			var stone := furnisher.thing(-3.0, 1.0)
			furnisher.kneeler(stone, Vector3.ZERO, 0.3, Color.RED, true)
			var head := stone.looks[-1].at - stone.at()
			_check(head.y > 1.0, "they have got up from the ground")
			_near(Vector2(head.x, head.z).angle_to(Vector2(goal.x - stone.at().x, goal.z - stone.at().z)), 0.0, 0.01, "with their head there")


func _describe(room: RoomPlan) -> Array:
	return [room.looks.map(func(piece: RoomPiece) -> Array: return [piece.at, piece.size, piece.spin, piece.paint]),
			room.sheets.map(func(sheet: Sheet) -> Array: return [sheet.points, sheet.paint])]


func test_it_can_be_just_as_it_was() -> void:
	for number in range(1, FloorPlan.FLOORS + 1):
		var plan := FloorPlan.of(3, number)
		for room in plan.rooms:
			plan.dress(room)
			var before := _describe(room)
			room.turn_to(room.middle + AWAY, plan.theme)
			_check(room.purpose == null or _describe(room) != before, "%d on floor %d has changed" % [room.depth, number])
			room.turn_to(Vector3.INF, plan.theme)
			_check(_describe(room) == before, "%d on floor %d is as before" % [room.depth, number])


func test_words_say_something_else() -> void:
	var plan := FloorPlan.of(3, 2)
	var word := plan.entry().words[0]
	var before := word.strokes.size()
	plan.entry().turn_to(AWAY, plan.theme)
	_check(word.later != word.text and word.strokes.size() != before, "\"%s\" instead of \"%s\"" % [word.later, word.text])


# --- When -----------------------------------------------------------------


var _behind: Behind
var _room: RoomPlan
## From the middle of the room that they have been in to where they stand now.
var _out := Vector3.ZERO


func _has_a_door(room: RoomPlan) -> bool:
	return room.doors.values().any(func(door: Vector2) -> bool: return door.y == RoomPlan.DOOR)


## Somebody has been in a room for a while and stands in its door now, with their back to it.
func _leave_a_room(is_the_first := false) -> void:
	await _start_floor(2, 5)
	var plan := _descent.plan
	_room = plan.entry() if is_the_first else plan.rooms.filter(func(room: RoomPlan) -> bool:
		return room.purpose != null and room != plan.entry() and _has_a_door(room))[0]
	var side: int = _room.doors.keys().filter(func(one: int) -> bool: return _room.doors[one].y == RoomPlan.DOOR)[0]
	_out = RoomPlan.way(side)
	_player.put_at(_room.middle + _out * 5.9 + Vector3(absf(_out.z), 0.0, absf(_out.x)) * _room.doors[side].x)
	_look_at_it(false)
	_descent.hush.set_physics_process(false)
	_behind = Behind.new()
	stage.add_child(_behind)
	_behind.step(_player, _descent.lair, _descent.built, 0.01)
	_behind.known[_room] = Behind.KNOWS


func _look_at_it(does: bool) -> void:
	_player.yaw = atan2(-_out.x, -_out.z) + (PI if does else 0.0)
	_player.pitch = 0.0


## Longer than any pause between two of them.
func _let_time_pass() -> void:
	for i in 500:
		_behind.step(_player, _descent.lair, _descent.built, 0.1)


func test_it_changes_behind_your_back() -> void:
	await _leave_a_room()
	_let_time_pass()
	_check(_room.turned_to.distance_to(_player.position) < 0.1, "it has turned to where they are (%s)" % _room.turned_to)
	_check(_descent.built._painters[_room].looks != null, "and that is drawn now")


func test_nothing_changes_while_you_look() -> void:
	await _leave_a_room()
	_look_at_it(true)
	_check(Behind.sees(_player, _room), "it is right in front of them")
	_let_time_pass()
	_check(_room.turned_to == Vector3.INF, "all of it is still as it was")
	_look_at_it(false)
	_check(not Behind.sees(_player, _room), "it is behind them")


func test_nothing_changes_that_somebody_has_not_seen() -> void:
	await _leave_a_room()
	_behind.known.clear()
	_player.put_at(_descent.plan.entry().middle)
	_let_time_pass()
	_check(_room.turned_to == Vector3.INF, "nobody would know")


func test_nothing_changes_while_somebody_hunts_you() -> void:
	await _leave_a_room()
	var one: Monster = _descent.lair.monsters.values()[0]
	one.position = _player.position + _out * 5.0
	one.state = Monster.State.HUNT
	_let_time_pass()
	_check(_room.turned_to == Vector3.INF, "nobody would care")


## They could turn around in between, because it takes more than one picture.
func test_it_waits_if_you_turn_around_in_the_middle_of_it() -> void:
	await _leave_a_room()
	while _behind._parts.is_empty():
		_behind.step(_player, _descent.lair, _descent.built, 0.1)
	_look_at_it(true)
	var before: BlockMesh = _descent.built._painters[_room].looks
	_let_time_pass()
	_check(_behind._parts.size() == 1 and _descent.built._painters[_room].looks == before, "until they look away again")
	_look_at_it(false)
	_behind.step(_player, _descent.lair, _descent.built, 0.1)
	_check(_descent.built._painters[_room].looks != before, "and then it is there")


func test_whoever_could_see_it_hears_it() -> void:
	await _leave_a_room()
	while _behind.last == null or _behind._parts:
		_behind.step(_player, _descent.lair, _descent.built, 0.1)
	_check(_behind.sound != null and _behind.sound.stream == _descent.plan.theme.turns, "right behind them")
	_check(_descent.plan.room_at(_behind.sound.global_position) == _room, "where it was")


## What stands there tells how to stay alive.
func test_the_first_room_stays_until_something_is_done() -> void:
	await _leave_a_room(true)
	_let_time_pass()
	_check(_room.turned_to == Vector3.INF, "somebody may still have to read it")
	_descent.built.done = 1
	_let_time_pass()
	_check(_room.turned_to != Vector3.INF, "now it is for whoever comes back")


func test_those_who_lay_there_are_gone_and_statues_have_turned() -> void:
	var plan := FloorPlan.of(3, 2)
	var built := BuiltFloor.new(plan)
	stage.add_child(built)
	built.build_all()
	var count := 0
	for figure: StillFigure in built.get_children().filter(func(child: Node) -> bool: return child is StillFigure):
		var room := plan.room_at(figure.position)
		var goal := room.middle + AWAY
		room.turn_to(goal, plan.theme)
		built.swap_looks(room, built.looks_of(room))
		if figure.figure.pose == Dressing.Pose.STATUE:
			_near(angle_difference(figure.rotation.y, atan2(figure.position.x - goal.x, figure.position.z - goal.z)), 0.0, 0.01, "it looks there")
		else:
			_check(figure.multimesh.visible_instance_count == 0, "only their light is left")
		room.turn_to(Vector3.INF, plan.theme)
		built.swap_looks(room, built.looks_of(room))
		_near(angle_difference(figure.rotation.y, figure.figure.yaw), 0.0, 0.01, "as it was")
		_check(figure.multimesh.visible_instance_count == -1, "with all that there is of them")
		count += 1
	_check(count >= 4, "%d of them" % count)
