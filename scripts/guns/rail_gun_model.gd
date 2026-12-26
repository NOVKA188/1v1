extends WorkingModel
## A shot takes all light out of the barrel. It comes back from the grip to the muzzle,
## and once it is there, the next shot is ready.

## How far the rails spring apart, and how long the lit core is.
const APART := 0.014
const LENGTH := 0.58
## Once all the way around its middle, with its side to you.
const TRICK := [
	[0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0],
	[0.3, Vector3(-0.02, 0.2, -0.45), Vector3(0.0, 88.0, 0.0), 0.0, 1.0],
	[0.42, Vector3(-0.02, 0.21, -0.45), Vector3(0.0, 90.0, 0.0), 0.06, 1.0],
	[0.86, Vector3(-0.02, 0.21, -0.45), Vector3(0.0, 90.0, 0.0), 0.97, 1.0],
	[1.0, Vector3(-0.02, 0.2, -0.44), Vector3(0.0, 88.0, 0.0), 1.02, 1.0],
	[1.12, Vector3(-0.03, 0.19, -0.42), Vector3(0.0, 84.0, 0.0), 1.0, 0.8],
	[1.55, Vector3.ZERO, Vector3.ZERO, 1.0, 0.0],
]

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
	_pivot = Vector3(0.0, 0.02, -0.25)
	_trick.assign(TRICK.map(HandPose.with_gun))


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


## The turn pulls the rails apart.
func _perform(now: float, share: float) -> void:
	var gap := APART * _between(0.4, 0.6, 0.86, 0.94, now) * share
	_top.position.y = maxf(_top.position.y, _top_rest.y + gap)
	_bottom.position.y = minf(_bottom.position.y, _bottom_rest.y - gap)
