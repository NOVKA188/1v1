extends WorkingModel
## The left hand works the pump after every shot, and pushes the shells in from below.

const PUMP_WAY := 0.09

@onready var _pump: Node3D = $Held/Pump
@onready var _pump_rest := _pump.position
@onready var _shell: Node3D = $Held/Shell
@onready var _shell_rest := _shell.position


func _ready() -> void:
	super()
	_tilt = Vector3(24.0, 18.0, -62.0)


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
