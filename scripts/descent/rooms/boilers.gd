class_name Boilers
## What the rooms of the fourth floor were for. They kept the house warm, and later on something else.
## Somebody has understood what they are a part of, and has changed the names on the doors.

const Pattern := ArenaBlock.Pattern
const WOOD := Furnisher.WOOD
const STEEL := Furnisher.STEEL
const IRON := Furnisher.IRON
const BLACK := Furnisher.BLACK
const PAPER := Furnisher.PAPER
const RUST := Furnisher.RUST
const BRICK := Color("553026")
const MORTAR := Color("36201a")
const PLATES := Color("40393a")
const RIVETS := Color("2a2526")
const COPPER := Color("7a4c30")
const COAL := Color("1a1716")
const EMBER := Color("ff6a2a")
const RED := Color("7c2a22")
const SOOT := Color("120d0c")
const PAINT := Color("7d2a20")
const INK := Color("20304d")
const BLOOD := Color("3d130f")
const FLESH := Color("6b3238")


static func purposes() -> Array[Purpose]:
	return [
		Purpose.of("Furnace", _furnace).that_is("HEART").high(6.4).lined(3.0, BRICK, MORTAR, Pattern.GRID),
		Purpose.of("Tanks", _tanks).high(5.6).lined(1.2, PLATES, RIVETS, Pattern.BEAMS),
		Purpose.of("Coal", _coal).high(5.0).on(Color("2c2422"), Color("1f1918")),
		Purpose.of("Control room", _control_room).high(4.4).on(PLATES, RIVETS).lined(1.2, PLATES, RIVETS, Pattern.BEAMS),
		Purpose.of("Pumps", _pumps).that_is("LUNGS").high(5.0).on(PLATES, RIVETS, Pattern.GRID),
		Purpose.of("Fan room", _fan_room).that_is("THROAT").high(5.6).lined(1.2, PLATES, RIVETS, Pattern.BEAMS),
		Purpose.of("Pipes", _pipes).that_is("VEINS").high(6.0).with_own_ceiling(),
		Purpose.of("Smelter", _smelter).that_is("STOMACH").high(6.4).lined(3.0, BRICK, MORTAR, Pattern.GRID).with_all_of_it().with_own_ceiling(),
		Purpose.of("Boiler nine", _boiler_nine).high(7.0).lined(1.2, PLATES, RIVETS, Pattern.BEAMS).with_own_ceiling()\
				.that_tells(preload("res://audio/nine_beats_loop.wav"), -6.0),
	]


static func ways() -> Purpose:
	return Purpose.new().on(PLATES, RIVETS, Pattern.GRID).lined(1.2, PLATES, RIVETS, Pattern.BEAMS)


static func beside() -> Array[Callable]:
	return [_gauges, _gauges, _valve, _fuse_box, _shovels, _hot_pipe]


# --- What more than one of them has ---------------------------------------


## Round, with a needle somewhere in its last third, where it is red. Or it is not a gauge at all.
static func _gauge(f: Furnisher, it: Thing, on: Transform3D, wide: float) -> void:
	it.that_changes(on.origin)
	it.rod(on * Vector3(0.0, 0.0, -0.04), on * Vector3(0.0, 0.0, 0.02), wide * 1.05, BLACK)
	it.rod(on * Vector3(0.0, 0.0, -0.04), on * Vector3(0.0, 0.0, 0.026), wide * 0.86, PAPER.darkened(0.1))
	var face := on.translated_local(Vector3(0.0, 0.0, 0.024))
	var needle := Vector2.from_angle(f.some(-0.5, 0.5)) * wide * 0.36
	if f.has_changed():
		it.draw(face, Omen.eye(wide * 0.4), wide * 0.055, BLACK)
		return
	it.draw(face, [Vector2.from_angle(-0.5) * wide * 0.34, Vector2.from_angle(0.3) * wide * 0.34], wide * 0.08, RED)
	it.draw(face, [Vector2.ZERO, needle], wide * 0.05, BLACK)


static func _wheel(it: Thing, on: Transform3D, wide: float) -> void:
	for i in 8:
		var a := Vector3(cos(i * TAU / 8.0), sin(i * TAU / 8.0), 0.0) * wide * 0.5
		var b := Vector3(cos((i + 1) * TAU / 8.0), sin((i + 1) * TAU / 8.0), 0.0) * wide * 0.5
		it.bar(on * a, on * b, 0.05, RED)
		if i % 2 == 0:
			it.bar(on.origin, on * a, 0.035, RED)


