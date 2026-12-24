class_name GunCommand
extends RefCounted
## What a fighter asked of their guns during one tick.

var fire := false
## The right mouse button. Guns zoom in with it, which only changes what you see. The
## karambit strikes hard.
var second := false
## Load the gun in hand without waiting, or show off with the karambit.
var reload := false
## The gun to take out, or -1 to keep the one in hand.
var choose := -1
## The way a shot leaves the eyes.
var aim := Vector3.FORWARD
