class_name Wrestler
extends RefCounted
## How the computer fights on the ring of a sumo match. It wants to be between them and the
## middle, so that they have the rim at their back. There it waits for a chance, goes in, strikes
## and gets away again before they can strike back.
##
## Every moment it compares the ways that its keys can take it, and goes where it would rather
## be. That stops where it loses the floor under its feet: from then on only getting back counts,
## and its legs know best how to do that.

## How often it thinks about where to go, compared to how long it takes to notice anything. It
## thinks two steps ahead that take so many seconds each.
const THINKS := 0.6
const STEP := 0.25
## It keeps so many metres away from the edge of all that is still there in so many seconds.
const MARGIN := 1.2
const SOON := 2.0
## It wants to be this close to them when it goes in, and this far away while it waits or has to
## get away.
const CLOSE := 1.6
const WAITING := 4.2
const AWAY := 6.0
## How bad it is if they stand right between it and the middle, and if it is a metre beyond the
## margin. A metre more or less between the two of them counts as 1. As long as they are this
## close to the middle themselves, it hardly matters which side of them it is on.
const WRONG_SIDE := 2.5
const OUTSIDE := 5.0
const AT_THE_MIDDLE := 3.0
## Somebody who always goes straight on or around the same way is easy to hit. But whoever is slow
## to notice what goes on would rather stand still than lose sight of them.
const AROUND := 0.8
const KEEPS_ON := 0.15
const STAYS := 2.0
## How often it goes in without any reason, and for how long it makes up its mind, compared to how
## restless it is.
const EAGER := 0.6
const SHORTEST_MOOD := 0.3
const LONGEST_MOOD := 0.8
## How often it winds up for a hard strike, if it can do that, and how much closer than the reach
## of the bat they have to be by then.
const HARD_ONES := 0.4
const SURELY := 0.4
## Its own bat may be out for this long without a reason to get away.
const QUICK := 0.2
## The bat still meets them if it looks so many degrees past them, light and hard.
const WIDTH := 38.0
const HARD_WIDTH := 25.0
## It turns to where it wants to throw them this far before it reaches them, in metres.
const TURNS := 1.5
## Even somebody who hardly ever dashes thinks of it this often when nothing else can save them.
const LAST_HOPE := 0.25
## Lower than this below the floor it does not come down on it any more.
const BELOW := 0.3
const FLAT := Vector3(1.0, 0.0, 1.0)

## What it knows about them: where they are by now, how they move, where they look and whether
## they fly. And whether there is anybody left.
var them := Vector3.ZERO
var their_velocity := Vector3.ZERO
var their_look := Vector3.FORWARD
var are_they_flying := false
var is_anybody_there := false

var _me: Fighter
var _skill: BotSkill
var _ring: BreakingRim
var _way := Vector3.ZERO
var _think_left := 0.0
var _mood_left := 0.0
var _goes_in := false
var _strikes_hard := false
## Around the middle to the left or to the right.
var _side := 1.0
## Seconds until they can strike again, and until their hard strike lands, for all it knows.
var _their_pause := 0.0
var _their_strike := 0.0


func _init(me: Fighter, skill: BotSkill) -> void:
	_me = me
	_skill = skill
	start_over()


## Only on a ring is there anything to know. Everywhere else a bat is like any other blade.
func is_on() -> bool:
	return is_instance_valid(_ring) and _me.rules.has_rounds()


## For a new life, maybe on another map.
func start_over() -> void:
	_ring = BreakingRim.near(_me)
	_way = Vector3.ZERO
	_think_left = 0.0
	_mood_left = 0.0
	_their_pause = 0.0
	_their_strike = 0.0


## It has seen them swing, so many seconds ago.
func saw_a_swing(bat: Gun, was_hard: bool, ago: float) -> void:
	_their_strike = 0.0
	_their_pause = (bat.heavy_pause - bat.heavy_delay if was_hard else 1.0 / bat.fire_rate) - ago


## The same for the moment before a hard strike.
func saw_them_wind_up(bat: Gun, ago: float) -> void:
	_their_strike = bat.heavy_delay - ago
	_their_pause = bat.heavy_pause - ago


# --- Where to go ----------------------------------------------------------


## Whether there is no floor where it comes down, unless it does something about it. Once that
## was so, it does not stop halfway.
func is_falling(was_falling := false) -> bool:
	var s := _me.state
	if s.on_ground():
		return false
	var height := s.position.y - _ring.global_position.y
	if height < -BELOW:
		return true
	var gravity := _me.tuning.gravity
	var time := (s.velocity.y + sqrt(maxf(s.velocity.y * s.velocity.y + 2.0 * gravity * height, 0.0))) / gravity
	var lands := _from_the_middle(s.position) + s.velocity * FLAT * s.lasting(1.0) * time
	return lands.length() > _ring.reaches(time) - (MARGIN if was_falling else 0.0)


## Whether it does not think of a dash this time, now that it falls.
func forgets_to_dash() -> bool:
	return randf() > lerpf(LAST_HOPE, 1.0, _skill.dashes)


## Which way to run right now, or zero.
func way_to_go(delta: float) -> Vector3:
	_their_pause -= delta
	_their_strike -= delta
	_mood_left -= delta
	if _mood_left <= 0.0:
		_mood_left = _skill.restless * randf_range(SHORTEST_MOOD, LONGEST_MOOD)
		_goes_in = randf() < EAGER
		_strikes_hard = _skill.strikes_hard and randf() < HARD_ONES
		_side = [-1.0, 1.0].pick_random()
	_think_left -= delta
	if _think_left <= 0.0:
		_think_left = _skill.reaction * THINKS
		_way = _best_way()
	return _way