## Behind bars, and it is still hot in there. Without them it looks like something else.
static func _mouth(f: Furnisher, it: Thing, on: Transform3D, size: Vector2) -> void:
	it.that_changes(on.origin)
	it.front(on.origin, size + Vector2.ONE * 0.24, BLACK, 0.0, on.basis.get_euler().y)
	it.front(on * Vector3(0.0, 0.0, 0.004), size, EMBER, 0.85, on.basis.get_euler().y)
	if f.has_changed():
		_make_it_look(it, on.translated_local(Vector3(0.0, 0.0, 0.006)), size)
		return
	var bars := roundi(size.x / 0.22)
	for i in bars:
		var x := (i + 0.5) * size.x / bars - size.x * 0.5
		it.bar(on * Vector3(x, size.y * -0.5, 0.03), on * Vector3(x, size.y * 0.5, 0.03), 0.07, SOOT)


## Its corners go dark, and three slits stay in the middle of it.
static func _make_it_look(it: Thing, on: Transform3D, size: Vector2) -> void:
	var half := size * 0.5
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			it.draw(on, [Vector2(x * half.x, y * half.y * 0.55), Vector2(x * half.x * 0.3, y * half.y * 1.12)], half.y * 0.5, BLACK)
			it.draw(on, [Vector2(x * half.x * 0.94, y * half.y * 0.3), Vector2(x * half.x * 0.7, y * half.y)], half.y * 0.3, BLACK)
	for slit in 3:
		var high := half.y * (0.72 if slit == 1 else 0.55)
		it.draw(on.translated_local(Vector3.BACK * 0.002), [Vector2((slit - 1) * size.x * 0.13, -high), Vector2((slit - 1) * size.x * 0.13, high)], 0.07, BLACK)


## Some of it catches fire once nobody looks.
static func _heap(f: Furnisher, x: float, z: float, wide: float, high: float) -> void:
	var it := f.thing(x, z).that_changes()
	it.solid(Vector3.ZERO, Vector3(wide, high, wide), COAL).as_core()
	for i in roundi(wide * 9.0):
		var out := sqrt(f.chance.randf()) * wide * 0.55
		var at := Vector2.from_angle(f.some(0.0, TAU)) * out
		var size := f.some(0.35, 0.75) * (1.2 - out / wide)
		var lump := it.look(Vector3(at.x, high * (1.0 - out / wide * 1.7) * 0.8, at.y), Vector3(size, size * 0.8, size), COAL.lightened(f.some(0.0, 0.06)), f.some(-0.5, 0.5), f.some(0.0, TAU))
		if f.has_changed() and i % 3 == 0:
			lump.paint = EMBER
			lump.glow = f.wild(0.2, 0.6)
	for layer in 4:
		it.round_look(Vector3(0.0, layer * 0.22 * high, 0.0), wide * (1.05 - layer * 0.25), 0.24 * high, COAL)


# --- Beside the way -------------------------------------------------------


static func _gauges(f: Furnisher, it: Thing) -> void:
	it.rod(Vector3(-1.1, 1.25, 0.14), Vector3(1.1, 1.25, 0.14), 0.14, COPPER)
	for x: float in [-0.6, 0.0, 0.6]:
		it.rod(Vector3(x, 1.25, 0.14), Vector3(x, 1.6, 0.14), 0.06, COPPER)
		_gauge(f, it, Transform3D(Basis.IDENTITY, Vector3(x, 1.72, 0.17)), 0.34)


static func _valve(_f: Furnisher, it: Thing) -> void:
	it.rod(Vector3(0.0, 0.0, 0.2), Vector3(0.0, 2.7, 0.2), 0.26, RUST)
	for high: float in [0.9, 1.6]:
		it.round_look(Vector3(0.0, high, 0.2), 0.4, 0.09, IRON)
	it.rod(Vector3(0.0, 1.3, 0.2), Vector3(0.0, 1.3, 0.46), 0.1, IRON)
	_wheel(it, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3, 0.47)), 0.6)


