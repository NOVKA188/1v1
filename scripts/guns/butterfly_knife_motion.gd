class_name ButterflyKnifeMotion
extends BladeMotion
## The butterfly knife. It stabs quickly from a little right and a little left, and its
## handles fly around whenever there is time for it.
##
## What moves on its own is the blade around the pin of the handle in the hand, the other
## handle around the pin of the blade, and the whole knife around the fingers. Open is 0.
## Closed, blade and handle are half a turn away, and they never go the other way. The last
## number tells how far the handle has slipped out of the fist, up to the pins.

const CLOSED := -0.48

## Its side, for a picture of it.
const SHOWN := [0.0, Vector3.ZERO, Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), 0.0, 0.0, 0.0, 0.0]

# Your own hand, seen from your eyes.

const REST := [0.0, Vector3(0.16, -0.139, -0.42), Vector3(-0.76, 0.24, -0.6), Vector3(0.0, 1.0, 0.0), 0.0, 0.0, 0.0, 0.0]

const DRAW := [
	[0.0, Vector3(0.24, -0.34, -0.4), Vector3(0.1, 1.0, -0.1), Vector3(1.0, 0.0, 0.3), CLOSED, CLOSED, 0.0, 0.0],
	[0.12, Vector3(0.13, -0.15, -0.44), Vector3(0.1, 1.0, -0.15), Vector3(1.0, 0.0, 0.3), CLOSED, CLOSED, 0.0, 0.0],
	[0.28, Vector3(0.11, -0.11, -0.45), Vector3(0.15, 1.0, -0.2), Vector3(1.0, 0.0, 0.2), CLOSED, -0.1, 0.0, 0.0],
	[0.42, Vector3(0.11, -0.1, -0.45), Vector3(0.0, 1.0, -0.2), Vector3(1.0, 0.0, 0.1), -0.22, 0.0, 0.0, 0.0],
	[0.54, Vector3(0.12, -0.11, -0.45), Vector3(-0.2, 1.0, -0.25), Vector3(1.0, 0.1, 0.0), 0.0, 0.0, 0.0, 0.0],
	[0.78, REST[1], REST[2], REST[3], 0.0, 0.0, 0.0, 0.0],
]

const STABS := [
	[
		[0.045, Vector3(0.075, -0.1, -0.62), Vector3(-0.1, 0.12, -0.98), Vector3(0.0, 1.0, 0.0), 0.0, 0.0, 0.0, 0.0],
		[0.09, Vector3(0.07, -0.098, -0.63), Vector3(-0.1, 0.12, -0.98), Vector3(0.0, 1.0, 0.0), 0.0, 0.0, 0.0, 0.0],
		[0.21, Vector3(0.13, -0.14, -0.43), Vector3(-0.45, 0.22, -0.86), Vector3(0.0, 1.0, 0.0), 0.0, 0.0, 0.0, 0.0],
		[0.4, REST[1], REST[2], REST[3], 0.0, 0.0, 0.0, 0.0],
	], [
		[0.045, Vector3(-0.045, -0.1, -0.6), Vector3(0.14, 0.13, -0.98), Vector3(-0.7, 0.7, 0.0), 0.0, 0.0, 0.0, 0.0],
		[0.09, Vector3(-0.045, -0.098, -0.61), Vector3(0.14, 0.13, -0.98), Vector3(-0.7, 0.7, 0.0), 0.0, 0.0, 0.0, 0.0],
		[0.21, Vector3(0.05, -0.14, -0.43), Vector3(-0.1, 0.22, -0.95), Vector3(-0.2, 1.0, 0.0), 0.0, 0.0, 0.0, 0.0],
		[0.4, REST[1], REST[2], REST[3], 0.0, 0.0, 0.0, 0.0],
	],
]
const STAB_CUTS := Vector2(0.0, 0.05)

