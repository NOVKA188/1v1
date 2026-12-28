class_name Fittings
extends RefCounted
## What belongs to a floor below and hangs from its ceilings or lies around: pipes, ducts and loose
## cables, and a few things that only one of them has. Nobody runs into any of it.

## What only some floors have.
enum Extra { NONE, PAPERS, CHAINS, PUDDLES, COCOONS }

## So many pipes run through the hallways of a floor, at most.
const PIPES := 3
## How thick each of them is, how far below the ceiling, and what it is made of.
const THICK: Array[float] = [0.22, 0.14, 0.1]
const BELOW: Array[float] = [0.3, 0.55, 0.75]
## Chances for each of these in a room.
const PIPES_AT_WALL := 0.3
const DUCTS := 0.4
const CABLES := 0.55
## In lower rooms than this, whatever runs below the ceiling would hide the plates above the doors.
const LOW := 4.4
## How far below the ceiling the bottom of a duct is, and how far from the middle of its room.
const DUCT_BELOW := 0.75
const DUCT_ASIDE := 3.2
## Things at the walls of each hallway, at most, how much wall there has to be for one of them, and how
## much of it stays bare, in metres.
const BESIDE := 3
const LONG := 3.5
const BARE := 2.4

const RUST := Color("5a3a2b")
const STEEL := Color("4a4d52")
const RUBBER := Color("191a1d")
const PAPER := Color("b9b4a3")
const WATER := Color("33484a")
const COCOON := Color("3b2622")

## Where something could get out of a duct, below the ceilings of some rooms.
var vents: Dictionary[RoomPlan, Vector3] = {}

var _plan: FloorPlan
var _chance: RandomNumberGenerator
var _pipes := 1


func _init(plan: FloorPlan, chance: RandomNumberGenerator) -> void:
	_plan = plan
	_chance = chance
	_pipes = chance.randi_range(1, PIPES)


func fit(room: RoomPlan) -> void:
	if room.is_hallway():
		for i in _pipes:
			_run_pipe_along(room, i)
		_hang_cables(room, 1.8)
		_put_things_beside(room)
		return
	if room.purpose and room.purpose.has_own_ceiling:
		return
	for side in 4:
		var has_space := not room.doors.has(side) or room.doors[side].y == RoomPlan.DOOR and room.height >= LOW
		if has_space and _chance.randf() < PIPES_AT_WALL:
			_run_pipes_at(room, RoomPlan.facing(room.middle + RoomPlan.way(side) * RoomPlan.INSIDE * 0.5, -RoomPlan.way(side)))
	if room != _plan.entry() and room.height >= RoomPlan.DOOR_HEIGHT + DUCT_BELOW and _chance.randf() < DUCTS:
		_add_duct(room)
	_hang_cables(room, 5.5)
	_add_extra(room)


# --- Shapes ---------------------------------------------------------------


func _add(room: RoomPlan, at: Vector3, size: Vector3, color: Color, around := 0.0) -> RoomPiece:
	var piece := RoomPiece.new(at, size, color).as_look(0.0, around)
	room.looks.append(piece)
	return piece


## Straight up, or level in any direction.
func _pipe(room: RoomPlan, from: Vector3, to: Vector3, thick: float, color: Color) -> void:
	var way := to - from
	var pipe := _add(room, from, Vector3(thick, way.length(), thick), color)
	pipe.shape = RoomPiece.Shape.PILLAR
	if absf(way.y) < 0.01:
		pipe.as_look(PI * 0.5, atan2(way.z, -way.x))


# --- Below the ceiling ----------------------------------------------------


## From each door along the wall to the next one, so that it goes on from hallway to hallway.
func _run_pipe_along(room: RoomPlan, which: int) -> void:
	var edge := RoomPlan.HALLWAY * 0.5 - THICK[which] * 0.5 - 0.05
	var high := room.middle + Vector3.UP * (room.height - BELOW[which])
	for side: int in room.doors:
		var from := RoomPlan.way(side) * RoomPlan.PITCH * 0.5 + RoomPlan.way((side + 1) % 4) * edge
		while true:
			var corner := (RoomPlan.way(side) + RoomPlan.way((side + 1) % 4)) * edge
			_run_pipe(room, high + from, high + corner, which)
			from = corner
			side = (side + 1) % 4
			if room.doors.has(side):
				break
		_run_pipe(room, high + from, high + RoomPlan.way(side) * RoomPlan.PITCH * 0.5 + RoomPlan.way((side + 3) % 4) * edge, which)


## It ends right where the next one around the corner begins.
func _run_pipe(room: RoomPlan, from: Vector3, to: Vector3, which: int) -> void:
	var end := from.direction_to(to) * THICK[which] * 0.5
	_pipe(room, from - end, to + end, THICK[which], RUST if which == 1 else STEEL)


## A few along a wall, and one that comes down to them.
func _run_pipes_at(room: RoomPlan, wall: Transform3D) -> void:
	var half := Vector3.RIGHT * RoomPlan.INSIDE * 0.5
	var high := Vector3.ZERO
	for i in _chance.randi_range(1, PIPES):
		high = Vector3(0.0, room.height - BELOW[i], 0.2)
		_run_pipe(room, wall * (high - half), wall * (high + half), i)
	high += Vector3(_chance.randf_range(-6.0, 6.0), 0.0, 0.16)
	_pipe(room, wall * high, wall * Vector3(high.x, room.height, high.z), 0.16, RUST)


