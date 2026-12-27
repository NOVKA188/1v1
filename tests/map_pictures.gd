extends "res://tests/picture_check.gd"
## Looks at every map, and at everything in it that the graphics card draws in a way of its
## own:
##   godot --rendering-driver d3d12 -s tests/map_pictures.gd -- maps.jpg

## From above a start to the middle of the map.
const ABOVE := 11.0
## The camera next to something, seen from there.
const BESIDE := {"DeadlyPlace": Vector3(3.0, 5.0, 8.0), "ArenaGate": Vector3(1.0, 1.6, 4.0), "ArenaRail": Vector3(2.0, 2.0, 5.0)}
## Clouds without an end have a pillar in their middle, so they are seen from so many times as far.
const AROUND_A_PILLAR := 3.0
## At least so many different colours, and so many pixels that only show that one thing.
const COLOURS := 60
const PIXELS := 400

var _map: Node3D


func _initialize() -> void:
	await process_frame
	_open_view(75.0)
	for name: String in load("res://scripts/match/match.gd").MAPS.values():
		await _look_at(load(name + ".tscn"))
	await _look_at_each_quality()
	_close()


func _look_at(scene: PackedScene) -> void:
	if _map:
		_map.free()
	_map = scene.instantiate()
	# In there it also gets smooth edges.
	_view.add_child(_map)
	_look_from_above()
	_pictures.append(await _picture())
	var colours := _colours(_pictures[-1])
	_check(colours > COLOURS, "%s: %d colours" % [_map.name, colours])
	var seen := []
	for kind: String in BESIDE:
		for thing: Node3D in _map.find_children("*", kind, true, false):
			# One of each kind of deadly place, but only one gate and one rail.
			var sort: Variant = thing.kind if thing is DeadlyPlace else kind
			if sort not in seen:
				seen.append(sort)
				await _look_at_one(thing, kind)


func _look_at_one(thing: Node3D, kind: String) -> void:
	var at := thing.global_position
	var beside: Vector3 = BESIDE[kind]
	if thing is DeadlyPlace and thing.clouds_reach > 0.0:
		beside *= AROUND_A_PILLAR
	if thing is ArenaRail:
		at = thing.place(thing.length * 0.5)
	elif thing is ArenaGate:
		at += Vector3.UP * 1.6
	_camera.look_at_from_position(at + thing.global_basis * beside, at)
	var pixels := await _pixels_of(thing)
	_check(pixels > PIXELS, "%s in %s: %d pixels" % [kind, _map.name, pixels])
	if thing is DeadlyPlace and thing.kind == DeadlyPlace.Kind.SHARKS:
		await _look_at_a_shark(thing)


func _look_from_above() -> void:
	var start: Node3D = get_nodes_in_group(&"spawns")[0]
	_camera.look_at_from_position(start.global_position + Vector3.UP * ABOVE, Vector3.ZERO)


## Whatever you choose on the page Graphics, you have to see where you are.
func _look_at_each_quality() -> void:
	_look_from_above()
	var options: GameOptions = root.get_node("Settings").options
	for quality: GameOptions.Quality in GameOptions.QUALITIES:
		options.use(quality)
		await _look_with_options(GameOptions.Quality.find_key(quality))
	# A small picture with smooth edges is made bigger in another way.
	options.render_size = 65.0
	await _look_with_options("Fewer pixels")
	options.render_size = 100.0


func _look_with_options(title: String) -> void:
	root.get_node("Settings").changed.emit()
	_pictures.append(await _picture())
	var colours := _colours(_pictures[-1])
	_check(colours > COLOURS, "%s: %d colours" % [title, colours])


func _look_at_a_shark(pool: DeadlyPlace) -> void:
	var at := pool.global_position + Vector3(9.0, 0.0, 9.0)
	_camera.look_at_from_position(at + BESIDE["DeadlyPlace"], at)
	Shark.jump(pool, at)
	await create_timer(0.2).timeout
	var pixels := await _pixels_of(_map.find_children("*", "Shark", true, false)[0])
	_check(pixels > PIXELS, "Shark: %d pixels" % pixels)


## What is gone from the picture without it.
func _pixels_of(thing: Node3D) -> int:
	paused = true
	_pictures.append(await _picture())
	thing.hide()
	var without := await _picture()
	thing.show()
	paused = false
	return _difference(_pictures[-1], without)


static func _colours(picture: Image) -> int:
	var found := {}
	for y in SIZE.y:
		for x in SIZE.x:
			found[picture.get_pixel(x, y).to_rgba32() & 0xf0f0f000] = true
	return found.size()
