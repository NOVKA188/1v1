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

## Its side, for a picture of it, turned so far that its guard can be seen as well.
const SHOWN := [0.0, Vector3.ZERO, Vector3(-0.85, 0.2, 0.5), Vector3(0.0, 1.0, 0.0), 0.0, 0.0, 1.0]

# Your own hands, seen from your eyes.

## Where the sheath hangs, and where it is held up. The sword points the same way in it.
const DOWN := Vector3(0.72, -0.4, 0.57)
const UP := Vector3(0.93, -0.33, 0.16)
const EDGE_UP := Vector3(-0.49, -0.88, 0.0)
const HANGS := [0.0, Vector3(0.28, -0.157, -0.62), DOWN, EDGE_UP, 0.0, 0.0, 0.0]
const HELD_UP := [0.0, Vector3(0.295, -0.177, -0.611), UP, EDGE_UP, 0.0, 1.0, 0.0]
## With nothing but its tip in there.
const TIP_IN := [0.0, Vector3(-0.356, 0.054, -0.723), UP, EDGE_UP, 0.0, 1.0, 0.0]

## Where it spins around the hand, seen from the side and from below.
const ROUND := Vector3(0.81, -0.24, -0.23)
const ROUND_EDGE := Vector3(-0.3, -0.66, 0.83)

const DRAW := [
	[0.0, Vector3(-0.12, -0.42, -0.75), ROUND, ROUND_EDGE, -1.15, 0.0, 1.0],
	[0.1, Vector3(-0.33, -0.12, -0.84), ROUND, ROUND_EDGE, -0.95, 0.0, 1.0],
	[0.2, Vector3(-0.37, -0.07, -0.86), ROUND, ROUND_EDGE, -0.6, 0.2, 1.0],
	[0.3, Vector3(-0.38, -0.05, -0.85), ROUND, ROUND_EDGE, -0.25, 0.7, 0.6],
	[0.39, Vector3(-0.38, 0.0, -0.78), UP, EDGE_UP, -0.03, 1.0, 0.1],
	[0.46, TIP_IN[1], UP, EDGE_UP, 0.0, 1.0, 0.0],
	[0.6, HELD_UP[1], UP, EDGE_UP, 0.0, 1.0, 0.0],
	[0.85, HANGS[1], DOWN, EDGE_UP, 0.0, 0.0, 0.0],
]
const DRAW_CUTS := Vector2(0.09, 0.31)

