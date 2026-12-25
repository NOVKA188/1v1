extends "res://tests/fight_case.gd"
## Painting: how the paint lies on a model, what the tools do, where it shows, and how it
## gets into a file and to friends.

const PretendNet := preload("res://tests/pretend_net.gd")
const FILE := "user://paint_tests.cfg"
const RED := Color("e8604c")
const BLUE := Color("2340a0")
const FAR := 10.0

var _settings: Variant
var _game: Variant
var _player: Variant


func prepare() -> void:
	_settings = tree.root.get_node("Settings")


# --- The sheet ------------------------------------------------------------


func test_no_two_places_of_a_model_share_their_paint() -> void:
	for file in _files():
		var sheet := PaintSheet.of(file)
		var taken := {}
		var twice := 0
		var whole := Rect2i(Vector2i.ZERO, sheet.size)
		for part in sheet.parts:
			for side in PaintSheet.SIDES:
				var area := part.area(side)
				_check(whole.encloses(area), "%s, %s lies on the sheet" % [file.get_file(), part.title])
				for y in range(area.position.y, area.end.y):
					for x in range(area.position.x, area.end.x):
						twice += int(taken.has(y * sheet.size.x + x))
						taken[y * sheet.size.x + x] = true
		_check(twice == 0, "%s: %d of %d texels are there twice" % [file.get_file(), twice, taken.size()])
		_check(sheet.size.x <= Painting.LARGEST and sheet.size.y <= Painting.LARGEST, "and it is not too large")
		_check(sheet.texel < (0.009 if file == Paintwork.FIGURE else 0.003), "a texel is %.1f mm wide" % (sheet.texel * 1000.0))


## The figure that you paint on stands, and the one in the match runs. A blade is larger in
## its hand, and a sword may be in its sheath.
func test_the_sheet_does_not_depend_on_where_the_parts_are() -> void:
	for file in _files():
		var model := _on_the_table(file)
		var all := PaintSheet.of(file)
		var sheet := all.for_model(model)
		_check(sheet.plan == all.plan and sheet.size == all.size, "%s: it is the same" % file.get_file())
		_check(sheet.parts.size() == all.parts.size(), "and none of its %d parts is missing" % all.parts.size())
		for part in sheet.parts:
			if [part.corner, part.count] != all.plan[part.title]:
				_check(false, "%s lies somewhere else" % part.title)
		model.free()


# --- The tools ------------------------------------------------------------


func test_a_dab_paints_a_round_spot_on_the_near_side() -> void:
	var painter := _painter(Paintwork.FIGURE)
	var hit := painter.meet(Vector3(0, 1.1, -FAR), Vector3.BACK)
	_check(hit and hit.normal.z < -0.9, "a line from the front meets the chest")
	painter.dab(hit.point, hit.normal, 0.05, RED)
	var spots := _spots(painter)
	_between(spots.size() * painter.sheet.texel ** 2, 0.006, 0.0095, "square metres of paint")
	_check(spots.all(func(spot: Vector3) -> bool: return spot.distance_to(hit.point) <= 0.05), "all of it where the brush was")
	_check(painter.color_at(hit) == RED, "in its colour")
	var back := painter.meet(Vector3(0, 1.1, FAR), Vector3.FORWARD)
	_check(back and painter.color_at(back) == null, "and nothing on the back")


func test_a_blade_can_look_different_on_both_sides() -> void:
	var file: String = _guns[KATANA].model.resource_path
	var painter := _painter(file)
	var middle := painter.sheet.extent().get_center()
	var hits: Array[Dictionary] = []
	for way: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		# Somewhere along it, a line across it meets the blade.
		for i in 200:
			var from := middle - way * FAR
			from.x = lerpf(painter.sheet.extent().position.x, painter.sheet.extent().end.x, (i + 0.5) / 200.0)
			var hit := painter.meet(from, way)
			if hit and absf(hit.normal.z) > 0.9:
				hits.append(hit)
				break
	_check(hits.size() == 2, "it has two sides")
	painter.dab(hits[0].point, hits[0].normal, 0.02, RED)
	_check(painter.color_at(hits[0]) == RED and painter.color_at(hits[1]) == null, "one of them is painted now")


