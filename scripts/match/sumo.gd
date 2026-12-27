class_name Sumo
extends Node3D
## Runs a sumo match, one round after the other. Whoever is the last one standing gets the
## point, and after a short break everybody starts again from their own line.
##
## Every game of an online match sees for itself when a round is over. But only the host's
## gives a point for it and begins the next one.

## A round has begun, or it is over.
signal turned(is_on: bool)
## Time for the next one.
signal went_by

## Seconds in which nobody moves when a round begins.
const HELD := 1.0
## Whoever has no health left would fly so many times as far as somebody who is well.
const LIGHTEST := 2.0
## Only this share of a run-up goes into a hit, and nothing of what a dash adds for a moment. Or
## the first one would throw anybody off, wherever they stand.
const RUN_UP := 0.3

## Seconds until the next round. 0 while one is on.
var break_left := 0.0

var _is_on := false
## Those who are out of this round.
var _out: Array[Fighter] = []


## How many times as far a hit throws somebody who has that share of their health left.
static func push_on(health_left: float) -> float:
	return lerpf(LIGHTEST, 1.0, clampf(health_left, 0.0, 1.0))


func _physics_process(delta: float) -> void:
	if break_left > 0.0:
		break_left = maxf(break_left - delta, 0.0)
		if break_left == 0.0:
			went_by.emit()


## Everybody is back, and the rim is whole again. With nobody else around there is nothing to
## win, and the rim never breaks.
func begin(is_sumo: bool) -> void:
	_is_on = is_sumo and _everybody().size() > 1
	_out.clear()
	break_left = 0.0
	var rim := rim()
	if rim and _is_on:
		rim.begin()
	elif rim:
		rim.mend()
	if _is_on:
		turned.emit(true)


## Somebody has won the match.
func stop() -> void:
	_end()
	break_left = 0.0


func is_break() -> bool:
	return break_left > 0.0


## What everybody waits for who is out.
func what_comes() -> String:
	return "Next round in %.1f" % break_left if is_break() else "Back in the next round"


## Somebody is out. Returns whoever is the last one left because of that, or null if the round
## goes on.
func fall(who: Fighter) -> Fighter:
	if not _is_on:
		return null
	_out.append(who)
	var left := _everybody().filter(func(other: Fighter) -> bool: return other not in _out)
	if left.size() > 1:
		return null
	_end()
	break_left = MatchRules.BETWEEN_ROUNDS
	return left[0] if left else null


## Null on a map that was not made for this.
func rim() -> BreakingRim:
	return BreakingRim.near(self)


func _end() -> void:
	if not _is_on:
		return
	_is_on = false
	var rim := rim()
	if rim:
		rim.hold()
	turned.emit(false)


func _everybody() -> Array[Node]:
	return Nearby.all(Fighter.GROUP, self)
