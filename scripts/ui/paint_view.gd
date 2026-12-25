class_name PaintView
extends SubViewportContainer
## Shows the model that you are painting. You turn it with the right mouse button and draw
## with the left one.

## A stroke, or whatever a click does, is done.
signal painted
signal picked(color: Color)

enum Tool { BRUSH, FILL, ERASER, PICK }

const BACKGROUND := Color("3a4254")
const FIELD := 35.0
## Room around the model, compared to its longest side.
const ROOM := 1.2
## How close and how far you can go, compared to where you see all of it.
const CLOSEST := 0.2
const FURTHEST := 1.3
const WHEEL_STEP := 0.85
## With each step closer, what is under the mouse comes this much of the way to the middle.
const DRAWN_IN := 0.3
const TURN := 0.01
const STEEPEST := deg_to_rad(85.0)
## Every model first shows its broad side, a little turned: one that is wide from the front,
## and one that is long the way you see it in your own hand.
const START_WIDE := Vector2(0.4, -0.15)
const START_LONG := Vector2(PI * 0.5 + 0.4, -0.15)
## Spots of a stroke are this close to each other, compared to the brush.
const DENSE := 0.35

var tool := Tool.BRUSH
var color := Color.WHITE
## How wide the brush is, compared to the length of the model.
var width := 0.03:
	set(value):
		width = value
		_ring.queue_redraw()
var painter: Painter

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _ring := Control.new()
var _model: Node3D
## With everything you can take back. They are kept while you work on something else.
var _painters: Dictionary[String, Painter] = {}
var _box := AABB()
var _middle := Vector3.ZERO
## From where you see all of the model.
var _whole := 1.0
var _distance := 1.0
var _turn := START_WIDE
var _is_drawing := false
var _last := Vector2.ZERO
## What is under the mouse.
var _hit := {}


func _init() -> void:
	stretch = true
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_CROSS
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	_camera.fov = FIELD
	_camera.near = 0.005
	_camera.environment = Environment.new()
	_camera.environment.background_mode = Environment.BG_COLOR
	_camera.environment.background_color = BACKGROUND
	_view.add_child(_camera)
	_ring.mouse_filter = MOUSE_FILTER_IGNORE
	_ring.set_anchors_preset(PRESET_FULL_RECT)
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	mouse_exited.connect(_forget_hit)
	hidden.connect(_end_stroke)


## Puts the model in that file on the table, with the paint it has so far.
func work_on(file: String, paintwork: Paintwork, own_color: Color) -> void:
	_end_stroke()
	if _model:
		_model.free()
	_model = load(file).instantiate()
	var painting := paintwork.painting_for(file)
	var is_figure := file == Paintwork.FIGURE
	if is_figure:
		# Nobody moves this one.
		_model.set_script(null)
		PlayerBody.stand(_model)
		var skin: ShaderMaterial = _model.get_node("Head").material_override
		skin.set_shader_parameter(&"color", own_color)
		paintwork.put_on_figure(_model, skin)
	else:
		paintwork.put_on(_model)
	_view.add_child(_model)
	if not is_figure:
		_model.spread_out()
	painter = _painters.get(file)
	if painter == null or painter.painting != painting:
		painter = Painter.new(painter.sheet if painter else _new_sheet(file), painting)
		if not is_figure:
			painter.mirror = _model.mirror()
		_painters[file] = painter
	_box = painter.sheet.extent()
	_middle = _box.get_center()
	_whole = _box.get_longest_axis_size() * ROOM * 0.5 / tan(deg_to_rad(FIELD) * 0.5)
	_distance = _whole
	_turn = START_WIDE if _box.size.x > _box.size.z else START_LONG
	_forget_hit()
	_place_camera()


func _new_sheet(file: String) -> PaintSheet:
	var sheet := PaintSheet.of(file).for_model(_model)
	sheet.prepare()
	return sheet


func _exit_tree() -> void:
	for file in _painters:
		_painters[file].sheet.stop_preparing()


