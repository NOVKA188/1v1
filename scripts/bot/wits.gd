class_name Wits
extends RefCounted
## Looks for the moments in which an opponent should use one of its abilities, and for where
## to point it. It only goes by what the opponent has noticed.

## Further than this it is worth a line, and this close to where it wants to go the line has
## to end, in metres. It tries at most so many places on the way there.
const FAR := 13.0
const BESIDE := 2.5
const TRIES := 8
## A gun that only works from closer than this is worth a blink, in metres.
const SHORT := 8.0
## It blinks past somebody to be behind them, so far at least and at most, in metres.
const BEHIND := Vector2(0.8, 2.6)
## Below this share of its health, going back in time is worth it, if so much of it returns.
const HURT := 0.6
const WORTH_IT := 0.2
## It raises a wall this far ahead, against somebody who is further away than that.
const SHIELD := 3.0
const NOT_CLOSE := 7.0
## Closer than this it does not trade places. Its blade would be in your back before you know.
const TOO_CLOSE := 4.0
## Whoever looks this close at it, in degrees, has their back to it after that.
const FACING := 45.0
## How long after it lost somebody it still comes closer or gets away unseen.
const HUNTING := Vector2(0.4, 4.0)
const OUT_OF_RANGE := 5.0
## Whoever falls is below the rim by the time they notice, so a dash has to go up this steeply,
## in degrees.
const OUT_OF_A_PIT := 30.0
## Somebody is thrown about this far by a wave.
const THROWN := 7.0
const FLAT := Vector3(1.0, 0.0, 1.0)

## What the opponent knows about the fight. It fills that in before it asks.
var sees := false
var unseen_for := INF
var them := Vector3.ZERO
var their_velocity := Vector3.ZERO
var their_look := Vector3.FORWARD
var their_gun: Gun
## Where it wants to go, as the number of a spot, and whether it would rather not be seen, or
## rather would be.
var goal := -1
var hides := false
var wants_to_be_seen := false
## As healthy as this it feels.
var health := 0.0
## It falls, and no floor will catch it.
var is_lost := false
## A shot that will go off next to it, and whether a rail gun is about to fire at it.
var danger: Projectile
var is_in_line := false

var _bot: Fighter
var _paths: ArenaPaths
var _pilot: Pilot
var _runner: Runner


func _init(bot: Fighter, paths: ArenaPaths, pilot: Pilot, runner: Runner) -> void:
	_bot = bot
	_paths = paths
	_pilot = pilot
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
		return _trade(ability)
	if ability is Cloak:
		return _bot.look() if _should_vanish() else Vector3.ZERO
	if ability is Overdrive:
		return _bot.look() if _should_speed_up() else Vector3.ZERO
	# What else a dash is for, its bat arm knows best.
	if ability is Slipstream and is_lost:
		return _way_out(ability.distance, deg_to_rad(OUT_OF_A_PIT))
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


## Out of trouble, or to where its weapon does the most.
func _jump_ahead(blink: Blink) -> Vector3:
	if danger or is_in_line or is_lost:
		return _way_out(blink.distance)
	var way := (them + their_velocity * 0.1 - _bot.position) * FLAT
	var past := blink.distance - way.length()
	var gun := _bot.gun()
	var is_there := gun.best_to < SHORT and -past > gun.best_from and -past < gun.best_to
	if gun is Blade:
		# Right behind them.
		is_there = their_look.dot(way) < 0.0 and past > BEHIND.x and past < BEHIND.y
	var ahead := way.normalized()
	return ahead if sees and is_there and _pilot.has_room_to_blink(_bot.state, ahead, blink.distance) else Vector3.ZERO


