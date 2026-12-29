class_name Offices
## What the rooms of the first floor were for. It was a company like any other, until all of them had
## the same dream.

const Pattern := ArenaBlock.Pattern
const WOOD := Furnisher.WOOD
const DARK_WOOD := Furnisher.DARK_WOOD
const STEEL := Furnisher.STEEL
const IRON := Furnisher.IRON
const BLACK := Furnisher.BLACK
const WHITE := Furnisher.WHITE
const PAPER := Furnisher.PAPER
const SCREEN := Color("8fc4d8")
const CHAIR := Color("39465c")
const RED := Color("6b2b26")
const GREEN := Color("4d5c4c")
const TILE := Color("595e5b")
const JOINTS := Color("393d3c")
const INK := Color("20304d")
const CHALK := Color("c9c6b8")
const ALARM := Color("ff3b26")
const LIGHTS: Array[Color] = [Color("5dff8f"), Color("5dff8f"), Color("ffb648"), Color("58c8ff")]


static func purposes() -> Array[Purpose]:
	return [
		Purpose.of("Office", _office).high(3.8).on(Color("3b4048"), Color("333841")),
		Purpose.of("Office", _office).high(3.8).on(Color("3b4048"), Color("333841")),
		Purpose.of("Meeting room", _meeting_room).high(3.8).on(Color("3d2f33"), Color("35292d")).lined(1.0, DARK_WOOD, WOOD, Pattern.BEAMS),
		Purpose.of("Kitchen", _kitchen).high(3.8).on(TILE, JOINTS, Pattern.GRID).lined(2.2, Color("686c66"), JOINTS, Pattern.GRID),
		Purpose.of("Archive", _archive).high(3.6).on(Color("42403a"), Color("35332e")),
		Purpose.of("Servers", _servers).high(3.8).on(Color("2c3036"), Color("1d2024"), Pattern.GRID).with_own_ceiling(),
		Purpose.of("Toilets", _toilets).high(3.6).on(Color("66706f"), JOINTS, Pattern.GRID).lined(2.2, Color("7d8a88"), JOINTS, Pattern.GRID),
		Purpose.of("Director", _director).high(4.4).on(Color("442a28"), Color("3a2422")).lined(1.1, DARK_WOOD, WOOD, Pattern.BEAMS),
		Purpose.of("Quiet room", _quiet_room).high(3.8).on(Color("3b4048"), Color("333841")).that_tells(preload("res://audio/they_sleep_loop.wav"), -14.0),
	]


static func ways() -> Purpose:
	return Purpose.new().on(Color("36393f"), Color("2b2e33")).lined(1.0, Color("3d3128"), Color("2b221b"), Pattern.BEAMS)


static func beside() -> Array[Callable]:
	return [_notice_board, _notice_board, _heater, _extinguisher, _clock, _seats]


# --- Beside the way -------------------------------------------------------


## All notes on it are gone but a few, and one of them has the sign.
static func _notice_board(f: Furnisher, it: Thing) -> void:
	it.look(Vector3(0.0, 1.2, 0.02), Vector3(1.7, 1.05, 0.04), WOOD)
	it.front(Vector3(0.0, 1.725, 0.042), Vector2(1.58, 0.93), Color("5d4a35"))
	for i in f.chance.randi_range(3, 8):
		it.front(Vector3(f.some(-0.65, 0.65), f.some(1.4, 2.02), 0.044 + i * 0.001), Vector2(0.21, 0.29), PAPER.darkened(f.some(0.0, 0.3)))
	it.front(Vector3(0.1, 1.72, 0.054), Vector2(0.32, 0.32), PAPER)
	f.omen(it, Transform3D(Basis.IDENTITY, Vector3(0.1, 1.72, 0.056)), 0.13, 0.014, INK)


static func _heater(_f: Furnisher, it: Thing) -> void:
	for i in 9:
		it.look(Vector3(-0.64 + i * 0.16, 0.14, 0.12), Vector3(0.12, 0.66, 0.12), WHITE.darkened(0.25))
	it.look(Vector3(0.0, 0.2, 0.09), Vector3(1.4, 0.06, 0.06), WHITE.darkened(0.4))
	it.look(Vector3(0.0, 0.68, 0.09), Vector3(1.4, 0.06, 0.06), WHITE.darkened(0.4))


