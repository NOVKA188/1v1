class_name Baths
## What the rooms of the third floor were for. All of them had to be clean before they went further
## down.

const Pattern := ArenaBlock.Pattern
const WOOD := Furnisher.WOOD
const STEEL := Furnisher.STEEL
const IRON := Furnisher.IRON
const BLACK := Furnisher.BLACK
const WHITE := Furnisher.WHITE
const CLOTH := Furnisher.CLOTH
const TILE := Color("6b807e")
const PALE := Color("8b9c98")
const JOINTS := Color("3a4b4b")
const GROUND := Color("4a5f60")
const WATER := Color("0b1415")
const BLUE := Color("3c5f70")
const RED := Color("6e2f2a")
const PAINT := Color("7d2a20")
const SAUNA := Color("6e4c31")
const SKIN := Color("b7aa98")
const CLOTHES: Array[Color] = [Color("3a4458"), Color("5b4636"), Color("6e2f2a"), Color("4c5a4b"), Color("8d887a"), Color("2b2b30")]


static func purposes() -> Array[Purpose]:
	return [
		_tiled("Pool", _pool).high(5.6).with_all_of_it().watched_by(HoleEye.in_room),
		_tiled("Showers", _showers).high(3.8),
		_tiled("Changing room", _changing_room).high(3.8),
		_tiled("Laundry", _laundry).high(4.0).with_own_ceiling(),
		Purpose.of("Sauna", _sauna).high(3.6).on(SAUNA.darkened(0.25), SAUNA.darkened(0.6), Pattern.BOARDS).lined(9.0, SAUNA, SAUNA.darkened(0.5), Pattern.BEAMS).with_own_ceiling(),
		_tiled("Tubs", _tubs).high(4.0).with_own_ceiling(),
		_tiled("Mirrors", _mirrors).high(3.8),
		_tiled("Basin", _basin).high(6.0).with_own_ceiling()\
				.that_tells(preload("res://audio/they_sing_loop.wav"), -11.0).watched_by(HoleEye.in_room),
	]


static func _tiled(name: String, fill: Callable) -> Purpose:
	return Purpose.of(name, fill).on(GROUND, JOINTS, Pattern.GRID).lined(2.2, TILE, JOINTS, Pattern.GRID)


static func ways() -> Purpose:
	return Purpose.new().on(GROUND, JOINTS, Pattern.GRID).lined(1.7, TILE, JOINTS, Pattern.GRID)


static func beside() -> Array[Callable]:
	return [_towels, _bench_with_shoes, _wet_pipe, _painted_mirror, _hair]


# --- Beside the way -------------------------------------------------------


static func _towels(f: Furnisher, it: Thing) -> void:
	it.look(Vector3(0.0, 1.62, 0.06), Vector3(1.5, 0.05, 0.06), STEEL)
	for x: float in [-0.5, 0.0, 0.5]:
		if f.luck(0.7):
			it.look(Vector3(x, f.some(0.75, 0.95), 0.07), Vector3(0.42, 0.75, 0.05), f.pick([CLOTH, PALE, BLUE]))


static func _bench_with_shoes(f: Furnisher, it: Thing) -> void:
	it.look(Vector3(0.0, 0.42, 0.24), Vector3(1.9, 0.06, 0.38), WOOD)
	for x: float in [-0.8, 0.8]:
		it.look(Vector3(x, 0.0, 0.24), Vector3(0.07, 0.42, 0.34), IRON)
	for i in 4:
		if f.luck(0.75):
			_shoes(f, it, Vector3(-0.6 + i * 0.4, 0.0, 0.26), PI)


static func _wet_pipe(f: Furnisher, it: Thing) -> void:
	it.rod(Vector3(0.0, 0.0, 0.1), Vector3(0.0, 3.0, 0.1), 0.12, Furnisher.RUST)
	it.rod(Vector3(0.0, 1.05, 0.1), Vector3(0.0, 1.05, 0.26), 0.09, STEEL)
	it.rod(Vector3(0.0, 1.05, 0.26), Vector3(0.0, 1.05, 0.29), 0.3, RED)
	for i in 4:
		var x := f.some(-0.1, 0.1)
		it.front(Vector3(x, 0.5, 0.004 + i * 0.0005), Vector2(f.some(0.05, 0.2), 1.0), WATER.lightened(0.08))
	it.top(Vector3(0.1, 0.003, 0.35), Vector2(0.8, 0.5), WATER, f.some(-0.3, 0.3))


