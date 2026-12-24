@abstract
class_name Fighter
extends Node3D
## Somebody in the arena: moves, carries guns and can be hurt.
##
## What they do is up to the scripts built on this one. Player reads the keys and
## Bot makes up its own mind, but both play by exactly the same rules.

signal happened(event: PlayerMover.Event, amount: float)
signal spawned
signal fired(gun: Gun)
signal swapped(gun: Gun)
signal clicked
## A heavy strike with the karambit has begun, or it spins just for show.
signal wound_up
signal twirled
## A shot that arrives at once met something, or nothing.
signal shot_landed(gun: Gun, where: Trace)
## A shot that takes its time went off here.
signal shot_burst(number: int, at: Vector3)
signal was_hit(hit: Hit)
## Somebody else took a hit from this fighter, and died of it.
signal landed_hit(target: Fighter, hit: Hit)
signal killed(target: Fighter, hit: Hit)
signal died(hit: Hit)
signal healed(amount: float)

const GROUP := &"fighters"
const SPAWNS := &"spawns"

const EYES := 1.62
const EYES_LOW := 0.82
## A bit more than what you see, so close calls count.
const HEAD_RADIUS := 0.2
const STEP_LENGTH := 2.4
const FELL_OUT := -10.0
## Landings at this speed, in m/s, raise dust and boom. Harder than the hardest does no more.
const HEAVY_LANDING := 18.0
const HARDEST_LANDING := 32.0
const RESPAWN_TIME := 1.6

## Where this fighter starts. After that, any spawn will do.
@export var spawn: Marker3D

var tuning: MoveTuning
var rules: MatchRules
## Every gun there is.
var arsenal: Array[Gun] = []
## The ones this fighter has with them, by their numbers in the arsenal and in the
## order of their keys. The karambit comes last.
var carried: Array[int] = []

var state := MoveState.new()
var guns := GunState.new()
var yaw := 0.0
var pitch := 0.0
var health := 0.0
## Dead, until the next spawn.
var down := false
## Goes up each time they appear somewhere new.
var life := 0
## The other side sees where they are, even through walls.
var is_revealed := false
## Seconds they still have to stand still, before a match starts.
var held_left := 0.0
## Seconds until the next spawn.
var down_left := 0.0
## How far the feet have run, counted in steps.
var steps := 0.0

var _mover: PlayerMover
var _handler: GunHandler
var _command := MoveCommand.new()
var _trigger := GunCommand.new()

@onready var _body: PlayerBody = $Body


## Fills in the commands for this tick.
@abstract func _decide(delta: float) -> void


func _ready() -> void:
	add_to_group(GROUP)
	_mover = PlayerMover.new(get_world_3d().space, tuning)
	_mover.happened.connect(_on_happened)
	_handler = GunHandler.new(arsenal)
	_handler.fired.connect(_on_fired)
	_handler.swapped.connect(swapped.emit)
	_handler.clicked.connect(clicked.emit)
	_handler.wound_up.connect(wound_up.emit)
	_handler.twirled.connect(twirled.emit)
	if carried.is_empty():
		carry(_all_guns())
	appear_at(spawn)


func _physics_process(delta: float) -> void:
	if down:
		down_left -= delta
		if down_left <= 0.0:
			appear_at(_best_spawn())
		return
	if state.position.y < FELL_OUT:
		appear_at(_best_spawn())
		return

	_decide(delta)
	if held_left > 0.0:
		held_left -= delta
		_do_nothing()
	_command.light = gun() is Karambit and guns.raise_left <= 0.0
	_mover.step(state, _command, delta)
	position = state.position
	if state.mode in [MoveState.Mode.GROUND, MoveState.Mode.WALL_RUN] and state.dash_left <= 0.0:
		steps += state.flat_speed() * delta / STEP_LENGTH
	_handler.step(guns, _trigger, delta)


func appear_at(spot: Node3D) -> void:
	# A little above the floor, so the first tick can find it.
	_mover.place(state, spot.global_position + Vector3.UP * 0.05)
	position = state.position
	yaw = spot.global_rotation.y
	pitch = 0.0
	health = rules.health
	down = false
	life += 1
	_handler.refill(guns)
	reset_physics_interpolation()
	spawned.emit()


## Back to the start for a new match, in which nobody moves for the first moment.
func start_over(held := 0.0) -> void:
	appear_at(spawn)
	held_left = held


func gun() -> Gun:
	return arsenal[guns.current]


