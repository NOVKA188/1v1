class_name BuiltFloor
extends Node3D
## One floor below that somebody can stand in, built from its plan. That takes a while, so it is
## done room by room while the elevator is on its way.

const SIDES := RoomPlan.SIDES
const CORNERS: Array[Vector3] = [Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, -1), Vector3(-1, 0, 1)]
const WALL := 1.0
const SLAB := 0.5
## A green sign over the door through which the way out goes.
const EXIT := Color("3ee08a")
const EXIT_SIZE := Vector3(0.9, 0.22, 0.06)
const EXIT_ASIDE := -0.95
## Where the lamp of a room hangs that has something in its middle.
const ASIDE := Vector3(3.6, 0.0, 3.6)
## How far below the floor somebody dies in a hole. There have to be clouds above that.
const BOTTOM := {DeadlyPlace.Kind.VOID: 3.6, DeadlyPlace.Kind.LAVA: 2.6, DeadlyPlace.Kind.SHARKS: 2.2}
const DARK_CLOUDS := [Color(0.16, 0.17, 0.2), Color(0.05, 0.05, 0.07)]
## In an alarm, so much of its light gets into rooms without a lamp.
const LEAKS := 0.45
## Edges to boost off do not shine down here.
const TRIM := Color("5c5a57")

var plan: FloorPlan
var lamps: Dictionary[RoomPlan, DepthLamp] = {}
var watchers: Dictionary[RoomPlan, Watcher] = {}
var supplies: Array[SupplyBox] = []
var doorman := Doorman.new()
var is_alarm := false
## How loud the siren is, from 0 to 1.
var swell := 0.0
## How bright it is in the elevator, from 0 to 1.
var cabin_light := 1.0
## So many things are done here.
var done := 0

var _next := 0
var _painters: Dictionary[RoomPlan, ArenaPainter] = {}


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
	plan.dress(room)
	# All of its blocks have to be there before the painter gets to work.
	var painter := ArenaPainter.new()
	painter.trim = TRIM
	painter.position = room.middle
	_add_floor(painter, room)
	_add_walls(painter, room)
	for piece in room.pieces:
		var block := piece.to_block()
		block.position -= room.middle
		painter.add_child(block)
	if DisplayServer.get_name() != "headless":
		painter.looks = looks_of(room)
	add_child(painter)
	_painters[room] = painter
	_add_lamp(room)
	_add_deadly_places(room)
	if room.purpose and room.purpose.watcher:
		watchers[room] = room.purpose.watcher.call(room, plan)
		add_child(watchers[room])
	if is_finished():
		_add_supplies()
		for figure in plan.dressing.figures:
			add_child(StillFigure.new(figure))


func build_all() -> void:
	while not is_finished():
		build_next()


## All lamps get this share of their light, but only those that have power. So do the doors. In an
## alarm, every lamp glows red instead, and it is as old as that, in seconds.
func shine(share: float, errand: Errand, alarm := 0.0) -> void:
	is_alarm = alarm > 0.0
	done = errand.most_done
	swell = Elevator.swell(alarm)
	doorman.is_alarm = is_alarm
	for door in doorman.doors:
		door.has_power = is_alarm or door.rooms.any(func(room: RoomPlan) -> bool:
			return room.part != RoomPlan.ALONE and errand.is_lit(room.part))
	for room in lamps:
		lamps[room].has_power = is_alarm or errand.is_lit(room.part)
		lamps[room].power = share if lamps[room].has_power else 0.0
		lamps[room].is_alarm = is_alarm
		lamps[room].swell = swell
	for room in watchers:
		if lamps.has(room):
			lamps[room].power *= 1.0 - watchers[room].presence()


## How much there is of whatever looks at whoever plays this game, from 0 to 1.
func presence() -> float:
	return watchers.values().reduce(func(most: float, one: Watcher) -> float: return maxf(most, one.presence()), 0.0)


## How bright it is there because of a lamp, from 0 to 1.
func light_at(at: Vector3) -> float:
	var room := plan.room_at(at)
	if room == null:
		return cabin_light
	if lamps.has(room) and not lamps[room].is_broken:
		return lamps[room].glow
	return LEAKS * swell if is_alarm else 0.0


