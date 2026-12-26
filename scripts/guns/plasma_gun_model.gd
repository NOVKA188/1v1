extends WorkingModel
## The coils get hot from firing and cool down again. The ball on top is what it fires.

const HOT := Color("ffb14a")
## Heat from one shot, and how much of it goes away per second.
const HEAT := 0.13
const COOLING := 0.55
## The ball gets up and runs around the coils, which it heats, and back to its place.
const TRICK := [
	[0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0],
	[0.36, Vector3(-0.1, 0.12, -0.16), Vector3(10.0, 58.0, 0.0), 0.0, 0.0],
	[1.2, Vector3(-0.09, 0.14, -0.16), Vector3(14.0, 62.0, 4.0), 0.0, 0.0],
	[1.95, Vector3(-0.1, 0.12, -0.16), Vector3(10.0, 56.0, 0.0), 0.0, 0.0],
	[2.4, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0],
]
const RUNS := Vector2(0.4, 1.9)
const TIMES_AROUND := 4.0
const FROM_BARREL := 0.13
const FURTHEST := -0.42

var _heat := 0.0
var _last_rested := 1.0

@onready var _tank: Node3D = $Held/Tank
@onready var _tank_rest := _tank.position
@onready var _coils: ShaderMaterial = $Held/CoilBack.material_override
@onready var _cold: Color = _coils.get_shader_parameter(&"color")


func _ready() -> void:
	super()
	_tilt = Vector3(-4.0, 14.0, 30.0)
	_trick.assign(TRICK.map(HandPose.with_gun))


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


func _perform(now: float, share: float) -> void:
	var run := clampf(inverse_lerp(RUNS.x, RUNS.y, now), 0.0, 1.0)
	if run <= 0.0 or run >= 1.0:
		return
	var away := _between(0.0, 0.16, 0.84, 1.0, run)
	var around := Vector3.UP.rotated(Vector3.FORWARD, TAU * TIMES_AROUND * smoothstep(0.0, 1.0, run)) * FROM_BARREL
	var along := Vector3(0.0, 0.0, FURTHEST * sin(PI * run))
	_tank.position = _tank_rest.lerp(around + along, away * share)
	_coils.set_shader_parameter(&"color", _cold.lerp(HOT, maxf(smoothstep(0.0, 0.9, _heat), away * share)))
