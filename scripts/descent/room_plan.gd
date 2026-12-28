class_name RoomPlan
extends RefCounted
## One room of a floor below: its doors, what stands in it, and its lamp. It is a square, and
## what stands in it lies on whole metres, so whoever looks for a way can count them.

const Pattern := ArenaBlock.Pattern

enum Kind { EMPTY, DESKS, PILLARS, CHAMBERS, BLOCK, SHELVES, CONTAINERS, GALLERY, HOLE, HALLWAY }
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
## In rooms of these kinds there is no space for anything else.
const FULL: Array[Kind] = [Kind.HOLE, Kind.CHAMBERS, Kind.SHELVES, Kind.HALLWAY]

var place := Vector2i.ZERO
var middle := Vector3.ZERO
var height := 5.0
var kind := Kind.EMPTY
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


## Puts things into the room, turned the way they fit best between the doors.
func furnish(which: Kind, theme: DepthTheme, chance: RandomNumberGenerator) -> void:
	kind = which
	pieces.clear()
	holes.clear()
	_fill(theme, chance)
	if kind not in FULL:
		_add_crates(theme, chance)
	# The walls of a hallway already follow its doors.
	if not is_hallway():
		_turn(_best_turn(chance.randi() % 4))
	pieces = pieces.filter(_leaves_doors_free)
	for piece in pieces:
		piece.at += middle
	for i in holes.size():
		holes[i].position += Vector2(middle.x, middle.z)


func is_hallway() -> bool:
	return kind == Kind.HALLWAY


## Whether there is a wall that a deck fits along, without a door behind it or its ramp. Of
## everything else a part may be missing.
func has_space_for_gallery(theme: DepthTheme) -> bool:
	var trial := RoomPlan.new()
	trial.doors = doors
	trial._add_gallery(theme)
	trial._turn(trial._best_turn(0))
	return trial.pieces.all(trial._leaves_doors_free)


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


## Where somebody goes through that door on their way from here to there, on the floor.
func through(side: int, from: Vector3, to: Vector3) -> Vector3:
	var out := way(side)
	var along := Vector3(absf(out.z), 0.0, absf(out.x))
	var room := maxf(doors[side].y * 0.5 - 0.5, 0.0)
	var where := clampf(((from + to) * 0.5 - middle).dot(along), doors[side].x - room, doors[side].x + room)
	return middle + out * PITCH * 0.5 + along * where


# --- What stands in it, from its middle -----------------------------------


func _fill(theme: DepthTheme, chance: RandomNumberGenerator) -> void:
	match kind:
		Kind.DESKS:
			_add_desks(theme, chance)
		Kind.PILLARS:
			_add_pillars(theme)
		Kind.CHAMBERS:
			_add_chambers(theme)
		Kind.BLOCK:
			_add(Vector3.ZERO, Vector3(5.0, height, 5.0), theme.wall)
		Kind.SHELVES:
			_add_shelves(theme, chance)
		Kind.CONTAINERS:
			_add_containers(theme, chance)
		Kind.GALLERY:
			_add_gallery(theme)
		Kind.HOLE:
			_dig(theme)
		Kind.HALLWAY:
			_add_hallway(theme)


func _add(at: Vector3, size: Vector3, color: Color) -> RoomPiece:
	var piece := RoomPiece.new(at, size, color)
	pieces.append(piece)
	return piece


## Two rows of them with a screen on each, to hop over or to hide behind.
func _add_desks(theme: DepthTheme, chance: RandomNumberGenerator) -> void:
	for x: float in [-2.0, 2.0]:
		for z: float in [-3.0, 0.0, 3.0]:
			if chance.randf() < 0.85:
				_add(Vector3(x, 0.0, z), Vector3(3.0, 0.9, 1.0), theme.things[0]).with_trim()
				_add(Vector3(x, 0.9, z + 0.4), Vector3(3.0, 0.7, 0.2), theme.things[1])


func _add_pillars(theme: DepthTheme) -> void:
	for x: float in [-2.8, 2.8]:
		for z: float in [-2.8, 2.8]:
			_add(Vector3(x, 0.0, z), Vector3(1.4, height, 1.4), theme.wall).shape = RoomPiece.Shape.PILLAR


## Four small rooms in one, with two ways out of each.
func _add_chambers(theme: DepthTheme) -> void:
	_add(Vector3.ZERO, Vector3(4.0, height, 0.6), theme.wall)
	_add(Vector3.ZERO, Vector3(0.6, height, 4.0), theme.wall)
	for side: float in [-1.0, 1.0]:
		_add(Vector3(side * 5.75, 0.0, 0.0), Vector3(1.5, height, 0.6), theme.wall)
		_add(Vector3(0.0, 0.0, side * 5.75), Vector3(0.6, height, 1.5), theme.wall)


