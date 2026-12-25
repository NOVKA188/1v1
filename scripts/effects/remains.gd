class_name Remains
extends RigidBody3D
## A piece of a fighter who just fell apart. It tumbles for a moment and shrinks away.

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
## Whoever falls into the clouds turns over at most this fast, in radians a second.
const TUMBLE := 2.5
## Lava takes them in at this speed, in m/s, and most of the speed they had.
const SINKING := 1.5
const STUCK := 0.12

## All that can be seen of it.
var _looks := Node3D.new()


## Turns every part of a figure into pieces of their own, which fly on the way the shot
## went, or away from a blast.
static func scatter(body: PlayerBody, velocity: Vector3, hit: Hit) -> void:
	if hit.place != DeadlyPlace.Kind.NONE:
		_let_go(body, velocity, hit.place)
		return
	var arena := body.get_parent().get_parent()
	var force := force_of(hit)
	var lost_head := hit.is_special and not hit.gun is Blade
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D"):
		var is_head := part.mesh is SphereMesh
		for along: float in _pieces(part):
			var piece := _loosen(part, arena, along)
			var out := (piece.global_position - hit.from).normalized()
			var speed := (SPEED + FASTER * force) * randf_range(0.6, 1.2) * (HEADLESS if lost_head else 1.0)
			piece.linear_velocity = velocity * 0.6 + hit.push * 0.4 + out * speed\
					+ any_way() * (1.5 + 2.0 * force) + Vector3.UP * randf_range(1.0, 3.5)
			if is_head and lost_head:
				piece.linear_velocity = velocity * 0.6 + out * HEAD_SPEED + Vector3.UP * HEAD_RISE
				piece.physics_material_override.bounce = 0.65
			piece.angular_velocity = any_way() * (10.0 + 8.0 * force)


## Nothing breaks. The clouds swallow the whole figure as it falls on, and it sinks into
## lava.
static func _let_go(body: PlayerBody, velocity: Vector3, place: DeadlyPlace.Kind) -> void:
	var arena := body.get_parent().get_parent()
	var middle := body.global_position + Vector3.UP * PlayerMover.STAND_HEIGHT * 0.5
	var turning := any_way() * TUMBLE if place == DeadlyPlace.Kind.VOID else Vector3.ZERO
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D"):
		var piece := _loosen(part, arena)
		piece.collision_mask = 0
		piece.angular_velocity = turning
		piece.linear_velocity = velocity + turning.cross(piece.global_position - middle)
		if place == DeadlyPlace.Kind.LAVA:
			piece.gravity_scale = 0.0
			piece.linear_velocity = velocity * Vector3(STUCK, 0.0, STUCK) + Vector3.DOWN * SINKING


## A part of a figure on its own, or the half of it that has its middle that far along.
static func _loosen(part: MeshInstance3D, arena: Node, along := 0.0) -> Remains:
	var piece := Remains.new()
	var skin: ShaderMaterial = part.material_override.duplicate()
	skin.set_shader_parameter(&"flash", 0.0)
	var mesh: PrimitiveMesh = _half(part.mesh) if along else part.mesh
	var look := piece.add_look(mesh, skin, Transform3D(Basis.from_scale(part.scale), Vector3.ZERO))
	PaintSheet.copy_place(part, look, Vector3.UP * along)
	piece.add_solid(mesh.radius, mesh.height)
	arena.add_child(piece)
	piece.global_transform = part.global_transform.orthonormalized().translated_local(Vector3.UP * along)
	piece.reset_physics_interpolation()
	return piece


## How hard a hit blows somebody apart: about 0.4 for a light gun and 1.5 for the heaviest.
## Only what the other PCs know as well counts, so it looks the same on all of them.
static func force_of(hit: Hit) -> float:
	return lerpf(0.35, 1.1, hit.gun.heft if hit.gun else 0.0) + (0.25 if hit.is_special else 0.0)


static func any_way() -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))


## Where the middle of each piece of a part is, up and down from the middle of the part.
static func _pieces(part: MeshInstance3D) -> Array[float]:
	var is_long: bool = part.mesh is CapsuleMesh and part.mesh.height > LONG
	return [part.mesh.height * -0.25, part.mesh.height * 0.25] if is_long else [0.0]


static func _half(mesh: CapsuleMesh) -> CapsuleMesh:
	var half: CapsuleMesh = mesh.duplicate()
	half.height = mesh.height * 0.5 + mesh.radius
	return half


func _init() -> void:
	collision_layer = 0
	collision_mask = PlayerMover.WORLD_LAYER
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.35
	add_child(_looks)


func _ready() -> void:
	var tween := create_tween()
	tween.tween_interval(SECONDS - SHRINK)
	tween.tween_property(_looks, "scale", Vector3.ONE * 0.01, SHRINK)
	tween.tween_callback(queue_free)


## Something that can be seen of it, from its middle.
func add_look(mesh: Mesh, skin: Material, place := Transform3D.IDENTITY) -> MeshInstance3D:
	var look := MeshInstance3D.new()
	look.mesh = mesh
	look.material_override = skin
	look.transform = place
	look.visibility_range_begin = IN_YOUR_FACE
	_looks.add_child(look)
	return look


## A ball or a capsule that bumps into things.
func add_solid(radius: float, height: float, place := Transform3D.IDENTITY) -> void:
	var solid := CollisionShape3D.new()
	if height > radius * 2.0:
		solid.shape = CapsuleShape3D.new()
		solid.shape.height = height
	else:
		solid.shape = SphereShape3D.new()
	solid.shape.radius = radius
	solid.transform = place
	add_child(solid)


## Stays where it is for so many seconds, and flies off after that.
func fly_off(speed: Vector3, spin: Vector3, wait: float) -> void:
	freeze = true
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(wait)
	tween.tween_callback(func() -> void:
		freeze = false
		linear_velocity = speed
		angular_velocity = spin)