## From the lower right to the upper left, across to the right, and from the upper right to
## the lower left.
const CUTS := [
	[
		[0.03, Vector3(0.27, -0.15, -0.52), Vector3(0.7, -0.28, -0.66), Vector3(0.49, -0.26, 0.83), 0.0, 0.0, 0.7],
		[0.06, Vector3(-0.06, -0.09, -0.45), Vector3(-0.05, 0.17, -0.98), Vector3(0.92, -0.39, 0.03), 0.0, 0.0, 1.0],
		[0.09, Vector3(-0.46, -0.1, -0.63), Vector3(-0.7, 0.6, -0.39), Vector3(0.67, 0.07, -0.74), 0.0, 0.0, 1.0],
		[0.13, Vector3(-0.47, -0.13, -0.6), Vector3(-0.38, 0.92, 0.05), Vector3(0.9, 0.38, -0.2), 0.0, 0.0, 1.0],
		[0.2, Vector3(-0.465, -0.145, -0.6), Vector3(-0.28, 0.95, 0.08), Vector3(0.95, 0.28, -0.1), 0.0, 0.0, 1.0],
		[0.7, Vector3(-0.45, -0.16, -0.6), Vector3(-0.22, 0.97, 0.08), Vector3(0.97, 0.22, 0.0), 0.0, 0.0, 1.0],
	], [
		[0.03, Vector3(-0.29, -0.08, -0.44), Vector3(-0.65, 0.12, -0.75), Vector3(-0.66, -0.13, 0.74), 0.0, 0.0, 1.0],
		[0.06, Vector3(0.0, -0.08, -0.46), Vector3(0.01, 0.18, -0.98), Vector3(-0.99, -0.03, 0.13), 0.0, 0.0, 1.0],
		[0.09, Vector3(0.32, -0.09, -0.47), Vector3(0.83, 0.12, -0.55), Vector3(-0.67, 0.14, -0.73), 0.0, 0.0, 1.0],
		[0.13, Vector3(0.41, -0.12, -0.54), Vector3(0.42, 0.9, 0.05), Vector3(-0.9, 0.42, -0.2), 0.0, 0.0, 1.0],
		[0.2, Vector3(0.415, -0.14, -0.54), Vector3(0.32, 0.94, 0.08), Vector3(-0.94, 0.32, -0.1), 0.0, 0.0, 1.0],
		[0.7, Vector3(0.41, -0.16, -0.54), Vector3(0.26, 0.96, 0.08), Vector3(-0.96, 0.26, 0.0), 0.0, 0.0, 1.0],
	], [
		[0.03, Vector3(0.32, 0.02, -0.49), Vector3(0.32, 0.58, -0.75), Vector3(0.62, 0.33, 0.71), 0.0, 0.0, 1.0],
		[0.06, Vector3(0.12, -0.05, -0.45), Vector3(-0.21, 0.01, -0.98), Vector3(0.77, 0.64, -0.02), 0.0, 0.0, 1.0],
		[0.09, Vector3(-0.05, -0.16, -0.36), Vector3(-0.66, -0.46, -0.59), Vector3(0.5, 0.49, -0.71), 0.0, 0.0, 1.0],
		[0.13, Vector3(-0.13, -0.24, -0.42), Vector3(-0.76, -0.58, -0.3), Vector3(0.55, -0.8, 0.2), 0.0, 0.0, 1.0],
		[0.2, Vector3(-0.12, -0.26, -0.44), Vector3(-0.6, -0.5, -0.62), Vector3(0.5, -0.86, 0.2), 0.0, 0.0, 1.0],
		[0.4, Vector3(0.24, -0.22, -0.54), Vector3(0.5, -0.1, -0.86), Vector3(0.3, -0.95, 0.0), 0.0, 0.0, 1.0],
		[0.7, Vector3(0.26, -0.2, -0.56), Vector3(0.6, -0.12, -0.8), Vector3(0.3, -0.95, 0.0), 0.0, 0.0, 1.0],
	],
]
const CUT_CUTS := Vector2(0.03, 0.09)

## Up above the shoulder, and down through whatever is there.
const WIND_UP := [
	[0.12, Vector3(0.18, 0.0, -0.55), Vector3(0.3, 0.94, -0.1), Vector3(0.3, -0.1, 0.95), 0.0, 0.0, 1.0],
	[0.24, Vector3(0.2, 0.06, -0.5), Vector3(-0.05, 0.92, 0.35), Vector3(0.3, -0.35, 0.9), 0.0, 0.0, 1.0],
	[0.32, Vector3(0.205, 0.07, -0.49), Vector3(-0.08, 0.9, 0.4), Vector3(0.3, -0.38, 0.88), 0.0, 0.0, 1.0],
	[1.0, Vector3(0.205, 0.075, -0.48), Vector3(-0.08, 0.89, 0.42), Vector3(0.3, -0.38, 0.88), 0.0, 0.0, 1.0],
]
## Light runs up the blade as a warning.
const GATHERS: Array[Vector2] = [Vector2(0.08, 0.34)]
const STRIKE := [
	[0.03, Vector3(0.12, 0.04, -0.4), Vector3(0.02, 0.52, -0.86), Vector3(0.31, 0.73, 0.61), 0.0, 0.0, 1.0],
	[0.06, Vector3(0.08, -0.06, -0.49), Vector3(-0.15, 0.01, -0.99), Vector3(0.31, 0.95, 0.11), 0.0, 0.0, 1.0],
	[0.09, Vector3(0.03, -0.2, -0.5), Vector3(-0.25, -0.5, -0.83), Vector3(0.25, 0.8, -0.55), 0.0, 0.0, 1.0],
	[0.14, Vector3(0.02, -0.25, -0.5), Vector3(-0.3, -0.62, -0.72), Vector3(0.25, 0.75, -0.6), 0.0, 0.0, 1.0],
	[0.22, Vector3(0.02, -0.255, -0.5), Vector3(-0.32, -0.6, -0.73), Vector3(0.25, 0.77, -0.6), 0.0, 0.0, 1.0],
	[0.42, Vector3(0.03, -0.25, -0.5), Vector3(-0.32, -0.56, -0.76), Vector3(0.25, 0.77, -0.6), 0.0, 0.0, 1.0],
	[0.58, Vector3(-0.1, -0.14, -0.62), Vector3(0.35, -0.6, -0.7), Vector3(-0.85, -0.45, 0.0), 0.0, 0.0, 1.0],
]
const STRIKE_CUTS := Vector2(0.03, 0.09)

