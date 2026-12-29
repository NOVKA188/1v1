class_name Storage
## What the rooms of the second floor were for. Whatever came in there went out again, until they began
## to send it down.

const Pattern := ArenaBlock.Pattern
const WOOD := Furnisher.WOOD
const STEEL := Furnisher.STEEL
const IRON := Furnisher.IRON
const BLACK := Furnisher.BLACK
const WHITE := Furnisher.WHITE
const PAPER := Furnisher.PAPER
const RUST := Furnisher.RUST
const CARDBOARD := Furnisher.CARDBOARD
const YELLOW := Color("a8842b")
const ORANGE := Color("9a5426")
const RED := Color("6e2a24")
const BLUE := Color("2f4757")
const GREEN := Color("3b4a3a")
const CONCRETE := Color("46433d")
const JOINTS := Color("312f2b")
const FROST := Color("8f9ca3")
const MEAT := Color("5b2f2c")
const BLOOD := Color("32110e")
const PAINT := Color("7d2a20")
const PALE := Color("a3958a")


static func purposes() -> Array[Purpose]:
	return [
		Purpose.of("Stock", _stock).high(5.6),
		Purpose.of("Stock", _stock).high(5.6),
		Purpose.of("Containers", _containers).high(6.4),
		Purpose.of("Loading dock", _dock).high(6.0).lined(1.2, YELLOW, BLACK, Pattern.STRIPES),
		Purpose.of("Cold room", _cold_room).high(4.0).on(Color("77838a"), Color("5b666c"), Pattern.GRID).lined(9.0, FROST, Color("66737a"), Pattern.BEAMS).with_own_ceiling(),
		Purpose.of("Workshop", _workshop).high(4.4).lined(1.2, GREEN, JOINTS),
		Purpose.of("Sorting", _sorting).high(5.0),
		Purpose.of("Upper stock", _upper_stock).high(6.4).with_all_of_it().with_deck(),
		Purpose.of("Disposal", _disposal).high(6.4).lined(1.2, YELLOW, BLACK, Pattern.STRIPES).with_own_ceiling()\
				.that_tells(preload("res://audio/cage_swings_loop.wav"), -8.0).watched_by(HoleEye.in_room),
	]


static func ways() -> Purpose:
	return Purpose.new().on(CONCRETE, JOINTS).lined(1.2, GREEN, Color("252d25"))


static func beside() -> Array[Callable]:
	return [_pallets, _pallets, _hand_truck, _warning, _ladder, _crates_at_wall]


# --- Beside the way -------------------------------------------------------


## Leaning against the wall.
static func _pallets(f: Furnisher, it: Thing) -> void:
	for i in f.chance.randi_range(1, 3):
		var far := 0.12 + i * 0.16
		for row in 5:
			it.look(Vector3(f.some(-0.02, 0.02), 0.04 + row * 0.24, far), Vector3(1.15, 0.13, 0.03), WOOD.darkened(0.1 * i))
		for x: float in [-0.5, 0.0, 0.5]:
			it.look(Vector3(x, 0.02, far - 0.06), Vector3(0.09, 1.15, 0.08), WOOD.darkened(0.3))


static func _hand_truck(_f: Furnisher, it: Thing) -> void:
	for x: float in [-0.22, 0.22]:
		it.bar(Vector3(x, 0.12, 0.42), Vector3(x, 1.35, 0.08), 0.05, ORANGE)
		it.rod(Vector3(x * 1.35, 0.13, 0.4), Vector3(x * 1.05, 0.13, 0.4), 0.26, BLACK)
	for share: float in [0.15, 0.45, 0.75, 1.0]:
		it.bar(Vector3(-0.22, lerpf(0.12, 1.35, share), lerpf(0.42, 0.08, share)), Vector3(0.22, lerpf(0.12, 1.35, share), lerpf(0.42, 0.08, share)), 0.04, ORANGE)
	it.look(Vector3(0.0, 0.03, 0.58), Vector3(0.5, 0.03, 0.3), STEEL)


