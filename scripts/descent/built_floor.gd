class_name BuiltFloor
extends Node3D
## One floor below that somebody can stand in, built from its plan. That takes a while, so it is
## done room by room while the elevator is on its way.

const SIDES := RoomPlan.SIDES
const WALL := 1.0
const SLAB := 0.5
## A green sign over the door that leads back towards the elevator.
const EXIT := Color("3ee08a")
const EXIT_SIZE := Vector3(0.9, 0.22, 0.06)
## Where the lamp of a room hangs that has something in its middle.
const ASIDE := Vector3(3.6, 0.0, 3.6)
## How far below the floor somebody dies in a hole. There have to be clouds above that.
const BOTTOM := {DeadlyPlace.Kind.VOID: 3.6, DeadlyPlace.Kind.LAVA: 2.6, DeadlyPlace.Kind.SHARKS: 2.2}
const DARK_CLOUDS := [Color(0.16, 0.17, 0.2), Color(0.05, 0.05, 0.07)]
## In an alarm, so much of its light gets into rooms without a lamp.
const LEAKS := 0.45

var plan: FloorPlan
var lamps: Dictionary[RoomPlan, DepthLamp] = {}
var supplies: Array[SupplyBox] = []
var doorman := Doorman.new()
var is_alarm := false
## How loud the siren is, from 0 to 1.
var swell := 0.0

var _next := 0
var _posts: Dictionary[Vector3, bool] = {}


func _init(of_plan: FloorPlan) -> void:
	plan = of_plan
	add_child(doorman)


func is_finished() -> bool:
	return _next >= plan.rooms.size()


func build_next() -> void:
	if is_finished():
		return
	var room := plan.rooms[_next]
	_next += 1
	# All of its blocks have to be there before the painter gets to work.
	var painter := ArenaPainter.new()
	painter.position = room.middle
	_add_floor(painter, room)
	_add_walls(painter, room)
	for piece in room.pieces:
		var block := piece.to_block()
		block.position -= room.middle
		painter.add_child(block)
	add_child(painter)
	_add_lamp(room)
	_add_deadly_places(room)
	if is_finished():
		_add_supplies()


func build_all() -> void:
	while not is_finished():
		build_next()


## All lamps get this share of their light, but only those that have power. So do the doors. In an
## alarm, every lamp glows red instead, and it is as old as that, in seconds.
func shine(share: float, errand: Errand, alarm := 0.0) -> void:
	is_alarm = alarm > 0.0
	swell = Elevator.swell(alarm)
	doorman.is_alarm = is_alarm
	for door in doorman.doors:
		door.has_power = is_alarm or door.rooms.any(func(room: RoomPlan) -> bool:
			return room.part != RoomPlan.ALONE and errand.is_lit(room.part))
	for room in lamps:
		lamps[room].power = share if is_alarm or errand.is_lit(room.part) else 0.0
		lamps[room].is_alarm = is_alarm
		lamps[room].swell = swell


## How bright it is there because of a lamp, from 0 to 1. The elevator has one of its own.
func light_at(at: Vector3) -> float:
	var room := plan.room_at(at)
	if room == null:
		return 1.0
	if lamps.has(room):
		return lamps[room].glow
	return LEAKS * swell if is_alarm else 0.0


func refill() -> void:
	for box in supplies:
		if not box.is_there():
			box.come_back()


# --- What a room is made of -----------------------------------------------


func _block(painter: Node3D, at: Vector3, size: Vector3, color: Color) -> ArenaBlock:
	var block := RoomPiece.new(at, size, color).to_block()
	painter.add_child(block)
	return block


## Everything from here on is seen from the middle of the room.
func _add_floor(painter: Node3D, room: RoomPlan) -> void:
	var half := RoomPlan.PITCH * 0.5
	var parts: Array[Rect2] = [Rect2(-half, -half, RoomPlan.PITCH, RoomPlan.PITCH)]
	for hole in room.holes:
		var gap := Rect2(hole.position - Vector2(room.middle.x, room.middle.z), hole.size)
		parts = [
			Rect2(-half, -half, RoomPlan.PITCH, gap.position.y + half), Rect2(-half, gap.end.y, RoomPlan.PITCH, half - gap.end.y),
			Rect2(-half, gap.position.y, gap.position.x + half, gap.size.y), Rect2(gap.end.x, gap.position.y, half - gap.end.x, gap.size.y),
		]
	for part in parts:
		var middle := part.get_center()
		var slab := _block(painter, Vector3(middle.x, -SLAB, middle.y), Vector3(part.size.x, SLAB, part.size.y), plan.theme.ground)
		slab.pattern = ArenaBlock.Pattern.SLABS
		slab.accent = plan.theme.lines
	_block(painter, Vector3(0.0, room.height, 0.0), Vector3(RoomPlan.PITCH, SLAB, RoomPlan.PITCH), plan.theme.wall.darkened(0.35))


