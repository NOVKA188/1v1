class_name StruckBody
extends DeadBody
## One heavy blow. In the body, it throws them back several metres in one piece. In the
## head, that flies off. The rest stands there for a moment, drops to its knees and falls
## over.

const HOLE := 0.085
const THROWN := 13.0
const LIFTED := 3.0
const STANDS := 0.35
const KNEELS := 0.38
const TIPS := 3.0


func _fall() -> void:
	if hit.is_special:
		_knock_head_off()
		if on_ground:
			_sink_down()
		else:
			_go_limp()
		return
	var at := _struck_at()
	_tell(&"shot", aim)
	_tell(&"holes", PackedVector4Array([Vector4(at.x, at.y, at.z, HOLE)]))
	var limp := _go_limp()
	for title in limp:
		var share := 1.0 if title == &"Trunk" else 0.45
		limp[title].linear_velocity += (aim * THROWN + Vector3.UP * LIFTED) * share


func _sink_down() -> void:
	var stand := _stand()
	_after(STANDS, func() -> void:
		var limp := _go_limp(stand)
		limp[&"Trunk"].lock_rotation = true
		_after(KNEELS, func() -> void:
			limp[&"Trunk"].lock_rotation = false
			limp[&"Trunk"].angular_velocity = _over(-looks[&"Trunk"].global_basis.z.slide(Vector3.UP)) * TIPS))
