class_name ButterflyKnifeMotion
extends BladeMotion
## The butterfly knife. It stabs quickly from a little right and a little left, and its
## handles fly around whenever there is time for it.
##
## What moves on its own is the blade around the pin of the handle in the hand, and the
## other handle around the pin of the blade. Open is 0. Closed, both are half a turn away,
## and they never go the other way. The last number tells how far the handle has slipped
## out of the fist, up to the pins.

const CLOSED := -0.48

## Its side, for a picture of it, with the handles spread out.
const SHOWN := [0.0, Vector3.ZERO, Vector3(-0.98, -0.2, 0.0), Vector3(-0.2, 0.98, 0.0), -0.06, -0.06, 0.0]

# Your own hand, seen from your eyes.

const REST := [0.0, Vector3(0.16, -0.139, -0.42), Vector3(-0.76, 0.24, -0.6), Vector3(0.0, 1.0, 0.0), 0.0, 0.0, 0.0]

## Up from below, and first the handle and then the blade swing out over the top.
const DRAW := [
	[0.0, Vector3(0.203, -0.341, -0.45), Vector3(-0.253, 0.944, -0.211), Vector3(0.954, 0.256, -0.159), CLOSED, CLOSED, 0.0],
	[0.12, Vector3(0.103, -0.165, -0.447), Vector3(0.034, 0.969, -0.246), Vector3(0.995, -0.035, -0.091), CLOSED, CLOSED, 0.0],
	[0.2, Vector3(0.089, -0.118, -0.446), Vector3(0.135, 0.958, -0.253), Vector3(0.988, -0.139, -0.064), CLOSED, -0.333, 0.0],
	[0.29, Vector3(0.082, -0.102, -0.446), Vector3(0.25, 0.933, -0.258), Vector3(0.965, -0.259, -0.032), -0.46, -0.036, 0.0],
	[0.37, Vector3(0.082, -0.096, -0.445), Vector3(0.298, 0.918, -0.259), Vector3(0.951, -0.309, -0.018), -0.3, -0.056, 0.0],
	[0.45, Vector3(0.086, -0.102, -0.446), Vector3(0.25, 0.933, -0.258), Vector3(0.965, -0.259, -0.032), -0.167, 0.0, 0.0],
	[0.54, Vector3(0.11, -0.124, -0.448), Vector3(-0.085, 0.969, -0.234), Vector3(0.989, 0.087, -0.121), 0.0, 0.0, 0.0],
	[0.76, REST[1], REST[2], REST[3], 0.0, 0.0, 0.0],
]

const STABS := [
	[
		[0.02, Vector3(0.211, -0.126, -0.357), Vector3(0.354, 0.287, -0.89), Vector3(0.494, 0.75, 0.439), 0.0, 0.0, 0.0],
		[0.035, Vector3(0.187, -0.129, -0.491), Vector3(-0.087, 0.48, -0.873), Vector3(0.667, 0.679, 0.307), 0.0, 0.0, 0.0],
		[0.05, Vector3(0.11, -0.118, -0.635), Vector3(-0.573, 0.517, -0.635), Vector3(0.642, 0.766, 0.045), 0.0, 0.0, 0.0],
		[0.09, Vector3(0.108, -0.118, -0.653), Vector3(-0.593, 0.535, -0.602), Vector3(0.644, 0.764, 0.043), 0.0, 0.0, 0.0],
		[0.21, Vector3(0.135, -0.139, -0.47), Vector3(-0.66, 0.34, -0.66), Vector3(0.2, 0.97, 0.1), 0.0, 0.0, 0.0],
		[0.4, REST[1], REST[2], REST[3], 0.0, 0.0, 0.0],
	], [
		[0.02, Vector3(-0.176, -0.141, -0.362), Vector3(-0.422, 0.261, -0.868), Vector3(-0.457, 0.766, 0.452), 0.0, 0.0, 0.0],
		[0.035, Vector3(-0.152, -0.138, -0.488), Vector3(-0.015, 0.458, -0.889), Vector3(-0.641, 0.678, 0.36), 0.0, 0.0, 0.0],
		[0.05, Vector3(-0.086, -0.121, -0.619), Vector3(0.466, 0.53, -0.708), Vector3(-0.674, 0.731, 0.103), 0.0, 0.0, 0.0],
		[0.09, Vector3(-0.083, -0.121, -0.634), Vector3(0.483, 0.547, -0.684), Vector3(-0.679, 0.727, 0.102), 0.0, 0.0, 0.0],
		[0.21, Vector3(0.05, -0.139, -0.47), Vector3(-0.2, 0.42, -0.88), Vector3(-0.2, 0.97, 0.2), 0.0, 0.0, 0.0],
		[0.4, REST[1], REST[2], REST[3], 0.0, 0.0, 0.0],
	],
]
const STAB_CUTS := Vector2(0.02, 0.05)

