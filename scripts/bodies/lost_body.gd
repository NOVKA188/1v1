class_name LostBody
extends DeadBody
## Nothing breaks. The clouds swallow the whole figure as it falls on, it sinks into lava,
## and a shark takes it down with it.

## They turn over at most this fast on their way down, in radians a second.
const TUMBLE := 2.5
## Lava takes them in at this speed, in m/s, and most of the speed they had.
const SINKING := 1.5
const STUCK := 0.12
## The same for the shark, once its mouth is shut.
const DRAGGED := 5.5


func _fall() -> void:
	var whole := _gather(looks.keys())
	whole.collision_mask = 0
	if hit.place == DeadlyPlace.Kind.VOID:
		whole.fly(velocity, any_way() * TUMBLE)
		Effects.swallow(self, feet, DeadlyPlace.CLOUD)
		return
	whole.gravity_scale = 0.0
	var slowed := velocity * Vector3(STUCK, 0.0, STUCK)
	if hit.place == DeadlyPlace.Kind.SHARKS:
		whole.fly(slowed)
		_after(Shark.RISES + Shark.SNAPS + Shark.STAYS, whole.fly.bind(Vector3.DOWN * DRAGGED))
		Effects.splash(self, feet, DeadlyPlace.FOAM, DeadlyPlace.WATER[&"glow"], 0.0)
		Shark.jump(self, feet)
	else:
		whole.fly(slowed + Vector3.DOWN * SINKING)
		Effects.splash(self, feet, DeadlyPlace.LAVA_LIGHT)
