class_name GunState
extends RefCounted
## Everything a fighter's guns remember from one tick to the next. The lists hold
## one number for each gun.

var current := 0
## The gun before this one, for swapping back.
var last := 1
## Time until the gun in hand is up and can fire.
var raise_left := 0.0
var loaded: Array[int] = []
## Time until each gun can fire again, and until its next shot is loaded.
var fire_wait: Array[float] = []
var load_wait: Array[float] = []
## Shots fired so far.
var fired := 0
## Whether the last strike with the karambit was a heavy one, and the time until it
## lands.
var is_heavy := false
var strike_wait := 0.0
## Time left on showing off with it.
var twirl_left := 0.0
## The gun in hand is being loaded.
var is_loading := false


## From 1 right after a shot down to 0 once the gun in hand can fire again.
func cooldown(gun: Gun) -> float:
	return clampf(fire_wait[current] * gun.fire_rate, 0.0, 1.0)


## From 0 to 1 while the gun in hand is being loaded: all of it, or the next shot if they
## go in one by one. -1 while nobody loads it.
func loading(gun: Gun) -> float:
	return clampf(1.0 - load_wait[current] / gun.reload_time, 0.0, 1.0) if is_loading else -1.0
