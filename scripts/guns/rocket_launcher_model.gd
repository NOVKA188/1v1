extends WorkingModel
## The hatch on top opens after a shot and closes once the next can come. New rockets go
## in there, too.

const OPEN := 1.35
const ABOVE := Vector3(0.0, 0.13, 0.0)

@onready var _hatch: Node3D = $Held/Hatch
@onready var _rocket: Node3D = $Held/Rocket
@onready var _rocket_rest := _rocket.position


func _ready() -> void:
	super()
	_tilt = Vector3(4.0, 16.0, 26.0)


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
