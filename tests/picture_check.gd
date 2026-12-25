extends SceneTree
## What the tests share that look at what a graphics card draws. The others have no pictures,
## so they cannot tell. These need a screen, and can save all they saw as one picture.

const SIZE := Vector2i(320, 180)
const COLUMNS := 4
## Colours that differ by less look the same.
const SAME := 0.03

var _case: Variant
var _camera := Camera3D.new()
var _view := SubViewport.new()
var _pictures: Array[Image] = []
var _failed := 0


## Takes the fighters from another test. The camera sees that many degrees from top to bottom.
func _open(case: GDScript, degrees: float) -> void:
	print("Drawn with ", RenderingServer.get_current_rendering_driver_name(), " on ", RenderingServer.get_video_adapter_name())
	_case = case.new()
	_case.tree = self
	root.add_child(_case.stage)
	_view.size = SIZE
	_view.world_3d = root.world_3d
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.add_child(_camera)
	_camera.fov = degrees
	root.add_child(_view)


func _close() -> void:
	if OS.get_cmdline_user_args():
		_join().save_jpg(OS.get_cmdline_user_args()[0])
	quit(mini(_failed, 1))


func _picture() -> Image:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	return _view.get_texture().get_image()


## How many pixels are not the same.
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