static func _extinguisher(_f: Furnisher, it: Thing) -> void:
	it.round_look(Vector3(0.0, 0.85, 0.14), 0.2, 0.55, Color("8c2620"))
	it.look(Vector3(0.0, 1.4, 0.14), Vector3(0.08, 0.1, 0.08), BLACK)
	it.bar(Vector3(0.03, 1.46, 0.14), Vector3(0.14, 1.05, 0.2), 0.03, BLACK)
	it.look(Vector3(0.0, 1.85, 0.015), Vector3(0.3, 0.3, 0.03), Color("8c2620"))
	it.look(Vector3(-0.03, 1.9, 0.034), Vector3(0.09, 0.18, 0.01), WHITE)


## All of them have stopped at the same time.
static func _clock(_f: Furnisher, it: Thing) -> void:
	it.rod(Vector3(0.0, 2.2, 0.0), Vector3(0.0, 2.2, 0.07), 0.6, BLACK)
	it.rod(Vector3(0.0, 2.2, 0.03), Vector3(0.0, 2.2, 0.078), 0.52, WHITE)
	var on := Transform3D(Basis.IDENTITY, Vector3(0.0, 2.2, 0.08))
	it.draw(on, [Vector2.ZERO, Vector2.from_angle(PI * 0.5 - TAU * 3.55 / 12.0) * 0.13], 0.03, BLACK)
	it.draw(on, [Vector2.ZERO, Vector2.from_angle(PI * 0.5 - TAU * 33.0 / 60.0) * 0.21], 0.018, BLACK)


static func _seats(f: Furnisher, it: Thing) -> void:
	it.look(Vector3(0.0, 0.36, 0.3), Vector3(1.7, 0.05, 0.07), IRON)
	for x: float in [-0.55, 0.0, 0.55]:
		if f.luck(0.85):
			it.look(Vector3(x, 0.41, 0.3), Vector3(0.48, 0.05, 0.46), CHAIR)
			it.look(Vector3(x, 0.52, 0.08), Vector3(0.48, 0.42, 0.04), CHAIR)
	for x: float in [-0.7, 0.7]:
		it.look(Vector3(x, 0.0, 0.3), Vector3(0.05, 0.38, 0.4), IRON)


# --- Office ---------------------------------------------------------------


static func _office(f: Furnisher) -> void:
	var alive := f.chance.randi() % 6
	for i in 6:
		var x := -2.0 if i < 3 else 2.0
		var z := (i % 3 - 1) * 3.0
		_desk(f, x, z, i == alive)
		var lies := f.luck(0.18)
		var at := Vector3(x + f.some(-0.7, 0.7), 0.0, z - f.some(0.95, 1.3))
		if lies:
			f.fallen_chair(at, f.some(0.0, TAU), CHAIR)
		else:
			f.chair(at, PI + f.some(-0.6, 0.6), CHAIR)
	f.papers(16, Vector2(-5.0, -5.0), Vector2(5.0, 5.0))
	var cooler := f.against(0, -4.5)
	cooler.solid(Vector3(0.0, 0.0, 0.5), Vector3(0.5, 1.0, 0.5), WHITE)
	cooler.round_look(Vector3(0.0, 1.0, 0.5), 0.36, 0.42, Color("5f8296"))
	_plant(f, 3, 4.5)
	_plant(f, 1, -4.5)


## Somebody sits at -z, and a low wall keeps them from seeing who comes.
static func _desk(f: Furnisher, x: float, z: float, is_on: bool) -> void:
	var it := f.thing(x, z)
	it.solid(Vector3.ZERO, Vector3(3.0, 0.84, 1.0), f.theme.things[0])
	it.solid(Vector3(0.0, 0.84, 0.0), Vector3(3.06, 0.06, 1.0), WOOD).with_trim()
	it.solid(Vector3(0.0, 0.9, 0.42), Vector3(3.0, 0.7, 0.16), f.theme.things[1])
	it.front(Vector3(-0.1, 0.38, -0.507), Vector2(1.1, 0.74), BLACK, 0.0, PI)
	for high: float in [0.12, 0.38, 0.64]:
		it.look(Vector3(1.05, high, -0.5), Vector3(0.6, 0.2, 0.03), f.theme.things[0].lightened(0.12))
		it.look(Vector3(1.05, high + 0.09, -0.52), Vector3(0.16, 0.03, 0.03), STEEL)
	_computer(f, it, Vector3(f.some(-0.5, 0.3), 0.9, 0.14), is_on)
	for i in f.chance.randi_range(1, 4):
		it.top(Vector3(f.some(-1.3, 1.3), 0.902 + i * 0.001, f.some(-0.35, 0.1)), Vector2(0.21, 0.3), PAPER, f.some(0.0, TAU))
	it.round_look(Vector3(f.some(0.6, 1.3), 0.9, f.some(-0.3, 0.1)), 0.09, 0.1, f.pick([RED, WHITE, INK]))


