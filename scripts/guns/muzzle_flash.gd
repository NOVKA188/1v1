class_name MuzzleFlash
extends MeshInstance3D
## A burst of thin spikes where a shot comes out, for a moment.

const SHADER := preload("res://scripts/guns/muzzle_flash.gdshader")
const SECONDS := 0.045

## A long spike forward, and a ring of others that lean forward, every second one shorter.
const FORWARD := 0.24
const SPIKES := 8
const LONG := 0.15
const SHORT := 0.085
const LEANING := 0.35
const WIDTH := 0.026
## That much bigger still for each further bullet that leaves at once.
const EACH_MORE := 0.06

static var _shape: ArrayMesh

var _left := 0.0


func _init() -> void:
	if _shape == null:
		_shape = _make_shape()
	mesh = _shape
	material_override = ShaderMaterial.new()
	material_override.shader = SHADER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		visible = false
		set_process(false)


## Bigger for a heavy gun and for several bullets at once, and never twice the same.
func burst(gun: Gun, longer := 1.0, bullets := 1) -> void:
	var heft := gun.heft_of(bullets)
	material_override.set_shader_parameter(&"color", gun.color.lerp(Color.WHITE, 0.2))
	rotation.z = randf_range(0.0, PI)
	scale = Vector3.ONE * randf_range(0.8, 1.1) * lerpf(0.8, 1.5, heft) * (1.0 + EACH_MORE * (bullets - 1))
	visible = true
	_left = SECONDS * lerpf(0.9, 1.5, heft) * longer
	set_process(true)


static func _make_shape() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_spike(surface, Vector3.FORWARD * FORWARD, WIDTH * 1.4)
	for i in SPIKES:
		var out := Vector3.UP.rotated(Vector3.FORWARD, TAU * i / SPIKES)
		var way := (out + Vector3.FORWARD * LEANING).normalized()
		_add_spike(surface, way * (LONG if i % 2 == 0 else SHORT), WIDTH)
	return surface.commit()


## Three sides that meet in the tip. The alpha tells the shader how far out it is.
static func _add_spike(surface: SurfaceTool, tip: Vector3, width: float) -> void:
	var way := tip.normalized()
	var side := way.cross(Vector3.RIGHT if absf(way.x) < 0.7 else Vector3.UP).normalized() * width
	for i in 3:
		surface.set_color(Color.WHITE)
		surface.add_vertex(side.rotated(way, TAU * i / 3.0))
		surface.add_vertex(side.rotated(way, TAU * (i + 1) / 3.0))
		surface.set_color(Color(1.0, 1.0, 1.0, 0.0))
		surface.add_vertex(tip)
