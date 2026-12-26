extends WorkingModel
## The drum turns on by one chamber after every shot. It swings out to the side for new
## grenades.

const ASIDE := Vector3(-0.125, 0.01, 0.0)
const CHAMBER := Vector3(-0.0431, 0.0431, 0.075)
## How quickly the drum turns, per second.
const TURN_PACE := 16.0
## The left hand gives the drum a push, and it runs until it stops by itself.
const TRICK := [
	[0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0],
	[0.34, Vector3(-0.17, 0.12, -0.06), Vector3(16.0, 52.0, -8.0), 0.0, 0.0],
	[0.6, Vector3(-0.17, 0.11, -0.06), Vector3(14.0, 54.0, -10.0), 0.0, 0.0],
	[1.7, Vector3(-0.16, 0.13, -0.05), Vector3(20.0, 60.0, -16.0), 0.0, 0.0],
	[2.2, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0],
]
const RUNS := Vector2(0.5, 1.75)
const TIMES_AROUND := 3.0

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
	_trick.assign(TRICK.map(HandPose.with_gun))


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


func _perform(now: float, share: float) -> void:
	_drum.rotation.z = _angle - TAU * wrapf(TIMES_AROUND * _run_out(RUNS, now), -0.5, 0.5) * share
	if share > 0.5 and now > 0.2 and now < 0.62:
		var push := smoothstep(0.42, 0.6, now)
		_hold(_drum_rest + Vector3(-0.09, 0.05, 0.0).lerp(Vector3(-0.05, -0.12, 0.0), push))