## All of them are on once nobody looks.
static func _computer(f: Furnisher, it: Thing, at: Vector3, is_on: bool) -> void:
	it.that_changes(at)
	is_on = is_on or f.has_changed()
	it.look(at, Vector3(0.24, 0.02, 0.16), BLACK)
	it.look(at, Vector3(0.05, 0.16, 0.05), BLACK)
	it.look(at + Vector3.UP * 0.13, Vector3(0.62, 0.4, 0.05), BLACK)
	it.front(at + Vector3(0.0, 0.33, -0.028), Vector2(0.56, 0.34), SCREEN if is_on else Color("15191d"), 0.6 if is_on else 0.0, PI)
	it.look(at + Vector3(0.0, 0.0, -0.36), Vector3(0.44, 0.025, 0.15), BLACK)
	if f.has_changed():
		f.omen(it, Transform3D(Basis(Vector3.UP, PI), at + Vector3(0.0, 0.33, -0.03)), 0.15, 0.014, BLACK)


## Nobody has watered it for a long time.
static func _plant(f: Furnisher, side: int, along: float) -> void:
	var it := f.against(side, along)
	it.round_solid(Vector3(0.0, 0.0, 0.5), 0.5, 0.45, Color("6e4a35"))
	for i in 6:
		var tip := Vector3(f.some(-0.42, 0.42), f.some(0.75, 1.25), 0.5 + f.some(-0.35, 0.35))
		it.bar(Vector3(0.0, 0.42, 0.5), tip, 0.035, Color("4a4128"))
		it.look(tip + Vector3.DOWN * 0.1, Vector3(0.16, 0.05, 0.1), Color("51492b"), f.some(-0.7, 0.7), f.some(0.0, TAU))


# --- Meeting room ---------------------------------------------------------


static func _meeting_room(f: Furnisher) -> void:
	var it := f.table(0.0, 0.0, Vector2(2.0, 6.0), DARK_WOOD)
	it.look(Vector3(0.0, 0.0, 0.0), Vector3(0.7, 0.7, 4.2), DARK_WOOD.darkened(0.25))
	for i in 7:
		it.top(Vector3(f.some(-0.8, 0.8), 0.782 + i * 0.001, f.some(-2.7, 2.7)), Vector2(0.21, 0.3), PAPER, f.some(0.0, TAU))
	for i in 3:
		it.round_look(Vector3(f.some(-0.8, 0.8), 0.78, f.some(-2.7, 2.7)), 0.09, 0.1, WHITE)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var at := Vector3(side * f.some(1.45, 1.8), 0.0, -2.25 + i * 1.5 + f.some(-0.2, 0.2))
			if f.luck(0.16):
				f.fallen_chair(at + Vector3.RIGHT * side * 0.5, f.some(0.0, TAU), RED)
			else:
				f.chair(at, side * PI * 0.5 + f.some(-0.35, 0.35), RED)
	# One of them has turned away from all the others.
	f.chair(Vector3(-4.9, 0.0, 4.9), PI * 0.25, RED)
	_draw_the_plan(f)


## All five floors on a board, and what somebody thinks is below them.
static func _draw_the_plan(f: Furnisher) -> void:
	var it := f.against(0, 0.0, 3.8)
	it.look(Vector3(0.0, 0.95, 0.03), Vector3(3.6, 1.7, 0.06), STEEL)
	it.front(Vector3(0.0, 1.8, 0.064), Vector2(3.48, 1.58), Color("b9bcb8"))
	it.look(Vector3(0.0, 0.93, 0.09), Vector3(1.2, 0.03, 0.08), STEEL)
	var on := Transform3D(Basis.IDENTITY, Vector3(-0.3, 0.0, 0.068))
	var lines := PackedVector2Array([Vector2(-1.2, 2.5), Vector2(1.5, 2.5)])
	for i in 5:
		var half := 0.28 + i * 0.04
		var low := 2.4 - i * 0.1
		for ends: Array in [[Vector2(-half, low), Vector2(half, low)], [Vector2(-half, low), Vector2(-half, low + 0.1)], [Vector2(half, low), Vector2(half, low + 0.1)]]:
			lines.append_array(ends)
	lines.append_array([Vector2(0.0, 2.0), Vector2(0.0, 1.86)])
	it.draw(on, lines, 0.022, INK)
	f.omen(it, on.translated_local(Vector3(0.0, 1.45, 0.0)), 0.42, 0.03, RED, 0.02)
	f.words(it, "HOW BIG", on.translated_local(Vector3(1.25, 1.35, 0.0)), 0.17, INK, "BIGGER")


