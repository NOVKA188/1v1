class_name StruckBody
extends DeadBody
## One heavy blow. In the body, it throws them back several metres in one piece. In the
## head, that flies off. The rest stands there for a moment, drops to its knees and falls
## over.

const HOLE := 0.085
const THROWN := 13.0
const LIFTED := 3.0
## Arms and legs come after.
const LATE := 0.45
const STANDS := 0.35
const KNEELS := 0.38
const TIPS := 3.0


func _fall() -> void:
	var at := _struck_at()
	_flash(Effects.blow, middle + at, 1.0)
	if hit.is_special:
		_knock_head_off()
		_sink_down()
		return
	_tell(&"shot", aim)
	_tell(&"holes", PackedVector4Array([Vector4(at.x, at.y, at.z, HOLE)]))
	var limp := _go_limp()
	for title in limp:
		limp[title].linear_velocity += (aim * THROWN + Vector3.UP * LIFTED) * (1.0 if title == &"Trunk" else LATE)


func _sink_down() -> void:
	if not on_ground:
		_go_limp()
		return
	var stand := _stand()
	_after(STANDS, func() -> void: _kneel(stand, -looks[&"Trunk"].global_basis.z, KNEELS, TIPS))
