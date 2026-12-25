class_name AbilityTrail
extends Node
## Leaves lines of light behind somebody for as long as it is there.

const HEIGHTS: Array[float] = [0.35, 0.95, 1.5]
const THICK := 0.06
const SECONDS := 0.4
## One piece every so many ticks, but only of those that are longer than the first and
## shorter than the second one of these, in metres. Otherwise they were not on the way.
const EVERY := 3
const LEAST := 0.12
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
	# Whoever looks through their own eyes would only have the lines in the way.
	if far > LEAST and far < MOST and not _who.is_own_view():
		for height in HEIGHTS:
			var up := Vector3.UP * height
			Effects.streak(_who, _from + up, at + up, _color, THICK, SECONDS)
	_from = at