# --- Kitchen --------------------------------------------------------------


static func _kitchen(f: Furnisher) -> void:
	for i in 3:
		var it := f.against(0, -4.5 + i * 2.0)
		it.solid(Vector3(0.0, 0.0, 0.5), Vector3(2.0, 0.86, 0.94), WHITE)
		it.solid(Vector3(0.0, 0.86, 0.5), Vector3(2.0, 0.06, 1.0), DARK_WOOD).with_trim()
		for x: float in [-0.5, 0.5]:
			it.look(Vector3(x, 0.1, 0.97), Vector3(0.92, 0.7, 0.03), WHITE.lightened(0.08))
			it.look(Vector3(x + 0.36 * signf(-x), 0.6, 0.99), Vector3(0.03, 0.16, 0.03), STEEL)
		var top := f.against(0, -4.5 + i * 2.0, 2.0)
		top.look(Vector3(0.0, 1.65, 0.2), Vector3(1.96, 0.75, 0.4), WHITE)
		top.look(Vector3(0.0, 1.7, 0.41), Vector3(0.02, 0.65, 0.02), JOINTS)
		_dress_counter(f, it, i)
	var fridge := f.against(0, 2.0)
	fridge.solid(Vector3(0.0, 0.0, 0.5), Vector3(0.96, 2.0, 0.9), Color("b4b6b1"))
	fridge.light(Vector3(-0.3, 0.05, 0.96), Vector3(0.05, 1.9, 0.02), Color("d8ecff"), 0.9)
	fridge.look(Vector3(0.14, 0.03, 1.06), Vector3(0.9, 1.94, 0.07), Color("b4b6b1"), 0.0, -0.35)
	_vending_machine(f, 3, -1.0)
	for at: Vector2 in [Vector2(-1.0, 1.0), Vector2(2.0, 3.0)]:
		var it := f.thing(at.x, at.y)
		it.round_solid(Vector3(0.0, 0.7, 0.0), 1.0, 0.06, WHITE).with_trim()
		it.round_look(Vector3.ZERO, 0.1, 0.7, IRON)
		it.round_look(Vector3.ZERO, 0.6, 0.04, IRON)
		it.round_look(Vector3(0.2, 0.76, 0.1), 0.24, 0.02, WHITE)
		it.round_look(Vector3(-0.2, 0.76, -0.1), 0.09, 0.1, RED)
		for i in 3:
			var yaw := i * TAU / 3.0 + f.some(-0.4, 0.4)
			var way := Vector3.BACK.rotated(Vector3.UP, yaw)
			f.chair(Vector3(at.x, 0.0, at.y) + way * f.some(0.8, 1.1), yaw, GREEN)
	f.papers(5, Vector2(-4.0, -4.0), Vector2(4.0, 4.0))


static func _dress_counter(f: Furnisher, it: Thing, which: int) -> void:
	match which:
		0:
			it.top(Vector3(0.0, 0.925, 0.5), Vector2(0.9, 0.5), Color("2e3134"))
			it.rod(Vector3(0.0, 0.92, 0.14), Vector3(0.0, 1.2, 0.14), 0.04, STEEL)
			it.rod(Vector3(0.0, 1.2, 0.14), Vector3(0.0, 1.17, 0.36), 0.04, STEEL)
			for i in 3:
				it.round_look(Vector3(-0.8 + i * 0.05, 0.92 + i * 0.03, 0.5), 0.25, 0.02, WHITE)
		1:
			for x: float in [-0.25, 0.25]:
				for z: float in [0.3, 0.7]:
					it.round_look(Vector3(x, 0.915, z), 0.3, 0.02, BLACK)
			it.round_look(Vector3(-0.25, 0.93, 0.7), 0.3, 0.16, IRON)
			it.rod(Vector3(-0.25, 1.06, 0.85), Vector3(-0.25, 1.08, 1.15), 0.04, BLACK)
		2:
			it.look(Vector3(0.3, 0.92, 0.35), Vector3(0.34, 0.42, 0.36), BLACK)
			it.light(Vector3(0.42, 1.22, 0.54), Vector3(0.03, 0.03, 0.01), Color("ff5a3a"), 1.0)
			for i in 3:
				it.round_look(Vector3(-0.3 - i * 0.14, 0.92, f.some(0.3, 0.6)), 0.09, 0.1, f.pick([RED, INK, WHITE]))


