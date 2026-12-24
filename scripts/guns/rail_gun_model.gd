extends WorkingModel
## A shot takes all light out of the barrel. It comes back from the grip to the muzzle,
## and once it is there, the next shot is ready.

## How far the rails spring apart, and how long the lit core is.
const APART := 0.014
const LENGTH := 0.58

@onready var _cell: Node3D = $Held/Cell
@onready var _cell_rest := _cell.position
@onready var _core: Node3D = $Held/Core
@onready var _core_rest := _core.position
@onready var _top: Node3D = $Held/RailTop
@onready var _top_rest := _top.position
@onready var _bottom: Node3D = $Held/RailBottom
@onready var _bottom_rest := _bottom.position
@onready var _lights: Array[Node3D] = [$Held/Light1, $Held/Light2, $Held/Light3]


func _ready() -> void:
	super()
	_tilt = Vector3(12.0, 12.0, -38.0)


func _show(rested: float, filled: float, loaded: int) -> void:
	_change(_cell, _cell_rest, Vector3.DOWN, filled)
	var lit := minf(rested, smoothstep(0.66, 1.0, filled))
	_core.visible = lit > 0.01
	_core.scale.z = maxf(lit, 0.01)
	_core.position = _core_rest + Vector3.BACK * LENGTH * 0.5 * (1.0 - lit)
	var gap := Vector3.UP * APART * (1.0 - smoothstep(0.75, 1.0, lit))
	_top.position = _top_rest + gap
	_bottom.position = _bottom_rest - gap
	for i in _lights.size():
		_lights[i].visible = loaded > i
