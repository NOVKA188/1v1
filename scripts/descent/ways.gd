class_name Ways
extends RefCounted
## All ways over a floor below, from one whole metre to the next. Walkers only get up ramps and
## low steps. Climbers also get onto whatever is not much higher than a man. Everybody can jump
## down.
##
## Putting all of them together takes a while, so it is done row by row while the elevator is on
## its way.

const STEP := 0.62
const CLIMB := 2.8
## Up on something it takes longer, and right next to a wall somebody big would get stuck.
const UP_THERE := 2.5
const NEXT_TO_WALL := 1.8
## Metres between two looks at whether the straight way is open.
const LOOK := 0.5
const FOUR: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]

var _plan: FloorPlan
var _walks := AStar2D.new()
var _climbs := AStar2D.new()
var _next_row := 0


func _init(plan: FloorPlan) -> void:
	_plan = plan
	_walks.reserve_space(plan.area.get_area())
	_climbs.reserve_space(plan.area.get_area())


func is_finished() -> bool:
	return _next_row > _plan.area.size.y


func build_all() -> void:
	while not is_finished():
		build_next()


## Each row hangs on the one before it.
func build_next() -> void:
	var z := _plan.area.position.y + _next_row
	if _next_row < _plan.area.size.y:
		for x in range(_plan.area.position.x, _plan.area.end.x):
			_add(Vector2i(x, z))
	if _next_row > 0:
		for x in range(_plan.area.position.x, _plan.area.end.x):
			for step in FOUR:
				_join(Vector2i(x, z - 1), step)
	_next_row += 1


## Nobody goes there until somebody opens it again.
func shut(cells: Array[Vector2i], is_shut := true) -> void:
	for cell in cells:
		for graph: AStar2D in [_walks, _climbs]:
			if graph.has_point(_index(cell)):
				graph.set_point_disabled(_index(cell), is_shut)


## There is nothing left to walk on.
func take_out(cells: Array[Vector2i]) -> void:
	for cell in cells:
		for graph: AStar2D in [_walks, _climbs]:
			if graph.has_point(_index(cell)):
				graph.remove_point(_index(cell))


## The way for somebody who walks or climbs, corner by corner. If there is none, it ends as close
## as they can get.
func between(from: Vector3, to: Vector3, climbs: bool) -> PackedVector2Array:
	var graph := _climbs if climbs else _walks
	return graph.get_point_path(_point_at(graph, from), _point_at(graph, to), true)


## Whether somebody can go straight there, without a wall, a hole or a high step in between.
func is_open(from: Vector3, to: Vector3, climbs: bool) -> bool:
	var most := CLIMB if climbs else STEP
	var looks := ceili(Vector2(from.x, from.z).distance_to(Vector2(to.x, to.z)) / LOOK)
	var high := _plan.height_of(FloorPlan.cell_at(from))
	for i in looks:
		var here := _plan.height_of(FloorPlan.cell_at(from.lerp(to, (i + 1.0) / looks)))
		if here - high > most or here < -1.0:
			return false
		high = here
	return true


## To look through all of them for the closest one takes a while, and most of the time one is right
## there.
func _point_at(graph: AStar2D, at: Vector3) -> int:
	var cell := FloorPlan.cell_at(at)
	var here := _index(cell)
	return here if _plan.area.has_point(cell) and graph.has_point(here) else graph.get_closest_point(Vector2(at.x, at.z))


func _is_there(high: float) -> bool:
	return high > -1.0 and high < 50.0


func _index(cell: Vector2i) -> int:
	var inside := cell - _plan.area.position
	return inside.y * _plan.area.size.x + inside.x


func _add(cell: Vector2i) -> void:
	var high := _plan.height_of(cell)
	if not _is_there(high):
		return
	var weight := 1.0
	for step in RoomPlan.SIDES:
		if absf(_plan.height_of(cell + step) - high) > STEP:
			weight = NEXT_TO_WALL
	_walks.add_point(_index(cell), Vector2(cell), weight)
	_climbs.add_point(_index(cell), Vector2(cell), UP_THERE if high > STEP else 1.0)


## Both ways, as far as each of them goes. Nobody cuts a corner.
func _join(cell: Vector2i, step: Vector2i) -> void:
	var next := cell + step
	var here := _plan.height_of(cell)
	var there := _plan.height_of(next)
	if not _is_there(here) or not _is_there(there):
		return
	var highest := maxf(here, there)
	if step.x != 0 and step.y != 0:
		var one := _plan.height_of(cell + Vector2i(step.x, 0))
		var other := _plan.height_of(cell + Vector2i(0, step.y))
		if not _is_there(one) or not _is_there(other) or maxf(one, other) - minf(here, there) > STEP:
			return
	for graph: AStar2D in [_walks, _climbs]:
		var most := STEP if graph == _walks else CLIMB
		if highest - here <= most:
			graph.connect_points(_index(cell), _index(next), false)
		if highest - there <= most:
			graph.connect_points(_index(next), _index(cell), false)