## Nobody knows where it gets its power from.
static func _vending_machine(f: Furnisher, side: int, along: float) -> void:
	var it := f.against(side, along)
	it.solid(Vector3(0.0, 0.0, 0.5), Vector3(1.0, 2.0, 0.96), Color("5d2023"))
	it.front(Vector3(-0.12, 1.15, 0.987), Vector2(0.66, 1.3), Color("cfe6ff"), 0.42)
	for row in 5:
		it.look(Vector3(-0.12, 0.6 + row * 0.26, 0.985), Vector3(0.66, 0.02, 0.02), BLACK)
		for i in 4:
			if f.luck(0.75):
				it.look(Vector3(-0.36 + i * 0.16, 0.62 + row * 0.26, 0.99), Vector3(0.09, 0.15, 0.02), f.pick([RED, INK, GREEN, Color("a07a2c")]))
	it.look(Vector3(0.36, 1.0, 0.985), Vector3(0.16, 0.4, 0.02), BLACK)
	it.light(Vector3(0.36, 1.32, 0.995), Vector3(0.1, 0.03, 0.01), Color("ff5a3a"), 1.0)
	it.look(Vector3(-0.12, 0.2, 0.985), Vector3(0.6, 0.18, 0.02), BLACK)


# --- Archive --------------------------------------------------------------


## Nobody has pulled out all the others.
static func _archive(f: Furnisher) -> void:
	for x: float in [-3.0, 0.0, 3.0]:
		var it := f.thing(x, 0.0)
		it.solid(Vector3.ZERO, Vector3(1.0, 2.0, 4.0), GREEN).with_pattern(Pattern.GRID, GREEN.darkened(0.55)).with_trim()
		for side: float in [-1.0, 1.0]:
			for i in 12:
				it.look(Vector3(side * 0.51, 0.36 + (i % 4) * 0.5, -1.25 + (i / 4) * 1.25), Vector3(0.03, 0.03, 0.14), STEEL)
			for i in f.chance.randi_range(1, 3):
				_pulled_drawer(it, side, f.chance.randi() % 4 * 0.5, -1.75 + f.chance.randi() % 8 * 0.5, f.some(0.2, 0.42))
			it.that_changes(Vector3(side * 0.5, 0.0, 0.0))
			if f.has_changed():
				for i in 16:
					_pulled_drawer(it, side, i / 4 * 0.5, -1.75 + (i % 4 * 2 + i / 4 % 2) * 0.5, f.wild(0.24, 0.46))
		for i in f.chance.randi_range(1, 3):
			it.look(Vector3(0.0, 2.0, f.some(-1.6, 1.6)), Vector3(0.42, 0.3, 0.55), Furnisher.CARDBOARD, 0.0, f.some(-0.4, 0.4))
	for side in 4:
		var box := f.against(side, f.pick([-4.0, 4.0]))
		box.solid(Vector3(0.0, 0.0, 0.5), Vector3(0.9, 0.4, 0.7), Furnisher.CARDBOARD)
		box.look(Vector3(0.05, 0.4, 0.5), Vector3(0.8, 0.36, 0.62), Furnisher.CARDBOARD.darkened(0.15), 0.0, f.some(-0.3, 0.3))
	f.papers(34, Vector2(-5.0, -4.5), Vector2(5.0, 4.5))


static func _pulled_drawer(it: Thing, side: float, high: float, along: float, far: float) -> void:
	it.look(Vector3(side * (0.5 + far * 0.5), high + 0.05, along), Vector3(far, 0.36, 0.42), GREEN.lightened(0.06))
	it.top(Vector3(side * (0.5 + far * 0.5), high + 0.42, along), Vector2(far - 0.06, 0.36), PAPER)


# --- Servers --------------------------------------------------------------