## Whoever hangs up a sign like that has a reason.
static func _warning(f: Furnisher, it: Thing) -> void:
	it.look(Vector3(0.0, 1.35, 0.015), Vector3(0.95, 0.8, 0.03), YELLOW)
	var on := Transform3D(Basis.IDENTITY, Vector3(0.0, 1.48, 0.034))
	it.draw(on, [Vector2(-0.24, 0.13), Vector2(0.0, 0.56), Vector2(0.0, 0.56), Vector2(0.24, 0.13), Vector2(0.24, 0.13), Vector2(-0.24, 0.13)], 0.05, BLACK)
	it.draw(on, [Vector2(0.0, 0.24), Vector2(0.0, 0.4)], 0.045, BLACK)
	f.words(it, f.pick(["KEEP SHUT", "TWO BY TWO", "NO SOUND"]), on.translated_local(Vector3(0.0, -0.07, 0.0)), 0.1, BLACK)


static func _ladder(_f: Furnisher, it: Thing) -> void:
	for x: float in [-0.2, 0.2]:
		it.bar(Vector3(x, 0.0, 0.62), Vector3(x, 2.5, 0.06), 0.06, STEEL)
	for i in 8:
		var share := (i + 0.7) / 8.3
		it.bar(Vector3(-0.2, 2.5 * share, lerpf(0.62, 0.06, share)), Vector3(0.2, 2.5 * share, lerpf(0.62, 0.06, share)), 0.035, STEEL)


static func _crates_at_wall(f: Furnisher, it: Thing) -> void:
	it.look(Vector3(-0.35, 0.0, 0.3), Vector3(0.6, 0.45, 0.5), CARDBOARD, 0.0, f.some(-0.2, 0.2))
	it.look(Vector3(0.3, 0.0, 0.26), Vector3(0.5, 0.36, 0.44), CARDBOARD.darkened(0.2), 0.0, f.some(-0.2, 0.2))
	it.look(Vector3(-0.3, 0.45, 0.28), Vector3(0.44, 0.34, 0.4), CARDBOARD.darkened(0.1), 0.0, f.some(-0.3, 0.3))


# --- Stock ----------------------------------------------------------------


static func _stock(f: Furnisher) -> void:
	var what: Array[Color] = [CARDBOARD, CARDBOARD, CARDBOARD.darkened(0.25), GREEN, BLUE]
	for x: float in [-3.0, 0.0, 3.0]:
		for z: float in [-2.0, 2.0]:
			var it := f.rack(x, z, ORANGE if x == 0.0 else BLUE, what)
			it.front(Vector3(0.0, 2.45, 1.512 * signf(z)), Vector2(0.5, 0.3), YELLOW, 0.0, 0.0 if z > 0.0 else PI)
	_pallet_with_crates(f, 5.0, f.some(-1.0, 1.0))
	_pallet_with_crates(f, -5.0, f.some(-1.0, 1.0))


static func _pallet_with_crates(f: Furnisher, x: float, z: float) -> void:
	var it := f.thing(roundf(x), roundf(z))
	var high := f.chance.randi_range(1, 2)
	it.solid(Vector3.ZERO, Vector3(1.0, 0.15 + high * 0.6, 1.0), CARDBOARD).as_core()
	for i in 4:
		it.look(Vector3(-0.42 + i * 0.28, 0.0, 0.0), Vector3(0.16, 0.14, 1.12), WOOD)
	it.look(Vector3(0.0, 0.15, 0.0), Vector3(1.0, high * 0.6, 1.0), CARDBOARD)
	for layer in high:
		it.look(Vector3(0.0, 0.15 + layer * 0.6 + 0.27, 0.0), Vector3(1.02, 0.05, 1.02), PAPER.darkened(0.3))
		for way in 4:
			it.look(Basis(Vector3.UP, way * PI * 0.5) * Vector3(0.0, 0.0, 0.501) + Vector3.UP * (0.15 + layer * 0.6), Vector3(0.03, 0.6, 0.03), CARDBOARD.darkened(0.45))