## From wherever it is, back into the sheath.
const PUT_AWAY := [
	[0.26, TIP_IN[1], UP, EDGE_UP, 0.0, 1.0, 0.0],
	[0.4, HELD_UP[1], UP, EDGE_UP, 0.0, 1.0, 0.0],
	[0.66, HANGS[1], DOWN, EDGE_UP, 0.0, 0.0, 0.0],
]

## Out with a sweep and a turn around the hand, its one side, then its other, and back.
const SHOW := [
	[0.2, TIP_IN[1], UP, EDGE_UP, 0.0, 1.0, 0.0],
	[0.3, Vector3(-0.2, -0.08, -0.8), Vector3(0.45, -0.1, -0.88), Vector3(0.2, -0.95, 0.1), 0.0, 0.7, 0.7],
	[0.4, Vector3(-0.22, -0.05, -0.84), FLAT, FLAT_EDGE, 0.0, 0.0, 1.0],
	[0.5, Vector3(-0.24, -0.02, -0.86), FLAT, FLAT_EDGE, 0.22, 0.0, 1.0],
	[0.66, Vector3(-0.24, 0.0, -0.86), FLAT, FLAT_EDGE, 0.6, 0.0, 1.0],
	[0.82, Vector3(-0.16, -0.06, -0.78), FLAT, FLAT_EDGE, 0.95, 0.0, 1.0],
	[0.95, Vector3(0.15, -0.19, -0.6), LEFT, LEFT_EDGE, 1.0, 0.0, 1.0],
	[1.1, Vector3(0.169, -0.194, -0.582), LEFT, LEFT_EDGE, 1.0, 0.0, 1.0],
	[1.7, Vector3(0.166, -0.188, -0.582), LEFT, LEFT_EDGE, 1.0, 0.0, 1.0],
	[1.82, Vector3(0.155, -0.2, -0.582), LEFT, LEFT_EDGE, 1.0, 0.0, 1.0],
	[2.02, Vector3(0.05, -0.12, -0.56), Vector3(0.1, -0.98, -0.2), Vector3(0.0, 0.2, 1.0), 1.0, 0.0, 1.0],
	[2.24, Vector3(-0.24, -0.02, -0.53), RIGHT, EDGE_UP, 1.0, 0.0, 1.0],
	[2.38, Vector3(-0.253, -0.003, -0.52), RIGHT, EDGE_UP, 1.0, 0.0, 1.0],
	[3.1, Vector3(-0.25, 0.004, -0.52), RIGHT, EDGE_UP, 1.0, 0.0, 1.0],
	[3.22, Vector3(-0.265, 0.01, -0.54), RIGHT, EDGE_UP, 1.0, 0.0, 1.0],
	[3.5, TIP_IN[1], UP, EDGE_UP, 1.0, 1.0, 0.0],
	[3.65, HELD_UP[1], UP, EDGE_UP, 1.0, 1.0, 0.0],
	[3.95, HANGS[1], DOWN, EDGE_UP, 1.0, 0.0, 0.0],
]
## Where the sword points for that: for the turn, for its one side and for its other.
const FLAT := Vector3(-0.8, 0.0, 0.6)
const FLAT_EDGE := Vector3(0.0, -0.8, 0.0)
const LEFT := Vector3(-0.93, 0.26, -0.26)
const LEFT_EDGE := Vector3(-0.26, -0.96, 0.0)
const RIGHT := Vector3(0.9, -0.3, 0.3)
const SHOW_CUTS := Vector2(0.5, 0.82)
## When light runs along the blade.
const SHINES: Array[Vector2] = [Vector2(1.0, 1.45), Vector2(2.35, 2.7), Vector2(2.8, 3.15)]

