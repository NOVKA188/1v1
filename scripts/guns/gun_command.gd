class_name GunCommand
extends RefCounted
## What a fighter asked of their guns during one tick.

var fire := false
## The right mouse button. Guns zoom in with it, which only changes what you see. The
## blade strikes hard.
var second := false
## Load the gun in hand.
var reload := false
## Show off with the blade in hand.
var show_off := false
## A shot uses up nothing.
var is_free := false
## The guns that are not in hand get loaded, too.
var has_spare_hands := false
## They swap, fire, load and strike this many times as fast as usual.
var haste := 1.0
## The gun to take out, or -1 to keep the one in hand.
var choose := -1
## The way a shot leaves the eyes.
var aim := Vector3.FORWARD
