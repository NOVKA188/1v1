class_name Director
extends RefCounted
## Decides when somebody else comes out of the dark, in the game that decides about a floor. It
## watches how bad it is for whoever has it worst. Once that is a lot, it lets go, and nobody new
## comes until all of you have caught your breath. Without that you would get used to it, and nobody
## gets frightened by what never stops.

enum Mood { BUILDS, FADES, RESTS }

## So much health lost at once is as bad as it gets, and so is the Stalker coming for somebody.
const WOUND := 60.0
## Whoever is awake this close to somebody, in metres, makes it so much worse.
const CLOSE := 9.0
const EACH := 0.13
const SOMEBODY_DOWN := 0.5
## Seconds until the worst of it is forgotten.
const FORGETS := 12.0
## From here on it is enough, and so little of it has to be left before everybody can rest, for so
## many seconds.
const TOO_MUCH := 0.75
const LITTLE := 0.3
const REST := Vector2(18.0, 32.0)
## If nothing has been done for so many seconds, a few more find you. Nobody can sit down here and
## wait.
const DAWDLED := 80.0
## Seconds until the Stalker comes for the first time on a floor, after it has left, and after
## somebody has hurt it. With each thing that is done it comes a little sooner.
const FIRST := Vector2(25.0, 50.0)
const AGAIN := Vector2(35.0, 60.0)
const HURT := Vector2(65.0, 95.0)
const SOONER := 12.0
## The first floor on which it follows you, and the first one on which it comes in the alarm, so
## many seconds after that has begun and after it has last been there.
const FOLLOWS_FROM := 2
const CHASES_FROM := 3
const CHASES := Vector2(4.0, 8.0)
const CHASES_AGAIN := 18.0

var mood := Mood.BUILDS
## How bad it is right now, from 0 to 1.
var strain := 0.0
## Seconds since something has last been done here, and until the Stalker comes.
var dawdled := 0.0
var comes_in := randf_range(FIRST.x, FIRST.y)

## Seconds until it lets something new begin again.
var _rests_for := 0.0
## What everybody had when it last looked, and how much of what they have lost since still hurts.
var _health: Dictionary[int, float] = {}
var _wounds: Dictionary[int, float] = {}
var _has_shown_itself := false
var _lair: Lair


func _init(lair: Lair) -> void:
	_lair = lair


## Looks at everybody once in so many seconds.
func think(seconds: float) -> void:
	if _lair.living.is_empty() or _lair.plan.is_bottom():
		return
	strain = _worst(seconds)
	_change_mood(seconds)
	dawdled += seconds
	if _lair.tells_all:
		_chase(seconds)
	elif mood == Mood.BUILDS and _lair.stalker() == null:
		_follow(seconds)
	if dawdled >= DAWDLED and _may_come():
		dawdled = 0.0
		_lair.send_stragglers()


func hear_of_progress() -> void:
	dawdled = 0.0
	comes_in -= SOONER


## Everything here is done, and the elevator is on its way.
func raise_alarm() -> void:
	comes_in = randf_range(CHASES.x, CHASES.y)


# --- How bad it is --------------------------------------------------------


func _worst(seconds: float) -> float:
	var is_hunted := _lair.stalker() != null and _lair.stalker().is_after_somebody()
	var is_short := Nearby.all(Fighter.GROUP, _lair).size() > _lair.living.size()
	var worst := 1.0 if is_hunted else SOMEBODY_DOWN if is_short else 0.0
	for who in _lair.living:
		var id := who.get_instance_id()
		var lost := maxf(_health.get(id, who.health) - who.health, 0.0)
		_health[id] = who.health
		_wounds[id] = maxf(_wounds.get(id, 0.0) - seconds / FORGETS, 0.0) + lost / WOUND
		worst = maxf(worst, _wounds[id] + _count_around(who) * EACH)
	return clampf(maxf(worst, strain - seconds / FORGETS), 0.0, 1.0)


func _count_around(who: Fighter) -> int:
	return _lair.monsters.values().filter(func(one: Monster) -> bool:
		return one.is_awake() and one.position.distance_to(who.position) < CLOSE).size()


func _change_mood(seconds: float) -> void:
	_rests_for -= seconds
	if mood == Mood.BUILDS and strain >= TOO_MUCH:
		mood = Mood.FADES
		if _lair.stalker():
			_lair.stalker().leave_them_alone()
	elif mood == Mood.FADES and strain < LITTLE:
		mood = Mood.RESTS
		_rests_for = randf_range(REST.x, REST.y)
	elif mood == Mood.RESTS and _rests_for <= 0.0:
		mood = Mood.BUILDS


## One thing after the other. But an alarm is no time to rest.
func _may_come() -> bool:
	return _lair.tells_all or mood == Mood.BUILDS and _lair.stalker() == null


# --- The Stalker ----------------------------------------------------------


## The first time it only shows itself, so everybody knows from then on that it is there.
func _follow(seconds: float) -> void:
	comes_in -= seconds
	if comes_in <= 0.0 and _lair.plan.number >= FOLLOWS_FROM:
		_send().only_shows = _lair.plan.number == FOLLOWS_FROM and not _has_shown_itself
		_has_shown_itself = true


## Now that no light helps any more, it does not hide.
func _chase(seconds: float) -> void:
	comes_in -= seconds
	if comes_in <= 0.0 and _lair.plan.number >= CHASES_FROM:
		comes_in = CHASES_AGAIN
		var one := _lair.stalker() if _lair.stalker() else _send()
		one.hurry()


func _send() -> Stalker:
	var one := _lair.send_stalker()
	one.left.connect(func(was_hurt: bool) -> void:
		var wait := HURT if was_hurt else AGAIN
		comes_in = randf_range(wait.x, wait.y) if not _lair.tells_all else CHASES_AGAIN)
	return one
