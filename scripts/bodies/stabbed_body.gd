class_name StabbedBody
extends DeadBody
## Many quick stabs. It stays whole, sinks to its knees and tips over forwards.

const STABS := 6
const PAUSE := 0.065
## How wide each stab is, how many times as long as that, and how wide it glows.
const WIDE := 0.022
const SLIM := 3.2
const SEAM := 0.02
const PUSHES := 1.4
const KNEELS := 0.36
const TIPS := 3.6

var _holes := PackedVector4Array()


func _fall() -> void:
	aim = hit.shooter.look().slide(Vector3.UP).normalized()
	_holes.resize(STABS)
	_tell(&"shot", aim)
	_tell(&"slim", SLIM)
	_tell(&"seam", SEAM)
	var stand := _stand()
	for i in STABS:
		_after(PAUSE * i, _stab.bind(i, stand))
	_after(PAUSE * (STABS + 1), func() -> void:
		if on_ground:
			_kneel(stand, -aim, KNEELS, TIPS)
		else:
			_go_limp(stand))


## Every one makes them jerk. The last one is the deepest.
func _stab(number: int, stand: Remains) -> void:
	var side := aim.cross(Vector3.UP)
	var at := looks[&"Trunk"].position + side * randf_range(-0.16, 0.16) + Vector3.UP * randf_range(-0.2, 0.33)
	_holes[number] = Vector4(at.x, at.y, at.z, WIDE)
	_tell(&"holes", _holes)
	stand.linear_velocity = velocity * 0.4 + aim * PUSHES
	stand.looks.rotation = _over(aim) * 0.1 + Vector3.UP * randf_range(-0.12, 0.12)
	_in_time().tween_property(stand.looks, "rotation", Vector3.ZERO, PAUSE)
	if is_own:
		return
	var where := stand.global_position + at - aim * PlayerMover.RADIUS * 0.5
	if number == STABS - 1:
		Effects.prick(self, where, aim, color, hit.gun.color)
	else:
		Effects.slit(self, where, side.rotated(aim, number * Gun.GOLDEN_TURN) * 0.75, hit.gun.color, 0.045, 0.16)
		Effects.sparks(self, where + aim * PlayerMover.RADIUS, aim, hit.gun.color, 5, 12.0, 14.0, 0.2)
