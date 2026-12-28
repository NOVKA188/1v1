class_name MonsterShape
extends RefCounted
## What a monster looks like at one moment: a round head, tubes for the trunk, the arms and the
## legs, and two eyes. It is as plain as the figure on a restroom door, only that something is
## wrong with it.
##
## All parts are drawn from one mesh, a ball that comes apart in the middle, so a whole monster is
## a single thing to draw. This is the list of where each part goes, the way a MultiMesh wants it.
## Points are seen from the feet, with -z ahead.

enum Part { HEAD, TRUNK, SHOULDERS, THIGH_L, THIGH_R, SHIN_L, SHIN_R, UPPER_L, UPPER_R, FOREARM_L, FOREARM_R, EYE_L, EYE_R }

const PARTS := 13
## Twelve numbers for the place of a part, and four more for how thick it is at its upper end,
## half its length, how much it glows, and how thick it is at its lower end.
const NUMBERS := 16
const RINGS := 5
const SIDES := 12

static var _ball: ArrayMesh

var numbers := PackedFloat32Array()


func _init() -> void:
	numbers.resize(PARTS * NUMBERS)


## From one point to another, with round ends. It may get thinner on the way.
func tube(part: Part, from: Vector3, to: Vector3, thick: float, thick_at_end := -1.0, glow := 0.0) -> void:
	var way := to - from
	var length := way.length()
	var up := way / length if length > 0.001 else Vector3.UP
	var side := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	_put(part, Basis(side, up, side.cross(up)), (from + to) * 0.5, thick if thick_at_end < 0.0 else thick_at_end, length * 0.5, glow, thick)


func ball(part: Part, at: Vector3, radius: float, glow := 0.0) -> void:
	_put(part, Basis.IDENTITY, at, radius, 0.0, glow, radius)


## Two bones that bend towards that side.
func limb(upper: Part, lower: Part, from: Vector3, to: Vector3, bones: Vector2, bends_to: Vector3, thick: Vector3) -> void:
	var way := (to - from).limit_length((bones.x + bones.y) * 0.999)
	var length := maxf(way.length(), absf(bones.x - bones.y) + 0.001)
	var along := way.normalized()
	var out := (bends_to - along * bends_to.dot(along)).normalized()
	var share := (bones.x * bones.x - bones.y * bones.y + length * length) / (2.0 * length)
	var joint := from + along * share + out * sqrt(maxf(bones.x * bones.x - share * share, 0.0))
	tube(upper, from, joint, thick.x, thick.y)
	tube(lower, joint, from + along * length, thick.y, thick.z)


func place_of(part: Part) -> Transform3D:
	var i := part * NUMBERS
	return Transform3D(
			Basis(Vector3(numbers[i], numbers[i + 4], numbers[i + 8]), Vector3(numbers[i + 1], numbers[i + 5], numbers[i + 9]),
					Vector3(numbers[i + 2], numbers[i + 6], numbers[i + 10])),
			Vector3(numbers[i + 3], numbers[i + 7], numbers[i + 11]))


## Moves a part without changing its shape.
func move(part: Part, to: Transform3D) -> void:
	var i := part * NUMBERS
	for row in 3:
		numbers[i + row * 4] = to.basis.x[row]
		numbers[i + row * 4 + 1] = to.basis.y[row]
		numbers[i + row * 4 + 2] = to.basis.z[row]
		numbers[i + row * 4 + 3] = to.origin[row]


## Makes a part this many times as big as it is.
func shrink(part: Part, share: float) -> void:
	var i := part * NUMBERS + 12
	for which: int in [0, 1, 3]:
		numbers[i + which] *= share


func _put(part: Part, turn: Basis, at: Vector3, upper: float, half: float, glow: float, lower: float) -> void:
	move(part, Transform3D(turn, at))
	var i := part * NUMBERS + 12
	numbers[i] = upper
	numbers[i + 1] = half
	numbers[i + 2] = glow
	numbers[i + 3] = lower


## A ball of one metre whose halves know which one they are. The shader pulls them apart.
static func mesh() -> ArrayMesh:
	if _ball == null:
		_ball = _make_ball()
	return _ball


static func _make_ball() -> ArrayMesh:
	var points := PackedVector3Array()
	var halves := PackedVector2Array()
	var corners := PackedInt32Array()
	for half in 2:
		for ring in RINGS:
			var lift := (1.0 if half == 0 else -1.0) * PI * 0.5 * (1.0 - ring / (RINGS - 1.0))
			for side in SIDES + 1:
				var turn := TAU * side / SIDES
				points.append(Vector3(cos(turn) * cos(lift), sin(lift), sin(turn) * cos(lift)))
				halves.append(Vector2(1.0 - half, 0.0))
	var row := SIDES + 1
	for half in 2:
		for ring in RINGS - 1:
			for side in SIDES:
				_add_square(corners, (half * RINGS + ring) * row + side, row, half == 0)
	# The tube between them.
	for side in SIDES:
		_add_square(corners, (RINGS - 1) * row + side, RINGS * row, true)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = points
	arrays[Mesh.ARRAY_TEX_UV] = halves
	arrays[Mesh.ARRAY_INDEX] = corners
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


## Two triangles between a point, the next one, and those that far below them.
static func _add_square(corners: PackedInt32Array, at: int, below: int, is_upper: bool) -> void:
	var square := [at, at + 1, at + below, at + 1, at + below + 1, at + below]
	if is_upper:
		square.reverse()
	corners.append_array(PackedInt32Array(square))
