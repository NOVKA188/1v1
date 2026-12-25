class_name KatanaMotion
extends BladeMotion
## The katana. Your own waits in its sheath, comes out for wide cuts from one side to the
## other, and slides back in when nothing follows. Everybody else has theirs in hand, so
## that you can see it coming.
##
## What moves on its own is the sword around the hand and the sheath, from hanging down at
## 0 to where it is held up for the sword at 1. The last number tells how far the sheath
## is out of the way.

## The sword is back in its sheath.
signal sheathed

## Its side, for a picture of it.
const SHOWN := [0.0, Vector3.ZERO, Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), 0.0, 0.0, 1.0]

# Your own hands, seen from your eyes.

## Where the sheath hangs, and where it is held up. The sword points the same way in it.
const DOWN := Vector3(0.72, -0.4, 0.57)
const UP := Vector3(0.93, -0.33, 0.16)
const EDGE_UP := Vector3(-0.49, -0.88, 0.0)
const HANGS := [0.0, Vector3(0.28, -0.157, -0.62), DOWN, EDGE_UP, 0.0, 0.0, 0.0]
const HELD_UP := [0.0, Vector3(0.295, -0.177, -0.611), UP, EDGE_UP, 0.0, 1.0, 0.0]
## With nothing but its tip in there.
const TIP_IN := [0.0, Vector3(-0.356, 0.054, -0.723), UP, EDGE_UP, 0.0, 1.0, 0.0]

const DRAW := [
	[0.0, Vector3(-0.1, -0.36, -0.7), UP, EDGE_UP, -1.1, 0.0, 1.0],
	[0.12, Vector3(-0.36, -0.12, -0.8), UP, EDGE_UP, -0.8, 0.0, 1.0],
	[0.22, Vector3(-0.42, -0.05, -0.8), UP, EDGE_UP, -0.5, 0.3, 1.0],
	[0.34, Vector3(-0.42, 0.0, -0.76), UP, EDGE_UP, -0.18, 0.8, 0.5],
	[0.46, TIP_IN[1], UP, EDGE_UP, 0.0, 1.0, 0.0],
	[0.6, HELD_UP[1], UP, EDGE_UP, 0.0, 1.0, 0.0],
	[0.85, HANGS[1], DOWN, EDGE_UP, 0.0, 0.0, 0.0],
]
const DRAW_CUTS := Vector2(0.03, 0.42)

