class_name Actor
extends Friend
## Somebody in a replay. The stage tells them where to be and what to do.

## Which role of the recording they play.
var role := 0
## Whoever watches looks out of their eyes.
var view: PlayerView
var is_from_behind := false

var _is_there := true


## Where they are now. Null if they had not come yet, or were gone.
func follow(now: Snapshot, delta: float) -> void:
	_show_up(now != null)
	if now == null:
		return
	_wait_on(delta)
	if _is_new(now.life):
		_follow(now)
		_begin(now.life)
	elif not down:
		_go_on(now)


## The replay goes on from another moment, before or after this one.
func jump_to(now: Snapshot) -> void:
	life = -1
	guns.stop_loading()
	guns.stop_showing_off()
	_powers.forget_all()
	follow(now, 0.0)
	if now and now.down:
		down = true
		_body.visible = false


## They have been using it for that long when the replay begins.
func keep_using(number: int, from: Vector3, to: Vector3, seconds: float) -> void:
	if seconds < abilities[number].lasts():
		var use := AbilityUse.new(from, to)
		use.number = number
		use.seconds = seconds
		_powers.take_up(use)


## They had stopped using it before that moment, and nobody has to see how.
func leave_off(number: int) -> void:
	_powers.forget(uses.use_of(number))


func leave_off_all() -> void:
	_powers.forget_all()


func is_scoped() -> bool:
	return view.is_scoped() if view else super()


func is_seen_from_behind() -> bool:
	return is_from_behind


func muzzle() -> Vector3:
	return view.muzzle() if view and not view.is_behind() else super()


func free_hand() -> Vector3:
	return view.free_hand() if view and not view.is_behind() else super()


## Nothing hurts them. The recording knows what does.
func take(_hit: Hit) -> void:
	pass


func _physics_process(_delta: float) -> void:
	pass


func _show_up(is_there: bool) -> void:
	if is_there == _is_there:
		return
	_is_there = is_there
	visible = is_there
	if not is_there:
		down = true
		life = -1
