extends WorkingModel
## The slide jumps back with every shot. After the last one it stays there, until a new
## magazine is in.

const SLIDE_WAY := 0.075
## A look into the chamber, and then it turns over in the air and lands in the hand again.
const TRICK := [
	[0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0],
	[0.26, Vector3(-0.13, 0.13, -0.02), Vector3(12.0, 50.0, -8.0), 0.0, 0.0],
	[0.66, Vector3(-0.12, 0.14, -0.02), Vector3(16.0, 54.0, -14.0), 0.0, 0.0],
	[0.9, Vector3(-0.17, 0.06, -0.14), Vector3(4.0, 40.0, 0.0), 0.0, 0.0],
	[1.02, Vector3(-0.17, 0.12, -0.14), Vector3(12.0, 40.0, 0.0), 0.0, 0.0],
	[1.15, Vector3(-0.17, 0.08, -0.14), Vector3(8.0, 40.0, 0.0), 0.25, 0.0],
	[1.41, Vector3(-0.17, 0.09, -0.14), Vector3(8.0, 40.0, 0.0), 0.75, 0.0],
	[1.54, Vector3(-0.17, 0.05, -0.14), Vector3(4.0, 40.0, 0.0), 1.0, 0.0],
	[1.7, Vector3(-0.15, 0.08, -0.12), Vector3(10.0, 34.0, 0.0), 1.0, 0.0],
	[2.1, Vector3.ZERO, Vector3.ZERO, 1.0, 0.0],
]
const FLIES := Vector2(1.0, 1.54)
const HIGH := 0.26

@onready var _magazine: Node3D = $Held/Magazine
@onready var _magazine_rest := _magazine.position
@onready var _slide: Node3D = $Held/Slide
@onready var _slide_rest := _slide.position
@onready var _hammer: Node3D = $Held/Hammer


func _ready() -> void:
	super()
	_tilt = Vector3(26.0, 12.0, -30.0)
	_pivot = Vector3(0.0, 0.04, -0.12)
	_trick.assign(TRICK.map(HandPose.with_gun))


func _show(rested: float, filled: float, loaded: int) -> void:
	_change(_magazine, _magazine_rest, -_magazine.basis.y, filled)
	var back := _between(-0.02, 0.05, 0.12, 0.42, rested)
	if filled < 1.0:
		back = 1.0 - smoothstep(0.9, 0.93, filled)
	elif loaded == 0 and rested > 0.05:
		back = 1.0
	_slide.position = _slide_rest + Vector3.BACK * SLIDE_WAY * back
	_hammer.rotation.x = 0.7 * back
	if filled > 0.7 and filled < 0.92:
		_hold(_slide.position + Vector3(-0.035, 0.0, 0.05))


func _perform(now: float, share: float) -> void:
	var back := 0.6 * _between(0.34, 0.46, 0.6, 0.64, now) * share
	_slide.position += Vector3.BACK * SLIDE_WAY * back
	_hammer.rotation.x += 0.7 * back
	if share > 0.5 and now > 0.18 and now < 0.62:
		_hold(_slide.position + Vector3(-0.045, -0.015, -0.16))
	var flown := clampf(inverse_lerp(FLIES.x, FLIES.y, now), 0.0, 1.0)
	_held.position += Vector3.UP * 4.0 * HIGH * flown * (1.0 - flown) * share
