class_name HurledBody
extends DeadBody
## Thrown high up in one piece, arms and legs spread out. It comes apart up there, or when
## it hits something on the way.

const RISES := 11.0
const SPINS := 9.0
const SECONDS_UP := 0.75


func _fall() -> void:
	var whole := _gather(looks.keys())
	whole.linear_velocity = velocity * 0.5 + aim.slide(Vector3.UP) * 2.0 + Vector3.UP * RISES
	whole.angular_velocity = _over(aim) * SPINS
	_after(SECONDS_UP, _burst.bind(whole))


func _burst(whole: Remains) -> void:
	Effects.burst(self, whole.global_position, Vector3.UP, hit.gun.color, 0.8)
	for title: StringName in looks.keys():
		var piece := _gather([title])
		var out := (piece.global_position - whole.global_position).normalized()
		piece.linear_velocity = whole.linear_velocity + out * randf_range(3.0, 7.0) + Vector3.UP * randf_range(0.0, 3.0)
		piece.angular_velocity = any_way() * 14.0
	pieces.erase(whole)
	whole.queue_free()