const WIND_UP := [
	[0.08, Vector3(0.22, -0.13, -0.33), Vector3(-0.42, 0.3, -0.86), Vector3(0.6, 0.8, 0.0), 0.0, 0.0, 0.0],
	[0.8, Vector3(0.23, -0.13, -0.31), Vector3(-0.42, 0.3, -0.86), Vector3(0.6, 0.8, 0.0), 0.0, 0.0, 0.0],
	[1.1, REST[1], REST[2], REST[3], 0.0, 0.0, 0.0],
]
## Far ahead, with everything flying around on the way back.
const STRIKE := [
	[0.02, Vector3(0.194, -0.13, -0.35), Vector3(0.341, 0.186, -0.922), Vector3(0.274, 0.918, 0.287), 0.0, 0.0, 0.0],
	[0.04, Vector3(0.178, -0.118, -0.603), Vector3(-0.032, 0.306, -0.951), Vector3(0.386, 0.882, 0.271), 0.0, 0.0, 0.0],
	[0.06, Vector3(0.094, -0.081, -0.833), Vector3(-0.428, 0.379, -0.82), Vector3(0.456, 0.874, 0.166), 0.0, 0.0, 0.0],
	[0.14, Vector3(0.095, -0.078, -0.844), Vector3(-0.442, 0.375, -0.815), Vector3(0.454, 0.877, 0.157), 0.0, 0.0, 0.0],
	[0.26, Vector3(0.1, -0.113, -0.645), Vector3(-0.253, 0.944, -0.211), Vector3(0.954, 0.256, -0.159), -0.028, -0.167, 0.2],
	[0.36, Vector3(0.11, -0.088, -0.499), Vector3(0.33, 0.907, -0.26), Vector3(0.94, -0.342, -0.008), -0.139, -0.333, 0.2],
	[0.46, Vector3(0.122, -0.137, -0.448), Vector3(-0.085, 0.969, -0.234), Vector3(0.989, 0.087, -0.121), -0.056, -0.111, 0.0],
	[0.6, REST[1], REST[2], REST[3], 0.0, 0.0, 0.0],
]
const STRIKE_CUTS := Vector2(0.02, 0.06)