## Whether a lamp keeps the dark away there, even if it is out for a moment. In an alarm none of them
## does. The cabin has light of its own.
func is_lit(at: Vector3) -> bool:
	var room := plan.room_at(at)
	return room == null or not is_alarm and lamps.has(room) and lamps[room].has_power and not lamps[room].is_broken


## Those that are broken, by the numbers of their rooms, for somebody who comes later.
func broken_lamps() -> PackedInt32Array:
	var found := PackedInt32Array()
	for room in lamps:
		if lamps[room].glass:
			found.append(plan.rooms.find(room))
	return found


## They have been broken for a while.
func break_lamps(rooms: PackedInt32Array) -> void:
	for i in rooms:
		if i >= 0 and i < plan.rooms.size() and lamps.has(plan.rooms[i]) and not lamps[plan.rooms[i]].is_broken:
			lamps[plan.rooms[i]].shatter(Vector3.ZERO, 0.0, true)


## Nobody can stand on that room any more. Returns all that there is of it, the room itself first, for
## whoever lets it fall.
func cut_loose(room: RoomPlan) -> Array[Node3D]:
	var painter := _painters[room]
	for block in painter.find_children("*", "ArenaBlock", true, false):
		block.queue_free()
	if watchers.has(room):
		watchers[room].queue_free()
		watchers.erase(room)
	var parts: Array[Node3D] = [painter]
	parts.append_array(doorman.let_go(room))
	if lamps.has(room):
		parts.append(lamps[room])
		lamps.erase(room)
	for thing in get_children():
		if (thing is SupplyBox or thing is StillFigure or thing is DeadlyPlace) and plan.room_at(thing.position) == room:
			parts.append(thing)
	return parts


## What there is to look at in there and nothing more. Nobody has to run into it, so one block is enough
## to draw all of it.
func looks_of(room: RoomPlan) -> BlockMesh:
	var mesh := BlockMesh.new()
	var place := Transform3D(Basis.IDENTITY, -room.middle)
	for piece in room.looks:
		mesh.add_plain(piece.shape, place * piece.place(), piece.paint, piece.glow)
	for sheet in room.sheets:
		mesh.add_sheet(sheet, place)
	for word in room.words:
		for stroke in word.strokes:
			mesh.add_sheet(stroke, place)
	return mesh


## From now on it looks like this in there, and whoever stands or lies there has changed along with it.
func swap_looks(room: RoomPlan, looks: BlockMesh) -> void:
	_painters[room].swap_looks(looks)
	for figure in get_children():
		if figure is StillFigure and plan.room_at(figure.position) == room:
			figure.turn_to(room.turned_to)


func refill() -> void:
	for box in supplies:
		if not box.is_there():
			box.renew()


# --- What a room is made of -----------------------------------------------


func _block(painter: Node3D, at: Vector3, size: Vector3, color: Color) -> ArenaBlock:
	var block := RoomPiece.new(at, size, color).to_block()
	painter.add_child(block)
	return block


## Everything from here on is seen from the middle of the room.
func _add_floor(painter: Node3D, room: RoomPlan) -> void:
	var half := RoomPlan.PITCH * 0.5
	var paint := plan.theme.ground
	var lines := plan.theme.lines
	var pattern := ArenaBlock.Pattern.SLABS
	var above := plan.theme.wall.darkened(0.35)
	var look := plan.look_of(room)
	if look and look.ground.a > 0.0:
		paint = look.ground
		lines = look.ground_lines
		pattern = look.ground_pattern
	if look and look.ceiling.a > 0.0:
		above = look.ceiling
	var parts: Array[Rect2] = [Rect2(-half, -half, RoomPlan.PITCH, RoomPlan.PITCH)]
	for hole in room.holes:
		var gap := Rect2(hole.position - Vector2(room.middle.x, room.middle.z), hole.size)
		parts = [
			Rect2(-half, -half, RoomPlan.PITCH, gap.position.y + half), Rect2(-half, gap.end.y, RoomPlan.PITCH, half - gap.end.y),
			Rect2(-half, gap.position.y, gap.position.x + half, gap.size.y), Rect2(gap.end.x, gap.position.y, half - gap.end.x, gap.size.y),
		]
	for part in parts:
		var middle := part.get_center()
		var slab := _block(painter, Vector3(middle.x, -SLAB, middle.y), Vector3(part.size.x, SLAB, part.size.y), paint)
		slab.pattern = pattern
		slab.accent = lines
	_block(painter, Vector3(0.0, room.height, 0.0), Vector3(RoomPlan.PITCH, SLAB, RoomPlan.PITCH), above)


