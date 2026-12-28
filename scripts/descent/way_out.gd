class_name WayOut
extends MeshInstance3D
## Shows the way back to the elevator with arrows of light on the ground, once somebody has thrown
## the main switch. They begin in every room of the floor. It also knows for any place where to go
## next and how far it still is.

const LOOK := preload("res://scripts/descent/way_out.gdshader")
## Metres from one arrow to the next, how wide and long each of them is, how thick, and how high it
## lies.
const GAP := 2.4
const ARROW := Vector2(0.6, 0.45)
const THICK := 0.17
const HIGH := 0.035
## An arrow points the way that goes on over so many metres before and behind it.
const SMOOTH := 0.8

var _plan: FloorPlan
## The door through which somebody leaves each room, and the metres from there to the elevator.
var _doors: Dictionary[RoomPlan, Vector3] = {}
var _left: Dictionary[RoomPlan, float] = {}
var _corners := PackedVector3Array()
## For each corner: the place of its room in the way out, and how far it is from there.
var _where := PackedVector2Array()


## The ways of the whole floor have to be there.
func _init(plan: FloorPlan, ways: Ways) -> void:
	_plan = plan
	var escape := plan.escape
	for room in escape.in_order():
		var side := escape.exit_of(room)
		var next := plan.neighbour(room, side)
		_doors[room] = room.door_at(side)
		_left[room] = _left[next] + _doors[room].distance_to(_doors[next]) if next else 0.0
	for room in _doors:
		var place := escape.place_of(room)
		var from := room.middle
		if room == plan.room_of_switch():
			from = plan.errand.main_switch().stand()
		elif room in escape.route:
			from = _doors[escape.route[place - 1]]
		_lay_arrows(ways.between(from, _doors[room], false), place, _left[room])
	mesh = shape_of(_corners, _where)
	material_override = new_look()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Three corners for each side, and for each of them where it is.
static func shape_of(corners: PackedVector3Array, places: PackedVector2Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_TEX_UV] = places
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return shape


static func new_look() -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = LOOK
	look.set_shader_parameter(&"color", BuiltFloor.EXIT)
	return look


## So many rooms of the way out are gone.
func forget(how_many: int) -> void:
	material_override.set_shader_parameter(&"gone", float(how_many))


## The door through which somebody there has to go.
func next_from(at: Vector3) -> Vector3:
	return _doors[_plan.room_near(at)]


## Metres to the elevator, from door to door.
func metres_from(at: Vector3) -> float:
	var room := _plan.room_near(at)
	return at.distance_to(_doors[room]) + _left[room]


## The same from the door through which somebody leaves that room.
func metres_after(room: RoomPlan) -> float:
	return _left[room]


## All doors from there to the elevator.
func doors_from(at: Vector3) -> PackedVector3Array:
	var doors := PackedVector3Array()
	var room := _plan.room_near(at)
	while room:
		doors.append(_doors[room])
		room = _plan.neighbour(room, _plan.escape.exit_of(room))
	return doors


## Along the way to a door from which it is that far to the elevator.
func _lay_arrows(way: PackedVector2Array, place: int, metres: float) -> void:
	var curve := Curve2D.new()
	for at in way:
		curve.add_point(at)
	var length := curve.get_baked_length()
	var along := length - GAP * 0.5
	while along > 0.0:
		var from := curve.sample_baked(maxf(along - SMOOTH, 0.0))
		var to := curve.sample_baked(minf(along + SMOOTH, length))
		_add_arrow(curve.sample_baked(along), (to - from).normalized(), Vector2(place, metres + length - along))
		along -= GAP


## Two bars that meet at its tip.
func _add_arrow(at: Vector2, ahead: Vector2, where: Vector2) -> void:
	var middle := Vector3(at.x, 0.0, at.y)
	middle.y = maxf(_plan.ground_at(middle), 0.0) + HIGH
	var way := Vector3(ahead.x, 0.0, ahead.y)
	var tip := middle + way * ARROW.y * 0.5
	for side: float in [-0.5, 0.5]:
		var out := middle - way * ARROW.y * 0.5 + way.cross(Vector3.UP) * ARROW.x * side
		var back := way * THICK
		_corners.append_array([tip, out, out - back, tip, out - back, tip - back])
	for i in 12:
		_where.append(where)
