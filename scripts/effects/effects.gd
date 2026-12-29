class_name Effects
## Short-lived shapes that show what shots do. Plain colours only, and nothing
## here changes the game.

const CHIP := 0.045
const MARK := 0.05
const MARK_SECONDS := 4.0
const SCRATCH := Vector3(0.45, 0.01, 0.025)
const SPARK := Vector3(0.022, 0.2, 0.022)
## Balls and rings closer to the camera than this fade out, so that nothing that goes
## off in your face takes your sight.
const TOO_CLOSE := 0.8
const CLOSE := 2.4
const BEAM := preload("res://scripts/effects/rail_beam.gdshader")
const BEAM_SECONDS := 0.75
const SLIT := preload("res://scripts/effects/slit.gdshader")
## A band that somebody leaves behind is one, too. It is thickest close to where they are, and
## stays as open as a slit of this age.
const BAND_LEAN := 2.5
const BAND_AGE := 0.3
const STAR_SHAPE := preload("res://scripts/effects/star.gdshader")
const SMOKE := Color("2b2d36")
## How big a star is, however far away it is: metres for each metre from the camera.
const STAR := 0.16
const STAR_SECONDS := 0.7
## Seconds for which the graphics card gets to see everything before a fight. It has to be
## several pictures even on a slow computer, where a picture counts for up to 0.13 seconds.
const WARM_UP := 0.4
## That happens so many metres below the map, where nobody can see it, in a picture of so many
## pixels.
const BELOW := 500.0
const SMALL := Vector2i(64, 64)

static var _chip_mesh: BoxMesh
static var _round_mesh: SphereMesh
static var _dot_mesh: CylinderMesh
static var _scratch_mesh: BoxMesh
static var _line_mesh: BoxMesh
static var _spark_mesh: BoxMesh
static var _puff_mesh: SphereMesh
static var _ring_mesh: TorusMesh
static var _beam_mesh: QuadMesh
## What all shapes are made of. The meshes keep these two in use. Otherwise Godot forgets
## how to draw them when no shape is left, and has to stop for a moment to find out again.
static var _plain: StandardMaterial3D
static var _fading: StandardMaterial3D


## Shows everything once in a small picture that nobody sees. Otherwise the game would stop
## for a moment when it needs something for the first time, in the middle of a fight. The
## graphics card only learns what is in a picture, and somebody who plays may look anywhere.
static func warm_up(near: Fighter) -> void:
	var at := Vector3.DOWN * BELOW
	var camera := Camera3D.new()
	camera.position = at + Vector3.BACK * 8.0
	_open_small_view(near.get_parent(), camera).add_child(FirstLook.new())
	streak(near, at, at + Vector3.FORWARD, Color.WHITE, 0.02, WARM_UP)
	beam(near, at, at + Vector3.FORWARD, Color.WHITE)
	burn(near, at, Vector3.UP, Color.WHITE, Color.WHITE, 1.0)
	scratch(near, at, Vector3.UP, Color.WHITE)
	burst(near, at, Vector3.UP, Color.WHITE, 1.0)
	slice(near, at, Vector3.RIGHT, Color.WHITE, Color.WHITE)
	blast(near, at, 3.0, Color.WHITE)
	splash(near, at, Color.WHITE)
	star(near, at, Color.WHITE)
	Shark.jump(near, at)
	var corners := PackedVector3Array([Vector3.LEFT, Vector3.FORWARD, Vector3.RIGHT])
	_show_for_a_moment(near, MeltedBody.pour(corners, 0.0, 0.0, Color.WHITE), at)
	_show_for_a_moment(near, Rescue.new_ring(Color.WHITE), at)
	_show_for_a_moment(near, ThrownHead.new_look(), at)
	_show_for_a_moment(near, Shards.new(1.0, 1.0, Vector3.ZERO, true), at)
	var wave := GhostLight.new()
	wave.spread(at, 1.0, 1.0, 1.0)
	_show_for_a_moment(near, wave, at)
	var glass := ShaderMaterial.new()
	glass.shader = PlayerBody.GLASS
	var thread := ShaderMaterial.new()
	thread.shader = GrappleLine.SHADER
	for sample: Array in [
		[CapsuleMesh.new(), DeadBody.new_skin()], [CapsuleMesh.new(), glass],
		[CapsuleMesh.new(), PlayerBody.SEEN_THROUGH], [BoxMesh.new(), thread], [SphereMesh.new(), thread],
		[QuadMesh.new(), GreatEye.new_look()], [QuadMesh.new(), Beyond.new_look()], [PlaneMesh.new(), HoleEye.new_look()],
		[QuadMesh.new(), LidEye.new_look()],
		[WayOut.shape_of(corners, PackedVector2Array([Vector2.ONE, Vector2.ONE, Vector2.ONE])), WayOut.new_look()],
	]:
		var look := MeshInstance3D.new()
		look.mesh = sample[0]
		look.material_override = sample[1]
		_show_for_a_moment(near, look, at)
	for gun in near.arsenal:
		_show_gun(near, gun, at, glass)