## Its door hangs open, and somebody has pulled everything out of it.
static func _fuse_box(f: Furnisher, it: Thing) -> void:
	it.look(Vector3(0.0, 1.1, 0.09), Vector3(0.8, 1.0, 0.18), STEEL)
	it.front(Vector3(0.0, 1.6, 0.184), Vector2(0.7, 0.9), BLACK)
	it.look(Vector3(0.52, 1.1, 0.36), Vector3(0.03, 1.0, 0.7), STEEL.darkened(0.2), 0.0, 0.3)
	for i in 6:
		var from := Vector3(f.some(-0.3, 0.3), f.some(1.4, 1.95), 0.18)
		it.rod(from, from + Vector3(f.some(-0.12, 0.12), -f.some(0.4, 1.0), 0.12), 0.025, f.pick([RED, BLACK, Color("8c7a35")]))


static func _shovels(f: Furnisher, it: Thing) -> void:
	for x: float in [-0.4, 0.0, 0.4]:
		if f.luck(0.75):
			var top := Vector3(x + f.some(-0.05, 0.05), 1.45, 0.06)
			var low := Vector3(x, 0.3, 0.3)
			it.rod(low, top, 0.045, WOOD)
			it.look(low + Vector3(0.0, -0.3, 0.03), Vector3(0.28, 0.36, 0.04), IRON)
			it.bar(top + Vector3.LEFT * 0.08, top + Vector3.RIGHT * 0.08, 0.04, WOOD)


static func _hot_pipe(_f: Furnisher, it: Thing) -> void:
	it.rod(Vector3(-1.2, 0.35, 0.22), Vector3(1.2, 0.35, 0.22), 0.34, COPPER)
	for x: float in [-0.8, 0.8]:
		it.rod(Vector3(x - 0.05, 0.35, 0.22), Vector3(x + 0.05, 0.35, 0.22), 0.48, IRON)
	it.rod(Vector3(-0.03, 0.35, 0.22), Vector3(0.03, 0.35, 0.22), 0.36, EMBER).glow = 0.7


# --- Furnace --------------------------------------------------------------


## It is as hot as ever, and nobody has fed it for years.
static func _furnace(f: Furnisher) -> void:
	var it := f.thing(0.0, 0.0)
	it.solid(Vector3.ZERO, Vector3(3.0, 3.2, 3.0), BRICK).with_pattern(Pattern.GRID, MORTAR).with_trim()
	for high: float in [0.0, 1.9, 3.2]:
		it.look(Vector3(0.0, high, 0.0), Vector3(3.16, 0.18, 3.16), IRON)
	it.round_look(Vector3(0.0, 3.3, 0.0), 1.7, 3.1, IRON)
	for way in 4:
		var on := Transform3D(Basis(Vector3.UP, way * PI * 0.5), Vector3.ZERO)
		if way % 2 == 0:
			_mouth(f, it, on.translated_local(Vector3(0.0, 1.0, 1.508)), Vector2(1.5, 1.1))
			_gauge(f, it, on.translated_local(Vector3(0.0, 2.5, 1.55)), 0.5)
		else:
			it.rod(on * Vector3(0.0, 2.6, 1.4), on * Vector3(0.0, 2.6, 2.4), 0.5, COPPER)
			it.rod(on * Vector3(0.0, 2.6, 2.4), on * Vector3(0.0, 6.4, 2.4), 0.5, COPPER)
	for at: Vector2 in [Vector2(-5.0, -5.0), Vector2(5.0, 5.0), Vector2(-5.0, 4.0)]:
		_heap(f, at.x, at.y, 1.0, 0.7)


# --- Tanks ----------------------------------------------------------------


