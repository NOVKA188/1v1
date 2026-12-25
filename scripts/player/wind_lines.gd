extends MeshInstance3D
## Thin streaks in the air that rush past at high speed. Walls of one plain
## colour show little movement, so without them speed is hard to see.

const STREAKS := 320
## They fade in between these speeds.
const STARTS := 9.5
const FULL := 17.0
const BRIGHTEST := 0.7
## Streaks are as long as you travel in this many seconds.
const SHUTTER := 0.05

var _travel := Vector3.FORWARD
var _strength := 0.0

@onready var _player: Fighter = $"../.."


func _ready() -> void:
	mesh = _make_streaks()
	_player.passed_gate.connect(func(turn: float) -> void: _travel = _travel.rotated(Vector3.UP, turn))


func _process(delta: float) -> void:
	var s := _player.state
	var speed := maxf(s.flat_speed(), -s.velocity.y)
	var goal := smoothstep(STARTS, FULL, speed) * BRIGHTEST * Settings.options.camera_motion / 100.0
	_strength = lerpf(_strength, goal, 1.0 - exp(-8.0 * delta))
	_travel = _travel.lerp(s.velocity * SHUTTER, 1.0 - exp(-14.0 * delta))
	visible = _strength > 0.005
	material_override.set_shader_parameter(&"strength", minf(_strength, 1.0))
	material_override.set_shader_parameter(&"travel", _travel)


## Every streak is two triangles. The shader moves their corners into place.
func _make_streaks() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var spots := PackedVector3Array()
	var corners := PackedVector2Array()
	var triangles := PackedInt32Array()
	for i in STREAKS:
		var spot := Vector3(rng.randf(), rng.randf(), rng.randf())
		for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			spots.append(spot)
			corners.append(corner)
		for corner in [0, 1, 2, 0, 2, 3]:
			triangles.append(i * 4 + corner)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_INDEX] = triangles
	var streaks := ArrayMesh.new()
	streaks.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return streaks
