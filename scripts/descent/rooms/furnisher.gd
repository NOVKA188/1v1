class_name Furnisher
extends RefCounted
## Puts together what stands in one room of a floor below, seen from its middle and no matter where its
## doors are. What turns up in more than one kind of room is in here: tables, chairs, shelves, crates
## and the like.
##
## Whatever somebody can run into keeps to whole metres, so whoever looks for a way can count them.

const Pattern := ArenaBlock.Pattern
const HALF := RoomPlan.INSIDE * 0.5

const WOOD := Color("6b5138")
const DARK_WOOD := Color("40301f")
const STEEL := Color("666b73")
const IRON := Color("3a3d43")
const BLACK := Color("131417")
const WHITE := Color("a9aaa3")
const PAPER := Color("b9b4a3")
const CARDBOARD := Color("7a6143")
const RUST := Color("6a412c")
const RUBBER := Color("1b1c1f")
const CLOTH := Color("8d887a")
const FLAME := Color("ffc06a")

var theme: DepthTheme
var chance := RandomNumberGenerator.new()
var things: Array[Thing] = []
## Where there is no floor, seen from above.
var holes: Array[Rect2] = []

## Where the middle of the room is, and how often it is turned by a quarter.
var _middle := Vector3.ZERO
var _quarters := 0
var _with_looks := false
## For lines that somebody has drawn, so that whatever comes after them is the same without them.
var _hand := RandomNumberGenerator.new()


## What is only there to be looked at takes a while, and whoever wants to know where somebody can
## stand does not need it.
func _init(of: DepthTheme, luck: int) -> void:
	theme = of
	chance.seed = luck
	_hand.seed = luck


func with_looks(middle: Vector3, quarters: int) -> Furnisher:
	_middle = middle
	_quarters = quarters
	_with_looks = true
	return self


func thing(x: float, z: float, quarters := 0) -> Thing:
	return _add(Vector3(x, 0.0, z), quarters)


## Nobody runs into it, so it can be turned by any angle and lie on its side.
func loose(where: Vector3, yaw: float, lean := 0.0) -> Thing:
	return _add(where, 0, yaw, lean)


## At the wall on that side, so far to the right of its middle as you see it. Its z leads away from
## the wall. It needs so many metres of wall behind it.
func against(side: int, along: float, wide := 0.5) -> Thing:
	var frame := RoomPlan.facing(RoomPlan.way(side) * HALF, -RoomPlan.way(side))
	var it := _add(frame * Vector3(along, 0.0, 0.0), (4 - side) % 4)
	it.hangs = wide
	return it


## Right at that place, whose z leads away from a wall.
func beside(place: Transform3D) -> Thing:
	return _add(place.origin, posmod(roundi(atan2(place.basis.z.x, place.basis.z.z) / PI * 2.0), 4))


func _add(where: Vector3, quarters: int, spin := 0.0, lean := 0.0) -> Thing:
	var it := Thing.new(where, quarters, spin, lean)
	things.append(it.in_room(_middle, _quarters) if _with_looks else it.without_looks())
	return it


func luck(share: float) -> bool:
	return chance.randf() < share


func some(least: float, most: float) -> float:
	return chance.randf_range(least, most)


func pick(from: Array) -> Variant:
	return from[chance.randi() % from.size()]


# --- To sit on, to work at, to sleep on -----------------------------------


## Its back is at +z.
func chair(where: Vector3, yaw: float, color: Color, lean := 0.0) -> Thing:
	var it := loose(where, yaw, lean)
	it.look(Vector3(0.0, 0.42, 0.0), Vector3(0.46, 0.06, 0.46), color)
	it.look(Vector3(0.0, 0.56, 0.21), Vector3(0.44, 0.42, 0.05), color)
	for x: float in [-0.19, 0.19]:
		it.look(Vector3(x, 0.0, -0.19), Vector3(0.045, 0.42, 0.045), IRON)
		it.look(Vector3(x, 0.0, 0.21), Vector3(0.045, 0.6, 0.045), IRON)
	return it


## On its side.
func fallen_chair(where: Vector3, yaw: float, color: Color) -> Thing:
	return chair(where + Vector3.UP * 0.23, yaw, color, PI * 0.5)


## Seen from above it is that big, and it carries what stands on it 0.78 m above the ground.
func table(x: float, z: float, size: Vector2, color: Color) -> Thing:
	var it := thing(x, z)
	it.solid(Vector3(0.0, 0.7, 0.0), Vector3(size.x, 0.08, size.y), color).with_trim()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var foot := corner * (size * 0.5 - Vector2.ONE * 0.1)
		it.look(Vector3(foot.x, 0.0, foot.y), Vector3(0.07, 0.7, 0.07), IRON)
	return it