const CUTS := [
	[
		[0.03, Vector3(0.18, -0.16, -0.55), Vector3(0.85, -0.2, -0.45), Vector3(0.3, -0.95, 0.0), 0.0, 0.0, 0.6],
		[0.06, Vector3(-0.05, -0.08, -0.52), Vector3(0.2, 0.12, -0.97), Vector3(0.85, -0.5, 0.0), 0.0, 0.0, 1.0],
		[0.09, Vector3(-0.32, 0.0, -0.5), Vector3(-0.55, 0.45, -0.7), Vector3(0.8, -0.5, -0.3), 0.0, 0.0, 1.0],
		[0.14, Vector3(-0.42, -0.1, -0.52), Vector3(-0.45, 0.88, 0.1), Vector3(0.9, 0.4, 0.0), 0.0, 0.0, 1.0],
		[0.7, Vector3(-0.43, -0.15, -0.54), Vector3(-0.3, 0.95, 0.05), Vector3(0.95, 0.3, 0.0), 0.0, 0.0, 1.0],
	], [
		[0.03, Vector3(-0.34, -0.1, -0.5), Vector3(-0.85, 0.08, -0.5), Vector3(-0.5, 0.0, 0.85), 0.0, 0.0, 1.0],
		[0.06, Vector3(-0.04, -0.06, -0.52), Vector3(-0.1, 0.06, -0.99), Vector3(-1.0, 0.0, 0.0), 0.0, 0.0, 1.0],
		[0.09, Vector3(0.28, -0.08, -0.5), Vector3(0.72, 0.05, -0.68), Vector3(-0.7, 0.0, -0.7), 0.0, 0.0, 1.0],
		[0.14, Vector3(0.41, -0.13, -0.52), Vector3(0.45, 0.88, 0.05), Vector3(-0.9, 0.4, 0.0), 0.0, 0.0, 1.0],
		[0.7, Vector3(0.42, -0.16, -0.54), Vector3(0.3, 0.95, 0.05), Vector3(-0.95, 0.3, 0.0), 0.0, 0.0, 1.0],
	], [
		[0.03, Vector3(0.3, 0.12, -0.5), Vector3(0.6, 0.72, -0.3), Vector3(0.7, 0.6, 0.4), 0.0, 0.0, 1.0],
		[0.06, Vector3(0.08, -0.02, -0.52), Vector3(0.1, 0.22, -0.97), Vector3(0.7, 0.7, 0.2), 0.0, 0.0, 1.0],
		[0.09, Vector3(-0.15, -0.18, -0.48), Vector3(-0.45, -0.45, -0.77), Vector3(0.7, 0.7, -0.4), 0.0, 0.0, 1.0],
		[0.14, Vector3(-0.24, -0.24, -0.46), Vector3(-0.7, -0.6, -0.38), Vector3(0.6, -0.8, 0.0), 0.0, 0.0, 1.0],
		[0.7, Vector3(-0.25, -0.25, -0.48), Vector3(-0.75, -0.5, -0.42), Vector3(0.6, -0.8, 0.0), 0.0, 0.0, 1.0],
	],
]
const CUT_CUTS := Vector2(0.02, 0.11)

const WIND_UP := [
	[0.14, Vector3(0.12, 0.05, -0.55), Vector3(0.45, 0.85, 0.1), Vector3(0.4, -0.2, 0.9), 0.0, 0.0, 1.0],
	[0.3, Vector3(0.13, 0.13, -0.5), Vector3(0.3, 0.8, 0.5), Vector3(0.2, -0.5, 0.85), 0.0, 0.0, 1.0],
	[1.0, Vector3(0.135, 0.14, -0.49), Vector3(0.3, 0.78, 0.52), Vector3(0.2, -0.5, 0.85), 0.0, 0.0, 1.0],
]
const STRIKE := [
	[0.03, Vector3(0.09, 0.14, -0.55), Vector3(0.1, 0.6, -0.8), Vector3(0.0, 0.8, 0.6), 0.0, 0.0, 1.0],
	[0.06, Vector3(0.04, -0.02, -0.6), Vector3(0.02, 0.05, -1.0), Vector3(0.0, 1.0, 0.0), 0.0, 0.0, 1.0],
	[0.09, Vector3(-0.02, -0.2, -0.56), Vector3(-0.08, -0.6, -0.8), Vector3(0.0, 0.8, -0.6), 0.0, 0.0, 1.0],
	[0.15, Vector3(-0.05, -0.27, -0.52), Vector3(-0.15, -0.75, -0.65), Vector3(0.0, 0.65, -0.75), 0.0, 0.0, 1.0],
	[0.5, Vector3(-0.06, -0.28, -0.52), Vector3(-0.2, -0.72, -0.66), Vector3(0.0, 0.65, -0.75), 0.0, 0.0, 1.0],
]
const STRIKE_CUTS := Vector2(0.0, 0.11)

## From wherever it is, back into the sheath.
const PUT_AWAY := [
	[0.26, TIP_IN[1], UP, EDGE_UP, 0.0, 1.0, 0.0],
	[0.4, HELD_UP[1], UP, EDGE_UP, 0.0, 1.0, 0.0],
	[0.66, HANGS[1], DOWN, EDGE_UP, 0.0, 0.0, 0.0],
]

