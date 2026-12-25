class_name AbilityTrail
extends Node
## Leaves lines of light behind somebody for as long as it is there.

const HEIGHTS: Array[float] = [0.35, 0.95, 1.5]
const THICK := 0.06
const SECONDS := 0.4
## A new piece comes after so many ticks at the earliest, and when it is this long, in metres.
const EVERY := 3
const LEAST := 0.4
## Somebody who got further than this was not on the way in between.
const MOST := 6.0

var _who: Fighter
var _color: Color
var _from := Vector3.ZERO
var _ticks := 0


static func follow(who: Fighter, color: Color) -> AbilityTrail:
	var trail := AbilityTrail.new()
	trail._who = who
	trail._color = color
	trail._from = who.position
	who.get_parent().add_child(trail)
	return trail


func _physics_process(_delta: float) -> void:
	_ticks += 1
	if _ticks % EVERY or not is_instance_valid(_who):
		return
	var at := _who.position
	var far := at.distance_to(_from)
	if far < LEAST:
		return
	# Whoever looks through their own eyes would only have the lines in the way.
	if far < MOST and not _who.is_own_view():
		for height in HEIGHTS:
			var up := Vector3.UP * height
			Effects.streak(_who, _from + up, at + up, _color, THICK, SECONDS)
	_from = at
