class_name MoveCommand
extends RefCounted
## What a player asked for during one tick. A recorded list of these is enough
## to replay a run exactly.

## x is right, y is forward, each from -1 to 1.
var move := Vector2.ZERO
var yaw := 0.0
var pitch := 0.0

## Held buttons, and whether each went down during this tick.
var jump := false
var jump_pressed := false
var slide := false
var slide_pressed := false
var latch := false
var dash_pressed := false


## Where the player wants to go on the flat, no longer than 1.
func wish() -> Vector3:
	var local := Vector3(move.x, 0.0, -move.y).limit_length()
	return local.rotated(Vector3.UP, yaw)


func look() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