## Nobody wanted to see what looks back.
static func _painted_mirror(f: Furnisher, it: Thing) -> void:
	it.look(Vector3(0.0, 1.1, 0.015), Vector3(0.8, 1.1, 0.03), STEEL)
	it.front(Vector3(0.0, 1.65, 0.032), Vector2(0.72, 1.02), Color("5b6d70"))
	for i in 7:
		it.draw(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.22 + i * 0.145, 0.034 + i * 0.0004)), [Vector2(f.some(-0.36, -0.3), f.some(-0.03, 0.03)), Vector2(f.some(0.28, 0.36), f.some(-0.03, 0.03))], 0.15, BLACK)


## It comes out of the drain, and it is much too long.
static func _hair(f: Furnisher, it: Thing) -> void:
	it.top(Vector3(0.0, 0.003, 0.5), Vector2(0.3, 0.3), BLACK)
	_strands(f, it, Vector3(0.0, 0.004, 0.5), 7, 1.6)


# --- What more than one of them has ---------------------------------------


static func _shoes(f: Furnisher, it: Thing, at: Vector3, yaw: float) -> void:
	var spin := f.some(-0.12, 0.12)
	f.shoes(it, at, yaw, f.pick([BLACK, Color("4a3324"), Color("5a5650"), Color("3a2626")]), spin)


static func _strands(f: Furnisher, it: Thing, from: Vector3, count: int, long: float) -> void:
	for i in count:
		var way := f.some(0.0, TAU)
		var points := PackedVector2Array()
		var before := Vector2.ZERO
		for step in 5:
			way += f.some(-0.5, 0.5)
			var next := before + Vector2.from_angle(way) * long / 5.0
			points.append_array([before, next])
			before = next
		it.draw(Sheet.on_ground(from + Vector3.UP * i * 0.0003), points, 0.012, BLACK)


## Something to fall into, with walls down to where nobody sees them any more.
static func _dig(f: Furnisher, size: Vector2) -> Thing:
	f.holes.append(Rect2(size * -0.5, size))
	var it := f.loose(Vector3.ZERO, 0.0)
	for side: float in [-1.0, 1.0]:
		it.solid(Vector3(side * (size.x + 1.0) * 0.5, -RoomPlan.DEEP, 0.0), Vector3(1.0, RoomPlan.DEEP - 0.5, size.y + 2.0), TILE)
		it.solid(Vector3(0.0, -RoomPlan.DEEP, side * (size.y + 1.0) * 0.5), Vector3(size.x, RoomPlan.DEEP - 0.5, 1.0), TILE)
		it.look(Vector3(side * (size.x + 0.4) * 0.5, 0.0, 0.0), Vector3(0.4, 0.05, size.y + 0.8), PALE)
		it.look(Vector3(0.0, 0.0, side * (size.y + 0.4) * 0.5), Vector3(size.x, 0.05, 0.4), PALE)
	return it


# --- Pool -----------------------------------------------------------------


## Whoever does not want to walk around it can jump, or take the narrow way across.
static func _pool(f: Furnisher) -> void:
	var it := _dig(f, Vector2(5.0, 7.0))
	it.solid(Vector3(0.0, -0.3, 0.0), Vector3(5.0, 0.3, 1.0), WOOD).with_trim()
	for x: float in [-1.6, 0.0, 1.6]:
		it.look(Vector3(x, 0.05, 3.9), Vector3(0.6, 0.5, 0.6), PALE)
		it.look(Vector3(x, 0.55, 3.9), Vector3(0.62, 0.05, 0.62), BLUE)
	for z: float in [-2.2, 2.2]:
		for beside: float in [-0.28, 0.28]:
			it.rod(Vector3(2.75, 0.0, z + beside), Vector3(2.75, 0.85, z + beside), 0.05, STEEL)
			it.rod(Vector3(2.75, 0.85, z + beside), Vector3(2.35, 0.85, z + beside), 0.05, STEEL)
			it.rod(Vector3(2.35, 0.85, z + beside), Vector3(2.35, -0.9, z + beside), 0.05, STEEL)
	f.words(it, "DEEP", Sheet.on_ground(Vector3(0.0, 0.004, 5.2)), 0.34, BLACK)
	f.words(it, "DEEPER", Sheet.on_ground(Vector3(0.0, 0.004, -4.3), PI), 0.34, BLACK)
	for side in [1, 3]:
		var ring := f.against(side, 3.5, 1.2)
		for i in 10:
			var a := i * TAU / 10.0
			var b := (i + 1) * TAU / 10.0
			ring.rod(Vector3(cos(a) * 0.32, 1.6 + sin(a) * 0.32, 0.08), Vector3(cos(b) * 0.32, 1.6 + sin(b) * 0.32, 0.08), 0.13, WHITE if i % 5 else RED)
	f.footprints(Vector3.ZERO, WATER)