static func _tanks(f: Furnisher) -> void:
	for at: Vector2 in [Vector2(-2.0, -2.0), Vector2(2.0, 2.0)]:
		var it := f.thing(at.x, at.y)
		it.round_solid(Vector3.ZERO, 3.0, 3.8, RUST.darkened(0.2)).with_trim()
		for high: float in [0.3, 1.5, 2.7]:
			it.round_look(Vector3(0.0, high, 0.0), 3.08, 0.14, IRON)
		it.round_look(Vector3(0.0, 3.8, 0.0), 1.2, 0.3, IRON)
		it.rod(Vector3(0.0, 4.0, 0.0), Vector3(0.0, 5.6, 0.0), 0.35, COPPER)
		_gauge(f, it, Transform3D(Basis(Vector3.UP, f.chance.randi() % 4 * PI * 0.5 + 0.22), Vector3.ZERO).translated_local(Vector3(0.0, 1.95, 1.5)), 0.5)
		for i in 9:
			it.look(Vector3(1.5, 0.35 + i * 0.38, 0.0), Vector3(0.06, 0.05, 0.5), STEEL)
		for side: float in [-0.25, 0.25]:
			it.look(Vector3(1.53, 0.0, side), Vector3(0.05, 3.8, 0.05), STEEL)
	for at: Vector2 in [Vector2(2.0, -2.0), Vector2(-2.0, 2.0)]:
		var small := f.thing(at.x, at.y)
		small.round_solid(Vector3.ZERO, 1.0, 2.6, COPPER.darkened(0.2)).with_trim()
		small.rod(Vector3(0.0, 2.5, 0.0), Vector3(0.0, 5.6, 0.0), 0.3, COPPER)
		small.rod(Vector3(0.0, 3.3, 0.0), Vector3(signf(-at.x) * 4.0, 3.3, 0.0), 0.26, COPPER)
	for side in 4:
		var leak := f.against(side, f.pick([-4.6, 4.6]), 1.0).that_changes()
		leak.top(Vector3(0.0, 0.003, 0.7), Vector2(0.9, 0.7) * (2.4 if f.has_changed() else 1.0), BLOOD if f.has_changed() else RUST.darkened(0.5), f.some(0.0, TAU))
		leak.solid(Vector3(0.0, 0.0, 0.5), Vector3(0.8, 0.9, 0.8), IRON).with_trim()


# --- Coal -----------------------------------------------------------------


static func _coal(f: Furnisher) -> void:
	_heap(f, -3.0, -2.0, 3.0, 1.3)
	_heap(f, 3.0, 2.0, 3.0, 1.3)
	_heap(f, 3.0, -3.0, 1.0, 0.8)
	_heap(f, -3.0, 3.0, 1.0, 0.8)
	var rails := f.loose(Vector3.ZERO, 0.0)
	for x: float in [-0.45, 0.45]:
		rails.look(Vector3(x, 0.05, 0.0), Vector3(0.07, 0.08, 12.9), STEEL)
	for i in 12:
		rails.look(Vector3(0.0, 0.0, -6.0 + i * 1.09), Vector3(1.5, 0.05, 0.2), WOOD.darkened(0.4))
	var cart := f.thing(0.0, f.chance.randi_range(-2, 2))
	cart.solid(Vector3(0.0, 0.35, 0.0), Vector3(1.0, 0.85, 1.7), RUST).with_trim()
	for side: float in [-0.45, 0.45]:
		for end: float in [-0.5, 0.5]:
			cart.rod(Vector3(side - 0.05, 0.27, end), Vector3(side + 0.05, 0.27, end), 0.42, IRON)
	for i in 8:
		cart.look(Vector3(f.some(-0.3, 0.3), 1.05, f.some(-0.6, 0.6)), Vector3.ONE * f.some(0.25, 0.45), COAL.lightened(f.some(0.0, 0.06)), f.some(-0.5, 0.5), f.some(0.0, TAU))
	for i in 22:
		rails.look(Vector3(f.some(-5.5, 5.5), 0.0, f.some(-5.5, 5.5)), Vector3.ONE * f.some(0.05, 0.16), COAL, 0.0, f.some(0.0, TAU))


# --- Control room ---------------------------------------------------------


