class_name KarambitMotion
extends RefCounted
## How a hand handles the karambit: drawing it, slashing, striking hard and showing
## off. It can tell where hand and blade are at any moment, also a little while ago,
## which is what the trail of a strike is made of.
##
## A move is a list of points the hand passes. Each one holds the time in seconds,
## where the hand is, away from where it holds a gun, where the blade points, the
## side its tip bends to, and how often it has gone around the finger by then.

## Where the hand is and how it is turned, and how far the blade has gone around the
## finger, in turns.
class Pose:
	var time := 0.0
	var place := Vector3.ZERO
	var turn := Quaternion.IDENTITY
	var spins := 0.0

	static func of(point: Array) -> Pose:
		var pose := Pose.new()
		pose.time = point[0]
		pose.place = point[1]
		var down := -(point[2] as Vector3).normalized()
		var side := -(point[3] as Vector3).slide(down).normalized()
		pose.turn = Basis(side, down, side.cross(down)).get_rotation_quaternion()
		pose.spins = point[4]
		return pose

	func hand() -> Transform3D:
		return Transform3D(Basis(turn), place)


const REST := [0.0, Vector3(-0.03, 0.06, 0.12), Vector3(-0.85, -0.1, -0.55), Vector3(-0.3, 0.9, 0.35), 0.0]

## Up from below, twice around the finger and caught.
const DRAW := [
	[0.0, Vector3(0.0, 0.0, 0.12), Vector3(-0.5, -0.8, -0.3), Vector3(-0.6, 0.7, -0.3), -2.3],
	[0.16, Vector3(-0.08, 0.13, 0.08), Vector3(-0.8, -0.3, -0.5), Vector3(-0.2, 0.9, 0.0), -1.85],
	[0.36, Vector3(-0.1, 0.13, 0.08), Vector3(-0.85, -0.2, -0.5), Vector3(-0.2, 0.9, 0.2), -0.95],
	[0.58, Vector3(-0.06, 0.09, 0.1), Vector3(-0.85, -0.1, -0.55), Vector3(-0.3, 0.9, 0.35), 0.06],
	[0.68, Vector3(-0.02, 0.045, 0.12), Vector3(-0.85, -0.18, -0.5), Vector3(-0.3, 0.9, 0.35), -0.02],
	[0.8, REST[1], REST[2], REST[3], 0.0],
]
## From the right to the left.
const SLASH := [
	[0.025, Vector3(0.05, 0.17, 0.02), Vector3(0.7, 0.5, -0.45), Vector3(-0.6, 0.6, -0.5), 0.0],
	[0.065, Vector3(-0.2, 0.15, -0.08), Vector3(0.05, 0.6, -0.8), Vector3(-1.0, 0.0, 0.0), 0.0],
	[0.105, Vector3(-0.44, 0.07, -0.04), Vector3(-0.75, 0.3, -0.6), Vector3(-0.5, -0.7, 0.5), 0.0],
	[0.17, Vector3(-0.49, 0.05, 0.0), Vector3(-0.95, 0.05, -0.3), Vector3(-0.1, -0.8, 0.6), 0.0],
	[0.3, Vector3(-0.44, 0.05, 0.02), Vector3(-0.95, 0.05, -0.3), Vector3(-0.1, -0.8, 0.6), 0.0],
	[0.6, REST[1], REST[2], REST[3], 0.0],
]
## And back again.
const BACKHAND := [
	[0.025, Vector3(-0.46, 0.06, 0.0), Vector3(-0.85, 0.3, -0.45), Vector3(0.4, 0.3, 0.9), 0.0],
	[0.065, Vector3(-0.22, 0.1, -0.1), Vector3(-0.1, 0.5, -0.9), Vector3(1.0, 0.0, 0.0), 0.0],
	[0.105, Vector3(0.0, 0.15, -0.04), Vector3(0.7, 0.45, -0.5), Vector3(0.6, -0.6, 0.6), 0.0],
	[0.17, Vector3(0.04, 0.16, 0.02), Vector3(0.9, 0.3, -0.2), Vector3(0.2, -0.7, 0.7), 0.0],
	[0.3, Vector3(0.02, 0.14, 0.04), Vector3(0.85, 0.3, -0.3), Vector3(0.2, -0.7, 0.7), 0.0],
	[0.6, REST[1], REST[2], REST[3], 0.0],
]
## Up over the shoulder, until the strike comes.
const WIND_UP := [
	[0.13, Vector3(0.02, 0.23, 0.1), Vector3(0.35, 0.85, 0.1), Vector3(-0.8, 0.4, -0.4), 0.0],
	[1.0, Vector3(0.04, 0.25, 0.12), Vector3(0.45, 0.85, 0.15), Vector3(-0.8, 0.4, -0.4), 0.0],
	[1.3, REST[1], REST[2], REST[3], 0.0],
]
## Down through the middle, and once around the finger on the way back.
const STRIKE := [
	[0.035, Vector3(-0.12, 0.24, -0.14), Vector3(0.0, 0.7, -0.7), Vector3(-0.7, -0.4, -0.5), 0.0],
	[0.075, Vector3(-0.34, 0.05, -0.16), Vector3(-0.5, -0.1, -0.85), Vector3(-0.4, -0.9, 0.3), 0.0],
	[0.13, Vector3(-0.42, -0.02, -0.06), Vector3(-0.8, -0.45, -0.3), Vector3(0.3, -0.8, 0.5), 0.0],
	[0.26, Vector3(-0.38, 0.0, -0.02), Vector3(-0.8, -0.4, -0.35), Vector3(0.3, -0.8, 0.5), 0.0],
	[0.62, Vector3(-0.07, 0.08, 0.1), Vector3(-0.85, -0.1, -0.55), Vector3(-0.3, 0.9, 0.35), 1.05],
	[0.74, REST[1], REST[2], REST[3], 1.0],
]
## Three times around the finger, first one side of it and then the other.
const TWIRL := [
	[0.16, Vector3(-0.1, 0.13, 0.08), Vector3(-0.8, -0.3, -0.5), Vector3(-0.3, 0.9, 0.0), -0.12],
	[0.55, Vector3(-0.17, 0.17, 0.06), Vector3(-0.9, -0.1, 0.35), Vector3(-0.1, 1.0, 0.2), 1.0],
	[1.0, Vector3(-0.14, 0.16, 0.06), Vector3(-0.7, -0.1, -0.7), Vector3(-0.2, 1.0, 0.1), 2.2],
	[1.3, Vector3(-0.07, 0.1, 0.1), Vector3(-0.85, -0.1, -0.55), Vector3(-0.3, 0.9, 0.35), 3.07],
	[1.42, Vector3(-0.03, 0.05, 0.12), Vector3(-0.85, -0.16, -0.5), Vector3(-0.3, 0.9, 0.35), 2.98],
	[1.55, REST[1], REST[2], REST[3], 3.0],
]

