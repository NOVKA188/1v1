class_name Wits
extends RefCounted
## Looks for the moments in which an opponent should use one of its abilities, and for where
## to point it. It only goes by what the opponent has noticed.

## Further than this it is worth a line, and this close to where it wants to go the line has
## to end, in metres. It tries at most so many places on the way there.
const FAR := 13.0
const BESIDE := 2.5
const TRIES := 8
## It blinks past somebody to be behind them, so far at least and at most, in metres.
const BEHIND := Vector2(0.8, 2.6)
## Below this share of its health, going back in time is worth it, if so much of it returns.
const HURT := 0.6
const WORTH_IT := 0.2
## It raises a wall this far ahead, against somebody who is further away than that.
const SHIELD := 3.0
const NOT_CLOSE := 7.0
## A ball gets to somebody who is at least and at most this far away.
const THROW := Vector2(4.0, 22.0)
## How long after it lost somebody it still comes closer or gets away unseen.
const HUNTING := Vector2(0.4, 4.0)
const OUT_OF_RANGE := 5.0
## Somebody is thrown about this far by a wave.
const THROWN := 7.0
const FLAT := Vector3(1.0, 0.0, 1.0)

## What the opponent knows about the fight. It fills that in before it asks.
var enemy: Fighter
var sees := false
var unseen_for := INF
var them := Vector3.ZERO
var their_velocity := Vector3.ZERO
var their_look := Vector3.FORWARD
## Where it wants to go, as the number of a spot, and whether it would rather not be seen.
var goal := -1
var hides := false
## It falls, and no floor will catch it.
var is_lost := false
## A shot is about to go off next to it.
var in_danger := false
## Where a jump ahead would help it right now, zero for nowhere.
var way_out := Vector3.ZERO

var _bot: Fighter
var _paths: ArenaPaths
var _runner: Runner


func _init(bot: Fighter, paths: ArenaPaths, runner: Runner) -> void:
	_bot = bot
	_paths = paths
	_runner = runner


## Which way to point it, or zero if this is no moment for it.
func idea_for(ability: Ability) -> Vector3:
	if ability is Grapple:
		return _hook(ability)
	if ability is Shockwave:
		return _wave(ability)
	if ability is Blink:
		return _jump_ahead(ability)
	if ability is Rewind:
		return _bot.look() if _should_go_back(ability) else Vector3.ZERO
	if ability is Barrier:
		return _shield()
	if ability is Swap:
		return _ball(ability)
	if ability is Cloak:
		return _bot.look() if _should_vanish() else Vector3.ZERO
	if ability is Overdrive:
		return _bot.look() if _should_speed_up() else Vector3.ZERO
	return Vector3.ZERO


# --- Those that move it ---------------------------------------------------


## The farthest place on its way that it can see. If it falls, any that catches it.
func _hook(grapple: Grapple) -> Vector3:
	var places: Array[Vector3] = []
	if is_lost:
		places = _paths.around(_bot.position, grapple.reach)
	elif goal >= 0:
		for spot in _paths.find(_paths.nearest(_bot.position), goal):
			if _far(_paths.spots[spot]) > FAR:
				places.push_front(_paths.spots[spot])
	for place: Vector3 in places.slice(0, TRIES):
		var way := _line_to(place, grapple.reach)
		if way != Vector3.ZERO:
			return way
	return Vector3.ZERO


## Zero if something else is in the way. From below, it has to end close to the edge.
func _line_to(place: Vector3, reach: float) -> Vector3:
	var eyes := _bot.eyes()
	var way := (place - eyes).normalized()
	var found := Trace.line(_bot, eyes, eyes + way * reach, _bot, 0.0, false)
	var is_there := found.block and found.point.distance_to(place) < BESIDE
	return way if is_there and found.point.y > place.y - PlayerMover.HOOK_LEDGE else Vector3.ZERO


func _jump_ahead(blink: Blink) -> Vector3:
	if way_out != Vector3.ZERO:
		return way_out
	if not sees or not _bot.gun() is Blade:
		return Vector3.ZERO
	# Right behind them, where a blade does the most.
	var way := (them + their_velocity * 0.1 - _bot.position) * FLAT
	var past := blink.distance - way.length()
	var is_facing := their_look.dot(way) < 0.0
	return way.normalized() if is_facing and past > BEHIND.x and past < BEHIND.y else Vector3.ZERO


func _should_go_back(rewind: Rewind) -> bool:
	var then := rewind.where_it_leads(_bot)
	if then == null:
		return false
	if is_lost:
		return then.state.on_ground()
	var gain := minf(then.health - _bot.health, rewind.healing) / _bot.rules.health
	return _bot.health < _bot.rules.health * HURT and gain > WORTH_IT


# --- Those that do something to others ------------------------------------


## Sends shots back, throws them over an edge, or keeps somebody away who is too close for
## it.
func _wave(wave: Shockwave) -> Vector3:
	var way := (them + Vector3.UP - _bot.eyes()).normalized()
	if in_danger:
		return way
	var far := _far(them)
	if not sees or far > wave.reach * 0.85:
		return Vector3.ZERO
	var there := them + ((them - _bot.position) * FLAT).normalized() * THROWN
	var is_too_close := _bot.gun().best_from > far or hides or enemy.gun() is Blade
	return way if is_too_close or _runner.floor_under(there) == Vector3.INF else Vector3.ZERO


## Between them, while it loads or hides from somebody who looks its way.
func _shield() -> Vector3:
	var ahead := (them - _bot.position) * FLAT
	var is_busy := hides or _bot.guns.is_loading
	if unseen_for > 0.5 or not is_busy or ahead.length() < NOT_CLOSE or their_look.dot(ahead) > 0.0:
		return Vector3.ZERO
	return (_bot.position + ahead.normalized() * SHIELD - _bot.eyes()).normalized()


## Whoever trades places knows that they have to turn around, and the other one does not. If
## it falls, somebody else falls instead.
func _ball(swap: Swap) -> Vector3:
	var far := _far(them)
	if not sees or far < THROW.x or far > minf(THROW.y, swap.reach) or (hides and not is_lost):
		return Vector3.ZERO
	var flight := far / swap.speed
	var at := them + their_velocity * flight + Vector3.UP * (1.0 + 0.5 * Swap.DROP * flight * flight)
	return (at - _bot.eyes()).normalized()


# --- Those that go on for a while -----------------------------------------


## To come closer or to get away. Whoever is about to shoot would be seen at once.
func _should_vanish() -> bool:
	if hides:
		return unseen_for < HUNTING.y
	if sees:
		return _far(them) > _bot.gun().best_to + OUT_OF_RANGE
	return unseen_for > HUNTING.x and unseen_for < HUNTING.y


## In a fight at the distance that it wants, with something left to shoot, or to get away.
func _should_speed_up() -> bool:
	if hides:
		return unseen_for < 0.5
	var gun := _bot.gun()
	return sees and _far(them) < gun.best_to + 1.0 and (gun is Blade or not _bot.guns.is_loading)


func _far(place: Vector3) -> float:
	return place.distance_to(_bot.position)
