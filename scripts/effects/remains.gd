class_name Remains
extends RigidBody3D
## One part of a fighter who just fell apart. It tumbles for a moment and shrinks
## away.

const SECONDS := 2.2
const SHRINK := 0.4


## Turns every part of a figure into a piece of its own.
static func scatter(body: PlayerBody, velocity: Vector3, hit: Hit) -> void:
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D"):
		var piece := Remains.new(part)
		body.get_parent().get_parent().add_child(piece)
		piece.global_transform = part.global_transform.orthonormalized()
		piece.reset_physics_interpolation()
		var out := (part.global_position - hit.from).normalized() * 3.0
		piece.linear_velocity = velocity * 0.6 + hit.push * 0.4 + out + _any_way() * 2.5 + Vector3.UP * 2.0
		piece.angular_velocity = _any_way() * 12.0


func _init(part: MeshInstance3D) -> void:
	collision_layer = 0
	collision_mask = PlayerMover.WORLD_LAYER
	var look := MeshInstance3D.new()
	look.mesh = part.mesh
	look.scale = part.scale
	look.material_override = part.material_override.duplicate()
	look.material_override.set_shader_parameter(&"flash", 0.0)
	add_child(look)

	var solid := CollisionShape3D.new()
	if part.mesh is SphereMesh:
		solid.shape = SphereShape3D.new()
		solid.shape.radius = part.mesh.radius
	else:
		solid.shape = CapsuleShape3D.new()
		solid.shape.radius = part.mesh.radius
		solid.shape.height = part.mesh.height
	add_child(solid)

	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.35


func _ready() -> void:
	var look: Node3D = get_child(0)
	var tween := create_tween()
	tween.tween_interval(SECONDS - SHRINK)
	tween.tween_property(look, "scale", look.scale * 0.01, SHRINK)
	tween.tween_callback(queue_free)


static func _any_way() -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