# --- Showers --------------------------------------------------------------


static func _showers(f: Furnisher) -> void:
	for x: float in [-3.0, 0.0, 3.0]:
		var it := f.thing(x, 0.0)
		it.solid(Vector3.ZERO, Vector3(0.24, 2.0, 5.0), PALE).with_pattern(Pattern.GRID, JOINTS).with_trim()
		it.rod(Vector3(0.0, 2.35, -2.4), Vector3(0.0, 2.35, 2.4), 0.07, STEEL)
		for z: float in [-1.6, 0.0, 1.6]:
			it.rod(Vector3(0.0, 2.0, z), Vector3(0.0, 2.35, z), 0.05, STEEL)
			for side: float in [-1.0, 1.0]:
				it.rod(Vector3(0.0, 2.35, z), Vector3(side * 0.42, 2.3, z), 0.045, STEEL)
				it.round_look(Vector3(side * 0.44, 2.2, z), 0.2, 0.07, STEEL)
				it.look(Vector3(side * 0.14, 1.05, z), Vector3(0.06, 0.1, 0.1), STEEL)
	for x: float in [-1.5, 1.5]:
		for z: float in [-1.6, 1.6]:
			var drain := f.loose(Vector3(x, 0.0, z), 0.0)
			drain.top(Vector3(0.0, 0.003, 0.0), Vector2(0.34, 0.34), BLACK)
			drain.that_changes()
			if f.luck(0.55):
				_strands(f, drain, Vector3(0.0, 0.005, 0.0), 11, 3.2 if f.has_changed() else 2.0)
	for side in 4:
		var soap := f.against(side, f.pick([-4.2, 4.2]), 1.0)
		soap.look(Vector3(0.0, 1.1, 0.1), Vector3(0.7, 0.04, 0.2), STEEL)
		soap.look(Vector3(-0.15, 1.14, 0.1), Vector3(0.12, 0.05, 0.08), WHITE)
	f.footprints(Vector3(1.5, 0.0, 1.6), WATER)


# --- Changing room --------------------------------------------------------


## All of them have hung up what they wore, and nobody has come back for it.
static func _changing_room(f: Furnisher) -> void:
	for x: float in [-3.0, 3.0]:
		var row := f.thing(x, 0.0, 1)
		for side: float in [0.0, PI]:
			_lockers(f, row, Transform3D(Basis(Vector3.UP, side), Vector3.ZERO), 10, 0.5)
	for side in 4:
		_lockers(f, f.against(side, f.pick([-4.5, 4.5]), 3.0), Transform3D.IDENTITY, 6, 0.6)
	var bench := f.thing(0.0, 0.0)
	bench.solid(Vector3(0.0, 0.4, 0.0), Vector3(0.8, 0.08, 4.6), WOOD).with_trim()
	for z: float in [-2.0, 2.0]:
		bench.look(Vector3(0.0, 0.0, z), Vector3(0.6, 0.4, 0.08), IRON)
	for i in 7:
		if f.luck(0.6):
			_folded(f, bench, Vector3(f.some(-0.1, 0.1), 0.48, -2.0 + i * 0.66))
		_shoes(f, bench, Vector3(0.55 * f.pick([-1.0, 1.0]), 0.0, -2.0 + i * 0.66), PI * 0.5)


static func _folded(f: Furnisher, it: Thing, at: Vector3) -> void:
	for i in f.chance.randi_range(2, 3):
		it.look(at + Vector3.UP * i * 0.06, Vector3(0.36, 0.06, 0.3), f.pick(CLOTHES), 0.0, f.some(-0.15, 0.15))