## They have measured something that breathes, for a long time. Lately it breathes faster.
static func _control_room(f: Furnisher) -> void:
	_console(f, 0.0, -3.0, 0, 5)
	_console(f, -3.0, 1.0, 1, 3)
	_console(f, 3.0, 1.0, 3, 3)
	for i in 3:
		f.chair(Vector3(f.some(-1.6, 1.6), 0.0, f.some(-1.6, 1.4)), f.some(0.0, TAU), IRON)
	for side in 4:
		var it := f.against(side, f.pick([-3.5, 3.5]), 5.0)
		it.look(Vector3(0.0, 1.45, 0.02), Vector3(5.0, 1.1, 0.04), WOOD.darkened(0.3))
		it.front(Vector3(0.0, 2.0, 0.043), Vector2(4.8, 0.95), PAPER)
		it.that_changes(Vector3(0.0, 2.0, 0.0))
		var on := Transform3D(Basis.IDENTITY, Vector3(-2.35, 2.0, 0.046))
		var points := PackedVector2Array()
		var before := Vector2.ZERO
		var phase := 0.0
		for i in 60:
			var share := i / 59.0
			var fast := 1.0 if f.has_changed() else share
			phase += 0.28 + fast * fast * 1.1
			var next := Vector2(share * 4.7, sin(phase) * (0.08 + 0.3 * fast))
			if i > 0:
				points.append_array([before, next])
			before = next
		it.draw(on, points, 0.024, INK)
		it.draw(on, [Vector2(3.9, -0.4), Vector2(3.9, 0.42)], 0.02, RED)
	f.papers(10, Vector2(-4.0, -4.0), Vector2(4.0, 4.0))


## So many metres long, and whoever works at it looks away from the middle of the room.
static func _console(f: Furnisher, x: float, z: float, quarters: int, long: int) -> void:
	var it := f.thing(x, z, quarters)
	it.solid(Vector3.ZERO, Vector3(long, 0.95, 1.0), PLATES).with_trim()
	it.look(Vector3(0.0, 0.95, -0.35), Vector3(long, 0.7, 0.3), PLATES.darkened(0.2))
	for i in long:
		var at := i + 0.5 - long * 0.5
		_gauge(f, it, Transform3D(Basis.IDENTITY, Vector3(at - 0.22, 1.32, -0.19)), 0.34)
		_gauge(f, it, Transform3D(Basis.IDENTITY, Vector3(at + 0.2, 1.32, -0.19)), 0.34)
		for button in 5:
			var is_on := f.luck(0.14)
			it.look(Vector3(at - 0.3 + button * 0.15, 0.95, 0.12), Vector3(0.07, 0.04, 0.07), RED if is_on else IRON).glow = 0.8 if is_on else 0.0
		it.bar(Vector3(at, 0.95, 0.36), Vector3(at, 1.18, 0.36 + f.some(-0.12, 0.12)), 0.035, IRON)


# --- Pumps ----------------------------------------------------------------


## Whatever they pump, it is not always water.
static func _pumps(f: Furnisher) -> void:
	for x: float in [-3.0, 0.0, 3.0]:
		var it := f.thing(x, 0.0).that_changes(Vector3(0.0, 1.0, 0.0))
		it.solid(Vector3.ZERO, Vector3(1.0, 0.4, 5.0), IRON).with_trim()
		it.solid(Vector3(0.0, 0.4, 0.0), Vector3(1.0, 1.1, 5.0), RUST).as_core()
		it.rod(Vector3(0.0, 0.95, -2.3), Vector3(0.0, 0.95, 0.6), 1.0, FLESH if f.has_changed() else RED.darkened(0.25))
		if f.has_changed():
			it.top(Vector3(0.0, 0.003, -0.6), Vector2(1.9, 3.4), BLOOD, f.wild(-0.1, 0.1))
			it.top(Vector3(0.2, 0.004, 1.2), Vector2(2.3, 1.9), BLOOD, f.wild(-0.4, 0.4))
			for vein in 6:
				var way := Vector3(cos(vein * TAU / 6.0), sin(vein * TAU / 6.0), 0.0) * 0.5
				it.rod(Vector3(0.0, 0.95, -2.2) + way, Vector3(0.0, 0.95, 0.5) + way.rotated(Vector3.BACK, 0.7), 0.07, BLOOD)
		for z: float in [-2.3, -0.9, 0.5]:
			it.rod(Vector3(0.0, 0.95, z - 0.07), Vector3(0.0, 0.95, z + 0.07), 1.12, IRON)
		it.rod(Vector3(0.0, 0.95, 0.6), Vector3(0.0, 0.95, 1.6), 0.2, STEEL)
		it.rod(Vector3(-0.1, 1.0, 1.75), Vector3(0.1, 1.0, 1.75), 1.5, IRON)
		it.rod(Vector3(-0.13, 1.0, 1.75), Vector3(0.13, 1.0, 1.75), 1.15, RUST)
		it.rod(Vector3(0.0, 1.4, -1.6), Vector3(0.0, 5.0, -1.6), 0.36, COPPER)
		_gauge(f, it, Transform3D(Basis(Vector3.UP, PI * 0.5 * (1.0 if x <= 0.0 else -1.0)), Vector3(0.52 if x <= 0.0 else -0.52, 1.2, -0.2)), 0.34)
	for side in 4:
		var it := f.against(side, f.pick([-4.6, 4.6]), 2.0)
		_valve(f, it)