## Takes these guns along, and the karambit on top. Whatever takes the place of the gun
## in hand is in hand then.
func carry(which: Array[int]) -> void:
	var place := maxi(carried.find(guns.current), 0)
	var before := guns.current
	carried = which.duplicate()
	for i in arsenal.size():
		if arsenal[i] is Karambit:
			carried.append(i)
	if guns.current not in carried:
		guns.current = carried[mini(place, carried.size() - 1)]
	if guns.last not in carried or guns.last == guns.current:
		guns.last = carried[0 if carried[0] != guns.current else mini(1, carried.size() - 1)]
	if guns.current != before and is_node_ready():
		swapped.emit(gun())


func _all_guns() -> Array[int]:
	var all: Array[int] = []
	for i in arsenal.size():
		if not arsenal[i] is Karambit:
			all.append(i)
	return all


## Whether this game decides what their shots hit. For a friend on another PC, the
## game over there does.
func decides_hits() -> bool:
	return true


## Takes the damage and the push of a hit.
func take(hit: Hit) -> void:
	if down:
		return
	if hit.shooter == self:
		hit.amount *= rules.self_damage / 100.0
	health -= hit.amount
	_mover.shove(state, hit.push)
	was_hit.emit(hit)
	if hit.shooter != self:
		hit.shooter.landed_hit.emit(self, hit)
	if health <= 0.0:
		die(hit)
		_mover.place(state, state.position)


## Returns false if it would not help.
func heal(amount: float) -> bool:
	if down or amount <= 0.0:
		return false
	health += amount
	healed.emit(amount)
	return true


func stay_down(seconds: float) -> void:
	down_left = seconds


func die(hit: Hit) -> void:
	down = true
	down_left = RESPAWN_TIME
	died.emit(hit)
	if hit.shooter != self:
		hit.shooter.killed.emit(self, hit)


## Takes everything out of the commands but where they look.
func _do_nothing() -> void:
	_command = MoveCommand.new()
	_command.yaw = yaw
	_command.pitch = pitch
	_trigger = GunCommand.new()


# --- Where the body is ----------------------------------------------------


func eyes() -> Vector3:
	return state.position + Vector3.UP * (EYES_LOW if state.low else EYES)


func head() -> Vector3:
	return _body.head()


func color() -> Color:
	return _body.color


## Draws their shape in front of every wall, as clearly as the colour is solid.
func show_through_walls(shape: Color) -> void:
	_body.show_through_walls(shape)


func middle() -> Vector3:
	return state.position + Vector3.UP * _height() * 0.5


## The line down the middle of the body. All of it within PlayerMover.RADIUS of
## this line can be hit.
func spine() -> Array[Vector3]:
	return [
		state.position + Vector3.UP * PlayerMover.RADIUS,
		state.position + Vector3.UP * (_height() - PlayerMover.RADIUS),
	]


func nearest_point(to: Vector3) -> Vector3:
	var line := spine()
	var inside := Geometry3D.get_closest_point_to_segment(to, line[0], line[1])
	return inside + (to - inside).limit_length(PlayerMover.RADIUS)


func distance_to(point: Vector3) -> float:
	return nearest_point(point).distance_to(point)


## The way the last shot went.
func aim() -> Vector3:
	return _trigger.aim


## Where shots seem to come from. They really leave from the eyes.
func muzzle() -> Vector3:
	return _body.muzzle()


func _height() -> float:
	return PlayerMover.LOW_HEIGHT if state.low else PlayerMover.STAND_HEIGHT


# --- Events ---------------------------------------------------------------


func _on_happened(event: PlayerMover.Event, amount: float) -> void:
	if event in [PlayerMover.Event.JUMP_PAD, PlayerMover.Event.SPEED_TILE]:
		_mover.last_pad.react()
	happened.emit(event, amount)


func _on_fired(which: Gun, number: int) -> void:
	which.shoot(self, eyes(), _trigger.aim, number)
	if state.mode == MoveState.Mode.AIR:
		_mover.shove(state, -_trigger.aim * which.kickback)
	fired.emit(which)


## The spawn furthest from everybody else, best of all out of their sight.
func _best_spawn() -> Node3D:
	var best: Node3D = spawn
	var best_score := -INF
	for spot: Node3D in get_tree().get_nodes_in_group(SPAWNS):
		var score := randf_range(0.0, 8.0)
		for other: Fighter in get_tree().get_nodes_in_group(GROUP):
			if other == self or other.down:
				continue
			score += minf(spot.global_position.distance_to(other.position), 40.0)
			if Trace.is_clear(self, other.eyes(), spot.global_position + Vector3.UP * EYES):
				score -= 25.0
		if score > best_score:
			best_score = score
			best = spot
	return best
