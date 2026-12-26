@abstract
class_name DeadBody
extends Node3D
## What is left of somebody who was killed. Every weapon leaves a kind of its own, see
## Gun.leaves, and each kind is a script beside this one. Nobody can bump into any of it.
##
## Every PC makes up its own, and so does a replay. So all a kind goes by is what all of
## them know: the weapon and whoever used it, where the hit came from, how hard it pushed
## and whether it was a special one. Not how much health it took.

const SKIN := preload("res://scripts/bodies/dead_skin.gdshader")
const OUTLINE := preload("res://scripts/bodies/dead_outline.gdshader")
## It lies there until they are back, and then shrinks away in so many seconds. If they leave,
## it is gone at once, and if they do neither, after this long.
const LONGEST := 16.0
const SHRINK := 0.4
## By now nearly everything has come down. What still rolls about slows down, at this rate a
## second.
const SETTLES := 1.6
const SLOWS := 4.0
## Whatever has no floor this close below is still up in the air, and is looked at again so many
## seconds later.
const CLOSE_BY := 1.0
const LOOKS_AGAIN := 0.1
## A head that was hit goes up and away on its own, this fast in m/s.
const HEAD_SPEED := 6.0
const HEAD_RISE := 7.0
## Further away than any part of a body.
const FAR := 1000.0

## Which part hangs on which, and how far it can swing around there, in degrees. Knees and
## elbows only bend to one side.
const HANGS_ON: Dictionary[StringName, StringName] = {
	&"Head": &"Trunk",
	&"UpperArmL": &"Trunk", &"UpperArmR": &"Trunk", &"ForearmL": &"UpperArmL", &"ForearmR": &"UpperArmR",
	&"ThighL": &"Trunk", &"ThighR": &"Trunk", &"ShinL": &"ThighL", &"ShinR": &"ThighR",
}
const SWINGS := {&"Head": 35.0, &"UpperArmL": 85.0, &"UpperArmR": 85.0, &"ThighL": 60.0, &"ThighR": 60.0}
const TWISTS := 25.0
const BENDS := 135.0
const ARMS := {&"UpperArmL": &"ForearmL", &"UpperArmR": &"ForearmR"}
const LEGS := {&"ThighL": &"ShinL", &"ThighR": &"ShinR"}

var hit: Hit
## Whoever looks through these eyes should see who got them, and no flash.
var is_own := false
var color := Color.WHITE
## Where the middle of the body was.
var middle := Vector3.ZERO
var feet := Vector3.ZERO
## How they moved until the hit.
var velocity := Vector3.ZERO
## The way the shot went, or away from the blast.
var aim := Vector3.FORWARD
var on_ground := false
var skin: ShaderMaterial
## What can be seen of the figure and still hangs together, by the names of its parts.
var looks: Dictionary[StringName, MeshInstance3D] = {}
var pieces: Array[Remains] = []

## The piece to look at if somebody wants to find them.
var _biggest: Remains


static func leave(body: PlayerBody, last: Hit, own: bool) -> DeadBody:
	var dead: DeadBody = last.leaves().new()
	dead._remember(body, last, own)
	dead._fall()
	return dead


## Where most of it is.
func place() -> Vector3:
	return _biggest.global_position if is_instance_valid(_biggest) else middle


## What becomes of them.
@abstract func _fall() -> void


func _remember(body: PlayerBody, last: Hit, own: bool) -> void:
	var fighter: Fighter = body.get_parent()
	hit = last
	is_own = own
	color = fighter.color()
	middle = fighter.middle()
	feet = fighter.state.position
	on_ground = fighter.state.on_ground()
	velocity = fighter.state.velocity
	# Their own game has already pushed them.
	if fighter.decides_hits():
		velocity -= hit.push.slide(fighter.state.ground_normal) if on_ground else hit.push
	aim = hit.push.normalized() if hit.gun is RayGun and hit.push else (middle - hit.from).normalized()
	fighter.get_parent().add_child(self)
	global_position = middle
	_make_skin(body.get_node("Head").material_override)
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D"):
		looks[part.name] = _copy(part)
	fighter.spawned.connect(_vanish)
	fighter.tree_exiting.connect(queue_free)
	_after(SETTLES, _come_to_rest)
	_after(LONGEST - SHRINK, _vanish)


