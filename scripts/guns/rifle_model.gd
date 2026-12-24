extends WorkingModel
## The bolt jumps back with every shot. With a new magazine, the left hand pulls it.

const BOLT_WAY := 0.06

@onready var _magazine: Node3D = $Held/Magazine
@onready var _magazine_rest := _magazine.position
@onready var _bolt: Node3D = $Held/Bolt
@onready var _bolt_rest := _bolt.position


func _ready() -> void:
	super()
	_tilt = Vector3(16.0, 14.0, -34.0)


func _show(rested: float, filled: float, _loaded: int) -> void:
	_change(_magazine, _magazine_rest, -_magazine.basis.y, filled)
	var back := maxf(_between(-0.1, 0.2, 0.3, 0.9, rested), _between(0.76, 0.87, 0.92, 0.95, filled))
	_bolt.position = _bolt_rest + Vector3.BACK * BOLT_WAY * back
	if filled > 0.68 and filled < 0.93:
		_hold(_bolt.position + Vector3(-0.02, 0.0, 0.0))
