class_name Tally
extends RefCounted
## What one fighter has done in a match.

## Numbers in a list of what the host counts.
const COUNTED := 4

## Whoever is the first with enough of these wins.
var points := 0
## Somebody else died of your hit.
var kills := 0
## You died, whoever did it.
var deaths := 0
## Somebody died of something else in a life in which you had hurt them.
var assists := 0
## Shots you fired, and those that hurt somebody else. Blades do not count.
var shots := 0
var hits := 0
## The tick in which the last one hit.
var _hit_at := -1


func counts() -> Array[int]:
	return [points, kills, deaths, assists]


func take_counts(from: Array) -> void:
	points = from[0]
	kills = from[1]
	deaths = from[2]
	assists = from[3]


## One blast can hurt several at once, but it is still only one shot that hit.
func add_hit() -> void:
	if _hit_at != Engine.get_physics_frames():
		_hit_at = Engine.get_physics_frames()
		hits += 1


## How many of a hundred shots hit, or nothing before the first one.
func accuracy() -> String:
	return "%d %%" % roundi(100.0 * minf(float(hits) / shots, 1.0)) if shots > 0 else "-"