func test_filling_goes_as_far_as_a_colour_goes() -> void:
	var painter := _painter(Paintwork.FIGURE)
	var chest := painter.meet(Vector3(0, 1.1, -FAR), Vector3.BACK)
	# A closed ring.
	for i in 100:
		var out := Vector3(cos(i * TAU / 100.0), sin(i * TAU / 100.0), 0.0) * 0.08
		var hit := painter.meet(Vector3(0, 1.1, -FAR) + out, Vector3.BACK)
		painter.dab(hit.point, hit.normal, 0.012, BLUE)
	painter.fill(chest, RED)
	var red := _spots(painter, RED)
	_between(red.size() * painter.sheet.texel ** 2, 0.011, 0.02, "square metres within the ring")
	_check(red.all(func(spot: Vector3) -> bool: return spot.distance_to(chest.point) < 0.09), "and none outside")
	painter.fill(painter.meet(Vector3(0, 1.3, -FAR), Vector3.BACK), BLUE)
	var back := painter.meet(Vector3(0, 1.1, FAR), Vector3.FORWARD)
	_check(painter.color_at(back) == BLUE, "from outside it goes all around the chest")
	var head := painter.meet(Vector3(0, 1.68, -FAR), Vector3.BACK)
	_check(head and painter.color_at(head) == null, "but not to the head")


## Wherever you look at it from.
func test_filling_leaves_no_holes() -> void:
	var rng := RandomNumberGenerator.new()
	for file in _files():
		rng.seed = 12
		var painter := _painter(file)
		var middle := painter.sheet.extent().get_center()
		var size := painter.sheet.extent().size
		var looked := 0
		var bare := 0
		while looked < 400:
			var way := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
			var hit := painter.meet(middle + size * (Vector3(rng.randf(), rng.randf(), rng.randf()) - Vector3.ONE * 0.5) - way * FAR, way)
			if hit.is_empty():
				continue
			looked += 1
			if painter.color_at(hit) == null:
				bare += 1
				painter.fill(hit, RED)
		_check(bare < 40, "%s: %d fills until all of it was red" % [file.get_file(), bare])


## You should see it with the next picture.
func test_filling_does_not_keep_you_waiting() -> void:
	for file in _files():
		var painter := _painter(file)
		painter.sheet.know_ways()
		var slowest := 0.0
		for part in painter.sheet.parts:
			var hit := _on_the_outside(painter, part)
			if hit.is_empty():
				continue
			# Whatever else the computer does in the meantime does not count.
			var took := INF
			for i in 5:
				painter.painting.texels.fill(0)
				var start := Time.get_ticks_usec()
				painter.fill(hit, RED)
				took = minf(took, (Time.get_ticks_usec() - start) / 1000.0)
			slowest = maxf(slowest, took)
		_check(slowest < 40.0, "%s: %.0f ms for its largest part" % [file.get_file(), slowest])


func test_both_sides_can_be_painted_at_once() -> void:
	var painter := _painter(Paintwork.FIGURE)
	painter.is_mirrored = true
	var arm := painter.meet(Vector3(-FAR, 1.1, 0), Vector3.RIGHT)
	painter.dab(arm.point, arm.normal, 0.03, RED)
	var other := painter.meet(Vector3(FAR, 1.1, 0), Vector3.LEFT)
	_check(painter.color_at(arm) == RED and painter.color_at(other) == RED, "a spot on both arms")
	painter.fill(arm, BLUE)
	_check(painter.color_at(arm) == BLUE and painter.color_at(other) == BLUE, "filled together, too")