func _make_skin(from: ShaderMaterial) -> void:
	skin = new_skin()
	_tell(&"color", color)
	_tell(&"inside", color.darkened(0.55))
	if hit.gun:
		_tell(&"glow", hit.gun.color)
	Painting.copy(from, skin)


static func new_skin() -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = SKIN
	made.next_pass = ShaderMaterial.new()
	made.next_pass.shader = OUTLINE
	return made


## Both the skin and the line around it have to know.
func _tell(what: StringName, value: Variant) -> void:
	skin.set_shader_parameter(what, value)
	skin.next_pass.set_shader_parameter(what, value)


## The same shape in the same place, with whatever was painted there. It remembers where it
## was, so holes and cuts go right through all of the body.
func _copy(part: MeshInstance3D) -> MeshInstance3D:
	var look := MeshInstance3D.new()
	look.mesh = part.mesh
	look.material_override = skin
	look.visibility_range_begin = Remains.IN_YOUR_FACE
	add_child(look)
	look.global_transform = part.global_transform
	var then := part.global_transform.translated(-middle)
	look.set_instance_shader_parameter(&"was_x", Vector4(then.basis.x.x, then.basis.y.x, then.basis.z.x, then.origin.x))
	look.set_instance_shader_parameter(&"was_y", Vector4(then.basis.x.y, then.basis.y.y, then.basis.z.y, then.origin.y))
	look.set_instance_shader_parameter(&"was_z", Vector4(then.basis.x.z, then.basis.y.z, then.basis.z.z, then.origin.z))
	look.set_instance_shader_parameter(&"thickness", Vector2(part.mesh.radius, _bone(part) * 0.5))
	PaintSheet.copy_place(part, look)
	return look


## How long the line down the middle of a part is.
static func _bone(part: MeshInstance3D) -> float:
	return part.mesh.height - part.mesh.radius * 2.0


## Its upper and its lower end.
static func _ends(part: MeshInstance3D) -> PackedVector3Array:
	var half := Vector3.UP * _bone(part) * 0.5
	return part.global_transform * PackedVector3Array([-half, half])


## Where the shot went through them, or came closest to it. Seen from the middle.
func _struck_at() -> Vector3:
	var best := INF
	var at := Vector3.ZERO
	for look: MeshInstance3D in looks.values():
		var ends := _ends(look)
		var near := Geometry3D.get_closest_points_between_segments(ends[0], ends[1], hit.from, hit.from + aim * 200.0)
		var off: float = near[0].distance_to(near[1]) - look.mesh.radius
		if off < best:
			best = off
			at = near[0]
	return at - middle


## Effects.burst or something like it. In your own face, there are only the sparks of it.
func _flash(what: Callable, at: Vector3, force: float) -> void:
	(Effects.leftovers if is_own else what).call(self, at, aim, color, force)


## Something that happens as time goes on, and stands still when a replay does.
func _in_time() -> Tween:
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	return tween


func _after(seconds: float, what: Callable) -> void:
	var tween := _in_time()
	tween.tween_interval(seconds)
	tween.tween_callback(what)


## One piece out of these parts, which no longer move against each other.
func _gather(titles: Array) -> Remains:
	var at := Vector3.ZERO
	for title: StringName in titles:
		at += looks[title].global_position / titles.size()
	var piece := _piece(Transform3D(looks[titles[0]].global_basis.orthonormalized(), at))
	for title: StringName in titles:
		var look := looks[title]
		look.reparent(piece.looks)
		piece.add_solid(look.mesh.radius, look.mesh.height, look.transform.orthonormalized())
	piece.reset_physics_interpolation()
	if &"Trunk" in titles:
		_biggest = piece
	return piece


func _piece(place: Transform3D) -> Remains:
	var piece := Remains.new()
	add_child(piece)
	piece.global_transform = place
	pieces.append(piece)
	return piece


## These parts no longer belong to the rest.
func _knock_off(titles: Array) -> Remains:
	var piece := _gather(titles)
	for title: StringName in titles:
		looks.erase(title)
	return piece


func _knock_head_off() -> Remains:
	var head := _knock_off([&"Head"])
	head.physics_material_override.bounce = 0.65
	head.fly(velocity * 0.6 + aim * HEAD_SPEED + Vector3.UP * HEAD_RISE, any_way() * 12.0)
	return head


