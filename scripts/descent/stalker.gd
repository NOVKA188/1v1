class_name Stalker
extends Monster
## Tall, thin and black, with two pale eyes. It follows whoever is most alone, and nothing kills it.
##
## At first it only stands there, always in the dark and where nobody looks, and each time a little
## closer. Whoever sees it only has to look away, and it is gone for a while. But if somebody stares
## at it, shoots at it, or never notices it at all, it screams and comes. It does not go where a lamp
## has power, except in an alarm, in which none of them helps. Once it has struck somebody, or has
## been hurt enough, it runs off into the dark.

## It is gone from this floor for now, and maybe somebody had to hurt it for that.
signal left(was_hurt: bool)

## By this all games know it. No floor has that many others.
const NUMBER := 255
## It thinks once in so many seconds.
const THINKS := Lair.THINKS / 120.0
## How far away from somebody it stands, one after the other, and how much more or less that may be,
## in metres. The first one is so far that the fog hides it.
const STEPS: Array[float] = [17.5, 13.0, 10.0, 7.5]
const GIVE := 2.0
## It has seen them from there for so many seconds, at least and at most, before it comes closer.
const STANDS := Vector2(5.0, 8.0)
## Seconds until it stands somewhere else, and how long it stays away after somebody has seen it.
const BETWEEN := 1.2
const SHY := Vector2(5.0, 9.0)
## Whoever has looked at it for so many seconds has seen it, and so many are too much for it. After
## so many looks it gives up for now.
const GLANCE := 0.2
const STARE := 1.7
const LOOKS := 3
## It does not follow anybody for longer than so many seconds before it comes for them.
const PATIENCE := 45.0
## It tries so many places each time it thinks, and for so many seconds at each distance. Every
## other one is right ahead of somebody if the fog hides it there, at most so many degrees aside, so
## they walk towards it before they know.
const TRIES := 6
const SEARCHES := 2.5
const AHEAD := 40.0
## If somebody has walked on, it waits for so many seconds whether they come back.
const WAITS := 1.5
## The very first time it only shows itself. So many seconds after somebody has seen it, it is gone.
const SHOWS := 0.9
## Seconds for which it screams, and then comes for somebody. In an alarm it takes longer to give up.
const SCREAMS := 0.95
const HUNTS := 7.0
const HUNTS_IN_ALARM := 13.0
## How close it has to get, how much further its arm goes, how far to its sides, in degrees, and how
## far up.
const REACH := 1.9
const FURTHER := 0.6
const WIDTH := 75.0
const UP := 2.7
## Seconds to get out of its way, for which its arm is dangerous, and until it can strike again.
const WARNS := 0.38
const STRIKES := 0.22
const RECOVERS := 0.35
const PUSH := Vector2(11.0, 4.0)
## While it strikes it still comes along with somebody, in m/s, but not through them, in metres.
const LUNGES := 5.0
const KEEPS_OFF := 1.1
## It stands at the edge of the light for so many seconds, and then it gives up.
const BALKS := 1.4
## How fast it runs off, in m/s, and when it is gone at the latest.
const RUNS_OFF := 11.5
const GONE_AFTER := 2.0
## How fast it turns towards you while it only stands there, in radians per second.
const FOLLOWS := 1.2
## In other games it is gone once nobody has told of it for so many seconds.
const FORGOTTEN := 0.6
## With each friend it takes so much more to get rid of it, as a share.
const FOR_EACH_FRIEND := 0.5
## Between these distances the light around it fails more and more, in metres. How much of it is left
## at worst, how long it does that, and how long it leaves it alone, in seconds.
const DIMS := Vector2(15.0, 6.0)
const LEAVES := Vector2(0.15, 0.6)
const FAILS_FOR := Vector2(0.05, 0.16)
const SPARES := Vector2(0.35, 1.5)
const WHISPERS := -7.0
const WHISPER_REACH := 17.0
## Once it comes, it gets so much louder and higher.
const HURRIES := Vector2(6.0, 1.35)
## Metres between two of its steps while it runs.
const STRIDE := 2.4