## Big enough for something to crawl through it. It ends at two walls, but never right above a door.
func _add_duct(room: RoomPlan) -> void:
	var places: Array[Vector2] = []
	for across_side: int in [1, 0]:
		for aside: float in [-DUCT_ASIDE, DUCT_ASIDE]:
			if room.height >= LOW or not [across_side, across_side + 2].any(func(side: int) -> bool:
					return room.doors.has(side) and absf(room.doors[side].x - aside) < RoomPlan.DOOR):
				places.append(Vector2(across_side, aside))
	if places.is_empty():
		return
	var chosen := places[_chance.randi() % places.size()]
	var along := RoomPlan.way(int(chosen.x)).abs()
	var across := Vector3(along.z, 0.0, along.x)
	var at := room.middle + across * chosen.y + Vector3.UP * (room.height - DUCT_BELOW)
	_add(room, at, along * RoomPlan.INSIDE + across * 0.95 + Vector3.UP * 0.6, STEEL)
	for i in range(-2, 3):
		_add(room, at + along * i * 2.9 + Vector3.DOWN * 0.03, along * 0.12 + across * 1.05 + Vector3.UP * 0.78, STEEL.darkened(0.35))
	var vent := at + along * (_chance.randi_range(-2, 1) * 2.9 + 1.45)
	_add(room, vent + Vector3.DOWN * 0.012, along * 0.8 + across * 0.66 + Vector3.UP * 0.02, Color("08090a"))
	vents[room] = vent


func _hang_cables(room: RoomPlan, reach: float) -> void:
	if _chance.randf() > CABLES:
		return
	for i in _chance.randi_range(2, 5):
		var long := _chance.randf_range(0.4, room.height - 2.4)
		var at := room.middle + Vector3(_chance.randf_range(-reach, reach), room.height - long, _chance.randf_range(-reach, reach))
		_add(room, at, Vector3(0.035, long, 0.035), RUBBER).as_look(_chance.randf_range(-0.12, 0.12), _chance.randf() * TAU)


## At its longer walls, but not where somebody has written something.
func _put_things_beside(room: RoomPlan) -> void:
	var walls := room.walls().filter(func(wall: RoomPlan.Wall) -> bool: return wall.wide > LONG)
	var kinds := _plan.theme.beside
	var furnisher := Furnisher.new(_plan.theme, _chance.randi()).with_looks(Vector3.ZERO, 0)
	for i in mini(BESIDE, walls.size()):
		var wall: RoomPlan.Wall = walls.pop_at(_chance.randi() % walls.size())
		var aside := (wall.wide - BARE) * 0.5
		var place := wall.place.translated_local(Vector3.RIGHT * _chance.randf_range(-aside, aside))
		if kinds and not _plan.dressing.has_words_near(place, BARE):
			kinds[_chance.randi() % kinds.size()].call(furnisher, furnisher.beside(place))
	for thing in furnisher.things:
		room.looks.append_array(thing.looks)
		room.sheets.append_array(thing.sheets)


# --- What only one floor has ----------------------------------------------


func _add_extra(room: RoomPlan) -> void:
	match _plan.theme.extra:
		Extra.PAPERS:
			_scatter_papers(room)
		Extra.CHAINS:
			_hang_chains(room)
		Extra.PUDDLES:
			_add_puddles(room)
		Extra.COCOONS:
			_hang_cocoons(room)


## On the ground and on desks.
func _scatter_papers(room: RoomPlan) -> void:
	for i in _chance.randi_range(3, 9):
		var at := _plan.somewhere_in(room, _chance)
		if at.y >= 0.0 and at.y < 1.0:
			at += Vector3(_chance.randf_range(-0.35, 0.35), i * 0.001, _chance.randf_range(-0.2, 0.2))
			room.sheets.append(Sheet.new(Sheet.on_ground(at, _chance.randf() * TAU),
					[Vector2(-0.1, -0.15), Vector2(0.1, -0.15), Vector2(0.1, 0.15), Vector2(-0.1, 0.15)], PAPER.darkened(_chance.randf() * 0.3)))


## With a hook at the end of each.
func _hang_chains(room: RoomPlan) -> void:
	for i in _chance.randi_range(0, 4):
		var at := room.middle + Vector3(_chance.randf_range(-5.0, 5.0), _chance.randf_range(2.5, 3.6), _chance.randf_range(-5.0, 5.0))
		var around := _chance.randf() * TAU
		_pipe(room, at, Vector3(at.x, room.height, at.z), 0.05, STEEL)
		_add(room, at + Vector3(0.09, -0.05, 0.0).rotated(Vector3.UP, around), Vector3(0.24, 0.05, 0.05), STEEL, around)
		_add(room, at + Vector3(0.19, 0.0, 0.0).rotated(Vector3.UP, around), Vector3(0.05, 0.16, 0.05), STEEL, around)


func _add_puddles(room: RoomPlan) -> void:
	for i in _chance.randi_range(1, 4):
		var at := _plan.somewhere_in(room, _chance)
		if _plan.is_open(at):
			room.sheets.append(Sheet.blob(Sheet.on_ground(at), Vector2.ZERO, _chance.randf_range(0.4, 1.1), WATER, _chance))


## As big as somebody, and right above your head.
func _hang_cocoons(room: RoomPlan) -> void:
	for i in _chance.randi_range(0, 3):
		var at := _plan.somewhere_in(room, _chance)
		if absf(at.y) > 0.5:
			continue
		at.y = _chance.randf_range(2.3, 2.7)
		for part: Vector2 in [Vector2(0.3, 0.3), Vector2(0.52, 0.5), Vector2(0.6, 0.45), Vector2(0.4, 0.3), Vector2(0.18, 0.2)]:
			_pipe(room, at, at + Vector3.UP * part.y, part.x, COCOON.darkened(_chance.randf() * 0.2))
			at.y += part.y
		_pipe(room, at, Vector3(at.x, room.height, at.z), 0.05, COCOON)
