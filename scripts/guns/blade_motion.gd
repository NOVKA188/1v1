@abstract
class_name BladeMotion
extends RefCounted
## How a hand handles a blade: drawing it, slashing or stabbing, striking hard and showing
## off. It can tell where hand and blade are at any moment, also a little while ago, which
## is what the trail of a strike is made of.
##
## A move is a list of points the hand passes. Each one holds the time in seconds, where
## the hand is, away from where it holds a gun, where the blade points, and the side its
## tip bends to. Then come the parts that move on their own, each with how often it has
## gone around by then, and last how far the handle has slipped out of the fist for that,
## from 0 to 1.

## Your own hands may move differently, because you look along them.
var is_own := false
## An attack this soon after another one comes from the other side.
var combo_time := 0.9

var _points: Array[HandPose] = []
var _time := 0.0
## When the blade cuts in this move. Most of them do not.
var _cuts := Vector2.INF
## When light runs along the blade in this move.
var _shines: Array[Vector2] = []
var _last_attack := INF
var _in_a_row := 0


@abstract func draw() -> void


## One of a few light attacks, in turns. The first is number 0.
@abstract func _attack(number: int) -> void


@abstract func wind_up() -> void


@abstract func _strike() -> void


@abstract func show_off() -> void


func attack() -> void:
	_in_a_row = _in_a_row + 1 if _last_attack < combo_time else 0
	_last_attack = 0.0
	_attack(_in_a_row)


func strike() -> void:
	_last_attack = INF
	_strike()


func step(delta: float) -> void:
	_time += delta
	_last_attack += delta


## Where hand and blade are now, or were that many seconds ago in the same move.
func pose(ago := 0.0) -> HandPose:
	return HandPose.during(_points, maxf(_time - ago, 0.0))


## How long ago the blade was still cutting, and since when. Both are 0 if it is not.
func cut(longest: float) -> Vector2:
	if _time < _cuts.x or _time > _cuts.y + longest:
		return Vector2.ZERO
	return Vector2(maxf(_time - _cuts.y, 0.0), minf(_time - _cuts.x, longest))


## Whether anything is cut in this move.
func has_cut() -> bool:
	return _cuts != Vector2.INF


## How far the cut had got that many seconds ago, from 0 to 1.
func along_cut(ago: float) -> float:
	return clampf(inverse_lerp(_cuts.x, _cuts.y, _time - ago), 0.0, 1.0)


## Where hand and blade are when that much of the cut is over.
func in_cut(along: float) -> HandPose:
	return pose(_time - lerpf(_cuts.x, _cuts.y, along))


## How far down the blade light shines on it now, or -1 for not at all.
func shine() -> float:
	for run in _shines:
		if _time > run.x and _time < run.y:
			return lerpf(-0.2, 1.2, inverse_lerp(run.x, run.y, _time))
	return -1.0


## Goes on from wherever the hand is now, and cuts between these two moments.
func _start(move: Array, cuts := Vector2.INF, from_scratch := false) -> void:
	var points: Array[HandPose] = []
	if not from_scratch:
		var now := pose()
		var here := HandPose.new()
		here.place = now.place
		here.turn = now.turn
		# Never more than half a turn away from where everything is held.
		for spins in now.spins:
			here.spins.append(wrapf(spins, -0.5, 0.5))
		here.slip = now.slip
		points.append(here)
	for point: Array in move:
		points.append(HandPose.with_blade(point))
	_points = points
	_time = 0.0
	_cuts = cuts
	_shines = []


## The same move, somewhere else or later.
static func _moved(move: Array, where: Vector3, later := 0.0) -> Array:
	return move.map(func(point: Array) -> Array: return [point[0] + later, point[1] + where] + point.slice(2))
