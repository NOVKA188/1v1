class_name Trace
extends RefCounted
## What a straight line through the arena meets first: a wall, somebody, or nothing.

## So far off a wall a shot goes on that came off it, or it would meet that one again.
const OFF_WALL := 0.01

var point := Vector3.ZERO
var distance := 0.0
## Points out of the wall that was met. Zero if there was none.
var normal := Vector3.ZERO
var block: CollisionObject3D
var target: Target
var head := false
## Where the shot came off another wall right before this. INF if it came from the gun.
var from := Vector3.INF


## A width above 0 makes the line that much thicker for hitting people. It can also
## go right through all of them, and always goes through those on the side of whoever it ignores.
static func line(near: Node3D, from: Vector3, to: Vector3, ignored: Fighter = null, width := 0.0, meets_people := true) -> Trace:
	var found := Trace.new()
	found.point = to
	var wall := near.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, to, PlayerMover.WORLD_LAYER))
	if wall:
		found.point = wall.position
		found.normal = wall.normal
		found.block = wall.collider
	if meets_people:
		for each: Target in Nearby.all(Target.TARGETS, near):
			if each != ignored and not each.down and not each.is_safe() and not (ignored and each.is_friend_of(ignored)):
				found._meet(each, from, width)
	found.distance = from.distance_to(found.point)
	return found


## The same for a shot that goes through everybody but this one fighter, and perhaps even
## through walls.
static func at_one(fighter: Fighter, from: Vector3, to: Vector3, width := 0.0, through_walls := false) -> Trace:
	var found := Trace.new()
	found.point = to
	if not through_walls:
		found = line(fighter, from, to, null, 0.0, false)
	if not fighter.down and not fighter.is_safe():
		found._meet(fighter, from, width)
	found.distance = from.distance_to(found.point)
	return found


## How a shot goes on that has come off the wall it met before.
static func off_wall(before: Trace, way: Vector3, shooter: Fighter) -> Trace:
	var start := before.point + before.normal * OFF_WALL
	var found := line(shooter, start, start + way, shooter)
	found.from = before.point
	found.distance += before.distance
	return found


static func is_clear(near: Node3D, from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, PlayerMover.WORLD_LAYER)
	return near.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Stops the line at somebody if it passes through them. Most of the time it comes nowhere near
## them, and that is quick to tell.
func _meet(who: Target, from: Vector3, width: float) -> void:
	var middle := who.middle()
	var room := who.reach() + width
	if Geometry3D.get_closest_point_to_segment(middle, from, point).distance_squared_to(middle) > room * room:
		return
	var spine := who.spine()
	var body := _enter(from, spine[0], spine[1], who.thickness() + width)
	var skull := who.head()
	var brow := _enter(from, skull, skull, who.head_size() + width)
	if minf(body, brow) == INF:
		return
	point = from + (point - from).normalized() * minf(body, brow)
	normal = Vector3.ZERO
	block = null
	target = who
	head = brow < INF


## How far along the line it enters a round shape around a segment. INF if it misses.
func _enter(from: Vector3, a: Vector3, b: Vector3, radius: float) -> float:
	var nearest := Geometry3D.get_closest_points_between_segments(from, point, a, b)
	var gap := nearest[0].distance_to(nearest[1])
	if gap > radius:
		return INF
	return maxf(from.distance_to(nearest[0]) - sqrt(radius * radius - gap * gap), 0.0)
