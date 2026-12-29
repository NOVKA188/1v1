class_name Foundations
## What is on the fifth floor. Nobody has built any of these rooms for people to work in. Some of them
## were dug by those who came down here to pray, and some nobody has dug at all.

const Pattern := ArenaBlock.Pattern
const WOOD := Furnisher.DARK_WOOD
const STEEL := Furnisher.STEEL
const IRON := Furnisher.IRON
const BLACK := Furnisher.BLACK
const CLOTH := Furnisher.CLOTH
const STONE := Color("4a4a50")
const OLD_STONE := Color("35353b")
const EARTH := Color("2f2724")
const DUG := Color("1a1513")
const PAINT := Color("7d2a20")
const BLOOD := Color("32110e")
const SKIN := Color("6f5b5a")
const PALE := Color("8a7872")
const VEIN := Color("4a2f38")
const NAIL := Color("a39a84")
const TOOTH := Color("a59d89")
const GUM := Color("4b2426")
const HAIR := Color("0f0e10")
const STAR := Color("cfd9ff")
const DUST := Color("37363f")
const NOTHING := Color("030305")
## Somebody on their knees, and somebody with their face on the ground, in metres.
const HIGH := 1.2
const LOW := 0.7


static func purposes() -> Array[Purpose]:
	return [
		Purpose.of("Chapel", _chapel).high(7.0),
		Purpose.of("Cells", _cells).high(4.0).on(Color("2f3036"), Color("232429")),
		Purpose.of("Graves", _graves).high(5.0).on(EARTH, EARTH),
		Purpose.of("Hair", _hair).high(6.0).with_own_ceiling(),
		Purpose.of("Finger", _finger).high(8.0).with_own_ceiling(),
		Purpose.of("Teeth", _teeth).high(5.6).on(GUM.darkened(0.3), GUM.darkened(0.5)).with_all_of_it().with_own_ceiling(),
		Purpose.of("Night", _night).high(9.0).on(DUST, DUST).lined(9.0, NOTHING).under(NOTHING).with_own_ceiling().watched_by(SkyLids.in_room),
		Purpose.of("Office", _office_above).high(5.0).under(Color("3b4048")).with_own_ceiling(),
		Purpose.of("Lid", _lid).high(6.4).with_all_of_it().with_own_ceiling().watched_by(LidEye.in_room),
		Purpose.of("Kneeling", _kneeling).high(7.0).on(OLD_STONE, Color("26262b")).with_own_ceiling()\
				.that_tells(preload("res://audio/they_pray_loop.wav"), -15.0).watched_by(HoleEye.in_room),
	]


static func ways() -> Purpose:
	return Purpose.new().on(OLD_STONE, Color("26262b"))


static func beside() -> Array[Callable]:
	return [_niche, _niche, _roots, _chains, _praying_mark, _bones]


# --- What more than one of them has ---------------------------------------


static func _root(f: Furnisher, it: Thing, from: Vector3, way: Vector3, long: float, thick: float, color: Color) -> void:
	var before := from
	for i in 5:
		way = (way + Vector3(f.some(-0.4, 0.4), f.some(-0.3, 0.1), f.some(-0.4, 0.4))).normalized()
		var next := before + way * long / 5.0
		it.rod(before, next, thick * (1.0 - i * 0.17), color)
		before = next


# --- Beside the way -------------------------------------------------------


static func _niche(f: Furnisher, it: Thing) -> void:
	it.front(Vector3(0.0, 1.3, 0.004), Vector2(0.9, 0.9), BLACK)
	it.look(Vector3(0.0, 0.78, 0.12), Vector3(1.05, 0.08, 0.26), STONE)
	it.look(Vector3(0.0, 1.74, 0.06), Vector3(1.05, 0.08, 0.14), STONE)
	for i in f.chance.randi_range(1, 4):
		f.candle(it, Vector3(-0.36 + i * 0.22, 0.86, f.some(0.08, 0.18)))


static func _roots(f: Furnisher, it: Thing) -> void:
	for i in 5:
		_root(f, it, Vector3(f.some(-0.9, 0.9), 3.6, 0.05), Vector3(f.some(-0.3, 0.3), -1.0, 0.1), f.some(1.6, 3.4), f.some(0.08, 0.17), HAIR.lightened(0.05))


