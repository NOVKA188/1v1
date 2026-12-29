class_name Thing
extends RefCounted
## One piece of furniture on a floor below, with everything that belongs to it. It is put together
## around its own place, and it is in its room as a whole or not at all.

## For whatever nobody looks at yet.
static var _nothing := RoomPiece.new(Vector3.ZERO, Vector3.ONE, Color.BLACK)

## Everybody runs into these.
var pieces: Array[RoomPiece] = []
## And these are only there to be looked at.
var looks: Array[RoomPiece] = []
var sheets: Array[Sheet] = []
## So much wall it needs behind it, in metres, or 0 if it stands on its own.
var hangs := 0.0
## Where something of it is that is not the same any more once nobody has looked for a while.
var restless := PackedVector3Array()
## Where something of it opens that nobody has built.
var openings: Array[Transform3D] = []

var _frame := Transform3D.IDENTITY
## Quarter turns to the left, and how far it is turned beyond them and leans to its side.
var _turns := 0
var _spin := 0.0
var _lean := 0.0
var _with_looks := true


## It can be turned by quarters, or by any angle and lie on its side if nobody runs into it.
func _init(where: Vector3, quarters: int, spin: float, lean: float) -> void:
	_turns = quarters
	_spin = spin
	_lean = lean
	_frame = Transform3D(Basis.from_euler(Vector3(0.0, quarters * PI * 0.5 + spin, lean)), where)


## Only where somebody can stand matters, so nothing else is made.
func without_looks() -> Thing:
	_with_looks = false
	return self


## In a room with its middle there, and turned like that.
func in_room(middle: Vector3, quarters: int) -> Thing:
	_frame = Transform3D(Basis(Vector3.UP, quarters * PI * 0.5), middle) * _frame
	_turns = (_turns + quarters) % 4
	return self


## At that place of it.
func that_changes(where := Vector3.ZERO) -> Thing:
	restless.append(_frame * where)
	return self


## At that place of it, and it faces whoever stands in front of the thing.
func that_opens(where: Vector3) -> Thing:
	openings.append(_frame * Transform3D(Basis.IDENTITY, where))
	return self


func at() -> Vector3:
	return _frame.origin


## That place, seen from it.
func seen_from_it(goal: Vector3) -> Vector3:
	return _frame.affine_inverse() * goal


## How far something at that place of it has to be turned to look there.
func yaw_to(goal: Vector3, from := Vector3.ZERO) -> float:
	var way := seen_from_it(goal) - from
	return atan2(-way.x, -way.z)


# --- What it is made of, seen from its own place --------------------------


func solid(where: Vector3, size: Vector3, color: Color) -> RoomPiece:
	var piece := RoomPiece.new((_frame * where).snapped(Vector3.ONE * 0.001), size, color)
	piece.turns = _turns
	pieces.append(piece)
	return piece


func round_solid(where: Vector3, wide: float, high: float, color: Color) -> RoomPiece:
	var piece := solid(where, Vector3(wide, high, wide), color)
	piece.shape = RoomPiece.Shape.PILLAR
	return piece


func look(where: Vector3, size: Vector3, color: Color, lean := 0.0, spin := 0.0) -> RoomPiece:
	if not _with_looks:
		return _nothing
	var piece := RoomPiece.new(_frame * where, size, color).as_look(_lean + lean, _spin + spin)
	piece.turns = _turns
	looks.append(piece)
	return piece


func round_look(where: Vector3, wide: float, high: float, color: Color) -> RoomPiece:
	var piece := look(where, Vector3(wide, high, wide), color)
	piece.shape = RoomPiece.Shape.PILLAR
	return piece


func light(where: Vector3, size: Vector3, color: Color, how_much := 0.8) -> RoomPiece:
	var piece := look(where, size, color)
	piece.glow = how_much
	return piece


## From here to there, whichever way that is.
func bar(from: Vector3, to: Vector3, thick: float, color: Color) -> RoomPiece:
	if not _with_looks:
		return _nothing
	var start := _frame * from
	var way := _frame * to - start
	var out := way.normalized()
	var piece := RoomPiece.new(start, Vector3(thick, way.length(), thick), color)
	looks.append(piece.as_look(acos(clampf(out.y, -1.0, 1.0)), atan2(out.z, -out.x)))
	return piece


func rod(from: Vector3, to: Vector3, thick: float, color: Color) -> RoomPiece:
	var piece := bar(from, to, thick, color)
	piece.shape = RoomPiece.Shape.PILLAR
	return piece


# --- What is flat ---------------------------------------------------------


## Upright around that point, and it faces whoever stands in front of the thing, or turned from there.
func front(where: Vector3, size: Vector2, color: Color, glow := 0.0, turned := 0.0) -> void:
	_add_flat(Transform3D(Basis(Vector3.UP, turned), where), size, color, glow)


## Lies on something.
func top(where: Vector3, size: Vector2, color: Color, spin := 0.0, glow := 0.0) -> void:
	_add_flat(Sheet.on_ground(where, spin), size, color, glow)


func _add_flat(on: Transform3D, size: Vector2, color: Color, glow: float) -> void:
	if _with_looks:
		sheets.append(Sheet.square(_frame * on, Vector2.ZERO, size, color).as_light(glow))


## Lines on a plane of its own, one after the other: from, to, from, to.
func draw(on: Transform3D, points: PackedVector2Array, thick: float, color: Color, glow := 0.0) -> void:
	if not _with_looks:
		return
	for i in range(0, points.size(), 2):
		sheets.append(Sheet.strip(_frame * on, points[i], points[i + 1], thick, color).as_light(glow))


# --- Where it stands ------------------------------------------------------


## The ground that it takes up in its room, or nothing if nobody runs into it. What is below the
## ground takes up none.
func ground() -> Rect2:
	var all := Rect2()
	for piece in pieces:
		if piece.top() > 0.0:
			all = all.merge(piece.ground()) if all.has_area() else piece.ground()
	return all


## How much its room would be without it.
func worth() -> float:
	return maxf(ground().get_area(), 1.0)


## The wall behind it.
func side() -> int:
	return (4 - _turns) % 4


## Where that is along the wall behind it.
func along() -> float:
	return at().x if side() % 2 == 0 else at().z


## Around the middle of its room, together with whatever somebody can run into.
func turn(quarters: int) -> void:
	in_room(Vector3.ZERO, quarters)
	for piece in pieces:
		piece.turned(quarters)
