class_name LostBody
extends DeadBody
## Nothing breaks. The clouds swallow the whole figure as it falls on, and it sinks into
## lava.

## They turn over at most this fast on their way down, in radians a second.
const TUMBLE := 2.5
## Lava takes them in at this speed, in m/s, and most of the speed they had.
const SINKING := 1.5
const STUCK := 0.12


func _fall() -> void:
	var whole := _gather(looks.keys())
	whole.collision_mask = 0
	if hit.place == DeadlyPlace.Kind.VOID:
		whole.fly(velocity, any_way() * TUMBLE)
		Effects.swallow(self, feet, DeadlyPlace.CLOUD)
	else:
		whole.gravity_scale = 0.0
		whole.fly(velocity * Vector3(STUCK, 0.0, STUCK) + Vector3.DOWN * SINKING)
		Effects.splash(self, feet, DeadlyPlace.LAVA_LIGHT)
