class_name Halves
## Somebody that a sword went right through. What is left on either side of the cut still
## hangs together. For a moment nothing happens. Then the two slide apart, and the faces of
## the cut glow until they are cold.

const SKIN := preload("res://scripts/effects/cut_skin.gdshader")
const OUTLINE := preload("res://scripts/effects/cut_outline.gdshader")
const THROUGH := preload("res://audio/katana_through.wav")
## Parts hang together with this much air between them, like the head and the shoulders.
const GAP := 0.05
## Corners of the face that the cut leaves on each part. They are searched for in so many
## steps, each of which halves the mistake.
const CORNERS := 32
const STEPS := 9
## The cut never gets closer to the ends of the trunk than this share of it, or one of the
## halves would not be much.
const MARGIN := 0.25
## Seconds until the faces are cold, and how wide the skin beside them glows at first.
const COOLS := 0.9
const SEAM := 0.03

## Seconds until the sword is through and they fall apart.
const BEAT := 0.07
## How fast they fly then, in m/s: away from the sword, from the other half and along the
## cut. And how fast they fall over, in radians per second.
const PUSHED := 2.6
const APART := 2.0
const ALONG := 1.6
const FALLS := 3.2
## Arms and legs that were cut off spin on their own.
const LIMB := 2
const SPINS := 8.0


static func cut(body: PlayerBody, velocity: Vector3, hit: Hit) -> void:
	var trunk: MeshInstance3D = body.get_node("Torso/Trunk")
	var ends := trunk.global_transform * _ends(trunk)
	var eye := hit.shooter.eyes()
	# It goes through the trunk where they aimed, or as close to that as it can.
	var middle := Geometry3D.get_closest_points_between_segments(ends[0].lerp(ends[1], MARGIN),
			ends[1].lerp(ends[0], MARGIN), eye, eye + hit.shooter.look() * eye.distance_to(ends[0]))[0]
	# Whoever did it looks right along the cut.
	var aim := (middle - eye).normalized()
	var side := hit.shooter.side_of_cut().slide(aim).normalized()
	var along := side.cross(aim)
	var color: Color = trunk.material_override.get_shader_parameter(&"color")
	var skin := _skin(color, hit.gun.color)
	Painting.copy(trunk.material_override, skin)
	var inside := StandardMaterial3D.new()
	inside.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for way: float in [1.0, -1.0]:
		var plane := Plane(side * way, middle)
		for group in _groups(body.find_children("*", "MeshInstance3D"), plane):
			var piece := _piece(body.get_parent().get_parent(), group, plane, skin, inside)
			var off := (side * APART + along * ALONG) * way
			var speed := velocity * 0.6 + hit.push * 0.4 + aim * PUSHED + off + Vector3.UP * randf_range(1.5, 2.5)
			var spin := Vector3.UP.cross(off).normalized() * FALLS\
					+ Remains.any_way() * (SPINS if group.size() <= LIMB else 1.0)
			piece.fly_off(speed, spin, BEAT)

	var cooling := body.create_tween()
	cooling.tween_interval(BEAT)
	if not body.shadow_only:
		cooling.tween_callback(Effects.slice.bind(body.get_parent(), middle, along, color, hit.gun.color))
		cooling.tween_callback(Effects.sound.bind(body.get_parent(), middle, THROUGH, -8.0))
	cooling.tween_method(func(heat: float) -> void:
		skin.set_shader_parameter(&"seam", SEAM * heat)
		inside.albedo_color = color.darkened(0.45).lerp(hit.gun.color, smoothstep(0.0, 0.5, heat))\
				.lerp(Color.WHITE, smoothstep(0.5, 0.95, heat)), 1.0, 0.0, COOLS)


## Shows the skin once where nobody can see it, for the same reason as Effects.
static func warm_up(near: Node, at: Vector3) -> void:
	var sample := MeshInstance3D.new()
	sample.mesh = CapsuleMesh.new()
	sample.material_override = _skin(Color.WHITE, Color.WHITE)
	sample.position = at
	near.get_parent().add_child(sample)
	sample.create_tween().tween_callback(sample.queue_free).set_delay(0.1)


static func _skin(color: Color, glow: Color) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = SKIN
	skin.set_shader_parameter(&"color", color)
	skin.set_shader_parameter(&"glow", glow)
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE
	skin.next_pass = outline
	return skin