static func _chains(f: Furnisher, it: Thing) -> void:
	for x: float in [-0.45, 0.45]:
		it.rod(Vector3(x, 1.9, 0.0), Vector3(x, 1.9, 0.08), 0.14, IRON)
		var end := Vector3(x + f.some(-0.1, 0.1), f.some(1.0, 1.3), 0.1)
		it.rod(Vector3(x, 1.9, 0.07), end, 0.04, IRON)
		it.rod(end, end + Vector3.DOWN * 0.1, 0.16, IRON)
	it.top(Vector3(0.0, 0.003, 0.5), Vector2(0.9, 0.6), BLOOD, f.some(0.0, TAU))


static func _praying_mark(f: Furnisher, it: Thing) -> void:
	f.omen(it, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, 0.006)), 0.75, 0.07, PAINT)
	for x: float in [-0.7, 0.0, 0.7]:
		f.candle(it, Vector3(x, 0.0, f.some(0.25, 0.45)))


static func _bones(f: Furnisher, it: Thing) -> void:
	for i in 14:
		var at := Vector3(f.some(-0.8, 0.8), 0.04, f.some(0.12, 0.7))
		var way := Vector3.RIGHT.rotated(Vector3.UP, f.some(0.0, TAU)) * f.some(0.08, 0.22)
		it.rod(at - way, at + way, 0.045, TOOTH)
	it.look(Vector3(0.1, 0.0, 0.4), Vector3(0.19, 0.2, 0.24), TOOTH, 0.0, f.some(-0.7, 0.7))


# --- Chapel ---------------------------------------------------------------


## Benches that somebody has carried down five floors, and what they pray to is painted on the wall. It
## is only empty while somebody looks.
static func _chapel(f: Furnisher) -> void:
	for z: float in [-1.0, 1.0, 3.0]:
		for x: float in [-3.0, 3.0]:
			var it := f.thing(x, z)
			it.solid(Vector3(0.0, 0.38, 0.0), Vector3(3.0, 0.08, 0.6), WOOD).with_trim()
			it.solid(Vector3(0.0, 0.46, 0.26), Vector3(3.0, 0.5, 0.08), WOOD)
			for side: float in [-1.35, 1.35]:
				it.look(Vector3(side, 0.0, 0.0), Vector3(0.1, 0.38, 0.55), WOOD)
			it.that_changes(Vector3(0.0, 0.0, -0.9))
			for place: float in [-0.85, 0.65] if f.has_changed() else []:
				f.kneeler(it, Vector3(place + f.wild(-0.2, 0.2), 0.0, -0.95), 0.0, CLOTH.darkened(f.wild(0.45, 0.6)), false)
	var altar := f.thing(0.0, -3.0)
	altar.solid(Vector3.ZERO, Vector3(3.0, 1.0, 1.0), STONE).with_trim()
	altar.look(Vector3(0.0, 0.99, 0.0), Vector3(1.4, 0.03, 1.06), PAINT.darkened(0.4))
	altar.look(Vector3(0.0, 0.4, 0.515), Vector3(1.4, 0.6, 0.02), PAINT.darkened(0.4))
	for i in 9:
		f.candle(altar, Vector3(-1.35 + i * 0.34, 1.0, f.some(-0.36, 0.36)))
	var wall := f.against(0, 0.0, 5.0)
	f.omen(wall, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.9, 0.007)), 2.3, 0.17, PAINT)
	var carpet := f.loose(Vector3.ZERO, 0.0)
	carpet.top(Vector3(0.0, 0.003, 1.0), Vector2(1.5, 7.0), PAINT.darkened(0.55))
	for side in [1, 3]:
		var banner := f.against(side, 0.0, 1.6)
		banner.look(Vector3(0.0, 2.2, 0.05), Vector3(1.5, 3.4, 0.04), PAINT.darkened(0.5))
		f.omen(banner, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.2, 0.075)), 0.55, 0.06, CLOTH)


# --- Cells ----------------------------------------------------------------


