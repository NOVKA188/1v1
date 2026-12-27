class_name ArenaPaths
extends Resource
## Where one can stand in an arena, and how to get from spot to spot.
##
## Made by tools/write_paths.gd, which tries out every single jump. Run it again
## after changing an arena.

## Walking works both ways. All others lead only one way: a jump, a drop, a flight off a
## jump pad, a gate, a flight off a launch pad and a ride on a rail.
enum Way { WALK, DROP, JUMP, PAD, GATE, LAUNCH, RAIL }

## A gate takes no longer than so many metres on foot, a launch pad and a rail only this
## share of the way.
const GATE_LENGTH := 1.0
const LAUNCH_SHARE := 0.45
const RAIL_SHARE := 0.6
## Links longer than this are gates, launch pads and rails.
const FAR := 15.0
## The search for a way expects every goal to be as far as it is in a straight line. Where
## there are gates, it had better expect less, or it would never look at them. This is by
## how much. More finds the shortest way more often, and takes longer.
const CAUTION := 4.0

@export var spots := PackedVector3Array()
## Three numbers for each link: from, to and which way it is.
@export var links := PackedInt32Array()
## For each gate, launch pad and ride, in the same order: what to head for to take it. That
## is a place right behind the gate, or the pad. For a ride it is three numbers: which rail,
## and how many metres along it to get on and off. See ArenaRail.
@export var aims := PackedVector3Array()
## What the arena looked like when this was made.
@export var made_for := 0

var _map := AStar3D.new()
var _ways := {}
var _aims := {}
## How short the far links are for somebody on foot, by the place they lead to.
var _shares := {}


## Has to be called once, after the lists are filled.
func prepare() -> void:
	_map.clear()
	_map.reserve_space(maxi(spots.size(), 8))
	_ways.clear()
	_aims.clear()
	_shares.clear()
	for i in spots.size():
		_map.add_point(i, spots[i], 1.0 if aims.is_empty() else CAUTION)
	var next_aim := 0
	for i in range(0, links.size(), 3):
		var way := links[i + 2] as Way
		_connect_spots(links[i], links[i + 1], way)
		if needs_aim(way):
			_aim_at(links[i], links[i + 1], way, aims[next_aim])
			next_aim += 1


func add_link(from: int, to: int, way: Way, aim := Vector3.ZERO) -> void:
	links.append_array([from, to, way])
	_connect_spots(from, to, way)
	if needs_aim(way):
		aims.append(aim)
		_aim_at(from, to, way, aim)


static func needs_aim(way: Way) -> bool:
	return way in [Way.GATE, Way.LAUNCH, Way.RAIL]


func nearest(at: Vector3) -> int:
	return _map.get_closest_point(at)


## Where all spots are that are this close, the closest first.
func around(at: Vector3, close: float) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for spot in spots:
		if spot.distance_to(at) < close:
			found.append(spot)
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
	return found


## The spots on the way, the first and the last one included. Empty if there is
## no way.
func find(from: int, to: int) -> PackedInt64Array:
	return _map.get_id_path(from, to)


## A spot some steps away, without turning back.
func wander(from: int, steps: int) -> int:
	var at := from
	var heading := randf_range(-PI, PI)
	for i in steps:
		var best := at
		var best_turn := PI * 0.6
		for next: int in _map.get_point_connections(at):
			if needs_aim(way(at, next)):
				continue
			var to := spots[next] - spots[at]
			var turn := absf(angle_difference(atan2(to.z, to.x), heading)) + randf_range(0.0, 0.3)
			if turn < best_turn:
				best_turn = turn
				best = next
		if best == at:
			break
		at = best
	return at


func way(from: int, to: int) -> Way:
	return _ways.get(Vector2i(from, to), Way.WALK)


## Where to head for on the way from one spot to the next.
func aim(from: int, to: int) -> Vector3:
	return _aims.get(Vector2i(from, to), spots[to])


func length(from: int, to: int) -> float:
	var path := _map.get_point_path(from, to)
	if path.is_empty():
		return INF
	var total := 0.0
	for i in path.size() - 1:
		var step := path[i].distance_to(path[i + 1])
		total += step if step < FAR else step * _shares.get(path[i + 1], 1.0)
	return total


## Changes whenever something solid in the arena does, or something that moves you.
static func fingerprint(arena: Node3D) -> int:
	var parts: Array[String] = []
	for block: ArenaBlock in arena.find_children("*", "ArenaBlock", true, false):
		if not block.solid:
			continue
		parts.append("%d %v %s" % [block.shape, block.size, block.global_transform])
		if block.shape == ArenaBlock.Shape.HULL:
			parts.append(str(block.corners))
	for pad: ArenaPad in arena.find_children("*", "ArenaPad", true, false):
		parts.append("%d %v %s" % [pad.kind, pad.size, pad.global_transform])
		if pad.kind == ArenaPad.Kind.LAUNCH:
			parts.append("%v %.3f" % [pad.landing(), pad.flight])
	for gate: ArenaGate in arena.find_children("*", "ArenaGate", true, false):
		parts.append("%v %s %s" % [gate.size, gate.global_transform, gate.partner.name])
	for rail: ArenaRail in arena.find_children("*", "ArenaRail", true, false):
		parts.append("%s %s %s" % [rail.corners, rail.is_loop, rail.global_transform])
	for rim: BreakingRim in arena.find_children("*", "BreakingRim", true, false):
		parts.append("%s %s" % [rim.RINGS, rim.global_transform])
	parts.sort()
	return "\n".join(parts).hash()


func _connect_spots(from: int, to: int, way_there: Way) -> void:
	_map.connect_points(from, to, way_there == Way.WALK)
	if way_there != Way.WALK:
		_ways[Vector2i(from, to)] = way_there


func _aim_at(from: int, to: int, way_there: Way, aim_there: Vector3) -> void:
	_aims[Vector2i(from, to)] = aim_there
	var share := RAIL_SHARE
	if way_there == Way.GATE:
		share = GATE_LENGTH / maxf(spots[from].distance_to(spots[to]), GATE_LENGTH)
	elif way_there == Way.LAUNCH:
		share = LAUNCH_SHARE
	_shares[spots[to]] = share
	_map.set_point_weight_scale(to, CAUTION * share)
