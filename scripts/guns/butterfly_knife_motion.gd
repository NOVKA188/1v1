class_name ButterflyKnifeMotion
extends BladeMotion
## The butterfly knife. It cuts from the right, then from the left, and then it stabs. Its
## handles fly around whenever there is time for it.
##
## What moves on its own is the blade around the pin of the handle in the hand, and the
## other handle around the pin of the blade. Open is 0. Closed, both are half a turn away,
## and they never go the other way. The last number tells how far the knife has slipped
## out of the fist onto its front, where you can see all of it.

## Its side, for a picture of it, with the handles spread out.
const SHOWN := [0.0, Vector3.ZERO, Vector3(-0.98, -0.2, 0.0), Vector3(-0.2, 0.98, 0.0), -0.06, -0.06, 0.0]

# --- Your own hand, seen from your eyes -----------------------------------

const REST := [0.0, Vector3(0.16, -0.139, -0.42), Vector3(-0.76, 0.24, -0.6), Vector3(0.0, -1.0, 0.0), 0.0, 0.0, 0.0]

const CUTS := [
	# Down from the right.
	[
		[0.025, Vector3(0.24, -0.05, -0.42), Vector3(0.45, 0.72, -0.53), Vector3(0.75, -0.65, -0.1), 0.0, 0.0, 0.0],
		[0.055, Vector3(0.06, -0.09, -0.48), Vector3(-0.15, 0.55, -0.82), Vector3(0.95, 0.3, 0.0), 0.0, 0.0, 0.0],
		[0.085, Vector3(-0.12, -0.13, -0.44), Vector3(-0.75, 0.22, -0.62), Vector3(0.4, 0.9, -0.1), 0.0, 0.0, 0.0],
		[0.13, Vector3(-0.17, -0.15, -0.4), Vector3(-0.92, 0.02, -0.39), Vector3(0.1, 0.99, -0.1), 0.0, 0.0, 0.0],
		[0.2, Vector3(-0.155, -0.145, -0.4), Vector3(-0.88, 0.1, -0.46), Vector3(0.1, 0.99, -0.1), 0.0, 0.0, 0.0],
	],
	# Back up from the left.
	[
		[0.025, Vector3(-0.15, -0.13, -0.42), Vector3(-0.8, 0.15, -0.58), Vector3(-0.15, -0.98, 0.0), 0.0, 0.0, 0.0],
		[0.055, Vector3(0.03, -0.1, -0.49), Vector3(0.05, 0.5, -0.86), Vector3(-0.95, -0.2, 0.0), 0.0, 0.0, 0.0],
		[0.085, Vector3(0.2, -0.08, -0.45), Vector3(0.7, 0.5, -0.51), Vector3(-0.55, 0.8, 0.0), 0.0, 0.0, 0.0],
		[0.13, Vector3(0.25, -0.07, -0.41), Vector3(0.86, 0.42, -0.3), Vector3(-0.4, 0.9, 0.0), 0.0, 0.0, 0.0],
		[0.2, Vector3(0.235, -0.075, -0.41), Vector3(0.82, 0.45, -0.36), Vector3(-0.4, 0.9, 0.0), 0.0, 0.0, 0.0],
	],
	# Straight ahead.
	[
		[0.025, Vector3(0.22, -0.17, -0.33), Vector3(-0.3, 0.35, -0.89), Vector3(0.9, 0.3, 0.0), 0.0, 0.0, 0.0],
		[0.055, Vector3(0.14, -0.13, -0.5), Vector3(-0.38, 0.42, -0.82), Vector3(0.6, 0.8, 0.1), 0.0, 0.0, 0.0],
		[0.085, Vector3(0.07, -0.1, -0.6), Vector3(-0.42, 0.45, -0.79), Vector3(0.4, 0.9, 0.2), 0.0, 0.0, 0.0],
		[0.13, Vector3(0.07, -0.1, -0.61), Vector3(-0.42, 0.45, -0.79), Vector3(0.3, 0.9, 0.3), 0.0, 0.0, 0.0],
		[0.2, Vector3(0.1, -0.12, -0.52), Vector3(-0.45, 0.45, -0.77), Vector3(0.3, 0.9, 0.3), 0.0, 0.0, 0.0],
	],
]
const CUT_TIMES := Vector2(0.025, 0.085)