## It is somewhere, and not nowhere. It always is in all games but the one that decides, because the
## others only hear of it while it is there.
var is_here := true:
	set(on):
		is_here = on
		visible = on
		if not on:
			for sound: AudioStreamPlayer3D in _sounds():
				sound.stop()
## It only lets somebody see it, and that is all, or it comes without any of that.
var only_shows := false
var comes_at_once := false

var _step := 0
var _looks := 0
var _away_for := 0.0
## Seconds that it has stood at this distance, may stand there, has followed anybody at all, and has
## not seen them any more.
var _stood_for := 0.0
var _stays := STANDS.x
var _follows_for := 0.0
var _lost_for := 0.0
var _stared_for := 0.0
var _was_seen := false
## Seconds until it gives up, and for which the light has kept it back.
var _hunts_for := 0.0
var _balked_for := 0.0
var _is_kept_back := false
var _has_struck := false
var _was_hurt := false
var _light_left := 1.0
var _light_wait := 0.0
var _strides := 0
var _whisper: AudioStreamPlayer3D


func _ready() -> void:
	super()
	_whisper = AudioStreamPlayer3D.new()
	_whisper.stream = preload("res://audio/stalker_loop.wav")
	_whisper.volume_db = WHISPERS
	_whisper.max_distance = WHISPER_REACH
	add_child(_whisper)


func is_awake() -> bool:
	return is_here and super()


## Nothing can hit it while it is nowhere.
func is_safe() -> bool:
	return not is_here


# --- What it does, in the game that decides -------------------------------


## It begins to follow somebody, from nowhere.
func begin() -> void:
	is_here = false
	state = State.LURK


## It does not hide any longer.
func hurry() -> void:
	if is_here and state == State.LURK and prey:
		_come_for(prey)
	else:
		comes_at_once = true
		_away_for = 0.0


## Something else is bad enough already. It only stays if it is after somebody.
func leave_them_alone() -> void:
	if state == State.LURK:
		_leave()


func is_after_somebody() -> bool:
	return is_here and state != State.LURK and state != State.FLEE


func think() -> void:
	_follows_for += THINKS
	if not is_instance_valid(prey) or prey.down:
		prey = _most_alone()
	if prey == null:
		_leave()
	elif not is_here:
		_look_for_a_place()
	elif state == State.LURK:
		_lurk()
	else:
		_aside = lair.keeps_apart(self)
		sees_prey = lair.can_see(self, prey)
		_find_way()


## Whoever has the longest way to a friend.
func _most_alone() -> Fighter:
	var found: Fighter = null
	var most := -1.0
	for who in lair.living:
		var away := INF
		for other in lair.living:
			if other != who:
				away = minf(away, who.position.distance_to(other.position))
		if away > most:
			most = away
			found = who
	return found


func step(delta: float) -> void:
	if is_here:
		_is_kept_back = false
		if state != State.LURK:
			_hunts_for -= delta
		super(delta)


## Somewhere at the right distance, in the dark, from where it can see them, but nobody sees it come.
func _look_for_a_place() -> void:
	_away_for -= THINKS
	if _away_for > 0.0:
		return
	if comes_at_once:
		_stand(lair.place_out_of_sight(prey, position))
		_come_for(prey)
		return
	for i in TRIES:
		var turn := randf() * TAU if i % 2 or _step > 0 else prey.yaw + randf_range(-1.0, 1.0) * deg_to_rad(AHEAD)
		var way := Vector3.FORWARD.rotated(Vector3.UP, turn) * (STEPS[_step] + randf_range(-GIVE, GIVE))
		var at := lair.plan.place_of(FloorPlan.cell_at(prey.position + way))
		if _suits(at):
			_stand(at)
			return
	if _away_for < -SEARCHES:
		_away_for = 0.0
		_step += 1
		if _step >= STEPS.size():
			_leave()


func _suits(at: Vector3) -> bool:
	var its_eyes := at + Vector3.UP * (height() - head_size())
	return lair.plan.is_open(at) and _dares(at) and Trace.is_clear(lair, its_eyes, prey.eyes())\
			and not lair.is_in_view(at + Vector3.UP * height() * 0.5, its_eyes)


