class_name Watcher
extends Node3D
## In a few rooms on the floors below there is a way to what sleeps there, and it looks at whoever comes
## in: out of a hole, from behind a lid in the wall, or down from a sky that has lids as well. It never
## does anything but look, and only while nothing else happens. Every game does it for whoever plays it,
## so your friends do not see what you see.

## Whoever plays this game, for as long as they are in the room and nothing else happens, or null.
var who: Fighter


## How much of it is there, from 0 to 1. So much less there is of the lamp, of the light that you carry,
## and of everything that can be heard.
func presence() -> float:
	return 0.0


## Whether they have that place in front of them, up to so many degrees beside the middle of their view.
func is_in_view(at: Vector3, edge: float) -> bool:
	return who.look().angle_to(at - who.eyes()) < deg_to_rad(edge)
