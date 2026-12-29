class_name RoomPlan
extends RefCounted
## One room of a floor below: its doors, what it was for, what stands in it, and its lamp. It is a
## square, and what stands in it lies on whole metres, so whoever looks for a way can count them.

enum Kind { EMPTY, FURNISHED, HALLWAY }
enum Lamp { NONE, STEADY, FLICKERS, SWINGS, BURSTS }
## The way to each neighbour, as steps from room to room: ahead, right, back, left.
const SIDES: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]
## The one on which the elevator is.
const BACK := 2

## Metres from wall to wall, and from the middle of one room to that of the next.
const INSIDE := 13.0
const PITCH := 14.0
## How wide a door is, and how high. Two rooms can also be one hall.
const DOOR := 3.0
const DOOR_HEIGHT := 3.0
## Nothing stands this close to a door.
const LANE := 3.0
## A hallway is this wide and high. Somebody has to get past a Brute in there.
const HALLWAY := 5.0
const HALLWAY_HEIGHT := 3.6
## Whoever stands on a gallery is this high up.
const DECK := 2.4
## A hole goes down this far.
const DEEP := 6.0
## The lamp of a room works no matter what anybody does.
const ALONE := -1


## One straight piece of wall: its middle on the ground, and how wide it is.
class Wall:
	var place := Transform3D.IDENTITY
	var wide := 0.0

	func _init(at: Vector3, into: Vector3, how_wide: float) -> void:
		place = RoomPlan.facing(at, into)
		wide = how_wide


var place := Vector2i.ZERO
var middle := Vector3.ZERO
var height := 5.0
var kind := Kind.EMPTY
## Null if nobody knows, or if it is a hallway.
var purpose: Purpose
var lamp := Lamp.NONE
var has_own_power := false
## Which of the things that there are to do on this floor brings the light in here back, or ALONE.
var part := ALONE
## Rooms to go through from the elevator, with this one.
var depth := 0
## By side: where along the wall the middle of the door is, and how wide it is.
var doors: Dictionary[int, Vector2] = {}
var pieces: Array[RoomPiece] = []
## Where there is no floor, seen from above.
var holes: Array[Rect2] = []
## What is only there to be looked at. Nobody can run into it.
var looks: Array[RoomPiece] = []
var sheets: Array[Sheet] = []
## What somebody has written on its walls.
var words: Array[Dressing.Word] = []
## Where everything is that is not the same any more once nobody has looked for a while.
var restless := PackedVector3Array()
## Where something in there opens that nobody has built.
var openings: Array[Transform3D] = []

## Where somebody was when all of that has changed, or nowhere if it is as it was.
var turned_to := Vector3.INF

## From this number everything comes that belongs to it, and it is turned so often by a quarter.
var _luck := 0
var _quarters := 0
## The numbers of all things that there is no space for.
var _left_out: Dictionary[int, bool] = {}
var _on_walls: Array[Thing] = []
## Which of what there is to look at belongs to what the room was for: from this one up to that one.
var _own_looks := Vector2i.ZERO
var _own_sheets := Vector2i.ZERO


## Puts everything in there that belongs to it, turned the way most of it fits between the doors.
## Returns how much of it that is, from 0 to 1.
func furnish(what_for: Purpose, theme: DepthTheme, chance: RandomNumberGenerator) -> float:
	clear_out()
	kind = Kind.FURNISHED
	purpose = what_for
	height = purpose.height
	_luck = chance.randi()
	var furnisher := Furnisher.new(theme, _luck)
	var things := purpose.put_together(furnisher)
	var first := chance.randi() % 4
	var most := 0.0
	var all := 0.0
	for thing in things:
		all += thing.worth()
		thing.turn(first)
	for more in 4:
		var fits := 0.0
		for thing in things:
			fits += thing.worth() if _has_space_for(thing) else 0.0
		if fits > most:
			most = fits
			_quarters = (first + more) % 4
		for thing in things:
			thing.turn(1)
	for i in things.size():
		things[i].turn(_quarters - first + 4)
		_put_down(things[i], i)
	for hole in furnisher.holes:
		holes.append(_turned(hole))
	return most / all


