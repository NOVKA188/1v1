@abstract
class_name Chore
extends Node3D
## One of the things that there are to do on a floor below. In the game that decides, it asks its
## errand to turn it into something else once somebody has done something about it. In all others
## it hears of that. Everywhere it shows how far it is.

## Games send each other these numbers, so a new one goes to the end.
enum State { WAITS, HELD, DONE }

## The same for all of them, so everybody knows from far away what is left to do.
const TO_DO := Color("ffb52e")
const READY := Color("4df08c")
const STEEL := Color("5b606b")
const DARK := Color("2b2e35")

var job: ErrandPlan.Job
var state := State.WAITS
## Whoever carries it, or null.
var holder: Fighter
## How much of it is done, from 0 to 1, if it takes a while.
var progress := 0.0


func _init(what: ErrandPlan.Job) -> void:
	job = what
	position = what.at
	# Seen from the wall behind it, the room is ahead.
	rotation.y = atan2(what.into.x, what.into.z)


func is_done() -> bool:
	return state == State.DONE


## What comes of it that those who can stand are where they are.
@abstract func step(errand: Errand, living: Array[Fighter], delta: float) -> void


## Something else from now on, perhaps in somebody's hands or in another place. There is nothing to
## hear if it has been like that for a while.
func turn_to(next: State, who: Fighter, _at: Vector3, _quietly := false) -> void:
	state = next
	holder = who


## Whether somebody is that close to a place on the same level.
static func is_close(who: Fighter, place: Vector3, metres: float) -> bool:
	var gap := who.position - place
	return Vector2(gap.x, gap.z).length() < metres and absf(gap.y) < 2.0
