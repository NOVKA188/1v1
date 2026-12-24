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
