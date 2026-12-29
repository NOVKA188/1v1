class_name Shards
extends MultiMeshInstance3D
## The glass of a lamp that has burst. It rains down and stays wherever it comes to lie, also on a
## table. All of it is drawn at once, and once nothing falls any more it costs next to nothing.

const COUNT := 28
const COLOR := Color("aebcc4")
const PIECE := Vector3(0.09, 0.15, 0.012)
## Some are smaller and some are bigger.
const SIZES := Vector2(0.45, 1.5)
## How quickly it falls, in m/s², how fast it flies apart, and how much faster along with a shot, in m/s.
const DROP := 14.0
const APART := 1.5
const ALONG := 1.8
const SPIN := 11.0
const LANDS := preload("res://audio/glass_lands.wav")
const LANDING := -7.0

static var _mesh: PrismMesh

var _high := 0.0
var _from := PackedVector3Array()
var _speed := PackedVector3Array()
## When each of them comes to lie, in seconds, how it lies there, and how big it is.
var _lands := PackedFloat32Array()
var _lies: Array[Basis] = []
var _axes := PackedVector3Array()
var _time := 0.0
var _last := 0.0
var _first := INF
var _is_quiet := false


## From a tube that is so long and hangs so high, and somebody may have shot at it along that way. If it is
## quiet, all of it has been lying there for a while.
func _init(long: float, high: float, way: Vector3, quietly: bool) -> void:
	_high = high
	_is_quiet = quietly
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _piece()
	multimesh.instance_count = COUNT
	material_override = PlainShapes.glinting(COLOR)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# They are moved in every picture anyway.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-4.0, -high - 0.5, -4.0), Vector3(8.0, high + 1.0, 8.0))
	for i in COUNT:
		_from.append(Vector3((float(i) / (COUNT - 1) - 0.5) * long, 0.0, 0.0))
		_speed.append(Vector3(randfn(0.0, 0.5), randf_range(-0.6, 0.5), randfn(0.0, 0.5)) * APART + way * randf() * ALONG)
		var turned := Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)
		_lies.append(turned.scaled_local(Vector3.ONE * randf_range(SIZES.x, SIZES.y)))
		_axes.append(Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), 1.0).normalized())


static func _piece() -> PrismMesh:
	if _mesh == null:
		_mesh = PrismMesh.new()
		_mesh.size = PIECE
	return _mesh


func _ready() -> void:
	for i in COUNT:
		_lands.append(_time_to_fall(i, _height_below(i)))
		_first = minf(_first, _lands[i])
		_last = maxf(_last, _lands[i])
	if _is_quiet:
		_time = _last
	_show()


func is_falling() -> bool:
	return _time < _last


## Where each of them is right now, in the world.
func places() -> PackedVector3Array:
	var found := PackedVector3Array()
	for i in COUNT:
		found.append(to_global(_place_of(i)))
	return found


func _place_of(i: int) -> Vector3:
	var seconds := minf(_time, _lands[i])
	return _from[i] + _speed[i] * seconds + Vector3.DOWN * DROP * 0.5 * seconds * seconds


func _time_to_fall(i: int, metres: float) -> float:
	var up := _speed[i].y
	return (up + sqrt(up * up + 2.0 * DROP * metres)) / DROP


## How far it is down to whatever is there, which may be a table.
func _height_below(i: int) -> float:
	var flat := _speed[i] * _time_to_fall(i, _high) * Vector3(1.0, 0.0, 1.0)
	var over := to_global(_from[i] + flat)
	return Trace.line(self, over, over + Vector3.DOWN * (_high + 0.2), null, 0.0, false).distance - PIECE.z


func _process(delta: float) -> void:
	if not is_falling():
		set_process(false)
		return
	if _time < _first and _time + delta >= _first:
		Effects.sound(get_parent(), to_global(Vector3.UP * _place_of(_lands.find(_first)).y), LANDS, LANDING, randf_range(0.9, 1.1))
	_time += delta
	_show()


func _show() -> void:
	for i in COUNT:
		var falls_for := _lands[i] - _time
		var turned := Basis(_axes[i], falls_for * SPIN) * _lies[i] if falls_for > 0.0 else _lies[i]
		multimesh.set_instance_transform(i, Transform3D(turned, _place_of(i)))
