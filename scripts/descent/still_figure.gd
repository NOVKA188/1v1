class_name StillFigure
extends MultiMeshInstance3D
## Somebody on a floor below who does not move: a statue made of stone, which looks just like one
## that is not, one of those who were here before you, whose light is still on, or whoever stands in
## the shaft of the elevator.

const Pose := Dressing.Pose
const CLOTHES := Color("6b4a33")
const SHADOW := Color("060607")
const LIGHT := Color("9cc4ff")
const LIGHT_REACH := 3.6
const LIGHT_STRENGTH := 0.55
## Where it lies, seen from them.
const LIGHT_AT := Vector3(0.62, 0.05, -0.35)

static var _skins: Dictionary[Color, ShaderMaterial] = {}


func _init(figure: Dressing.Figure) -> void:
	position = figure.at
	rotation.y = figure.yaw
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shape := MonsterShape.new()
	match figure.pose:
		Pose.STATUE:
			MonsterPoses.stand_still(shape, figure.variant)
		Pose.SITS:
			MonsterPoses.sit(shape)
		Pose.LIES:
			MonsterPoses.lie(shape)
		Pose.LOOMS:
			MonsterPoses.loom(shape)
	multimesh = MonsterBody.parts()
	multimesh.buffer = shape.numbers
	if figure.pose == Pose.STATUE:
		material_override = MonsterBody.skin_of(MonsterKind.STATUE)
	elif figure.pose == Pose.LOOMS:
		material_override = _skin_in(SHADOW)
	else:
		material_override = _skin_in(CLOTHES)
		PlainShapes.box(self, Vector3(0.07, 0.07, 0.24), LIGHT_AT, PlainShapes.shining(LIGHT))
		PlainShapes.lamp(self, LIGHT, LIGHT_REACH, LIGHT_STRENGTH, LIGHT_AT + Vector3.UP * 0.35)


static func _skin_in(color: Color) -> ShaderMaterial:
	if not _skins.has(color):
		_skins[color] = ShaderMaterial.new()
		_skins[color].shader = MonsterBody.SKIN
		_skins[color].set_shader_parameter(&"color", color)
		_skins[color].set_shader_parameter(&"light", Color("dfe6ee"))
	return _skins[color]
