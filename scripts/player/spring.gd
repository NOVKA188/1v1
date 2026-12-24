class_name Spring
extends RefCounted
## Swings out after a push, then comes to rest at 0 again. It moves the same at any
## number of pictures a second, even when one of them takes very long.

var value := 0.0

var _speed := 0.0
## How quickly a swing dies down, and how quickly it goes back and forth.
var _fade: float
var _pace: float
## How far a speed of 1 swings it out.
var _reach: float


## With too much damping it could not swing at all, so keep that below twice the
## root of the stiffness.
func _init(stiffness: float, damping: float) -> void:
	_fade = damping * 0.5
	_pace = sqrt(stiffness - _fade * _fade)
	var furthest := atan(_pace / _fade) / _pace
	_reach = exp(-_fade * furthest) * sin(_pace * furthest) / _pace


## Swings it out by this much at the furthest, if it was at rest.
func push(size: float) -> void:
	_speed += size / _reach


func step(delta: float) -> void:
	var out := value
	var back := (_speed + _fade * out) / _pace
	var fade := exp(-_fade * delta)
	var swing := Vector2.from_angle(_pace * delta)
	value = fade * (out * swing.x + back * swing.y)
	_speed = fade * _pace * (back * swing.x - out * swing.y) - _fade * value


func rest() -> void:
	value = 0.0
	_speed = 0.0
