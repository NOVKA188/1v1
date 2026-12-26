extends WorkingModel
## The left hand works the pump after every shot, and pushes the shells in from below.

const PUMP_WAY := 0.09
## Pumped with the muzzle up, and then its other side.
const TRICK := [
	[0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0],
	[0.32, Vector3(-0.1, 0.02, -0.2), Vector3(42.0, 74.0, 0.0), 0.0, 0.0],
	[0.5, Vector3(-0.1, 0.0, -0.2), Vector3(44.0, 76.0, 0.0), 0.0, 0.0],
	[0.6, Vector3(-0.1, 0.08, -0.2), Vector3(50.0, 76.0, 0.0), 0.0, 0.0],
	[0.74, Vector3(-0.1, -0.01, -0.2), Vector3(42.0, 74.0, 0.0), 0.0, 0.0],
	[0.95, Vector3(-0.12, 0.03, -0.18), Vector3(38.0, 54.0, 2.0), 0.0, 0.0],
	[1.25, Vector3(-0.22, 0.09, -0.14), Vector3(26.0, -40.0, 24.0), 0.0, 0.0],
	[1.6, Vector3(-0.21, 0.1, -0.14), Vector3(28.0, -46.0, 30.0), 0.0, 0.0],
	[2.0, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0],
]

@onready var _pump: Node3D = $Held/Pump
@onready var _pump_rest := _pump.position
@onready var _shell: Node3D = $Held/Shell
@onready var _shell_rest := _shell.position


func _ready() -> void:
	super()
	_tilt = Vector3(24.0, 18.0, -62.0)
	_trick.assign(TRICK.map(HandPose.with_gun))


func _show(rested: float, filled: float, _loaded: int) -> void:
	_pump.position = _pump_rest + Vector3.BACK * PUMP_WAY * _between(0.3, 0.42, 0.48, 0.6, rested)
	if rested > 0.1 and rested < 0.68:
		_hold(_pump.position + Vector3(-0.02, -0.03, 0.0))

	_shell.visible = filled < 0.86
	if _shell.visible:
		var port := Vector3(0.0, -0.03, -0.03)
		var at := POCKET.lerp(port, smoothstep(0.0, 0.5, filled))
		_shell.position = at.lerp(_shell_rest, smoothstep(0.54, 0.8, filled))
	if filled < 1.0:
		_hold(_shell.position + Vector3(-0.01, -0.035, 0.03) if _shell.visible
				else (_shell_rest + Vector3(-0.01, -0.035, 0.03)).lerp(POCKET, smoothstep(0.86, 1.0, filled)))


func _perform(now: float, share: float) -> void:
	_pump.position += Vector3.BACK * PUMP_WAY * _between(0.5, 0.6, 0.64, 0.74, now) * share
	if share > 0.5 and now > 0.12 and now < 0.9:
		_hold(_pump.position + Vector3(-0.02, -0.03, 0.0))