## Of the eight ways that the keys can say, the one that gets it furthest from a shot, and
## over a floor. If there are several, aside is better than closer to them. All of them may
## rise by some radians.
func _way_out(metres: float, rise := 0.0) -> Vector3:
	var at := _bot.middle()
	var moving := _bot.state.velocity * FLAT
	var aside := ((them - _bot.position) * FLAT).normalized().cross(Vector3.UP)
	var side := 1.0 if randf() < 0.5 else -1.0
	var time := danger.time_to(at, moving) if danger else 0.0
	var best := Vector3.ZERO
	var most := danger.gap_to(at, moving, time) + 1.0 if danger else -1.0
	for i in 8:
		var way := Vector3.FORWARD.rotated(Vector3.RIGHT, rise).rotated(Vector3.UP, _bot.yaw + side * i * PI * 0.25)
		if not _pilot.has_room_to_blink(_bot.state, way, metres):
			continue
		var gap := absf(way.dot(aside))
		if danger:
			gap += minf(danger.gap_to(at + way * metres, moving, time), danger.gun.blast_radius + 1.0)
		if gap > most:
			most = gap
			best = way
	return best


func _should_go_back(rewind: Rewind) -> bool:
	var then := rewind.where_it_leads(_bot)
	if then == null:
		return false
	if is_lost:
		return _runner.floor_under(then.state.position) != Vector3.INF
	var gain := minf(then.health - health, rewind.healing) / _bot.most_health()
	return health < _bot.most_health() * HURT and gain > WORTH_IT


# --- Those that do something to others ------------------------------------


## Sends shots back, throws them over an edge, or keeps somebody away who is too close for
## it.
func _wave(wave: Shockwave) -> Vector3:
	var way := (them + Vector3.UP - _bot.eyes()).normalized()
	if danger and danger.global_position.distance_to(_bot.middle()) < wave.reach:
		return way
	var far := _far(them)
	if not sees or far > wave.reach * 0.85:
		return Vector3.ZERO
	var is_too_close := _bot.gun().best_from > far or hides or their_gun is Blade
	return way if is_too_close or _runner.falls_off(them, _bot.position, THROWN) else Vector3.ZERO


## Between them, while it loads or hides from somebody who looks its way.
func _shield() -> Vector3:
	var ahead := (them - _bot.position) * FLAT
	var is_busy := hides or _bot.guns.is_loading
	if unseen_for > 0.5 or not is_busy or ahead.length() < NOT_CLOSE or their_look.dot(ahead) > 0.0:
		return Vector3.ZERO
	return (_bot.position + ahead.normalized() * SHIELD - _bot.eyes()).normalized()


## Somebody who looks at it has their back to it then, if there is something left to shoot at
## that. And whatever is about to happen to it happens to them.
func _trade(swap: Swap) -> Vector3:
	var way := them + Vector3.UP - _bot.eyes()
	if not sees or way.length() > swap.reach:
		return Vector3.ZERO
	var is_faced := their_look.angle_to(-way * FLAT) < deg_to_rad(FACING)
	var turns_the_tables := is_faced and way.length() > TOO_CLOSE and not hides and _has_a_shot()
	return way.normalized() if turns_the_tables or is_lost or danger or is_in_line else Vector3.ZERO


# --- Those that go on for a while -----------------------------------------


## To come closer or to get away. Whoever is about to shoot would be seen at once.
func _should_vanish() -> bool:
	if wants_to_be_seen:
		return false
	if hides:
		return unseen_for < HUNTING.y
	if sees:
		return _far(them) > _bot.gun().best_to + OUT_OF_RANGE
	return unseen_for > HUNTING.x and unseen_for < HUNTING.y


## In a fight at the distance that it wants, with something left to shoot, or to get away.
func _should_speed_up() -> bool:
	return unseen_for < 0.5 if hides else sees and _has_a_shot()


## They are close enough for what it has in hand, and that has something left.
func _has_a_shot() -> bool:
	var gun := _bot.gun()
	return _far(them) < gun.best_to + 1.0 and (gun is Blade or not _bot.guns.is_loading)


func _far(place: Vector3) -> float:
	return place.distance_to(_bot.position)
