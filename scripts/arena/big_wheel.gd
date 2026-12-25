class_name BigWheel
extends Node3D
## A big wheel that turns slowly behind the fence of a park. Its cabins always hang upright.
## Only to look at. The origin is its hub, and it turns around its x axis.

const RADIUS := 15.0
const CABINS := 14
## Radians per second.
const TURNS := 0.07
## How far the two rims stand apart.
const DEPTH := 2.4
## From the hub down to the ground.
const HIGH := 18.0
const STEEL := Color("e9dfe6")
const HUB := Color("ffc857")
const LAMP := Color("fff0c2")
const PAINTS: Array[Color] = [Color("d9557f"), Color("ffc857"), Color("5fb0b7"), Color("f1e3da")]

var _angle := 0.0
var _rims: MeshInstance3D
var _cabins: Array[Node3D] = []


func _ready() -> void:
	set_process(DisplayServer.get_name() != "headless")
	if not is_processing():
		return
	var rims := BlockMesh.new()
	var feet := BlockMesh.new()
	for side: float in [-0.5, 0.5]:
		var x := side * DEPTH
		for i in CABINS * 2:
			var a := PI * i / CABINS
			_add_bar(rims, _on(x, RADIUS, a), _on(x, RADIUS, a + PI / CABINS), 0.3, STEEL)
			_add_bar(rims, _on(x, RADIUS * 0.72, a), _on(x, RADIUS * 0.72, a + PI / CABINS), 0.18, STEEL)
			if i % 2 == 0:
				_add_bar(rims, _on(x, 1.0, a), _on(x, RADIUS, a), 0.2, STEEL)
			_add_box(rims, Transform3D(Basis(Vector3.RIGHT, a), _on(x + signf(side) * 0.2, RADIUS, a)), Vector3.ONE * 0.34, LAMP, 1.0)
		for way: float in [-1.0, 1.0]:
			_add_bar(feet, Vector3(x * 1.4, 0.0, 0.0), Vector3(x * 1.8, -HIGH, way * 7.5), 0.7, STEEL)
	_add_box(rims, Transform3D.IDENTITY.translated(Vector3.DOWN * 0.9), Vector3(DEPTH + 1.2, 1.8, 1.8), HUB)
	_rims = _shown(rims.finish())
	_shown(feet.finish())
	for i in CABINS:
		var cabin := BlockMesh.new()
		_add_box(cabin, Transform3D.IDENTITY.translated(Vector3.DOWN * 2.6), Vector3(1.9, 1.1, 2.2), PAINTS[i % PAINTS.size()])
		_add_box(cabin, Transform3D.IDENTITY.translated(Vector3.DOWN * 0.6), Vector3(2.2, 0.3, 2.5), PAINTS[(i + 1) % PAINTS.size()])
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
			_add_box(cabin, Transform3D.IDENTITY.translated(Vector3(corner.x * 0.8, -1.6, corner.y * 0.95)), Vector3(0.14, 1.1, 0.14), STEEL)
		_cabins.append(_shown(cabin.finish()))


func _process(delta: float) -> void:
	_angle = fposmod(_angle + TURNS * delta, TAU)
	_rims.rotation.x = _angle
	for i in CABINS:
		_cabins[i].position = _on(0.0, RADIUS, _angle + TAU * i / CABINS)


## A place on a circle around the hub.
static func _on(x: float, radius: float, angle: float) -> Vector3:
	return Vector3(x, cos(angle) * radius, sin(angle) * radius)


static func _add_bar(to: BlockMesh, from: Vector3, until: Vector3, width: float, paint: Color) -> void:
	var up := from.direction_to(until)
	var turned := Basis(Quaternion(Vector3.UP, up))
	_add_box(to, Transform3D(turned, from), Vector3(width, from.distance_to(until), width), paint)


static func _add_box(to: BlockMesh, at: Transform3D, size: Vector3, paint: Color, glow := 0.0) -> void:
	var block := ArenaBlock.new()
	block.size = size
	block.paint = paint
	block.glow = glow
	block.trimmed = false
	to.add(block, at)
	block.free()


func _shown(mesh: Mesh) -> MeshInstance3D:
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(shape)
	return shape
