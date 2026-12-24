class_name Effects
## Short-lived shapes that show what shots do. Plain colours only, and nothing
## here changes the game.

const CHIP := 0.045
const MARK := 0.05
const MARK_SECONDS := 4.0
const SCRATCH := Vector3(0.45, 0.01, 0.025)

static var _chip_mesh: BoxMesh
static var _round_mesh: SphereMesh
static var _ring_mesh: TorusMesh
static var _dot_mesh: CylinderMesh
static var _scratch_mesh: BoxMesh
static var _line_mesh: BoxMesh


## A straight line that thins out and is gone.
static func streak(near: Node, from: Vector3, to: Vector3, color: Color, width: float, seconds: float) -> void:
	var length := from.distance_to(to)
	if length < 0.3:
		return
	if _line_mesh == null:
		_line_mesh = BoxMesh.new()
		_line_mesh.size = Vector3.ONE
	var line := _shape(near, _line_mesh, color)
	line.look_at_from_position(from.lerp(to, 0.5), to, _any_side(to - from))
	line.scale = Vector3(width, width, length)
	var tween := line.create_tween()
	tween.tween_method(func(share: float) -> void:
		line.scale = Vector3(width * share, width * share, length), 1.0, 0.05, seconds)
	tween.tween_callback(line.queue_free)


## Chips that fly off a surface, in its own colour.
static func chips(near: Node, at: Vector3, away: Vector3, color: Color, count: int, speed := 5.0) -> void:
	if _chip_mesh == null:
		_chip_mesh = BoxMesh.new()
		_chip_mesh.size = Vector3.ONE * CHIP
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		_chip_mesh.material = material
	var spray := CPUParticles3D.new()
	spray.mesh = _chip_mesh
	spray.amount = count
	spray.one_shot = true
	spray.explosiveness = 1.0
	spray.lifetime = 0.5
	spray.direction = away
	spray.spread = 55.0
	spray.initial_velocity_min = speed * 0.4
	spray.initial_velocity_max = speed
	spray.gravity = Vector3.DOWN * 14.0
	spray.scale_amount_min = 0.5
	spray.scale_amount_max = 1.3
	spray.scale_amount_curve = _shrinking()
	spray.color = color
	_put(near, spray, at)
	spray.finished.connect(spray.queue_free)
	spray.emitting = true


## A dot on the wall where a shot went in.
static func mark(near: Node, at: Vector3, normal: Vector3, color: Color) -> void:
	if _dot_mesh == null:
		_dot_mesh = CylinderMesh.new()
		_dot_mesh.top_radius = MARK
		_dot_mesh.bottom_radius = MARK
		_dot_mesh.height = 0.01
		_dot_mesh.radial_segments = 16
		_dot_mesh.rings = 0
	_leave(_shape(near, _dot_mesh, color), at, normal, 0.0)


## A thin line on the wall where a blade went along.
static func scratch(near: Node, at: Vector3, normal: Vector3, color: Color) -> void:
	if _scratch_mesh == null:
		_scratch_mesh = BoxMesh.new()
		_scratch_mesh.size = SCRATCH
	_leave(_shape(near, _scratch_mesh, color), at, normal, randf_range(-0.6, 0.6))


## Puts something flat on a wall for a while.
static func _leave(shape: MeshInstance3D, at: Vector3, normal: Vector3, turn: float) -> void:
	var side := normal.cross(_any_side(normal)).normalized().rotated(normal, turn)
	shape.global_transform = Transform3D(Basis(side, normal, side.cross(normal)), at)
	var tween := shape.create_tween()
	tween.tween_interval(MARK_SECONDS)
	tween.tween_property(shape, "scale", Vector3.ONE * 0.01, 0.3)
	tween.tween_callback(shape.queue_free)


## A ring of dust that runs out over the floor and settles.
static func ring(near: Node, at: Vector3, normal: Vector3, radius: float, color: Color) -> void:
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.8
		_ring_mesh.outer_radius = 1.0
		_ring_mesh.rings = 40
		_ring_mesh.ring_segments = 6
	var dust := _shape(near, _ring_mesh, color)
	var side := normal.cross(_any_side(normal)).normalized()
	dust.global_transform = Transform3D(Basis(side, normal, side.cross(normal)), at)
	_swell(dust, radius * 0.2, radius, 0.7, 0.45)


## A ball that swells up to the blast's full reach and fades.
static func blast(near: Node, at: Vector3, radius: float, color: Color) -> void:
	if _round_mesh == null:
		_round_mesh = SphereMesh.new()
		_round_mesh.radius = 1.0
		_round_mesh.height = 2.0
		_round_mesh.radial_segments = 32
		_round_mesh.rings = 16
	var seconds := 0.16 + radius * 0.05
	var shell := _shape(near, _round_mesh, color)
	shell.global_position = at
	_swell(shell, radius * 0.2, radius * 0.9, 0.55, seconds)
	var core := _shape(near, _round_mesh, Color.WHITE)
	core.global_position = at
	_swell(core, radius * 0.4, radius * 0.1, 1.0, seconds * 0.6)
	if radius > 2.0:
		chips(near, at, Vector3.UP, color, 18, 11.0)
		var light := OmniLight3D.new()
		light.light_color = color
		light.light_energy = 4.0
		light.omni_range = radius * 2.5
		_put(near, light, at)
		var fade := light.create_tween()
		fade.tween_property(light, "light_energy", 0.0, seconds)
		fade.tween_callback(light.queue_free)


## A sound that stays where it was made. It has its full volume up to a few metres
## away and fades from there.
static func sound(near: Node, at: Vector3, stream: AudioStream, volume_db := 0.0, pitch := 1.0) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.max_db = volume_db
	player.unit_size = 8.0
	player.pitch_scale = pitch * randf_range(0.94, 1.06)
	player.finished.connect(player.queue_free)
	_put(near, player, at)
	player.play()


static func _swell(ball: MeshInstance3D, from: float, to: float, solid: float, seconds: float) -> void:
	var material: StandardMaterial3D = ball.material_override
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tween := ball.create_tween()
	tween.tween_method(func(share: float) -> void:
		ball.scale = Vector3.ONE * lerpf(from, to, ease(share, 0.3))
		material.albedo_color.a = solid * (1.0 - share), 0.0, 1.0, seconds)
	tween.tween_callback(ball.queue_free)


static func _shape(near: Node, mesh: Mesh, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.material_override = material
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_put(near, shape, Vector3.ZERO)
	return shape


## Beside a fighter, not on them, so it stays behind when they move on.
static func _put(near: Node, what: Node3D, at: Vector3) -> void:
	what.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	near.get_parent().add_child(what)
	what.global_position = at


static func _any_side(way: Vector3) -> Vector3:
	return Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT


static func _shrinking() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	return curve
