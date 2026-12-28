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
## Between two footprints, in metres.
const STEP := 0.62

var theme: DepthTheme
var chance := RandomNumberGenerator.new()
var things: Array[Thing] = []
## Where there is no floor, seen from above.
var holes: Array[Rect2] = []
## Somebody has turned their back on this room, and since then everything that has a face looks to where
## they were just then. Nowhere, and all of it is still as it was left.
var turned_to := Vector3.INF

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


# --- What is different once nobody has looked -----------------------------


## Only what nobody can run into may be different then. It must not ask for any luck, or everything after
## it is different, too, and it must not add another thing, or the wrong ones are left out.
func has_changed() -> bool:
	return turned_to != Vector3.INF


## What may ask for as much as it wants.
func wild(least: float, most: float) -> float:
	return _hand.randf_range(least, most)


## How far something at that place of a thing is turned: as it was left, or to where somebody was.
func yaw(it: Thing, at: Vector3, as_left: float) -> float:
	it.that_changes(at)
	return it.yaw_to(turned_to, at) if has_changed() else as_left


## Whoever was in here has come out and gone to where somebody was, as far as the wall. Their feet are bare
## and wet. It has to come last, because they go around whatever is there already.
func footprints(from: Vector3, color: Color) -> void:
	var it := loose(Vector3.ZERO, 0.0)
	for corner: Vector3 in [Vector3.ZERO, Vector3(4.0, 0.0, 4.0), Vector3(-4.0, 0.0, 4.0), Vector3(4.0, 0.0, -4.0), Vector3(-4.0, 0.0, -4.0)]:
		it.that_changes(corner)
	if not has_changed():
		return
	var most := Vector3(HALF, 0.0, HALF) - Vector3(0.5, 0.0, 0.5)
	var way := it.seen_from_it(turned_to).clamp(-most, most) - from
	way.y = 0.0
	var turned := Basis(Vector3.UP, atan2(-way.x, -way.z))
	for i in floori(way.length() / STEP):
		var at := from + way.normalized() * (i + 1.0) * STEP + turned.x * (0.11 if i % 2 else -0.11)
		if _is_open(at):
			it.top(at + turned * Vector3(0.0, 0.003, -0.07), Vector2(0.12, 0.14), color, turned.get_euler().y)
			it.top(at + turned * Vector3(0.0, 0.003, 0.08), Vector2(0.085, 0.1), color, turned.get_euler().y)


## Whether somebody could walk at that place of the room.
func _is_open(at: Vector3) -> bool:
	var there := Transform3D(Basis(Vector3.UP, _quarters * PI * 0.5), _middle) * at
	return not holes.any(func(hole: Rect2) -> bool: return hole.grow(0.15).has_point(Vector2(at.x, at.z)))\
			and not things.any(func(thing: Thing) -> bool: return thing.ground().has_point(Vector2(there.x, there.z)))


# --- To sit on, to work at, to sleep on -----------------------------------


## The same for something that is turned as a whole and stands at that place of the room.
func yaw_at(where: Vector3, as_left: float) -> float:
	return Thing.new(where, 0, 0.0, 0.0).in_room(_middle, _quarters).yaw_to(turned_to) if has_changed() else as_left


## Its back is at +z.
func chair(where: Vector3, as_left: float, color: Color, lean := 0.0) -> Thing:
	var it := loose(where, yaw_at(where, as_left), lean).that_changes()
	it.look(Vector3(0.0, 0.42, 0.0), Vector3(0.46, 0.06, 0.46), color)
	it.look(Vector3(0.0, 0.56, 0.21), Vector3(0.44, 0.42, 0.05), color)
	for x: float in [-0.19, 0.19]:
		it.look(Vector3(x, 0.0, -0.19), Vector3(0.045, 0.42, 0.045), IRON)
		it.look(Vector3(x, 0.0, 0.21), Vector3(0.045, 0.6, 0.045), IRON)
	return it


## On its side, until nobody looks.
func fallen_chair(where: Vector3, as_left: float, color: Color) -> Thing:
	return chair(where, as_left, color) if has_changed() else chair(where + Vector3.UP * 0.23, as_left, color, PI * 0.5)


## Seen from above it is that big, and it carries what stands on it 0.78 m above the ground.
func table(x: float, z: float, size: Vector2, color: Color) -> Thing:
	var it := thing(x, z)
	it.solid(Vector3(0.0, 0.7, 0.0), Vector3(size.x, 0.08, size.y), color).with_trim()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var foot := corner * (size * 0.5 - Vector2.ONE * 0.1)
		it.look(Vector3(foot.x, 0.0, foot.y), Vector3(0.07, 0.7, 0.07), IRON)
	return it


## Two of them, with their toes at -z.
func shoes(it: Thing, at: Vector3, as_left: float, color: Color, spin := 0.0) -> void:
	var way := yaw(it, at, as_left)
	var turned := Basis(Vector3.UP, way + spin)
	for x: float in [-0.075, 0.075]:
		it.look(at + turned * Vector3(x, 0.0, 0.0), Vector3(0.1, 0.07, 0.28), color, 0.0, way)