# --- Containers -----------------------------------------------------------


static func _containers(f: Furnisher) -> void:
	_container(f, -3.0, 0.0, RED, false)
	_container(f, 3.0, 1.0, BLUE, true)
	var short := f.thing(0.0, -4.0)
	short.solid(Vector3.ZERO, Vector3(2.2, 2.6, 2.2), GREEN).with_trim()
	_ribs(short, 1.1, 2.2, GREEN)
	f.barrel(0.0, 4.0, ORANGE)
	f.barrel(1.0, 5.0, BLUE)


## Six metres long. Whoever fits into an open one can walk through it.
static func _container(f: Furnisher, x: float, z: float, color: Color, is_open: bool) -> void:
	var it := f.thing(x, z)
	if is_open:
		for side: float in [-1.0, 1.0]:
			it.solid(Vector3(side, 0.0, 0.0), Vector3(0.16, 2.5, 6.0), color)
			for end: float in [-1.0, 1.0]:
				it.look(Vector3(side * 1.55, 0.05, end * 3.05), Vector3(0.95, 2.4, 0.06), color.darkened(0.15), 0.0, side * end * 0.35)
		it.solid(Vector3(0.0, 2.5, 0.0), Vector3(2.2, 0.12, 6.0), color).with_trim()
		# Somebody has scratched it from the inside, and has not stopped.
		it.that_changes(Vector3(0.0, 1.2, 0.0))
		for i in 7:
			var high := f.some(0.7, 1.9)
			var along := f.some(-2.4, 2.4)
			it.draw(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.92, high, along)), [Vector2.ZERO, Vector2(f.some(0.15, 0.4), f.some(-0.5, -0.2))], 0.02, color.lightened(0.35))
		for i in 26 if f.has_changed() else 0:
			var side := -1.0 if i % 2 else 1.0
			var on := Transform3D(Basis(Vector3.UP, side * PI * -0.5), Vector3(side * 0.92, f.wild(0.5, 2.2), f.wild(-2.6, 2.6)))
			var stroke := Vector2(f.wild(-0.5, 0.5), f.wild(-0.9, -0.4))
			for nail in 4:
				it.draw(on, [Vector2(nail * 0.055, 0.0), Vector2(nail * 0.055, 0.0) + stroke * f.wild(0.8, 1.0)], 0.018, color.lightened(0.45))
	else:
		it.solid(Vector3.ZERO, Vector3(2.2, 2.6, 6.0), color).with_trim()
		for side: float in [-0.35, 0.35]:
			it.rod(Vector3(side, 0.1, 3.05), Vector3(side, 2.5, 3.05), 0.05, STEEL)
			it.look(Vector3(side, 1.1, 3.1), Vector3(0.3, 0.05, 0.05), STEEL)
		it.look(Vector3(0.0, 0.05, 3.01), Vector3(0.03, 2.5, 0.02), BLACK)
	_ribs(it, 1.1, 6.0, color)


## Up and down both of its long sides.
static func _ribs(it: Thing, far: float, long: float, color: Color) -> void:
	var count := roundi(long / 0.5)
	for i in count:
		for side: float in [-1.0, 1.0]:
			it.look(Vector3(side * far, 0.08, (i + 0.5) * long / count - long * 0.5), Vector3(0.07, 2.36, 0.22), color.darkened(0.12))


# --- Loading dock ---------------------------------------------------------


