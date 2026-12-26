extends WorkingModel
## Every bullet that gets ready turns the cylinder on by one chamber, and lights up in there
## and on top of the barrel. The hammer goes further back each time. With all six, the gun
## trembles in the hand.
##
## After a shot the cylinder runs on to the next chambers while the hammer comes back. For
## new bullets it swings out to the side: the empty cases fall out, and the left hand brings
## six at once in a ring.

const CHAMBERS := Revolver.CHAMBERS
const SIXTH := TAU / CHAMBERS
## How quickly the cylinder turns, the hammer moves and both slow down, per second. It never
## turns faster than so many radians per second.
const TURN_PACE := 18.0
const FASTEST := 34.0
const HAMMER_PACE := 26.0
const FALL_PACE := 90.0
## How far back the hammer is with one bullet and with all of them, in radians. Between two
## shots it only goes some of the way.
const COCKED := Vector2(0.26, 0.86)
const RECOCKED := 0.5
const PULLED := 0.2
## A light runs through each new bullet, in seconds.
const FLASH := 0.16
## How wide the light at the muzzle is with one bullet and with all of them, in metres. In
## your own hands it is smaller, or it would be in your way.
const GLOW := Vector2(0.03, 0.14)
const OWN_GLOW := 0.6
## How far it trembles, in metres and radians, and how quickly.
const TREMBLE := 0.0011
const TREMBLE_TURN := 0.0045
const TREMBLE_PACE := 34.0

## Muzzle up, so that the cases fall out, and then down, so that you can see where the new
## ones go in.
const TIPPED_UP := Vector3(36.0, 8.0, -26.0)
const TIPPED_DOWN := Vector3(-16.0, 12.0, -40.0)
## The cylinder swings out that far. Once it is shut, it goes around one more time.
const OPEN := 1.26
const SHUT := 0.85
## Where rims of new rounds are once they are in, seen from the cylinder.
const SEAT := Vector3(0.0, 0.0, 0.0432)
## The left hand holds the ring from below, or it would hide it from you.
const BELOW := Vector3(-0.02, -0.06, 0.02)

## Twice around the finger. Then the cylinder swings out, runs, and is flicked shut.
const TRICK := [
	[0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0],
	[0.2, Vector3(-0.14, 0.12, -0.14), Vector3(4.0, 74.0, 0.0), 0.05, 0.0],
	[0.5, Vector3(-0.15, 0.13, -0.14), Vector3(4.0, 80.0, 0.0), -1.0, 0.0],
	[0.8, Vector3(-0.14, 0.13, -0.12), Vector3(6.0, 72.0, -4.0), -1.97, 0.0],
	[0.98, Vector3(-0.13, 0.12, -0.06), Vector3(26.0, 48.0, -14.0), -2.0, 0.0],
	[1.7, Vector3(-0.12, 0.13, -0.06), Vector3(30.0, 44.0, -20.0), -2.0, 0.0],
	[1.84, Vector3(-0.13, 0.11, -0.06), Vector3(24.0, 34.0, 22.0), -2.0, 0.0],
	[2.0, Vector3(-0.12, 0.11, -0.06), Vector3(20.0, 34.0, -6.0), -2.0, 0.0],
	[2.4, Vector3.ZERO, Vector3.ZERO, -2.0, 0.0],
]
const RUNS := Vector2(1.08, 1.78)
const TIMES_AROUND := 4.0

var _charged := 0
var _turns := 0
var _angle := 0.0
var _burst := 1
var _last_rested := 1.0
var _last_filled := 1.0
var _since_last := INF
var _cocked := 0.0
var _full := 0.0
var _time := 0.0
var _glow_size := 1.0

@onready var _hammer: Node3D = $Held/Hammer
@onready var _trigger: Node3D = $Held/Trigger
@onready var _crane: Node3D = $Held/Crane
@onready var _cylinder: Node3D = $Held/Crane/Cylinder
@onready var _rounds_in: Array[Node3D] = [$Held/Crane/Cylinder/Rims, $Held/Crane/Cylinder/Primers]
@onready var _loader: Node3D = $Held/Loader
@onready var _new_rounds: Array[Node3D] = [$Held/Loader/Rounds, $Held/Loader/Tips]
@onready var _cases: Node3D = $Held/Cases
@onready var _lights: Array[Node] = _cylinder.find_children("Light*")
@onready var _vents: Array[Node] = _held.find_children("Vent*")
@onready var _glow: Node3D = $Held/Glow


func _ready() -> void:
	super()
	_pivot = _trigger.position
	_trick.assign(TRICK.map(HandPose.with_gun))


func show_close_up(zoom: float) -> void:
	super(zoom)
	_glow_size = OWN_GLOW


func work(state: GunState, gun: Gun) -> void:
	_time += _delta
	_since_last += _delta
	if state.charged > _charged:
		_turns += state.charged - _charged
		_since_last = 0.0
	_charged = state.charged
	_burst = state.burst
	super(state, gun)
	_tremble()


