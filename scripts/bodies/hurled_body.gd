class_name HurledBody
extends DeadBody
## Thrown high up in one piece, arms and legs spread out. It comes apart up there, or when
## it hits something on the way.

const RISES := 11.0
const SPINS := 9.0
const SECONDS_UP := 0.75
## Until then, it may still touch the floor.
const LEAVES := 0.2
## Where arms and legs point, to the side and up, and how long they take.
const STAR := {
	&"UpperArmL": Vector2(-1.0, 0.7), &"UpperArmR": Vector2(1.0, 0.7), &"ThighL": Vector2(-0.6, -1.0), &"ThighR": Vector2(0.6, -1.0),
}
const SPREADS := 0.16


func _fall() -> void:
	Effects.leftovers(self, middle, aim, color, 0.8)
	var whole := _gather(looks.keys())
	_spread(whole)
	whole.linear_velocity = velocity * 0.5 + aim.slide(Vector3.UP) * 2.0 + Vector3.UP * RISES
	whole.angular_velocity = _over(aim) * SPINS
	_after(SECONDS_UP, _come_apart.bind(whole))
	_after(LEAVES, func() -> void:
		whole.contact_monitor = true
		whole.max_contacts_reported = 1
		whole.body_entered.connect(func(_what: Node) -> void: _come_apart.call_deferred(whole)))


func _spread(whole: Remains) -> void:
	var shoulders := [_ends(looks[&"UpperArmL"])[0], _ends(looks[&"UpperArmR"])[0]]
	var hips := [_ends(looks[&"ThighL"])[0], _ends(looks[&"ThighR"])[0]]
	var side: Vector3 = (shoulders[1] - shoulders[0]).normalized()
	var up: Vector3 = (shoulders[0] + shoulders[1] - hips[0] - hips[1]).normalized()
	var tween := _in_time().set_parallel()
	for title: StringName in STAR:
		var way: Vector3 = (side * STAR[title].x + up * STAR[title].y).normalized()
		var from := _ends(looks[title])[0]
		for part: StringName in [title, ARMS.merged(LEGS)[title]]:
			var ends := _ends(looks[part])
			var bone := ends[1] - ends[0]
			var goal := Transform3D(Basis(Quaternion(bone.normalized(), way)) * looks[part].global_basis, from + way * bone.length() * 0.5)
			tween.tween_property(looks[part], "transform", whole.looks.global_transform.affine_inverse() * goal, SPREADS)
			from += way * bone.length()


func _come_apart(whole: Remains) -> void:
	if whole not in pieces:
		return
	_flash(Effects.burst, whole.global_position, 0.8)
	for title: StringName in looks:
		var piece := _gather([title])
		var out := (piece.global_position - whole.global_position).normalized()
		piece.fly(whole.linear_velocity + out * randf_range(3.0, 7.0) + Vector3.UP * randf_range(0.0, 3.0), any_way() * 14.0)
	pieces.erase(whole)
	whole.queue_free()
