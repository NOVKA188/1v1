class_name OptionRow
extends HBoxContainer
## One line of the menu: a value's name and explanation, a slider or a switch to
## change it, and a button to undo the change.

const ACCENT := Color("f0b445")
const SLIDER_WIDTH := 210.0
const VALUE_WIDTH := 92.0

var _target: Resource
var _name: StringName
var _decimals := 0
var _suffix := ""

var _slider: HSlider
var _switch: CheckButton
var _value := Label.new()
var _undo := Button.new()


func _init(target: Resource, property: Dictionary, help: String) -> void:
	_target = target
	_name = property.name
	add_theme_constant_override("separation", 12)

	var title := Label.new()
	title.text = String(_name).replace("_", " ").to_lower()
	title.text = title.text[0].to_upper() + title.text.substr(1)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", -2)
	words.add_child(title)
	var explanation := Label.new()
	explanation.theme_type_variation = &"Dim"
	explanation.text = help
	words.add_child(explanation)
	add_child(words)

	if property.type == TYPE_BOOL:
		_add_switch()
	else:
		_add_slider(property.hint_string)

	_value.custom_minimum_size.x = VALUE_WIDTH
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_value)

	_undo.theme_type_variation = &"TextButton"
	_undo.text = "Undo"
	_undo.pressed.connect(func() -> void: _change(Settings.default_of(_target, _name)))
	add_child(_undo)


func _ready() -> void:
	Settings.changed.connect(_show_value)
	_show_value()


func _add_switch() -> void:
	_switch = CheckButton.new()
	_switch.size_flags_vertical = SIZE_SHRINK_CENTER
	_switch.toggled.connect(_change)
	add_child(_switch)


## The range is written as "lowest,highest,step,suffix:unit".
func _add_slider(range_text: String) -> void:
	var parts := range_text.split(",")
	_slider = HSlider.new()
	_slider.min_value = parts[0].to_float()
	_slider.max_value = parts[1].to_float()
	_slider.step = parts[2].to_float()
	_decimals = step_decimals(_slider.step)
	for part in parts:
		if part.begins_with("suffix:"):
			_suffix = part.trim_prefix("suffix:")
	_slider.custom_minimum_size.x = SLIDER_WIDTH
	_slider.size_flags_vertical = SIZE_SHRINK_CENTER
	_slider.value_changed.connect(_change)
	add_child(_slider)


func _change(value: Variant) -> void:
	Settings.change(_target, _name, value)


func _show_value() -> void:
	var value: Variant = _target.get(_name)
	if _switch:
		_switch.set_pressed_no_signal(value)
		_value.text = "On" if value else "Off"
	else:
		_slider.set_value_no_signal(value)
		var gap := "" if _suffix in ["", "%", "°"] else " "
		_value.text = "%.*f%s%s" % [_decimals, value, gap, _suffix]

	var untouched := Settings.is_default(_target, _name)
	_value.modulate = Color.WHITE if untouched else ACCENT
	_undo.disabled = untouched
