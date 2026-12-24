extends WorkingModel
## The coils get hot from firing and cool down again. The ball on top is what it fires.

const HOT := Color("ffb14a")
## Heat from one shot, and how much of it goes away per second.
const HEAT := 0.13
const COOLING := 0.55

var _heat := 0.0
var _last_rested := 1.0

@onready var _tank: Node3D = $Held/Tank
@onready var _tank_rest := _tank.position
@onready var _coils: ShaderMaterial = $Held/CoilBack.material_override
@onready var _cold: Color = _coils.get_shader_parameter(&"color")


func _ready() -> void:
	super()
	_tilt = Vector3(-4.0, 14.0, 30.0)


func _show(rested: float, filled: float, _loaded: int) -> void:
	if rested < _last_rested:
		_heat += HEAT
	_last_rested = rested
	_heat = clampf(_heat - COOLING * _delta, 0.0, 1.0)
	_coils.set_shader_parameter(&"color", _cold.lerp(HOT, smoothstep(0.0, 0.9, _heat)))

	# The empty ball pops up and falls off to the left.
	var gone := inverse_lerp(0.08, 0.34, filled)
	_tank.visible = gone < 1.0 or filled > 0.36
	_tank.position = _tank_rest
	if gone > 0.0 and gone < 1.0:
		_tank.position += Vector3(-0.45 * gone, 0.45 * gone - 1.1 * gone * gone, 0.0)
	elif gone >= 1.0 and filled < 1.0:
		var above := _tank_rest + Vector3.UP * 0.1
		_tank.position = POCKET.bezier_interpolate(POCKET + Vector3(-0.2, 0.2, 0.0), above + Vector3(-0.3, 0.05, 0.0),
				above, smoothstep(0.34, 0.54, filled)).lerp(_tank_rest, smoothstep(0.55, 0.62, filled))
		if filled < 0.9:
			_hold(_tank.position + Vector3(-0.045, 0.03, 0.02))