const WIND_UP := [
	[0.06, Vector3(0.21, -0.1, -0.37), Vector3(-0.1, 0.85, -0.52), Vector3(0.9, 0.25, 0.1), -0.05, -0.2, 0.0],
	[0.13, Vector3(0.26, -0.07, -0.32), Vector3(-0.05, 0.8, -0.6), Vector3(0.95, 0.2, -0.1), 0.0, 0.0, 0.0],
	[0.9, Vector3(0.265, -0.065, -0.31), Vector3(-0.05, 0.8, -0.6), Vector3(0.95, 0.2, -0.1), 0.0, 0.0, 0.0],
	[1.2, REST[1], REST[2], REST[3], 0.0, 0.0, 0.0],
]
## Far ahead, turning like a screw.
const STRIKE := [
	[0.02, Vector3(0.23, -0.06, -0.41), Vector3(-0.1, 0.7, -0.71), Vector3(0.9, 0.3, 0.0), 0.0, 0.0, 0.0],
	[0.045, Vector3(0.13, -0.08, -0.6), Vector3(-0.35, 0.45, -0.82), Vector3(0.6, 0.8, 0.1), 0.0, 0.0, 0.0],
	[0.07, Vector3(0.05, -0.1, -0.68), Vector3(-0.48, 0.45, -0.75), Vector3(0.4, 0.9, 0.1), 0.0, 0.0, 0.0],
	[0.16, Vector3(0.05, -0.1, -0.69), Vector3(-0.48, 0.45, -0.75), Vector3(0.25, 0.9, 0.2), 0.0, 0.0, 0.0],
]
const STRIKE_TIMES := Vector2(0.02, 0.07)

# While it flips, its side is turned to you, and a move is written down the way you see it.
# After the time and the place of the pins come three directions, in degrees to the right
# of straight up: where the blade would point if it were open, where it does point, and the
# loose handle. Then follows how far it is rolled over, and how far it has slipped.

## How far ahead of your eyes that is, and what is up and what is right there.
const AHEAD := -0.42
const UP := Vector3(0.034, 0.968, -0.249)
const RIGHT := Vector3(0.995, -0.057, -0.086)