func _stand(at: Vector3) -> void:
	position = at
	velocity = Vector3.ZERO
	on_ground = true
	is_here = true
	_was_seen = false
	_stared_for = 0.0
	_lost_for = 0.0
	_face(prey.position - position, 1.0, TAU)
	turn_to(State.LURK)


func _go_away(seconds: float) -> void:
	is_here = false
	_away_for = seconds


func _lurk() -> void:
	var starer := lair.who_stares_at(self)
	_stared_for = maxf(_stared_for + (THINKS if starer else -THINKS), 0.0)
	_was_seen = _was_seen or _stared_for >= GLANCE
	if only_shows and _stared_for >= SHOWS:
		_leave()
	elif _stared_for >= STARE:
		_come_for(starer)
	elif lair.is_watched(self):
		pass
	elif _was_seen:
		_shy_away()
	elif _follows_for >= PATIENCE and not only_shows:
		_come_for(prey)
	elif gap > STEPS[0] + GIVE or not lair.can_see(self, prey):
		_lost_for += THINKS
		if _lost_for >= WAITS:
			_go_away(BETWEEN)
	else:
		_lost_for = 0.0
		_stood_for += THINKS
		if _stood_for >= _stays:
			_come_closer()


## Somebody has looked at it, and then away.
func _shy_away() -> void:
	_looks += 1
	_stood_for = 0.0
	if _looks >= LOOKS:
		_leave()
	else:
		_step = maxi(_step - 1, 0)
		_go_away(randf_range(SHY.x, SHY.y))


func _come_closer() -> void:
	_step += 1
	_stood_for = 0.0
	_stays = randf_range(STANDS.x, STANDS.y)
	only_shows = only_shows and _step < 2
	if _step < STEPS.size():
		_go_away(BETWEEN)
	else:
		_come_for(prey)


func _come_for(who: Fighter) -> void:
	prey = who
	_hunts_for = SCREAMS + (HUNTS_IN_ALARM if lair.is_alarm() else HUNTS)
	_way_age = INF
	turn_to(State.SCREAM)


func _haunt(delta: float) -> void:
	match state:
		State.LURK:
			if prey:
				_face(prey.position - position, delta, FOLLOWS)
		State.SCREAM:
			if prey:
				_face(prey.position - position, delta)
			if clock >= SCREAMS:
				turn_to(State.HUNT)
		State.FLEE:
			_face(_heading(), delta)
			_go(_heading(), RUNS_OFF)
			if clock >= GONE_AFTER or clock > 0.4 and not lair.is_watched(self):
				_leave()


func _hunt(delta: float) -> void:
	if _hunts_for <= 0.0 or _balked_for >= BALKS:
		_run_off()
		return
	_go(_heading(), MonsterKind.SPEED[kind])
	_face(prey.position - position if gap < 4.0 else _heading(), delta)
	if clock > RECOVERS and gap < REACH and sees_prey and absf(prey.position.y - position.y) < UP:
		turn_to(State.WARN)


func _warn(delta: float) -> void:
	_strike_after(delta)
	if clock >= WARNS:
		_has_struck = false
		turn_to(State.ATTACK)


func _attack(delta: float) -> void:
	_strike_after(delta)
	_has_struck = _has_struck or lair.living.any(_gets)
	if clock >= STRIKES:
		if _has_struck:
			_run_off()
		else:
			turn_to(State.HUNT)


func _strike_after(delta: float) -> void:
	if prey:
		_face(prey.position - position, delta, 4.0)
	if gap > KEEPS_OFF:
		_wish = ahead() * LUNGES


func _run_off() -> void:
	look_for(lair.place_out_of_sight(prey, lair.plan.rooms.back().middle) if prey else position)
	turn_to(State.FLEE)


func _there() -> Vector3:
	return goal if state == State.FLEE else super()


## The light keeps it back, but not in an alarm and not once it runs off.
func _dares(at: Vector3) -> bool:
	var dares := state == State.FLEE or not lair.is_lit(at)
	_is_kept_back = _is_kept_back or not dares
	return dares