## Out for a turn, its one side and then its other, and back.
const SHOW := [
	[0.26, TIP_IN[1], UP, EDGE_UP, 0.0, 1.0, 0.0],
	[0.36, Vector3(-0.4, 0.02, -0.76), UP, EDGE_UP, 0.12, 0.8, 0.6],
	[0.6, Vector3(-0.36, -0.03, -0.8), UP, EDGE_UP, 0.65, 0.0, 1.0],
	[0.8, Vector3(-0.1, -0.1, -0.72), UP, EDGE_UP, 1.0, 0.0, 1.0],
	[1.05, Vector3(0.25, -0.15, -0.6), Vector3(-0.93, 0.25, -0.27), Vector3(0.25, 0.97, 0.0), 1.0, 0.0, 1.0],
	[1.8, Vector3(0.245, -0.14, -0.6), Vector3(-0.93, 0.28, -0.24), Vector3(0.28, 0.96, 0.05), 1.0, 0.0, 1.0],
	[2.1, Vector3(-0.05, -0.24, -0.55), Vector3(0.0, 0.4, -0.92), Vector3(0.9, 0.4, 0.2), 1.0, 0.0, 1.0],
	[2.35, Vector3(-0.3, -0.02, -0.62), Vector3(0.9, -0.28, 0.33), Vector3(0.3, 0.95, 0.0), 1.0, 0.0, 1.0],
	[3.3, Vector3(-0.29, -0.01, -0.61), Vector3(0.9, -0.3, 0.32), Vector3(0.3, 0.95, 0.1), 1.0, 0.0, 1.0],
	[3.65, TIP_IN[1], UP, EDGE_UP, 1.0, 1.0, 0.0],
	[3.8, HELD_UP[1], UP, EDGE_UP, 1.0, 1.0, 0.0],
	[4.1, HANGS[1], DOWN, EDGE_UP, 1.0, 0.0, 0.0],
]
const SHOW_CUTS := Vector2(0.3, 0.85)
## When light runs along the blade.
const SHINES: Array[Vector2] = [Vector2(1.1, 1.55), Vector2(2.45, 2.85), Vector2(2.9, 3.3)]

## When a cut is over and nothing else has come, the sword goes back.
const STAYS_OUT := 0.7
const PAUSE := 0.5

## When the sword is all the way in, and when light runs along it in this move.
var _in_at := INF
var _shines: Array[Vector2] = []


func _init() -> void:
	combo_time = 1.3
	_points = [Pose.of(SHOWN)]


func draw() -> void:
	_start(DRAW, DRAW_CUTS, true)
	_in_at = 0.6


func _attack(number: int) -> void:
	_start(CUTS[number % CUTS.size()] + _later(PUT_AWAY, STAYS_OUT), CUT_CUTS)
	_in_at = STAYS_OUT + 0.4


func wind_up() -> void:
	_start(WIND_UP + _later(PUT_AWAY, 1.0))


func _strike() -> void:
	_start(STRIKE + _later(PUT_AWAY, PAUSE), STRIKE_CUTS)
	_in_at = PAUSE + 0.4


func show_off() -> void:
	_start(SHOW, SHOW_CUTS)
	_in_at = 3.8
	_shines = SHINES


func step(delta: float) -> void:
	var was_out := _time < _in_at
	super(delta)
	if was_out and _time >= _in_at:
		sheathed.emit()


## How far down the blade light shines on it now, or -1 for not at all.
func shine() -> float:
	for run in _shines:
		if _time > run.x and _time < run.y:
			return lerpf(-0.15, 1.15, inverse_lerp(run.x, run.y, _time))
	return -1.0


func _start(move: Array, cuts := Vector2.INF, from_scratch := false) -> void:
	super(move, cuts, from_scratch)
	_in_at = INF
	_shines = []


## The same points, that many seconds later.
static func _later(move: Array, seconds: float) -> Array:
	return move.map(func(point: Array) -> Array: return [point[0] + seconds] + point.slice(1))