## They have locked themselves in, and the keys lie outside.
static func _cells(f: Furnisher) -> void:
	for x: float in [-2.5, 2.5]:
		var it := f.thing(x, 0.0)
		it.solid(Vector3.ZERO, Vector3(2.0, 2.7, 7.0), IRON).as_core()
		it.look(Vector3.ZERO, Vector3(1.96, 0.06, 6.96), DUG)
		it.look(Vector3(0.0, 2.6, 0.0), Vector3(2.0, 0.1, 7.0), IRON)
		for side: float in [-0.95, 0.95]:
			for i in 19:
				it.look(Vector3(side, 0.0, (i - 9) * 0.383), Vector3(0.05, 2.6, 0.05), STEEL)
			it.look(Vector3(side, 1.2, 0.0), Vector3(0.06, 0.07, 6.9), STEEL)
		for z: float in [-3.45, -1.15, 1.15, 3.45]:
			for i in 5:
				it.look(Vector3((i - 2) * 0.38, 0.0, z), Vector3(0.05, 2.6, 0.05), STEEL)
		for z: float in [-2.3, 0.0, 2.3]:
			if f.luck(0.55):
				f.kneeler(it, Vector3(f.some(-0.3, 0.3), 0.06, z + f.some(-0.4, 0.4)), f.some(0.0, TAU), CLOTH.darkened(0.45), f.luck(0.3))
			else:
				it.look(Vector3(-0.4, 0.06, z), Vector3(0.85, 0.12, 1.9), CLOTH.darkened(0.4))
				it.round_look(Vector3(0.6, 0.06, z + 0.7), 0.35, 0.3, IRON)
	var keys := f.loose(Vector3(f.some(-0.3, 0.3), 0.01, f.some(-0.3, 0.3)), f.some(0.0, TAU))
	keys.look(Vector3.ZERO, Vector3(0.1, 0.02, 0.1), STEEL)
	for i in 4:
		keys.look(Vector3(0.09, 0.0, 0.0).rotated(Vector3.UP, i * 0.7), Vector3(0.14, 0.015, 0.03), STEEL, 0.0, i * 0.7)


# --- Graves ---------------------------------------------------------------


## They have dug one for each of them, and six are taken. Or only the last one is.
static func _graves(f: Furnisher) -> void:
	for i in 7:
		var x := -3.0 + (i % 4) * 2.0 if i < 4 else -2.0 + (i - 4) * 2.0
		var z := -2.0 if i < 4 else 2.0
		var it := f.thing(roundf(x), z).that_changes()
		it.solid(Vector3(0.0, 0.0, -1.3), Vector3(0.7, 0.9, 0.16), STONE).with_trim()
		it.look(Vector3(0.0, 0.9, -1.3), Vector3(0.44, 0.16, 0.16), STONE)
		if (i == 6) != f.has_changed():
			it.top(Vector3(0.0, 0.004, 0.1), Vector2(1.0, 2.1), BLACK)
			for side: float in [-0.6, 0.6]:
				it.look(Vector3(side, 0.0, 0.1), Vector3(0.2, 0.1, 2.3), DUG.lightened(0.05))
			it.bar(Vector3(0.75, 0.0, 0.5), Vector3(0.9, 1.2, 0.35), 0.05, WOOD)
			it.look(Vector3(0.74, 0.0, 0.52), Vector3(0.24, 0.3, 0.04), IRON)
			for lump in 12 if i == 6 else 7:
				it.look(Vector3(-f.wild(0.8, 1.7 if i == 6 else 1.05), 0.0, f.wild(-0.7, 0.9)), Vector3.ONE * f.wild(0.15, 0.4), DUG.lightened(0.05), f.wild(-0.4, 0.4), f.wild(0.0, TAU))
		else:
			it.look(Vector3(0.0, 0.0, 0.1), Vector3(0.95, 0.16, 2.1), DUG.lightened(0.04))
			it.look(Vector3(0.0, 0.14, 0.1), Vector3(0.6, 0.12, 1.7), DUG.lightened(0.06))
			f.omen(it, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, -1.218)), 0.2, 0.025, BLACK)


# --- Hair -----------------------------------------------------------------