# --- Fan room -------------------------------------------------------------


## It draws the air in, holds it, and lets it out again.
static func _fan_room(f: Furnisher) -> void:
	var turn := 0.95 if f.has_changed() else 0.3
	var it := f.thing(0.0, 0.0).that_changes(Vector3(0.0, 2.0, 0.0))
	it.solid(Vector3.ZERO, Vector3(5.0, 4.0, 1.0), IRON).as_core()
	it.look(Vector3.ZERO, Vector3(5.0, 0.3, 1.0), IRON)
	it.look(Vector3(0.0, 3.75, 0.0), Vector3(5.0, 0.3, 1.0), IRON)
	for side: float in [-2.3, 2.3]:
		it.look(Vector3(side, 0.0, 0.0), Vector3(0.4, 4.0, 1.0), IRON)
	var middle := Vector3(0.0, 2.02, 0.0)
	for i in 14:
		var a := i * TAU / 14.0
		var b := (i + 1) * TAU / 14.0
		it.bar(middle + Vector3(cos(a), sin(a), 0.0) * 1.8, middle + Vector3(cos(b), sin(b), 0.0) * 1.8, 0.34, STEEL)
	for i in 5:
		var way := Vector3(cos(i * TAU / 5.0 + turn), sin(i * TAU / 5.0 + turn), 0.0)
		for wide: float in [-0.13, 0.0, 0.13]:
			it.bar(middle + way * 0.3 + way.cross(Vector3.BACK) * wide * 1.2, middle + way * 1.62 + way.cross(Vector3.BACK) * wide * 3.0, 0.2, RUST)
	it.rod(middle + Vector3.FORWARD * 0.45, middle + Vector3.BACK * 0.45, 0.7, IRON)
	for side: float in [0.0, PI]:
		var on := Transform3D(Basis(Vector3.UP, side), middle)
		for i in 5:
			it.bar(on * Vector3(-2.0 + i, -1.75, 0.5), on * Vector3(-2.0 + i, 1.75, 0.5), 0.04, STEEL)
	if f.has_changed():
		it.rod(middle + Vector3.FORWARD * 0.06, middle + Vector3.BACK * 0.06, 3.5, FLESH.darkened(0.35))
	# Whatever it has drawn in lies in front of it, or behind it if it has let it out again.
	var out := -3.1 if f.has_changed() else 0.0
	f.papers(8, Vector2(-2.6, 0.7 + out), Vector2(2.6, 2.4 + out)).that_changes(Vector3(0.0, 0.0, 1.5)).that_changes(Vector3(0.0, 0.0, -1.5))
	for at: Vector2 in [Vector2(-3.0, 3.0), Vector2(3.0, -3.0)]:
		var duct := f.thing(at.x, at.y)
		duct.solid(Vector3.ZERO, Vector3(1.0, 5.6, 1.0), STEEL)
		for way in 4:
			var on := Transform3D(Basis(Vector3.UP, way * PI * 0.5), Vector3.ZERO)
			duct.front(on * Vector3(0.0, 1.5, 0.505), Vector2(0.7, 1.1), BLACK, 0.0, way * PI * 0.5)
			for i in 6:
				duct.look(on * Vector3(0.0, 1.02 + i * 0.18, 0.52), (on.basis * Vector3(0.74, 0.0, 0.05)).abs() + Vector3.UP * 0.05, IRON)


# --- Pipes ----------------------------------------------------------------


