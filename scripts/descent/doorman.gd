class_name Doorman
extends Node3D
## Looks after all doors of one floor below: who is close to which of them, and that none of those
## who live there goes through one that is shut. Every game works it out by itself from where
## everybody is, so nobody has to tell anybody about it.

## In an alarm all of them stay open.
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


## Null if somebody can walk on there.
func shut_at(at: Vector3) -> HeavyDoor:
	var door: HeavyDoor = _on.get(FloorPlan.cell_at(at))
	return door if door and not door.is_free() else null


func step(people: Array[Fighter], monsters: Array[Monster], delta: float) -> void:
	var hands: Dictionary[HeavyDoor, int] = {}
	for who in people:
		_count(who.position, hands)
	for one in monsters:
		if one.is_awake():
			_count(one.position, hands)
	for door in doors:
		var lifting: int = 1 if is_alarm else hands.get(door, 0)
		if lifting > 0 or door.open > 0.0:
			door.step(lifting, delta)


func _count(at: Vector3, hands: Dictionary[HeavyDoor, int]) -> void:
	for near: Array in _around.get(FloorPlan.cell_at(at), []):
		var door: HeavyDoor = near[0]
		if near[1] <= (HeavyDoor.SENSES if door.has_power else HeavyDoor.REACH):
			hands[door] = hands.get(door, 0) + 1
