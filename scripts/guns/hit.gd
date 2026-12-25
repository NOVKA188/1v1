class_name Hit
extends RefCounted
## One hit on somebody: how much it hurts, where it pushes and who did it.

var amount := 0.0
var push := Vector3.ZERO
## On the head, or from behind with a blade.
var is_special := false
## With a gun that has a scope, but without looking through it.
var is_unscoped := false
## No shot killed them, but a place like this. The shooter is then whoever had hit them
## right before, or themselves if nobody had, and there may be no gun.
var place := DeadlyPlace.Kind.NONE
var shooter: Fighter
var gun: Gun
## Where it came from.
var from := Vector3.ZERO
## In an online match, every game has its own clock. These are the times of the shooter and
## of whoever was hit, as the shooter saw them. Zero means that it was right now.
var clocks := Vector2.ZERO


## The kind of dead body that is left of whoever it killed.
func leaves() -> GDScript:
	if place != DeadlyPlace.Kind.NONE:
		return LostBody
	return gun.leaves if gun else LimpBody
