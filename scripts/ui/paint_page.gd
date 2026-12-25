extends HBoxContainer
## The page of the menu where you draw on your figure and your weapons.

const GAP := 12
const HINT := "Draw with the left mouse button, turn it with the right one and come closer with the wheel. What you draw is saved, and everybody you play with sees it."
const TOOLS := {
	PaintView.Tool.BRUSH: "Brush", PaintView.Tool.FILL: "Fill", PaintView.Tool.ERASER: "Eraser",
	PaintView.Tool.PICK: "Pick a colour",
}
## Bright ones on the left, strong ones on the right.
const COLORS := [
	"ffffff", "ff8a7a", "e8604c", "a02a20",
	"c9ced9", "ffb26b", "f07f13", "8a5a3b",
	"8d95a8", "ffe066", "f5b800", "5a3a26",
	"4a5266", "b8e986", "5cb531", "2f6b1e",
	"14161c", "7fe0c3", "159a86", "0e5a55",
	"f3d0b0", "8fd0ff", "1f8fe0", "2340a0",
	"ff9fd0", "d0a2ff", "8a4bdb", "e0408f",
]
const COLUMNS := 4
const SWATCH := 28.0

## You are painted in the colour of your seat.
var player: Player

var _view := PaintView.new()
var _file := ""
var _undo := Button.new()
var _redo := Button.new()
var _tools: Dictionary[int, Button] = {}
var _own := ColorPickerButton.new()
var _swatches := ButtonGroup.new()
var _both: Button


func _ready() -> void:
	name = "Paint"
	add_theme_constant_override("separation", GAP)
	add_child(_list())
	add_child(_table())
	add_child(_colors())
	visibility_changed.connect(_on_visibility_changed)
	_view.painted.connect(Settings.paintwork.changed.emit)
	_view.painted.connect(_show_steps)
	_view.picked.connect(_use)


## What you can paint, from top to bottom.
func _list() -> Control:
	var box := VBoxContainer.new()
	var group := ButtonGroup.new()
	var files := {Paintwork.FIGURE: "You"}
	for gun in Settings.guns:
		files[gun.model.resource_path] = gun.title
	for file: String in files:
		var button := _choice(files[file], group)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_work_on.bind(file))
		box.add_child(button)
	(box.get_child(0) as Button).button_pressed = true
	return box


func _table() -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	_view.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(_view)

	var tools := HBoxContainer.new()
	var group := ButtonGroup.new()
	for tool: int in TOOLS:
		var button := _choice(TOOLS[tool], group)
		button.pressed.connect(func() -> void: _view.tool = tool)
		_tools[tool] = button
		tools.add_child(button)
	_tools[PaintView.Tool.BRUSH].button_pressed = true
	box.add_child(tools)

	var steps := HBoxContainer.new()
	for step: Array in [[_undo, "Undo", _step_back], [_redo, "Redo", _step_on],
			[Button.new(), "Fill all", _fill_all], [Button.new(), "Clear all", _clear_all]]:
		var button: Button = step[0]
		button.text = step[1]
		button.theme_type_variation = &"TextButton"
		button.focus_mode = FOCUS_NONE
		button.pressed.connect(step[2])
		steps.add_child(button)
	box.add_child(steps)
	box.add_child(_dim(HINT))
	return box


func _colors() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	for code: String in COLORS:
		grid.add_child(_swatch(Color(code)))
	box.add_child(grid)
	_own.custom_minimum_size.y = SWATCH
	_own.focus_mode = FOCUS_NONE
	_own.edit_alpha = false
	_own.color = Color("ff5fa2")
	_own.color_changed.connect(_use)
	_own.pressed.connect(func() -> void: _use(_own.color))
	box.add_child(_dim("Any other colour"))
	box.add_child(_own)

	box.add_child(_dim("Size of the brush"))
	var size_slider := HSlider.new()
	size_slider.min_value = 0.004
	size_slider.max_value = 0.2
	size_slider.step = 0.001
	size_slider.exp_edit = true
	size_slider.value = _view.width
	size_slider.focus_mode = FOCUS_NONE
	size_slider.value_changed.connect(func(value: float) -> void: _view.width = value)
	box.add_child(size_slider)

	_both = _choice("Both sides", null)
	_both.toggled.connect(func(on: bool) -> void: _view.painter.is_mirrored = on)
	box.add_child(_both)
	(grid.get_child(0) as Button).button_pressed = true
	_use(Color(COLORS[0]))
	return box


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and key.is_command_or_control_pressed() and is_visible_in_tree():
		if key.keycode == KEY_Z and _view.painter.can_undo():
			_step_back()
		elif key.keycode == KEY_Y and _view.painter.can_redo():
			_step_on()


## Nothing is made before you look at this page for the first time.
func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		_work_on(_file if _file else Paintwork.FIGURE)
	else:
		Settings.paintwork.forget_blank()


func _work_on(file: String) -> void:
	_file = file
	_view.work_on(file, Settings.paintwork, player.color())
	_view.painter.is_mirrored = _both.button_pressed
	_show_steps()


## With a colour in hand, you want to draw or fill.
func _use(color: Color) -> void:
	_view.color = color
	for swatch: Button in _swatches.get_buttons():
		swatch.set_pressed_no_signal(swatch.get_meta(&"color") == color)
	if _view.tool in [PaintView.Tool.ERASER, PaintView.Tool.PICK]:
		_tools[PaintView.Tool.BRUSH].button_pressed = true
		_view.tool = PaintView.Tool.BRUSH


func _step_back() -> void:
	_view.painter.undo()
	_view.show_paint()


func _step_on() -> void:
	_view.painter.redo()
	_view.show_paint()


func _fill_all() -> void:
	_view.painter.remember()
	_view.painter.fill_all(_view.color)
	_view.show_paint()


func _clear_all() -> void:
	_view.painter.remember()
	_view.painter.fill_all(null)
	_view.show_paint()


func _show_steps() -> void:
	_undo.disabled = not _view.painter.can_undo()
	_redo.disabled = not _view.painter.can_redo()


func _choice(text: String, group: ButtonGroup) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = &"Choice"
	button.toggle_mode = true
	button.button_group = group
	button.focus_mode = FOCUS_NONE
	return button


func _dim(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"Dim"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## A button that is nothing but its colour, with a frame around the one in use.
func _swatch(color: Color) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(SWATCH, SWATCH)
	button.toggle_mode = true
	button.button_group = _swatches
	button.focus_mode = FOCUS_NONE
	button.set_meta(&"color", color)
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = color.lightened(0.15) if state == &"hover" else color
		style.set_corner_radius_all(5)
		if &"pressed" in state:
			style.set_border_width_all(3)
			style.border_color = Color("ffc53d") if color.get_luminance() > 0.8 else Color.WHITE
		button.add_theme_stylebox_override(state, style)
	button.pressed.connect(_use.bind(color))
	return button
