extends RefCounted
## What every group of tests shares: a patch of floor to play on, and checks.

const Sim := preload("res://tests/sim.gd")
const Event := PlayerMover.Event
const Mode := MoveState.Mode

var tree: SceneTree
## Holds everything a file of tests builds. Removed when they are done.
var stage := Node3D.new()
var checks := 0
var failures: Array[String] = []

var _next_plot := 0


## Runs once before the tests in this file.
func prepare() -> void:
	pass


## Each test gets its own patch of floor, far from the others.
func _origin() -> Vector3:
	return Vector3(0, 0, _next_plot * 100.0)


func _on_floor() -> Sim:
	_next_plot += 1
	_block(Vector3(0, -1, 0), Vector3(200, 1, 60))
	await _settle()
	var sim := Sim.new(tree.root.get_world_3d().space, MoveTuning.new())
	sim.at(_origin() + Vector3.UP * 0.01)
	sim.run(0.1)
	sim.events.clear()
	sim.time = 0.0
	return sim


func _high_up() -> Sim:
	var sim := await _on_floor()
	sim.at(_origin() + Vector3.UP * 60.0)
	return sim


func _block(at: Vector3, size: Vector3, shape := ArenaBlock.Shape.BOX, turned := 0.0) -> void:
	var block := ArenaBlock.new()
	block.shape = shape
	block.size = size
	block.position = _origin() + at
	block.rotation_degrees.y = turned
	stage.add_child(block)


## New blocks only exist for the physics engine after a tick.
func _settle() -> void:
	await tree.physics_frame
	await tree.physics_frame


func _random_commands(seconds: float, seed_value: int) -> Array[MoveCommand]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var commands: Array[MoveCommand] = []
	var last := MoveCommand.new()
	for i in int(seconds * Sim.HZ):
		var next := MoveCommand.new()
		next.move = last.move
		next.jump = last.jump
		next.slide = last.slide
		next.latch = last.latch
		if rng.randf() < 0.03:
			next.move = Vector2(rng.randi_range(-1, 1), rng.randi_range(-1, 2)).clampf(-1, 1)
		if rng.randf() < 0.06:
			next.jump = not last.jump
		if rng.randf() < 0.02:
			next.slide = not last.slide
		if rng.randf() < 0.02:
			next.latch = not last.latch
		next.yaw = last.yaw + rng.randfn(0.0, 0.05)
		next.pitch = clampf(last.pitch + rng.randfn(0.0, 0.03), -1.5, 1.5)
		next.jump_pressed = next.jump and not last.jump
		next.slide_pressed = next.slide and not last.slide
		commands.append(next)
		last = next
	return commands


func _check(passed: bool, what: String) -> void:
	checks += 1
	if not passed:
		failures.append("%s: %s" % [_caller(), what])


func _near(value: float, wanted: float, slack: float, what: String) -> void:
	_check(absf(value - wanted) <= slack, "%s is %.3f, wanted %.3f" % [what, value, wanted])


func _between(value: float, low: float, high: float, what: String) -> void:
	_check(value >= low and value <= high, "%s is %.3f, wanted %.2f to %.2f" % [what, value, low, high])


func _caller() -> String:
	for frame in get_stack():
		if frame.function.begins_with("test_"):
			return frame.function.trim_prefix("test_")
	return "?"