static func _dock(f: Furnisher) -> void:
	for x: float in [-3.5, 3.5]:
		_big_door(f, x, x > 0.0)
	_forklift(f, f.pick([-3.0, 3.0]), 1.0)
	_pallet_with_crates(f, 0.0, 0.0)
	_pallet_with_crates(f, 4.0, 4.0)
	_pallet_with_crates(f, -4.0, 4.0)
	var lines := f.loose(Vector3.ZERO, 0.0)
	for x: float in [-1.4, 1.4]:
		lines.top(Vector3(x, 0.003, -3.0), Vector2(0.14, 6.6), YELLOW.darkened(0.2))


## They lead outside, or did once. One of them has been hit from the other side, by something strong. The
## other one follows.
static func _big_door(f: Furnisher, x: float, is_bent: bool) -> void:
	var it := f.against(0, x, 4.4)
	it.look(Vector3(0.0, 0.0, 0.03), Vector3(4.0, 3.6, 0.06), STEEL)
	for i in 9:
		it.look(Vector3(0.0, 0.1 + i * 0.4, 0.07), Vector3(4.0, 0.06, 0.05), STEEL.darkened(0.35))
	for side: float in [-2.1, 2.1]:
		it.look(Vector3(side, 0.0, 0.08), Vector3(0.2, 3.7, 0.16), YELLOW)
	it.look(Vector3(0.0, 3.65, 0.1), Vector3(4.4, 0.3, 0.2), YELLOW)
	it.that_changes(Vector3(0.0, 1.5, 0.0))
	if is_bent:
		for i in 5:
			var at := Vector3(f.some(-1.4, 1.4), f.some(0.7, 2.3), 0.05)
			it.look(at, Vector3(f.some(0.5, 0.9), f.some(0.4, 0.7), f.some(0.2, 0.42)), STEEL.lightened(0.08), f.some(-0.4, 0.4), f.some(-0.3, 0.3))
	else:
		f.words(it, "NOTHING\nGOES OUT", Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, 0.1)), 0.3, PAINT, "NOBODY\nGOES OUT")
	for i in 7 if f.has_changed() else 0:
		# Not where the words are.
		var at := Vector3(f.wild(-1.5, 1.5), f.wild(0.1, 0.6) if i % 2 else f.wild(2.5, 2.9), 0.05)
		it.look(at, Vector3(f.wild(0.6, 1.1), f.wild(0.4, 0.6), f.wild(0.4, 0.8)), STEEL.lightened(0.08), f.wild(-0.4, 0.4), f.wild(-0.3, 0.3))


static func _forklift(f: Furnisher, x: float, z: float) -> void:
	var it := f.thing(x, z, f.chance.randi() % 4)
	it.solid(Vector3(0.0, 0.25, 0.3), Vector3(1.0, 0.75, 1.7), YELLOW).with_trim()
	it.look(Vector3(0.0, 1.0, 0.75), Vector3(0.96, 0.35, 0.7), BLACK)
	it.look(Vector3(0.0, 1.0, 0.2), Vector3(0.5, 0.12, 0.45), BLACK)
	it.look(Vector3(0.0, 1.1, 0.44), Vector3(0.5, 0.45, 0.1), BLACK)
	for side: float in [-0.44, 0.44]:
		for end: float in [-0.3, 0.85]:
			it.rod(Vector3(side - 0.09, 0.27, end), Vector3(side + 0.09, 0.27, end), 0.54, Furnisher.RUBBER)
		it.look(Vector3(side, 1.0, -0.3), Vector3(0.06, 1.1, 0.06), BLACK)
		it.look(Vector3(side, 1.0, 1.0), Vector3(0.06, 1.1, 0.06), BLACK)
		it.look(Vector3(side * 0.75, 0.1, -0.68), Vector3(0.1, 2.5, 0.12), IRON)
		it.look(Vector3(side * 0.65, 0.55, -1.3), Vector3(0.12, 0.05, 1.1), STEEL)
	it.look(Vector3(0.0, 2.1, 0.35), Vector3(1.0, 0.06, 1.4), YELLOW)
	for high: float in [0.6, 1.5, 2.5]:
		it.look(Vector3(0.0, high, -0.68), Vector3(0.7, 0.09, 0.1), IRON)
	it.light(Vector3(0.0, 2.16, 0.7), Vector3(0.14, 0.1, 0.14), Color("ff9a2e"), 0.7)


