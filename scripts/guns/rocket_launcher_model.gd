extends WorkingModel
## The hatch on top opens after a shot and closes once the next can come. New rockets go
## in there, too.

const OPEN := 1.35
const ABOVE := Vector3(0.0, 0.13, 0.0)
## A jerk throws the rocket out of the hatch. It turns over in the air and falls back in.
const TRICK := [
	[0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0],
	[0.36, Vector3(-0.2, 0.0, -0.22), Vector3(6.0, 40.0, 12.0), 0.0, 0.0],
	[0.56, Vector3(-0.2, -0.05, -0.22), Vector3(2.0, 42.0, 12.0), 0.0, 0.0],
	[0.68, Vector3(-0.2, 0.06, -0.22), Vector3(8.0, 42.0, 10.0), 0.0, 0.0],
	[0.9, Vector3(-0.2, 0.01, -0.22), Vector3(6.0, 42.0, 10.0), 0.0, 0.0],
	[1.32, Vector3(-0.2, 0.02, -0.22), Vector3(6.0, 42.0, 10.0), 0.0, 0.0],
	[1.44, Vector3(-0.2, -0.04, -0.22), Vector3(4.0, 42.0, 10.0), 0.0, 0.0],
	[1.66, Vector3(-0.19, 0.01, -0.21), Vector3(8.0, 38.0, 6.0), 0.0, 0.0],
	[2.1, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0],
]
const FLIES := Vector2(0.64, 1.34)
const HIGH := 0.42

@onready var _hatch: Node3D = $Held/Hatch
@onready var _rocket: Node3D = $Held/Rocket
@onready var _rocket_rest := _rocket.position


func _ready() -> void:
	super()
	_tilt = Vector3(4.0, 16.0, 26.0)
	_trick.assign(TRICK.map(HandPose.with_gun))


func _show(rested: float, filled: float, _loaded: int) -> void:
	_hatch.rotation.x = OPEN * maxf(_between(-0.05, 0.18, 0.72, 0.97, rested), _tipped)
	_rocket.visible = filled < 1.0
	if not _rocket.visible:
		return
	# Around the left side of the tube, and down into it from above.
	var way := smoothstep(0.0, 0.6, filled)
	var aside := Vector3(-0.32, 0.12, 0.0)
	_rocket.position = POCKET.bezier_interpolate(POCKET + aside, _rocket_rest + ABOVE + aside, _rocket_rest + ABOVE, way)
	_rocket.position = _rocket.position.lerp(_rocket_rest, smoothstep(0.62, 0.82, filled))
	_hold(_rocket.position + Vector3(-0.045, 0.02, 0.03) if filled < 0.82
			else (_rocket_rest + ABOVE).lerp(POCKET, smoothstep(0.82, 1.0, filled)))


func _perform(now: float, share: float) -> void:
	_hatch.rotation.x = maxf(_hatch.rotation.x, OPEN * _between(0.3, 0.5, 1.5, 1.6, now) * share)
	_rocket.visible = now > 0.3 and now < 1.6
	var flown := clampf(inverse_lerp(FLIES.x, FLIES.y, now), 0.0, 1.0)
	_rocket.position = _rocket_rest + _held.basis.inverse() * Vector3.UP * 4.0 * HIGH * flown * (1.0 - flown) * share
	_rocket.rotation.x = -TAU * flown * share