## Closed and open again, once around the fingers, spread out like a fan for a while, and
## back.
const SHOW := [
	[0.1, Vector3(0.152, -0.102, -0.458), Vector3(-0.638, 0.76, -0.126), Vector3(0.745, 0.625, -0.231), -0.042, -0.167, 0.0],
	[0.17, Vector3(0.107, -0.079, -0.446), Vector3(0.25, 0.933, -0.258), Vector3(0.965, -0.259, -0.032), 0.0, -0.25, 0.0],
	[0.24, Vector3(0.111, -0.02, -0.448), Vector3(0.722, 0.65, -0.235), Vector3(0.664, -0.738, 0.118), -0.089, -0.417, 0.0],
	[0.31, Vector3(0.114, -0.007, -0.451), Vector3(0.865, 0.46, -0.201), Vector3(0.463, -0.87, 0.171), -0.272, -0.481, 0.0],
	[0.42, Vector3(0.123, -0.031, -0.446), Vector3(0.596, 0.763, -0.25), Vector3(0.786, -0.614, 0.075), -0.333, -0.486, 0.0],
	[0.5, Vector3(0.093, -0.068, -0.446), Vector3(0.135, 0.958, -0.253), Vector3(0.988, -0.139, -0.064), -0.311, -0.444, 0.0],
	[0.57, Vector3(0.093, -0.096, -0.451), Vector3(-0.335, 0.921, -0.197), Vector3(0.925, 0.337, -0.177), -0.153, -0.375, 0.0],
	[0.64, Vector3(0.098, -0.106, -0.457), Vector3(-0.61, 0.781, -0.134), Vector3(0.768, 0.6, -0.227), -0.119, -0.194, 0.0],
	[0.72, Vector3(0.113, -0.083, -0.463), Vector3(-0.567, 0.81, -0.146), Vector3(0.799, 0.56, -0.22), 0.0, 0.0, 0.3],
	[0.82, Vector3(0.144, -0.078, -0.453), Vector3(0.975, 0.172, -0.14), Vector3(0.169, -0.96, 0.223), 0.0, 0.0, 1.0],
	[0.9, Vector3(0.148, -0.077, -0.453), Vector3(0.995, -0.035, -0.091), Vector3(-0.034, -0.969, 0.246), 0.0, 0.0, 1.0],
	[1.02, Vector3(0.133, -0.077, -0.454), Vector3(0.483, 0.837, -0.258), Vector3(0.865, -0.5, 0.038), 0.0, 0.0, 0.6],
	[1.12, Vector3(0.101, -0.101, -0.459), Vector3(0.034, 0.969, -0.246), Vector3(0.995, -0.035, -0.091), 0.0, 0.0, 0.6],
	[1.26, Vector3(0.135, -0.046, -0.453), Vector3(0.33, 0.907, -0.26), Vector3(0.94, -0.342, -0.008), -0.022, -0.047, 1.0],
	[1.4, Vector3(0.145, -0.036, -0.442), Vector3(0.393, 0.882, -0.26), Vector3(0.913, -0.407, 0.01), -0.033, -0.056, 1.0],
	[2.6, Vector3(0.148, -0.032, -0.442), Vector3(0.377, 0.889, -0.26), Vector3(0.92, -0.391, 0.006), -0.033, -0.058, 1.0],
	[2.74, Vector3(0.145, -0.036, -0.447), Vector3(0.346, 0.901, -0.26), Vector3(0.934, -0.358, -0.004), -0.031, -0.056, 1.0],
	[2.88, Vector3(0.053, -0.124, -0.453), Vector3(-0.493, 0.854, -0.164), Vector3(0.847, 0.489, -0.207), -0.014, -0.092, 0.4],
	[2.98, Vector3(0.088, -0.074, -0.449), Vector3(0.298, 0.918, -0.259), Vector3(0.951, -0.309, -0.018), 0.0, -0.194, 0.2],
	[3.08, Vector3(0.135, -0.021, -0.451), Vector3(0.819, 0.532, -0.215), Vector3(0.538, -0.829, 0.153), 0.0, -0.356, 0.2],
	[3.18, Vector3(0.115, -0.083, -0.449), Vector3(0.596, 0.763, -0.25), Vector3(0.786, -0.614, 0.075), -0.267, -0.419, 0.2],
	[3.3, Vector3(0.155, -0.114, -0.463), Vector3(-0.965, 0.259, 0.032), Vector3(0.25, 0.933, -0.258), CLOSED, CLOSED, 0.0],
	[3.44, Vector3(0.158, -0.13, -0.44), Vector3(-0.85, 0.27, -0.3), Vector3(0.12, 0.97, -0.1), -0.1, -0.14, 0.0],
	[3.58, REST[1], REST[2], REST[3], 0.0, 0.0, 0.0],
]
## When light runs along the blade.
const SHINES: Array[Vector2] = [Vector2(1.3, 1.6), Vector2(2.2, 2.5)]

# Everybody else's, seen from where a figure holds a gun.