## High ones, with a way across in the middle.
func _add_shelves(theme: DepthTheme, chance: RandomNumberGenerator) -> void:
	for x: float in [-3.0, 0.0, 3.0]:
		for z: float in [-2.0, 2.0]:
			_add(Vector3(x, 0.0, z), Vector3(1.0, 2.6, 3.0), theme.things[chance.randi() % 3])\
					.with_pattern(Pattern.BEAMS, theme.lines).with_trim()


func _add_containers(theme: DepthTheme, chance: RandomNumberGenerator) -> void:
	var first := chance.randi() % theme.things.size()
	_add(Vector3(-2.0, 0.0, -0.5), Vector3(3.0, 2.6, 6.0), theme.things[first])\
			.with_pattern(Pattern.TILES, theme.lines).with_trim()
	_add(Vector3(2.0, 0.0, 1.0), Vector3(3.0, 2.6, 3.0), theme.things[(first + 1) % theme.things.size()])\
			.with_pattern(Pattern.TILES, theme.lines).with_trim()


## A deck along one wall with a ramp up to it. It is worth the climb.
func _add_gallery(theme: DepthTheme) -> void:
	_add(Vector3(0.0, 0.0, -5.0), Vector3(INSIDE, DECK, 3.0), theme.things[1]).with_trim()
	_add(Vector3(-3.0, 0.0, -2.5), Vector3(5.0, DECK, 2.0), theme.things[2]).shape = RoomPiece.Shape.RAMP
	_add(Vector3(3.0, 0.0, -2.5), Vector3(7.0, DECK, 2.0), theme.things[1]).with_trim()


## Whoever does not want to walk around it can jump, or take the narrow bridge.
func _dig(theme: DepthTheme) -> void:
	holes.append(Rect2(-2.5, -3.5, 5.0, 7.0))
	for side: float in [-1.0, 1.0]:
		_add(Vector3(side * 3.0, -DEEP, 0.0), Vector3(1.0, DEEP - 0.5, 9.0), theme.wall)
		_add(Vector3(0.0, -DEEP, side * 4.0), Vector3(5.0, DEEP - 0.5, 1.0), theme.wall)
	_add(Vector3(0.0, -0.3, 0.0), Vector3(5.0, 0.3, 1.0), theme.things[0]).with_trim()


## All of it is wall, except for the way from each door to the middle.
func _add_hallway(theme: DepthTheme) -> void:
	var thick := (INSIDE - HALLWAY) * 0.5
	var out := (INSIDE - thick) * 0.5
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_add(Vector3(x * out, 0.0, z * out), Vector3(thick, height, thick), theme.wall)
	for side in 4:
		if not doors.has(side):
			var there := way(side)
			_add(there * out, there.abs() * thick + Vector3(absf(there.z), 0.0, absf(there.x)) * HALLWAY + Vector3.UP * height, theme.wall)
	for piece in pieces:
		piece.with_pattern(theme.wall_pattern, theme.wall_lines)


## A few that lean against the walls.
func _add_crates(theme: DepthTheme, chance: RandomNumberGenerator) -> void:
	for i in 2 + chance.randi() % 2:
		var along := float(chance.randi_range(-5, 5))
		var at := Vector3(along, 0.0, 6.0 if kind == Kind.GALLERY or chance.randf() < 0.5 else -6.0)
		var high := 1.0 if chance.randf() < 0.6 else 2.0
		_add(at, Vector3(1.0, high, 1.0), theme.things[chance.randi() % theme.things.size()]).with_trim()


# --- Turning it to fit ----------------------------------------------------


func _turn(quarters: int) -> void:
	for piece in pieces:
		piece.turned(quarters)
	if quarters % 2:
		for i in holes.size():
			var hole := holes[i]
			holes[i] = Rect2(Vector2(hole.position.y, hole.position.x), Vector2(hole.size.y, hole.size.x))


## The quarter turns with which the fewest things stand in front of doors.
func _best_turn(first: int) -> int:
	var best := first
	var fewest := INF
	for more in 4:
		var quarters := (first + more) % 4
		var in_the_way := 0.0
		for piece in pieces:
			var there := RoomPiece.new(piece.at, piece.size, piece.paint)
			there.turns = piece.turns
			if not _leaves_doors_free(there.turned(quarters)):
				in_the_way += piece.size.x * piece.size.z
		if in_the_way < fewest:
			fewest = in_the_way
			best = quarters
	return best


## Where a whole wall is missing there is always space left.
func _leaves_doors_free(piece: RoomPiece) -> bool:
	if piece.at.y + piece.size.y <= 0.0:
		return true
	return doors.keys().all(func(side: int) -> bool:
		return doors[side].y > DOOR or not lane(side).intersects(piece.ground()))