## It comes through the ceiling and goes on through the ground. Once nobody looks, all of it grows the
## same way.
static func _hair(f: Furnisher) -> void:
	for at: Vector2 in [Vector2(-3.0, -2.0), Vector2(0.0, -3.0), Vector2(3.0, -1.0), Vector2(-1.0, 1.0), Vector2(2.0, 3.0), Vector2(-3.0, 3.0)]:
		var it := f.thing(at.x, at.y)
		it.round_solid(Vector3.ZERO, 0.8, 6.0, HAIR).as_core()
		for i in 9:
			var way := i * TAU / 9.0 + f.some(-0.3, 0.3)
			var low := Vector3(cos(way), 0.0, sin(way)) * f.some(0.2, 0.42)
			var middle := Vector3(cos(way + 0.9), 0.0, sin(way + 0.9)) * f.some(0.12, 0.3) + Vector3.UP * f.some(2.2, 3.4)
			var high := Vector3(cos(way + 1.7), 0.0, sin(way + 1.7)) * f.some(0.3, 0.7) + Vector3.UP * 6.0
			it.rod(low, middle, f.some(0.12, 0.2), HAIR.lightened(f.some(0.0, 0.05)))
			it.rod(middle, high, f.some(0.12, 0.2), HAIR.lightened(f.some(0.0, 0.05)))
		var to_you := -f.yaw(it, Vector3.ZERO, 0.0) - PI * 0.5
		for i in 5:
			var way := f.some(0.0, TAU)
			var long := f.some(0.8, 1.7)
			if f.has_changed():
				way = to_you + (i - 2) * 0.28
				long *= 2.1
			_root(f, it, Vector3(cos(way) * 0.3, 0.12, sin(way) * 0.3), Vector3(cos(way), -0.05, sin(way)), long, 0.1, HAIR)
	var loose := f.loose(Vector3.ZERO, 0.0)
	for i in 26:
		var at := Vector3(f.some(-6.0, 6.0), 6.0, f.some(-6.0, 6.0))
		loose.rod(at, at + Vector3(f.some(-0.2, 0.2), -f.some(1.2, 3.4), f.some(-0.2, 0.2)), 0.035, HAIR)


# --- Finger ---------------------------------------------------------------


## It has come through the ceiling and rests on the ground. There has to be a hand above it, and it knows
## where you are.
static func _finger(f: Furnisher) -> void:
	var it := f.thing(0.0, 0.0)
	it.round_solid(Vector3.ZERO, 3.0, 2.6, SKIN).as_core()
	it.solid(Vector3(0.0, 2.6, 1.0), Vector3(3.0, 5.4, 3.0), SKIN).as_core()
	_flesh(it, Transform3D(Basis(Vector3.UP, f.yaw(it, Vector3.ZERO, 0.0)), Vector3.ZERO))
	for i in 10:
		var way := i * TAU / 10.0
		_crack(f, it, way + f.some(-0.2, 0.2), f.some(1.6, 3.4))
	for i in 18:
		var way := f.some(0.0, TAU)
		it.look(Vector3(cos(way), 0.0, sin(way)) * f.some(1.7, 3.6), Vector3.ONE * f.some(0.15, 0.55), STONE.darkened(f.some(0.0, 0.3)), f.some(-0.5, 0.5), f.some(0.0, TAU))


## Its nail is at -z.
static func _flesh(it: Thing, on: Transform3D) -> void:
	var points: Array[Vector3] = [Vector3(0.0, 8.4, 2.3), Vector3(0.0, 5.2, 1.7), Vector3(0.0, 2.7, 0.75), Vector3(0.0, 0.75, -0.35)]
	for i in 3:
		it.rod(on * points[i], on * points[i + 1], 2.9 - i * 0.22, SKIN)
	for i in 4:
		it.rod(on * (points[3] + Vector3(0.0, -0.45, -0.12) * i * 0.45), on * (points[3] + Vector3(0.0, -0.45, -0.12) * (i + 1.0) * 0.45), 2.36 - i * i * 0.2, SKIN)
	# Its skin is folded at each joint.
	for joint in [1, 2]:
		for fold in 3:
			var at := points[joint] + (points[joint - 1] - points[joint + 1]).normalized() * (fold - 1) * 0.3
			var along := (points[joint - 1] - points[joint + 1]).normalized() * 0.05
			it.rod(on * (at - along), on * (at + along), 3.02 - joint * 0.2, VEIN)
	var nail := (points[3] - points[2]).normalized()
	for i in 5:
		var x := (i - 2) * 0.32
		var out := Vector3(x, 0.0, 0.0) + Vector3(0.0, 0.42, -0.98) * (1.24 - absf(x) * 0.42)
		it.bar(on * (points[2].lerp(points[3], 0.62) + out), on * (points[3] + out + nail * 0.42), 0.34, NAIL)


static func _crack(f: Furnisher, it: Thing, way: float, long: float) -> void:
	var on := Sheet.on_ground(Vector3(0.0, 0.003, 0.0))
	var before := Vector2.from_angle(way) * 1.1
	for i in 6:
		way += f.some(-0.35, 0.35)
		var next := before + Vector2.from_angle(way) * long / 6.0
		it.draw(on, [before, next], 0.15 * (1.0 - i / 6.0) + 0.02, BLACK)
		before = next