## So many of them side by side, each half a metre wide. Their backs are at that place. Those that are
## shut do not stay so.
static func _lockers(f: Furnisher, it: Thing, on: Transform3D, count: int, deep: float) -> void:
	it.solid(on * Vector3(0.0, 0.0, deep * 0.5), Vector3(count * 0.5, 2.0, deep), BLUE).with_trim()
	it.that_changes(on * Vector3(0.0, 1.0, deep))
	for i in count:
		var x := (i + 0.5 - count * 0.5) * 0.5
		var face := on.translated_local(Vector3(x, 0.0, deep))
		var turned := on.basis.get_euler().y
		var was_open := f.luck(0.22)
		if was_open or f.has_changed():
			it.front(face * Vector3(0.0, 1.0, 0.004), Vector2(0.44, 1.84), BLACK, 0.0, turned)
			if was_open:
				it.look(face * Vector3(0.0, 0.75, 0.02), Vector3(0.3, 0.95, 0.05), f.pick(CLOTHES))
			it.look(face * Vector3(-0.25, 0.08, 0.2), Vector3(0.03, 1.84, 0.42), BLUE.lightened(0.08), 0.0, turned + (f.some(-0.4, 0.2) if was_open else f.wild(-0.4, 0.2)))
			continue
		it.look(face * Vector3(0.0, 0.08, 0.005), Vector3(0.45, 1.84, 0.02), BLUE.lightened(0.05))
		for slit in 3:
			it.front(face * Vector3(0.0, 1.6 + slit * 0.08, 0.017), Vector2(0.26, 0.025), BLACK, 0.0, turned)
		it.look(face * Vector3(0.16, 1.0, 0.02), Vector3(0.03, 0.14, 0.03), STEEL)


# --- Laundry --------------------------------------------------------------


## Sheets hang all the way across, and nobody can see what stands behind them.
static func _laundry(f: Furnisher) -> void:
	for side in [0, 2]:
		for along: float in [-5.0, -4.0, -3.0, 3.0, 4.0, 5.0]:
			_washer(f, side, along)
	for z: float in [-3.0, -1.0, 1.0, 3.0]:
		var line := f.loose(Vector3(0.0, 0.0, z), 0.0)
		line.look(Vector3(0.0, 2.3, 0.0), Vector3(12.8, 0.02, 0.02), BLACK)
		var x := -5.0 + f.some(0.0, 1.0)
		while x < 4.4:
			var wide := f.some(1.4, 2.1)
			if f.luck(0.72):
				_sheet(f, line, x + wide * 0.5, wide)
			x += wide + f.some(0.15, 0.6)
	var basket := f.thing(f.pick([-5.0, 5.0]), 0.0)
	basket.solid(Vector3.ZERO, Vector3(0.9, 0.7, 0.9), WOOD).with_pattern(Pattern.GRID, WOOD.darkened(0.5))
	basket.look(Vector3(0.0, 0.66, 0.0), Vector3(0.8, 0.16, 0.75), CLOTH, 0.05, 0.2)


static func _sheet(f: Furnisher, line: Thing, x: float, wide: float) -> void:
	var high := f.some(1.7, 2.05)
	var color := CLOTH.lerp(PALE, f.some(0.0, 0.7)).darkened(f.some(0.0, 0.15))
	for part in 3:
		line.look(Vector3(x + (part - 1) * wide / 3.0, 2.31 - high, f.some(-0.03, 0.03)), Vector3(wide / 3.0 + 0.01, high, 0.025), color, 0.0, (part - 1) * f.some(-0.1, 0.1))
	line.that_changes(Vector3(x, 0.8, 0.0))
	if f.luck(0.2) or f.has_changed():
		# Later on it is on all of them, on the side that somebody sees who comes back.
		var towards_you := 0.0 if line.seen_from_it(f.turned_to).z > 0.0 else PI
		for side: float in [towards_you] if f.has_changed() else [0.0, PI]:
			f.omen(line, Transform3D(Basis(Vector3.UP, side), Vector3(x, 1.35, 0.055 if side == 0.0 else -0.055)), 0.45, 0.05, PAINT)


static func _washer(f: Furnisher, side: int, along: float) -> void:
	var it := f.against(side, along, 1.0)
	it.solid(Vector3(0.0, 0.0, 0.5), Vector3(0.96, 1.05, 0.96), WHITE).with_trim()
	it.rod(Vector3(0.0, 0.48, 0.97), Vector3(0.0, 0.48, 1.02), 0.62, STEEL)
	it.rod(Vector3(0.0, 0.48, 1.0), Vector3(0.0, 0.48, 1.026), 0.48, WATER if f.luck(0.8) else RED.darkened(0.5))
	it.front(Vector3(0.0, 0.92, 0.985), Vector2(0.9, 0.18), STEEL.darkened(0.3))
	it.rod(Vector3(0.3, 0.92, 0.97), Vector3(0.3, 0.92, 1.03), 0.12, BLACK)


