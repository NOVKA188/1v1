class_name AbilityUse
extends RefCounted
## One time that somebody uses an ability.

var ability: Ability
## Its place in the list of all abilities.
var number := 0
## Where it starts and where it goes. More than that nobody else hears about it.
var from := Vector3.ZERO
var to := Vector3.ZERO
## Whether there was anything to use it on. Otherwise it is over at once, and ready again
## soon.
var found := true
## Whom it is for, if it is for anybody. Only the game of whoever uses it knows.
var target: Fighter
## How long it has been going on.
var seconds := 0.0
## Its key is still down. Only the game of whoever uses it knows.
var is_held := true
## Where it ended, and whether it did there what it is for.
var at := Vector3.ZERO
var landed := false
## What can be seen of it as long as it goes on.
var sight: Node


func _init(starts: Vector3, goes: Vector3, is_any_use := true) -> void:
	from = starts
	to = goes
	found = is_any_use
