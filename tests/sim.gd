extends RefCounted
## Drives one player through the movement step without a window or a clock.

const HZ := 120.0

var mover: PlayerMover
var s := MoveState.new()
var cmd := MoveCommand.new()
var hz := HZ
var time := 0.0
## [event, amount] for everything the mover reported.
var events: Array[Array] = []


func _init(space: RID, tuning: MoveTuning) -> void:
	mover = PlayerMover.new(space, tuning)
	var log := events
	mover.happened.connect(func(event: PlayerMover.Event, amount: float) -> void:
		log.append([event, amount]))


## Stands the player at a spot, facing +x unless told otherwise.
func at(position: Vector3, facing_degrees := -90.0) -> void:
	mover.place(s, position)
	cmd = MoveCommand.new()
	cmd.yaw = deg_to_rad(facing_degrees)
	events.clear()
	time = 0.0


func tick() -> void:
	mover.step(s, cmd, 1.0 / hz)
	cmd.jump_pressed = false
	cmd.slide_pressed = false
	cmd.dash_pressed = false
	cmd.dive_pressed = false
	time += 1.0 / hz


func run(seconds: float) -> void:
	for i in roundi(seconds * hz):
		tick()


## Runs until the check passes. Returns false if it never does.
func run_until(check: Callable, limit := 5.0) -> bool:
	for i in roundi(limit * hz):
		if check.call():
			return true
		tick()
	return check.call()


func forward(amount := 1.0) -> void:
	cmd.move = Vector2(0.0, amount)


func press_jump() -> void:
	cmd.jump_pressed = true


func press_dash() -> void:
	cmd.dash_pressed = true


func press_dive() -> void:
	cmd.dive_pressed = true


func hold_slide(on := true) -> void:
	cmd.slide_pressed = on and not cmd.slide
	cmd.slide = on


func look_at_angle(facing_degrees: float, pitch_degrees := 0.0) -> void:
	cmd.yaw = deg_to_rad(facing_degrees)
	cmd.pitch = deg_to_rad(pitch_degrees)


func speed() -> float:
	return s.flat_speed()


func grounded() -> bool:
	return s.on_ground()


func count(event: PlayerMover.Event) -> int:
	return events.filter(func(e: Array) -> bool: return e[0] == event).size()


func amount(event: PlayerMover.Event) -> float:
	for e in events:
		if e[0] == event:
			return e[1]
	return 0.0


## Speed gained from the first edge boost, perfect or not.
func edge_gain() -> float:
	return maxf(amount(PlayerMover.Event.EDGE), amount(PlayerMover.Event.PERFECT_EDGE))
