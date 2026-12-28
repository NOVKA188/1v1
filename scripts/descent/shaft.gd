class_name Shaft
extends Node3D
## What goes by in front of the elevator's gate on its way down: a long wall with lamps, and the
## doors of floors where it does not stop. In the last of them somebody may stand. It hides that
## behind it one floor is swapped for the next.

## Metres that the wall goes up on the way.
const WAY := 34.0
const HIGH := RoomPlan.DOOR_HEIGHT
const WIDE := 5.0
const THICK := 0.2
## How far up the wall the doors are, the first one that comes by first, how big they are, and how
## far one can get in.
const DOORS: Array[float] = [24.0, 16.5, 9.0]
const DOOR := Vector3(1.8, 2.5, 1.2)
const WALL := Color("4a4540")
const LINES := Color("332f2b")
const INSIDE := Color("211f1e")
const FRAME := Color("6e665b")
const LAMP := Color("ffcf8a")
## How far behind the edge whoever is there stands, and how far they lean out to you, in radians,
## within so many seconds.
const STANDS := 0.28
const LEANS := 0.13
const LEANS_FOR := 1.0
## The light behind them.
const GLOOM := Color("8fb0c4")
const GLOOM_REACH := 2.8
const GLOOM_STRENGTH := 0.8

## Somebody who stands in the last door, and all that can be seen of them is what they are in
## front of.
var stranger := Node3D.new()

var _figure: StillFigure


func _init() -> void:
	var painter := ArenaPainter.new()
	for part in _parts():
		painter.add_child(part.to_block())
	add_child(painter)
	var figure := Dressing.Figure.new()
	figure.pose = Dressing.Pose.LOOMS
	figure.yaw = PI
	stranger.position = Vector3(0.0, DOORS[-1], -THICK * 0.5 - STANDS)
	_figure = StillFigure.new(figure)
	stranger.add_child(_figure)
	stranger.hide()
	add_child(stranger)
	var back := Vector3(0.0, DOOR.y * 0.5, STANDS - DOOR.z + 0.02)
	PlainShapes.box(stranger, Vector3(DOOR.x, DOOR.y, 0.02), back, PlainShapes.shining(GLOOM.darkened(0.4)))
	PlainShapes.lamp(stranger, GLOOM, GLOOM_REACH, GLOOM_STRENGTH, back + Vector3.BACK * 0.35)


## How much of the way it is until that door is right in front of the gate.
static func share_until(door: int) -> float:
	return (WAY - DOORS[door]) / (WAY + HIGH)


## So much of the way is over, from 0 to 1.
func go_to(share: float) -> void:
	position.y = -WAY + share * (WAY + HIGH)


func show_stranger() -> void:
	stranger.show()
	create_tween().tween_property(_figure, ^"rotation:x", -LEANS, LEANS_FOR).from(0.0)


# --- What it is made of ---------------------------------------------------


func _parts() -> Array[RoomPiece]:
	var parts: Array[RoomPiece] = []
	var low := 0.0
	for i in range(DOORS.size() - 1, -1, -1):
		_add_wall(parts, low, DOORS[i], 0.0, WIDE)
		_add_door(parts, DOORS[i])
		low = DOORS[i] + DOOR.y
	_add_wall(parts, low, WAY, 0.0, WIDE)
	var y := 3.0
	while y < WAY - 1.0:
		if DOORS.all(func(door: float) -> bool: return y < door - 0.3 or y > door + DOOR.y + 0.1):
			parts.append(RoomPiece.new(Vector3(0.0, y, 0.12), Vector3(DOOR.x, 0.16, 0.06), LAMP).as_light(0.9))
		y += 2.5
	return parts


func _add_wall(parts: Array[RoomPiece], from: float, to: float, x: float, wide: float) -> void:
	parts.append(_look(Vector3(x, from, 0.0), Vector3(wide, to - from, THICK), WALL).with_pattern(ArenaBlock.Pattern.SLABS, LINES))


## A hole in the wall with a frame around it, and a little space behind.
func _add_door(parts: Array[RoomPiece], at: float) -> void:
	var beside := (WIDE - DOOR.x) * 0.5
	var back := -THICK * 0.5 - DOOR.z * 0.5
	for side: float in [-1.0, 1.0]:
		_add_wall(parts, at, at + DOOR.y, side * (DOOR.x + beside) * 0.5, beside)
		parts.append(_look(Vector3(side * (DOOR.x + 0.1) * 0.5, at, back), Vector3(0.1, DOOR.y, DOOR.z), INSIDE))
		parts.append(_look(Vector3(side * (DOOR.x + 0.14) * 0.5, at, 0.11), Vector3(0.14, DOOR.y + 0.14, 0.04), FRAME))
	parts.append(_look(Vector3(0.0, at + DOOR.y, 0.11), Vector3(DOOR.x, 0.14, 0.04), FRAME))
	parts.append(_look(Vector3(0.0, at + DOOR.y, back), Vector3(DOOR.x, 0.1, DOOR.z), INSIDE))
	parts.append(_look(Vector3(0.0, at - 0.1, back), Vector3(DOOR.x, 0.1, DOOR.z), INSIDE))
	parts.append(_look(Vector3(0.0, at, back - DOOR.z * 0.5 - 0.05), Vector3(DOOR.x, DOOR.y, 0.1), INSIDE))


func _look(at: Vector3, size: Vector3, color: Color) -> RoomPiece:
	return RoomPiece.new(at, size, color).as_look()