# Everybody else's, seen from where a figure holds a gun. The sword is always out.

const READY := [0.0, Vector3(0.05, -0.15, 0.12), Vector3(-0.2, 0.55, -0.81), Vector3(0.0, 0.83, 0.56), 0.0, 0.0, 0.0]
## From the hip on the left, all the way across.
const OUT_OF_THE_SHEATH := [
	[0.0, Vector3(-0.3, -0.36, 0.18), Vector3(-0.2, -0.42, 0.88), Vector3(-0.1, -0.9, -0.42), 0.0, 0.0, 0.0],
	[0.1, Vector3(-0.18, -0.2, 0.0), Vector3(-0.75, -0.3, 0.55), Vector3(0.45, -0.88, 0.1), 0.0, 0.0, 0.0],
	[0.18, Vector3(-0.02, 0.0, -0.1), Vector3(-0.6, 0.1, -0.8), Vector3(-0.8, 0.0, 0.6), 0.0, 0.0, 0.0],
	[0.26, Vector3(0.14, 0.08, 0.05), Vector3(0.6, 0.3, -0.75), Vector3(-0.8, 0.0, -0.6), 0.0, 0.0, 0.0],
	[0.36, Vector3(0.19, 0.06, 0.12), Vector3(0.75, 0.6, -0.3), Vector3(-0.6, 0.8, 0.0), 0.0, 0.0, 0.0],
	[0.62, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
]
const OUT_CUTS := Vector2(0.1, 0.26)
const WIDE_CUTS := [
	[
		[0.045, Vector3(0.2, -0.16, 0.12), Vector3(0.85, -0.42, -0.3), Vector3(0.45, 0.0, 0.89), 0.0, 0.0, 0.0],
		[0.08, Vector3(0.0, 0.02, -0.1), Vector3(-0.05, 0.05, -1.0), Vector3(0.9, -0.42, 0.0), 0.0, 0.0, 0.0],
		[0.115, Vector3(-0.2, 0.17, -0.02), Vector3(-0.85, 0.42, -0.3), Vector3(0.55, 0.1, -0.8), 0.0, 0.0, 0.0],
		[0.17, Vector3(-0.26, 0.21, 0.03), Vector3(-0.8, 0.56, 0.15), Vector3(0.55, 0.65, -0.5), 0.0, 0.0, 0.0],
		[0.32, Vector3(-0.27, 0.21, 0.04), Vector3(-0.74, 0.65, 0.12), Vector3(0.6, 0.6, -0.5), 0.0, 0.0, 0.0],
		[0.9, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
	], [
		[0.045, Vector3(-0.26, 0.14, 0.02), Vector3(-0.92, 0.08, -0.35), Vector3(-0.35, 0.0, 0.92), 0.0, 0.0, 0.0],
		[0.08, Vector3(-0.02, 0.1, -0.12), Vector3(-0.05, 0.05, -1.0), Vector3(-1.0, 0.0, 0.0), 0.0, 0.0, 0.0],
		[0.115, Vector3(0.2, 0.1, 0.06), Vector3(0.92, 0.08, -0.35), Vector3(-0.35, 0.0, -0.92), 0.0, 0.0, 0.0],
		[0.17, Vector3(0.25, 0.08, 0.12), Vector3(0.95, 0.25, 0.1), Vector3(-0.1, 0.5, -0.85), 0.0, 0.0, 0.0],
		[0.32, Vector3(0.25, 0.06, 0.13), Vector3(0.93, 0.35, 0.05), Vector3(-0.2, 0.6, -0.75), 0.0, 0.0, 0.0],
		[0.9, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
	], [
		[0.045, Vector3(0.18, 0.38, 0.12), Vector3(0.5, 0.82, -0.25), Vector3(0.65, 0.0, 0.75), 0.0, 0.0, 0.0],
		[0.08, Vector3(0.0, 0.12, -0.12), Vector3(0.0, 0.1, -1.0), Vector3(0.7, 0.7, 0.0), 0.0, 0.0, 0.0],
		[0.115, Vector3(-0.22, -0.18, 0.02), Vector3(-0.72, -0.55, -0.42), Vector3(0.3, 0.5, -0.8), 0.0, 0.0, 0.0],
		[0.17, Vector3(-0.28, -0.22, 0.06), Vector3(-0.8, -0.55, 0.1), Vector3(-0.1, 0.4, -0.9), 0.0, 0.0, 0.0],
		[0.32, Vector3(-0.28, -0.22, 0.06), Vector3(-0.82, -0.5, 0.1), Vector3(-0.1, 0.4, -0.9), 0.0, 0.0, 0.0],
		[0.9, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
	],
]
const THEIR_CUTS := Vector2(0.045, 0.115)
## High above the head, for everybody to see, and down to the floor.
const ABOVE := [
	[0.14, Vector3(0.05, 0.42, 0.1), Vector3(-0.15, 0.85, 0.4), Vector3(0.0, -0.4, 0.9), 0.0, 0.0, 0.0],
	[0.28, Vector3(0.05, 0.5, 0.18), Vector3(-0.25, 0.62, 0.75), Vector3(0.0, -0.75, 0.65), 0.0, 0.0, 0.0],
	[1.0, Vector3(0.05, 0.51, 0.2), Vector3(-0.27, 0.58, 0.78), Vector3(0.0, -0.8, 0.6), 0.0, 0.0, 0.0],
	[1.4, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
]
const DOWN_TO_THE_FLOOR := [
	[0.045, Vector3(0.05, 0.42, -0.02), Vector3(0.08, 0.85, -0.5), Vector3(0.0, 0.5, 0.85), 0.0, 0.0, 0.0],
	[0.08, Vector3(0.0, 0.05, -0.14), Vector3(-0.05, 0.0, -1.0), Vector3(0.0, 1.0, 0.0), 0.0, 0.0, 0.0],
	[0.115, Vector3(-0.06, -0.26, -0.04), Vector3(-0.18, -0.74, -0.65), Vector3(0.0, 0.65, -0.75), 0.0, 0.0, 0.0],
	[0.18, Vector3(-0.07, -0.33, 0.0), Vector3(-0.12, -0.75, -0.65), Vector3(0.0, 0.65, -0.75), 0.0, 0.0, 0.0],
	[0.45, Vector3(-0.07, -0.33, 0.0), Vector3(-0.12, -0.7, -0.7), Vector3(0.0, 0.7, -0.7), 0.0, 0.0, 0.0],
	[1.0, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
]
## Around the hand beside the body, then up before the face and across it.
const SHOW_THEM := [
	[0.3, Vector3(0.24, 0.0, 0.05), Vector3(0.12, 0.6, -0.8), Vector3(0.05, 0.8, 0.6), 0.0, 0.0, 0.0],
	[0.4, Vector3(0.26, 0.02, 0.05), Vector3(0.12, 0.6, -0.8), Vector3(0.05, 0.8, 0.6), 0.2, 0.0, 0.0],
	[0.9, Vector3(0.26, 0.02, 0.05), Vector3(0.12, 0.6, -0.8), Vector3(0.05, 0.8, 0.6), 1.8, 0.0, 0.0],
	[1.05, Vector3(0.18, 0.05, 0.05), Vector3(0.05, 0.9, -0.4), Vector3(0.05, 0.4, 0.9), 2.0, 0.0, 0.0],
	[1.25, Vector3(-0.05, 0.05, 0.02), Vector3(0.0, 1.0, -0.08), Vector3(0.0, 0.08, 1.0), 2.0, 0.0, 0.0],
	[1.4, Vector3(-0.05, 0.05, 0.02), Vector3(0.0, 1.0, -0.08), Vector3(0.0, 0.08, 1.0), 2.0, 0.0, 0.0],
	[1.85, Vector3(-0.05, 0.06, 0.02), Vector3(0.0, 1.0, -0.08), Vector3(0.0, 0.08, 1.0), 2.0, 0.0, 0.0],
	[2.0, Vector3(-0.04, 0.07, 0.02), Vector3(-0.1, 1.0, -0.08), Vector3(0.0, 0.08, 1.0), 2.0, 0.0, 0.0],
	[2.3, Vector3(0.14, 0.2, -0.06), Vector3(-0.98, 0.08, -0.2), Vector3(0.0, 0.93, 0.36), 2.0, 0.0, 0.0],
	[2.45, Vector3(0.15, 0.21, -0.06), Vector3(-0.98, 0.08, -0.2), Vector3(0.0, 0.93, 0.36), 2.0, 0.0, 0.0],
	[3.2, Vector3(0.15, 0.2, -0.06), Vector3(-0.98, 0.1, -0.2), Vector3(0.0, 0.93, 0.36), 2.0, 0.0, 0.0],
	[3.35, Vector3(0.14, 0.18, -0.05), Vector3(-0.95, 0.15, -0.3), Vector3(0.0, 0.9, 0.45), 2.0, 0.0, 0.0],
	[3.8, READY[1], READY[2], READY[3], 2.0, 0.0, 0.0],
]
const SHOW_THEM_CUTS := Vector2(0.64, 0.9)

## When a cut is over and nothing else has come, the sword goes back.
const STAYS_OUT := 0.7
const PAUSE := 0.55

## When the sword is all the way in, in this move.
var _in_at := INF


func _init() -> void:
	combo_time = 1.3
	_points = [HandPose.with_blade(SHOWN)]


func draw() -> void:
	if is_own:
		_start(DRAW, DRAW_CUTS, true)
		_in_at = 0.6
	else:
		_start(OUT_OF_THE_SHEATH, OUT_CUTS, true)


func _attack(number: int) -> void:
	if is_own:
		_start(CUTS[number % CUTS.size()] + _moved(PUT_AWAY, Vector3.ZERO, STAYS_OUT), CUT_CUTS)
		_in_at = STAYS_OUT + 0.4
	else:
		_start(WIDE_CUTS[number % WIDE_CUTS.size()], THEIR_CUTS)


func wind_up() -> void:
	_start(WIND_UP + _moved(PUT_AWAY, Vector3.ZERO, 1.0) if is_own else ABOVE)
	_shines = GATHERS


func _strike() -> void:
	if is_own:
		_start(STRIKE + _moved(PUT_AWAY, Vector3.ZERO, PAUSE), STRIKE_CUTS)
		_in_at = PAUSE + 0.4
	else:
		_start(DOWN_TO_THE_FLOOR, THEIR_CUTS)


func show_off() -> void:
	if is_own:
		_start(SHOW, SHOW_CUTS)
		_in_at = 3.65
	else:
		_start(SHOW_THEM, SHOW_THEM_CUTS)
	_shines = SHINES


func step(delta: float) -> void:
	var was_out := _time < _in_at
	super(delta)
	if was_out and _time >= _in_at:
		sheathed.emit()


func _start(move: Array, cuts := Vector2.INF, from_scratch := false) -> void:
	super(move, cuts, from_scratch)
	_in_at = INF
