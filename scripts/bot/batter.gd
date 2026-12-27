class_name Batter
extends RefCounted
## What the computer does about the rocket of a dodgeball match: it looks at it, swings when it
## is about to come within reach, and looks where it wants it to fly until it has left the bat.
##
## Nobody swings at exactly the right moment. It is a little early or late, and the more so
## the faster the rocket is. That is how it misses. And the less foresight it has, the more it
## takes a rocket that comes in a curve for one that comes straight.

## A swing may begin at least this many seconds too early or too late and still meet the
## rocket.
const MARGIN := 0.1
## It meets every second one if this many times the margin is what it is usually off by.
const EVERY_SECOND := 1.48
## How often it strikes hard, if it can do that and has the time. The rocket has to be so many
## times as fast as it is itself, or where it runs would matter more than how the rocket flies.
const HARD_ONES := 0.4
const FAST_ENOUGH := 2.0
## How often it sends the rocket around a corner instead of straight ahead, and how far aside
## or up it aims then, in degrees.
const CURVES := 0.5
const ASIDE := Vector2(20.0, 50.0)
## The rocket has to be within so many degrees of where it looks, with a light strike and with
## a hard one. That leaves some of the width of the bat for its shaking hands.
const WIDTH := 38.0
const HARD_WIDTH := 24.0
## So many seconds before it is there, nobody thinks about the right moment.
const NOT_YET := 1.2
## Its view is that many seconds behind whatever passes by quickly, so it looks a little ahead
## of it, as far as its foresight goes.
const LAGS := 0.05
const FLAT := Vector3(1.0, 0.0, 1.0)

## The one that is after it, or null.
var rocket: DodgeRocket

var _me: Fighter
var _skill: BotSkill
## Seconds since it turned to it.
var _coming_for := 0.0
var _off := 0.0
var _is_hard := false
## Radians to the left of them and above them.
var _aside := Vector2.ZERO
var _has_decided := false
## It has just hit one, and that still turns along with it.
var _is_sending := false


func _init(me: Fighter, skill: BotSkill) -> void:
	_me = me
	_skill = skill


func look_out(delta: float) -> void:
	rocket = null
	_is_sending = false
	for shot: Projectile in Nearby.all(Projectile.GROUP, _me):
		var found := shot as DodgeRocket
		if found and found.shooter == _me and found.is_in_their_hands():
			_is_sending = true
		elif found and found.target == _me and not found.has_struck:
			rocket = found
	if rocket == null:
		_coming_for = 0.0
		_has_decided = false
		return
	_coming_for += delta
	if is_busy() and not _has_decided:
		_has_decided = true
		_decide()


## It has noticed that a rocket is after it, or sends one back right now.
func is_busy() -> bool:
	return _is_sending or (rocket != null and _coming_for >= _skill.reaction)


## Where to look: at the rocket, but as far towards them as the bat still meets it. After that
## only where it has to fly.
func way(them: Vector3) -> Vector3:
	var there := _there(them)
	if _is_sending:
		return there
	var passing := (rocket.velocity - _me.state.velocity) * LAGS * _skill.foresight
	var at_it := _me.eyes().direction_to(rocket.global_position + passing)
	var most := deg_to_rad(HARD_WIDTH if _is_hard else WIDTH)
	return at_it.slerp(there, minf(most / maxf(at_it.angle_to(there), 0.01), 1.0)).normalized()


func swing(trigger: GunCommand) -> void:
	var is_time := not _is_sending and _until_time_to_swing() < _off
	trigger.fire = is_time and not _is_hard
	trigger.second = is_time and _is_hard


## Once for every time that it comes.
func _decide() -> void:
	var speed := rocket.velocity.length()
	_off = randfn(0.0, MARGIN * EVERY_SECOND * speed / _skill.keeps_up) if _skill.keeps_up else -INF
	_is_hard = _skill.strikes_hard and randf() < HARD_ONES and speed > _me.state.flat_speed() * FAST_ENOUGH
	_is_hard = _is_hard and _until_time_to_swing() > MARGIN
	_aside = Vector2.ZERO
	if randf() < CURVES:
		var turn := deg_to_rad(randf_range(ASIDE.x, ASIDE.y))
		_aside = [Vector2(turn, 0.0), Vector2(-turn, 0.0), Vector2(0.0, turn)].pick_random()


## Where it wants to send it.
func _there(them: Vector3) -> Vector3:
	var right := Vector3.RIGHT.rotated(Vector3.UP, _me.yaw)
	return _me.eyes().direction_to(them).rotated(right, _aside.y).rotated(Vector3.UP, _aside.x)


## Seconds until the middle of all the moments at which a swing would meet it.
func _until_time_to_swing() -> float:
	var bat: BaseballBat = _me.gun()
	var way_here := _me.eyes() - rocket.global_position
	# The speed of a dash does not last.
	var moving := _me.state.velocity * (_me.state.dash_after if _me.state.dash_left > 0.0 else 1.0)
	var closing := maxf((rocket.velocity - moving).dot(way_here.normalized()), 0.01)
	var until_in_reach := (way_here.length() - bat.reach) / closing + maxf(-rocket.on_its_way_for(), 0.0)
	if until_in_reach > 0.0:
		var curved := rocket.comes_within(bat.reach, moving * FLAT)
		until_in_reach = lerpf(minf(until_in_reach, NOT_YET), minf(curved, NOT_YET), _skill.foresight)
	return until_in_reach - bat.early_for(rocket.velocity.length()) - (bat.heavy_delay if _is_hard else 0.0)
