class_name AbilityState
extends RefCounted
## Everything a fighter's abilities remember from one tick to the next. The lists hold one
## entry for each ability there is.

## Seconds until each of them is ready again, and how many it were in the beginning.
var wait: Array[float] = []
var whole_wait: Array[float] = []
## What abilities have to remember about this fighter in this life.
var notes: Array[Dictionary] = []
## What is going on right now.
var running: Array[AbilityUse] = []
## Time left on a press that came a little too early, for each key.
var wanted: Array[float] = [0.0, 0.0]
## Shots of others that they have turned around so far, and how often they have used any
## ability.
var turned := 0
var count := 0


## Everything is ready, for a new life.
func reset(how_many: int) -> void:
	wait.resize(how_many)
	wait.fill(0.0)
	whole_wait.resize(how_many)
	whole_wait.fill(0.0)
	notes.clear()
	for i in how_many:
		notes.append({})
	wanted.fill(0.0)


## From 1 right after it was used down to 0 once it is ready again.
func share_left(number: int) -> float:
	return wait[number] / whole_wait[number] if wait[number] > 0.0 else 0.0


## Null unless it is going on.
func use_of(number: int) -> AbilityUse:
	for use in running:
		if use.number == number:
			return use
	return null