# --- Cold room ------------------------------------------------------------


## What hangs there is wrapped up, and nobody has written on it what it is. It shows its face to
## nobody's eyes.
static func _cold_room(f: Furnisher) -> void:
	var rails := f.loose(Vector3.ZERO, 0.0)
	for x: float in [-3.0, 0.0, 3.0]:
		rails.look(Vector3(x, 3.6, 0.0), Vector3(0.12, 0.16, 12.8), STEEL)
		for z: float in [-3.0, -1.0, 1.0, 3.0]:
			if f.luck(0.86):
				_hang_something(f, x, z)
			else:
				var hook := f.loose(Vector3(x, 0.0, z), f.some(0.0, TAU))
				hook.rod(Vector3(0.0, 2.6, 0.0), Vector3(0.0, 3.6, 0.0), 0.04, STEEL)
				hook.look(Vector3(0.08, 2.55, 0.0), Vector3(0.2, 0.04, 0.04), STEEL)
				hook.top(Vector3(0.0, 0.003, 0.0), Vector2(0.5, 0.36), BLOOD, f.some(0.0, TAU))


static func _hang_something(f: Furnisher, x: float, z: float) -> void:
	var it := f.thing(x, z)
	var low := f.some(0.3, 0.65)
	it.solid(Vector3(0.0, low, 0.0), Vector3(0.7, 2.75 - low, 0.7), WHITE).as_core()
	var color := FROST.lerp(WHITE, f.some(0.2, 0.8)).darkened(f.some(0.0, 0.2))
	var at := low
	for part: Vector2 in [Vector2(0.3, 0.12), Vector2(0.52, 0.5), Vector2(0.62, 0.75), Vector2(0.48, 0.4), Vector2(0.24, 0.2)]:
		it.round_look(Vector3(0.0, at, 0.0), part.x, part.y, color)
		at += part.y
	for high: float in [0.35, 0.9, 1.5]:
		it.round_look(Vector3(0.0, low + high, 0.0), 0.66, 0.05, STEEL)
	it.rod(Vector3(0.0, at, 0.0), Vector3(0.0, 3.6, 0.0), 0.05, STEEL)
	if f.luck(0.4):
		it.front(Vector3(f.some(-0.1, 0.1), low + 0.8, 0.312), Vector2(0.24, 0.42), MEAT)
	var yaw := f.yaw(it, Vector3.UP * (low + 1.57), 0.0)
	if f.has_changed():
		var face := Transform3D(Basis(Vector3.UP, yaw), Vector3.UP * (low + 1.57))
		for hole: Array in [[Vector3(-0.09, 0.09, -0.25), Vector2(0.09, 0.11)], [Vector3(0.09, 0.09, -0.25), Vector2(0.09, 0.11)], [Vector3(0.0, -0.11, -0.25), Vector2(0.13, 0.2)]]:
			it.front(face * hole[0], hole[1], BLACK, 0.0, yaw + PI)


# --- Workshop -------------------------------------------------------------


## The last thing that they made here is a cage, and it is big enough for somebody. It does not stay
## empty.
static func _workshop(f: Furnisher) -> void:
	for side in [0, 2]:
		for along: float in [-4.0, 4.0]:
			_bench(f, side, along)
	for side in [1, 3]:
		_tools(f, side, 0.0)
	f.barrel(5.0, 5.0, RED)
	f.barrel(-5.0, -2.0, BLUE)
	var it := f.thing(0.0, 0.0)
	it.solid(Vector3.ZERO, Vector3(2.0, 0.6, 2.0), WOOD).with_trim()
	_cage(it, Vector3(0.0, 0.6, 0.0), not f.has_changed())
	it.that_changes(Vector3(0.0, 0.6, 0.0))
	if f.has_changed():
		f.kneeler(it, Vector3(0.0, 0.67, 0.0), 0.0, WHITE.darkened(0.5), false)
	for i in 14:
		it.look(Vector3(f.some(-1.8, 1.8), 0.0, f.some(-1.8, 1.8)), Vector3(0.05, 0.03, f.some(0.1, 0.4)), STEEL, 0.0, f.some(0.0, TAU))


