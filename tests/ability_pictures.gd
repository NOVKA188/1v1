extends "res://tests/picture_check.gd"
## Looks at one moment of each ability:
##   godot --rendering-driver d3d12 -s tests/ability_pictures.gd -- abilities.jpg

## This far apart they stand, and here is a wall behind them that the grapple gets hold of.
const APART := 6.0
const WALL := Vector3(4.0, 0.0, -3.0)
## The camera and what it looks at, seen from the point between them.
const FROM := Vector3(0.0, 2.6, 8.5)
const TO := Vector3(0.0, 1.4, 0.0)
## Seconds after the use, and at least so many pixels that only show the ability.
const MOMENTS: Array[Array] = [
	[0.2, 8], [0.06, 1000], [0.05, 200], [0.2, 100], [0.4, 1000], [0.06, 40], [0.5, 0], [0.4, 60],
	[0.25, 400]]


func _initialize() -> void:
	await process_frame
	await _open(load("res://tests/ability_tests.gd"), 48.0)
	for which in _case._abilities.size():
		await _look_at(which)
	_close()


func _look_at(which: int) -> void:
	seed(which)
	await _case._duel(APART, which, (which + 1) % 2)
	_case._block(WALL, Vector3(16, 7, 1))
	await _case._settle()
	var between: Vector3 = _case._at(APART * 0.5)
	_camera.look_at_from_position(between + FROM, between + TO)
	var user: Fighter = _case._shooter
	if which in [_case.REWIND, _case.OVERDRIVE]:
		user.walk(Vector2.LEFT if which == _case.REWIND else Vector2.RIGHT)
		await _case._wait(0.6)
	var solid := await _pixels_of(user)
	user.look_at_point(_mark(which))
	user.hold_ability(0)
	await _case._wait(MOMENTS[which][0])
	var glass := await _pixels_of(user)
	paused = true
	_pictures.append(await _picture())
	var with := _pictures[-1]
	_hide_the_rest()
	var pixels := _difference(with, await _picture())
	paused = false
	user.hold_ability(0, false)
	var title: String = _case._abilities[which].title
	if which == _case.CLOAK:
		_check(solid > 400 and glass > 5 and glass < solid / 2, "%s: %d pixels of them are left of %d" % [title, glass, solid])
	else:
		_check(pixels > MOMENTS[which][1], "%s: %d pixels" % [title, pixels])
	_check_nothing_was_new(title)


## The grapple needs a wall, and a dash some room beside the other one.
func _mark(which: int) -> Vector3:
	match which:
		_case.GRAPPLE:
			return _case._at(4.0, 5.0, -2.5)
		_case.SLIPSTREAM:
			return _case._at(12.0, 1.62, -2.0)
	return _case._target.middle()


func _pixels_of(who: Fighter) -> int:
	paused = true
	var with := await _picture()
	who.hide()
	var without := await _picture()
	who.show()
	paused = false
	return _difference(with, without)


## Only the fighters, the floor and the wall behind them are left.
func _hide_the_rest() -> void:
	for thing: Node in _case.stage.get_children():
		if thing is RaisedWall or thing is Node3D and not thing is Fighter and not thing is ArenaBlock:
			thing.hide()