## Those parts of a body that reach over to that side of the cut, sorted into those that
## still hang together there.
static func _groups(parts: Array[Node], plane: Plane) -> Array[Array]:
	var lines := {}
	for part: MeshInstance3D in parts:
		var line := _line(part, plane)
		if line:
			lines[part] = line
	var left := lines.keys()
	var groups: Array[Array] = []
	while left:
		var group := [left.pop_back()]
		for part: MeshInstance3D in group:
			for other: MeshInstance3D in left.duplicate():
				if _distance(lines[part], lines[other]) < part.mesh.radius + other.mesh.radius + GAP:
					group.append(other)
					left.erase(other)
		groups.append(group)
	return groups


static func _distance(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var nearest := Geometry3D.get_closest_points_between_segments(a[0], a[1], b[0], b[1])
	return nearest[0].distance_to(nearest[1])


## One piece out of what is left of these parts.
static func _piece(arena: Node, group: Array, plane: Plane, skin: Material, inside: Material) -> Remains:
	var piece := Remains.new()
	arena.add_child(piece)
	for part: MeshInstance3D in group:
		piece.global_position += part.global_position / group.size()
	piece.reset_physics_interpolation()
	var here := piece.global_transform.affine_inverse()
	var corners := PackedVector3Array()
	for part: MeshInstance3D in group:
		var side := part.global_transform.affine_inverse() * plane
		var look := piece.add_look(part.mesh, skin, here * part.global_transform)
		look.set_instance_shader_parameter(&"side", Vector4(side.x, side.y, side.z, side.d))
		PaintSheet.copy_place(part, look)
		var line := _line(part, plane)
		piece.add_solid(part.mesh.radius, line[0].distance_to(line[1]) + part.mesh.radius * 2.0,
				here * Transform3D(part.global_basis.orthonormalized(), (line[0] + line[1]) * 0.5))
		corners.append_array(here * part.global_transform * _face(part, side))
	if corners:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = corners
		var face := ArrayMesh.new()
		face.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		piece.add_look(face, inside)
	return piece


## The two ends of the line down the middle of a part, seen from the part.
static func _ends(part: MeshInstance3D) -> PackedVector3Array:
	var half: Vector3 = Vector3.UP * (part.mesh.height * 0.5 - part.mesh.radius)
	return [-half, half]


## That line, as far as it is on that side of the cut. Nothing if the whole part is on the
## other side.
static func _line(part: MeshInstance3D, plane: Plane) -> PackedVector3Array:
	var side := part.global_transform.affine_inverse() * plane
	var ends := _ends(part)
	var heights := [side.distance_to(ends[0]), side.distance_to(ends[1])]
	if maxf(heights[0], heights[1]) < -part.mesh.radius:
		return []
	var from := 0.0 if heights[0] >= 0.0 else clampf(inverse_lerp(heights[0], heights[1], 0.0), 0.0, 1.0)
	var to := 1.0 if heights[1] >= 0.0 else clampf(inverse_lerp(heights[0], heights[1], 0.0), 0.0, 1.0)
	return part.global_transform * PackedVector3Array([ends[0].lerp(ends[1], from), ends[0].lerp(ends[1], to)])


## The face that the cut leaves on a part, as triangles around its middle. Both are seen
## from the part. Nothing if the cut missed it.
static func _face(part: MeshInstance3D, side: Plane) -> PackedVector3Array:
	var radius: float = part.mesh.radius
	var ends := _ends(part)
	var heights := [side.distance_to(ends[0]), side.distance_to(ends[1])]
	if minf(heights[0], heights[1]) > radius or maxf(heights[0], heights[1]) < -radius:
		return []
	# Halfway along where the line down its middle is close enough to the cut.
	var from := clampf(inverse_lerp(heights[0], heights[1], -radius), 0.0, 1.0)
	var to := clampf(inverse_lerp(heights[0], heights[1], radius), 0.0, 1.0)
	var middle := side.project(ends[0].lerp(ends[1], (from + to) * 0.5))
	var way := side.normal.cross(Vector3.UP if absf(side.normal.y) < 0.9 else Vector3.RIGHT).normalized()
	var corners := PackedVector3Array()
	for i in CORNERS + 1:
		var out := way.rotated(side.normal, TAU * i / CORNERS)
		var inner := 0.0
		var outer: float = part.mesh.height
		for step in STEPS:
			var probe := (inner + outer) * 0.5
			var at := middle + out * probe
			if at.distance_to(Geometry3D.get_closest_point_to_segment(at, ends[0], ends[1])) < radius:
				inner = probe
			else:
				outer = probe
		corners.append(middle + out * inner)
	var triangles := PackedVector3Array()
	for i in CORNERS:
		triangles.append_array([middle, corners[i], corners[i + 1]])
	return triangles
