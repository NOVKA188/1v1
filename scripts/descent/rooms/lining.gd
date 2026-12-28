class_name Lining
## What the walls of a floor below are lined with, the names of its rooms above their doors, and its own
## name opposite of the elevator.

## It lies below whatever somebody has painted on a wall, so far off that wall, in metres.
const OFF := -0.003
## The edge on top of it.
const EDGE := 0.045
## How high the letters on a plate are, how thick their lines, and how much of the plate is left
## around them.
const LETTERS := 0.17
const THICK := 0.026
const AROUND := 0.09
const PLATE := LETTERS + AROUND * 2.0
## The same for a name that somebody has painted right above it.
const CHANGED := 0.15
const CHANGED_THICK := 0.032
## Where a plate is above a door, and how far to the right if there is a green sign, too.
const ABOVE := RoomPlan.DOOR_HEIGHT + 0.06
const ASIDE := 0.6
## The same for the name of the floor.
const TITLE := 0.62
const TITLE_THICK := 0.075
const TITLE_AT := 3.72


static func line(room: RoomPlan, with: Purpose) -> void:
	var high := minf(with.lining_height, room.height)
	if high <= 0.0:
		return
	for wall in room.walls():
		_cover(room, wall.place, wall.wide, 0.0, high, with)
		if high < room.height:
			room.sheets.append(Sheet.square(wall.place, Vector2(0.0, high), Vector2(wall.wide, EDGE), with.lining_lines))
	if high > RoomPlan.DOOR_HEIGHT and not room.is_hallway():
		for side: int in room.doors:
			if room.doors[side].y == RoomPlan.DOOR:
				_cover(room, _at_door(room, side), RoomPlan.DOOR, RoomPlan.DOOR_HEIGHT, high, with)


static func _cover(room: RoomPlan, wall: Transform3D, wide: float, from: float, to: float, with: Purpose) -> void:
	room.sheets.append(Sheet.square(wall.translated_local(Vector3.BACK * OFF), Vector2(0.0, (from + to) * 0.5), Vector2(wide, to - from), with.lining)\
			.with_pattern(with.lining_pattern, with.lining_lines))


## The middle of that door on the ground, with its z into the room.
static func _at_door(room: RoomPlan, side: int) -> Transform3D:
	var into := -RoomPlan.way(side)
	return RoomPlan.facing(room.middle - into * RoomPlan.INSIDE * 0.5 + Vector3(absf(into.z), 0.0, absf(into.x)) * room.doors[side].x, into)


## What is behind each of its doors.
static func name_doors(plan: FloorPlan, room: RoomPlan) -> void:
	if plan.theme.plate.a == 0.0:
		return
	for side: int in room.doors:
		var next := plan.neighbour(room, side)
		if next and next.purpose and next.purpose.title and room.doors[side].y == RoomPlan.DOOR:
			var aside := ASIDE if plan.escape.exit_of(room) == side else 0.0
			var place := _at_door(room, side).translated_local(Vector3(aside, ABOVE, 0.0))
			_put_up(room, next.purpose.title.to_upper(), place, plan.theme)
			if next.purpose.changed_to:
				_change(room, next.purpose, place)


static func _put_up(room: RoomPlan, text: String, place: Transform3D, theme: DepthTheme) -> void:
	var size := Vector3(Scrawl.width_of(text, LETTERS) + AROUND * 2.0, PLATE, 0.06)
	var board := RoomPiece.new(place.origin, size, theme.plate).as_look()
	board.turns = 0 if absf(place.basis.z.z) > 0.5 else 1
	room.looks.append(board)
	_write(room, text, place.translated_local(Vector3(0.0, AROUND, 0.03)), LETTERS, THICK, theme.ink)


## Crosses out what is on the plate.
static func _change(room: RoomPlan, purpose: Purpose, place: Transform3D) -> void:
	var half := Scrawl.width_of(purpose.title.to_upper(), LETTERS) * 0.5 + AROUND
	var on := place.translated_local(Vector3(0.0, AROUND + LETTERS * 0.5, 0.034))
	room.sheets.append(Sheet.strip(on, Vector2(-half, -0.05), Vector2(half, 0.05), CHANGED_THICK, Dressing.PAINT))
	_write(room, purpose.changed_to, place.translated_local(Vector3.UP * (PLATE + CHANGED_THICK)), CHANGED, CHANGED_THICK, Dressing.PAINT)


static func name_floor(room: RoomPlan, theme: DepthTheme) -> void:
	var place := RoomPlan.facing(room.middle + RoomPlan.way(0) * RoomPlan.INSIDE * 0.5, -RoomPlan.way(0))
	_write(room, theme.title.to_upper(), place.translated_local(Vector3.UP * TITLE_AT), TITLE, TITLE_THICK, theme.ink)


static func _write(room: RoomPlan, text: String, on: Transform3D, high: float, thick: float, color: Color) -> void:
	for one in Scrawl.lines_of(text, high):
		room.sheets.append(Sheet.strip(on, one.from, one.to, thick, color))
