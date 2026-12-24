class_name ArenaPaths
extends Resource
## Where one can stand in an arena, and how to get from spot to spot.
##
## Made by tools/write_paths.gd, which tries out every single jump. Run it again
## after changing an arena.

## Walking works both ways. A jump, a drop and a flight off a pad only lead one way.
enum Way { WALK, DROP, JUMP, PAD }

@export var spots := PackedVector3Array()
## Three numbers for each link: from, to and which way it is.
@export var links := PackedInt32Array()
## What the arena looked like when this was made.
@export var made_for := 0

var _map := AStar3D.new()
var _ways := {}


## Has to be called once, after the lists are filled.
func prepare() -> void:
	_map.clear()
	_map.reserve_space(maxi(spots.size(), 8))
	for i in spots.size():
		_map.add_point(i, spots[i])
	for i in range(0, links.size(), 3):
		_connect_spots(links[i], links[i + 1], links[i + 2] as Way)


func add_link(from: int, to: int, way: Way) -> void:
	links.append_array([from, to, way])
	_connect_spots(from, to, way)


func nearest(at: Vector3) -> int:
	return _map.get_closest_point(at)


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


func length(from: int, to: int) -> float:
	var path := _map.get_point_path(from, to)
	if path.is_empty():
		return INF
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	return total


## Changes whenever something solid in the arena does.
static func fingerprint(arena: Node3D) -> int:
	var parts: Array[String] = []
	for block: ArenaBlock in arena.find_children("*", "ArenaBlock", true, false):
		parts.append("%d %v %s" % [block.shape, block.size, block.global_transform])
	for pad: ArenaPad in arena.find_children("*", "ArenaPad", true, false):
		parts.append("%d %v %s" % [pad.kind, pad.size, pad.global_transform])
	parts.sort()
	return "\n".join(parts).hash()


func _connect_spots(from: int, to: int, way_there: Way) -> void:
	_map.connect_points(from, to, way_there == Way.WALK)
	if way_there != Way.WALK:
		_ways[Vector2i(from, to)] = way_there
