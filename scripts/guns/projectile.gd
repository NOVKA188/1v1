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
## Whatever has just left somebody's own hands or their bat flies on for this many seconds
## before they can bat it.
const JUST_LEFT := 0.3
## One that was sent back this many times as fast as a new one leaves a line behind it, in the
## colour of whoever did that. A new piece of it comes every so many ticks.
const FAST := 1.3
const LINE_TICKS := 3
const LINE := 0.09
const LINE_SECONDS := 0.22
## Somebody with a bat may have sent it back if it came this close to them, in metres. What
## is seen of them here is a little old.
const NEAR_A_BAT := 4.5

var gun: Launcher
var shooter: Fighter
var velocity: Vector3
## Which of the shooter's shots this is.
var number := 0
## How many times as hard it hits as when it was fired.
var force := 1.0
## Somebody has sent it another way.
var is_turned := false
## So many walls it still comes off instead of going off there.
var bounces := 0

## Seconds since it was fired or sent another way.
var _age := 0.0
var _look: Node3D
## How far beside its way it was drawn at first, and seconds until it no longer is.
var _aside := Vector3.ZERO
var _join_left := 0.0
var _leaves_line := false
var _line_from := Vector3.ZERO
var _line_wait := 0
## Whose it was before somebody turned it around, and which of theirs.
var _first_shooter: Fighter
var _first_number := 0
## It is where it goes off, but another game has to say so first.
var _has_arrived := false
var _wait_left := 0.0
var _struck: Target


func _init(fired_from: Launcher, fired_by: Fighter, start_velocity: Vector3, shot_number := 0) -> void:
	gun = fired_from
	shooter = fired_by
	velocity = start_velocity
	number = shot_number
	add_to_group(GROUP)
	_look = _model().instantiate()
	add_child(_look)


func _model() -> PackedScene:
	return gun.shot_model


func place(eyes: Vector3, muzzle: Vector3) -> void:
	_put(eyes, muzzle)
	reset_physics_interpolation()


## It is there from now on, but you still see it at another place for a moment.
func _put(at: Vector3, seen_at: Vector3) -> void:
	global_position = at
	_aside = seen_at - at
	_join_left = JOIN_TIME
	_draw()


func _physics_process(delta: float) -> void:
	_age += delta
	_join_left -= delta
	if _has_arrived:
		_wait(delta)
		return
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
	elif bounces > 0 and found.normal.y < PlayerMover.WALKABLE:
		_come_off(found)
	else:
		_arrive(found.point + found.normal * OFF_WALL)
	_draw()
	if _leaves_line:
		_leave_line()


func _bounce(found: Trace) -> void:
	global_position = found.point + found.normal * OFF_WALL
	velocity = velocity.bounce(found.normal) * BOUNCE
	if velocity.length() > REST_SPEED:
		Effects.sound(self, global_position, BOUNCING, -8.0)
	elif found.normal.y > 0.7:
		velocity = Vector3.ZERO


## As fast as before. On the floor it goes off all the same, right next to whoever it was
## meant for.
func _come_off(found: Trace) -> void:
	bounces -= 1
	global_position = found.point + found.normal * OFF_WALL
	velocity = velocity.bounce(found.normal)
	Effects.sound(self, global_position, BOUNCING, -8.0)


## Seconds it has been on this way, for somebody who has to notice it first.
func on_its_way_for() -> float:
	return _age


## Not any more once it is where it goes off.
func is_flying() -> bool:
	return not _has_arrived


## Whether somebody with a bat can send it back right now.
func can_be_batted_by(who: Fighter) -> bool:
	return is_flying() and (shooter != who or _age >= JUST_LEFT)


## A bat never makes it slower than this.
func least_speed() -> float:
	return gun.flight_speed


## Where it starts again when somebody bats it. All of their own shots start from their eyes,
## so it goes where they aim.
func start_from(who: Fighter) -> Vector3:
	return who.eyes()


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


