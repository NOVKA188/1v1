class_name Doorman
extends Node3D
## Looks after all doors of one floor below: who is close to which of them, and that none of those
## who live there goes through one that is shut. Every game works it out by itself from where
## everybody is, so nobody has to tell anybody about it.

## Somebody comes to a door if they go no further aside than this, as a cosine.
const COMES := 0.7

## In an alarm all of them stay open, but for those that jam.
var is_alarm := false
var doors: Array[HeavyDoor] = []

## The doors around each whole metre, with how far away they are, and the one that stands on it.
var _around: Dictionary[Vector2i, Array] = {}
var _on: Dictionary[Vector2i, HeavyDoor] = {}


func add(plan: FloorPlan, from: RoomPlan, side: int) -> void:
	var door := HeavyDoor.new(from, plan.neighbour(from, side), side)
	doors.append(door)
	var middle := FloorPlan.cell_at(door.position)
	var along := Vector2i(1, 0) if side % 2 == 0 else Vector2i(0, 1)
	for step in [-1, 0, 1]:
		_on[middle + along * step] = door
	var far := ceili(HeavyDoor.SENSES)
	for z in range(-far, far + 1):
		for x in range(-far, far + 1):
			var cell := middle + Vector2i(x, z)
			# Whoever is in another room does not count.
			if _on.get(cell) == door or plan.room_at(Vector3(cell.x, 0.0, cell.y)) in door.rooms:
				_around.get_or_add(cell, []).append([door, Vector2(x, z).length()])
	add_child(door)


## From now on nobody gets through any door that would make the way out shorter.
func jam(escape: EscapePlan) -> void:
	for door in doors:
		door.is_jammed = _jams(door, escape)


## The whole metres on which those stand.
func cells_that_jam(escape: EscapePlan) -> Array[Vector2i]:
	return _on.keys().filter(func(cell: Vector2i) -> bool: return _jams(_on[cell], escape))


func _jams(door: HeavyDoor, escape: EscapePlan) -> bool:
	return escape.jams(door.rooms[0], door.rooms[1])


## The doors of a room that is not there any more, which nobody has to look after from now on.
func let_go(room: RoomPlan) -> Array[HeavyDoor]:
	var its_own := doors.filter(func(door: HeavyDoor) -> bool: return room in door.rooms)
	for door in its_own:
		door.collision_layer = 0
	doors = doors.filter(func(door: HeavyDoor) -> bool: return door not in its_own)
	for cell: Vector2i in _on.keys():
		if _on[cell] in its_own:
			_on.erase(cell)
	return its_own


## Null if somebody can walk on there.
func shut_at(at: Vector3) -> HeavyDoor:
	var door: HeavyDoor = _on.get(FloorPlan.cell_at(at))
	return door if door and not door.is_free() else null


func step(people: Array[Fighter], monsters: Array[Monster], delta: float) -> void:
	var hands: Dictionary[HeavyDoor, int] = {}
	for who in people:
		_count(who.position, who.state.velocity, hands)
	for one in monsters:
		if one.is_awake():
			_count(one.position, one.velocity, hands)
	for door in doors:
		var lifting: int = hands.get(door, 0)
		if door.is_jammed:
			# It does not fall on anybody who is right below it.
			lifting = lifting if door.open > 0.0 else 0
		elif is_alarm:
			lifting = 1
		if lifting > 0 or door.open > 0.0:
			door.step(lifting, delta)


func _count(at: Vector3, velocity: Vector3, hands: Dictionary[HeavyDoor, int]) -> void:
	for near: Array in _around.get(FloorPlan.cell_at(at), []):
		var door: HeavyDoor = near[0]
		if near[1] <= HeavyDoor.REACH or door.has_power and _comes_to(door, at, velocity):
			hands[door] = hands.get(door, 0) + 1


## Whoever only stands in the same room, or walks past, does not make them go up and down.
func _comes_to(door: HeavyDoor, at: Vector3, velocity: Vector3) -> bool:
	var way := Vector2(door.position.x - at.x, door.position.z - at.z)
	var speed := Vector2(velocity.x, velocity.z)
	return speed.dot(way) > COMES * speed.length() * way.length()
