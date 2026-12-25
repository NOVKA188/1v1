extends SceneTree
## Looks at what a graphics card makes of paint. The other tests have no pictures, so they
## cannot tell. This needs a screen:
##   godot --rendering-driver d3d12 -s tests/painted_pictures.gd

const GREEN := Color("5cb531")
const PLAIN := Color("e8604c")
const SIZE := Vector2i(320, 180)
## Pictures until the one that shows a change is sure to be there.
const PICTURES := 3
## Colours that differ by less look the same.
const SAME := 0.03

var _view: Control
var _failed := 0


func _initialize() -> void:
	await process_frame
	_view = load("res://scripts/ui/paint_view.gd").new()
	_view.size = SIZE
	root.add_child(_view)
	print("Drawn with ", RenderingServer.get_current_rendering_driver_name(), " on ", RenderingServer.get_video_adapter_name())
	var files: Array[String] = [Paintwork.FIGURE]
	for gun: Gun in root.get_node("Settings").guns:
		files.append(gun.model.resource_path)
	var paintwork := Paintwork.new()
	for file in files:
		await _paint(file, paintwork)
	quit(mini(_failed, 1))


func _paint(file: String, paintwork: Paintwork) -> void:
	_view.work_on(file, paintwork, PLAIN)
	var painter: Painter = _view.painter
	var plain := await _picture()
	var on_it := _pixels_of_the_model(plain)

	painter.begin()
	painter.fill_all(GREEN)
	painter.finish()
	_view.show_paint()
	var green := await _picture()
	var changed := on_it.filter(func(at: Vector2i) -> bool: return _is_green(green.get_pixelv(at))).size()
	# The figure keeps its white outline.
	_check(changed > on_it.size() * 0.9, "%s is green all over: %d of %d pixels" % [file.get_file(), changed, on_it.size()])

	painter.undo()
	_view.show_paint()
	_compare(await _picture(), plain, "%s looks as before after undo" % file.get_file())

	var spot := _spot_in(on_it)
	_view.tool = _view.Tool.FILL
	_view.color = GREEN
	_click(spot)
	var filled := await _picture()
	_check(_is_green(filled.get_pixelv(spot)), "a click fills %s there" % file.get_file())
	painter.undo()
	_view.show_paint()
	_compare(await _picture(), plain, "%s looks as before after undoing that" % file.get_file())


func _picture() -> Image:
	for i in PICTURES:
		await process_frame
	await RenderingServer.frame_post_draw
	return _view._view.get_texture().get_image()


## Everything that has another colour than the table.
func _pixels_of_the_model(picture: Image) -> Array[Vector2i]:
	var table := picture.get_pixel(1, 1)
	var pixels: Array[Vector2i] = []
	for y in SIZE.y:
		for x in SIZE.x:
			# At its outline, a pixel is half table.
			if not _look_the_same(picture.get_pixel(x, y), table) and _view._under(Vector2(x, y) + Vector2(0.5, 0.5)):
				pixels.append(Vector2i(x, y))
	return pixels


## One of them with nothing but the same part around it.
func _spot_in(pixels: Array[Vector2i]) -> Vector2i:
	for i in range(pixels.size() / 2, pixels.size()):
		var part: int = _view._under(pixels[i]).get("part", -1)
		if part >= 0 and range(9).all(func(j: int) -> bool:
				return _view._under(pixels[i] + Vector2i(j % 3, j / 3) * 2 - Vector2i(2, 2)).get("part", -1) == part):
			return pixels[i]
	return pixels[0]


func _click(at: Vector2i) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(at) + Vector2(0.5, 0.5)
		event.pressed = pressed
		_view._gui_input(event)


func _compare(picture: Image, before: Image, what: String) -> void:
	var other := 0
	for y in SIZE.y:
		for x in SIZE.x:
			other += int(not _look_the_same(picture.get_pixel(x, y), before.get_pixel(x, y)))
	_check(other == 0, "%s, but for %d pixels" % [what, other])


static func _is_green(color: Color) -> bool:
	return color.g > color.r * 1.3 and color.g > color.b * 1.3


static func _look_the_same(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < SAME and absf(a.g - b.g) < SAME and absf(a.b - b.b) < SAME


func _check(holds: bool, what: String) -> void:
	print("ok   " if holds else "FAIL ", what)
	_failed += int(not holds)