## Up from below, folded. The handle swings out over the right, the blade follows, and both
## meet the other handle. Then the hand turns over.
const DRAW := [
	[0.0, Vector2(0.09, -0.1), -25, 155, 515, 0, 1.0],
	[0.107, Vector2(0.097, -0.013), -5, 175, 535, 0, 1.0],
	[0.14, Vector2(0.13, 0.011), 19, 199, 547, 0, 1.0],
	[0.173, Vector2(0.141, 0.016), 30, 210, 533, 0, 1.0],
	[0.207, Vector2(0.146, 0.017), 34, 214, 504, 0, 1.0],
	[0.24, Vector2(0.15, 0.021), 37, 217, 462, 0, 1.0],
	[0.273, Vector2(0.156, 0.029), 36, 215, 425, 0, 1.0],
	[0.307, Vector2(0.15, 0.022), 36, 205, 405, 0, 1.0],
	[0.34, Vector2(0.159, 0.022), 41, 186, 388, 0, 1.0],
	[0.373, Vector2(0.164, 0.019), 43, 157, 363, 0, 1.0],
	[0.407, Vector2(0.159, 0.016), 43, 133, 334, 0, 1.0],
	[0.44, Vector2(0.156, 0.013), 42, 117, 309, 0, 1.0],
	[0.473, Vector2(0.152, 0.013), 38, 98, 281, 0, 1.0],
	[0.507, Vector2(0.128, 0.01), 23, 70, 250, 0, 1.0],
	[0.54, Vector2(0.087, -0.006), -3, 22, 203, 0, 1.0],
	[0.573, Vector2(0.062, -0.027), -25, -12, 169, 0, 1.0],
	[0.607, Vector2(0.052, -0.045), -36, -36, 144, -40, 0.8],
	[0.65, Vector2(0.053, -0.06), -48, -48, 132, -90, 0.4],
	[0.8],
]
## What is left to do after a cut: a flick with the loose handle.
const FLICK := [
	[0.1, Vector2(0.06, -0.07), 10, 45, 300, 0, 0.6],
	[0.17, Vector2(0.09, -0.05), 0, 25, 240, 0, 0.6],
	[0.23, Vector2(0.08, -0.06), -25, -20, 172, -20, 0.5],
	[0.28, Vector2(0.07, -0.07), -40, -40, 140, -80, 0.3],
	[0.42],
]
## The same after a heavy strike, with the whole knife.
const BIG_FLICK := [
	[0.08, Vector2(0.13, -0.03), 25, 30, 285, 0, 1.0],
	[0.14, Vector2(0.157, -0.018), 48, 52, 335, 0, 1.0],
	[0.2, Vector2(0.165, -0.022), 52, 100, 415, 0, 1.0],
	[0.26, Vector2(0.158, 0.0), 45, 137, 385, 0, 1.0],
	[0.31, Vector2(0.158, 0.01), 42, 122, 318, 0, 1.0],
	[0.35, Vector2(0.152, 0.013), 38, 98, 281, 0, 1.0],
	[0.385, Vector2(0.128, 0.01), 23, 70, 250, 0, 1.0],
	[0.42, Vector2(0.087, -0.006), -3, 22, 203, 0, 1.0],
	[0.455, Vector2(0.062, -0.027), -25, -12, 169, 0, 1.0],
	[0.49, Vector2(0.052, -0.045), -36, -36, 144, -40, 0.8],
	[0.535, Vector2(0.053, -0.06), -48, -48, 132, -90, 0.4],
	[0.69],
]
## Folded up and open again, once around flat over the hand, held up, and spread out like
## a fan for a while. In the end it folds up and snaps open.
const SHOW := [
	[0.09, Vector2(0.085, -0.043), -25, -25, 212, 0, 0.7],
	[0.127, Vector2(0.112, -0.018), 8, 8, 294, 0, 1.0],
	[0.16, Vector2(0.144, -0.001), 38, 77, 426, 0, 1.0],
	[0.193, Vector2(0.16, -0.005), 53, 154, 513, 0, 1.0],
	[0.227, Vector2(0.162, -0.005), 54, 172, 530, 0, 1.0],
	[0.26, Vector2(0.167, -0.008), 55, 174, 532, 0, 1.0],
	[0.293, Vector2(0.162, -0.005), 48, 171, 527, 0, 1.0],
	[0.327, Vector2(0.139, -0.003), 33, 160, 510, 0, 1.0],
	[0.36, Vector2(0.107, -0.008), 15, 122, 476, 0, 1.0],
	[0.393, Vector2(0.07, -0.026), -10, 60, 385, 0, 1.0],
	[0.427, Vector2(0.052, -0.038), -30, 34, 336, 0, 1.0],
	[0.46, Vector2(0.05, -0.046), -40, 11, 270, 0, 1.0],
	[0.493, Vector2(0.062, -0.043), -45, -13, 224, -30, 1.0],
	[0.527, Vector2(0.09, -0.038), -38, -36, 146, -90, 1.0],
	[0.6, Vector2(0.135, -0.04), 45, 47, 230, -110, 1.0],
	[0.66, Vector2(0.167, -0.038), 92, 94, 290, -60, 1.0],
	[0.7, Vector2(0.172, -0.039), 93, 95, 307, -20, 1.0],
	[0.733, Vector2(0.167, -0.035), 88, 90, 287, -10, 1.0],
	[0.767, Vector2(0.162, -0.033), 73, 74, 268, -10, 1.0],
	[0.8, Vector2(0.134, -0.035), 45, 45, 240, -20, 1.0],
	[0.833, Vector2(0.105, -0.048), 27, 27, 210, -60, 0.9],
	[0.867, Vector2(0.087, -0.068), 17, 17, 197, -80, 0.8],
	[0.9, Vector2(0.067, -0.085), 3, 3, 183, -85, 0.7],
	[0.95, Vector2(0.055, -0.093), -11, -11, 169, -85, 0.7],
	[1.05, Vector2(0.047, -0.092), -16, -16, 164, -85, 0.7],
	[1.1, Vector2(0.046, -0.073), -7, -7, 173, -70, 0.8],
	[1.133, Vector2(0.052, -0.063), 0, 0, 181, -45, 0.9],
	[1.167, Vector2(0.062, -0.048), 6, 6, 190, -25, 1.0],
	[1.2, Vector2(0.074, -0.043), 14, 14, 207, -10, 1.0],
	[1.233, Vector2(0.087, -0.03), 21, 22, 221, 0, 1.0],
	[1.267, Vector2(0.094, -0.028), 25, 28, 235, 0, 1.0],
	[1.3, Vector2(0.102, -0.028), 29, 31, 247, 0, 1.0],
	[1.34, Vector2(0.105, -0.028), 31, 33, 252, 0, 1.0],
	[1.4, Vector2(0.106, -0.028), 31, 34, 249, 0, 1.0],
	[2.1, Vector2(0.109, -0.026), 33, 36, 250, 0, 1.0],
	[2.75, Vector2(0.105, -0.029), 31, 34, 249, 0, 1.0],
	[2.79, Vector2(0.085, -0.045), 5, 10, 225, 0, 1.0],
	[2.83, Vector2(0.045, -0.066), -20, -14, 195, 0, 1.0],
	[2.87, Vector2(0.038, -0.07), -24, -20, 189, 0, 1.0],
	[2.91, Vector2(0.06, -0.045), -6, -4, 220, 0, 1.0],
	[2.95, Vector2(0.095, -0.025), 17, 18, 259, 0, 1.0],
	[2.983, Vector2(0.15, -0.018), 46, 47, 320, 0, 1.0],
	[3.02, Vector2(0.162, -0.018), 51, 53, 334, 0, 1.0],
	[3.053, Vector2(0.167, -0.021), 54, 62, 368, 0, 1.0],
	[3.087, Vector2(0.158, -0.027), 50, 96, 424, 0, 1.0],
	[3.13, Vector2(0.14, -0.034), 40, 128, 459, 0, 1.0],
	[3.18, Vector2(0.08, -0.06), -5, 118, 470, 0, 1.0],
	[3.23, Vector2(0.06, -0.075), -30, 80, 425, -10, 0.9],
	[3.28, Vector2(0.055, -0.075), -45, 5, 280, -30, 0.7],
	[3.32, Vector2(0.055, -0.07), -52, -45, 150, -70, 0.5],
	[3.35, Vector2(0.058, -0.068), -55, -55, 126, -100, 0.3],
	[3.5],
]
## When light runs along the blade.
const SHINES: Array[Vector2] = [Vector2(0.9, 1.15), Vector2(1.28, 1.6), Vector2(2.4, 2.72)]