## Everything of it that is only there to be looked at. That takes a while, so it is for whoever builds
## the room.
func add_looks(theme: DepthTheme) -> void:
	_own_looks.x = looks.size()
	_own_sheets.x = sheets.size()
	for thing in _put_looks(theme):
		restless.append_array(thing.restless)
		openings.append_array(thing.openings)


## Returns those things that there is space for.
func _put_looks(theme: DepthTheme) -> Array[Thing]:
	var furnisher := Furnisher.new(theme, _luck).with_looks(middle, _quarters)
	furnisher.turned_to = turned_to
	var all := purpose.put_together(furnisher)
	var things: Array[Thing] = []
	for i in all.size():
		if not _left_out.has(i):
			things.append(all[i])
			looks.append_array(all[i].looks)
			sheets.append_array(all[i].sheets)
	_own_looks.y = looks.size()
	_own_sheets.y = sheets.size()
	return things


## Nobody has looked for a while, and now everything that has a face looks there, and words say something
## else. Or it is nowhere, and all of it is as it was. Nothing that somebody can run into ever changes.
func turn_to(at: Vector3, theme: DepthTheme) -> void:
	turned_to = at
	for word in words:
		word.write(at != Vector3.INF, RandomNumberGenerator.new())
	if purpose == null:
		return
	var other_looks := looks.slice(_own_looks.y)
	var other_sheets := sheets.slice(_own_sheets.y)
	looks.resize(_own_looks.x)
	sheets.resize(_own_sheets.x)
	_put_looks(theme)
	looks.append_array(other_looks)
	sheets.append_array(other_sheets)


func clear_out() -> void:
	kind = Kind.EMPTY
	purpose = null
	pieces.clear()
	holes.clear()
	_left_out.clear()
	_on_walls.clear()


## All of it is wall, except for the way from each door to the middle.
func become_hallway(theme: DepthTheme) -> void:
	var thick := (INSIDE - HALLWAY) * 0.5
	var out := (INSIDE - thick) * 0.5
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_add_wall(Vector3(x * out, 0.0, z * out), Vector3(thick, height, thick), theme)
	for side in 4:
		if not doors.has(side):
			var there := way(side)
			_add_wall(there * out, there.abs() * thick + Vector3(absf(there.z), 0.0, absf(there.x)) * HALLWAY + Vector3.UP * height, theme)


func _add_wall(at: Vector3, size: Vector3, theme: DepthTheme) -> void:
	pieces.append(RoomPiece.new(middle + at, size, theme.wall).with_pattern(theme.wall_pattern, theme.wall_lines))


func is_hallway() -> bool:
	return kind == Kind.HALLWAY


## Whether something that belongs to the room hangs there already.
func is_wall_taken(place: Transform3D, wide: float) -> bool:
	return _on_walls.any(func(thing: Thing) -> bool:
		var aside := place.origin - middle - thing.at()
		return way(thing.side()).dot(place.basis.z) < -0.9 and Vector2(aside.x, aside.z).length() < (thing.hangs + wide) * 0.5)


## The ground in front of a door, seen from the middle of the room.
func lane(side: int) -> Rect2:
	var half := INSIDE * 0.5
	var along := doors[side].x
	var wide := doors[side].y
	match side:
		0:
			return Rect2(along - wide * 0.5, -half, wide, LANE)
		1:
			return Rect2(half - LANE, along - wide * 0.5, LANE, wide)
		2:
			return Rect2(along - wide * 0.5, half - LANE, wide, LANE)
	return Rect2(-half, along - wide * 0.5, LANE, wide)


## Whether whoever stands there is in front of a door.
func is_in_a_lane(at: Vector3) -> bool:
	return doors.keys().any(func(side: int) -> bool: return lane(side).grow(0.4).has_point(Vector2(at.x - middle.x, at.z - middle.z)))


static func way(side: int) -> Vector3:
	return Vector3(SIDES[side].x, 0.0, -SIDES[side].y)


