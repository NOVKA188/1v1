class_name KarambitMotion
extends BladeMotion
## The karambit goes from side to side, and spins around the finger in its ring.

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

## The seconds in which the blade leaves a trail. A strike has already wound up.
const SLASH_CUTS := Vector2(0.03, 0.15)
const STRIKE_CUTS := Vector2(0.0, 0.15)
const TWIRL_CUTS := Vector2(0.14, 1.12)


func _init() -> void:
	_points = [HandPose.with_blade(SHOWN)]


func draw() -> void:
	_start(DRAW, Vector2.INF, true)


func _attack(number: int) -> void:
	_start(BACKHAND if number % 2 else SLASH, SLASH_CUTS)


func wind_up() -> void:
	_start(WIND_UP)


func _strike() -> void:
	_start(STRIKE, STRIKE_CUTS)


func show_off() -> void:
	_start(TWIRL, TWIRL_CUTS)
