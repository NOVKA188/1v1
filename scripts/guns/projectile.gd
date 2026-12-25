class_name Projectile
extends Node3D
## A shot on its way: a rocket, a grenade or a bolt.

## Every shot still on its way.
const GROUP := &"projectiles"

const EXPLOSION := preload("res://audio/explosion.wav")
const BOUNCING := preload("res://audio/bounce.wav")

## Shots are a little easier to land on people than their size suggests.
const WIDTH := 0.12
const LONGEST_FLIGHT := 6.0
## Share of the speed left after a bounce.
const BOUNCE := 0.55
const REST_SPEED := 1.5
## Shots burst this far off the wall, or the wall itself would be in the way.
const OFF_WALL := 0.08
## It flies from the eyes, so it goes where you aim, but it is drawn coming out of
## the barrel. After this many seconds the two have met.
const JOIN_TIME := 0.15

var gun: Launcher
var shooter: Fighter
var velocity: Vector3
## Which of the shooter's shots this is.
var number := 0

var _age := 0.0
var _look: Node3D
var _from_barrel := Vector3.ZERO
## Whose it was before somebody turned it around, which of theirs, and when that happened.
var _first_shooter: Fighter
var _first_number := 0
var _turned_at := 0.0


func _init(fired_from: Launcher, fired_by: Fighter, start_velocity: Vector3, shot_number := 0) -> void:
	gun = fired_from
	shooter = fired_by
	velocity = start_velocity
	number = shot_number
	add_to_group(GROUP)
	_look = gun.shot_model.instantiate()
	add_child(_look)


func place(eyes: Vector3, muzzle: Vector3) -> void:
	global_position = eyes
	_from_barrel = muzzle - eyes
	_draw()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(shooter):
		queue_free()
		return
	_age += delta
	if _age > LONGEST_FLIGHT or (gun.fuse > 0.0 and _age > gun.fuse):
		_arrive(global_position)
		return
	velocity.y -= gun.drop * delta
	var found := Trace.line(self, global_position, global_position + velocity * delta, shooter, WIDTH, shooter.decides_hits())
	if found.target:
		_arrive(found.point, found.target)
	elif found.normal == Vector3.ZERO:
		global_position = found.point
	elif gun.fuse > 0.0:
		_bounce(found)
	else:
		_arrive(found.point + found.normal * OFF_WALL)
	_draw()


func _bounce(found: Trace) -> void:
	global_position = found.point + found.normal * OFF_WALL
	velocity = velocity.bounce(found.normal) * BOUNCE
	if velocity.length() > REST_SPEED:
		Effects.sound(self, global_position, BOUNCING, -8.0)
	elif found.normal.y > 0.7:
		velocity = Vector3.ZERO


## Seconds since it was fired.
func age() -> float:
	return _age


## Seconds it has been on this way, for somebody who has to notice it first.
func on_its_way_for() -> float:
	return _age - _turned_at


## Seconds until it is closest to somebody who is there and moves like this, or goes off by
## itself. A second at most.
func time_to(at: Vector3, moving: Vector3) -> float:
	if gun.fuse > 0.0:
		return clampf(gun.fuse - _age, 0.0, 0.8)
	var closing := velocity - moving
	return clampf((at - global_position).dot(closing) / maxf(closing.length_squared(), 0.01), 0.0, 1.0)


## How close it gets to them in that time.
func gap_to(at: Vector3, moving: Vector3, time: float) -> float:
	var gap := INF
	for share: float in [0.25, 0.5, 0.75, 1.0]:
		gap = minf(gap, (at + moving * time * share).distance_to(global_position + velocity * time * share))
	return gap


## Somebody sent it another way. From now on it is their shot, and has a new number.
func turn(by: Fighter, new_number: int, at: Vector3, new_velocity: Vector3) -> void:
	_first_shooter = shooter
	_first_number = number
	_turned_at = _age
	shooter = by
	number = new_number
	velocity = new_velocity
	place(at, at)


## Whether this is that shot of theirs, or was before somebody else turned it around.
func is_from(who: Fighter, which: int) -> bool:
	return (shooter == who and number == which) or (_first_shooter == who and _first_number == which)


## The game of whoever fired it says when it goes off. Everywhere else it waits for
## that, which is a moment at most.
func _arrive(at: Vector3, struck: Fighter = null) -> void:
	if shooter.decides_hits():
		go_off(at, struck)
	elif _age > LONGEST_FLIGHT:
		queue_free()
	else:
		global_position = at
		velocity = Vector3.ZERO


func go_off(at: Vector3, struck: Fighter = null) -> void:
	shooter.shot_burst.emit(number, at)
	gun.burst(at, shooter, struck)
	RaisedWall.take_blast(self, at, gun)
	var big := gun.blast_radius > 2.0
	Effects.blast(self, at, gun.blast_radius, gun.color)
	Effects.sound(self, at, EXPLOSION, 0.0 if big else -14.0, 1.0 if big else 2.4)
	_leave_trail()
	queue_free()


func _draw() -> void:
	_look.position = _from_barrel * maxf(1.0 - _age / JOIN_TIME, 0.0)
	if velocity.length() > REST_SPEED:
		var side := Vector3.UP if absf(velocity.normalized().y) < 0.99 else Vector3.RIGHT
		_look.basis = Basis.looking_at(velocity, side)


## The smoke stays a moment longer than the shot.
func _leave_trail() -> void:
	var trail: CPUParticles3D = _look.get_node_or_null("Trail")
	if trail:
		trail.reparent(get_parent())
		trail.emitting = false
		get_tree().create_timer(trail.lifetime, false).timeout.connect(trail.queue_free)