## Around a ring at its bottom, with a hook on top.
static func _cage(it: Thing, at: Vector3, is_open: bool) -> void:
	it.round_look(at, 1.3, 0.08, IRON)
	it.round_look(at + Vector3.UP * 1.65, 1.3, 0.08, IRON)
	for i in 12:
		var way := Vector3.BACK.rotated(Vector3.UP, i * TAU / 12.0) * 0.62
		if not is_open or i > 1:
			it.rod(at + way, at + way + Vector3.UP * 1.7, 0.045, IRON)
	for i in 4:
		var way := Vector3.BACK.rotated(Vector3.UP, (i + 0.5) * TAU / 4.0) * 0.6
		it.rod(at + way + Vector3.UP * 1.7, at + Vector3.UP * 2.2, 0.045, IRON)
	it.look(at + Vector3.UP * 2.18, Vector3(0.16, 0.16, 0.06), IRON)


static func _bench(f: Furnisher, side: int, along: float) -> void:
	var it := f.against(side, along)
	it.solid(Vector3(0.0, 0.82, 0.5), Vector3(3.0, 0.1, 1.0), WOOD).with_trim()
	for x: float in [-1.3, 1.3]:
		it.look(Vector3(x, 0.0, 0.5), Vector3(0.12, 0.82, 0.8), IRON)
	it.look(Vector3(0.0, 0.25, 0.5), Vector3(2.7, 0.04, 0.8), WOOD.darkened(0.3))
	it.look(Vector3(-0.9, 0.92, 0.75), Vector3(0.18, 0.2, 0.34), BLUE)
	it.look(Vector3(-0.9, 1.0, 0.98), Vector3(0.3, 0.05, 0.05), STEEL)
	it.look(Vector3(0.5, 0.92, 0.35), Vector3(0.55, 0.22, 0.28), RED)
	for i in 5:
		it.look(Vector3(f.some(-0.5, 1.3), 0.92, f.some(0.2, 0.9)), Vector3(0.05, 0.03, f.some(0.12, 0.35)), STEEL, 0.0, f.some(0.0, TAU))


## Each of them has its place on the board, and some are missing.
static func _tools(f: Furnisher, side: int, along: float) -> void:
	var it := f.against(side, along, 2.8)
	it.look(Vector3(0.0, 1.0, 0.02), Vector3(2.6, 1.3, 0.04), WOOD.darkened(0.2))
	for i in 7:
		var x := -1.05 + i * 0.35
		var long := f.some(0.35, 0.75)
		if f.luck(0.6):
			it.look(Vector3(x, 1.95 - long, 0.06), Vector3(0.05, long, 0.04), WOOD.lightened(0.15))
			it.look(Vector3(x, 1.95, 0.06), Vector3(f.some(0.1, 0.24), 0.12, 0.06), STEEL)
		else:
			it.front(Vector3(x, 1.95 - long * 0.5, 0.042), Vector2(0.07, long), PAPER.darkened(0.35))


# --- Sorting --------------------------------------------------------------


