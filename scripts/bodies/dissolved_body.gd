class_name DissolvedBody
extends DeadBody
## The beam burns a hole through it, and from there it goes up in sparks and ash, which
## drift on the way the beam went.

const BURNS := 1.1
## The hole is this wide at once, and this wide when nothing is left, in metres.
const HOLE := 0.12
const REACH := 1.55
const SEAM := 0.09
## Ash leaves in so many batches, with so many flakes from each part.
const BATCHES := 6
const FLAKES := 14


func _fall() -> void:
	var at := _struck_at()
	if hit.is_special:
		_knock_head_off()
	_tell(&"burns_from", at)
	_tell(&"seam", SEAM)
	var whole := _stand()
	whole.gravity_scale = 0.0
	whole.linear_damp = 2.5
	whole.linear_velocity = velocity * 0.5 + aim * 1.5
	_in_time().tween_method(func(burnt: float) -> void: _tell(&"burnt", burnt), HOLE, REACH, BURNS)

	var places := _all_over(at)
	var batch := ceili(float(places.size()) / BATCHES)
	for i in BATCHES:
		_after(BURNS * 0.8 * i / BATCHES, func() -> void:
			Effects.ash(self, whole.global_transform * places.slice(i * batch, (i + 1) * batch), aim, hit.gun.color))


## Points everywhere on the figure, the closest to that one first.
func _all_over(at: Vector3) -> PackedVector3Array:
	var places: Array[Vector3] = []
	for look: MeshInstance3D in looks.values():
		var ends := _ends(look)
		for i in FLAKES:
			places.append(ends[0].lerp(ends[1], randf()) + any_way().normalized() * look.mesh.radius - middle)
	places.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(at) < b.distance_to(at))
	return PackedVector3Array(places)
