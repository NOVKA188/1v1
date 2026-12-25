class_name Shark
extends Node3D
## Comes up out of the water with its mouth open, snaps shut around whoever fell in, and
## takes them down with it. Only to look at: the pool itself is what kills.

const BACK := Color("4d6681")
const BELLY := Color("dde5ea")
const MOUTH := Color("8f2c44")
const TOOTH := Color("fbfdff")
const EYE := Color("1d2230")
## Seconds until it is up, until its mouth is shut, how long it stays, and its way down.
const RISES := 0.16
const SNAPS := 0.07
const STAYS := 0.1
const DIVES := 0.7
## Where it comes from, and how far its throat gets out of the water. By then its mouth is
## around all of them.
const BELOW := -5.0
const ABOVE := 0.55
const SIZE := 1.3
## How far each jaw opens, in degrees.
const OPEN := 42.0
const SHUT := 9.0
## How wide it is along its body, from the tail up to the throat, in metres.
const BODY := [Vector2(0.12, -2.9), Vector2(0.5, -1.9), Vector2(0.84, -0.9), Vector2(0.9, 0.0)]
const SNOUT := 1.75
const CHIN := 1.4
const TEETH := 6
## So many corners it has around.
const AROUND := 14
## A fin seen from its side, from the front to the back and up.
const FIN: Array[Vector2] = [Vector2(-0.5, -0.4), Vector2(0.12, 0.42), Vector2(0.38, 0.5), Vector2(0.26, 0.16), Vector2(0.42, -0.4)]
const FIN_THICKNESS := 0.09

static var _skin: StandardMaterial3D
static var _body_mesh: ArrayMesh
static var _snout_mesh: ArrayMesh
static var _chin_mesh: ArrayMesh
static var _fin_mesh: ArrayMesh

var _snout := part(snout_mesh())
var _chin := part(chin_mesh())


func _init() -> void:
	add_child(part(body_mesh()))
	# Each jaw turns around the corner of the mouth.
	_snout.position.z = 0.5
	_chin.position.z = -0.5
	add_child(_snout)
	add_child(_chin)
	# One on its back, and one on each side.
	for turn: float in [0.0, 90.0, -90.0]:
		var fin := part(fin_mesh())
		fin.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3.ZERO) * Transform3D(
				Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3.ONE * 1.4), Vector3(0.0, -0.75, 1.1))
		add_child(fin)
	_open(OPEN)


## At the feet of whoever it eats, next to that node. Everybody sees it from its side, where
## its teeth are.
static func jump(near: Node, at: Vector3) -> void:
	var shark := Shark.new()
	shark.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	shark.position = at + Vector3.UP * BELOW
	var camera := near.get_viewport().get_camera_3d()
	var seen_from := camera.global_position - at if camera else Vector3.RIGHT
	shark.rotation.y = atan2(-seen_from.z, seen_from.x) + randf_range(-0.6, 0.6) + PI * (randi() % 2)
	shark.scale = Vector3.ONE * SIZE
	near.get_parent().add_child(shark)
	var tween := shark.create_tween()
	tween.tween_property(shark, "position:y", at.y + ABOVE, RISES).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_method(shark._open, OPEN, SHUT, SNAPS)
	tween.tween_interval(STAYS)
	tween.tween_property(shark, "position:y", at.y + BELOW, DIVES).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(shark.queue_free)


func _open(degrees: float) -> void:
	_snout.rotation_degrees.x = degrees
	_chin.rotation_degrees.x = -degrees


# --- Shapes ---------------------------------------------------------------


static func part(mesh: ArrayMesh) -> MeshInstance3D:
	if _skin == null:
		_skin = StandardMaterial3D.new()
		_skin.vertex_color_use_as_albedo = true
		_skin.vertex_color_is_srgb = true
		_skin.roughness = 0.8
		_skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _skin
	return part


static func body_mesh() -> ArrayMesh:
	if _body_mesh == null:
		var tool := _tool()
		for ring in BODY.size() - 1:
			for side in AROUND:
				var a := TAU * side / AROUND
				var b := TAU * (side + 1) / AROUND
				_add_face(tool, BACK if sin((a + b) * 0.5) > -0.35 else BELLY, Vector3.ZERO, [
					_around(BODY[ring], a), _around(BODY[ring], b), _around(BODY[ring + 1], b), _around(BODY[ring + 1], a)])
		_body_mesh = tool.commit()
	return _body_mesh


