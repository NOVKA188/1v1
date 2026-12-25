extends SceneTree
## Looks at what a graphics card makes of the dead bodies. The other tests have no pictures,
## so they cannot tell. This needs a screen, and can save all it saw as one picture:
##   godot --rendering-driver d3d12 -s tests/dead_pictures.gd -- dead.jpg

const SIZE := Vector2i(320, 180)
const COLUMNS := 4
## The camera and what it looks at, seen from where they stood, and how many degrees it sees.
const FROM := Vector3(1.8, 1.6, 4.8)
const TO := Vector3(0.0, 0.6, 0.0)
const VIEW := 48.0
## Seconds after the hit, and how much of them can still be seen then: at least so many
## pixels, when nothing else is drawn. Somebody alive takes up about 1500.
const MOMENTS: Dictionary[float, int] = {0.03: 700, 0.3: 250}
## Colours that differ by less look the same.
const SAME := 0.03

var _case: Variant
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _pictures: Array[Image] = []
var _failed := 0


func _initialize() -> void:
	await process_frame
	print("Drawn with ", RenderingServer.get_current_rendering_driver_name(), " on ", RenderingServer.get_video_adapter_name())
	_case = load("res://tests/body_tests.gd").new()
	_case.tree = self
	root.add_child(_case.stage)
	_view.size = SIZE
	_view.world_3d = root.world_3d
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.add_child(_camera)
	_camera.fov = VIEW
	root.add_child(_view)
	for seconds in MOMENTS:
		for which in _case._guns.size():
			await _look_at(which, seconds)
	if OS.get_cmdline_user_args():
		_join().save_jpg(OS.get_cmdline_user_args()[0])
	quit(mini(_failed, 1))


func _look_at(which: int, seconds: float) -> void:
	seed(which)
	await _case._face_off(_case.CLOSE if which in _case.BLADES else _case.FAR)
	var middle: Vector3 = _case._target.middle()
	_camera.look_at_from_position(middle + FROM, middle + TO)
	var body: Node3D = await _case._finish(which)
	await create_timer(seconds).timeout
	paused = true
	_pictures.append(await _picture())
	_show_only(body)
	var with := await _picture()
	body.hide()
	var without := await _picture()
	paused = false
	var pixels := _difference(with, without)
	_check(pixels > MOMENTS[seconds], "%s after %.2f s: %d pixels" % [_case._guns[which].title, seconds, pixels])


## No sparks, no smoke, and nobody else.
func _show_only(body: Node3D) -> void:
	for thing: Node in _case.stage.get_children():
		if thing is Node3D and thing != body and not thing is ArenaBlock:
			thing.hide()
	for smoke: Node3D in body.find_children("*", "CPUParticles3D", true, false):
		smoke.hide()


func _picture() -> Image:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	return _view.get_texture().get_image()


func _difference(a: Image, b: Image) -> int:
	var count := 0
	for y in SIZE.y:
		for x in SIZE.x:
			var one := a.get_pixel(x, y)
			var other := b.get_pixel(x, y)
			count += int(maxf(maxf(absf(one.r - other.r), absf(one.g - other.g)), absf(one.b - other.b)) > SAME)
	return count


func _join() -> Image:
	var rows := ceili(float(_pictures.size()) / COLUMNS)
	var sheet := Image.create(SIZE.x * COLUMNS, SIZE.y * rows, false, _pictures[0].get_format())
	for i in _pictures.size():
		sheet.blit_rect(_pictures[i], Rect2i(Vector2i.ZERO, SIZE), Vector2i(i % COLUMNS, i / COLUMNS) * SIZE)
	return sheet


func _check(holds: bool, what: String) -> void:
	print("ok   " if holds else "FAIL ", what)
	_failed += int(not holds)