## Two rooms share the wall between them, and the one that comes first in their row builds it.
func _add_walls(painter: Node3D, room: RoomPlan) -> void:
	for side in 4:
		var has_next := plan.neighbour(room, side) != null
		if side < 2 or not has_next:
			_add_wall(painter, room, side)
		if side < 2 and has_next and room.doors.get(side, Vector2.ZERO).y == RoomPlan.DOOR:
			doorman.add(plan, room, side)
	for corner: Vector3 in [Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, -1), Vector3(-1, 0, 1)]:
		var at := room.middle + corner * RoomPlan.PITCH * 0.5
		if not _posts.has(at):
			_posts[at] = true
			# As high as the first room, because one of the others may be higher than this one.
			_block(painter, at - room.middle, Vector3(WALL, plan.entry().height, WALL), plan.theme.wall)


func _add_wall(painter: Node3D, room: RoomPlan, side: int) -> void:
	var half := RoomPlan.INSIDE * 0.5
	var door := room.doors.get(side, Vector2(half, 0.0)) as Vector2
	var next := plan.neighbour(room, side)
	var high := maxf(room.height, next.height) if next else room.height
	for ends: Vector2 in [Vector2(-half, door.x - door.y * 0.5), Vector2(door.x + door.y * 0.5, half)]:
		if ends.y - ends.x > 0.1:
			_add_part(painter, side, ends, 0.0, high)
	if door.y == RoomPlan.DOOR:
		var ends := Vector2(door.x - door.y * 0.5, door.x + door.y * 0.5)
		_add_part(painter, side, ends, RoomPlan.DOOR_HEIGHT, high)
	if door.y in [RoomPlan.DOOR, RoomPlan.HALLWAY]:
		_add_sign(painter, room, side, door)


## One part of a wall, from here to there along it.
func _add_part(painter: Node3D, side: int, ends: Vector2, low: float, high: float) -> void:
	var out := _way(side) * RoomPlan.PITCH * 0.5
	var along := Vector3(absf(out.z), 0.0, absf(out.x)).normalized()
	var size := along * (ends.y - ends.x) + _way(side).abs() * WALL + Vector3.UP * (high - low)
	var wall := _block(painter, out + along * (ends.x + ends.y) * 0.5 + Vector3.UP * low, size, plan.theme.wall)
	wall.pattern = plan.theme.wall_pattern
	wall.accent = plan.theme.wall_lines


static func _way(side: int) -> Vector3:
	return Vector3(SIDES[side].x, 0.0, -SIDES[side].y)


## Hangs on the side from which it leads back, on the wall or from the ceiling of a hallway.
func _add_sign(painter: Node3D, room: RoomPlan, side: int, door: Vector2) -> void:
	var next := plan.neighbour(room, side)
	var seen_from := 0.0
	if next == null:
		# Only the door of the elevator has nothing behind it.
		seen_from = -1.0
	elif next.depth != room.depth:
		seen_from = 1.0 if next.depth > room.depth else -1.0
	else:
		return
	var out := _way(side)
	var across := Vector3(absf(out.z), 0.0, absf(out.x))
	var at := out * (RoomPlan.PITCH * 0.5 + seen_from * (WALL * 0.5 + EXIT_SIZE.z * 0.5)) + across * door.x
	var sign_block := RoomPiece.new(at + Vector3.UP * (RoomPlan.DOOR_HEIGHT + 0.12), EXIT_SIZE, EXIT).as_light()
	sign_block.turns = 0 if out.x == 0.0 else 1
	painter.add_child(sign_block.to_block())
	if door.y == RoomPlan.HALLWAY:
		# Nobody sees it from the wrong side, and something holds it.
		var back := RoomPiece.new(sign_block.at - out * seen_from * EXIT_SIZE.z, EXIT_SIZE + Vector3.UP * 0.3, Color.BLACK).as_light(0.0)
		back.turns = sign_block.turns
		painter.add_child(back.to_block())


func _add_lamp(room: RoomPlan) -> void:
	if room.lamp == RoomPlan.Lamp.NONE:
		return
	var lamp := DepthLamp.new()
	lamp.color = plan.theme.lamp
	lamp.flickers = room.lamp == RoomPlan.Lamp.FLICKERS
	lamp.height = room.height
	var aside := ASIDE if room.kind in [RoomPlan.Kind.BLOCK, RoomPlan.Kind.CHAMBERS] else Vector3.ZERO
	lamp.position = room.middle + aside + Vector3.UP * (room.height - DepthLamp.SIZE.y * 0.5)
	lamps[room] = lamp
	add_child(lamp)


## In the order of the plan, so that every game means the same one.
func _add_supplies() -> void:
	for spot in plan.supplies:
		var box := SupplyBox.new(spot.kind)
		box.position = spot.at
		supplies.append(box)
		add_child(box)


func _add_deadly_places(room: RoomPlan) -> void:
	for hole in room.holes:
		var place := DeadlyPlace.new()
		place.kind = plan.theme.holes
		place.clouds_light = DARK_CLOUDS[0]
		place.clouds_shade = DARK_CLOUDS[1]
		place.size = Vector3(hole.size.x, RoomPlan.DEEP, hole.size.y)
		var middle := hole.get_center()
		place.position = Vector3(middle.x, -BOTTOM[plan.theme.holes], middle.y)
		add_child(place)