## Somebody on their knees who looks to -z. They pray with their hands before their face, or lie with it
## on the ground, until nobody looks. Then all of them sit up.
func kneeler(it: Thing, at: Vector3, as_left: float, color: Color, is_down: bool) -> void:
	is_down = is_down and not has_changed()
	var on := Transform3D(Basis(Vector3.UP, yaw(it, at, as_left)), at)
	var hips := Vector3(0.0, 0.42, 0.34)
	var chest := Vector3(0.0, 0.3, -0.24) if is_down else Vector3(0.0, 0.9, 0.06)
	for side: float in [-1.0, 1.0]:
		var knee := Vector3(side * 0.13, 0.1, -0.1)
		it.rod(on * knee, on * Vector3(side * 0.13, 0.08, 0.5), 0.17, color)
		it.rod(on * knee, on * (hips + Vector3(side * 0.1, 0.0, 0.0)), 0.2, color)
		it.rod(on * (hips + Vector3(side * 0.1, -0.08, 0.0)), on * (chest + Vector3(side * 0.12, 0.0, 0.0)), 0.27, color)
		var shoulder := chest + Vector3(side * 0.27, 0.0, 0.0)
		var elbow := Vector3(side * 0.27, 0.1, -0.55) if is_down else Vector3(side * 0.24, 0.62, -0.22)
		var hand := Vector3(side * 0.2, 0.07, -0.9) if is_down else Vector3(side * 0.05, 0.86, -0.42)
		it.rod(on * shoulder, on * elbow, 0.13, color)
		it.rod(on * elbow, on * hand, 0.12, color)
	it.rod(on * (chest + Vector3.LEFT * 0.27), on * (chest + Vector3.RIGHT * 0.27), 0.19, color)
	var head := on * (Vector3(0.0, 0.03, -0.55) if is_down else Vector3(0.0, 1.03, -0.12))
	for ring: Vector3 in [Vector3(0.18, 0.04, 0.0), Vector3(0.27, 0.15, 0.04), Vector3(0.18, 0.05, 0.19)]:
		it.round_look(head + Vector3.UP * ring.z, ring.x, ring.y, color)


## Its pillow is at -z. Nobody lies on it, until nobody looks. Then somebody does, with the blanket over
## their head.
func mattress(where: Vector3, turned: float, blanket: Color) -> Thing:
	var it := loose(where, turned).that_changes()
	it.look(Vector3.ZERO, Vector3(0.85, 0.13, 1.9), CLOTH)
	it.look(Vector3(0.0, 0.13, -0.72), Vector3(0.52, 0.09, 0.32), WHITE)
	it.look(Vector3(some(-0.08, 0.08), 0.12, some(0.2, 0.5)), Vector3(0.93, 0.06, 1.05), blanket, 0.0, some(-0.15, 0.15))
	if has_changed():
		for part: Array in [[-0.68, 0.36, 0.27, 0.34], [-0.3, 0.66, 0.24, 0.5], [0.12, 0.54, 0.22, 0.5], [0.55, 0.42, 0.17, 0.5]]:
			it.look(Vector3(0.0, 0.13, part[0]), Vector3(part[1], part[2], part[3]), blanket)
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
	it.that_changes()
	for high: float in [0.2, 1.4]:
		it.look(Vector3(0.0, high, 0.0), Vector3(0.96, 0.04, 2.9), theme.things[0].darkened(0.3))
		for i in 3:
			var size := Vector3(some(0.78, 0.92), some(0.75, 1.02), some(0.8, 0.92))
			var color: Color = pick(what)
			var box := it.look(Vector3(some(-0.03, 0.03), high + 0.04, (i - 1) * 0.95), size, color.darkened(some(0.0, 0.25)))
			if has_changed():
				_open_box(it, Vector3(0.0, high + 0.04, (i - 1) * 0.95), size, box.paint)
	return it


## To both sides, and nothing is in it.
func _open_box(it: Thing, at: Vector3, size: Vector3, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		it.front(at + Vector3(side * (size.x * 0.5 + 0.035), size.y * 0.52, 0.0), Vector2(size.z - 0.12, size.y - 0.14), BLACK, 0.0, side * PI * 0.5)
		it.look(at + Vector3(side * (size.x * 0.5 + 0.12), 0.0, 0.0), Vector3(0.03, size.y * 0.34, size.z - 0.1), color.lightened(0.1), side * -0.5)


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


func papers(count: int, from: Vector2, to: Vector2) -> Thing:
	var it := loose(Vector3.ZERO, 0.0)
	for i in count:
		it.top(Vector3(some(from.x, to.x), 0.002 + i * 0.0006, some(from.y, to.y)), Vector2(0.21, 0.3), PAPER.darkened(some(0.0, 0.35)), some(0.0, TAU))
	return it


## The sign that all of them drew who had dreamt of it. Once nobody looks, it opens.
func omen(it: Thing, on: Transform3D, radius: float, thick: float, color: Color, opens := -1.0) -> void:
	it.that_changes(on.origin)
	if _with_looks:
		var how_far := 1.0 if has_changed() else theme.omen if opens < 0.0 else opens
		it.draw(on, Omen.lines(radius, how_far, _hand), thick, color)


## Its rows are above that place. Once nobody looks, it may say something else.
func words(it: Thing, text: String, on: Transform3D, high: float, color: Color, later := "") -> void:
	if later:
		it.that_changes(on.origin)
	if not _with_looks:
		return
	var points := PackedVector2Array()
	for line in Scrawl.lines_of(later if later and has_changed() else text, high, _hand):
		points.append(line.from)
		points.append(line.to)
	it.draw(on, points, high * 0.14, color)