static func _servers(f: Furnisher) -> void:
	for x: float in [-3.0, 0.0, 3.0]:
		for z: float in [-2.0, 2.0]:
			var it := f.thing(x, z)
			it.solid(Vector3.ZERO, Vector3(1.0, 2.2, 3.0), Color("24272d")).with_pattern(Pattern.GRID, BLACK).with_trim()
			for side: float in [-1.0, 1.0]:
				for i in 9:
					var at := Vector3(side * 0.507, 0.25 + i * 0.21, f.some(-1.4, 1.4))
					var wide := f.some(0.03, 0.12)
					var light: Color = f.pick(LIGHTS)
					it.front(at, Vector2(wide, 0.025), ALARM if f.has_changed() else light, 1.0, side * PI * 0.5)
				it.that_changes(Vector3(side * 0.5, 1.0, 0.0))
			it.rod(Vector3(0.0, 2.2, 0.9), Vector3(0.0, 3.3, 0.9), 0.07, BLACK)
			it.rod(Vector3(0.2, 2.2, 0.7), Vector3(0.2, 3.3, 0.7), 0.05, INK)
	var trays := f.loose(Vector3.ZERO, 0.0)
	for x: float in [-3.0, 0.0, 3.0]:
		trays.look(Vector3(x, 3.3, 0.0), Vector3(0.6, 0.08, 12.9), IRON)
	_watch_it_breathe(f)


## One screen shows a line that goes up and down, much too slowly for anybody who sleeps. It is not
## always that slow.
static func _watch_it_breathe(f: Furnisher) -> void:
	var breaths := 7.0 if f.has_changed() else 2.0
	var it := f.against(2, 3.5)
	it.solid(Vector3(0.0, 0.0, 0.5), Vector3(1.0, 0.9, 0.8), IRON)
	it.look(Vector3(0.0, 0.9, 0.4), Vector3(0.9, 0.62, 0.08), BLACK)
	it.front(Vector3(0.0, 1.21, 0.444), Vector2(0.82, 0.54), Color("0d1f1a"), 0.5)
	var line := PackedVector2Array()
	for i in 24:
		for x: float in [i / 24.0, (i + 1) / 24.0]:
			line.append(Vector2(x * 0.78 - 0.39, 0.17 * pow(absf(sin(x * PI * breaths)), 3.0) - 0.08))
	it.that_changes(Vector3(0.0, 1.2, 0.448))
	it.draw(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 0.448)), line, 0.014, ALARM if f.has_changed() else LIGHTS[0], 1.0)


# --- Toilets --------------------------------------------------------------


static func _toilets(f: Furnisher) -> void:
	var shut := f.chance.randi() % 3
	for i in 4:
		var it := f.against(0, -5.0 + i * 2.0)
		it.solid(Vector3(0.0, 0.16, 0.75), Vector3(0.08, 1.9, 1.5), GREEN)
		it.look(Vector3(0.0, 0.0, 1.4), Vector3(0.06, 0.16, 0.06), STEEL)
	for i in 3:
		var it := f.against(0, -4.0 + i * 2.0)
		it.look(Vector3(0.0, 0.0, 0.62), Vector3(0.36, 0.4, 0.5), WHITE.lightened(0.15))
		it.look(Vector3(0.0, 0.38, 0.6), Vector3(0.44, 0.05, 0.56), WHITE)
		it.look(Vector3(0.0, 0.4, 0.16), Vector3(0.46, 0.4, 0.2), WHITE.lightened(0.15))
		if i == shut:
			it.solid(Vector3(0.0, 0.26, 1.5), Vector3(1.9, 1.75, 0.07), GREEN.lightened(0.08))
			# Somebody stands behind it, for as long as somebody else looks.
			it.that_changes(Vector3(0.0, 0.0, 1.3))
			for x: float in [] if f.has_changed() else [-0.14, 0.14]:
				it.look(Vector3(x, 0.0, 1.22), Vector3(0.12, 0.1, 0.3), BLACK)
				it.look(Vector3(x, 0.08, 1.3), Vector3(0.11, 0.5, 0.12), Color("2b2622"))
		else:
			it.look(Vector3(-0.92 + 0.42, 0.26, 1.5 + 0.7), Vector3(0.06, 1.75, 1.7), GREEN.lightened(0.08), 0.0, f.some(0.3, 0.7))
	var sinks := f.against(2, 0.0)
	sinks.solid(Vector3(0.0, 0.7, 0.45), Vector3(4.6, 0.16, 0.9), WHITE).with_trim()
	for x: float in [-1.5, 0.0, 1.5]:
		sinks.top(Vector3(x, 0.864, 0.5), Vector2(0.62, 0.42), Color("3d4343"))
		sinks.rod(Vector3(x, 0.86, 0.12), Vector3(x, 1.06, 0.12), 0.04, STEEL)
		sinks.rod(Vector3(x, 1.05, 0.12), Vector3(x, 1.03, 0.32), 0.04, STEEL)
		sinks.rod(Vector3(x, 0.0, 0.3), Vector3(x, 0.7, 0.3), 0.08, STEEL)
	var mirror := f.against(2, 0.0, 4.6)
	mirror.look(Vector3(0.0, 1.25, 0.02), Vector3(4.5, 1.15, 0.04), Color("48565c"))
	f.words(mirror, "STAY\nAWAKE", Transform3D(Basis.IDENTITY, Vector3(0.7, 1.45, 0.048)), 0.3, Color("7d2a20"), "IT IS\nAWAKE")
	for side in 2:
		_somebody_plain(f, side * 2 + 1)


