extends "res://tests/picture_check.gd"
## Looks at the dead bodies:
##   godot --rendering-driver d3d12 -s tests/dead_pictures.gd -- dead.jpg

## The camera and what it looks at, seen from where they stood.
const FROM := Vector3(1.8, 1.6, 4.8)
const TO := Vector3(0.0, 0.6, 0.0)
## A bat sends them out of the picture. The camera goes along if they are further away than this.
const STAYS := 2.0
## Seconds after the hit, and how much of them can still be seen then: at least so many
## pixels, when nothing else is drawn. Somebody alive takes up about 1500.
const MOMENTS: Dictionary[float, int] = {0.03: 700, 0.3: 250}


func _initialize() -> void:
	await process_frame
	await _open(load("res://tests/body_tests.gd"), 48.0)
	for seconds in MOMENTS:
		for which in _case._guns.size():
			await _look_at(which, seconds)
	_close()


func _look_at(which: int, seconds: float) -> void:
	seed(which)
	await _case._face_off(_case.CLOSE if which in _case.BLADES else _case.FAR)
	var middle: Vector3 = _case._target.middle()
	_camera.look_at_from_position(middle + FROM, middle + TO)
	var body: Node3D = await _case._finish(which)
	await create_timer(seconds).timeout
	paused = true
	var now: Vector3 = body.pieces[0].global_position
	if now.distance_to(middle) > STAYS:
		_camera.look_at_from_position(now + FROM, now + TO)
	_pictures.append(await _picture())
	_show_only(body)
	var with := await _picture()
	body.hide()
	var without := await _picture()
	paused = false
	var pixels := _difference(with, without)
	var title: String = _case._guns[which].title
	_check(pixels > MOMENTS[seconds], "%s after %.2f s: %d pixels" % [title, seconds, pixels])
	_check_nothing_was_new(title)


## No sparks, no smoke, and nobody else.
func _show_only(body: Node3D) -> void:
	for thing: Node in _case.stage.get_children():
		if thing is Node3D and thing != body and not thing is ArenaBlock:
			thing.hide()
	for smoke: Node3D in body.find_children("*", "CPUParticles3D", true, false):
		smoke.hide()
