class_name FloorMap
extends Control
## The rooms of a floor below that any of you have been in, seen from above, with what still lies
## in them and what there is to do there. A bright end is a door that nobody has gone through yet. Once
## all of you have to run, a line shows the way out. It is drawn in metres, and the way ahead of the
## elevator is up.

const ROOM := Color("566179")
## One whose lamp keeps the dark away.
const LIT := Color("93907f")
const UNSEEN := Color("c3cbdb")
const SHADE := Pointer.SHADE
## How far the wall between two rooms reaches from the middle of one, and what is behind it.
const WALL := Vector2(RoomPlan.INSIDE * 0.5, RoomPlan.INSIDE * 0.5 + 1.0)
const BEHIND := WALL.y + 1.6
const BULLET := Vector2(1.7, 3.2)
const CROSS := Vector2(1.3, 3.8)
const FRIEND := 1.7
const LINE := 1.5
## What there is to do, from its middle to each of its tips.
const MARK := 3.4
const DONE := 2.2
## You, from your middle to the tip, and what is around it.
const TIP := 3.0
const EDGE := 0.9

var _descent: Descent
var _you: Fighter
## Pixels for each metre.
var _scale := 3.0


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func show_floor(descent: Descent, you: Fighter) -> void:
	_descent = descent
	_you = you
	custom_minimum_size = Vector2(_descent.plan.area.size) * _scale


## Where that is on the map, in pixels.
func spot_of(at: Vector3) -> Vector2:
	return _corner() + _flat(at) * _scale


## Whatever there is to do that somebody has found, also once it is done. Nobody needs to know where
## a fuse was. The main switch is only there once it is all that is left, and then nobody has to look
## for it.
func marks() -> Array[Chore]:
	return _descent.errand.chores.filter(func(chore: Chore) -> bool:
		if chore is MainSwitch:
			return _descent.is_down_to_switch()
		return _descent.seen.has(_descent.plan.room_at(chore.position)) and not (chore is Fuse and chore.is_done()))


## From where you are through all doors to the elevator, or nothing if nobody has to run.
func way_out() -> PackedVector2Array:
	var line := PackedVector2Array()
	if _descent.is_run() and not Elevator.holds(_you.position):
		line.append(_flat(_you.position))
		for door in _descent.collapse.way_out.doors_from(_you.position):
			line.append(_flat(door))
	return line


## Where the middle of the elevator would be if it were drawn there.
func _corner() -> Vector2:
	var aside := maxf(size.x - custom_minimum_size.x, 0.0) * 0.5
	return Vector2(aside, 0.0) - Vector2(_descent.plan.area.position) * _scale


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


# --- Drawing --------------------------------------------------------------


func _draw() -> void:
	draw_set_transform(_corner(), 0.0, Vector2.ONE * _scale)
	for room: RoomPlan in _descent.seen:
		_draw_room(room)
	_draw_square(Vector2.ZERO, Vector2.ONE * FloorPlan.CABIN, WaySigns.LIFT)
	for box in _descent.built.supplies:
		if box.is_there() and _descent.seen.has(_descent.plan.room_at(box.position)):
			_draw_box(_flat(box.position), box.kind)
	for chore in marks():
		_draw_mark(_flat(chore.position), chore.is_done())
	var line := way_out()
	if line:
		draw_polyline(line, BuiltFloor.EXIT, LINE)
	for who in _descent.everybody():
		if who != _you:
			draw_circle(_flat(who.position), FRIEND + EDGE * 0.6, SHADE)
			draw_circle(_flat(who.position), FRIEND, Seat.text_color(who.color()))
	_draw_you()


## A hallway only has its ways to the doors.
func _draw_room(room: RoomPlan) -> void:
	var middle := _flat(room.middle)
	var color := LIT if _descent.built.is_lit(room.middle) else ROOM
	_draw_square(middle, Vector2.ONE * (RoomPlan.HALLWAY if room.is_hallway() else RoomPlan.INSIDE), color)
	for side: int in room.doors:
		var next := _descent.plan.neighbour(room, side)
		if next and not _descent.seen.has(next):
			_draw_way(room, side, WALL.x, BEHIND, room.doors[side].y, UNSEEN)
		if room.is_hallway():
			_draw_way(room, side, 0.0, WALL.x, RoomPlan.HALLWAY, color)
		_draw_way(room, side, WALL.x, WALL.y, room.doors[side].y, color)


## Out through a door, from so far to so far away from the middle of the room.
func _draw_way(room: RoomPlan, side: int, from: float, to: float, wide: float, color: Color) -> void:
	var out := Vector2(RoomPlan.SIDES[side]) * Vector2(1.0, -1.0)
	var middle := _flat(room.middle) + out * (from + to) * 0.5 + out.orthogonal().abs() * room.doors[side].x
	_draw_square(middle, out.abs() * (to - from) + out.orthogonal().abs() * wide, color)


func _draw_square(middle: Vector2, wide: Vector2, color: Color) -> void:
	draw_rect(Rect2(middle - wide * 0.5, wide), color)


func _draw_box(at: Vector2, kind: FloorPlan.Supply) -> void:
	if kind == FloorPlan.Supply.AMMO:
		_draw_square(at, BULLET, SupplyBox.SHOTS)
	else:
		_draw_square(at, CROSS, Color.WHITE)
		_draw_square(at, Vector2(CROSS.y, CROSS.x), Color.WHITE)


func _draw_mark(at: Vector2, is_done: bool) -> void:
	var tip := DONE if is_done else MARK
	for edge: float in [EDGE, 0.0]:
		var points := PackedVector2Array()
		for way: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
			points.append(at + way * (tip + edge))
		draw_colored_polygon(points, SHADE if edge > 0.0 else Chore.READY if is_done else Chore.TO_DO)


## With a tip that shows where you look.
func _draw_you() -> void:
	var ahead := Vector2.UP.rotated(-_you.yaw)
	var aside := ahead.orthogonal()
	for edge: float in [EDGE, 0.0]:
		var back := -ahead * (TIP * 0.7 + edge * 0.6)
		var points := PackedVector2Array([ahead * (TIP + edge * 2.0), back + aside * (TIP * 0.7 + edge), back - aside * (TIP * 0.7 + edge)])
		for i in 3:
			points[i] += _flat(_you.position)
		draw_colored_polygon(points, SHADE if edge > 0.0 else Seat.text_color(_you.color()))