## As on any door like this.
static func _somebody_plain(f: Furnisher, side: int) -> void:
	var it := f.against(side, 0.0, 1.4)
	it.look(Vector3(0.0, 1.0, 0.015), Vector3(1.0, 1.5, 0.03), INK)
	it.look(Vector3(0.0, 2.1, 0.03), Vector3(0.2, 0.2, 0.02), WHITE)
	it.look(Vector3(0.0, 1.55, 0.03), Vector3(0.34, 0.5, 0.02), WHITE)
	for x: float in [-1.0, 1.0]:
		it.look(Vector3(x * 0.24, 1.6, 0.03), Vector3(0.09, 0.45, 0.02), WHITE)
		it.look(Vector3(x * 0.095, 1.1, 0.03), Vector3(0.14, 0.48, 0.02), WHITE)


# --- Director -------------------------------------------------------------


static func _director(f: Furnisher) -> void:
	var carpet := f.loose(Vector3.ZERO, 0.0)
	carpet.top(Vector3(0.0, 0.004, 0.0), Vector2(6.4, 5.4), Color("5a4a38"))
	carpet.top(Vector3(0.0, 0.006, 0.0), Vector2(5.8, 4.8), Color("4e2b2b"))
	var desk := f.thing(0.0, -1.0)
	desk.solid(Vector3.ZERO, Vector3(3.0, 0.8, 1.0), DARK_WOOD)
	desk.solid(Vector3(0.0, 0.8, 0.0), Vector3(3.2, 0.08, 1.1), WOOD).with_trim()
	desk.look(Vector3(0.0, 0.12, 0.5), Vector3(2.4, 0.56, 0.04), WOOD.darkened(0.15))
	desk.round_look(Vector3(-1.1, 0.88, 0.0), 0.2, 0.03, IRON)
	desk.rod(Vector3(-1.1, 0.9, 0.0), Vector3(-1.1, 1.2, 0.0), 0.03, IRON)
	desk.light(Vector3(-1.1, 1.18, 0.0), Vector3(0.42, 0.1, 0.16), Color("4dbb7a"), 0.7)
	desk.look(Vector3(1.0, 0.88, 0.1), Vector3(0.26, 0.1, 0.2), BLACK)
	desk.top(Vector3(0.1, 0.883, -0.15), Vector2(0.42, 0.3), PAPER)
	f.omen(desk, Sheet.on_ground(Vector3(0.1, 0.885, -0.15)), 0.12, 0.012, INK)
	# The big one behind it has turned to the wall.
	var turn := f.some(-0.3, 0.3)
	var chair := f.loose(Vector3(0.2, 0.0, -2.4), f.yaw_at(Vector3(0.2, 0.0, -2.4), turn)).that_changes()
	chair.look(Vector3(0.0, 0.45, 0.0), Vector3(0.62, 0.12, 0.6), RED)
	chair.look(Vector3(0.0, 0.55, 0.3), Vector3(0.62, 0.95, 0.12), RED)
	for x: float in [-0.32, 0.32]:
		chair.look(Vector3(x, 0.55, 0.0), Vector3(0.08, 0.22, 0.5), BLACK)
	chair.round_look(Vector3.ZERO, 0.08, 0.45, IRON)
	chair.round_look(Vector3.ZERO, 0.6, 0.05, IRON)
	for i in 3:
		_bookcase(f, 0, -3.5 + i * 3.0)
	var sofa := f.thing(3.5, 3.0, 1)
	sofa.solid(Vector3.ZERO, Vector3(3.0, 0.45, 1.0), RED.darkened(0.2)).with_trim()
	sofa.solid(Vector3(0.0, 0.45, -0.38), Vector3(3.0, 0.5, 0.24), RED.darkened(0.2))
	for x: float in [-1.4, 1.4]:
		sofa.look(Vector3(x, 0.45, 0.1), Vector3(0.2, 0.2, 0.8), RED.darkened(0.3))
	_picture(f, 1, 0.0, true)
	_picture(f, 3, 0.0, false)