## Two rooms share the wall between them, and the one that comes first in their row builds it.
func _add_walls(painter: Node3D, room: RoomPlan) -> void:
	for side in 4:
		var has_next := plan.neighbour(room, side) != null
		if side < 2 or not has_next:
			_add_wall(painter, room, side)
		if side < 2 and has_next and room.doors.get(side, Vector2.ZERO).y == RoomPlan.DOOR:
			doorman.add(plan, room, side)
	for corner in CORNERS:
		_add_post(painter, room, corner)


## Up to four rooms share a corner. The last of them to fall has the post there, and it is as high as
## the highest of them.
func _add_post(painter: Node3D, room: RoomPlan, corner: Vector3) -> void:
	var at := corner * RoomPlan.PITCH * 0.5
	var others := CORNERS.map(func(way: Vector3) -> RoomPlan: return plan.room_at(room.middle + at + way))
	others = others.filter(func(other: RoomPlan) -> bool: return other != null)
	var last := others.map(plan.escape.place_of).max() as int
	if room == others.filter(func(other: RoomPlan) -> bool: return plan.escape.place_of(other) == last)[0]:
		var high := others.map(func(other: RoomPlan) -> float: return other.height).max() as float
		_block(painter, at, Vector3(WALL, high, WALL), plan.theme.wall)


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
	var out := RoomPlan.way(side) * RoomPlan.PITCH * 0.5
	var along := Vector3(absf(out.z), 0.0, absf(out.x)).normalized()
	var size := along * (ends.y - ends.x) + RoomPlan.way(side).abs() * WALL + Vector3.UP * (high - low)
	var wall := _block(painter, out + along * (ends.x + ends.y) * 0.5 + Vector3.UP * low, size, plan.theme.wall)
	wall.pattern = plan.theme.wall_pattern
	wall.accent = plan.theme.wall_lines


## Hangs over the way out of a room, on the wall or from the ceiling of a hallway.
func _add_sign(painter: Node3D, room: RoomPlan, side: int, door: Vector2) -> void:
	var next := plan.neighbour(room, side)
	var seen_from := 0.0
	if plan.is_bottom() or plan.escape.exit_of(room) == side:
		seen_from = -1.0
	elif next and plan.escape.exit_of(next) == (side + 2) % 4:
		seen_from = 1.0
	else:
		return
	var out := RoomPlan.way(side)
	var across := Vector3(absf(out.z), 0.0, absf(out.x))
	var at := out * (RoomPlan.PITCH * 0.5 + seen_from * (WALL * 0.5 + EXIT_SIZE.z * 0.5)) + across * door.x
	if door.y == RoomPlan.DOOR:
		# To the left of the name of the room behind it.
		at += Vector3.UP.cross(out) * seen_from * EXIT_ASIDE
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
	lamp.swings = room.lamp == RoomPlan.Lamp.SWINGS
	lamp.bursts = room.lamp == RoomPlan.Lamp.BURSTS
	lamp.height = room.height
	var aside := ASIDE if plan.height_of(FloorPlan.cell_at(room.middle)) == FloorPlan.WALL else Vector3.ZERO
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
		place.is_old = true
		place.size = Vector3(hole.size.x, RoomPlan.DEEP, hole.size.y)
		var middle := hole.get_center()
		place.position = Vector3(middle.x, -BOTTOM[plan.theme.holes], middle.y)
		add_child(place)