## In use, in the hands of somebody cloaked, and in your own while you are.
static func _show_gun(near: Node, gun: Gun, at: Vector3, glass: ShaderMaterial) -> void:
	var models: Array[GunModel] = []
	for i in 3:
		models.append(gun.model.instantiate())
		_show_for_a_moment(near, models[i], at)
	models[0].show_use(gun, WARM_UP)
	models[1].turn_into(glass)
	GunModel.fade(models[2], 0.5)
	if gun is Launcher:
		_show_for_a_moment(near, gun.shot_model.instantiate(), at)


## The same for a place with everything in it, seen from straight above. It does not matter that
## the ceiling hides the rest.
static func look_over(place: Node3D, all: AABB) -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(all.size.x, all.size.z)
	camera.far = all.size.y + 2.0
	camera.position = all.get_center() + Vector3.UP * (all.size.y * 0.5 + 1.0)
	camera.rotation.x = -PI * 0.5
	_open_small_view(place, camera)


## The graphics card has to draw it like the big one, or it would learn something else.
static func _open_small_view(near: Node, camera: Camera3D) -> SubViewport:
	var view := SubViewport.new()
	view.size = SMALL
	view.msaa_3d = near.get_viewport().msaa_3d
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.add_child(camera)
	near.add_child(view)
	_take_away_soon(view)
	return view


static func _show_for_a_moment(near: Node, what: Node3D, at: Vector3) -> void:
	_put(near, what, at)
	_take_away_soon(what)


## Also while the menu stops the match, because it costs something for as long as it is there.
static func _take_away_soon(what: Node) -> void:
	what.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_callback(what.queue_free).set_delay(WARM_UP)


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


## The beam of the rail gun, which hangs in the air for a moment and falls apart.
static func beam(near: Node, from: Vector3, to: Vector3, color: Color) -> void:
	_age(_strip(near, BEAM, from, to - from, color), BEAM_SECONDS, BEAM_SECONDS)


## What hangs in the air where a blade went right through somebody. That is its middle, and
## it is as long as the way.
static func slit(near: Node, middle: Vector3, way: Vector3, color: Color, width: float, seconds: float) -> void:
	var strip := _strip(near, SLIT, middle, way, color)
	strip.material_override.set_shader_parameter(&"width", width)
	_age(strip, 1.0, seconds)


## A band of light for somebody to leave behind. Whoever puts it into the arena stretches it from
## one place to the next, and lets it fade.
static func new_band(color: Color, width: float) -> MeshInstance3D:
	var band := _new_strip(SLIT, Vector3.ZERO, color)
	band.material_override.set_shader_parameter(&"width", width)
	band.material_override.set_shader_parameter(&"lean", BAND_LEAN)
	fade(band, 0.0)
	return band


