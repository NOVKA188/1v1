class_name Remains
extends RigidBody3D
## One part of a fighter who just fell apart. It tumbles for a moment and shrinks
## away.

const SECONDS := 2.2
const SHRINK := 0.4


## How fast the pieces fly, in m/s, for the lightest hit and what more force adds.
const SPEED := 4.0
const FASTER := 7.0
## Pieces closer than this to your eyes are not drawn, least of all your own.
const IN_YOUR_FACE := 0.9
## Parts longer than this break in two.
const LONG := 0.55
## A head that was hit goes up and away on its own. The rest of the body is slower then.
const HEAD_SPEED := 7.0
const HEAD_RISE := 7.5
const HEADLESS := 0.55


## Turns every part of a figure into pieces of their own, which fly on the way the shot
## went, or away from a blast.
static func scatter(body: PlayerBody, velocity: Vector3, hit: Hit) -> void:
	var arena := body.get_parent().get_parent()
	var force := force_of(hit)
	var lost_head := hit.is_special and not hit.gun is Blade
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D"):
		var is_head := part.mesh is SphereMesh
		for along: float in _pieces(part):
			var piece := Remains.new(part, along)
			arena.add_child(piece)
			piece.global_transform = part.global_transform.orthonormalized().translated_local(Vector3.UP * along)
			piece.reset_physics_interpolation()
			var out := (piece.global_position - hit.from).normalized()
			var speed := (SPEED + FASTER * force) * randf_range(0.6, 1.2) * (HEADLESS if lost_head else 1.0)
			piece.linear_velocity = velocity * 0.6 + hit.push * 0.4 + out * speed\
					+ _any_way() * (1.5 + 2.0 * force) + Vector3.UP * randf_range(1.0, 3.5)
			if is_head and lost_head:
				piece.linear_velocity = velocity * 0.6 + out * HEAD_SPEED + Vector3.UP * HEAD_RISE
				piece.physics_material_override.bounce = 0.65
			piece.angular_velocity = _any_way() * (10.0 + 8.0 * force)


## How hard a hit blows somebody apart: about 0.4 for a light gun and 1.5 for the heaviest.
## Only what the other PCs know as well counts, so it looks the same on all of them.
static func force_of(hit: Hit) -> float:
	return lerpf(0.35, 1.1, hit.gun.heft if hit.gun else 0.0) + (0.25 if hit.is_special else 0.0)


## Where the middle of each piece of a part is, up and down from the middle of the part.
static func _pieces(part: MeshInstance3D) -> Array[float]:
	var is_long: bool = part.mesh is CapsuleMesh and part.mesh.height > LONG
	return [part.mesh.height * -0.25, part.mesh.height * 0.25] if is_long else [0.0]


## Of a long part, only the half that lies this far along it.
func _init(part: MeshInstance3D, along := 0.0) -> void:
	collision_layer = 0
	collision_mask = PlayerMover.WORLD_LAYER
	var look := MeshInstance3D.new()
	look.mesh = part.mesh
	look.visibility_range_begin = IN_YOUR_FACE
	if along:
		look.mesh = part.mesh.duplicate()
		look.mesh.height = part.mesh.height * 0.5 + part.mesh.radius
	look.scale = part.scale
	look.material_override = part.material_override.duplicate()
	look.material_override.set_shader_parameter(&"flash", 0.0)
	PaintSheet.copy_place(part, look, Vector3.UP * along)
	add_child(look)

	var solid := CollisionShape3D.new()
	if look.mesh is SphereMesh:
		solid.shape = SphereShape3D.new()
		solid.shape.radius = look.mesh.radius
	else:
		solid.shape = CapsuleShape3D.new()
		solid.shape.radius = look.mesh.radius
		solid.shape.height = look.mesh.height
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
