extends Fighter
## A fighter that does what a test tells it to.

var _jump := false


func jump() -> void:
	_jump = true


func look_at_point(at: Vector3) -> void:
	var way := (at - eyes()).normalized()
	yaw = atan2(-way.x, -way.z)
	pitch = asin(way.y)
	_trigger.aim = way


func hold_fire(on := true) -> void:
	_trigger.fire = on


func take_out(which: int) -> void:
	_trigger.choose = which


func _decide(_delta: float) -> void:
	_command.yaw = yaw
	_command.pitch = pitch
	_command.jump_pressed = _jump
	_jump = false
