class_name SkyLids
extends Watcher
## The sky on the fifth floor has lids. Every now and then they shut over all of its stars, and everything
## in there goes dark along with them. Then they open again.

## Seconds between two of them, at least and at most, and how long it takes to shut, stays shut, and takes
## to open.
const BLINKS := Vector2(5.0, 11.0)
const SHUTS_IN := 0.15
const SHUT_FOR := 0.13
const OPENS_IN := 0.4
## Whoever looks up this far, in degrees, does not have to wait for longer than that.
const LOOKS_UP := 24.0
const SOON := 1.4
## So much of the light in there goes with it.
const DIMS := 0.85
const THICK := 0.02

## How far it is shut, from 0 to 1.
var shut := 0.0

var _wait := BLINKS.x
var _lids: Array[MeshInstance3D] = []


static func in_room(room: RoomPlan, _plan: FloorPlan) -> SkyLids:
	return SkyLids.new(room.openings[0])


func _init(place: Transform3D) -> void:
	transform = place
	for i in 2:
		_lids.append(PlainShapes.box(self, Vector3(RoomPlan.INSIDE, THICK, RoomPlan.INSIDE * 0.5), Vector3.ZERO, PlainShapes.shining(Foundations.NOTHING)))
		_lids[i].hide()


func presence() -> float:
	return shut * DIMS


func _process(delta: float) -> void:
	_wait -= delta
	if who == null:
		_wait = maxf(_wait, SOON)
	elif rad_to_deg(asin(who.look().y)) > LOOKS_UP:
		_wait = minf(_wait, SOON)
	if _wait < -(SHUTS_IN + SHUT_FOR + OPENS_IN):
		_wait = randf_range(BLINKS.x, BLINKS.y)
	shut = _how_far(-_wait)
	for i in 2:
		_lids[i].visible = shut > 0.0
		_lids[i].scale.z = maxf(shut, 0.01)
		_lids[i].position.z = (i * 2.0 - 1.0) * RoomPlan.INSIDE * (0.5 - 0.25 * shut)


## So many seconds after it has begun.
func _how_far(since: float) -> float:
	if since < SHUTS_IN + SHUT_FOR:
		return clampf(since / SHUTS_IN, 0.0, 1.0)
	return smoothstep(OPENS_IN, 0.0, since - SHUTS_IN - SHUT_FOR)
