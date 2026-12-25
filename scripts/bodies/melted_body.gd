class_name MeltedBody
extends DeadBody
## It gets so hot that it melts as soon as it stands on something, and sinks into a puddle.

const MELTS := 1.0
## It is white at first, and has the colour of the weapon after so many seconds.
const COOLS := 0.35
const WARM := 0.42
const DROPS := 2.4
## How large the puddle gets, in metres from its middle, and how smooth its edge is.
const PUDDLE := 0.62
const LINE := 0.018
const CORNERS := 40

var _whole: Remains


func _fall() -> void:
	_flash(Effects.blow, middle, 0.5)
	_whole = _stand()
	_whole.gravity_scale = DROPS
	_in_time().tween_method(func(heat: float) -> void: _tell(&"heat", heat), 1.0, WARM, COOLS)


func _physics_process(_delta: float) -> void:
	var below := _floor_below(_whole.global_position + feet - middle, Vector3.UP)
	if below.is_empty():
		return
	set_physics_process(false)
	_whole.freeze = true
	var up: Vector3 = below.normal
	_tell(&"ground", Vector4(up.x, up.y, up.z, up.dot(below.position)))
	_tell(&"stands_at", below.position)
	_in_time().tween_method(func(melted: float) -> void: _tell(&"melted", melted), 0.0, 1.0, MELTS)
	_spill(below.position, up)


func _floor_below(at: Vector3, up: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(at + up * 0.4, at - up * 0.3, PlayerMover.WORLD_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(ray)


## A flat puddle with a wobbly edge. It ends where the floor does.
func _spill(at: Vector3, up: Vector3) -> void:
	var puddle := _piece(Transform3D(Basis(Quaternion(Vector3.UP, up)), at + up * 0.01))
	puddle.freeze = true
	var turn := randf() * TAU
	var edge := PackedVector3Array()
	for i in CORNERS:
		var angle := TAU * i / CORNERS
		var far := PUDDLE * (1.0 + 0.13 * sin(angle * 3.0 + turn) + 0.09 * sin(angle * 5.0 - turn * 2.0))
		var way := Vector3.RIGHT.rotated(Vector3.UP, angle)
		while far > 0.1 and _floor_below(puddle.global_transform * (way * far), up).is_empty():
			far *= 0.8
		edge.append(way * far)
	puddle.looks.add_child(pour(edge, LINE, 0.0, Color.WHITE))
	puddle.looks.add_child(pour(edge, 0.0, 0.005, hit.gun.color))
	puddle.looks.scale = Vector3.ONE * 0.2
	_in_time().tween_property(puddle.looks, "scale", Vector3.ONE, MELTS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


## One flat shape of a puddle, that much wider than its edge.
static func pour(edge: PackedVector3Array, wider: float, high: float, tint: Color) -> MeshInstance3D:
	var shape := ImmediateMesh.new()
	shape.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in edge.size():
		for corner: Vector3 in [Vector3.ZERO, edge[(i + 1) % edge.size()], edge[i]]:
			shape.surface_add_vertex(corner + corner.normalized() * wider + Vector3.UP * high)
	shape.surface_end()
	var look := MeshInstance3D.new()
	look.mesh = shape
	look.material_override = StandardMaterial3D.new()
	look.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.material_override.albedo_color = tint
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return look
