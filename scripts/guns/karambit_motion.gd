class_name KarambitMotion
extends RefCounted
## How a hand handles the karambit: drawing it, slashing, striking hard and showing
## off. It can tell where hand and blade are at any moment, also a little while ago,
## which is what the trail of a strike is made of.
##
## A move is a list of points the hand passes. Each one holds the time in seconds,
## where the hand is, away from where it holds a gun, where the blade points, the side
## its tip bends to, how often it has gone around the finger by then, and how far the
## handle has slipped out of the fist for that, from 0 to 1.

## Where the hand is and how it is turned, and where that leaves the blade.
class Pose:
	var time := 0.0
	var place := Vector3.ZERO
	var turn := Quaternion.IDENTITY
	var spins := 0.0
	var slip := 0.0

	static func of(point: Array) -> Pose:
		var pose := Pose.new()
		pose.time = point[0]
		pose.place = point[1]
		var down := -(point[2] as Vector3).normalized()
		var side := -(point[3] as Vector3).slide(down).normalized()
		pose.turn = Basis(side, down, side.cross(down)).get_rotation_quaternion()
		pose.spins = point[4]
		pose.slip = point[5]
		return pose


## Its side, for a picture of it.
const SHOWN := [0.0, Vector3(0.07, -0.02, 0.0), Vector3(-0.97, -0.24, 0.0), Vector3(-0.24, 0.97, 0.0), 0.0, 0.0]
## The blade comes out of the bottom of the fist, points to the left and bends up.
const REST := [0.0, Vector3(-0.037, 0.06, 0.11), Vector3(-0.72, -0.6, -0.35), Vector3(-0.55, 0.8, -0.24), 0.0, 0.0]

## In from the right, around the finger and caught.
const DRAW := [
	[0.0, Vector3(0.3, -0.02, 0.14), Vector3(-0.2, -0.93, -0.3), Vector3(-0.66, -0.09, 0.72), -1.6, 1.0],
	[0.16, Vector3(0.0, 0.12, 0.06), Vector3(-0.2, -0.93, -0.3), Vector3(-0.66, -0.09, 0.72), -1.25, 1.0],
	[0.36, Vector3(-0.08, 0.15, 0.05), Vector3(-0.3, -0.9, -0.3), Vector3(-0.7, 0.1, 0.65), -0.5, 1.0],
	[0.54, Vector3(-0.07, 0.11, 0.08), Vector3(-0.55, -0.76, -0.34), Vector3(-0.7, 0.65, 0.05), 0.03, 0.45],
	[0.66, Vector3(-0.03, 0.045, 0.12), Vector3(-0.7, -0.63, -0.35), Vector3(-0.55, 0.8, -0.24), 0.0, 0.0],
	[0.8, REST[1], REST[2], REST[3], 0.0, 0.0],
]
## From the right to the left, all the way.
const SLASH := [
	[0.025, Vector3(0.12, 0.2, 0.05), Vector3(0.6, 0.55, -0.55), Vector3(-0.75, 0.55, -0.4), 0.0, 0.0],
	[0.065, Vector3(-0.18, 0.18, -0.08), Vector3(0.0, 0.5, -0.87), Vector3(-1.0, 0.0, 0.0), 0.0, 0.0],
	[0.105, Vector3(-0.48, 0.09, 0.0), Vector3(-0.75, 0.2, -0.62), Vector3(-0.6, -0.4, 0.6), 0.0, 0.0],
	[0.17, Vector3(-0.58, 0.05, 0.08), Vector3(-0.96, 0.0, -0.25), Vector3(-0.2, -0.5, 0.8), 0.0, 0.0],
	[0.3, Vector3(-0.53, 0.04, 0.1), Vector3(-0.96, 0.0, -0.25), Vector3(-0.2, -0.5, 0.8), 0.0, 0.0],
	[0.6, REST[1], REST[2], REST[3], 0.0, 0.0],
]
## And back again.
const BACKHAND := [
	[0.025, Vector3(-0.54, 0.08, 0.04), Vector3(-0.8, 0.35, -0.45), Vector3(0.45, 0.4, 0.8), 0.0, 0.0],
	[0.065, Vector3(-0.24, 0.16, -0.08), Vector3(0.0, 0.5, -0.87), Vector3(1.0, 0.0, 0.0), 0.0, 0.0],
	[0.105, Vector3(0.04, 0.19, -0.02), Vector3(0.7, 0.4, -0.6), Vector3(0.6, -0.5, 0.6), 0.0, 0.0],
	[0.17, Vector3(0.12, 0.18, 0.04), Vector3(0.92, 0.25, -0.25), Vector3(0.2, -0.6, 0.75), 0.0, 0.0],
	[0.3, Vector3(0.09, 0.15, 0.06), Vector3(0.9, 0.2, -0.3), Vector3(0.2, -0.6, 0.75), 0.0, 0.0],
	[0.6, REST[1], REST[2], REST[3], 0.0, 0.0],
]
## Up beside the head, until the strike comes.
const WIND_UP := [
	[0.14, Vector3(0.08, 0.29, 0.1), Vector3(-0.3, 0.8, -0.5), Vector3(-0.6, -0.4, -0.7), 0.0, 0.0],
	[1.0, Vector3(0.1, 0.31, 0.12), Vector3(-0.25, 0.85, -0.45), Vector3(-0.6, -0.4, -0.7), 0.0, 0.0],
	[1.3, REST[1], REST[2], REST[3], 0.0, 0.0],
]
## Down through the middle, and once around the finger on the way back.
const STRIKE := [
	[0.035, Vector3(-0.06, 0.24, -0.12), Vector3(-0.3, 0.35, -0.88), Vector3(-0.4, -0.85, -0.2), 0.0, 0.0],
	[0.08, Vector3(-0.21, 0.06, -0.2), Vector3(-0.4, -0.2, -0.9), Vector3(-0.45, -0.85, 0.3), 0.0, 0.0],
	[0.14, Vector3(-0.27, 0.0, -0.12), Vector3(-0.75, -0.25, -0.62), Vector3(-0.55, -0.5, 0.65), 0.0, 0.0],
	[0.27, Vector3(-0.25, 0.01, -0.08), Vector3(-0.78, -0.25, -0.58), Vector3(-0.5, -0.45, 0.7), 0.0, 0.0],
	[0.4, Vector3(-0.16, 0.06, 0.04), Vector3(-0.3, -0.9, -0.3), Vector3(-0.7, 0.1, 0.65), 0.35, 1.0],
	[0.6, Vector3(-0.07, 0.09, 0.09), Vector3(-0.55, -0.76, -0.34), Vector3(-0.7, 0.65, 0.05), 1.02, 0.4],
	[0.78, REST[1], REST[2], REST[3], 1.0, 0.0],
]
## Three times around the finger, first one side of it and then the other.
const TWIRL := [
	[0.14, Vector3(-0.08, 0.14, 0.05), Vector3(-0.2, -0.93, -0.3), Vector3(-0.66, -0.09, 0.72), 0.06, 1.0],
	[0.5, Vector3(-0.15, 0.18, 0.02), Vector3(-0.15, -0.95, -0.25), Vector3(-0.5, -0.15, 0.85), 1.1, 1.0],
	[0.95, Vector3(-0.1, 0.17, 0.03), Vector3(-0.3, -0.9, -0.3), Vector3(-0.8, 0.1, 0.55), 2.35, 1.0],
	[1.22, Vector3(-0.07, 0.11, 0.08), Vector3(-0.55, -0.76, -0.34), Vector3(-0.7, 0.65, 0.05), 3.03, 0.45],
	[1.35, Vector3(-0.03, 0.045, 0.12), Vector3(-0.7, -0.63, -0.35), Vector3(-0.55, 0.8, -0.24), 3.0, 0.0],
	[1.5, REST[1], REST[2], REST[3], 3.0, 0.0],
]