## A place at a wall, with x along it, y up and z into the room.
static func facing(at: Vector3, into: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP.cross(into), Vector3.UP, into), at)


## The middle of the door on that side, on the floor.
func door_at(side: int) -> Vector3:
	var out := way(side)
	return middle + out * PITCH * 0.5 + Vector3(absf(out.z), 0.0, absf(out.x)) * doors[side].x


## Somewhere at the wall on that side. In a hallway it is beside the way to the door there.
func at_wall(side: int, chance: RandomNumberGenerator) -> Transform3D:
	var out := way(side)
	var across := Vector3(out.z, 0.0, out.x)
	var half := HALLWAY * 0.5
	if not is_hallway():
		return facing(middle + out * INSIDE * 0.5 + across * chance.randf_range(-5.0, 5.0), -out)
	if not doors.has(side):
		return facing(middle + out * half + across * chance.randf_range(-1.0, 1.0), -out)
	if chance.randf() < 0.5:
		across = -across
	return facing(middle + out * chance.randf_range(half + 0.8, INSIDE * 0.5 - 0.8) + across * half, -across)


## Every straight piece of wall that somebody can see in there.
func walls() -> Array[Wall]:
	var found: Array[Wall] = []
	var half := (HALLWAY if is_hallway() else INSIDE) * 0.5
	for side in 4:
		var into := -way(side)
		var along := Vector3(absf(into.z), 0.0, absf(into.x))
		var back := middle - into * INSIDE * 0.5
		if not doors.has(side):
			found.append(Wall.new(middle - into * half, into, half * 2.0))
			continue
		var door := doors[side]
		for ends: Vector2 in [Vector2(-half, door.x - door.y * 0.5), Vector2(door.x + door.y * 0.5, half)]:
			if ends.y - ends.x > 0.1:
				found.append(Wall.new(back + along * (ends.x + ends.y) * 0.5, into, ends.y - ends.x))
		if is_hallway():
			for aside: Vector3 in [along, -along]:
				found.append(Wall.new(back + into * (INSIDE - HALLWAY) * 0.25 + aside * half, -aside, (INSIDE - HALLWAY) * 0.5))
	return found


## Where somebody goes through that door on their way from here to there, on the floor.
func through(side: int, from: Vector3, to: Vector3) -> Vector3:
	var out := way(side)
	var along := Vector3(absf(out.z), 0.0, absf(out.x))
	var room := maxf(doors[side].y * 0.5 - 0.5, 0.0)
	var where := clampf(((from + to) * 0.5 - middle).dot(along), doors[side].x - room, doors[side].x + room)
	return middle + out * PITCH * 0.5 + along * where


# --- What stands in it ----------------------------------------------------


func _put_down(thing: Thing, number: int) -> void:
	if not _has_space_for(thing):
		_left_out[number] = true
		return
	for piece in thing.pieces:
		piece.at += middle
		pieces.append(piece)
	if thing.hangs > 0.0:
		_on_walls.append(thing)


## Nothing stands in front of a door, or hangs where there is no wall. Where a whole wall is missing
## there is always space left.
func _has_space_for(thing: Thing) -> bool:
	if thing.hangs > 0.0 and doors.has(thing.side()):
		var door := doors[thing.side()]
		if door.y > DOOR or absf(thing.along() - door.x) < (door.y + thing.hangs) * 0.5:
			return false
	var ground := thing.ground()
	var at := Vector2(thing.at().x, thing.at().z)
	return doors.keys().all(func(side: int) -> bool:
		return doors[side].y > DOOR or not (lane(side).intersects(ground) if ground.has_area() else lane(side).has_point(at)))


## A piece of the ground, turned like the room and moved to it.
func _turned(ground: Rect2) -> Rect2:
	var piece := RoomPiece.new(Vector3(ground.get_center().x, 0.0, ground.get_center().y), Vector3(ground.size.x, 0.0, ground.size.y), Color.BLACK)
	var there := piece.turned(_quarters).ground()
	return Rect2(there.position + Vector2(middle.x, middle.z), there.size)
