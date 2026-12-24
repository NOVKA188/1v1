class_name Tally
extends RefCounted
## What one side has done in a match.

## The other one died of your hit.
var kills := 0
## You died, whoever did it.
var deaths := 0
## The other one blew themselves up in a life in which you had hurt them.
var assists := 0
## Shots you fired, and those that hurt the other one. The karambit does not count.
var shots := 0
var hits := 0


func counts() -> Array[int]:
	return [kills, deaths, assists]


func take_counts(from: Array) -> void:
	kills = from[0]
	deaths = from[1]
	assists = from[2]


## How many of a hundred shots hit, or nothing before the first one.
func accuracy() -> String:
	return "%d %%" % roundi(100.0 * minf(float(hits) / shots, 1.0)) if shots > 0 else "-"
