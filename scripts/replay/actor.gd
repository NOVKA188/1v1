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
	guns.fire_wait[guns.current] = maxf(guns.fire_wait[guns.current] - delta, 0.0)
	guns.load_left = maxf(guns.load_left - delta, 0.0)
	if _is_new(now.life):
		_follow(now)
		_begin(now.life)
	elif not down:
		_follow(now)


## The replay goes on from another moment, before or after this one.
func jump_to(now: Snapshot) -> void:
	life = -1
	guns.stop_loading()
	follow(now, 0.0)
	if now and now.down:
		down = true
		_body.visible = false


func is_scoped() -> bool:
	return view.is_scoped() if view else super()


func is_seen_from_behind() -> bool:
	return is_from_behind


func muzzle() -> Vector3:
	return view.muzzle() if view and not view.is_behind() else super()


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
