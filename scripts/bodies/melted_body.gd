class_name MeltedBody
extends DeadBody
## It gets so hot that it melts, and sinks into a puddle.

const LATEST := 0.35
const MELTS := 1.15

var _stand_in: Remains
var _starts := false


func _fall() -> void:
	_stand_in = _stand()
	_stand_in.gravity_scale = 2.4
	_tell(&"heat", 1.0)
	var heating := _in_time()
	heating.tween_method(func(heat: float) -> void: _tell(&"heat", heat), 1.0, 0.34, 0.35)
	heating.tween_method(func(heat: float) -> void: _tell(&"heat", heat), 0.34, 0.42, 1.0)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_stand_in):
		return
	var feet := _stand_in.global_position + Vector3.DOWN * PlayerMover.STAND_HEIGHT * 0.5
	var below := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.5, feet + Vector3.DOWN * 0.4, PlayerMover.WORLD_LAYER)
	var found := get_world_3d().direct_space_state.intersect_ray(below)
	if found:
		var up: Vector3 = found.normal
		_tell(&"ground", Vector4(up.x, up.y, up.z, up.dot(found.position)))
		_tell(&"stands_at", found.position)
		if not _starts:
			_starts = true
			var melting := _in_time()
			melting.tween_interval(0.08)
			melting.tween_method(func(share: float) -> void: _tell(&"melted", share), 0.0, 1.0, MELTS).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