# --- Teeth ----------------------------------------------------------------


## Two rows of them around a hole that goes down much too far. It closes a bit once nobody looks, but
## never so far that somebody could take it for ground.
static func _teeth(f: Furnisher) -> void:
	f.holes.append(Rect2(-2.5, -2.5, 5.0, 5.0))
	var it := f.loose(Vector3.ZERO, 0.0)
	var share := 0.62 if f.has_changed() else 1.0
	for side: float in [-1.0, 1.0]:
		it.solid(Vector3(side * 3.0, -RoomPlan.DEEP, 0.0), Vector3(1.0, RoomPlan.DEEP - 0.5, 7.0), GUM)
		it.solid(Vector3(0.0, -RoomPlan.DEEP, side * 3.0), Vector3(5.0, RoomPlan.DEEP - 0.5, 1.0), GUM)
	for way in 4:
		var on := Transform3D(Basis(Vector3.UP, way * PI * 0.5), Vector3.ZERO)
		it.rod(on * Vector3(-2.9, -0.05, 2.75), on * Vector3(2.9, -0.05, 2.75), 0.62, GUM)
		it.that_changes(on * Vector3(0.0, 0.4, 2.2))
		for i in 6:
			_tooth(f, it, on * Vector3(-2.35 + i * 0.94, -0.1, 2.62), on * Vector3((-2.0 + i * 0.8) * share, f.some(0.55, 0.95) / share, 1.95 * share), 0.5)
		for i in 5:
			_tooth(f, it, on * Vector3(-1.9 + i * 0.95, -1.5, 2.5), on * Vector3(-1.5 + i * 0.75, -0.95, 1.55), 0.42)
	for i in 9:
		var spot := Vector3(f.some(-5.4, 5.4), 0.0, f.some(3.6, 5.6) * f.pick([-1.0, 1.0]))
		it.top(spot + Vector3.UP * 0.003, Vector2(f.some(0.4, 1.1), f.some(0.3, 0.8)), GUM.darkened(0.45), f.some(0.0, TAU))


static func _tooth(f: Furnisher, it: Thing, from: Vector3, to: Vector3, wide: float) -> void:
	var color := TOOTH.darkened(f.some(0.0, 0.35))
	it.rod(from, from.lerp(to, 0.45), wide, color)
	it.rod(from.lerp(to, 0.4), from.lerp(to, 0.75), wide * 0.72, color)
	it.rod(from.lerp(to, 0.7), to, wide * 0.38, color)


# --- Night ----------------------------------------------------------------


## There is a sky down there, and it is none that anybody knows. Its stars do not stay where they are.
static func _night(f: Furnisher) -> void:
	var sky := f.loose(Vector3.ZERO, 0.0)
	var signs := _along(Omen.lines(5.6, 0.8, RandomNumberGenerator.new()), 110) if f.has_changed() else PackedVector2Array()
	for i in 110:
		var at := Vector3(f.some(-6.4, 6.4), 8.98, f.some(-6.4, 6.4))
		var size := f.some(0.02, 0.05) if i % 9 else f.some(0.07, 0.11)
		if signs:
			at = Vector3(signs[i].x, 8.98, signs[i].y)
		sky.light(at, Vector3(size, 0.01, size), STAR.lerp(Color("ffc9a8"), f.some(0.0, 0.5)), f.some(0.45, 1.0))
	for x: float in [-4.0, 4.0]:
		for z: float in [-4.0, 4.0]:
			sky.that_changes(Vector3(x, 8.4, z))
	sky.that_opens(Vector3(0.0, 8.93, 0.0))
	for i in 34:
		var at := Vector3(f.some(-6.0, 6.0), 0.0, f.some(-6.0, 6.0))
		for blade in 3:
			sky.bar(at, at + Vector3(f.some(-0.16, 0.16), f.some(0.25, 0.6), f.some(-0.16, 0.16)), 0.02, DUST.lightened(0.1))
	# One tree, and somebody has hung up lamps on it that nobody has lit.
	var tree := f.thing(-1.0, 1.0)
	tree.round_solid(Vector3.ZERO, 0.7, 2.6, WOOD.darkened(0.45))
	for i in 7:
		var way := i * TAU / 7.0
		var from := Vector3(0.0, f.some(1.9, 2.6), 0.0)
		var out := from + Vector3(cos(way) * f.some(1.0, 1.9), f.some(0.7, 1.7), sin(way) * f.some(1.0, 1.9))
		tree.rod(from, out, 0.16, WOOD.darkened(0.45))
		for twig in 2:
			tree.rod(out, out + Vector3(f.some(-0.7, 0.7), f.some(0.1, 0.8), f.some(-0.7, 0.7)), 0.06, WOOD.darkened(0.45))
	var bench := f.thing(3.0, -2.0)
	bench.solid(Vector3(0.0, 0.4, 0.0), Vector3(1.8, 0.08, 0.6), WOOD).with_trim()
	for side: float in [-0.7, 0.7]:
		bench.look(Vector3(side, 0.0, 0.0), Vector3(0.08, 0.4, 0.5), IRON)