## The best use for a dash right now, or zero.
func way_to_dash() -> Vector3:
	if not is_anybody_there or _me.state.stamina < _me.tuning.dash_cost * 2.0:
		return Vector3.ZERO
	var way := _place_to_strike() - _me.position
	way.y = 0.0
	var far := way.length()
	if not _wants_in() or far < _me.tuning.dash_length * 0.6 or far > _me.tuning.dash_length + _reach():
		return Vector3.ZERO
	way = _as_keys_go(way)
	var end := _from_the_middle(_me.position) + way * _me.tuning.dash_length
	return way if end.length() < _safe() else Vector3.ZERO


func _best_way() -> Vector3:
	var best := Vector3.ZERO
	var best_worth := _worth(best) + STAYS * _skill.reaction
	for i in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, _me.yaw + i * PI * 0.25)
		var worth := _worth(way) + (KEEPS_ON if way.dot(_way) > 0.9 else 0.0)
		if worth > best_worth:
			best_worth = worth
			best = way
	return best


## How much it likes to go that way. It may stop after the first step.
func _worth(way: Vector3) -> float:
	var worth := _worth_after(way, STEP)
	worth = (worth + maxf(worth, _worth_after(way, STEP * 2.0))) * 0.5
	if is_anybody_there:
		worth += AROUND * _side * way.dot(Vector3.UP.cross(((them - _me.position) * FLAT).normalized()))
	return worth


## How much it likes to be where that way takes it in so many seconds.
func _worth_after(way: Vector3, seconds: float) -> float:
	var s := _me.state
	var there := _from_the_middle(s.position)
	if s.on_ground():
		there += way * _me.tuning.run_speed * s.pace * seconds
	else:
		there += s.velocity * FLAT * seconds + way * _me.tuning.air_accel * _me.tuning.run_speed * seconds * seconds * 0.5
	var out := there.length()
	var worth := -OUTSIDE * maxf(out - _safe(), 0.0)
	if not is_anybody_there:
		return worth - out
	var you := _from_the_middle(them + their_velocity * seconds * float(not are_they_flying))
	worth -= absf(there.distance_to(you) - _wants())
	var way_round := (there - you).angle_to(-you) / PI
	return worth - WRONG_SIDE * way_round * minf(you.length() / AT_THE_MIDDLE, 1.0)


## So many metres between the two of them.
func _wants() -> float:
	if _me.guns.strike_wait > 0.0:
		return CLOSE
	if not _skill.shoots or (_skill.fills_up and _is_in_danger()):
		return AWAY
	return CLOSE if _wants_in() else WAITING


func _wants_in() -> bool:
	return _skill.shoots and (_goes_in or (_skill.fills_up and _is_a_chance()))


## They cannot do anything about it: they fly, they have just swung, or they have the rim at their
## back.
func _is_a_chance() -> bool:
	var mine := _me.guns.fire_wait[_me.guns.current]
	return (are_they_flying or _their_pause > mine + QUICK
			or _from_the_middle(them).length() > maxf(_safe(), _from_the_middle(_me.position).length() + 1.0))


func _is_in_danger() -> bool:
	if _their_strike > 0.0:
		return true
	return _me.guns.fire_wait[_me.guns.current] > QUICK and _their_pause < QUICK and not are_they_flying


# --- Striking -------------------------------------------------------------


func swing(trigger: GunCommand) -> void:
	var bat: BaseballBat = _me.gun()
	var to := (them - _me.position) * FLAT
	if not is_anybody_there or absf(them.y - _me.position.y) > PlayerMover.STAND_HEIGHT:
		return
	if _strikes_hard or (_skill.strikes_hard and _are_they_looking_away(to)):
		var then := to + (their_velocity - _me.state.velocity * _me.state.lasting(1.0)) * FLAT * bat.heavy_delay
		trigger.second = then.length() < _reach() - SURELY and then.dot(to) > 0.0
	else:
		trigger.fire = to.length() < _reach() and (_me.look() * FLAT).angle_to(to) < deg_to_rad(bat.width)


## A way to look at them, turned as far towards the rim behind them as the bat still meets
## them. The strike throws them that way.
func aim(way: Vector3) -> Vector3:
	var to := (them - _me.position) * FLAT
	if to.length() > _reach() + TURNS:
		return way
	var most := deg_to_rad(HARD_WIDTH if _strikes_hard else WIDTH) * _skill.foresight
	return way.rotated(Vector3.UP, clampf(to.signed_angle_to(_way_off(), Vector3.UP), -most, most))


## The shortest way to the rim for them. In the middle every way is as long.
func _way_off() -> Vector3:
	var you := _from_the_middle(them)
	return you if you.length() > 1.0 else (them - _me.position) * FLAT


## Right in front of them, on the side of the middle.
func _place_to_strike() -> Vector3:
	return them - _way_off().normalized() * CLOSE


func _are_they_looking_away(to: Vector3) -> bool:
	return their_look.angle_to(to) < deg_to_rad(Blade.BEHIND)


func _reach() -> float:
	return (_me.gun() as Blade).reach + PlayerMover.RADIUS * 0.5


# --- The ring -------------------------------------------------------------


func middle() -> Vector3:
	return _ring.global_position


func _from_the_middle(at: Vector3) -> Vector3:
	return (at - _ring.global_position) * FLAT


## It may be this far from the middle.
func _safe() -> float:
	return _ring.reaches(SOON) - MARGIN


## The same way as near as the keys get to it.
func _as_keys_go(way: Vector3) -> Vector3:
	var keys := Runner.keys_for(way.normalized(), _me.yaw)
	return (Vector3.RIGHT * keys.x + Vector3.FORWARD * keys.y).rotated(Vector3.UP, _me.yaw).normalized()
