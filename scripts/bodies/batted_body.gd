class_name BattedBody
extends DeadBody
## Batted out of the arena. They fly off in one piece, over and over, get smaller and
## smaller, and all that is left in the end is a star in the sky.

const SPEED := 46.0
const SPINS := 13.0
## Seconds until they are so far away that there is only the star, and how small they have
## become by then.
const FLIES := 1.0
const SMALL := 0.3
## They go up this steeply, in degrees. If something is in the way, they try the next one.
const RISES: Array[float] = [26.0, 38.0, 50.0, 62.0, 75.0, 88.0]
## They leave a line behind them, a new piece of it every so many ticks.
const LINE_TICKS := 5
const LINE := 0.24
const LINE_SECONDS := 0.4
const FLAT := Vector3(1.0, 0.0, 1.0)

const AWAY := preload("res://audio/far_away.wav")
const STAR := preload("res://audio/far_star.wav")

## All of it, while it flies.
var _whole: Remains
var _last := Vector3.ZERO
var _ticks := 0


func _fall() -> void:
	_flash(Effects.blow, middle, 0.9)
	var way := _way_out()
	if way == Vector3.ZERO:
		_hit_the_roof()
		return
	_whole = _gather(looks.keys())
	_whole.collision_mask = 0
	_whole.gravity_scale = 0.0
	_whole.linear_velocity = way * SPEED
	_whole.angular_velocity = _over(aim) * SPINS
	_last = _whole.global_position
	_drop_a_ghost()
	_in_time().tween_property(_whole.looks, "scale", Vector3.ONE * SMALL, FLIES)
	_after(FLIES, _become_a_star.bind(way))
	Effects.sound(self, middle, AWAY, -6.0)


func _physics_process(_delta: float) -> void:
	_ticks += 1
	if not _whole or is_own or _ticks % LINE_TICKS:
		return
	Effects.streak(self, _last, _whole.global_position, color.lerp(Color.WHITE, 0.35), LINE * _whole.looks.scale.x, LINE_SECONDS)
	_last = _whole.global_position


## The flattest way over everything, or none at all under a roof.
func _way_out() -> Vector3:
	var ahead := (aim * FLAT).normalized()
	for rise in RISES:
		var way := ahead * cos(deg_to_rad(rise)) + Vector3.UP * sin(deg_to_rad(rise))
		if Trace.is_clear(self, middle, middle + way * SPEED * FLIES):
			return way
	return Vector3.ZERO


## Nothing of them ever comes down. So something that nobody sees marks the place where they
## would lie.
func _drop_a_ghost() -> void:
	_biggest = Remains.new()
	add_child(_biggest)
	_biggest.global_position = middle
	_biggest.add_solid(PlayerMover.RADIUS, 0.0)
	_biggest.linear_velocity = velocity * 0.6


## There they only bump into it and come down again.
func _hit_the_roof() -> void:
	for piece: Remains in _go_limp().values():
		piece.linear_velocity = ((aim * FLAT).normalized() + Vector3.UP) * SPEED * 0.3


func _become_a_star(way: Vector3) -> void:
	var at := _whole.global_position
	Effects.star(self, at, hit.gun.color)
	# From so far away nobody would hear it.
	Effects.sound(self, middle + way * SPEED * FLIES * 0.2, STAR, -8.0)
	pieces.erase(_whole)
	_whole.queue_free()
	_whole = null