## Rows of books, with a gap here and there.
static func _bookcase(f: Furnisher, side: int, along: float) -> void:
	var it := f.against(side, along)
	it.solid(Vector3(0.0, 0.0, 0.3), Vector3(2.0, 2.8, 0.6), DARK_WOOD.darkened(0.3))
	for x: float in [-0.98, 0.98]:
		it.look(Vector3(x, 0.0, 0.36), Vector3(0.07, 2.84, 0.62), WOOD)
	for row in 6:
		it.look(Vector3(0.0, row * 0.55, 0.36), Vector3(1.96, 0.05, 0.62), WOOD)
	for row in 5:
		var x := -0.92
		while x < 0.7:
			var wide := f.some(0.12, 0.34)
			if f.luck(0.85):
				it.look(Vector3(x + wide * 0.5, 0.05 + row * 0.55, 0.6), Vector3(wide - 0.015, f.some(0.3, 0.44), 0.1), f.pick([RED, INK, GREEN, WOOD, PAPER]).darkened(f.some(0.1, 0.5)))
			x += wide


## Somebody has painted something on them, and it is always the same.
static func _picture(f: Furnisher, side: int, along: float, hangs_straight: bool) -> void:
	var it := f.against(side, along, 1.8)
	it.look(Vector3(0.0, 1.4, 0.03), Vector3(1.6, 1.2, 0.06), WOOD, 0.0 if hangs_straight else 0.12)
	var on := Transform3D(Basis(Vector3.BACK, 0.0 if hangs_straight else 0.12), Vector3(0.0, 1.4, 0.064)).translated_local(Vector3(0.0, 0.6, 0.0))
	it.draw(on, [Vector2(-0.7, 0.0), Vector2(0.7, 0.0)], 1.0, Color("1c1f27"))
	f.omen(it, on.translated_local(Vector3.BACK * 0.003), 0.4, 0.025, CHALK)


# --- Quiet room -----------------------------------------------------------


## They have pushed everything aside to sleep here together, around what they had dreamt of.
static func _quiet_room(f: Furnisher) -> void:
	var middle := f.loose(Vector3(0.0, 0.0, 0.0), 0.0)
	f.omen(middle, Sheet.on_ground(Vector3.UP * 0.003), 1.15, 0.06, CHALK, 0.02)
	for i in 5:
		f.candle(middle, Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 5.0 + 0.3) * 1.35)
	for i in 9:
		var yaw := i * TAU / 9.0
		var way := Vector3.BACK.rotated(Vector3.UP, yaw)
		f.mattress(way * 2.75, yaw + f.some(-0.07, 0.07), f.pick([RED, INK, GREEN]))
		f.shoes(f.loose(way * f.some(3.95, 4.1) + way.cross(Vector3.UP) * 0.3, 0.0), Vector3.ZERO, yaw, BLACK)
	for side in 4:
		for along: float in [-4.5, 4.5]:
			var it := f.against(side, along)
			it.solid(Vector3(0.0, 0.0, 0.5), Vector3(2.0, 0.86, 1.0), f.theme.things[0]).with_trim()
			if f.luck(0.5):
				it.look(Vector3(0.0, 1.62, 0.5), Vector3(1.9, 0.08, 0.95), WOOD, 0.0, f.some(-0.1, 0.1))
				for x: float in [-0.85, 0.85]:
					it.look(Vector3(x, 0.86, 0.5), Vector3(0.07, 0.8, 0.8), STEEL)
	var said := f.against(0, 0.0, 3.2)
	f.words(said, "WE ALL HAD\nTHE SAME\nDREAM", Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 0.007)), 0.34, Color("7d2a20"), "NOW YOU\nHAVE IT\nTOO")
