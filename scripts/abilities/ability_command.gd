class_name AbilityCommand
extends RefCounted
## What a fighter asked of their abilities during one tick, for each of the two keys.

var pressed: Array[bool] = [false, false]
var held: Array[bool] = [false, false]
## Where the crosshair points from their eyes.
var aim := Vector3.FORWARD