# --- Sauna ----------------------------------------------------------------


## The stones are still hot, and some time they are hotter.
static func _sauna(f: Furnisher) -> void:
	for side in [0, 1, 3]:
		for along: float in [-3.5, 3.5]:
			var it := f.against(side, along, 5.0)
			it.solid(Vector3(0.0, 0.0, 0.5), Vector3(5.0, 0.95, 1.0), SAUNA).with_pattern(Pattern.BOARDS, SAUNA.darkened(0.5)).with_trim()
			it.solid(Vector3(0.0, 0.0, 1.5), Vector3(5.0, 0.48, 1.0), SAUNA).with_pattern(Pattern.BOARDS, SAUNA.darkened(0.5)).with_trim()
			if f.luck(0.5):
				it.look(Vector3(f.some(-1.8, 1.8), 0.95, 0.5), Vector3(0.7, 0.03, 0.9), CLOTH, 0.0, f.some(-0.2, 0.2))
	var oven := f.thing(0.0, 0.0)
	oven.solid(Vector3.ZERO, Vector3(1.4, 0.8, 1.4), IRON).with_trim()
	for way in 4:
		var turned := Basis(Vector3.UP, way * PI * 0.5)
		for slit in 3:
			oven.front(turned * Vector3(0.0, 0.2 + slit * 0.18, 0.702), Vector2(0.9, 0.05), Color("ff6a2a"), 0.9, way * PI * 0.5)
	oven.that_changes(Vector3.UP * 0.8)
	for i in 16:
		var size := f.some(0.16, 0.34)
		var at := Vector3(f.some(-0.5, 0.5), 0.78, f.some(-0.5, 0.5))
		var hot := f.some(0.0, 1.0)
		var stone := oven.look(at, Vector3(size, size * 0.7, size), Color("3d3936").lerp(Color("5c2f22"), hot), f.some(-0.4, 0.4), f.some(0.0, TAU))
		if f.has_changed():
			stone.paint = Color("ff6a2a")
			stone.glow = 0.25 + hot * 0.45
	var bucket := f.loose(Vector3(1.3, 0.0, 1.1), 0.0)
	bucket.round_look(Vector3.ZERO, 0.34, 0.3, WOOD)
	bucket.bar(Vector3(0.0, 0.2, 0.0), Vector3(0.3, 0.55, 0.1), 0.035, WOOD.lightened(0.1))
	f.footprints(Vector3(1.0, 0.0, 0.0), WATER)


# --- Tubs -----------------------------------------------------------------


static func _tubs(f: Furnisher) -> void:
	var taken := f.chance.randi() % 6
	for i in 6:
		var x := (i % 3 - 1) * 3.0
		var z := -2.0 if i < 3 else 2.0
		var it := f.thing(x, z)
		it.solid(Vector3(0.0, 0.0, 0.0), Vector3(1.0, 0.62, 2.0), WHITE).with_trim()
		it.top(Vector3(0.0, 0.624, 0.0), Vector2(0.8, 1.8), WATER)
		for side: float in [-0.45, 0.45]:
			for end: float in [-0.92, 0.92]:
				it.look(Vector3(side, 0.0, end), Vector3(0.14, 0.12, 0.14), IRON)
		it.rod(Vector3(0.0, 0.6, -0.95), Vector3(0.0, 0.95, -0.95), 0.05, STEEL)
		it.rod(Vector3(0.0, 0.93, -0.95), Vector3(0.0, 0.9, -0.72), 0.05, STEEL)
		if i == taken:
			# Whoever lies in it has one arm out of the water, and then gets out.
			it.that_changes(Vector3(0.6, 0.4, 0.3))
			if not f.has_changed():
				it.rod(Vector3(0.36, 0.6, 0.35), Vector3(0.56, 0.66, 0.3), 0.11, SKIN)
				it.rod(Vector3(0.56, 0.68, 0.3), Vector3(0.6, 0.2, 0.26), 0.1, SKIN)
			it.top(Vector3(0.66, 0.003, 0.2), Vector2(0.5, 0.7) * (1.6 if f.has_changed() else 1.0), WATER, 0.3)
		if f.luck(0.6):
			_curtain(f, it, f.pick([-0.75, 0.75]))
	f.footprints(Vector3((taken % 3 - 1) * 3.0 + 0.7, 0.0, -2.0 if taken < 3 else 2.0), WATER)


