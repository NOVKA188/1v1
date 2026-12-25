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
## Straight down, for somebody in the air or on a wall.
var dive_pressed := false
## They have nothing but a blade in their hands, which makes them faster.
var light := false
## They run, hop and slide this many times as fast as usual, up to limits that much higher.
var haste := 1.0
## Something else moves them right now, so nothing here counts.
var is_carried := false
## Off a wall they jump where their keys point, and not where they look.
var kick_by_keys := false


## Where the player wants to go on the flat, no longer than 1.
func wish() -> Vector3:
	var local := Vector3(move.x, 0.0, -move.y).limit_length()
	return local.rotated(Vector3.UP, yaw)


## Where a dash goes: the way of the keys, or straight ahead if none is held.
func dash_way() -> Vector3:
	return wish().normalized() if move != Vector2.ZERO else Vector3.FORWARD.rotated(Vector3.UP, yaw)


## Where a kick off a wall goes, on the flat.
func kick_way() -> Vector3:
	return dash_way() if kick_by_keys else Vector3.FORWARD.rotated(Vector3.UP, yaw)


func look() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
