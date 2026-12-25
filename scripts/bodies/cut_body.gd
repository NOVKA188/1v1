@abstract
class_name CutBody
extends DeadBody
## Somebody that a blade went right through. What is left between two cuts still hangs
## together. For a moment nothing happens. Then it all slides apart, and the faces of the
## cuts glow until they are cold.

## Parts hang together with this much air between them, like the head and the shoulders.
const GAP := 0.05
## Points along the middle of a part, to find out where a cut goes through it.
const STEPS := 24
## Further away than any part of a body.
const FAR := 1000.0
## Seconds until the faces are cold, and how wide the skin beside them glows at first.
const COOLS := 0.9
const SEAM := 0.03
## Seconds until the blade is through and they fall apart.
const BEAT := 0.07

## Where the cuts go, from the middle of the body: across them, and along them. Whoever did
## it looks right at the middle of them.
var across := Vector3.UP
var along := Vector3.RIGHT
var through := Vector3.ZERO
## How much they bend: metres aside for each square metre along them.
var bend := 0.0


func _fall() -> void:
	_wait_for_the_blade.call_deferred()


## It only starts to move when everything is decided. Whoever holds it may be gone by then.
func _wait_for_the_blade() -> void:
	if is_instance_valid(hit.shooter):
		_come_apart()
	else:
		queue_free()


@abstract func _come_apart() -> void


## Looks at the cut as they do.
func _aim_at(at: Vector3) -> void:
	aim = (at - hit.shooter.eyes()).normalized()
	across = hit.shooter.side_of_cut().slide(aim).normalized()
	if across == Vector3.ZERO:
		# They are right above, and already hold something else.
		across = aim.cross(Vector3.RIGHT).normalized()
	along = across.cross(aim)
	through = at - middle


## Everything between these two cuts, as pieces that still hang together.
func _slice(from: float, to: float) -> Array[Remains]:
	var lines: Dictionary[StringName, PackedVector3Array] = {}
	for title in looks:
		var line := _line(looks[title], from, to)
		if line:
			lines[title] = line
	var slices: Array[Remains] = []
	while lines:
		var group: Array[StringName] = [lines.keys().back()]
		for title in group:
			for other: StringName in lines:
				if other not in group and _touch(title, other, lines):
					group.append(other)
		slices.append(_piece_of(group, lines, Vector2(from, to)))
		for title in group:
			lines.erase(title)
	return slices


func _touch(a: StringName, b: StringName, lines: Dictionary[StringName, PackedVector3Array]) -> bool:
	var near := Geometry3D.get_closest_points_between_segments(lines[a][0], lines[a][1], lines[b][0], lines[b][1])
	return near[0].distance_to(near[1]) < looks[a].mesh.radius + looks[b].mesh.radius + GAP


func _piece_of(group: Array[StringName], lines: Dictionary[StringName, PackedVector3Array], limits: Vector2) -> Remains:
	var at := Vector3.ZERO
	for title in group:
		at += (lines[title][0] + lines[title][1]) * 0.5 / group.size()
	var piece := _piece(Transform3D(Basis.IDENTITY, at))
	for title in group:
		var part := looks[title]
		var look := _copy(part)
		look.set_instance_shader_parameter(&"way_along", _seen_from(part, across))
		look.set_instance_shader_parameter(&"way_across", _seen_from(part, along))
		look.set_instance_shader_parameter(&"limits", Vector4(limits.x, limits.y, -FAR, FAR))
		look.reparent(piece.looks)
		var line := lines[title]
		piece.add_solid(part.mesh.radius, line[0].distance_to(line[1]) + part.mesh.radius * 2.0,
				Transform3D(part.global_basis.orthonormalized(), (line[0] + line[1]) * 0.5 - at))
	piece.reset_physics_interpolation()
	return piece


## How far something is that way, for a point as the part itself sees it.
func _seen_from(part: MeshInstance3D, way: Vector3) -> Vector4:
	var here := part.global_transform.translated(-middle - through)
	return Vector4(here.basis.x.dot(way), here.basis.y.dot(way), here.basis.z.dot(way), here.origin.dot(way))


func _how_far(at: Vector3) -> float:
	var here := at - middle - through
	return here.dot(across) + bend * here.dot(along) ** 2.0


## The line down the middle of a part, as far as it is between two cuts. Nothing if all of
## the part is somewhere else.
func _line(part: MeshInstance3D, from: float, to: float) -> PackedVector3Array:
	var ends := _ends(part)
	var seen := _seen_from(part, across)
	var radius: float = part.mesh.radius * Vector3(seen.x, seen.y, seen.z).length()
	var line := PackedVector3Array()
	var nearest := radius
	for i in STEPS + 1:
		var at := ends[0].lerp(ends[1], float(i) / STEPS)
		var far := _how_far(at)
		var off := maxf(maxf(from - far, far - to), 0.0)
		if off == 0.0:
			line = PackedVector3Array([line[0] if nearest == 0.0 else at, at])
			nearest = 0.0
		elif off < nearest:
			line = PackedVector3Array([at, at])
			nearest = off
	return line


func _cool_down() -> void:
	var cooling := _in_time()
	cooling.tween_interval(BEAT)
	cooling.tween_method(func(heat: float) -> void:
		_tell(&"seam", SEAM * heat)
		_tell(&"inside", color.darkened(0.45).lerp(hit.gun.color, smoothstep(0.0, 0.5, heat))\
				.lerp(Color.WHITE, smoothstep(0.5, 0.95, heat))), 1.0, 0.0, COOLS)
