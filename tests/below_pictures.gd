extends "res://tests/picture_check.gd"
## Looks at the floors below in the light that everybody carries there, and at whatever comes out
## of the dark. Nobody can fight what they cannot see:
##   godot --rendering-driver d3d12 -s tests/below_pictures.gd -- below.jpg

const State := Monster.State
## They have to be seen this far away, in metres, and the Giant from the other side of the hall.
const AWAY := 6.0
const ACROSS := 15.0
## At least so many different colours in a room, and so many pixels that only show that one thing.
const COLOURS := 30
const PIXELS := 90

var _game: Variant
var _me: Variant
var _descent: Descent


func _initialize() -> void:
	await process_frame
	root.get_node("Settings").rules.mode = MatchRules.Mode.DESCENT
	_game = load("res://scenes/main.tscn").instantiate()
	root.add_child(_game)
	_open_view(75.0)
	await create_timer(1.0).timeout
	_game.get_node("Menu")._set_open(false)
	_me = _game.get_node("Player")
	_descent = _game.descent
	for number in range(1, FloorPlan.FLOORS + 1):
		await _arrive(number)
		await _stand(_first_room().middle + Vector3(4.5, 0.0, 5.0), 0.6)
		_pictures.append(await _picture())
		var colours := _colours(_pictures[-1])
		_check(colours > COLOURS, "%s: %d colours" % [_descent.plan.theme.title, colours])
	await _look_at_them()
	await _look_at_the_giant()
	_close()


## The one in front of the elevator is always empty, and hallways are, too.
func _first_room() -> RoomPlan:
	return _descent.plan.rooms.filter(func(room: RoomPlan) -> bool: return room.depth > 1 and not room.is_hallway())[0]


## Nobody who lives there gets in the way.
func _arrive(number: int) -> void:
	_descent.seed_number = 11
	_descent.go_down_to(number, 1)
	_descent.elevator.ride(0.05)
	while _descent.phase == Descent.Phase.RIDE:
		await physics_frame
	_descent.lair.set_physics_process(false)
	for one: Monster in _descent.lair.monsters.values():
		one.visible = one is Giant


func _stand(at: Vector3, yaw: float) -> void:
	_me.put_at(at)
	_me.yaw = yaw
	_me.pitch = -0.08
	await create_timer(0.4).timeout
	_camera.global_transform = Transform3D(Basis.looking_at(_me.look()), _me.eyes())


## In every quality, because the weakest graphics card draws the fewest lights.
func _look_at_them() -> void:
	var options: GameOptions = root.get_node("Settings").options
	var room := _descent.plan.entry().middle
	await _stand(room + Vector3.BACK * AWAY * 0.5, 0.0)
	for quality: GameOptions.Quality in [GameOptions.Quality.HIGH, GameOptions.Quality.LOW]:
		options.use(quality)
		root.get_node("Settings").changed.emit()
		var place := " in %s quality" % GameOptions.Quality.find_key(quality).to_lower()
		for kind in MonsterKind.GIANT:
			var one := _descent.lair.bring(1000 + kind, kind, room + Vector3.FORWARD * AWAY * 0.5)
			one.yaw = PI
			one.turn_to(State.HUNT)
			await _look_at(one, MonsterKind.NAMES[kind] + place)
			_descent.lair.monsters.erase(one.number)
			one.free()
		for what: FloorPlan.Supply in FloorPlan.Supply.values():
			var box := SupplyBox.new(what)
			_descent.built.add_child(box)
			box.global_position = room + Vector3.FORWARD * AWAY * 0.5
			await _look_at(box, "A box of " + FloorPlan.Supply.find_key(what).to_lower() + place)
			box.free()
		var ring := Rescue.new_ring(Color.WHITE)
		_descent.built.add_child(ring)
		ring.global_position = room + Vector3.UP * 0.05
		await _look_at(ring, "The ring of somebody who is down" + place)
		ring.free()


func _look_at_the_giant() -> void:
	await _arrive(FloorPlan.FLOORS + 1)
	var giant := _descent.giant()
	giant.position = _descent.plan.middle_of_hall()
	giant.yaw = PI
	await _stand(_descent.plan.middle_of_hall() + Vector3.BACK * ACROSS, 0.0)
	giant.turn_to(State.HUNT)
	await _look_at(giant, "The Giant")
	var wave := StompWave.new(giant, giant.position)
	_descent.lair.add_child(wave)
	await create_timer(0.3).timeout
	await _look_at(wave, "The wave that it makes")


func _look_at(thing: Node3D, title: String) -> void:
	await create_timer(0.1).timeout
	paused = true
	_pictures.append(await _picture())
	thing.hide()
	var without := await _picture()
	thing.show()
	paused = false
	var pixels := _difference(_pictures[-1], without)
	_check(pixels > PIXELS, "%s: %d pixels" % [title, pixels])


static func _colours(picture: Image) -> int:
	var found := {}
	for y in SIZE.y:
		for x in SIZE.x:
			found[picture.get_pixel(x, y).to_rgba32() & 0xf0f0f000] = true
	return found.size()