func _move(delta: float) -> void:
	super(delta)
	if state == State.HUNT and not lair.is_alarm():
		_balked_for = _balked_for + delta if _is_kept_back else 0.0


func _leave() -> void:
	left.emit(_was_hurt)
	vanish()


# --- In every game --------------------------------------------------------


## It is not there any more. Whoever sees that only sees all light go out for a moment.
func vanish() -> void:
	if is_here and lair.is_watched(self):
		lair.blinked.emit()
		Effects.sound(lair, middle(), preload("res://audio/stalker_leaves.wav"), -2.0)
	is_here = false
	lair.monsters.erase(number)
	queue_free()


func follow(now: float, delta: float) -> void:
	super(now, delta)
	if _pictures and now - _pictures[-1].time > FORGOTTEN:
		vanish()


func harm() -> void:
	if state != State.ATTACK:
		return
	for who in lair.own:
		if who not in _got and _gets(who):
			_hurt(who, ahead() * PUSH.x + Vector3.UP * PUSH.y)


func _gets(who: Fighter) -> bool:
	var way := who.position - position
	return _flat(way).length() < REACH + FURTHER and absf(way.y) < UP and ahead().angle_to(_flat(way)) < deg_to_rad(WIDTH)


func _show_change() -> void:
	_whisper.volume_db = WHISPERS if state == State.LURK else WHISPERS + HURRIES.x
	_whisper.pitch_scale = 1.0 if state == State.LURK else HURRIES.y
	match state:
		State.LURK:
			_whisper.play(randf() * _whisper.stream.get_length())
		State.SCREAM:
			say(preload("res://audio/stalker_screams.wav"), 4.0, randf_range(0.95, 1.05))
		State.ATTACK:
			say(preload("res://audio/stalker_strikes.wav"), 1.0, randf_range(0.94, 1.06))
		State.FLEE:
			say(preload("res://audio/stalker_flees.wav"), 1.0, randf_range(0.95, 1.05))


func _process(_delta: float) -> void:
	if int(gait / STRIDE) != _strides and is_awake():
		_strides = int(gait / STRIDE)
		say(preload("res://audio/stalker_step.wav"), -3.0, randf_range(0.9, 1.1))


## Now and then it takes some of the light away, for a moment.
func _physics_process(delta: float) -> void:
	_light_wait -= delta
	if _light_wait <= 0.0:
		var fails := _light_left == 1.0
		_light_left = randf_range(LEAVES.x, LEAVES.y) if fails else 1.0
		var wait := FAILS_FOR if fails else SPARES
		_light_wait = randf_range(wait.x, wait.y)


## How much light there is left at that place because of it.
func light_left(at: Vector3) -> float:
	var close := clampf(inverse_lerp(DIMS.x, DIMS.y, position.distance_to(at)), 0.0, 1.0) if is_here else 0.0
	return lerpf(1.0, _light_left, close)


# --- Hurting it -----------------------------------------------------------


## Whoever shoots at it while it only stands there gets what they ask for.
func _on_hurt(hit: Hit) -> void:
	if state == State.LURK:
		_come_for(hit.shooter)


## Nothing kills it. But this was enough for now.
func die(_hit: Hit) -> void:
	health = most_health()
	if state != State.FLEE:
		_was_hurt = true
		_run_off()


func _fall_in() -> void:
	_was_hurt = true
	_leave()


## The more of you there are, the more it takes.
func most_health() -> float:
	return super() * (1.0 + FOR_EACH_FRIEND * (lair.plan.people - 1))


# --- Where the body is ----------------------------------------------------


## It bends down to run, and stands up straight for everything else.
func _is_bent() -> bool:
	return state in [State.HUNT, State.WARN, State.ATTACK, State.FLEE]


func spine() -> Array[Vector3]:
	if not _is_bent():
		return super()
	return [position + Vector3.UP * thickness(), position + Vector3.UP * 1.7 + ahead() * 0.45]


func head() -> Vector3:
	return position + Vector3.UP * 2.0 + ahead() * 0.8 if _is_bent() else super()
