class_name HoleEye
extends Watcher
## Something glimmers deep down in a hole, no more than a thin line. Whoever steps up to it and looks in
## there sees what it is: an eye that is far too big for that hole, and it looks at them. A moment later
## it is shut, or as soon as they look away.

const LOOK := preload("res://scripts/descent/hole_eye.gdshader")
## In metres: how deep down it can be seen through clouds, how far above the ground of what is no cloud,
## and how much deeper than that it is.
const IN_CLOUDS := 3.4
const ABOVE_WATER := 0.03
const DEEPER := 1.3
## Half as long as it is, in holes.
const REACH := 0.95
## Somebody looks in who is this close to the rim, in holes, and has it so close to the middle of their
## view, in degrees. After so many seconds it looks back.
const CLOSE := 0.4
const VIEW := 42.0
const AFTER := 0.8
## It is there for so many seconds on the second floor, and for so many on the last one, unless they look
## this far beside it, in degrees, or step back this far, in holes. Then it leaves them alone for a while.
const STAYS := Vector2(2.6, 5.0)
const BESIDE := 66.0
const AWAY := 0.8
const RESTS := 45.0
## Seconds in which it opens and shuts, and how quickly it finds whoever looks in, per second.
const OPENS_IN := 0.85
const SHUTS_IN := 0.2
const TURNS := 2.4
## How bright it is, how strongly it shines out of the hole, how far, and from how deep down, in metres.
const POWER := 0.9
const SHINES := 1.8
const SHINES_FAR := 11.0
const SHINES_FROM := 0.9
## What lets somebody come closer is where its lids meet: how much of its light that is, how strongly it
## shines out of the hole, in how many seconds it is there, and how quickly it grows and fades, per second.
const SEAM := 0.5
const GLIMMERS := 0.9
const GLIMMERS_IN := 1.6
const BREATHES := 1.7
const LIDS_DB := -9.0
const MOANS_DB := -12.0
const SHAKES := 0.2

## How far it is open, from 0 to 1.
var open := 0.0
var looks := Vector2.ZERO

var _hole: Rect2
var _wide := 1.0
var _opens := 1.0
var _stays := 1.0
var _is_awake := false
var _clock := 0.0
var _rests := 0.0
var _time := 0.0
var _glimmer := 0.0
## Where its upper lid is, and where its middle is, as x and z.
var _up := Vector2.UP
var _at := Vector2.ZERO
var _sheet: MeshInstance3D
var _light: OmniLight3D


static func in_room(room: RoomPlan, plan: FloorPlan) -> HoleEye:
	return HoleEye.new(room.holes[0], plan.theme.holes, plan.number)


func _init(hole: Rect2, what: DeadlyPlace.Kind, number: int) -> void:
	_hole = hole
	_wide = (hole.size.x + hole.size.y) * 0.5
	_opens = GreatEye.OPENS[number - 1]
	_stays = remap(number, 2.0, FloorPlan.FLOORS, STAYS.x, STAYS.y)
	var deep: float = IN_CLOUDS if what == DeadlyPlace.Kind.VOID else BuiltFloor.BOTTOM[what] - ABOVE_WATER
	position = Vector3(hole.get_center().x, -deep, hole.get_center().y)
	var plane := PlaneMesh.new()
	plane.size = hole.size
	_sheet = PlainShapes.shape(self, plane, Vector3.ZERO, new_look())
	_sheet.material_override.set_shader_parameter(&"reach", REACH * _wide)
	# It shines through the clouds that lie above it.
	_sheet.sorting_offset = 100.0
	_light = PlainShapes.lamp(self, GreatEye.COLOR, SHINES_FAR, 0.0, Vector3.UP * (deep - SHINES_FROM))


static func new_look() -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = LOOK
	look.set_shader_parameter(&"color", GreatEye.COLOR)
	return look


func presence() -> float:
	return smoothstep(0.0, 1.0, open)


func _physics_process(delta: float) -> void:
	_rests -= delta
	_clock += delta
	if _is_awake:
		if who == null or _clock > _stays or _far_from_rim() > AWAY * _wide or not is_in_view(_looked_at(), BESIDE):
			_is_awake = false
			_rests = RESTS
			Effects.sound(self, Vector3.ZERO, preload("res://audio/lid_opens.wav"), LIDS_DB, 1.5)
	elif who == null or _rests > 0.0 or _far_from_rim() > CLOSE * _wide or not is_in_view(_looked_at(), VIEW):
		_clock = 0.0
	elif _clock > AFTER:
		_wake()


func _wake() -> void:
	_is_awake = true
	_clock = 0.0
	looks = Vector2.ZERO
	Effects.sound(self, Vector3.ZERO, preload("res://audio/lid_opens.wav"), LIDS_DB)
	Effects.sound(self, Vector3.ZERO, preload("res://audio/it_stirs.wav"), MOANS_DB, 0.85)
	who.shaken.emit(SHAKES)


func _far_from_rim() -> float:
	var at := Vector2(who.position.x, who.position.z)
	return at.distance_to(at.clamp(_hole.position, _hole.end))


## Whoever stands at the rim and wants to know what is down there looks at about that place.
func _looked_at() -> Vector3:
	return Vector3(position.x, position.y * 0.5, position.z)


## From whoever looks in to the other side of the hole.
func _way_across() -> Vector2:
	var way := _hole.get_center() - Vector2(who.position.x, who.position.z)
	return way.normalized() if way.length() > 0.1 else _up


## They do not see the bottom right in front of them. This is in the middle of all that they do see, and
## as deep down as the eye.
func _in_sight() -> Vector2:
	var at := Vector2(who.position.x, who.position.z)
	var across := _way_across()
	var half := minf(_hole.size.x / maxf(absf(across.x), 0.01), _hole.size.y / maxf(absf(across.y), 0.01)) * 0.5
	var middle := at.distance_to(_hole.get_center())
	var deep := who.eyes().y - position.y
	var hidden := minf(maxf(middle - half, 0.0) * deep / who.eyes().y, middle + half)
	return at + across * (hidden + middle + half) * 0.5 * (deep + DEEPER) / deep


func _process(delta: float) -> void:
	_time += delta
	open = move_toward(open, 1.0 if _is_awake else 0.0, delta / (OPENS_IN if _is_awake else SHUTS_IN))
	if who and not _sheet.visible:
		_up = _way_across()
		_at = _in_sight()
	_glimmer = move_toward(_glimmer, 1.0 if who and _rests <= 0.0 else 0.0, delta / GLIMMERS_IN)
	var faint := _glimmer * (0.6 + 0.4 * sin(_time * BREATHES))
	_light.light_energy = SHINES * _opens * presence() + GLIMMERS * faint
	_light.visible = _light.light_energy > 0.0
	_sheet.visible = _light.visible
	if _sheet.visible:
		_look_up(maxf(presence(), SEAM * faint), delta)


func _look_up(bright: float, delta: float) -> void:
	if who:
		var step := 1.0 - exp(-TURNS * delta)
		_up = _up.slerp(_way_across(), step)
		_at = _at.lerp(_in_sight(), step)
		var to := Vector2(who.position.x, who.position.z) - _hole.get_center()
		looks = looks.lerp((Vector2(to.dot(Vector2(-_up.y, _up.x)), to.dot(_up)) / _wide).limit_length(1.0), step)
	var place := Vector3(_at.x, position.y - DEEPER, _at.y)
	for value: Array in [[&"place", place], [&"up", _up], [&"looks", looks], [&"open", _opens * presence()], [&"power", POWER * bright]]:
		_sheet.material_override.set_shader_parameter(value[0], value[1])