const READY := [0.0, Vector3(-0.03, 0.0, 0.07), Vector3(-0.3, 0.42, -0.86), Vector3(0.0, 0.9, 0.44), 0.0, 0.0, 0.0]
## What the handles do is the same, only further down and in front of them.
const IN_FRONT := Vector3(-0.12, 0.05, 0.5)
const THEIR_STABS := [
	[
		[0.03, Vector3(0.06, 0.04, 0.1), Vector3(-0.1, 0.1, -0.99), Vector3(0.6, 0.8, 0.0), 0.0, 0.0, 0.0],
		[0.045, Vector3(0.0, 0.07, -0.03), Vector3(-0.1, 0.05, -0.99), Vector3(0.6, 0.8, 0.0), 0.0, 0.0, 0.0],
		[0.06, Vector3(-0.05, 0.1, -0.14), Vector3(-0.1, 0.02, -0.99), Vector3(0.6, 0.8, 0.0), 0.0, 0.0, 0.0],
		[0.1, Vector3(-0.05, 0.1, -0.16), Vector3(-0.1, 0.02, -0.99), Vector3(0.6, 0.8, 0.0), 0.0, 0.0, 0.0],
		[0.4, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
	], [
		[0.03, Vector3(-0.17, 0.03, 0.08), Vector3(0.15, 0.1, -0.98), Vector3(-0.8, 0.6, 0.0), 0.0, 0.0, 0.0],
		[0.045, Vector3(-0.19, 0.06, -0.03), Vector3(0.15, 0.05, -0.98), Vector3(-0.8, 0.6, 0.0), 0.0, 0.0, 0.0],
		[0.06, Vector3(-0.2, 0.09, -0.12), Vector3(0.15, 0.02, -0.98), Vector3(-0.8, 0.6, 0.0), 0.0, 0.0, 0.0],
		[0.1, Vector3(-0.2, 0.09, -0.14), Vector3(0.15, 0.02, -0.98), Vector3(-0.8, 0.6, 0.0), 0.0, 0.0, 0.0],
		[0.4, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
	],
]
const THEIR_CUTS := Vector2(0.03, 0.06)
## Back beside the ear, and out as far as the arm goes.
const THEIR_WIND_UP := [
	[0.08, Vector3(0.2, 0.22, 0.24), Vector3(-0.15, 0.1, -0.98), Vector3(0.7, 0.7, 0.0), 0.0, 0.0, 0.0],
	[0.8, Vector3(0.21, 0.23, 0.26), Vector3(-0.15, 0.1, -0.98), Vector3(0.7, 0.7, 0.0), 0.0, 0.0, 0.0],
	[1.1, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
]
const THEIR_STRIKE := [
	[0.03, Vector3(0.16, 0.2, 0.14), Vector3(-0.1, 0.05, -0.99), Vector3(0.6, 0.8, 0.0), 0.0, 0.0, 0.0],
	[0.045, Vector3(0.05, 0.16, 0.0), Vector3(-0.08, 0.0, -1.0), Vector3(0.5, 0.86, 0.0), 0.0, 0.0, 0.0],
	[0.06, Vector3(-0.05, 0.11, -0.13), Vector3(-0.05, -0.05, -1.0), Vector3(0.4, 0.9, 0.0), 0.0, 0.0, 0.0],
	[0.09, Vector3(-0.07, 0.1, -0.17), Vector3(-0.05, -0.05, -1.0), Vector3(0.4, 0.9, 0.0), 0.0, 0.0, 0.0],
	[0.16, Vector3(-0.07, 0.1, -0.17), Vector3(-0.05, -0.05, -1.0), Vector3(0.4, 0.9, 0.0), 0.0, 0.0, 0.0],
	[0.3, Vector3(-0.05, 0.05, -0.03), Vector3(-0.1, 0.9, -0.4), Vector3(0.95, 0.2, 0.0), -0.139, -0.333, 0.2],
	[0.44, Vector3(-0.04, 0.02, 0.04), Vector3(-0.2, 0.8, -0.55), Vector3(0.8, 0.5, 0.2), -0.056, -0.111, 0.0],
	[0.6, READY[1], READY[2], READY[3], 0.0, 0.0, 0.0],
]


func _init() -> void:
	combo_time = 0.6
	_points = [Pose.of(SHOWN)]


func draw() -> void:
	_start(DRAW if is_own else _before_them(DRAW), Vector2.INF, true)


func _attack(number: int) -> void:
	if is_own:
		_start(STABS[number % STABS.size()], STAB_CUTS)
	else:
		_start(THEIR_STABS[number % THEIR_STABS.size()], THEIR_CUTS)


func wind_up() -> void:
	_start(WIND_UP if is_own else THEIR_WIND_UP)


func _strike() -> void:
	if is_own:
		_start(STRIKE, STRIKE_CUTS)
	else:
		_start(THEIR_STRIKE, THEIR_CUTS)


func show_off() -> void:
	_start(SHOW if is_own else _before_them(SHOW))
	_shines = SHINES


## The same in the hand of a figure, which ends where that holds the knife.
static func _before_them(move: Array) -> Array:
	return _moved(move.slice(0, -1), IN_FRONT) + [[move[-1][0]] + READY.slice(1)]