static func stretch(band: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	_lay(band, to - from)
	band.global_position = from.lerp(to, 0.5)


## From 0, as long as it is as bright as ever, to 1 once it is gone.
static func fade(band: MeshInstance3D, share: float) -> void:
	band.material_override.set_shader_parameter(&"age", lerpf(BAND_AGE, 1.0, share))


## Something lights up far away in the sky.
static func star(near: Node, at: Vector3, color: Color) -> void:
	var camera := near.get_viewport().get_camera_3d()
	var size := maxf(at.distance_to(camera.global_position), 1.0) * STAR if camera else 1.0
	_age(_strip(near, STAR_SHAPE, at, Vector3.UP * size, color), 1.0, STAR_SECONDS)


static func _strip(near: Node, shader: Shader, at: Vector3, way: Vector3, color: Color) -> MeshInstance3D:
	var strip := _new_strip(shader, way, color)
	_put(near, strip, at)
	return strip


## A flat strip that always turns towards the camera. The shader paints everything on it.
static func _new_strip(shader: Shader, way: Vector3, color: Color) -> MeshInstance3D:
	if _beam_mesh == null:
		_beam_mesh = QuadMesh.new()
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"color", color)
	var strip := MeshInstance3D.new()
	strip.mesh = _beam_mesh
	strip.material_override = material
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lay(strip, way)
	return strip


static func _lay(strip: MeshInstance3D, way: Vector3) -> void:
	strip.material_override.set_shader_parameter(&"way", way)
	strip.custom_aabb = AABB(-way, Vector3.ZERO).expand(way).grow(1.0)


## Tells the shader of a strip how old it is, until it is gone.
static func _age(strip: MeshInstance3D, oldest: float, seconds: float) -> void:
	var material: ShaderMaterial = strip.material_override
	var tween := strip.create_tween()
	tween.tween_method(func(age: float) -> void:
		material.set_shader_parameter(&"age", age), 0.0, oldest, seconds)
	tween.tween_callback(strip.queue_free)


## Chips that fly off a surface, in its own colour.
static func chips(near: Node, at: Vector3, away: Vector3, color: Color, count: int, speed := 5.0, size := 1.0) -> void:
	var spray := _spray(_chip(), count, away, speed, 0.5)
	spray.spread = 55.0
	spray.scale_amount_min *= size
	spray.scale_amount_max *= size
	spray.color = color
	_put(near, spray, at)
	spray.emitting = true


## Thin sparks, white at first, that point the way they fly.
static func sparks(near: Node, at: Vector3, way: Vector3, color: Color, count: int, speed: float, spread: float, seconds := 0.4) -> void:
	if _spark_mesh == null:
		_spark_mesh = _box_in_own_color(SPARK)
	var spray := _spray(_spark_mesh, count, way, speed, seconds)
	spray.particle_flag_align_y = true
	spray.spread = spread
	spray.lifetime_randomness = 0.5
	var cooling := Gradient.new()
	cooling.set_color(0, Color.WHITE)
	cooling.set_color(1, color)
	cooling.set_offset(1, 0.6)
	spray.color_ramp = cooling
	_put(near, spray, at)
	spray.emitting = true


static func _spray(mesh: Mesh, count: int, way: Vector3, speed: float, seconds: float) -> CPUParticles3D:
	var spray := CPUParticles3D.new()
	spray.mesh = mesh
	spray.amount = maxi(count, 1)
	spray.one_shot = true
	spray.explosiveness = 1.0
	spray.lifetime = seconds
	spray.direction = way
	spray.initial_velocity_min = speed * 0.4
	spray.initial_velocity_max = speed
	spray.gravity = Vector3.DOWN * 14.0
	spray.scale_amount_min = 0.5
	spray.scale_amount_max = 1.3
	spray.scale_amount_curve = _shrinking()
	spray.finished.connect(spray.queue_free)
	return spray


static func _chip() -> BoxMesh:
	if _chip_mesh == null:
		_chip_mesh = _box_in_own_color(Vector3.ONE * CHIP)
	return _chip_mesh


static func _box_in_own_color(size: Vector3) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	# None of them right in front of your eyes.
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	material.distance_fade_min_distance = 0.4
	material.distance_fade_max_distance = 1.2
	box.material = material
	return box


## A dot on the wall where a shot went in.
static func mark(near: Node, at: Vector3, normal: Vector3, color: Color, size := 1.0) -> void:
	_leave(_dot(near, color), at, normal, 0.0, size)