# --- Everybody else's, seen from where a figure holds a gun ---------------

const READY := [0.0, Vector3(-0.03, 0.0, 0.07), Vector3(-0.3, 0.42, -0.86), Vector3(0.0, 0.9, 0.44), 0.0, 0.0, 0.0]
## What the handles do is the same, only further down and in front of them.
const IN_FRONT := Vector3(-0.12, 0.05, 0.5)
const THEIR_CUTS := [
	[
		[0.025, Vector3(0.12, 0.12, 0.05), Vector3(0.5, 0.5, -0.7), Vector3(0.8, 0.2, 0.5), 0.0, 0.0, 0.0],
		[0.055, Vector3(-0.05, 0.12, -0.1), Vector3(-0.1, 0.25, -0.96), Vector3(0.95, 0.1, 0.0), 0.0, 0.0, 0.0],
		[0.085, Vector3(-0.25, 0.04, -0.06), Vector3(-0.75, 0.0, -0.65), Vector3(0.6, 0.3, -0.7), 0.0, 0.0, 0.0],
		[0.13, Vector3(-0.3, 0.0, 0.0), Vector3(-0.93, -0.15, -0.3), Vector3(0.3, 0.4, -0.85), 0.0, 0.0, 0.0],
		[0.3, Vector3(-0.28, 0.0, 0.01), Vector3(-0.93, -0.15, -0.3), Vector3(0.3, 0.4, -0.85), 0.0, 0.0, 0.0],
		[0.6, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
	], [
		[0.025, Vector3(-0.26, 0.05, -0.02), Vector3(-0.8, 0.1, -0.55), Vector3(-0.5, 0.0, 0.85), 0.0, 0.0, 0.0],
		[0.055, Vector3(-0.1, 0.1, -0.12), Vector3(0.0, 0.2, -0.97), Vector3(-0.95, 0.0, 0.0), 0.0, 0.0, 0.0],
		[0.085, Vector3(0.08, 0.12, -0.06), Vector3(0.75, 0.2, -0.62), Vector3(-0.6, 0.0, -0.75), 0.0, 0.0, 0.0],
		[0.13, Vector3(0.13, 0.12, 0.02), Vector3(0.93, 0.2, -0.3), Vector3(-0.3, 0.0, -0.95), 0.0, 0.0, 0.0],
		[0.3, Vector3(0.11, 0.1, 0.03), Vector3(0.93, 0.2, -0.3), Vector3(-0.3, 0.0, -0.95), 0.0, 0.0, 0.0],
		[0.6, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
	], [
		[0.025, Vector3(0.06, 0.04, 0.1), Vector3(-0.1, 0.1, -0.99), Vector3(0.9, 0.3, 0.0), 0.0, 0.0, 0.0],
		[0.055, Vector3(0.0, 0.07, -0.03), Vector3(-0.1, 0.05, -0.99), Vector3(0.6, 0.8, 0.0), 0.0, 0.0, 0.0],
		[0.085, Vector3(-0.05, 0.1, -0.15), Vector3(-0.1, 0.02, -0.99), Vector3(-0.2, 0.97, 0.0), 0.0, 0.0, 0.0],
		[0.13, Vector3(-0.05, 0.1, -0.17), Vector3(-0.1, 0.02, -0.99), Vector3(-0.2, 0.97, 0.0), 0.0, 0.0, 0.0],
		[0.3, Vector3(-0.04, 0.05, 0.0), Vector3(-0.2, 0.2, -0.95), Vector3(-0.2, 0.97, 0.0), 0.0, 0.0, 0.0],
		[0.6, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
	],
]
## Back beside the ear, and out as far as the arm goes.
const THEIR_WIND_UP := [
	[0.1, Vector3(0.2, 0.22, 0.24), Vector3(-0.15, 0.1, -0.98), Vector3(0.7, 0.7, 0.0), 0.0, 0.0, 0.0],
	[0.9, Vector3(0.21, 0.23, 0.26), Vector3(-0.15, 0.1, -0.98), Vector3(0.7, 0.7, 0.0), 0.0, 0.0, 0.0],
	[1.2, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
]
const THEIR_STRIKE := [
	[0.02, Vector3(0.16, 0.2, 0.14), Vector3(-0.1, 0.05, -0.99), Vector3(0.6, 0.8, 0.0), 0.0, 0.0, 0.0],
	[0.045, Vector3(0.05, 0.16, 0.0), Vector3(-0.08, 0.0, -1.0), Vector3(0.5, 0.86, 0.0), 0.0, 0.0, 0.0],
	[0.07, Vector3(-0.05, 0.11, -0.13), Vector3(-0.05, -0.05, -1.0), Vector3(0.4, 0.9, 0.0), 0.0, 0.0, 0.0],
	[0.1, Vector3(-0.07, 0.1, -0.17), Vector3(-0.05, -0.05, -1.0), Vector3(0.4, 0.9, 0.0), 0.0, 0.0, 0.0],
	[0.15, Vector3(-0.07, 0.1, -0.17), Vector3(-0.05, -0.05, -1.0), Vector3(0.4, 0.9, 0.0), 0.0, 0.0, 0.0],
]


func _init() -> void:
	combo_time = 0.6
	_points = [HandPose.with_blade(SHOWN)]


func draw() -> void:
	_start(_flips(DRAW), Vector2.INF, true)


func _attack(number: int) -> void:
	var which := number % CUTS.size()
	if is_own:
		_start(CUTS[which] + _flips(FLICK, CUTS[which][-1][0]), CUT_TIMES)
	else:
		_start(THEIR_CUTS[which], CUT_TIMES)


func wind_up() -> void:
	_start(WIND_UP if is_own else THEIR_WIND_UP)


func _strike() -> void:
	var move := STRIKE if is_own else THEIR_STRIKE
	_start(move + _flips(BIG_FLICK, move[-1][0]), STRIKE_TIMES)


func show_off() -> void:
	_start(_flips(SHOW))
	_shines = SHINES


## Where the knife flies around, so many seconds later. It ends in the fist again.
func _flips(move: Array, later := 0.0) -> Array:
	var points := _moved(move.slice(0, -1).map(_seen), Vector3.ZERO if is_own else IN_FRONT, later)
	return points + [[move[-1][0] + later] + (REST if is_own else READY).slice(1)]


## A point that is written down the way you see it, in the form that all others have.
static func _seen(point: Array) -> Array:
	var open := deg_to_rad(point[2])
	var ahead := UP * cos(open) + RIGHT * sin(open)
	var side := (RIGHT * cos(open) - UP * sin(open)).rotated(ahead.normalized(), deg_to_rad(point[5]))
	var grip := ButterflyKnifeModel.HELD.lerp(ButterflyKnifeModel.SLIPPED, point[6]) * ButterflyKnifeModel.OWN_SIZE
	var hand := Vector3(point[1].x, point[1].y, AHEAD) - ahead * grip.y + side.cross(ahead) * grip.z
	return [point[0], hand, ahead, side, (point[2] - point[3]) / 360.0, (point[3] + 180.0 - point[4]) / 360.0, point[6]]