## They go up and down and nobody knows where to, or what they are.
static func _pipes(f: Furnisher) -> void:
	for at: Vector2 in [Vector2(-3.0, -3.0), Vector2(0.0, -2.0), Vector2(3.0, -3.0), Vector2(-2.0, 1.0), Vector2(2.0, 0.0), Vector2(-3.0, 3.0), Vector2(1.0, 3.0), Vector2(3.0, 3.0)]:
		var it := f.thing(at.x, at.y)
		var wide := f.some(0.55, 1.0)
		var color: Color = f.pick([RUST, COPPER, RUST.darkened(0.3), IRON])
		it.round_solid(Vector3.ZERO, wide, 6.0, color)
		it.that_changes(Vector3.UP * 1.5)
		for i in 3:
			it.round_look(Vector3(0.0, f.some(0.2, 5.6), 0.0), wide + 0.16, 0.12, IRON)
		if f.has_changed():
			_overgrow(f, it, wide)
		if f.luck(0.5):
			var yaw := f.some(0.0, TAU)
			var on := Transform3D(Basis(Vector3.UP, yaw), Vector3(0.0, f.some(1.1, 1.5), 0.0))
			it.rod(on.origin, on * Vector3(0.0, 0.0, wide * 0.5 + 0.2), 0.1, IRON)
			_wheel(it, on.translated_local(Vector3(0.0, 0.0, wide * 0.5 + 0.21)), 0.5)
		var way := Vector3.RIGHT if f.luck(0.5) else Vector3.BACK
		var high := Vector3.UP * f.some(3.2, 5.4)
		it.rod(high - way * f.some(1.0, 4.0), high + way * f.some(1.0, 4.0), wide * 0.6, FLESH if f.has_changed() else color)
	for side in 4:
		var it := f.against(side, f.pick([-4.6, 4.6]), 2.4)
		_gauges(f, it)


## Something has been growing around it from below.
static func _overgrow(f: Furnisher, it: Thing, wide: float) -> void:
	for vein in 3:
		var way := vein * TAU / 3.0 + f.wild(-0.4, 0.4)
		var before := Vector3(cos(way), 0.0, sin(way)) * (wide * 0.5 + 0.35)
		for part in 6:
			way += f.wild(0.35, 0.8)
			var next := Vector3(cos(way) * (wide * 0.5 + 0.05), (part + 1) * f.wild(0.42, 0.5), sin(way) * (wide * 0.5 + 0.05))
			it.rod(before, next, 0.2 - part * 0.022, FLESH.darkened(0.12 * vein))
			before = next


# --- Smelter --------------------------------------------------------------


static func _smelter(f: Furnisher) -> void:
	f.holes.append(Rect2(-2.5, -3.5, 5.0, 7.0))
	var it := f.loose(Vector3.ZERO, 0.0)
	for side: float in [-1.0, 1.0]:
		it.solid(Vector3(side * 3.0, -RoomPlan.DEEP, 0.0), Vector3(1.0, RoomPlan.DEEP - 0.5, 9.0), BRICK)
		it.solid(Vector3(0.0, -RoomPlan.DEEP, side * 4.0), Vector3(5.0, RoomPlan.DEEP - 0.5, 1.0), BRICK)
		it.look(Vector3(side * 2.65, 0.0, 0.0), Vector3(0.3, 0.14, 7.6), IRON)
		it.look(Vector3(0.0, 0.0, side * 3.65), Vector3(5.0, 0.14, 0.3), IRON)
		for z: float in [-2.6, 2.6]:
			it.rod(Vector3(side * 2.65, 0.0, z), Vector3(side * 2.65, 1.0, z), 0.07, STEEL)
	it.solid(Vector3(0.0, -0.3, 0.0), Vector3(5.0, 0.3, 1.0), IRON).with_trim()
	# The ladle hangs above it on its chains. Something down there wants it.
	it.look(Vector3(0.0, 5.9, 0.0), Vector3(0.4, 0.5, 12.9), IRON)
	var ladle := Vector3(0.0, -0.7 if f.has_changed() else 2.7, -2.0)
	it.that_changes(Vector3(0.0, 2.7, -2.0))
	for x: float in [-0.7, 0.7]:
		it.rod(ladle + Vector3(x, 1.2, 0.0), Vector3(x, 5.9, -2.0), 0.08, STEEL)
	it.round_look(ladle, 1.5, 1.3, IRON)
	it.round_look(ladle + Vector3.UP * 1.2, 1.62, 0.14, STEEL)
	it.round_look(ladle + Vector3.DOWN * 0.15, 1.0, 0.2, IRON)
	it.rod(ladle + Vector3.UP * 0.02, ladle + Vector3.UP * 0.08, 1.3, EMBER).glow = 0.5
	for at: Vector2 in [Vector2(-5.0, 5.0), Vector2(5.0, -5.0), Vector2(5.0, 5.0)]:
		var bars := f.thing(at.x, at.y)
		bars.solid(Vector3.ZERO, Vector3(1.0, 0.6, 1.0), STEEL).as_core()
		for row in 3:
			for i in 4:
				bars.look(Vector3((i - 1.5) * 0.25, row * 0.2, f.some(-0.05, 0.05)), Vector3(0.2, 0.17, 0.95), RUST.lightened(f.some(0.0, 0.1)))


