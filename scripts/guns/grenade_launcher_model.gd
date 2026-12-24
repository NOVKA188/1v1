extends WorkingModel
## The drum turns on by one chamber after every shot. It swings out to the side for new
## grenades.

const ASIDE := Vector3(-0.125, 0.01, 0.0)
const CHAMBER := Vector3(-0.0431, 0.0431, 0.075)
## How quickly the drum turns, per second.
const TURN_PACE := 16.0

var _turns := 0
var _angle := 0.0
var _last_rested := 1.0
var _last_loaded := 0

@onready var _drum: Node3D = $Held/Drum
@onready var _drum_rest := _drum.position
@onready var _grenade: Node3D = $Held/Grenade
@onready var _shots: Array[Node3D] = [$Held/Drum/Shot1, $Held/Drum/Shot2, $Held/Drum/Shot3, $Held/Drum/Shot4]


func _ready() -> void:
	super()
	_tilt = Vector3(10.0, 14.0, 12.0)


func _show(rested: float, filled: float, loaded: int) -> void:
	if (_last_rested < 0.2 and rested >= 0.2) or loaded > _last_loaded:
		_turns += 1
	_last_rested = rested
	_last_loaded = loaded
	_angle = lerpf(_angle, _turns * PI * 0.5, 1.0 - exp(-TURN_PACE * _delta))
	_drum.rotation.z = _angle
	_drum.position = _drum_rest + ASIDE * _tipped
	for i in _shots.size():
		# The one that goes in next comes to where the hand is.
		_shots[posmod(i + 1 - _turns, _shots.size())].visible = loaded > (_shots.size() - 1 if i == 0 else i - 1)

	_grenade.visible = filled < 0.92
	if not _grenade.visible:
		return
	var chamber := _drum.position + CHAMBER
	var behind := chamber + Vector3.BACK * 0.07
	_grenade.position = POCKET.lerp(behind, smoothstep(0.0, 0.55, filled)).lerp(chamber, smoothstep(0.6, 0.85, filled))
	_hold(_grenade.position + Vector3(-0.02, -0.01, 0.03))