## So many points on those lines, all of them as far apart.
static func _along(lines: PackedVector2Array, count: int) -> PackedVector2Array:
	var long := 0.0
	for i in range(0, lines.size(), 2):
		long += lines[i].distance_to(lines[i + 1])
	var found := PackedVector2Array()
	var line := 0
	var before := 0.0
	for i in count:
		var at := i * long / count
		while at > before + lines[line].distance_to(lines[line + 1]):
			before += lines[line].distance_to(lines[line + 1])
			line += 2
		found.append(lines[line].move_toward(lines[line + 1], at - before))
	return found


# --- An office where nobody could work ------------------------------------


## It is on the ceiling, down to the cups on its desks. Somebody works there after all.
static func _office_above(f: Furnisher) -> void:
	for x: float in [-2.4, 2.4]:
		for i in 3:
			var it := f.loose(Vector3(x, 5.0, (i - 1) * 3.0), 0.0, PI)
			it.look(Vector3(0.0, 0.7, 0.0), Vector3(2.8, 0.08, 1.0), Furnisher.WOOD)
			for side: float in [-1.3, 1.3]:
				it.look(Vector3(side, 0.0, 0.0), Vector3(0.08, 0.7, 0.9), IRON)
			it.look(Vector3(0.0, 0.78, 0.2), Vector3(0.62, 0.42, 0.05), BLACK)
			it.look(Vector3(0.0, 0.78, -0.2), Vector3(0.44, 0.03, 0.15), BLACK)
			it.that_changes(Vector3(0.0, 0.8, 0.0))
			if f.has_changed():
				it.front(Vector3(0.0, 0.99, 0.172), Vector2(0.56, 0.36), Offices.SCREEN, 0.6, PI)
				it.draw(Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.99, 0.17)), Omen.eye(0.2), 0.016, BLACK)
			it.round_look(Vector3(f.some(0.7, 1.2), 0.78, f.some(-0.3, 0.3)), 0.09, 0.1, CLOTH)
			f.chair(Vector3(x + f.some(-0.5, 0.5), 5.0, (i - 1) * 3.0 - 1.0), f.some(-0.4, 0.4), Color("39465c"), PI)
	var plant := f.loose(Vector3(5.4, 5.0, 5.2), 0.0, PI)
	plant.round_look(Vector3.ZERO, 0.5, 0.45, Color("6e4a35"))
	for i in 6:
		plant.bar(Vector3(0.0, 0.42, 0.0), Vector3(f.some(-0.4, 0.4), f.some(0.8, 1.2), f.some(-0.4, 0.4)), 0.035, Color("4a4128"))
	# What would be the ceiling is where you stand, with the lamps on it.
	for x: float in [-3.0, 3.0]:
		var lamp := f.thing(x, 0.0)
		lamp.solid(Vector3.ZERO, Vector3(1.0, 0.3, 3.0), STEEL).with_trim()
		lamp.top(Vector3(0.0, 0.304, 0.0), Vector2(0.8, 2.8), Color("4c4f52"))
	var door := f.against(0, 0.0, 1.6)
	door.look(Vector3(0.0, 2.6, 0.03), Vector3(1.2, 2.4, 0.06), Furnisher.WOOD)
	door.look(Vector3(0.42, 3.7, 0.08), Vector3(0.12, 0.05, 0.06), STEEL)


# --- Lid ------------------------------------------------------------------


