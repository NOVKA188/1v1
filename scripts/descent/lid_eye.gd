class_name LidEye
extends Watcher
## One wall on the fifth floor is a lid, and whenever somebody looks, it is shut. Once they have turned
## their back on it, it opens. All that they ever see of that is its light on the wall in front of them.

## Nobody sees what is this far beside the middle of their view, in degrees. After so many seconds it
## opens.
const EDGE := 80.0
const AFTER := 0.9
const OPENS_IN := 1.5
const SHUTS_IN := 0.08
const LIGHT := preload("res://scripts/descent/lid_light.gdshader")
## How far it goes on to its sides, in metres.
const WIDE := 4.3
## How strongly it shines, how far, and from where, seen from its middle.
const SHINES := 2.2
const SHINES_FAR := 15.0
const SHINES_FROM := Vector3(0.0, 0.4, 2.0)
## What falls on the wall across from it: how large that is, how high up it is so that no door is in the
## way, in metres, and how bright it is.
const ON_WALL := Vector2(9.0, 3.2)
const HIGH := 4.75
const FAINTLY := 0.16
## How quickly it follows whoever it looks at, per second, and how far that goes to its side, in metres.
const TURNS := 1.8
const LOOKS := 5.0
## How loud it is when it opens, and for how many seconds it cannot be heard again after that.
const DB := -8.0
const SILENT := 9.0

## How far it is open, from 0 to 1, and how far it looks to its side, from -1 to 1.
var open := 0.0
var looks := 0.0

var _unseen_for := 0.0
var _silent := 0.0
var _light: OmniLight3D
## Null if there is no wall across from it.
var _shine: MeshInstance3D


static func in_room(room: RoomPlan, _plan: FloorPlan) -> LidEye:
	var lid := LidEye.new(room.openings[0])
	for side: int in room.doors:
		if room.doors[side].y > RoomPlan.DOOR and RoomPlan.way(side).dot(lid.basis.z) > 0.9:
			return lid
	lid._fall_on_wall()
	return lid


func _init(place: Transform3D) -> void:
	transform = place
	_light = PlainShapes.lamp(self, GreatEye.COLOR, SHINES_FAR, 0.0, SHINES_FROM)


static func new_look() -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = LIGHT
	look.set_shader_parameter(&"color", GreatEye.COLOR)
	return look


func _fall_on_wall() -> void:
	var quad := QuadMesh.new()
	quad.size = ON_WALL
	_shine = PlainShapes.shape(self, quad, Vector3(0.0, HIGH - position.y, RoomPlan.INSIDE - 0.04), new_look())
	_shine.rotation.y = PI


func presence() -> float:
	return smoothstep(0.0, 1.0, open)


func _is_seen() -> bool:
	return [-WIDE, 0.0, WIDE].any(func(x: float) -> bool: return is_in_view(to_global(Vector3(x, 0.0, 0.0)), EDGE))


func _process(delta: float) -> void:
	_unseen_for = _unseen_for + delta if who and not _is_seen() else 0.0
	_silent -= delta
	if _unseen_for > AFTER and open == 0.0 and _silent <= 0.0:
		_silent = SILENT
		Effects.sound(self, Vector3.ZERO, preload("res://audio/lid_opens.wav"), DB, 0.8)
	open = move_toward(open, 1.0, delta / OPENS_IN) if _unseen_for > AFTER else move_toward(open, 0.0, delta / SHUTS_IN)
	_light.light_energy = SHINES * presence()
	_light.visible = open > 0.0
	if _shine:
		_shine.visible = open > 0.0
		_look_around(delta)


func _look_around(delta: float) -> void:
	if who:
		looks = lerpf(looks, clampf(to_local(who.position).x / LOOKS, -1.0, 1.0), 1.0 - exp(-TURNS * delta))
	for value: Array in [[&"open", presence()], [&"looks", looks], [&"power", FAINTLY * presence()]]:
		_shine.material_override.set_shader_parameter(value[0], value[1])