static func snout_mesh() -> ArrayMesh:
	if _snout_mesh == null:
		_snout_mesh = _jaw(SNOUT, 1.0, BACK)
	return _snout_mesh


static func chin_mesh() -> ArrayMesh:
	if _chin_mesh == null:
		_chin_mesh = _jaw(CHIN, -1.0, BELLY)
	return _chin_mesh


## Half of a pointed dome on the side that z points to, red inside, with teeth along its edge.
## Its origin is the corner of the mouth.
static func _jaw(height: float, side: float, color: Color) -> ArrayMesh:
	var tool := _tool()
	var rows := 5
	var wide: float = BODY[-1].x
	var corner := Vector3(0.0, 0.0, side * 0.5)
	var at := func(row: int, turn: float, share: float) -> Vector3:
		var up := float(row) / rows
		var place := _around(Vector2(wide * share * sqrt(1.0 - pow(up, 1.7)), height * up * lerpf(0.94, 1.0, share)), turn)
		return Vector3(place.x, place.y, place.z * side) - corner
	for row in rows:
		for i in AROUND / 2:
			var a := PI * i / (AROUND / 2)
			var b := PI * (i + 1) / (AROUND / 2)
			for share: float in [1.0, 0.84]:
				_add_face(tool, color if share == 1.0 else MOUTH, Vector3.UP * 0.3 - corner, [
					at.call(row, a, share), at.call(row, b, share), at.call(row + 1, b, share), at.call(row + 1, a, share)], share < 1.0)
	for turn: float in [0.0, PI]:
		for i in TEETH:
			var low: Vector3 = at.call(0, turn, 0.92).lerp(at.call(rows - 1, turn, 0.92), (i + 0.25) / TEETH)
			var high: Vector3 = at.call(0, turn, 0.92).lerp(at.call(rows - 1, turn, 0.92), (i + 0.95) / TEETH)
			var tip := low.lerp(high, 0.5) + Vector3(0.0, 0.0, -side * 0.24)
			_add_face(tool, TOOTH, low.lerp(high, 0.5) + Vector3.LEFT * signf(low.x), [low, high, tip])
	if side > 0.0:
		for x: float in [-1.0, 1.0]:
			var eye := Vector3(x * wide * 0.86, height * 0.36, 0.34) - corner
			for size: float in [0.17, 0.1]:
				eye.x += x * 0.02
				_add_face(tool, TOOTH if size > 0.15 else EYE, eye - Vector3(x, 0.0, 0.0), [
					eye + Vector3(0.0, -size, 0.0), eye + Vector3(0.0, 0.0, size), eye + Vector3(0.0, size, 0.0), eye + Vector3(0.0, 0.0, -size)])
	return tool.commit()


## Its front points to -z.
static func fin_mesh() -> ArrayMesh:
	if _fin_mesh == null:
		var tool := _tool()
		var half := FIN_THICKNESS * 0.5
		for x: float in [-half, half]:
			var side := PackedVector3Array()
			for at in FIN:
				side.append(Vector3(x, at.y, at.x))
			_add_face(tool, BACK, Vector3.ZERO, side)
		for i in FIN.size():
			var a := FIN[i]
			var b := FIN[(i + 1) % FIN.size()]
			_add_face(tool, BACK.darkened(0.2), Vector3(0.0, 0.0, 0.1), [
				Vector3(-half, a.y, a.x), Vector3(half, a.y, a.x), Vector3(half, b.y, b.x), Vector3(-half, b.y, b.x)])
		_fin_mesh = tool.commit()
	return _fin_mesh


static func _tool() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


## A place on the ring with that radius and at that height.
static func _around(ring: Vector2, turn: float) -> Vector3:
	return Vector3(ring.x * cos(turn), ring.y, ring.x * sin(turn))


## A flat face that looks away from the middle, or towards it.
static func _add_face(tool: SurfaceTool, color: Color, middle: Vector3, corners: PackedVector3Array, inwards := false) -> void:
	var normal := (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
	if (normal.dot(corners[0] - middle) < 0.0) != inwards:
		normal = -normal
	for i in range(1, corners.size() - 1):
		for corner: Vector3 in [corners[0], corners[i], corners[i + 1]]:
			tool.set_color(color)
			tool.set_normal(normal)
			tool.add_vertex(corner)