## Shows what was painted, and tells the rest of the game.
func show_paint() -> void:
	painter.painting.refresh()
	painted.emit()


func _gui_input(event: InputEvent) -> void:
	if painter == null:
		return
	var click := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if click and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			_begin(click.position)
		else:
			_end_stroke()
	elif click and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_come_closer(click.button_index == MOUSE_BUTTON_WHEEL_UP)
	elif motion:
		if motion.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_turn -= motion.relative * TURN
			_turn.y = clampf(_turn.y, -STEEPEST, STEEPEST)
			_place_camera()
		elif motion.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			_shift(motion.relative)
		if _is_drawing:
			_draw_to(motion.position)
	if click or motion:
		_hit = _under((event as InputEventMouse).position)
		_ring.queue_redraw()
		accept_event()


func _begin(at: Vector2) -> void:
	var hit := _under(at)
	if tool == Tool.PICK:
		var found: Variant = painter.color_at(hit) if hit else null
		if found is Color:
			picked.emit(found)
		return
	if tool == Tool.FILL:
		if hit:
			painter.begin()
			painter.fill(hit, color)
			painter.finish()
			show_paint()
		return
	painter.begin()
	_is_drawing = true
	_last = at
	_dab(hit)
	painter.painting.refresh()


func _end_stroke() -> void:
	if _is_drawing:
		_is_drawing = false
		painter.finish()
		show_paint()


## The mouse may have come a long way since the last time.
func _draw_to(at: Vector2) -> void:
	var step := maxf(_radius_in_pixels() * DENSE, 1.0)
	var count := ceili(_last.distance_to(at) / step)
	for i in count:
		_dab(_under(_last.lerp(at, float(i + 1) / count)))
	_last = at
	painter.painting.refresh()


func _dab(hit: Dictionary) -> void:
	if hit:
		painter.dab(hit.point, hit.normal, _radius(), color if tool == Tool.BRUSH else null)


func _under(at: Vector2) -> Dictionary:
	return painter.meet(_camera.project_ray_origin(at), _camera.project_ray_normal(at))


func _radius() -> float:
	return maxf(_box.size.length() * width * 0.5, painter.sheet.texel * Painter.THINNEST)


func _radius_in_pixels() -> float:
	var away := _camera.position.distance_to(_hit.point) if _hit else _distance
	return _radius() / (away * tan(deg_to_rad(FIELD) * 0.5)) * size.y * 0.5


func _come_closer(is_closer: bool) -> void:
	var before := _distance
	_distance = clampf(_distance * (WHEEL_STEP if is_closer else 1.0 / WHEEL_STEP), _whole * CLOSEST, _whole * FURTHEST)
	if is_closer and _hit and _distance < before:
		_middle = _middle.lerp(_hit.point, DRAWN_IN)
	elif not is_closer:
		_middle = _middle.lerp(_box.get_center(), DRAWN_IN)
	_place_camera()


func _shift(pixels: Vector2) -> void:
	var metres := _distance * tan(deg_to_rad(FIELD) * 0.5) * 2.0 / size.y
	var there := _middle + _camera.basis * Vector3(-pixels.x, pixels.y, 0.0) * metres
	_middle = there.clamp(_box.position, _box.end)
	_place_camera()


func _place_camera() -> void:
	_camera.basis = Basis.from_euler(Vector3(_turn.y, _turn.x + PI, 0.0))
	_camera.position = _middle + _camera.basis.z * _distance


func _forget_hit() -> void:
	_hit = {}
	_ring.queue_redraw()


## As wide as what the brush covers there.
func _draw_ring() -> void:
	if _hit and tool in [Tool.BRUSH, Tool.ERASER]:
		var at := _camera.unproject_position(_hit.point)
		_ring.draw_arc(at, _radius_in_pixels() + 1.0, 0.0, TAU, 48, Color.BLACK, 1.0, true)
		_ring.draw_arc(at, _radius_in_pixels(), 0.0, TAU, 48, Color.WHITE, 1.0, true)