## One of its walls is warm, and it is shut.
static func _lid(f: Furnisher) -> void:
	var it := f.against(0, 0.0, 10.0).that_opens(Vector3(0.0, 3.0, 0.0))
	it.look(Vector3(0.0, 0.0, 0.03), Vector3(10.0, 6.4, 0.06), SKIN)
	for i in 5:
		var high := 1.0 - i * 0.2
		it.look(Vector3(0.0, 3.0 - high * 2.1, 0.08 + i * 0.07), Vector3(8.6 * high + 0.6, high * 4.2, 0.12), PALE.lerp(SKIN, 0.75 - i * 0.12))
	var on := Transform3D(Basis.IDENTITY, Vector3(0.0, 2.35, 0.43))
	var before := Vector2(-4.3, 0.62)
	for i in 14:
		var share := (i + 1) / 14.0
		var next := Vector2(-4.3 + share * 8.6, 0.62 - sin(share * PI) * 0.62)
		it.draw(on, [before, next], 0.12, BLACK)
		if i % 2 == 0:
			it.rod(on * Vector3(next.x, next.y, 0.0), on * Vector3(next.x * 1.09, next.y - 0.75, 0.75), 0.07, HAIR)
		before = next
	for i in 13:
		var from := Vector2(f.some(-4.6, 4.6), f.some(0.3, 5.9))
		var way := f.some(0.0, TAU)
		for part in 4:
			way += f.some(-0.6, 0.6)
			var to := from + Vector2.from_angle(way) * f.some(0.35, 0.7)
			if absf(to.x) < 4.9 and to.y > 0.1 and to.y < 6.3:
				it.draw(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.064)), [from, to], 0.07 - part * 0.012, VEIN)
			from = to
	for x: float in [-3.0, 0.0, 3.0]:
		var one := f.thing(x, 1.0)
		var is_down := f.luck(0.4)
		one.solid(Vector3.ZERO, Vector3(0.8, LOW if is_down else HIGH, 0.8), CLOTH).as_core()
		f.kneeler(one, Vector3.ZERO, f.some(-0.15, 0.15), CLOTH.darkened(0.3), is_down)
		for i in 3:
			f.candle(one, Vector3(f.some(-0.6, 0.6), 0.0, -0.8 + f.some(-0.2, 0.2)))


# --- Kneeling -------------------------------------------------------------


## All of them who came down here to pray are still doing so. They have turned to stone, around the
## place that they had been looking for.
static func _kneeling(f: Furnisher) -> void:
	f.holes.append(Rect2(-1.5, -1.5, 3.0, 3.0))
	var rim := f.loose(Vector3.ZERO, 0.0)
	for side: float in [-1.0, 1.0]:
		rim.solid(Vector3(side * 2.0, -RoomPlan.DEEP, 0.0), Vector3(1.0, RoomPlan.DEEP - 0.5, 5.0), OLD_STONE)
		rim.solid(Vector3(0.0, -RoomPlan.DEEP, side * 2.0), Vector3(3.0, RoomPlan.DEEP - 0.5, 1.0), OLD_STONE)
		rim.look(Vector3(side * 1.6, 0.0, 0.0), Vector3(0.2, 0.12, 3.4), STONE)
		rim.look(Vector3(0.0, 0.0, side * 1.6), Vector3(3.4, 0.12, 0.2), STONE)
	for i in 8:
		var way := i * TAU / 8.0
		var at := (Vector3(cos(way), 0.0, sin(way)) * 3.4).round()
		var it := f.thing(at.x, at.z)
		var is_down := f.luck(0.4)
		it.solid(Vector3.ZERO, Vector3(0.8, LOW if is_down else HIGH, 0.8), STONE).as_core()
		f.kneeler(it, Vector3.ZERO, atan2(at.x, at.z), STONE.darkened(f.some(0.0, 0.2)), is_down)
		for candle in 2:
			f.candle(it, Vector3(f.some(-0.5, 0.5), 0.0, 0.0) - at.normalized() * 0.75)
	var said := f.against(0, f.pick([-3.4, 3.4]), 4.0)
	f.words(said, "WE ARE ITS\nDREAM", Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, 0.007)), 0.42, PAINT, "YOU ARE\nITS DREAM")
	var other := f.against(2, f.pick([-3.4, 3.4]), 3.0)
	f.words(other, "DO NOT\nWAKE IT", Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, 0.007)), 0.42, PAINT, "TOO\nLATE")
