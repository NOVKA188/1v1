class_name DissolvedBody
extends DeadBody
## The beam burns a hole through it, and from there it goes up in sparks and ash, which
## drift on the way the beam went.

const BURNS := 1.0
const REACH := 1.9


func _fall() -> void:
	var at := _struck_at()
	if hit.is_special:
		_knock_head_off()
	_tell(&"burns_from", at)
	_tell(&"seam", 0.09)
	var whole := _stand()
	whole.gravity_scale = 0.0
	whole.linear_damp = 2.5
	whole.linear_velocity = velocity * 0.5 + aim * 1.5
	var tween := _in_time()
	tween.tween_method(func(share: float) -> void: _tell(&"burnt", lerpf(0.12, REACH, share)), 0.0, 1.0, BURNS)
