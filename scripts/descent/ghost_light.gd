class_name GhostLight
extends MeshInstance3D
## Light that can be seen in the air: a beam from here to there, or a ring that stands on the
## floor. It shines through nothing, so where it ends you are safe.

const LOOK := preload("res://scripts/descent/ghost_light.gdshader")

static var _tube: CylinderMesh
static var _skin: ShaderMaterial

## Where a beam ends.
var end := Vector3.ZERO


func _init() -> void:
	if _tube == null:
		_tube = CylinderMesh.new()
		_tube.top_radius = 1.0
		_tube.bottom_radius = 1.0
		_tube.height = 1.0
		_tube.radial_segments = 48
		_tube.rings = 0
		_tube.cap_top = false
		_tube.cap_bottom = false
		_skin = ShaderMaterial.new()
		_skin.shader = LOOK
	mesh = _tube
	material_override = _skin
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


## A beam between two points, that thick and that bright.
func stretch(from: Vector3, to: Vector3, radius: float, power: float) -> void:
	end = to
	var way := to - from
	var length := maxf(way.length(), 0.01)
	var up := way / length
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	global_transform = Transform3D(Basis(side * radius, up * length, side.cross(up) * radius), (from + to) * 0.5)
	set_instance_shader_parameter(&"power", power)
	set_instance_shader_parameter(&"fades_up", 0.0)


## A ring around a point on the floor, that wide and that high.
func spread(at: Vector3, radius: float, height: float, power: float) -> void:
	visible = true
	global_transform = Transform3D(Basis.from_scale(Vector3(radius, height, radius)), at + Vector3.UP * height * 0.5)
	set_instance_shader_parameter(&"power", power)
	set_instance_shader_parameter(&"fades_up", 1.0)