func _show(rested: float, filled: float, _loaded: int) -> void:
	if _last_rested < 0.12 and rested >= 0.12:
		_turns += _burst
	if _last_filled < SHUT and filled >= SHUT:
		_turns += CHAMBERS
	_last_rested = rested
	_last_filled = filled
	_turn()
	_light_up()
	_pull_back(rested)
	_load(filled)


func _turn() -> void:
	var rest := _turns * SIXTH - _angle
	_angle += minf(rest * (1.0 - exp(-TURN_PACE * _delta)), FASTEST * _delta)
	_cylinder.rotation.z = _angle


## The chamber under the hammer lights up last.
func _light_up() -> void:
	var now := clampf(_since_last / FLASH, 0.0, 1.0)
	for i in CHAMBERS:
		_lights[posmod(_turns - i, CHAMBERS)].visible = i < _charged
		_vents[i].visible = i < _charged
	_glow.visible = _charged > 0
	if _charged:
		var wide := remap(_charged, 1.0, CHAMBERS, GLOW.x, GLOW.y) + 0.03 * (1.0 - now)
		_glow.scale = Vector3.ONE * wide * _glow_size


func _pull_back(rested: float) -> void:
	var goal := remap(_charged, 1.0, CHAMBERS, COCKED.x, COCKED.y) if _charged else 0.0
	_cocked = lerpf(_cocked, goal, 1.0 - exp(-(HAMMER_PACE if _charged else FALL_PACE) * _delta))
	_hammer.rotation.x = maxf(_cocked, RECOCKED * _between(0.12, 0.5, 0.62, 0.95, rested))
	_trigger.rotation.x = -PULLED * minf(_cocked / COCKED.x, 1.0)


func _tremble() -> void:
	_full = lerpf(_full, 1.0 if _charged == CHAMBERS else 0.0, 1.0 - exp(-8.0 * _delta))
	var now := _time * TREMBLE_PACE
	_held.position += Vector3(sin(now), sin(now * 1.31 + 1.0), 0.0) * TREMBLE * _full
	_held.rotate_object_local(Vector3.RIGHT, sin(now * 0.83 + 2.0) * TREMBLE_TURN * _full)


func _perform(now: float, share: float) -> void:
	_crane.rotation.z = maxf(_crane.rotation.z, OPEN * _between(0.96, 1.08, 1.76, 1.84, now) * share)
	_cylinder.rotation.z = _angle + TAU * wrapf(TIMES_AROUND * _run_out(RUNS, now), -0.5, 0.5) * share


# --- Loading --------------------------------------------------------------


func _load(filled: float) -> void:
	_tilt = TIPPED_UP.lerp(TIPPED_DOWN, smoothstep(0.26, 0.42, filled))
	_crane.rotation.z = OPEN * _between(0.05, 0.13, 0.76, SHUT, filled)
	var is_empty := filled > 0.18 and filled < 0.58
	for part in _rounds_in:
		part.visible = not is_empty
	_drop_cases(inverse_lerp(0.18, 0.42, filled))
	_bring(filled)


## All of them slide out at the back, and then each falls for itself.
func _drop_cases(fallen: float) -> void:
	_cases.visible = fallen > 0.0 and fallen < 1.0
	if not _cases.visible:
		return
	_cases.transform = _crane.transform * _cylinder.transform
	var down := (_held.basis * _cases.basis).inverse() * Vector3.DOWN
	for i in CHAMBERS:
		var case: Node3D = _cases.get_child(i)
		var way := Vector3.UP.rotated(Vector3.FORWARD, SIXTH * i)
		var out := smoothstep(0.0, 0.16, fallen)
		var free := maxf(fallen - 0.12 - 0.012 * i, 0.0)
		case.position = SEAT + way * (0.0275 + 0.05 * free) + Vector3.BACK * (0.052 * out + 0.12 * free) + down * 3.4 * free * free
		case.rotation = Vector3(-(5.0 + i % 3) * free, (i % 2 - 0.5) * 6.0 * free, 0.0)


## The left hand opens it, gets the ring with the new ones, pushes them in, lets go of the
## ring and shuts it again.
func _bring(filled: float) -> void:
	_loader.visible = filled > 0.3 and filled < 0.86
	if filled > 0.87:
		return
	var open := _crane.transform * _cylinder.transform
	var side := open.origin + Vector3(-0.05, -0.02, 0.0)
	if filled < 0.16:
		_hold(side)
		return
	open.origin += open.basis * SEAT
	var behind := open.origin + Vector3.BACK * 0.1
	var there := smoothstep(0.32, 0.5, filled)
	_loader.transform = Transform3D(open.basis, POCKET.lerp(behind, there).lerp(open.origin, smoothstep(0.51, 0.58, filled)))
	for part in _new_rounds:
		part.visible = filled < 0.58
	var knob := _loader.position + Vector3.BACK * 0.03 + _held.basis.inverse() * BELOW
	if filled < 0.32:
		_hold(side.lerp(POCKET, smoothstep(0.18, 0.3, filled)))
	else:
		_hold(knob.lerp(side, smoothstep(0.62, 0.72, filled)))
	_loader.position += Vector3.DOWN * 1.2 * maxf((filled - 0.62) / 0.24, 0.0) ** 2