## Everything that comes along there goes the same way. Later on somebody has piled it up.
static func _sorting(f: Furnisher) -> void:
	for x: float in [-3.0, 1.0]:
		var it := f.thing(x, 0.0)
		it.solid(Vector3(0.0, 0.62, 0.0), Vector3(1.0, 0.2, 8.0), STEEL)
		it.look(Vector3(0.0, 0.822, 0.0), Vector3(0.8, 0.02, 7.96), Furnisher.RUBBER)
		for side: float in [-0.47, 0.47]:
			it.look(Vector3(side, 0.66, 0.0), Vector3(0.07, 0.28, 8.0), YELLOW)
		for i in 5:
			for side: float in [-0.4, 0.4]:
				it.look(Vector3(side, 0.0, -3.7 + i * 1.85), Vector3(0.08, 0.62, 0.08), IRON)
		var pile := 0.84
		it.that_changes(Vector3(0.0, pile, -3.2)).that_changes(Vector3(0.0, pile, 3.2))
		for i in 5:
			if f.luck(0.75):
				var at := Vector3(f.some(-0.08, 0.08), 0.84, -3.2 + i * 1.6)
				_labelled_box(f, it, Vector3(at.x, pile, 0.0) if f.has_changed() else at)
				pile += 0.43
	var heap := f.thing(4.0, 3.0)
	heap.solid(Vector3.ZERO, Vector3(2.0, 0.6, 2.0), CARDBOARD).as_core()
	for i in 9:
		_labelled_box(f, heap, Vector3(f.some(-0.75, 0.75), 0.0 if i < 6 else 0.42, f.some(-0.75, 0.75)))
	f.papers(9, Vector2(-5.0, -4.0), Vector2(5.0, 4.0))


## The sign stands on each of them. Somebody has lined them up.
static func _labelled_box(f: Furnisher, it: Thing, at: Vector3) -> void:
	var spin := f.some(-0.25, 0.25) * (0.0 if f.has_changed() else 1.0)
	it.look(at, Vector3(0.62, 0.42, 0.62), CARDBOARD.darkened(f.some(0.0, 0.25)), 0.0, spin)
	it.top(at + Vector3.UP * 0.422, Vector2(0.36, 0.36), PAPER, spin)
	f.omen(it, Sheet.on_ground(at + Vector3.UP * 0.424, spin), 0.14, 0.02, BLACK)


# --- Upper stock ----------------------------------------------------------


## A deck along one wall with a ramp up to it. It is worth the climb.
static func _upper_stock(f: Furnisher) -> void:
	var it := f.against(0, 0.0, RoomPlan.INSIDE - RoomPlan.DOOR)
	var deck := RoomPlan.DECK
	it.solid(Vector3(0.0, 0.0, 1.5), Vector3(RoomPlan.INSIDE, deck, 3.0), CONCRETE).with_trim()
	it.solid(Vector3(3.0, 0.0, 4.0), Vector3(7.0, deck, 2.0), CONCRETE).with_trim()
	it.solid(Vector3(-3.0, 0.0, 4.0), Vector3(5.0, deck, 2.0), IRON).shape = RoomPiece.Shape.RAMP
	# Below it there are cages, and all but one are locked.
	for i in 3:
		var x := 0.7 + i * 2.3
		it.look(Vector3(x, 0.05, 5.0), Vector3(2.0, 2.1, 0.04), BLACK)
		for bar in 8:
			it.look(Vector3(x - 0.9 + bar * 0.257, 0.05, 5.04), Vector3(0.04, 2.1, 0.04), STEEL)
		it.look(Vector3(x, 1.1, 5.04), Vector3(2.0, 0.06, 0.05), STEEL)
		it.that_changes(Vector3(x, 0.0, 5.0))
		# And none is empty.
		for hand in 2 if f.has_changed() else 0:
			for finger in 4:
				it.look(Vector3(x - 0.9 + (2 + hand * 2) * 0.257 + 0.005 * finger, 1.3 + finger * 0.035 + hand * 0.12, 5.06), Vector3(0.1 - 0.008 * finger, 0.028, 0.05), PALE)
	var rail := f.thing(3.0, -1.45)
	for i in 4:
		rail.look(Vector3(-3.0 + i * 2.0, deck, 0.0), Vector3(0.06, 1.0, 0.06), YELLOW)
	rail.look(Vector3(0.0, deck + 0.96, 0.0), Vector3(6.1, 0.06, 0.06), YELLOW)
	rail.look(Vector3(0.0, deck + 0.5, 0.0), Vector3(6.1, 0.05, 0.05), YELLOW)
	for x: float in [-5.0, 0.0, 5.0]:
		it.look(Vector3(x, deck, 0.45), Vector3(0.9, 0.7, 0.7), CARDBOARD, 0.0, f.some(-0.2, 0.2))
	_pallet_with_crates(f, -4.0, 4.0)
	_pallet_with_crates(f, 3.0, 3.0)


