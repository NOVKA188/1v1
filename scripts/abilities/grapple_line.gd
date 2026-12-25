class_name GrappleLine
extends Node3D
## The line of a grapple: from the free hand of whoever threw it to where it holds on, with
## a hook at the end.

const SHADER := preload("res://scripts/abilities/grapple_line.gdshader")
const THICK := 0.006
const HOOK := 0.08
## The hook gets there this fast, in m/s.
const THROWN := 160.0

var _who: Fighter
var _use: AbilityUse
var _line := MeshInstance3D.new()
var _hook := MeshInstance3D.new()


func _init(who: Fighter, use: AbilityUse, color: Color) -> void:
	_who = who
	_use = use
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	var thread := BoxMesh.new()
	thread.size = Vector3(THICK, THICK, 1.0)
	_line.mesh = thread
	var ball := SphereMesh.new()
	ball.radius = HOOK
	ball.height = HOOK * 2.0
	ball.radial_segments = 12
	ball.rings = 6
	_hook.mesh = ball
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"color", color)
	for part: MeshInstance3D in [_line, _hook]:
		part.material_override = material
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)


func _ready() -> void:
	_process(0.0)


func _process(_delta: float) -> void:
	if not is_instance_valid(_who):
		return
	var from := _who.free_hand()
	var to := from.move_toward(_use.to, _use.seconds * THROWN)
	_hook.global_position = to
	_line.visible = from.distance_to(to) > 0.05
	if _line.visible:
		var side := Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT
		_line.look_at_from_position(from.lerp(to, 0.5), to, side)
		_line.scale.z = from.distance_to(to)