# --- Boiler nine ----------------------------------------------------------


## Something that was too big for it has gone out of it, and then through the wall. It was only one of
## its hands.
static func _boiler_nine(f: Furnisher) -> void:
	var it := f.thing(0.0, 0.0)
	it.solid(Vector3.ZERO, Vector3(3.0, 0.9, 3.0), IRON).as_core()
	it.round_look(Vector3.ZERO, 3.2, 0.3, IRON)
	it.round_look(Vector3(0.0, 0.3, 0.0), 2.4, 0.12, SOOT)
	for i in 9:
		var way := Vector3.BACK.rotated(Vector3.UP, i * TAU / 9.0)
		var bend := f.some(0.5, 1.3)
		for beside: float in [-0.3, 0.0, 0.3]:
			var from := way * 1.45 + way.cross(Vector3.UP) * beside + Vector3.UP * 0.2
			it.bar(from, from + way * bend * 0.5 + Vector3.UP * 1.1, 0.34, RUST)
			it.bar(from + way * bend * 0.5 + Vector3.UP * 1.1, from + way * bend * 1.5 + Vector3.UP * f.some(1.5, 2.1), 0.3, RUST.darkened(0.25))
	for i in 11:
		_crack(f, it, i * TAU / 11.0 + f.some(-0.2, 0.2), f.some(2.4, 4.2))
	_hand(f, f.against(0, f.pick([-2.6, 2.6]), 4.6))
	var said := f.against(2, f.pick([-3.6, 3.6]), 3.4)
	f.words(said, "IT TURNED\nOVER", Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, 0.007)), 0.4, PAINT, "IT IS\nAWAKE")
	for at: Vector2 in [Vector2(-5.0, 5.0), Vector2(5.0, 5.0), Vector2(5.0, -4.0)]:
		f.barrel(at.x, at.y, RED)


## Glows a little where it is widest.
static func _crack(f: Furnisher, it: Thing, way: float, long: float) -> void:
	var on := Sheet.on_ground(Vector3(0.0, 0.003, 0.0))
	var before := Vector2.from_angle(way) * 1.6
	var steps := 6
	for i in steps:
		way += f.some(-0.35, 0.35)
		var next := before + Vector2.from_angle(way) * long / steps
		it.draw(on, [before, next], 0.16 * (1.0 - i / float(steps)) + 0.02, SOOT)
		if i < 3:
			it.draw(on.translated_local(Vector3(0.0, 0.0, 0.001)), [before, next], 0.05 * (1.0 - i / 3.0), EMBER, 0.7)
		before = next


## Black where it has touched the wall, and as high as two people. It has one finger too many. Once
## nobody looks it has slid further down.
static func _hand(f: Furnisher, it: Thing) -> void:
	var on := Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3 if f.has_changed() else 2.35, 0.007))
	it.that_changes(on.origin)
	for i in 5:
		var high := -0.85 + i * 0.34
		it.draw(on, [Vector2(-0.95 + absf(high) * 0.35, high), Vector2(0.95 - absf(high) * 0.35, high)], 0.4, SOOT)
	for i in 6:
		var way := Vector2.from_angle(PI * (0.96 - i * 0.18))
		var before := way * 0.9
		for part in 3:
			var next := before + way.rotated(f.some(-0.12, 0.12)) * (1.05 - part * 0.2)
			it.draw(on.translated_local(Vector3(0.0, 0.0, 0.0006 * (i + 1))), [before + way * 0.12, next - way * 0.06], 0.42 - part * 0.09, SOOT)
			before = next
		if f.has_changed():
			it.draw(on, [before, before + Vector2(f.wild(-0.1, 0.1), 1.4)], 0.2, SOOT.lightened(0.05))