## A slash this soon after another one comes from the other side.
const COMBO_TIME := 0.9
## Seconds from the start of a slash or a strike until the blade cuts. A strike has
## already wound up.
const SLASH_CUTS := 0.03
const STRIKE_CUTS := 0.0
## By then it is through.
const CUT_ENDS := 0.15

var _points: Array[Pose] = [Pose.of(REST)]
var _time := 0.0
## When the blade cuts in this move. Never, in most of them.
var _cuts_from := INF
var _last_slash := INF
var _from_the_left := false


func _init() -> void:
	_start(DRAW, true)


func slash() -> void:
	_from_the_left = not _from_the_left if _last_slash < COMBO_TIME else false
	_last_slash = 0.0
	_start(BACKHAND if _from_the_left else SLASH)
	_cuts_from = SLASH_CUTS


func wind_up() -> void:
	_start(WIND_UP)


func strike() -> void:
	_start(STRIKE)
	_cuts_from = STRIKE_CUTS
	_last_slash = INF


func twirl() -> void:
	_start(TWIRL)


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
	return now


## How long ago the blade was still cutting, and since when. Both are 0 if it is not.
func cut(longest: float) -> Vector2:
	if _time < _cuts_from or _time > CUT_ENDS + longest:
		return Vector2.ZERO
	return Vector2(maxf(_time - CUT_ENDS, 0.0), minf(_time - _cuts_from, longest))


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
		points.append(here)
	for point: Array in move:
		points.append(Pose.of(point))
	_points = points
	_time = 0.0
	_cuts_from = INF