## A slash this soon after another one comes from the other side.
const COMBO_TIME := 0.9
## The seconds in which the blade leaves a trail. A strike has already wound up.
const SLASH_CUTS := Vector2(0.03, 0.15)
const STRIKE_CUTS := Vector2(0.0, 0.15)
const TWIRL_CUTS := Vector2(0.14, 1.12)

var _points: Array[Pose] = [Pose.of(SHOWN)]
var _time := 0.0
## When the blade cuts in this move. Most of them do not.
var _cuts := Vector2.INF
var _last_slash := INF
var _from_the_left := false


func draw() -> void:
	_start(DRAW, true)


func slash() -> void:
	_from_the_left = not _from_the_left if _last_slash < COMBO_TIME else false
	_last_slash = 0.0
	_start(BACKHAND if _from_the_left else SLASH)
	_cuts = SLASH_CUTS


func wind_up() -> void:
	_start(WIND_UP)


func strike() -> void:
	_start(STRIKE)
	_cuts = STRIKE_CUTS
	_last_slash = INF


func twirl() -> void:
	_start(TWIRL)
	_cuts = TWIRL_CUTS


func step(delta: float) -> void:
	_time += delta
	_last_slash += delta


## Where hand and blade are now, or were that many seconds ago in the same move.
func pose(ago := 0.0) -> Pose:
	var time := maxf(_time - ago, 0.0)
	var next := 1
	while next < _points.size() and _points[next].time <= time:
		next += 1
	if next == _points.size():
		return _points[-1]
	var a := _points[next - 1]
	var b := _points[next]
	var before := _points[maxi(next - 2, 0)]
	var after := _points[mini(next + 1, _points.size() - 1)]
	var share := (time - a.time) / (b.time - a.time)
	var times := [b.time - a.time, before.time - a.time, after.time - a.time]
	var now := Pose.new()
	now.place = a.place.cubic_interpolate_in_time(b.place, before.place, after.place, share, times[0], times[1], times[2])
	now.turn = a.turn.spherical_cubic_interpolate_in_time(b.turn, before.turn, after.turn, share, times[0], times[1], times[2])
	now.spins = cubic_interpolate_in_time(a.spins, b.spins, before.spins, after.spins, share, times[0], times[1], times[2])
	now.slip = lerpf(a.slip, b.slip, smoothstep(0.0, 1.0, share))
	return now


## How long ago the blade was still cutting, and since when. Both are 0 if it is not.
func cut(longest: float) -> Vector2:
	if _time < _cuts.x or _time > _cuts.y + longest:
		return Vector2.ZERO
	return Vector2(maxf(_time - _cuts.y, 0.0), minf(_time - _cuts.x, longest))


## Goes on from wherever the hand is now.
func _start(move: Array, from_scratch := false) -> void:
	var points: Array[Pose] = []
	if not from_scratch:
		var now := pose()
		var here := Pose.new()
		here.place = now.place
		here.turn = now.turn
		# Never more than half a turn away from where the blade is held.
		here.spins = wrapf(now.spins, -0.5, 0.5)
		here.slip = now.slip
		points.append(here)
	for point: Array in move:
		points.append(Pose.of(point))
	_points = points
	_time = 0.0
	_cuts = Vector2.INF