## Whichever way it lies on the table.
func test_the_two_sides_of_a_weapon_are_its_flat_ones() -> void:
	for gun in _guns:
		var model := _on_the_table(gun.model.resource_path)
		var painter := Painter.new(PaintSheet.of(gun.model.resource_path).for_model(model), Painting.new(PaintSheet.of(gun.model.resource_path)))
		painter.mirror = model.mirror()
		painter.is_mirrored = true
		var tried := 0
		var both := 0
		for part in painter.sheet.parts:
			var from := part.place * part.box.get_center() + painter.mirror.normal * FAR
			var hit := painter.meet(from, -painter.mirror.normal)
			if hit.is_empty() or hit.normal.dot(painter.mirror.normal) < 0.7:
				continue
			painter.painting.texels.fill(0)
			painter.dab(hit.point, hit.normal, 0.01, RED)
			var other := painter.meet(painter.mirror.project(from) * 2.0 - from, painter.mirror.normal)
			tried += 1
			both += int(other and painter.color_at(other) == RED)
		# Some have a sight or a handle on one side only.
		_check(tried > 0 and both >= tried * 0.6, "%s: the other side as well for %d of %d spots" % [gun.title, both, tried])
		model.free()


func test_everything_can_be_taken_back_and_done_again() -> void:
	var painter := _painter(Paintwork.FIGURE)
	var hit := painter.meet(Vector3(0, 1.1, -FAR), Vector3.BACK)
	var looks: Array[PackedByteArray] = [painter.painting.texels.duplicate()]
	for color: Color in [RED, BLUE]:
		painter.begin()
		painter.dab(hit.point, hit.normal, 0.05 if color == RED else 0.02, color)
		_check(not painter.can_undo(), "not in the middle of a stroke")
		painter.finish()
		looks.append(painter.painting.texels.duplicate())
	painter.undo()
	_check(painter.painting.texels == looks[1], "the last stroke is gone")
	painter.undo()
	_check(painter.painting.texels == looks[0] and not painter.can_undo(), "and the first one")
	painter.redo()
	painter.redo()
	_check(painter.painting.texels == looks[2] and not painter.can_redo(), "both are back")
	painter.undo()
	painter.begin()
	painter.finish()
	_check(painter.can_redo(), "what changes nothing is no step")
	painter.begin()
	painter.fill_all(RED)
	painter.finish()
	_check(not painter.can_redo(), "something new is the end of what you took back")


func test_the_eraser_brings_the_plain_colour_back() -> void:
	var painter := _painter(Paintwork.FIGURE)
	painter.fill_all(RED)
	var hit := painter.meet(Vector3(0, 1.1, -FAR), Vector3.BACK)
	painter.dab(hit.point, hit.normal, 0.05, null)
	_check(painter.color_at(hit) == null, "there")
	painter.fill_all(null)
	_check(painter.painting.is_blank(), "or everywhere")


func test_more_colours_than_fit_become_the_closest_ones() -> void:
	var painting := Painting.new(PaintSheet.of(Paintwork.FIGURE))
	for i in 300:
		painting.number_of(Color.from_hsv(i / 300.0, 1.0, 1.0))
	_check(painting.colors.size() == Painting.MOST_COLORS, "there are %d" % painting.colors.size())
	var close: Color = painting.color_of(painting.number_of(Color("fe0101")))
	_check(close.r > 0.95 and close.g < 0.1 and close.b < 0.1, "a red one stays a red one")


