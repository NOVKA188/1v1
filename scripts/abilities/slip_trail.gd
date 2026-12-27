class_name SlipTrail
extends Node3D
## What stays in the air behind somebody with a Slipstream: bands of light along the way that
## they have really gone. It fades once they are there, and is gone when it no longer works.

## Slower than this share of the dash, nobody is on it any more.
const STILL_ON := 0.7
## Somebody who got further than this in one tick, in metres, was not on the way in between.
const MOST := 3.0
## A band is straight, so a new one begins where the way would get this far away from it.
const BESIDE := 0.35
const WIDE := 0.5
## If you look out of their eyes, it ends this far behind you, or it would only be in the way.
const BEHIND_YOU := 1.5
const RINGING := preload("res://audio/slip_back.wav")

var _who: Fighter
var _ability: Slipstream
## Where the middle of the body has been.
var _way := PackedVector3Array()
## The last band begins at that place on it.
var _begins := 0
var _band: MeshInstance3D
var _has_begun := false
var _is_over := false
## Seconds since it began, and at which of them they were there. A wall may stop them early.
var _age := 0.0
var _over_at := 0.0


func _init(who: Fighter, from: Vector3, ability: Slipstream) -> void:
	_who = who
	_ability = ability
	_way.append(from)
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	who.shot_turned.connect(_on_shot_turned)


func _physics_process(delta: float) -> void:
	_age += delta * float(_has_begun)
	if _is_over:
		_fade()
		return
	if not is_instance_valid(_who):
		return
	var at := _who.middle()
	var gone := _way[-1].distance_to(at)
	if gone > MOST:
		_way.append(at)
		_begin_band(_way.size() - 1)
	elif gone > _ability.distance / _ability.seconds * STILL_ON * delta:
		_go_on(at)
	elif _has_begun:
		_is_over = true
		_over_at = _age
	elif _way.size() == 1:
		# Others are heard of a moment before they can be seen to move.
		_way[0] = at


## Whether a shot comes within reach of it in the next moment, with no wall in between. As long as
## the dash goes on, that includes where it will take them until then.
func meets(shot: Projectile, delta: float) -> bool:
	var both := _closest(shot.global_position, shot.global_position + shot.velocity * delta, delta)
	return both[0].distance_to(both[1]) < _ability.reach and Trace.is_clear(self, both[0], both[1])


## The place on it and the place on that other way that are closest to each other.
func _closest(from: Vector3, to: Vector3, delta := 0.0) -> PackedVector3Array:
	var way := _way.duplicate()
	if not _is_over:
		way.append_array([_who.middle(), _who.middle() + _who.state.velocity * delta])
	var best := PackedVector3Array([way[0], from])
	for i in range(1, way.size()):
		if way[i - 1].distance_to(way[i]) < MOST:
			var both := Geometry3D.get_closest_points_between_segments(way[i - 1], way[i], from, to)
			if both[0].distance_to(both[1]) < best[0].distance_to(best[1]):
				best = both
	return best


## In metres, without the jump through a gate.
func length() -> float:
	var total := 0.0
	for i in range(1, _way.size()):
		var piece := _way[i - 1].distance_to(_way[i])
		total += piece if piece < MOST else 0.0
	return total


func _go_on(at: Vector3) -> void:
	_has_begun = true
	_way.append(at)
	if _band == null or not _is_straight():
		_begin_band(_way.size() - 2)
	var from := _way[_begins]
	var way := at - from
	if _who.is_own_view():
		way = way.limit_length(maxf(way.length() - BEHIND_YOU, 0.0))
	Effects.stretch(_band, from, from + way)


## Whether one straight band can still show all of the last piece.
func _is_straight() -> bool:
	for i in range(_begins + 1, _way.size() - 1):
		if _way[i].distance_to(Geometry3D.get_closest_point_to_segment(_way[i], _way[_begins], _way[-1])) > BESIDE:
			return false
	return true


func _begin_band(place: int) -> void:
	_begins = place
	_band = Effects.new_band(_ability.color, WIDE)
	add_child(_band)


func _fade() -> void:
	var left := _ability.seconds + _ability.stays - _over_at
	for band: MeshInstance3D in get_children():
		Effects.fade(band, clampf((_age - _over_at) / maxf(left, 0.01), 0.0, 1.0))


## A rocket has met it: a flash, a ring across its new way, and sparks that fly ahead of it. If
## they swing at the same time, their bat shows that already.
func _on_shot_turned(shot: Projectile, _new_number: int, _at: Vector3, velocity: Vector3) -> void:
	if _who.guns.swing_left > 0.0:
		return
	# What a friend sends back has flown on here before anybody could know.
	var both := _closest(shot.global_position, shot.global_position)
	var at := both[0] + (both[1] - both[0]).limit_length(_ability.reach)
	var way := velocity.normalized()
	var light := _ability.color.lerp(Color.WHITE, 0.5)
	Effects.ball(_who, at, Color.WHITE, 0.08, 0.5, 1.0, 0.1)
	Effects.ring(_who, at, way, light, 1.3, 0.25)
	Effects.sparks(_who, at, way, _ability.color, 22, 20.0, 32.0, 0.3)
	Effects.glow(_who, at, light, 3.0, 8.0, 0.18)
	Effects.sound(_who, at, RINGING, -8.0)
