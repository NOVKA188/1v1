class_name Pointer
extends RefCounted
## Where something is on the screen. While it is out of view, that is the closest place at the
## edge, and the way that an arrow there has to point.

const SHADE := Color(0.08, 0.095, 0.14, 0.85)

## It never gets closer than this to the left, the top, the right and the bottom.
const LEFT := 70.0
const TOP := 70.0
const RIGHT := 70.0
const BOTTOM := 200.0
## How far it slides down at the side for something straight behind you.
const LOWER := 0.35

## Something big has to stay this much further in.
var further_in := 0.0
var spot := Vector2.ZERO
## Where an arrow there points: down at something in view, and else towards the edge.
var points := Vector2.DOWN
var is_in_view := false

## For something right behind you, either side is as good. It stays where it was.
var _side := 1.0


## Seen on something that covers the whole screen.
func find(there: Vector3, on: Control) -> void:
	var camera := on.get_viewport().get_camera_3d()
	var seen := camera.global_transform.affine_inverse() * there
	var middle := on.size * 0.5
	is_in_view = false
	if seen.z < 0.0:
		spot = camera.unproject_position(there)
		if Rect2(Vector2.ZERO, on.size).has_point(spot):
			is_in_view = true
			points = Vector2.DOWN
			return
		points = (spot - middle).normalized()
	else:
		var turned := absf(atan2(seen.x, -seen.z)) / PI
		if turned < 0.96:
			_side = signf(seen.x)
		# Right above or below you, there is no way to turn to.
		var steep := -seen.y / maxf(Vector2(seen.x, seen.z).length(), 0.001)
		points = Vector2(_side, steep + (turned * 2.0 - 1.0) * LOWER).normalized()
	var inside := room(on).grow(-further_in)
	var across := (inside.end.x - middle.x if points.x > 0.0 else middle.x - inside.position.x) / maxf(absf(points.x), 0.001)
	var down := (inside.end.y - middle.y if points.y > 0.0 else middle.y - inside.position.y) / maxf(absf(points.y), 0.001)
	spot = middle + points * minf(across, down)


## Where there is space for more than a sign.
static func room(on: Control) -> Rect2:
	return Rect2(LEFT, TOP, on.size.x - LEFT - RIGHT, on.size.y - TOP - BOTTOM)
