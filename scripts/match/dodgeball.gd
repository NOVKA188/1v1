class_name Dodgeball
extends Node3D
## Runs a dodgeball match: brings in one rocket after the other, and ends each of them.
##
## In an online match the game of whoever a rocket is after decides about it: where it is,
## whether they send it back and whether it gets them. That is why nobody is ever hit by
## something that they did not see. Only until it has left whoever sent it back, theirs does,
## because it follows their crosshair so long. The host's game only brings in the next one, and
## ends those that are after somebody who has left.

## There is news of the rocket: where it is by now, whom it is after, or that it is over. If
## it is ours, this game has decided it and the others have to hear of it.
signal went_on(is_ours: bool)

## Where the rockets of an arena come from. Without one it is a little above the middle.
const PLACES := &"rocket_places"
const LIGHTS_UP := preload("res://audio/dodge_serve.wav")
const ABOVE := 1.0
## Everybody has to be back for so many seconds before the next rocket comes.
const BREAK := 1.0
## Ticks from one word about where it is to the next.
const EVERY := 12

var launcher: Launcher
var paths: ArenaPaths
## The one that flies right now, or null.
var rocket: DodgeRocket
## Goes up by two with everything that happens to a rocket, and by one when it leaves whoever
## sent it back. So nothing old that comes in late can undo what is newer. And whoever has sent
## it on before they could hear that it had left has the last word.
var count := 0

var _is_on := false
var _is_host := true
var _wait := 0.0
var _silence := 0
## Whom the next one is after, or null if anybody will do.
var _next: Fighter
var _last := DodgeRocket.Course.new()


## Its rockets belong to that gun, although nobody carries one.
static func launcher_among(guns: Array[Gun]) -> RocketLauncher:
	return guns[guns.find_custom(func(gun: Gun) -> bool: return gun is RocketLauncher)]


## A new match, which may be of another kind. Then no rockets come.
func begin(is_dodgeball: bool, is_host: bool) -> void:
	_is_on = is_dodgeball
	_is_host = is_host
	if is_instance_valid(rocket):
		rocket.free()
	rocket = null
	count = 0
	_next = null
	_wait = BREAK


## Somebody has won.
func stop() -> void:
	_is_on = false
	if is_instance_valid(rocket):
		_put_out()
		went_on.emit(false)


func _physics_process(delta: float) -> void:
	if not _is_on:
		return
	if not is_instance_valid(rocket):
		if _is_host:
			_wait_for_everybody(delta)
	elif _is_ours():
		_silence += 1
		if rocket.has_struck or _is_over():
			_count_on()
			_put_out()
			went_on.emit(true)
		elif _silence >= EVERY:
			_silence = 0
			rocket.look_around()
			went_on.emit(true)


## Where the rocket is and whom it is after, or where it ended.
func course() -> DodgeRocket.Course:
	return rocket.course() if is_instance_valid(rocket) else _last


## Another game has decided this, so many seconds ago.
func hear(which: int, now: DodgeRocket.Course, late := 0.0) -> void:
	if not _is_on or which < count:
		return
	count = which
	_silence = 0
	if now.after:
		if not is_instance_valid(rocket):
			_bring(now)
		rocket.follow(now, late)
	elif is_instance_valid(rocket):
		rocket.global_position = now.at
		_put_out()
	went_on.emit(false)


func _everybody() -> Array[Node]:
	return Nearby.all(Fighter.GROUP, self)


func _is_in(who: Fighter) -> bool:
	return is_instance_valid(who) and not who.down


## Whether this game decides about the rocket right now.
func _is_ours() -> bool:
	var who := rocket.shooter if rocket.is_in_their_hands() else rocket.target
	return who.decides_hits() if is_instance_valid(who) else _is_host


## Something has happened to the rocket.
func _count_on() -> void:
	count = (count / 2 + 1) * 2


## Nobody has to go on once they are out, or once all the others are.
func _is_over() -> bool:
	if not _is_in(rocket.target):
		return true
	var others := _everybody().filter(func(who: Fighter) -> bool: return who != rocket.target)
	return not others.is_empty() and not others.any(_is_in)


# --- From one rocket to the next ------------------------------------------


func _wait_for_everybody(delta: float) -> void:
	var ready := _everybody().filter(func(who: Fighter) -> bool: return _is_in(who) and who.held_left <= 0.0)
	if ready.is_empty() or ready.size() < mini(_everybody().size(), 2):
		_wait = BREAK
		return
	_wait -= delta
	if _wait <= 0.0:
		_serve(_next if is_instance_valid(_next) and _next in ready else ready.pick_random())


## Straight up at first, and then after them.
func _serve(to: Fighter) -> void:
	var first := DodgeRocket.Course.new()
	first.by = to
	first.after = to
	first.at = _place()
	first.velocity = Vector3.UP * DodgeRocket.FIRST_SPEED
	first.age = -DodgeRocket.RISES_FOR
	_count_on()
	_bring(first)
	went_on.emit(true)


func _bring(first: DodgeRocket.Course) -> void:
	rocket = DodgeRocket.new(launcher, first)
	rocket.paths = paths
	rocket.sent_on.connect(_on_sent_on)
	rocket.left.connect(_on_left)
	get_parent().add_child(rocket)
	rocket.place(first.at, first.at)
	if first.age < DodgeRocket.RISES_FOR * -0.5:
		Effects.sound(rocket, first.at, LIGHTS_UP, -5.0)


func _place() -> Vector3:
	var places := Nearby.all(PLACES, self)
	if places:
		return places[0].global_position
	return Trace.line(self, Vector3.UP * 40.0, Vector3.ZERO, null, 0.0, false).point + Vector3.UP * ABOVE


## The game of whoever hit it has the first word about where it goes from there.
func _on_sent_on() -> void:
	if rocket.shooter.decides_hits():
		_count_on()
		_silence = 0
		went_on.emit(true)


## And the last one, because they may have looked somewhere else until it left them.
func _on_left() -> void:
	count += 1
	_silence = 0
	went_on.emit(true)


## The next one is after whoever is to thank for this. Whoever has just been hit has seen
## enough of them for a moment.
func _put_out() -> void:
	_last = rocket.course()
	var out := _last.after
	_last.after = null
	_next = _last.by
	if not _is_in(_next) or _next == out:
		var others := _everybody().filter(func(who: Fighter) -> bool: return _is_in(who) and who != out)
		_next = others.pick_random() if others else null
	_wait = BREAK
	rocket.burn_out()
	rocket = null