static func _curtain(f: Furnisher, it: Thing, x: float) -> void:
	it.look(Vector3(x, 2.25, 0.0), Vector3(0.04, 0.04, 2.3), STEEL)
	for end: float in [-1.0, 1.0]:
		it.rod(Vector3(x, 2.25, end), Vector3(x, 4.0, end), 0.03, STEEL)
	var from := f.some(-1.0, -0.2)
	for i in 5:
		it.look(Vector3(x + (0.04 if i % 2 else -0.04), 0.22, from + i * 0.24), Vector3(0.025, 2.03, 0.25), PALE.darkened(0.08 * (i % 2)))


# --- Mirrors --------------------------------------------------------------


## They have painted over all of them, on both sides. It does not help.
static func _mirrors(f: Furnisher) -> void:
	for x: float in [-2.0, 2.0]:
		var it := f.thing(x, 0.0)
		it.solid(Vector3(0.0, 0.72, 0.0), Vector3(1.6, 0.14, 6.0), WHITE).with_trim()
		it.solid(Vector3(0.0, 0.86, 0.0), Vector3(0.12, 1.3, 6.0), STEEL)
		for z: float in [-2.0, 0.0, 2.0]:
			it.look(Vector3(0.0, 0.0, z), Vector3(0.3, 0.72, 0.3), PALE)
			for side: float in [-1.0, 1.0]:
				it.top(Vector3(side * 0.42, 0.864, z), Vector2(0.42, 0.6), Color("2d3738"))
				it.rod(Vector3(side * 0.12, 1.02, z), Vector3(side * 0.34, 1.0, z), 0.04, STEEL)
				var on := Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * 0.066, 1.6, z))
				it.draw(on, [Vector2(-0.75, 0.0), Vector2(0.75, 0.0)], 1.0, Color("5b6d70"))
				it.that_changes(on.origin)
				for i in 6:
					var paint := PackedVector2Array([Vector2(f.some(-0.72, -0.6), f.some(-0.03, 0.03)), Vector2(f.some(0.55, 0.72), f.some(-0.03, 0.03))])
					if not f.has_changed():
						it.draw(on.translated_local(Vector3(0.0, -0.42 + i * 0.165, 0.002 + i * 0.0004)), paint, 0.17, BLACK)
				if f.has_changed():
					f.omen(it, on.translated_local(Vector3.BACK * 0.002), 0.42, 0.035, BLACK)
	var said := f.against(f.pick([0, 2]), 0.0, 3.0)
	f.words(said, "IT LOOKS\nBACK", Transform3D(Basis.IDENTITY, Vector3(0.0, 1.35, 0.007)), 0.36, PAINT, "LOOK")
	for i in 5:
		f.chair(Vector3(f.pick([-4.0, 0.0, 4.0]) + f.some(-0.4, 0.4), 0.0, f.some(-2.8, 2.8)), f.some(0.0, TAU), BLUE)


# --- Basin ----------------------------------------------------------------


## They have taken off their shoes, all of them, and stood there side by side.
static func _basin(f: Furnisher) -> void:
	var it := _dig(f, Vector2(5.0, 5.0))
	f.omen(it, Sheet.on_ground(Vector3(0.0, 0.004, 3.9)), 0.55, 0.05, PAINT)
	for side in 4:
		var turned := Basis(Vector3.UP, side * PI * 0.5)
		for i in 7:
			var along := -2.4 + i * 0.8
			if side == 0 and absf(along) < 0.9:
				continue
			_shoes(f, it, turned * Vector3(along, 0.0, 3.2), side * PI * 0.5)
			if f.luck(0.6):
				_folded(f, it, turned * Vector3(along + 0.05, 0.0, 3.65))
		for x: float in [-2.75, 2.75]:
			f.candle(it, turned * Vector3(x, 0.05, 2.75))
	var said := f.against(0, f.pick([-3.4, 3.4]), 4.4)
	f.words(said, "WASH\nBEFORE YOU\nGO DOWN", Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3, 0.007)), 0.38, PAINT, "TAKE OFF\nYOUR\nSHOES")
