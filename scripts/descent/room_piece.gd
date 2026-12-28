class_name RoomPiece
extends RefCounted
## One shape in a room of a floor below: what an ArenaBlock is made from, as long as nobody has
## to stand on it yet.

const Shape := ArenaBlock.Shape
const Pattern := ArenaBlock.Pattern

var shape := Shape.BOX
## The middle of its base.
var at := Vector3.ZERO
var size := Vector3.ONE
## Quarter turns to the left.
var turns := 0
var paint := Color.WHITE
var pattern := Pattern.NONE
var accent := Color.BLACK
var glow := 0.0
## Its edges can be boosted off and get a line of light.
var trimmed := false
## Nobody meets it otherwise.
var solid := true
## Something else is drawn in its place.
var seen := true
## How far it leans to its side, and how far it is turned beyond the quarters, in radians. Only
## for what nobody can run into.
var lean := 0.0
var spin := 0.0


func _init(where: Vector3, how_big: Vector3, color: Color) -> void:
	at = where
	size = how_big
	paint = color


func with_pattern(which: Pattern, color: Color) -> RoomPiece:
	pattern = which
	accent = color
	return self


func with_trim() -> RoomPiece:
	trimmed = true
	return self


## Shines by itself, and is only there to be looked at.
func as_light(how_much := 1.0) -> RoomPiece:
	glow = how_much
	solid = false
	return self


## Only there to be looked at.
func as_look(sideways := 0.0, around := 0.0) -> RoomPiece:
	solid = false
	lean = sideways
	spin = around
	return self


## Everybody runs into it, but it is not drawn.
func as_core() -> RoomPiece:
	seen = false
	return self


## The ground that it takes up, seen from above.
func ground() -> Rect2:
	var wide := Vector2(size.x, size.z) if turns % 2 == 0 else Vector2(size.z, size.x)
	return Rect2(Vector2(at.x, at.z) - wide * 0.5, wide)


func top() -> float:
	return at.y + size.y


## How high somebody stands on it there. Ramps rise towards +x, until they are turned.
func height_at(where: Vector2) -> float:
	if shape != Shape.RAMP:
		return top()
	var inside := (where - Vector2(at.x, at.z)).rotated(turns * PI * 0.5)
	return at.y + size.y * clampf(inside.x / size.x + 0.5, 0.0, 1.0)


## Turns it around the middle of its room.
func turned(quarters: int) -> RoomPiece:
	at = at.rotated(Vector3.UP, quarters * PI * 0.5).snapped(Vector3.ONE * 0.001)
	turns = (turns + quarters) % 4
	return self


## Where it is, how it is turned and how big it is.
func place() -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(0.0, turns * PI * 0.5 + spin, lean)) * Basis.from_scale(size), at)


func to_block() -> ArenaBlock:
	var block := ArenaBlock.new()
	block.shape = shape
	block.role = ArenaBlock.Role.COVER
	block.size = size
	block.position = at
	block.rotation = Vector3(0.0, turns * PI * 0.5 + spin, lean)
	block.visible = seen
	block.trimmed = trimmed
	block.paint = paint
	block.pattern = pattern
	block.accent = accent
	block.glow = glow
	block.solid = solid
	return block