# --- Disposal -------------------------------------------------------------


## A hole with a crane above it. They let the cage down full, and it came back up empty. Nobody is left
## who could let it down.
static func _disposal(f: Furnisher) -> void:
	var cage := Vector3(0.0, -3.4 if f.has_changed() else 1.35, 0.0)
	f.holes.append(Rect2(-2.5, -2.5, 5.0, 5.0))
	var pit := f.loose(Vector3.ZERO, 0.0)
	for side: float in [-1.0, 1.0]:
		pit.solid(Vector3(side * 3.0, -RoomPlan.DEEP, 0.0), Vector3(1.0, RoomPlan.DEEP - 0.5, 7.0), Color("2b2824"))
		pit.solid(Vector3(0.0, -RoomPlan.DEEP, side * 3.0), Vector3(5.0, RoomPlan.DEEP - 0.5, 1.0), Color("2b2824"))
		pit.look(Vector3(side * 2.6, 0.0, 0.0), Vector3(0.2, 0.1, 5.4), YELLOW)
		pit.look(Vector3(0.0, 0.0, side * 2.6), Vector3(5.4, 0.1, 0.2), YELLOW)
	pit.look(Vector3(0.0, 5.6, 0.0), Vector3(0.3, 0.42, 12.9), YELLOW)
	pit.look(Vector3(0.0, 5.3, 0.0), Vector3(0.7, 0.4, 0.9), IRON)
	pit.rod(cage + Vector3.UP * 2.2, Vector3(0.0, 5.4, 0.0), 0.06, STEEL)
	pit.that_changes(Vector3(0.0, 1.35, 0.0))
	_cage(pit, cage, true)
	for i in 5:
		pit.top(cage + Vector3(f.some(-0.4, 0.4), 0.09, f.some(-0.4, 0.4)), Vector2(0.3, 0.2), BLOOD, f.some(0.0, TAU))
	var said := f.against(0, f.pick([-3.6, 3.6]), 3.0)
	f.words(said, "WE SEND\nIT FOOD", Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, 0.007)), 0.4, PAINT, "IT IS\nHUNGRY")
	var count := f.against(2, f.pick([-3.6, 3.6]), 3.0)
	_count_what_went_down(f, count)
	for at: Vector2 in [Vector2(-5.0, -5.0), Vector2(-4.0, -5.0), Vector2(5.0, 5.0), Vector2(5.0, 4.0)]:
		f.crate(at.x, at.y, 1.0, CARDBOARD)
	f.barrel(-5.0, 5.0, BLUE)


## Row after row, and the last ones are bigger.
static func _count_what_went_down(f: Furnisher, it: Thing) -> void:
	var on := Transform3D(Basis.IDENTITY, Vector3(-1.3, 0.8, 0.007))
	for row in 4:
		for i in 14:
			var high := 0.2 + (3 - row) * 0.05
			var foot := Vector2(i * 0.18 + f.some(-0.02, 0.02), row * 0.4)
			it.draw(on, [foot, foot + Vector2(0.46, high) if i % 5 == 4 else foot + Vector2(0.0, high)], 0.024, PAPER)