## Somebody sent it another way. From now on it is their shot, has a new number, and all the
## time that a new one has. It starts from there, but nobody sees it jump.
func turn(by: Fighter, new_number: int, at: Vector3, new_velocity: Vector3) -> void:
	_first_shooter = shooter
	_first_number = number
	shooter = by
	number = new_number
	velocity = new_velocity
	force = 1.0
	is_turned = true
	bounces = by.perks.bounces
	_age = 0.0
	_has_arrived = false
	_leaves_line = velocity.length() > least_speed() * FAST
	_line_from = _look.global_position
	_line_wait = LINE_TICKS
	place(at, _look.global_position)


## Whoever fired it leaves the match. From this moment on it stays where it is, and nobody can
## bat it any more.
func lose_shooter() -> void:
	remove_from_group(GROUP)
	set_physics_process(false)
	queue_free()


## Whether this is that shot of theirs, or was before somebody else turned it around.
func is_from(who: Fighter, which: int) -> bool:
	return (shooter == who and number == which) or (_first_shooter == who and _first_number == which)


## The game of whoever fired it says when it goes off. Everywhere else it waits for
## that, which is a moment at most. And even that game waits if a friend may have sent it
## back: they saw it come before anybody here can hear what they did.
func _arrive(at: Vector3, struck: Target = null) -> void:
	_has_arrived = true
	_struck = struck
	_wait_left = _time_to_hear(at) if shooter.decides_hits() else LONGEST_FLIGHT - _age
	global_position = at
	velocity = Vector3.ZERO
	_wait(0.0)


func _wait(delta: float) -> void:
	_wait_left -= delta
	if _wait_left > 0.0:
		return
	if shooter.decides_hits():
		go_off(global_position, _struck if is_instance_valid(_struck) else null)
	else:
		queue_free()


## Until word would be here from everybody whose bat it came close to.
func _time_to_hear(at: Vector3) -> float:
	var longest := 0.0
	for fighter: Fighter in Nearby.all(Fighter.GROUP, self):
		var seconds := fighter.takes_to_answer()
		if fighter == shooter or fighter.down or seconds <= longest:
			continue
		var eyes := fighter.eyes()
		var came_by := Geometry3D.get_closest_point_to_segment(eyes, at, at - velocity * minf(seconds, _age))
		if came_by.distance_to(eyes) < NEAR_A_BAT:
			longest = seconds
	return longest


func go_off(at: Vector3, struck: Target = null) -> void:
	shooter.shot_burst.emit(number, at)
	gun.burst(at, shooter, struck, self)
	RaisedWall.take_blast(self, at, gun)
	DepthLamp.take_blast(self, at, gun.blast_radius)
	_burst(at)


## All there is to see and to hear of it when it goes off.
func _burst(at: Vector3) -> void:
	var big := gun.blast_radius > 2.0
	Effects.blast(self, at, gun.blast_radius, gun.color)
	Effects.sound(self, at, EXPLOSION, 0.0 if big else -14.0, 1.0 if big else 2.4)
	_leave_trail()
	queue_free()


func _draw() -> void:
	_look.position = _aside * maxf(_join_left / JOIN_TIME, 0.0)
	if velocity.length() > REST_SPEED:
		var side := Vector3.UP if absf(velocity.normalized().y) < 0.99 else Vector3.RIGHT
		_look.basis = Basis.looking_at(velocity, side)


func _leave_line() -> void:
	_line_wait -= 1
	if _line_wait > 0:
		return
	_line_wait = LINE_TICKS
	Effects.streak(self, _line_from, _look.global_position, shooter.color().lerp(Color.WHITE, 0.35), LINE, LINE_SECONDS)
	_line_from = _look.global_position


## The smoke stays a moment longer than the shot.
func _leave_trail() -> void:
	var trail: CPUParticles3D = _look.get_node_or_null("Trail")
	if trail:
		trail.reparent(get_parent())
		trail.emitting = false
		get_tree().create_timer(trail.lifetime, false).timeout.connect(trail.queue_free)
