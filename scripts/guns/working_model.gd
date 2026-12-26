@abstract
class_name WorkingModel
extends GunModel
## A gun that shows what it is busy with: its parts move between two shots, and while it
## is being loaded it tips over in the hand, and the left hand brings what goes in. Each
## gun also has a trick to be shown off with.
##
## All of it follows from the state of the gun, so it looks the same in your own hands,
## in those of the opponent and in the game of a friend.

## How quickly the gun tips over and the left hand comes to help, per second.
const PACE := 13.0
## Where the left hand gets things from, seen from the right one. Out of sight in first
## person.
const POCKET := Vector3(-0.3, -0.5, 0.05)

## If something else comes first, the hand is back from a trick within so many seconds. A
## shot does not even wait for that.
const BREAK_OFF := 0.12

## How it lies in the hand while it is being loaded, in degrees.
var _tilt := Vector3.ZERO
## What the hand does in the trick: see HandPose.with_gun(). The first spin is how often the
## gun has gone around this point, this way. The fist slips there from where it holds it.
var _trick: Array[HandPose] = []
var _pivot := Vector3.ZERO
var _axis := Vector3.RIGHT
## How far it has tipped over, from 0 to 1.
var _tipped := 0.0
## Where the left hand is wanted, and whether it is wanted at all.
var _hand_at := POCKET
var _needs_hand := false

var _help := 0.0
var _delta := 0.0
## How many seconds of the trick are over, and how much of it is still to be seen, from 0
## to 1.
var _trick_time := 0.0
var _shown := 0.0
var _wrist := Transform3D.IDENTITY
var _slip := 0.0
var _cooldown := 0.0

@onready var _held: Node3D = $Held


## Puts every part where it belongs. The first number goes from 0 right after a shot to
## 1 once the next can come, the second the same while it is being loaded. Both are 1 at
## rest. The third is how many shots are in it.
@abstract func _show(rested: float, filled: float, loaded: int) -> void


## Moves the parts as they belong at that moment of the trick, after they have been put
## where they are at rest. With a share of 0, there is nothing left to see of it.
@abstract func _perform(now: float, share: float) -> void


func step(delta: float) -> void:
	_delta = delta


func work(state: GunState, gun: Gun) -> void:
	var loading := state.loading(gun)
	var share := 1.0 - exp(-PACE * _delta)
	# It comes back up while the last part snaps in.
	var is_down := loading >= 0.0 and (gun.loads_singly or loading < 0.88)
	_tipped = lerpf(_tipped, 1.0 if is_down else 0.0, share)
	_needs_hand = false
	_show(1.0 - state.cooldown(gun), loading if loading >= 0.0 else 1.0, state.loaded[state.current])
	_held.transform = Transform3D(Basis.from_euler(_tilt * (PI / 180.0) * _tipped))
	var cooldown := state.cooldown(gun)
	_show_off(state.showing(gun), cooldown > _cooldown)
	_cooldown = cooldown
	_help = lerpf(_help, 1.0 if _needs_hand else 0.0, share)


func _show_off(now: float, has_fired: bool) -> void:
	if now >= 0.0:
		_trick_time = now
		_shown = 1.0
	else:
		_shown = 0.0 if has_fired else move_toward(_shown, 0.0, _delta / BREAK_OFF)
	_wrist = Transform3D.IDENTITY
	_slip = 0.0
	if _shown == 0.0:
		return
	var pose := HandPose.during(_trick, _trick_time)
	_wrist = Transform3D(Basis(Quaternion.IDENTITY.slerp(pose.turn, _shown)), pose.place * _shown)
	_slip = pose.slip * _shown
	# Never more than half a turn away from how it is held.
	var spun := Basis(_axis, wrapf(pose.spins[0], -0.5, 0.5) * TAU * _shown)
	_held.transform = _wrist * Transform3D(spun, _pivot - spun * _pivot) * _held.transform
	_perform(_trick_time, _shown)


## Shots come out where it points, also in the middle of a trick.
func muzzle() -> Vector3:
	return global_transform * (_held.global_transform.affine_inverse() * super()) if _shown > 0.0 else super()


func hand() -> Vector3:
	return _wrist * ((_pivot - FIST) * _slip)


func fist() -> Vector3:
	return _wrist * FIST.lerp(_pivot, _slip)


func helping_hand() -> Vector3:
	return _held.transform * _hand_at if _help > 0.01 else Vector3.INF


func help() -> float:
	return _help


## Holds something with the left hand.
func _hold(at: Vector3) -> void:
	_hand_at = at
	_needs_hand = true


## Drops the old magazine out and brings the new one, both along the same way.
func _change(magazine: Node3D, rest: Vector3, out: Vector3, filled: float) -> void:
	var fallen := inverse_lerp(0.1, 0.32, filled)
	magazine.visible = fallen < 1.0 or filled > 0.36
	if fallen < 1.0:
		magazine.position = rest + out * 0.6 * maxf(fallen, 0.0) ** 2
		return
	var near := rest + out * 0.09
	var way := smoothstep(0.34, 0.5, filled)
	magazine.position = (rest + POCKET).lerp(near, way).lerp(rest, smoothstep(0.52, 0.58, filled))
	if filled < 0.64:
		_hold(magazine.position + out * 0.07)


## 0 before the first and after the last of these moments, and 1 between the others.
static func _between(start: float, there: float, back: float, end: float, now: float) -> float:
	return smoothstep(start, there, now) * (1.0 - smoothstep(back, end, now))


## How far something has run that got a push and stops by itself, from 0 to 1.
static func _run_out(when: Vector2, now: float) -> float:
	return 1.0 - (1.0 - clampf(inverse_lerp(when.x, when.y, now), 0.0, 1.0)) ** 2
