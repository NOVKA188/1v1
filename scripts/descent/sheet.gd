class_name Sheet
extends RefCounted
## Something flat in a room of a floor below, on the ground or on a wall: a stain, a scratch, one line
## of a letter, or what a wall is lined with. Only the side that somebody can see is drawn.
##
## It lies on a plane that has x to the right, y up and z towards whoever looks at it.

const ROUND := 12
## So far off the ground or the wall, in metres.
const OFF := 0.006

## Against the clock.
var points := PackedVector3Array()
var normal := Vector3.UP
var paint := Color.WHITE
var glow := 0.0
var pattern := ArenaBlock.Pattern.NONE
var accent := Color.BLACK


func _init(on: Transform3D, corners: PackedVector2Array, color: Color) -> void:
	normal = on.basis.z
	paint = color
	for corner in corners:
		points.append(on * Vector3(corner.x, corner.y, OFF))


## Seen from above. Up on the plane is ahead, where somebody looks who is turned like that.
static func on_ground(at: Vector3, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), at)


static func strip(on: Transform3D, from: Vector2, to: Vector2, wide: float, color: Color) -> Sheet:
	var along := from.direction_to(to) * wide * 0.5
	var aside := along.orthogonal() * -1.0
	return Sheet.new(on, [from - along - aside, to + along - aside, to + along + aside, from - along + aside], color)


## Around that point of the plane.
static func square(on: Transform3D, at: Vector2, size: Vector2, color: Color) -> Sheet:
	var half := size * 0.5
	return Sheet.new(on, [at - half, at + Vector2(half.x, -half.y), at + half, at + Vector2(-half.x, half.y)], color)


## Round, but with a rim that goes in and out.
static func blob(on: Transform3D, at: Vector2, radius: float, color: Color, chance: RandomNumberGenerator) -> Sheet:
	var corners := PackedVector2Array([at])
	for i in ROUND:
		corners.append(at + Vector2.from_angle(TAU * i / ROUND) * radius * chance.randf_range(0.72, 1.0))
	corners.append(corners[1])
	return Sheet.new(on, corners, color)


func with_pattern(which: ArenaBlock.Pattern, color: Color) -> Sheet:
	pattern = which
	accent = color
	return self


## How much it shines by itself, from 0 to 1.
func as_light(how_much: float) -> Sheet:
	glow = how_much
	return self