## What is left of the figure in one piece, which stays upright and goes on as they did.
func _stand() -> Remains:
	var lowest := INF
	for look: MeshInstance3D in looks.values():
		for end in _ends(look):
			lowest = minf(lowest, end.y - look.mesh.radius)
	var piece := _piece(Transform3D(Basis.IDENTITY, middle))
	for look: MeshInstance3D in looks.values():
		look.reparent(piece.looks)
	var height := middle.y + 0.8 - lowest
	piece.add_solid(0.2, height, Transform3D(Basis.IDENTITY, Vector3.UP * (lowest + height * 0.5 - middle.y)))
	piece.lock_rotation = true
	piece.linear_velocity = velocity * 0.6
	piece.reset_physics_interpolation()
	_biggest = piece
	return piece


## Whatever still hangs together goes limp. It keeps the speed that it has.
func _go_limp(stand: Remains = null) -> Dictionary[StringName, Remains]:
	var speed := stand.linear_velocity if stand else velocity * 0.6
	var trunk := [&"Trunk", &"Shoulders"] if looks.has(&"Shoulders") else [&"Trunk"]
	var limp: Dictionary[StringName, Remains] = {&"Trunk": _gather(trunk)}
	limp[&"Trunk"].mass = 3.0
	for title in HANGS_ON:
		if looks.has(title):
			limp[title] = _gather([title])
			_join(limp[title], title, limp)
	for piece: Remains in limp.values():
		piece.linear_velocity = speed
	if stand:
		pieces.erase(stand)
		stand.queue_free()
	return limp


func _join(piece: Remains, title: StringName, limp: Dictionary[StringName, Remains]) -> void:
	if not limp.has(HANGS_ON[title]):
		return
	var turn := piece.global_basis
	var joint: Joint3D
	if title in SWINGS:
		joint = ConeTwistJoint3D.new()
		joint.swing_span = deg_to_rad(SWINGS[title])
		joint.twist_span = deg_to_rad(TWISTS)
	else:
		var bent := looks[HANGS_ON[title]].global_basis.y.angle_to(turn.y)
		joint = HingeJoint3D.new()
		joint.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
		joint.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, bent)
		joint.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, bent - deg_to_rad(BENDS))
	add_child(joint)
	joint.global_transform = Transform3D(Basis(turn.y, turn.z, turn.x), _ends(looks[title])[0])
	joint.node_a = limp[HANGS_ON[title]].get_path()
	joint.node_b = piece.get_path()


## Turns all of these around one point, in radians per second.
static func _tip(limp: Dictionary[StringName, Remains], spin: Vector3, around: Vector3) -> void:
	for piece: Remains in limp.values():
		piece.linear_velocity += spin.cross(piece.global_position - around)
		piece.angular_velocity = spin


## The knees give way first, and after so many seconds all of it tips over that way.
func _kneel(stand: Remains, way: Vector3, seconds: float, speed: float) -> void:
	var limp := _go_limp(stand)
	var trunk := limp[&"Trunk"]
	trunk.lock_rotation = true
	_after(seconds, func() -> void:
		trunk.lock_rotation = false
		_tip(limp, _over(way) * speed, Vector3(trunk.global_position.x, feet.y, trunk.global_position.z)))


## Around that axis, something falls over that way.
static func _over(way: Vector3) -> Vector3:
	return Vector3.UP.cross(way).normalized()


static func any_way() -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))


func _come_to_rest() -> void:
	var is_one_flying := false
	for piece in pieces:
		var at := piece.global_position
		if Trace.is_clear(self, at, at + Vector3.DOWN * CLOSE_BY):
			# Slowed down up there, it would sink as if in water.
			is_one_flying = true
		else:
			piece.linear_damp = maxf(piece.linear_damp, SLOWS)
			piece.angular_damp = maxf(piece.angular_damp, SLOWS)
	if is_one_flying:
		_after(LOOKS_AGAIN, _come_to_rest)


func _vanish() -> void:
	var tween := _in_time().set_parallel()
	for piece in pieces:
		tween.tween_property(piece.looks, "scale", Vector3.ONE * 0.01, SHRINK)
	tween.chain().tween_callback(queue_free)