## A bigger one, from something so hot that its middle still glows for a while.
static func burn(near: Node, at: Vector3, normal: Vector3, glow: Color, color: Color, size: float) -> void:
	mark(near, at, normal, color, size)
	var dot := _dot(near, Color.WHITE)
	_leave(dot, at + normal * 0.004, normal, 0.0, size * 0.55)
	var tween := dot.create_tween()
	tween.tween_property(dot.material_override, "albedo_color", glow.lerp(Color.WHITE, 0.35), 0.35)
	tween.tween_property(dot.material_override, "albedo_color", glow.darkened(0.35), 0.9)
	tween.tween_property(dot.material_override, "albedo_color", color, 1.2)


static func _dot(near: Node, color: Color) -> MeshInstance3D:
	if _dot_mesh == null:
		_dot_mesh = CylinderMesh.new()
		_dot_mesh.top_radius = MARK
		_dot_mesh.bottom_radius = MARK
		_dot_mesh.height = 0.01
		_dot_mesh.radial_segments = 24
		_dot_mesh.rings = 0
	return _shape(near, _dot_mesh, color)


## A thin line on the wall where a blade went along.
static func scratch(near: Node, at: Vector3, normal: Vector3, color: Color) -> void:
	if _scratch_mesh == null:
		_scratch_mesh = BoxMesh.new()
		_scratch_mesh.size = SCRATCH
	_leave(_shape(near, _scratch_mesh, color), at, normal, randf_range(-0.6, 0.6))


## Puts something flat on a wall for a while.
static func _leave(shape: MeshInstance3D, at: Vector3, normal: Vector3, turn: float, size := 1.0) -> void:
	shape.global_transform = Transform3D(_lying(normal, turn).scaled_local(Vector3(size, 1.0, size)), at)
	var tween := shape.create_tween()
	tween.tween_interval(MARK_SECONDS)
	tween.tween_property(shape, "scale", Vector3.ONE * 0.01, 0.3)
	tween.tween_callback(shape.queue_free)


## A ball that swells up to the blast's full reach and fades.
static func blast(near: Node, at: Vector3, radius: float, color: Color) -> void:
	var seconds := 0.16 + radius * 0.05
	ball(near, at, color, radius * 0.2, radius * 0.9, 0.55, seconds)
	ball(near, at, Color.WHITE, radius * 0.4, radius * 0.1, 1.0, seconds * 0.6)
	if radius > 2.0:
		chips(near, at, Vector3.UP, color, 18, 11.0)
		glow(near, at, color, 4.0, radius * 2.5, seconds)


## A ball that goes from one size to another while it fades.
static func ball(near: Node, at: Vector3, color: Color, from: float, to: float, solid: float, seconds: float) -> void:
	if _round_mesh == null:
		_round_mesh = SphereMesh.new()
		_round_mesh.radius = 1.0
		_round_mesh.height = 2.0
		_round_mesh.radial_segments = 64
		_round_mesh.rings = 32
	var round_shape := _shape(near, _round_mesh, color, true)
	round_shape.global_position = at
	_swell(round_shape, from, to, solid, seconds)


## A flat ring that runs outwards, as on water. It lies on whatever that points out of.
static func ring(near: Node, at: Vector3, normal: Vector3, color: Color, radius: float, seconds: float) -> void:
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.86
		_ring_mesh.outer_radius = 1.0
		_ring_mesh.rings = 72
		_ring_mesh.ring_segments = 6
	var band := _shape(near, _ring_mesh, color, true)
	band.global_transform = Transform3D(_lying(normal, 0.0), at)
	_swell(band, radius * 0.15, radius, 0.9, seconds)