## Its pillow is at -z.
func mattress(where: Vector3, yaw: float, blanket: Color) -> Thing:
	var it := loose(where, yaw)
	it.look(Vector3.ZERO, Vector3(0.85, 0.13, 1.9), CLOTH)
	it.look(Vector3(0.0, 0.13, -0.72), Vector3(0.52, 0.09, 0.32), WHITE)
	it.look(Vector3(some(-0.08, 0.08), 0.12, some(0.2, 0.5)), Vector3(0.93, 0.06, 1.05), blanket, 0.0, some(-0.15, 0.15))
	return it


# --- To keep things in ----------------------------------------------------


func crate(x: float, z: float, high := 1.0, color := Color.TRANSPARENT) -> Thing:
	var paint: Color = color if color.a > 0.0 else theme.things[chance.randi() % theme.things.size()]
	var it := thing(x, z)
	it.solid(Vector3.ZERO, Vector3(1.0, high, 1.0), paint).with_trim()
	for way in 4:
		var turned := Basis(Vector3.UP, way * PI * 0.5)
		for y: float in [0.08, high - 0.08]:
			it.look(turned * Vector3(0.0, 0.0, 0.5) + Vector3.UP * (y - 0.06), (turned * Vector3(1.02, 0.0, 0.05)).abs() + Vector3.UP * 0.12, paint.darkened(0.3))
	return it


## Boxes on two boards, between four posts. Its long side is along z, three metres of it.
func rack(x: float, z: float, posts: Color, what: Array[Color]) -> Thing:
	var it := thing(x, z)
	it.solid(Vector3.ZERO, Vector3(1.0, 2.6, 3.0), theme.things[0]).as_core()
	for side: float in [-0.47, 0.47]:
		for end: float in [-1.46, 1.46]:
			it.look(Vector3(side, 0.0, end), Vector3(0.09, 2.75, 0.09), posts)
		for high: float in [0.12, 1.32]:
			it.look(Vector3(side, high, 0.0), Vector3(0.06, 0.1, 2.9), posts.darkened(0.25))
	for high: float in [0.2, 1.4]:
		it.look(Vector3(0.0, high, 0.0), Vector3(0.96, 0.04, 2.9), theme.things[0].darkened(0.3))
		for i in 3:
			var size := Vector3(some(0.78, 0.92), some(0.75, 1.02), some(0.8, 0.92))
			var color: Color = pick(what)
			it.look(Vector3(some(-0.03, 0.03), high + 0.04, (i - 1) * 0.95), size, color.darkened(some(0.0, 0.25)))
	return it


## Round, and as high as somebody's chest.
func barrel(x: float, z: float, color: Color) -> Thing:
	var it := thing(x, z)
	it.round_solid(Vector3.ZERO, 0.8, 1.1, color).with_trim()
	for high: float in [0.05, 0.52, 0.99]:
		it.round_look(Vector3(0.0, high, 0.0), 0.84, 0.06, color.darkened(0.35))
	return it


# --- To light a corner ----------------------------------------------------


## Some have burnt down further than others.
func candle(it: Thing, where: Vector3) -> void:
	var high := some(0.06, 0.26)
	it.round_look(where, 0.07, high, Color("cfc3a2"))
	it.light(where + Vector3.UP * high, Vector3(0.025, 0.06, 0.025), FLAME, 1.0)


# --- All over the place ---------------------------------------------------


func papers(count: int, from: Vector2, to: Vector2) -> void:
	var it := loose(Vector3.ZERO, 0.0)
	for i in count:
		it.top(Vector3(some(from.x, to.x), 0.002 + i * 0.0006, some(from.y, to.y)), Vector2(0.21, 0.3), PAPER.darkened(some(0.0, 0.35)), some(0.0, TAU))


## The sign that all of them drew who had dreamt of it.
func omen(it: Thing, on: Transform3D, radius: float, thick: float, color: Color, opens := -1.0) -> void:
	if _with_looks:
		it.draw(on, Omen.lines(radius, theme.omen if opens < 0.0 else opens, _hand), thick, color)


## Its rows are above that place.
func words(it: Thing, text: String, on: Transform3D, high: float, color: Color) -> void:
	if not _with_looks:
		return
	var points := PackedVector2Array()
	for line in Scrawl.lines_of(text, high, _hand):
		points.append(line.from)
		points.append(line.to)
	it.draw(on, points, high * 0.14, color)
