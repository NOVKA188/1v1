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
## The name of the test that is on.
var current := ""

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
	sim.run(0.2)
	sim.events.clear()
	sim.time = 0.0
	return sim


func _high_up() -> Sim:
	var sim := await _on_floor()
	sim.at(_origin() + Vector3.UP * 60.0)
	return sim


## Beside a long wall that faces +z, moving towards +x. A width puts a second
## wall opposite, a length makes the wall end early.
func _along_a_wall(width := 0.0, length := 80.0) -> Sim:
	var sim := await _on_floor()
	_block(Vector3(-40.0 + length * 0.5, 0, -1.9), Vector3(length, 12, 1))
	if width > 0.0:
		_block(Vector3(0, 0, -0.9 + width), Vector3(80, 12, 1))
	await _settle()
	sim.at(_origin() + Vector3(-38, 0.01, 0))
	return sim


## Jumps at the wall at a slant, then looks along it.
func _start_wall_run(sim: Sim, speed := 9.0) -> bool:
	sim.look_at_angle(-65.0)
	sim.forward()
	sim.s.velocity = Vector3.FORWARD.rotated(Vector3.UP, sim.cmd.yaw) * speed
	sim.press_jump()
	var started := sim.run_until(func() -> bool: return sim.s.mode == Mode.WALL_RUN, 0.5)
	sim.look_at_angle(-85.0)
	return started


## Runs until this many more hops have started.
func _hop(sim: Sim, times: int) -> void:
	var goal := sim.count(Event.HOP) + times
	sim.run_until(func() -> bool: return sim.count(Event.HOP) >= goal, times * 1.0)


func _block(at: Vector3, size: Vector3, shape := ArenaBlock.Shape.BOX, turned := 0.0) -> void:
	var block := ArenaBlock.new()
	block.shape = shape
	block.size = size
	block.position = _origin() + at
	block.rotation_degrees.y = turned
	stage.add_child(block)


func _pad(at: Vector3, kind: ArenaPad.Kind, size := Vector2(2.4, 2.4)) -> void:
	var pad := ArenaPad.new()
	pad.kind = kind
	pad.size = size
	pad.position = _origin() + at
	stage.add_child(pad)


## New blocks only exist for the physics engine after a tick.
func _settle() -> void:
	await tree.physics_frame
	await tree.physics_frame


func _physics_ticks(count: int) -> void:
	for i in count:
		await tree.physics_frame


func _wait(seconds: float) -> void:
	await _physics_ticks(ceili(seconds * Engine.physics_ticks_per_second))


## Until that is true, but no longer than so many seconds. Returns how many it took.
func _wait_for(what: Callable, longest: float) -> float:
	var ticks := 0
	while not what.call() and ticks < longest * 120.0:
		await tree.physics_frame
		ticks += 1
	return ticks / 120.0


## How many times this sound has begun somewhere in there, except for those that already
## played before.
func _sounds_in(place: Node, file: String, before: Array[Node] = []) -> int:
	return place.find_children("*", "AudioStreamPlayer3D", true, false).filter(func(sound: AudioStreamPlayer3D) -> bool:
			return sound.stream and sound.stream.resource_path.get_file() == file and not sound in before).size()


func _random_commands(seconds: float, seed_value: int) -> Array[MoveCommand]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var dives := RandomNumberGenerator.new()
	dives.seed = seed_value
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
		next.dash_pressed = rng.randf() < 0.02
		next.dive_pressed = dives.randf() < 0.01
		next.light = last.light != (dives.randf() < 0.005)
		commands.append(next)
		last = next
	return commands


func _check(passed: bool, what: String) -> void:
	checks += 1
	if not passed:
		failures.append("%s: %s" % [current, what])


func _near(value: float, wanted: float, slack: float, what: String) -> void:
	_check(absf(value - wanted) <= slack, "%s is %.3f, wanted %.3f" % [what, value, wanted])


func _between(value: float, low: float, high: float, what: String) -> void:
	_check(value >= low and value <= high, "%s is %.3f, wanted %.2f to %.2f" % [what, value, low, high])