## Light on everything around, for a moment.
static func glow(near: Node, at: Vector3, color: Color, energy: float, reach: float, seconds: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	_put(near, light, at)
	var fade := light.create_tween()
	fade.tween_property(light, "light_energy", 0.0, seconds)
	fade.tween_callback(light.queue_free)


## Somebody is blown to pieces. The pieces are the job of DeadBody. This is all the rest:
## a flash, a ring across the way of the shot, and sparks and crumbs that go on with it.
## The force is about 0.4 for a light gun and 1.5 for the heaviest.
static func burst(near: Node, at: Vector3, way: Vector3, color: Color, force: float) -> void:
	ball(near, at, color, 0.4, 0.7 + force * 1.1, 0.5, 0.2 + force * 0.08)
	glow(near, at, color, 2.0 + force * 3.0, 4.0 + force * 5.0, 0.25)
	blow(near, at, way, color, force)


## The same for somebody who stays whole, so that you still see all of them.
static func blow(near: Node, at: Vector3, way: Vector3, color: Color, force: float) -> void:
	ball(near, at, Color.WHITE, 0.35, 0.35 + force * 0.45, 1.0, 0.09)
	ring(near, at, way, color.lerp(Color.WHITE, 0.5), 1.0 + force * 1.6, 0.28)
	leftovers(near, at, way, color, force)


## A blade went right through somebody, along that way. Halves shows what is left of them.
static func slice(near: Node, at: Vector3, along: Vector3, color: Color, blade: Color) -> void:
	slit(near, at, along * 2.8, blade, 0.13, 0.6)
	glow(near, at, blade, 1.3, 4.0, 0.3)
	sparks(near, at, along, blade, 22, 17.0, 16.0, 0.35)
	sparks(near, at, -along, blade, 10, 10.0, 16.0, 0.3)
	chips(near, at, along + Vector3.UP * 0.4, color, 16, 7.0, 1.8)


## A stab that went in here and out behind: small, sharp and over at once.
static func prick(near: Node, at: Vector3, way: Vector3, color: Color, blade: Color) -> void:
	slit(near, at + way * 0.5, way * 2.2, blade, 0.05, 0.3)
	var side := way.cross(_any_side(way)).normalized().rotated(way, randf_range(-0.4, 0.4))
	slit(near, at, side * 0.8, blade, 0.05, 0.22)
	slit(near, at, side.cross(way) * 0.8, blade, 0.05, 0.22)
	glow(near, at, blade, 0.8, 4.0, 0.15)
	sparks(near, at + way * 0.4, way, blade, 20, 22.0, 8.0, 0.3)
	chips(near, at, -way, color, 8, 4.0, 1.4)


## Only the sparks and crumbs of it.
static func leftovers(near: Node, at: Vector3, way: Vector3, color: Color, force: float) -> void:
	sparks(near, at, way, color, roundi(12 + force * 16), 9.0 + force * 9.0, 42.0)
	chips(near, at, way + Vector3.UP * 0.3, color, roundi(14 + force * 14), 6.0 + force * 8.0, 2.4)


## Something still smokes, wherever it flies.
static func smoke(from: Node3D, seconds: float) -> void:
	if _puff_mesh == null:
		_puff_mesh = SphereMesh.new()
		_puff_mesh.radius = 0.09
		_puff_mesh.height = 0.18
		_puff_mesh.radial_segments = 10
		_puff_mesh.rings = 5
		_puff_mesh.material = StandardMaterial3D.new()
		_puff_mesh.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_puff_mesh.material.albedo_color = SMOKE
	var puffs := CPUParticles3D.new()
	puffs.mesh = _puff_mesh
	puffs.amount = 16
	puffs.lifetime = 0.7
	puffs.spread = 180.0
	puffs.gravity = Vector3.UP * 1.6
	puffs.initial_velocity_min = 0.1
	puffs.initial_velocity_max = 0.5
	puffs.scale_amount_min = 0.5
	puffs.scale_amount_max = 1.2
	puffs.scale_amount_curve = _shrinking()
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	from.add_child(puffs)
	var tween := puffs.create_tween()
	tween.tween_interval(seconds)
	tween.tween_property(puffs, "emitting", false, 0.0)


## Somebody turns to ash at these places. It still glows at first, and drifts on that way.
static func ash(near: Node, places: PackedVector3Array, way: Vector3, color: Color) -> void:
	var flakes := _spray(_chip(), places.size(), way, 3.4, 1.3)
	flakes.explosiveness = 0.75
	flakes.spread = 24.0
	flakes.gravity = Vector3.UP * 0.7
	flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	flakes.emission_points = places
	flakes.scale_amount_min = 0.7
	flakes.scale_amount_max = 2.0
	flakes.lifetime_randomness = 0.4
	var cooling := Gradient.new()
	cooling.set_color(0, Color.WHITE)
	cooling.set_color(1, SMOKE)
	cooling.add_point(0.18, color)
	cooling.add_point(0.5, color.darkened(0.3))
	flakes.color_ramp = cooling
	_put(near, flakes, Vector3.ZERO)
	flakes.emitting = true


## Somebody falls into lava. Rings run over it, and glowing drops go up and rain down again.
## Half of the drops have the other colour. Without any light, it is water.
static func splash(near: Node, at: Vector3, color: Color, other := Color("ffd060"), light := 7.0) -> void:
	for size: float in [1.6, 3.2]:
		ring(near, at + Vector3.UP * 0.08, Vector3.UP, color.lerp(Color.WHITE, 0.45), size, size * 0.22)
	for hot: float in [0.0, 0.55]:
		var drops := _spray(_chip(), 26, Vector3.UP, 13.0, 1.5)
		drops.color = color.lerp(other, hot)
		drops.spread = 24.0
		drops.lifetime_randomness = 0.4
		drops.scale_amount_min = 1.6
		drops.scale_amount_max = 4.2
		_put(near, drops, at)
		drops.emitting = true
	if light > 0.0:
		sparks(near, at, Vector3.UP, color, 24, 15.0, 30.0, 0.8)
		glow(near, at + Vector3.UP, color, light, 13.0, 0.7)


## Somebody falls into the clouds, which close over them.
static func swallow(near: Node, at: Vector3, color: Color) -> void:
	ring(near, at, Vector3.UP, color, 4.5, 0.9)
	for i in 3:
		var beside := Vector3(1.1, 0.0, 0.0).rotated(Vector3.UP, i * TAU / 3.0)
		ball(near, at + beside, color, 0.5, 1.7 + 0.3 * i, 0.75, 0.8 + 0.15 * i)


## A sound that stays where it was made. It has its full volume up to a few metres
## away and fades from there.
static func sound(near: Node, at: Vector3, stream: AudioStream, volume_db := 0.0, pitch := 1.0) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.max_db = volume_db
	player.unit_size = 8.0
	player.pitch_scale = pitch * randf_range(0.94, 1.06)
	player.finished.connect(player.queue_free)
	_put(near, player, at)
	player.play()
	return player


static func _swell(shape: MeshInstance3D, from: float, to: float, solid: float, seconds: float) -> void:
	var material: StandardMaterial3D = shape.material_override
	var tween := shape.create_tween()
	var grow := func(share: float) -> void:
		shape.scale = Vector3.ONE * lerpf(from, to, ease(share, 0.3))
		material.albedo_color.a = solid * (1.0 - share)
	grow.call(0.0)
	tween.tween_method(grow, 0.0, 1.0, seconds)
	tween.tween_callback(shape.queue_free)


## Turned so that its own up points out of a surface.
static func _lying(normal: Vector3, turn: float) -> Basis:
	var up := normal.normalized() if normal != Vector3.ZERO else Vector3.UP
	var side := up.cross(_any_side(up)).normalized().rotated(up, turn)
	return Basis(side, up, side.cross(up))


static func _shape(near: Node, mesh: PrimitiveMesh, color: Color, fades := false) -> MeshInstance3D:
	if _plain == null:
		_plain = StandardMaterial3D.new()
		_plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_fading = _plain.duplicate()
		_fading.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fading.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		_fading.distance_fade_min_distance = TOO_CLOSE
		_fading.distance_fade_max_distance = CLOSE
	mesh.material = _fading if fades else _plain
	var material: StandardMaterial3D = mesh.material.duplicate()
	material.albedo_color = color
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.material_override = material
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_put(near, shape, Vector3.ZERO)
	return shape


## Beside a fighter, not on them, so it stays behind when they move on. It comes in with
## its place already set: Godot draws particles that are only moved there afterwards in
## the middle of the arena.
static func _put(near: Node, what: Node3D, at: Vector3) -> void:
	what.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	what.position = at
	near.get_parent().add_child(what)


static func _any_side(way: Vector3) -> Vector3:
	return Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT


static func _shrinking() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	return curve
