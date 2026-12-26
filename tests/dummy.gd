extends Fighter
## A fighter that does what a test tells it to.

var _jump := false
var _presses: Array[bool] = [false, false]


func jump() -> void:
	_jump = true


func look_at_point(at: Vector3) -> void:
	var way := (at - eyes()).normalized()
	yaw = atan2(-way.x, -way.z)
	pitch = asin(way.y)
	_trigger.aim = way


func hold_fire(on := true) -> void:
	_trigger.fire = on


## The right mouse button, which strikes hard with a blade.
func hold_second(on := true) -> void:
	_trigger.second = on


func take_out(which: int) -> void:
	_trigger.choose = which


## The key of an ability: the first or the second one.
func hold_ability(place: int, on := true) -> void:
	_presses[place] = on
	_keys.held[place] = on
	_keys.aim = _trigger.aim


func hold_latch(on := true) -> void:
	_command.latch = on


func walk(keys: Vector2) -> void:
	_command.move = keys


func _decide(_delta: float) -> void:
	_command.yaw = yaw
	_command.pitch = pitch
	_command.jump_pressed = _jump
	_jump = false
	for place in 2:
		_keys.pressed[place] = _presses[place]
		_presses[place] = false
