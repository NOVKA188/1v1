class_name Batter
extends RefCounted
## What the computer does about the rocket of a dodgeball match: it looks at it, swings when it
## is about to come within reach, and looks where it wants it to fly until it has left the bat.
## Once in a while it dashes past it instead, so that the rocket flies into its trail.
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
## It turns to where it wants to dash this many seconds before the right moment: so many degrees
## to one side of the rocket, wherever there is room. As close as that it has to look there.
const TURNS_FOR := 0.25
const PAST_IT: Array[float] = [0.0, 35.0, -35.0, 70.0, -70.0]
const THERE := 15.0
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
var _pilot: Pilot
## Seconds since it turned to it.
var _coming_for := 0.0
var _off := 0.0
var _is_hard := false
## Radians to the left of them and above them.
var _aside := Vector2.ZERO
var _has_decided := false
## It has just hit one, and that still turns along with it.
var _is_sending := false
## What it wants to use on this one instead of its bat, or null. And which way, or zero until it
## turns there.
var _dash: Slipstream
var _dash_way := Vector3.ZERO
## Seconds for which it still counts on its trail.
var _trusts_for := 0.0


func _init(me: Fighter, skill: BotSkill, pilot: Pilot) -> void:
	_me = me
	_skill = skill
	_pilot = pilot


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
		_trusts_for = 0.0
		_forget()
		return
	_coming_for += delta
	if _trusts_for > 0.0:
		_trusts_for -= delta
		if _trusts_for <= 0.0:
			# That did not work, which it has to notice first.
			_forget()
		return
	if is_busy() and not _has_decided:
		_has_decided = true
		_decide()
	if _dash and _dash_way == Vector3.ZERO and _until_time_to_dash() < _off + TURNS_FOR:
		_dash_way = _way_past_it()
		if _dash_way == Vector3.ZERO:
			_dash = null


## It has noticed that a rocket is after it, or sends one back right now.
func is_busy() -> bool:
	return _is_sending or (rocket != null and _coming_for >= _skill.reaction)


## Where to look: at the rocket, but as far towards them as the bat still meets it. After that
## only where it has to fly.
func way(them: Vector3) -> Vector3:
	var there := _there(them)
	if _is_sending or _trusts_for > 0.0:
		return there
	if _dash_way != Vector3.ZERO:
		return _dash_way
	var passing := (rocket.velocity - _me.state.velocity) * LAGS * _skill.foresight
	var at_it := _me.eyes().direction_to(rocket.global_position + passing)
	var most := deg_to_rad(HARD_WIDTH if _is_hard else WIDTH)
	return at_it.slerp(there, minf(most / maxf(at_it.angle_to(there), 0.01), 1.0)).normalized()


func swing(trigger: GunCommand) -> void:
	var is_time := not _is_sending and _dash == null and _trusts_for <= 0.0 and _until_time_to_swing() < _off
	trigger.fire = is_time and not _is_hard
	trigger.second = is_time and _is_hard


## Whether it dashes right now, to where it looks. After that it waits for what comes of it.
func dashes() -> bool:
	if _dash_way == Vector3.ZERO or _me.look().angle_to(_dash_way) > deg_to_rad(THERE) or _until_time_to_dash() > _off:
		return false
	_trusts_for = _dash.seconds + _dash.stays
	_dash = null
	_dash_way = Vector3.ZERO
	return true


func _forget() -> void:
	_coming_for = 0.0
	_has_decided = false
	_dash = null
	_dash_way = Vector3.ZERO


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
	# A slow one is no reason for it.
	if randf() < _skill.abilities * minf(speed / maxf(_skill.keeps_up, 0.01), 1.0) and _skill.keeps_up:
		_dash = _dash_that_is_ready()


func _dash_that_is_ready() -> Slipstream:
	for number in _me.equipped:
		if _me.abilities[number] is Slipstream and _me.uses.wait[number] <= 0.0:
			return _me.abilities[number]
	return null


## Along the floor or through the air, but not up or down. Zero if there is no room at all.
func _way_past_it() -> Vector3:
	var to_it := (rocket.global_position - _me.middle()) * FLAT
	if to_it.length() < rocket.global_position.distance_to(_me.middle()) * 0.5:
		# It comes from above.
		to_it = _me.look() * FLAT
	var ways := PAST_IT.duplicate()
	ways.shuffle()
	for degrees: float in ways:
		var way := to_it.normalized().rotated(Vector3.UP, deg_to_rad(degrees))
		if _pilot.has_room_to_blink(_me.state, way, _dash.distance):
			return way
	return Vector3.ZERO


## Where it wants to send it.
func _there(them: Vector3) -> Vector3:
	var right := Vector3.RIGHT.rotated(Vector3.UP, _me.yaw)
	return _me.eyes().direction_to(them).rotated(right, _aside.y).rotated(Vector3.UP, _aside.x)


## Seconds until the middle of all the moments at which a swing would meet it.
func _until_time_to_swing() -> float:
	var bat: BaseballBat = _me.gun()
	return _until_within(bat.reach) - bat.early_for(rocket.velocity.length()) - (bat.heavy_delay if _is_hard else 0.0)


## The same for a dash. Its trail begins where they are now, and it has to come there before that
## is gone.
func _until_time_to_dash() -> float:
	return _until_within(_dash.reach) - (_dash.seconds + _dash.stays) * 0.5


## Seconds until it is this close to their eyes, as far as they can tell.
func _until_within(metres: float) -> float:
	var way_here := _me.eyes() - rocket.global_position
	# The speed of a dash does not last.
	var moving := _me.state.velocity * (_me.state.dash_after if _me.state.dash_left > 0.0 else 1.0)
	var closing := maxf((rocket.velocity - moving).dot(way_here.normalized()), 0.01)
	var straight := (way_here.length() - metres) / closing + maxf(-rocket.on_its_way_for(), 0.0)
	if straight <= 0.0:
		return straight
	return lerpf(minf(straight, NOT_YET), minf(rocket.comes_within(metres, moving * FLAT), NOT_YET), _skill.foresight)
