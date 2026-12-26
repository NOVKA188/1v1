extends WorkingModel
## The bolt jumps back with every shot. With a new magazine, the left hand pulls it.

const BOLT_WAY := 0.06
## Its left side with the magazine, which comes out for a look, and then its right side.
const TRICK := [
	[0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0],
	[0.3, Vector3(-0.1, 0.1, -0.08), Vector3(14.0, 56.0, -10.0), 0.0, 0.0],
	[0.86, Vector3(-0.09, 0.12, -0.08), Vector3(18.0, 62.0, -16.0), 0.0, 0.0],
	[0.93, Vector3(-0.09, 0.15, -0.08), Vector3(20.0, 62.0, -16.0), 0.0, 0.0],
	[1.06, Vector3(-0.1, 0.11, -0.08), Vector3(16.0, 52.0, -8.0), 0.0, 0.0],
	[1.4, Vector3(-0.24, 0.12, -0.12), Vector3(16.0, -48.0, 26.0), 0.0, 0.0],
	[1.85, Vector3(-0.23, 0.13, -0.12), Vector3(20.0, -56.0, 34.0), 0.0, 0.0],
	[2.3, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0],
]
## How far the magazine comes out.
const LOOK := 0.17

@onready var _magazine: Node3D = $Held/Magazine
@onready var _magazine_rest := _magazine.position
@onready var _bolt: Node3D = $Held/Bolt
@onready var _bolt_rest := _bolt.position


func _ready() -> void:
	super()
	_tilt = Vector3(16.0, 14.0, -34.0)
	_trick.assign(TRICK.map(HandPose.with_gun))


func _show(rested: float, filled: float, _loaded: int) -> void:
	_change(_magazine, _magazine_rest, -_magazine.basis.y, filled)
	var back := maxf(_between(-0.1, 0.2, 0.3, 0.9, rested), _between(0.76, 0.87, 0.92, 0.95, filled))
	_bolt.position = _bolt_rest + Vector3.BACK * BOLT_WAY * back
	if filled > 0.68 and filled < 0.93:
		_hold(_bolt.position + Vector3(-0.02, 0.0, 0.0))


func _perform(now: float, share: float) -> void:
	var out := _between(0.34, 0.52, 0.8, 0.9, now) * share
	_magazine.position = _magazine_rest - _magazine.basis.y * LOOK * out
	if share > 0.5 and now > 0.18 and now < 1.0:
		_hold(_magazine.position - _magazine.basis.y * 0.07)
	_bolt.position += Vector3.BACK * BOLT_WAY * _between(1.5, 1.62, 1.68, 1.72, now) * share