func test_paint_stays_in_its_place_when_a_model_changes() -> void:
	var painter := _painter(Paintwork.FIGURE)
	var hit := painter.meet(Vector3(0, 1.1, -FAR), Vector3.BACK)
	painter.dab(hit.point, hit.normal, 0.05, RED)
	# In the version before this one, every part had three quarters of the texels and lay
	# somewhere else.
	var now := painter.sheet
	var old := Painting.new()
	old.size = Vector2i(Painting.LARGEST, Painting.LARGEST)
	old.texels.resize(old.size.x * old.size.y)
	old.number_of(RED)
	var at := Vector2i.ZERO
	for part in now.parts:
		var spot := PaintSheet.Spot.new()
		spot.count = Vector3i(Vector3(part.count) * 0.75).max(Vector3i.ONE)
		if at.x + spot.size().x > old.size.x:
			at = Vector2i(0, at.y + 300)
		spot.corner = at
		at.x += spot.size().x
		old.plan[part.title] = [spot.corner, spot.count]
		for side in PaintSheet.SIDES:
			var here := part.area(side)
			var there := spot.area(side)
			for y in there.size.y:
				for x in there.size.x:
					var from := here.position + Vector2i((Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(there.size) * Vector2(here.size))
					old.texels[(there.position.y + y) * old.size.x + there.position.x + x] = painter.painting.texels[from.y * now.size.x + from.x]
	old.fit(now)
	var moved := Painter.new(now, old)
	var spots := _spots(moved)
	var before := _spots(painter).size()
	_between(spots.size(), before * 0.8, before * 1.2, "texels with paint")
	_check(spots.all(func(spot: Vector3) -> bool: return spot.distance_to(hit.point) < 0.07), "all of them on the same spot")
	_check(moved.color_at(hit) == RED, "in the same colour")


# --- Files and friends ----------------------------------------------------


func test_a_paintwork_goes_through_bytes() -> void:
	var paintwork := _painted([Paintwork.FIGURE, _guns[RIFLE].model.resource_path, _guns[KATANA].model.resource_path])
	paintwork.painting_for(_guns[RAIL].model.resource_path)
	var again := Paintwork.from_bytes(paintwork.to_bytes())
	_check(again.to_values() == paintwork.to_values(), "nothing is lost")
	_check(again.paintings.size() == 3, "and what nobody painted stays out")
	_check(Paintwork.new().to_bytes().is_empty() and Paintwork.from_bytes(PackedByteArray()).is_blank(), "a blank one is nothing at all")

	var most := paintwork.to_bytes().size() - 1
	var less := Paintwork.from_bytes(paintwork.to_bytes(most))
	_check(less.paintings.size() == 2 and less.paintings.has(Paintwork.FIGURE), "too much of it goes without a weapon")


func test_broken_paint_does_no_harm() -> void:
	var paintwork := _painted([Paintwork.FIGURE])
	var whole := paintwork.to_bytes()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 200:
		var bytes := whole.duplicate()
		if i % 4 == 0:
			bytes.resize(rng.randi_range(0, whole.size() - 1))
		else:
			for j in rng.randi_range(1, 4):
				bytes[rng.randi_range(0, bytes.size() - 1)] = rng.randi_range(0, 255)
		var read := Paintwork.from_bytes(bytes)
		if read:
			for file in read.paintings:
				read.paintings[file].fit(PaintSheet.of(Paintwork.FIGURE))

	var good: Array = paintwork.to_values()[Paintwork.FIGURE]
	for bad: Array in [
		[0, "ff"], [1, Vector2i(0, 5)], [1, Vector2i(5000, 5000)], [1, Vector2i(10, 10)], [2, []], [3, PackedByteArray([1])],
	]:
		var values := good.duplicate()
		values[bad[0]] = bad[1]
		var rifle: String = _guns[RIFLE].model.resource_path
		var read := Paintwork.from_values({Paintwork.FIGURE: values, rifle: good})
		_check(read.paintings.keys() == [rifle], "%s does not go through, and the other one does" % [bad])
	_check(Paintwork.from_values({5: good}).paintings.is_empty(), "nor does paint for a number")
	# Paint for parts that lie outside of the sheet, or are none.
	for plan: Dictionary in [{}, {"Head": 5}, {"Head": [Vector2i(-5, 0), Vector3i.ONE]}, {"Head": [Vector2i(9999, 0), Vector3i(9, 9, 9)]}]:
		var painting := Painting.from_values([good[0], good[1], plan, good[3]])
		painting.fit(PaintSheet.of(Paintwork.FIGURE))
		_check(painting.is_blank(), "a plan like %s has no paint to give" % plan)


func test_what_you_painted_is_there_after_a_restart() -> void:
	var before: Variant = _start()
	before.paintwork = _painted([Paintwork.FIGURE])
	before._watch_paint()
	before.paintwork.changed.emit()
	before.save()
	var after: Variant = _start()
	_check(after.paintwork.to_values() == before.paintwork.to_values(), "all of it")
	before.free()
	after.free()
	for file: String in [FILE, FILE.get_basename() + ".paint"]:
		DirAccess.remove_absolute(file)


## The other game of the two, at the far end of a pretend line.
func test_paint_arrives_in_pieces_and_nothing_waits_for_it() -> void:
	var paint := _painted(_files(), 6).to_bytes()
	var late := {}
	for with_paint: bool in [false, true]:
		var net := PretendNet.new()
		net.random.seed = 4
		net.delay = 0.04
		net.jitter = 0.01
		net.loss = 0.02
		var links: Array[Link] = []
		for i in 2:
			var wire: Wire = net.pc("203.0.113.%d" % (i + 1))
			wire.open(true)
			links.append(Link.new(wire, "203.0.113.%d:%d" % [2 - i, Wire.PORT], 7))
		var there := PaintPost.new()
		var here := PaintPost.new()
		var arrived: Array = []
		there.arrived.connect(func(seat: int, all: PackedByteArray) -> void: arrived.append([seat, all]))
		var waited: Array[float] = []
		var time := [0.0]
		links[1].heard.connect(func(message: Array) -> void:
			if message[0] == 1:
				waited.append(time[0] - message[1])
			else:
				there.take(message[1], message[2], message[3], message[4]))
		if with_paint:
			here.post(3, paint)
		var took := 0.0
		for tick in 60 * 120:
			time[0] = tick * TICK
			net.step(TICK)
			for i in 2:
				links[i].step(TICK)
				var packet: Wire.Packet = links[i]._wire.receive()
				while packet:
					links[i].hear(packet)
					packet = links[i]._wire.receive()
			# As much as somebody says who fires all the time.
			if tick % 12 == 0:
				links[0].tell([1, time[0], 0, 0, Vector3.ZERO, Vector3.ZERO, false, 0.0])
			if tick % 2 == 0:
				var piece := here.next(500 - links[0].waiting())
				if piece:
					links[0].tell([2] + piece)
				links[0].send(PackedByteArray([1]))
				links[1].send(PackedByteArray([1]))
			if arrived.is_empty():
				took = time[0]
		waited.sort()
		late[with_paint] = waited
		if with_paint:
			_check(arrived.size() == 1 and arrived[0][0] == 3 and arrived[0][1] == paint, "all of it arrived, once")
			_check(took < 30.0, "%d bytes took %.1f s, with a ping of 80 ms" % [paint.size(), took])
	var more: float = late[true][-1] - late[false][-1]
	_check(more < 0.02, "the shot that waited longest took %.0f ms more" % (more * 1000.0))
	_check(late[true].size() == late[false].size(), "none got lost")


func test_new_paint_takes_the_place_of_what_is_on_its_way() -> void:
	var here := PaintPost.new()
	var there := PaintPost.new()
	var arrived: Array = []
	there.arrived.connect(func(seat: int, all: PackedByteArray) -> void: arrived.append([seat, all]))
	var paints: Array[PackedByteArray] = []
	for i in 3:
		var bytes := PackedByteArray()
		bytes.resize(1000)
		bytes.fill(i)
		paints.append(bytes)
	here.post(1, paints[0])
	here.post(2, paints[1])
	there.take.callv(here.next(500))
	here.post(1, paints[2])
	_send_all(here, there)
	_check(arrived == [[2, paints[1]], [1, paints[2]]], "only the new one arrived, and that of others")
	arrived.clear()
	here.post(1, PackedByteArray())
	_send_all(here, there)
	_check(arrived == [[1, PackedByteArray()]], "a blank one counts, too")
	arrived.clear()
	here.post(1, paints[0])
	there.take.callv(here.next(500))
	here.forget(1)
	_check(here.next(500).is_empty(), "nothing more comes of somebody who left")
	_check(here.next(-100).is_empty() and arrived.is_empty(), "nor from nobody")
	# Whatever others say.
	for piece: Array in [[1, 1000, 700, paints[0]], [1, 5, 0, paints[0]], [1, -1, 0, PackedByteArray()],
			[1, Paintwork.MOST_BYTES + 1, 0, paints[0]], [9, 2000, 1000, paints[0]]]:
		there.take.callv(piece)
	_check(arrived.is_empty(), "pieces that do not fit are no paint")


# --- Where it shows -------------------------------------------------------


func test_paint_stays_on_whatever_is_left_of_somebody() -> void:
	await _empty_floor()
	for gun: int in [RIFLE, KATANA]:
		var shooter := _fighter(Vector3.ZERO)
		var target := _fighter(Vector3(0, 0, -5))
		target.paintwork = _painted([Paintwork.FIGURE])
		await _wait(0.05)
		var before := stage.get_children()
		target.die(_hit(shooter, gun))
		await _wait(0.05)
		var new := stage.get_children().filter(func(node: Node) -> bool: return node not in before)
		var pieces: Array[Node] = []
		for node: Node in new:
			pieces.append_array(node.find_children("*", "MeshInstance3D", true, false))
		var painted := pieces.filter(func(piece: MeshInstance3D) -> bool: return _shows_paint(piece))
		_check(painted.size() >= 10, "%s: %d painted pieces" % [_guns[gun].title, painted.size()])
		await _wait(8.0)
		shooter.free()
		target.free()


func test_you_wear_your_paint_and_others_do_not() -> void:
	await _play()
	_player.paintwork = _painted([Paintwork.FIGURE, _guns[RIFLE].model.resource_path])
	_check(_is_painted(_player.get_node("Body")), "your figure")
	_check(_is_painted(_player.get_node("View/Camera/Gun")), "the weapon and the arm that you see")
	_check(not _is_painted(_game.rival().get_node("Body")), "but not the other one, with the same weapon")
	_player.paintwork = Paintwork.new()
	_check(not _is_painted(_player.get_node("Body")) and not _is_painted(_player.get_node("View/Camera/Gun")), "it can go again")
	_player.paintwork = _settings.paintwork


func test_you_can_paint_in_the_menu() -> void:
	await _play()
	_settings.paintwork.paintings.clear()
	var window := tree.root.size
	tree.root.size = Vector2i(1600, 900)
	var menu: Node = _game.get_node("Menu")
	var pages: TabContainer = menu.get_node("%Pages")
	var page: Control = pages.get_node("Paint")
	await _tap(KEY_ESCAPE)
	pages.current_tab = page.get_index()
	await _wait(0.1)
	_check(_settings.paintwork.is_blank(), "nothing is painted yet")
	var view: Control = page._view
	page._use(RED)
	view.width = 0.05
	var middle := view.size * 0.5
	_mouse(view, middle, MOUSE_BUTTON_LEFT, true)
	for i in 5:
		_drag(view, middle + Vector2(0, i * 8.0))
	_mouse(view, middle, MOUSE_BUTTON_LEFT, false)
	var figure: Painting = _settings.paintwork.paintings[Paintwork.FIGURE]
	var stroke := figure.texels.size() - figure.texels.count(0)
	_check(stroke > 100 and figure.colors == PackedColorArray([Color.from_rgba8(RED.r8, RED.g8, RED.b8)]), "a stroke of %d texels" % stroke)
	_check(_is_painted(_player.get_node("Body")), "you wear it at once")
	page._undo.pressed.emit()
	_check(figure.is_blank(), "undo takes it back")
	page._redo.pressed.emit()
	_check(not figure.is_blank(), "redo brings it back")

	page._work_on(_guns[RIFLE].model.resource_path)
	page._tools[2].button_pressed = true
	page._fill_all()
	_check(_settings.paintwork.paintings.size() == 2, "then a weapon")
	page._work_on(_guns[RAIL].model.resource_path)
	await _tap(KEY_ESCAPE)
	_check(_settings.paintwork.paintings.size() == 2, "one that you only looked at does not count")
	_settings.paintwork.paintings.clear()
	_settings.paintwork.changed.emit()
	tree.root.size = window


## Fill, undo and redo on each of them, the way you do it.
func test_every_model_shows_what_was_painted() -> void:
	await _play()
	_settings.paintwork.paintings.clear()
	var window := tree.root.size
	tree.root.size = Vector2i(1600, 900)
	var pages: TabContainer = _game.get_node("Menu").get_node("%Pages")
	var page: Control = pages.get_node("Paint")
	await _tap(KEY_ESCAPE)
	pages.current_tab = page.get_index()
	await _wait(0.1)
	var view: Control = page._view
	page._use(RED)
	view.tool = 1
	for file in _files():
		page._work_on(file)
		await _wait(0.02)
		var painting: Painting = _settings.paintwork.paintings[file]
		_mouse(view, Vector2.ONE, MOUSE_BUTTON_LEFT, true)
		_mouse(view, Vector2.ONE, MOUSE_BUTTON_LEFT, false)
		_check(page._undo.disabled, "%s: a click beside it is nothing to take back" % file.get_file())
		var spot := _spot_on_the_model(view)
		_mouse(view, spot, MOUSE_BUTTON_LEFT, true)
		_mouse(view, spot, MOUSE_BUTTON_LEFT, false)
		var filled := painting.texels.duplicate()
		_check(filled.count(1) > 50, "a click on it fills %d texels" % filled.count(1))
		_check(_shows_all_of(painting, view._model, file) and _shows_all_of(painting, _dressed(file), file), "you see it here and in the match")
		page._undo.pressed.emit()
		_check(painting.is_blank() and painting.texels.size() == filled.size(), "undo")
		_check(_shows_all_of(painting, view._model, file) and _shows_all_of(painting, _dressed(file), file), "you see that, too")
		page._redo.pressed.emit()
		_check(painting.texels == filled, "and redo")
		var saved := Paintwork.from_bytes(_settings.paintwork.to_bytes())
		_check(saved.paintings.has(file) and saved.paintings[file].texels == filled, "it can be saved")
	_settings.paintwork.paintings.clear()
	_settings.paintwork.changed.emit()
	await _tap(KEY_ESCAPE)
	tree.root.size = window


# --- Helpers --------------------------------------------------------------


## A model the way you see it on the page.
func _on_the_table(file: String) -> Node3D:
	var model: Node3D = load(file).instantiate()
	if file == Paintwork.FIGURE:
		model.set_script(null)
		load("res://scripts/player/player_body.gd").stand(model)
	stage.add_child(model)
	if file != Paintwork.FIGURE:
		model.spread_out()
	return model


## One that somebody has in the match, with your paint.
func _dressed(file: String) -> Node3D:
	var model: Node3D = load(file).instantiate()
	if file == Paintwork.FIGURE:
		model.set_script(null)
	stage.add_child(model)
	if file == Paintwork.FIGURE:
		_settings.paintwork.put_on_figure(model, model.get_node("Head").material_override)
	else:
		_settings.paintwork.put_on(model)
	model.queue_free()
	return model


## Whether the painting hangs on every part of a model, each with its own place, and has as
## many texels as its picture.
func _shows_all_of(painting: Painting, model: Node3D, file: String) -> bool:
	var picture := painting._picture_shown
	var fits := picture != null and painting.texels.size() == picture.get_width() * picture.get_height()
	return fits and PaintSheet.of(file).parts.all(func(part: PaintSheet.Part) -> bool:
		var instance: MeshInstance3D = model.get_node(part.title)
		return instance.material_override.get_shader_parameter(&"paint") == picture\
				and instance.get_instance_shader_parameter(&"paint_corner") == Vector2(part.corner))


## Where a click hits something that is no smaller than a few pixels.
func _spot_on_the_model(view: Control) -> Vector2:
	for i in 4000:
		var at := view.size * 0.5 + Vector2.from_angle(i * 0.37) * i * 0.05
		if view._under(at):
			return at
	return Vector2.ZERO


## Where a line from outside meets this part first. Empty if others hide it from all sides.
func _on_the_outside(painter: Painter, part: PaintSheet.Part) -> Dictionary:
	for side in PaintSheet.SIDES:
		var way := -part.facing(side)
		var hit := painter.meet(part.place * part.box.get_center() - way * FAR, way)
		if hit and painter.sheet.parts[hit.part] == part:
			return hit
	return {}


func _files() -> Array[String]:
	var files: Array[String] = [Paintwork.FIGURE]
	for gun in _guns:
		files.append(gun.model.resource_path)
	return files


func _painter(file: String) -> Painter:
	var sheet := PaintSheet.of(file)
	return Painter.new(sheet, Painting.new(sheet))


## Round spots by chance on each of these models, always the same ones.
func _painted(files: Array[String], spots := 3) -> Paintwork:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var paintwork := Paintwork.new()
	for file in files:
		var painter := Painter.new(PaintSheet.of(file), paintwork.painting_for(file))
		var box := painter.sheet.extent()
		var done := 0
		while done < spots:
			var way := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
			var at := box.position + box.size * Vector3(rng.randf(), rng.randf(), rng.randf())
			var hit := painter.meet(at - way * FAR, way)
			if hit:
				painter.dab(hit.point, hit.normal, box.size.length() * 0.03, Color.from_hsv(rng.randf(), 0.8, 0.9))
				done += 1
	return paintwork


## Where there is paint on a model, in any colour or in this one.
func _spots(painter: Painter, color: Variant = null) -> Array[Vector3]:
	var number := painter.painting.number_of(color) if color is Color else 0
	var spots: Array[Vector3] = []
	for part in painter.sheet.parts:
		for side in PaintSheet.SIDES:
			var area := part.area(side)
			var points := part.points(side)
			for i in points.size():
				var at := area.position + Vector2i(i % area.size.x, i / area.size.x)
				var here := painter.painting.texels[at.y * painter.sheet.size.x + at.x]
				if (here == number if number else here > 0) and points[i].is_finite():
					spots.append(points[i])
	return spots


func _send_all(from: PaintPost, to: PaintPost) -> void:
	var piece := from.next(500)
	while piece:
		to.take.callv(piece)
		piece = from.next(500)


func _start() -> Variant:
	var settings: Variant = _settings.get_script().new()
	settings.path = FILE
	stage.add_child(settings)
	return settings


func _hit(shooter: Fighter, gun: int) -> Hit:
	var hit := Hit.new()
	hit.shooter = shooter
	hit.gun = _guns[gun]
	hit.amount = 100.0
	hit.from = shooter.eyes()
	hit.push = Vector3.FORWARD * 5.0
	return hit


## The real game, on a map where nobody comes along.
func _play() -> void:
	if _game:
		return
	_settings.rules.opponent = MatchRules.Opponent.TARGET
	_settings.rules.map = MatchRules.Map.FIGURE_EIGHT
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_player = _game.get_node("Player")
	await _wait(0.3)


func _is_painted(model: Node) -> bool:
	return model.find_children("*", "MeshInstance3D", true, false).any(_shows_paint)


func _shows_paint(instance: MeshInstance3D) -> bool:
	var material := instance.material_override as ShaderMaterial
	return material != null and material.get_shader_parameter(&"is_painted") == true\
			and instance.get_instance_shader_parameter(&"paint_count") != null


func _tap(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await _physics_ticks(2)


func _mouse(view: Control, at: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = at
	event.pressed = pressed
	view._gui_input(event)


func _drag(view: Control, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	view._gui_input(event)