const WIND_UP := [
	[0.08, Vector3(0.2, -0.13, -0.3), Vector3(-0.35, 0.25, -0.9), Vector3(0.6, 0.8, 0.0), 0.0, 0.0, 0.0, 0.0],
	[0.8, Vector3(0.21, -0.13, -0.28), Vector3(-0.35, 0.25, -0.9), Vector3(0.6, 0.8, 0.0), 0.0, 0.0, 0.0, 0.0],
	[1.1, REST[1], REST[2], REST[3], 0.0, 0.0, 0.0, 0.0],
]
## Far ahead, with everything flying around on the way back.
const STRIKE := [
	[0.04, Vector3(0.01, -0.07, -0.78), Vector3(-0.03, 0.08, -1.0), Vector3(-0.6, 0.8, 0.0), 0.0, 0.0, 0.0, 0.0],
	[0.12, Vector3(0.0, -0.068, -0.8), Vector3(-0.03, 0.08, -1.0), Vector3(-0.6, 0.8, 0.0), 0.0, 0.0, 0.0, 0.0],
	[0.22, Vector3(0.06, -0.09, -0.55), Vector3(-0.1, 0.9, -0.4), Vector3(1.0, 0.1, 0.0), -0.12, -0.2, 0.0, 0.4],
	[0.34, Vector3(0.11, -0.11, -0.46), Vector3(0.0, 1.0, -0.2), Vector3(1.0, 0.0, 0.1), -0.3, -0.1, 0.0, 0.3],
	[0.46, Vector3(0.12, -0.12, -0.44), Vector3(-0.3, 0.9, -0.3), Vector3(1.0, 0.3, 0.0), 0.0, 0.0, 0.0, 0.0],
	[0.62, REST[1], REST[2], REST[3], 0.0, 0.0, 0.0, 0.0],
]
const STRIKE_CUTS := Vector2(0.0, 0.05)

## Around the fingers, spread out like a fan for a while, and back.
const SHOW := [
	[0.15, Vector3(0.12, -0.1, -0.45), Vector3(-0.1, 1.0, -0.2), Vector3(1.0, 0.1, 0.0), -0.05, -0.1, 0.0, 0.3],
	[0.4, Vector3(0.11, -0.05, -0.46), Vector3(0.1, 1.0, -0.15), Vector3(1.0, 0.0, 0.1), -0.3, -0.25, 0.4, 1.0],
	[0.65, Vector3(0.1, -0.02, -0.46), Vector3(0.3, 0.95, -0.1), Vector3(1.0, -0.2, 0.1), -0.1, -0.4, 0.85, 1.0],
	[0.9, Vector3(0.1, 0.02, -0.45), Vector3(0.38, 0.92, -0.05), Vector3(1.0, -0.4, 0.05), -0.04, -0.055, 1.0, 1.0],
	[2.2, Vector3(0.105, 0.025, -0.45), Vector3(0.4, 0.91, -0.05), Vector3(1.0, -0.4, 0.1), -0.04, -0.055, 1.0, 1.0],
	[2.45, Vector3(0.12, -0.04, -0.45), Vector3(0.0, 1.0, -0.2), Vector3(1.0, 0.0, 0.1), -0.3, -0.2, 0.7, 1.0],
	[2.7, Vector3(0.13, -0.09, -0.44), Vector3(-0.2, 1.0, -0.2), Vector3(1.0, 0.2, 0.0), -0.1, -0.1, 0.2, 0.6],
	[2.88, Vector3(0.14, -0.12, -0.43), Vector3(-0.5, 0.7, -0.4), Vector3(0.6, 0.7, 0.0), 0.0, 0.0, 0.0, 0.0],
	[3.05, REST[1], REST[2], REST[3], 0.0, 0.0, 0.0, 0.0],
]


func _init() -> void:
	combo_time = 0.6
	_points = [Pose.of(SHOWN)]


func draw() -> void:
	_start(DRAW, Vector2.INF, true)


func _attack(number: int) -> void:
	_start(STABS[number % STABS.size()], STAB_CUTS)


func wind_up() -> void:
	_start(WIND_UP)


func _strike() -> void:
	_start(STRIKE, STRIKE_CUTS)


func show_off() -> void:
	_start(SHOW)
